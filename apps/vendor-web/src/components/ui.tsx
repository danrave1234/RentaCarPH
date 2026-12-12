"use client";

import { useId, useLayoutEffect, useRef, useState } from "react";
import Link from "next/link";
import { IconArrowRight as ArrowRight, IconCar as CarFront, IconInbox as Inbox, IconX as X } from "@tabler/icons-react";
import { getStatusTone, formatStatusLabel } from "@rentacarph/shared";
import type { TablerIcon } from "@tabler/icons-react";
import { resolveVehiclePhotoUrl } from "@/lib/storage";
import { errorText } from "./session";

import { FeedSkeleton, SkeletonBar } from "@rentacarph/shared/skeletons";
export { FeedSkeleton, InboxSkeleton, SkeletonBar } from "@rentacarph/shared/skeletons";

export function Brand({ showSubtitle = true, dark = false }: { showSubtitle?: boolean; dark?: boolean }) {
  return (
    <span className={dark ? "brand brand-dark" : "brand"}>
      <img src={dark ? "/logo-crimson.png" : "/logo-white.png"} alt="RentaCarPH" />
      {showSubtitle && <span className="brand-sub">Vendor Portal</span>}
    </span>
  );
}

export function TableSkeleton({ rows = 4, cols = 4 }: { rows?: number; cols?: number }) {
  return (
    <div className="skeleton-table" role="status" aria-label="Loading records">
      {Array.from({ length: rows }, (_, row) => (
        <div key={row} style={{ gridTemplateColumns: "repeat(" + cols + ", minmax(0, 1fr))" }}>
          {Array.from({ length: cols }, (_, col) => <SkeletonBar key={col} width="80%" />)}
        </div>
      ))}
    </div>
  );
}

export function FleetGridSkeleton({ count = 3 }: { count?: number }) {
  return (
    <div className="fleet-grid" role="status" aria-label="Loading vehicles">
      {Array.from({ length: count }, (_, i) => (
        <div className="card vehicle-card" key={i}>
          <div className="vehicle-cover skeleton" />
          <div className="vehicle-body">
            <SkeletonBar width="64%" height="1.3rem" />
            <SkeletonBar width="82%" />
            <SkeletonBar width="40%" />
          </div>
        </div>
      ))}
    </div>
  );
}

export function WorkspaceSkeleton() {
  return (
    <div className="workspace" role="status" aria-label="Loading vendor workspace">
      <aside className="sidebar" aria-hidden="true">
        <div className="brand-row"><Brand /></div>
        <div className="skeleton-nav">
          {Array.from({ length: 9 }, (_, i) => <SkeletonBar key={i} width="78%" />)}
        </div>
      </aside>
      <div className="workspace-body">
        <div className="topbar"><SkeletonBar width="9rem" height="1.4rem" /></div>
        <div className="page-content page-stack">
          <div className="skeleton skeleton-hero" />
          <div className="metric-grid">
            {Array.from({ length: 4 }, (_, i) => <div className="skeleton skeleton-card" key={i} />)}
          </div>
          <div className="dashboard-grid">
            <div className="card"><TableSkeleton cols={5} /></div>
            <div className="card"><FeedSkeleton rows={3} /></div>
          </div>
        </div>
      </div>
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
  icon?: TablerIcon;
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
  const src = url ? resolveVehiclePhotoUrl(url) : "";
  return (
    <span className={large ? "fleet-photo" : "vehicle-thumb"}>
      {src && src !== broken ? (
        <img src={src} alt={name} loading="lazy" onError={() => setBroken(src)} />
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
  href,
  onClick,
}: {
  icon: TablerIcon;
  label: string;
  value: React.ReactNode;
  href?: string;
  onClick?: () => void;
}) {
  const labelId = useId();
  return (
    <div className={"card metric" + (href || onClick ? " metric-action" : "")}>
      <span className="icon-box">
        <Icon size={22} />
      </span>
      <div>
        <p id={labelId}>{label}</p>
        <strong>{value}</strong>
      </div>
      {href ? (
        <Link className="metric-link" href={href} aria-labelledby={labelId}>
          <ArrowRight size={16} aria-hidden="true" />
        </Link>
      ) : onClick && (
        <button className="metric-link" aria-labelledby={labelId} aria-haspopup="dialog" onClick={onClick}>
          <ArrowRight size={16} aria-hidden="true" />
        </button>
      )}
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
  wide = false,
}: {
  title: string;
  onClose: () => void;
  children: React.ReactNode;
  busy?: boolean;
  wide?: boolean;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  // Close while the dialog is still attached so focus can return to its opener.
  useLayoutEffect(() => {
    const el = dialog.current;
    const opener = document.activeElement;
    const previous = document.body.style.overflow;
    el?.showModal();
    document.body.style.overflow = "hidden";
    return () => {
      el?.close();
      document.body.style.overflow = previous;
      if (opener instanceof HTMLElement && opener.isConnected && document.activeElement === document.body) {
        opener.focus({ preventScroll: true });
      }
    };
  }, []);
  return (
    <dialog
      ref={dialog}
      aria-labelledby={titleId}
      className={wide ? "modal modal-wide" : "modal"}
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
