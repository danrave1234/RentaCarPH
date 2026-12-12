"use client";

import { Suspense, useEffect, useRef, useState } from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { IconRosetteDiscountCheck as BadgeCheck, IconChevronRight as ChevronRight, IconEye as Eye, IconPrinter as Printer, IconSearch as Search } from "@tabler/icons-react";
import {
  formatDateRange,
  formatDays,
  formatDateTimeShort,
  formatPHP,
  formatStatusLabel,
  RESERVATION_STATUSES,
  reservationFilterStatus,
} from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { type Booking, getBookingHandovers, getBookings, updateBookingStatus, vehicleName } from "@/lib/queries";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Field, Modal, Status, VehiclePhoto, useAction, TableSkeleton } from "./ui";
import { HandoverChecklist, PickupPass } from "./booking-handover";
import { RentalAgreement } from "./rental-agreement";

function useHandoverClock(bookings: Booking[]) {
  const [now, setNow] = useState(() => Date.now());
  let next = Infinity;
  for (const b of bookings) {
    if (b.status !== "confirmed" && b.status !== "ongoing") continue;
    for (const time of [Date.parse(b.pickup_at), Date.parse(b.return_at)]) {
      if (time > now) next = Math.min(next, time);
    }
  }
  useEffect(() => {
    const tick = () => setNow(Date.now());
    const timer = Number.isFinite(next)
      ? window.setTimeout(tick, Math.min(2147483647, Math.max(0, next - Date.now())))
      : undefined;
    window.addEventListener("focus", tick);
    return () => {
      clearTimeout(timer);
      window.removeEventListener("focus", tick);
    };
  }, [next, now]);
  return now;
}

function handoverBlock(b: Booking, now: number) {
  if (now < Date.parse(b.pickup_at)) return `Pickup opens ${formatDateTimeShort(b.pickup_at)} (Cebu time).`;
  if (b.status === "confirmed" && now >= Date.parse(b.return_at)) return "The pickup window has ended.";
  return "";
}

function useBookingStatusUpdate() {
  const { refresh } = useLive();
  return async (...args: Parameters<typeof updateBookingStatus>) => {
    await updateBookingStatus(...args);
    refresh("bookings", "vehicles", "notifications", "payments");
  };
}

export function ReservationDetail({
  booking: b,
  focusExtensions = false,
  onClose,
}: {
  booking: Booking;
  focusExtensions?: boolean;
  onClose: () => void;
}) {
  const extensionHeading = useRef<HTMLHeadingElement>(null);
  const blocked = handoverBlock(b, useHandoverClock([b]));
  useEffect(() => {
    if (focusExtensions) extensionHeading.current?.focus();
  }, [focusExtensions]);
  const { refresh } = useLive();
  const updateStatus = useBookingStatusUpdate();
  const { busy, error, run } = useAction();
  const [cancel, setCancel] = useState(false);
  const [reason, setReason] = useState("");
  const [printing, setPrinting] = useState(false);
  const handovers = useRows(getBookingHandovers, b.id, "booking_handovers");
  function change(status: string, dispatch?: boolean) {
    void run(async () => {
      await updateStatus(b.id, status, dispatch, status === "cancelled" ? reason.trim() : undefined);
      onClose();
    });
  }
  function review(id: string, approve: boolean) {
    void run(async () => {
      const { error } = await supabase.rpc("approve_booking_extension", {
        p_extension_id: id,
        p_approve: approve,
      });
      if (error) throw error;
      refresh("booking_extensions", "bookings", "payments", "notifications");
    });
  }
  const close = printing ? () => setPrinting(false) : onClose;
  return (
    <Modal title={printing ? "Print Rental Agreement" : "Reservation details"} onClose={close} busy={busy} wide={printing}>
      {printing && <div className="agreement-preview"><RentalAgreement booking={b} handovers={handovers.data} /></div>}
      <div className="detail-banner">
        <div>
          <span className="overline">Booking reference</span>
          <h3>{b.booking_ref}</h3>
        </div>
        <Status value={b.status} />
      </div>
      <div className="detail-grid">
        <section>
          <h3>Rental information</h3>
          <dl className="details">
            <dt>Vehicle</dt>
            <dd>{vehicleName(b.vehicle)}</dd>
            <dt>Pickup</dt>
            <dd>
              {formatDateTimeShort(b.pickup_at)}
              <small>{b.pickup_address}</small>
            </dd>
            <dt>Return</dt>
            <dd>
              {formatDateTimeShort(b.return_at)}
              <small>{b.return_address || b.pickup_address}</small>
            </dd>
            <dt>Duration</dt>
            <dd>{formatDays(b.days_count)}</dd>
          </dl>
        </section>
        <section>
          <h3>Renter contact</h3>
          <dl className="details">
            <dt>Name</dt>
            <dd>{b.renter?.full_name || "Unavailable"}</dd>
            <dt>Phone</dt>
            <dd>{b.renter?.phone || "—"}</dd>
            <dt>Email</dt>
            <dd>{b.renter?.email || "—"}</dd>
            <dt>KYC status</dt>
            <dd>{b.renter ? <Status value={b.renter.kyc_status} /> : "Unavailable"}</dd>
          </dl>
        </section>
      </div>
      <section className="breakdown">
        <h3>Payment breakdown</h3>
        <div>
          <span>Rental Subtotal</span>
          <b>{formatPHP(b.rental_subtotal, true)}</b>
        </div>
        <div>
          <span>CDW</span>
          <b>{formatPHP(b.cdw_amount, true)}</b>
        </div>
        {b.service_fee !== 0 && (
          <div>
            <span>Service fee</span>
            <b>{formatPHP(b.service_fee, true)}</b>
          </div>
        )}
        <div className="total">
          <span>Total</span>
          <strong>{formatPHP(b.total_amount, true)}</strong>
        </div>
      </section>
      {b.pending_extensions.length > 0 && (
        <section className="extensions">
          <h3 tabIndex={-1} ref={extensionHeading}>Rental extension requests</h3>
          {b.pending_extensions.map((row) => (
            <div key={row.id} className="extension">
              <div>
                <strong>Proposed return {formatDateTimeShort(row.requested_return_at)}</strong>
                <small>
                  {row.extra_days} extra {row.extra_days === 1 ? "day" : "days"} · Extension fee {formatPHP(row.additional_amount, true)}
                </small>
              </div>
              <div className="actions">
                <button className="btn" disabled={busy} onClick={() => review(row.id, false)}>
                  Decline extension
                </button>
                <button
                  className="btn primary"
                  disabled={busy}
                  onClick={() => review(row.id, true)}
                >
                  Approve extension
                </button>
              </div>
            </div>
          ))}
        </section>
      )}
      {b.driver_dispatched && b.status === "confirmed" && (
        <p className="success">Driver on the way</p>
      )}
      {b.cancelled_reason && <div><h3>Reason for cancellation</h3><p>{b.cancelled_reason}</p></div>}
      {blocked && ["confirmed", "ongoing"].includes(b.status) && <p role="status">{blocked}</p>}
      <PickupPass bookingId={b.id} confirmed={b.status === "confirmed" && !blocked} />
      <DataView resource={handovers} skeleton={<p className="muted">Loading handover inspections…</p>}>
        {(rows) => <HandoverChecklist bookingId={b.id} rows={rows} />}
      </DataView>
      {error && <Alert>{error}</Alert>}
      <div className="actions modal-actions">
        <button className="btn" onClick={() => setPrinting(true)}><Printer size={16} /> Print Rental Agreement</button>
        <Link className="btn" href={{ pathname: "/incidents", query: { vehicle: b.vehicle_id, booking: b.id } }}>
          Report incident
        </Link>
        {["pending", "confirmed"].includes(b.status) && !cancel && (
          <button className="btn danger" onClick={() => setCancel(true)} disabled={busy}>
            Cancel Booking
          </button>
        )}
        {b.status === "confirmed" && !b.driver_dispatched && (
          <button className="btn" onClick={() => change("confirmed", true)} disabled={busy}>
            Dispatch Driver (Driver on the Way)
          </button>
        )}
        {b.status === "confirmed" && (
          <button className="btn primary" onClick={() => change("ongoing")} disabled={busy || !!blocked}>
            Mark Ongoing (Picked Up)
          </button>
        )}
        {b.status === "ongoing" && (
          <button className="btn primary" onClick={() => change("completed")} disabled={busy || !!blocked}>
            Mark Completed (Returned)
          </button>
        )}
      </div>
      {cancel && (
        <form
          className="form-stack"
          onSubmit={(e) => {
            e.preventDefault();
            change("cancelled");
          }}
        >
          <Field label="Reason for cancellation">
            <input required value={reason} onChange={(e) => setReason(e.target.value)} />
          </Field>
          <div className="actions">
            <button type="button" className="btn" onClick={() => setCancel(false)}>
              Keep booking
            </button>
            <button className="btn primary" disabled={busy || !reason.trim()}>
              Confirm cancellation
            </button>
          </div>
        </form>
      )}
    </Modal>
  );
}

export function BookingTable({
  bookings,
  compact = false,
  linkedBooking,
  onCloseLinkedBooking,
}: {
  bookings: Booking[];
  compact?: boolean;
  linkedBooking?: Booking;
  onCloseLinkedBooking?: () => void;
}) {
  const [selected, setSelected] = useState<{ id: string; extensions?: boolean } | null>(null);
  const current = linkedBooking ?? bookings.find((b) => b.id === selected?.id);
  const updateStatus = useBookingStatusUpdate();
  const { busy, error, run } = useAction();
  const [notice, setNotice] = useState("");
  const now = useHandoverClock(bookings);
  function handover(b: Booking) {
    void run(async () => {
      setNotice("");
      const pickup = b.status === "confirmed";
      await updateStatus(b.id, pickup ? "ongoing" : "completed");
      setNotice(b.booking_ref + (pickup ? " marked as picked up." : " marked as returned."));
    });
  }
  return (
    <>
      {notice && <p className="success" role="status">{notice}</p>}
      {error && <Alert>{error}</Alert>}
      {bookings.length === 0 ? (
        <Empty title="No reservations found" />
      ) : (
        <div className="table-wrap">
          <table className={compact ? "compact-table" : "responsive-table"}>
            <thead>
              <tr>
                <th>{compact ? "Booking Ref. No." : "Booking ID"}</th>
                <th>Vehicle</th>
                {!compact && <th>Customer</th>}
                <th>Rental Period</th>
                {!compact && <th>Total Amount</th>}
                <th>Status</th>
                <th>
                  <span className="sr-only">Actions</span>
                </th>
              </tr>
            </thead>
            <tbody>
              {bookings.map((b) => (
                <tr key={b.id}>
                  <td className="ref" data-label={compact ? "Booking Ref. No." : "Booking ID"}>{b.booking_ref}</td>
                  <td data-label="Vehicle">
                    {compact ? (
                      vehicleName(b.vehicle)
                    ) : (
                      <div className="inline">
                        <VehiclePhoto url={b.vehicle?.images[0]} name={vehicleName(b.vehicle)} />
                        <div>
                          <b>{vehicleName(b.vehicle)}</b>
                          <small>{b.vehicle?.category}</small>
                        </div>
                      </div>
                    )}
                  </td>
                  {!compact && (
                    <td data-label="Customer">
                      <b>{b.renter?.full_name || "Unavailable"}</b>
                      <small>{b.renter?.phone}</small>
                      {b.renter?.kyc_status === "verified" && (
                        <span className="verified-mini">
                          <BadgeCheck size={13} /> KYC Verified
                        </span>
                      )}
                    </td>
                  )}
                  <td data-label="Rental Period">
                    {formatDateRange(b.pickup_at, b.return_at)}
                    {!compact && <small>{formatDays(b.days_count)}</small>}
                  </td>
                  {!compact && <td data-label="Total Amount">{formatPHP(b.total_amount, true)}</td>}
                  <td data-label="Status">
                    <div className="actions">
                      <Status value={b.status} />
                      {b.pending_extensions.length > 0 && (
                        <button className="btn" onClick={() => setSelected({ id: b.id, extensions: true })}>
                          Review extension
                        </button>
                      )}
                    </div>
                  </td>
                  <td data-label="">
                    <div className="actions">
                      {!compact && (b.status === "confirmed" || b.status === "ongoing") && (
                        <button className="btn" disabled={busy || !!handoverBlock(b, now)} title={handoverBlock(b, now)} onClick={() => handover(b)}>
                          {b.status === "confirmed" ? "Mark picked up" : "Mark returned"}
                        </button>
                      )}
                      <button
                        className={compact ? "icon-btn" : "text-btn nowrap"}
                        aria-label={"View details for " + b.booking_ref}
                        onClick={() => setSelected({ id: b.id })}
                      >
                        {compact ? (
                          <Eye size={16} />
                        ) : (
                          <>
                            View Details
                            <ChevronRight size={14} />
                          </>
                        )}
                      </button>
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {current && (
        <ReservationDetail key={current.id} booking={current} focusExtensions={!linkedBooking && selected?.extensions}
          onClose={() => {
            setSelected(null);
            if (linkedBooking) onCloseLinkedBooking?.();
          }}
        />
      )}
    </>
  );
}

export function Reservations() {
  return (
    <Suspense fallback={<TableSkeleton cols={7} />}>
      <ReservationList />
    </Suspense>
  );
}

function ReservationList() {
  const { vendor } = useAccount();
  const bookings = useRows(getBookings, vendor.id, "bookings");
  const params = useSearchParams();
  const bookingId = params.get("booking");
  const requested = params.getAll("status");
  const status = requested.length === 1
    ? RESERVATION_STATUSES.find((value) => value === requested[0]) ?? "all"
    : "all";
  function setStatus(value: string) {
    const url = new URL(window.location.href);
    if (value === "all") url.searchParams.delete("status");
    else url.searchParams.set("status", value);
    window.history.replaceState(null, "", url);
  }
  const [query, setQuery] = useState("");
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Vendor Confirmed Reservations</h2>
          <p>Review bookings, rental periods, and customer details.</p>
        </div>
      </div>
      <DataView resource={bookings} skeleton={<TableSkeleton cols={7} />}>
        {(rows) => (
          <>
            <div className="tabs" aria-label="Reservation filters">
              {["all", ...RESERVATION_STATUSES].map((s) => (
                <button key={s} aria-pressed={status === s} onClick={() => setStatus(s)}>
                  {s === "all" ? "All Reservations" : formatStatusLabel(s)}
                  <b>{s === "all" ? rows.length : rows.filter((b) => reservationFilterStatus(b.status) === s).length}</b>
                </button>
              ))}
            </div>
            <section className="card">
              <div className="toolbar">
                <label className="search">
                  <Search size={18} />
                  <input
                    aria-label="Search reservations"
                    placeholder="Search by booking ID, customer name, or vehicle..."
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                  />
                </label>
                <select
                  aria-label="Reservation status"
                  value={status}
                  onChange={(e) => setStatus(e.target.value)}
                >
                  <option value="all">All statuses</option>
                  {RESERVATION_STATUSES.map((s) => (
                    <option key={s} value={s}>
                      {formatStatusLabel(s)}
                    </option>
                  ))}
                </select>
              </div>
              <BookingTable
                linkedBooking={rows.find((b) => b.id === bookingId)}
                onCloseLinkedBooking={() => {
                  const url = new URL(window.location.href);
                  url.searchParams.delete("booking");
                  window.history.replaceState(null, "", url);
                }}
                bookings={rows.filter(
                  (b) =>
                    (status === "all" || reservationFilterStatus(b.status) === status) &&
                    [b.booking_ref, b.id, b.renter?.full_name, vehicleName(b.vehicle)]
                      .join(" ")
                      .toLowerCase()
                      .includes(query.trim().toLowerCase()),
                )}
              />
            </section>
          </>
        )}
      </DataView>
    </div>
  );
}
