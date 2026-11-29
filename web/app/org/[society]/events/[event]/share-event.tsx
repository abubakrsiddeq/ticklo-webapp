import { Share2 } from "lucide-react";
import { Button } from "@/components/ui/button";
import { EventShareDialog } from "@/components/share/event-share-dialog";
import { getEventPage } from "@/lib/queries/public";
import { absoluteUrl, eventPath } from "@/lib/site";
import { serverNow } from "@/lib/time";
import { competitionState, kindEmoji, priceNow, ticketSaleEnd } from "@/lib/sessions";
import { fileSlug, shareOffer, shareWhen, type OfferTicket, type ShareOffer, type ShareTarget } from "@/lib/share";

/**
 * D-091: "Share event" button for the organizer. Live events open the share box;
 * events waiting for approval show it greyed out; cancelled and finished events
 * show nothing.
 */
export async function ShareEventButton({ orgSlug, eventSlug, size = "sm", className }: { orgSlug: string; eventSlug: string; size?: "sm" | "default"; className?: string }) {
  const data = await getEventPage(orgSlug, eventSlug);
  if (!data) return null;
  const { event, org, ticketTypes, sessions } = data;
  const now = serverNow();
  if (event.status === "cancelled" || new Date(event.ends_at).getTime() < now) return null;

  const label = (
    <>
      <Share2 /> Share event
    </>
  );
  if (event.status !== "published") {
    return (
      <Button variant="outline" size={size} className={className} disabled title="You can share the event once TickLO approves it">
        {label}
      </Button>
    );
  }

  const paused = Boolean(event.sales_paused_at) || org.status === "suspended" || Boolean(org.deleted_at);
  const types = ticketTypes
    .filter((t) => !t.registration_session_id)
    .map((t) => {
      const start = t.sale_starts_at ? new Date(t.sale_starts_at).getTime() : null;
      const end = new Date(ticketSaleEnd(event.format, t, sessions, event)).getTime();
      const ticket: OfferTicket = {
        pricePaisa: priceNow(t.price_paisa, t.early_price_paisa, t.early_until, now),
        remaining: t.remaining,
        saleState: start && now < start ? "not_started" : now >= end ? "ended" : "on",
      };
      return { ...ticket, all: t.all_sessions, sessionIds: t.session_ids };
    });

  const competitionOffer = (s: (typeof sessions)[number]): ShareOffer =>
    competitionState(s, now, !paused) === "open" ? { kind: "register" } : { kind: "info" };

  const competitions = sessions.filter((s) => s.kind === "competition");
  const eventOffer: ShareOffer = paused
    ? { kind: "info" }
    : !types.length && competitions.some((s) => competitionOffer(s).kind === "register")
      ? { kind: "register" }
      : shareOffer(types);

  const url = absoluteUrl(eventPath(org.slug, event.slug));
  const targets: ShareTarget[] = [
    {
      key: "event",
      label: sessions.length ? `Whole ${event.format === "competition" ? "competition" : event.format === "festival" ? "festival" : "event"}` : event.name,
      title: event.name,
      byline: `by ${org.name}`,
      when: shareWhen(event.starts_at, event.ends_at),
      venue: event.venue,
      url,
      offer: eventOffer,
      fileName: `ticklo-${fileSlug(event.slug)}-qr`,
    },
    ...sessions
      .filter((s) => new Date(s.ends_at).getTime() >= now)
      .map((s): ShareTarget => ({
        key: s.id,
        label: `${kindEmoji(s.kind)} ${s.name}${s.listed === false ? " (hidden from schedule)" : ""}`,
        title: s.name,
        byline: `Part of ${event.name} by ${org.name}`,
        when: shareWhen(s.starts_at, s.ends_at),
        venue: s.venue || event.venue,
        url: `${url}/s/${s.slug}`,
        offer: paused
          ? { kind: "info" }
          : s.kind === "competition"
            ? competitionOffer(s)
            : shareOffer(types.filter((t) => (t.all && s.pass_access) || t.sessionIds.includes(s.id))),
        fileName: `ticklo-${fileSlug(event.slug)}-${fileSlug(s.slug)}-qr`,
      })),
  ];

  return (
    <EventShareDialog targets={targets} linkOnly={event.visibility === "link_only"}>
      <Button variant="brand" size={size} className={className}>
        {label}
      </Button>
    </EventShareDialog>
  );
}
