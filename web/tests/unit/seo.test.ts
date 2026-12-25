import { describe, expect, it } from "vitest";
import { clip, DEFAULT_DESCRIPTION, DEFAULT_TITLE, eventJsonLd, isDemoOrg, jsonLd, pageMetadata, PRIVATE_PATHS, siteJsonLd } from "@/lib/seo";

describe("basic SEO (D-092)", () => {
  it("default title and description fit search results", () => {
    expect(DEFAULT_TITLE.length).toBeLessThanOrEqual(60);
    expect(DEFAULT_DESCRIPTION.length).toBeLessThanOrEqual(160);
    expect(DEFAULT_DESCRIPTION.length).toBeGreaterThan(110);
  });

  it("clips long text on a word boundary", () => {
    expect(clip("short text")).toBe("short text");
    const long = "word ".repeat(60);
    const c = clip(long);
    expect(c.length).toBeLessThanOrEqual(160);
    expect(c.endsWith("word…")).toBe(true);
    expect(clip("a  b\n c")).toBe("a b c");
  });

  it("gives a page title, canonical, Open Graph and Twitter tags", () => {
    const m = pageMetadata({ title: "About us", description: "About TickLO.", path: "/about" });
    expect(m.title).toBe("About us");
    expect(m.alternates?.canonical).toBe("/about");
    expect(m.robots).toBeUndefined();
    expect(m.openGraph).toMatchObject({ title: "About us | TickLO", url: "/about", siteName: "TickLO", locale: "en_PK" });
    expect(m.twitter).toMatchObject({ card: "summary_large_image", title: "About us | TickLO" });
  });

  it("absolute titles skip the brand suffix; noindex pages can still be followed", () => {
    const m = pageMetadata({ title: DEFAULT_TITLE, absolute: true, description: "x", path: "/", noindex: true });
    expect(m.title).toEqual({ absolute: DEFAULT_TITLE });
    expect(m.robots).toEqual({ index: false, follow: true });
  });

  it("keeps private areas out without blocking public pages", () => {
    for (const pub of ["/e/", "/events", "/s/", "/societies", "/about", "/contact", "/signup"]) {
      expect(PRIVATE_PATHS.some((p) => pub.startsWith(p))).toBe(false);
    }
    expect(PRIVATE_PATHS).toEqual(expect.arrayContaining(["/admin", "/org", "/me", "/checkout", "/scan"]));
  });

  it("builds a schema.org Event with price range and availability", () => {
    const e = eventJsonLd({
      name: "Spring Night",
      description: null,
      url: "https://x.pk/e/a/b",
      startsAt: "2026-12-12T13:00:00Z",
      endsAt: "2026-12-12T18:00:00Z",
      cancelled: false,
      venue: "Main Hall",
      university: { name: "Bahria University", city: "Islamabad" },
      image: null,
      orgName: "Music Society",
      orgUrl: "https://x.pk/s/a",
      offers: { prices: [50000, 0, 120000], availability: "sold_out", validFrom: null },
    });
    expect(e).toMatchObject({
      "@type": "Event",
      eventStatus: "https://schema.org/EventScheduled",
      location: { name: "Main Hall", address: { streetAddress: "Bahria University", addressLocality: "Islamabad", addressCountry: "PK" } },
      offers: { lowPrice: 0, highPrice: 1200, priceCurrency: "PKR", offerCount: 3, availability: "https://schema.org/SoldOut" },
    });
    expect(e.description).toBe("Spring Night by Music Society. Book your tickets on TickLO.");
    expect("image" in e).toBe(false);
    const none = eventJsonLd({ name: "X", description: "d", url: "u", startsAt: "s", endsAt: "e", cancelled: true, venue: "v", university: null, image: "p.jpg", orgName: "o", orgUrl: "o", offers: null });
    expect(none.eventStatus).toBe("https://schema.org/EventCancelled");
    expect("offers" in none).toBe(false);
    expect(none.image).toEqual(["p.jpg"]);
  });

  it("inline JSON-LD cannot close the script tag", () => {
    expect(jsonLd({ a: "</script><b>" })).not.toContain("</script>");
  });
});

describe("brand search (D-149)", () => {
  const graph = siteJsonLd("https://tickloapp.site")["@graph"] as Record<string, unknown>[];
  const node = (type: string) => graph.find((n) => n["@type"] === type)!;

  it("gives Google one name and the same other spellings for the site and the organization", () => {
    for (const type of ["Organization", "WebSite"]) {
      expect(node(type)).toMatchObject({ name: "TickLO", url: "https://tickloapp.site" });
      expect(node(type).alternateName).toContain("Ticklo");
    }
    expect(node("Organization").alternateName).toEqual(node("WebSite").alternateName);
  });

  it("ties the website and the app to the organization, with full links only", () => {
    const org = { "@id": "https://tickloapp.site/#organization" };
    expect(node("Organization")).toMatchObject(org);
    expect(node("WebSite").publisher).toEqual(org);
    expect(node("MobileApplication").publisher).toEqual(org);
    const sameAs = node("Organization").sameAs as string[];
    expect(sameAs.some((u) => u.startsWith("https://play.google.com/"))).toBe(true);
    for (const u of sameAs) {
      expect(u).toMatch(/^https:\/\//);
      expect(u).not.toContain("/share/"); // a share link is not the page's own address
    }
  });

  it("keeps the reviewers' test society out of search, and only that one", () => {
    expect(isDemoOrg("ticklo-demo-society")).toBe(true);
    expect(isDemoOrg("bkrtech")).toBe(false);
  });
});
