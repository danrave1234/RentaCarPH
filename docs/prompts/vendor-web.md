# Task: Build RentaCarPH Vendor Web Portal (`apps/vendor-web`)

You are building the **RentaCarPH Vendor Web Portal** in `apps/vendor-web` (Next.js 15 App Router, React 19, TypeScript, Tailwind CSS v4, Supabase).
**STRICT SCOPE RULE**: ONLY create or edit files inside `apps/vendor-web/`. Do NOT touch `apps/admin-web/`, `apps/mobile/`, `packages/shared/`, or `supabase/`.

## Read First
1. `docs/UI_SPEC.md` (exact brand colors, RPC contracts, storage buckets, demo accounts)
2. `packages/shared/src/database.types.ts` (exact Supabase table & RPC types)
3. `packages/shared/src/formatters.ts`, `packages/shared/src/constants.ts`, `packages/shared/src/csv.ts`
4. `apps/vendor-web/src/lib/supabase.ts` and `apps/vendor-web/src/app/globals.css`

## Visual Design (Match Chapter 2 Figures 11–14 Faithfully)
- **Crimson Sidebar (`w-64`, fixed left on desktop, collapsible drawer on mobile)**:
  - Gradient background `from-[#8B0000] via-[#990000] to-[#7F0000]`, white text.
  - Top: White car-silhouette SVG logo + bold italic `RentaCar` + white badge `PH` + subtitle `Vendor Portal`.
  - Nav items with `lucide-react` icons (active item: white rounded-xl pill `bg-white text-[#990000] font-semibold shadow-sm`):
    1. `Dashboard` (`/dashboard`)
    2. `Vehicle Management` (`/vehicles`)
    3. `Reservations` (`/reservations`)
    4. `Transactions` (`/transactions`)
    5. `Incident Reports` (`/incidents`)
    6. `Notifications` (`/notifications`) — with live unread count badge
    7. `Messages` (`/messages`) — with live unread count badge
    8. `Reports` (`/reports`)
    9. `Vendor Profile` (`/profile`)
    10. `Settings` (`/settings`)
    11. Bottom divider + `Log Out` button
- **Top Header Bar**: White bar with page title, notification bell with red badge count, and vendor account pill (`WTG Car Rental Services` / `Cebu Rent-A-Car`).
- **Color & Card Style**: `#F8F9FA` canvas, crisp `#FFFFFF` `rounded-2xl` cards, `#FEF2F2`/`#FEE2E2` rose-tinted table headers & icon boxes, green/blue/amber/red status pills.

## Required Pages & Features
1. **Root `/` & Auth (`/login`, `/register`)**:
   - `/` redirects to `/dashboard` if signed in as vendor, else `/login`.
   - `/login`: Clean crimson-accented Vendor Portal sign-in card with Email & Password, plus **Quick Demo Fill buttons** for `WTG Car Rental Services` (`wtg.carrental@rentacarph.com` / `RentaCar2026!`) and `Cebu Rent-A-Car` (`cebudrive@rentacarph.com` / `RentaCar2026!`). Verify user has a vendor profile (or `role === 'vendor'`).
   - `/register`: Register a new Vendor account (`Full Name`, `Business Name`, `Email`, `Phone`, `Business Address`, `Password`) passing `options.data: { role: 'vendor', full_name, phone, business_name }` to `supabase.auth.signUp`.
2. **`/dashboard` (Figure 11)**:
   - Crimson hero welcome banner (`Welcome, <Vendor Name>!` + subtitle `Manage your vehicles, reservations, and rental operations here.` + stylized car image on right).
   - 4 KPI cards with soft-rose icon badges: `Total Reservations`, `Listed Vehicles`, `Confirmed Bookings`, `Total Earnings` (formatted in `₱`).
   - 2-column bottom grid:
     - Left (2/3 width): `Recent Reservations` table (`Booking Ref. No.`, `Vehicle`, `Rental Period`, `Status` pill, eye action button opening reservation detail modal) + `View All ->` link.
     - Right (1/3 width): `Notifications` live feed with relative timestamps + `View All ->` link.
3. **`/vehicles` & Vehicle Add/Edit Modal or Subpage**:
   - List all vendor's vehicles with photo, plate number, brand/model, category, specs, daily rate (`₱/day`), CDW rate, pickup address, status pill (`Available` / `On Rental` / `In Maintenance`), quick status switcher, Edit, and Delete.
   - **Add / Edit Vehicle Modal or `/vehicles/new`**:
     - Fields: `plate_number`, `brand`, `model`, `year`, `category` (`Sedan`/`SUV`/`Van`/`Pickup`), `seats`, `transmission`, `fuel_type`, `daily_rate`, `cdw_rate`, `pickup_address`, `lat`, `lng`, `description`.
     - **Interactive Cebu Map Picker**: `maplibre-gl` map using `OPENFREEMAP_STYLE_URL` (`https://tiles.openfreemap.org/styles/liberty`) centered on Cebu City where vendor can search an address via `geocodeCebuAddress` (Nominatim) or click on the map to drop the pickup pin!
     - **Vehicle Photo Upload** to `vehicle-images` bucket (`<user_id>/<timestamp>-<filename>`) + **OR/CR Document Upload** (`JPEG`/`PNG`/`PDF`) to `kyc-documents` bucket calling RPC `submit_kyc_document`.
4. **`/reservations` (Figure 13)**:
   - Header `Vendor Confirmed Reservations` / `Reservations`.
   - Filter tabs with live counts: `All Reservations`, `Confirmed`, `Pending`, `Ongoing`, `Completed`, `Cancelled`.
   - Search bar (`Search by booking ID, customer name, or vehicle...`) + status dropdown.
   - Rich table matching Fig. 13: Booking ID, Vehicle (thumbnail + name + category), Customer (name + phone + KYC verified badge), Rental Period (+ days count), Total Amount (`₱`), Status pill, `View Details >` button.
   - **Reservation Detail Modal**:
     - Shows full breakdown (`Rental Subtotal`, `CDW`, `Total`), renter contact & KYC status, pickup/return dates, and pending **Rental Extension Requests** (`booking_extensions`) with `Approve` / `Decline` buttons calling `approve_booking_extension`.
     - Action buttons calling `vendor_update_booking_status`: `Dispatch Driver (Driver on the Way)`, `Mark Ongoing (Picked Up)`, `Mark Completed (Returned)`, `Cancel Booking`.
5. **`/transactions`**:
   - Paid/pending/refunded payment ledger for the vendor's bookings showing `Payment Ref`, `Booking Ref`, `Method` (`GCash`, `Maya`, `Card`, `QR Ph`), `Gross Amount`, `Platform Commission (10%)`, `Net Vendor Payout (90%)`, `Status`, `Date`, plus `Export CSV` button.
6. **`/incidents`**:
   - List vendor's `incident_reports` (`damaged_vehicle`, `stolen_vehicle`, `car_update`, `late_return`) + `+ Report Incident / Maintenance` modal (select vehicle/booking, type, title, details, upload evidence photo/PDF to `incident-evidence`).
7. **`/reports`**:
   - Earnings summary cards (Total Gross, Platform Fees, Net Earnings, Completed Bookings), revenue by vehicle bar chart (clean Tailwind bars), and `Export CSV` + `Print / Save PDF` buttons.
8. **`/notifications` (Figure 14 Left)**:
   - Category filter pills (`All Notifications`, `Reservations`, `Payments`, `Vehicle Schedule`, `Messages`) with counts, `Mark All as Read` button, unread red dot indicator, and live **Supabase Realtime** subscription on `public.notifications`.
9. **`/messages` (Figure 14 Right)**:
   - 2-pane split chat UI:
     - Left pane: search bar + scrollable conversation list (`<Renter Name>`, `<Booking Ref> • <Vehicle>`, last message preview, timestamp).
     - Right pane: active conversation header + message thread (gray incoming bubbles, crimson `#B91C1C` outgoing bubbles with timestamps & checkmarks) + message input + crimson `Send` button, with live **Supabase Realtime** subscription on `public.messages`!
10. **`/profile` (Figure 12) & `/settings`**:
    - Storefront icon, business name, `Verified Vendor` green badge (or `Pending Verification` amber badge), `Edit Profile` modal, 2-column `Business Information` card, `Business Description` card, and **Business Permit Upload** (`JPEG`/`PNG`/`PDF` to `kyc-documents` + `submit_kyc_document`).
    - `/settings`: Account security & notification preferences.

## Verification Before Finishing
Run:
1. `pnpm --filter vendor-web typecheck`
2. `pnpm --filter vendor-web build`
Fix ALL TypeScript and Next.js build errors until both exit with code 0.
