"use client";

import { useEffect, useState } from "react";
import { IconFileText as FileText } from "@tabler/icons-react";
import { getAttachmentUrl, type AttachmentBucket } from "@/lib/storage";
import { useAccount } from "./session";

export function PrivateAttachment({ bucket, path, label }: {
  bucket: AttachmentBucket;
  path: string;
  label: string;
}) {
  const { user } = useAccount();
  const [result, setResult] = useState<{ url?: string }>();
  const pdf = /\.pdf(?:$|[?#])/i.test(path);
  useEffect(() => {
    let active = true;
    let timer: ReturnType<typeof setTimeout>;
    function load() {
      void getAttachmentUrl(bucket, path, user.id).then(
        (url) => {
          if (!active) return;
          setResult({ url });
          if (!/^https?:\/\//i.test(path)) timer = setTimeout(load, 59 * 60_000);
        },
        () => { if (active) setResult({}); },
      );
    }
    load();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [bucket, path, user.id]);
  if (!result) return <span>Loading attachment…</span>;
  if (!result.url) return <span>Attachment unavailable</span>;
  return (
    <a className="private-attachment" href={result.url} target="_blank" rel="noopener noreferrer">
      {pdf ? <><FileText size={16} /> Open PDF</> : <img src={result.url} alt={label} />}
    </a>
  );
}
