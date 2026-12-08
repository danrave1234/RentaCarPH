"use client";

import { useState } from "react";
import Link from "next/link";
import {
  IconActivity as Activity,
  IconCalendarWeek as CalendarDays,
  IconCar as CarFront,
  IconClipboardList as ClipboardList,
  IconCreditCard as CreditCard,
  IconBuildingStore as Store,
  IconUsers as Users,
  IconWallet as Wallet,
  IconShieldCheck as ShieldCheck,
} from "@tabler/icons-react";
import {
  formatDateRange,
  formatPHP,
  formatRelativeTime,
  type Tables,
} from "@rentacarph/shared";
import {
  loadOverview,
  checked,
  collect,
  useResource,
  useLive,
  vehicleName,
} from "@/lib/data";
import { client } from "@/lib/supabase";
import {
  Avatar,
  Empty,
  Hero,
  FeedSkeleton,
  Load,
  Notice,
  Metrics,
  Modal,
  Pill,
  Section,
  Table,
  ViewAll,
} from "@/components/ui";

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
      <Load {...logs} skeleton={<FeedSkeleton rows={4} />} />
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
    { label: "Total Vendors", icon: Store, href: "/vendors" },
    { label: "Total Customers", icon: Users, href: "/customers" },
    { label: "Total Vehicles", icon: CarFront, href: "/vehicles" },
    { label: "Total Reservations", icon: ClipboardList, href: "/reservations" },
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
        loading={!d && !overview.error}
        items={[
          ...metrics,
          {
            label: "Paid transaction volume",
            href: "/transactions?status=paid",
            value: d ? formatPHP(d.volume, true) : "—",
            icon: Wallet,
          },
        ]}
      />
      <Notice error={overview.error} retry={overview.refresh} />
      <div className="dashboard-grid">
        <Section
          title="Recent Reservations"
          action={<ViewAll href="/reservations" />}
        >
          <Table
            loading={!d && !overview.error}
            heads={[
              "Booking Ref. No.",
              "Customer",
              "Vendor",
              "Vehicle",
              "Rental Period",
              "Status",
            ]}
          >
            {d?.recent.map((b) => (
              <tr key={b.id}>
                <td className="ref">
                  <Link className="text-button" href={`/reservations?booking=${encodeURIComponent(b.id)}`}>
                    {b.booking_ref}
                  </Link>
                </td>
                <td>
                  {b.renter ? (
                    <div className="identity">
                      <Avatar
                        name={b.renter.full_name}
                        src={b.renter.avatar_url}
                        size="small"
                      />
                      {b.renter.full_name}
                    </div>
                  ) : (
                    "—"
                  )}
                </td>
                <td>
                  {b.vendor ? (
                    <div className="identity">
                      <Avatar
                        name={b.vendor.business_name}
                        src={b.vendor.logo_url}
                        fallbackSrc={b.vendor.owner?.avatar_url}
                        size="small"
                      />
                      {b.vendor.business_name}
                    </div>
                  ) : (
                    "—"
                  )}
                </td>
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
          <Load {...logs} skeleton={<FeedSkeleton rows={4} />} />
          {logs.data && <ActivityList items={logs.data} />}
        </Section>
      </div>
      {history && <ActivityHistory close={() => setHistory(false)} />}
    </>
  );
}
