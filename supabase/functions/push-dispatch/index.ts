import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

interface PushPayload {
  user_id?: string;
  title?: string;
  body?: string;
  booking_id?: string | null;
  category?: string;
  record?: {
    user_id?: string;
    title?: string;
    body?: string;
    booking_id?: string | null;
    category?: string;
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-webhook-secret",
      },
    });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
    const providedSecret = req.headers.get("x-webhook-secret") ?? "";

    if (webhookSecret && providedSecret !== webhookSecret) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    const payload = (await req.json()) as PushPayload;
    const item = payload.record ?? payload;
    const userId = item.user_id;
    const title = item.title ?? "RentaCarPH Update";
    const body = item.body ?? "";

    if (!userId) {
      return new Response(JSON.stringify({ error: "Missing user_id" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    const admin = createClient(supabaseUrl, serviceRoleKey);
    const { data: subs, error } = await admin
      .from("push_subscriptions")
      .select("id, platform, endpoint, p256dh, auth_secret")
      .eq("user_id", userId);

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    const fcmConfigured = Boolean(Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON"));
    const webPushConfigured = Boolean(Deno.env.get("VAPID_PRIVATE_KEY"));

    return new Response(
      JSON.stringify({
        ok: true,
        user_id: userId,
        subscriptions_found: subs?.length ?? 0,
        fcm_ready: fcmConfigured,
        web_push_ready: webPushConfigured,
        preview: { title, body, category: item.category ?? "system" },
      }),
      {
        status: 200,
        headers: { "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: err instanceof Error ? err.message : "Invalid request" }),
      {
        status: 400,
        headers: { "Content-Type": "application/json" },
      },
    );
  }
});
