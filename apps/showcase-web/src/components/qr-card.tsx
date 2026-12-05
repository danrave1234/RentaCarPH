"use client";

import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { Download, ExternalLink, Smartphone } from "lucide-react";
import type { AndroidRelease } from "@/lib/links";

export function ApkQrCard({
  apkUrl,
  releaseUrl,
  version,
  sizeLabel,
}: AndroidRelease) {
  const [svg, setSvg] = useState<string>("");

  useEffect(() => {
    void QRCode.toString(apkUrl, {
      type: "svg",
      margin: 1,
      width: 176,
      color: { dark: "#111827", light: "#ffffff" },
    }).then(setSvg);
  }, [apkUrl]);

  return (
    <div className="bg-white/95 backdrop-blur rounded-2xl p-5 shadow-xl border border-white/40 text-gray-900 flex flex-col items-center text-center gap-3 w-full max-w-[280px] mx-auto">
      <div className="inline-flex items-center gap-1.5 text-xs font-semibold uppercase tracking-wider text-[#990000] bg-red-50 px-3 py-1 rounded-full border border-red-100">
        <Smartphone className="w-3.5 h-3.5" />
        Scan to download the Android app
      </div>
      <div className="w-44 h-44 rounded-xl border border-gray-200 bg-white p-2 flex items-center justify-center overflow-hidden">
        {svg ? (
          <div className="w-full h-full [&>svg]:w-full [&>svg]:h-full" dangerouslySetInnerHTML={{ __html: svg }} />
        ) : (
          <div className="text-xs text-gray-400">Generating QR…</div>
        )}
      </div>
      <div className="text-xs text-gray-600 leading-relaxed">
        Scan with your Android camera to download <strong className="text-gray-900">RentaCarPH {version}</strong> ({sizeLabel}).
      </div>
      <a
        href={apkUrl}
        target="_blank"
        rel="noopener noreferrer"
        className="w-full inline-flex items-center justify-center gap-2 rounded-xl bg-[#990000] hover:bg-[#7f0000] text-white text-sm font-semibold px-4 py-2.5 transition"
      >
        <Download className="w-4 h-4" />
        Direct APK Download
      </a>
      <a
        href={releaseUrl}
        target="_blank"
        rel="noopener noreferrer"
        className="inline-flex items-center gap-1 text-xs font-medium text-gray-500 hover:text-[#990000] transition"
      >
        View {version} Release Notes
        <ExternalLink className="w-3 h-3" />
      </a>
    </div>
  );
}
