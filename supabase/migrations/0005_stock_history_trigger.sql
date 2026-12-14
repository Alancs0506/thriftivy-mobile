-- 0005_stock_history_trigger.sql
-- Mencatat setiap perubahan status produk ke stock_histories secara otomatis.
-- Fungsi SECURITY DEFINER (milik owner tabel) agar dapat menulis ke
-- stock_histories meskipun RLS aktif; auth.uid() tetap mengacu pada pemanggil.
-- RPC transaksi TIDAK menulis stock_histories manual untuk menghindari dobel.

create or replace function public.log_product_status_change()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_ref_type text := 'manual';
  v_user_id uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    insert into public.stock_histories
      (product_id, user_id, previous_status, new_status, quantity_change,
       reference_type, notes)
    values
      (new.id, v_user_id, null, new.status,
       case when new.status = 'available' then 1 else 0 end,
       'initial', 'Produk dibuat');
    return new;
  end if;

  -- UPDATE: hanya catat bila status benar-benar berubah.
  if new.status is distinct from old.status then
    if old.status = 'available' and new.status = 'booked' then
      v_ref_type := 'booking';
    elsif old.status = 'booked' and new.status = 'available' then
      -- Pembatalan/kedaluwarsa mengembalikan stok; aturan expire 24 jam ditunda.
      v_ref_type := 'cancel';
    elsif old.status = 'booked' and new.status = 'sold' then
      v_ref_type := 'payment';
    elsif old.status = 'available' and new.status = 'sold' then
      v_ref_type := 'order';
    else
      v_ref_type := 'manual';
    end if;

    insert into public.stock_histories
      (product_id, user_id, previous_status, new_status, quantity_change,
       reference_type, notes)
    values
      (new.id, v_user_id, old.status, new.status, 0, v_ref_type, null);
  end if;

  return new;
end;
$$;

drop trigger if exists trg_products_stock_history on public.products;
create trigger trg_products_stock_history
  after insert or update of status on public.products
  for each row execute function public.log_product_status_change();
