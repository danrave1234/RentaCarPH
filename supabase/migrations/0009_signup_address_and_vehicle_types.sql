-- 1. Save address from user metadata during registration into public.profiles
-- 2. Expand allowed vehicle categories for Cebu rental fleets

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_role text;
  v_full_name text;
  v_phone text;
  v_address text;
  v_business_name text;
  v_business_address text;
begin
  update auth.users
  set email_confirmed_at = coalesce(email_confirmed_at, now())
  where id = new.id and email_confirmed_at is null;

  v_role := coalesce(new.raw_user_meta_data->>'role', 'renter');
  if v_role not in ('renter', 'vendor') then
    v_role := 'renter';
  end if;
  v_full_name := coalesce(nullif(new.raw_user_meta_data->>'full_name', ''), split_part(new.email, '@', 1));
  v_phone := nullif(trim(coalesce(new.raw_user_meta_data->>'phone', '')), '');
  v_address := nullif(
    trim(coalesce(new.raw_user_meta_data->>'address', new.raw_user_meta_data->>'business_address', '')),
    ''
  );

  insert into public.profiles (id, role, full_name, email, phone, address)
  values (new.id, v_role, v_full_name, new.email, v_phone, v_address)
  on conflict (id) do nothing;

  if v_role = 'vendor' then
    v_business_name := coalesce(nullif(new.raw_user_meta_data->>'business_name', ''), v_full_name || ' Car Rental');
    v_business_address := coalesce(nullif(new.raw_user_meta_data->>'business_address', ''), v_address, 'Cebu City');
    insert into public.vendors (owner_user_id, business_name, business_email, business_phone, business_address)
    values (new.id, v_business_name, new.email, v_phone, v_business_address)
    on conflict (owner_user_id) do nothing;

    insert into public.activity_logs (actor_id, event_type, title, subtitle)
    values (new.id, 'vendor_registered', 'New vendor registered.', v_business_name);
  end if;

  return new;
end;
$function$;

alter table public.vehicles
  drop constraint if exists vehicles_category_check;

alter table public.vehicles
  add constraint vehicles_category_check
  check (
    category = any (
      array[
        'Sedan'::text,
        'Hatchback'::text,
        'SUV'::text,
        'MPV'::text,
        'Van'::text,
        'Pickup'::text,
        'Crossover'::text,
        'Coupe'::text,
        'Luxury'::text,
        'Minibus'::text,
        'Motorcycle'::text
      ]
    )
  );
