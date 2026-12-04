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

export const OPENFREEMAP_STYLE_URL = "https://tiles.openfreemap.org/styles/liberty";

export const VEHICLE_CATEGORIES = ["Sedan", "SUV", "Van", "Pickup"] as const;
export const TRANSMISSIONS = ["Automatic", "Manual"] as const;
export const FUEL_TYPES = ["Gasoline", "Diesel", "Hybrid", "Electric"] as const;

export function buildGoogleMapsDirectionsUrl(lat: number, lng: number): string {
  return `https://www.google.com/maps/dir/?api=1&destination=${lat},${lng}`;
}

export function buildWazeDirectionsUrl(lat: number, lng: number): string {
  return `https://waze.com/ul?ll=${lat},${lng}&navigate=yes`;
}

export async function geocodeCebuAddress(query: string): Promise<Array<{ display_name: string; lat: number; lng: number }>> {
  const url = `https://nominatim.openstreetmap.org/search?format=json&limit=5&countrycodes=ph&q=${encodeURIComponent(query + ", Cebu")}`;
  const res = await fetch(url, {
    headers: { Accept: "application/json" },
  });
  if (!res.ok) return [];
  const data = (await res.json()) as Array<{ display_name: string; lat: string; lon: string }>;
  return data.map((item) => ({
    display_name: item.display_name,
    lat: Number(item.lat),
    lng: Number(item.lon),
  }));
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
