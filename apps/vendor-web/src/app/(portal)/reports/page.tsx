import { Reports } from "@/components/finance";
import { UnderConstruction } from "@/components/under-construction";
import { upcomingModules } from "@/lib/module-status";

export const metadata = { title: "Reports" };
export default function Page() {
  return upcomingModules.reports ? <UnderConstruction title="Reports & Analytics" /> : <Reports />;
}
