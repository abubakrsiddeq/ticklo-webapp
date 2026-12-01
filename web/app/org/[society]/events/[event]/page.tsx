import type { Metadata } from "next";
import { Suspense } from "react";
import Link from "next/link";
import QRCode from "qrcode";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { CopyButton } from "@/components/copy-button";
import { ActionButton } from "@/components/action-button";
import { requireOrgEvent } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { absoluteUrl, eventPath } from "@/lib/site";
import { serverNow } from "@/lib/time";
import { formatDate, formatShortDateTime } from "@/lib/format";
import { asEventFormat, kindEmoji } from "@/lib/sessions";
import { eventStage } from "@/lib/org-nav";
import { getSetupSteps } from "@/lib/queries/setup";
import { SetupChecklist } from "@/components/sessions/setup-checklist";
import { submitEvent } from "@/app/org/_actions/events";
import { NextStep } from "./next-step";
import { LiveStats, type EventStats } from "./live-stats";
import { ScannersCard } from "./scanners";
import { EventDayCard, type EventDayLink } from "./event-day-card";
import { CancelEventButton } from "./cancel-event";
import { ShareEventButton } from "./share-event";

export const metadata: Metadata = { title: "Event dashboard" };

export default async function EventDashboardPage({ params }: { params: Promise<{ society: string; event: string }> }) {
  const { society, event: eventSlug } = await params;
  const { org, event, isOwner } = await requireOrgEvent(society, eventSlug, `/org/${society}/events/${eventSlug}`);
  const supabase = await createClient();
  const [{ data: stats }, { data: team }, { data: staff }, { data: sessionStats }, { data: hasPrinted }] = await Promise.all([
    supabase.rpc("event_stats", { p_event_id: event.id }),
    supabase.rpc("org_team", { p_org_id: org.id }),
    supabase.from("event_staff").select("user_id, expires_at, session_ids").eq("event_id", event.id),
    supabase.rpc("session_stats", { p_event_id: event.id }),
    supabase.rpc("event_has_printed", { p_event_id: event.id }),
  ]);
  const sessions = sessionStats ?? [];
  const names = new Map((team ?? []).map((t) => [t.user_id, t.full_name ?? t.email ?? "Team member"]));
  const base = `/org/${org.slug}/events/${event.slug}`;
  const publicUrl = absoluteUrl(eventPath(org.slug, event.slug));
  const live = event.status === "published";
  const scanWindowOpen = live && serverNow() <= new Date(event.ends_at).getTime() + 6 * 3600 * 1000;
  // D-086: gate and desk links with QR codes for the Event day card
  const dayLink = async (path: string): Promise<EventDayLink> => {
    const url = absoluteUrl(path);
    const qr = await QRCode.toDataURL(url, { margin: 1, width: 240, errorCorrectionLevel: "M", color: { dark: "#0B1F3A", light: "#FFFFFF" } });
    return { url, qr };
  };
  const showEventDay = scanWindowOpen; // published, until gate access ends 6 h after the event
  const [gateLink, deskLink] = showEventDay ? await Promise.all([dayLink(`/scan/${event.id}`), hasPrinted ? dayLink(`/sell/${event.id}`) : null]) : [null, null];
  // D-096: the overview shows what matters at this stage of the event, with one clear next step on top
  const stage = eventStage(event, serverNow());
  const steps = stage === "setup" || stage === "review" ? await getSetupSteps(event, base) : null;
  const startPassed = new Date(event.starts_at).getTime() <= serverNow();
  const nextSetup = startPassed
    ? { label: "Change the date first", detail: "The start time has passed, so TickLO cannot approve it", href: `${base}/details` }
    : steps?.find((x) => !x.done && !x.optional && x.key !== "submit");
  const eventStats = stats as unknown as EventStats | null;
  const pending = eventStats?.pending_review ?? 0;
  const showStats = stage !== "setup" && stage !== "review" && eventStats;
  const sessionsCard = sessions.length ? (
    <SessionsCard sessions={sessions} scheduleHref={`${base}/schedule`} />
  ) : null;
  const eventDay = gateLink ? <EventDayCard eventName={event.name} base={base} gate={gateLink} desk={deskLink} canOpen={scanWindowOpen} /> : null;
  const paymentsStep =
    pending > 0 ? (
      <NextStep
        tone="urgent"
        icon="hourglass"
        title={`${pending} payment${pending === 1 ? "" : "s"} to check`}
        actions={
          <Button asChild variant="brand">
            <Link href={`${base}/payments`}>Check payments</Link>
          </Button>
        }
      >
        Students sent money and are waiting for their tickets. Look at each screenshot, then approve or reject it.
      </NextStep>
    ) : null;

  return (
    <div className="grid gap-6">
      {stage === "setup" ? (
        <>
          {event.status === "rejected" ? (
            <NextStep tone="danger" icon="stop" eyebrow="Sent back by TickLO" title="Fix this event and send it again">
              <p>
                <b>Reason:</b> {event.review_note?.trim() || "No reason given."}
              </p>
              <p className="mt-1">Make the changes in Setup, then send it for approval again.</p>
            </NextStep>
          ) : null}
          {nextSetup ? (
            <NextStep
              icon="rocket"
              title={nextSetup.label}
              actions={
                nextSetup.href ? (
                  <Button asChild variant="brand">
                    <Link href={nextSetup.href}>Do this now</Link>
                  </Button>
                ) : null
              }
            >
              {nextSetup.detail}. Nobody can buy tickets until the event is approved by TickLO.
            </NextStep>
          ) : (
            <NextStep
              icon="rocket"
              title="All set! Send it to TickLO"
              actions={
                <ActionButton variant="brand" action={submitEvent.bind(null, org.slug, event.id)}>
                  Send for approval
                </ActionButton>
              }
            >
              TickLO checks every event before it goes live, usually within a day. We email you when it is live.
            </NextStep>
          )}
          {steps ? <SetupChecklist steps={steps} format={asEventFormat(event.format)} /> : null}
        </>
      ) : null}

      {stage === "review" ? (
        <>
          <NextStep
            tone="info"
            icon="clock"
            eyebrow="Waiting"
            title="TickLO is checking your event"
            actions={
              <Button asChild variant="outline">
                <Link href={`/e/${org.slug}/${event.slug}`}>Preview page</Link>
              </Button>
            }
          >
            This usually takes less than a day. We email you as soon as it is live. You can still change details and tickets while you wait.
          </NextStep>
          {steps ? <SetupChecklist steps={steps} format={asEventFormat(event.format)} /> : null}
        </>
      ) : null}

      {stage === "selling" ? (
        <>
          {paymentsStep ?? (
            <NextStep
              icon="share"
              title="Share your event to sell more tickets"
              actions={
                <Suspense fallback={null}>
                  <ShareEventButton orgSlug={org.slug} eventSlug={event.slug} size="default" />
                </Suspense>
              }
            >
              Send the link to your WhatsApp groups and post it on Instagram. Payments to check show up here.
            </NextStep>
          )}
          {showStats ? <LiveStats eventId={event.id} initial={eventStats} paymentsHref={`${base}/payments`} showCapacity={event.format !== "festival"} /> : null}
          {sessionsCard}
        </>
      ) : null}

      {stage === "event_day" ? (
        <>
          {eventDay ?? (
            <NextStep icon="flag" eyebrow="Event day" title="Your event is about to start">
              Add your gate volunteers below. They let guests in with the gate link on their phone.
            </NextStep>
          )}
          {paymentsStep}
          {showStats ? <LiveStats eventId={event.id} initial={eventStats} paymentsHref={`${base}/payments`} showCapacity={event.format !== "festival"} /> : null}
          {sessionsCard}
        </>
      ) : null}

      {stage === "ended" ? (
        <>
          <NextStep
            tone="info"
            icon="done"
            eyebrow="Event is over"
            title="See how it went"
            actions={
              <Button asChild variant="brand">
                <Link href={`${base}/report`}>Open report</Link>
              </Button>
            }
          >
            Money collected, tickets sold and check-ins. Download the report for your society&apos;s records.
          </NextStep>
          {paymentsStep}
          {showStats ? <LiveStats eventId={event.id} initial={eventStats} paymentsHref={`${base}/payments`} showCapacity={event.format !== "festival"} /> : null}
          {sessionsCard}
          {eventDay}
        </>
      ) : null}

      {stage === "cancelled" ? (
        <>
          <NextStep tone="neutral" icon="stop" eyebrow="Cancelled" title={`This event was cancelled${event.cancelled_at ? ` on ${formatDate(event.cancelled_at)}` : ""}`}>
            {event.cancel_reason ? (
              <p>
                <b>Reason:</b> {event.cancel_reason}
              </p>
            ) : null}
            <p className="mt-1">Ticket holders were emailed. Return their money from your payment accounts; see the Report for who paid.</p>
          </NextStep>
          {showStats ? <LiveStats eventId={event.id} initial={eventStats} paymentsHref={`${base}/payments`} showCapacity={event.format !== "festival"} /> : null}
        </>
      ) : null}

      {stage === "selling" && eventDay ? eventDay : null}

      {stage === "selling" || stage === "event_day" || stage === "review" ? (
      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader>
            <CardTitle>Share</CardTitle>
            <CardDescription>
              {live
                ? event.visibility === "link_only"
                  ? "Link-only event: only people with this link can find it."
                  : "Send the link with a ready message, or print the QR code."
                : "The link works once TickLO approves the event."}
            </CardDescription>
          </CardHeader>
          <CardContent className="grid gap-3">
            <div className="flex items-center gap-2">
              <code className="min-w-0 flex-1 truncate rounded-lg bg-secondary px-3 py-2.5 text-sm">{publicUrl}</code>
              <CopyButton value={publicUrl} label="Event link" />
            </div>
            {/* D-091: same request as the header button, so getEventPage is reused */}
            <Suspense fallback={null}>
              <ShareEventButton orgSlug={org.slug} eventSlug={event.slug} size="default" className="w-full sm:w-auto sm:justify-self-start" />
            </Suspense>
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Gate volunteers</CardTitle>
            <CardDescription>People who let guests in at the gate. They open the gate link above with their phone.</CardDescription>
          </CardHeader>
          <CardContent className="grid gap-4">
            {event.status !== "cancelled" ? (
              <ScannersCard
                orgSlug={org.slug}
                eventId={event.id}
                team={(team ?? []).map((t) => ({ user_id: t.user_id, name: t.full_name ?? t.email ?? "Team member", role: t.role }))}
                assigned={(staff ?? []).map((s) => ({ user_id: s.user_id, name: names.get(s.user_id) ?? "Team member", expires_at: s.expires_at, session_ids: s.session_ids }))}
                sessions={sessions.map((x) => ({ id: x.session_id, name: x.name }))}
              />
            ) : null}
          </CardContent>
        </Card>
      </div>
      ) : null}

      {live ? (
        <div className="flex flex-wrap items-center gap-2 border-t pt-6">
          {isOwner ? (
            <CancelEventButton orgSlug={org.slug} eventId={event.id} ticketCount={(stats as unknown as EventStats | null)?.total_tickets ?? 0} />
          ) : (
            <p className="text-sm text-muted-foreground">Need to cancel this event? Only the society owner can do that.</p>
          )}
        </div>
      ) : null}
    </div>
  );
}

interface SessionStatRow {
  session_id: string;
  name: string;
  kind: string;
  starts_at: string;
  tickets: number;
  teams_paid: number;
  teams_pending: number;
  capacity: number | null;
  taken: number;
  checked_in: number;
}

function SessionsCard({ sessions, scheduleHref }: { sessions: SessionStatRow[]; scheduleHref: string }) {
  return (
    <Card>
      <CardHeader>
        <div className="flex flex-wrap items-start justify-between gap-2">
          <div>
            <CardTitle>Sessions</CardTitle>
            <CardDescription>Tickets, seats and check-ins for each session.</CardDescription>
          </div>
          <Button asChild variant="outline" size="sm">
            <Link href={scheduleHref}>Schedule</Link>
          </Button>
        </div>
      </CardHeader>
      <CardContent className="overflow-x-auto">
        <table className="w-full min-w-[520px] text-sm">
          <thead className="text-left text-muted-foreground">
            <tr>
              <th className="py-2 pr-3 font-medium">Session</th>
              <th className="py-2 pr-3 text-right font-medium">Tickets / teams</th>
              <th className="py-2 pr-3 text-right font-medium">Seats</th>
              <th className="py-2 text-right font-medium">Checked in</th>
            </tr>
          </thead>
          <tbody className="divide-y">
            {sessions.map((x) => (
              <tr key={x.session_id}>
                <td className="py-2 pr-3">
                  <Link href={`/manage/${x.session_id}`} className="font-medium text-navy hover:underline">
                    {kindEmoji(x.kind)} {x.name}
                  </Link>
                  <div className="text-xs text-muted-foreground">{formatShortDateTime(x.starts_at)}</div>
                </td>
                <td className="py-2 pr-3 text-right tabular-nums">
                  {x.kind === "competition" ? `${x.teams_paid} teams${x.teams_pending ? ` (+${x.teams_pending} waiting)` : ""}` : x.tickets}
                </td>
                <td className="py-2 pr-3 text-right tabular-nums">{x.capacity ? `${x.taken}/${x.capacity}` : "-"}</td>
                <td className="py-2 text-right tabular-nums">{x.checked_in}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </CardContent>
    </Card>
  );
}
