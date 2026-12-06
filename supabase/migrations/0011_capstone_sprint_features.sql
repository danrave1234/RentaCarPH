-- Migration 0011: Capstone Sprint Features (Items 1-8)
-- Applied live to Supabase project pigfgxrnmgaxmdbjiazh
-- Covers: renter_cancel_booking, 30-min pending auto-expiry (pg_cron),
-- conversations.inquired_vehicle_id, bookings.handover_code + verify_booking_handover_code,
-- booking_handovers, vehicle_blackouts, favorite_vehicles, push_subscriptions,
-- reviews.vendor_reply + vendor_reply_to_review, chat-attachments & handover-photos buckets,
-- message/handover notification triggers, and updated availability RPCs.

-- 1. Columns & Foreign Keys
alter table public.conversations
  add column if not exists inquired_vehicle_id uuid references public.vehicles(id) on delete set null;
create index if not exists idx_conversations_inquired_vehicle_id
  on public.conversations(inquired_vehicle_id);

alter table public.bookings
  add column if not exists handover_code text;
update public.bookings
  set handover_code = upper(substr(md5(id::text || created_at::text), 1, 8))
  where handover_code is null or handover_code = '';
alter table public.bookings
  alter column handover_code set default upper(substr(md5(gen_random_uuid()::text), 1, 8)),
  alter column handover_code set not null;

alter table public.reviews
  add column if not exists vendor_reply text,
  add column if not exists vendor_replied_at timestamptz;

-- 2. New Tables & RLS
create table if not exists public.booking_handovers (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  stage text not null check (stage in ('pickup', 'return')),
  recorded_by uuid not null references public.profiles(id),
  recorded_role text not null check (recorded_role in ('vendor', 'renter', 'admin')),
  fuel_level text not null check (fuel_level in ('Empty', '1/4', '1/2', '3/4', 'Full')),
  odometer_km integer not null check (odometer_km >= 0),
  photo_urls text[] not null default '{}',
  condition_notes text,
  acknowledged_by_renter boolean not null default false,
  acknowledged_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (booking_id, stage)
);
create index if not exists idx_booking_handovers_booking_id on public.booking_handovers(booking_id);
create index if not exists idx_booking_handovers_recorded_by on public.booking_handovers(recorded_by);
drop trigger if exists set_booking_handovers_updated_at on public.booking_handovers;
create trigger set_booking_handovers_updated_at
  before update on public.booking_handovers
  for each row execute function public.set_updated_at();
alter table public.booking_handovers enable row level security;
revoke all on public.booking_handovers from anon;
grant select, insert, update, delete on public.booking_handovers to authenticated;

drop policy if exists handovers_select_parties_or_admin on public.booking_handovers;
create policy handovers_select_parties_or_admin on public.booking_handovers
  for select to authenticated
  using (
    (select private.current_user_role()) = 'admin'
    or exists (
      select 1 from public.bookings b
      where b.id = booking_handovers.booking_id
        and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()))
    )
  );
drop policy if exists handovers_insert_parties_or_admin on public.booking_handovers;
create policy handovers_insert_parties_or_admin on public.booking_handovers
  for insert to authenticated
  with check (
    recorded_by = (select auth.uid())
    and (
      (select private.current_user_role()) = 'admin'
      or exists (
        select 1 from public.bookings b
        where b.id = booking_handovers.booking_id
          and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()))
      )
    )
  );
drop policy if exists handovers_update_parties_or_admin on public.booking_handovers;
create policy handovers_update_parties_or_admin on public.booking_handovers
  for update to authenticated
  using (
    (select private.current_user_role()) = 'admin'
    or exists (
      select 1 from public.bookings b
      where b.id = booking_handovers.booking_id
        and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()))
    )
  )
  with check (
    (select private.current_user_role()) = 'admin'
    or exists (
      select 1 from public.bookings b
      where b.id = booking_handovers.booking_id
        and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()))
    )
  );
drop policy if exists handovers_delete_admin on public.booking_handovers;
create policy handovers_delete_admin on public.booking_handovers
  for delete to authenticated
  using ((select private.current_user_role()) = 'admin');

create table if not exists public.vehicle_blackouts (
  id uuid primary key default gen_random_uuid(),
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  vendor_id uuid not null references public.vendors(id) on delete cascade,
  start_at timestamptz not null,
  end_at timestamptz not null,
  reason text not null default 'Scheduled maintenance',
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  check (end_at > start_at)
);
create index if not exists idx_vehicle_blackouts_vehicle_range on public.vehicle_blackouts(vehicle_id, start_at, end_at);
create index if not exists idx_vehicle_blackouts_vendor_id on public.vehicle_blackouts(vendor_id);
create index if not exists idx_vehicle_blackouts_created_by on public.vehicle_blackouts(created_by);
alter table public.vehicle_blackouts enable row level security;
revoke all on public.vehicle_blackouts from anon;
grant select, insert, update, delete on public.vehicle_blackouts to authenticated;
drop policy if exists blackouts_select_vendor_or_admin on public.vehicle_blackouts;
create policy blackouts_select_vendor_or_admin on public.vehicle_blackouts
  for select to authenticated
  using (vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin');
drop policy if exists blackouts_insert_vendor_or_admin on public.vehicle_blackouts;
create policy blackouts_insert_vendor_or_admin on public.vehicle_blackouts
  for insert to authenticated
  with check (vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin');
drop policy if exists blackouts_update_vendor_or_admin on public.vehicle_blackouts;
create policy blackouts_update_vendor_or_admin on public.vehicle_blackouts
  for update to authenticated
  using (vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin')
  with check (vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin');
drop policy if exists blackouts_delete_vendor_or_admin on public.vehicle_blackouts;
create policy blackouts_delete_vendor_or_admin on public.vehicle_blackouts
  for delete to authenticated
  using (vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin');

create table if not exists public.favorite_vehicles (
  user_id uuid not null references public.profiles(id) on delete cascade,
  vehicle_id uuid not null references public.vehicles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, vehicle_id)
);
create index if not exists idx_favorite_vehicles_vehicle_id on public.favorite_vehicles(vehicle_id);
alter table public.favorite_vehicles enable row level security;
revoke all on public.favorite_vehicles from anon;
grant select, insert, delete on public.favorite_vehicles to authenticated;
drop policy if exists favorites_select_owner on public.favorite_vehicles;
create policy favorites_select_owner on public.favorite_vehicles
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists favorites_insert_owner on public.favorite_vehicles;
create policy favorites_insert_owner on public.favorite_vehicles
  for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists favorites_delete_owner on public.favorite_vehicles;
create policy favorites_delete_owner on public.favorite_vehicles
  for delete to authenticated using (user_id = (select auth.uid()));

create table if not exists public.push_subscriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  platform text not null check (platform in ('android_fcm', 'android_bg', 'web_push')),
  endpoint text not null,
  p256dh text,
  auth_secret text,
  user_agent text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, endpoint)
);
create index if not exists idx_push_subscriptions_user_id on public.push_subscriptions(user_id);
drop trigger if exists set_push_subscriptions_updated_at on public.push_subscriptions;
create trigger set_push_subscriptions_updated_at
  before update on public.push_subscriptions
  for each row execute function public.set_updated_at();
alter table public.push_subscriptions enable row level security;
revoke all on public.push_subscriptions from anon;
grant select, insert, update, delete on public.push_subscriptions to authenticated;
drop policy if exists push_subs_select_owner on public.push_subscriptions;
create policy push_subs_select_owner on public.push_subscriptions
  for select to authenticated using (user_id = (select auth.uid()));
drop policy if exists push_subs_insert_owner on public.push_subscriptions;
create policy push_subs_insert_owner on public.push_subscriptions
  for insert to authenticated with check (user_id = (select auth.uid()));
drop policy if exists push_subs_update_owner on public.push_subscriptions;
create policy push_subs_update_owner on public.push_subscriptions
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
drop policy if exists push_subs_delete_owner on public.push_subscriptions;
create policy push_subs_delete_owner on public.push_subscriptions
  for delete to authenticated using (user_id = (select auth.uid()));

-- 3. Storage Buckets & Policies
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('chat-attachments', 'chat-attachments', false, 10485760, array['image/jpeg','image/png','image/webp','application/pdf']),
  ('handover-photos', 'handover-photos', false, 10485760, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists chat_attachments_insert_party on storage.objects;
create policy chat_attachments_insert_party on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'chat-attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.conversations c
      where c.id::text = (storage.foldername(name))[2]
        and (c.renter_id = (select auth.uid()) or c.vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin')
    )
  );
drop policy if exists chat_attachments_update_party on storage.objects;
create policy chat_attachments_update_party on storage.objects
  for update to authenticated
  using (bucket_id = 'chat-attachments' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'chat-attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists chat_attachments_select_party on storage.objects;
create policy chat_attachments_select_party on storage.objects
  for select to authenticated
  using (
    bucket_id = 'chat-attachments'
    and (
      (select private.current_user_role()) = 'admin'
      or exists (
        select 1 from public.conversations c
        where c.id::text = (storage.foldername(name))[2]
          and (c.renter_id = (select auth.uid()) or c.vendor_id = (select private.current_vendor_id()))
      )
    )
  );

drop policy if exists handover_photos_insert_party on storage.objects;
create policy handover_photos_insert_party on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'handover-photos'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and exists (
      select 1 from public.bookings b
      where b.id::text = (storage.foldername(name))[2]
        and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()) or (select private.current_user_role()) = 'admin')
    )
  );
drop policy if exists handover_photos_update_party on storage.objects;
create policy handover_photos_update_party on storage.objects
  for update to authenticated
  using (bucket_id = 'handover-photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'handover-photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists handover_photos_select_party on storage.objects;
create policy handover_photos_select_party on storage.objects
  for select to authenticated
  using (
    bucket_id = 'handover-photos'
    and (
      (select private.current_user_role()) = 'admin'
      or exists (
        select 1 from public.bookings b
        where b.id::text = (storage.foldername(name))[2]
          and (b.renter_id = (select auth.uid()) or b.vendor_id = (select private.current_vendor_id()))
      )
    )
  );

-- 4. RPCs, Triggers & pg_cron
create or replace function private.expire_stale_pending_bookings()
returns integer
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_expired record;
  v_count integer := 0;
begin
  for v_expired in
    update public.bookings b
       set status = 'cancelled',
           cancelled_reason = 'Payment window expired (30 minutes).'
     where b.status = 'pending'
       and b.created_at < now() - interval '30 minutes'
    returning b.id, b.booking_ref, b.renter_id
  loop
    v_count := v_count + 1;
    update public.payments set status = 'failed' where booking_id = v_expired.id and status = 'pending';
    insert into public.notifications (user_id, category, icon_type, title, body, booking_id)
    values (
      v_expired.renter_id,
      'reservation',
      'bell',
      'Pending Booking Expired',
      'Booking ' || v_expired.booking_ref || ' expired after 30 minutes without payment and the dates have been released.',
      v_expired.id
    );
  end loop;
  return v_count;
end;
$$;

create or replace function public.renter_cancel_booking(p_booking_id uuid, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_booking public.bookings%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_vendor public.vendors%rowtype;
  v_reason text := coalesce(nullif(trim(p_reason), ''), 'Cancelled by renter');
  v_was_paid boolean := false;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found then raise exception 'Booking not found'; end if;
  if v_booking.renter_id <> v_uid then raise exception 'Unauthorized: booking belongs to another renter'; end if;
  if v_booking.status = 'cancelled' then
    return jsonb_build_object('ok', true, 'booking_id', v_booking.id, 'status', 'cancelled', 'refund_requested', false);
  end if;
  if v_booking.status not in ('pending', 'confirmed') then
    raise exception 'Only pending or upcoming confirmed bookings can be cancelled.';
  end if;
  if v_booking.status = 'confirmed' and v_booking.pickup_at <= now() then
    raise exception 'This booking has already reached its pickup time. Please contact the vendor.';
  end if;
  select * into v_vehicle from public.vehicles where id = v_booking.vehicle_id;
  select * into v_vendor from public.vendors where id = v_booking.vendor_id;
  update public.bookings set status = 'cancelled', cancelled_reason = v_reason where id = p_booking_id returning * into v_booking;
  update public.payments set status = 'failed' where booking_id = p_booking_id and status = 'pending';
  update public.payments
     set metadata = coalesce(metadata, '{}'::jsonb) || jsonb_build_object('refund_requested', true, 'cancelled_by_renter_at', now(), 'cancelled_reason', v_reason)
   where booking_id = p_booking_id and status = 'paid';
  get diagnostics v_was_paid = row_count;
  insert into public.notifications (user_id, category, icon_type, title, body, booking_id)
  values (
    v_vendor.owner_user_id, 'reservation', 'bell',
    case when v_was_paid then 'Renter Cancelled Paid Booking' else 'Booking Cancelled by Renter' end,
    'Booking ' || v_booking.booking_ref || ' for ' || v_vehicle.brand || ' ' || v_vehicle.model || ' was cancelled. Reason: ' || v_reason,
    v_booking.id
  );
  insert into public.activity_logs (actor_id, event_type, title, subtitle)
  values (v_uid, 'booking_cancelled', 'Booking cancelled by renter.', 'Booking Ref. No. ' || v_booking.booking_ref || ' • ' || v_reason);
  return jsonb_build_object('ok', true, 'booking_id', v_booking.id, 'booking_ref', v_booking.booking_ref, 'status', v_booking.status, 'refund_requested', v_was_paid);
end;
$$;
revoke execute on function public.renter_cancel_booking(uuid, text) from public, anon;
grant execute on function public.renter_cancel_booking(uuid, text) to authenticated;

create or replace function public.verify_booking_handover_code(p_booking_id uuid, p_code text, p_mark_ongoing boolean default false)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_role text := (select private.current_user_role());
  v_vendor_id uuid := (select private.current_vendor_id());
  v_booking public.bookings%rowtype;
  v_vehicle public.vehicles%rowtype;
  v_clean text := upper(trim(coalesce(p_code, '')));
  v_extracted text;
  v_matched boolean;
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_booking from public.bookings where id = p_booking_id for update;
  if not found then raise exception 'Booking not found'; end if;
  if coalesce(v_role, '') <> 'admin' and v_booking.vendor_id <> v_vendor_id then raise exception 'Unauthorized'; end if;
  v_extracted := case when v_clean like 'RENTACARPH:%:%' then split_part(v_clean, ':', 3) else v_clean end;
  v_matched := (v_extracted <> '' and v_extracted = upper(v_booking.handover_code));
  if v_matched and p_mark_ongoing and v_booking.status = 'confirmed' then
    update public.bookings set status = 'ongoing' where id = p_booking_id returning * into v_booking;
    update public.vehicles set status = 'on_rental' where id = v_booking.vehicle_id;
    select * into v_vehicle from public.vehicles where id = v_booking.vehicle_id;
    insert into public.notifications (user_id, category, icon_type, title, body, booking_id)
    values (v_booking.renter_id, 'reservation', 'car', 'Vehicle Handover Verified',
      'Your pickup pass for ' || v_vehicle.brand || ' ' || v_vehicle.model || ' (' || v_booking.booking_ref || ') has been verified. Enjoy your Cebu drive!', v_booking.id);
  end if;
  return jsonb_build_object('verified', v_matched, 'booking_id', v_booking.id, 'booking_ref', v_booking.booking_ref, 'status', v_booking.status);
end;
$$;
revoke execute on function public.verify_booking_handover_code(uuid, text, boolean) from public, anon;
grant execute on function public.verify_booking_handover_code(uuid, text, boolean) to authenticated;

create or replace function public.vendor_reply_to_review(p_review_id uuid, p_reply text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_uid uuid := (select auth.uid());
  v_role text := (select private.current_user_role());
  v_vendor_id uuid := (select private.current_vendor_id());
  v_review public.reviews%rowtype;
  v_vendor_name text;
  v_reply text := nullif(trim(coalesce(p_reply, '')), '');
begin
  if v_uid is null then raise exception 'Authentication required'; end if;
  select * into v_review from public.reviews where id = p_review_id for update;
  if not found then raise exception 'Review not found'; end if;
  if coalesce(v_role, '') <> 'admin' and v_review.vendor_id <> v_vendor_id then raise exception 'Unauthorized'; end if;
  update public.reviews
     set vendor_reply = v_reply,
         vendor_replied_at = case when v_reply is null then null else now() end
   where id = p_review_id returning * into v_review;
  if v_reply is not null then
    select business_name into v_vendor_name from public.vendors where id = v_review.vendor_id;
    insert into public.notifications (user_id, category, icon_type, title, body, booking_id)
    values (v_review.renter_id, 'system', 'bell', 'Vendor Replied to Your Review',
      coalesce(v_vendor_name, 'Your rental partner') || ' replied to your vehicle review.', v_review.booking_id);
  end if;
  return jsonb_build_object('ok', true, 'review_id', v_review.id, 'vendor_reply', v_review.vendor_reply, 'vendor_replied_at', v_review.vendor_replied_at);
end;
$$;
revoke execute on function public.vendor_reply_to_review(uuid, text) from public, anon;
grant execute on function public.vendor_reply_to_review(uuid, text) to authenticated;

create or replace function public.get_vehicle_booked_ranges(p_vehicle_id uuid)
returns table(pickup_at timestamptz, return_at timestamptz)
language sql
stable
security definer
set search_path to ''
as $$
  select r.pickup_at, r.return_at
  from (
    select b.pickup_at, b.return_at
    from public.bookings b
    where b.vehicle_id = p_vehicle_id
      and (b.status in ('confirmed', 'ongoing') or (b.status = 'pending' and b.created_at >= now() - interval '30 minutes'))
      and b.return_at >= now() - interval '1 day'
    union all
    select bl.start_at as pickup_at, bl.end_at as return_at
    from public.vehicle_blackouts bl
    where bl.vehicle_id = p_vehicle_id
      and bl.end_at >= now() - interval '1 day'
  ) r
  order by r.pickup_at asc;
$$;
grant execute on function public.get_vehicle_booked_ranges(uuid) to anon, authenticated;

create extension if not exists pg_cron;
do $$
begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.unschedule(jobid) from cron.job where jobname = 'expire-stale-pending-bookings';
    perform cron.schedule('expire-stale-pending-bookings', '*/5 * * * *', 'select private.expire_stale_pending_bookings();');
  end if;
end;
$$;
