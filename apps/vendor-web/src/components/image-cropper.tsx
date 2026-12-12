"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Alert, Modal, useAction } from "./ui";

const outputSize = 512;
const initialView = { zoom: 1, x: 0, y: 0 };
type CropView = typeof initialView;

function cropSize(image: HTMLImageElement, zoom: number) {
  return Math.min(image.naturalWidth, image.naturalHeight) / zoom;
}

// Pan is measured in fractions of the frame, so resizing the preview preserves the crop.
function clampView(image: HTMLImageElement, view: CropView): CropView {
  const size = cropSize(image, view.zoom);
  const maxX = (image.naturalWidth / size - 1) / 2;
  const maxY = (image.naturalHeight / size - 1) / 2;
  return {
    zoom: view.zoom,
    x: Math.max(-maxX, Math.min(maxX, view.x)),
    y: Math.max(-maxY, Math.min(maxY, view.y)),
  };
}

function cropRegion(image: HTMLImageElement, view: CropView) {
  const size = cropSize(image, view.zoom);
  const maxX = image.naturalWidth - size;
  const maxY = image.naturalHeight - size;
  return {
    size,
    left: Math.max(0, Math.min(maxX, maxX / 2 - view.x * size)),
    top: Math.max(0, Math.min(maxY, maxY / 2 - view.y * size)),
  };
}

async function exportCrop(image: HTMLImageElement, view: CropView) {
  const canvas = document.createElement("canvas");
  canvas.width = canvas.height = outputSize;
  const context = canvas.getContext("2d");
  if (!context) throw new Error("Could not prepare the cropped photo.");

  const { size, left, top } = cropRegion(image, view);
  context.imageSmoothingQuality = "high";
  context.drawImage(image, left, top, size, size, 0, 0, outputSize, outputSize);

  const pixels = context.getImageData(0, 0, outputSize, outputSize).data;
  const transparent = pixels.some((value, index) => index % 4 === 3 && value < 255);
  const blob = await new Promise<Blob>((resolve, reject) => {
    canvas.toBlob((result) => {
      if (result) resolve(result);
      else reject(new Error("Could not save the cropped photo. Please try again."));
    }, transparent ? "image/png" : "image/jpeg", 0.92);
  });

  return new File([blob], `vendor-profile-512x512.${blob.type === "image/png" ? "png" : "jpg"}`, {
    type: blob.type,
  });
}

export function AvatarCropModal({ file, onCancel, onConfirm, busy = false }: {
  file: File;
  onCancel: () => void;
  onConfirm: (croppedFile: File) => void | Promise<void>;
  busy?: boolean;
}) {
  const hintId = useId();
  const frame = useRef<HTMLDivElement>(null);
  const drag = useRef<{ id: number; x: number; y: number } | null>(null);
  const [dragging, setDragging] = useState(false);
  const [view, setView] = useState(initialView);
  const [preview, setPreview] = useState<{ file: File; image: HTMLImageElement | null }>();
  const { busy: saving, error, run } = useAction();
  const locked = busy || saving;
  const image = preview?.file === file ? preview.image : undefined;
  const region = image && cropRegion(image, view);

  useEffect(() => {
    const url = URL.createObjectURL(file);
    const nextImage = new Image();
    nextImage.onload = () => {
      setView(initialView);
      setPreview({ file, image: nextImage });
    };
    nextImage.onerror = () => setPreview({ file, image: null });
    nextImage.src = url;
    return () => {
      nextImage.onload = null;
      nextImage.onerror = null;
      URL.revokeObjectURL(url);
    };
  }, [file]);

  useEffect(() => {
    const element = frame.current;
    if (!element || !image || locked) return;
    const handleWheel = (event: WheelEvent) => {
      if (!event.deltaY || event.ctrlKey || event.metaKey) return;
      event.preventDefault();
      const step = Math.sign(event.deltaY) * 0.1;
      setView((current) => clampView(image, {
        ...current,
        zoom: Math.max(1, Math.min(3, Math.round((current.zoom - step) * 100) / 100)),
      }));
    };
    element.addEventListener("wheel", handleWheel, { passive: false });
    return () => element.removeEventListener("wheel", handleWheel);
  }, [image, locked]);

  function moveImage(x: number, y: number) {
    if (!image || locked) return;
    setView((current) => clampView(image, { ...current, x: current.x + x, y: current.y + y }));
  }

  function endDrag(pointerId: number) {
    if (drag.current?.id !== pointerId) return;
    drag.current = null;
    setDragging(false);
  }

  return (
    <Modal title="Crop profile photo" onClose={onCancel} busy={locked}>
      <div className="avatar-cropper">
        <div
          ref={frame}
          className="avatar-crop-frame"
          data-draggable={Boolean(image) && !locked}
          data-dragging={dragging}
          tabIndex={image && !locked ? 0 : undefined}
          role="group"
          aria-label="Photo crop preview. Use the arrow keys to reposition the photo."
          aria-describedby={hintId}
          onPointerDown={(event) => {
            if (!image || locked || drag.current || event.button !== 0) return;
            event.currentTarget.setPointerCapture(event.pointerId);
            drag.current = { id: event.pointerId, x: event.clientX, y: event.clientY };
            setDragging(true);
          }}
          onPointerMove={(event) => {
            const previous = drag.current;
            if (previous?.id !== event.pointerId) return;
            const width = event.currentTarget.getBoundingClientRect().width;
            moveImage((event.clientX - previous.x) / width, (event.clientY - previous.y) / width);
            drag.current = { id: event.pointerId, x: event.clientX, y: event.clientY };
          }}
          onLostPointerCapture={(event) => endDrag(event.pointerId)}
          onKeyDown={(event) => {
            const step = event.shiftKey ? 0.05 : 0.01;
            const offsets: Record<string, [number, number]> = {
              ArrowLeft: [-step, 0],
              ArrowRight: [step, 0],
              ArrowUp: [0, -step],
              ArrowDown: [0, step],
            };
            const offset = offsets[event.key];
            if (!offset) return;
            event.preventDefault();
            moveImage(...offset);
          }}
        >
          {image && region && (
            <>
              <img
                src={image.src}
                alt=""
                draggable={false}
                style={{
                  width: `${image.naturalWidth / region.size * 100}%`,
                  height: `${image.naturalHeight / region.size * 100}%`,
                  left: `${-region.left / region.size * 100}%`,
                  top: `${-region.top / region.size * 100}%`,
                }}
              />
              <div className="avatar-crop-guide" aria-hidden="true" />
            </>
          )}
          {image === undefined && <span role="status">Loading photo…</span>}
        </div>
        <p className="avatar-crop-hint" id={hintId}>Drag the photo and zoom to fit. It will be saved at 512 × 512 pixels.</p>
        <div className="avatar-crop-controls">
          <label className="avatar-crop-zoom">
            Zoom <span aria-hidden="true">{view.zoom.toFixed(2)}×</span>
            <input
              type="range"
              min={1}
              max={3}
              step={0.01}
              value={view.zoom}
              aria-valuetext={`${view.zoom.toFixed(2)} times`}
              disabled={!image || locked}
              onChange={(event) => {
                const zoom = event.currentTarget.valueAsNumber;
                if (image) setView((current) => clampView(image, { ...current, zoom }));
              }}
            />
          </label>
          <button className="btn" type="button" disabled={!image || locked} onClick={() => setView(initialView)}>
            Reset
          </button>
        </div>
        {image === null && <Alert>Could not open this photo. Choose a JPEG, PNG, or WebP image and try again.</Alert>}
        {image && error && <Alert>{error}</Alert>}
        <div className="actions modal-actions">
          <button className="btn" type="button" onClick={onCancel} disabled={locked}>Cancel</button>
          <button
            className="btn primary"
            type="button"
            disabled={!image || locked}
            onClick={() => {
              if (image) void run(async () => onConfirm(await exportCrop(image, view)));
            }}
          >
            {locked ? "Saving…" : "Crop & Save Photo"}
          </button>
        </div>
      </div>
    </Modal>
  );
}
