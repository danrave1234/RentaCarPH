import { supabase } from "./supabase";

export const documentAccept = "image/jpeg,image/png,application/pdf";
export const photoAccept = "image/jpeg,image/png,image/webp";
type Bucket = "avatars" | "vehicle-images" | "kyc-documents" | "incident-evidence";

export function isDefinitiveWriteRejection(error: { code?: unknown }, status: number) {
  const code = typeof error.code === "string" ? error.code : "";
  // A lost connection or an unknown transaction outcome can follow a successful commit.
  if (status === 0 || status === 408 || status === 499 || code.startsWith("08") || code === "40003")
    return false;
  const databaseCode = /^(?:[0-9][0-9A-Z]|P0|F0|HV|XX)[0-9A-Z]{3}$/;
  return (status >= 400 && status < 500) || databaseCode.test(code) || /^PGRST\d{3}$/.test(code);
}

export async function uploadFile(bucket: Bucket, userId: string, file: File) {
  const allowed =
    bucket === "vehicle-images" || bucket === "avatars"
      ? photoAccept.split(",")
      : documentAccept.split(",");
  if (!allowed.includes(file.type)) throw new Error("Choose a supported file type.");
  const name = file.name.replace(/[^a-zA-Z0-9._-]/g, "-") || "upload";
  const prefix = bucket === "avatars" ? "vendor-logo-" : "";
  const path = `${userId}/${prefix}${Date.now()}-${name}`;
  const { error } = await supabase.storage
    .from(bucket)
    .upload(path, file, { contentType: file.type });
  if (error) throw error;
  return path;
}

export async function saveVendorLogo(userId: string, vendorId: string, file: File) {
  const path = await uploadFile("avatars", userId, file);
  const publicUrl = supabase.storage.from("avatars").getPublicUrl(path).data.publicUrl;
  const { error, status } = await supabase.from("vendors")
    .update({ logo_url: publicUrl })
    .eq("id", vendorId)
    .eq("owner_user_id", userId)
    .select("id")
    .single();
  if (error) {
    if (isDefinitiveWriteRejection(error, status)) await supabase.storage.from("avatars").remove([path]);
    throw error;
  }
  return publicUrl;
}

export async function submitDocument(
  userId: string,
  vendorId: string,
  file: File,
  docType: string,
  vehicleId?: string,
) {
  const path = await uploadFile("kyc-documents", userId, file);
  const { error, status } = await supabase.rpc("submit_kyc_document", {
    p_doc_type: docType,
    p_file_path: path,
    p_file_name: file.name,
    p_mime_type: file.type,
    p_vendor_id: vendorId,
    p_vehicle_id: vehicleId,
  });
  if (error) {
    if (isDefinitiveWriteRejection(error, status)) await supabase.storage.from("kyc-documents").remove([path]);
    throw error;
  }
}

export async function viewPrivateFile(bucket: "kyc-documents" | "incident-evidence", path: string) {
  const { data, error } = await supabase.storage.from(bucket).createSignedUrl(path, 60);
  if (error) throw error;
  const a = document.createElement("a");
  a.href = data.signedUrl;
  a.rel = "noopener noreferrer";
  a.target = "_blank";
  a.click();
}
