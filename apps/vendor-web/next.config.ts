import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  transpilePackages: ["@rentacarph/shared"],
  images: {
    unoptimized: true,
  },
};

export default nextConfig;
