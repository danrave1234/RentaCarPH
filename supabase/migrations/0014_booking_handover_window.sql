begin;

create or replace function private.guard_booking_handover()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.status = old.status then return new; end if;
  if old.status in ('completed','cancelled') and auth.uid() is not null then
    raise exception 'This booking is already closed.';
  end if;
  if new.status = 'ongoing' then
    if old.status <> 'confirmed' then raise exception 'Confirm the booking before pickup.'; end if;
    if now() < old.pickup_at or now() < new.pickup_at then
      raise exception 'Pickup cannot start before the scheduled pickup time.';
    end if;
    if now() >= old.return_at or now() >= new.return_at then
      raise exception 'The pickup window has ended.';
    end if;
  elsif new.status = 'completed' then
    if old.status <> 'ongoing' or now() < old.pickup_at or now() < new.pickup_at then
      raise exception 'A valid pickup is required before return.';
    end if;
  end if;
  return new;
end;
$$;
create trigger guard_booking_handover before update of status on public.bookings
for each row execute function private.guard_booking_handover();

create or replace function public.verify_booking_handover_code(p_booking_id uuid, p_code text, p_mark_ongoing boolean default false)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  b public.bookings%rowtype;
  code text := upper(trim(coalesce(p_code,'')));
  matched boolean;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select * into strict b from public.bookings where id = p_booking_id for update;
  if private.current_user_role() is distinct from 'admin'
    and b.vendor_id is distinct from private.current_vendor_id() then
    raise exception 'Unauthorized';
  end if;
  matched := b.status = 'confirmed' and now() >= b.pickup_at and now() < b.return_at
    and coalesce(b.handover_code,'') <> ''
    and code in (upper(b.handover_code), upper('RENTACARPH:' || b.id || ':' || b.handover_code));
  if matched and p_mark_ongoing then
    update public.bookings set status = 'ongoing' where id = b.id returning * into b;
    update public.vehicles set status = 'on_rental' where id = b.vehicle_id;
    insert into public.notifications (user_id, category, icon_type, title, body, booking_id)
    select b.renter_id, 'reservation', 'car', 'Vehicle Handover Verified',
      'Your pickup pass for ' || brand || ' ' || model || ' (' || b.booking_ref || ') has been verified. Enjoy your Cebu drive!', b.id
    from public.vehicles where id = b.vehicle_id;
  end if;
  return jsonb_build_object('verified', matched, 'booking_id', b.id, 'booking_ref', b.booking_ref, 'status', b.status);
end;
$$;
commit;
