"use client";

import { useEffect, useRef, useState } from "react";
import { ArrowLeft, Check, CheckCheck, MessageCircle, Search, Send } from "lucide-react";
import { formatDateTimeShort, formatRelativeTime } from "@rentacarph/shared";
import { getConversations, getMessages, vehicleName, type Conversation } from "@/lib/queries";
import { supabase } from "@/lib/supabase";
import { errorText, useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, useAction, InboxSkeleton } from "./ui";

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

function Thread({ conversation: c, back }: { conversation: Conversation; back: () => void }) {
  const { user } = useAccount();
  const { refresh } = useLive();
  const messages = useRows(getMessages, c.id, "messages");
  const [body, setBody] = useState("");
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
        <span className="avatar">{initials(c.renter?.full_name)}</span>
        <div>
          <h3>{c.renter?.full_name || "Renter"}</h3>
          <small>{subject(c)}</small>
        </div>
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
                      <span className="avatar">{initials(c.renter?.full_name)}</span>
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
