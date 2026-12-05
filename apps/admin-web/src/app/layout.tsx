import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: { default: "RentaCarPH | Admin Portal", template: "%s | RentaCarPH" },
  description: "RentaCarPH administrator portal for rental operations.",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en-PH">
      <body>{children}</body>
    </html>
  );
}
