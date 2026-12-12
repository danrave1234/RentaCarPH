"use client";

import { Suspense, useState } from "react";
import { useSearchParams } from "next/navigation";
import { IconAlertCircle as CircleAlert, IconDownload as Download, IconFileText as FileText, IconPlus as Plus, IconRefresh as Refresh } from "@tabler/icons-react";
import { downloadCsv, formatDateShort, formatStatusLabel } from "@rentacarph/shared";
import { getBookings, getIncidents, getVehicles, vehicleName } from "@/lib/queries";
import { documentAccept, isDefinitiveWriteRejection, uploadFile, viewPrivateFile } from "@/lib/storage";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { useRows, useLive, DataView } from "./live-data";
import { Alert, Empty, Field, Modal, Status, useAction, FeedSkeleton, SkeletonBar } from "./ui";
import { FilePreview } from "./file-preview";

const types = ["damaged_vehicle", "stolen_vehicle", "car_update", "late_return"];
function ReportForm({ close, initialVehicle, initialBooking }: {
  close: () => void;
  initialVehicle: string;
  initialBooking: string;
}) {
  const { vendor, user } = useAccount();
  const vehicles = useRows(getVehicles, vendor.id, "vehicles");
  const bookings = useRows(getBookings, vendor.id, "bookings");
  const [vehicle, setVehicle] = useState(initialVehicle);
  const [booking, setBooking] = useState(initialBooking);
  const [evidence, setEvidence] = useState<File | null>(null);
  const { refresh } = useLive();
  const { error, busy, run } = useAction();
  function submit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    void run(async () => {
      const path = evidence ? await uploadFile("incident-evidence", user.id, evidence) : null;
      const { error, status } = await supabase.from("incident_reports").insert({
        vendor_id: vendor.id,
        reported_by: user.id,
        vehicle_id: String(form.get("vehicle")),
        booking_id: String(form.get("booking") || "") || null,
        title: String(form.get("title")).trim(),
        details: String(form.get("details")).trim(),
        report_type: String(form.get("type")),
        evidence_urls: path ? [path] : [],
      });
      if (error) {
        if (path && isDefinitiveWriteRejection(error, status)) {
          await supabase.storage.from("incident-evidence").remove([path]);
        }
        throw error;
      }
      refresh("incident_reports");
      close();
    });
  }
  return (
    <Modal title="Report incident / maintenance" onClose={close} busy={busy}>
      <DataView resource={vehicles} skeleton={<SkeletonBar height="2.5rem" />}>
        {(fleet) => (
          <DataView resource={bookings} skeleton={<SkeletonBar height="2.5rem" />}>
            {(rows) => (
              <form className="form-stack" onSubmit={submit}>
                <Field label="Vehicle">
                  <select
                    name="vehicle"
                    required
                    value={vehicle}
                    onChange={(e) => {
                      setVehicle(e.target.value);
                      setBooking("");
                    }}
                  >
                    <option value="">Select vehicle</option>
                    {fleet.map((v) => (
                      <option key={v.id} value={v.id}>
                        {vehicleName(v)} · {v.plate_number}
                      </option>
                    ))}
                  </select>
                </Field>
                <Field label="Related booking">
                  <select name="booking" value={booking} onChange={(e) => setBooking(e.target.value)}>
                    <option value="">No related booking</option>
                    {rows
                      .filter((b) => b.vehicle_id === vehicle)
                      .map((b) => (
                        <option key={b.id} value={b.id}>
                          {b.booking_ref} · {b.renter?.full_name}
                        </option>
                      ))}
                  </select>
                </Field>
                <Field label="Report type">
                  <select name="type">
                    {types.map((t) => (
                      <option key={t} value={t}>
                        {formatStatusLabel(t)}
                      </option>
                    ))}
                  </select>
                </Field>
                <Field label="Title">
                  <input name="title" required maxLength={180} />
                </Field>
                <Field label="Details">
                  <textarea name="details" rows={4} required />
                </Field>
                <Field label="Evidence (JPEG, PNG, or PDF up to 10 MB)">
                  <input type="file" name="evidence" accept={documentAccept} disabled={busy}
                    onChange={(e) => setEvidence(e.target.files?.[0] ?? null)} />
                </Field>
                {evidence && <FilePreview file={evidence} />}
                {error && <Alert>{error}</Alert>}
                <div className="actions modal-actions">
                  <button className="btn" type="button" onClick={close} disabled={busy}>
                    Cancel
                  </button>
                  <button className="btn primary" disabled={busy}>
                    {busy ? "Submitting…" : "Submit report"}
                  </button>
                </div>
              </form>
            )}
          </DataView>
        )}
      </DataView>
    </Modal>
  );
}

export function Incidents() {
  return (
    <Suspense fallback={<FeedSkeleton rows={4} />}>
      <IncidentList />
    </Suspense>
  );
}

function IncidentList() {
  const params = useSearchParams();
  const vehicle = params.get("vehicle") || "";
  const booking = params.get("booking") || "";
  const { vendor } = useAccount();
  const { refresh } = useLive();
  const reports = useRows(getIncidents, vendor.id, "incident_reports");
  const [open, setOpen] = useState(false);
  const [search, setSearch] = useState("");
  const [type, setType] = useState("");
  const [status, setStatus] = useState("");
  function closeForm() {
    setOpen(false);
    if (vehicle || booking) {
      const url = new URL(window.location.href);
      url.searchParams.delete("vehicle");
      url.searchParams.delete("booking");
      window.history.replaceState(null, "", url);
    }
  }
  const { error, run } = useAction();
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Incident reports</h2>
          <p>Report vehicle issues and follow their review status.</p>
        </div>
        <div className="actions">
          <button className="btn" onClick={() => refresh("incident_reports")}>
            <Refresh size={17} /> Refresh reports
          </button>
          <button className="btn primary" onClick={() => setOpen(true)}>
            <Plus size={17} /> Report Incident / Maintenance
          </button>
        </div>
      </div>
      {error && <Alert>{error}</Alert>}
      <DataView resource={reports} skeleton={<FeedSkeleton rows={4} />}>
        {(reports) => {
          const term = search.trim().toLowerCase();
          const rows = reports.filter((report) => (
            (!type || report.report_type === type) &&
            (!status || report.status === status) &&
            [report.report_ref, report.title, vehicleName(report.vehicle), report.vehicle?.plate_number]
              .some((text) => text?.toLowerCase().includes(term))
          ));
          function exportIncidents() {
            downloadCsv("vendor-incident-reports.csv", ["Report", "Type", "Title", "Vehicle", "Date", "Status"], rows.map((report) => [
              report.report_ref, formatStatusLabel(report.report_type), report.title,
              vehicleName(report.vehicle), report.created_at, formatStatusLabel(report.status),
            ].map((cell) => /^\s*[=+@-]|^[\t\r\n]/.test(cell) ? "'" + cell : cell)));
          }
          return (
            <section className="card">
              <div className="filters">
                <Field label="Search incidents">
                  <input type="search" value={search} onChange={(event) => setSearch(event.target.value)} />
                </Field>
                <Field label="Report type">
                  <select value={type} onChange={(event) => setType(event.target.value)}>
                    <option value="">All report types</option>
                    {[...new Set(reports.map((report) => report.report_type))].sort().map((value) => (
                      <option key={value} value={value}>{formatStatusLabel(value)}</option>
                    ))}
                  </select>
                </Field>
                <Field label="Status">
                  <select value={status} onChange={(event) => setStatus(event.target.value)}>
                    <option value="">All statuses</option>
                    {[...new Set(reports.map((report) => report.status))].sort().map((value) => (
                      <option key={value} value={value}>{formatStatusLabel(value)}</option>
                    ))}
                  </select>
                </Field>
                <button className="btn" onClick={exportIncidents} disabled={!rows.length}>
                  <Download size={17} /> Export incidents CSV
                </button>
              </div>
              {!rows.length ? (
                <Empty title={reports.length ? "No incidents match these filters" : "No incidents reported"} icon={CircleAlert} />
              ) : (
                rows.map((r) => (
                  <article className="incident" key={r.id}>
                    <span className="icon-box">
                      <CircleAlert size={20} />
                    </span>
                    <div className="grow">
                      <div className="spread">
                        <span className="overline">
                          {r.report_ref} · {formatStatusLabel(r.report_type)}
                        </span>
                        <Status value={r.status} />
                      </div>
                      <h3>{r.title}</h3>
                      <p className="pre-line">{r.details}</p>
                      <small>
                        {vehicleName(r.vehicle)} · {r.vehicle?.plate_number}{" "}
                        {r.booking && " · " + r.booking.booking_ref} · {formatDateShort(r.created_at)}
                      </small>
                      {r.admin_notes && (
                        <p>
                          <b>Review notes</b> {r.admin_notes}
                        </p>
                      )}
                      {r.evidence_urls.map((path, i) => (
                        <button
                          className="text-btn"
                          key={path}
                          onClick={() => void run(() => viewPrivateFile("incident-evidence", path))}
                        >
                          <FileText size={15} />
                          View evidence {i + 1}
                        </button>
                      ))}
                    </div>
                  </article>
                ))
              )}
            </section>
          );
        }}
      </DataView>
      {(open || vehicle || booking) && (
        <ReportForm key={vehicle + "/" + booking} initialVehicle={vehicle} initialBooking={booking} close={closeForm} />
      )}
    </div>
  );
}
