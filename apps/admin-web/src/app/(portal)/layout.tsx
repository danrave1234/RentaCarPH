import { redirect } from "next/navigation";
import { adminProfile } from "@/lib/admin";
import { Shell } from "@/components/shell";

export default async function PortalLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const admin = await adminProfile();
  if (!admin) redirect("/login");
  return <Shell admin={admin}>{children}</Shell>;
}
