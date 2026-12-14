-- 0006_security_helpers.sql
-- Fungsi keamanan yang dipakai RLS dan RPC, plus pembuatan profil otomatis.
-- is_owner()/is_active_profile() SECURITY DEFINER untuk menghindari rekursi RLS
-- pada tabel profiles (fungsi membaca profiles sebagai owner, bypass RLS).

create or replace function public.is_active_profile()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and p.is_active = true
  );
$$;

create or replace function public.is_owner()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.role = 'owner'
      and p.is_active = true
  );
$$;

-- Trigger auth.users: setiap login/akun baru mendapat profil Admin non-aktif?
-- Default: role 'admin', is_active true. Owner pertama dipromosikan MANUAL via
-- SQL/Dashboard Supabase — tidak ada promosi owner otomatis.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_name text;
begin
  v_name := nullif(new.raw_user_meta_data ->> 'name', '');
  if v_name is null then
    v_name := nullif(new.raw_user_meta_data ->> 'full_name', '');
  end if;
  if v_name is null then
    v_name := split_part(coalesce(new.email, ''), '@', 1);
  end if;

  insert into public.profiles (id, name, email, role, is_active, avatar_initials)
  values (new.id, v_name, new.email, 'admin', true, null)
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
