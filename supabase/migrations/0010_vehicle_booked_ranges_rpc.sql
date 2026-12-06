-- Privacy-safe RPC returning active booked date windows for a single vehicle
-- so renters can see unavailable/booked dates in the booking calendar without exposing renter PII.

create or replace function public.get_vehicle_booked_ranges(p_vehicle_id uuid)
returns table (
  pickup_at timestamptz,
  return_at timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select b.pickup_at, b.return_at
  from public.bookings b
  where b.vehicle_id = p_vehicle_id
    and b.status in ('pending_payment', 'confirmed', 'ongoing')
    and b.return_at >= now() - interval '1 day'
  order by b.pickup_at asc;
$$;

grant execute on function public.get_vehicle_booked_ranges(uuid) to authenticated, anon;
