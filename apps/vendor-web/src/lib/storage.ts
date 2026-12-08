import { supabase } from "./supabase";

export const documentAccept = "image/jpeg,image/png,application/pdf";
export const photoAccept = "image/*,.jpg,.jpeg,.jfif,.png,.webp,.avif,.bmp,.gif";
type Bucket = "avatars" | "vehicle-images" | "kyc-documents" | "incident-evidence";
export type AttachmentBucket = "chat-attachments" | "handover-photos";
const documentImageMimeTypes = ["image/jpeg", "image/png"];
const photoMimeTypes = [...documentImageMimeTypes, "image/webp"];
const maxOriginalPhotoBytes = 2 * 1024 * 1024;
const maxUploadPhotoBytes = 10 * 1024 * 1024;
const maxPhotoDimension = 1600;

export function isPhotoFile(file: File) {
  return file.type.startsWith("image/") ||
    (file.type === "" && /\.(jpe?g|jfif|png|webp|avif|bmp|gif)$/i.test(file.name));
}

export async function preparePhotoFile(file: File, allowedOriginalTypes = photoMimeTypes): Promise<File> {
  if (!isPhotoFile(file)) throw new Error(`“${file.name}” is not an image. Choose a photo file.`);
  if (!file.size) throw new Error(`“${file.name}” is empty. Choose another photo file.`);
  const canKeepOriginal = allowedOriginalTypes.includes(file.type);
  if (file.size <= maxOriginalPhotoBytes && canKeepOriginal) return file;

  const extension = file.name.split(".").pop()?.toLowerCase();
  const subtype = extension === "jpg" || extension === "jfif" ? "jpeg" : extension;
  const source = file.type ? file : file.slice(0, file.size, `image/${subtype}`);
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
    if (!jpeg || jpeg.type !== "image/jpeg" || !jpeg.size || jpeg.size > maxUploadPhotoBytes) {
      throw new Error("Could not produce a JPEG within the upload limit.");
    }
    const name = file.name.replace(/\.[^.]+$/, "") || "photo";
    return new File([jpeg], `${name}.jpg`, { type: jpeg.type });
  } catch (cause) {
    if (canKeepOriginal && file.size <= maxUploadPhotoBytes) return file;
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

export function resolveVehiclePhotoUrl(url: string) {
  if (/^(https?:\/\/|\/)/i.test(url)) return url;
  return supabase.storage.from("vehicle-images").getPublicUrl(url).data.publicUrl;
}

export async function uploadVehiclePhotos(userId: string, files: File[]): Promise<string[]> {
  const bucket = supabase.storage.from("vehicle-images");
  const paths: string[] = [];
  try {
    for (const file of files) {
      paths.push(await uploadFile("vehicle-images", userId, file));
    }
    return paths.map((path) => bucket.getPublicUrl(path).data.publicUrl);
  } catch (error) {
    if (paths.length) await bucket.remove(paths).catch(() => undefined);
    throw error;
  }
}

export async function removeUploadedVehiclePhotos(urls: string[]) {
  if (!urls.length) return;
  const bucket = supabase.storage.from("vehicle-images");
  const prefix = bucket.getPublicUrl("").data.publicUrl;
  const paths = urls.filter((url) => url.startsWith(prefix))
    .map((url) => decodeURIComponent(url.slice(prefix.length)));
  if (paths.length) await bucket.remove(paths).catch(() => undefined);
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
  const prepared = file.type !== "application/pdf" && isPhotoFile(file)
    ? await preparePhotoFile(file, documentImageMimeTypes)
    : file;
  const path = await uploadFile("kyc-documents", userId, prepared);
  const { error, status } = await supabase.rpc("submit_kyc_document", {
    p_doc_type: docType,
    p_file_path: path,
    p_file_name: prepared.name,
    p_mime_type: prepared.type,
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

export async function uploadAttachment(bucket: AttachmentBucket, userId: string, parentId: string, file: File) {
  const pdf = bucket === "chat-attachments" &&
    (file.type === "application/pdf" || (!file.type && /\.pdf$/i.test(file.name)));
  const prepared = pdf ? file : await preparePhotoFile(file);
  if (!prepared.size || prepared.size > 10 * 1024 * 1024) throw new Error("Choose a file up to 10 MB.");
  const type = pdf ? "application/pdf" : prepared.type;
  const extension = pdf ? "pdf" : type === "image/jpeg" ? "jpg" : type.split("/")[1];
  const base = prepared.name.replace(/\.[^.]+$/, "").replace(/[^a-zA-Z0-9_-]/g, "-").slice(0, 100);
  const safeName = `${crypto.randomUUID().slice(0, 8)}_${base || "attachment"}.${extension}`;
  const path = `${userId}/${parentId}/${Date.now()}_${safeName}`;
  const { error } = await supabase.storage.from(bucket).upload(path, prepared, { contentType: type });
  if (error) throw error;
  return path;
}

const attachmentUrls = new Map<string, { expires: number; url: Promise<string> }>();

export function getAttachmentUrl(bucket: AttachmentBucket, path: string, userId: string) {
  if (/^https?:\/\//i.test(path)) return Promise.resolve(path);
  const key = `${userId}/${bucket}/${path}`;
  const now = Date.now();
  const saved = attachmentUrls.get(key);
  if (saved && saved.expires > now) return saved.url;
  for (const [id, entry] of attachmentUrls) if (entry.expires <= now) attachmentUrls.delete(id);
  const url = supabase.storage.from(bucket).createSignedUrl(path, 3600).then(({ data, error }) => {
    if (error) {
      attachmentUrls.delete(key);
      throw error;
    }
    return data.signedUrl;
  });
  attachmentUrls.set(key, { expires: now + 59 * 60_000, url });
  return url;
}
