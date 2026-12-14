-- 0011_seed.sql
-- Seed aman: hanya baris profil toko default (satu-satunya data konfigurasi awal).
-- TIDAK ada user/produk/booking/order dummy. Owner pertama dipromosikan manual
-- melalui Supabase Dashboard/SQL Editor setelah akun Owner dibuat via Auth.

insert into public.store_profile (id, store_name, currency)
values (1, 'Thriftivy', 'IDR')

on conflict (id) do nothing;
