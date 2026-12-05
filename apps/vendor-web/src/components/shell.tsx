"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  Bell,
  CalendarDays,
  CarFront,
  ChartNoAxesColumnIncreasing,
  ChevronDown,
  CircleAlert,
  CreditCard,
  LayoutDashboard,
  LogOut,
  Menu,
  MessagesSquare,
  Settings,
  Store,
  X,
} from "lucide-react";
import { useAccount, useSession } from "./session";
import { LiveProvider, useLive } from "./live-data";
import { Alert, Brand, WorkspaceSkeleton, useAction } from "./ui";
import { supabase } from "@/lib/supabase";

const nav = [
  { path: "/dashboard", name: "Dashboard", icon: LayoutDashboard },
  { path: "/vehicles", name: "Vehicle Management", icon: CarFront },
  { path: "/reservations", name: "Reservations", icon: CalendarDays },
  { path: "/transactions", name: "Transactions", icon: CreditCard },
  { path: "/incidents", name: "Incident Reports", icon: CircleAlert },
  { path: "/notifications", name: "Notifications", icon: Bell },
  { path: "/messages", name: "Messages", icon: MessagesSquare },
  { path: "/reports", name: "Reports", icon: ChartNoAxesColumnIncreasing },
  { path: "/profile", name: "Vendor Profile", icon: Store },
  { path: "/settings", name: "Settings", icon: Settings },
];

function Workspace({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  const { vendor } = useAccount();
  const { notices, unreadMessages } = useLive();
  const unread = notices.data?.filter((item) => !item.is_read).length || 0;
  const drawer = useRef<HTMLDialogElement>(null);
  const [opened, setOpened] = useState(false);
  const { busy, error, run } = useAction();
  const current = nav.find((n) => n.path === path) ?? nav[0];
  function links(mobile: boolean) {
    return (
      <>
        <div className="brand-row">
          <Link
            aria-label="RentaCarPH dashboard"
            href="/dashboard"
            onClick={() => drawer.current?.close()}
          >
            <Brand />
          </Link>
          {mobile && (
            <button aria-label="Close navigation" onClick={() => drawer.current?.close()}>
              <X />
            </button>
          )}
        </div>
        <nav aria-label="Vendor navigation">
          {nav.map(({ path: href, name, icon: Icon }) => {
            const count =
              href === "/notifications" ? unread : href === "/messages" ? unreadMessages.data : 0;
            return (
              <Link
                key={href}
                href={href}
                onClick={() => drawer.current?.close()}
                aria-current={path === href ? "page" : undefined}
                className={"nav-link " + (path === href ? "active" : "")}
              >
                <Icon size={19} />
                <span>{name}</span>
                {!!count && <b className="nav-count" aria-label={count + " unread"}>{count}</b>}
              </Link>
            );
          })}
        </nav>
        <div className="logout">
          {error && <Alert>{error}</Alert>}
          <button
            disabled={busy}
            onClick={() =>
              void run(async () => {
                const { error } = await supabase.auth.signOut({ scope: "local" });
                if (error) throw error;
              })
            }
          >
            <LogOut size={18} />
            Log Out
          </button>
        </div>
      </>
    );
  }
  return (
    <div className="workspace">
      <a className="skip" href="#content">
        Skip to content
      </a>
      <aside className="sidebar no-print">{links(false)}</aside>
      <dialog
        className="drawer no-print"
        ref={drawer}
        onClose={() => setOpened(false)}
        aria-label="Navigation"
      >
        {links(true)}
      </dialog>
      <div className="workspace-body">
        <header className="topbar no-print">
          <div className="inline">
            <button
              className="menu-toggle icon-btn"
              aria-label="Open navigation"
              aria-expanded={opened}
              onClick={() => {
                drawer.current?.showModal();
                setOpened(true);
              }}
            >
              <Menu />
            </button>
            <h1>{current.name}</h1>
          </div>
          <div className="header-right">
            <Link
              className="bell-link"
              href="/notifications"
              aria-label={unread + " unread notifications"}
            >
              <Bell size={21} />
              {unread > 0 && <b>{unread}</b>}
            </Link>
            <Link
              href="/profile"
              className="account-pill"
              aria-label={"Vendor profile for " + vendor.business_name}
            >
              <span className="account-icon">
                {vendor.logo_url ? <img src={vendor.logo_url} alt="" /> : <Store size={16} />}
              </span>
              <span>{vendor.business_name}</span>
              <ChevronDown size={14} />
            </Link>
          </div>
        </header>
        <main id="content" className="page-content">
          {children}
        </main>
      </div>
    </div>
  );
}

export function ProtectedShell({ children }: { children: React.ReactNode }) {
  const { state, reload } = useSession();
  const router = useRouter();
  useEffect(() => {
    if (state.status === "guest" || state.status === "denied") router.replace("/login");
  }, [state.status, router]);
  if (state.status === "error")
    return (
      <main className="gate">
        <Alert>{state.message}</Alert>
        <button className="btn" onClick={reload}>
          Try again
        </button>
        <Link href="/login">Return to sign in</Link>
      </main>
    );
  if (state.status !== "ready") return <WorkspaceSkeleton />;
  return (
    <LiveProvider key={state.account.user.id}>
      <Workspace>{children}</Workspace>
    </LiveProvider>
  );
}
