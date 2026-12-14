-- 0009_grants.sql
-- Hak akses level tabel/schema. RLS (0008) adalah gerbang utama; GRANT ini
-- memberikan kemampuan dasar kepada peran authenticated, sementara anon
-- tidak diberi akses tabel dan fungsi transaksi dicabut dari PUBLIC.

grant usage on schema public to authenticated;

-- profiles: baca (dibatasi RLS: diri sendiri/owner) & update (owner via RLS)
grant select, update on public.profiles to authenticated;

-- products: CRUD katalog untuk internal aktif (RLS products_all)
grant select, insert, update, delete on public.products to authenticated;

-- product_costs: grant dasar; RLS owner-only menolak Admin pada tingkat baris.
grant select, insert, update, delete on public.product_costs to authenticated;

-- customers: baca saja untuk tahap ini (penulisan modul Customer Management)
grant select on public.customers to authenticated;

-- Transaksi penting: baca via REST, penulisan hanya lewat RPC definer.
grant select on public.bookings to authenticated;
grant select on public.orders to authenticated;
grant select on public.payments to authenticated;
grant select on public.stock_histories to authenticated;

-- store_profile: baca untuk semua internal; tulis dibatasi RLS owner.
grant select, insert, update on public.store_profile to authenticated;

-- Fungsi: cabut execute default dari PUBLIC/anon, berikan ke authenticated.
-- Fungsi tetap memeriksa auth.uid(), profil aktif, dan is_owner() di dalamnya.
revoke all on all functions in schema public from public;
grant execute on all functions in schema public to authenticated;
