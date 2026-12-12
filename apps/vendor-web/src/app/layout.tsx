import type { Metadata } from "next";
import "./globals.css";
import { SessionProvider } from "@/components/session";

export const metadata: Metadata = {
  title: { default: "Vendor Portal | RentaCarPH", template: "%s | RentaCarPH Vendor" },
  description: "Manage your Cebu rental fleet, reservations, and vendor account.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en-PH">
      <body>
        <SessionProvider>{children}</SessionProvider>
      </body>
    </html>
  );
}
