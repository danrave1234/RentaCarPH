"use client";

import { useCallback, useEffect, useId, useRef, useState, useMemo, useSyncExternalStore } from "react";
import { CachedResource, ResourceCache, STALE_TIME, type Database } from "@rentacarph/shared";
import { client } from "./supabase";

type Failure = { message: string };
type Result<T> = { data: T | null; error: Failure | null };
type PageRequest<T> = {
  range(start: number, end: number): PromiseLike<Result<T[]>>;
};
export function checked<T>(r: Result<T>): T {
  if (r.error) throw new Error(r.error.message);
  if (r.data === null) throw new Error("The requested record is unavailable.");
  return r.data;
}
export async function collect<T>(request: () => PageRequest<T>): Promise<T[]> {
  const result: T[] = [];
  const size = 250;
  for (let offset = 0; ; offset += size) {
    const batch = checked(await request().range(offset, offset + size - 1));
    result.push(...batch);
    if (batch.length < size) return result;
  }
}
export function errorMessage(error: unknown) {
  if (
    error &&
    typeof error === "object" &&
    "message" in error &&
    typeof error.message === "string"
  )
    return error.message;
  return "Unable to complete this request. Please try again.";
}
const adminCache = new ResourceCache();
const loaderKeys = new WeakMap<Function, string>();
let nextKey = 0;
function keyFor(loader: Function) {
  let key = loaderKeys.get(loader);
  if (!key) {
    key = "loader:" + ++nextKey;
    loaderKeys.set(loader, key);
  }
  return key;
}

export function clearAdminCache() {
  adminCache.clear();
}

export function useResource<T>(
  loader: () => Promise<T>,
  key = keyFor(loader),
  { staleTime = STALE_TIME }: { staleTime?: number } = {},
) {
  const resource = useMemo(() => typeof window === "undefined"
    ? new CachedResource<T>() : adminCache.get<T>(key), [key]);
  const entry = useSyncExternalStore(resource.subscribe, resource.snapshot, resource.snapshot);
  useEffect(() => {
    resource.load(loader, errorMessage, staleTime);
  }, [resource, loader, staleTime, entry.requestedRevision]);
  const refresh = useCallback(() => {
    resource.invalidate();
    const overview = keyFor(loadOverview);
    if (key !== overview) adminCache.invalidate(overview);
  }, [resource, key]);
  return { data: entry.data ?? null, error: entry.error, refresh, updatedAt: entry.updatedAt };
}
type Table = keyof Database["public"]["Tables"];
export function useLive(table: Table, refresh: () => void, filter?: string) {
  const id = useId();
  const lastFocus = useRef(0);
  useEffect(() => {
    const db = client();
    const channel = db
      .channel(table + ":" + id)
      .on(
        "postgres_changes",
        { event: "*", schema: "public", table, ...(filter ? { filter } : {}) },
        refresh,
      )
      .subscribe();
    const poll = window.setInterval(() => {
      if (!document.hidden) refresh();
    }, 45000);
    const onFocus = () => {
      const now = Date.now();
      if (now - lastFocus.current < 30_000) return;
      lastFocus.current = now;
      refresh();
    };
    window.addEventListener("focus", onFocus);
    return () => {
      void db.removeChannel(channel);
      clearInterval(poll);
      window.removeEventListener("focus", onFocus);
    };
  }, [id, table, filter, refresh]);
}
export function useAction() {
  const lock = useRef(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  async function run(task: () => Promise<void>, done?: () => void) {
    if (lock.current) return;
    lock.current = true;
    setBusy(true);
    setError("");
    try {
      await task();
      done?.();
    } catch (e) {
      setError(errorMessage(e));
    } finally {
      lock.current = false;
      setBusy(false);
    }
  }
  return { busy, error, run };
}
export function matches(
  query: string,
  ...values: (string | null | undefined)[]
) {
  const needle = query.trim().toLowerCase();
  return values.some((v) => v?.toLowerCase().includes(needle));
}
export const vehicleName = (v: { brand: string; model: string } | null) =>
  v ? v.brand + " " + v.model : "—";

export const bookingsSelect =
  "*,renter:profiles!bookings_renter_id_fkey(full_name,avatar_url,email,phone,kyc_status),vehicle:vehicles(brand,model,plate_number,category),vendor:vendors(business_name,logo_url,business_phone,owner:profiles!vendors_owner_user_id_fkey(avatar_url))" as const;
export const loadBookings = () =>
  collect(() =>
    client()
      .from("bookings")
      .select(bookingsSelect)
      .order("created_at", { ascending: false })
      .order("id"),
  );
export type Booking = Awaited<ReturnType<typeof loadBookings>>[number];
export const loadPayments = () =>
  collect(() =>
    client()
      .from("payments")
      .select(
        "id,payment_ref,method,status,amount,platform_commission,vendor_net,created_at,paid_at,refunded_at,booking:bookings(booking_ref),vendor:vendors(business_name),renter:profiles!payments_renter_id_fkey(full_name)",
      )
      .order("created_at", { ascending: false })
      .order("id"),
  );
export type Payment = Awaited<ReturnType<typeof loadPayments>>[number];
export const loadIncidents = () =>
  collect(() =>
    client()
      .from("incident_reports")
      .select(
        "*,vehicle:vehicles(brand,model,plate_number),vendor:vendors(business_name),booking:bookings(booking_ref),reporter:profiles!incident_reports_reported_by_fkey(full_name)",
      )
      .order("created_at", { ascending: false })
      .order("id"),
  );
export type Incident = Awaited<ReturnType<typeof loadIncidents>>[number];

export async function loadOverview() {
  const db = client();
  const [vendors, customers, vehicles, bookings, payments, recent] =
    await Promise.all([
      db.from("vendors").select("id", { head: true, count: "exact" }),
      db
        .from("profiles")
        .select("id", { head: true, count: "exact" })
        .eq("role", "renter"),
      db.from("vehicles").select("id", { head: true, count: "exact" }),
      db.from("bookings").select("id", { head: true, count: "exact" }),
      collect(() =>
        db.from("payments").select("amount").eq("status", "paid").order("id"),
      ),
      db
        .from("bookings")
        .select(bookingsSelect)
        .order("created_at", { ascending: false })
        .limit(6),
    ]);
  for (const res of [vendors, customers, vehicles, bookings])
    if (res.error) throw new Error(res.error.message);
  return {
    counts: [vendors.count, customers.count, vehicles.count, bookings.count],
    volume: payments.reduce((s, p) => s + p.amount, 0),
    recent: checked(recent),
  };
}
