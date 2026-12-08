"use client";

import {
  createContext,
  useContext,
  useEffect,
  useRef,
  useState,
} from "react";
import Link from "next/link";
import { usePathname, useRouter, useSearchParams } from "next/navigation";
import {
  IconBell as Bell,
  IconCalendarWeek as CalendarDays,
  IconCar as CarFront,
  IconChartHistogram as ChartNoAxesCombined,
  IconChevronDown as ChevronDown,
  IconFileAlert as FileWarning,
  IconLayoutDashboard as LayoutDashboard,
  IconLogout as LogOut,
  IconMenu2 as Menu,
  IconMessages as MessagesSquare,
  IconSettings as Settings,
  IconShieldCheck as ShieldCheck,
  IconBuildingStore as Store,
  IconUsers as Users,
  IconCards as WalletCards,
  IconX as X,
} from "@tabler/icons-react";
import { formatRelativeTime, type Tables } from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { clearAdminCache, useAction } from "@/lib/data";
import { alertDestination, useAdminNotifications } from "@/lib/notifications";
import { Brand } from "./brand";
import { Avatar, Notice } from "./ui";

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
  notifications: ReturnType<typeof useAdminNotifications>;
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
  const searchParams = useSearchParams();
  const router = useRouter();
  const [drawer, setDrawer] = useState(false);
  const drawerRef = useRef<HTMLDialogElement>(null);
  const menuRef = useRef<HTMLButtonElement>(null);
  const [panel, setPanel] = useState<"notifications" | "account" | null>(null);
  const notificationsRef = useRef<HTMLDivElement>(null);
  const bellTrigger = useRef<HTMLButtonElement>(null);
  const accountRef = useRef<HTMLDivElement>(null);
  const accountTrigger = useRef<HTMLButtonElement>(null);
  const notifications = useAdminNotifications(admin.id);
  const { source, action, markRead } = notifications;
  const count = source.data?.filter((alert) => !alert.is_read).length ?? 0;
  const unreadBadge = count > 99 ? "99+" : count;
  const notificationsOpen = panel === "notifications";
  const accountOpen = panel === "account";
  const adminName = admin.full_name || admin.email;
  const avatar = admin.avatar_url?.trim()
    ? <Avatar name={adminName} src={admin.avatar_url} />
    : <ShieldCheck size={20} />;
  const logout = useAction();
  function signOut() {
    void logout.run(async () => {
      const r = await client().auth.signOut({ scope: "local" });
      if (r.error) throw r.error;
      clearAdminCache();
      window.location.replace("/login");
    });
  }
  function openAlert(alert: Tables<"notifications">) {
    const origin = window.location.href;
    const navigate = () => {
      if (window.location.href !== origin) return;
      setPanel(null);
      router.push(alertDestination(alert));
    };
    if (alert.is_read) navigate();
    else markRead(alert.id, navigate);
  }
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
  useEffect(() => {
    setDrawer(false);
    setPanel(null);
  }, [path, searchParams]);
  useEffect(() => {
    if (!panel) return;
    const container = panel === "account" ? accountRef : notificationsRef;
    const trigger = panel === "account" ? accountTrigger : bellTrigger;
    function dismissOutside(event: Event) {
      if (event.target instanceof Node && !container.current?.contains(event.target))
        setPanel(null);
    }
    function dismissOnEscape(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setPanel(null);
        trigger.current?.focus();
      }
    }
    document.addEventListener("pointerdown", dismissOutside);
    document.addEventListener("focusin", dismissOutside);
    document.addEventListener("keydown", dismissOnEscape);
    return () => {
      document.removeEventListener("pointerdown", dismissOutside);
      document.removeEventListener("focusin", dismissOutside);
      document.removeEventListener("keydown", dismissOnEscape);
    };
  }, [panel]);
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
            prefetch={true}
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
          onClick={signOut}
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
      value={{ profile: admin, notifications }}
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
            <div className="notification-menu" ref={notificationsRef}>
              <button
                type="button"
                ref={bellTrigger}
                className="bell"
                aria-label={source.data ? `Notifications, ${count} unread` : "Notifications"}
                aria-current={path === "/notifications" ? "page" : undefined}
                aria-expanded={notificationsOpen}
                aria-controls="notification-panel"
                onClick={() => setPanel((current) => current === "notifications" ? null : "notifications")}
              >
                <Bell size={21} aria-hidden />
                {count > 0 && <b aria-hidden>{unreadBadge}</b>}
              </button>
              <section
                id="notification-panel"
                className="topbar-panel notification-panel"
                aria-labelledby="notification-panel-title"
                hidden={!notificationsOpen}
              >
                <div className="notification-header">
                  <h2 id="notification-panel-title">Notifications</h2>
                  {count > 0 && (
                    <button
                      type="button"
                      className="notification-mark-read"
                      disabled={action.busy}
                      onClick={() => {
                        bellTrigger.current?.focus();
                        markRead();
                      }}
                    >
                      Mark all read
                    </button>
                  )}
                </div>
                <Notice error={source.error} retry={source.refresh} />
                <Notice error={action.error} />
                {source.data?.length ? (
                  <ul className="notification-list">
                    {source.data.slice(0, 5).map((alert) => (
                      <li key={alert.id}>
                        <button
                          className={alert.is_read ? "notification-row" : "notification-row unread"}
                          type="button"
                          disabled={action.busy}
                          onClick={() => openAlert(alert)}
                        >
                          <strong>{alert.title}</strong>
                          <small>
                            {!alert.is_read && <span className="sr-only">Unread. </span>}
                            <time dateTime={alert.created_at}>{formatRelativeTime(alert.created_at)}</time>
                          </small>
                        </button>
                      </li>
                    ))}
                  </ul>
                ) : source.data ? (
                  <p className="notification-empty">No alerts to show.</p>
                ) : !source.error && (
                  <p className="notification-empty" role="status">Loading alerts…</p>
                )}
                <Link className="notification-footer" href="/notifications" onClick={() => setPanel(null)}>
                  View all notifications
                </Link>
              </section>
            </div>
            <div className="account-menu" ref={accountRef}>
              <button
                type="button"
                ref={accountTrigger}
                className="account"
                aria-label={`System Administrator account for ${adminName}`}
                aria-expanded={accountOpen}
                aria-controls="account-panel"
                onClick={() => setPanel((current) => current === "account" ? null : "account")}
              >
                <span className="account-icon" aria-hidden>{avatar}</span>
                <span className="account-label">
                  <strong>System Administrator</strong>
                  <small>{adminName}</small>
                </span>
                <ChevronDown className="account-chevron" size={14} aria-hidden />
              </button>
              <div id="account-panel" className="topbar-panel account-panel" hidden={!accountOpen}>
                <div className="account-details">
                  <span className="account-icon" aria-hidden>{avatar}</span>
                  <div className="account-identity">
                    <strong>{adminName}</strong>
                    <small>{admin.email}</small>
                    <span className="account-role">Administrator</span>
                  </div>
                </div>
                <Link href="/settings" onClick={() => setPanel(null)}>
                  <Settings size={17} aria-hidden /> Account Settings
                </Link>
                <Link href="/notifications" onClick={() => setPanel(null)}>
                  <Bell size={17} aria-hidden /> Notifications
                  {count > 0 && <span className="menu-count" aria-label={`${count} unread`}>{unreadBadge}</span>}
                </Link>
                <hr />
                <button className="account-logout" type="button" disabled={logout.busy} onClick={signOut}>
                  <LogOut size={17} aria-hidden /> Log Out
                </button>
                <Notice error={logout.error} />
              </div>
            </div>
          </div>
        </header>
        <main className="page-content">
          {children}
        </main>
      </div>
    </AdminContext.Provider>
  );
}
