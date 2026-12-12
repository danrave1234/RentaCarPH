"use client";

import { useRef, useState } from "react";
import { IconRosetteDiscountCheck as BadgeCheck, IconBuildingCommunity as Building2, IconFileText as FileText, IconPencil as Pencil, IconBuildingStore as Store, IconUpload as Upload } from "@tabler/icons-react";
import { formatDateShort, formatStatusLabel } from "@rentacarph/shared";
import { getDocuments } from "@/lib/queries";
import { documentAccept, maxAvatarBytes, photoAccept, saveVendorLogo, submitDocument, viewPrivateFile } from "@/lib/storage";
import { supabase } from "@/lib/supabase";
import { useAccount, useSession } from "./session";
import { useRows, useLive, DataView } from "./live-data";
import { Alert, Field, Modal, Status, useAction, FeedSkeleton } from "./ui";
import { FilePreview } from "./file-preview";
import { AvatarCropModal } from "./image-cropper";

function EditBusiness({ close }: { close: () => void }) {
  const { vendor, user } = useAccount();
  const { reload } = useSession();
  const { busy, error, run } = useAction();
  return (
    <Modal title="Edit vendor profile" onClose={close} busy={busy}>
      <form
        className="form-grid"
        onSubmit={(e) => {
          e.preventDefault();
          const fields = new FormData(e.currentTarget);
          const val = (name: string) => String(fields.get(name) || "").trim();
          void run(async () => {
            const { error } = await supabase
              .from("vendors")
              .update({
                business_name: val("name"),
                business_email: val("email"),
                business_phone: val("phone"),
                business_address: val("address"),
                description: val("description") || null,
              })
              .eq("id", vendor.id)
              .eq("owner_user_id", user.id)
              .select("id")
              .single();
            if (error) throw error;
            reload();
            close();
          });
        }}
      >
        <Field wide label="Business name">
          <input name="name" defaultValue={vendor.business_name} required />
        </Field>
        <Field label="Business email">
          <input type="email" name="email" defaultValue={vendor.business_email || ""} />
        </Field>
        <Field label="Business phone">
          <input type="tel" name="phone" defaultValue={vendor.business_phone || ""} />
        </Field>
        <Field wide label="Business address">
          <input name="address" defaultValue={vendor.business_address} required />
        </Field>
        <Field wide label="Business description">
          <textarea name="description" defaultValue={vendor.description || ""} rows={4} />
        </Field>
        {error && (
          <div className="wide">
            <Alert>{error}</Alert>
          </div>
        )}
        <div className="actions wide modal-actions">
          <button className="btn" type="button" disabled={busy} onClick={close}>
            Cancel
          </button>
          <button className="btn primary" disabled={busy}>
            {busy ? "Saving…" : "Save changes"}
          </button>
        </div>
      </form>
    </Modal>
  );
}

export function Profile() {
  const { vendor, profile, user } = useAccount();
  const { reload } = useSession();
  const logoInput = useRef<HTMLInputElement>(null);
  const permitInput = useRef<HTMLInputElement>(null);
  const [logo, setLogo] = useState<File | null>(null);
  const [logoError, setLogoError] = useState("");
  const docs = useRows(getDocuments, vendor.id, "verification_documents");
  const latestPermit = docs.data?.find((d) => d.doc_type === "business_permit");
  const replacing = latestPermit?.status === "rejected";
  const { refresh } = useLive();
  const { error, busy, run } = useAction();
  const [editing, setEditing] = useState(false);
  const [file, setFile] = useState<File | null>(null);
  const [notice, setNotice] = useState("");
  const items = [
    ["Business name", vendor.business_name],
    ["Owner", profile.full_name],
    ["Business email", vendor.business_email || profile.email],
    ["Business phone", vendor.business_phone || profile.phone],
    ["Business address", vendor.business_address],
    ["Registered on", formatDateShort(vendor.registered_at)],
  ];
  const verified = vendor.verification_status === "verified";
  return (
    <div className="page-stack">
      <section className="card profile-banner">
        <span className="store-icon">
          {vendor.logo_url ? <img src={vendor.logo_url} alt="" /> : <Store size={38} />}
        </span>
        <div className="grow">
          <span className="overline">Vendor profile</span>
          <h2>{vendor.business_name}</h2>
          <Status
            value={vendor.verification_status}
            label={
              verified
                ? "Verified Vendor"
                : vendor.verification_status === "pending"
                  ? "Pending Verification"
                  : formatStatusLabel(vendor.verification_status)
            }
          />
        </div>
        <input type="file" ref={logoInput} hidden accept={photoAccept}
          onChange={(e) => {
            const picked = e.target.files?.[0];
            e.target.value = "";
            if (!picked) return;
            if (!picked.size || picked.size > maxAvatarBytes) {
              setLogoError("Choose a nonempty photo up to 5 MB.");
              return;
            }
            setLogoError("");
            setLogo(picked);
          }}
        />
        <div className="profile-photo-upload">
          <button className="btn" aria-describedby="profile-photo-size" onClick={() => logoInput.current?.click()}>
            <Upload size={16} />
            {vendor.logo_url ? "Change Photo" : "Upload Photo"}
          </button>
          <small id="profile-photo-size">512 × 512 px recommended · 5 MB max</small>
          {logoError && <Alert>{logoError}</Alert>}
        </div>
        <button className="btn" onClick={() => setEditing(true)}>
          <Pencil size={16} />
          Edit Profile
        </button>
      </section>
      <section className="card">
        <div className="card-heading">
          <h2>
            <Building2 />
            Business Information
          </h2>
        </div>
        <dl className="info-grid">
          {items.map(([key, value]) => (
            <div key={key}>
              <dt>{key}</dt>
              <dd>{value || "—"}</dd>
            </div>
          ))}
        </dl>
      </section>
      <section className="card">
        <div className="card-heading">
          <h2>
            <FileText />
            Business Description
          </h2>
        </div>
        <p className="card-copy pre-line">{vendor.description || "No description added yet."}</p>
      </section>
      <section className="card">
        <div className="card-heading">
          <h2>
            <BadgeCheck />
            Business Permit
          </h2>
        </div>
        <div className="card-pad">
          <form
            className="permit-form"
            onSubmit={(e) => {
              e.preventDefault();
              const form = e.currentTarget;
              if (!file) return;
              void run(async () => {
                setNotice("");
                await submitDocument(user.id, vendor.id, file, "business_permit");
                refresh("verification_documents");
                form.reset();
                setFile(null);
                setNotice("Business permit submitted for review.");
              });
            }}
          >
            <Field label="Business permit (JPEG, PNG, or PDF up to 10 MB)">
              <input
                ref={permitInput}
                type="file"
                accept={documentAccept}
                required
                disabled={busy}
                onChange={(e) => setFile(e.target.files?.[0] || null)}
              />
            </Field>
            {file && <FilePreview file={file} />}
            <button className="btn primary" disabled={busy || !file}>
              <Upload size={16} />
              {replacing ? "Submit replacement for review" : "Upload permit"}
            </button>
          </form>
          {error && <Alert>{error}</Alert>}
          {notice && (
            <p className="success" role="status">
              {notice}
            </p>
          )}
          <DataView resource={docs} skeleton={<FeedSkeleton rows={2} />}>
            {(rows) =>
              rows
                .filter((d) => d.doc_type === "business_permit")
                .map((d) => (
                  <div className="document-row" key={d.id}>
                    <button
                      className="text-btn"
                      onClick={() => void run(() => viewPrivateFile("kyc-documents", d.file_path))}
                    >
                      <FileText size={16} />
                      {d.file_name}
                    </button>
                    <small>{formatDateShort(d.created_at)}</small>
                    <Status value={d.status} />
                    {d.rejection_reason && <p>{d.rejection_reason}</p>}
                    {replacing && d.id === latestPermit.id && (
                      <button className="btn" disabled={busy} onClick={() => {
                        permitInput.current?.focus();
                        permitInput.current?.click();
                      }}>
                        Replace permit
                      </button>
                    )}
                  </div>
                ))
            }
          </DataView>
        </div>
      </section>
      {editing && <EditBusiness close={() => setEditing(false)} />}
      {logo && (
        <AvatarCropModal
          file={logo}
          onCancel={() => setLogo(null)}
          onConfirm={async (croppedFile) => {
            await saveVendorLogo(user.id, vendor.id, croppedFile);
            reload();
            setLogo(null);
          }}
        />
      )}
    </div>
  );
}
