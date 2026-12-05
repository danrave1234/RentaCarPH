-- Standalone Cebu demo dataset. Run with a database owner in a development project.
-- The database assigns booking, payment and report references using their sequence defaults.
do $$
declare
  u_admin  constant uuid := '11111111-1111-4111-8111-111111111101';
  u_vendor constant uuid := '11111111-1111-4111-8111-111111111201';
  u_renter constant uuid := '11111111-1111-4111-8111-111111111301';
  u_mactan constant uuid := '22222222-2222-4222-8222-222222222201';
  u_lahug  constant uuid := '22222222-2222-4222-8222-222222222202';
  u_juan   constant uuid := '22222222-2222-4222-8222-222222222301';
  u_maria  constant uuid := '22222222-2222-4222-8222-222222222302';
  u_kevin  constant uuid := '22222222-2222-4222-8222-222222222303';
  cebu uuid;
  mactan uuid;
  lahug uuid;
  storefront uuid;
  image_base constant text := 'https://pigfgxrnmgaxmdbjiazh.supabase.co/storage/v1/object/public/vehicle-images/11111111-1111-4111-8111-111111111201/demo-car-';
  pw_hash text := extensions.crypt('RentaCar2026!', extensions.gen_salt('bf'));
  run_at timestamptz := now();
  rec record;
  vios     constant uuid := '22222222-2222-4222-8222-222222222401';
  fortuner constant uuid := '22222222-2222-4222-8222-222222222402';
  hiace    constant uuid := '22222222-2222-4222-8222-222222222403';
  xpander  constant uuid := '22222222-2222-4222-8222-222222222404';
  brv      constant uuid := '22222222-2222-4222-8222-222222222405';
  ranger   constant uuid := '22222222-2222-4222-8222-222222222406';
  b_vios     constant uuid := '22222222-2222-4222-8222-222222222501';
  b_fortuner constant uuid := '22222222-2222-4222-8222-222222222502';
  b_xpander  constant uuid := '22222222-2222-4222-8222-222222222503';
  b_brv      constant uuid := '22222222-2222-4222-8222-222222222504';
  b_hiace    constant uuid := '22222222-2222-4222-8222-222222222505';
  chat_fortuner constant uuid := '22222222-2222-4222-8222-222222222901';
  chat_xpander  constant uuid := '22222222-2222-4222-8222-222222222902';
begin
  perform pg_advisory_xact_lock(76412026);

  for rec in
    select * from (values
      (u_admin,  'admin@rentacarph.com',         'System Administrator', 'admin',  '+63 917 000 0001', 'Cebu City, Philippines',       'verified', null::text, null::uuid),
      (u_vendor, 'vendor@rentacarph.com',        'Vendor Account',       'vendor', '+63 917 000 0002', 'Cebu City, Philippines',       'verified', 'Cebu Rent-A-Car', '22222222-2222-4222-8222-222222222211'::uuid),
      (u_renter, 'renter@rentacarph.com',        'Renter Account',       'renter', '+63 917 000 0003', 'Cebu City, Philippines',       'verified', null, null),
      (u_mactan, 'mactan.vendor@rentacarph.com', 'Isabel Tan',           'vendor', '+63 917 000 0201', 'Pusok, Lapu-Lapu City, Cebu', 'verified', 'Mactan Island Auto Rentals', '22222222-2222-4222-8222-222222222212'::uuid),
      (u_lahug,  'lahug.vendor@rentacarph.com',  'Rafael Lim',           'vendor', '+63 917 000 0202', 'Lahug, Cebu City',             'pending',  'Lahug Premier Cars', '22222222-2222-4222-8222-222222222213'::uuid),
      (u_juan,   'juan@rentacarph.com',          'Juan Dela Cruz',       'renter', '+63 917 000 0301', 'Mabolo, Cebu City',            'verified', null, null),
      (u_maria,  'maria@rentacarph.com',         'Maria Soriano',        'renter', '+63 917 000 0302', 'Capitol Site, Cebu City',      'verified', null, null),
      (u_kevin,  'kevin@rentacarph.com',         'Kevin Ramos',          'renter', '+63 917 000 0303', 'Banilad, Cebu City',           'pending',  null, null)
    ) as a(uid, email, full_name, urole, phone, address, verification, business_name, store_id)
  loop
    -- Keep the primary key of any storefront already referenced by application data.
    select id into storefront from public.vendors where owner_user_id = rec.uid;
    insert into auth.users (
      id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
      confirmation_token, recovery_token, email_change_token_new, email_change,
      email_change_token_current, phone_change, phone_change_token, reauthentication_token,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at
    ) values (
      rec.uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
      rec.email, pw_hash, run_at, '', '', '', '', '', '', '', '',
      jsonb_build_object('provider','email','providers',array['email']),
      jsonb_build_object('role', case when rec.urole = 'admin' then 'renter' else rec.urole end,
        'full_name', rec.full_name, 'phone', rec.phone, 'business_name', rec.business_name,
        'business_address', rec.address), run_at, run_at
    ) on conflict (id) do update set email = excluded.email, encrypted_password = excluded.encrypted_password,
      email_confirmed_at = coalesce(auth.users.email_confirmed_at, run_at), updated_at = run_at;

    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (rec.uid, rec.uid, rec.uid::text, jsonb_build_object('sub',rec.uid::text,'email',rec.email,
      'email_verified',true,'phone_verified',false), 'email', run_at, run_at, run_at)
    on conflict (provider_id, provider) do update set identity_data = excluded.identity_data;

    insert into public.profiles (id, role, full_name, email, phone, address, kyc_status, is_active)
    values (rec.uid, rec.urole, rec.full_name, rec.email, rec.phone, rec.address, rec.verification, true)
    on conflict (id) do update set role = excluded.role, full_name = excluded.full_name, email = excluded.email,
      phone = excluded.phone, address = excluded.address, kyc_status = excluded.kyc_status, is_active = true;

    if rec.store_id is not null then
      insert into public.vendors (id, owner_user_id, business_name, business_email, business_phone,
        business_address, verification_status, account_status, lat, lng)
      values (coalesce(storefront, rec.store_id), rec.uid, rec.business_name, rec.email, rec.phone, rec.address,
        rec.verification, case when rec.verification = 'verified' then 'active' else 'pending' end,
        case rec.uid when u_mactan then 10.3172 when u_lahug then 10.3330 else 10.3157 end,
        case rec.uid when u_mactan then 123.9763 when u_lahug then 123.8944 else 123.8854 end)
      on conflict (owner_user_id) do update set id = excluded.id, business_name = excluded.business_name,
        business_email = excluded.business_email, business_phone = excluded.business_phone,
        business_address = excluded.business_address, verification_status = excluded.verification_status,
        account_status = excluded.account_status, lat = excluded.lat, lng = excluded.lng;
    end if;
  end loop;

  select id into strict cebu from public.vendors where owner_user_id = u_vendor;
  select id into strict mactan from public.vendors where owner_user_id = u_mactan;
  select id into strict lahug from public.vendors where owner_user_id = u_lahug;

  insert into public.verification_documents (id, user_id, vendor_id, doc_type, file_name, file_path, mime_type, status)
  select d.id, d.owner_id, d.vendor_id, d.kind, d.filename, d.owner_id::text || '/' || d.filename, d.mime, 'pending'
  from (values
    ('22222222-2222-4222-8222-222222222311'::uuid, u_lahug, lahug, 'business_permit', 'lahug-business-permit.pdf', 'application/pdf'),
    ('22222222-2222-4222-8222-222222222312'::uuid, u_kevin, null, 'drivers_license', 'kevin-license.jpg', 'image/jpeg'),
    ('22222222-2222-4222-8222-222222222313'::uuid, u_kevin, null, 'valid_id', 'kevin-id.png', 'image/png')
  ) as d(id, owner_id, vendor_id, kind, filename, mime)
  on conflict (id) do update set status = excluded.status, reviewed_by = null, reviewed_at = null, rejection_reason = null;

  insert into public.vehicles (id, vendor_id, brand, model, year, category, transmission, fuel_type, seats,
    daily_rate, cdw_rate, plate_number, pickup_address, lat, lng, status, is_featured, images)
  select v.*, array[image_base || case when v.category in ('Sedan','Van') then '1.webp' else '2.webp' end]
  from (values
    (vios,    cebu,   'Toyota',     'Vios',     2024, 'Sedan',  'Automatic', 'Gasoline', 5, 1800, 200, 'CEB-1234', 'Cebu IT Park',               10.3292, 123.9056, 'available',   true),
    (fortuner,cebu,   'Toyota',     'Fortuner', 2024, 'SUV',    'Automatic', 'Diesel',   7, 4500, 450, 'CEB-5678', 'Ayala Center Cebu',          10.3181, 123.9051, 'available',   true),
    (hiace,   cebu,   'Toyota',     'Hiace',    2023, 'Van',    'Manual',    'Diesel',  12, 3800, 350, 'CEB-9012', 'Mactan-Cebu Airport',        10.3075, 123.9794, 'available',   true),
    (xpander, cebu,   'Mitsubishi', 'Xpander',  2024, 'SUV',    'Automatic', 'Gasoline', 7, 2600, 250, 'CEB-3456', 'SM City Cebu',              10.3116, 123.9183, 'on_rental',   true),
    (brv,     mactan, 'Honda',      'BR-V',     2024, 'SUV',    'Automatic', 'Gasoline', 7, 2400, 250, 'CEB-7890', 'Fuente Osmeña Circle',       10.3103, 123.8935, 'available',   false),
    (ranger,  mactan, 'Ford',       'Ranger',   2023, 'Pickup', 'Automatic', 'Diesel',   5, 3500, 350, 'CEB-4321', 'SM Seaside City Cebu SRP',   10.2817, 123.8806, 'maintenance', false)
  ) as v(id, vendor_id, brand, model, year, category, transmission, fuel_type, seats, daily_rate, cdw_rate,
    plate_number, pickup_address, lat, lng, status, is_featured)
  on conflict (id) do update set vendor_id = excluded.vendor_id, brand = excluded.brand, model = excluded.model,
    year = excluded.year, category = excluded.category, transmission = excluded.transmission, fuel_type = excluded.fuel_type,
    seats = excluded.seats, daily_rate = excluded.daily_rate, cdw_rate = excluded.cdw_rate, plate_number = excluded.plate_number,
    pickup_address = excluded.pickup_address, lat = excluded.lat, lng = excluded.lng, status = excluded.status,
    is_featured = excluded.is_featured, images = excluded.images;

  -- MERGE calls each reference default only for new rows and keeps issued references on reruns.
  merge into public.bookings b using (
    select s.*, v.vendor_id, v.pickup_address, v.daily_rate, v.daily_rate * days as subtotal,
      v.cdw_rate * days as cdw, run_at + offset_days * interval '24 hours' as pickup,
      run_at + (offset_days + days) * interval '24 hours' as due,
      run_at + least(-2, offset_days - 2) * interval '24 hours' as reserved
    from (values
      (b_vios,     vios,     u_renter, 'completed', -10, 2),
      (b_fortuner, fortuner, u_renter, 'confirmed',   3, 2),
      (b_xpander,  xpander,  u_juan,   'ongoing',    -1, 3),
      (b_brv,      brv,      u_maria,  'completed',  -6, 2),
      (b_hiace,    hiace,    u_juan,   'pending',     7, 2)
    ) as s(id, vehicle_id, renter_id, status, offset_days, days)
    join public.vehicles v on v.id = s.vehicle_id
  ) s on b.id = s.id
  when matched then update set renter_id = s.renter_id, vehicle_id = s.vehicle_id, vendor_id = s.vendor_id,
    pickup_at = s.pickup, return_at = s.due, pickup_address = s.pickup_address, return_address = s.pickup_address,
    days_count = s.days, daily_rate_snapshot = s.daily_rate, rental_subtotal = s.subtotal, cdw_amount = s.cdw,
    service_fee = 0, total_amount = s.subtotal + s.cdw, status = s.status, created_at = s.reserved,
    driver_dispatched = false, cancelled_reason = null
  when not matched then insert (id, renter_id, vehicle_id, vendor_id, pickup_at, return_at, pickup_address,
    return_address, days_count, daily_rate_snapshot, rental_subtotal, cdw_amount, service_fee, total_amount, status, created_at)
  values (s.id, s.renter_id, s.vehicle_id, s.vendor_id, s.pickup, s.due, s.pickup_address, s.pickup_address,
    s.days, s.daily_rate, s.subtotal, s.cdw, 0, s.subtotal + s.cdw, s.status, s.reserved);

  merge into public.payments p using (
    select s.*, b.renter_id, b.vendor_id, b.total_amount as amount, b.created_at,
      case when s.status = 'paid' then b.created_at + interval '5 minutes' end as paid_at,
      case when s.status = 'paid' then round(b.total_amount * 0.10, 2) else 0 end as commission
    from (values
      ('22222222-2222-4222-8222-222222222601'::uuid, b_vios,     'gcash', 'paid'),
      ('22222222-2222-4222-8222-222222222602'::uuid, b_fortuner, 'maya',  'paid'),
      ('22222222-2222-4222-8222-222222222603'::uuid, b_xpander,  'card',  'paid'),
      ('22222222-2222-4222-8222-222222222604'::uuid, b_brv,      'qrph',  'paid'),
      ('22222222-2222-4222-8222-222222222605'::uuid, b_hiace,    'gcash', 'pending')
    ) as s(id, booking_id, method, status)
    join public.bookings b on b.id = s.booking_id
  ) s on p.id = s.id
  when matched then update set booking_id = s.booking_id, renter_id = s.renter_id, vendor_id = s.vendor_id,
    method = s.method, status = s.status, amount = s.amount, paid_at = s.paid_at, refunded_at = null,
    platform_commission = s.commission, vendor_net = case when s.status = 'paid' then s.amount - s.commission else 0 end,
    created_at = s.created_at
  when not matched then insert (id, booking_id, renter_id, vendor_id, method, status, amount, paid_at,
    platform_commission, vendor_net, created_at)
  values (s.id, s.booking_id, s.renter_id, s.vendor_id, s.method, s.status, s.amount, s.paid_at, s.commission,
    case when s.status = 'paid' then s.amount - s.commission else 0 end, s.created_at);

  insert into public.booking_extensions (id, booking_id, renter_id, previous_return_at, requested_return_at,
    extra_days, additional_amount, status, created_at)
  select '22222222-2222-4222-8222-222222222701', id, renter_id, return_at, return_at + interval '24 hours', 1, daily_rate_snapshot,
    'pending', run_at - interval '1 hour' from public.bookings where id = b_xpander
  on conflict (id) do update set previous_return_at = excluded.previous_return_at, requested_return_at = excluded.requested_return_at,
    extra_days = excluded.extra_days, additional_amount = excluded.additional_amount, status = 'pending', reviewed_at = null,
    created_at = excluded.created_at;

  insert into public.reviews (id, booking_id, renter_id, vehicle_id, vendor_id, rating, comment, created_at)
  select r.id, b.id, b.renter_id, b.vehicle_id, b.vendor_id, r.rating, r.comment, b.return_at + interval '2 hours'
  from (values
    ('22222222-2222-4222-8222-222222222711'::uuid, b_vios, 5, 'The Vios was easy to park in IT Park. Pickup took just a few minutes.'),
    ('22222222-2222-4222-8222-222222222712'::uuid, b_brv,  4, 'Plenty of room for the family. The team was easy to reach at Fuente Circle.')
  ) as r(id, booking_id, rating, comment) join public.bookings b on b.id = r.booking_id
  on conflict (id) do update set rating = excluded.rating, comment = excluded.comment, created_at = excluded.created_at;

  update public.vehicles v set rating_avg = r.mean_rating, review_count = r.reviews
  from (select vehicle_id, round(avg(rating), 2) as mean_rating, count(*) as reviews
    from public.reviews where vehicle_id in (vios, brv) group by vehicle_id) r where v.id = r.vehicle_id;

  merge into public.incident_reports i using (values
    ('22222222-2222-4222-8222-222222222801'::uuid, u_vendor, vios, cebu, b_vios, 'car_update', 'resolved',
      'Vios inspection complete', 'The return inspection at IT Park is complete. No repairs were needed.', run_at - interval '8 days'),
    ('22222222-2222-4222-8222-222222222802'::uuid, u_mactan, ranger, mactan, null, 'damaged_vehicle', 'investigating',
      'Ranger bumper damage', 'We found a dent in the rear bumper during inspection. The Ranger is at the workshop.', run_at - interval '1 day'),
    ('22222222-2222-4222-8222-222222222803'::uuid, u_mactan, brv, mactan, b_brv, 'late_return', 'open',
      'BR-V return time disputed', 'The BR-V arrived 45 minutes after the agreed return. Please review the handover time.', run_at - interval '4 days' + interval '1 hour')
  ) as s(id, reporter, vehicle_id, vendor_id, booking_id, kind, status, title, details, created_at) on i.id = s.id
  when matched then update set report_type = s.kind, status = s.status, title = s.title, details = s.details, created_at = s.created_at
  when not matched then insert (id, reported_by, vehicle_id, vendor_id, booking_id, report_type, status, title, details, created_at)
  values (s.id, s.reporter, s.vehicle_id, s.vendor_id, s.booking_id, s.kind, s.status, s.title, s.details, s.created_at);

  insert into public.conversations (id, booking_id, renter_id, vendor_id, created_at)
  values (chat_fortuner, b_fortuner, u_renter, cebu, run_at - interval '2 days'),
         (chat_xpander, b_xpander, u_juan, cebu, run_at - interval '1 day')
  on conflict (id) do update set created_at = excluded.created_at;

  insert into public.messages (id, conversation_id, sender_id, body, is_read, created_at) values
    ('22222222-2222-4222-8222-222222222911', chat_fortuner, u_renter, 'Where should I meet you at Ayala Center for the Fortuner?', true, run_at - interval '3 hours'),
    ('22222222-2222-4222-8222-222222222912', chat_fortuner, u_vendor, 'Meet us at the main entrance on Cardinal Rosales Avenue. I will text when the car arrives.', false, run_at - interval '2 hours'),
    ('22222222-2222-4222-8222-222222222913', chat_xpander, u_juan, 'Could I keep the Xpander for one more day? I sent an extension request.', true, run_at - interval '55 minutes'),
    ('22222222-2222-4222-8222-222222222914', chat_xpander, u_vendor, 'Thanks, Juan. I will check the next pickup and reply to your request this afternoon.', false, run_at - interval '40 minutes')
  on conflict (id) do update set body = excluded.body, is_read = excluded.is_read, created_at = excluded.created_at;

  update public.conversations c set last_message_text = m.body, last_message_at = m.created_at
  from (select distinct on (conversation_id) conversation_id, body, created_at from public.messages
    where conversation_id in (chat_fortuner, chat_xpander) order by conversation_id, created_at desc, id desc) m
  where c.id = m.conversation_id;

  insert into public.notifications (id, user_id, booking_id, category, icon_type, title, body, is_read, created_at) values
    ('22222222-2222-4222-8222-222222222921', u_renter, b_fortuner, 'reservation', 'calendar', 'Fortuner booking confirmed', 'Your Ayala Center pickup is confirmed.', false, run_at - interval '2 days' + interval '5 minutes'),
    ('22222222-2222-4222-8222-222222222922', u_renter, b_vios, 'payment', 'wallet', 'Vios payment received', 'Your GCash receipt is available in Transactions.', true, run_at - interval '12 days' + interval '5 minutes'),
    ('22222222-2222-4222-8222-222222222923', u_vendor, b_hiace, 'reservation', 'calendar', 'New Hiace reservation', 'Juan requested the Hiace for pickup at Mactan-Cebu Airport.', false, run_at - interval '2 days'),
    ('22222222-2222-4222-8222-222222222924', u_vendor, b_xpander, 'schedule', 'calendar', 'Extension requested', 'Juan requested one additional day for the Xpander.', false, run_at - interval '1 hour'),
    ('22222222-2222-4222-8222-222222222925', u_admin, null, 'system', 'info', 'Business permit awaiting review', 'Lahug Premier Cars submitted a business permit.', false, run_at - interval '4 hours'),
    ('22222222-2222-4222-8222-222222222926', u_admin, null, 'system', 'info', 'Renter documents awaiting review', 'Kevin Ramos submitted two identity documents.', false, run_at - interval '2 hours')
  on conflict (id) do update set title = excluded.title, body = excluded.body, is_read = excluded.is_read, created_at = excluded.created_at;

  insert into public.activity_logs (id, actor_id, event_type, title, subtitle, created_at) values
    ('22222222-2222-4222-8222-222222222931', u_renter, 'payment_paid', 'Vios rental paid', 'GCash payment received by Cebu Rent-A-Car.', run_at - interval '12 days' + interval '5 minutes'),
    ('22222222-2222-4222-8222-222222222932', u_vendor, 'booking_confirmed', 'Fortuner booking confirmed', 'Pickup arranged at Ayala Center Cebu.', run_at - interval '2 days' + interval '5 minutes'),
    ('22222222-2222-4222-8222-222222222933', u_mactan, 'incident_reported', 'Ranger damage reported', 'Rear bumper inspection in progress.', run_at - interval '1 day'),
    ('22222222-2222-4222-8222-222222222934', u_lahug, 'verification_submitted', 'Business permit submitted', 'Lahug Premier Cars is awaiting review.', run_at - interval '4 hours'),
    ('22222222-2222-4222-8222-222222222935', u_juan, 'booking_extension_requested', 'Xpander extension requested', 'One additional rental day requested.', run_at - interval '1 hour')
  on conflict (id) do update set event_type = excluded.event_type, title = excluded.title,
    subtitle = excluded.subtitle, created_at = excluded.created_at;
end $$;
