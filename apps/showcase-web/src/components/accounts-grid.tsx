"use client";

import { useState } from "react";
import { Check, Copy, Download, ExternalLink, ShieldCheck, Smartphone, Store } from "lucide-react";

type AccountCard = {
  role: string;
  subtitle: string;
  email: string;
  password: string;
  badge: string;
  portalLabel: string;
  portalHref: string;
  isDownload?: boolean;
  icon: "admin" | "vendor" | "renter";
};

export function AccountsGrid({
  vendorUrl,
  adminUrl,
  apkUrl,
}: {
  vendorUrl: string;
  adminUrl: string;
  apkUrl: string;
}) {
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const accounts: AccountCard[] = [
    {
      role: "Administrator",
      subtitle: "Platform oversight, KYC & Vendor approvals, reports",
      email: "admin@rentacarph.com",
      password: "RentaCar2026!",
      badge: "System Admin",
      portalLabel: "Open Admin Login",
      portalHref: `${adminUrl}/login`,
      icon: "admin",
    },
    {
      role: "Vendor (Cebu Rent-A-Car)",
      subtitle: "Fleet CRUD, Cebu pickup pins, reservations, live chat",
      email: "vendor@rentacarph.com",
      password: "RentaCar2026!",
      badge: "Verified Vendor",
      portalLabel: "Open Vendor Login",
      portalHref: `${vendorUrl}/login`,
      icon: "vendor",
    },
    {
      role: "Renter (Android App)",
      subtitle: "Vehicle search, Cebu map, GCash checkout & realtime chat",
      email: "renter@rentacarph.com",
      password: "RentaCar2026!",
      badge: "KYC Verified",
      portalLabel: "Download Android APK",
      portalHref: apkUrl,
      isDownload: true,
      icon: "renter",
    },
  ];

  async function copy(key: string, value: string) {
    try {
      await navigator.clipboard.writeText(value);
      setCopiedKey(key);
      setTimeout(() => setCopiedKey((prev) => (prev === key ? null : prev)), 1800);
    } catch {
      // Clipboard blocked on insecure context
    }
  }

  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
      {accounts.map((acc) => {
        const Icon = acc.icon === "admin" ? ShieldCheck : acc.icon === "vendor" ? Store : Smartphone;
        return (
          <div
            key={acc.email}
            className="bg-white rounded-2xl border border-gray-200 shadow-sm p-6 flex flex-col justify-between gap-5"
          >
            <div className="space-y-4">
              <div className="flex items-start justify-between gap-3">
                <div className="w-11 h-11 rounded-xl bg-red-50 text-[#990000] flex items-center justify-center shrink-0">
                  <Icon className="w-5 h-5" />
                </div>
                <span className="inline-flex items-center gap-1.5 text-xs font-semibold px-2.5 py-1 rounded-full bg-emerald-50 text-emerald-700 border border-emerald-200">
                  <span className="w-1.5 h-1.5 rounded-full bg-emerald-600" />
                  {acc.badge}
                </span>
              </div>

              <div>
                <h3 className="text-lg font-bold text-gray-900">{acc.role}</h3>
                <p className="text-sm text-gray-500 mt-1">{acc.subtitle}</p>
              </div>

              <div className="space-y-2.5 bg-[#F8F9FA] rounded-xl p-3.5 border border-gray-200/80">
                <div className="flex items-center justify-between gap-2">
                  <div className="min-w-0">
                    <div className="text-[11px] font-semibold uppercase tracking-wider text-gray-400">Email</div>
                    <div className="text-sm font-mono font-medium text-gray-900 truncate">{acc.email}</div>
                  </div>
                  <button
                    type="button"
                    onClick={() => void copy(`${acc.email}-email`, acc.email)}
                    className="shrink-0 inline-flex items-center gap-1 text-xs font-semibold px-2.5 py-1.5 rounded-lg border border-gray-200 bg-white hover:bg-red-50 hover:text-[#990000] hover:border-red-200 transition cursor-pointer"
                  >
                    {copiedKey === `${acc.email}-email` ? (
                      <>
                        <Check className="w-3.5 h-3.5 text-emerald-600" />
                        Copied
                      </>
                    ) : (
                      <>
                        <Copy className="w-3.5 h-3.5" />
                        Copy
                      </>
                    )}
                  </button>
                </div>

                <div className="border-t border-gray-200/80 pt-2.5 flex items-center justify-between gap-2">
                  <div className="min-w-0">
                    <div className="text-[11px] font-semibold uppercase tracking-wider text-gray-400">Password</div>
                    <div className="text-sm font-mono font-medium text-gray-900">{acc.password}</div>
                  </div>
                  <button
                    type="button"
                    onClick={() => void copy(`${acc.email}-pw`, acc.password)}
                    className="shrink-0 inline-flex items-center gap-1 text-xs font-semibold px-2.5 py-1.5 rounded-lg border border-gray-200 bg-white hover:bg-red-50 hover:text-[#990000] hover:border-red-200 transition cursor-pointer"
                  >
                    {copiedKey === `${acc.email}-pw` ? (
                      <>
                        <Check className="w-3.5 h-3.5 text-emerald-600" />
                        Copied
                      </>
                    ) : (
                      <>
                        <Copy className="w-3.5 h-3.5" />
                        Copy
                      </>
                    )}
                  </button>
                </div>
              </div>
            </div>

            <a
              href={acc.portalHref}
              target="_blank"
              rel="noopener noreferrer"
              className="w-full inline-flex items-center justify-center gap-2 rounded-xl border border-red-200 bg-red-50/70 hover:bg-[#990000] text-[#990000] hover:text-white font-semibold text-sm px-4 py-2.5 transition"
            >
              {acc.isDownload && <Download className="w-4 h-4" />}
              {acc.portalLabel}
              {!acc.isDownload && <ExternalLink className="w-4 h-4" />}
            </a>
          </div>
        );
      })}
    </div>
  );
}
