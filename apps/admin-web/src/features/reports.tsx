"use client";

import { useState } from "react";
import Link from "next/link";
import { useQueryParam } from "@/lib/use-query-param";
import {
  IconCar as CarFront,
  IconChartHistogram as ChartNoAxesCombined,
  IconDownload as Download,
  IconEye as Eye,
  IconFileAlert as FileWarning,
  IconPrinter as Printer,
  IconWallet as Wallet,
} from "@tabler/icons-react";
import {
  formatDateShort,
  formatDateTimeShort,
  formatPHP,
  formatStatusLabel,
} from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import {
  checked,
  collect,
  loadIncidents,
  matches,
  useAction,
  useResource,
  vehicleName,
  type Incident,
} from "@/lib/data";
import { exportRows } from "@/lib/export";
import {
  Details,
  Empty,
  FeedSkeleton,
  Hero,
  Metrics,
  Modal,
  Notice,
  PagedTable,
  Pill,
  SearchBox,
  Section,
  Select,
  Table,
} from "@/components/ui";
import { PrivateFile } from "@/components/documents";

const incidentTypes = [
  "damaged_vehicle",
  "stolen_vehicle",
  "car_update",
  "late_return",
];
const progress = ["open", "investigating", "in_maintenance", "resolved"];
const categories = ["Vehicle Updates", "Financial Reports", "Incident Reports"];
const category = (r: Incident) =>
  r.report_type === "car_update"
    ? categories[0]
    : r.report_type === "financial_report"
      ? categories[1]
      : categories[2];
const csvHeads = [
  "Report ID",
  "Report Type",
  "Vehicle",
  "Details",
  "Date Reported",
  "Status",
  "Title",
  "Vendor",
  "Admin Notes",
];
const csvRow = (r: Incident) => [
  r.report_ref,
  formatStatusLabel(r.report_type),
  vehicleName(r.vehicle),
  r.details,
  r.created_at,
  r.status,
  r.title,
  r.vendor?.business_name,
  r.admin_notes,
];

function ReportDetail({
  report: r,
  close,
  save,
}: {
  report: Incident;
  close: () => void;
  save?: () => void;
}) {
  const [notes, setNotes] = useState(r.admin_notes ?? ""),
    [status, setStatus] = useState(r.status);
  const action = useAction();
  return (
    <Modal title={r.title} sub={r.report_ref} close={close} busy={action.busy}>
      <Details
        items={[
          ["Report type", formatStatusLabel(r.report_type)],
          ["Status", <Pill key="state" value={r.status} />],
          ["Vehicle", vehicleName(r.vehicle)],
          ["Vendor", r.vendor?.business_name],
          ["Reported by", r.reporter?.full_name],
          ["Date reported", formatDateTimeShort(r.created_at)],
          ["Booking", r.booking?.booking_ref],
        ]}
      />
      <h3>Details</h3>
      <p className="preserve">{r.details}</p>
      {r.evidence_urls.length > 0 && (
        <section className="documents">
          <h3>Evidence</h3>
          {r.evidence_urls.map((path, i) => (
            <PrivateFile
              key={path + i}
              bucket="incident-evidence"
              path={path}
              name={path.split("?")[0].split("/").pop() || "Evidence file"}
            />
          ))}
        </section>
      )}
      {save ? (
        <form
          className="modal-section"
          onSubmit={(e) => {
            e.preventDefault();
            void action.run(async () => {
              checked(
                await client()
                  .from("incident_reports")
                  .update({ status, admin_notes: notes.trim() || null })
                  .eq("id", r.id)
                  .eq("updated_at", r.updated_at)
                  .select("id")
                  .single(),
              );
            }, save);
          }}
        >
          <Select
            label="Incident status"
            value={status}
            change={setStatus}
            options={[
              ...new Set([
                r.status,
                ...progress.slice(Math.max(0, progress.indexOf(r.status))),
              ]),
            ]}
          />
          <label>
            Administrator notes
            <textarea
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
              rows={4}
            />
          </label>
          <Notice error={action.error} />
          <button
            className="button primary"
            disabled={
              action.busy ||
              (status === r.status && notes === (r.admin_notes ?? ""))
            }
          >
            Save changes
          </button>
        </form>
      ) : (
        <>
          <h3>Administrator notes</h3>
          <p className="preserve">{r.admin_notes ?? "No notes recorded."}</p>
          <div className="actions">
            <button
              className="button secondary"
              onClick={() => exportRows(r.report_ref, csvHeads, [csvRow(r)])}
            >
              <Download size={16} />
              Download report
            </button>
            {incidentTypes.includes(r.report_type) && (
              <Link className="button primary" href={`/incidents?incident=${encodeURIComponent(r.id)}`}>
                Manage incident
              </Link>
            )}
          </div>
        </>
      )}
    </Modal>
  );
}
export function Incidents() {
  const source = useResource(loadIncidents),
    data = (source.data ?? []).filter((r) =>
      incidentTypes.includes(r.report_type),
    );
  const [query, setQuery] = useState(""),
    [type, setType] = useState(""),
    [status, setStatus] = useState("");
  const [incidentId, setIncidentId] = useQueryParam("incident");
  const target = data.find((r) => r.id === incidentId);
  const rows = data.filter(
    (r) =>
      (!type || r.report_type === type) &&
      (!status || r.status === status) &&
      matches(
        query,
        r.title,
        r.report_ref,
        vehicleName(r.vehicle),
        r.vendor?.business_name,
        r.details,
      ),
  );
  return (
    <>
      <Hero
        title="Incident Reports"
        description="Inspect reported incidents, review evidence, and record the resolution."
      />
      <Section title="Incident register">
        <div className="filters">
          <SearchBox
            value={query}
            change={setQuery}
            placeholder="Search report, vehicle, or vendor"
          />
          <Select
            label="Report type"
            all="All types"
            value={type}
            change={setType}
            options={incidentTypes}
          />
          <Select
            label="Status"
            value={status}
            change={setStatus}
            all="All statuses"
            options={[...new Set([...progress, ...data.map((r) => r.status)])]}
          />
        </div>
        <Notice error={source.error} retry={source.refresh} />
        {source.data && incidentId && !target && <Notice error="Incident unavailable." />}
        {(source.data || !source.error) && (
          <PagedTable
            loading={!source.data}
            rows={rows}
            filterKey={[query, type, status].join("|")}
            heads={[
              "Report ID",
              "Incident",
              "Vehicle / Vendor",
              "Date Reported",
              "Status",
              "Action",
            ]}
            render={(r) => (
              <>
                <td className="ref">{r.report_ref}</td>
                <td>
                  <strong>{r.title}</strong>
                  <small>{formatStatusLabel(r.report_type)}</small>
                </td>
                <td>
                  {vehicleName(r.vehicle)}
                  <small>{r.vendor?.business_name}</small>
                </td>
                <td>{formatDateShort(r.created_at)}</td>
                <td>
                  <Pill value={r.status} />
                </td>
                <td>
                  <button className="text-button" onClick={() => setIncidentId(r.id)}>
                    Review incident
                  </button>
                </td>
              </>
            )}
          />
        )}
      </Section>
      {target && (
        <ReportDetail
          key={target.id}
          report={target}
          close={() => setIncidentId("")}
          save={() => {
            setIncidentId("");
            source.refresh();
          }}
        />
      )}
    </>
  );
}
const reportData = async () => {
  const [reports, payments] = await Promise.all([
    loadIncidents(),
    collect(() =>
      client()
        .from("payments")
        .select("amount,paid_at,created_at")
        .eq("status", "paid")
        .order("id"),
    ),
  ]);
  return { reports, payments };
};
const dayFormat = new Intl.DateTimeFormat("en-CA", {
  timeZone: "Asia/Manila",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
});
function localDay(iso: string) {
  const parts = dayFormat.formatToParts(new Date(iso));
  return ["year", "month", "day"]
    .map((field) => parts.find((p) => p.type === field)?.value)
    .join("-");
}

export function Reports() {
  const source = useResource(reportData);
  const [type, setType] = useState(""),
    [status, setStatus] = useState(""),
    [range, setRange] = useState("all");
  const [start, setStart] = useState(""),
    [end, setEnd] = useState(""),
    [target, setTarget] = useState<Incident | null>(null);
  const records = source.data?.reports ?? [];
  const today = localDay(new Date().toISOString());
  const since =
    range === "7" || range === "30"
      ? new Date(
          new Date(today + "T00:00:00Z").getTime() -
            (Number(range) - 1) * 86400000,
        )
          .toISOString()
          .slice(0, 10)
      : "";
  const invalid = range === "custom" && !!start && !!end && start > end;
  function inRange(date: string) {
    const day = localDay(date);
    if (range === "all") return true;
    if (range === "custom")
      return !invalid && (!start || day >= start) && (!end || day <= end);
    return day >= since && day <= today;
  }
  const rows = records.filter(
    (r) =>
      (!type || category(r) === type) &&
      (!status || r.status === status) &&
      inRange(r.created_at),
  );
  const revenue =
    source.data?.payments
      .filter((p) => inRange(p.paid_at ?? p.created_at))
      .reduce((s, p) => s + p.amount, 0) ?? 0;
  const icons = [CarFront, ChartNoAxesCombined, FileWarning, Wallet];
  const heads = [
    "Report ID",
    "Report Type",
    "Vehicle",
    "Details",
    "Date Reported",
    "Status",
    "Action",
  ];
  const cells = (r: Incident) => (
    <>
      <td className="ref">{r.report_ref}</td>
      <td>{formatStatusLabel(r.report_type)}</td>
      <td>{vehicleName(r.vehicle)}</td>
      <td>
        <strong>{r.title}</strong>
        <small>{r.details}</small>
      </td>
      <td>{formatDateShort(r.created_at)}</td>
      <td>
        <Pill value={r.status} />
      </td>
      <td className="no-print">
        <div className="row-actions">
          <button
            title="View report"
            aria-label={"View " + r.report_ref}
            onClick={() => setTarget(r)}
          >
            <Eye size={16} />
          </button>
          <button
            title="Download report"
            aria-label={"Download " + r.report_ref}
            onClick={() => exportRows(r.report_ref, csvHeads, [csvRow(r)])}
          >
            <Download size={16} />
          </button>
        </div>
      </td>
    </>
  );
  return (
    <>
      <Hero
        title="Reports"
        description="This page helps you monitor vehicle updates, financial reports, and incident reports."
      />
      <div className="panel report-filters no-print">
        <div className="filters">
          <Select
            label="Report Type"
            all="All reports"
            value={type}
            change={setType}
            options={categories.map((c) => [c, c])}
          />
          <Select
            label="Status"
            all="All statuses"
            value={status}
            change={setStatus}
            options={[...new Set(records.map((r) => r.status))].sort()}
          />
          <Select
            label="Date Range"
            value={range}
            change={setRange}
            options={[
              ["all", "All time"],
              ["7", "Last 7 days"],
              ["30", "Last 30 days"],
              ["custom", "Custom range"],
            ]}
          />
          <div className="actions">
            <button
              className="button primary"
              disabled={!rows.length}
              onClick={() =>
                exportRows("RentaCarPH-reports", csvHeads, rows.map(csvRow))
              }
            >
              <Download size={16} />
              Export Report
            </button>
            <button
              className="button secondary"
              disabled={!source.data || invalid}
              onClick={() => window.print()}
            >
              <Printer size={16} />
              Print / Save PDF
            </button>
          </div>
        </div>
        {range === "custom" && (
          <div className="filters">
            <label>
              From
              <input
                type="date"
                value={start}
                max={end || undefined}
                onChange={(e) => setStart(e.target.value)}
              />
            </label>
            <label>
              To
              <input
                type="date"
                min={start || undefined}
                value={end}
                onChange={(e) => setEnd(e.target.value)}
              />
            </label>
          </div>
        )}
        {invalid && (
          <Notice error="Choose an end date on or after the start date." />
        )}
      </div>
      <Metrics
        loading={!source.data && !source.error}
        items={[...categories, "Total Revenue"].map((label, i) => ({
          label,
          value: source.data
            ? i === 3
              ? formatPHP(revenue, true)
              : rows.filter((r) => category(r) === label).length
            : "—",
          icon: icons[i],
        }))}
      />
      <Notice error={source.error} retry={source.refresh} />
      <div className="summary-grid">
        {categories.map((c, i) => {
          const Icon = icons[i],
            recent = rows.filter((r) => category(r) === c).slice(0, 3);
          return (
            <Section
              title={c}
              key={c}
              action={<Icon size={17} className="accent" />}
            >
              {!source.data && !source.error ? <FeedSkeleton rows={3} /> : recent.length ? (
                <ul className="summary-list">
                  {recent.map((r) => (
                    <li key={r.id}>
                      <button onClick={() => setTarget(r)}>
                        <strong>{r.title}</strong>
                        <small>{formatDateShort(r.created_at)}</small>
                      </button>
                      <Pill value={r.status} />
                    </li>
                  ))}
                </ul>
              ) : (
                <Empty text="No matching reports." />
              )}
            </Section>
          );
        })}
      </div>
      <Section title="Recent Reports">
        <div className="no-print">
          <PagedTable
            loading={!source.data && !source.error}
            rows={rows}
            filterKey={[type, status, range, start, end].join("|")}
            heads={heads}
            render={cells}
          />
        </div>
        <div className="print-only">
          <p>
            {type || "All reports"} · {status || "All statuses"} ·{" "}
            {range === "custom"
              ? (start || "Beginning") + " – " + (end || "Present")
              : range === "all"
                ? "All time"
                : "Last " + range + " days"}
          </p>
          <Table heads={heads.slice(0, -1)}>
            {rows.map((r) => (
              <tr key={r.id}>{cells(r)}</tr>
            ))}
          </Table>
        </div>
      </Section>
      {target && <ReportDetail report={target} close={() => setTarget(null)} />}
    </>
  );
}
