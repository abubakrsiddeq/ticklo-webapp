import type { MetadataRoute } from "next";
import { publicEnv } from "@/lib/env";
import { PRIVATE_PATHS } from "@/lib/seo";

// D-092: search engines may read the public pages, not dashboards, checkout or one-off links.
export default function robots(): MetadataRoute.Robots {
  const site = publicEnv.siteUrl;
  // A local or preview build must never be indexed
  if (/localhost|127\.0\.0\.1/.test(site)) return { rules: { userAgent: "*", disallow: "/" } };
  return {
    rules: {
      userAgent: "*",
      allow: "/",
      // Prefix rules: "/me" also covers "/me/tickets"; no public page starts with these
      disallow: [...PRIVATE_PATHS, "/e/*/*/register"],
    },
    sitemap: `${site}/sitemap.xml`,
    host: site,
  };
}
