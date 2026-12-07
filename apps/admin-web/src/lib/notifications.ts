"use client";

import { useCallback } from "react";
import type { Tables } from "@rentacarph/shared";
import { collect, useAction, useLive, useResource } from "./data";
import { client } from "./supabase";

const alertRoutes = [
  [/incident/i, "/incidents"],
  [/message|conversation/i, "/messages"],
  [/payment|transaction|refund|payout/i, "/transactions"],
  [/booking|reservation|extension|schedule/i, "/reservations"],
  [/vendor|permit/i, "/vendors"],
  [/kyc|customer|renter/i, "/customers"],
  [/vehicle|fleet/i, "/vehicles"],
] as const;

export function alertDestination(alert: Tables<"notifications"> & { related_id?: string | null }) {
  const bookingId = alert.related_id || alert.booking_id;
  const reservation = bookingId
    ? `/reservations?booking=${encodeURIComponent(bookingId)}`
    : "/reservations";
  for (const text of [alert.category, alert.title]) {
    const match = alertRoutes.find(([pattern]) => pattern.test(text));
    if (match) return match[1] === "/reservations" ? reservation : match[1];
  }
  return alert.booking_id ? reservation : "/dashboard";
}

export function useAdminNotifications(adminId: string) {
  const load = useCallback(
    async () => {
      const rows = await collect(() =>
        client()
          .from("notifications")
          .select("*")
          .eq("user_id", adminId)
          .neq("category", "message")
          .order("created_at", { ascending: false })
          .order("id"),
      );
      return rows.filter((n) => !/^(message|messages|chat)$/i.test(n.category));
    },
    [adminId],
  );
  const source = useResource(load, "notifications:" + adminId);
  const action = useAction();
  useLive("notifications", source.refresh, "user_id=eq." + adminId);

  function markRead(id?: string, onSuccess?: () => void) {
    void action.run(async () => {
      let query = client()
        .from("notifications")
        .update({ is_read: true })
        .eq("user_id", adminId)
        .eq("is_read", false);
      if (id) query = query.eq("id", id);
      const result = await query;
      if (result.error) throw result.error;
      source.refresh();
    }, onSuccess);
  }

  return { source, action, markRead };
}
