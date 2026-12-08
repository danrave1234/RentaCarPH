"use client";

import { useEffect, useState, type FormEvent } from "react";
import {
  IconArrowRight as ArrowRight,
  IconEye as Eye,
  IconEyeOff as EyeOff,
  IconLock as LockKeyhole,
  IconMail as Mail,
  IconShieldCheck as ShieldCheck,
} from "@tabler/icons-react";
import { client } from "@/lib/supabase";
import { Brand } from "./brand";

export function LoginForm() {
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [visible, setVisible] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  useEffect(() => {
    let current = true;
    const db = client();
    void db.auth.getUser().then(async ({ data }) => {
      if (!data.user || !current) return;
      const result = await db
        .from("profiles")
        .select("role,is_active")
        .eq("id", data.user.id)
        .maybeSingle();
      if (
        current &&
        !result.error &&
        (result.data?.role !== "admin" || !result.data.is_active)
      ) {
        await db.auth.signOut({ scope: "local" });
        if (current)
          setError("An active administrator account is required to sign in.");
      }
    });
    return () => {
      current = false;
    };
  }, []);

  async function signIn(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setError("");
    try {
      const db = client();
      const login = await db.auth.signInWithPassword({
        email: email.trim(),
        password,
      });
      if (login.error) throw login.error;
      const profile = await db
        .from("profiles")
        .select("role,is_active")
        .eq("id", login.data.user.id)
        .single();
      if (
        profile.error ||
        profile.data.role !== "admin" ||
        !profile.data.is_active
      ) {
        await db.auth.signOut({ scope: "local" });
        throw new Error(
          profile.error
            ? "Your profile could not be verified. Please try again."
            : "An active administrator account is required to sign in.",
        );
      }
      window.location.replace("/dashboard");
    } catch (err) {
      setError(
        err instanceof Error
          ? err.message
          : "Unable to sign in. Please try again.",
      );
      setBusy(false);
    }
  }
  return (
    <main className="login-page">
      <div className="login-card">
        <section className="login-art">
          <Brand />
          <div className="login-intro">
            <span className="mini-label">
              <ShieldCheck size={16} /> Administrator access
            </span>
            <h1>
              RentaCarPH
              <br />
              Admin Portal
            </h1>
          </div>
          <div className="road-lines" aria-hidden="true" />
          <img className="login-car" src="/fleet-car.webp" alt="" />
        </section>
        <section className="login-fields">
          <span className="icon-box">
            <LockKeyhole size={23} />
          </span>
          <h2>Sign in</h2>
          <p>Enter your administrator account details.</p>
          <form onSubmit={signIn}>
            <label>
              Email address
              <div className="input-icon">
                <Mail size={17} />
                <input
                  type="email"
                  required
                  autoComplete="username"
                  placeholder="admin@rentacarph.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                />
              </div>
            </label>
            <label>
              Password
              <div className="input-icon">
                <LockKeyhole size={17} />
                <input
                  type={visible ? "text" : "password"}
                  required
                  autoComplete="current-password"
                  placeholder="Enter your password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                />
                <button
                  type="button"
                  className="icon-button"
                  aria-label={visible ? "Hide password" : "Show password"}
                  onClick={() => setVisible(!visible)}
                >
                  {visible ? <EyeOff size={17} /> : <Eye size={17} />}
                </button>
              </div>
            </label>
            {error && (
              <p className="error-box" role="alert">
                {error}
              </p>
            )}
            <button className="button primary" disabled={busy}>
              {busy ? "Signing in…" : "Sign in"}
              <ArrowRight size={17} />
            </button>
          </form>
        </section>
      </div>
    </main>
  );
}
