# RentaCarPH — Setup & Run Guide

This repository contains all **RentaCarPH** applications connected to the live **Cloud Supabase** backend (`https://pigfgxrnmgaxmdbjiazh.supabase.co`).

---

## 1. Live Deployments & Android APK

- **Showcase Homepage**: https://rentacarph.vercel.app
- **Vendor Web Portal**: https://rentacarph-vendor.vercel.app
- **Administrator Web Portal**: https://rentacarph-admin.vercel.app
- **Latest Android APK (GitHub Releases `v1.0.0`)**: https://github.com/danrave1234/RentaCarPH/releases/latest/download/RentaCarPH-android.apk

---

## 2. Choose the demo dataset

Use a development or demo Supabase project with the application schema installed. Set `$env:DATABASE_URL` to its PostgreSQL connection URI for a database owner, then run one command from the repository root. Without a connection URI, paste the selected SQL file into the target project's SQL Editor and click **Run**.

| To start with | Command | SQL Editor file |
| --- | --- | --- |
| Populated Cebu dashboards | `.\scripts\seed.ps1` or `.\scripts\seed.ps1 -Mode demo` | `supabase/seed_demo.sql` |
| Three verified accounts and an empty fleet | `.\scripts\seed.ps1 -Mode accounts` | `supabase/seed.sql` |

**Accounts mode deletes every operational row and every user outside the three core accounts, including self-registered users.** It also resets booking, payment and incident reference counters.

Demo mode creates eight accounts, six vehicles and five bookings. Rerunning it refreshes the dates around the current time. Sign in as the core renter to see a completed Vios rental and an upcoming Fortuner reservation, or as the core vendor to review Juan's Xpander extension request.

| Additional demo accounts | What to inspect |
| --- | --- |
| `mactan.vendor@rentacarph.com` | Mactan Island Auto Rentals, its BR-V and Ranger, and Maria's completed rental |
| `lahug.vendor@rentacarph.com` | Lahug Premier Cars with a pending business permit |
| `juan@rentacarph.com`, `maria@rentacarph.com` | Verified renters with booking history |
| `kevin@rentacarph.com` | Pending KYC with two document records |

The verification rows contain example Storage paths. Opening a document preview requires a matching file in the private `kyc-documents` bucket.

All seeded users share the password **`RentaCar2026!`**. Both modes include these core accounts.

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
