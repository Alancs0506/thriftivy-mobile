-- 0008_rls_policies.sql
-- Row Level Security untuk seluruh tabel relevan.
-- Prinsip:
--   * Semua tabel RLS aktif; tidak ada kebijakan "authenticated boleh semua".
--   * Admin & Owner sama-sama peran 'authenticated' di level database; pembedaan
--     Owner/Admin memakai fungsi is_owner() (SECURITY DEFINER, tanpa rekursi).
--   * Tabel transaksi penting (bookings, orders, payments, stock_histories)
--     hanya boleh dibaca via REST; penulisan lewat RPC SECURITY DEFINER tervalidasi.
--   * product_costs hanya Owner (Admin ditolak RLS, bukan sekadar disembunyikan UI).
--   * Profil toko & manajemen role Admin hanya Owner.
-- Pola DROP POLICY IF EXISTS + CREATE POLICY idempoten untuk objek kebijakan.

-- Aktifkan RLS ---------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.product_costs enable row level security;
alter table public.customers enable row level security;
alter table public.bookings enable row level security;
alter table public.orders enable row level security;
alter table public.payments enable row level security;
alter table public.stock_histories enable row level security;
alter table public.store_profile enable row level security;

-- profiles -------------------------------------------------------------------
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_owner());

drop policy if exists profiles_update_owner on public.profiles;
create policy profiles_update_owner on public.profiles
  for update to authenticated
  using (public.is_owner())
  with check (public.is_owner());
-- Tidak ada kebijakan INSERT/DELETE untuk klien: profil dibuat trigger
-- handle_new_user (definer) dan akun dinonaktifkan (is_active), bukan dihapus.

-- products (Owner & Admin sama-sama mengelola katalog/stok) -------------------
drop policy if exists products_all on public.products;
create policy products_all on public.products
  for all to authenticated
  using (public.is_active_profile())
  with check (public.is_active_profile());

-- product_costs: Owner-only ---------------------------------------------------
drop policy if exists product_costs_owner_all on public.product_costs;
create policy product_costs_owner_all on public.product_costs
  for all to authenticated
  using (public.is_owner())
  with check (public.is_owner());
-- Admin tidak punya kebijakan apa pun di sini => RLS menolak semua akses baris.

-- customers: baca untuk internal aktif; penulisan via modul/RPC tahap berikutnya
drop policy if exists customers_select on public.customers;
create policy customers_select on public.customers
  for select to authenticated
  using (public.is_active_profile());

-- bookings: baca via REST; tulis hanya via RPC --------------------------------
drop policy if exists bookings_select on public.bookings;
create policy bookings_select on public.bookings
  for select to authenticated
  using (public.is_active_profile());

-- orders: baca via REST; tulis hanya via RPC ----------------------------------
drop policy if exists orders_select on public.orders;
create policy orders_select on public.orders
  for select to authenticated
  using (public.is_active_profile());

-- payments: baca via REST; tulis hanya via RPC pembayaran ---------------------
drop policy if exists payments_select on public.payments;
create policy payments_select on public.payments
  for select to authenticated
  using (public.is_active_profile());

-- stock_histories: baca via REST; tulis hanya trigger audit (definer) ---------
drop policy if exists stock_histories_select on public.stock_histories;
create policy stock_histories_select on public.stock_histories
  for select to authenticated
  using (public.is_active_profile());

-- store_profile: semua internal baca; tulis hanya Owner -----------------------
drop policy if exists store_profile_select on public.store_profile;
create policy store_profile_select on public.store_profile
  for select to authenticated
  using (public.is_active_profile());

drop policy if exists store_profile_modify_owner on public.store_profile;
create policy store_profile_modify_owner on public.store_profile
  for all to authenticated
  using (public.is_owner())
  with check (public.is_owner());
