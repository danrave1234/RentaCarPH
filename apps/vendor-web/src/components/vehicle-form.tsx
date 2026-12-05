"use client";

import { useState } from "react";
import dynamic from "next/dynamic";
import { Search } from "lucide-react";
import {
  CEBU_CENTER,
  FUEL_TYPES,
  TRANSMISSIONS,
  VEHICLE_CATEGORIES,
  geocodeCebuAddress,
} from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { type Vehicle } from "@/lib/queries";
import { documentAccept, submitDocument, uploadFile } from "@/lib/storage";
import { useAccount } from "./session";
import { Alert, Field, Modal, useAction } from "./ui";
import { useLive } from "./live-data";

const PickupMap = dynamic(() => import("./pickup-map"), {
  ssr: false,
  loading: () => <div className="map skeleton" aria-label="Loading Google Map" />,
});

export function VehicleForm({
  vehicle,
  onClose,
}: {
  vehicle: Vehicle | null;
  onClose: () => void;
}) {
  const { user, vendor } = useAccount();
  const { refresh } = useLive();
  const { run, busy, error } = useAction();
  const [address, setAddress] = useState(vehicle?.pickup_address || "");
  const [lat, setLat] = useState(String(vehicle?.lat ?? CEBU_CENTER.lat));
  const [lng, setLng] = useState(String(vehicle?.lng ?? CEBU_CENTER.lng));
  const [results, setResults] = useState<Awaited<ReturnType<typeof geocodeCebuAddress>>>([]);
  const [searched, setSearched] = useState(false);
  const [searching, setSearching] = useState(false);
  const [savedId, setSavedId] = useState("");
  const [document, setDocument] = useState<File | null>(null);
  function pick(latitude: number, longitude: number) {
    setLat(latitude.toFixed(6));
    setLng(longitude.toFixed(6));
  }
  async function search() {
    setSearching(true);
    try {
      setResults(await geocodeCebuAddress(address.trim(), process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY));
    } catch {
      setResults([]);
    } finally {
      setSearching(false);
      setSearched(true);
    }
  }
  function save(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    const input = (key: string) => String(form.get(key) || "").trim();
    void run(async () => {
      let id = savedId;
      if (!id) {
        let images = vehicle?.images ?? [];
        const photo = form.get("photo") as File | null;
        let path: string | undefined;
        if (photo?.size) {
          path = await uploadFile("vehicle-images", user.id, photo);
          images = [
            supabase.storage.from("vehicle-images").getPublicUrl(path).data.publicUrl,
            ...images,
          ];
        }
        const payload = {
          vendor_id: vendor.id,
          brand: input("brand"),
          model: input("model"),
          year: Number(input("year")),
          plate_number: input("plate_number").toUpperCase(),
          category: input("category"),
          seats: Number(input("seats")),
          transmission: input("transmission"),
          fuel_type: input("fuel_type"),
          daily_rate: Number(input("daily_rate")),
          cdw_rate: Number(input("cdw_rate")),
          pickup_address: address.trim(),
          lat: Number(lat),
          lng: Number(lng),
          description: input("description") || null,
          images,
        };
        const result = vehicle
          ? await supabase
              .from("vehicles")
              .update(payload)
              .eq("vendor_id", vendor.id)
              .eq("id", vehicle.id)
              .select("id")
              .single()
          : await supabase.from("vehicles").insert(payload).select("id").single();
        if (result.error) {
          if (path) await supabase.storage.from("vehicle-images").remove([path]);
          throw result.error;
        }
        id = result.data.id;
        setSavedId(id);
        refresh("vehicles");
      }
      if (document) {
        await submitDocument(user.id, vendor.id, document, "or_cr", id);
        refresh("verification_documents");
      }
      onClose();
    });
  }
  return (
    <Modal title={vehicle ? "Edit vehicle" : "Add vehicle"} onClose={onClose} busy={busy}>
      <form onSubmit={save} className="form-stack">
        {!savedId && (
          <>
            <h3>Vehicle information</h3>
            <div className="form-grid">
              <Field label="Plate number">
                <input required name="plate_number" defaultValue={vehicle?.plate_number} />
              </Field>
              <Field label="Category">
                <select name="category" defaultValue={vehicle?.category}>
                  {VEHICLE_CATEGORIES.map((v) => (
                    <option key={v}>{v}</option>
                  ))}
                </select>
              </Field>
              <Field label="Brand">
                <input required name="brand" defaultValue={vehicle?.brand} />
              </Field>
              <Field label="Model">
                <input required name="model" defaultValue={vehicle?.model} />
              </Field>
              <Field label="Year">
                <input
                  name="year"
                  type="number"
                  min="1900"
                  max={new Date().getFullYear() + 2}
                  defaultValue={vehicle?.year || new Date().getFullYear()}
                  required
                />
              </Field>
              <Field label="Seats">
                <input
                  name="seats"
                  type="number"
                  min="1"
                  max="99"
                  defaultValue={vehicle?.seats || 5}
                  required
                />
              </Field>
              <Field label="Transmission">
                <select name="transmission" defaultValue={vehicle?.transmission}>
                  {TRANSMISSIONS.map((v) => (
                    <option key={v}>{v}</option>
                  ))}
                </select>
              </Field>
              <Field label="Fuel type">
                <select name="fuel_type" defaultValue={vehicle?.fuel_type}>
                  {FUEL_TYPES.map((v) => (
                    <option key={v}>{v}</option>
                  ))}
                </select>
              </Field>
              <Field label="Daily rate (₱)">
                <input
                  name="daily_rate"
                  type="number"
                  step="0.01"
                  min="0.01"
                  defaultValue={vehicle?.daily_rate}
                  required
                />
              </Field>
              <Field label="CDW rate per day (₱)">
                <input
                  name="cdw_rate"
                  type="number"
                  step="0.01"
                  min="0"
                  defaultValue={vehicle?.cdw_rate ?? 0}
                  required
                />
              </Field>
              <Field wide label="Description">
                <textarea name="description" defaultValue={vehicle?.description ?? ""} rows={3} />
              </Field>
              <Field wide label="Vehicle photo">
                <input type="file" name="photo" accept="image/jpeg,image/png,image/webp" />
              </Field>
            </div>
            <h3>Pickup location</h3>
            <Field label="Pickup address">
              <input
                required
                value={address}
                onChange={(e) => {
                  setAddress(e.target.value);
                  setSearched(false);
                  setResults([]);
                }}
              />
            </Field>
            <button
              type="button"
              className="btn self-start"
              disabled={!process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY?.trim() || searching || !address.trim()}
              onClick={search}
            >
              <Search size={16} />
              {searching ? "Searching…" : "Find address in Cebu"}
            </button>
            {results.length > 0 && (
              <div className="address-results">
                {results.map((r) => (
                  <button
                    type="button"
                    key={r.lat + ":" + r.lng}
                    onClick={() => {
                      setAddress(r.display_name);
                      pick(r.lat, r.lng);
                      setResults([]);
                      setSearched(false);
                    }}
                  >
                    {r.display_name}
                  </button>
                ))}
              </div>
            )}
            {searched && results.length === 0 && (
              <small>No address found. Enter the pickup coordinates below.</small>
            )}
            <PickupMap lat={Number.parseFloat(lat)} lng={Number.parseFloat(lng)} onPick={pick} />
            <div className="form-grid">
              <Field label="Latitude">
                <input
                  required
                  type="number"
                  step="any"
                  min="-90"
                  max="90"
                  value={lat}
                  onChange={(e) => setLat(e.target.value)}
                />
              </Field>
              <Field label="Longitude">
                <input
                  required
                  type="number"
                  step="any"
                  min="-180"
                  max="180"
                  value={lng}
                  onChange={(e) => setLng(e.target.value)}
                />
              </Field>
            </div>
          </>
        )}
        {savedId && (
          <p className="success">Vehicle saved. Finish submitting the OR/CR document below.</p>
        )}
        <Field label="OR/CR document (JPEG, PNG, or PDF)">
          <input
            type="file"
            accept={documentAccept}
            onChange={(e) => setDocument(e.target.files?.[0] ?? null)}
          />
        </Field>
        {error && <Alert>{error}</Alert>}
        <div className="actions modal-actions">
          <button type="button" className="btn" onClick={onClose} disabled={busy}>
            Close
          </button>
          <button className="btn primary" disabled={busy}>
            {busy ? "Saving…" : savedId ? "Finish" : "Save vehicle"}
          </button>
        </div>
      </form>
    </Modal>
  );
}
