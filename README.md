# RentaCarPH — Cebu City Car Rental Platform

**RentaCarPH** is a full-stack car rental platform built for Cebu City, Philippines, uniting three role-specific applications on a live **Cloud Supabase** backend (`ap-southeast-1`) with **zero mock operational data**:

1. **Android Mobile App (`apps/mobile`)** — Flutter (Dart), Android-only Renter application.
2. **Vendor Web Portal (`apps/vendor-web`)** — Next.js 15 (App Router, TypeScript, Tailwind CSS v4), mobile-responsive fleet & booking management portal.
3. **Administrator Web Portal (`apps/admin-web`)** — Next.js 15, mobile-responsive platform oversight, KYC/Vendor approval queues, and CSV reporting.
4. **Online Showcase Homepage (`apps/showcase-web`)** — Next.js 15 landing page with QR/direct APK download, portal links, and 1-click seeded test credentials.

---

## Live Links & Latest Android APK

| Resource | Live URL |
| :--- | :--- |
| **Showcase Homepage** | https://rentacarph.vercel.app |
| **Vendor Web Portal** | https://rentacarph-vendor.vercel.app |
| **Administrator Web Portal** | https://rentacarph-admin.vercel.app |
| **Latest Android APK (v1.0.0)** | https://github.com/danrave1234/RentaCarPH/releases/latest/download/RentaCarPH-android.apk |
| **GitHub Releases** | https://github.com/danrave1234/RentaCarPH/releases/tag/v1.0.0 |

---

## Seeded Test Accounts (`supabase/seed.sql`)

All three seeded accounts share the password **`RentaCar2026!`** (and live self-registration is also enabled for new Vendors and Renters):

| Role | App / Portal | Email | Password | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Administrator** | Admin Web Portal | `admin@rentacarph.com` | `RentaCar2026!` | Active / Admin |
| **Vendor** | Vendor Web Portal | `vendor@rentacarph.com` | `RentaCar2026!` | Verified (`Cebu Rent-A-Car`) |
| **Renter** | Android Mobile App | `renter@rentacarph.com` | `RentaCar2026!` | KYC Verified |

---

## Monorepo Structure

```text
RentaCarPH/
├── apps/
│   ├── mobile/        # Flutter 3 Android-only Renter app
│   ├── vendor-web/    # Next.js 15 Vendor Web Portal (Vercel)
│   ├── admin-web/     # Next.js 15 Administrator Web Portal (Vercel)
│   └── showcase-web/  # Next.js 15 Online Showcase Homepage (Vercel)
├── packages/
│   └── shared/        # Shared Supabase database types, formatters & helpers
└── supabase/
    ├── migrations/    # PostgreSQL schema, RLS policies, RPCs, Realtime setup
    └── seed.sql       # Clean account-only seed (zero mock vehicles/bookings)
```

---

## Local Development

```powershell
pnpm install

# Run Showcase Homepage (http://localhost:3000)
pnpm dev:showcase

# Run Vendor Web Portal (http://localhost:3001)
pnpm dev:vendor

# Run Admin Web Portal (http://localhost:3002)
pnpm dev:admin
```

For Android builds and full testing instructions, see [DEMO_GUIDE.md](./DEMO_GUIDE.md).
