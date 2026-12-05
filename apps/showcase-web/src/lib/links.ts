export const GITHUB_REPO_URL = "https://github.com/danrave1234/RentaCarPH";

export const VENDOR_URL = process.env.NEXT_PUBLIC_VENDOR_URL || "https://rentacarph-vendor.vercel.app";
export const ADMIN_URL = process.env.NEXT_PUBLIC_ADMIN_URL || "https://rentacarph-admin.vercel.app";
export const SHOWCASE_URL = "https://rentacarph.vercel.app";

export interface AndroidRelease {
  version: string;
  sizeLabel: string;
  apkUrl: string;
  releaseUrl: string;
}

const latestReleaseUrl = `${GITHUB_REPO_URL}/releases/latest`;
const fallbackRelease: AndroidRelease = {
  version: "v1.0.1",
  sizeLabel: "37.2 MB",
  apkUrl: `${latestReleaseUrl}/download/RentaCarPH-android.apk`,
  releaseUrl: latestReleaseUrl,
};

interface GitHubAsset {
  name: string;
  size: number;
  browser_download_url: string;
}

export async function getLatestAndroidRelease(): Promise<AndroidRelease> {
  try {
    const response = await fetch("https://api.github.com/repos/danrave1234/RentaCarPH/releases/latest", {
      next: { revalidate: 300 },
    });
    if (!response.ok) return fallbackRelease;

    const { tag_name, assets, html_url } = await response.json();
    const tag = typeof tag_name === "string" ? tag_name.trim() : "";
    if (!tag || typeof html_url !== "string" || !html_url || !Array.isArray(assets)) {
      return fallbackRelease;
    }

    const apk = assets.find((asset: GitHubAsset) =>
      typeof asset?.name === "string" && asset.name.toLowerCase().endsWith(".apk")
    );
    if (!apk || typeof apk.browser_download_url !== "string" || !apk.browser_download_url ||
        !Number.isFinite(apk.size) || apk.size < 0) {
      return fallbackRelease;
    }

    return {
      version: `v${tag.replace(/^v/i, "")}`,
      sizeLabel: `${(apk.size / (1024 * 1024)).toFixed(1)} MB`,
      apkUrl: apk.browser_download_url,
      releaseUrl: html_url,
    };
  } catch {
    return fallbackRelease;
  }
}
