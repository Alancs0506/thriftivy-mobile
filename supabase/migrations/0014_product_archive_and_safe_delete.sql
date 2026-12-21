-- 0014_product_archive_and_safe_delete.sql
-- Revisi berdasarkan pemeriksaan database Thriftivy.
--
-- Fitur:
--   1. Menambahkan kolom arsip pada products.
--   2. Mengamankan kolom arsip melalui column-level privileges + trigger validasi.
--   3. Owner/Admin aktif dapat mengelola katalog.
--   4. Owner saja dapat menghapus permanen dan me-restore produk.
--   5. Owner/Admin aktif dapat mengarsipkan produk.
--   6. View tetap memakai security_invoker=true dan mempertahankan kolom lama.
--   7. RPC transaksi tidak dapat dieksekusi oleh anon.
--   8. Produk dengan riwayat booking/order/pembayaran/stock history tidak dapat
--      dihapus permanen. Arsipkan produk untuk mempertahankan jejak audit.
--
-- Catatan:
--   - Jalankan setelah memeriksa file ini.
--   - Migration ini tidak menambahkan ON DELETE CASCADE.
--   - delete_product tetap menghapus product_costs milik produk yang benar-benar
--     memenuhi syarat hard delete. Riwayat stock_histories tidak dihapus.

-- ---------------------------------------------------------------------------
-- 1. Kolom arsip, index, dan constraint konsistensi
-- ---------------------------------------------------------------------------
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS is_archived boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS archived_at timestamptz,
  ADD COLUMN IF NOT EXISTS archived_by uuid
    REFERENCES public.profiles(id) ON DELETE RESTRICT;

CREATE INDEX IF NOT EXISTS idx_products_is_archived
  ON public.products (is_archived);

-- Ganti constraint dengan versi yang juga memastikan archived_by konsisten.
ALTER TABLE public.products
  DROP CONSTRAINT IF EXISTS chk_products_archive_consistency;

ALTER TABLE public.products
  ADD CONSTRAINT chk_products_archive_consistency
  CHECK (
    (is_archived = false AND archived_at IS NULL AND archived_by IS NULL)
    OR
    (is_archived = true AND archived_at IS NOT NULL AND archived_by IS NOT NULL)
  );

-- ---------------------------------------------------------------------------
-- 2. Helper untuk memastikan pengguna adalah Owner/Admin yang aktif
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.is_active_internal_user()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.is_active = true
      AND p.role IN ('owner', 'admin')
  );
$$;

REVOKE ALL ON FUNCTION public.is_active_internal_user()
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_active_internal_user()
  TO authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3. Trigger pengaman kolom arsip
--    Tidak memakai custom GUC sebagai mekanisme otorisasi.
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

    -- Transisi arsip -> aktif: Owner saja.
    ELSIF OLD.is_archived = true AND NEW.is_archived = false THEN
      IF NOT public.is_owner() THEN
        RAISE EXCEPTION 'Hanya Owner aktif yang dapat memulihkan produk dari arsip.'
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

DROP TRIGGER IF EXISTS trg_products_guard_archive ON public.products;
CREATE TRIGGER trg_products_guard_archive
  BEFORE UPDATE ON public.products
  FOR EACH ROW
  EXECUTE FUNCTION public.guard_product_archive_columns();

REVOKE ALL ON FUNCTION public.guard_product_archive_columns()
  FROM PUBLIC, anon, authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4. RLS dan GRANT tabel products
-- ---------------------------------------------------------------------------
DROP POLICY IF EXISTS products_all ON public.products;
DROP POLICY IF EXISTS products_select ON public.products;
DROP POLICY IF EXISTS products_insert ON public.products;
DROP POLICY IF EXISTS products_update ON public.products;
DROP POLICY IF EXISTS products_delete ON public.products;

CREATE POLICY products_select ON public.products
  FOR SELECT TO authenticated
  USING (public.is_active_internal_user());

CREATE POLICY products_insert ON public.products
  FOR INSERT TO authenticated
  WITH CHECK (
    public.is_active_internal_user()
    AND is_archived = false
    AND archived_at IS NULL
    AND archived_by IS NULL
  );

CREATE POLICY products_update ON public.products
  FOR UPDATE TO authenticated
  USING (public.is_active_internal_user())
  WITH CHECK (public.is_active_internal_user());

-- Cabut seluruh privilege tabel untuk PUBLIC/anon/authenticated, kemudian
-- berikan hanya privilege yang diperlukan. Kolom arsip tidak diberi hak tulis
-- langsung kepada authenticated; perubahan dilakukan melalui RPC SECURITY DEFINER.
REVOKE ALL PRIVILEGES ON TABLE public.products
  FROM PUBLIC, anon, authenticated;

GRANT SELECT ON TABLE public.products TO authenticated;

-- INSERT tabel tetap diizinkan agar payload aplikasi yang memakai default
-- maupun mengirim metadata produk tetap kompatibel. RLS + CHECK memastikan
-- produk baru tidak bisa dibuat dalam kondisi arsip.
GRANT INSERT ON TABLE public.products TO authenticated;

-- Cabut izin UPDATE langsung untuk tiga kolom arsip.
REVOKE UPDATE (is_archived, archived_at, archived_by)
  ON TABLE public.products FROM PUBLIC, anon, authenticated;

-- Berikan UPDATE untuk semua kolom produk selain tiga kolom arsip.
-- Daftar dibuat dinamis agar mengikuti kolom produk yang benar-benar ada.
DO $$
DECLARE
  v_update_columns text;
BEGIN
  SELECT string_agg(format('%I', column_name), ', ' ORDER BY ordinal_position)
    INTO v_update_columns
    FROM information_schema.columns
   WHERE table_schema = 'public'
     AND table_name = 'products'
     AND column_name NOT IN ('is_archived', 'archived_at', 'archived_by');

  IF v_update_columns IS NOT NULL THEN
    EXECUTE format(
      'GRANT UPDATE (%s) ON TABLE public.products TO authenticated',
      v_update_columns
    );
  END IF;
END;
$$;

-- ---------------------------------------------------------------------------
-- 5. GRANT product_costs
--    RLS product_costs_owner_all tetap menjadi pembatas Owner-only.
-- ---------------------------------------------------------------------------
REVOKE ALL PRIVILEGES ON TABLE public.product_costs
  FROM PUBLIC, anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON TABLE public.product_costs TO authenticated;

-- ---------------------------------------------------------------------------
-- 6. Perbarui view tanpa DROP agar grants/identitas view tidak hilang.
--    Kolom lama v_products_with_cost dipertahankan dalam urutan semula;
--    kolom arsip ditambahkan setelah purchase_price.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW public.v_product_stock_summary
WITH (security_invoker = true)
AS
  SELECT
    status,
    COUNT(*)::integer AS product_count
  FROM public.products
  WHERE is_archived = false
  GROUP BY status;

CREATE OR REPLACE VIEW public.v_products_with_cost
WITH (security_invoker = true)
AS
  SELECT
    p.id,
    p.product_code,
    p.product_name,
    p.brand,
    p.category,
    p.size,
    p.color,
    p.condition,
    p.description,
    p.selling_price,
    p.image_path,
    p.status,
    p.created_by,
    p.created_at,
    p.updated_at,
    pc.purchase_price,
    p.is_archived,
    p.archived_at,
    p.archived_by
  FROM public.products p
  LEFT JOIN public.product_costs pc
    ON pc.product_id = p.id;

REVOKE ALL PRIVILEGES ON TABLE public.v_product_stock_summary
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.v_product_stock_summary TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.v_products_with_cost
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.v_products_with_cost TO authenticated;

-- ---------------------------------------------------------------------------
-- 7. Perbarui create_booking agar menolak produk arsip
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_booking(
  p_product_id uuid,
  p_customer_name text,
  p_customer_phone text,
  p_source text,
  p_notes text DEFAULT NULL,
  p_booking_date timestamptz DEFAULT now()
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_product public.products%rowtype;
  v_booking public.bookings%rowtype;
  v_prefix text;
  v_seq integer;
  v_code text;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Tidak terautentikasi.' USING errcode = '28000';
  END IF;

  IF NOT public.is_active_internal_user() THEN
    RAISE EXCEPTION 'Profil tidak aktif atau bukan pengguna internal.'
      USING errcode = '42501';
  END IF;

  IF p_customer_name IS NULL OR btrim(p_customer_name) = '' THEN
    RAISE EXCEPTION 'Nama pelanggan wajib diisi.' USING errcode = '23514';
  END IF;

  IF p_customer_phone IS NULL
     OR length(regexp_replace(p_customer_phone, '\D', '', 'g')) < 8 THEN
    RAISE EXCEPTION 'Nomor WhatsApp pelanggan tidak valid (minimal 8 digit).'
      USING errcode = '23514';
  END IF;

  IF p_source IS NULL OR p_source NOT IN ('tiktok_live', 'whatsapp') THEN
    RAISE EXCEPTION 'Sumber booking tidak valid.' USING errcode = '23514';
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
    RAISE EXCEPTION 'Produk sudah diarsipkan dan tidak dapat dibooking.'
      USING errcode = '23514';
  END IF;

  IF v_product.status = 'sold' THEN
    RAISE EXCEPTION 'Produk sudah berstatus Sold dan tidak dapat dibooking.'
      USING errcode = '23514';
  END IF;

  IF v_product.status = 'booked' THEN
    RAISE EXCEPTION 'Produk sudah berstatus Booked dan tidak dapat dipesan kembali.'
      USING errcode = '23514';
  END IF;

  IF v_product.status <> 'available' THEN
    RAISE EXCEPTION 'Hanya produk Available yang dapat dibooking.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE product_id = p_product_id
       AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Produk ini sudah memiliki booking aktif.'
      USING errcode = '23505';
  END IF;

    v_prefix := 'BK-' || to_char(coalesce(p_booking_date, now()), 'YYYYMMDD') || '-';

  -- Mengunci proses pembuatan nomor booking untuk tanggal yang sama.
  PERFORM pg_advisory_xact_lock(
      hashtext('booking_code'),
      hashtext(v_prefix)
  );

  -- Mencari nomor booking terakhir setelah lock diperoleh.
  SELECT coalesce(
           max(nullif(substring(b.booking_code from length(v_prefix) + 1), '')::int),
           0
         ) + 1
    INTO v_seq
    FROM public.bookings b
   WHERE b.booking_code LIKE v_prefix || '%';

  v_code := v_prefix || lpad(v_seq::text, 3, '0');

  WHILE EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE booking_code = v_code
  ) LOOP
    v_seq := v_seq + 1;
    v_code := v_prefix || lpad(v_seq::text, 3, '0');
  END LOOP;

  INSERT INTO public.bookings (
    booking_code,
    product_id,
    customer_name,
    customer_phone,
    source,
    status,
    booking_date,
    notes,
    created_by
  ) VALUES (
    v_code,
    p_product_id,
    btrim(p_customer_name),
    p_customer_phone,
    p_source,
    'active',
    coalesce(p_booking_date, now()),
    p_notes,
    v_uid
  )
  RETURNING * INTO v_booking;

  UPDATE public.products
     SET status = 'booked',
         updated_at = now()
   WHERE id = p_product_id
     AND status = 'available';

  RETURN to_jsonb(v_booking);
END;
$$;

-- ---------------------------------------------------------------------------
-- 8. RPC informasi kelayakan hapus / arsip / restore
--    Hard delete diblokir jika ada riwayat stock_histories apa pun.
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

  SELECT EXISTS (
    SELECT 1
      FROM public.stock_histories
     WHERE product_id = p_product_id
  ) INTO v_has_stock_history;

  v_has_tx_relation := v_has_bookings
    OR v_has_orders
    OR v_has_payments
    OR v_has_stock_history;

  -- Kelayakan hapus permanen
  IF NOT v_is_owner THEN
    v_delete_reason := 'Hanya Owner yang dapat menghapus produk secara permanen.';
  ELSIF v_has_active_booking THEN
    v_delete_reason := 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
  ELSIF v_has_pending_order THEN
    v_delete_reason := 'Produk masih memiliki pesanan yang menunggu pembayaran.';
  ELSIF v_has_tx_relation THEN
    v_delete_reason := 'Produk memiliki riwayat booking, order, pembayaran, atau stok. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.';
  ELSIF v_product.status <> 'available' THEN
    v_delete_reason := 'Hanya produk berstatus Available tanpa riwayat yang dapat dihapus permanen.';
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
-- 9. RPC hapus permanen produk (Owner-only)
--    Tidak menghapus stock_histories dan tidak memakai ON DELETE CASCADE.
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
     ) THEN
    RAISE EXCEPTION 'Produk memiliki riwayat booking, order, pembayaran, atau stok. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.'
      USING errcode = '23503';
  END IF;

  IF v_product.status <> 'available' THEN
    RAISE EXCEPTION 'Hanya produk berstatus Available tanpa riwayat yang dapat dihapus permanen.'
      USING errcode = '23514';
  END IF;

  -- product_costs merupakan data pendamping produk; dihapus hanya ketika
  -- hard delete eksplisit lolos seluruh pemeriksaan di atas.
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
-- 10. RPC arsipkan produk (Owner/Admin aktif)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.archive_product(p_product_id uuid)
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
    RAISE EXCEPTION 'Akses ditolak: hanya Owner/Admin aktif yang dapat mengarsipkan produk.'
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
    RAISE EXCEPTION 'Produk sudah berada di arsip.' USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.bookings
     WHERE product_id = p_product_id
       AND status = 'active'
  ) THEN
    RAISE EXCEPTION 'Produk tidak dapat diarsipkan karena masih memiliki booking aktif.'
      USING errcode = '23514';
  END IF;

  IF EXISTS (
    SELECT 1
      FROM public.orders
     WHERE product_id = p_product_id
       AND status = 'pending'
       AND payment_status = 'unpaid'
  ) THEN
    RAISE EXCEPTION 'Produk tidak dapat diarsipkan karena masih memiliki pesanan yang menunggu pembayaran.'
      USING errcode = '23514';
  END IF;

  IF v_product.status = 'booked' THEN
    RAISE EXCEPTION 'Produk berstatus Booked tidak dapat diarsipkan sebelum booking diselesaikan atau dibatalkan.'
      USING errcode = '23514';
  END IF;

  UPDATE public.products
     SET is_archived = true,
         archived_at = now(),
         archived_by = v_uid,
         updated_at = now()
   WHERE id = p_product_id
   RETURNING * INTO v_product;

  RETURN to_jsonb(v_product);
END;
$$;

-- ---------------------------------------------------------------------------
-- 11. RPC restore produk (Owner-only)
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
  IF v_uid IS NULL OR NOT public.is_owner() THEN
    RAISE EXCEPTION 'Akses ditolak: hanya Owner aktif yang dapat mengaktifkan kembali produk arsip.'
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
-- 12. Hak EXECUTE fungsi RPC
-- ---------------------------------------------------------------------------
-- Fungsi transaksi yang sudah ada: anon tidak boleh memanggilnya.
REVOKE EXECUTE ON FUNCTION public.create_booking(
  uuid, text, text, text, text, timestamptz
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_booking(
  uuid, text, text, text, text, timestamptz
) TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.cancel_booking(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.cancel_booking(uuid)
  TO authenticated, service_role;

REVOKE EXECUTE ON FUNCTION public.create_order_from_booking(
  uuid, text, text, timestamptz
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_order_from_booking(
  uuid, text, text, timestamptz
) TO authenticated, service_role;

-- Fungsi migration baru.
REVOKE ALL ON FUNCTION public.get_product_lifecycle_info(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_product_lifecycle_info(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.delete_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_product(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.archive_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.archive_product(uuid)
  TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.restore_product(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.restore_product(uuid)
  TO authenticated, service_role;

-- Refresh schema cache PostgREST.
NOTIFY pgrst, 'reload schema';
