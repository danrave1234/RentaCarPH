const cebuTime = new Intl.DateTimeFormat("en-PH", {
  timeZone: "Asia/Manila", dateStyle: "medium", timeStyle: "short",
});

export const formatCebuTime = (iso: string) => cebuTime.format(new Date(iso));

const cebuDate = new Intl.DateTimeFormat("en-CA", {
  timeZone: "Asia/Manila", year: "numeric", month: "2-digit", day: "2-digit",
});

export function cebuDateKey(iso: string) {
  const parts = cebuDate.formatToParts(new Date(iso));
  return ["year", "month", "day"].map((field) => parts.find((part) => part.type === field)?.value).join("-");
}

