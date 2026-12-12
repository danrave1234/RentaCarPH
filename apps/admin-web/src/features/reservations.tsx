"use client";

import { useState } from "react";
import {
  formatDateRange,
  formatDays,
  formatDateTimeShort,
  formatPHP,
  RESERVATION_STATUSES,
  reservationFilterStatus,
} from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { useQueryParam } from "@/lib/use-query-param";
import {
  checked,
  loadBookings,
  matches,
  useAction,
  useResource,
  vehicleName,
  type Booking,
} from "@/lib/data";
import {
  Avatar,
  Details,
  Hero,
  Modal,
  Notice,
  PagedTable,
  Pill,
  SearchBox,
  Section,
  Select,
  Tabs,
} from "@/components/ui";

const states = ["pending", "confirmed", "ongoing", "completed", "cancelled"];
function BookingDetail({
  booking: b,
  close,
  done,
}: {
  booking: Booking;
  close: () => void;
  done: () => void;
}) {
  const [status, setStatus] = useState(b.status),
    [reason, setReason] = useState(b.cancelled_reason ?? "");
  const action = useAction();
  return (
    <Modal
      title={"Reservation " + b.booking_ref}
      close={close}
      busy={action.busy}
    >
      <Pill value={b.status} />
      <Details
        items={[
          [
            "Renter",
            b.renter && (
              <span className="identity">
                <Avatar name={b.renter.full_name} src={b.renter.avatar_url} />
                {b.renter.full_name}
              </span>
            ),
          ],
          ["Renter contact", b.renter?.phone ?? b.renter?.email],
          [
            "Vendor",
            b.vendor && (
              <span className="identity">
                <Avatar
                  name={b.vendor.business_name}
                  src={b.vendor.logo_url}
                  fallbackSrc={b.vendor.owner?.avatar_url}
                />
                {b.vendor.business_name}
              </span>
            ),
          ],
          [
            "Vehicle",
            vehicleName(b.vehicle) + " · " + (b.vehicle?.plate_number ?? ""),
          ],
          ["Pickup", formatDateTimeShort(b.pickup_at)],
          ["Return", formatDateTimeShort(b.return_at)],
          ["Pickup address", b.pickup_address],
          ["Return address", b.return_address ?? b.pickup_address],
        ]}
      />
      <h3>Fee breakdown</h3>
      <dl className="receipt">
        {[
          [
            "Daily rate × " + formatDays(b.days_count),
            formatPHP(b.daily_rate_snapshot, true) + " / day",
          ],
          ["Rental subtotal", formatPHP(b.rental_subtotal, true)],
          ["Collision damage waiver", formatPHP(b.cdw_amount, true)],
          ["Service fee", formatPHP(b.service_fee, true)],
          ["Total amount", formatPHP(b.total_amount, true)],
        ].map(([l, v]) => (
          <div key={l}>
            <dt>{l}</dt>
            <dd>{v}</dd>
          </div>
        ))}
      </dl>
      {b.notes && <p>{b.notes}</p>}
      {b.cancelled_reason && <p>Cancellation reason: {b.cancelled_reason}</p>}
      <form
        className="modal-section"
        onSubmit={(e) => {
          e.preventDefault();
          void action.run(async () => {
            checked(
              await client()
                .from("bookings")
                .update({
                  status,
                  cancelled_reason:
                    status === "cancelled" ? reason.trim() : null,
                })
                .eq("id", b.id)
                .eq("status", b.status)
                .select("id")
                .single(),
            );
          }, done);
        }}
      >
        <h3>Administrator override</h3>
        <Select
          label="Reservation status"
          value={status}
          change={setStatus}
          options={[...new Set([b.status, ...states])]}
        />
        {status === "cancelled" && (
          <label>
            Cancellation reason
            <textarea
              required
              value={reason}
              onChange={(e) => setReason(e.target.value)}
            />
          </label>
        )}
        <Notice error={action.error} />
        <button
          className="button primary"
          disabled={
            action.busy ||
            status === b.status ||
            (status === "cancelled" && !reason.trim())
          }
        >
          Save status override
        </button>
      </form>
    </Modal>
  );
}
export default function Reservations() {
  const source = useResource(loadBookings),
    data = source.data ?? [];
  const [query, setQuery] = useState("");
  const [status, setStatus] = useQueryParam("status", RESERVATION_STATUSES);
  const [bookingId, setBookingId] = useQueryParam("booking");
  const target = data.find((b) => b.id === bookingId);
  const rows = data.filter(
    (b) =>
      (!status || reservationFilterStatus(b.status) === status) &&
      matches(
        query,
        b.booking_ref,
        b.renter?.full_name,
        b.vendor?.business_name,
        vehicleName(b.vehicle),
      ),
  );
  return (
    <>
      <Hero
        title="Reservation Management"
        description="Review bookings, rental periods, and reservation status across the platform."
      />
      <Section title="Reservations">
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search booking, customer, vendor, or vehicle"
          />
        </div>
        <Tabs
          all="All reservations"
          value={status}
          change={setStatus}
          items={RESERVATION_STATUSES}
        />
        <Notice error={source.error} retry={source.refresh} />
        {source.data && bookingId && !target && <Notice error="Reservation unavailable." />}
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={query + status}
            heads={[
              "Booking Ref. No.",
              "Customer",
              "Vendor / Vehicle",
              "Rental Period",
              "Total",
              "Status",
              "Action",
            ]}
            render={(b) => (
              <>
                <td className="ref">{b.booking_ref}</td>
                <td>
                  {b.renter && (
                    <div className="identity">
                      <Avatar name={b.renter.full_name} src={b.renter.avatar_url} />
                      {b.renter.full_name}
                    </div>
                  )}
                </td>
                <td>
                  <div>
                    <strong>{vehicleName(b.vehicle)}</strong>
                    {b.vendor && (
                      <small className="identity">
                        <Avatar
                          name={b.vendor.business_name}
                          src={b.vendor.logo_url}
                          fallbackSrc={b.vendor.owner?.avatar_url}
                          size="small"
                        />
                        {b.vendor.business_name}
                      </small>
                    )}
                  </div>
                </td>
                <td>{formatDateRange(b.pickup_at, b.return_at)}</td>
                <td>{formatPHP(b.total_amount, true)}</td>
                <td>
                  <Pill value={b.status} />
                </td>
                <td>
                  <button className="text-button" onClick={() => setBookingId(b.id)}>
                    View details
                  </button>
                </td>
              </>
            )}
          />
        )}
      </Section>
      {target && (
        <BookingDetail
          key={target.id}
          booking={target}
          close={() => setBookingId("")}
          done={() => {
            setBookingId("");
            source.refresh();
          }}
        />
      )}
    </>
  );
}
