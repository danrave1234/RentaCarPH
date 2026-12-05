"use client";

import { createContext, useCallback, useContext, useEffect, useState } from "react";
import type { Tables } from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { noticeGroup } from "@/lib/categories";
import { getNotifications } from "@/lib/queries";
import { useAccount, errorText } from "./session";
import { Alert, Loading } from "./ui";

type Resource<T> = { data: T | undefined; error: string; retry: () => void };
function useResource<T>(load: () => Promise<T>, revision: number): Resource<T> {
  const [state, setState] = useState<{ data?: T; error: string; source?: typeof load }>({
    error: "",
  });
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let active = true;
    load()
      .then((data) => {
        if (active) setState({ data, error: "", source: load });
      })
      .catch((error) => {
        if (active)
          setState((previous) => ({
            data: previous.source === load ? previous.data : undefined,
            error: errorText(error),
            source: load,
          }));
      });
    return () => {
      active = false;
    };
  }, [load, revision, attempt]);
  return {
    data: state.source === load ? state.data : undefined,
    error: state.source === load ? state.error : "",
    retry: () => setAttempt((v) => v + 1),
  };
}

export function DataView<T>({
  resource,
  children,
}: {
  resource: Resource<T>;
  children: (data: T) => React.ReactNode;
}) {
  if (resource.error)
    return (
      <Alert>
        {resource.error}{" "}
        <button onClick={resource.retry} className="text-btn">
          Try again
        </button>
      </Alert>
    );
  if (resource.data === undefined) return <Loading label="Loading…" />;
  return <>{children(resource.data)}</>;
}

const LiveData = createContext<{
  versions: Record<string, number>;
  refresh: (...keys: string[]) => void;
  notices: Resource<Tables<"notifications">[]>;
  unreadMessages: Resource<number>;
} | null>(null);

export function useLive() {
  const context = useContext(LiveData);
  if (!context) throw new Error("Missing live data provider");
  return context;
}

export function useRows<T>(read: (id: string) => Promise<T>, id: string, table: string) {
  const { versions } = useLive();
  const load = useCallback(() => read(id), [id, read]);
  return useResource(load, versions[table] || 0);
}

export function LiveProvider({ children }: { children: React.ReactNode }) {
  const { user, vendor } = useAccount();
  const [versions, setVersions] = useState<Record<string, number>>({});
  const [popup, setPopup] = useState("");
  const refresh = useCallback(
    (...keys: string[]) =>
      setVersions((previous) => {
        const updated = { ...previous };
        for (const key of keys) updated[key] = (updated[key] || 0) + 1;
        return updated;
      }),
    [],
  );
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
  const notices = useResource(readNotices, versions.notifications || 0);
  const unreadMessages = useResource(readUnread, versions.messages || 0);
  const alerts = user.user_metadata.vendor_alerts;
  useEffect(() => {
    const notifications = supabase
      .channel("vendor-notifications-" + user.id)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table: "notifications", filter: "user_id=eq." + user.id },
        (payload) => {
          refresh("notifications", "bookings", "payments", "vehicles", "booking_extensions");
          if (
            payload.eventType === "INSERT" &&
            alerts?.[noticeGroup(String(payload.new.category))] !== false
          )
            setPopup(String(payload.new.title));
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
    const sync = () => refresh("notifications", "messages", "booking_extensions", ...scopedTables);
    const disconnected = new Set<string>();
    function watch(name: string, ...tables: string[]) {
      return (status: string) => {
        if (status === "SUBSCRIBED") {
          disconnected.delete(name);
          refresh(...tables);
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
    window.addEventListener("focus", sync);
    return () => {
      window.removeEventListener("focus", sync);
      window.clearInterval(timer);
      for (const channel of [notifications, messages, operations])
        void supabase.removeChannel(channel);
    };
  }, [vendor.id, user.id, refresh, alerts]);
  useEffect(() => {
    if (!popup) return;
    const timer = setTimeout(() => setPopup(""), 5500);
    return () => clearTimeout(timer);
  }, [popup]);
  return (
    <LiveData.Provider value={{ versions, refresh, notices, unreadMessages }}>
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
