-- 0015_fix_product_delete_stock_history.sql
-- Perbaikan logika penghapusan permanen produk pada RPC:
--   - get_product_lifecycle_info(uuid)
--   - delete_product(uuid)
--
-- Latar belakang:
--   Trigger 0005_stock_history_trigger.sql secara otomatis menambahkan 1 baris
--   stock_histories dengan reference_type = 'initial' setiap kali produk baru
--   dibuat. Pada migration 0014, pengecekan stock_histories belum memfilter
--   reference_type sehingga produk baru tanpa booking/order/pembayaran ikut
--   dianggap memiliki riwayat transaksi (can_delete = false).
--
-- Perubahan:
--   1. get_product_lifecycle_info: mengecualikan hanya log awal otomatis
--      (reference_type = 'initial') dari penghalang hapus. Log 'manual' dan
--      seluruh log transaksional tetap menghalangi hapus permanen.
--      Menambahkan syarat produk belum diarsipkan untuk hapus permanen.
--   2. delete_product: menerapkan validasi yang sama (Owner-only, belum diarsipkan,
--      status available, tanpa booking/order/payment/stock_histories selain 'initial').
--      Setelah lolos seluruh validasi, menghapus hanya log 'initial' dengan
--      previous_status IS NULL, lalu product_costs, lalu products dalam satu
--      transaksi tanpa ON DELETE CASCADE. Log 'manual' tidak pernah dihapus.
--
-- Catatan:
--   - Jangan mengubah migration 0014 yang sudah dijalankan di Supabase.
--   - Jalankan migration ini secara manual di Supabase SQL Editor.

-- ---------------------------------------------------------------------------
-- 1. RPC informasi kelayakan hapus / arsip / restore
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

  -- Hanya log pembuatan awal otomatis ('initial') yang dikecualikan.
  -- Log 'manual' dan seluruh riwayat transaksional (booking, cancel, order,
  -- payment, dll.) tetap dianggap riwayat audit yang menghalangi hapus permanen.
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

  -- Kelayakan hapus permanen
  IF NOT v_is_owner THEN
    v_delete_reason := 'Hanya Owner yang dapat menghapus produk secara permanen.';
  ELSIF v_product.is_archived THEN
    v_delete_reason := 'Produk yang sedang diarsipkan tidak dapat dihapus permanen. Aktifkan kembali terlebih dahulu jika tidak memiliki riwayat transaksi.';
  ELSIF v_has_active_booking THEN
    v_delete_reason := 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
  ELSIF v_has_pending_order THEN
    v_delete_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_has_tx_relation THEN
    v_delete_reason := 'Produk memiliki riwayat booking, order, pembayaran, atau stok transaksi. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.';
  ELSIF v_product.status <> 'available' THEN
    v_delete_reason := 'Hanya produk berstatus Available tanpa riwayat transaksi yang dapat dihapus permanen.';
  END IF;

  -- Kelayakan arsip
  IF v_product.is_archived THEN
    v_archive_reason := 'Produk sudah berada di arsip.';
  ELSIF v_has_active_booking THEN
    v_archive_reason := 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
  ELSIF v_has_pending_order THEN
    v_archive_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_product.status = 'booked' THEN
    v_archive_reason := 'Produk berstatus Booked tidak dapat diarsipkan sebelum booking diselesaikan atau dibatalkan.';
  END IF;

  -- Kelayakan restore
  IF NOT v_is_owner THEN
    v_restore_reason := 'Hanya Owner yang dapat mengaktifkan kembali produk arsip.';
  ELSIF NOT v_product.is_archived THEN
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
-- 2. RPC hapus permanen produk (Owner-only)
--    Seluruh langkah dijalankan atomik dalam satu transaksi fungsi.
--    Tidak menggunakan ON DELETE CASCADE.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.delete_product(p_product_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_product public.products%rowtype;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Tidak terautentikasi.' USING errcode = '28000';
  END IF;

  IF NOT public.is_owner() THEN
    RAISE EXCEPTION 'Akses ditolak: hanya Owner aktif yang dapat menghapus produk secara permanen.'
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
    RAISE EXCEPTION 'Produk tidak dapat dihapus karena masih memiliki pesanan yang menunggu pembayaran.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (SELECT 1 FROM public.bookings WHERE product_id = p_product_id)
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
     ) THEN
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
-- 3. Hak EXECUTE fungsi RPC
-- ---------------------------------------------------------------------------
REVOKE ALL ON FUNCTION public.get_product_lifecycle_info(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_product_lifecycle_info(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.delete_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_product(uuid)
  TO authenticated, service_role;

-- Refresh schema cache PostgREST.
NOTIFY pgrst, 'reload schema';
