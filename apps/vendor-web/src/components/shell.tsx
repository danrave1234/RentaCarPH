"use client";

import { useEffect, useRef, useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  IconBell as Bell,
  IconCalendarWeek as CalendarDays,
  IconCar as CarFront,
  IconChartBar as ChartNoAxesColumnIncreasing,
  IconChevronDown as ChevronDown,
  IconAlertCircle as CircleAlert,
  IconCreditCard as CreditCard,
  IconLayoutDashboard as LayoutDashboard,
  IconLogout as LogOut,
  IconMenu2 as Menu,
  IconMessages as MessagesSquare,
  IconSettings as Settings,
  IconStar as Star,
  IconBuildingStore as Store,
  IconX as X,
} from "@tabler/icons-react";
import { formatRelativeTime } from "@rentacarph/shared";
import { noticeDestination } from "@/lib/categories";
import { useAccount, useSession } from "./session";
import { DataView, LiveProvider, useLive } from "./live-data";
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
  { path: "/reviews", name: "Customer Reviews", icon: Star },
  { path: "/reports", name: "Reports", icon: ChartNoAxesColumnIncreasing },
  { path: "/profile", name: "Vendor Profile", icon: Store },
  { path: "/settings", name: "Settings", icon: Settings },
];

function Workspace({ children }: { children: React.ReactNode }) {
  const path = usePathname();
  const { vendor, profile } = useAccount();
  const { notices, markNoticesRead, unreadMessages } = useLive();
  const unread = notices.data?.filter((item) => !item.is_read).length || 0;
  const unreadBadge = unread > 99 ? "99+" : unread;
  const drawer = useRef<HTMLDialogElement>(null);
  const [opened, setOpened] = useState(false);
  const [dropdown, setDropdown] = useState<"account" | "notifications" | null>(null);
  const accountMenu = useRef<HTMLDivElement>(null);
  const notificationsMenu = useRef<HTMLDivElement>(null);
  const accountTrigger = useRef<HTMLButtonElement>(null);
  const bellTrigger = useRef<HTMLButtonElement>(null);
  const { busy, error, run } = useAction();
  const current = nav.find((n) => n.path === path) ?? nav[0];
  const vendorLogo = vendor.logo_url ? <img src={vendor.logo_url} alt="" /> : <Store size={16} />;

  useEffect(() => {
    setDropdown(null);
  }, [path]);

  useEffect(() => {
    // The server metadata is clean. Strip the reported prefix if it is added
    // later, including when a background tab is restored.
    let lastCorrection = -Infinity;
    function cleanTitle() {
      const title = document.title.replace(/^(?:\s*\u{1F434}\uFE0F?)+\s*/u, "");
      // Avoid a mutation loop if another script repeatedly rewrites the title.
      if (title && title !== document.title && performance.now() - lastCorrection > 250) {
        lastCorrection = performance.now();
        document.title = title;
      }
    }
    cleanTitle();
    const observer = new MutationObserver(cleanTitle);
    observer.observe(document.head, { childList: true, subtree: true, characterData: true });
    window.addEventListener("pageshow", cleanTitle);
    return () => {
      window.removeEventListener("pageshow", cleanTitle);
      observer.disconnect();
    };
  }, [path]);

  useEffect(() => {
    if (!dropdown) return;
    const menu = dropdown === "account" ? accountMenu : notificationsMenu;
    const trigger = dropdown === "account" ? accountTrigger : bellTrigger;

    function dismissOutside(event: PointerEvent) {
      if (event.target instanceof Node && !menu.current?.contains(event.target)) {
        setDropdown(null);
      }
    }
    function dismissOnEscape(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setDropdown(null);
        trigger.current?.focus();
      }
    }
    document.addEventListener("pointerdown", dismissOutside);
    document.addEventListener("keydown", dismissOnEscape);
    return () => {
      document.removeEventListener("pointerdown", dismissOutside);
      document.removeEventListener("keydown", dismissOnEscape);
    };
  }, [dropdown]);

  function signOut() {
    void run(async () => {
      const { error } = await supabase.auth.signOut({ scope: "local" });
      if (error) throw error;
    });
  }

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
          <button disabled={busy} onClick={signOut}>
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
            <div className="topbar-menu notifications-menu" ref={notificationsMenu}>
              <button
                type="button"
                ref={bellTrigger}
                className="bell-link"
                aria-label={`Notifications, ${unread} unread`}
                aria-current={path === "/notifications" ? "page" : undefined}
                aria-expanded={dropdown === "notifications"}
                aria-controls="topbar-notifications"
                onClick={() => setDropdown(dropdown === "notifications" ? null : "notifications")}
              >
                <Bell size={21} aria-hidden="true" />
                {unread > 0 && <b aria-hidden="true">{unreadBadge}</b>}
              </button>
              <section
                id="topbar-notifications"
                className="topbar-panel notifications-panel"
                aria-labelledby="topbar-notifications-title"
                hidden={dropdown !== "notifications"}
              >
                <div className="notifications-panel-header">
                  <h2 id="topbar-notifications-title">Notifications</h2>
                  {unread > 0 && (
                    <button type="button" onClick={() => {
                      bellTrigger.current?.focus();
                      void markNoticesRead();
                    }}>
                      Mark all read
                    </button>
                  )}
                </div>
                <DataView resource={notices} skeleton={<p className="notifications-panel-empty">Loading notifications…</p>}>
                  {(rows) => rows.length ? (
                    <ul className="notifications-panel-list">
                      {rows.slice(0, 5).map((notice) => (
                        <li key={notice.id}>
                          <Link
                            className={notice.is_read ? undefined : "unread"}
                            href={noticeDestination(notice)}
                            onClick={() => {
                              void markNoticesRead(notice.id);
                              setDropdown(null);
                            }}
                          >
                            <strong>{notice.title}</strong>
                            <small>
                              {!notice.is_read && <span className="sr-only">Unread. </span>}
                              <time dateTime={notice.created_at}>{formatRelativeTime(notice.created_at)}</time>
                            </small>
                          </Link>
                        </li>
                      ))}
                    </ul>
                  ) : <p className="notifications-panel-empty">No notifications yet</p>}
                </DataView>
                <Link className="notifications-panel-footer" href="/notifications" onClick={() => setDropdown(null)}>
                  View all notifications
                </Link>
              </section>
            </div>
            <div className="topbar-menu" ref={accountMenu}>
              <button
                type="button"
                ref={accountTrigger}
                className="account-pill"
                aria-label={`Vendor account for ${vendor.business_name}`}
                aria-expanded={dropdown === "account"}
                aria-controls="topbar-account"
                onClick={() => setDropdown(dropdown === "account" ? null : "account")}
              >
                <span className="account-icon">{vendorLogo}</span>
                <span className="account-name">{vendor.business_name}</span>
                <ChevronDown className="account-chevron" size={14} aria-hidden="true" />
              </button>
              <div id="topbar-account" className="topbar-panel account-panel" hidden={dropdown !== "account"}>
                <div className="account-details">
                  <span className="account-icon">{vendorLogo}</span>
                  <div>
                    <strong>{vendor.business_name}</strong>
                    <small>{profile.email}</small>
                    <span className="topbar-badge">Vendor</span>
                  </div>
                </div>
                <Link href="/profile" onClick={() => setDropdown(null)}>
                  <Store size={17} aria-hidden="true" /> Vendor Profile
                </Link>
                <Link href="/settings" onClick={() => setDropdown(null)}>
                  <Settings size={17} aria-hidden="true" /> Account Settings
                </Link>
                <Link href="/notifications" onClick={() => setDropdown(null)}>
                  <Bell size={17} aria-hidden="true" /> Notifications
                  {unread > 0 && <span className="topbar-badge menu-count" aria-label={`${unread} unread`}>{unreadBadge}</span>}
                </Link>
                <hr />
                <button className="account-logout" type="button" disabled={busy} onClick={signOut}>
                  <LogOut size={17} aria-hidden="true" /> Log Out
                </button>
                {error && <Alert>{error}</Alert>}
              </div>
            </div>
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
