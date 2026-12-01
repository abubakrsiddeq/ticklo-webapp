import Link from "next/link";
import { AlertCircle, CalendarPlus, CheckCircle2, ChevronRight, Circle, Info, ListTodo } from "lucide-react";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { Button } from "@/components/ui/button";
import { EmptyState } from "@/components/empty-state";
import { StatusBadge, Pill } from "@/components/status-badge";
import { requireOrgStaff } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { formatDate, formatEventRange, formatTime } from "@/lib/format";
import { dashboardTasks, splitEvents, type DashboardTask, type EventSetupCounts } from "@/lib/org-nav";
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
  const { org } = await requireOrgStaff(society, `/org/${society}`);
  const supabase = await createClient();
  const { events } = await getOrgNavData(org.id);
  const ids = events.map((e) => e.id);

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

  const now = serverNow();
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
  const row = (e: OrgNavEvent) => (
    <EventRow key={e.id} e={e} href={`${base}/events/${e.slug}`} sold={soldByEvent.get(e.id) ?? 0} counts={sessionsByEvent.get(e.id) ?? { all: 0, competitions: 0 }} now={now} />
  );

  return (
    <div className="grid gap-6">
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
