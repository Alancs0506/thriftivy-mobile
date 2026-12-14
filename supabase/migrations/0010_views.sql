-- 0010_views.sql
-- View read-only dengan security_invoker agar RLS pemanggil tetap berlaku.
-- v_products_with_cost: Admin melihat purchase_price NULL (RLS product_costs
-- memfilter baris), Owner melihat nilai modal. Bukan pengganti RLS, hanya kemudahan baca.

drop view if exists public.v_product_stock_summary;
create view public.v_product_stock_summary
with (security_invoker = true)
as
  select status, count(*)::integer as product_count
  from public.products
  group by status;

drop view if exists public.v_products_with_cost;
create view public.v_products_with_cost
with (security_invoker = true)
as
  select p.*, pc.purchase_price
  from public.products p
  left join public.product_costs pc on pc.product_id = p.id;

grant select on public.v_product_stock_summary to authenticated;
grant select on public.v_products_with_cost to authenticated;
