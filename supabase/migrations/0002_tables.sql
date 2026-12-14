-- 0002_tables.sql
-- Thriftivy Mobile — seluruh tabel inti.
-- PK, FK, dan CHECK didefinisikan inline (langkah 2 + 3 rancangan).
--
-- Sumber kebenaran struktur: model Dart di lib/models/*.
-- Pemetaan kolom snake_case <-> field camelCase Dart dilakukan pada
-- Supabase*Service (lib/services/supabase/). Nilai enum memakai lowercase snake_case.
--
-- Sifat operasi: CREATE TABLE tanpa IF NOT EXISTS. Jika tabel sudah ada dengan
-- bentuk berbeda, migration ini SENGAJA gagal keras agar tidak menyembunyikan
-- konflik skema. Migration versi ini ditujukan untuk project Supabase baru.

-- 1. profiles — pengganti konsep tabel users README; terhubung 1:1 dengan auth.users.
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default '',
  email text,
  role text not null default 'admin' check (role in ('owner', 'admin')),
  is_active boolean not null default true,
  avatar_initials text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 2. products — barang thrift unik (1 stok per item). TANPA purchase_price.
--    Harga modal dipisah ke product_costs (owner-only).
create table public.products (
  id uuid primary key default gen_random_uuid(),
  product_code text not null unique,
  product_name text not null,
  brand text not null default '',
  category text not null default '',
  size text not null default '',
  color text not null default '',
  condition text not null default '',
  description text not null default '',
  selling_price integer not null default 0 check (selling_price >= 0),
  image_path text,
  status text not null default 'available'
    check (status in ('available', 'booked', 'sold')),
  created_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 3. product_costs — harga modal, relasi 1:1 dengan products. RLS owner-only.
create table public.product_costs (
  product_id uuid primary key references public.products(id) on delete cascade,
  purchase_price integer not null default 0 check (purchase_price >= 0),
  updated_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4. customers — data pelanggan (tanpa login). Saat ini nama/telepon juga
--    tersimpan sebagai snapshot di bookings/orders; customer_id nullable.
create table public.customers (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  whatsapp_number text,
  tiktok_username text,
  address_note text,
  is_active boolean not null default true,
  created_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 5. bookings — booking dari TikTok Live / WhatsApp.
create table public.bookings (
  id uuid primary key default gen_random_uuid(),
  booking_code text not null unique,
  product_id uuid not null references public.products(id) on delete restrict,
  customer_id uuid references public.customers(id) on delete restrict,
  customer_name text not null,
  customer_phone text not null,
  source text not null check (source in ('tiktok_live', 'whatsapp')),
  status text not null default 'active'
    check (status in ('active', 'expired', 'cancelled', 'converted')),
  booking_date timestamptz not null default now(),
  expires_at timestamptz,
  notes text,
  created_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 6. orders — satu order = satu item thrift (single-item), berasal dari satu booking.
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  order_code text not null unique,
  booking_id uuid not null unique references public.bookings(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  customer_id uuid references public.customers(id) on delete restrict,
  customer_name text not null,
  customer_phone text not null,
  order_date timestamptz not null default now(),
  total_amount integer not null check (total_amount > 0),
  status text not null default 'pending'
    check (status in ('pending', 'completed', 'cancelled')),
  payment_status text not null default 'unpaid'
    check (payment_status in ('unpaid', 'paid')),
  payment_method text check (payment_method in ('cash', 'bank_transfer', 'e_wallet')),
  notes text,
  processed_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 7. payments — satu pembayaran sukses per order (orders 1:0..1 payments).
--    Tidak ada kolom status: baris hanya dibuat saat pembayaran terkonfirmasi.
create table public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete restrict,
  amount integer not null check (amount > 0),
  method text not null check (method in ('cash', 'bank_transfer', 'e_wallet')),
  paid_at timestamptz not null default now(),
  created_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now()
);

-- 8. stock_histories — audit perubahan status produk.
create table public.stock_histories (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products(id) on delete restrict,
  user_id uuid references public.profiles(id) on delete restrict,
  previous_status text,
  new_status text not null,
  quantity_change integer not null default 0,
  reference_type text not null default 'manual'
    check (reference_type in (
      'initial', 'booking', 'order', 'cancel', 'expire',
      'payment', 'conversion', 'manual'
    )),
  reference_id uuid,
  notes text,
  created_at timestamptz not null default now()
);

-- 9. store_profile — profil toko, satu baris (id = 1).
create table public.store_profile (
  id smallint primary key default 1 check (id = 1),
  store_name text not null default 'Thriftivy',
  tagline text,
  address text,
  whatsapp_number text,
  instagram_username text,
  tiktok_username text,
  logo_path text,
  booking_duration_hours integer,
  currency text not null default 'IDR',
  updated_by uuid references public.profiles(id) on delete restrict,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
