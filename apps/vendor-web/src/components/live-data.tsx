"use client";

import { createContext, useCallback, useContext, useEffect, useRef, useState, useSyncExternalStore } from "react";
import { ResourceCache, type Tables } from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { noticeGroup } from "@/lib/categories";
import { getNotifications } from "@/lib/queries";
import { browserAlertMode } from "@/lib/browser-push";
import { useAccount, errorText } from "./session";
import { Alert, TableSkeleton } from "./ui";

type Resource<T> = { data: T | undefined; error: string; retry: () => void };
function useResource<T>(cache: ResourceCache, key: string, load: () => Promise<T>): Resource<T> {
  const resource = cache.get<T>(key);
  const entry = useSyncExternalStore(resource.subscribe, resource.snapshot, resource.snapshot);
  useEffect(() => {
    resource.load(load, errorText);
  }, [resource, load, entry.requestedRevision]);
  return { data: entry.data, error: entry.error, retry: resource.invalidate };
}

export function DataView<T>({
  resource,
  skeleton = <TableSkeleton rows={4} cols={4} />,
  children,
}: {
  resource: Resource<T>;
  skeleton?: React.ReactNode;
  children: (data: T) => React.ReactNode;
}) {
  return (
    <>
      {resource.error && (
        <Alert>
          {resource.error}{" "}
          <button onClick={resource.retry} className="text-btn">Try again</button>
        </Alert>
      )}
      {resource.data !== undefined ? children(resource.data) : !resource.error && skeleton}
    </>
  );
}

const LiveData = createContext<{
  cache: ResourceCache;
  refresh: (...keys: string[]) => void;
  notices: Resource<Tables<"notifications">[]>;
  markNoticesRead: (id?: string) => Promise<void>;
  unreadMessages: Resource<number>;
} | null>(null);

export function useLive() {
  const context = useContext(LiveData);
  if (!context) throw new Error("Missing live data provider");
  return context;
}

export function useRows<T>(read: (id: string) => Promise<T>, id: string, table: string) {
  const { cache } = useLive();
  const load = useCallback(() => read(id), [id, read]);
  return useResource(cache, table + ":" + id, load);
}

export function LiveProvider({ children }: { children: React.ReactNode }) {
  const { user, vendor } = useAccount();
  const [cache] = useState(() => new ResourceCache());
  const [popup, setPopup] = useState("");
  const [mountedAt] = useState(Date.now);
  const lastFocus = useRef(0);
  const refresh = useCallback((...keys: string[]) => {
    const tables = new Set(keys);
    if (tables.has("messages")) tables.add("unread");
    cache.invalidateTables(tables);
  }, [cache]);
  const readNotices = useCallback(() => getNotifications(user.id), [user.id]);
  const readUnread = useCallback(async () => {
    const { count, error } = await supabase
      .from("messages")
      .select("id, conversations!inner(vendor_id)", { count: "exact", head: true })
      .eq("conversations.vendor_id", vendor.id)
      .neq("sender_id", user.id)
      .eq("is_read", false);
    if (error) throw error;
    return count ?? 0;
  }, [user.id, vendor.id]);
  const storedNotices = useResource(cache, "notifications:" + user.id, readNotices);
  const [marked, setMarked] = useState<Set<string>>(() => new Set());
  const notices = {
    ...storedNotices,
    data: storedNotices.data
      ?.filter((row) => noticeGroup(String(row.category)) !== "messages")
      .map((n) => marked.has(n.id) ? { ...n, is_read: true } : n),
  };
  useEffect(() => {
    const rows = storedNotices.data;
    if (!rows) return;
    setMarked((previous) => {
      if (!previous.size) return previous;
      const remaining = new Set(rows.filter((n) => !n.is_read && previous.has(n.id)).map((n) => n.id));
      return remaining.size === previous.size ? previous : remaining;
    });
  }, [storedNotices.data]);

  async function markNoticesRead(id?: string) {
    const ids = notices.data?.filter((n) => !n.is_read && (!id || n.id === id)).map((n) => n.id);
    if (!ids?.length) return;
    setMarked((previous) => new Set([...previous, ...ids]));
    try {
      let update = supabase.from("notifications").update({ is_read: true })
        .eq("user_id", user.id).eq("is_read", false);
      if (id) update = update.eq("id", id);
      const { error } = await update;
      if (error) throw error;
    } catch (error) {
      setMarked((previous) => {
        const next = new Set(previous);
        for (const failed of ids) next.delete(failed);
        return next;
      });
      setPopup("Could not mark notifications as read. " + errorText(error));
    } finally {
      refresh("notifications");
    }
  }
  const unreadMessages = useResource(cache, "unread:" + vendor.id, readUnread);
  const alerts = user.user_metadata.vendor_alerts;
  useEffect(() => {
    const notifications = supabase
      .channel("vendor-notifications-" + user.id)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "notifications", filter: "user_id=eq." + user.id },
        (payload) => {
          const row = payload.eventType === "DELETE" ? payload.old : payload.new;
          const group = noticeGroup(String(row.category));
          if (group === "messages") return;
          refresh("notifications", "bookings", "payments", "vehicles", "booking_extensions");
          if (payload.eventType !== "INSERT" || payload.new.is_read || alerts?.[group] === false) return;
          const n = payload.new as Tables<"notifications">;
          setPopup(n.title);
          if (document.visibilityState !== "visible" && "Notification" in window &&
              Notification.permission === "granted" && browserAlertMode(user.id) !== "off") {
            const options = { body: n.body, tag: n.id, data: { url: "/notifications" } };
            try {
              const notification = new Notification(n.title, options);
              notification.onclick = () => { window.focus(); notification.close(); };
            } catch {
              if ("serviceWorker" in navigator) void navigator.serviceWorker.getRegistration("/")
                .then((registration) => registration?.showNotification(n.title, options)).catch(() => undefined);
            }
          }
        },
      );
    const messages = supabase
      .channel("vendor-messages-" + vendor.id)
      .on("postgres_changes", { event: "*", schema: "public", table: "messages" }, () =>
        refresh("messages", "conversations"),
      );
    // A table outside the Realtime publication can fail its channel's join.
    // Keep other vendor tables independent of the two inbox subscriptions.
    const operations = supabase
      .channel("vendor-operations-" + vendor.id)
      .on("postgres_changes", { event: "*", schema: "public", table: "booking_extensions" }, () =>
        refresh("booking_extensions", "bookings"),
      );
    const scopedTables = [
      "bookings",
      "vehicles",
      "payments",
      "conversations",
      "incident_reports",
      "verification_documents",
    ] as const;
    for (const table of scopedTables) {
      operations.on(
        "postgres_changes",
        { event: "*", schema: "public", table, filter: "vendor_id=eq." + vendor.id },
        () => refresh(table),
      );
    }
    const sync = () => refresh("notifications", "messages", "booking_extensions", "booking_handovers", "vehicle_blackouts", "reviews", ...scopedTables);
    const disconnected = new Set<string>();
    function watch(name: string, ...tables: string[]) {
      let first = true;
      return (status: string) => {
        if (status === "SUBSCRIBED") {
          disconnected.delete(name);
          if (!first || Date.now() - mountedAt >= 10_000) refresh(...tables);
          first = false;
        } else {
          disconnected.add(name);
        }
      };
    }
    notifications.subscribe(watch("notifications", "notifications"));
    messages.subscribe(watch("messages", "messages", "conversations"));
    operations.subscribe(watch("operations", "booking_extensions", ...scopedTables));
    const timer = window.setInterval(() => {
      if (disconnected.size && document.visibilityState === "visible") sync();
    }, 30_000);
    function onFocus() {
      const now = Date.now();
      if (now - lastFocus.current < 30_000) return;
      lastFocus.current = now;
      sync();
    }
    window.addEventListener("focus", onFocus);
    return () => {
      window.removeEventListener("focus", onFocus);
      window.clearInterval(timer);
      for (const channel of [notifications, messages, operations])
        void supabase.removeChannel(channel);
    };
  }, [vendor.id, user.id, refresh, alerts, mountedAt]);
  useEffect(() => {
    if (!popup) return;
    const timer = setTimeout(() => setPopup(""), 5500);
    return () => clearTimeout(timer);
  }, [popup]);
  return (
    <LiveData.Provider value={{ cache, refresh, notices, markNoticesRead, unreadMessages }}>
      {children}
      {popup && (
        <div role="status" className="toast">
          {popup}
          <button aria-label="Dismiss notification" onClick={() => setPopup("")}>
            ×
          </button>
        </div>
      )}
    </LiveData.Provider>
  );
}
