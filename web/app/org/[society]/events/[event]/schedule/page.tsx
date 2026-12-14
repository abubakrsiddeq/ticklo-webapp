import type { Metadata } from "next";
import Link from "next/link";
import { CalendarRange, ChevronRight, Clock, DoorOpen, MapPin, SquareArrowOutUpRight, Users } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Pill } from "@/components/status-badge";
import { requireOrgEvent } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { formatPKR, formatTime, toPKTInputValue } from "@/lib/format";
import { asQuestions, groupByDay, kindEmoji, kindLabel, teamSizeLabel, competitionFeeText } from "@/lib/sessions";
import { DeleteSessionButton, SessionDialog, SessionManagers, type SessionValue } from "@/components/sessions/session-forms";
import { Alert, AlertDescription } from "@/components/ui/alert";
import { SetupChecklist } from "@/components/sessions/setup-checklist";
import { getSetupSteps } from "@/lib/queries/setup";
import { asEventFormat } from "@/lib/sessions";
import { getEditorTicketTypes } from "@/lib/queries/ticket-types";
import { ActionButton } from "@/components/action-button";
import { moveSessionToEvent } from "@/app/org/_actions/sessions";
import { sessionTickets, ticketsTabLabel, type EditorTicketType } from "@/lib/ticket-groups";
import { optimizedImageUrl } from "@/lib/images";

const asSessionTicket = (t: EditorTicketType) => ({
  id: t.id,
  name: t.name,
  price_paisa: t.price_paisa,
  quantity: t.quantity,
  early_price_paisa: t.early_price_paisa,
  early_until: t.early_until,
  booked: t.booked,
  taken: t.taken,
});

export const metadata: Metadata = { title: "Schedule" };

/** D-044 (FES-01, FES-08, FES-12, FES-14): the festival's sessions, seats, managers. */
export default async function SchedulePage({
  params,
  searchParams,
}: {
  params: Promise<{ society: string; event: string }>;
  searchParams: Promise<Record<string, string | undefined>>;
}) {
  const { society, event: eventSlug } = await params;
  const sp = await searchParams;
  const { org, event } = await requireOrgEvent(society, eventSlug, `/org/${society}/events/${eventSlug}/schedule`);
  const supabase = await createClient();
  const [{ data: sessions }, { data: stats }, { data: managers }, { data: team }, { data: otherComps }, { data: regs }, { data: styles }] = await Promise.all([
    supabase.rpc("event_schedule", { p_event_id: event.id }),
    supabase.rpc("session_stats", { p_event_id: event.id }),
    supabase.from("session_managers").select("session_id, user_id, event_sessions!inner ( event_id )").eq("event_sessions.event_id", event.id),
    supabase.rpc("org_team", { p_org_id: org.id }),
    // D-068: forms of this society's other competitions (to copy) and who already registered (locks the form)
    supabase
      .from("event_sessions")
      .select("id, name, form, events!inner ( name, org_id )")
      .eq("kind", "competition")
      .eq("events.org_id", org.id)
      .order("created_at", { ascending: false })
      .limit(30),
    supabase.from("team_registrations").select("session_id").eq("event_id", event.id).in("status", ["pending", "approved"]),
    // D-081: what kind of night / event each session is
    supabase.from("event_sessions").select("id, style").eq("event_id", event.id),
  ]);
  const styleOf = new Map((styles ?? []).map((x) => [x.id, x.style]));
  // D-071: people waiting for full competitions (a sign to add places)
  const { data: waitCounts } = await supabase.rpc("event_waitlist_counts", { p_event_id: event.id });
  const waitingFor = new Map((waitCounts ?? []).filter((w) => w.session_id).map((w) => [w.session_id as string, w.waiting + w.offered]));
  // D-070 / D-087: how people get into each session (own ticket or a pass)
  const types = await getEditorTicketTypes(supabase, event.id, new Map((sessions ?? []).map((x) => [x.id, x.name])));
  const passTypes = types.filter((t) => t.all_sessions && !t.registration_for);
  const passNames = passTypes.map((t) => t.name);
  const ticketsHref = `/org/${org.slug}/events/${event.slug}/edit`;
  const tabName = ticketsTabLabel(event.format);
  const registeredSessions = new Set((regs ?? []).map((r) => r.session_id));
  const formSourcesFor = (exceptId: string | null) =>
    (otherComps ?? [])
      .filter((x) => x.id !== exceptId && Array.isArray((x.form as { member?: unknown[] } | null)?.member) && ((x.form as { member: unknown[] }).member.length > 0))
      .map((x) => ({ id: x.id, label: `${x.name} – ${x.events.name}`, form: x.form }));
  const list = sessions ?? [];
  const statOf = new Map((stats ?? []).map((s) => [s.session_id, s]));
  const teamOptions = (team ?? []).map((m) => ({ user_id: m.user_id, name: m.full_name || m.email || "Team member" }));
  const names = new Map(teamOptions.map((t) => [t.user_id, t.name]));
  const editable = event.status !== "cancelled";
  const defaultStart = toPKTInputValue(event.starts_at);
  const format = asEventFormat(event.format);
  const steps = event.status === "published" || event.status === "cancelled" ? null : await getSetupSteps(event, `/org/${org.slug}/events/${event.slug}`);
  const isCompetition = format === "competition";

  return (
    <div className="grid gap-6">
      {steps ? <SetupChecklist steps={steps} format={format} /> : null}
      {sp.moved ? (
        <Alert>
          <AlertDescription>The event is now a session of this festival. Check its time, seats and tickets below.</AlertDescription>
        </Alert>
      ) : null}
      {sp.created ? (
        <Alert>
          <AlertDescription>
            {isCompetition
              ? "Draft created. Set up your competition below: team size, entry fee and how many teams can take part."
              : "Draft created. Now add the sessions – each workshop, competition, night or talk. Set each one's ticket price right in its form."}
          </AlertDescription>
        </Alert>
      ) : null}
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="max-w-2xl">
          <h3 className="font-heading text-lg font-bold text-navy">{isCompetition ? "Competition" : "Schedule"}</h3>
          <p className="text-sm text-muted-foreground">
            {isCompetition ? (
              <>Teams register from the event page, pay the entry fee (or wait for shortlisting) and get one pass per team or per member. You can add more than one competition (e.g. categories).</>
            ) : (
              <>
                Add each workshop, competition, qawwali night or talk as a session. In its form, choose how people get in: a festival pass, its own ticket (with
                the price), or both. Passes and extra prices live on <strong>{tabName}</strong>. Competitions get team registration.
              </>
            )}
          </p>
        </div>
        {editable ? (
          <SessionDialog
            orgSlug={org.slug}
            eventId={event.id}
            defaultStart={defaultStart}
            eventVenue={event.venue}
            defaultKind={isCompetition || sp.add === "competition" ? "competition" : "workshop"}
            defaultOpen={sp.add === "competition" && !list.length}
            addLabel={isCompetition ? "Add competition" : "Add session"}
            formSources={formSourcesFor(null)}
            passNames={passNames}
            ticketsHref={ticketsHref}
          />
        ) : null}
      </div>

      {/* D-070: a pass that opens only one event reads like a ticket for it */}
      {passTypes.length && list.filter((x) => x.pass_access && x.kind !== "competition").length === 1 ? (
        <p className="rounded-xl bg-warning-soft p-3 text-sm text-navy">
          Your pass{passTypes.length > 1 ? "es" : ""} ({passTypes.map((t) => t.name).join(", ")}) include only one event:{" "}
          <strong>{list.find((x) => x.pass_access && x.kind !== "competition")?.name}</strong>. Consider naming it after that event (e.g. &quot;
          {list.find((x) => x.pass_access && x.kind !== "competition")?.name} ticket&quot;), or include more events in passes.
        </p>
      ) : null}

      {list.length ? (
        groupByDay(list).map((day) => (
          <section key={day.day} className="grid gap-3">
            <h4 className="flex items-center gap-2 font-semibold text-navy">
              <CalendarRange className="size-4 text-brand-strong" aria-hidden /> {day.label}
            </h4>
            <div className="grid gap-3">
              {day.sessions.map((s) => {
                const st = statOf.get(s.id);
                const competition = s.kind === "competition";
                const tix = sessionTickets(s.id, types);
                const inPasses = s.pass_access && passTypes.length > 0;
                const noWayIn = !competition && !tix.all.length && !inPasses;
                const value: SessionValue = {
                  id: s.id,
                  name: s.name,
                  kind: s.kind,
                  description: s.description,
                  venue: s.venue,
                  starts_at: s.starts_at,
                  ends_at: s.ends_at,
                  capacity: s.capacity,
                  pass_access: s.pass_access,
                  questions: asQuestions(s.questions),
                  team_min: s.team_min,
                  team_max: s.team_max,
                  member_required: s.member_required,
                  attendee_names: s.attendee_names,
                  attendee_university: s.attendee_university,
                  poster_url: s.poster_url,
                  form: s.form,
                  listed: s.listed,
                  style: styleOf.get(s.id) ?? null,
                  early_fee_paisa: s.early_fee_paisa,
                  early_until: s.early_until,
                  fee_mode: s.fee_mode,
                  fee_paisa: s.fee_paisa,
                  needs_approval: s.needs_approval,
                  registration_ends_at: competition ? s.registration_ends_at : null,
                  own_ticket: tix.own ? asSessionTicket(tix.own) : null,
                  other_tickets: tix.own ? [] : tix.all.map(asSessionTicket),
                };
                const dialogProps = {
                  orgSlug: org.slug,
                  eventId: event.id,
                  session: value,
                  defaultStart,
                  eventVenue: event.venue,
                  formSources: formSourcesFor(s.id),
                  formLocked: competition ? registeredSessions.has(s.id) : (statOf.get(s.id)?.taken ?? 0) > 0,
                  passNames,
                  ticketsHref,
                };
                const mine = (managers ?? []).filter((m) => m.session_id === s.id).map((m) => ({ user_id: m.user_id, name: names.get(m.user_id) ?? "Team member" }));
                return (
                  <article key={s.id} className="grid gap-3 rounded-2xl bg-white p-4 shadow-card ring-1 ring-navy/[0.06] md:grid-cols-[1fr_auto]">
                    <div className="grid gap-2">
                      <div className="flex flex-wrap items-center gap-2">
                        {s.poster_url ? (
                          // eslint-disable-next-line @next/next/no-img-element
                          <img src={optimizedImageUrl(s.poster_url, 256)} alt="" className="h-12 w-10 rounded-md object-cover ring-1 ring-border" />
                        ) : (
                          <span className="text-lg" aria-hidden>
                            {kindEmoji(s.kind)}
                          </span>
                        )}
                        <p className="font-semibold text-navy">{s.name}</p>
                        {/* D-066 */}
                        {s.poster_url ? null : <Pill tone="warning">Poster missing</Pill>}
                        {noWayIn ? <Pill tone="danger">No way in yet</Pill> : null}
                        {s.listed ? <Pill tone="info">On Events page</Pill> : null}
                        {waitingFor.get(s.id) ? <Pill tone="warning">🔔 {waitingFor.get(s.id)} on the waitlist</Pill> : null}
                        <a href={`/e/${org.slug}/${event.slug}/s/${s.slug}`} target="_blank" rel="noopener noreferrer" className="text-xs font-medium text-brand-strong hover:underline">
                          Open page ↗
                        </a>
                        <Pill tone="neutral">{kindLabel(s.kind)}</Pill>
                        {competition && s.needs_approval ? <Pill tone="info">Shortlisting</Pill> : null}
                        {Array.isArray(s.results) && s.results.length ? <Pill tone="warning">Results published</Pill> : null}
                      </div>
                      <p className="flex flex-wrap gap-x-4 gap-y-1 text-sm text-muted-foreground">
                        <span className="flex items-center gap-1">
                          <Clock className="size-3.5" aria-hidden /> {formatTime(s.starts_at)}–{formatTime(s.ends_at)}
                        </span>
                        <span className="flex items-center gap-1">
                          <MapPin className="size-3.5" aria-hidden /> {s.venue ?? event.venue}
                        </span>
                        {competition ? (
                          <span className="flex items-center gap-1">
                            <Users className="size-3.5" aria-hidden /> {teamSizeLabel(s.team_min, s.team_max)} · {competitionFeeText(s, Date.now())}
                          </span>
                        ) : null}
                      </p>
                      {/* D-087: how people get in, with the ticket right here */}
                      {competition ? null : (
                        <div
                          className={`flex flex-wrap items-center gap-x-3 gap-y-2 rounded-xl px-3 py-2 text-sm ${noWayIn ? "bg-danger-soft ring-1 ring-destructive/30" : "bg-brand-soft/50"}`}
                        >
                          <span className="flex items-center gap-1 font-medium text-navy">
                            <DoorOpen className="size-4 text-brand-strong" aria-hidden /> Way in:
                          </span>
                          {tix.all.map((t) => (
                            <span key={t.id} className="text-navy">
                              🎫 <strong>{t.name}</strong> · {formatPKR(t.price_paisa, { freeLabel: "Free" })} · {t.taken} sold
                            </span>
                          ))}
                          {s.pass_access ? (
                            passTypes.length ? (
                              <span className="text-navy">🎟 {passNames.join(", ")}</span>
                            ) : (
                              <span className="text-navy">
                                🎟 Included in passes, but no pass yet ·{" "}
                                <Link href={`${ticketsHref}?new=pass#tickets`} className="font-medium text-brand-strong underline">
                                  Create a pass
                                </Link>
                              </span>
                            )
                          ) : null}
                          {noWayIn ? <span className="font-medium text-destructive">Nobody can get in yet</span> : null}
                          {editable ? (
                            <span className="ml-auto flex gap-2">
                              {tix.own ? (
                                <SessionDialog {...dialogProps} trigger="edit-ticket" defaultOpen={sp.ticket === s.id} />
                              ) : tix.all.length ? (
                                <Link href={`${ticketsHref}#tickets`} className="text-xs font-medium text-brand-strong underline">
                                  Change tickets
                                </Link>
                              ) : (
                                <SessionDialog {...dialogProps} trigger="add-ticket" startWithTicket defaultOpen={sp.ticket === s.id} />
                              )}
                            </span>
                          ) : null}
                        </div>
                      )}
                      <div className="flex flex-wrap gap-2 text-sm">
                        {competition ? (
                          <>
                            <span className="rounded-lg bg-secondary px-2 py-1">
                              Teams: <strong>{st?.teams_paid ?? 0}</strong> paid · {st?.taken ?? 0}/{s.capacity} places held
                            </span>
                            {st?.teams_pending ? <span className="rounded-lg bg-warning-soft px-2 py-1">{st.teams_pending} waiting for you</span> : null}
                          </>
                        ) : (
                          <span className="rounded-lg bg-secondary px-2 py-1">
                            Tickets: <strong>{st?.tickets ?? 0}</strong>
                            {s.capacity ? ` · ${st?.taken ?? 0}/${s.capacity} seats taken` : ""}
                          </span>
                        )}
                        <span className="rounded-lg bg-brand-soft px-2 py-1">Checked in: {st?.checked_in ?? 0}</span>
                        {asQuestions(s.questions).length ? <span className="rounded-lg bg-secondary px-2 py-1">{asQuestions(s.questions).length} questions</span> : null}
                      </div>
                      <div>
                        <p className="mb-1 text-xs font-medium text-muted-foreground">Session managers</p>
                        {editable ? (
                          <SessionManagers orgSlug={org.slug} sessionId={s.id} managers={mine} team={teamOptions} />
                        ) : (
                          <p className="text-sm">{mine.map((m) => m.name).join(", ") || "-"}</p>
                        )}
                      </div>
                    </div>
                    <div className="flex items-start gap-1 md:flex-col md:items-end">
                      <Button asChild size="sm" variant="outline">
                        <Link href={`/manage/${s.id}`}>
                          {competition ? "Teams & results" : "Attendees"} <ChevronRight />
                        </Link>
                      </Button>
                      {editable ? (
                        <div className="flex">
                          <SessionDialog {...dialogProps} />
                          {/* D-128: take a session out of the festival as its own event */}
                          {format === "festival" ? (
                            <ActionButton
                              size="icon-sm"
                              variant="ghost"
                              aria-label={`Make ${s.name} its own event`}
                              title="Make it its own event"
                              action={moveSessionToEvent.bind(null, org.slug, s.id)}
                              confirm={{
                                title: `Make "${s.name}" its own event?`,
                                description:
                                  s.kind === "competition"
                                    ? "It leaves this festival and becomes a separate competition event (draft), with its registration form, entry fee and managers. Only possible before any team registers. Send the new event for review to publish it."
                                    : "It leaves this festival and becomes a separate event with its own tickets and ticket form. Printed tickets for it go along: the same paper and QR keep working at the gate, and their sellers and the cash handed in for them move too (the paper still shows the festival's name). Not possible once it has online bookings, sold festival passes that include it, or check-ins. A new event is a draft to send for review, unless its printed tickets are already out: then it stays live.",
                                confirmLabel: "Make it an event",
                              }}
                            >
                              <SquareArrowOutUpRight className="text-brand-strong" />
                            </ActionButton>
                          ) : null}
                          <DeleteSessionButton orgSlug={org.slug} sessionId={s.id} name={s.name} />
                        </div>
                      ) : null}
                    </div>
                  </article>
                );
              })}
            </div>
          </section>
        ))
      ) : (
        <div className="flex flex-col items-center gap-2 rounded-2xl bg-white p-8 text-center shadow-card">
          <CalendarRange className="size-10 text-brand-strong" aria-hidden />
          <p className="max-w-md text-sm text-muted-foreground">
            {isCompetition
              ? "No competition yet. Click “Add competition” to set the team size, entry fee and number of teams."
              : "No sessions yet. Add the first workshop, competition, night or talk."}
          </p>
        </div>
      )}
    </div>
  );
}
