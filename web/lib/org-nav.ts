// D-096: organizer dashboard navigation. Pure helpers shared by the sidebar (desktop),
// the bottom bar (phones), the event sub-tabs, the overview and their tests.

import { ticketsTabLabel } from "@/lib/ticket-groups";

export type SocietyNavKey = "events" | "team" | "accounts" | "profile" | "history";
export type EventGroupKey = "overview" | "setup" | "sales" | "report";

export interface NavLink {
  href: string;
  label: string;
  /** One plain line under the sub-tabs: what this page is for. */
  hint?: string;
  /** Count shown as a badge (payments to check). */
  badge?: number;
}

export interface SocietyNavItem extends NavLink {
  key: SocietyNavKey;
  /** Also active on these paths and below them. */
  match?: string[];
}

export interface EventGroup extends NavLink {
  key: EventGroupKey;
  items: NavLink[];
}

export function societyNav(base: string, isOwner: boolean, pendingTotal = 0): SocietyNavItem[] {
  return [
    { key: "events", href: base, label: "Events", match: [`${base}/events`], badge: pendingTotal },
    { key: "team", href: `${base}/team`, label: "Team" },
    ...(isOwner ? [{ key: "accounts" as const, href: `${base}/payment-accounts`, label: "Payment accounts" }] : []),
    { key: "profile", href: `${base}/settings`, label: "Profile" },
    { key: "history", href: `${base}/history`, label: "History" },
  ];
}

export function societyNavActive(pathname: string, item: SocietyNavItem): boolean {
  if (item.match?.some((m) => pathname === m || pathname.startsWith(`${m}/`))) return true;
  if (item.key === "events") return pathname === item.href;
  return pathname === item.href || pathname.startsWith(`${item.href}/`);
}

/** The 4 groups of an event: Overview, Setup, Sales, Report (was 10 tabs). */
export function eventGroups(base: string, opts: { format: string; showSchedule: boolean; pending?: number }): EventGroup[] {
  const pending = opts.pending ?? 0;
  const setup: NavLink[] = [
    { href: `${base}/details`, label: "Details", hint: "Name, date, venue, poster and the questions buyers answer." },
    ...(opts.showSchedule
      ? [
          opts.format === "competition"
            ? { href: `${base}/schedule`, label: "Competition", hint: "Team size, entry fee, registrations and results." }
            : { href: `${base}/schedule`, label: "Schedule", hint: "The workshops, competitions and nights inside your event." },
        ]
      : []),
    { href: `${base}/edit`, label: ticketsTabLabel(opts.format), hint: "Ticket prices, how many there are, and where students send money." },
  ];
  return [
    { key: "overview", href: base, label: "Overview", items: [] },
    { key: "setup", href: `${base}/details`, label: "Setup", items: setup },
    {
      key: "sales",
      href: `${base}/payments`,
      label: "Sales",
      badge: pending,
      items: [
        { href: `${base}/payments`, label: "Payments", badge: pending, hint: "Check each payment screenshot, then approve or reject it." },
        { href: `${base}/attendees`, label: "Attendees", hint: "Everyone with a ticket. Search, check people in by hand, download the list." },
        { href: `${base}/print`, label: "Paper tickets", hint: "Print tickets with QR codes and sell them for cash." },
        { href: `${base}/ambassadors`, label: "Ambassadors", hint: "Students who sell tickets for you with their own link or code." },
      ],
    },
    {
      key: "report",
      href: `${base}/report`,
      label: "Report",
      items: [
        { href: `${base}/report`, label: "Report", hint: "Money collected, tickets sold and check-ins. Download it for your records." },
        { href: `${base}/history`, label: "History", hint: "TickLO's approvals and rejections for this event, with the reasons." },
      ],
    },
  ];
}

const GROUP_OF_SEGMENT: Record<string, EventGroupKey> = {
  guide: "overview",
  details: "setup",
  schedule: "setup",
  edit: "setup",
  payments: "sales",
  attendees: "sales",
  print: "sales",
  ambassadors: "sales",
  report: "report",
  history: "report",
};

/** Which group a path inside the event belongs to (`base` is the event's dashboard path). */
export function eventGroupOf(pathname: string, base: string): EventGroupKey {
  if (pathname !== base && !pathname.startsWith(`${base}/`)) return "overview";
  const segment = pathname.slice(base.length + 1).split("/")[0] ?? "";
  return GROUP_OF_SEGMENT[segment] ?? "overview";
}

/** The sub-tab of a group that matches the path (longest match wins). */
export function activeItem(pathname: string, items: NavLink[]): NavLink | undefined {
  return items
    .filter((i) => pathname === i.href || pathname.startsWith(`${i.href}/`))
    .sort((a, b) => b.href.length - a.href.length)[0];
}

/**
 * The event slug when the path is inside one event of the society
 * (`/org/<society>/events/<event>/...`), else null. `new` is the create page.
 */
export function eventSlugOf(pathname: string, societyBase: string): string | null {
  const prefix = `${societyBase}/events/`;
  if (!pathname.startsWith(prefix)) return null;
  const slug = pathname.slice(prefix.length).split("/")[0];
  return slug && slug !== "new" ? slug : null;
}

/** Full-screen pages (the paper ticket designer) hide the sidebar and the bottom bar. */
export function isFullScreen(pathname: string): boolean {
  return /\/print\/[^/]+\/design\/?$/.test(pathname);
}

export type EventStage = "setup" | "review" | "selling" | "event_day" | "ended" | "cancelled";

const DAY = 24 * 3600 * 1000;

/** Where the event is in its life; the overview shows what matters at that stage. */
export function eventStage(event: { status: string; starts_at: string; ends_at: string }, now: number): EventStage {
  if (event.status === "cancelled") return "cancelled";
  if (event.status === "draft" || event.status === "rejected") return "setup";
  if (event.status === "pending_review") return "review";
  if (now > new Date(event.ends_at).getTime()) return "ended";
  if (now >= new Date(event.starts_at).getTime() - DAY) return "event_day";
  return "selling";
}

export interface DashboardEvent {
  id: string;
  slug: string;
  name: string;
  status: string;
  format: string;
  starts_at: string;
  ends_at: string;
}

/** The society dashboard's three lists: live and upcoming (soonest first), drafts, past and cancelled (latest first). */
export function splitEvents<T extends DashboardEvent>(events: T[], now: number): { upcoming: T[]; drafts: T[]; past: T[] } {
  const upcoming: T[] = [];
  const drafts: T[] = [];
  const past: T[] = [];
  for (const e of events) {
    if (e.status === "draft" || e.status === "rejected") drafts.push(e);
    else if (e.status === "cancelled" || new Date(e.ends_at).getTime() < now) past.push(e);
    else upcoming.push(e);
  }
  const at = (e: T) => new Date(e.starts_at).getTime();
  upcoming.sort((a, b) => at(a) - at(b));
  drafts.sort((a, b) => at(a) - at(b));
  past.sort((a, b) => at(b) - at(a));
  return { upcoming, drafts, past };
}

export interface EventSetupCounts {
  sessions: number;
  competitions: number;
  tickets: number;
  paidTickets: number;
  accounts: number;
}

/** The first thing a draft still needs before it can be sent (same rules as submit_event). */
export function nextSetupStep(format: string, c: EventSetupCounts): { label: string; path: string } | null {
  if (format === "festival" && c.sessions === 0) return { label: "Add sessions", path: "schedule" };
  if (format === "competition" && c.competitions === 0) return { label: "Set up the competition", path: "schedule" };
  if (c.tickets === 0) return { label: format === "festival" ? "Add passes or tickets" : "Add ticket types", path: "edit" };
  if (c.paidTickets > 0 && c.accounts === 0) return { label: "Choose a payment account", path: "edit#accounts" };
  return null;
}

export type TaskTone = "urgent" | "todo" | "info";

export interface DashboardTask {
  key: string;
  tone: TaskTone;
  title: string;
  detail: string;
  href: string;
  action: string;
}

/** "Your to-do list" on the society dashboard: the most urgent first. */
export function dashboardTasks(
  events: (DashboardEvent & { pending: number; setup: EventSetupCounts; review_note?: string | null })[],
  societyBase: string,
  now: number,
  /** false while the society itself waits for approval: drafts cannot be sent yet. */
  canSubmit = true,
): DashboardTask[] {
  const tasks: DashboardTask[] = [];
  for (const e of events) {
    const base = `${societyBase}/events/${e.slug}`;
    if (e.pending > 0) {
      tasks.push({
        key: `pay-${e.id}`,
        tone: "urgent",
        title: `${e.pending} payment${e.pending === 1 ? "" : "s"} to check`,
        detail: `${e.name}: students are waiting for their tickets.`,
        href: `${base}/payments`,
        action: "Check payments",
      });
    }
    const stage = eventStage(e, now);
    if (stage === "setup") {
      const next = nextSetupStep(e.format, e.setup);
      if (e.status === "rejected") {
        tasks.push({
          key: `fix-${e.id}`,
          tone: "urgent",
          title: "TickLO sent this event back",
          detail: `${e.name}: ${e.review_note?.trim() || "see the reason"}. Fix it and send it again.`,
          href: base,
          action: "Fix event",
        });
      } else if (new Date(e.starts_at).getTime() > now) {
        tasks.push({
          key: `draft-${e.id}`,
          tone: "todo",
          title: next ? `Next: ${next.label.toLowerCase()}` : canSubmit ? "Ready to send for approval" : "Ready once your society is approved",
          detail: `${e.name} is a draft. Nobody can buy tickets yet.`,
          href: next ? `${base}/${next.path}` : base,
          action: next ? next.label : canSubmit ? "Send for approval" : "Open event",
        });
      }
    } else if (stage === "event_day") {
      tasks.push({
        key: `day-${e.id}`,
        tone: "todo",
        title: "Event day is here",
        detail: `${e.name}: open the gate link and add your gate volunteers.`,
        href: base,
        action: "Get ready",
      });
    } else if (stage === "ended" && now - new Date(e.ends_at).getTime() < 7 * DAY) {
      tasks.push({
        key: `report-${e.id}`,
        tone: "info",
        title: "Event is over",
        detail: `${e.name}: see the money collected and download the report.`,
        href: `${base}/report`,
        action: "Open report",
      });
    }
  }
  const order: Record<TaskTone, number> = { urgent: 0, todo: 1, info: 2 };
  return tasks.sort((a, b) => order[a.tone] - order[b.tone]);
}

/** WhatsApp help link with a ready message (TickLO support number). */
export function helpWhatsAppLink(whatsappBase: string, societyName: string): string {
  const text = `Hi TickLO, I need help with the dashboard of ${societyName}.`;
  return `${whatsappBase}?text=${encodeURIComponent(text)}`;
}
