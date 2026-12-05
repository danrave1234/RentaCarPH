import { ProtectedShell } from "@/components/shell";
export default function PortalLayout({ children }: { children: React.ReactNode }) {
  return <ProtectedShell>{children}</ProtectedShell>;
}
