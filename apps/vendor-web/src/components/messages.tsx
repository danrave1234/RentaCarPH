"use client";

import { useEffect, useRef, useState } from "react";
import { ArrowLeft, Check, CheckCheck, MessageCircle, Search, Send, User } from "lucide-react";
import { formatDateShort, formatDateTimeShort, formatRelativeTime } from "@rentacarph/shared";
import { getConversations, getMessages, vehicleName, type Conversation } from "@/lib/queries";
import { supabase } from "@/lib/supabase";
import { errorText, useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Modal, Status, useAction, InboxSkeleton } from "./ui";

function subject(c: Conversation) {
  return c.booking
    ? c.booking.booking_ref + " · " + vehicleName(c.booking.vehicle)
    : "Rental enquiry";
}
function initials(name?: string | null) {
  return (name || "Renter")
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((n) => n[0])
    .join("")
    .toUpperCase();
}

function RenterAvatar({ renter }: { renter: Conversation["renter"] }) {
  const [failedUrl, setFailedUrl] = useState<string>();
  const url = renter?.avatar_url;
  return (
    <span className="avatar" aria-hidden="true">
      {url && url !== failedUrl
        ? <img src={url} alt="" onError={() => setFailedUrl(url)} />
        : initials(renter?.full_name)}
    </span>
  );
}

function RenterProfile({ conversation, close }: { conversation: Conversation; close: () => void }) {
  const { renter, booking } = conversation;
  return (
    <Modal title="Renter Profile" onClose={close}>
      <div className="form-stack">
        <div className="detail-banner renter-banner">
          <RenterAvatar renter={renter} />
          <div>
            <h3>{renter?.full_name || "Renter"}</h3>
            {renter?.kyc_status && <Status value={renter.kyc_status} />}
          </div>
        </div>
        {renter ? (
          <dl className="details">
            <dt>Email</dt><dd>{renter.email || "—"}</dd>
            <dt>Phone</dt><dd>{renter.phone || "—"}</dd>
            <dt>Address</dt><dd>{renter.address || "—"}</dd>
            <dt>Member Since</dt><dd>{formatDateShort(renter.created_at)}</dd>
          </dl>
        ) : <p>Renter details are unavailable.</p>}
        {booking && (
          <section>
            <h3>Related Booking</h3>
            <dl className="details">
              <dt>Booking ref</dt><dd>{booking.booking_ref}</dd>
              <dt>Vehicle</dt><dd>{vehicleName(booking.vehicle)}</dd>
              <dt>Plate number</dt><dd>{booking.vehicle?.plate_number || "—"}</dd>
              <dt>Pickup</dt><dd>{formatDateTimeShort(booking.pickup_at)}</dd>
              <dt>Return</dt><dd>{formatDateTimeShort(booking.return_at)}</dd>
              <dt>Status</dt><dd><Status value={booking.status} /></dd>
            </dl>
          </section>
        )}
      </div>
    </Modal>
  );
}

function Thread({ conversation: c, back }: { conversation: Conversation; back: () => void }) {
  const { user } = useAccount();
  const { refresh } = useLive();
  const messages = useRows(getMessages, c.id, "messages");
  const [body, setBody] = useState("");
  const [profileOpen, setProfileOpen] = useState(false);
  const [readError, setReadError] = useState("");
  const { busy, error, run } = useAction();
  const visible = useRef<HTMLDivElement>(null);
  const lastId = messages.data?.at(-1)?.id;
  useEffect(() => {
    if (visible.current) visible.current.scrollTop = visible.current.scrollHeight;
  }, [lastId]);
  useEffect(() => {
    const unread = (messages.data ?? []).filter((m) => !m.is_read && m.sender_id !== user.id);
    if (!unread.length) return;
    let active = true;
    async function mark() {
      if (document.visibilityState !== "visible" || !visible.current?.getClientRects().length)
        return;
      // A delivery that arrives during this request must stay unread until rendered.
      const lastRenderedAt = unread[unread.length - 1].created_at;
      const result = await supabase
        .from("messages")
        .update({ is_read: true })
        .eq("conversation_id", c.id)
        .neq("sender_id", user.id)
        .eq("is_read", false)
        .lte("created_at", lastRenderedAt);
      if (!active) return;
      if (result.error) setReadError(errorText(result.error));
      else {
        setReadError("");
        refresh("messages");
      }
    }
    void mark();
    document.addEventListener("visibilitychange", mark);
    return () => {
      active = false;
      document.removeEventListener("visibilitychange", mark);
    };
  }, [messages.data, c.id, user.id, refresh]);
  return (
    <section className="thread">
      <header>
        <button className="icon-btn mobile-back" aria-label="Back to conversations" onClick={back}>
          <ArrowLeft size={18} />
        </button>
        <button className="renter-identity" aria-haspopup="dialog"
          aria-label={`View profile for ${c.renter?.full_name || "renter"}`}
          onClick={() => setProfileOpen(true)}>
          <RenterAvatar renter={c.renter} />
          <span className="conv-copy">
            <strong>{c.renter?.full_name || "Renter"}</strong>
            <small>{subject(c)}</small>
          </span>
        </button>
        <button className="btn" aria-haspopup="dialog" onClick={() => setProfileOpen(true)}>
          <User size={16} /> View Profile
        </button>
      </header>
      <div ref={visible} className="message-scroll" role="log" aria-label="Message thread">
        <DataView resource={messages} skeleton={<InboxSkeleton threadOnly />}>
          {(rows) =>
            rows.length ? (
              rows.map((m) => (
                <div
                  key={m.id}
                  className={"bubble-row " + (m.sender_id === user.id ? "outgoing" : "incoming")}
                >
                  <div className="bubble">
                    <p>{m.body}</p>
                    <small>
                      {formatDateTimeShort(m.created_at)}
                      {m.sender_id === user.id &&
                        (m.is_read ? (
                          <CheckCheck aria-label="Read" size={14} />
                        ) : (
                          <Check aria-label="Sent" size={14} />
                        ))}
                    </small>
                  </div>
                </div>
              ))
            ) : (
              <Empty icon={MessageCircle} title="Start the conversation" />
            )
          }
        </DataView>
      </div>
      {(readError || error) && <Alert>{error || readError}</Alert>}
      <form
        className="composer"
        onSubmit={(e) => {
          e.preventDefault();
          if (!body.trim()) return;
          void run(async () => {
            const { error } = await supabase
              .from("messages")
              .insert({ conversation_id: c.id, sender_id: user.id, body: body.trim() });
            if (error) throw error;
            setBody("");
            refresh("messages", "conversations");
          });
        }}
      >
        <input
          aria-label="Message"
          placeholder="Write a message…"
          value={body}
          onChange={(e) => setBody(e.target.value)}
          disabled={busy}
        />
        <button className="btn primary" disabled={!body.trim() || busy}>
          <Send size={16} />
          Send
        </button>
      </form>
      {profileOpen && <RenterProfile conversation={c} close={() => setProfileOpen(false)} />}
    </section>
  );
}

export function Messages() {
  const { vendor } = useAccount();
  const list = useRows(getConversations, vendor.id, "conversations");
  const [selected, setSelected] = useState("");
  const [query, setQuery] = useState("");
  return (
    <DataView resource={list} skeleton={<InboxSkeleton />}>
      {(rows) => {
        const filtered = rows.filter((c) =>
          [c.renter?.full_name, subject(c), c.last_message_text]
            .join(" ")
            .toLowerCase()
            .includes(query.trim().toLowerCase()),
        );
        const current = rows.find((c) => c.id === selected) || filtered[0];
        return (
          <div className={"card chat" + (selected ? " show-thread" : "")}>
            <aside className="conversations">
              <div className="inbox-heading">
                <h2>Conversations</h2>
                <label className="search">
                  <Search size={16} />
                  <input
                    aria-label="Search conversations"
                    placeholder="Search conversations…"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                  />
                </label>
              </div>
              <div className="chat-list">
                {filtered.length ? (
                  filtered.map((c) => (
                    <button
                      key={c.id}
                      className={"conversation " + (current?.id === c.id ? "selected" : "")}
                      onClick={() => setSelected(c.id)}
                    >
                      <RenterAvatar renter={c.renter} />
                      <span className="conv-copy">
                        <strong>{c.renter?.full_name || "Renter"}</strong>
                        <small>{subject(c)}</small>
                        <span>{c.last_message_text || "No messages yet"}</span>
                        <time>{formatRelativeTime(c.last_message_at)}</time>
                      </span>
                    </button>
                  ))
                ) : (
                  <Empty title="No conversations found" />
                )}
              </div>
            </aside>
            {current ? (
              <Thread
                key={current.id + (selected ? "-selected" : "")}
                conversation={current}
                back={() => setSelected("")}
              />
            ) : (
              <div className="thread">
                <Empty icon={MessageCircle} title="No conversation selected" />
              </div>
            )}
          </div>
        );
      }}
    </DataView>
  );
}
