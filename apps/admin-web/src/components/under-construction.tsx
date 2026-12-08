import { IconBarrierBlock as Construction } from "@tabler/icons-react";
import Link from "next/link";

import { Hero, Section } from "@/components/ui";

export function UnderConstruction({ title }: { title: string }) {
  return (
    <>
      <Hero title={title} />
      <Section title="Under Construction">
        <div className="under-construction">
          <span className="icon-box" aria-hidden="true">
            <Construction size={22} />
          </span>
          <p>This module is scheduled for an upcoming development milestone.</p>
          <Link className="button primary" href="/dashboard">
            Back to Dashboard
          </Link>
        </div>
      </Section>
    </>
  );
}
