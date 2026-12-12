import type { Tables } from "@rentacarph/shared";
import { supabase } from "./supabase";

type Result<T> = { data: T[] | null; error: { message: string } | null };
export async function allRows<T>(page: (start: number, end: number) => PromiseLike<Result<T>>) {
  const rows: T[] = [];
  const size = 250;
  for (let start = 0; ; start += size) {
    const { data, error } = await page(start, start + size - 1);
    if (error) throw error;
    rows.push(...(data ?? []));
    if (!data || data.length < size) return rows;
  }
}

export const getVehicles = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("vehicles")
      .select("*")
      .eq("vendor_id", id)
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getBookings = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("bookings")
      .select(
        "*, vehicle:vehicles(brand,model,category,images,plate_number), renter:profiles!bookings_renter_id_fkey(full_name,phone,email,kyc_status), pending_extensions:booking_extensions(id,requested_return_at,extra_days,additional_amount)",
      )
      .eq("vendor_id", id)
      .eq("pending_extensions.status", "pending")
      .order("created_at", { referencedTable: "pending_extensions" })
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getPayments = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("payments")
      .select(
        "id,payment_ref,method,status,amount,platform_commission,vendor_net,created_at,paid_at,refunded_at,booking:bookings(booking_ref,vehicle_id,vehicle:vehicles(brand,model,plate_number))",
      )
      .eq("vendor_id", id)
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getIncidents = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("incident_reports")
      .select("*, vehicle:vehicles(brand,model,plate_number), booking:bookings(booking_ref)")
      .eq("vendor_id", id)
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getNotifications = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("notifications")
      .select("*")
      .eq("user_id", id)
      .neq("category", "message")
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getConversations = (id: string, userId: string) =>
  allRows((a, b) =>
    supabase
      .from("conversations")
      .select(
        "*, renter:profiles!conversations_renter_id_fkey(id,full_name,email,phone,address,avatar_url,kyc_status,created_at), booking:bookings(booking_ref,status,pickup_at,return_at,vehicle:vehicles(id,brand,model,plate_number,images,daily_rate)), inquired_vehicle:vehicles!conversations_inquired_vehicle_id_fkey(id,brand,model,plate_number,images,daily_rate), unread:messages(id)",
      )
      .eq("vendor_id", id)
      .eq("unread.is_read", false)
      .neq("unread.sender_id", userId)
      .limit(1, { referencedTable: "unread" })
      .order("last_message_at", { ascending: false })
      .order("id")
      .range(a, b),
  );
export const getMessages = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("messages")
      .select("*")
      .eq("conversation_id", id)
      .order("created_at")
      .order("id")
      .range(a, b),
  );
export async function updateBookingStatus(id: string, status: string, dispatch?: boolean, reason?: string) {
  const { error } = await supabase.rpc("vendor_update_booking_status", {
    p_booking_id: id,
    p_status: status,
    p_driver_dispatched: dispatch,
    p_reason: reason,
  });
  if (error) throw error;
}
export const getDocuments = (id: string) =>
  allRows((a, b) =>
    supabase
      .from("verification_documents")
      .select("*")
      .eq("vendor_id", id)
      .order("created_at", { ascending: false })
      .order("id")
      .range(a, b),
  );

export async function getBookingHandovers(id: string) {
  const { data, error } = await supabase.from("booking_handovers").select("*").eq("booking_id", id);
  if (error) throw error;
  return data;
}

export const getBookingPayments = (bookingId: string) =>
  allRows((a, b) => supabase.from("payments").select("id,payment_ref,amount,method,status,paid_at")
    .eq("booking_id", bookingId).order("created_at").order("id").range(a, b));

export const getVehicleBlackouts = (vendorId: string) =>
  allRows((a, b) => supabase.from("vehicle_blackouts").select("*").eq("vendor_id", vendorId)
    .order("start_at").order("id").range(a, b));

export const getFleetBookings = (vendorId: string) =>
  allRows((a, b) => supabase.from("bookings").select("id,vehicle_id,booking_ref,status,pickup_at,return_at,created_at")
    .eq("vendor_id", vendorId).in("status", ["confirmed", "ongoing", "pending"])
    .order("pickup_at").order("id").range(a, b));

export const getVendorReviews = (vendorId: string) =>
  allRows((a, b) => supabase.from("reviews")
    .select("*, renter:profiles!reviews_renter_id_fkey(full_name,avatar_url), vehicle:vehicles(brand,model,plate_number,images)")
    .eq("vendor_id", vendorId).order("created_at", { ascending: false }).order("id").range(a, b));

type BookingRow = Awaited<ReturnType<typeof getBookings>>[number];
export type Booking = Omit<BookingRow, "handover_code"> & { handover_code?: string };
export type Conversation = Awaited<ReturnType<typeof getConversations>>[number];
export type Vehicle = Tables<"vehicles">;
export const vehicleName = (v?: { brand: string; model: string } | null) =>
  v ? [v.brand, v.model].join(" ") : "Vehicle unavailable";
