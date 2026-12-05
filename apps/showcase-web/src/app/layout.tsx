import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "RentaCarPH — Cebu City Car Rental Platform Showcase",
  description:
    "Thesis & Capstone showcase for RentaCarPH: Android Mobile App (Flutter), Vendor Web Portal (Next.js), and Administrator Web Portal powered by Supabase.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="antialiased">{children}</body>
    </html>
  );
}
