-- 0016_admin_restore_and_safe_delete.sql
-- Menggabungkan dua pembaruan hak akses siklus hidup produk secara konsisten:
--   1. Owner dan Admin aktif sama-sama dapat memulihkan (restore) produk arsip
--      dengan tetap menegakkan seluruh validasi transaksi & status stok.
--   2. Owner dan Admin aktif sama-sama dapat menghapus permanen (hard delete)
--      produk Available yang belum diarsipkan dan benar-benar belum memiliki
--      riwayat transaksi (bookings, orders, payments, maupun stock_histories
--      selain log pembuatan awal otomatis 'initial' dengan previous_status IS NULL).
--      Produk dengan riwayat transaksi tetap diblokir untuk menjaga integritas
--      database dan audit trail; Admin yang memanggil RPC langsung juga ditolak
--      dengan errcode 42501.
--
-- Yang TIDAK diubah:
--   - RLS product_costs tetap Owner-only (Admin tidak bisa baca/tulis harga modal).
--   - Kolom is_archived, archived_at, archived_by tetap tidak bisa di-UPDATE
--     langsung oleh role authenticated via REST (hanya via RPC SECURITY DEFINER).
--   - Foreign key ON DELETE RESTRICT pada bookings, orders, stock_histories
--     tetap dipertahankan tanpa ON DELETE CASCADE.
--   - Migration 0014 dan 0015 tidak diubah.
--   - Jalankan secara manual di Supabase SQL Editor setelah disetujui.

-- ---------------------------------------------------------------------------
-- 1. Trigger pengaman kolom arsip (izinkan Owner/Admin aktif untuk arsip & restore)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.guard_product_archive_columns()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
  IF NEW.is_archived IS DISTINCT FROM OLD.is_archived THEN
    -- Transisi aktif -> arsip: Owner/Admin aktif.
    IF OLD.is_archived = false AND NEW.is_archived = true THEN
      IF NOT public.is_active_internal_user() THEN
        RAISE EXCEPTION 'Hanya Owner atau Admin aktif yang dapat mengarsipkan produk.'
          USING errcode = '42501';
      END IF;

      IF NEW.archived_at IS NULL
         OR NEW.archived_by IS DISTINCT FROM auth.uid() THEN
        RAISE EXCEPTION 'Informasi pengarsipan produk tidak valid.'
          USING errcode = '23514';
      END IF;

    -- Transisi arsip -> aktif: Owner/Admin aktif.
    ELSIF OLD.is_archived = true AND NEW.is_archived = false THEN
      IF NOT public.is_active_internal_user() THEN
        RAISE EXCEPTION 'Hanya Owner atau Admin aktif yang dapat memulihkan produk dari arsip.'
          USING errcode = '42501';
      END IF;

      IF NEW.archived_at IS NOT NULL OR NEW.archived_by IS NOT NULL THEN
        RAISE EXCEPTION 'Informasi arsip harus dikosongkan saat produk dipulihkan.'
          USING errcode = '23514';
      END IF;
    END IF;

  ELSIF NEW.archived_at IS DISTINCT FROM OLD.archived_at
     OR NEW.archived_by IS DISTINCT FROM OLD.archived_by THEN
    RAISE EXCEPTION 'Kolom arsip hanya boleh berubah bersamaan dengan transisi status arsip.'
      USING errcode = '42501';
  END IF;

  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION public.guard_product_archive_columns()
  FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2. RPC informasi kelayakan hapus / arsip / restore
--    Berbasis migration 0015 (mengecualikan hanya log 'initial' otomatis).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_product_lifecycle_info(p_product_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_is_owner boolean;
  v_product public.products%rowtype;
  v_has_bookings boolean;
  v_has_active_booking boolean;
  v_has_orders boolean;
  v_has_pending_order boolean;
  v_has_paid_order boolean;
  v_has_payments boolean;
  v_has_stock_history boolean;
  v_has_tx_relation boolean;
  v_can_delete boolean;
  v_can_archive boolean;
  v_can_restore boolean;
  v_delete_reason text;
  v_archive_reason text;
  v_restore_reason text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Tidak terautentikasi.' USING errcode = '28000';
  END IF;

  IF NOT public.is_active_internal_user() THEN
    RAISE EXCEPTION 'Profil tidak aktif atau bukan pengguna internal.'
      USING errcode = '42501';
  END IF;

  v_is_owner := public.is_owner();

  SELECT *
    INTO v_product
    FROM public.products
   WHERE id = p_product_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Produk tidak ditemukan.' USING errcode = 'P0002';
  END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.bookings WHERE product_id = p_product_id
  ) INTO v_has_bookings;

  SELECT EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE product_id = p_product_id
       AND status = 'active'
  ) INTO v_has_active_booking;

  SELECT EXISTS (
    SELECT 1 FROM public.orders WHERE product_id = p_product_id
  ) INTO v_has_orders;

  SELECT EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'pending'
       AND payment_status = 'unpaid'
  ) INTO v_has_pending_order;

  SELECT EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'completed'
       AND payment_status = 'paid'
  ) INTO v_has_paid_order;

  SELECT EXISTS (
    SELECT 1
      FROM public.payments py
      JOIN public.orders o ON o.id = py.order_id
     WHERE o.product_id = p_product_id
  ) INTO v_has_payments;

  -- Hanya log pembuatan awal otomatis ('initial') dengan previous_status IS NULL
  -- yang dikecualikan. Log 'manual' dan seluruh riwayat transaksional tetap
  -- menghalangi penghapusan permanen.
  SELECT EXISTS (
    SELECT 1
      FROM public.stock_histories
     WHERE product_id = p_product_id
       AND (
         coalesce(reference_type, '') <> 'initial'
         OR previous_status IS NOT NULL
       )
  ) INTO v_has_stock_history;

  v_has_tx_relation := v_has_bookings
    OR v_has_orders
    OR v_has_payments
    OR v_has_stock_history;

  -- Kelayakan hapus permanen (Owner & Admin aktif hanya untuk produk tanpa riwayat)
  IF v_product.is_archived THEN
    v_delete_reason := 'Produk yang sedang diarsipkan tidak dapat dihapus permanen. Aktifkan kembali terlebih dahulu jika tidak memiliki riwayat transaksi.';
  ELSIF v_has_active_booking THEN
    v_delete_reason := 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
  ELSIF v_has_pending_order THEN
    v_delete_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_has_tx_relation THEN
    IF NOT v_is_owner THEN
      v_delete_reason := 'Akses ditolak: Admin tidak dapat menghapus produk yang memiliki riwayat booking, order, pembayaran, atau stok transaksi. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.';
    ELSE
      v_delete_reason := 'Produk memiliki riwayat booking, order, pembayaran, atau stok transaksi. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.';
    END IF;
  ELSIF v_product.status <> 'available' THEN
    v_delete_reason := 'Hanya produk berstatus Available tanpa riwayat transaksi yang dapat dihapus permanen.';
  END IF;

  -- Kelayakan arsip (Owner & Admin aktif)
  IF v_product.is_archived THEN
    v_archive_reason := 'Produk sudah berada di arsip.';
  ELSIF v_has_active_booking THEN
    v_archive_reason := 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
  ELSIF v_has_pending_order THEN
    v_archive_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_product.status = 'booked' THEN
    v_archive_reason := 'Produk berstatus Booked tidak dapat diarsipkan sebelum booking diselesaikan atau dibatalkan.';
  END IF;

  -- Kelayakan restore (Owner & Admin aktif)
  IF NOT v_product.is_archived THEN
    v_restore_reason := 'Produk tidak sedang diarsipkan.';
  ELSIF v_has_active_booking THEN
    v_restore_reason := 'Produk masih memiliki booking aktif.';
  ELSIF v_has_pending_order THEN
    v_restore_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_has_paid_order OR v_product.status = 'sold' THEN
    v_restore_reason := 'Produk berstatus Sold (stok tunggal sudah terjual) tidak dapat diaktifkan kembali untuk dijual.';
  ELSIF v_product.status <> 'available' THEN
    v_restore_reason := 'Produk hanya dapat diaktifkan kembali jika status stoknya Available.';
  ELSIF v_product.selling_price <= 0 THEN
    v_restore_reason := 'Harga jual produk harus lebih dari 0 sebelum diaktifkan kembali.';
  END IF;

  v_can_delete := (v_delete_reason IS NULL);
  v_can_archive := (v_archive_reason IS NULL);
  v_can_restore := (v_restore_reason IS NULL);

  RETURN jsonb_build_object(
    'product_id', v_product.id,
    'is_archived', v_product.is_archived,
    'status', v_product.status,
    'has_bookings', v_has_bookings,
    'has_active_booking', v_has_active_booking,
    'has_orders', v_has_orders,
    'has_pending_order', v_has_pending_order,
    'has_paid_order', v_has_paid_order,
    'has_payments', v_has_payments,
    'has_stock_history', v_has_stock_history,
    'has_transaction_relation', v_has_tx_relation,
    'can_delete', v_can_delete,
    'can_archive', v_can_archive,
    'can_restore', v_can_restore,
    'delete_block_reason', v_delete_reason,
    'archive_block_reason', v_archive_reason,
    'restore_block_reason', v_restore_reason
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- 3. RPC hapus permanen produk
--    Owner & Admin aktif hanya boleh menghapus produk Available yang belum
--    diarsipkan dan tidak memiliki riwayat booking/order/payment/stock_histories
--    selain log awal otomatis ('initial' dengan previous_status IS NULL).
--    Berjalan atomik dalam satu transaksi fungsi tanpa ON DELETE CASCADE.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delete_product(p_product_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_is_owner boolean;
  v_product public.products%rowtype;
  v_has_tx_relation boolean;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Tidak terautentikasi.' USING errcode = '28000';
  END IF;

  IF NOT public.is_active_internal_user() THEN
    RAISE EXCEPTION 'Akses ditolak: hanya Owner atau Admin aktif yang dapat menghapus produk.'
      USING errcode = '42501';
  END IF;

  v_is_owner := public.is_owner();

  SELECT *
    INTO v_product
    FROM public.products
   WHERE id = p_product_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Produk tidak ditemukan.' USING errcode = 'P0002';
  END IF;

  IF v_product.is_archived THEN
    RAISE EXCEPTION 'Produk yang sedang diarsipkan tidak dapat dihapus permanen. Aktifkan kembali terlebih dahulu jika tidak memiliki riwayat transaksi.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE product_id = p_product_id
       AND status = 'active'
  ) THEN
    IF NOT v_is_owner THEN
      RAISE EXCEPTION 'Akses ditolak: Admin tidak dapat menghapus produk yang masih memiliki booking aktif.'
        USING errcode = '42501';
    END IF;
    RAISE EXCEPTION 'Produk tidak dapat dihapus karena masih memiliki booking aktif.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'pending'
       AND payment_status = 'unpaid'
  ) THEN
    IF NOT v_is_owner THEN
      RAISE EXCEPTION 'Akses ditolak: Admin tidak dapat menghapus produk yang masih memiliki pesanan menunggu pembayaran.'
        USING errcode = '42501';
    END IF;
    RAISE EXCEPTION 'Produk tidak dapat dihapus karena masih memiliki pesanan yang menunggu pembayaran.'
      USING errcode = '23514';
  END IF;

  v_has_tx_relation := EXISTS (SELECT 1 FROM public.bookings WHERE product_id = p_product_id)
    OR EXISTS (SELECT 1 FROM public.orders WHERE product_id = p_product_id)
    OR EXISTS (
      SELECT 1
        FROM public.payments py
        JOIN public.orders o ON o.id = py.order_id
       WHERE o.product_id = p_product_id
    )
    OR EXISTS (
      SELECT 1
        FROM public.stock_histories
       WHERE product_id = p_product_id
         AND (
           coalesce(reference_type, '') <> 'initial'
           OR previous_status IS NOT NULL
         )
    );

  IF v_has_tx_relation THEN
    IF NOT v_is_owner THEN
      RAISE EXCEPTION 'Akses ditolak: Admin tidak dapat menghapus produk yang memiliki riwayat booking, order, pembayaran, atau stok transaksi. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.'
        USING errcode = '42501';
    END IF;
    RAISE EXCEPTION 'Produk memiliki riwayat booking, order, pembayaran, atau stok transaksi. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.'
      USING errcode = '23503';
  END IF;

  IF v_product.status <> 'available' THEN
    RAISE EXCEPTION 'Hanya produk berstatus Available tanpa riwayat transaksi yang dapat dihapus permanen.'
      USING errcode = '23514';
  END IF;

  -- Hapus hanya log pembuatan awal otomatis ('initial' dengan previous_status IS NULL),
  -- lalu data pendamping product_costs, lalu products. Log 'manual' tidak pernah dihapus.
  DELETE FROM public.stock_histories
   WHERE product_id = p_product_id
     AND reference_type = 'initial'
     AND previous_status IS NULL;

  DELETE FROM public.product_costs
   WHERE product_id = p_product_id;

  DELETE FROM public.products
   WHERE id = p_product_id;

  RETURN jsonb_build_object(
    'deleted', true,
    'id', p_product_id,
    'product_code', v_product.product_code,
    'product_name', v_product.product_name
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- 4. RPC restore produk (Owner & Admin aktif)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.restore_product(p_product_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_product public.products%rowtype;
BEGIN
  IF v_uid IS NULL OR NOT public.is_active_internal_user() THEN
    RAISE EXCEPTION 'Akses ditolak: hanya Owner atau Admin aktif yang dapat mengaktifkan kembali produk arsip.'
      USING errcode = '42501';
  END IF;

  SELECT *
    INTO v_product
    FROM public.products
   WHERE id = p_product_id
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Produk tidak ditemukan.' USING errcode = 'P0002';
  END IF;

  IF NOT v_product.is_archived THEN
    RAISE EXCEPTION 'Produk tidak sedang diarsipkan.' USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE product_id = p_product_id
       AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Produk tidak dapat diaktifkan kembali karena masih memiliki booking aktif.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'pending'
       AND payment_status = 'unpaid'
  ) THEN
    RAISE EXCEPTION 'Produk tidak dapat diaktifkan kembali karena masih memiliki pesanan yang menunggu pembayaran.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'completed'
       AND payment_status = 'paid'
  ) OR v_product.status = 'sold' THEN
    RAISE EXCEPTION 'Produk berstatus Sold (stok tunggal sudah terjual) tidak dapat diaktifkan kembali untuk dijual.'
      USING errcode = '23514';
  END IF;

  IF v_product.status <> 'available' THEN
    RAISE EXCEPTION 'Produk hanya dapat diaktifkan kembali jika status stoknya Available.'
      USING errcode = '23514';
  END IF;

  IF v_product.selling_price <= 0 THEN
    RAISE EXCEPTION 'Harga jual produk harus lebih dari 0 sebelum diaktifkan kembali.'
      USING errcode = '23514';
  END IF;

  UPDATE public.products
     SET is_archived = false,
         archived_at = NULL,
         archived_by = NULL,
         updated_at = now()
   WHERE id = p_product_id
   RETURNING * INTO v_product;

  RETURN to_jsonb(v_product);
END;
$$;

-- ---------------------------------------------------------------------------
-- 5. Hak EXECUTE fungsi RPC
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.get_product_lifecycle_info(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_product_lifecycle_info(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.delete_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_product(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.restore_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.restore_product(uuid)
  TO authenticated, service_role;

-- Refresh schema cache PostgREST.
NOTIFY pgrst, 'reload schema';
