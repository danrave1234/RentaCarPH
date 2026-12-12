"use client";

import { createPortal } from "react-dom";
import { IconPrinter as Printer } from "@tabler/icons-react";
import { formatDays, formatPHP, formatStatusLabel } from "@rentacarph/shared";
import { type Booking, getBookingPayments, vehicleName } from "@/lib/queries";
import { formatCebuTime } from "@/lib/cebu-time";
import { useAccount } from "./session";
import { DataView, useRows } from "./live-data";
import type { Handover } from "./booking-handover";

type Payment = Awaited<ReturnType<typeof getBookingPayments>>[number];

function Agreement({ booking: b, handovers, payments, vendorName }: {
  booking: Booking; handovers?: Handover[]; payments: Payment[]; vendorName: string;
}) {
  return (
    <article className="rental-agreement">
      <header>
        <p className="overline">RentaCarPH Cebu · {vendorName}</p>
        <h2>Official Rental Agreement &amp; Receipt</h2>
        <p>Booking {b.booking_ref} · {formatStatusLabel(b.status)}</p>
      </header>
      <div className="detail-grid">
        <section>
          <h3>Renter</h3>
          <dl className="details">
            <dt>Name</dt><dd>{b.renter?.full_name || "Unavailable"}</dd>
            <dt>Contact</dt><dd>{[b.renter?.phone, b.renter?.email].filter(Boolean).join(" · ") || "Unavailable"}</dd>
            <dt>KYC</dt><dd>{b.renter ? formatStatusLabel(b.renter.kyc_status) : "Unavailable"}</dd>
          </dl>
        </section>
        <section>
          <h3>Vehicle &amp; pickup pass</h3>
          <dl className="details">
            <dt>Vehicle</dt><dd>{vehicleName(b.vehicle)}</dd>
            <dt>Plate</dt><dd>{b.vehicle?.plate_number || "Unavailable"}</dd>
            {b.status === "confirmed" && <><dt>Handover code</dt><dd>{b.handover_code || "Unavailable"}</dd></>}
          </dl>
        </section>
      </div>
      <section>
        <h3>Cebu rental schedule (PHT)</h3>
        <dl className="details">
          <dt>Pickup</dt><dd>{formatCebuTime(b.pickup_at)}<small>{b.pickup_address}</small></dd>
          <dt>Return</dt><dd>{formatCebuTime(b.return_at)}<small>{b.return_address || b.pickup_address}</small></dd>
        </dl>
      </section>
      <section className="breakdown">
        <h3>Charges (PHP)</h3>
        <div><span>Rental · {formatDays(b.days_count)} at {formatPHP(b.daily_rate_snapshot, true)}/day</span><b>{formatPHP(b.rental_subtotal, true)}</b></div>
        <div><span>Collision damage waiver (CDW)</span><b>{formatPHP(b.cdw_amount, true)}</b></div>
        <div><span>Service fee</span><b>{formatPHP(b.service_fee, true)}</b></div>
        <div className="total"><span>Booking total</span><strong>{formatPHP(b.total_amount, true)}</strong></div>
      </section>
      <section>
        <h3>Payment records</h3>
        {payments.length ? <ul>{payments.map((payment) => <li key={payment.id}>
          {payment.payment_ref} · {formatPHP(payment.amount, true)} · {formatStatusLabel(payment.method)} · {formatStatusLabel(payment.status)}
          {payment.paid_at && ` · Paid ${formatCebuTime(payment.paid_at)} PHT`}
        </li>)}</ul> : <p>No payment recorded for this booking.</p>}
      </section>
      {handovers === undefined && <p>Handover inspection records are unavailable.</p>}
      {!!handovers?.length && <section>
        <h3>Recorded handover inspections</h3>
        {handovers.map((row) => <div key={row.id}>
          <p><strong>{formatStatusLabel(row.stage)}</strong> · Fuel {row.fuel_level} · {row.odometer_km.toLocaleString("en-PH")} km · {row.photo_urls.length} photos
            {row.acknowledged_by_renter && " · Acknowledged by renter"}</p>
          {row.condition_notes && <p className="inspection-notes">{row.condition_notes}</p>}
        </div>)}
      </section>}
      <section>
        <h3>Cebu rental terms</h3>
        <ol>
          <li>Only drivers approved by the vendor with a valid driver’s license may operate the vehicle. Follow Philippine traffic laws and the vendor’s agreed travel area. Obtain vendor approval before taking the vehicle off Cebu island.</li>
          <li>Inspect the vehicle together at pickup and return. Record existing damage, fuel level, and odometer readings.</li>
          <li>Return the vehicle at the agreed time and location with the agreed fuel level. Request any extension before the scheduled return.</li>
          <li>Report accidents, damage, or breakdowns promptly to the vendor and contact local authorities when required. Traffic fines, tolls, fuel, and damage are handled under the agreed booking and CDW terms.</li>
        </ol>
      </section>
      <div className="agreement-signatures">
        <div>Renter signature / date</div>
        <div>Vendor representative signature / date</div>
      </div>
    </article>
  );
}

export function RentalAgreement({ booking, handovers }: {
  booking: Booking; handovers?: Handover[];
}) {
  const { vendor } = useAccount();
  const payments = useRows(getBookingPayments, booking.id, "payments");
  return (
    <DataView resource={payments}>
      {(rows) => {
        const agreement = <Agreement booking={booking} handovers={handovers} payments={rows} vendorName={vendor.business_name} />;
        return <>
          {agreement}
          <div className="actions"><button className="btn primary" onClick={() => window.print()}><Printer size={16} /> Print agreement</button></div>
          {createPortal(<div className="agreement-print" aria-hidden="true">{agreement}</div>, document.body)}
        </>;
      }}
    </DataView>
  );
}
