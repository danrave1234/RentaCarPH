import type { CSSProperties } from "react";

export function SkeletonBar({ width = "100%", height = "0.85rem" }: Pick<CSSProperties, "width" | "height">) {
  return <span aria-hidden="true" className="skeleton skeleton-line" style={{ width, height }} />;
}

export function FeedSkeleton({ rows = 4 }: { rows?: number }) {
  return (
    <div className="skeleton-feed" role="status" aria-label="Loading items">
      {Array.from({ length: rows }, (_, i) => (
        <div className="skeleton-feed-row" key={i}>
          <span className="skeleton skeleton-circle" />
          <div>
            <SkeletonBar width="70%" />
            <SkeletonBar width="48%" height="0.65rem" />
          </div>
        </div>
      ))}
    </div>
  );
}

export function InboxSkeleton({ threadOnly = false }: { threadOnly?: boolean }) {
  const thread = (
    <div className="skeleton-thread" role="status" aria-label="Loading conversation">
      <SkeletonBar width="57%" height="2.5rem" />
      <SkeletonBar width="44%" height="3.5rem" />
      <SkeletonBar width="63%" height="2.5rem" />
    </div>
  );
  if (threadOnly) return thread;
  return (
    <div className="skeleton-inbox">
      <FeedSkeleton rows={5} />
      {thread}
    </div>
  );
}
