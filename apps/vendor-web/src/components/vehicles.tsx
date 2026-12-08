"use client";

import { useRef, useState } from "react";
import { IconCamera as Camera, IconCar as CarFront, IconGasStation as Fuel, IconMapPin as MapPin, IconPencil as Pencil, IconPlus as Plus, IconSearch as Search, IconAdjustmentsHorizontal as Settings2, IconTrash as Trash2, IconUsers as Users } from "@tabler/icons-react";
import { formatPHP } from "@rentacarph/shared";
import { getVehicles, vehicleName, type Vehicle } from "@/lib/queries";
import { isDefinitiveWriteRejection, photoAccept, removeUploadedVehiclePhotos, uploadVehiclePhotos } from "@/lib/storage";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Modal, Status, VehiclePhoto, useAction, FleetGridSkeleton } from "./ui";
import { VehicleForm } from "./vehicle-form";
import { BlockDates, FleetCalendar } from "./fleet-calendar";

const options = [
  ["available", "Available"],
  ["on_rental", "On Rental"],
  ["maintenance", "In Maintenance"],
];
const availabilityKey = (status: string) => status === "in_maintenance" ? "maintenance" : status;

function VehiclePhotoPicker({ hasPhotos, uploading, disabled, onSelect }: {
  hasPhotos: boolean;
  uploading: boolean;
  disabled: boolean;
  onSelect: (files: File[]) => void;
}) {
  const inputRef = useRef<HTMLInputElement>(null);
  const label = uploading ? "Uploading…" : hasPhotos ? "Change photo" : "Add photo";
  return (
    <div className="vehicle-photo-picker">
      <input
        ref={inputRef}
        type="file"
        accept={photoAccept}
        multiple
        hidden
        disabled={disabled}
        onChange={(e) => {
          const files = Array.from(e.currentTarget.files ?? []);
          e.currentTarget.value = "";
          if (files.length) onSelect(files);
        }}
      />
      <button type="button" className={hasPhotos && !uploading ? "icon-btn" : "btn"}
        title={label} aria-label={label} disabled={disabled} onClick={() => inputRef.current?.click()}>
        <Camera size={17} aria-hidden="true" />
        {(!hasPhotos || uploading) && <span>{label}</span>}
      </button>
      <span className="sr-only" role="status">{uploading ? "Uploading…" : ""}</span>
    </div>
  );
}

export function Vehicles() {
  const { user, vendor } = useAccount();
  const vehicles = useRows(getVehicles, vendor.id, "vehicles");
  const { refresh } = useLive();
  const [editing, setEditing] = useState<Vehicle | "new" | null>(null);
  const [deleting, setDeleting] = useState<Vehicle | null>(null);
  const [query, setQuery] = useState("");
  const [availability, setAvailability] = useState("all");
  const [calendar, setCalendar] = useState(false);
  const [block, setBlock] = useState<{ vehicleId: string; startDay?: number }>();
  const [uploadingVehicleId, setUploadingVehicleId] = useState("");
  const term = query.trim().toLowerCase();
  const { busy, error, run } = useAction();
  async function setStatus(v: Vehicle, status: string) {
    const update = (value: string) =>
      supabase
        .from("vehicles")
        .update({ status: value })
        .eq("id", v.id)
        .eq("vendor_id", vendor.id)
        .select("id")
        .single();
    let result = await update(status);
    if (status === "maintenance" && result.error?.code === "23514")
      result = await update("in_maintenance");
    if (result.error) throw result.error;
    refresh("vehicles");
  }

  function addVehiclePhotos(vehicle: Vehicle, files: File[]) {
    void run(async () => {
      setUploadingVehicleId(vehicle.id);
      try {
        const newUrls = await uploadVehiclePhotos(user.id, files);
        // The card can still show an older snapshot while the fleet refreshes.
        const { data, error } = await supabase.from("vehicles").select("images")
          .eq("id", vehicle.id).eq("vendor_id", vendor.id).single();
        if (error) {
          await removeUploadedVehiclePhotos(newUrls);
          throw error;
        }
        const result = await supabase.from("vehicles")
          .update({ images: [...newUrls, ...data.images] })
          .eq("id", vehicle.id).eq("vendor_id", vendor.id).select("id").single();
        if (result.error) {
          if (isDefinitiveWriteRejection(result.error, result.status)) await removeUploadedVehiclePhotos(newUrls);
          throw result.error;
        }
        refresh("vehicles");
      } finally {
        setUploadingVehicleId("");
      }
    });
  }
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Your fleet</h2>
          <p>Manage vehicle listings, pickup locations, and availability.</p>
        </div>
        <button className="btn primary" onClick={() => setEditing("new")}>
          <Plus size={17} />
          Add vehicle
        </button>
      </div>
      {error && !deleting && <Alert>{error}</Alert>}
      <div className="tabs" aria-label="Fleet view">
        <button aria-pressed={!calendar} onClick={() => setCalendar(false)}>Fleet List</button>
        <button aria-pressed={calendar} onClick={() => setCalendar(true)}>Schedule Calendar</button>
      </div>
      {!calendar && <div className="card toolbar">
        <label className="search">
          <Search size={18} />
          <input type="search" aria-label="Search by plate, make, or model" placeholder="Search by plate, make, or model"
            value={query} onChange={(e) => setQuery(e.target.value)} />
        </label>
        <select aria-label="Fleet availability" value={availability} onChange={(e) => setAvailability(e.target.value)}>
          <option value="all">All availability</option>
          {options.map(([key, label]) => <option key={key} value={key}>{label}</option>)}
        </select>
      </div>}
      <DataView resource={vehicles} skeleton={<FleetGridSkeleton count={3} />}>
        {(rows) => {
          if (calendar) return <FleetCalendar vehicles={rows} block={(vehicleId, startDay) => setBlock({ vehicleId, startDay })} />;
          const filtered = rows.filter((v) =>
            (availability === "all" || availabilityKey(v.status) === availability) &&
            [v.plate_number, vehicleName(v)].some((s) => s.toLowerCase().includes(term))
          );
          return rows.length === 0 ? (
            <section className="card">
              <Empty icon={CarFront} title="Your fleet is empty">
                Add your first vehicle to start a listing.
              </Empty>
            </section>
          ) : filtered.length === 0 ? (
            <section className="card"><Empty icon={CarFront} title="No matching vehicles" /></section>
          ) : (
            <div className="fleet-grid">
              {filtered.map((v) => (
                <article className="card vehicle-card" key={v.id}>
                  <div className="vehicle-cover">
                    <VehiclePhoto url={v.images[0]} name={vehicleName(v)} large />
                    <VehiclePhotoPicker hasPhotos={v.images.length > 0} uploading={uploadingVehicleId === v.id}
                      disabled={busy} onSelect={(files) => addVehiclePhotos(v, files)} />
                    <Status
                      value={v.status}
                      label={
                        v.status === "maintenance" || v.status === "in_maintenance"
                          ? "In Maintenance"
                          : undefined
                      }
                    />
                  </div>
                  <div className="vehicle-body">
                    <div className="vehicle-meta">
                      <span>
                        {v.year} · {v.category}
                      </span>
                      <b>{v.plate_number}</b>
                    </div>
                    <h3>{vehicleName(v)}</h3>
                    <div className="specs">
                      <span>
                        <Users />
                        {v.seats} seats
                      </span>
                      <span>
                        <Settings2 />
                        {v.transmission}
                      </span>
                      <span>
                        <Fuel />
                        {v.fuel_type}
                      </span>
                    </div>
                    <p className="vehicle-address">
                      <MapPin size={15} />
                      {v.pickup_address}
                    </p>
                    <div className="vehicle-rates">
                      <strong>
                        {formatPHP(v.daily_rate, true)}
                        <small> / day</small>
                      </strong>
                      <span>CDW {formatPHP(v.cdw_rate, true)} / day</span>
                    </div>
                    <div className="vehicle-controls">
                      <select
                        aria-label={"Availability of " + v.plate_number}
                        value={availabilityKey(v.status)}
                        disabled={busy}
                        onChange={(e) => void run(() => setStatus(v, e.target.value))}
                      >
                        {options.map(([key, label]) => (
                          <option key={key} value={key}>
                            {label}
                          </option>
                        ))}
                      </select>
                      <button
                        className="icon-btn"
                        aria-label={"Edit " + v.plate_number}
                        title="Edit vehicle"
                        disabled={uploadingVehicleId === v.id}
                        onClick={() => setEditing(v)}
                      >
                        <Pencil size={16} />
                      </button>
                      <button
                        className="icon-btn danger"
                        aria-label={"Delete " + v.plate_number}
                        title="Delete vehicle"
                        disabled={uploadingVehicleId === v.id}
                        onClick={() => setDeleting(v)}
                      >
                        <Trash2 size={16} />
                      </button>
                    </div>
                    <button className="btn" onClick={() => setBlock({ vehicleId: v.id })}>Block Dates</button>
                  </div>
                </article>
              ))}
            </div>
          );
        }}
      </DataView>
      {block && vehicles.data && <BlockDates vehicles={vehicles.data} {...block} close={() => setBlock(undefined)} />}
      {editing && (
        <VehicleForm
          vehicle={editing === "new" ? null : editing}
          onClose={() => setEditing(null)}
        />
      )}
      {deleting && (
        <Modal title="Delete vehicle?" onClose={() => setDeleting(null)} busy={busy}>
          <p>
            Remove {vehicleName(deleting)} ({deleting.plate_number}) from your fleet? This
            permanently deletes its listing.
          </p>
          {error && <Alert>{error}</Alert>}
          <div className="actions modal-actions">
            <button className="btn" disabled={busy} onClick={() => setDeleting(null)}>
              Keep vehicle
            </button>
            <button
              className="btn primary"
              disabled={busy}
              onClick={() =>
                void run(async () => {
                  const { error } = await supabase
                    .from("vehicles")
                    .delete()
                    .eq("vendor_id", vendor.id)
                    .eq("id", deleting.id)
                    .select("id")
                    .single();
                  if (error) throw error;
                  refresh("vehicles");
                  setDeleting(null);
                })
              }
            >
              Delete vehicle
            </button>
          </div>
        </Modal>
      )}
    </div>
  );
}
