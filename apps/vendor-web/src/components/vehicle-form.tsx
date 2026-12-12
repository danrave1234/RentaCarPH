"use client";

import { useEffect, useRef, useState } from "react";
import dynamic from "next/dynamic";
import { IconPhotoPlus as ImagePlus, IconSearch as Search } from "@tabler/icons-react";
import {
  CEBU_CENTER,
  FUEL_TYPES,
  TRANSMISSIONS,
  VEHICLE_CATEGORIES,
  geocodeCebuAddress,
  reverseGeocodeCebu,
} from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { type Vehicle } from "@/lib/queries";
import {
  isDefinitiveWriteRejection,
  isPhotoFile,
  maxUploadBytes,
  vehiclePhotoLimit,
  photoAccept,
  removeUploadedVehiclePhotos,
  resolveVehiclePhotoUrl,
  submitDocument,
  uploadVehiclePhotos,
} from "@/lib/storage";
import { useAccount } from "./session";
import { Alert, Field, Modal, useAction } from "./ui";
import { useLive } from "./live-data";
import { FilePreview } from "./file-preview";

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
  const [address, setAddress] = useState(vehicle?.pickup_address || vendor.business_address || "");
  const [pin, setPin] = useState({
    lat: vehicle?.lat ?? CEBU_CENTER.lat,
    lng: vehicle?.lng ?? CEBU_CENTER.lng,
  });
  const [results, setResults] = useState<Awaited<ReturnType<typeof geocodeCebuAddress>>>([]);
  const lookupRequest = useRef<AbortController | null>(null);
  const [lookup, setLookup] = useState<"idle" | "searching" | "resolving" | "no-match" | "unresolved">("idle");
  const [savedId, setSavedId] = useState("");
  const [document, setDocument] = useState<File | null>(null);
  const photoInputRef = useRef<HTMLInputElement>(null);
  const documentInputRef = useRef<HTMLInputElement>(null);
  const [savedPhotos, setSavedPhotos] = useState(() => (vehicle?.images ?? []).map((src, id) => ({ src, id })));
  const [photos, setPhotos] = useState<{ id: number; file: File }[]>([]);
  const nextPhotoId = useRef(0);
  const [photoError, setPhotoError] = useState("");
  const [draggingPhotos, setDraggingPhotos] = useState(false);
  const [uploadingPhotos, setUploadingPhotos] = useState(false);
  const alertRef = useRef<HTMLDivElement>(null);

  useEffect(() => () => lookupRequest.current?.abort(), []);
  useEffect(() => {
    if (error) alertRef.current?.scrollIntoView({ block: "nearest" });
  }, [error]);

  function startLookup() {
    lookupRequest.current?.abort();
    const request = new AbortController();
    lookupRequest.current = request;
    return request.signal;
  }

  async function pick(lat: number, lng: number) {
    if (busy) return;
    const signal = startLookup();
    setPin({ lat, lng });
    setResults([]);
    setLookup("resolving");
    const resolved = await reverseGeocodeCebu(lat, lng, process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY, signal);
    if (signal.aborted) return;
    if (resolved) setAddress(resolved);
    setLookup(resolved ? "idle" : "unresolved");
  }
  async function search() {
    if (busy) return;
    const signal = startLookup();
    setLookup("searching");
    setResults([]);
    const matches = await geocodeCebuAddress(address.trim(), process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY, signal)
      .catch(() => []);
    if (signal.aborted) return;
    const first = matches[0];
    if (first) {
      setPin({ lat: first.lat, lng: first.lng });
      setAddress(first.display_name);
    }
    if (matches.length > 1) setResults(matches);
    setLookup(first ? "idle" : "no-match");
  }
  function addPhotos(files: FileList | null) {
    if (busy || !files?.length) return;
    if (photos.length + files.length > vehiclePhotoLimit) {
      setPhotoError(`Select up to ${vehiclePhotoLimit} new photos at a time.`);
      return;
    }
    if (Array.from(files).some(file => file.size > maxUploadBytes)) {
      setPhotoError("Choose photos of 10 MB or less each.");
      return;
    }
    const added: typeof photos = [];
    let invalidFile: File | undefined;
    for (const file of Array.from(files)) {
      if (isPhotoFile(file) && file.size > 0) added.push({ id: nextPhotoId.current++, file });
      else invalidFile ??= file;
    }
    setPhotoError(invalidFile ? `Choose a nonempty image file in place of “${invalidFile.name}”.` : "");
    setPhotos((current) => [...current, ...added]);
  }

  function save(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    const input = (key: string) => String(form.get(key) || "").trim();
    void run(async () => {
      lookupRequest.current?.abort();
      setLookup("idle");
      setResults([]);
      setPhotoError("");
      let id = savedId;
      if (!id) {
        let newUrls: string[] = [];
        if (photos.length) {
          setUploadingPhotos(true);
          try {
            newUrls = await uploadVehiclePhotos(user.id, photos.map(({ file }) => file));
          } finally {
            setUploadingPhotos(false);
          }
        }
        const plate = input("plate_number").toUpperCase();
        const payload = {
          vendor_id: vendor.id,
          brand: input("brand"),
          model: input("model"),
          year: Number(input("year")),
          plate_number: plate,
          category: input("category"),
          seats: Number(input("seats")),
          transmission: input("transmission"),
          fuel_type: input("fuel_type"),
          daily_rate: Number(input("daily_rate")),
          cdw_rate: Number(input("cdw_rate")),
          pickup_address: address.trim(),
          lat: pin.lat,
          lng: pin.lng,
          description: input("description") || null,
          images: [...newUrls, ...savedPhotos.map(({ src }) => src)],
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
          if (isDefinitiveWriteRejection(result.error, result.status)) {
            await removeUploadedVehiclePhotos(newUrls);
          }
          if (result.error.code === "23505" || result.error.message.includes("vehicles_plate_number_key")) {
            throw new Error(`Plate number ${plate} is already registered. Please use a unique plate number.`);
          }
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
            <section
              className={draggingPhotos ? "photo-dropzone is-dragging" : "photo-dropzone"}
              aria-label="Vehicle Listing Photos"
              onDragOver={(e) => {
                if (!e.dataTransfer.types.includes("Files")) return;
                e.preventDefault();
                e.dataTransfer.dropEffect = busy ? "none" : "copy";
                setDraggingPhotos(!busy);
              }}
              onDragLeave={(e) => {
                if (!e.currentTarget.contains(e.relatedTarget as Node | null)) setDraggingPhotos(false);
              }}
              onDrop={(e) => {
                e.preventDefault();
                setDraggingPhotos(false);
                addPhotos(e.dataTransfer.files);
              }}
            >
              <h3>Vehicle Listing Photos</h3>
              <p>Drag or select up to {vehiclePhotoLimit} photos at a time, 10 MB each. The first is the cover.</p>
              <input
                ref={photoInputRef}
                type="file"
                accept={photoAccept}
                multiple
                hidden
                disabled={busy}
                onChange={(e) => {
                  addPhotos(e.currentTarget.files);
                  e.currentTarget.value = "";
                }}
              />
              <button type="button" className="btn primary self-start" disabled={busy}
                onClick={() => photoInputRef.current?.click()}>
                <ImagePlus size={18} aria-hidden="true" /> Select vehicle photos
              </button>
              {photoError && <Alert>{photoError}</Alert>}
              {(photos.length > 0 || savedPhotos.length > 0) && (
                <div className="preview-grid">
                  {photos.map(({ id, file }, index) => (
                    <FilePreview key={id} file={file} image cover={index === 0} disabled={busy}
                      onRemove={() => setPhotos((current) => current.filter((photo) => photo.id !== id))}
                    />
                  ))}
                  {savedPhotos.map(({ id, src }, index) => (
                    <FilePreview key={`saved-${id}`} src={resolveVehiclePhotoUrl(src)} label={`Saved photo ${id + 1}`}
                      cover={photos.length === 0 && index === 0} disabled={busy}
                      onRemove={() => setSavedPhotos((current) => current.filter((photo) => photo.id !== id))}
                    />
                  ))}
                </div>
              )}
            </section>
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
            </div>
            <h3>Pickup location</h3>
            <Field label="Pickup address">
              <input
                required
                disabled={busy}
                value={address}
                onChange={(e) => {
                  lookupRequest.current?.abort();
                  setAddress(e.target.value);
                  setLookup("idle");
                  setResults([]);
                }}
              />
            </Field>
            {lookup === "resolving" && <small role="status">Resolving address from map pin…</small>}
            {lookup === "unresolved" && (
              <small role="status">Couldn’t resolve this pin’s address. Check the pickup address before saving.</small>
            )}
            <button
              type="button"
              className="btn self-start"
              disabled={busy || lookup === "searching" || !address.trim() || !process.env.NEXT_PUBLIC_GOOGLE_MAPS_API_KEY?.trim()}
              onClick={search}
            >
              <Search size={16} />
              {lookup === "searching" ? "Searching…" : "Find on map"}
            </button>
            {results.length > 0 && (
              <div className="address-results">
                {results.map((r) => (
                  <button
                    type="button"
                    key={r.lat + ":" + r.lng}
                    onClick={() => {
                      setAddress(r.display_name);
                      setPin({ lat: r.lat, lng: r.lng });
                      setResults([]);
                    }}
                  >
                    {r.display_name}
                  </button>
                ))}
              </div>
            )}
            {lookup === "no-match" && (
              <small role="status">No address found. Try a more specific address in Cebu.</small>
            )}
            <small>Click on the map or search an address above to place the pickup pin.</small>
            <PickupMap lat={pin.lat} lng={pin.lng} onPick={pick} />
          </>
        )}
        {savedId && (
          <p className="success">Vehicle saved. Finish submitting the OR/CR document below.</p>
        )}
        <section className="compliance-box" aria-label="OR/CR Verification Document">
          <h3>OR/CR document (optional)</h3>
          <p>Only administrators can review this document. It stays off the vehicle listing.</p>
          <input
            ref={documentInputRef}
            type="file"
            accept={`${photoAccept},application/pdf,.pdf`}
            hidden
            disabled={busy}
            onChange={(e) => {
              const file = e.currentTarget.files?.[0];
              if (file) setDocument(file);
              e.currentTarget.value = "";
            }}
          />
          <button type="button" className="btn self-start" disabled={busy}
            onClick={() => documentInputRef.current?.click()}>
            Attach OR/CR file (up to 10 MB)
          </button>
          {document && <FilePreview file={document} image={isPhotoFile(document)} disabled={busy}
            onRemove={() => setDocument(null)} />}
        </section>
        {error && <div ref={alertRef}><Alert>{error}</Alert></div>}
        <div className="actions modal-actions">
          <button type="button" className="btn" onClick={onClose} disabled={busy}>
            Close
          </button>
          <button className="btn primary" disabled={busy}>
            {uploadingPhotos ? "Uploading photos…" : busy ? "Saving…" : savedId ? "Finish" : "Save vehicle"}
          </button>
        </div>
      </form>
    </Modal>
  );
}
