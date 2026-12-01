/**
 * scan-session – verifies a scanned QR token and checks the ticket in to one
 * festival session (FES-06, FES-07, D-044). Used by the Flutter app (D-104);
 * the website does the same in a server action (web/app/scan/actions.ts).
 *
 * POST { "token": "T2....", "event_id": "<uuid>", "session_id": "<uuid>", "device": "Android app #ab12cd" }
 *      with Authorization: Bearer <scanner JWT>
 *
 * Always 200 with a result for a real scan attempt (same shape as scan-verify):
 *   { result: "ok", holder_name, ticket_type, requires_student_card, session, ticket_id, ... }
 *   { result: "already_used" | "wrong_session" | "wrong_event" | "invalid" | "not_found" | "cancelled" | "not_allowed", ... }
 * 401 not signed in · 400 bad request
 *
 * A separate function (not a session_id on scan-verify) so an app that sends a
 * session scan to an older scan-verify can never record a main-entry check-in
 * by mistake: if this function is not deployed, the app gets 404 and says so.
 *
 * Checks: the session exists and belongs to event_id → the scanner may scan this
 * session (can_scan_session) → signature (QR_SIGNING_SECRET, D-037) →
 * session_check_in in Postgres, which checks again and records it atomically.
 * Every attempt is logged against the session's real event.
 */
import { admin, env, getUser, json, nowSeconds, preflight, readJson } from "../_shared/http.ts";
import { isUuid, verifyTicketToken } from "../_shared/qr-token.ts";

interface Body {
  token?: unknown;
  event_id?: unknown;
  session_id?: unknown;
  device?: unknown;
}

Deno.serve(async (req) => {
  const early = preflight(req);
  if (early) return early;

  try {
    const user = await getUser(req);
    if (!user) return json({ error: "not_authenticated" }, 401);

    const body = await readJson<Body>(req);
    const eventId = body?.event_id;
    const sessionId = body?.session_id;
    const token = typeof body?.token === "string" ? body.token.trim().slice(0, 200) : "";
    const device = typeof body?.device === "string" ? body.device.slice(0, 200) : null;
    if (!isUuid(eventId) || !isUuid(sessionId) || !token) return json({ error: "bad_request" }, 400);

    const db = admin();

    // The session's real event comes from the database, never from the request, and the
    // scanner's permission is checked before anything is written (same order as scan-verify).
    const { data: session, error: sessionError } = await db
      .from("event_sessions")
      .select("id, event_id, name")
      .eq("id", sessionId)
      .maybeSingle();
    if (sessionError) throw sessionError;
    if (!session) return json({ result: "not_found" });
    if (session.event_id !== eventId) return json({ result: "wrong_event" });

    const { data: allowed, error: permError } = await db.rpc("can_scan_session", {
      p_session_id: sessionId,
      p_user_id: user.id,
    });
    if (permError) throw permError;
    if (!allowed) {
      await db.rpc("log_checkin_attempt", {
        p_event_id: session.event_id,
        p_ticket_id: null,
        p_actor: user.id,
        p_result: "not_allowed",
        p_device: device,
        p_detail: "session scan",
      });
      return json({ result: "not_allowed", session: session.name });
    }

    const verified = await verifyTicketToken(token, env("QR_SIGNING_SECRET"), nowSeconds());
    if (!verified.ok) {
      const result = verified.reason === "expired" || verified.reason === "not_yet_valid" ? "expired_code" : "invalid";
      await db.rpc("log_checkin_attempt", {
        p_event_id: session.event_id,
        p_ticket_id: verified.ticketId ?? null,
        p_actor: user.id,
        p_result: result,
        p_device: device,
        p_detail: "session scan",
      });
      return json({ result });
    }

    const { data, error } = await db.rpc("session_check_in", {
      p_ticket_id: verified.ticketId,
      p_session_id: sessionId,
      p_actor: user.id,
      p_method: "scan",
      p_device: device,
    });
    if (error) throw error;
    return json(data);
  } catch (e) {
    console.error("scan-session error", e);
    return json({ error: "server_error" }, 500);
  }
});
