# RentaCarPH — Setup & Run Guide

This repository contains all **RentaCarPH** applications connected to the live **Cloud Supabase** backend (`https://pigfgxrnmgaxmdbjiazh.supabase.co`) with **zero mock vehicles, bookings, payments, or reports**.

---

## 1. Live Deployments & Android APK

- **Showcase Homepage**: https://rentacarph.vercel.app
- **Vendor Web Portal**: https://rentacarph-vendor.vercel.app
- **Administrator Web Portal**: https://rentacarph-admin.vercel.app
- **Latest Android APK (GitHub Releases `v1.0.0`)**: https://github.com/danrave1234/RentaCarPH/releases/latest/download/RentaCarPH-android.apk

---

## 2. Seeded User Accounts (`supabase/seed.sql`)

The idempotent account seed at `supabase/seed.sql` creates one verified account per role (all with password **`RentaCar2026!`**):

| Role | Portal / App | Email | Password | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Administrator** | Admin Web (`https://rentacarph-admin.vercel.app/login`) | `admin@rentacarph.com` | `RentaCar2026!` | Active / Admin |
| **Vendor** | Vendor Web (`https://rentacarph-vendor.vercel.app/login`) | `vendor@rentacarph.com` | `RentaCar2026!` | Verified (`Cebu Rent-A-Car`) |
| **Renter** | Android App (`RentaCarPH-android.apk`) | `renter@rentacarph.com` | `RentaCar2026!` | KYC Verified |

You can also register brand-new **Vendor** (`/register`) and **Renter** (`Sign Up` on Android) accounts at any time — they auto-confirm immediately for smooth thesis testing.

---

## 3. How to Run Locally

### Showcase Homepage (`http://localhost:3000`)
```powershell
cd c:\Users\Danrave\Desktop\Project\RentaCarPH
pnpm dev:showcase
```

### Vendor Web Portal (`http://localhost:3001`)
```powershell
cd c:\Users\Danrave\Desktop\Project\RentaCarPH
pnpm dev:vendor
```

### Administrator Web Portal (`http://localhost:3002`)
```powershell
cd c:\Users\Danrave\Desktop\Project\RentaCarPH
pnpm dev:admin
```

### Android Mobile App (Renter Main Product — Android-Only)
- **Download & install the latest Release APK** from GitHub Releases (`RentaCarPH-android.apk`), or install a local build via ADB:
  ```powershell
  adb install -r "c:\Users\Danrave\Desktop\Project\RentaCarPH\apps\mobile\build\app\outputs\flutter-apk\app-release.apk"
  ```
- **Or run from source in Flutter:**
  ```powershell
  . "c:\Users\Danrave\Desktop\Project\RentaCarPH\scripts\env.ps1"
  cd c:\Users\Danrave\Desktop\Project\RentaCarPH\apps\mobile
  flutter run
  ```
