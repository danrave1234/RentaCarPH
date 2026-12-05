import "server-only";
import { cache } from "react";
import { cookies } from "next/headers";
import { createServerClient } from "@supabase/ssr";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@rentacarph/shared";

export const adminProfile = cache(async () => {
  const jar = await cookies();
  // SSR 0.6 uses the former schema generic order in its client declaration.
  const db = createServerClient<Database>(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    { cookies: { getAll: () => jar.getAll(), setAll: () => {} } },
  ) as unknown as SupabaseClient<Database>;
  const {
    data: { user },
    error,
  } = await db.auth.getUser();
  if (error && (error.status ?? 0) >= 500) throw error;
  if (!user) return null;
  const profile = await db
    .from("profiles")
    .select("*")
    .eq("id", user.id)
    .maybeSingle();
  if (profile.error)
    throw new Error("Unable to load your administrator profile.");
  return profile.data?.role === "admin" && profile.data.is_active
    ? profile.data
    : null;
});
