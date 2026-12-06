import { supabase } from "./supabase";

export const documentAccept = "image/jpeg,image/png,application/pdf";
export const photoAccept = "image/*,.jpg,.jpeg,.png,.webp";
type Bucket = "avatars" | "vehicle-images" | "kyc-documents" | "incident-evidence";
const photoMimeTypes = ["image/jpeg", "image/png", "image/webp"];
const maxOriginalPhotoBytes = 2 * 1024 * 1024;
const maxPhotoDimension = 1600;

export function isPhotoFile(file: File) {
  return file.type.startsWith("image/") ||
    (file.type === "" && /\.(jpe?g|png|webp)$/i.test(file.name));
}

export async function preparePhotoFile(file: File): Promise<File> {
  if (!isPhotoFile(file)) throw new Error(`“${file.name}” is not an image. Choose a photo file.`);
  if (!file.size) throw new Error(`“${file.name}” is empty. Choose another photo file.`);
  if (file.size <= maxOriginalPhotoBytes && photoMimeTypes.includes(file.type)) return file;

  const extension = file.name.split(".").pop()?.toLowerCase();
  const source = file.type ? file : file.slice(0, file.size, `image/${extension === "jpg" ? "jpeg" : extension}`);
  const url = URL.createObjectURL(source);
  try {
    const image = new Image();
    image.src = url;
    await image.decode();
    const scale = Math.min(1, maxPhotoDimension / Math.max(image.naturalWidth, image.naturalHeight));
    const canvas = document.createElement("canvas");
    canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
    canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
    const context = canvas.getContext("2d");
    if (!context) throw new Error("Canvas is unavailable.");
    context.fillStyle = "#fff";
    context.fillRect(0, 0, canvas.width, canvas.height);
    context.drawImage(image, 0, 0, canvas.width, canvas.height);
    const jpeg = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, "image/jpeg", 0.88));
    if (!jpeg || jpeg.type !== "image/jpeg" || !jpeg.size || jpeg.size > 10 * 1024 * 1024) {
      throw new Error("Could not produce a JPEG within the upload limit.");
    }
    const name = file.name.replace(/\.[^.]+$/, "") || "photo";
    return new File([jpeg], `${name}.jpg`, { type: jpeg.type });
  } catch (cause) {
    throw new Error(`Could not open or convert “${file.name}” in this browser. Try a JPEG, PNG, or WebP photo.`, { cause });
  } finally {
    URL.revokeObjectURL(url);
  }
}

export function isDefinitiveWriteRejection(error: { code?: unknown }, status: number) {
  const code = typeof error.code === "string" ? error.code : "";
  // A lost connection or an unknown transaction outcome can follow a successful commit.
  if (status === 0 || status === 408 || status === 499 || code.startsWith("08") || code === "40003")
    return false;
  const databaseCode = /^(?:[0-9][0-9A-Z]|P0|F0|HV|XX)[0-9A-Z]{3}$/;
  return (status >= 400 && status < 500) || databaseCode.test(code) || /^PGRST\d{3}$/.test(code);
}

export async function uploadFile(bucket: Bucket, userId: string, file: File) {
  const isPhoto = bucket === "vehicle-images" || bucket === "avatars";
  if (!isPhoto && !documentAccept.split(",").includes(file.type)) {
    throw new Error("Choose a supported file type.");
  }
  const prepared = isPhoto ? await preparePhotoFile(file) : file;
  const name = prepared.name.replace(/[^a-zA-Z0-9._-]/g, "-") || "upload";
  const prefix = bucket === "avatars" ? "vendor-logo-" : "";
  const suffix = globalThis.crypto?.randomUUID?.().slice(0, 8) ?? Math.random().toString(36).slice(2, 10);
  const path = `${userId}/${prefix}${Date.now()}-${suffix}-${name}`;
  try {
    const { error } = await supabase.storage
      .from(bucket)
      .upload(path, prepared, { contentType: prepared.type });
    if (error) throw error;
  } catch (cause) {
    if (!isPhoto) throw cause;
    throw new Error(`Could not upload “${file.name}”. Please try again.`, { cause });
  }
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
