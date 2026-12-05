"use client";

import { useState } from "react";
import { Bell, LockKeyhole } from "lucide-react";
import { noticeCategories } from "@/lib/categories";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { Alert, Field, useAction } from "./ui";

function PasswordSettings() {
  const { profile } = useAccount();
  const { busy, error, run } = useAction();
  const [notice, setNotice] = useState("");
  return (
    <section className="card">
      <div className="card-heading">
        <h2>
          <LockKeyhole />
          Account security
        </h2>
      </div>
      <div className="card-pad">
        <p className="muted">Signed in as {profile.email}</p>
        <form
          className="form-grid"
          onSubmit={(e) => {
            e.preventDefault();
            const form = e.currentTarget;
            const fields = new FormData(form);
            void run(async () => {
              setNotice("");
              const password = String(fields.get("password"));
              if (password !== fields.get("confirm"))
                throw new Error("Enter the same new password in both fields.");
              const auth = await supabase.auth.signInWithPassword({
                email: profile.email,
                password: String(fields.get("current")),
              });
              if (auth.error) throw auth.error;
              const { error } = await supabase.auth.updateUser({ password });
              if (error) throw error;
              form.reset();
              setNotice("Your password has been updated.");
            });
          }}
        >
          <Field wide label="Current password">
            <input type="password" name="current" autoComplete="current-password" required />
          </Field>
          <Field label="New password">
            <input
              type="password"
              name="password"
              minLength={8}
              autoComplete="new-password"
              required
            />
          </Field>
          <Field label="Confirm new password">
            <input
              type="password"
              name="confirm"
              minLength={8}
              autoComplete="new-password"
              required
            />
          </Field>
          {error && (
            <div className="wide">
              <Alert>{error}</Alert>
            </div>
          )}
          {notice && (
            <p className="success wide" role="status">
              {notice}
            </p>
          )}
          <div className="wide">
            <button className="btn primary" disabled={busy}>
              Update password
            </button>
          </div>
        </form>
      </div>
    </section>
  );
}

export function Settings() {
  const { user } = useAccount();
  const [preferences, setPreferences] = useState<Record<string, boolean>>(
    user.user_metadata.vendor_alerts || {},
  );
  const { busy, error, run } = useAction();
  const [saved, setSaved] = useState(false);
  return (
    <div className="page-stack settings">
      <PasswordSettings />
      <section className="card">
        <div className="card-heading">
          <h2>
            <Bell />
            Notification preferences
          </h2>
        </div>
        <div className="card-pad">
          <p className="muted">
            Choose which alerts appear while the portal is open. All updates are saved in
            Notifications.
          </p>
          {noticeCategories.map(({ key, name, icon: Icon }) => (
            <label key={key} className="pref-row">
              <span className="inline">
                <Icon size={17} />
                {name}
              </span>
              <input
                type="checkbox"
                role="switch"
                checked={preferences[key] !== false}
                onChange={(e) => {
                  setSaved(false);
                  setPreferences((p) => ({ ...p, [key]: e.target.checked }));
                }}
              />
            </label>
          ))}
          {error && <Alert>{error}</Alert>}
          {saved && (
            <p role="status" className="success">
              Notification preferences saved.
            </p>
          )}
          <button
            className="btn primary"
            disabled={busy}
            onClick={() =>
              void run(async () => {
                const { error } = await supabase.auth.updateUser({
                  data: { vendor_alerts: preferences },
                });
                if (error) throw error;
                setSaved(true);
              })
            }
          >
            Save preferences
          </button>
        </div>
      </section>
    </div>
  );
}
