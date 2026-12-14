-- 0007_rpc_functions.sql
-- Sembilan fungsi RPC tervalidasi. Semua SECURITY DEFINER dengan search_path
-- eksplisit; setiap fungsi memeriksa auth.uid(), profil aktif, dan role bila perlu.
-- Operasi multi-tabel (booking/order/pembayaran/stok) berjalan atomik dalam satu
-- transaksi. Jangan percaya role dari klien: role dibaca dari tabel profiles.

-- ============ 1. create_booking ============
create or replace function public.create_booking(
  p_product_id uuid,
  p_customer_name text,
  p_customer_phone text,
  p_source text,
  p_notes text default null,
  p_booking_date timestamptz default now()
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_product public.products%rowtype;
  v_booking public.bookings%rowtype;
  v_prefix text;
  v_seq integer;
  v_code text;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;

  if p_customer_name is null or btrim(p_customer_name) = '' then
    raise exception 'Nama pelanggan wajib diisi.' using errcode = '23514';
  end if;
  if p_customer_phone is null
     or length(regexp_replace(p_customer_phone, '\D', '', 'g')) < 8 then
    raise exception 'Nomor WhatsApp pelanggan tidak valid (minimal 8 digit).'
      using errcode = '23514';
  end if;
  if p_source not in ('tiktok_live', 'whatsapp') then
    raise exception 'Sumber booking tidak valid.' using errcode = '23514';
  end if;

  select * into v_product
    from public.products where id = p_product_id for update;
  if not found then
    raise exception 'Produk tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v_product.status = 'sold' then
    raise exception 'Produk sudah berstatus Sold dan tidak dapat dibooking.'
      using errcode = '23514';
  end if;
  if v_product.status = 'booked' then
    raise exception 'Produk sudah berstatus Booked dan tidak dapat dipesan kembali.'
      using errcode = '23514';
  end if;
  if v_product.status <> 'available' then
    raise exception 'Hanya produk Available yang dapat dibooking.'
      using errcode = '23514';
  end if;

  if exists (
    select 1 from public.bookings
    where product_id = p_product_id and status = 'active'
  ) then
    raise exception 'Produk ini sudah memiliki booking aktif.'
      using errcode = '23505';
  end if;

  v_prefix := 'BK-' || to_char(coalesce(p_booking_date, now()), 'YYYYMMDD') || '-';
  select coalesce(
           max(nullif(substring(b.booking_code from length(v_prefix) + 1), '')::int),
           0
         ) + 1
    into v_seq
    from public.bookings b
    where b.booking_code like v_prefix || '%';

  v_code := v_prefix || lpad(v_seq::text, 3, '0');
  while exists (select 1 from public.bookings where booking_code = v_code) loop
    v_seq := v_seq + 1;
    v_code := v_prefix || lpad(v_seq::text, 3, '0');
  end loop;

  insert into public.bookings (
    booking_code, product_id, customer_name, customer_phone, source,
    status, booking_date, notes, created_by
  ) values (
    v_code, p_product_id, btrim(p_customer_name), p_customer_phone, p_source,
    'active', coalesce(p_booking_date, now()), p_notes, v_uid
  )
  returning * into v_booking;

  update public.products
    set status = 'booked', updated_at = now()
    where id = p_product_id and status = 'available';

  return to_jsonb(v_booking);
end;
$$;

-- ============ 2. cancel_booking ============
create or replace function public.cancel_booking(p_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;

  select * into v_booking
    from public.bookings where id = p_booking_id for update;
  if not found then
    raise exception 'Data booking tidak ditemukan.' using errcode = 'P0002';
  end if;

  if v_booking.status <> 'active' then
    raise exception 'Hanya booking berstatus Active yang dapat dibatalkan.'
      using errcode = '23514';
  end if;

  update public.bookings
    set status = 'cancelled', updated_at = now()
    where id = p_booking_id
    returning * into v_booking;

  update public.products
    set status = 'available', updated_at = now()
    where id = v_booking.product_id and status = 'booked';

  return to_jsonb(v_booking);
end;
$$;

-- ============ 3. create_order_from_booking ============
create or replace function public.create_order_from_booking(
  p_booking_id uuid,
  p_payment_method text default null,
  p_notes text default null,
  p_order_date timestamptz default now()
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_booking public.bookings%rowtype;
  v_product public.products%rowtype;
  v_order public.orders%rowtype;
  v_prefix text;
  v_seq integer;
  v_code text;
  v_total integer;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;

  if p_payment_method is not null
     and p_payment_method not in ('cash', 'bank_transfer', 'e_wallet') then
    raise exception 'Metode pembayaran tidak valid.' using errcode = '23514';
  end if;

  select * into v_booking
    from public.bookings where id = p_booking_id for update;
  if not found then
    raise exception 'Data booking tidak ditemukan.' using errcode = 'P0002';
  end if;

  if v_booking.status = 'cancelled' then
    raise exception 'Booking berstatus Cancelled tidak dapat dikonversi.'
      using errcode = '23514';
  end if;
  if v_booking.status = 'expired' then
    raise exception 'Booking sudah kedaluwarsa dan tidak dapat dikonversi.'
      using errcode = '23514';
  end if;
  if v_booking.status = 'converted' then
    raise exception 'Booking sudah pernah dikonversi menjadi Order.'
      using errcode = '23514';
  end if;
  if v_booking.status <> 'active' then
    raise exception 'Booking tidak lagi valid untuk dikonversi.'
      using errcode = '23514';
  end if;

  if exists (select 1 from public.orders where booking_id = p_booking_id) then
    raise exception 'Booking ini sudah memiliki Order.' using errcode = '23505';
  end if;

  select * into v_product
    from public.products where id = v_booking.product_id for update;
  if not found then
    raise exception 'Produk terkait booking tidak ditemukan.' using errcode = 'P0002';
  end if;
  if v_product.status = 'sold' then
    raise exception 'Produk sudah berstatus Sold.' using errcode = '23514';
  end if;
  if v_product.status <> 'booked' then
    raise exception 'Produk tidak lagi terikat pada booking ini (status bukan Booked).'
      using errcode = '23514';
  end if;

  v_total := v_product.selling_price;
  if v_total <= 0 then
    raise exception 'Harga jual produk tidak valid sehingga Order tidak dapat dibuat.'
      using errcode = '23514';
  end if;

  v_prefix := 'ORD-' || to_char(coalesce(p_order_date, now()), 'YYYYMMDD') || '-';
  select coalesce(
           max(nullif(substring(o.order_code from length(v_prefix) + 1), '')::int),
           0
         ) + 1
    into v_seq
    from public.orders o
    where o.order_code like v_prefix || '%';

  v_code := v_prefix || lpad(v_seq::text, 3, '0');
  while exists (select 1 from public.orders where order_code = v_code) loop
    v_seq := v_seq + 1;
    v_code := v_prefix || lpad(v_seq::text, 3, '0');
  end loop;

  insert into public.orders (
    order_code, booking_id, product_id, customer_id, customer_name, customer_phone,
    order_date, total_amount, status, payment_status, payment_method, notes, processed_by
  ) values (
    v_code, v_booking.id, v_product.id, v_booking.customer_id,
    v_booking.customer_name, v_booking.customer_phone,
    coalesce(p_order_date, now()), v_total, 'pending', 'unpaid',
    p_payment_method, coalesce(p_notes, v_booking.notes), v_uid
  )
  returning * into v_order;

  update public.bookings
    set status = 'converted', updated_at = now()
    where id = p_booking_id;

  -- Produk sengaja TETAP Booked sampai pembayaran dikonfirmasi
  -- (lihat confirm_order_payment).

  return to_jsonb(v_order);
end;
$$;

-- ============ 4. confirm_order_payment ============
create or replace function public.confirm_order_payment(
  p_order_id uuid,
  p_payment_method text
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders%rowtype;
  v_product public.products%rowtype;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;

  if p_payment_method is null
     or p_payment_method not in ('cash', 'bank_transfer', 'e_wallet') then
    raise exception 'Metode pembayaran wajib dipilih dan valid.' using errcode = '23514';
  end if;

  select * into v_order
    from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Data order tidak ditemukan.' using errcode = 'P0002';
  end if;

  if v_order.status = 'cancelled' then
    raise exception 'Order yang sudah dibatalkan tidak dapat diubah status pembayarannya.'
      using errcode = '23514';
  end if;

  if v_order.payment_status = 'paid'
     or exists (select 1 from public.payments where order_id = p_order_id) then
    raise exception 'Pembayaran sudah dikonfirmasi. Pembayaran ganda ditolak.'
      using errcode = '23505';
  end if;

  if v_order.status = 'completed' then
    raise exception 'Order sudah selesai.' using errcode = '23514';
  end if;

  select * into v_product
    from public.products where id = v_order.product_id for update;

  update public.orders
    set payment_status = 'paid',
        payment_method = p_payment_method,
        status = 'completed',
        updated_at = now()
    where id = p_order_id
    returning * into v_order;

  insert into public.payments (order_id, amount, method, paid_at, created_by)
  values (v_order.id, v_order.total_amount, p_payment_method, now(), v_uid);

  update public.products
    set status = 'sold', updated_at = now()
    where id = v_order.product_id and status <> 'sold';

  return to_jsonb(v_order);
end;
$$;

-- ============ 5. cancel_order ============
create or replace function public.cancel_order(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders%rowtype;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;

  select * into v_order
    from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'Data order tidak ditemukan.' using errcode = 'P0002';
  end if;

  if v_order.payment_status = 'paid' then
    raise exception 'Order yang pembayarannya sudah dikonfirmasi tidak dapat dibatalkan.'
      using errcode = '23514';
  end if;
  if v_order.status = 'cancelled' then
    raise exception 'Order sudah berstatus Cancelled.' using errcode = '23514';
  end if;
  if v_order.status = 'completed' then
    raise exception 'Order yang sudah selesai tidak dapat dibatalkan.' using errcode = '23514';
  end if;
  if not (v_order.status = 'pending' and v_order.payment_status = 'unpaid') then
    raise exception 'Hanya Order Pending dan Unpaid yang boleh dibatalkan.'
      using errcode = '23514';
  end if;

  update public.orders
    set status = 'cancelled', updated_at = now()
    where id = p_order_id
    returning * into v_order;

  -- Booking terkait (umumnya converted) ikut dibatalkan secara atomik.
  update public.bookings
    set status = 'cancelled', updated_at = now()
    where id = v_order.booking_id and status <> 'cancelled';

  -- Stok produk dikembalikan ke Available.
  update public.products
    set status = 'available', updated_at = now()
    where id = v_order.product_id and status = 'booked';

  return to_jsonb(v_order);
end;
$$;

-- ============ 6. get_order_financials (Owner-only) ============
create or replace function public.get_order_financials(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_order public.orders%rowtype;
  v_cost integer;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;
  if not public.is_owner() then
    raise exception 'Akses ditolak: harga modal dan keuntungan hanya tersedia untuk Owner.'
      using errcode = '42501';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if not found then
    raise exception 'Data order tidak ditemukan.' using errcode = 'P0002';
  end if;

  select pc.purchase_price into v_cost
    from public.product_costs pc
    where pc.product_id = v_order.product_id;
  if not found then
    v_cost := 0;
  end if;

  return jsonb_build_object(
    'order_id', v_order.id,
    'purchase_price', v_cost,
    'selling_price', v_order.total_amount,
    'profit', v_order.total_amount - v_cost
  );
end;
$$;

-- ============ 7. report_sales (Owner-only) ============
create or replace function public.report_sales(
  p_date_from timestamptz default null,
  p_date_to timestamptz default null
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_count integer;
  v_revenue bigint;
  v_cost bigint;
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;
  if not public.is_owner() then
    raise exception 'Akses ditolak: laporan penjualan hanya untuk Owner.'
      using errcode = '42501';
  end if;

  select count(*),
         coalesce(sum(o.total_amount), 0),
         coalesce(sum(coalesce(pc.purchase_price, 0)), 0)
    into v_count, v_revenue, v_cost
    from public.orders o
    left join public.product_costs pc on pc.product_id = o.product_id
    where o.payment_status = 'paid'
      and o.status = 'completed'
      and (p_date_from is null or o.order_date >= p_date_from)
      and (p_date_to is null or o.order_date <= p_date_to);

  return jsonb_build_object(
    'order_count', v_count,
    'total_revenue', v_revenue,
    'total_cost', v_cost,
    'total_profit', v_revenue - v_cost,
    'date_from', p_date_from,
    'date_to', p_date_to
  );
end;
$$;

-- ============ 8. report_brand_sales (Owner-only) ============
create or replace function public.report_brand_sales(
  p_date_from timestamptz default null,
  p_date_to timestamptz default null
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;
  if not public.is_owner() then
    raise exception 'Akses ditolak: laporan brand hanya untuk Owner.'
      using errcode = '42501';
  end if;

  return (
    select coalesce(jsonb_agg(row_to_json(t) order by t.revenue desc), '[]'::jsonb)
    from (
      select coalesce(nullif(pr.brand, ''), 'Tanpa Brand') as brand,
             count(*) as order_count,
             coalesce(sum(o.total_amount), 0) as revenue,
             coalesce(sum(coalesce(pc.purchase_price, 0)), 0) as cost,
             coalesce(sum(o.total_amount - coalesce(pc.purchase_price, 0)), 0) as profit
        from public.orders o
        join public.products pr on pr.id = o.product_id
        left join public.product_costs pc on pc.product_id = o.product_id
       where o.payment_status = 'paid'
         and o.status = 'completed'
         and (p_date_from is null or o.order_date >= p_date_from)
         and (p_date_to is null or o.order_date <= p_date_to)
       group by 1
    ) t
  );
end;
$$;

-- ============ 9. report_category_sales (Owner-only) ============
create or replace function public.report_category_sales(
  p_date_from timestamptz default null,
  p_date_to timestamptz default null
) returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Tidak terautentikasi.' using errcode = '28000';
  end if;
  if not public.is_active_profile() then
    raise exception 'Profil tidak aktif atau tidak ditemukan.' using errcode = '42501';
  end if;
  if not public.is_owner() then
    raise exception 'Akses ditolak: laporan kategori hanya untuk Owner.'
      using errcode = '42501';
  end if;

  return (
    select coalesce(jsonb_agg(row_to_json(t) order by t.revenue desc), '[]'::jsonb)
    from (
      select coalesce(nullif(pr.category, ''), 'Tanpa Kategori') as category,
             count(*) as order_count,
             coalesce(sum(o.total_amount), 0) as revenue,
             coalesce(sum(coalesce(pc.purchase_price, 0)), 0) as cost,
             coalesce(sum(o.total_amount - coalesce(pc.purchase_price, 0)), 0) as profit
        from public.orders o
        join public.products pr on pr.id = o.product_id
        left join public.product_costs pc on pc.product_id = o.product_id
       where o.payment_status = 'paid'
         and o.status = 'completed'
         and (p_date_from is null or o.order_date >= p_date_from)
         and (p_date_to is null or o.order_date <= p_date_to)
       group by 1
    ) t
  );
end;
$$;
