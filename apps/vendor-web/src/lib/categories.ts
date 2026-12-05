import { CalendarDays, CarFront, CreditCard, MessageCircle } from "lucide-react";

export const noticeCategories = [
  { key: "reservations", name: "Reservations", icon: CalendarDays },
  { key: "payments", name: "Payments", icon: CreditCard },
  { key: "vehicle_schedule", name: "Vehicle Schedule", icon: CarFront },
  { key: "messages", name: "Messages", icon: MessageCircle },
] as const;

export function noticeGroup(category: string) {
  if (/reserv|book/i.test(category)) return "reservations";
  if (/pay/i.test(category)) return "payments";
  if (/schedul|vehicle/i.test(category)) return "vehicle_schedule";
  if (/messag|chat/i.test(category)) return "messages";
  return category;
}

export function noticeDestination(notice: {
  category: string;
  title: string;
  booking_id?: string | null;
  related_id?: string | null;
}) {
  const bookingId = notice.booking_id || notice.related_id;
  const reservation = bookingId ? "/reservations?booking=" + encodeURIComponent(bookingId) : "/reservations";
  // Extension requests also arrive under the vehicle schedule category.
  if (bookingId && /extension/i.test(notice.category + " " + notice.title)) return reservation;
  for (const text of [notice.category, notice.title]) {
    if (/verif|permit/i.test(text)) return "/profile";
    if (/incident/i.test(text)) return "/incidents";
    switch (noticeGroup(text)) {
      case "reservations": return reservation;
      case "payments": return "/transactions";
      case "vehicle_schedule": return "/vehicles";
      case "messages": return "/messages";
    }
  }
  return notice.booking_id ? reservation : "/notifications";
}
