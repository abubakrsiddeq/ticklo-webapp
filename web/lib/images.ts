/**
 * Posters, logos and avatars through the site's own image optimizer (D-144).
 *
 * Every image read straight from Supabase Storage counts against the Supabase
 * egress quota. `/_next/image` fetches the original once, keeps a resized WebP
 * on the web server (paths never change: each upload gets a new random name)
 * and serves every later request itself. Next only optimizes hosts listed in
 * next.config.mjs `remotePatterns`, so this is not an open proxy.
 */

/** Widths `/_next/image` accepts (Next defaults: imageSizes + deviceSizes). */
export type OptimizedWidth = 128 | 256 | 384 | 640 | 1080 | 1200 | 2048;

const PUBLIC_STORAGE = "/storage/v1/object/public/";

/** True for a public Supabase Storage file (the only images worth rewriting). */
export function isPublicStorageUrl(src: string): boolean {
  try {
    const u = new URL(src);
    return (u.protocol === "https:" || u.protocol === "http:") && u.pathname.startsWith(PUBLIC_STORAGE);
  } catch {
    return false;
  }
}

/**
 * A same-site address for a resized copy of `src`. Anything that is not a
 * public Supabase Storage file (a local /brand file, a data: URL, a signed
 * private URL) comes back unchanged.
 */
export function optimizedImageUrl(src: string, width: OptimizedWidth): string {
  if (!isPublicStorageUrl(src)) return src;
  return `/_next/image?url=${encodeURIComponent(src)}&w=${width}&q=75`;
}
