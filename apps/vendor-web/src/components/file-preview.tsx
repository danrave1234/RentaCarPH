"use client";

import { useEffect, useState } from "react";
import { FileText, X } from "lucide-react";

function fileSize(bytes: number) {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

export function FilePreview({ file, onRemove, disabled }: {
  file: File;
  onRemove?: () => void;
  disabled?: boolean;
}) {
  const [preview, setPreview] = useState<{ file: File; url: string } | null>(null);
  useEffect(() => {
    const url = URL.createObjectURL(file);
    setPreview({ file, url });
    return () => URL.revokeObjectURL(url);
  }, [file]);
  const url = preview?.file === file ? preview.url : undefined;
  const isPdf = file.type === "application/pdf";
  return (
    <div className="file-preview">
      <div className="preview-thumbnail">
        {file.type.startsWith("image/") && url ? (
          <img src={url} alt={`Preview of ${file.name}`} />
        ) : (
          <FileText aria-hidden="true" />
        )}
      </div>
      <div className="preview-caption">
        <strong>{file.name}</strong>
        <small>{isPdf && "PDF · "}{fileSize(file.size)}</small>
        {isPdf && url && (
          <a className="text-btn" href={url} target="_blank" rel="noopener noreferrer">
            Open Preview
          </a>
        )}
      </div>
      {onRemove && (
        <button type="button" className="icon-btn" aria-label={`Remove ${file.name}`}
          disabled={disabled} onClick={onRemove}>
          <X size={16} />
        </button>
      )}
    </div>
  );
}
