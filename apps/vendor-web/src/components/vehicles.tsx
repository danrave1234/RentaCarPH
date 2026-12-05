"use client";

import { useState } from "react";
import { CarFront, Fuel, MapPin, Pencil, Plus, Settings2, Trash2, Users } from "lucide-react";
import { formatPHP } from "@rentacarph/shared";
import { getVehicles, vehicleName, type Vehicle } from "@/lib/queries";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Modal, Status, VehiclePhoto, useAction, FleetGridSkeleton } from "./ui";
import { VehicleForm } from "./vehicle-form";

const options = [
  ["available", "Available"],
  ["on_rental", "On Rental"],
  ["maintenance", "In Maintenance"],
];
export function Vehicles() {
  const { vendor } = useAccount();
  const vehicles = useRows(getVehicles, vendor.id, "vehicles");
  const { refresh } = useLive();
  const [editing, setEditing] = useState<Vehicle | "new" | null>(null);
  const [deleting, setDeleting] = useState<Vehicle | null>(null);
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
      <DataView resource={vehicles} skeleton={<FleetGridSkeleton count={3} />}>
        {(rows) =>
          rows.length === 0 ? (
            <section className="card">
              <Empty icon={CarFront} title="Your fleet is empty">
                Add your first vehicle to start a listing.
              </Empty>
            </section>
          ) : (
            <div className="fleet-grid">
              {rows.map((v) => (
                <article className="card vehicle-card" key={v.id}>
                  <div className="vehicle-cover">
                    <VehiclePhoto url={v.images[0]} name={vehicleName(v)} large />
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
                        value={v.status === "in_maintenance" ? "maintenance" : v.status}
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
                        onClick={() => setEditing(v)}
                      >
                        <Pencil size={16} />
                      </button>
                      <button
                        className="icon-btn danger"
                        aria-label={"Delete " + v.plate_number}
                        title="Delete vehicle"
                        onClick={() => setDeleting(v)}
                      >
                        <Trash2 size={16} />
                      </button>
                    </div>
                  </div>
                </article>
              ))}
            </div>
          )
        }
      </DataView>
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
