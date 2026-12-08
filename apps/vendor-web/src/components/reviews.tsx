"use client";

import { useState } from "react";
import { IconStar as Star } from "@tabler/icons-react";
import { formatDateShort } from "@rentacarph/shared";
import { getVendorReviews, vehicleName } from "@/lib/queries";
import { supabase } from "@/lib/supabase";
import { useAccount } from "./session";
import { DataView, useLive, useRows } from "./live-data";
import { Alert, Empty, Field, useAction } from "./ui";

type Review = Awaited<ReturnType<typeof getVendorReviews>>[number];

function ReviewCard({ review }: { review: Review }) {
  const { refresh } = useLive();
  const { busy, error, run } = useAction();
  const [editing, setEditing] = useState(false);
  const [reply, setReply] = useState(review.vendor_reply ?? "");
  const [failedAvatar, setFailedAvatar] = useState<string>();
  const name = review.renter?.full_name || "Renter";
  const avatar = review.renter?.avatar_url;
  async function save() {
    const text = reply.trim();
    if (!text) return;
    const { error } = await supabase.rpc("vendor_reply_to_review", { p_review_id: review.id, p_reply: text });
    if (error) throw error;
    refresh("reviews");
    setReply(text);
    setEditing(false);
  }
  return (
    <article className="card card-pad review-card">
      <header>
        <span className="avatar" aria-hidden="true">
          {avatar && avatar !== failedAvatar ? <img src={avatar} alt="" onError={() => setFailedAvatar(avatar)} />
            : name.split(/\s+/).slice(0, 2).map((part) => part[0]).join("").toUpperCase()}
        </span>
        <div><h3>{name}</h3><p>{vehicleName(review.vehicle)}{review.vehicle?.plate_number && " · " + review.vehicle.plate_number}</p></div>
        <time dateTime={review.created_at}>{formatDateShort(review.created_at)}</time>
      </header>
      <div className="review-stars" role="img" aria-label={review.rating + " out of 5 stars"}>
        {Array.from({ length: 5 }, (_, index) => <Star key={index} size={17}
          fill={index < review.rating ? "currentColor" : "none"} aria-hidden="true" />)}
      </div>
      {review.comment && <p className="review-text">{review.comment}</p>}
      {review.vendor_reply && !editing && <div className="vendor-reply">
        <strong>Your reply</strong>
        <p className="review-text">{review.vendor_reply}</p>
      </div>}
      {editing ? <form className="form-stack" onSubmit={(e) => { e.preventDefault(); void run(save); }}>
        <Field label={`Reply to ${name}`}><textarea required rows={3} value={reply} disabled={busy} onChange={(e) => setReply(e.target.value)} /></Field>
        {error && <Alert>{error}</Alert>}
        <div className="actions">
          <button type="button" className="btn" disabled={busy} onClick={() => setEditing(false)}>Cancel</button>
          <button className="btn primary" disabled={busy || !reply.trim()}>{busy ? "Saving…" : "Post reply"}</button>
        </div>
      </form> : <div><button className="btn" onClick={() => {
        setReply(review.vendor_reply ?? "");
        setEditing(true);
      }}>{review.vendor_reply ? "Edit reply" : "Reply"}</button></div>}
    </article>
  );
}

export function Reviews() {
  const { vendor } = useAccount();
  const reviews = useRows(getVendorReviews, vendor.id, "reviews");
  const [needsReply, setNeedsReply] = useState(false);
  return (
    <div className="page-stack">
      <div className="page-heading"><div><h2>Customer Reviews</h2><p>See what renters say about your vehicles and respond to their feedback.</p></div></div>
      <DataView resource={reviews}>
        {(rows) => {
          const unanswered = rows.filter((review) => !review.vendor_reply);
          const visible = needsReply ? unanswered : rows;
          const average = rows.length ? (rows.reduce((sum, review) => sum + review.rating, 0) / rows.length).toFixed(1) : "—";
          return <>
            <div className="card card-pad review-summary">
              <span><Star size={24} aria-hidden="true" /><strong>{average}</strong> / 5 average rating</span>
              <span>{rows.length} {rows.length === 1 ? "review" : "reviews"}</span>
            </div>
            <div className="tabs" aria-label="Review filters">
              <button aria-pressed={!needsReply} onClick={() => setNeedsReply(false)}>All <b>{rows.length}</b></button>
              <button aria-pressed={needsReply} onClick={() => setNeedsReply(true)}>Needs Reply <b>{unanswered.length}</b></button>
            </div>
            {visible.length ? visible.map((review) => <ReviewCard key={review.id} review={review} />)
              : <div className="card"><Empty icon={Star} title={needsReply ? "No reviews need a reply" : "No customer reviews yet"} /></div>}
          </>;
        }}
      </DataView>
    </div>
  );
}
