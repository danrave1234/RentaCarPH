# RentaCarPH UI/UX Specification (Chapter 2, Figures 5–17)

## Brand Identity & Design Tokens
- **Brand Name:** `RentaCarPH` (white car silhouette arc above bold italic `RentaCar` + white badge `PH`)
- **Primary Crimson Gradient:** `linear-gradient(135deg, #8B0000 0%, #B91C1C 60%, #DC2626 100%)`
- **Dark Sidebar Background (Vendor & Admin Web):** `#8B0000` to `#990000` vertical gradient, white text, active item rounded white pill (`bg-white text-[#990000] font-semibold shadow-sm`)
- **Soft Rose Surface & Table Header:** `#FEF2F2` / `#FEE2E2`
- **Page Canvas:** `#F8F9FA`, cards `#FFFFFF` with `rounded-2xl`, `border border-gray-200/80`, `shadow-sm`
- **Status Pills:**
  - `Available` / `Confirmed` / `Active` / `Verified` / `Verified Vendor` / `Paid` / `Completed` / `Resolved`: `bg-emerald-50 text-emerald-700 border border-emerald-200`
  - `Ongoing` / `On Rental` / `Updated`: `bg-blue-50 text-blue-700 border border-blue-200`
  - `Pending` / `Investigating`: `bg-amber-50 text-amber-700 border border-amber-200`
  - `Cancelled` / `Inactive` / `Rejected` / `In Maintenance` / `Open`: `bg-red-50 text-red-700 border border-red-200`
- **Currency:** Philippine Peso (`₱1,800 / day`, `₱3,505.80`)
- **Locale:** Cebu City, Philippines (`+63 9XX XXX XXXX`, Cebu landmarks & coordinates `10.3157, 123.8854`)

## Supabase Connection
- Project URL: `https://pigfgxrnmgaxmdbjiazh.supabase.co`
- All 3 apps connect directly to this Cloud Supabase project via `@supabase/supabase-js` / `supabase_flutter`.
- Pre-seeded Demo Accounts (password for all: `RentaCar2026!`):
  - Admin: `admin@rentacarph.com`
  - Verified Vendors: `wtg.carrental@rentacarph.com` (WTG Car Rental Services), `cebudrive@rentacarph.com` (Cebu Rent-A-Car), `metrocar@rentacarph.com` (MetroCar Rentals)
  - Pending Vendor: `southroad@rentacarph.com` (SouthRoad Car Rental)
  - Verified Renters: `juan.delacruz@rentacarph.com` (Juan Dela Cruz), `mark.reyes@rentacarph.com` (Mark Reyes)
  - Pending KYC Renter: `maria.santos@rentacarph.com` (Maria Santos)

## Key RPC Contracts
- `search_available_vehicles(p_pickup_at, p_return_at, p_category, p_search, p_min_price, p_max_price, p_seats, p_transmission, p_fuel_type)`
- `create_booking_and_payment_draft(p_vehicle_id, p_pickup_at, p_return_at, p_method, p_notes)` -> `{ booking_id, booking_ref, payment_id, payment_ref, days_count, rental_subtotal, cdw_amount, total_amount }`
- `complete_simulated_payment(p_booking_id, p_method)` -> `{ booking_id, booking_ref, status, payment_id, payment_ref, amount, method, conversation_id }`
- `submit_kyc_document(p_doc_type, p_file_path, p_file_name, p_mime_type, p_vendor_id, p_vehicle_id)`
- `admin_review_verification(p_target_type, p_target_id, p_decision, p_reason)` (`p_target_type`: `'renter' | 'vendor'`, `p_decision`: `'verified' | 'rejected'`)
- `vendor_update_booking_status(p_booking_id, p_status, p_driver_dispatched, p_reason)`
- `approve_booking_extension(p_extension_id, p_approve)`
- `admin_refund_payment(p_payment_id)`

## Storage Buckets
- `vehicle-images` (public, upload path: `<user_id>/<filename>`)
- `avatars` (public, upload path: `<user_id>/<filename>`)
- `kyc-documents` (private — use `createSignedUrl`, upload path: `<user_id>/<filename>`, allowed: `image/jpeg`, `image/png`, `application/pdf`)
- `incident-evidence` (private — use `createSignedUrl`, upload path: `<user_id>/<filename>`)
