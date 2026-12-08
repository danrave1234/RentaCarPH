import { Incidents } from "@/components/incidents";
import { UnderConstruction } from "@/components/under-construction";
import { upcomingModules } from "@/lib/module-status";

export const metadata = { title: "Incident Reports" };
export default function Page() {
  return upcomingModules.incidents ? <UnderConstruction title="Incident Reports" /> : <Incidents />;
}
