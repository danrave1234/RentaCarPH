self.addEventListener("push", (event) => {
  let payload = {};
  try {
    payload = event.data?.json() ?? {};
  } catch {
    payload = { body: event.data?.text() };
  }
  if (typeof payload !== "object" || !payload) payload = {};
  event.waitUntil(self.registration.showNotification(
    typeof payload.title === "string" ? payload.title : "RentaCarPH Update",
    {
      body: typeof payload.body === "string" ? payload.body : "",
      tag: typeof payload.id === "string" ? payload.id : undefined,
      data: { url: payload.url },
    },
  ));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  event.waitUntil((async () => {
    let destination = new URL("/notifications", self.location.origin);
    try {
      const candidate = new URL(event.notification.data?.url, self.location.origin);
      if (candidate.origin === self.location.origin && event.notification.data?.url) destination = candidate;
    } catch {
      // Invalid links open the portal notifications page.
    }
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    const existing = windows.find((client) => client.url === destination.href);
    if (existing) return existing.focus();
    return self.clients.openWindow(destination.href);
  })());
});
