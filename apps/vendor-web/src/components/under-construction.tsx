"use client";

import { IconBarrierBlock as Construction } from "@tabler/icons-react";
import Link from "next/link";

export function UnderConstruction({ title }: { title: string }) {
  return (
    <div className="page-stack">
      <section className="card under-construction">
        <span className="under-construction-icon" aria-hidden="true">
          <Construction size={28} />
        </span>
        <h1>{title}</h1>
        <span className="status red">Under Construction</span>
        <p>
          This module is currently under construction and scheduled for an
          upcoming development milestone.
        </p>
        <Link className="btn primary" href="/dashboard">
          Back to Dashboard
        </Link>
      </section>
    </div>
  );
}
