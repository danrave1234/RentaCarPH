"use client";

import Link from "next/link";
import { useState } from "react";
import { IconArrowRight as ArrowRight, IconBell as Bell, IconCalendarCheck as CalendarCheck2, IconCalendarWeek as CalendarDays, IconCar as CarFront, IconWallet as Wallet } from "@tabler/icons-react";
import { formatPHP } from "@rentacarph/shared";
import { getBookings, getPayments, getVehicles } from "@/lib/queries";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Metric, SkeletonBar, TableSkeleton, FeedSkeleton } from "./ui";
import { BookingTable } from "./reservations";
import { NoticeFeed } from "./notifications";
import { EarningsBreakdownModal } from "./finance";

export function Dashboard() {
  const { vendor } = useAccount();
  const { notices } = useLive();
  const bookings = useRows(getBookings, vendor.id, "bookings");
  const vehicles = useRows(getVehicles, vendor.id, "vehicles");
  const payments = useRows(getPayments, vendor.id, "payments");
  const [earningsOpen, setEarningsOpen] = useState(false);
  return (
    <div className="page-stack">
      <section className="hero">
        <div className="hero-text">
          <span className="hero-date">
            <CalendarDays size={15} />
            {new Date().toLocaleDateString("en-PH", {
              weekday: "long",
              month: "long",
              day: "numeric",
              year: "numeric",
              timeZone: "Asia/Manila",
            })}
          </span>
          <h2>Welcome, {vendor.business_name}!</h2>
          <p>Manage your vehicles, reservations, and rental operations here.</p>
        </div>
      </section>
      <div className="metric-grid">
        <Metric
          icon={CalendarDays}
          label="Total Reservations"
          href="/reservations"
          value={<DataView resource={bookings} skeleton={<SkeletonBar width="4rem" height="1.75rem" />}>{(v) => v.length}</DataView>}
        />
        <Metric
          icon={CarFront}
          label="Listed Vehicles"
          href="/vehicles"
          value={<DataView resource={vehicles} skeleton={<SkeletonBar width="4rem" height="1.75rem" />}>{(v) => v.length}</DataView>}
        />
        <Metric
          icon={CalendarCheck2}
          label="Confirmed Bookings"
          href="/reservations?status=confirmed"
          value={
            <DataView resource={bookings} skeleton={<SkeletonBar width="4rem" height="1.75rem" />}>
              {(v) => v.filter((b) => b.status === "confirmed").length}
            </DataView>
          }
        />
        <Metric
          icon={Wallet}
          label="Total Earnings"
          onClick={() => setEarningsOpen(true)}
          value={
            <DataView resource={payments} skeleton={<SkeletonBar width="4rem" height="1.75rem" />}>
              {(v) =>
                formatPHP(
                  v.reduce((sum, p) => sum + (p.status === "paid" ? p.vendor_net : 0), 0),
                  true,
                )
              }
            </DataView>
          }
        />
      </div>
      {earningsOpen && <EarningsBreakdownModal onClose={() => setEarningsOpen(false)} />}
      <div className="dashboard-grid">
        <section className="card">
          <div className="card-heading">
            <h2>
              <CalendarDays />
              Recent Reservations
            </h2>
            <Link className="text-btn" href="/reservations">
              View All <ArrowRight size={15} />
            </Link>
          </div>
          <DataView resource={bookings} skeleton={<TableSkeleton rows={4} cols={5} />}>
            {(v) => <BookingTable compact bookings={v.slice(0, 6)} />}
          </DataView>
        </section>
        <section className="card">
          <div className="card-heading">
            <h2>
              <Bell />
              Notifications
            </h2>
            <Link className="text-btn" href="/notifications">
              View All <ArrowRight size={15} />
            </Link>
          </div>
          <DataView resource={notices} skeleton={<FeedSkeleton rows={4} />}>
            {(v) => <NoticeFeed compact rows={v.slice(0, 4)} />}
          </DataView>
        </section>
      </div>
    </div>
  );
}
