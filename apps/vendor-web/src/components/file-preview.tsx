"use client";

import { useEffect, useState } from "react";
import { IconFileText as FileText, IconX as X } from "@tabler/icons-react";

function fileSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

type FilePreviewProps = {
  onRemove?: () => void;
  disabled?: boolean;
  cover?: boolean;
} & (
  | { file: File; image?: boolean; src?: never; label?: never }
  | { file?: never; image?: never; src: string; label: string }
);

export function FilePreview({ file, image, src, label, onRemove, disabled, cover }: FilePreviewProps) {
  const [preview, setPreview] = useState<{ file: File; url: string } | null>(null);
  useEffect(() => {
    if (!file) return;
    const url = URL.createObjectURL(file);
    setPreview({ file, url });
    return () => URL.revokeObjectURL(url);
  }, [file]);
  const url = src ?? (preview && preview.file === file ? preview.url : undefined);
  const name = file?.name ?? label;
  const isImage = src || image || file?.type.startsWith("image/");
  const isPdf = file?.type === "application/pdf";
  return (
    <div className="file-preview">
      <div className="preview-thumbnail">
        {isImage && url ? (
          <img src={url} alt={`Preview of ${name}`} />
        ) : (
          <FileText aria-hidden="true" />
        )}
      </div>
      <div className="preview-caption">
        {cover && <span className="photo-cover-badge">Cover photo</span>}
        <strong>{name}</strong>
        {file && <small>{isPdf && "PDF · "}{fileSize(file.size)}</small>}
        {isPdf && url && (
          <a className="text-btn" href={url} target="_blank" rel="noopener noreferrer">
            Open Preview
          </a>
        )}
      </div>
      {onRemove && (
        <button type="button" className="icon-btn" aria-label={`Remove ${name}`}
          disabled={disabled} onClick={onRemove}>
          <X size={16} />
        </button>
      )}
    </div>
  );
}
