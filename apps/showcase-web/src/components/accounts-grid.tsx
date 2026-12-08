"use client";

import { useState } from "react";

const sharedPassword = "RentaCar2026!";

export function AccountsGrid({ vendorUrl, adminUrl, apkUrl }: {
  vendorUrl: string;
  adminUrl: string;
  apkUrl: string;
}) {
  const [copyResult, setCopyResult] = useState<{ field: string; success: boolean } | null>(null);

  const accounts = [
    { role: "Renter", detail: "Verified renter", email: "renter@rentacarph.com", href: apkUrl, action: "Download the APK" },
    { role: "Vendor", detail: "Cebu Rent-A-Car", email: "vendor@rentacarph.com", href: `${vendorUrl}/login`, action: "Vendor sign in" },
    { role: "Administrator", detail: "System administrator", email: "admin@rentacarph.com", href: `${adminUrl}/login`, action: "Admin sign in" },
  ];

  async function copy(field: string, value: string) {
    try {
      await navigator.clipboard.writeText(value);
      setCopyResult({ field, success: true });
    } catch {
      setCopyResult({ field, success: false });
    }
  }

  return (
    <div>
      <ul className="account-list">
        {accounts.map(({ role, detail, email, href, action }) => (
          <li key={email}>
            <div><h3>{role}</h3><p>{detail}</p></div>
            <div className="copy-field">
              <span>{email}</span>
              <button type="button" aria-label={`Copy ${role.toLowerCase()} email`} onClick={() => void copy(`${role} email`, email)}>
                {copyResult?.field === `${role} email` && copyResult.success ? "Copied" : "Copy"}
              </button>
            </div>
            <a href={href}>{action}</a>
          </li>
        ))}
      </ul>
      <div className="shared-password">
        <strong>Shared password</strong>
        <div className="copy-field">
          <code>{sharedPassword}</code>
          <button type="button" aria-label="Copy shared password" onClick={() => void copy("Password", sharedPassword)}>
            {copyResult?.field === "Password" && copyResult.success ? "Copied" : "Copy"}
          </button>
        </div>
      </div>
      <p role="status" className={copyResult?.success ? "sr-only" : "copy-error"}>
        {copyResult?.success ? `${copyResult.field} copied.` : copyResult && "Clipboard access is unavailable. Select the text to copy it."}
      </p>
    </div>
  );
}
