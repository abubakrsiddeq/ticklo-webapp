import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { createBooking } from "@/lib/booking";
import { rateLimit } from "@/lib/rate-limit";

export const dynamic = "force-dynamic";

interface Body {
  event_id?: unknown;
  items?: unknown;
  buyer?: unknown;
  code?: unknown;
  /** D-132: ambassador code remembered from a ?ref= link opened in the app (7 days) */
  ref?: unknown;
  attendees?: unknown;
}

/**
 * D-105: the app books tickets (same as bookTickets on the website: create_order holds
 * the tickets for 60 minutes, then the "how to pay" or "confirmed" email goes out).
 * Answers { ok: true, data: { order_id, status, existing } } or { ok: false, error, fieldErrors }.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    // Generous: a buyer may retry a few times; create_order itself allows one open booking per event.
    if (!(await rateLimit(`book:user:${user.id}`, 30, 3600))) return tooMany();
    const body = await readAppJson<Body>(request);
    if (!body || typeof body.event_id !== "string") return appJson({ ok: false, error: "Bad request." }, 400);

    const buyer =
      body.buyer && typeof body.buyer === "object"
        ? {
            full_name: String((body.buyer as Record<string, unknown>).full_name ?? ""),
            phone: String((body.buyer as Record<string, unknown>).phone ?? ""),
          }
        : null;
    const res = await createBooking(user.supabase, user.id, {
      eventId: body.event_id,
      items: body.items,
      buyer,
      code: typeof body.code === "string" ? body.code : null,
      ref: typeof body.ref === "string" ? body.ref : null,
      attendees: body.attendees ?? null,
    });
    return appResult(res);
  });
}
