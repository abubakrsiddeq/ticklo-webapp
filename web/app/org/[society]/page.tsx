import Link from "next/link";
import { AlertCircle, Banknote, CalendarPlus, CheckCircle2, ChevronRight, Circle, FilePen, Hourglass, Info, ListTodo, Radio, Ticket } from "lucide-react";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { EmptyState } from "@/components/empty-state";
import { StatusBadge, Pill } from "@/components/status-badge";
import { requireOrgStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { formatDate, formatEventRange, formatPKR, formatTime } from "@/lib/format";
import { dashboardTasks, greeting, pktHour, splitEvents, type DashboardTask, type EventSetupCounts } from "@/lib/org-nav";
import type { EventStats } from "./events/[event]/live-stats";
import { getOrgNavData, type OrgNavEvent } from "@/lib/queries/org-nav";
import { serverNow } from "@/lib/time";
import { cn } from "@/lib/utils";

interface Counts {
  all: number;
  competitions: number;
}

export default async function OrgDashboardPage({
  params,
  searchParams,
}: {
  params: Promise<{ society: string }>;
  searchParams: Promise<Record<string, string | undefined>>;
}) {
  const { society } = await params;
  const sp = await searchParams;
  const { org, user } = await requireOrgStaff(society, `/org/${society}`);
  const supabase = await createClient();
  const { events, pendingTotal } = await getOrgNavData(org.id);
  const ids = events.map((e) => e.id);
  const now = serverNow();
  // D-097: "at a glance" numbers for live events and those that ended in the last 7 days
  const glanceEvents = events.filter((e) => e.status === "published" && new Date(e.ends_at).getTime() > now - 7 * 24 * 3600 * 1000).slice(0, 8);
  const glanceStats = (await Promise.all(glanceEvents.map((e) => supabase.rpc("event_stats", { p_event_id: e.id })))).map((r) => r.data as unknown as EventStats | null);

  const [{ data: tickets }, { data: sessionRows }, { data: typeRows }, { data: accountRows }] = ids.length
    ? await Promise.all([
        supabase.from("tickets").select("event_id, status").in("event_id", ids).in("status", ["valid", "checked_in"]),
        supabase.from("event_sessions").select("event_id, kind").in("event_id", ids),
        supabase.from("ticket_types").select("event_id, price_paisa").in("event_id", ids),
        supabase.from("event_payment_accounts").select("event_id, payment_accounts!inner ( is_active )").in("event_id", ids).eq("payment_accounts.is_active", true),
      ])
    : [{ data: [] }, { data: [] }, { data: [] }, { data: [] }];

  // D-067: a festival is a programme of sessions, a competition event holds its competitions
  const sessionsByEvent = new Map<string, Counts>();
  for (const x of sessionRows ?? []) {
    const c = sessionsByEvent.get(x.event_id) ?? { all: 0, competitions: 0 };
    c.all += 1;
    if (x.kind === "competition") c.competitions += 1;
    sessionsByEvent.set(x.event_id, c);
  }
  const soldByEvent = new Map<string, number>();
  for (const t of tickets ?? []) soldByEvent.set(t.event_id, (soldByEvent.get(t.event_id) ?? 0) + 1);
  const setupOf = (id: string): EventSetupCounts => {
    const types = (typeRows ?? []).filter((t) => t.event_id === id);
    const s = sessionsByEvent.get(id) ?? { all: 0, competitions: 0 };
    return {
      sessions: s.all,
      competitions: s.competitions,
      tickets: types.length,
      paidTickets: types.filter((t) => t.price_paisa > 0).length,
      accounts: (accountRows ?? []).filter((a) => a.event_id === id).length,
    };
  };

  const base = `/org/${org.slug}`;
  // D-096: what needs doing, most urgent first, then the events in three lists
  const tasks = dashboardTasks(
    events.map((e) => ({ ...e, setup: setupOf(e.id) })),
    base,
    now,
    org.status === "approved",
  );
  const { upcoming, drafts, past } = splitEvents(events, now);
  const everLive = events.some((e) => e.status === "published" || e.status === "cancelled");
  const firstName = (user.profile.full_name ?? "").trim().split(/\s+/)[0];
  const glance = {
    collected: glanceStats.reduce((sum, x) => sum + (x ? Number(x.collected_paisa) + Number(x.printed_cash_paisa ?? 0) : 0), 0),
    sold: glanceStats.reduce((sum, x) => sum + (x ? (x.online_tickets !== undefined ? x.online_tickets + (x.printed_sold ?? 0) : x.total_tickets) : 0), 0),
    events: glanceEvents.length,
    live: upcoming.filter((e) => e.status === "published").length,
    drafts: drafts.length,
    pending: pendingTotal,
    pendingHref: (() => {
      const e = events.find((x) => x.pending > 0);
      return e ? `${base}/events/${e.slug}/payments` : undefined;
    })(),
  };
  const row = (e: OrgNavEvent) => (
    <EventRow key={e.id} e={e} href={`${base}/events/${e.slug}`} sold={soldByEvent.get(e.id) ?? 0} counts={sessionsByEvent.get(e.id) ?? { all: 0, competitions: 0 }} now={now} />
  );

  return (
    <div className="grid gap-6">
      <div>
        <h1 className="font-heading text-2xl font-bold text-navy sm:text-3xl">
          {greeting(pktHour(now))}
          {firstName ? `, ${firstName}` : ""} <span aria-hidden>👋</span>
        </h1>
        <p className="text-muted-foreground">Here is what is happening at {org.name}.</p>
      </div>
      {sp.created ? (
        <Alert>
          <AlertDescription>Society registered! TickLO will review it soon. We&apos;ll email you.</AlertDescription>
        </Alert>
      ) : null}
      {sp.joined ? (
        <Alert>
          <AlertDescription>Welcome to the team!</AlertDescription>
        </Alert>
      ) : null}

      {everLive ? <AtAGlance {...glance} /> : null}

      {everLive ? null : <HowItWorks hasEvent={events.length > 0} submitted={events.some((e) => e.status === "pending_review")} base={base} />}

      {tasks.length ? (
        <TodoList tasks={tasks} />
      ) : events.length ? (
        <p className="flex items-center gap-2 rounded-2xl bg-brand-soft px-4 py-3 text-sm font-medium text-brand-strong ring-1 ring-brand/20">
          <CheckCircle2 className="size-5 shrink-0" aria-hidden /> All caught up. Nothing needs your attention right now.
        </p>
      ) : null}

      <div className="flex items-center justify-between gap-3">
        <h2 className="text-xl font-semibold text-navy">Your events</h2>
        <Button asChild variant="brand">
          <Link href={`${base}/events/new`}>
            <CalendarPlus /> New event
          </Link>
        </Button>
      </div>

      {events.length ? (
        <>
          <EventSection title="Live and upcoming" empty="No upcoming events." items={upcoming} render={row} />
          {drafts.length ? <EventSection title="Drafts" hint="Not live yet. Finish the setup and send them for approval." items={drafts} render={row} /> : null}
          {past.length ? <EventSection title="Past and cancelled" items={past} render={row} /> : null}
        </>
      ) : (
        <EmptyState
          icon={CalendarPlus}
          title="No events yet"
          description="Create a single event, a festival with many sessions, or a competition. You can change everything before it goes live."
          action={
            <Button asChild variant="brand">
              <Link href={`${base}/events/new`}>Create your first event</Link>
            </Button>
          }
        />
      )}
    </div>
  );
}

/** D-097: bento of the numbers that matter, the money biggest. */
function AtAGlance(g: { collected: number; sold: number; events: number; live: number; drafts: number; pending: number; pendingHref?: string }) {
  return (
    <section aria-label="At a glance" className="grid grid-cols-2 gap-3 lg:grid-cols-4">
      <div className="bg-grid-navy relative col-span-2 row-span-2 flex flex-col justify-between gap-6 overflow-hidden rounded-2xl bg-navy p-5 text-white sm:p-6">
        <span className="flex size-10 items-center justify-center rounded-xl bg-white/10">
          <Banknote className="size-5 text-brand-light" aria-hidden />
        </span>
        <div>
          <p className="text-sm text-white/70">Collected</p>
          <p className="font-heading text-3xl font-bold tabular-nums sm:text-4xl">{formatPKR(g.collected)}</p>
          <p className="mt-1 text-sm text-white/70">
            {g.events
              ? `From ${g.events} live or recent event${g.events === 1 ? "" : "s"}, online and paper tickets.`
              : "Nothing live right now. Money from your next event shows up here."}
          </p>
        </div>
      </div>
      <GlanceTile icon={Ticket} label="Tickets sold" value={String(g.sold)} />
      <GlanceTile icon={Hourglass} label="Payments to check" value={String(g.pending)} href={g.pendingHref} alert={g.pending > 0} />
      <GlanceTile icon={Radio} label="Live events" value={String(g.live)} />
      <GlanceTile icon={FilePen} label="Drafts" value={String(g.drafts)} />
    </section>
  );
}

function GlanceTile({ icon: Icon, label, value, href, alert }: { icon: typeof Ticket; label: string; value: string; href?: string; alert?: boolean }) {
  const body = (
    <div className={cn("flex h-full flex-col gap-3 rounded-2xl p-4 ring-1", alert ? "bg-red-50 ring-red-200" : "bg-white ring-navy/[0.08]")}>
      <span className={cn("flex size-8 items-center justify-center rounded-lg", alert ? "bg-red-600 text-white" : "bg-secondary text-navy")}>
        <Icon className="size-4" aria-hidden />
      </span>
      <div>
        <p className={cn("font-heading text-2xl font-bold tabular-nums", alert ? "text-red-700" : "text-navy")}>{value}</p>
        <p className="text-xs font-medium text-muted-foreground">{label}</p>
      </div>
    </div>
  );
  return href ? (
    <Link href={href} className="block rounded-2xl hover:opacity-90">
      {body}
    </Link>
  ) : (
    body
  );
}

/** First-time help: the three steps to selling tickets (hidden once an event has gone live). */
function HowItWorks({ hasEvent, submitted, base }: { hasEvent: boolean; submitted: boolean; base: string }) {
  const steps = [
    { title: "Create your event", body: "Name, date, venue and poster.", done: hasEvent },
    { title: "Add tickets and send it to TickLO", body: "Set prices and where students send money. We check it, usually within a day.", done: submitted },
    { title: "Share the link and check payments", body: "Students pay you directly. You approve each payment and they get their ticket.", done: false },
  ];
  const current = steps.findIndex((s) => !s.done);
  return (
    <section className="rounded-2xl bg-white p-5 shadow-card ring-1 ring-navy/[0.06]" aria-label="How TickLO works">
      <div className="mb-4 flex flex-wrap items-center justify-between gap-2">
        <p className="flex items-center gap-2 font-heading text-lg font-bold text-navy">
          <Info className="size-5 text-brand-strong" aria-hidden /> How TickLO works
        </p>
        {hasEvent ? null : (
          <Button asChild variant="brand" size="sm">
            <Link href={`${base}/events/new`}>Start step 1</Link>
          </Button>
        )}
      </div>
      <ol className="grid gap-3 sm:grid-cols-3">
        {steps.map((s, i) => (
          <li key={s.title} className={cn("flex gap-3 rounded-xl p-3", i === current ? "bg-brand-soft ring-1 ring-brand/30" : "bg-secondary/60")}>
            {s.done ? (
              <CheckCircle2 className="size-6 shrink-0 text-brand-strong" aria-hidden />
            ) : (
              <span className={cn("flex size-6 shrink-0 items-center justify-center rounded-full text-xs font-bold", i === current ? "bg-brand-strong text-white" : "bg-white text-navy")}>
                {i + 1}
              </span>
            )}
            <span className="grid gap-0.5">
              <span className="text-sm font-semibold text-navy">{s.title}</span>
              <span className="text-xs text-muted-foreground">{s.body}</span>
            </span>
          </li>
        ))}
      </ol>
    </section>
  );
}

const TASK_TONES: Record<DashboardTask["tone"], { icon: typeof Circle; color: string }> = {
  urgent: { icon: AlertCircle, color: "text-red-600" },
  todo: { icon: Circle, color: "text-brand-strong" },
  info: { icon: Info, color: "text-blue-600" },
};

function TodoList({ tasks }: { tasks: DashboardTask[] }) {
  return (
    <section className="rounded-2xl bg-white p-4 shadow-card ring-1 ring-navy/[0.06] sm:p-5" aria-label="Your to-do list">
      <p className="mb-3 flex items-center gap-2 font-heading text-lg font-bold text-navy">
        <ListTodo className="size-5 text-brand-strong" aria-hidden /> Your to-do list
        <span className="rounded-full bg-secondary px-2 text-sm font-semibold text-navy tabular-nums">{tasks.length}</span>
      </p>
      <ul className="grid gap-2">
        {tasks.map((t) => {
          const { icon: Icon, color } = TASK_TONES[t.tone];
          return (
            <li key={t.key}>
              <Link href={t.href} className="flex items-center gap-3 rounded-xl bg-secondary/50 p-3 hover:bg-secondary">
                <Icon className={cn("size-5 shrink-0", color)} aria-hidden />
                <span className="min-w-0 flex-1">
                  <span className="block text-sm font-semibold text-navy">{t.title}</span>
                  <span className="block truncate text-xs text-muted-foreground">{t.detail}</span>
                </span>
                <span className="hidden shrink-0 text-sm font-semibold text-brand-strong sm:inline">{t.action}</span>
                <ChevronRight className="size-4 shrink-0 text-muted-foreground" aria-hidden />
              </Link>
            </li>
          );
        })}
      </ul>
    </section>
  );
}

function EventSection({
  title,
  hint,
  empty,
  items,
  render,
}: {
  title: string;
  hint?: string;
  empty?: string;
  items: OrgNavEvent[];
  render: (e: OrgNavEvent) => React.ReactNode;
}) {
  return (
    <section className="grid gap-3" aria-label={title}>
      <div>
        <h3 className="text-sm font-semibold tracking-wide text-muted-foreground uppercase">
          {title} <span className="tabular-nums">({items.length})</span>
        </h3>
        {hint ? <p className="text-sm text-muted-foreground">{hint}</p> : null}
      </div>
      {items.length ? <ul className="grid gap-3">{items.map(render)}</ul> : <p className="text-sm text-muted-foreground">{empty}</p>}
    </section>
  );
}

function EventRow({ e, href, sold, counts, now }: { e: OrgNavEvent; href: string; sold: number; counts: Counts; now: number }) {
  const ended = new Date(e.ends_at).getTime() < now;
  const festival = e.format === "festival";
  const competitionEvent = e.format === "competition";
  return (
    <li>
      <Link
        href={href}
        className="flex flex-col gap-2 rounded-2xl bg-white p-4 shadow-card ring-1 ring-navy/[0.06] hover:bg-secondary/50 sm:flex-row sm:items-center sm:justify-between"
      >
        <div className="min-w-0">
          <div className="flex flex-wrap items-center gap-2">
            <span className="font-semibold text-navy">{e.name}</span>
            {festival ? <Pill tone="success">🎪 Festival</Pill> : competitionEvent ? <Pill tone="success">🏆 Competition</Pill> : null}
            {ended && e.status === "published" ? <Pill>Ended</Pill> : <StatusBadge status={e.status} />}
            {e.visibility === "link_only" ? <Pill tone="info">Hidden: link only</Pill> : null}
          </div>
          <p className="text-sm text-muted-foreground">{festival ? formatEventRange(e.starts_at, e.ends_at) : `${formatDate(e.starts_at)} · ${formatTime(e.starts_at)}`}</p>
          {festival || competitionEvent ? (
            <p className="mt-1 flex flex-wrap items-center gap-2 text-sm">
              {festival ? (
                counts.all ? (
                  <span className="text-slate-700">
                    {counts.all} {counts.all === 1 ? "session" : "sessions"}
                    {counts.competitions ? ` · ${counts.competitions} ${counts.competitions === 1 ? "competition" : "competitions"}` : ""}
                  </span>
                ) : (
                  <Pill tone="warning">No sessions yet: add workshops, competitions, nights</Pill>
                )
              ) : counts.competitions ? (
                <span className="text-slate-700">
                  {counts.competitions} {counts.competitions === 1 ? "competition" : "competitions"}
                </span>
              ) : (
                <Pill tone="warning">Competition not set up yet</Pill>
              )}
            </p>
          ) : null}
        </div>
        <div className="flex items-center gap-3 text-sm">
          {e.pending ? <Pill tone="danger">{e.pending} to check</Pill> : null}
          <span className="text-slate-700 tabular-nums">{festival ? `${sold} tickets sold` : `${sold}/${e.capacity} tickets sold`}</span>
          <ChevronRight className="size-4 text-muted-foreground" aria-hidden />
        </div>
      </Link>
    </li>
  );
}
