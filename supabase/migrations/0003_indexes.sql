-- 0003_indexes.sql
-- Unique constraints tambahan dan index untuk performa & integritas.
-- Index adalah objek turunan; IF NOT EXISTS di sini idempoten dan tidak
-- menyembunyikan konflik definisi tabel/kolom.

-- products
create index if not exists idx_products_status on public.products (status);
create index if not exists idx_products_brand on public.products (brand);
create index if not exists idx_products_category on public.products (category);

-- customers
create index if not exists idx_customers_whatsapp on public.customers (whatsapp_number);

-- bookings
create index if not exists idx_bookings_product_id on public.bookings (product_id);
create index if not exists idx_bookings_customer_id on public.bookings (customer_id);
create index if not exists idx_bookings_status on public.bookings (status);
create index if not exists idx_bookings_booking_date on public.bookings (booking_date desc);
create index if not exists idx_bookings_customer_phone on public.bookings (customer_phone);

-- Satu produk hanya boleh memiliki SATU booking aktif.
-- Booking cancelled/expired/converted tidak masuk index parsial ini.
create unique index if not exists one_active_booking_per_product
  on public.bookings (product_id)
  where status = 'active';

-- orders (booking_id dan order_code sudah UNIQUE inline)
create index if not exists idx_orders_product_id on public.orders (product_id);
create index if not exists idx_orders_customer_id on public.orders (customer_id);
create index if not exists idx_orders_order_date on public.orders (order_date desc);
create index if not exists idx_orders_status on public.orders (status);
create index if not exists idx_orders_payment_status on public.orders (payment_status);

-- stock_histories
create index if not exists idx_stock_histories_product_id on public.stock_histories (product_id);
create index if not exists idx_stock_histories_created_at on public.stock_histories (created_at desc);
