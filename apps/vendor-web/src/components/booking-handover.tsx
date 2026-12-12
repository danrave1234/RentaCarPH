"use client";

import { useRef, useState } from "react";
import type { Tables } from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { isDefinitiveWriteRejection, isPhotoFile, maxUploadBytes, photoAccept, uploadAttachment } from "@/lib/storage";
import { useAccount } from "./session";
import { useLive } from "./live-data";
import { PrivateAttachment } from "./private-attachment";
import { Alert, Field, useAction } from "./ui";

export type Handover = Tables<"booking_handovers">;
type Stage = "pickup" | "return";
const fuelLevels = ["Empty", "1/4", "1/2", "3/4", "Full"];
const photoLimit = 4;
const stages = ["pickup", "return"] as const;

export function PickupPass({ bookingId, confirmed }: { bookingId: string; confirmed: boolean }) {
  const { refresh } = useLive();
  const [code, setCode] = useState("");
  const [feedback, setFeedback] = useState<{ matched: boolean; text: string }>();
  const { busy, error, run } = useAction();
  async function verify(markOngoing: boolean) {
    setFeedback(undefined);
    const entered = code.trim();
    const qr = /^RENTACARPH:([^:]+):([a-z0-9]{8})$/i.exec(entered);
    if ((qr && qr[1].toLowerCase() !== bookingId.toLowerCase()) || (!qr && !/^[a-z0-9]{8}$/i.test(entered))) {
      setFeedback({ matched: false, text: "Pickup pass mismatch. Enter the 8-character code or this booking’s QR payload." });
      return;
    }
    const { data, error } = await supabase.rpc("verify_booking_handover_code", {
      p_booking_id: bookingId, p_code: entered, p_mark_ongoing: markOngoing,
    });
    if (error) throw error;
    const matched = !!(data && typeof data === "object" && !Array.isArray(data) && data.verified === true);
    const ongoing = matched && data && typeof data === "object" && !Array.isArray(data) && data.status === "ongoing";
    setFeedback({ matched, text: matched
      ? ongoing ? "Pickup pass verified. Booking is ongoing." : "Pickup pass verified."
      : "Pickup pass mismatch. Check the renter’s code and try again." });
    if (ongoing) refresh("bookings", "vehicles", "notifications");
  }
  if (!confirmed && !feedback) return null;
  return (
    <section className="handover-panel">
      <h3>Verify Renter Pickup Pass</h3>
      {confirmed && <form className="form-stack" onSubmit={(e) => { e.preventDefault(); void run(() => verify(false)); }}>
        <Field label="Pickup code or QR payload">
          <input value={code} disabled={busy} maxLength={80} autoComplete="off"
            onChange={(e) => { setCode(e.target.value); setFeedback(undefined); }} />
        </Field>
        <div className="actions">
          <button className="btn" disabled={busy || !code.trim()}>Verify Pass</button>
          <button type="button" className="btn primary" disabled={busy || !code.trim()}
            onClick={() => void run(() => verify(true))}>Verify &amp; Mark Ongoing</button>
        </div>
      </form>}
      {error && <Alert>{error}</Alert>}
      {feedback && (feedback.matched ? <p className="success" role="status">{feedback.text}</p> : <Alert>{feedback.text}</Alert>)}
    </section>
  );
}

export function HandoverChecklist({ bookingId, rows }: { bookingId: string; rows: Handover[] }) {
  const [stage, setStage] = useState<Stage>("pickup");
  const pickup = useAction();
  const returned = useAction();
  return (
    <section className="handover-panel">
      <h3>Pickup &amp; Return Handover Checklist</h3>
      <div className="tabs" aria-label="Handover stage">
        <button aria-pressed={stage === "pickup"} disabled={pickup.busy || returned.busy} onClick={() => setStage("pickup")}>Pickup</button>
        <button aria-pressed={stage === "return"} disabled={pickup.busy || returned.busy} onClick={() => setStage("return")}>Return</button>
      </div>
      {stages.map((item) => <div key={item} hidden={stage !== item}>
        <InspectionForm bookingId={bookingId} stage={item} row={rows.find((row) => row.stage === item)}
          {...(item === "pickup" ? pickup : returned)} />
      </div>)}
    </section>
  );
}

function InspectionForm({ bookingId, stage, row, busy, error, run }: {
  bookingId: string;
  stage: Stage;
  row?: Handover;
} & ReturnType<typeof useAction>) {
  const { user } = useAccount();
  const { refresh } = useLive();
  const [fuel, setFuel] = useState(row?.fuel_level ?? "");
  const [odometer, setOdometer] = useState(row?.odometer_km.toString() ?? "");
  const [notes, setNotes] = useState(row?.condition_notes ?? "");
  const [photos, setPhotos] = useState(row?.photo_urls ?? []);
  const [files, setFiles] = useState<File[]>([]);
  const [selectionError, setSelectionError] = useState("");
  const [saved, setSaved] = useState(false);
  const uploads = useRef(new Map<File, string>());
  const remaining = Math.max(0, photoLimit - photos.length - files.length);

  async function save() {
    setSaved(false);
    const photoUrls = [...photos];
    async function discardNewPhotos() {
      const paths = Array.from(uploads.current.values());
      uploads.current.clear();
      if (paths.length) await supabase.storage.from("handover-photos").remove(paths).catch(() => undefined);
    }
    try {
      for (const file of files) {
        let path = uploads.current.get(file);
        if (!path) {
          path = await uploadAttachment("handover-photos", user.id, bookingId, file);
          uploads.current.set(file, path);
        }
        photoUrls.push(path);
      }
    } catch (error) {
      await discardNewPhotos();
      throw error;
    }
    const { error, status } = await supabase.from("booking_handovers").upsert({
      booking_id: bookingId, stage, recorded_by: user.id, recorded_role: "vendor",
      fuel_level: fuel, odometer_km: Number(odometer), condition_notes: notes.trim() || null, photo_urls: photoUrls,
    }, { onConflict: "booking_id,stage", defaultToNull: false });
    if (error) {
      if (isDefinitiveWriteRejection(error, status)) await discardNewPhotos();
      throw error;
    }
    uploads.current.clear();
    setPhotos(photoUrls);
    setFiles([]);
    setSaved(true);
    refresh("booking_handovers");
  }

  return (
    <form className="form-stack" onChange={() => setSaved(false)}
      onSubmit={(e) => { e.preventDefault(); void run(save); }}>
      {row?.acknowledged_by_renter && <span className="handover-ack">Acknowledged by renter</span>}
      <fieldset className="form-stack" disabled={busy}>
        <div className="form-grid">
          <Field label="Fuel level">
            <select value={fuel} required onChange={(e) => setFuel(e.target.value)}>
              <option value="">Select fuel level</option>
              {fuelLevels.map((level) => <option key={level}>{level}</option>)}
            </select>
          </Field>
          <Field label="Odometer (km)">
            <input type="number" min="0" max="2147483647" step="1" required value={odometer}
              onChange={(e) => setOdometer(e.target.value)} />
          </Field>
        </div>
        <Field label="Condition notes"><textarea rows={2} value={notes} onChange={(e) => setNotes(e.target.value)} /></Field>
        <div className="handover-photos">
          {photos.map((path, index) => <div key={path}>
            <PrivateAttachment bucket="handover-photos" path={path} label={"Walkaround photo " + (index + 1)} />
            <button className="text-btn" type="button" onClick={() => {
              setPhotos((current) => current.filter((photo) => photo !== path)); setSaved(false);
            }}>Remove photo {index + 1}</button>
          </div>)}
          {files.map((file, index) => <div key={index}>
            <span>{file.name}</span>
            <button className="text-btn" type="button" onClick={() => {
              uploads.current.delete(file);
              setFiles((current) => current.filter((_, position) => position !== index));
              setSaved(false);
            }}>Remove photo</button>
          </div>)}
        </div>
        <Field label={`Walkaround photos (${photos.length + files.length}/${photoLimit}) · 10 MB each`}>
          <input type="file" accept={photoAccept} multiple disabled={!remaining} onChange={(e) => {
            const selected = Array.from(e.currentTarget.files ?? []);
            e.currentTarget.value = "";
            if (selected.length > remaining) return setSelectionError(`You can add up to ${remaining} more photos.`);
            if (selected.some(file => !isPhotoFile(file) || !file.size || file.size > maxUploadBytes)) {
              return setSelectionError("Choose nonempty photos up to 10 MB each.");
            }
            setSelectionError("");
            setFiles((current) => [...current, ...selected]);
          }} />
        </Field>
        <div><button className="btn primary">{busy ? "Saving…" : "Save inspection"}</button></div>
      </fieldset>
      {selectionError && <Alert>{selectionError}</Alert>}
      {error && <Alert>{error}</Alert>}
      {saved && <p className="success" role="status">Inspection saved.</p>}
    </form>
  );
}
