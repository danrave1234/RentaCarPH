const cebuTime = new Intl.DateTimeFormat("en-PH", {
  timeZone: "Asia/Manila", dateStyle: "medium", timeStyle: "short",
});

export const formatCebuTime = (iso: string) => cebuTime.format(new Date(iso));

