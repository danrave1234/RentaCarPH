# RentaCarPH — Capstone System Architecture, Defense Guide & Future Roadmap

> **Project**: RentaCarPH — Multi-Vendor Car Rental Platform for Cebu City, Philippines  
> **Release Baseline**: Mobile App `v1.0.16` (Android), Vendor Web Portal, Admin Web Portal, Public Showcase Web, Supabase PostgreSQL + Realtime + Storage + Edge Functions

---

## 1. Implemented System Capabilities (Chapters 3 & 4 Reference)

### A. Renter Mobile Application (`apps/mobile`, Flutter / Dart)
- **Authentication & KYC Verification**: Email/password registration with full Cebu street address, password recovery deep-linking, interactive 1:1 (512×512) avatar cropping, and private Driver's License + Valid ID upload (`kyc-documents` bucket) with admin approval gating before booking.
- **Discovery, Date Availability & Favorites**:
  - Cebu City fleet browsing with 11 vehicle categories, price/transmission/fuel/seat filters, **Trip Dates vs. Any Dates** availability toggle (excluding confirmed bookings, active 30-minute pending holds, and vendor maintenance blackouts), **Saved/Favorite Vehicles** (`favorite_vehicles`), and **Google Maps** pickup-point linkage with direct Google Maps / Waze navigation.
  - **Vehicle Details**: Fullscreen pinch-to-zoom photo gallery, live booked/blackout availability strip, verified Rental Partner profile sheet, and customer reviews displaying official **Vendor Responses**.
- **Conflict-Safe Booking, Checkout & Lifecycle**:
  - Availability calendar in Cebu time (`Asia/Manila`) disabling booked and blackout dates, auto-shifting conflicting defaults, and blocking overlapping selections.
  - Atomic booking & payment draft creation (`create_booking_and_payment_draft`) backed by PostgreSQL `btree_gist` exclusion constraints (`bookings_no_overlap`) and automatic **30-minute `pg_cron` expiry** of abandoned `pending` checkouts.
  - **Renter Self-Cancellation** (`renter_cancel_booking`) for pending and pre-pickup confirmed bookings, **Rental Extensions**, **Incident Reporting** with private evidence uploads, and **Post-Rental Reviews**.
- **Handover Trust & Digital Documentation**:
  - **Pickup & Return Vehicle Handover Checklist** (`booking_handovers`): timestamped walkaround photos (`handover-photos` private bucket), fuel level (`Empty`–`Full`), odometer reading (`km`), condition notes, and renter acknowledgment.
  - **QR Pickup Pass** (`RENTACARPH:<booking_id>:<handover_code>`) and **Downloadable Official Cebu Rental Agreement & Receipt PDF** generated on-device.
- **Shopee-Style Real-Time Messaging & Notifications**:
  - Pinned **Booked Vehicle**, **Inquiring About This Vehicle** (persisted via `conversations.inquired_vehicle_id`), or **Direct Chat** context cards; Enter-to-send; private photo attachments (`chat-attachments`); dedicated Messages icon unread badges & conversation unread indicators (kept separate from Notifications so chat never clutters booking/system alerts); and ID-deduplicated Realtime streams.
  - **Closed-App Android Background Notification Sync** (`NotificationPollJobService` via Android `JobScheduler` + persisted `lastNotifiedAt` catch-up) plus verified **zero-redownload in-app APK updater** (`RentaCarPH-update.meta.json`).

### B. Vendor Web Portal (`apps/vendor-web`, Next.js)
- **Fleet & Availability Operations**: Full CRUD with client-side photo optimization/resizing, Cebu geocoded pickup map, **Fleet Schedule Calendar**, and per-vehicle **Maintenance / Offline Blackout Dates** (`vehicle_blackouts`).
- **Reservation Lifecycle & Handover**: Live reservation management, **Renter Pickup Pass / Handover Code Verification** (`verify_booking_handover_code`), **Pickup & Return Inspection Checklist** (up to 4 walkaround photos, fuel, odometer, notes), **Printable Official Rental Agreement & Receipt**, extension approvals, and incident tracking.
- **Customer Engagement**: Shopee-style **Booked Vehicle** and **Inquired Vehicle** chat cards with photo attachments, **Customer Reviews & Vendor Replies** (`/reviews` via `vendor_reply_to_review`), and **Browser Push Alerts** (`/sw.js`).

### C. Admin Web Portal (`apps/admin-web`, Next.js) & Showcase (`apps/showcase-web`)
- **Governance & Compliance**: Renter KYC & Vendor business permit/OR-CR verification with avatars/photos, reservation/transaction oversight, refund controls, incident resolution, and activity audit logs.
- **Database Security & Automation**: Row-Level Security (RLS) on all public tables, `private` schema security helpers, private storage buckets with scoped signed URLs, `pg_cron` stale-hold cleanup, message/handover notification triggers, and deployed `push-dispatch` Supabase Edge Function.

---

## 2. Recommendations for Future Researchers (Chapter 5 — Capstone Manuscript)

These high-value enhancements are intentionally scoped beyond the current capstone release and make strong, concrete items for the **Scope & Limitations** and **Recommendations** sections of your manuscript:

1. **Live Production Payment Gateway & Automated Escrow Payouts (PayMongo / Xendit)**
   - Replace the demo payment confirmation flow with live **PayMongo Checkout / QRPh / GCash / Maya / 3DS Card** webhooks, automatic idempotent reconciliation, and scheduled split payouts (deducting platform commission automatically to vendor bank/e-wallet accounts after trip completion).
2. **Automated AI eKYC (OCR + Selfie Liveness Verification)**
   - Integrate optical character recognition (OCR) for **Philippine LTO Driver's Licenses** and **PhilSys ePhilIDs** plus biometric selfie liveness checks to pre-verify renter identity in seconds and reduce manual admin review queues.
3. **IoT GPS Telematics & Cebu Geofencing Integration**
   - Connect OBD-II / GPS trackers installed in fleet vehicles to stream live telemetry (speeding alerts, ignition/immobilizer status, and **Cebu Island / RoRo Seaport geofence alerts** if a rented vehicle approaches an unauthorized inter-island ferry terminal).
4. **AI-Assisted Dynamic Pricing & Demand Forecasting**
   - Recommend optimal daily rates for Cebu vendors based on seasonal peaks (**Sinulog Festival**, Holy Week, December holidays, Mactan-Cebu International Airport flight arrivals) and historical fleet utilization.
5. **Dedicated Chauffeur / Driver Companion Mode**
   - Extend `"Driver on the Way"` into a live driver dispatch view with turn-by-turn navigation to the renter's Cebu pickup pin and live ETA sharing on the renter's map.
6. **Per-Trip Micro-Insurance API Issuance**
   - Partner with a Philippine motor insurer to issue downloadable per-booking comprehensive insurance certificates alongside Collision Damage Waiver (CDW).
7. **Airport & Seaport Express Kiosk Handover**
   - Add dedicated pickup-zone presets and QR kiosk check-in workflows for **Mactan-Cebu International Airport (MCIA Terminal 1 & 2)** and **Cebu Pier 1**.
8. **Full Firebase Cloud Messaging (FCM) Production Activation**
   - The `public.push_subscriptions` table and `push-dispatch` Supabase Edge Function are already deployed. To upgrade from Android `JobScheduler` background polling to sub-second instant wakeups on production scale, add a Firebase project (`google-services.json`) and set the `FIREBASE_SERVICE_ACCOUNT_JSON` and `VAPID_PRIVATE_KEY` secrets on the Edge Function.

---

## 3. Capstone Defense Panelist Q&A Cheat Sheet

| Likely Panelist Question | Concise, Technical Answer |
| :--- | :--- |
| **"What happens if two renters try to book the same car on the same dates at the exact same second?"** | PostgreSQL enforces a database-level **`btree_gist` exclusion constraint (`bookings_no_overlap`)** on `(vehicle_id, tstzrange(pickup_at, return_at, '[)'))` combined with row-level locking (`FOR UPDATE`) inside atomic RPCs (`create_booking_and_payment_draft` and `complete_simulated_payment`). One succeeds; the second receives a clean `BOOKING_CONFLICT` error—double-booking is mathematically impossible. |
| **"What if a renter starts checkout, never pays, and abandons the app?"** | A scheduled **`pg_cron` job (`expire-stale-pending-bookings`)** runs every 5 minutes (and is also checked live in availability queries) to cancel unpaid `pending` bookings older than **30 minutes**, release the dates, mark the pending payment failed, and notify the renter. Renters can also cancel immediately from **My Bookings**. |
| **"How does RentaCarPH handle car damage or missing fuel disputes?"** | Both pickup and return use a **Vehicle Handover Checklist (`booking_handovers`)** capturing timestamped walkaround photos (stored in a private RLS-protected bucket), fuel gauge level (`Empty`–`Full`), odometer reading, condition notes, and **renter acknowledgment**. Any dispute can be escalated to an **Incident Report** with before/after evidence visible to Admin. |
| **"How do you protect sensitive user files like Driver's Licenses, chat photos, and handover photos?"** | Sensitive buckets (`kyc-documents`, `incident-evidence`, `chat-attachments`, `handover-photos`) are **private (`public = false`)** with strict Postgres Storage RLS policies scoping access to the owner, booking/conversation partner, or Admin, served exclusively via short-lived **signed URLs**. |
| **"How does the vendor verify the right person is picking up the car?"** | Every confirmed booking generates a unique **8-character `handover_code`** and a **QR Pickup Pass** (`RENTACARPH:<booking_id>:<handover_code>`) on the renter's app. The vendor verifies the pass in Vendor Web (`verify_booking_handover_code`) and can transition the booking directly to `ongoing`, alongside a downloadable **Official Cebu Rental Agreement PDF**. |
| **"How do you distribute mobile app updates without Google Play delays?"** | The Android app checks GitHub Releases, validates package identity and version monotonicity in native Kotlin (`MainActivity.kt`), and caches the verified APK with sidecar metadata (`RentaCarPH-update.meta.json`) so cancelled installs never force a re-download. |
