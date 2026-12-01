import type { MetadataRoute } from "next";
import { publicEnv } from "@/lib/env";
import { createClient } from "@/lib/supabase/server";
import { eventPath, orgPath } from "@/lib/site";

const DAY = 24 * 3600 * 1000;

// Always built per request: new events show up at once, and the build never queries the database
export const dynamic = "force-dynamic";

/**
 * D-092: every page search engines should know about. Static pages, approved
 * societies, public events (upcoming and the last year) and their listed
 * session pages. Link-only events, drafts and cancelled events stay out.
 */
export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  const site = publicEnv.siteUrl;
  const now = new Date();
  const entries: MetadataRoute.Sitemap = [
    { url: `${site}/`, lastModified: now, changeFrequency: "daily", priority: 1 },
    { url: `${site}/events`, lastModified: now, changeFrequency: "hourly", priority: 0.9 },
    { url: `${site}/societies`, lastModified: now, changeFrequency: "daily", priority: 0.7 },
    { url: `${site}/about`, changeFrequency: "monthly", priority: 0.5 },
    { url: `${site}/contact`, changeFrequency: "monthly", priority: 0.5 },
    { url: `${site}/signup`, changeFrequency: "monthly", priority: 0.4 },
    { url: `${site}/privacy`, changeFrequency: "yearly", priority: 0.2 },
    { url: `${site}/terms`, changeFrequency: "yearly", priority: 0.2 },
    { url: `${site}/account-deletion`, changeFrequency: "yearly", priority: 0.1 },
  ];

  try {
    const supabase = await createClient();
    const since = new Date(now.getTime() - 365 * DAY).toISOString();
    const [{ data: orgs }, { data: events }, { data: sessions }] = await Promise.all([
      supabase.from("organizations").select("slug, updated_at").eq("status", "approved").is("deleted_at", null),
      supabase
        .from("events")
        .select("slug, updated_at, ends_at, organizations!inner ( slug, status, deleted_at )")
        .eq("status", "published")
        .eq("visibility", "public")
        .eq("organizations.status", "approved")
        .is("organizations.deleted_at", null)
        .gte("ends_at", since)
        .order("starts_at", { ascending: false })
        .limit(5000),
      supabase
        .from("event_sessions")
        .select("slug, updated_at, events!inner ( slug, status, visibility, ends_at, organizations!inner ( slug, status, deleted_at ) )")
        .eq("listed", true)
        .eq("events.status", "published")
        .eq("events.visibility", "public")
        .eq("events.organizations.status", "approved")
        .is("events.organizations.deleted_at", null)
        .gte("events.ends_at", now.toISOString())
        .limit(5000),
    ]);

    for (const o of orgs ?? []) {
      entries.push({ url: `${site}${orgPath(o.slug)}`, lastModified: new Date(o.updated_at), changeFrequency: "weekly", priority: 0.6 });
    }
    for (const e of events ?? []) {
      const upcoming = new Date(e.ends_at) >= now;
      entries.push({
        url: `${site}${eventPath(e.organizations.slug, e.slug)}`,
        lastModified: new Date(e.updated_at),
        changeFrequency: upcoming ? "daily" : "monthly",
        priority: upcoming ? 0.8 : 0.3,
      });
    }
    for (const s of sessions ?? []) {
      entries.push({
        url: `${site}${eventPath(s.events.organizations.slug, s.events.slug)}/s/${s.slug}`,
        lastModified: new Date(s.updated_at),
        changeFrequency: "daily",
        priority: 0.6,
      });
    }
  } catch (e) {
    // The static pages are still worth listing when the database is unreachable
    console.error("sitemap", e instanceof Error ? e.message : e);
  }
  return entries;
}
