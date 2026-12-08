"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import {
  IconBell as Bell,
  IconChevronRight as ChevronRight,
  IconChecks as CheckCheck,
  IconCoin as CircleDollarSign,
  IconSend as Send,
  IconShieldCheck as ShieldCheck,
} from "@tabler/icons-react";
import {
  formatDateShort,
  formatDateTimeShort,
  formatRelativeTime,
  formatStatusLabel,
  type Tables,
} from "@rentacarph/shared";
import { client } from "@/lib/supabase";
import { alertDestination } from "@/lib/notifications";
import {
  checked,
  collect,
  matches,
  useAction,
  useResource,
  useLive,
} from "@/lib/data";
import { useAdmin } from "@/components/shell";
import {
  Avatar,
  Details,
  Empty,
  Hero,
  FeedSkeleton,
  InboxSkeleton,
  Load,
  Notice,
  SearchBox,
  Section,
  Tabs,
} from "@/components/ui";

export function Notifications() {
  const router = useRouter();
  const { source, action, markRead } = useAdmin().notifications;
  const [filter, setFilter] = useState("");
  const data = source.data ?? [],
    rows = data.filter((n) =>
      filter === "unread" ? !n.is_read : filter === "read" ? n.is_read : true,
    );
  function mark(alert?: Tables<"notifications">) {
    if (alert?.is_read) {
      router.push(alertDestination(alert));
      return;
    }
    markRead(alert?.id, () => {
      if (alert && window.location.pathname === "/notifications")
        router.push(alertDestination(alert));
    });
  }
  return (
    <>
      <Hero
        title="Notifications"
        description="Review system alerts and updates for your administrator account."
      />
      <Section
        title="System alerts"
        action={
          <button
            className="button secondary"
            disabled={action.busy || !data.some((n) => !n.is_read)}
            onClick={() => mark()}
          >
            <CheckCheck size={16} />
            Mark all as read
          </button>
        }
      >
        <Tabs
          items={["unread", "read"]}
          all="All alerts"
          value={filter}
          change={setFilter}
        />
        <Load {...source} skeleton={<FeedSkeleton />} />
        <Notice error={action.error} />
        {source.data &&
          (rows.length ? (
            <ul className="alerts">
              {rows.map((n) => (
                <li className={n.is_read ? "" : "unread"} key={n.id}>
                  <button className="alert-row" type="button" disabled={action.busy} onClick={() => mark(n)}>
                    <span className="icon-box"><Bell size={18} /></span>
                    <span className="alert-copy">
                      <strong>{n.title}</strong>
                      <span className="alert-body">{n.body}</span>
                      <span className="alert-meta">
                        {!n.is_read && <b>Unread</b>}
                        <span>{formatStatusLabel(n.category)}</span>
                        <time dateTime={n.created_at}>{formatRelativeTime(n.created_at)}</time>
                      </span>
                    </span>
                    <ChevronRight size={16} aria-hidden />
                  </button>
                </li>
              ))}
            </ul>
          ) : (
            <div className="alerts-empty">
              <span className="icon-box"><Bell size={22} /></span>
              <strong>{filter === "unread" ? "You're all caught up" : filter === "read" ? "No read alerts yet" : "No notifications yet"}</strong>
              <small>{filter === "read" ? "Alerts you mark as read will appear here." : "New alerts will appear here when they arrive."}</small>
            </div>
          ))}
      </Section>
    </>
  );
}
const loadConversations = () =>
  collect(() =>
    client()
      .from("conversations")
      .select(
        "*,renter:profiles!conversations_renter_id_fkey(full_name,avatar_url),vendor:vendors(business_name,logo_url,owner:profiles!vendors_owner_user_id_fkey(avatar_url)),booking:bookings(booking_ref)",
      )
      .order("last_message_at", { ascending: false })
      .order("id"),
  );
type Conversation = Awaited<ReturnType<typeof loadConversations>>[number];
function Thread({
  conversation: c,
  body,
  setBody,
  sending,
  sendError,
  onReply,
}: {
  conversation: Conversation;
  body: string;
  setBody: (body: string) => void;
  sending: boolean;
  sendError: string;
  onReply: (refreshThread: () => void) => void;
}) {
  const { profile } = useAdmin();
  const load = useCallback(
    () =>
      collect(() =>
        client()
          .from("messages")
          .select("*,sender:profiles!messages_sender_id_fkey(full_name,role)")
          .eq("conversation_id", c.id)
          .order("created_at")
          .order("id"),
      ),
    [c.id],
  );
  const source = useResource(load, "messages:" + c.id);
  useLive("messages", source.refresh, "conversation_id=eq." + c.id);
  const scroller = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (scroller.current)
      scroller.current.scrollTop = scroller.current.scrollHeight;
  }, [source.data?.length]);
  return (
    <div className="thread">
      <div className="thread-head">
        <div className="thread-participants">
          <strong className="identity">
            <Avatar
              name={c.renter?.full_name ?? "Renter"}
              src={c.renter?.avatar_url}
            />
            {c.renter?.full_name ?? "Renter"}
          </strong>
          <strong className="identity">
            <Avatar
              name={c.vendor?.business_name ?? "Vendor"}
              src={c.vendor?.logo_url}
              fallbackSrc={c.vendor?.owner?.avatar_url}
            />
            {c.vendor?.business_name ?? "Vendor"}
          </strong>
        </div>
        <small>{c.booking?.booking_ref ?? "General conversation"}</small>
      </div>
      <div ref={scroller} className="bubbles">
        <Load {...source} skeleton={<InboxSkeleton threadOnly />} />
        {source.data?.map((m) => (
          <article
            key={m.id}
            className={"bubble" + (m.sender_id === profile.id ? " mine" : "")}
          >
            <strong>
              {m.sender?.role === "admin"
                ? "Support"
                : (m.sender?.full_name ?? "Participant")}
            </strong>
            <p>{m.body}</p>
            {m.attachment_url && /^https:\/\//i.test(m.attachment_url) && (
              <a href={m.attachment_url} target="_blank" rel="noreferrer">
                View attachment
              </a>
            )}
            <time dateTime={m.created_at}>
              {formatDateTimeShort(m.created_at)}
            </time>
          </article>
        ))}
        {source.data && !source.data.length && (
          <Empty text="No messages in this conversation." />
        )}
      </div>
      <form
        className="reply"
        onSubmit={(e) => {
          e.preventDefault();
          if (body.trim() && !sending) onReply(source.refresh);
        }}
      >
        <Notice error={sendError} />
        <label htmlFor="support-reply">Reply as support</label>
        <div>
          <input
            id="support-reply"
            value={body}
            onChange={(e) => setBody(e.target.value)}
            placeholder="Write a reply…"
          />
          <button
            className="button primary"
            disabled={sending || !body.trim()}
          >
            <Send size={15} />
            Send
          </button>
        </div>
      </form>
    </div>
  );
}
export function Messages() {
  const { profile } = useAdmin();
  const send = useAction();
  const source = useResource(loadConversations);
  useLive("conversations", source.refresh);
  const [query, setQuery] = useState(""),
    [id, setId] = useState(""),
    [drafts, setDrafts] = useState<Record<string, string>>({}),
    [lastSendId, setLastSendId] = useState("");
  const rows = (source.data ?? []).filter((c) =>
    matches(
      query,
      c.renter?.full_name,
      c.vendor?.business_name,
      c.booking?.booking_ref,
      c.last_message_text,
    ),
  );
  const c = rows.find((row) => row.id === id) ?? rows[0];
  function sendReply(conversationId: string, refreshThread: () => void) {
    const body = drafts[conversationId];
    setLastSendId(conversationId);
    void send.run(async () => {
      checked(
        await client()
          .from("messages")
          .insert({ conversation_id: conversationId, sender_id: profile.id, body: body.trim() })
          .select("id")
          .single(),
      );
    }, () => {
      setDrafts((current) => {
        if (current[conversationId] !== body) return current;
        const updated = { ...current };
        delete updated[conversationId];
        return updated;
      });
      refreshThread();
      source.refresh();
    });
  }
  return (
    <>
      <Hero
        title="Messages"
        description="Monitor renter and vendor conversations and respond as support."
      />
      <Section title="Platform conversations">
        <Load {...source} skeleton={<InboxSkeleton />} />
        {source.data && (
          <div className="inbox">
            <aside>
              <div className="thread-search">
                <SearchBox
                  value={query}
                  change={setQuery}
                  placeholder="Search conversations"
                />
              </div>
              <div className="conversation-list">
                {rows.map((row) => (
                  <button
                    key={row.id}
                    className={c?.id === row.id ? "chosen" : ""}
                    onClick={() => setId(row.id)}
                  >
                    <Avatar
                      name={row.renter?.full_name ?? "Renter"}
                      src={row.renter?.avatar_url}
                    />
                    <span>
                      <strong>{row.renter?.full_name ?? "Renter"}</strong>
                      <small className="identity">
                        {row.vendor && (
                          <Avatar
                            name={row.vendor.business_name}
                            src={row.vendor.logo_url}
                            fallbackSrc={row.vendor.owner?.avatar_url}
                            size="small"
                          />
                        )}
                        <span>
                          {row.vendor && `${row.vendor.business_name} · `}
                          {row.booking?.booking_ref ?? "General"}
                        </span>
                      </small>
                      <p>{row.last_message_text ?? "No messages yet"}</p>
                      <small>{formatRelativeTime(row.last_message_at)}</small>
                    </span>
                  </button>
                ))}
              </div>
              {!rows.length && <Empty text="No conversations found." />}
            </aside>
            {c ? (
              <Thread
                key={c.id}
                conversation={c}
                body={drafts[c.id] ?? ""}
                setBody={(body) => setDrafts((current) => ({ ...current, [c.id]: body }))}
                sending={send.busy}
                sendError={lastSendId === c.id ? send.error : ""}
                onReply={(refreshThread) => sendReply(c.id, refreshThread)}
              />
            ) : (
              <Empty text="Select a conversation to view messages." />
            )}
          </div>
        )}
      </Section>
    </>
  );
}
export function Settings() {
  const { profile } = useAdmin(),
    action = useAction();
  const load = useCallback(
    async () =>
      checked(
        await client()
          .from("profiles")
          .select("*")
          .eq("id", profile.id)
          .single(),
      ),
    [profile.id],
  );
  const source = useResource(load, "profile:" + profile.id),
    p = source.data ?? profile;
  const [edit, setEdit] = useState(false),
    [draft, setDraft] = useState({ name: "", phone: "", address: "" });
  function begin(p: Tables<"profiles">) {
    setDraft({
      name: p.full_name,
      phone: p.phone ?? "",
      address: p.address ?? "",
    });
    setEdit(true);
  }
  return (
    <>
      <Hero
        title="Settings"
        description="Manage your administrator profile and view platform commission details."
      />
      <div className="settings-grid">
        <Section
          title="Administrator profile"
          action={
            !edit && (
              <button className="button secondary" onClick={() => begin(p)}>
                Edit details
              </button>
            )
          }
        >
          <div className="panel-body">
            <div className="profile-heading">
              <Avatar name={p.full_name} size="large" />
              <div>
                <h3>{p.full_name}</h3>
                <small>
                  <ShieldCheck size={14} /> Administrator
                </small>
              </div>
            </div>
            <Notice error={source.error} retry={source.refresh} />
            {edit ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  void action.run(
                    async () => {
                      checked(
                        await client()
                          .from("profiles")
                          .update({
                            full_name: draft.name.trim(),
                            phone: draft.phone.trim() || null,
                            address: draft.address.trim() || null,
                          })
                          .eq("id", profile.id)
                          .select("id")
                          .single(),
                      );
                    },
                    () => {
                      setEdit(false);
                      source.refresh();
                    },
                  );
                }}
              >
                <label>
                  Full name
                  <input
                    required
                    value={draft.name}
                    onChange={(e) =>
                      setDraft({ ...draft, name: e.target.value })
                    }
                  />
                </label>
                <label>
                  Phone
                  <input
                    type="tel"
                    value={draft.phone}
                    onChange={(e) =>
                      setDraft({ ...draft, phone: e.target.value })
                    }
                  />
                </label>
                <label>
                  Address
                  <input
                    value={draft.address}
                    onChange={(e) =>
                      setDraft({ ...draft, address: e.target.value })
                    }
                  />
                </label>
                <Notice error={action.error} />
                <div className="actions">
                  <button
                    className="button primary"
                    disabled={action.busy || !draft.name.trim()}
                  >
                    Save changes
                  </button>
                  <button
                    type="button"
                    disabled={action.busy}
                    className="button secondary"
                    onClick={() => setEdit(false)}
                  >
                    Cancel
                  </button>
                </div>
              </form>
            ) : (
              <Details
                items={[
                  ["Email address", p.email],
                  ["Phone", p.phone],
                  ["Address", p.address],
                  ["Member since", formatDateShort(p.created_at)],
                ]}
              />
            )}
          </div>
        </Section>
        <Section title="Platform commission">
          <div className="panel-body commission">
            <span className="icon-box">
              <CircleDollarSign size={22} />
            </span>
            <strong>10%</strong>
            <h3>Default platform commission</h3>
            <p>
              The default vendor payout is 90% of the paid rental amount. Each
              payment records its commission and vendor payout.
            </p>
          </div>
        </Section>
      </div>
    </>
  );
}
