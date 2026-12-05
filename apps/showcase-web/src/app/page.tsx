import {
  CheckCircle2,
  CreditCard,
  Database,
  Download,
  ExternalLink,
  FileCheck2,
  GitBranch,
  Layers,
  Lock,
  MapPin,
  MessageSquare,
  ShieldCheck,
  Smartphone,
  Store,
  UserPlus,
} from "lucide-react";
import { RentaCarLogo } from "@/components/brand";
import { ApkQrCard } from "@/components/qr-card";
import { AccountsGrid } from "@/components/accounts-grid";
import {
  ADMIN_URL,
  getLatestAndroidRelease,
  GITHUB_REPO_URL,
  SHOWCASE_URL,
  VENDOR_URL,
} from "@/lib/links";

export const revalidate = 300;

const FEATURES = [
  {
    icon: Layers,
    title: "Role-Based Multi-Portal Ecosystem",
    description:
      "Three tailored applications — Android Renter App, Vendor Web Portal, and Administrator Web Portal — unified on one Cloud Supabase backend.",
  },
  {
    icon: FileCheck2,
    title: "KYC & Business Permit Verification",
    description:
      "Renters upload Driver's License & Government ID (JPEG/PNG/PDF) and Vendors submit business permits, reviewed live inside the Admin queue.",
  },
  {
    icon: MapPin,
    title: "Cebu City Geospatial Map Linkage",
    description:
      "Vendors use the Google Maps SDK & Geocoding API to search Cebu addresses and set pickup pins. Renters can open directions in Google Maps or Waze.",
  },
  {
    icon: CreditCard,
    title: "Conflict-Safe Booking & GCash Checkout",
    description:
      "PostgreSQL date-overlap guards prevent double bookings, paired with a Simulated GCash checkout flow and instant receipt confirmation.",
  },
  {
    icon: MessageSquare,
    title: "Supabase Realtime Chat & Live Streams",
    description:
      "Direct Renter-to-Vendor messaging, instant booking status updates, and Android local notifications backed by Supabase Realtime channels.",
  },
  {
    icon: Layers,
    title: "SWR Caching & Skeleton Loading",
    description:
      "Vendor and admin pages show cached records as soon as you return. On the first visit, placeholders follow the layout of the incoming data.",
  },
  {
    icon: Lock,
    title: "Mobile-Responsive UI & RLS Security",
    description:
      "Every web portal adapts cleanly from mobile phones to desktops, protected by PostgreSQL Row-Level Security and SECURITY DEFINER RPCs.",
  },
];

const WALKTHROUGH_STEPS = [
  {
    step: "01",
    title: "Install the Android APK",
    detail:
      "Download RentaCarPH-android.apk from GitHub Releases (or scan the QR code above) and install it on any Android phone or emulator.",
  },
  {
    step: "02",
    title: "Sign In or Self-Register",
    detail:
      "Use any of the 3 seeded accounts below — or register a brand-new Vendor or Renter account live (auto-confirmed for evaluation).",
  },
  {
    step: "03",
    title: "Vendor Lists a Cebu Vehicle",
    detail:
      "Open the Vendor Web Portal, add a vehicle with photos, daily rate, and an exact Cebu City pickup pin on the interactive map.",
  },
  {
    step: "04",
    title: "Renter Books & Pays via GCash",
    detail:
      "Browse the live vehicle on Android, select pickup/return dates, complete Simulated GCash checkout, and chat with the Vendor in real time.",
  },
  {
    step: "05",
    title: "Admin Verifies & Exports Reports",
    detail:
      "Open the Admin Web Portal to approve KYC/Vendor documents, monitor active reservations, and export platform analytics to CSV.",
  },
];

export default async function ShowcaseHomePage() {
  const release = await getLatestAndroidRelease();
  const { version, sizeLabel, apkUrl, releaseUrl } = release;

  return (
    <div className="min-h-screen flex flex-col bg-[#F8F9FA] text-gray-900">
      {/* Sticky Responsive Navbar */}
      <header className="sticky top-0 z-40 bg-white/95 backdrop-blur border-b border-gray-200/90">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-3 flex items-center justify-between gap-3">
          <a href="#" className="shrink-0" aria-label="RentaCarPH Home">
            <RentaCarLogo dark />
          </a>

          <nav className="hidden lg:flex items-center gap-6 text-sm font-medium text-gray-600">
            <a href="#apps" className="hover:text-[#990000] transition">
              Applications
            </a>
            <a href="#accounts" className="hover:text-[#990000] transition">
              Test Accounts
            </a>
            <a href="#features" className="hover:text-[#990000] transition">
              Features
            </a>
            <a href="#architecture" className="hover:text-[#990000] transition">
              Architecture
            </a>
            <a href="#walkthrough" className="hover:text-[#990000] transition">
              Testing Guide
            </a>
          </nav>

          <div className="flex items-center gap-2 shrink-0">
            <a
              href={VENDOR_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hidden sm:inline-flex items-center gap-1 text-xs sm:text-sm font-semibold px-3 py-2 rounded-xl border border-gray-200 bg-white hover:border-red-200 hover:bg-red-50 hover:text-[#990000] transition"
            >
              Vendor Portal
              <ExternalLink className="w-3.5 h-3.5" />
            </a>
            <a
              href={ADMIN_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="hidden md:inline-flex items-center gap-1 text-xs sm:text-sm font-semibold px-3 py-2 rounded-xl border border-gray-200 bg-white hover:border-red-200 hover:bg-red-50 hover:text-[#990000] transition"
            >
              Admin Portal
              <ExternalLink className="w-3.5 h-3.5" />
            </a>
            <a
              href={apkUrl}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex items-center gap-1.5 text-xs sm:text-sm font-semibold px-3.5 py-2 rounded-xl bg-[#990000] hover:bg-[#7f0000] text-white shadow-sm transition"
            >
              <Download className="w-4 h-4" />
              <span>Download APK ({version})</span>
            </a>
          </div>
        </div>
      </header>

      <main className="flex-1">
        {/* Crimson Hero Section */}
        <section className="relative overflow-hidden bg-gradient-to-br from-[#8B0000] via-[#990000] to-[#DC2626] text-white">
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -top-24 -right-24 w-96 h-96 rounded-full bg-white/10 blur-3xl"
          />
          <div
            aria-hidden="true"
            className="pointer-events-none absolute -bottom-24 -left-24 w-80 h-80 rounded-full bg-black/20 blur-3xl"
          />

          <div className="relative max-w-6xl mx-auto px-4 sm:px-6 py-12 sm:py-16 lg:py-20">
            <div className="grid grid-cols-1 lg:grid-cols-12 gap-10 items-center">
              <div className="lg:col-span-7 space-y-6">
                <div className="inline-flex items-center gap-2 rounded-full bg-white/15 border border-white/25 px-3.5 py-1.5 text-xs font-semibold tracking-wide">
                  <span className="w-2 h-2 rounded-full bg-emerald-300" />
                  Cebu City Car Rental Platform · Thesis &amp; Capstone Showcase
                </div>

                <h1 className="text-3xl sm:text-4xl lg:text-5xl font-black tracking-tight leading-tight">
                  One Connected Car Rental Platform for Cebu City.
                </h1>

                <p className="text-sm sm:text-base text-red-50/90 leading-relaxed max-w-2xl">
                  <strong>RentaCarPH</strong> connects verified Cebu car rental vendors, mobile renters on Android, and
                  platform administrators in real time through <strong>Cloud Supabase</strong>.
                </p>

                <div className="flex flex-wrap items-center gap-3 pt-1">
                  <a
                    href={apkUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center justify-center gap-2 rounded-xl bg-white text-[#990000] hover:bg-red-50 font-bold text-sm px-5 py-3 shadow-lg transition"
                  >
                    <Download className="w-4 h-4" />
                    Download Latest Android APK ({version})
                  </a>
                  <a
                    href="#how-to-install"
                    className="text-sm font-semibold text-white underline underline-offset-4 hover:text-red-100"
                  >
                    How to install
                  </a>

                  <a
                    href={VENDOR_URL}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center justify-center gap-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/30 text-white font-semibold text-sm px-4 py-3 transition"
                  >
                    Open Vendor Portal
                    <ExternalLink className="w-4 h-4" />
                  </a>

                  <a
                    href={ADMIN_URL}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center justify-center gap-2 rounded-xl bg-white/15 hover:bg-white/25 border border-white/30 text-white font-semibold text-sm px-4 py-3 transition"
                  >
                    Open Admin Portal
                    <ExternalLink className="w-4 h-4" />
                  </a>
                </div>

                <div className="flex flex-wrap items-center gap-x-5 gap-y-2 text-xs text-red-100/90 pt-1">
                  <a
                    href={releaseUrl}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="inline-flex items-center gap-1.5 underline underline-offset-4 hover:text-white transition"
                  >
                    <GitBranch className="w-3.5 h-3.5" />
                    GitHub Releases ({version})
                  </a>
                  <span>·</span>
                  <span>{sizeLabel} · Android (ARM + ARM64)</span>
                  <span>·</span>
                  <span>Live Cloud Supabase (ap-southeast-1)</span>
                </div>

                <div className="pt-2 hidden sm:block">
                  <div className="rounded-2xl bg-black/20 border border-white/15 p-4 flex items-center gap-4 max-w-xl">
                    <img
                      src="/fleet-car.webp"
                      alt="RentaCarPH Cebu Fleet Preview"
                      className="w-28 h-16 object-contain rounded-lg bg-white/95 p-1.5 shrink-0"
                    />
                    <div className="text-xs text-red-50/90 leading-relaxed">
                      <div className="font-bold text-white text-sm">Ready for Live Panel Evaluation</div>
                      Try the pre-seeded Admin, Vendor, and Renter accounts below — or create brand-new accounts live
                      with instant auto-confirmation.
                    </div>
                  </div>
                </div>
              </div>

              <div className="lg:col-span-5 flex flex-col items-center">
                <ApkQrCard {...release} />
              </div>
            </div>
          </div>
        </section>

        {/* 3-App Product Suite */}
        <section id="apps" className="max-w-6xl mx-auto px-4 sm:px-6 py-14 sm:py-16">
          <div className="max-w-2xl mb-10">
            <span className="text-xs font-bold uppercase tracking-widest text-[#990000]">3-App Product Suite</span>
            <h2 className="text-2xl sm:text-3xl font-extrabold text-gray-900 mt-1.5">
              Purpose-Built Apps for Every Role
            </h2>
            <p className="text-sm sm:text-base text-gray-600 mt-2">
              Access each portal directly online or download the signed Android release APK straight from GitHub
              Releases.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
            {/* Android Renter App */}
            <div className="bg-white rounded-2xl border border-gray-200 shadow-sm p-6 flex flex-col justify-between gap-6">
              <div className="space-y-4">
                <div className="flex items-center justify-between gap-2">
                  <div className="w-11 h-11 rounded-xl bg-red-50 text-[#990000] flex items-center justify-center">
                    <Smartphone className="w-5 h-5" />
                  </div>
                  <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-red-50 text-[#990000] border border-red-100">
                    Flutter · Android-Only
                  </span>
                </div>
                <div>
                  <h3 className="text-lg font-bold text-gray-900">Renter Mobile App</h3>
                  <p className="text-sm text-gray-600 mt-1.5 leading-relaxed">
                    Browse verified Cebu vehicles, view pickup locations and open directions in Google Maps or Waze,
                    upload KYC documents, complete Simulated GCash checkout, and chat live with vendors.
                  </p>
                </div>
                <ul className="space-y-1.5 text-xs text-gray-600">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    Compact release APK ({sizeLabel} · Android (ARM + ARM64))
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    Realtime chat &amp; local Android notifications
                  </li>
                </ul>
              </div>
              <div className="flex flex-col gap-2">
                <a
                  href={apkUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#990000] hover:bg-[#7f0000] text-white font-semibold text-sm px-4 py-2.5 transition"
                >
                  <Download className="w-4 h-4" />
                  Download APK ({version})
                </a>
                <a
                  href={releaseUrl}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full inline-flex items-center justify-center gap-1.5 rounded-xl border border-gray-200 hover:border-red-200 hover:bg-red-50 hover:text-[#990000] text-gray-700 font-semibold text-xs px-4 py-2 transition"
                >
                  View GitHub Release ({version})
                  <ExternalLink className="w-3.5 h-3.5" />
                </a>
              </div>
            </div>

            {/* Vendor Web Portal */}
            <div className="bg-white rounded-2xl border border-gray-200 shadow-sm p-6 flex flex-col justify-between gap-6">
              <div className="space-y-4">
                <div className="flex items-center justify-between gap-2">
                  <div className="w-11 h-11 rounded-xl bg-red-50 text-[#990000] flex items-center justify-center">
                    <Store className="w-5 h-5" />
                  </div>
                  <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-gray-100 text-gray-700 border border-gray-200">
                    Next.js 15 · Responsive
                  </span>
                </div>
                <div>
                  <h3 className="text-lg font-bold text-gray-900">Vendor Web Portal</h3>
                  <p className="text-sm text-gray-600 mt-1.5 leading-relaxed">
                    Manage your Cebu rental fleet, pin exact pickup coordinates, submit business verification permits,
                    approve bookings, message renters in real time, and track earnings.
                  </p>
                </div>
                <ul className="space-y-1.5 text-xs text-gray-600">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    Interactive Cebu map picker &amp; fleet CRUD
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    Self-registration supported for new vendors
                  </li>
                </ul>
              </div>
              <div className="flex flex-col gap-2">
                <a
                  href={`${VENDOR_URL}/login`}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#990000] hover:bg-[#7f0000] text-white font-semibold text-sm px-4 py-2.5 transition"
                >
                  Open Vendor Login
                  <ExternalLink className="w-4 h-4" />
                </a>
                <a
                  href={`${VENDOR_URL}/register`}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full inline-flex items-center justify-center gap-1.5 rounded-xl border border-gray-200 hover:border-red-200 hover:bg-red-50 hover:text-[#990000] text-gray-700 font-semibold text-xs px-4 py-2 transition"
                >
                  <UserPlus className="w-3.5 h-3.5" />
                  Register New Vendor
                </a>
              </div>
            </div>

            {/* Admin Web Portal */}
            <div className="bg-white rounded-2xl border border-gray-200 shadow-sm p-6 flex flex-col justify-between gap-6">
              <div className="space-y-4">
                <div className="flex items-center justify-between gap-2">
                  <div className="w-11 h-11 rounded-xl bg-red-50 text-[#990000] flex items-center justify-center">
                    <ShieldCheck className="w-5 h-5" />
                  </div>
                  <span className="text-xs font-semibold px-2.5 py-1 rounded-full bg-gray-100 text-gray-700 border border-gray-200">
                    Next.js 15 · Responsive
                  </span>
                </div>
                <div>
                  <h3 className="text-lg font-bold text-gray-900">Administrator Web Portal</h3>
                  <p className="text-sm text-gray-600 mt-1.5 leading-relaxed">
                    Oversee platform KPIs, review and approve Renter KYC IDs &amp; Vendor business permits with inline
                    document inspection, audit fleet/bookings, and export CSV reports.
                  </p>
                </div>
                <ul className="space-y-1.5 text-xs text-gray-600">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    KYC &amp; Vendor verification queues
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-3.5 h-3.5 text-emerald-600 shrink-0" />
                    Live analytics &amp; 1-click CSV export
                  </li>
                </ul>
              </div>
              <div className="flex flex-col gap-2">
                <a
                  href={`${ADMIN_URL}/login`}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#990000] hover:bg-[#7f0000] text-white font-semibold text-sm px-4 py-2.5 transition"
                >
                  Open Admin Portal
                  <ExternalLink className="w-4 h-4" />
                </a>
                <div className="text-center text-xs text-gray-400 py-1.5">Role-gated to Administrator accounts</div>
              </div>
            </div>
          </div>
        </section>

        {/* Seeded Test Accounts */}
        <section id="accounts" className="bg-[#FEF2F2]/70 border-y border-red-100 py-14 sm:py-16">
          <div className="max-w-6xl mx-auto px-4 sm:px-6">
            <div className="flex flex-col md:flex-row md:items-end justify-between gap-4 mb-10">
              <div className="max-w-2xl">
                <span className="text-xs font-bold uppercase tracking-widest text-[#990000]">
                  Seeded Live Accounts
                </span>
                <h2 className="text-2xl sm:text-3xl font-extrabold text-gray-900 mt-1.5">
                  1-Click Credentials for Instant Testing
                </h2>
                <p className="text-sm sm:text-base text-gray-600 mt-2">
                  The <code>accounts</code> seed creates a clean workspace with test accounts.
                  The <code>demo</code> seed includes sample rental activity for the walkthrough.
                </p>
              </div>
              <div className="inline-flex items-center gap-2 text-xs font-semibold bg-white border border-red-200 text-[#990000] px-3.5 py-2 rounded-xl shadow-xs shrink-0">
                <UserPlus className="w-4 h-4" />
                Live Vendor &amp; Renter sign-up also enabled
              </div>
            </div>

            <AccountsGrid vendorUrl={VENDOR_URL} adminUrl={ADMIN_URL} apkUrl={apkUrl} />
          </div>
        </section>

        {/* Core Features & Technical Objectives */}
        <section id="features" className="max-w-6xl mx-auto px-4 sm:px-6 py-14 sm:py-16">
          <div className="max-w-2xl mb-10">
            <span className="text-xs font-bold uppercase tracking-widest text-[#990000]">
              Core Features &amp; Objectives
            </span>
            <h2 className="text-2xl sm:text-3xl font-extrabold text-gray-900 mt-1.5">
              Engineered for Real-World Car Rental Operations
            </h2>
            <p className="text-sm sm:text-base text-gray-600 mt-2">
              Every module maps directly to the capstone technical objectives — built without placeholder stubs or
              mocked API responses.
            </p>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-6">
            {FEATURES.map((feat) => {
              const Icon = feat.icon;
              return (
                <div
                  key={feat.title}
                  className="bg-white rounded-2xl border border-gray-200 p-6 shadow-xs hover:border-red-200 transition space-y-3"
                >
                  <div className="w-10 h-10 rounded-xl bg-red-50 text-[#990000] flex items-center justify-center">
                    <Icon className="w-5 h-5" />
                  </div>
                  <h3 className="text-base font-bold text-gray-900">{feat.title}</h3>
                  <p className="text-sm text-gray-600 leading-relaxed">{feat.description}</p>
                </div>
              );
            })}
          </div>
        </section>

        {/* Architecture & Tech Stack */}
        <section id="architecture" className="bg-white border-y border-gray-200 py-14 sm:py-16">
          <div className="max-w-6xl mx-auto px-4 sm:px-6">
            <div className="max-w-2xl mb-10">
              <span className="text-xs font-bold uppercase tracking-widest text-[#990000]">
                System Architecture
              </span>
              <h2 className="text-2xl sm:text-3xl font-extrabold text-gray-900 mt-1.5">
                Modern Monorepo &amp; Cloud Stack
              </h2>
            </div>

            <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
              <div className="rounded-2xl bg-[#F8F9FA] border border-gray-200 p-6 space-y-3">
                <div className="inline-flex items-center gap-2 text-sm font-bold text-[#990000]">
                  <Smartphone className="w-4 h-4" />
                  Mobile Client (Android)
                </div>
                <p className="text-sm text-gray-600 leading-relaxed">
                  Built with <strong>Flutter 3 (Dart)</strong>, GoRouter,
                  Supabase Flutter SDK, and Android Local Notifications. Distributed via GitHub Releases as an ARM +
                  ARM64 APK.
                </p>
              </div>

              <div className="rounded-2xl bg-[#F8F9FA] border border-gray-200 p-6 space-y-3">
                <div className="inline-flex items-center gap-2 text-sm font-bold text-[#990000]">
                  <Layers className="w-4 h-4" />
                  Web Portals (Vercel)
                </div>
                <p className="text-sm text-gray-600 leading-relaxed">
                  <strong>Next.js 15 (App Router)</strong>, React 19, TypeScript, Tailwind CSS v4, the Google Maps JavaScript API, and a
                  shared typed workspace package (<code>@rentacarph/shared</code>) auto-deployed on Vercel via GitHub.
                </p>
              </div>

              <div className="rounded-2xl bg-[#F8F9FA] border border-gray-200 p-6 space-y-3">
                <div className="inline-flex items-center gap-2 text-sm font-bold text-[#990000]">
                  <Database className="w-4 h-4" />
                  Cloud Backend (Supabase)
                </div>
                <p className="text-sm text-gray-600 leading-relaxed">
                  <strong>PostgreSQL 15</strong> (ap-southeast-1), Row-Level Security policies, <code>SECURITY DEFINER</code>{" "}
                  transactional RPCs, Supabase Auth, Storage buckets for KYC/fleet media, and Realtime WebSocket
                  streams.
                </p>
              </div>
            </div>
          </div>
        </section>

        {/* 5-Step Evaluator Testing Guide */}
        <section id="walkthrough" className="max-w-6xl mx-auto px-4 sm:px-6 py-14 sm:py-16">
          <div className="max-w-2xl mb-10">
            <span className="text-xs font-bold uppercase tracking-widest text-[#990000]">
              Evaluator Guide
            </span>
            <h2 className="text-2xl sm:text-3xl font-extrabold text-gray-900 mt-1.5">
              5-Step Live Testing Walkthrough
            </h2>
            <p className="text-sm sm:text-base text-gray-600 mt-2">
              Follow these five steps to experience the full RentaCarPH lifecycle across Android, Vendor Web, and Admin
              Web.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-5 gap-4">
            {WALKTHROUGH_STEPS.map((item) => (
              <div
                key={item.step}
                className="bg-white rounded-2xl border border-gray-200 p-5 flex flex-col gap-2.5 shadow-xs"
              >
                <span className="text-xs font-black tracking-widest text-[#990000] bg-red-50 border border-red-100 rounded-lg px-2.5 py-1 w-fit">
                  STEP {item.step}
                </span>
                <h3 className="text-sm font-bold text-gray-900">{item.title}</h3>
                <p className="text-xs text-gray-600 leading-relaxed">{item.detail}</p>
              </div>
            ))}
          </div>

          <div id="how-to-install" className="scroll-mt-20 mt-8 rounded-2xl bg-amber-50 border border-amber-200 p-5 text-xs sm:text-sm text-amber-950 leading-relaxed">
            <strong>Android APK Installation Note:</strong> Because <code>RentaCarPH-android.apk</code> is distributed
            directly via GitHub Releases (outside Google Play), Android will prompt you to allow{" "}
            <strong>&ldquo;Install unknown apps&rdquo;</strong> for your browser or file manager the first time you open
            the APK. Tap <em>Allow</em>, then tap <em>Install</em> to launch RentaCarPH.
          </div>
        </section>
      </main>

      {/* Footer */}
      <footer className="bg-gray-950 text-gray-300 border-t border-gray-800">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-10 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6">
          <div className="space-y-2">
            <RentaCarLogo />
            <p className="text-xs text-gray-400 max-w-md">
              Cebu City Car Rental Platform — Capstone Project Showcase. Android Mobile App (Flutter), Vendor Portal,
              and Administrator Portal.
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-x-5 gap-y-2 text-xs font-medium">
            <a href={SHOWCASE_URL} className="hover:text-white transition">
              Showcase Home
            </a>
            <a href={VENDOR_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Vendor Portal ↗
            </a>
            <a href={ADMIN_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Admin Portal ↗
            </a>
            <a href={GITHUB_REPO_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              GitHub Repo ↗
            </a>
            <a href={releaseUrl} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Releases (APK {version}) ↗
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
