import { supabase } from "./supabase";

const preferenceKey = (userId: string) => `rentacarph:browser-alerts:${userId}`;
export type BrowserAlertMode = "off" | "live" | "push";

export function browserAlertMode(userId: string): BrowserAlertMode {
  const saved = localStorage.getItem(preferenceKey(userId));
  return saved === "live" || saved === "push" ? saved : "off";
}

export async function enableBrowserAlerts(userId: string): Promise<BrowserAlertMode> {
  if (!("Notification" in window) || !("serviceWorker" in navigator))
    throw new Error("Browser alerts require a supported browser and a secure connection.");
  const permission = await Notification.requestPermission();
  if (permission !== "granted") throw new Error("Allow notifications in your browser’s site settings to enable alerts.");
  await navigator.serviceWorker.register("/sw.js");
  const vapidKey = process.env.NEXT_PUBLIC_WEB_PUSH_VAPID_PUBLIC_KEY?.trim();
  let mode: BrowserAlertMode = "live";
  if (vapidKey && "PushManager" in window) {
    const registration = await navigator.serviceWorker.ready;
    const existing = await registration.pushManager.getSubscription();
    const subscription = existing ?? await registration.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: vapidKey,
    });
    const { keys } = subscription.toJSON();
    const { error } = await supabase.from("push_subscriptions").upsert({
      user_id: userId, platform: "web_push", endpoint: subscription.endpoint,
      p256dh: keys?.p256dh, auth_secret: keys?.auth, user_agent: navigator.userAgent,
    }, { onConflict: "user_id,endpoint" });
    if (error) {
      if (!existing) await subscription.unsubscribe().catch(() => undefined);
      throw error;
    }
    mode = "push";
  }
  localStorage.setItem(preferenceKey(userId), mode);
  return mode;
}

export async function disableBrowserAlerts(userId: string) {
  const registration = "serviceWorker" in navigator ? await navigator.serviceWorker.getRegistration("/") : undefined;
  const subscription = await registration?.pushManager?.getSubscription();
  if (subscription) {
    const { error } = await supabase.from("push_subscriptions").delete()
      .eq("user_id", userId).eq("endpoint", subscription.endpoint).eq("platform", "web_push");
    if (error) throw error;
    await subscription.unsubscribe();
  }
  localStorage.removeItem(preferenceKey(userId));
}

