create extension if not exists pgcrypto with schema extensions;
create extension if not exists btree_gist with schema extensions;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create sequence if not exists public.booking_ref_seq start 145;
create sequence if not exists public.report_ref_seq start 159;
create sequence if not exists public.payment_ref_seq start 1001;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
