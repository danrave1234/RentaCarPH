"use client";

import { useState } from "react";
import {
  Activity,
  CalendarDays,
  CarFront,
  ClipboardList,
  CreditCard,
  Store,
  Users,
  Wallet,
  ShieldCheck,
} from "lucide-react";
import {
  formatDateRange,
  formatPHP,
  formatRelativeTime,
  type Tables,
} from "@rentacarph/shared";
import {
  bookingsSelect,
  checked,
  collect,
  useResource,
  useLive,
  vehicleName,
} from "@/lib/data";
import { client } from "@/lib/supabase";
import {
  Empty,
  Hero,
  Load,
  Metrics,
  Modal,
  Pill,
  Section,
  Table,
  ViewAll,
} from "@/components/ui";

async function loadOverview() {
  const db = client();
  const [vendors, customers, vehicles, bookings, payments, recent] =
    await Promise.all([
      db.from("vendors").select("id", { head: true, count: "exact" }),
      db
        .from("profiles")
        .select("id", { head: true, count: "exact" })
        .eq("role", "renter"),
      db.from("vehicles").select("id", { head: true, count: "exact" }),
      db.from("bookings").select("id", { head: true, count: "exact" }),
      collect(() =>
        db.from("payments").select("amount").eq("status", "paid").order("id"),
      ),
      db
        .from("bookings")
        .select(bookingsSelect)
        .order("created_at", { ascending: false })
        .limit(6),
    ]);
  for (const res of [vendors, customers, vehicles, bookings])
    if (res.error) throw new Error(res.error.message);
  return {
    counts: [vendors.count, customers.count, vehicles.count, bookings.count],
    volume: payments.reduce((s, p) => s + p.amount, 0),
    recent: checked(recent),
  };
}
const recentLogs = async () =>
  checked(
    await client()
      .from("activity_logs")
      .select("*")
      .order("created_at", { ascending: false })
      .limit(5),
  );
const allLogs = () =>
  collect(() =>
    client()
      .from("activity_logs")
      .select("*")
      .order("created_at", { ascending: false })
      .order("id"),
  );
function ActivityList({ items }: { items: Tables<"activity_logs">[] }) {
  return items.length ? (
    <ul className="feed">
      {items.map((a) => {
        const Icon = /pay|refund/i.test(a.event_type)
          ? CreditCard
          : /book|reserv/i.test(a.event_type)
            ? CalendarDays
            : /verif/i.test(a.event_type)
              ? ShieldCheck
              : Activity;
        return (
          <li key={a.id}>
            <span className="feed-icon">
              <Icon size={15} />
            </span>
            <div>
              <strong>{a.title}</strong>
              {a.subtitle && <p>{a.subtitle}</p>}
              <time dateTime={a.created_at}>
                {formatRelativeTime(a.created_at)}
              </time>
            </div>
          </li>
        );
      })}
    </ul>
  ) : (
    <Empty text="No system activities yet." />
  );
}
function ActivityHistory({ close }: { close: () => void }) {
  const logs = useResource(allLogs);
  useLive("activity_logs", logs.refresh);
  return (
    <Modal title="System Activities" close={close}>
      <Load {...logs} />
      {logs.data && <ActivityList items={logs.data} />}
    </Modal>
  );
}
export default function Dashboard() {
  const overview = useResource(loadOverview),
    logs = useResource(recentLogs);
  useLive("activity_logs", logs.refresh);
  const [history, setHistory] = useState(false),
    d = overview.data;
  const metrics = [
    { label: "Total Vendors", icon: Store },
    { label: "Total Customers", icon: Users },
    { label: "Total Vehicles", icon: CarFront },
    { label: "Total Reservations", icon: ClipboardList },
  ].map((m, i) => ({ ...m, value: d?.counts[i]?.toLocaleString() ?? "—" }));
  return (
    <>
      <Hero
        title="Welcome, Administrator!"
        description="Monitor and manage the overall operations of RentaCarPH."
        car
      >
        <span className="mini-label">
          <CalendarDays size={14} />
          {new Intl.DateTimeFormat("en-PH", {
            dateStyle: "full",
            timeZone: "Asia/Manila",
          }).format(new Date())}
        </span>
      </Hero>
      <h2 className="section-title">Platform overview</h2>
      <Metrics
        items={[
          ...metrics,
          {
            label: "Total Transactions",
            value: d ? formatPHP(d.volume, true) : "—",
            icon: Wallet,
          },
        ]}
      />
      <Load {...overview} />
      <div className="dashboard-grid">
        <Section
          title="Recent Reservations"
          action={<ViewAll href="/reservations" />}
        >
          <Table
            heads={[
              "Booking Ref. No.",
              "Customer",
              "Vehicle",
              "Rental Period",
              "Status",
            ]}
          >
            {d?.recent.map((b) => (
              <tr key={b.id}>
                <td className="ref">{b.booking_ref}</td>
                <td>{b.renter?.full_name}</td>
                <td>{vehicleName(b.vehicle)}</td>
                <td>{formatDateRange(b.pickup_at, b.return_at)}</td>
                <td>
                  <Pill value={b.status} />
                </td>
              </tr>
            ))}
          </Table>
          {d && !d.recent.length && <Empty text="No reservations yet." />}
        </Section>
        <Section
          title="System Activities"
          action={<ViewAll onClick={() => setHistory(true)} />}
        >
          <Load {...logs} />
          {logs.data && <ActivityList items={logs.data} />}
        </Section>
      </div>
      {history && <ActivityHistory close={() => setHistory(false)} />}
    </>
  );
}
