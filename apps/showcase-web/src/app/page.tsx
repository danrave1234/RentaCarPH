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
    title: "Pickup and return records",
    description:
      "Renters and vendors can use a pickup code and record photos, fuel level, and vehicle condition at handover.",
  },
  {
    title: "Identity and business verification",
    description:
      "Administrators review renter IDs, driver’s licenses, and vendor business permits.",
  },
  {
    title: "Pickup locations on a map",
    description:
      "Vendors set a pickup pin in Cebu City. Renters can open directions in Google Maps or Waze.",
  },
  {
    title: "Availability and checkout",
    description:
      "The platform blocks overlapping bookings. The demo uses simulated GCash payments and issues a receipt.",
  },
  {
    title: "Messages and booking updates",
    description:
      "Renters and vendors can message each other, and the Android app alerts renters when a booking changes.",
  },
  {
    title: "Rental extensions",
    description:
      "Renters can request more time in the app. Vendors review extension requests alongside their reservations.",
  },
];

const WALKTHROUGH_STEPS = [
  {
    title: "Install the Android APK",
    detail:
      "Download the APK or scan the QR code. Open the file on an Android phone or emulator.",
  },
  {
    title: "Sign in or create an account",
    detail:
      "Sign in with a test account, or create a new renter or vendor account.",
  },
  {
    title: "List a vehicle",
    detail:
      "In the vendor portal, add a car with photos, a daily rate, and a pickup location.",
  },
  {
    title: "Book a car",
    detail:
      "Choose a car and rental dates in the Android app, then try the simulated GCash checkout.",
  },
  {
    title: "Review rental activity",
    detail:
      "In the admin portal, review verification documents, check reservations, or export a CSV report.",
  },
];

export default async function ShowcaseHomePage() {
  const release = await getLatestAndroidRelease();
  const { version, sizeLabel, apkUrl, releaseUrl } = release;

  return (
    <div className="min-h-screen flex flex-col bg-[#F8F9FA] text-gray-900">
      <a href="#main" className="skip-link">Skip to content</a>
      <header className="sticky top-0 z-40 border-b border-gray-200 bg-white">
        <div className="mx-auto flex max-w-6xl flex-wrap items-center justify-between gap-x-5 gap-y-2 px-4 py-3 sm:px-6">
          <a href="#" className="shrink-0" aria-label="RentaCarPH home">
            <RentaCarLogo dark />
          </a>
          <nav aria-label="Showcase navigation" className="order-3 flex w-full flex-wrap items-center gap-x-5 gap-y-1 text-base font-medium text-gray-600 lg:order-0 lg:w-auto">
            <a href="#apps" className="py-1 hover:text-[#990000]">Applications</a>
            <a href="#accounts" className="py-1 hover:text-[#990000]">Test accounts</a>
            <a href="#features" className="hidden py-1 hover:text-[#990000] sm:inline">Features</a>
            <a href="#architecture" className="hidden py-1 hover:text-[#990000] sm:inline">Architecture</a>
            <a href="#walkthrough" className="py-1 hover:text-[#990000]">Testing guide</a>
          </nav>
          <a href="#download" className="rounded-sm bg-[#990000] px-3.5 py-2.5 text-base font-semibold text-white hover:bg-[#7f0000]">
            Android app
          </a>
        </div>
      </header>

      <main id="main" className="flex-1" tabIndex={-1}>
        <section id="download" className="showcase-hero text-white" aria-labelledby="showcase-title">
          <div className="mx-auto grid max-w-6xl items-center gap-8 px-4 py-10 sm:px-6 sm:py-13 lg:grid-cols-[minmax(0,1fr)_18rem] lg:gap-16 lg:py-15">
            <div>
              <p className="mb-3 text-sm font-semibold text-red-100">Thesis project showcase</p>
              <h1 id="showcase-title" className="max-w-2xl text-3xl leading-[1.12] font-semibold sm:text-4xl lg:text-[3.35rem]">
                A multi-vendor car rental platform for Cebu City
              </h1>
              <p className="mt-4 max-w-xl text-lg leading-relaxed text-white">
                Renters book cars in the Android app. Local rental companies manage listings and reservations,
                while administrators verify accounts and review rental activity.
              </p>

              <div className="mt-6 flex flex-wrap items-center gap-x-5 gap-y-3">
                <a href={apkUrl} className="inline-flex items-center gap-2 rounded-sm bg-white px-4 py-2.5 text-base font-semibold text-[#990000] hover:bg-red-50">
                  Download Android APK
                </a>
                <a href="#how-to-install" className="py-2 text-sm font-semibold underline underline-offset-4">
                  How to install
                </a>
              </div>
              <p className="mt-3 text-sm text-red-100">
                {version} · {sizeLabel} · Android
                {" · "}
                <a href={releaseUrl} className="underline underline-offset-4 hover:text-white">Release notes</a>
              </p>

              <div className="mt-7 flex flex-wrap items-center gap-x-5 gap-y-3 border-t border-white/35 pt-4">
                <img src="/fleet-car.webp" alt="" className="h-12 w-24 shrink-0 object-contain sm:h-14 sm:w-28" />
                <div className="flex flex-wrap gap-x-5 gap-y-2 text-sm font-semibold">
                  <a href={VENDOR_URL} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1.5 underline underline-offset-4">
                    Vendor portal
                  </a>
                  <a href={ADMIN_URL} target="_blank" rel="noopener noreferrer" className="inline-flex items-center gap-1.5 underline underline-offset-4">
                    Admin portal
                  </a>
                  <a href="#accounts" className="underline underline-offset-4">Test accounts</a>
                </div>
              </div>
            </div>
            <ApkQrCard apkUrl={apkUrl} />
          </div>
        </section>

        <section id="apps" className="showcase-section" aria-labelledby="apps-title">
          <h2 id="apps-title">Applications</h2>
          <ul className="application-list">
            <li>
              <h3>Renter app <small>Android</small></h3>
              <p>Browse cars, book rental dates, and contact the rental company from your phone.</p>
              <div className="entry-links">
                <a href={apkUrl}>Download the APK</a>
                <a href={releaseUrl}>Release notes</a>
              </div>
            </li>
            <li>
              <h3>Vendor portal <small>Web</small></h3>
              <p>List cars with photos and pickup locations, respond to bookings, and manage your fleet.</p>
              <div className="entry-links">
                <a href={`${VENDOR_URL}/login`}>Vendor sign in</a>
                <a href={`${VENDOR_URL}/register`}>Register as a vendor</a>
              </div>
            </li>
            <li>
              <h3>Admin portal <small>Web</small></h3>
              <p>Review renter and vendor documents, monitor reservations, and export reports.</p>
              <div className="entry-links"><a href={`${ADMIN_URL}/login`}>Admin sign in</a></div>
            </li>
          </ul>
        </section>

        <section id="accounts" className="showcase-section-band" aria-labelledby="accounts-title">
          <div className="showcase-section section-columns">
            <div>
              <h2 id="accounts-title">Test accounts</h2>
              <p className="section-intro">Use these accounts to try each role with sample cars and bookings.</p>
            </div>
            <AccountsGrid vendorUrl={VENDOR_URL} adminUrl={ADMIN_URL} apkUrl={apkUrl} />
          </div>
        </section>

        <section id="features" className="showcase-section" aria-labelledby="features-title">
          <h2 id="features-title">What the platform does</h2>
          <dl className="feature-list">
            {FEATURES.map(({ title, description }) => (
              <div key={title}>
                <dt>{title}</dt>
                <dd>{description}</dd>
              </div>
            ))}
          </dl>
        </section>

        <section id="architecture" className="showcase-section-band architecture-band" aria-labelledby="architecture-title">
          <div className="showcase-section section-columns">
            <div>
              <h2 id="architecture-title">System architecture</h2>
              <a className="architecture-source" href={GITHUB_REPO_URL}>View the source on GitHub</a>
            </div>
            <dl className="architecture-list">
              <div>
                <dt>Android app</dt>
                <dd>Flutter and Dart, with GoRouter, the Supabase SDK, and Android notifications. The APK is distributed through GitHub Releases.</dd>
              </div>
              <div>
                <dt>Web portals</dt>
                <dd>Next.js, React, and TypeScript on Vercel. The portals share a workspace package and use the Google Maps JavaScript API for pickup locations.</dd>
              </div>
              <div>
                <dt>Backend</dt>
                <dd>Supabase provides PostgreSQL, authentication, file storage, and real-time updates. Row-level security and transaction functions control database access.</dd>
              </div>
            </dl>
          </div>
        </section>

        <section id="walkthrough" className="showcase-section section-columns" aria-labelledby="guide-title">
          <div>
            <h2 id="guide-title">Testing guide</h2>
            <p className="section-intro">Use the renter app and both portals to walk through a sample rental.</p>
            <aside id="how-to-install" className="install-note" aria-labelledby="install-title">
              <h3 id="install-title">Installing the APK</h3>
              <p>Open the APK from GitHub. If Android asks, allow your browser or file manager to install the app, then return to the APK and tap Install.</p>
            </aside>
          </div>
          <ol className="testing-steps">
            {WALKTHROUGH_STEPS.map(({ title, detail }) => (
              <li key={title}><h3>{title}</h3><p>{detail}</p></li>
            ))}
          </ol>
        </section>
      </main>

      {/* Footer */}
      <footer className="bg-gray-950 text-gray-300 border-t border-gray-800">
        <div className="max-w-6xl mx-auto px-4 sm:px-6 py-10 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-6">
          <div className="space-y-2">
            <RentaCarLogo />
            <p className="text-xs text-gray-400 max-w-md">
              RentaCarPH thesis project · Cebu City, Philippines
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-x-5 gap-y-2 text-xs font-medium">
            <a href={SHOWCASE_URL} className="hover:text-white transition">
              Showcase Home
            </a>
            <a href={VENDOR_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Vendor Portal
            </a>
            <a href={ADMIN_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Admin Portal
            </a>
            <a href={GITHUB_REPO_URL} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              GitHub Repo
            </a>
            <a href={releaseUrl} target="_blank" rel="noopener noreferrer" className="hover:text-white transition">
              Releases (APK {version})
            </a>
          </div>
        </div>
      </footer>
    </div>
  );
}
