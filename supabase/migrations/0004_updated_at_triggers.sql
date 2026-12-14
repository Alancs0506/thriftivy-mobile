-- 0004_updated_at_triggers.sql
-- Trigger updated_at untuk semua tabel yang memiliki kolom updated_at.
-- Pola DROP TRIGGER IF EXISTS + CREATE TRIGGER membuat file ini dapat dijalankan
-- ulang dengan aman (idempoten) tanpa mengubah definisi tabel.

drop trigger if exists trg_profiles_updated_at on public.profiles;
create trigger trg_profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

drop trigger if exists trg_products_updated_at on public.products;
create trigger trg_products_updated_at
  before update on public.products
  for each row execute function public.set_updated_at();

drop trigger if exists trg_product_costs_updated_at on public.product_costs;
create trigger trg_product_costs_updated_at
  before update on public.product_costs
  for each row execute function public.set_updated_at();

drop trigger if exists trg_customers_updated_at on public.customers;
create trigger trg_customers_updated_at
  before update on public.customers
  for each row execute function public.set_updated_at();

drop trigger if exists trg_bookings_updated_at on public.bookings;
create trigger trg_bookings_updated_at
  before update on public.bookings
  for each row execute function public.set_updated_at();

drop trigger if exists trg_orders_updated_at on public.orders;
create trigger trg_orders_updated_at
  before update on public.orders
  for each row execute function public.set_updated_at();

drop trigger if exists trg_store_profile_updated_at on public.store_profile;
create trigger trg_store_profile_updated_at
  before update on public.store_profile
  for each row execute function public.set_updated_at();
