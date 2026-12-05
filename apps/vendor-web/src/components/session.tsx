"use client";

import { createContext, useContext, useEffect, useState, useCallback, useRef } from "react";
import type { User } from "@supabase/supabase-js";
import type { Tables } from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";

type Account = { user: User; vendor: Tables<"vendors">; profile: Tables<"profiles"> };
type SessionState =
  | { status: "loading" | "guest" }
  | { status: "error" | "denied"; message: string }
  | { status: "ready"; account: Account };

export function errorText(error: unknown) {
  return error && typeof error === "object" && "message" in error
    ? String(error.message)
    : "Could not complete this request. Please try again.";
}

const Session = createContext<{ state: SessionState; reload: () => void } | null>(null);
const deactivated = {
  status: "denied",
  message: "Your vendor account has been deactivated. Contact an administrator for assistance.",
} as const;

async function getAccount(user: User): Promise<SessionState> {
  const [profileResult, vendorResult] = await Promise.all([
    supabase.from("profiles").select("*").eq("id", user.id).maybeSingle(),
    supabase.from("vendors").select("*").eq("owner_user_id", user.id).maybeSingle(),
  ]);
  if (profileResult.error) throw profileResult.error;
  if (vendorResult.error) throw vendorResult.error;
  const profile = profileResult.data;
  if (!profile) {
    await supabase.auth.signOut({ scope: "local" });
    return { status: "guest" };
  }
  let vendor = vendorResult.data;
  if (vendor && vendor.account_status !== "active") return deactivated;
  if ((!vendor && profile.role !== "vendor") || !profile.is_active) {
    return {
      status: "denied",
      message: "An active vendor account is required to access this portal.",
    };
  }
  const metadata = user.user_metadata;
  if (!vendor) {
    const result = await supabase.from("vendors").upsert(
      {
        owner_user_id: user.id,
        business_name: metadata.business_name || profile.full_name,
        business_address: metadata.business_address || "",
        business_email: profile.email,
        business_phone: profile.phone,
      },
      { onConflict: "owner_user_id", ignoreDuplicates: true },
    );
    if (result.error) throw result.error;
    const saved = await supabase.from("vendors").select("*").eq("owner_user_id", user.id).single();
    if (saved.error) throw saved.error;
    vendor = saved.data;
    if (vendor.account_status !== "active") return deactivated;
  }
  // Complete registration after email confirmation when signup did not return a session.
  if (metadata.vendor_setup_pending && metadata.business_address) {
    const updated = await supabase
      .from("vendors")
      .update({
        business_address: metadata.business_address,
        business_phone: metadata.phone,
        business_email: profile.email,
      })
      .eq("id", vendor.id)
      .eq("owner_user_id", user.id)
      .select("*")
      .single();
    if (updated.error) throw updated.error;
    vendor = updated.data;
    if (vendor.account_status !== "active") return deactivated;
    const cleared = await supabase.auth.updateUser({ data: { vendor_setup_pending: false } });
    if (cleared.error) throw cleared.error;
  }
  return { status: "ready", account: { user, profile, vendor } };
}

export function SessionProvider({ children }: { children: React.ReactNode }) {
  const [state, setState] = useState<SessionState>({ status: "loading" });
  const [revision, setRevision] = useState(0);
  const reload = useCallback(() => setRevision((v) => v + 1), []);
  const activeId = useRef<string | null>(null);
  useEffect(() => {
    let request = 0;
    let timer: ReturnType<typeof setTimeout>;
    const { data } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === "TOKEN_REFRESHED" && activeId.current === session?.user.id) return;
      const sequence = ++request;
      clearTimeout(timer);
      if (!session) {
        activeId.current = null;
        setState({ status: "guest" });
        return;
      }
      if (activeId.current !== session.user.id) setState({ status: "loading" });
      activeId.current = session.user.id;
      // Supabase holds the auth lock during this callback. Start database work after it returns.
      timer = setTimeout(async () => {
        try {
          const next = await getAccount(session.user);
          if (sequence === request) setState(next);
        } catch (error) {
          if (sequence === request) setState({ status: "error", message: errorText(error) });
        }
      }, 0);
    });
    return () => {
      request++;
      clearTimeout(timer);
      data.subscription.unsubscribe();
    };
  }, [revision]);
  return <Session.Provider value={{ state, reload }}>{children}</Session.Provider>;
}

export function useSession() {
  const value = useContext(Session);
  if (!value) throw new Error("Missing session provider");
  return value;
}
export function useAccount() {
  const { state } = useSession();
  if (state.status !== "ready") throw new Error("A vendor session is required");
  return state.account;
}
