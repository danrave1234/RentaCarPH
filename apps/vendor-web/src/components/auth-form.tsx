"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { IconArrowRight as ArrowRight, IconEye as Eye, IconEyeOff as EyeOff, IconMapPin as MapPin, IconBuildingStore as Store } from "@tabler/icons-react";
import { supabase } from "@/lib/supabase";
import { Alert, Brand, Field, useAction } from "./ui";
import { useSession } from "./session";

export function AuthForm({ register = false }: { register?: boolean }) {
  const router = useRouter();
  const { state, reload } = useSession();
  const { run, busy, error } = useAction();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [visible, setVisible] = useState(false);
  const [notice, setNotice] = useState("");
  const [waiting, setWaiting] = useState(false);
  useEffect(() => {
    if (state.status === "ready") router.replace("/dashboard");
    if (state.status === "denied" || state.status === "error") setWaiting(false);
  }, [router, state.status]);

  function submit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const fields = new FormData(event.currentTarget);
    void run(async () => {
      setNotice("");
      if (register) {
        const businessAddress = String(fields.get("business_address") ?? "").trim();
        if (!businessAddress) throw new Error("Enter your business address.");
        const { data, error } = await supabase.auth.signUp({
          email: email.trim(),
          password,
          options: {
            data: {
              role: "vendor",
              full_name: fields.get("full_name"),
              phone: fields.get("phone"),
              business_name: fields.get("business_name"),
              business_address: businessAddress,
              vendor_setup_pending: true,
            },
            emailRedirectTo: window.location.origin + "/dashboard",
          },
        });
        if (error) throw error;
        if (!data.session) {
          const login = await supabase.auth.signInWithPassword({ email: email.trim(), password });
          if (login.error) throw login.error;
        }
        setWaiting(true);
      } else {
        const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
        if (error) throw error;
        setWaiting(true);
      }
    });
  }
  return (
    <main className="auth-screen">
      <div className="auth-layout">
        <section className="auth-cover">
          <Brand showSubtitle={false} />
          <div className="auth-cover-title">
            <span className="location">
              <MapPin size={15} /> Cebu, Philippines
            </span>
            <h2>
              Vendor
              <br />
              Portal
            </h2>
            <p>Manage your vehicles, reservations, and rental operations here.</p>
          </div>
          <div className="auth-art" aria-hidden="true" />
        </section>
        <section className="auth-panel">
          <div className="auth-form-wrap">
            <span className="icon-box auth-icon">
              <Store size={24} />
            </span>
            <h1>{register ? "Create a vendor account" : "Vendor sign in"}</h1>
            <p className="subheading">
              {register
                ? "Register your rental business with RentaCarPH."
                : "Sign in to your RentaCarPH workspace."}
            </p>
            {error && <Alert>{error}</Alert>}
            {(state.status === "denied" || state.status === "error") && (
              <Alert>
                {state.message}{" "}
                {state.status === "error" && (
                  <button className="text-btn" onClick={reload}>
                    Retry
                  </button>
                )}
              </Alert>
            )}
            {notice && (
              <p className="success" role="status">
                {notice}
              </p>
            )}
            <form onSubmit={submit} className={register ? "form-grid" : "form-stack"}>
              {register && (
                <>
                  <Field label="Full name">
                    <input name="full_name" autoComplete="name" required />
                  </Field>
                  <Field label="Business name">
                    <input name="business_name" autoComplete="organization" required />
                  </Field>
                </>
              )}
              <Field label="Email address" wide={!register}>
                <input
                  type="email"
                  autoComplete="email"
                  placeholder="you@business.com"
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                />
              </Field>
              {register && (
                <>
                  <Field label="Phone">
                    <input type="tel" autoComplete="tel" name="phone" required />
                  </Field>
                  <Field wide label="Business address">
                    <input name="business_address" autoComplete="street-address" required />
                  </Field>
                </>
              )}
              <Field wide label="Password">
                <span className="password-field">
                  <input
                    type={visible ? "text" : "password"}
                    autoComplete={register ? "new-password" : "current-password"}
                    minLength={register ? 8 : undefined}
                    placeholder={register ? "At least 8 characters" : "Enter your password"}
                    required
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                  />
                  <button
                    type="button"
                    aria-label={visible ? "Hide password" : "Show password"}
                    onClick={() => setVisible(!visible)}
                  >
                    {visible ? <EyeOff size={18} /> : <Eye size={18} />}
                  </button>
                </span>
              </Field>
              <button className="btn primary wide" disabled={busy || waiting}>
                {busy || waiting ? "Please wait…" : register ? "Create account" : "Sign in"}
                <ArrowRight size={17} />
              </button>
            </form>
            <p className="auth-switch">
              {register ? "Already have an account?" : "New to RentaCarPH?"}{" "}
              <Link href={register ? "/login" : "/register"}>
                {register ? "Sign in" : "Register as a vendor"}
              </Link>
            </p>
          </div>
        </section>
      </div>
    </main>
  );
}
