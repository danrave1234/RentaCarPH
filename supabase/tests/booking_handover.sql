begin;
-- Exercise the same trigger on isolated rows. Any unexpected outcome aborts the transaction.
create temporary table test_handover (status text, pickup_at timestamptz, return_at timestamptz) on commit drop;
create trigger test_guard before update of status on test_handover
for each row execute function private.guard_booking_handover();
do $$
begin
  insert into test_handover values ('confirmed', now()+interval '1 day', now()+interval '2 days');
  begin
    update test_handover set status='ongoing';
    raise exception 'Early pickup accepted' using errcode='23514';
  exception when raise_exception then
    if sqlerrm <> 'Pickup cannot start before the scheduled pickup time.' then raise; end if;
  end;
  update test_handover set pickup_at=now()-interval '2 days', return_at=now();
  begin
    update test_handover set status='ongoing';
    raise exception 'Expired pickup accepted' using errcode='23514';
  exception when raise_exception then
    if sqlerrm <> 'The pickup window has ended.' then raise; end if;
  end;
  update test_handover set pickup_at=now(), return_at=now()+interval '1 day';
  begin
    update test_handover set status='completed';
    raise exception 'Return without pickup accepted' using errcode='23514';
  exception when raise_exception then
    if sqlerrm <> 'A valid pickup is required before return.' then raise; end if;
  end;
  update test_handover set status='ongoing';
  update test_handover set status='completed';
end;
$$;
select status as valid_pickup_then_return from test_handover;
rollback;
