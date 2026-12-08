"use client";

import { useState } from "react";
import Link from "next/link";
import { IconBell as Bell, IconCheck as Check, IconChecks as CheckCheck } from "@tabler/icons-react";
import { noticeCategories, noticeDestination, noticeGroup } from "@/lib/categories";
import { formatRelativeTime, type Tables } from "@rentacarph/shared";
import { DataView, useLive } from "./live-data";
import { Empty, FeedSkeleton } from "./ui";

export function NoticeFeed({
  rows,
  compact = false,
}: {
  rows: Tables<"notifications">[];
  compact?: boolean;
}) {
  const { markNoticesRead } = useLive();
  const visibleRows = rows.filter((n) => noticeGroup(n.category) !== "messages");
  if (!visibleRows.length) return <Empty icon={Bell} title="No notifications" />;
  return (
    <div className={"notice-feed" + (compact ? " compact" : "")}>
      {visibleRows.map((n) => {
        const Icon = noticeCategories.find((c) => c.key === noticeGroup(n.category))?.icon ?? Bell;
        return (
          <article key={n.id} className={"notice" + (!n.is_read ? " unread" : "")}>
            <span className="icon-box">
              <Icon size={17} />
            </span>
            <div className="notice-body">
              <strong>
                <Link className="notice-link" href={noticeDestination(n)}
                  onClick={() => void markNoticesRead(n.id)}>
                  {n.title}
                </Link>
              </strong>
              {!compact && <p>{n.body}</p>}
              <small>{formatRelativeTime(n.created_at)}</small>
            </div>
            {!n.is_read && (
              <button
                className="notice-read"
                aria-label={"Mark as read: " + n.title}
                onClick={() => void markNoticesRead(n.id)}
              >
                <Check size={15} aria-hidden="true" /> Mark as read
              </button>
            )}
          </article>
        );
      })}
    </div>
  );
}

export function Notifications() {
  const { notices, markNoticesRead } = useLive();
  const [filter, setFilter] = useState("all");
  const visibleNotices = {
    ...notices,
    data: notices.data?.filter((n) => noticeGroup(n.category) !== "messages"),
  };
  const allRead = !!visibleNotices.data?.length && visibleNotices.data.every((n) => n.is_read);
  return (
    <div className="page-stack">
      <div className="page-heading">
        <div>
          <h2>Notification center</h2>
          <p>Updates for your bookings, payments, and vehicles.</p>
        </div>
        <button
          className="btn"
          disabled={!visibleNotices.data?.length || allRead}
          onClick={() => void markNoticesRead()}
        >
          <CheckCheck size={17} />
          <span aria-live="polite">{allRead ? "All marked as read" : "Mark All as Read"}</span>
        </button>
      </div>
      <DataView resource={visibleNotices} skeleton={<FeedSkeleton rows={5} />}>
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
