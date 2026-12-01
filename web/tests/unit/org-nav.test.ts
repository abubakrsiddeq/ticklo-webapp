import { describe, expect, it } from "vitest";
import {
  activeItem,
  breadcrumbs,
  eventDot,
  filterPalette,
  greeting,
  paletteItems,
  pktHour,
  dashboardTasks,
  eventGroupOf,
  eventGroups,
  eventSlugOf,
  eventStage,
  helpWhatsAppLink,
  isFullScreen,
  nextSetupStep,
  societyNav,
  societyNavActive,
  splitEvents,
  type EventSetupCounts,
} from "@/lib/org-nav";

const SOC = "/org/tech";
const EV = `${SOC}/events/fest`;
const HOUR = 3600 * 1000;
const NOW = Date.parse("2026-12-10T12:00:00Z");
const at = (h: number) => new Date(NOW + h * HOUR).toISOString();

const event = (over: Partial<{ id: string; slug: string; name: string; status: string; format: string; starts_at: string; ends_at: string }> = {}) => ({
  id: "e1",
  slug: "fest",
  name: "Tech Fest",
  status: "published",
  format: "single",
  starts_at: at(72),
  ends_at: at(76),
  ...over,
});

const READY: EventSetupCounts = { sessions: 0, competitions: 0, tickets: 2, paidTickets: 1, accounts: 1 };

describe("organizer navigation (D-096)", () => {
  it("groups the 10 event pages into Overview, Setup, Sales and Report", () => {
    const groups = eventGroups(EV, { format: "single", showSchedule: false, pending: 3 });
    expect(groups.map((g) => g.label)).toEqual(["Overview", "Setup", "Sales", "Report"]);
    expect(groups.find((g) => g.key === "setup")?.items.map((i) => i.label)).toEqual(["Details", "Tickets"]);
    expect(groups.find((g) => g.key === "sales")?.items.map((i) => i.label)).toEqual(["Payments", "Attendees", "Paper tickets", "Ambassadors"]);
    expect(groups.find((g) => g.key === "sales")?.badge).toBe(3);
    expect(groups.every((g) => g.items.every((i) => i.hint))).toBe(true);
  });

  it("adds the Schedule or Competition page to Setup when the event has sessions", () => {
    const festival = eventGroups(EV, { format: "festival", showSchedule: true });
    expect(festival[1].items.map((i) => i.label)).toEqual(["Details", "Schedule", "Passes & tickets"]);
    const competition = eventGroups(EV, { format: "competition", showSchedule: true });
    expect(competition[1].items[1].label).toBe("Competition");
  });

  it("knows which group a page belongs to", () => {
    expect(eventGroupOf(EV, EV)).toBe("overview");
    expect(eventGroupOf(`${EV}/guide`, EV)).toBe("overview");
    expect(eventGroupOf(`${EV}/edit`, EV)).toBe("setup");
    expect(eventGroupOf(`${EV}/print/abc/design`, EV)).toBe("sales");
    expect(eventGroupOf(`${EV}/history`, EV)).toBe("report");
    expect(eventGroupOf(`${EV}x/edit`, EV)).toBe("overview");
  });

  it("picks the longest matching sub-tab", () => {
    const items = [
      { href: `${EV}/report`, label: "Report" },
      { href: `${EV}/report/export`, label: "Export" },
    ];
    expect(activeItem(`${EV}/report/export`, items)?.label).toBe("Export");
    expect(activeItem(`${EV}/report`, items)?.label).toBe("Report");
    expect(activeItem(`${EV}/history`, items)).toBeUndefined();
  });

  it("finds the event in the path, but not the create page", () => {
    expect(eventSlugOf(`${SOC}/events/fest/payments`, SOC)).toBe("fest");
    expect(eventSlugOf(`${SOC}/events/new`, SOC)).toBeNull();
    expect(eventSlugOf(`${SOC}/team`, SOC)).toBeNull();
  });

  it("hides the menus only on the paper ticket designer", () => {
    expect(isFullScreen(`${EV}/print/b1/design`)).toBe(true);
    expect(isFullScreen(`${EV}/print/b1`)).toBe(false);
  });

  it("shows Payment accounts to owners only, and Events stays active inside an event", () => {
    expect(societyNav(SOC, false).map((i) => i.key)).toEqual(["events", "team", "profile", "history"]);
    const items = societyNav(SOC, true, 4);
    expect(items.map((i) => i.key)).toContain("accounts");
    expect(items[0].badge).toBe(4);
    expect(societyNavActive(`${SOC}/events/fest`, items[0])).toBe(true);
    expect(societyNavActive(`${SOC}/team`, items[0])).toBe(false);
    expect(societyNavActive(`${SOC}/team`, items[1])).toBe(true);
  });
});

describe("event stage (D-096)", () => {
  it("follows the event from setup to the end", () => {
    expect(eventStage(event({ status: "draft" }), NOW)).toBe("setup");
    expect(eventStage(event({ status: "rejected" }), NOW)).toBe("setup");
    expect(eventStage(event({ status: "pending_review" }), NOW)).toBe("review");
    expect(eventStage(event(), NOW)).toBe("selling");
    expect(eventStage(event({ starts_at: at(20), ends_at: at(24) }), NOW)).toBe("event_day");
    expect(eventStage(event({ starts_at: at(-2), ends_at: at(2) }), NOW)).toBe("event_day");
    expect(eventStage(event({ starts_at: at(-6), ends_at: at(-1) }), NOW)).toBe("ended");
    expect(eventStage(event({ status: "cancelled" }), NOW)).toBe("cancelled");
  });
});

describe("society dashboard (D-096)", () => {
  it("splits events into upcoming (soonest first), drafts and past (latest first)", () => {
    const list = [
      event({ id: "a", starts_at: at(100), ends_at: at(104) }),
      event({ id: "b", starts_at: at(10), ends_at: at(14) }),
      event({ id: "c", status: "draft" }),
      event({ id: "d", status: "pending_review" }),
      event({ id: "e", starts_at: at(-50), ends_at: at(-48) }),
      event({ id: "f", starts_at: at(-10), ends_at: at(-8) }),
      event({ id: "g", status: "cancelled", starts_at: at(200), ends_at: at(204) }),
    ];
    const { upcoming, drafts, past } = splitEvents(list, NOW);
    expect(upcoming.map((e) => e.id)).toEqual(["b", "d", "a"]);
    expect(drafts.map((e) => e.id)).toEqual(["c"]);
    expect(past.map((e) => e.id)).toEqual(["g", "f", "e"]);
  });

  it("names the first missing setup step, in the same order as submit_event", () => {
    expect(nextSetupStep("festival", { ...READY, sessions: 0 })?.label).toBe("Add sessions");
    expect(nextSetupStep("competition", { ...READY, competitions: 0 })?.label).toBe("Set up the competition");
    expect(nextSetupStep("single", { ...READY, tickets: 0 })?.path).toBe("edit");
    expect(nextSetupStep("single", { ...READY, accounts: 0 })?.label).toBe("Choose a payment account");
    expect(nextSetupStep("single", { ...READY, paidTickets: 0, accounts: 0 })).toBeNull();
    expect(nextSetupStep("single", READY)).toBeNull();
  });

  it("puts payments and rejected events first in the to-do list", () => {
    const tasks = dashboardTasks(
      [
        { ...event({ id: "ended", slug: "old", starts_at: at(-30), ends_at: at(-26) }), pending: 0, setup: READY },
        { ...event({ id: "draft", slug: "draft", status: "draft" }), pending: 0, setup: { ...READY, tickets: 0 } },
        { ...event({ id: "live", slug: "live" }), pending: 2, setup: READY },
        { ...event({ id: "back", slug: "back", status: "rejected" }), pending: 0, setup: READY, review_note: "Poster missing" },
        { ...event({ id: "today", slug: "today", starts_at: at(3), ends_at: at(6) }), pending: 0, setup: READY },
      ],
      SOC,
      NOW,
    );
    expect(tasks.map((t) => t.key)).toEqual(["pay-live", "fix-back", "draft-draft", "day-today", "report-ended"]);
    expect(tasks[0]).toMatchObject({ title: "2 payments to check", href: `${SOC}/events/live/payments` });
    expect(tasks[1].detail).toContain("Poster missing");
    expect(tasks[2]).toMatchObject({ title: "Next: add ticket types", href: `${SOC}/events/draft/edit` });
  });

  it("skips old events and past drafts, and waits for society approval", () => {
    const tasks = dashboardTasks(
      [
        { ...event({ id: "long-ago", starts_at: at(-400), ends_at: at(-396) }), pending: 0, setup: READY },
        { ...event({ id: "stale", status: "draft", starts_at: at(-5), ends_at: at(-1) }), pending: 0, setup: READY },
        { ...event({ id: "ready", status: "draft" }), pending: 0, setup: READY },
      ],
      SOC,
      NOW,
      false,
    );
    expect(tasks).toHaveLength(1);
    expect(tasks[0]).toMatchObject({ key: "draft-ready", title: "Ready once your society is approved" });
  });

  it("opens WhatsApp with a ready message", () => {
    const link = helpWhatsAppLink("https://wa.me/923000000000", "Tech & Arts");
    expect(link.startsWith("https://wa.me/923000000000?text=")).toBe(true);
    expect(decodeURIComponent(link.split("?text=")[1])).toBe("Hi TickLO, I need help with my TickLO organizer dashboard. My society is Tech & Arts.");
  });
});

describe("app shell (D-097)", () => {
  const society = { base: SOC, name: "Tech Society", isOwner: true };
  const fest = { slug: "fest", name: "Tech Fest", format: "festival" };

  it("builds breadcrumbs, the last one without a link", () => {
    expect(breadcrumbs(SOC, society)).toEqual([{ label: "Tech Society", href: SOC }, { label: "Events" }]);
    expect(breadcrumbs(`${SOC}/team`, society)).toEqual([{ label: "Tech Society", href: SOC }, { label: "Team" }]);
    expect(breadcrumbs(`${SOC}/events/new`, society).map((c) => c.label)).toEqual(["Tech Society", "Events", "New event"]);
    expect(breadcrumbs(EV, society, fest)).toEqual([{ label: "Tech Society", href: SOC }, { label: "Tech Fest" }]);
    expect(breadcrumbs(`${EV}/payments`, society, fest)).toEqual([
      { label: "Tech Society", href: SOC },
      { label: "Tech Fest", href: EV },
      { label: "Sales", href: `${EV}/payments` },
      { label: "Payments" },
    ]);
    expect(breadcrumbs(`${EV}/schedule`, society, fest).map((c) => c.label)).toEqual(["Tech Society", "Tech Fest", "Setup", "Schedule"]);
    expect(breadcrumbs(`${EV}/report`, society, fest).map((c) => c.label)).toEqual(["Tech Society", "Tech Fest", "Report"]);
    expect(breadcrumbs(`${EV}/guide`, society, fest).at(-1)).toEqual({ label: "Event day guide" });
  });

  it("greets by the time of day in Pakistan", () => {
    expect(greeting(8)).toBe("Good morning");
    expect(greeting(13)).toBe("Good afternoon");
    expect(greeting(20)).toBe("Good evening");
    expect(greeting(2)).toBe("Good evening");
    expect(pktHour(Date.parse("2026-12-10T03:30:00Z"))).toBe(8);
    expect(pktHour(Date.parse("2026-12-10T19:00:00Z"))).toBe(0);
  });

  it("colours the sidebar dot by event status", () => {
    expect(eventDot("published").tone).toBe("live");
    expect(eventDot("pending_review").label).toBe("Waiting for approval");
    expect(eventDot("draft").tone).toBe("draft");
    expect(eventDot("rejected").tone).toBe("back");
  });

  it("lets the search box jump to pages, events and actions", () => {
    const items = paletteItems({
      societyBase: SOC,
      societySlug: "tech",
      isOwner: false,
      approved: true,
      events: [
        { slug: "fest", name: "Tech Fest", format: "festival", pending: 2 },
        { slug: "gala", name: "Winter Gala", format: "single", pending: 0 },
      ],
      current: { slug: "fest", name: "Tech Fest", format: "festival", pending: 2 },
      helpHref: "https://wa.me/1",
    });
    expect(items.some((i) => i.group === "Society" && i.label === "Payment accounts")).toBe(false);
    expect(filterPalette(items, "gala").map((i) => i.label)).toEqual(["Winter Gala"]);
    expect(filterPalette(items, "PAYMENTS fest").map((i) => i.href)).toContain(`${EV}/payments`);
    expect(filterPalette(items, "jazzcash")).toEqual([]);
    expect(filterPalette(items, "volunteers").map((i) => i.label)).toEqual(expect.arrayContaining(["Event day guide", "Team"]));
    expect(filterPalette(items, "help")[0]).toMatchObject({ external: true, href: "https://wa.me/1" });
    expect(filterPalette(items, "  ")).toHaveLength(items.length);
  });
});
