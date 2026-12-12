"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import {
  IconArrowRight as ArrowRight,
  IconCash as Banknote,
  IconCalendarCheck as CalendarCheck2,
  IconCoin as CircleDollarSign,
  IconDownload as Download,
  IconPrinter as Printer,
  IconReceipt as Receipt,
  IconSearch as Search,
  IconWallet as Wallet,
} from "@tabler/icons-react";
import { downloadCsv, formatDateShort, formatDateTimeShort, formatPHP, formatStatusLabel, ledgerEventColumns, ledgerEvents, ledgerPayment, paymentStatuses } from "@rentacarph/shared";
import { cebuDateKey } from "@/lib/cebu-time";
import { getBookings, getPayments, vehicleName } from "@/lib/queries";
import { useAccount } from "./session";
import { useRows, DataView } from "./live-data";
import { Empty, Metric, Modal, Status, TableSkeleton, SkeletonBar } from "./ui";

type Payment = Awaited<ReturnType<typeof getPayments>>[number];
const ledgerColumns = [
  "Payment Ref",
  "Booking Ref",
  "Method",
  "Gross Amount",
  "Platform Commission",
  "Net Vendor Payout",
  "Status",
];
const tableColumns = [...ledgerColumns, "Payment timeline (Cebu)"];
const methods: Record<string, string> = {
  gcash: "GCash",
  maya: "Maya",
  card: "Card",
  qrph: "QR Ph",
  qr_ph: "QR Ph",
};
const method = (value: string) => methods[value.toLowerCase()] || value;
const safeText = (value: string) => (/^\s*[=+@-]/.test(value) ? "'" + value : value);

export function Transactions() {
  const { vendor } = useAccount();
  const payments = useRows(getPayments, vendor.id, "payments");
  const [filter, setFilter] = useState("all");
  const [query, setQuery] = useState("");
  const term = query.trim().toLowerCase();
  const rows = useMemo(() => payments.data?.filter((p) =>
    (filter === "all" || p.status === filter) &&
    (!term || p.payment_ref.toLowerCase().includes(term) || p.booking?.booking_ref?.toLowerCase().includes(term))
  ).map(ledgerPayment) ?? [], [payments.data, filter, term]);
  function exportLedger() {
    downloadCsv(
      "vendor-transactions.csv",
      [...ledgerColumns, ...ledgerEventColumns],
      rows.map((p) => [
        safeText(p.payment_ref),
        safeText(p.booking?.booking_ref ?? ""),
        method(p.method),
        p.amount,
        p.platform_commission,
        p.vendor_net,
        p.status,
        ...ledgerEvents(p),
      ]),
    );
  }
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Payment ledger</h2>
          <p>Track rental payments, platform commissions, and vendor payouts.</p>
        </div>
        <button className="btn" onClick={exportLedger} disabled={!rows.length}>
          <Download size={17} />
          Export CSV
        </button>
      </div>
      <section className="card">
        <div className="card-heading">
          <h2>
            <Receipt />
            Transactions
          </h2>
          <div className="actions">
            <label className="search">
              <Search size={18} />
              <input type="search" aria-label="Search payment or booking ref" placeholder="Search payment or booking ref"
                value={query} onChange={(e) => setQuery(e.target.value)} />
            </label>
            <select
              aria-label="Payment status"
              value={filter}
              onChange={(e) => setFilter(e.target.value)}
            >
              {["all", ...paymentStatuses].map((v) => (
                <option value={v} key={v}>
                  {v === "all" ? "All statuses" : formatStatusLabel(v)}
                </option>
              ))}
            </select>
          </div>
        </div>
        <DataView resource={payments} skeleton={<TableSkeleton cols={tableColumns.length} />}>
          {() =>
            rows.length === 0 ? (
              <Empty icon={Receipt} title="No matching payments" />
            ) : (
              <div className="table-wrap">
                <table className="responsive-table">
                  <thead>
                    <tr>
                      {tableColumns.map((c) => (
                        <th key={c}>{c}</th>
                      ))}
                    </tr>
                  </thead>
                  <tbody>
                    {rows.map((p) => (
                      <tr key={p.id}>
                        <td className="ref" data-label="Payment Ref">{p.payment_ref}</td>
                        <td data-label="Booking Ref">{p.booking?.booking_ref || "—"}</td>
                        <td data-label="Method">{method(p.method)}</td>
                        <td data-label="Gross Amount">
                          <div>{formatPHP(p.amount, true)}
                            {p.status === "refunded" && <small>Refunded {formatPHP(p.refundAmount, true)}</small>}
                          </div>
                        </td>
                        <td data-label="Platform Commission">{formatPHP(p.platform_commission, true)}</td>
                        <td data-label="Net Vendor Payout">
                          <b>{formatPHP(p.vendor_net, true)}</b>
                        </td>
                        <td data-label="Status">
                          <Status value={p.status} />
                        </td>
                        <td data-label="Payment timeline (Cebu)">
                          <div>
                            {p.paid_at ? "Paid" : "Created"} {formatDateTimeShort(p.paid_at ?? p.created_at)}
                            {p.refunded_at && <small>Refunded {formatDateTimeShort(p.refunded_at)}</small>}
                          </div>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )
          }
        </DataView>
      </section>
    </div>
  );
}

function reportData(payments: Payment[]) {
  const groups = new Map<
    string,
    { name: string; plate: string; count: number; gross: number; fee: number; net: number }
  >();
  let gross = 0,
    fee = 0,
    net = 0;
  for (const p of payments) {
    if (p.status !== "paid") continue;
    gross += p.amount;
    fee += p.platform_commission;
    net += p.vendor_net;
    const key = p.booking?.vehicle_id ?? "unknown";
    const row = groups.get(key) ?? {
      name: vehicleName(p.booking?.vehicle),
      plate: p.booking?.vehicle?.plate_number || "",
      count: 0,
      gross: 0,
      fee: 0,
      net: 0,
    };
    row.count++;
    row.gross += p.amount;
    row.fee += p.platform_commission;
    row.net += p.vendor_net;
    groups.set(key, row);
  }
  return { gross, fee, net, rows: Array.from(groups.values()).sort((a, b) => b.gross - a.gross) };
}

export function EarningsBreakdownModal({ onClose }: { onClose: () => void }) {
  const { vendor } = useAccount();
  const payments = useRows(getPayments, vendor.id, "payments");
  return (
    <Modal title="Earnings breakdown" onClose={onClose} wide>
      <DataView resource={payments} skeleton={<TableSkeleton cols={7} />}>
        {(rows) => {
          const paid = rows.filter((p) => p.status === "paid");
          const pending = rows.filter((p) => p.status === "pending").length;
          const sum = (key: "amount" | "platform_commission" | "vendor_net") =>
            formatPHP(paid.reduce((total, payment) => total + payment[key], 0), true);
          return (
            <>
              <dl className="earnings-summary">
                <div><dt>Gross Rental Revenue</dt><dd>{sum("amount")}</dd></div>
                <div><dt>Platform Commission</dt><dd>{sum("platform_commission")}</dd></div>
                <div><dt>Net Vendor Earnings</dt><dd>{sum("vendor_net")}</dd></div>
                <div><dt>Paid vs Pending</dt><dd>{paid.length} paid · {pending} pending</dd></div>
              </dl>
              <h3>Paid payments</h3>
              {paid.length ? (
                <div className="table-wrap">
                  <table className="responsive-table" aria-label="Paid payments">
                    <thead><tr>
                      {["Booking Ref", "Vehicle", "Method", "Gross Amount", "Commission", "Net Earnings", "Date"].map(
                        (label) => <th key={label} scope="col">{label}</th>,
                      )}
                    </tr></thead>
                    <tbody>
                      {paid.map((p) => (
                        <tr key={p.id}>
                          <td data-label="Booking Ref" className="ref">{p.booking?.booking_ref || "—"}</td>
                          <td data-label="Vehicle">{vehicleName(p.booking?.vehicle)}</td>
                          <td data-label="Method">{method(p.method)}</td>
                          <td data-label="Gross Amount">{formatPHP(p.amount, true)}</td>
                          <td data-label="Commission">{formatPHP(p.platform_commission, true)}</td>
                          <td data-label="Net Earnings"><b>{formatPHP(p.vendor_net, true)}</b></td>
                          <td data-label="Date">{formatDateShort(p.paid_at ?? p.created_at)}</td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              ) : <Empty icon={Receipt} title="No paid payments yet" />}
            </>
          );
        }}
      </DataView>
      <div className="actions modal-actions">
        <Link href="/transactions" className="btn primary">View All Transactions <ArrowRight size={16} /></Link>
      </div>
    </Modal>
  );
}

function ReportSkeleton() {
  return (
    <div className="page-stack" role="status" aria-label="Loading earnings report">
      <h2>Earnings report</h2>
      <div className="metric-grid">
        {Array.from({ length: 4 }, (_, i) => <div key={i} className="skeleton skeleton-card" />)}
      </div>
      <section className="card">
        <div className="card-heading"><SkeletonBar width="10rem" /></div>
        <TableSkeleton cols={3} />
      </section>
    </div>
  );
}

export function Reports() {
  const { vendor } = useAccount();
  const payments = useRows(getPayments, vendor.id, "payments");
  const bookings = useRows(getBookings, vendor.id, "bookings");
  const [from, setFrom] = useState("");
  const [to, setTo] = useState("");
  const invalidRange = Boolean(from && to && from > to);
  const period = [from && `From ${from}`, to && `Through ${to}`].filter(Boolean).join(" · ") || "All time";

  function inRange(timestamp: string) {
    const day = cebuDateKey(timestamp);
    return (!from || day >= from) && (!to || day <= to);
  }

  return (
    <DataView resource={payments} skeleton={<ReportSkeleton />}>
      {(all) => (
        <DataView resource={bookings} skeleton={<ReportSkeleton />}>
          {(reservations) => {
            const report = reportData(all.filter((payment) => inRange(payment.paid_at ?? payment.created_at)));
            const completed = reservations.filter((b) => b.status === "completed" && inRange(b.return_at)).length;
            function exportReport() {
              downloadCsv(
                "vendor-earnings.csv",
                [
                  "Vehicle",
                  "Plate",
                  "Paid transactions",
                  "Gross (PHP)",
                  "Platform fees (PHP)",
                  "Net (PHP)",
                  "Completed bookings",
                ],
                [
                  ...report.rows.map((r) => [
                    safeText(r.name),
                    safeText(r.plate),
                    r.count,
                    r.gross,
                    r.fee,
                    r.net,
                    null,
                  ]),
                  [
                    "Total",
                    "",
                    report.rows.reduce((sum, r) => sum + r.count, 0),
                    report.gross,
                    report.fee,
                    report.net,
                    completed,
                  ],
                ],
              );
            }
            return (
              <div className="page-stack report">
                <div className="page-heading">
                  <div>
                    <h2>Earnings report</h2>
                    <p>{vendor.business_name} · {period} · Paid transactions and completed returns</p>
                  </div>
                  <div className="actions no-print">
                    <button className="btn" onClick={exportReport} disabled={invalidRange}>
                      <Download size={17} />
                      Export CSV
                    </button>
                    <button className="btn primary" onClick={() => window.print()} disabled={invalidRange}>
                      <Printer size={17} />
                      Print / Save PDF
                    </button>
                  </div>
                </div>
                <div className="card no-print">
                  <div className="filters">
                    <label className="field">
                      From
                      <input type="date" value={from} max={to || undefined} onChange={(e) => setFrom(e.target.value)} />
                    </label>
                    <label className="field">
                      To
                      <input type="date" value={to} min={from || undefined} onChange={(e) => setTo(e.target.value)} />
                    </label>
                    {(from || to) && (
                      <button className="btn" onClick={() => { setFrom(""); setTo(""); }}>Clear dates</button>
                    )}
                  </div>
                  {invalidRange && <p role="alert">The end date must be on or after the start date.</p>}
                </div>
                <div className="metric-grid">
                  <Metric
                    icon={Banknote}
                    label="Total Gross"
                    value={formatPHP(report.gross, true)}
                  />
                  <Metric
                    icon={CircleDollarSign}
                    label="Platform Fees"
                    value={formatPHP(report.fee, true)}
                  />
                  <Metric icon={Wallet} label="Net Earnings" value={formatPHP(report.net, true)} />
                  <Metric icon={CalendarCheck2} label="Completed Bookings" value={completed} />
                </div>
                <section className="card">
                  <div className="card-heading">
                    <h2>Revenue by vehicle</h2>
                    <span className="muted">Gross revenue (PHP)</span>
                  </div>
                  {report.rows.length === 0 ? (
                    <Empty title={from || to ? "No paid rentals in this date range" : "No paid rentals yet"} />
                  ) : (
                    <div className="chart">
                      {report.rows.map((r) => (
                        <div className="chart-row" key={r.plate || r.name}>
                          <div>
                            <strong>{r.name}</strong>
                            <small>{r.plate}</small>
                          </div>
                          <div className="h-3 rounded-full bg-red-50">
                            <div
                              className="h-full rounded-full bg-gradient-to-r from-[#8b0000] to-[#dc2626]"
                              style={{
                                width:
                                  (report.rows[0].gross
                                    ? (r.gross / report.rows[0].gross) * 100
                                    : 0) + "%",
                              }}
                            />
                          </div>
                          <b>{formatPHP(r.gross, true)}</b>
                        </div>
                      ))}
                    </div>
                  )}
                </section>
              </div>
            );
          }}
        </DataView>
      )}
    </DataView>
  );
}
