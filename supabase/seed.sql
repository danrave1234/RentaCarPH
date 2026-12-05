-- RentaCarPH Account-Only Database Seed (Admin, Vendor, Renter)
-- Creates one verified account per role with ZERO mock vehicles, bookings, payments, or reports.
-- Default password for all three accounts: RentaCar2026!
-- Safe to re-run (idempotent via ON CONFLICT).

do $$
declare
  u_admin  uuid := '11111111-1111-4111-8111-111111111101';
  u_vendor uuid := '11111111-1111-4111-8111-111111111201';
  u_renter uuid := '11111111-1111-4111-8111-111111111301';
  pw_hash  text := extensions.crypt('RentaCar2026!', extensions.gen_salt('bf'));
  rec      record;
begin
  for rec in
    select * from (values
      (u_admin,  'admin@rentacarph.com',  'System Administrator', '+63 917 000 0001', 'admin'),
      (u_vendor, 'vendor@rentacarph.com', 'Vendor Account',       '+63 917 000 0002', 'vendor'),
      (u_renter, 'renter@rentacarph.com', 'Renter Account',       '+63 917 000 0003', 'renter')
    ) as t(uid, email, full_name, phone, urole)
  loop
    insert into auth.users (
      id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
      confirmation_token, recovery_token, email_change_token_new, email_change,
      email_change_token_current, phone_change, phone_change_token, reauthentication_token,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) values (
      rec.uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      rec.email, pw_hash, now(),
      '', '', '', '', '', '', '', '',
      jsonb_build_object('provider', 'email', 'providers', array['email']),
      jsonb_build_object(
        'full_name', rec.full_name,
        'phone', rec.phone,
        'role', case when rec.urole = 'admin' then 'renter' else rec.urole end,
        'business_name', 'Cebu Rent-A-Car',
        'business_address', 'Cebu City, Philippines'
      ),
      now(), now()
    ) on conflict (id) do update
      set encrypted_password = excluded.encrypted_password,
          email_confirmed_at = coalesce(auth.users.email_confirmed_at, now()),
          updated_at = now();

    insert into auth.identities (
      id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
    ) values (
      gen_random_uuid(), rec.uid, rec.uid::text,
      jsonb_build_object('sub', rec.uid::text, 'email', rec.email, 'email_verified', true, 'phone_verified', false),
      'email', now(), now(), now()
    ) on conflict do nothing;
  end loop;

  -- Ensure exact profile roles & verified status
  insert into public.profiles (id, role, full_name, email, phone, address, kyc_status, is_active)
  values
    (u_admin,  'admin',  'System Administrator', 'admin@rentacarph.com',  '+63 917 000 0001', 'Cebu City, Philippines', 'verified', true),
    (u_vendor, 'vendor', 'Vendor Account',       'vendor@rentacarph.com', '+63 917 000 0002', 'Cebu City, Philippines', 'verified', true),
    (u_renter, 'renter', 'Renter Account',       'renter@rentacarph.com', '+63 917 000 0003', 'Cebu City, Philippines', 'verified', true)
  on conflict (id) do update
    set role = excluded.role,
        full_name = excluded.full_name,
        email = excluded.email,
        phone = excluded.phone,
        kyc_status = 'verified',
        is_active = true;

  -- Ensure verified, active vendor storefront for vendor@rentacarph.com
  insert into public.vendors (
    owner_user_id, business_name, business_email, business_phone, business_address,
    description, lat, lng, verification_status, account_status
  ) values (
    u_vendor, 'Cebu Rent-A-Car', 'vendor@rentacarph.com', '+63 917 000 0002',
    'Cebu City, Philippines', 'Verified car rental partner in Cebu City.',
    10.3157, 123.8854, 'verified', 'active'
  ) on conflict (owner_user_id) do update
    set business_name = excluded.business_name,
        verification_status = 'verified',
        account_status = 'active';
end $$;

-- Reset reference sequences to 1 when starting clean
select
  setval('public.booking_ref_seq', 1, false),
  setval('public.report_ref_seq', 1, false),
  setval('public.payment_ref_seq', 1, false);
