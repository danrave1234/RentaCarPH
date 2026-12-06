export const BRAND_COLORS = {
  crimsonDark: "#8B0000",
  crimson: "#990000",
  crimsonMid: "#B91C1C",
  crimsonBright: "#DC2626",
  roseSoft: "#FEF2F2",
  roseTint: "#FEE2E2",
  canvas: "#F8F9FA",
} as const;

export const CEBU_CENTER = {
  lat: 10.3157,
  lng: 123.8854,
} as const;

export const VEHICLE_CATEGORIES = [
  "Sedan",
  "Hatchback",
  "SUV",
  "MPV",
  "Van",
  "Pickup",
  "Crossover",
  "Coupe",
  "Luxury",
  "Minibus",
  "Motorcycle",
] as const;
export const TRANSMISSIONS = ["Automatic", "Manual"] as const;
export const FUEL_TYPES = ["Gasoline", "Diesel", "Hybrid", "Electric"] as const;

export const RESERVATION_STATUSES = ["pending_payment", "confirmed", "ongoing", "completed", "cancelled"] as const;

export function reservationFilterStatus(storedStatus: string) {
  return storedStatus === "pending" ? "pending_payment" : storedStatus;
}

export function buildGoogleMapsDirectionsUrl(lat: number, lng: number): string {
  return `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`;
}

export function buildWazeDirectionsUrl(lat: number, lng: number): string {
  return `https://waze.com/ul?ll=${lat},${lng}&navigate=yes`;
}

type AddressResult = { display_name: string; lat: number; lng: number };
const addressCache = new Map<string, AddressResult[]>();

async function fetchGeocode<T>(url: string, signal?: AbortSignal): Promise<T | null> {
  if (signal?.aborted) return null;
  const controller = new AbortController();
  const abort = () => controller.abort();
  signal?.addEventListener("abort", abort, { once: true });
  const timeout = setTimeout(abort, 6000);
  try {
    const response = await fetch(url, { signal: controller.signal });
    return response.ok ? await response.json() : null;
  } catch (error) {
    if (controller.signal.aborted) return null;
    throw error;
  } finally {
    clearTimeout(timeout);
    signal?.removeEventListener("abort", abort);
  }
}

export async function geocodeCebuAddress(
  query: string, apiKey?: string, signal?: AbortSignal,
): Promise<AddressResult[]> {
  const address = query.trim();
  const key = apiKey?.trim();
  if (!key || !address || signal?.aborted) return [];
  const cacheKey = address.toLowerCase();
  const cached = addressCache.get(cacheKey);
  if (cached) return cached;

  const url = "https://maps.googleapis.com/maps/api/geocode/json?address=" + encodeURIComponent(address + ", Cebu, Philippines")
    + "&components=country:PH&bounds=10.12,123.65|10.55,124.12&key=" + encodeURIComponent(key);
  const data = await fetchGeocode<{
    status: string;
    results: { formatted_address: string; geometry: { location: { lat: number; lng: number } } }[];
  }>(url, signal);
  if (!data || (data.status !== "OK" && data.status !== "ZERO_RESULTS")) return [];
  const results = data.results.map(({ formatted_address, geometry }) => ({
    display_name: formatted_address,
    lat: geometry.location.lat,
    lng: geometry.location.lng,
  }));
  addressCache.set(cacheKey, results);
  return results;
}

export async function reverseGeocodeCebu(
  lat: number, lng: number, apiKey?: string, signal?: AbortSignal,
): Promise<string | null> {
  const key = apiKey?.trim();
  if (!key || !Number.isFinite(lat) || Math.abs(lat) > 90 || !Number.isFinite(lng) || Math.abs(lng) > 180) {
    return null;
  }

  try {
    const data = await fetchGeocode<{ status: string; results?: { formatted_address?: string }[] }>(
      `https://maps.googleapis.com/maps/api/geocode/json?latlng=${lat},${lng}&key=${encodeURIComponent(key)}`,
      signal,
    );
    if (data?.status === "OK" && Array.isArray(data.results)) {
      for (const result of data.results) {
        const address = result?.formatted_address;
        if (typeof address === "string" && address.trim()) return address.trim();
      }
    }
  } catch {
    return null;
  }
  return null;
}

export type StatusTone = "green" | "blue" | "amber" | "red" | "gray";

export function getStatusTone(status: string): StatusTone {
  switch (status.toLowerCase()) {
    case "available":
    case "confirmed":
    case "active":
    case "verified":
    case "paid":
    case "completed":
    case "resolved":
    case "approved":
      return "green";
    case "ongoing":
    case "on_rental":
    case "updated":
      return "blue";
    case "pending":
    case "investigating":
      return "amber";
    case "cancelled":
    case "inactive":
    case "rejected":
    case "failed":
    case "open":
    case "in_maintenance":
    case "maintenance":
      return "red";
    default:
      return "gray";
  }
}

export function formatStatusLabel(status: string): string {
  return status
    .replace(/_/g, " ")
    .replace(/\b\w/g, (c) => c.toUpperCase());
}
