import { redirect } from "next/navigation";
import { adminProfile } from "@/lib/admin";

export default async function Home() {
  redirect((await adminProfile()) ? "/dashboard" : "/login");
}
