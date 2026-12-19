/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
  // A check build (NEXT_DIST_DIR=.next-check next build) must not overwrite the
  // folder a running `next dev` is serving from.
  distDir: process.env.NEXT_DIST_DIR || '.next',
};
export default nextConfig;
