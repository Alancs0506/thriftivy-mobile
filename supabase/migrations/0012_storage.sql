-- 0012_storage.sql
-- Supabase Storage: bucket foto produk & aset toko, beserta RLS.
-- Khusus Supabase (skema storage.* tersedia). Tidak dijalankan pada PostgreSQL polos.
--
-- product-images: baca publik (gambar katalog), tulis Owner+Admin (authenticated).
-- store-assets:    baca publik, tulis khusus Owner (logo/profil toko).
-- Object yang disimpan adalah object key (path dalam bucket), BUKAN path lokal perangkat.

insert into storage.buckets (id, name, public)
values
  ('product-images', 'product-images', true),
  ('store-assets', 'store-assets', true)
on conflict (id) do nothing;

-- product-images --------------------------------------------------------------
drop policy if exists "product-images public read" on storage.objects;
create policy "product-images public read" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'product-images');

drop policy if exists "product-images authenticated write" on storage.objects;
create policy "product-images authenticated write" on storage.objects
  for all to authenticated
  using (bucket_id = 'product-images' and auth.role() = 'authenticated')
  with check (bucket_id = 'product-images' and auth.role() = 'authenticated');

-- store-assets ----------------------------------------------------------------
drop policy if exists "store-assets public read" on storage.objects;
create policy "store-assets public read" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'store-assets');

drop policy if exists "store-assets owner write" on storage.objects;
create policy "store-assets owner write" on storage.objects
  for all to authenticated
  using (bucket_id = 'store-assets' and public.is_owner())
  with check (bucket_id = 'store-assets' and public.is_owner());

-- Segarkan cache skema PostgREST agar tabel/view/RPC baru langsung terlihat.
notify pgrst, 'reload schema';
