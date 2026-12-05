"use client";

import { useState } from "react";
import { Bell, CheckCheck } from "lucide-react";
import { noticeCategories, noticeGroup } from "@/lib/categories";
import { formatRelativeTime, type Tables } from "@rentacarph/shared";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { DataView, useLive } from "./live-data";
import { Alert, Empty, useAction, FeedSkeleton } from "./ui";

export function NoticeFeed({
  rows,
  compact = false,
}: {
  rows: Tables<"notifications">[];
  compact?: boolean;
}) {
  const { user } = useAccount();
  const { refresh } = useLive();
  const { error, run, busy } = useAction();
  async function mark(id: string) {
    const { error } = await supabase
      .from("notifications")
      .update({ is_read: true })
      .eq("id", id)
      .eq("user_id", user.id);
    if (error) throw error;
    refresh("notifications");
  }
  if (!rows.length) return <Empty icon={Bell} title="No notifications" />;
  return (
    <div className={"notice-feed" + (compact ? " compact" : "")}>
      {error && <Alert>{error}</Alert>}
      {rows.map((n) => {
        const Icon = noticeCategories.find((c) => c.key === noticeGroup(n.category))?.icon ?? Bell;
        return (
          <article key={n.id} className={"notice" + (!n.is_read ? " unread" : "")}>
            <span className="icon-box">
              <Icon size={17} />
            </span>
            <div className="notice-body">
              <strong>{n.title}</strong>
              {!compact && <p>{n.body}</p>}
              <small>{formatRelativeTime(n.created_at)}</small>
            </div>
            {!n.is_read && (
              <button
                className="unread-dot"
                title="Mark as read"
                aria-label={"Mark as read: " + n.title}
                onClick={() => void run(() => mark(n.id))}
                disabled={busy}
              />
            )}
          </article>
        );
      })}
    </div>
  );
}

export function Notifications() {
  const { notices, refresh } = useLive();
  const { user } = useAccount();
  const [filter, setFilter] = useState("all");
  const { busy, error, run } = useAction();
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Notification center</h2>
          <p>Updates for your bookings, payments, vehicles, and messages.</p>
        </div>
        <button
          className="btn"
          disabled={busy || !notices.data?.some((n) => !n.is_read)}
          onClick={() =>
            void run(async () => {
              const { error } = await supabase
                .from("notifications")
                .update({ is_read: true })
                .eq("user_id", user.id)
                .eq("is_read", false);
              if (error) throw error;
              refresh("notifications");
            })
          }
        >
          <CheckCheck size={17} />
          Mark All as Read
        </button>
      </div>
      {error && <Alert>{error}</Alert>}
      <DataView resource={notices} skeleton={<FeedSkeleton rows={5} />}>
        {(rows) => (
          <>
            <div className="tabs">
              {[{ key: "all", name: "All Notifications" }, ...noticeCategories].map((c) => (
                <button
                  key={c.key}
                  aria-pressed={filter === c.key}
                  onClick={() => setFilter(c.key)}
                >
                  {c.name}
                  <b>
                    {
                      rows.filter((n) => c.key === "all" || noticeGroup(n.category) === c.key)
                        .length
                    }
                  </b>
                </button>
              ))}
            </div>
            <section className="card">
              <NoticeFeed
                rows={rows.filter((n) => filter === "all" || noticeGroup(n.category) === filter)}
              />
            </section>
          </>
        )}
      </DataView>
    </div>
  );
}
