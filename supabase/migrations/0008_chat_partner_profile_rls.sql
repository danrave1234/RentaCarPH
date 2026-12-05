-- Allow vendors to view renter profiles for any conversation they participate in
-- (including pre-booking enquiries), not only confirmed/existing bookings.

create index if not exists idx_conversations_vendor_renter
  on public.conversations (vendor_id, renter_id);

drop policy if exists profiles_select_self_admin_or_booking_party on public.profiles;

create policy profiles_select_self_admin_or_booking_party
  on public.profiles
  for select
  to authenticated
  using (
    id = (select auth.uid())
    or (select private.current_user_role()) = 'admin'
    or exists (
      select 1
      from public.bookings b
      where b.renter_id = profiles.id
        and b.vendor_id = (select private.current_vendor_id())
    )
    or exists (
      select 1
      from public.conversations c
      where c.renter_id = profiles.id
        and c.vendor_id = (select private.current_vendor_id())
    )
    or exists (
      select 1
      from public.vendors v
      where v.owner_user_id = profiles.id
    )
  );
