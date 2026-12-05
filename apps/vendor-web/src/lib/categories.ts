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

export function noticeDestination(notice: { category: string; title: string; booking_id: string | null }) {
  for (const text of [notice.category, notice.title]) {
    if (/verif|permit/i.test(text)) return "/profile";
    if (/incident/i.test(text)) return "/incidents";
    switch (noticeGroup(text)) {
      case "reservations": return "/reservations";
      case "payments": return "/transactions";
      case "vehicle_schedule": return "/vehicles";
      case "messages": return "/messages";
    }
  }
  return notice.booking_id ? "/reservations" : "/notifications";
}
