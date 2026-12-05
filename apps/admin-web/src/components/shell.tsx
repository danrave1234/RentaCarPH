"use client";

import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useRef,
  useState,
} from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
  Bell,
  CalendarDays,
  CarFront,
  ChartNoAxesCombined,
  ChevronDown,
  FileWarning,
  LayoutDashboard,
  LogOut,
  Menu,
  MessagesSquare,
  Settings,
  ShieldCheck,
  Store,
  Users,
  WalletCards,
  X,
} from "lucide-react";
import type { Tables } from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { clearAdminCache, useLive, useResource, useAction } from "@/lib/data";
import { Brand } from "./brand";
import { Notice } from "./ui";

const links = [
  ["/dashboard", "Dashboard", LayoutDashboard],
  ["/vendors", "Vendor Management", Store],
  ["/customers", "Customer Management", Users],
  ["/vehicles", "Vehicle Management", CarFront],
  ["/reservations", "Reservation Management", CalendarDays],
  ["/transactions", "Transaction Monitoring", WalletCards],
  ["/incidents", "Incident Reports", FileWarning],
  ["/reports", "Reports", ChartNoAxesCombined],
  ["/notifications", "Notifications", Bell],
  ["/messages", "Messages", MessagesSquare],
  ["/settings", "Settings", Settings],
] as const;
const AdminContext = createContext<{
  profile: Tables<"profiles">;
  refreshUnread: () => void;
} | null>(null);
export function useAdmin() {
  const admin = useContext(AdminContext);
  if (!admin) throw new Error("Administrator session required.");
  return admin;
}

export function Shell({
  admin,
  children,
}: {
  admin: Tables<"profiles">;
  children: React.ReactNode;
}) {
  const path = usePathname();
  const [drawer, setDrawer] = useState(false);
  const drawerRef = useRef<HTMLDialogElement>(null);
  const menuRef = useRef<HTMLButtonElement>(null);
  const logout = useAction();
  const getCount = useCallback(async () => {
    const r = await client()
      .from("notifications")
      .select("id", { count: "exact", head: true })
      .eq("user_id", admin.id)
      .eq("is_read", false);
    if (r.error) throw new Error(r.error.message);
    return r.count ?? 0;
  }, [admin.id]);
  const unread = useResource(getCount, "unread:" + admin.id);
  useLive("notifications", unread.refresh, "user_id=eq." + admin.id);
  useEffect(() => {
    const db = client();
    const { data } = db.auth.onAuthStateChange((event, session) => {
      if (event === "SIGNED_OUT" || (session && session.user.id !== admin.id)) {
        clearAdminCache();
        window.location.replace("/login");
      }
    });
    return () => data.subscription.unsubscribe();
  }, [admin.id]);
  useEffect(() => {
    if (drawer) drawerRef.current?.showModal();
    else drawerRef.current?.close();
  }, [drawer]);
  useEffect(() => setDrawer(false), [path]);
  const nav = (
    <>
      <div className="sidebar-brand">
        <Brand />
      </div>
      <nav aria-label="Administrator navigation">
        {links.map(([href, title, Icon]) => (
          <Link
            key={href}
            href={href}
            aria-current={path === href ? "page" : undefined}
            onClick={() => setDrawer(false)}
            className={path === href ? "nav-link active" : "nav-link"}
          >
            <Icon size={18} />
            <span>{title}</span>
          </Link>
        ))}
      </nav>
      <div className="sidebar-bottom">
        <button
          className="nav-link"
          disabled={logout.busy}
          onClick={() =>
            logout.run(async () => {
              const r = await client().auth.signOut({ scope: "local" });
              if (r.error) throw r.error;
              window.location.replace("/login");
            })
          }
        >
          <LogOut size={18} />
          Log Out
        </button>
        <Notice error={logout.error} />
      </div>
    </>
  );
  return (
    <AdminContext.Provider
      value={{ profile: admin, refreshUnread: unread.refresh }}
    >
      <aside className="sidebar desktop-sidebar no-print">{nav}</aside>
      <dialog
        ref={drawerRef}
        className="drawer no-print"
        aria-label="Navigation menu"
        onCancel={() => setDrawer(false)}
        onClose={() => {
          setDrawer(false);
          menuRef.current?.focus();
        }}
        onClick={(e) => {
          if (e.target === drawerRef.current) setDrawer(false);
        }}
      >
        <div className="sidebar mobile-sidebar">
          {nav}
          <button
            className="drawer-close icon-button"
            aria-label="Close menu"
            onClick={() => setDrawer(false)}
          >
            <X size={19} />
          </button>
        </div>
      </dialog>
      <div className="workspace">
        <header className="topbar no-print">
          <div className="header-title">
            <button
              ref={menuRef}
              className="menu-button icon-button"
              aria-label="Open menu"
              onClick={() => setDrawer(true)}
            >
              <Menu size={22} />
            </button>
            {links.find((l) => l[0] === path)?.[1] ?? "Dashboard"}
          </div>
          <div className="header-account">
            <Link
              className="bell"
              href="/notifications"
              aria-label={
                "Notifications" +
                (unread.data !== null ? ", " + unread.data + " unread" : "")
              }
            >
              <Bell size={20} />
              {!!unread.data && <b>{unread.data > 99 ? "99+" : unread.data}</b>}
            </Link>
            <Link className="account" href="/settings">
              <span className="account-icon">
                <ShieldCheck size={19} />
              </span>
              <span>
                <strong>System Administrator</strong>
                <small>Admin Account</small>
              </span>
              <ChevronDown size={14} />
            </Link>
          </div>
        </header>
        <main className="page-content" key={path}>
          {children}
        </main>
      </div>
    </AdminContext.Provider>
  );
}
