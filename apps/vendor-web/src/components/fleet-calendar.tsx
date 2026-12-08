"use client";

import { useState } from "react";
import { IconCalendarPlus as CalendarPlus, IconChevronLeft as ChevronLeft, IconChevronRight as ChevronRight } from "@tabler/icons-react";
import { getFleetBookings, getVehicleBlackouts, vehicleName, type Vehicle } from "@/lib/queries";
import { formatCebuTime } from "@/lib/cebu-time";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Field, Modal, useAction } from "./ui";

const dayMs = 86_400_000;
const cebuOffset = 8 * 3_600_000;
const dateFormat = new Intl.DateTimeFormat("en-PH", { timeZone: "Asia/Manila", month: "short", day: "numeric" });
const weekdayFormat = new Intl.DateTimeFormat("en-PH", { timeZone: "Asia/Manila", weekday: "short" });
const today = () => Math.floor((Date.now() + cebuOffset) / dayMs) * dayMs - cebuOffset;
const presets = ["Preventive maintenance / Oil change", "LTO renewal", "Offline walk-in booking"];
const overlaps = (start: string, end: string, day: number) =>
  Date.parse(start) < day + dayMs && Date.parse(end) > day;
const dateInput = (day: number) => new Date(day + cebuOffset).toISOString().slice(0, 10);

export function BlockDates({ vehicles, vehicleId, startDay, close }: {
  vehicles: Vehicle[]; vehicleId: string; startDay?: number; close: () => void;
}) {
  const { vendor, user } = useAccount();
  const { refresh } = useLive();
  const { busy, error, run } = useAction();
  const [selected, setSelected] = useState(vehicleId || vehicles[0]?.id || "");
  const [start, setStart] = useState(() => dateInput(startDay ?? today()) + "T09:00");
  const [end, setEnd] = useState(() => dateInput(startDay ?? today()) + "T17:00");
  const [reason, setReason] = useState(presets[0]);
  async function save() {
    const startAt = new Date(start + "+08:00");
    const endAt = new Date(end + "+08:00");
    if (!(endAt > startAt)) throw new Error("End must be after the start.");
    if (!reason.trim()) throw new Error("Enter a reason for the block.");
    const { error } = await supabase.from("vehicle_blackouts").insert({
      vendor_id: vendor.id, vehicle_id: selected, start_at: startAt.toISOString(),
      end_at: endAt.toISOString(), reason: reason.trim(), created_by: user.id,
    });
    if (error) throw error;
    refresh("vehicle_blackouts");
    close();
  }
  return (
    <Modal title="Block Dates / Maintenance" onClose={close} busy={busy}>
      <form className="form-stack" onSubmit={(e) => { e.preventDefault(); void run(save); }}>
        <fieldset className="form-grid" disabled={busy}>
          <Field wide label="Vehicle">
            <select required value={selected} onChange={(e) => setSelected(e.target.value)}>
              {vehicles.map((vehicle) => <option key={vehicle.id} value={vehicle.id}>{vehicleName(vehicle)} · {vehicle.plate_number}</option>)}
            </select>
          </Field>
          <Field label="Start (Cebu time)"><input type="datetime-local" required value={start} onChange={(e) => setStart(e.target.value)} /></Field>
          <Field label="End (Cebu time)"><input type="datetime-local" required value={end} onChange={(e) => setEnd(e.target.value)} /></Field>
          <Field wide label="Reason">
            <input required maxLength={200} list="blackout-reasons" value={reason} onChange={(e) => setReason(e.target.value)} />
            <datalist id="blackout-reasons">{presets.map((preset) => <option key={preset} value={preset} />)}</datalist>
          </Field>
        </fieldset>
        {error && <Alert>{error}</Alert>}
        <div className="actions modal-actions">
          <button type="button" className="btn" disabled={busy} onClick={close}>Cancel</button>
          <button className="btn primary" disabled={busy || !selected}>{busy ? "Saving…" : "Block dates"}</button>
        </div>
      </form>
    </Modal>
  );
}

const legend = [
  ["booked", "Confirmed / ongoing"],
  ["pending", "Pending holds"],
  ["blackout", "Maintenance blackouts"],
  ["open", "Open"],
] as const;

export function FleetCalendar({ vehicles, block }: {
  vehicles: Vehicle[]; block: (vehicleId: string, day?: number) => void;
}) {
  const { vendor } = useAccount();
  const { refresh } = useLive();
  const bookings = useRows(getFleetBookings, vendor.id, "bookings");
  const blackouts = useRows(getVehicleBlackouts, vendor.id, "vehicle_blackouts");
  const [start, setStart] = useState(today);
  const days = Array.from({ length: 14 }, (_, index) => start + index * dayMs);
  const pendingCutoff = Date.now() - 30 * 60_000;
  const { busy, error, run } = useAction();
  async function remove(id: string) {
    const { error } = await supabase.from("vehicle_blackouts").delete()
      .eq("id", id).eq("vendor_id", vendor.id).select("id").single();
    if (error) throw error;
    refresh("vehicle_blackouts");
  }

  return (
    <>
      <section className="card card-pad page-stack">
        <div className="page-heading">
          <div>
            <h2>Fleet schedule</h2>
            <p>{dateFormat.formatRange(start, days[13])} · Cebu time</p>
          </div>
          <button className="btn primary" disabled={!vehicles.length} onClick={() => block("", Math.max(today(), start))}>
            <CalendarPlus size={16} /> Block Dates
          </button>
        </div>
        <div className="actions">
          <button className="btn" onClick={() => setStart(start - 14 * dayMs)}><ChevronLeft size={16} /> Previous 2 weeks</button>
          <button className="btn" onClick={() => setStart(today())}>Today</button>
          <button className="btn" onClick={() => setStart(start + 14 * dayMs)}>Next 2 weeks <ChevronRight size={16} /></button>
        </div>
        <ul className="fleet-legend" aria-label="Schedule legend">
          {legend.map(([kind, label]) => <li key={kind} className={"schedule-state " + kind}>{label}</li>)}
        </ul>
        <DataView resource={bookings} skeleton={<p className="muted">Loading bookings…</p>}>
          {(bookingRows) => <DataView resource={blackouts} skeleton={<p className="muted">Loading date blocks…</p>}>
            {(blackoutRows) => vehicles.length ? (
              <div className="fleet-timeline" role="region" aria-label="Scrollable 14-day fleet schedule" tabIndex={0}>
                <table>
                  <thead><tr><th scope="col">Vehicle</th>{days.map((day) => (
                    <th key={day} scope="col" className={day === today() ? "schedule-today" : undefined}>
                      {weekdayFormat.format(day)}<br />{dateFormat.format(day)}
                    </th>
                  ))}</tr></thead>
                  <tbody>{vehicles.map((vehicle) => {
                    const rentals = bookingRows.filter((row) => row.vehicle_id === vehicle.id &&
                      (row.status !== "pending" || Date.parse(row.created_at) >= pendingCutoff));
                    const blocks = blackoutRows.filter((row) => row.vehicle_id === vehicle.id);
                    return (
                      <tr key={vehicle.id}>
                        <th scope="row">{vehicleName(vehicle)}<small>{vehicle.plate_number}</small></th>
                        {days.map((day) => {
                          const dailyRentals = rentals.filter((row) => overlaps(row.pickup_at, row.return_at, day));
                          const dailyBlocks = blocks.filter((row) => overlaps(row.start_at, row.end_at, day));
                          return <td key={day}>
                            {dailyRentals.map((row) => <a key={row.id}
                              className={"schedule-state " + (row.status === "pending" ? "pending" : "booked")}
                              href={`/reservations?booking=${row.id}`}
                              title={`${row.status} · ${formatCebuTime(row.pickup_at)} to ${formatCebuTime(row.return_at)}`}>
                              {row.booking_ref}
                            </a>)}
                            {dailyBlocks.map((row) => <span key={row.id} className="schedule-state blackout"
                              title={`${row.reason} · ${formatCebuTime(row.start_at)} to ${formatCebuTime(row.end_at)}`}>Blocked</span>)}
                            {!dailyRentals.length && !dailyBlocks.length && <button className="schedule-state open"
                              aria-label={`Block ${vehicle.plate_number} on ${dateFormat.format(day)}`}
                              onClick={() => block(vehicle.id, day)}>Open</button>}
                          </td>;
                        })}
                      </tr>
                    );
                  })}</tbody>
                </table>
              </div>
            ) : <Empty title="Add vehicles to see their schedule" />}
          </DataView>}
        </DataView>
      </section>
      <section className="card card-pad page-stack">
        <h2>Upcoming blackouts</h2>
        {error && <Alert>{error}</Alert>}
        <DataView resource={blackouts} skeleton={<p className="muted">Loading date blocks…</p>}>
          {(rows) => {
            const upcoming = rows.filter((row) => Date.parse(row.end_at) > Date.now());
            return upcoming.length ? <ul className="blackout-list">{upcoming.map((row) => {
              const vehicle = vehicles.find((v) => v.id === row.vehicle_id);
              return <li key={row.id}>
                <div><strong>{vehicleName(vehicle)}{vehicle && " · " + vehicle.plate_number}</strong>
                  <p>{row.reason}</p><small>{formatCebuTime(row.start_at)} to {formatCebuTime(row.end_at)} PHT</small></div>
                <button className="btn danger" disabled={busy} onClick={() => void run(() => remove(row.id))}>Remove block</button>
              </li>;
            })}</ul> : <Empty title="No upcoming blackouts" />;
          }}
        </DataView>
      </section>
    </>
  );
}
