"use client";

import { useEffect, useId, useRef, useState } from "react";
import { CarFront, Inbox, X, LoaderCircle } from "lucide-react";
import { getStatusTone, formatStatusLabel } from "@rentacarph/shared";
import type { LucideIcon } from "lucide-react";
import { errorText } from "./session";

export function Brand({ showSubtitle = true }: { showSubtitle?: boolean }) {
  return (
    <span className="brand">
      <svg viewBox="0 0 128 30" aria-hidden="true">
        <path
          fill="currentColor"
          d="M2 24c11-5 21-7 32-9C48 3 68 0 88 5c8 2 14 6 21 11l15 4 2 4-21-3C91 10 81 7 64 8c-11 1-19 4-29 11L2 26z"
        />
        <path d="M17 26c32-8 65-9 93-3" fill="none" stroke="currentColor" strokeWidth="2" />
      </svg>
      <span className="wordmark">
        RentaCar<b>PH</b>
      </span>
      {showSubtitle && <span className="brand-sub">Vendor Portal</span>}
    </span>
  );
}

export function Loading({ label = "Loading your workspace…" }: { label?: string }) {
  return (
    <div className="loading" role="status">
      <LoaderCircle size={20} className="animate-spin" />
      {label}
    </div>
  );
}

export function Alert({ children }: { children: React.ReactNode }) {
  return (
    <div className="alert" role="alert">
      {children}
    </div>
  );
}

export function Empty({
  title,
  children,
  icon: Icon = Inbox,
}: {
  title: string;
  children?: React.ReactNode;
  icon?: LucideIcon;
}) {
  return (
    <div className="empty">
      <span className="empty-icon">
        <Icon size={26} />
      </span>
      <strong>{title}</strong>
      {children && <p>{children}</p>}
    </div>
  );
}

export function Status({ value, label }: { value: string; label?: string }) {
  return (
    <span className={"status " + getStatusTone(value)}>
      <i />
      {label || formatStatusLabel(value)}
    </span>
  );
}

export function VehiclePhoto({
  url,
  name,
  large = false,
}: {
  url?: string;
  name: string;
  large?: boolean;
}) {
  const [broken, setBroken] = useState("");
  return (
    <span className={large ? "fleet-photo" : "vehicle-thumb"}>
      {url && url !== broken ? (
        <img src={url} alt={name} loading="lazy" onError={() => setBroken(url)} />
      ) : (
        <CarFront aria-label={name} />
      )}
    </span>
  );
}

export function Metric({
  icon: Icon,
  label,
  value,
}: {
  icon: LucideIcon;
  label: string;
  value: React.ReactNode;
}) {
  return (
    <div className="card metric">
      <span className="icon-box">
        <Icon size={22} />
      </span>
      <div>
        <p>{label}</p>
        <strong>{value}</strong>
      </div>
    </div>
  );
}

export function Field({
  label,
  children,
  wide = false,
}: {
  label: string;
  children: React.ReactNode;
  wide?: boolean;
}) {
  return (
    <label className={"field" + (wide ? " wide" : "")}>
      <span>{label}</span>
      {children}
    </label>
  );
}

export function Modal({
  title,
  onClose,
  children,
  busy = false,
}: {
  title: string;
  onClose: () => void;
  children: React.ReactNode;
  busy?: boolean;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  useEffect(() => {
    const el = dialog.current;
    const previous = document.body.style.overflow;
    el?.showModal();
    document.body.style.overflow = "hidden";
    return () => {
      el?.close();
      document.body.style.overflow = previous;
    };
  }, []);
  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      className="modal"
      onCancel={(e) => {
        e.preventDefault();
        if (!busy) onClose();
      }}
    >
      <div className="modal-heading">
        <h2 id={titleId}>{title}</h2>
        <button className="icon-btn" aria-label="Close dialog" disabled={busy} onClick={onClose}>
          <X size={20} />
        </button>
      </div>
      <div className="modal-body">{children}</div>
    </dialog>
  );
}

export function useAction() {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  const lock = useRef(false);
  async function run(action: () => Promise<void>) {
    if (lock.current) return;
    lock.current = true;
    setBusy(true);
    setError("");
    try {
      await action();
    } catch (err) {
      setError(errorText(err));
    } finally {
      lock.current = false;
      setBusy(false);
    }
  }
  return { busy, error, run };
}
