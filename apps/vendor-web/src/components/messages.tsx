"use client";

import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from "react";
import Link from "next/link";
import { IconArrowLeft as ArrowLeft, IconCheck as Check, IconChecks as CheckCheck, IconMessageCircle as MessageCircle, IconPaperclip as Paperclip, IconSearch as Search, IconSend as Send, IconUser as User } from "@tabler/icons-react";
import { formatDateRange, formatDateShort, formatDateTimeShort, formatPHP, formatRelativeTime } from "@rentacarph/shared";
import { isDefinitiveWriteRejection, maxUploadBytes, photoAccept, uploadAttachment } from "@/lib/storage";
import { getConversations, getMessages, vehicleName, type Conversation } from "@/lib/queries";
import { supabase } from "@/lib/supabase";
import { errorText, useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Modal, Status, useAction, InboxSkeleton, VehiclePhoto } from "./ui";
import { PrivateAttachment } from "./private-attachment";

function subject(c: Conversation) {
  return c.booking
    ? c.booking.booking_ref + " · " + vehicleName(c.booking.vehicle)
    : c.inquired_vehicle ? vehicleName(c.inquired_vehicle) : "Rental enquiry";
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

function BookingContext({ booking, bookingId }: {
  booking: NonNullable<Conversation["booking"]>;
  bookingId: Conversation["booking_id"];
}) {
  const { vehicle } = booking;
  const name = vehicleName(vehicle);
  return (
    <section className="thread-booking" aria-label="Booked Vehicle">
      <div className="thread-booking-vehicle">
        <span aria-hidden="true"><VehiclePhoto url={vehicle?.images?.[0]} name={name} /></span>
        <div>
          <p className="thread-booking-label">Booked Vehicle</p>
          <strong>{name}</strong>
          {vehicle?.plate_number && <span className="thread-booking-plate">{vehicle.plate_number}</span>}
          <p className="thread-booking-dates">{booking.booking_ref} · {formatDateRange(booking.pickup_at, booking.return_at)}</p>
        </div>
      </div>
      <div className="thread-booking-actions">
        <Status value={booking.status} />
        {bookingId && <Link href={`/reservations?booking=${bookingId}`}>View booking</Link>}
      </div>
    </section>
  );
}

type Message = Awaited<ReturnType<typeof getMessages>>[number];
const mobileQuery = "(max-width: 860px)";
function watchLayout(change: () => void) {
  const media = window.matchMedia(mobileQuery);
  media.addEventListener("change", change);
  return () => media.removeEventListener("change", change);
}
const isMobile = () => window.matchMedia(mobileQuery).matches;

function Thread({ conversation: c, back, outgoing, setOutgoing }: {
  conversation: Conversation;
  back: () => void;
  outgoing: Message[];
  setOutgoing: React.Dispatch<React.SetStateAction<Message[]>>;
}) {
  const { user } = useAccount();
  const { refresh } = useLive();
  const messages = useRows(getMessages, c.id, "messages");
  const [body, setBody] = useState("");
  const [file, setFile] = useState<File>();
  const [fileError, setFileError] = useState("");
  const fileInput = useRef<HTMLInputElement>(null);
  const uploaded = useRef<{ file: File; path: string }>(null);
  const [sendingId, setSendingId] = useState("");
  const [profileOpen, setProfileOpen] = useState(false);
  const [readError, setReadError] = useState("");
  const { busy, error, run } = useAction();
  const visible = useRef<HTMLDivElement>(null);
  const savedIds = new Set(messages.data?.map((m) => m.id));
  const local = outgoing.filter((m) => m.conversation_id === c.id && !savedIds.has(m.id));
  const rows = [...(messages.data ?? []), ...local];
  const lastId = rows.at(-1)?.id;
  const lastUnreadAt = messages.data?.findLast((m) => !m.is_read && m.sender_id !== user.id)?.created_at;
  useEffect(() => {
    if (!messages.data?.length) return;
    const saved = new Set(messages.data.map((m) => m.id));
    setOutgoing((previous) => {
      const next = previous.filter((m) => !saved.has(m.id) || Date.parse(m.created_at) > Date.parse(c.last_message_at));
      return next.length === previous.length ? previous : next;
    });
  }, [messages.data, c.last_message_at, setOutgoing]);
  useEffect(() => {
    if (visible.current) visible.current.scrollTop = visible.current.scrollHeight;
  }, [lastId]);
  useEffect(() => {
    setReadError("");
    if (!lastUnreadAt) return;
    const cutoff = lastUnreadAt;
    let active = true;
    let marking = false;
    async function mark() {
      if (!active || marking || document.visibilityState !== "visible") return;
      marking = true;
      try {
        const { error } = await supabase.from("messages").update({ is_read: true })
          .eq("conversation_id", c.id).neq("sender_id", user.id)
          .eq("is_read", false).lte("created_at", cutoff);
        if (error) throw error;
        refresh("messages", "conversations");
      } catch (error) {
        marking = false;
        if (active) setReadError(errorText(error));
      }
    }
    void mark();
    document.addEventListener("visibilitychange", mark);
    window.addEventListener("focus", mark);
    return () => {
      active = false;
      document.removeEventListener("visibilitychange", mark);
      window.removeEventListener("focus", mark);
    };
  }, [lastUnreadAt, c.id, user.id, refresh]);

  async function send() {
    let path = uploaded.current?.file === file ? uploaded.current?.path : undefined;
    if (file && !path) {
      path = await uploadAttachment("chat-attachments", user.id, c.id, file);
      uploaded.current = { file, path };
    }
    const draft = body;
    const message: Message = {
      id: crypto.randomUUID(),
      conversation_id: c.id,
      sender_id: user.id,
      body: draft.trim() || (path?.endsWith(".pdf") ? "Sent a PDF" : "Sent a photo"),
      created_at: new Date().toISOString(),
      is_read: false,
      attachment_url: path ?? null,
    };
    setOutgoing((previous) => [...previous, message]);
    setSendingId(message.id);
    setBody("");
    let createdAt: string;
    try {
      const { data, error, status } = await supabase.from("messages").insert({
        id: message.id, conversation_id: c.id, sender_id: user.id, body: message.body,
        attachment_url: message.attachment_url,
      }).select("created_at").single();
      if (error) {
        if (path && isDefinitiveWriteRejection(error, status)) {
          uploaded.current = null;
          await supabase.storage.from("chat-attachments").remove([path]).catch(() => undefined);
        }
        throw error;
      }
      createdAt = data.created_at;
    } catch (error) {
      setOutgoing((previous) => previous.filter((m) => m.id !== message.id));
      setBody(draft);
      refresh("messages", "conversations");
      throw error;
    } finally {
      setSendingId("");
    }
    setFile(undefined);
    uploaded.current = null;
    setOutgoing((previous) => previous.map((m) => m.id === message.id ? { ...m, created_at: createdAt } : m));
    try {
      const { error } = await supabase.from("conversations")
        .update({ last_message_text: message.body, last_message_at: createdAt })
        .eq("id", c.id).eq("vendor_id", c.vendor_id)
        .or("last_message_at.is.null,last_message_at.lt." + createdAt);
      if (error) throw error;
    } catch (error) {
      throw new Error("Message sent, but the conversation preview could not be saved. " + errorText(error));
    } finally {
      refresh("messages", "conversations");
    }
  }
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
      {c.booking ? (
        <BookingContext booking={c.booking} bookingId={c.booking_id} />
      ) : c.inquired_vehicle ? (
        <section className="thread-booking inquiry-vehicle" aria-label="Inquiring About This Vehicle">
          <div className="thread-booking-vehicle">
            <span aria-hidden="true"><VehiclePhoto url={c.inquired_vehicle.images?.[0]} name={vehicleName(c.inquired_vehicle)} /></span>
            <div>
              <p className="thread-booking-label">Inquiring About This Vehicle</p>
              <strong>{vehicleName(c.inquired_vehicle)}</strong>
              <span className="thread-booking-plate">{c.inquired_vehicle.plate_number}</span>
              <p className="thread-booking-dates">{formatPHP(c.inquired_vehicle.daily_rate, true)}/day</p>
            </div>
          </div>
          <div className="thread-booking-actions"><Link href="/vehicles">View fleet</Link></div>
        </section>
      ) : (
        <div className="thread-inquiry">
          <MessageCircle size={16} aria-hidden="true" />
          <p><strong>Direct inquiry with {c.renter?.full_name || "Renter"}</strong> · Reply here to coordinate Cebu vehicle availability and pickup.</p>
        </div>
      )}
      <div ref={visible} className="message-scroll" role="log" aria-label="Message thread">
        <DataView resource={{ ...messages, data: messages.data || local.length ? rows : undefined }} skeleton={<InboxSkeleton threadOnly />}>
          {(rows) =>
            rows.length ? (
              rows.map((m) => (
                <div
                  key={m.id}
                  className={"bubble-row " + (m.sender_id === user.id ? "outgoing" : "incoming")}
                >
                  <div className="bubble">
                    {m.attachment_url && <PrivateAttachment key={m.attachment_url} bucket="chat-attachments" path={m.attachment_url} label="Chat photo" />}
                    <p>{m.body}</p>
                    <small>
                      {formatDateTimeShort(m.created_at)}
                      {m.id === sendingId ? "Sending…" : m.sender_id === user.id &&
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
      {fileError && <Alert>{fileError}</Alert>}
      {file && <div className="composer-file">
        <span>{file.name}</span>
        <button className="text-btn" type="button" disabled={busy} onClick={() => { setFile(undefined); uploaded.current = null; }}>Remove attachment</button>
      </div>}
      <form
        className="composer"
        onSubmit={(e) => {
          e.preventDefault();
          if (!busy && (body.trim() || file)) void run(send);
        }}
      >
        <input type="file" ref={fileInput} hidden accept={photoAccept + ",application/pdf,.pdf"}
          onChange={(e) => {
            const picked = e.currentTarget.files?.[0];
            e.currentTarget.value = "";
            if (!picked) return;
            if (!picked.size || picked.size > maxUploadBytes) {
              setFileError("Choose a nonempty photo or PDF up to 10 MB.");
              return;
            }
            setFileError("");
            setFile(picked);
            uploaded.current = null;
          }} />
        <button type="button" className="icon-btn" aria-label="Attach photo or PDF" title="Attach photo or PDF"
          disabled={busy} onClick={() => fileInput.current?.click()}><Paperclip size={18} /></button>
        <input
          aria-label="Message"
          placeholder="Write a message…"
          value={body}
          onChange={(e) => setBody(e.target.value)}
          disabled={busy}
        />
        <button type="submit" className="btn primary" disabled={(!body.trim() && !file) || busy}>
          <Send size={16} />
          Send
        </button>
      </form>
      {profileOpen && <RenterProfile conversation={c} close={() => setProfileOpen(false)} />}
    </section>
  );
}

export function Messages() {
  const { vendor, user } = useAccount();
  const readConversations = useCallback((id: string) => getConversations(id, user.id), [user.id]);
  const list = useRows(readConversations, vendor.id, "conversations");
  const [selected, setSelected] = useState("");
  const [mobileOpen, setMobileOpen] = useState(false);
  const mobile = useSyncExternalStore(watchLayout, isMobile, () => true);
  const [outgoing, setOutgoing] = useState<Message[]>([]);
  const [query, setQuery] = useState("");
  const [unreadOnly, setUnreadOnly] = useState(false);
  const stored = list.data;
  useEffect(() => {
    if (stored && !stored.some((c) => c.id === selected)) {
      setSelected(stored[0]?.id ?? "");
      setMobileOpen(false);
    }
  }, [stored, selected]);
  return (
    <DataView resource={list} skeleton={<InboxSkeleton />}>
      {(storedRows) => {
        const latest = new Map(outgoing.map((m) => [m.conversation_id, m]));
        const rows = outgoing.length ? storedRows.map((c) => {
          const message = latest.get(c.id);
          return message && Date.parse(message.created_at) >= Date.parse(c.last_message_at)
            ? { ...c, last_message_text: message.body, last_message_at: message.created_at }
            : c;
        }).sort((a, b) => Date.parse(b.last_message_at) - Date.parse(a.last_message_at)) : storedRows;
        const filtered = rows.filter((c) => (!unreadOnly || c.unread.length > 0) &&
          [c.renter?.full_name, subject(c), c.last_message_text]
            .join(" ")
            .toLowerCase()
            .includes(query.trim().toLowerCase()),
        );
        const current = storedRows.find((c) => c.id === selected);
        return (
          <div className={"card chat" + (mobileOpen && current ? " show-thread" : "")}>
            <aside className="conversations">
              <div className="inbox-heading">
                <h2>Conversations</h2>
                <div className="conversation-filters">
                  <label className="search">
                    <Search size={16} />
                    <input
                      aria-label="Search conversations"
                      placeholder="Search conversations…"
                      value={query}
                      onChange={(e) => setQuery(e.target.value)}
                    />
                  </label>
                  <button className="btn" aria-pressed={unreadOnly} onClick={() => setUnreadOnly(!unreadOnly)}>
                    Unread
                  </button>
                </div>
              </div>
              <div className="chat-list">
                {filtered.length ? (
                  filtered.map((c) => (
                    <button
                      key={c.id}
                      className={c.unread.length ? "conversation has-unread" : "conversation"}
                      aria-pressed={current?.id === c.id && (!mobile || mobileOpen)}
                      onClick={() => { setSelected(c.id); setMobileOpen(true); }}
                    >
                      <RenterAvatar renter={c.renter} />
                      <span className="conv-copy">
                        <strong>{c.renter?.full_name || "Renter"}</strong>
                        <small>{subject(c)}</small>
                        <span>{c.last_message_text || "No messages yet"}</span>
                        <time>{formatRelativeTime(c.last_message_at)}</time>
                      </span>
                      {c.unread.length > 0 && <span className="unread-badge">Unread</span>}
                    </button>
                  ))
                ) : (
                  <Empty title={unreadOnly ? "No matching unread conversations" : "No conversations found"} />
                )}
              </div>
            </aside>
            {current && (!mobile || mobileOpen) ? (
              <Thread
                key={current.id}
                conversation={current}
                back={() => setMobileOpen(false)}
                outgoing={outgoing}
                setOutgoing={setOutgoing}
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
