import QRCode from "qrcode";

export async function ApkQrCard({ apkUrl }: { apkUrl: string }) {
  const qrUrl = await QRCode.toDataURL(apkUrl, { width: 240, margin: 4 }).catch(() => null);
  if (!qrUrl) return null;

  return (
    <figure className="flex w-full max-w-72 items-center gap-4 rounded-2xl border border-white/40 bg-white p-4 text-gray-900 shadow-sm lg:flex-col lg:gap-2 lg:p-6 lg:text-center">
      <img
        src={qrUrl}
        alt="QR code for the RentaCarPH Android APK"
        width={176}
        height={176}
        className="size-28 shrink-0 lg:size-44"
      />
      <figcaption>
        <p className="text-sm font-bold">Scan to download</p>
        <p className="mt-1 text-xs text-gray-600">Use the camera on your Android phone.</p>
      </figcaption>
    </figure>
  );
}
