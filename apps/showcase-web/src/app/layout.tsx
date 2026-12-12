import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "RentaCarPH",
  description:
    "Compare cars from local rental companies in Cebu City, choose your dates, and arrange pickup with the RentaCarPH Android app.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en">
      <body className="antialiased">{children}</body>
    </html>
  );
}
