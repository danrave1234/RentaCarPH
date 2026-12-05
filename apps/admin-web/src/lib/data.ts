"use client";

import { useCallback, useEffect, useId, useRef, useState } from "react";
import type { Database } from "@rentacarph/shared";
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
export function useResource<T>(loader: () => Promise<T>) {
  const [data, setData] = useState<T | null>(null);
  const [error, setError] = useState("");
  const [version, setVersion] = useState(0);
  const refresh = useCallback(() => setVersion((v) => v + 1), []);
  useEffect(() => {
    let current = true;
    setError("");
    void loader()
      .then((value) => {
        if (current) setData(value);
      })
      .catch((err) => {
        if (current) setError(errorMessage(err));
      });
    return () => {
      current = false;
    };
  }, [loader, version]);
  return { data, error, refresh };
}
type Table = keyof Database["public"]["Tables"];
export function useLive(table: Table, refresh: () => void, filter?: string) {
  const id = useId();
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
    window.addEventListener("focus", refresh);
    return () => {
      void db.removeChannel(channel);
      clearInterval(poll);
      window.removeEventListener("focus", refresh);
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
  "*,renter:profiles!bookings_renter_id_fkey(full_name,email,phone,kyc_status),vehicle:vehicles(brand,model,plate_number,category),vendor:vendors(business_name,business_phone)" as const;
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
        "*,booking:bookings(booking_ref,vehicle:vehicles(brand,model)),vendor:vendors(business_name),renter:profiles!payments_renter_id_fkey(full_name)",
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
