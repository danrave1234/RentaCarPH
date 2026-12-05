"use client";
import { useEffect } from "react";
import { useRouter } from "next/navigation";
import { useSession } from "@/components/session";
import { WorkspaceSkeleton } from "@/components/ui";

export default function Home() {
  const { state } = useSession();
  const router = useRouter();
  useEffect(() => {
    if (state.status !== "loading")
      router.replace(state.status === "ready" ? "/dashboard" : "/login");
  }, [router, state.status]);
  return <WorkspaceSkeleton />;
}
