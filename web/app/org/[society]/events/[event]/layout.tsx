import { Suspense } from "react";
import Link from "next/link";
import { ExternalLink } from "lucide-react";
import { Pill, StatusBadge } from "@/components/status-badge";
import { EventSubnav, EventSwitcher } from "@/components/org/org-nav";
import { requireOrgEvent } from "@/lib/auth";
import { formatEventRange } from "@/lib/format";
import { eventGroups } from "@/lib/org-nav";
import { getOrgNavData } from "@/lib/queries/org-nav";
import { createClient } from "@/lib/supabase/server";
import { ShareEventButton } from "./share-event";

export default async function EventLayout({
  children,
  params,
}: {
  children: React.ReactNode;
  params: Promise<{ society: string; event: string }>;
}) {
  const { society, event: eventSlug } = await params;
  const { org, event } = await requireOrgEvent(society, eventSlug, `/org/${society}/events/${eventSlug}`);
  const base = `/org/${org.slug}/events/${event.slug}`;
  // FES-15: the Schedule tab is for festivals and competitions (or any event that already has sessions)
  let showSchedule = event.format !== "single";
  if (!showSchedule) {
    const supabase = await createClient();
    const { count } = await supabase.from("event_sessions").select("id", { count: "exact", head: true }).eq("event_id", event.id);
    showSchedule = (count ?? 0) > 0;
  }
  // D-096: 4 groups (Overview, Setup, Sales, Report) in the sidebar / bottom bar; the group's pages as sub-tabs here
  const { events } = await getOrgNavData(org.id);
  const pending = events.find((e) => e.id === event.id)?.pending ?? 0;
  const groups = eventGroups(base, { format: event.format, showSchedule, pending });
  return (
    <div>
      <div className="mb-5 flex flex-col gap-1">
        <div className="no-print flex items-center justify-between gap-2">
          <Link href={`/org/${org.slug}`} className="text-sm text-muted-foreground hover:underline">
            ← All events
          </Link>
          <EventSwitcher
            societySlug={org.slug}
            current={event.slug}
            events={events.map((e) => ({ slug: e.slug, name: e.name, status: e.status, format: e.format, pending: e.pending }))}
          />
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <h2 className="font-heading text-2xl font-bold text-navy">{event.name}</h2>
          {/* D-067 */}
          {event.format === "festival" ? <Pill tone="success">🎪 Festival</Pill> : event.format === "competition" ? <Pill tone="success">🏆 Competition</Pill> : null}
          <StatusBadge status={event.status} />
        </div>
        <p className="text-sm text-muted-foreground">
          {formatEventRange(event.starts_at, event.ends_at)} · {event.venue}
        </p>
        <div className="no-print flex flex-wrap items-center gap-x-4 gap-y-2">
          <Link href={`/e/${org.slug}/${event.slug}`} className="inline-flex items-center gap-1 text-sm text-brand-strong hover:underline">
            {event.status === "published" || event.status === "cancelled" ? "View public page" : "Preview page"} <ExternalLink className="size-3.5" aria-hidden />
          </Link>
          {/* D-091 */}
          <Suspense fallback={null}>
            <ShareEventButton orgSlug={org.slug} eventSlug={event.slug} />
          </Suspense>
        </div>
      </div>
      <EventSubnav base={base} groups={groups} />
      {children}
    </div>
  );
}
