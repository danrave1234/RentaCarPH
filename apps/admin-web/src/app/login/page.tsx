import { redirect } from "next/navigation";
import { adminProfile } from "@/lib/admin";
import { LoginForm } from "@/components/login-form";

export const metadata = { title: "Administrator sign in" };
export default async function Login() {
  if (await adminProfile()) redirect("/dashboard");
  return <LoginForm />;
}
