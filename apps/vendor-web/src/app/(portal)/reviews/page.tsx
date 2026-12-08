import { Reviews } from "@/components/reviews";
import { UnderConstruction } from "@/components/under-construction";
import { upcomingModules } from "@/lib/module-status";

export const metadata = { title: "Customer Reviews" };

export default function Page() {
  return upcomingModules.reviews ? <UnderConstruction title="Customer Reviews" /> : <Reviews />;
}
