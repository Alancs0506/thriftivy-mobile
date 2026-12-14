-- 0001_extensions.sql
-- Thriftivy Mobile — fondasi ekstensi dan fungsi trigger generik.
-- Dijalankan pada project Supabase (PostgreSQL 15+).
-- Catatan: ekstensi bersifat idempoten; CREATE EXTENSION IF NOT EXISTS adalah
-- pola standar yang aman dan tidak menyembunyikan konflik skema tabel.

create extension if not exists pgcrypto;

-- Fungsi generik untuk mengisi updated_at pada tabel yang memiliki kolom tersebut.
-- Dipasang via trigger pada 0004_updated_at_triggers.sql.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
