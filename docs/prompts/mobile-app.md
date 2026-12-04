# Task: Build RentaCarPH Android Mobile App (`apps/mobile` — Flutter / Dart)

You are building the **RentaCarPH Android Mobile Application** (Renter Main Product) in `apps/mobile/` using Flutter (Dart), `supabase_flutter`, `go_router`, `provider`, `flutter_map` + `latlong2` (OpenStreetMap/OpenFreeMap tiles), `url_launcher` (Google Maps & Waze handoff), `file_picker` + `image_picker` (JPEG/PNG/PDF KYC uploads), and `flutter_local_notifications` (triggered by Supabase Realtime).

**STRICT SCOPE RULE**: ONLY create or edit files inside `apps/mobile/`. Do NOT touch `apps/vendor-web/`, `apps/admin-web/`, `packages/shared/`, or `supabase/`.

## Read First
1. `docs/UI_SPEC.md` (exact brand colors, RPC contracts, storage buckets, demo accounts)
2. `packages/shared/src/database.types.ts` (exact Supabase schema & RPC parameter names)
3. `apps/mobile/pubspec.yaml` and `apps/mobile/lib/core/config/supabase_config.dart`

## Architecture (Clean Layered MVVM)
Organize `apps/mobile/lib/` cleanly:
- `core/config/supabase_config.dart` (already created)
- `core/theme/app_theme.dart` (Crimson `#990000` / `#B91C1C` / `#DC2626`, soft rose `#FEF2F2` / `#FEE2E2`, canvas `#F8F9FA`, GoogleFonts `Plus Jakarta Sans` or `Inter`)
- `core/widgets/` (`curved_crimson_header.dart`, `rentacar_logo.dart`, `status_pill.dart`, `vehicle_card.dart`, `php_format.dart`)
- `data/models/` (`profile_model.dart`, `vehicle_model.dart`, `booking_model.dart`, `payment_model.dart`, `notification_model.dart`, `chat_model.dart`)
- `data/services/` (`supabase_service.dart`, `local_notification_service.dart`, `nominatim_service.dart`)
- `data/repositories/` (`auth_repository.dart`, `vehicle_repository.dart`, `booking_repository.dart`, `chat_notification_repository.dart`)
- `ui/features/`:
  - `auth/` (`sign_in_screen.dart`, `sign_up_screen.dart`)
  - `home/` (`home_screen.dart`)
  - `browse/` (`browse_screen.dart`, `vehicle_detail_screen.dart`)
  - `map/` (`map_linkage_screen.dart`)
  - `booking/` (`checkout_screen.dart`, `simulated_gcash_sheet.dart`, `booking_confirmed_screen.dart`, `bookings_screen.dart`)
  - `payments/` (`payments_screen.dart`)
  - `notifications/` (`notifications_screen.dart`)
  - `chat/` (`conversations_screen.dart`, `chat_room_screen.dart`)
  - `profile/` (`profile_screen.dart`, `kyc_verification_screen.dart`)
- `router/app_router.dart` (`go_router` with `StatefulShellRoute.indexedStack` for the 5-tab Bottom Navigation Bar: `Home`, `Browse`, `Bookings`, `Payments`, `Profile`)

## Exact UI/UX & Functional Requirements (Figures 5–10)
1. **Sign In (Figure 5)**:
   - Deep crimson curved wave header (`CustomClipper`) with white car-silhouette `RentaCarPH` logo, bold white `Sign In` + `Access your RentaCarPH account.`.
   - Rounded bordered fields with left icons: `Email Address`, `Password` (with show/hide eye toggle).
   - Red checkbox `Remember me` + red link `Forgot Password?` (triggers `resetPasswordForEmail` dialog).
   - Full-width red pill button `Sign In`.
   - Convenient **Demo Quick-Fill** pill (`Demo: Juan Dela Cruz (Verified)` -> `juan.delacruz@rentacarph.com` / `RentaCar2026!`, plus `Maria Santos (Pending KYC)` -> `maria.santos@rentacarph.com` / `RentaCar2026!`) so thesis panelists can test immediately!
   - Bottom: `Don't have an account? Sign Up`.
2. **Create Account (Figure 6)**:
   - Curved crimson header with back button, `RentaCarPH` logo, `Create Your Account`.
   - Inputs: `Full Name`, `Email Address`, `Mobile Number`, `Password`, `Confirm Password`, checkbox `I agree to the Terms and Conditions and Privacy Policy.`, `Create Account` button calling `supabase.auth.signUp`.
3. **5-Tab Bottom Navigation Shell (Figure 8)**:
   - Tabs: `Home`, `Browse`, `Bookings`, `Payments`, `Profile` (active crimson `#B91C1C`, inactive slate gray).
4. **Home Tab**:
   - Crimson greeting header with user name, KYC badge, notification bell (unread dot -> Notifications Fig. 10), and chat icon (-> Messages).
   - Quick date-range pickup/return picker CTA -> jumps to Browse with dates applied.
   - Prominent **Cebu Map Linkage** card (`Track & locate Cebu pickup points on map` -> Map Linkage Screen Fig. 7).
   - Featured Cebu vehicles carousel + active rental banner if user has an upcoming/ongoing booking.
5. **Vehicle Search and Selection — Browse Tab (Figure 8)**:
   - Curved crimson header + `RentaCarPH` logo.
   - Red square car-search icon + `Vehicle Search and Selection` + subtitle.
   - Compact Pickup / Return date-range selector bar (calls RPC `search_available_vehicles` so booked vehicles for overlapping dates are automatically excluded!).
   - Search field (`Search by brand, model, or type`) + red square Filter button opening a filter bottom sheet (price range, minimum seats, `Automatic`/`Manual`, `Gasoline`/`Diesel`).
   - Horizontal category pills: `All Vehicles` (active dark red), `Sedan`, `SUV`, `Van`, `Pickup`.
   - `Available Vehicles` + `<N> Vehicles Found`.
   - Vehicle cards matching Fig. 8: car image (with clean fallback if offline), title (`Toyota Vios`), green `Available` badge, `5 Seats`, `Automatic`, `Gasoline`, bold red `₱1,800 / day`, red pill `Select` button -> **Vehicle Details Screen** (gallery, verified vendor badge + `Message Vendor`, specs, Cebu pickup map preview + `Get Directions`, reviews, `Book This Vehicle` button).
6. **Map Linkage Screen (Figure 7)**:
   - Red top bar with `< Back` and `Map Linkage` + red banner `Track and locate available vehicles & pickup points in Cebu City`.
   - `Fleet Location` search card (`Search vehicle (plate no., model, or Cebu address)...` using local filter + Nominatim geocoding).
   - Horizontal/compact selectable vehicle rows (`ABC-1234 • Toyota Vios`, `On Rental` / `Available` pill, pin button).
   - Interactive `flutter_map` (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`, proper `userAgentPackageName: 'ph.rentacar.rentacarph_mobile'`) centered on Cebu City (`10.3157, 123.8854`) with colored markers.
   - Tapping a marker or list item shows the floating callout card matching Fig. 7 (thumbnail, plate & model, `Current Location`, `Status` pill, `Get Directions` dark-red button that opens a bottom sheet to launch **Google Maps** or **Waze** via `url_launcher`!).
7. **Secure Payment and Booking (Figure 9) + Simulated GCash Checkout**:
   - Crimson header with shield-check banner `Secure Payment and Booking`.
   - `Booking Summary` card (vehicle image, seats, transmission, editable Pickup & Return date/time).
   - `Rental Fees Breakdown` card: `Rental Rate (N days)`, `Additional Charges: Collision Damage Waiver (CDW)`, rose-tinted `Total Amount Payable` row.
   - `Select Payment Method`: Radio cards for `GCash` (with red `Recommended` badge, default selected), `Maya`, `QR Ph`, `Credit / Debit Card`.
   - Security note + full-width dark red `[lock] Pay and Book Now` button:
     - Step A: Calls `create_booking_and_payment_draft`. If it returns `KYC_REQUIRED`, show a clear dialog with a button to jump directly to Profile -> KYC Document Upload! If `BOOKING_CONFLICT`, show a clear conflict alert!
     - Step B: Opens **Simulated GCash / Checkout Modal (`simulated_gcash_sheet.dart`)**:
       - Realistic GCash blue/white payment card (or Maya/Card branding matching selected method) showing `RentaCarPH`, amount `₱X,XXX.XX`, booking ref `RCP-2026-XXXX`, simulated QR graphic, and mobile number.
       - Prominent **`Payment Sent`** button (and `Cancel`).
       - When user taps **`Payment Sent`**: displays an animated multi-stage verification loader (`"Connecting to payment gateway..."` -> `"Verifying GCash transfer..."` -> `"Confirming reservation..."`) lasting a **randomized 2.5 to 4.5 seconds** (`Random().nextInt(2000) + 2500` ms).
       - Then calls RPC `complete_simulated_payment(bookingId, method)`, triggers a local Android notification (`Booking Confirmed!`), and navigates to **Booking Confirmed Receipt Screen** with booking ref, payment ref, pickup location, `Get Directions`, and `Message Vendor`!
8. **Bookings Tab**:
   - `Upcoming & Active` and `Completed & Cancelled` tabs.
   - Each booking card has: `Get Directions`, `Message Vendor`, **Request Extension** modal (inserts into `booking_extensions`), **Report Incident** modal (uploads photo/PDF to `incident-evidence` + inserts into `incident_reports`), and **Write Review** (1–5 stars + comment for completed bookings).
9. **Payments Tab**:
   - List of user's `payments` with `payment_ref`, `method`, `amount` (`₱`), `status` pill (`Paid` / `Pending` / `Refunded`), and tap-to-view digital receipt modal.
10. **Notifications (Figure 10) & Realtime Local Android Notifications**:
    - Grouped into `Today`, `Yesterday`, and `Earlier` with icons matching Fig. 10 (`Booking Confirmed`, `Driver on the Way`, `Pickup Reminder`, `Rental Extension Approved`, `Payment Received`) and expandable cards.
    - `LocalNotificationService` initialized in `main.dart` + Supabase Realtime listener on `public.notifications` (`user_id = currentUser.id`) that pops up native Android notifications in real time!
11. **In-App Messaging**:
    - Conversation list + real-time 1-on-1 chat room (`Supabase Realtime` on `public.messages`) with crimson outgoing bubbles and gray incoming bubbles.
12. **Profile & Multi-Format KYC Verification**:
    - Edit full name, phone, address, and avatar (`avatars` bucket).
    - **Document Verification Screen**: Upload **Driver's License** and **Valid ID** supporting `JPEG`, `PNG`, and `PDF` (`file_picker` + `image_picker`), uploading to private `kyc-documents` bucket at `<user_id>/<timestamp>_<filename>` and calling RPC `submit_kyc_document`. Show uploaded docs & live status (`Unverified` / `Pending Review` / `Verified` / `Rejected`).

## Unit Tests & Verification Before Finishing
1. Add unit tests in `apps/mobile/test/rental_calculator_test.dart` verifying fee calculation (`Rental Rate + CDW = Total`, multi-day calculation) and model JSON parsing.
2. Dot-source `c:\Users\Danrave\Desktop\Project\RentaCarPH\scripts\env.ps1` and run inside `apps/mobile`:
   - `flutter analyze` (must have 0 errors!)
   - `flutter test` (must pass 100%!)
Fix any analyzer errors or test failures before finishing.
