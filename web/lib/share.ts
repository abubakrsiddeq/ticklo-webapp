/**
 * D-091: "Share event" for organizers. Pure helpers: the ready-made English
 * message that goes with the event link, the share links for Facebook and
 * LinkedIn, and what the message says about tickets.
 */
import { formatDate, formatPKR, formatTime } from "./format";

/** What the message says about tickets. */
export type ShareOffer =
  | { kind: "paid"; fromPaisa: number; single: boolean } // tickets on sale (single = one price only)
  | { kind: "free" } // free tickets on sale
  | { kind: "sold_out" } // every ticket gone, the waitlist takes people
  | { kind: "register" } // competition registration
  | { kind: "soon" } // ticket sale has not started yet
  | { kind: "info" }; // nothing to book right now, the page still has the details

/** One shareable page: the event itself or one of its sessions. */
export interface ShareTarget {
  key: string; // "event" or the session id
  label: string; // shown in the picker
  title: string;
  byline: string; // "by FAST Music Society" / "Part of Spring Fest by FAST Music Society"
  when: string;
  venue: string | null;
  url: string;
  offer: ShareOffer;
  fileName: string; // QR download name without extension
}

/** Ticket type, reduced to what the offer needs. */
export interface OfferTicket {
  pricePaisa: number; // price right now (early bird applied)
  remaining: number;
  saleState: "on" | "not_started" | "ended";
}

/** What tickets look like right now for the given ticket types. */
export function shareOffer(types: OfferTicket[]): ShareOffer {
  const onSale = types.filter((t) => t.saleState === "on" && t.remaining > 0);
  if (onSale.length) {
    const prices = onSale.map((t) => t.pricePaisa);
    const from = Math.min(...prices);
    if (from === 0 && prices.every((p) => p === 0)) return { kind: "free" };
    if (from === 0) return { kind: "paid", fromPaisa: Math.min(...prices.filter((p) => p > 0)), single: false };
    return { kind: "paid", fromPaisa: from, single: prices.every((p) => p === from) };
  }
  const selling = types.filter((t) => t.saleState !== "ended");
  if (selling.length && selling.every((t) => t.remaining <= 0)) return { kind: "sold_out" };
  if (types.some((t) => t.saleState === "not_started" && t.remaining > 0)) return { kind: "soon" };
  return { kind: "info" };
}

/** "Sat, 12 Dec 2026 · 6:00 PM", or "Sat, 12 Dec 2026 to Mon, 14 Dec 2026" over several days. */
export function shareWhen(startsAt: string, endsAt: string): string {
  const start = formatDate(startsAt);
  const end = formatDate(endsAt);
  return start === end ? `${start} · ${formatTime(startsAt)}` : `${start} to ${end}`;
}

function offerLines(offer: ShareOffer): { detail: string | null; call: string } {
  switch (offer.kind) {
    case "paid":
      return {
        detail: `💳 ${offer.single ? "Tickets" : "Tickets from"} ${formatPKR(offer.fromPaisa)}`,
        call: "Tickets are live on TickLO. Grab yours before they're gone 👇",
      };
    case "free":
      return { detail: "🆓 Free entry, ticket required", call: "Register on TickLO to save your spot 👇" };
    case "sold_out":
      return { detail: null, call: "Tickets are sold out. Join the waitlist on TickLO 👇" };
    case "register":
      return { detail: "🏆 Registration is open", call: "Sign up on TickLO before the spots fill up 👇" };
    case "soon":
      return { detail: null, call: "Tickets go on sale soon. See the details on TickLO 👇" };
    default:
      return { detail: null, call: "See all the details on TickLO 👇" };
  }
}

/**
 * The message that goes with the link. `bold` wraps the title in *stars*,
 * which WhatsApp shows in bold; other apps would show the stars, so they get
 * the plain version.
 */
export function shareText(t: Pick<ShareTarget, "title" | "byline" | "when" | "venue" | "url" | "offer">, opts: { bold?: boolean } = {}): string {
  const { detail, call } = offerLines(t.offer);
  const lines: string[] = [`🎟️ ${opts.bold ? `*${t.title}*` : t.title}`, t.byline, "", `📅 ${t.when}`];
  if (t.venue) lines.push(`📍 ${t.venue}`);
  if (detail) lines.push(detail);
  lines.push("", call, t.url);
  return lines.join("\n");
}

export const facebookShareUrl = (url: string) => `https://www.facebook.com/sharer/sharer.php?u=${encodeURIComponent(url)}`;
export const linkedinShareUrl = (url: string) => `https://www.linkedin.com/sharing/share-offsite/?url=${encodeURIComponent(url)}`;

/** Safe file name part: "Spring Night 2026!" -> "spring-night-2026" */
export const fileSlug = (s: string) =>
  s
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 60) || "event";
