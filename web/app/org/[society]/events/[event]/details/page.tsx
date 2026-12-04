import type { Metadata } from "next";
import Link from "next/link";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { ActionButton } from "@/components/action-button";
import { requireOrgEvent } from "@/lib/auth";
import { ticketFieldsOf } from "@/lib/registration-form";
import { createClient } from "@/lib/supabase/server";
import { formatEventRange, toPKTInputValue } from "@/lib/format";
import { duplicateEvent, updateEvent } from "@/app/org/_actions/events";
import { asEventFormat } from "@/lib/sessions";
import { getSetupSteps } from "@/lib/queries/setup";
import { SetupChecklist } from "@/components/sessions/setup-checklist";
import { ticketsTabLabel } from "@/lib/ticket-groups";
import { EventForm } from "../../event-form";
import { MoveToFestivalButton } from "../move-to-festival";

export const metadata: Metadata = { title: "Event details" };

/** D-087: name, dates, venue, poster – its own tab, so the tickets tab is only about tickets. */
export default async function EventDetailsPage({
  params,
  searchParams,
}: {
  params: Promise<{ society: string; event: string }>;
  searchParams: Promise<Record<string, string | undefined>>;
}) {
  const { society, event: eventSlug } = await params;
  const sp = await searchParams;
  const { org, event } = await requireOrgEvent(society, eventSlug, `/org/${society}/events/${eventSlug}/details`);
  const supabase = await createClient();
  // D-069: the ticket form is locked once tickets were booked (not team entries)
  const { count: bookedOrders } = await supabase
    .from("orders")
    .select("id", { count: "exact", head: true })
    .eq("event_id", event.id)
    .in("status", ["approved", "under_review", "awaiting_payment"]);
  const base = `/org/${org.slug}/events/${event.slug}`;
  const editable = event.status !== "cancelled";
  // D-128: festivals of this society this event could move into (only before anyone books)
  const canMove = editable && event.format !== "festival" && (bookedOrders ?? 0) === 0;
  const [{ data: festivals }, { count: sessionCount }] = canMove
    ? await Promise.all([
        supabase
          .from("events")
          .select("id, name, starts_at, ends_at")
          .eq("org_id", org.id)
          .eq("format", "festival")
          .neq("status", "cancelled")
          .gte("ends_at", new Date().toISOString())
          .order("starts_at"),
        supabase.from("event_sessions").select("id", { count: "exact", head: true }).eq("event_id", event.id),
      ])
    : [{ data: null }, { count: 0 }];
  // D-096: the same setup steps on every Setup page
  const steps = event.status === "published" || event.status === "cancelled" ? null : await getSetupSteps(event, base);

  return (
    <div className="grid gap-6">
      {steps ? <SetupChecklist steps={steps} format={asEventFormat(event.format)} /> : null}
      {sp.moved ? (
        <Alert>
          <AlertTitle>Now its own event</AlertTitle>
          {event.status === "published" ? (
            <AlertDescription>
              The session left the festival and is this event now. It is live already because its printed tickets are out: the same paper works
              at the gate. Check the details, tickets and printed ticket sales.
            </AlertDescription>
          ) : (
            <AlertDescription>
              The session left the festival and is this draft event now. Check the details and tickets, then send it for review on{" "}
              <Link href={`${base}/edit`} className="font-medium underline">
                {ticketsTabLabel(event.format)}
              </Link>
              .
            </AlertDescription>
          )}
        </Alert>
      ) : null}
      {event.status === "rejected" ? (
        <Alert variant="destructive">
          <AlertTitle>Not approved by TickLO</AlertTitle>
          <AlertDescription>
            {event.review_note ?? "No reason given."} Fix the details, then send it again from{" "}
            <Link href={`${base}/edit`} className="font-medium underline">
              {ticketsTabLabel(event.format)}
            </Link>
            .
          </AlertDescription>
        </Alert>
      ) : null}
      {editable ? (
        <Card id="details" className="scroll-mt-28">
          <CardHeader>
            <CardTitle>Event details</CardTitle>
            <CardDescription>Name, dates, venue and poster. Tickets and payment accounts are on the {ticketsTabLabel(event.format)} tab.</CardDescription>
          </CardHeader>
          <CardContent>
            <EventForm
              mode="edit"
              action={updateEvent.bind(null, org.slug, event.id)}
              posterUrl={event.poster_url}
              ticketFields={ticketFieldsOf({ member: event.ticket_form }, { names: event.attendee_names, university: event.attendee_university })}
              ticketFormLocked={(bookedOrders ?? 0) > 0}
              defaults={{
                name: event.name,
                description: event.description ?? "",
                venue: event.venue,
                starts_at: toPKTInputValue(event.starts_at),
                ends_at: toPKTInputValue(event.ends_at),
                capacity: event.format === "festival" ? "" : String(event.capacity),
                visibility: event.visibility,
                attendee_names: (event.attendee_names ?? "off") as "off" | "optional" | "required",
                attendee_university: (event.attendee_university ?? "off") as "off" | "optional" | "required",
                max_tickets_per_order: String(event.max_tickets_per_order),
                format: asEventFormat(event.format),
              }}
            />
          </CardContent>
        </Card>
      ) : (
        <p className="rounded-2xl bg-white p-6 text-sm text-muted-foreground shadow-card">This event is cancelled, so its details can no longer be changed.</p>
      )}

      <div className="flex flex-wrap gap-2">
        <ActionButton variant="outline" action={duplicateEvent.bind(null, org.slug, event.id)}>
          Duplicate event
        </ActionButton>
        {festivals?.length ? (
          <MoveToFestivalButton
            orgSlug={org.slug}
            eventId={event.id}
            eventName={event.name}
            hasSessions={(sessionCount ?? 0) > 0}
            festivals={festivals.filter((f) => f.id !== event.id).map((f) => ({ id: f.id, name: f.name, when: formatEventRange(f.starts_at, f.ends_at) }))}
          />
        ) : null}
      </div>
    </div>
  );
}
