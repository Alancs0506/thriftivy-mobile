-- 0013_store_profile_description.sql
-- Menambahkan kolom deskripsi lengkap toko (teks panjang) yang terpisah dari
-- tagline/slogan. Idempoten dan TIDAK menghapus data lama.
--
-- Keamanan: RLS tabel store_profile sudah mengamankan kolom baru ini karena
-- kebijakan SELECT/UPDATE/INSERT berlaku untuk seluruh kolom baris:
--   * store_profile_select          : internal aktif (Owner & Admin) boleh baca.
--   * store_profile_modify_owner    : hanya Owner yang boleh tulis.
-- Jadi Admin dapat membaca deskripsi tetapi ditolak saat mengubahnya.

alter table public.store_profile
  add column if not exists description text;

-- Segarkan cache skema PostgREST agar kolom baru langsung terlihat oleh API.
notify pgrst, 'reload schema';
