import "server-only";
import { cache } from "react";
import { createClient } from "@/lib/supabase/server";

export interface OrgNavEvent {
  id: string;
  slug: string;
  name: string;
  status: string;
  format: string;
  starts_at: string;
  ends_at: string;
  visibility: string;
  capacity: number;
  review_note: string | null;
  poster_url: string | null;
  /** Payments waiting for the society to check (orders under review). */
  pending: number;
}

/**
 * D-096: the society's events and the payments waiting per event. Used by the sidebar,
 * the bottom bar, the event switcher and the dashboard in the same request (cached).
 */
export const getOrgNavData = cache(async (orgId: string): Promise<{ events: OrgNavEvent[]; pendingTotal: number }> => {
  const supabase = await createClient();
  const [{ data: events }, { data: reviews }] = await Promise.all([
    supabase
      .from("events")
      .select("id, slug, name, status, format, starts_at, ends_at, visibility, capacity, review_note, poster_url")
      .eq("org_id", orgId)
      .order("starts_at", { ascending: false }),
    supabase.from("orders").select("event_id, events!inner ( org_id )").eq("events.org_id", orgId).eq("status", "under_review"),
  ]);
  const pending = new Map<string, number>();
  for (const r of reviews ?? []) pending.set(r.event_id, (pending.get(r.event_id) ?? 0) + 1);
  return {
    events: (events ?? []).map((e) => ({ ...e, pending: pending.get(e.id) ?? 0 })),
    pendingTotal: reviews?.length ?? 0,
  };
});
