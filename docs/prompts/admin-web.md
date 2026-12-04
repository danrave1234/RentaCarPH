# Task: Build RentaCarPH Administrator Web Portal (`apps/admin-web`)

You are building the **RentaCarPH Administrator Web Portal** in `apps/admin-web` (Next.js 15 App Router, React 19, TypeScript, Tailwind CSS v4, Supabase).
**STRICT SCOPE RULE**: ONLY create or edit files inside `apps/admin-web/`. Do NOT touch `apps/vendor-web/`, `apps/mobile/`, `packages/shared/`, or `supabase/`.

## Read First
1. `docs/UI_SPEC.md` (exact brand colors, RPC contracts, storage buckets, demo accounts)
2. `packages/shared/src/database.types.ts` (exact Supabase table & RPC types)
3. `packages/shared/src/formatters.ts`, `packages/shared/src/constants.ts`, `packages/shared/src/csv.ts`
4. `apps/admin-web/src/lib/supabase.ts` and `apps/admin-web/src/app/globals.css`

## Visual Design (Match Chapter 2 Figures 15–17 Faithfully)
- **Crimson Sidebar (`w-64`, fixed left on desktop, collapsible drawer on mobile)**:
  - Gradient background `from-[#8B0000] via-[#990000] to-[#7F0000]`, white text.
  - Top: White car-silhouette SVG logo + bold italic `RentaCar` + white badge `PH` + subtitle `Admin Portal`.
  - Nav items with `lucide-react` icons (active item: white rounded-xl pill `bg-white text-[#990000] font-semibold shadow-sm`):
    1. `Dashboard` (`/dashboard`)
    2. `Vendor Management` (`/vendors`)
    3. `Customer Management` (`/customers`)
    4. `Vehicle Management` (`/vehicles`)
    5. `Reservation Management` (`/reservations`)
    6. `Transaction Monitoring` (`/transactions`)
    7. `Incident Reports` (`/incidents`)
    8. `Reports` (`/reports`)
    9. `Notifications` (`/notifications`)
    10. `Messages` (`/messages`)
    11. `Settings` (`/settings`)
    12. Bottom divider + `Log Out` button
- **Top Header Bar**: White bar with page title, notification bell with unread count, and `System Administrator / Admin Account` badge.

## Required Pages & Features
1. **Root `/` & Auth (`/login`)**:
   - `/` redirects to `/dashboard` if signed in with `role === 'admin'`, else `/login`.
   - `/login`: Clean crimson-accented Admin Portal login card with Email & Password + **Quick Demo Fill button** for `admin@rentacarph.com` / `RentaCar2026!`. Enforce `profiles.role === 'admin'` (if not admin, sign out and show clear error).
2. **`/dashboard` (Figure 15)**:
   - Crimson hero welcome banner (`Welcome, Administrator!` + `Monitor and manage the overall operations of RentaCarPH.` + car visual).
   - 5 KPI cards matching Fig. 15: `Total Vendors`, `Total Customers`, `Total Vehicles`, `Total Reservations`, `Total Transactions` (total paid volume in `₱`).
   - 2-column bottom grid:
     - Left (2/3): `Recent Reservations` table (`Booking Ref. No.`, `Customer`, `Vehicle`, `Rental Period`, `Status`) + `View All ->`.
     - Right (1/3): `System Activities` live feed from `activity_logs` with relative timestamps + `View All ->`.
3. **`/vendors` (Figure 16)**:
   - Crimson banner header (`Vendor Management` — `Manage and monitor vendor accounts, information, and operational status on RentaCarPH.`).
   - 4 KPI cards (`Total Vendors`, `Active Vendors`, `Pending`, `Inactive`) + crimson `+ Add New Vendor` button.
   - Search bar (`Search vendor (name or email)...`), `Status` filter dropdown, `Sort by` dropdown (`Newest`, `Name A-Z`).
   - Paginated table matching Fig. 16: `#`, `Vendor Name`, `Email Address`, `Contact Number`, `Registered Date`, `Status` pill (`Active` green, `Pending` amber, `Inactive` red), `Actions` (View/Review Docs, Edit Status, Delete/Deactivate).
   - **Vendor Review & Document Verification Modal**:
     - Fetches vendor's `verification_documents` (`business_permit`) and generates signed URLs from `kyc-documents` (`supabase.storage.from('kyc-documents').createSignedUrl(file_path, 3600)`) with image/PDF preview or metadata badge if sample seed doc.
     - 1-click **`Approve & Verify Vendor`** and **`Reject Verification`** (with reason input) calling `admin_review_verification('vendor', vendorId, decision, reason)`.
     - Toggle `account_status` (`active` / `pending` / `inactive`) and edit vendor details.
4. **`/customers` (Renter KYC Verification & Fraud Prevention)**:
   - KPI summary (`Total Customers`, `Verified`, `Pending KYC`, `Unverified/Rejected`), search + KYC filter pills.
   - Table of renters (`role = 'renter'`) showing name, email, phone, address, `KYC Status` pill, `Account Status`, and `Review KYC` button.
   - **Renter KYC Review Modal**:
     - Shows uploaded **Driver's License** & **Valid Government ID** from `verification_documents` with signed-URL preview (`kyc-documents`).
     - 1-click **`Approve KYC`** and **`Reject KYC`** calling `admin_review_verification('renter', profileId, decision, reason)` + toggle `is_active` to suspend fraudulent renters ("rent-tangay" control).
5. **`/vehicles`**:
   - Platform-wide fleet table across all vendors with search, category filter, status filter, OR/CR document inspection, `Featured` toggle (`is_featured`), and `Deactivate / Activate` toggle.
6. **`/reservations`**:
   - Platform-wide bookings table with search, status tabs, and detail modal showing renter, vendor, vehicle, dates, fee breakdown, and admin override status actions.
7. **`/transactions`**:
   - Platform-wide payment monitoring (`payments` table joined with bookings/vendors/renters): KPI cards (`Gross Volume`, `Platform Commission (10%)`, `Vendor Payouts`, `Refunded`), search, method & status filters, `Export CSV`, and **`Simulate Refund`** button on paid transactions calling `admin_refund_payment(payment_id)`.
8. **`/incidents`**:
   - Manage all `incident_reports` (`damaged_vehicle`, `stolen_vehicle`, `car_update`, `late_return`), inspect evidence (signed URLs from `incident-evidence`), update status (`open` -> `investigating` -> `in_maintenance` -> `resolved`), and save `admin_notes`.
9. **`/reports` (Figure 17)**:
   - Crimson banner header (`Reports` — `This page helps you monitor vehicle updates, financial reports, and incident reports.`).
   - Filter bar: `Report Type`, `Status`, `Date Range` + crimson **`Export Report`** button (downloads CSV + option to `Print / Save PDF`).
   - 4 KPI cards (`Vehicle Updates`, `Financial Reports`, `Incident Reports`, `Total Revenue` in `₱`).
   - 3 category summary cards matching Fig. 17 (`Vehicle Updates`, `Financial Reports`, `Incident Reports` with top 3 recent items & status pills).
   - `Recent Reports` table (`Report ID`, `Report Type`, `Vehicle`, `Details`, `Date Reported`, `Status`, `Action` view & download row report).
10. **`/notifications`, `/messages`, `/settings`**:
    - `/notifications`: Admin system alerts & mark-as-read.
    - `/messages`: Read-only/support monitoring of platform conversations + ability to reply as support if needed.
    - `/settings`: Admin profile details & default platform commission info.

## Verification Before Finishing
Run:
1. `pnpm --filter admin-web typecheck`
2. `pnpm --filter admin-web build`
Fix ALL TypeScript and Next.js build errors until both exit with code 0.
