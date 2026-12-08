"use client";

import { useCallback, useEffect } from "react";
import { IconExternalLink as ExternalLink, IconFileText as FileText } from "@tabler/icons-react";
import { formatDateShort, formatStatusLabel } from "@rentacarph/shared";
import { checked, useResource } from "@/lib/data";
import { client } from "@/lib/supabase";
import { DocumentSkeleton, Empty, Load, Pill } from "./ui";

export function PrivateFile({
  bucket,
  path,
  name,
  mime = "",
  children,
}: {
  bucket: "kyc-documents" | "incident-evidence";
  path: string;
  name: string;
  mime?: string;
  children?: React.ReactNode;
}) {
  const load = useCallback(async () => {
    const prefix = "/storage/v1/object/";
    let key = path;
    if (/^https?:\/\//i.test(path)) {
      const url = new URL(path),
        backend = new URL(process.env.NEXT_PUBLIC_SUPABASE_URL!);
      const match = ["public", "sign", "authenticated"]
        .map((mode) => prefix + mode + "/" + bucket + "/")
        .find((p) => url.pathname.startsWith(p));
      if (!match || url.origin !== backend.origin)
        throw new Error(
          "This file does not belong to the expected storage bucket.",
        );
      key = decodeURIComponent(url.pathname.slice(match.length));
    } else if (key.startsWith(bucket + "/")) key = key.slice(bucket.length + 1);
    const result = await client()
      .storage.from(bucket)
      .createSignedUrl(key, 3600);
    if (result.error && /not.found|does not exist/i.test(result.error.message))
      return { url: null };
    return { url: checked(result).signedUrl };
  }, [bucket, path]);
  const file = useResource(load, "signed:" + bucket + ":" + path, { staleTime: 50 * 60_000 });
  useEffect(() => {
    if (!file.updatedAt || file.error) return;
    const delay = file.updatedAt + 50 * 60_000 - Date.now();
    if (delay <= 0) return; // A stale entry revalidates on mount.
    const timer = setTimeout(file.refresh, delay);
    return () => clearTimeout(timer);
  }, [file.refresh, file.updatedAt, file.error]);
  const pdf = /pdf/i.test(mime) || /\.pdf$/i.test(name),
    img = /^image\//.test(mime) || /\.(png|jpe?g|webp|gif)$/i.test(name);
  return (
    <article className="document">
      <div className="document-title">
        <FileText size={18} />
        <strong>{name}</strong>
      </div>
      {children}
      {file.error && (
        <div className="file-meta" role="status">
          Preview unavailable.{" "}
          <button className="text-button" onClick={file.refresh}>
            Retry
          </button>
        </div>
      )}
      {file.data?.url ? (
        <>
          {pdf ? (
            <iframe src={file.data.url} title={name} />
          ) : img ? (
            <img src={file.data.url} alt={name} />
          ) : null}
          <a
            className="text-button"
            href={file.data.url}
            target="_blank"
            rel="noreferrer"
          >
            Open file <ExternalLink size={13} />
          </a>
        </>
      ) : file.data ? (
        <span className="metadata-tag">Metadata only · File unavailable</span>
      ) : !file.error && <DocumentSkeleton />}
    </article>
  );
}
const labels: Record<string, string> = {
  drivers_license: "Driver’s License",
  valid_id: "Valid Government ID",
  business_permit: "Business Permit",
  or_cr: "Vehicle OR/CR",
  vehicle_or_cr: "Vehicle OR/CR",
};
export function Documents({
  type,
  id,
}: {
  type: "vendor" | "renter" | "vehicle";
  id: string;
}) {
  const load = useCallback(async () => {
    let q = client().from("verification_documents").select("*");
    if (type === "vendor")
      q = q.eq("vendor_id", id).eq("doc_type", "business_permit");
    else if (type === "renter")
      q = q.eq("user_id", id).in("doc_type", ["drivers_license", "valid_id"]);
    else q = q.eq("vehicle_id", id).eq("doc_type", "or_cr");
    return checked(await q.order("created_at", { ascending: false }));
  }, [type, id]);
  const docs = useResource(load, "docs:" + type + ":" + id);
  return (
    <section className="documents">
      <h3>
        {type === "vehicle" ? "OR/CR documents" : "Verification documents"}
      </h3>
      <Load {...docs} skeleton={<DocumentSkeleton />} />
      {docs.data?.map((d) => (
        <PrivateFile
          key={d.id}
          bucket="kyc-documents"
          path={d.file_path}
          name={d.file_name}
          mime={d.mime_type}
        >
          <div className="doc-details">
            {labels[d.doc_type] ?? formatStatusLabel(d.doc_type)} ·{" "}
            {formatDateShort(d.created_at)} <Pill value={d.status} />
          </div>
          {d.rejection_reason && <p>{d.rejection_reason}</p>}
        </PrivateFile>
      ))}
      {docs.data &&
        (type === "renter"
          ? ["drivers_license", "valid_id"]
              .filter((t) => !docs.data?.some((d) => d.doc_type === t))
              .map((t) => (
                <p className="muted" key={t}>
                  {labels[t]} has not been submitted.
                </p>
              ))
          : !docs.data.length && <Empty text="No documents submitted." />)}
    </section>
  );
}
