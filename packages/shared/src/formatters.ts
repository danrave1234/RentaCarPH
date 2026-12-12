const wholePesos = new Intl.NumberFormat("en-PH", { maximumFractionDigits: 0 });
const pesosWithCents = new Intl.NumberFormat("en-PH", { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export function formatPHP(amount: number | string | null | undefined, withDecimals = false): string {
  const num = Number(amount ?? 0);
  if (!Number.isFinite(num)) return withDecimals ? "₱0.00" : "₱0";
  return `₱${(withDecimals ? pesosWithCents : wholePesos).format(num)}`;
}

export function formatDays(days: number): string {
  return `${days} ${days === 1 ? "day" : "days"}`;
}

const cebuZone = "Asia/Manila";
const dateOptions = { timeZone: cebuZone, month: "short", day: "numeric", year: "numeric" } as const;
const shortDate = new Intl.DateTimeFormat("en-US", dateOptions);
const shortDateTime = new Intl.DateTimeFormat("en-US", { ...dateOptions, hour: "numeric", minute: "2-digit" });

export function formatDateShort(iso: string | null | undefined): string {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "—";
  return shortDate.format(d);
}

export function formatDateTimeShort(iso: string | null | undefined): string {
  if (!iso) return "—";
  const d = new Date(iso);
  if (Number.isNaN(d.getTime())) return "—";
  return shortDateTime.format(d);
}

export function formatDateRange(startIso: string, endIso: string): string {
  const s = new Date(startIso);
  const e = new Date(endIso);
  if (Number.isNaN(s.getTime()) || Number.isNaN(e.getTime())) return "—";
  return shortDate.formatRange(s, e);
}

export function formatRelativeTime(iso: string | null | undefined): string {
  if (!iso) return "";
  const diffMs = Date.now() - new Date(iso).getTime();
  const mins = Math.max(0, Math.floor(diffMs / 60000));
  if (mins < 1) return "Just now";
  if (mins < 60) return `${mins} minute${mins === 1 ? "" : "s"} ago`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs} hour${hrs === 1 ? "" : "s"} ago`;
  const days = Math.floor(hrs / 24);
  if (days < 7) return `${days} day${days === 1 ? "" : "s"} ago`;
  return formatDateShort(iso);
}

export function computeRentalBreakdown(dailyRate: number, cdwRate: number, pickupIso: string, returnIso: string) {
  const start = new Date(pickupIso).getTime();
  const end = new Date(returnIso).getTime();
  const days = Math.max(1, Math.ceil((end - start) / 86400000));
  const rentalSubtotal = Math.round(dailyRate * days * 100) / 100;
  const cdwAmount = Math.round(cdwRate * days * 100) / 100;
  const totalAmount = Math.round((rentalSubtotal + cdwAmount) * 100) / 100;
  return { days, rentalSubtotal, cdwAmount, totalAmount };
}
