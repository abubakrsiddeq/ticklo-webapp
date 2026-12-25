/**
 * D-092: basic SEO. One helper gives every public page the same set of tags:
 * title, description, canonical link, Open Graph (WhatsApp / Facebook /
 * LinkedIn preview) and Twitter card.
 */
import type { Metadata } from "next";
import { PLAY_STORE_URL } from "./app-links";
import { COMPANY, CONTACT, SITE_NAME, SOCIAL, TAGLINE } from "./site";

export const DEFAULT_TITLE = `${SITE_NAME} | University Event Tickets in Pakistan`;
export const DEFAULT_DESCRIPTION =
  "Book tickets for concerts, qawwali nights, festivals and competitions by university societies across Pakistan. Free for societies, QR tickets that work offline.";
export const KEYWORDS = [
  "TickLO",
  "Ticklo Pakistan",
  "university events Pakistan",
  "event tickets Pakistan",
  "society events",
  "university society tickets",
  "online tickets",
  "concert tickets",
  "qawwali night tickets",
  "university festival",
  "student events",
  "Islamabad events",
  "Lahore events",
  "Karachi events",
];

export const OG_IMAGE = { url: "/brand/ticklo-og.png", width: 1200, height: 630, alt: "TickLO: university event tickets in Pakistan" };

/** Paths that are for signed-in people or one-off links, never for search engines. */
export const PRIVATE_PATHS = ["/admin", "/org", "/me", "/checkout", "/scan", "/sell", "/manage", "/event-day", "/invite", "/auth", "/api", "/not-allowed", "/offline"];

/**
 * D-149: the app store reviewers' test society. It stays open to anyone with the link,
 * but a search for "TickLO" must not show a "test event".
 */
export const DEMO_ORG_SLUGS: readonly string[] = ["ticklo-demo-society"];
export const isDemoOrg = (orgSlug: string) => DEMO_ORG_SLUGS.includes(orgSlug);

/** No index, no follow: for private areas and one-off pages. */
export const NO_INDEX: Metadata["robots"] = { index: false, follow: false };

export interface PageSeo {
  /** Page name; the layout adds " | TickLO". */
  title: string;
  description: string;
  /** Path from the site root, e.g. "/about". Becomes the canonical link. */
  path: string;
  /** Use the title as it is, without " | TickLO". */
  absolute?: boolean;
  /** Preview image (poster, logo); defaults to the TickLO card. */
  image?: { url: string; alt?: string; width?: number; height?: number } | null;
  /** Keep the page out of search results (it can still be shared). */
  noindex?: boolean;
}

/** Trims to a search-result friendly length on a word boundary. */
export function clip(text: string, max = 160): string {
  const t = text.replace(/\s+/g, " ").trim();
  if (t.length <= max) return t;
  const cut = t.slice(0, max - 1);
  const at = cut.lastIndexOf(" ");
  return `${(at > max * 0.6 ? cut.slice(0, at) : cut).replace(/[\s,.;:–-]+$/, "")}…`;
}

export function pageMetadata(p: PageSeo): Metadata {
  const fullTitle = p.absolute ? p.title : `${p.title} | ${SITE_NAME}`;
  const description = clip(p.description);
  const image = p.image ?? OG_IMAGE;
  return {
    title: p.absolute ? { absolute: p.title } : p.title,
    description,
    alternates: { canonical: p.path },
    robots: p.noindex ? { index: false, follow: true } : undefined,
    openGraph: {
      type: "website",
      siteName: SITE_NAME,
      locale: "en_PK",
      url: p.path,
      title: fullTitle,
      description,
      images: [image],
    },
    twitter: {
      card: "summary_large_image",
      title: fullTitle,
      description,
      images: [image.url],
    },
  };
}

/** JSON for a <script type="application/ld+json">, safe to inline in HTML. */
export const jsonLd = (data: unknown) => JSON.stringify(data).replace(/</g, "\\u003c");

/** Other ways people write the name. Google reads these for the site name (D-149). */
export const ALTERNATE_NAMES = ["Ticklo", "TickLO Pakistan", "TickLO App", "tickloapp.site"];

/**
 * schema.org graph on every page (D-092, D-149): who TickLO is, its website and its
 * Android app, tied together by @id, so search engines read them as one brand.
 * No ratings or user counts: only facts the site itself shows.
 */
export function siteJsonLd(siteUrl: string) {
  const org = { "@id": `${siteUrl}/#organization` };
  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "Organization",
        ...org,
        name: SITE_NAME,
        alternateName: ALTERNATE_NAMES,
        url: siteUrl,
        description: "TickLO is a free event ticketing platform in Pakistan with payment checks, QR tickets and gate scanning.",
        slogan: TAGLINE,
        logo: { "@type": "ImageObject", url: `${siteUrl}/icon.png`, width: 512, height: 512 },
        image: `${siteUrl}${OG_IMAGE.url}`,
        email: CONTACT.supportEmail,
        areaServed: { "@type": "Country", name: "Pakistan" },
        contactPoint: {
          "@type": "ContactPoint",
          contactType: "customer support",
          email: CONTACT.supportEmail,
          telephone: CONTACT.phoneHref.replace("tel:", ""),
          url: `${siteUrl}/contact`,
          availableLanguage: ["en", "ur"],
        },
        sameAs: [...SOCIAL.map((s) => s.href), PLAY_STORE_URL, COMPANY.productPage],
        parentOrganization: { "@type": "Organization", name: COMPANY.legalName, url: COMPANY.website },
      },
      {
        "@type": "WebSite",
        "@id": `${siteUrl}/#website`,
        name: SITE_NAME,
        alternateName: ALTERNATE_NAMES,
        url: siteUrl,
        inLanguage: "en-PK",
        publisher: org,
        potentialAction: {
          "@type": "SearchAction",
          target: { "@type": "EntryPoint", urlTemplate: `${siteUrl}/events?q={search_term_string}` },
          "query-input": "required name=search_term_string",
        },
      },
      {
        "@type": "MobileApplication",
        "@id": `${siteUrl}/#android-app`,
        name: SITE_NAME,
        operatingSystem: "Android",
        applicationCategory: "BusinessApplication",
        url: siteUrl,
        installUrl: PLAY_STORE_URL,
        image: `${siteUrl}/icon.png`,
        offers: { "@type": "Offer", price: "0", priceCurrency: "PKR" },
        publisher: org,
      },
    ],
  };
}

export interface EventSeo {
  name: string;
  description: string | null;
  url: string;
  startsAt: string;
  endsAt: string;
  cancelled: boolean;
  venue: string;
  university: { name: string; city: string | null } | null;
  image: string | null;
  orgName: string;
  orgUrl: string;
  /** Ticket prices in paisa (all ticket types) and the sale state now; null when there are no tickets. */
  offers: { prices: number[]; availability: "on_sale" | "sold_out" | "not_started" | "closed"; validFrom: string | null } | null;
}

const AVAILABILITY = { on_sale: "InStock", sold_out: "SoldOut", not_started: "PreSale", closed: "Discontinued" } as const;

/** schema.org Event (D-092): Google can show the date, place and price in results. */
export function eventJsonLd(e: EventSeo) {
  const prices = e.offers?.prices ?? [];
  return {
    "@context": "https://schema.org",
    "@type": "Event",
    name: e.name,
    description: clip(e.description || `${e.name} by ${e.orgName}. Book your tickets on TickLO.`, 300),
    url: e.url,
    startDate: e.startsAt,
    endDate: e.endsAt,
    eventStatus: e.cancelled ? "https://schema.org/EventCancelled" : "https://schema.org/EventScheduled",
    eventAttendanceMode: "https://schema.org/OfflineEventAttendanceMode",
    location: {
      "@type": "Place",
      name: e.venue,
      address: {
        "@type": "PostalAddress",
        ...(e.university ? { streetAddress: e.university.name } : {}),
        ...(e.university?.city ? { addressLocality: e.university.city } : {}),
        addressCountry: "PK",
      },
    },
    ...(e.image ? { image: [e.image] } : {}),
    organizer: { "@type": "Organization", name: e.orgName, url: e.orgUrl },
    ...(prices.length
      ? {
          offers: {
            "@type": "AggregateOffer",
            url: e.url,
            priceCurrency: "PKR",
            lowPrice: Math.min(...prices) / 100,
            highPrice: Math.max(...prices) / 100,
            offerCount: prices.length,
            availability: `https://schema.org/${AVAILABILITY[e.offers!.availability]}`,
            ...(e.offers!.validFrom ? { validFrom: e.offers!.validFrom } : {}),
          },
        }
      : {}),
  };
}
