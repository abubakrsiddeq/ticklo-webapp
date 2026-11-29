import { describe, expect, it } from "vitest";
import { facebookShareUrl, fileSlug, linkedinShareUrl, shareOffer, shareText, shareWhen, type OfferTicket } from "@/lib/share";
import { qrArt } from "@/components/share/qr-art";

const on = (pricePaisa: number, remaining = 10): OfferTicket => ({ pricePaisa, remaining, saleState: "on" });

describe("share offer (D-091)", () => {
  it("shows the lowest price, and says when there is only one", () => {
    expect(shareOffer([on(80000), on(50000)])).toEqual({ kind: "paid", fromPaisa: 50000, single: false });
    expect(shareOffer([on(50000), on(50000)])).toEqual({ kind: "paid", fromPaisa: 50000, single: true });
  });

  it("ignores sold out and closed tickets for the price", () => {
    expect(shareOffer([on(30000, 0), on(60000), { pricePaisa: 10000, remaining: 5, saleState: "ended" }])).toEqual({ kind: "paid", fromPaisa: 60000, single: true });
  });

  it("free only when every ticket on sale is free; a free ticket next to paid ones shows the paid price", () => {
    expect(shareOffer([on(0)])).toEqual({ kind: "free" });
    expect(shareOffer([on(0), on(50000)])).toEqual({ kind: "paid", fromPaisa: 50000, single: false });
  });

  it("sold out, not on sale yet, or nothing to book", () => {
    expect(shareOffer([on(50000, 0), on(0, 0)])).toEqual({ kind: "sold_out" });
    expect(shareOffer([{ pricePaisa: 50000, remaining: 10, saleState: "not_started" }])).toEqual({ kind: "soon" });
    expect(shareOffer([{ pricePaisa: 50000, remaining: 10, saleState: "ended" }])).toEqual({ kind: "info" });
    expect(shareOffer([])).toEqual({ kind: "info" });
  });
});

describe("share message (D-091)", () => {
  const target = {
    title: "Spring Music Night",
    byline: "by FAST Music Society",
    when: "Sat, 12 Dec 2026 · 6:00 PM",
    venue: "Main Auditorium",
    url: "https://ticklo.pk/e/fast-music/spring-night",
    offer: { kind: "paid", fromPaisa: 50000, single: false } as const,
  };

  it("bold title for WhatsApp, plain for other apps, link last", () => {
    const wa = shareText(target, { bold: true });
    expect(wa).toBe(
      [
        "🎟️ *Spring Music Night*",
        "by FAST Music Society",
        "",
        "📅 Sat, 12 Dec 2026 · 6:00 PM",
        "📍 Main Auditorium",
        "💳 Tickets from Rs 500",
        "",
        "Tickets are live on TickLO. Grab yours before they're gone 👇",
        "https://ticklo.pk/e/fast-music/spring-night",
      ].join("\n"),
    );
    expect(shareText(target).startsWith("🎟️ Spring Music Night\n")).toBe(true);
    expect(shareText(target)).not.toContain("*");
  });

  it("changes the lines with the offer", () => {
    expect(shareText({ ...target, offer: { kind: "paid", fromPaisa: 50000, single: true } })).toContain("💳 Tickets Rs 500");
    const free = shareText({ ...target, offer: { kind: "free" } });
    expect(free).toContain("🆓 Free entry, ticket required");
    expect(free).toContain("Register on TickLO to save your spot 👇");
    const sold = shareText({ ...target, offer: { kind: "sold_out" } });
    expect(sold).toContain("Join the waitlist");
    expect(sold).not.toContain("💳");
    expect(shareText({ ...target, offer: { kind: "register" } })).toContain("🏆 Registration is open");
    expect(shareText({ ...target, venue: null })).not.toContain("📍");
  });

  it("never uses em dashes", () => {
    for (const kind of ["free", "sold_out", "register", "soon", "info"] as const) {
      expect(shareText({ ...target, offer: { kind } })).not.toContain(String.fromCharCode(0x2014));
    }
  });
});

describe("share helpers (D-091)", () => {
  it("one day shows the time, several days show the range", () => {
    expect(shareWhen("2026-12-12T13:00:00Z", "2026-12-12T18:00:00Z")).toBe("Sat, 12 Dec 2026 · 6:00 PM");
    expect(shareWhen("2026-12-12T05:00:00Z", "2026-12-14T15:00:00Z")).toBe("Sat, 12 Dec 2026 to Mon, 14 Dec 2026");
  });

  it("encodes share links and file names", () => {
    expect(facebookShareUrl("https://ticklo.pk/e/a/b?x=1")).toBe("https://www.facebook.com/sharer/sharer.php?u=https%3A%2F%2Fticklo.pk%2Fe%2Fa%2Fb%3Fx%3D1");
    expect(linkedinShareUrl("https://ticklo.pk/e/a/b")).toBe("https://www.linkedin.com/sharing/share-offsite/?url=https%3A%2F%2Fticklo.pk%2Fe%2Fa%2Fb");
    expect(fileSlug("Spring Night 2026!")).toBe("spring-night-2026");
    expect(fileSlug("!!!")).toBe("event");
  });

  it("QR mark sits in the middle on the module grid and stays small", () => {
    const a = qrArt("https://ticklo.pk/e/fast-music-society/spring-music-night-2026");
    const size = a.total - 4;
    expect(size % 2).toBe(1);
    expect(a.plate.size % 2).toBe(1);
    expect(Number.isInteger(a.plate.x)).toBe(true);
    expect(a.plate.x * 2 + a.plate.size).toBe(a.total);
    expect((a.plate.size * a.plate.size) / (size * size)).toBeLessThan(0.08);
    expect(a.logo.w).toBeLessThan(a.plate.size);
    expect(a.path.length).toBeGreaterThan(100);
  });
});
