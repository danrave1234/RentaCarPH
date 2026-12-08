import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "RentaCarPH — Cebu City Car Rental Platform Showcase",
  description:
    "Thesis showcase for RentaCarPH, a multi-vendor car rental platform for Cebu City. Try the Android app, vendor portal, and admin portal.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="antialiased">{children}</body>
    </html>
  );
}
