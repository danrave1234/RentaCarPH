import { UnderConstruction } from "@/components/under-construction";
import { Incidents } from "@/features/reports";
import { upcomingModules } from "@/lib/module-status";

export const metadata = { title: "Incident Reports" };
export default function Page() {
  return upcomingModules.incidents ? <UnderConstruction title="Incident Reports" /> : <Incidents />;
}
