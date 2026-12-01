"use server";

import { redirect } from "next/navigation";
import { cookies } from "next/headers";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";
import { getCurrentUser } from "@/lib/auth";
import type { ActionResult } from "@/lib/errors";
import { clientIp, rateLimit } from "@/lib/rate-limit";
import { normalizeCode, refCookieName } from "@/lib/referrals";
import { createBooking, previewCode, type CodePreview } from "@/lib/booking";

export type { CodePreview } from "@/lib/booking";

/** PAY-01/PAY-02/PAY-12: create the order (holds tickets for 60 minutes). Shared with the app (D-105). */
export async function bookTickets(
  eventId: string,
  items: { ticket_type_id: string; quantity: number }[],
  buyer: { full_name: string; phone: string } | null,
  code: string | null = null,
  answers: Record<string, Record<string, string>> | null = null,
  attendees: unknown = null,
): Promise<ActionResult> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, error: "Please log in to book tickets." };
  if (!z.string().uuid().safeParse(eventId).success) return { ok: false, error: "Event not found." };
  const remembered = (await cookies()).get(refCookieName(eventId))?.value ?? null;

  const supabase = await createClient();
  const res = await createBooking(supabase, user.id, { eventId, items, buyer, code, ref: remembered, answers, attendees });
  if (!res.ok) return res;
  const order = res.data!;
  redirect(order.status === "approved" ? `/checkout/${order.order_id}/status?new=1` : `/checkout/${order.order_id}${order.existing ? "?existing=1" : ""}`);
}

/** AMB-03/AMB-07: check a typed code before booking. Rate-limited so codes cannot be guessed. */
export async function checkCode(eventId: string, code: string): Promise<ActionResult<CodePreview>> {
  if (!z.string().uuid().safeParse(eventId).success) return { ok: false, error: "Event not found." };
  const c = normalizeCode(code);
  if (!c || c.length < 3 || c.length > 16) return { ok: false, error: "Enter a code of 3 to 16 letters or digits." };
  // per account when logged in (a whole campus can share one IP), else per IP with a higher limit
  const who = await getCurrentUser();
  const allowed = who ? await rateLimit(`code:u:${who.id}`, 20, 600) : await rateLimit(`code:ip:${await clientIp()}`, 100, 600);
  if (!allowed) return { ok: false, error: "Too many tries. Please wait a few minutes." };
  return previewCode(await createClient(), eventId, c);
}

/** AMB-03: count a link open (once per browser per day – the browser decides; IP-limited here). */
export async function trackReferralClick(eventId: string, code: string): Promise<void> {
  if (!z.string().uuid().safeParse(eventId).success) return;
  const c = normalizeCode(code);
  if (!c || c.length > 16) return;
  if (!(await rateLimit(`refclick:${await clientIp()}`, 300, 3600))) return; // campus WiFi = many people, one IP
  const supabase = await createClient();
  await supabase.rpc("track_referral_click", { p_event_id: eventId, p_code: c });
}
