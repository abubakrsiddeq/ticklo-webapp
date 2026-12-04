"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { getOrgAccess } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { fail, friendlyError, ok, type ActionResult } from "@/lib/errors";
import { fromPKTInputValue, rupeesToPaisa } from "@/lib/format";
import type { Json } from "@/lib/database.types";
import { parseTeamSize } from "@/lib/sessions";
import { stylesForKind } from "@/lib/print/category";
import { readUpload, uploadPublicImage } from "@/lib/storage";
import { runWaitlist } from "@/lib/waitlist";
import { fieldErrors, hasControlChars } from "@/lib/validation/common";
import { ticketTypeSchema } from "@/lib/validation/event";
import { defaultSessionTicketName } from "@/lib/ticket-groups";
import { avoidReserved, slugify } from "@/lib/slug";

// Festival sessions (D-044). Every write is a Postgres function that checks the
// organizer again; these actions only parse forms.

const uuid = z.string().uuid();

async function staffContext(orgSlug: string) {
  const access = await getOrgAccess(orgSlug);
  if (!access?.user || (access.role !== "owner" && access.role !== "member")) return null;
  return access;
}

const refresh = (orgSlug: string) => revalidatePath(`/org/${orgSlug}`, "layout");

export interface SessionFormValues {
  name: string;
  kind: string;
  description: string;
  venue: string;
  starts_at: string; // datetime-local in PKT
  ends_at: string;
  capacity: string;
  pass_access: boolean;
  questions: { label: string; type: string; options: string[]; required: boolean }[];
  /** Competitions: "individual" (one person per entry) or "team". */
  participation?: string;
  /** D-064: member details the organizer requires (competitions). */
  member_required?: string[];
  /** D-068: the competition's registration form */
  form?: unknown;
  /** D-070: show on the Events page */
  listed?: boolean;
  /** D-081: what kind of night / event (Concert and Other sessions), "" = not sure */
  style?: string;
  /** D-069: every other session – the form asked for every ticket holder */
  ticket_fields?: unknown;
  /** D-065: festival sessions – holder details on each ticket (off / optional / required) */
  attendee_names?: string;
  attendee_university?: string;
  team_min: string;
  team_max: string;
  fee_mode: string;
  fee: string; // rupees
  needs_approval: boolean;
  registration_ends_at: string;
  /** D-072: early-bird entry fee (rupees) until a date */
  early_fee?: string;
  early_until?: string;
  /** D-087: the session's own ticket, set up right in the session form (not competitions) */
  own_ticket?: OwnTicketValues;
}

export interface OwnTicketValues {
  /** false with an id = remove that ticket (only possible before anyone booked it) */
  enabled: boolean;
  id: string | null;
  name: string;
  price: string; // rupees
  quantity: string; // empty = same as the session's seats
  early_price: string;
  early_until: string;
}

/** D-087: the result also says when the session was saved but its ticket was not. */
export interface SessionSaved {
  id: string;
  ticketProblem?: string;
}

export async function saveSession(
  orgSlug: string,
  eventId: string,
  sessionId: string | null,
  v: SessionFormValues,
  files: FormData | null = null,
): Promise<ActionResult<SessionSaved>> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(eventId).success) return { ok: false, error: "Not allowed." };
  if (sessionId && !uuid.safeParse(sessionId).success) return { ok: false, error: "Session not found." };
  const errs: Record<string, string> = {};
  const starts = fromPKTInputValue(v.starts_at);
  const ends = fromPKTInputValue(v.ends_at);
  const name = String(v.name ?? "").trim();
  if (!name) errs.name = "Required";
  else if (name.length > 120) errs.name = "At most 120 characters";
  else if (hasControlChars(name) || /[<>{}]/.test(name)) errs.name = "No < > { } or special characters";
  if (!["workshop", "competition", "concert", "talk", "other"].includes(v.kind)) errs.kind = "Choose what kind of session this is";
  const style = String(v.style ?? "").trim();
  if (style && !stylesForKind(v.kind).some((x) => x.key === style)) errs.style = "Choose one of the options";
  if (String(v.description ?? "").trim().length > 2000) errs.description = "At most 2000 characters";
  if (String(v.venue ?? "").trim().length > 200) errs.venue = "At most 200 characters";
  if (!starts) errs.starts_at = "Choose the start";
  if (!ends) errs.ends_at = "Choose the end";
  if (starts && ends && ends <= starts) errs.ends_at = "Must be after the start";
  const capacity = String(v.capacity ?? "").trim();
  if (capacity && (!/^\d{1,6}$/.test(capacity) || Number(capacity) < 1 || Number(capacity) > 100000)) errs.capacity = "Whole number, 1 to 100000";
  const competition = v.kind === "competition";
  const solo = (v.participation ?? (Number(v.team_max) > 1 ? "team" : "individual")) !== "team";
  if (competition && !capacity) errs.capacity = solo ? "How many participants?" : "How many teams?";
  const size = competition ? parseTeamSize(solo ? "individual" : "team", v.team_min, v.team_max) : { ok: true as const, team_min: 1, team_max: 1 };
  if (!size.ok) Object.assign(errs, size.errors);
  const fee = competition ? rupeesToPaisa(v.fee.trim() || "0") : 0;
  if (competition && (!Number.isFinite(fee) || fee < 0 || fee > 100_000_000)) errs.fee = "Rupees, 0 to 10,00,000";
  const regEnds = v.registration_ends_at ? fromPKTInputValue(v.registration_ends_at) : null;
  if (competition && regEnds && starts && regEnds > starts) errs.registration_ends_at = "Must close before the competition starts";
  const earlyFeeRaw = (v.early_fee ?? "").trim();
  const earlyFee = competition && earlyFeeRaw ? rupeesToPaisa(earlyFeeRaw) : null;
  const earlyUntil = competition && v.early_until ? fromPKTInputValue(v.early_until) : null;
  if (competition && earlyFeeRaw && (!Number.isFinite(earlyFee) || (earlyFee ?? 0) >= fee)) errs.early_fee = "Lower than the fee";
  if (competition && Boolean(earlyFeeRaw) !== Boolean(earlyUntil)) errs.early_until = "Give both the early-bird fee and its last date";
  if (v.registration_ends_at && !regEnds) errs.registration_ends_at = "Check the date";
  // D-087: check the session's own ticket before anything is saved
  const own = !competition && v.own_ticket ? v.own_ticket : null;
  let ticket: { name: string; price_paisa: number; quantity: number; early_price_paisa: number | null; early_until: string | null } | null = null;
  if (own?.id && !uuid.safeParse(own.id).success) errs.ticket_name = "Ticket not found. Refresh the page.";
  else if (own?.enabled) {
    const quantity = String(own.quantity ?? "").trim() || capacity;
    const parsed = ticketTypeSchema.safeParse({
      name: String(own.name ?? "").trim() || defaultSessionTicketName(name),
      description: "",
      price: String(own.price ?? ""),
      quantity,
      sale_starts_at: "",
      sale_ends_at: "",
      requires_student_card: false,
      early_price: String(own.early_price ?? ""),
      early_until: String(own.early_until ?? ""),
    });
    if (!quantity) errs.ticket_quantity = "How many tickets? (or set Seats above)";
    else if (!parsed.success) {
      for (const [k, msg] of Object.entries(fieldErrors(parsed.error))) errs[`ticket_${k}`] = msg;
    } else {
      const d = parsed.data;
      ticket = {
        name: d.name,
        price_paisa: rupeesToPaisa(d.price),
        quantity: Number(d.quantity),
        early_price_paisa: d.early_price ? rupeesToPaisa(d.early_price) : null,
        early_until: d.early_price ? fromPKTInputValue(d.early_until) : null,
      };
    }
  }
  // D-066: every session has a poster – required for a new one, and for an older one without it
  const poster = await readUpload(files?.get("poster") ?? null, { label: "Poster" });
  if (poster.error) errs.poster = poster.error;
  else if (!poster.file) {
    let hasPoster = false;
    if (sessionId) {
      const { data: cur } = await (await createClient()).from("event_sessions").select("poster_url").eq("id", sessionId).maybeSingle();
      hasPoster = Boolean(cur?.poster_url);
    }
    if (!hasPoster) errs.poster = "Add a poster or banner for this session";
  }
  if (Object.keys(errs).length) return { ok: false, error: "Please check the form.", fieldErrors: errs };
  let posterUrl: string | null = null;
  try {
    if (poster.file) posterUrl = await uploadPublicImage("posters", access.org.id, poster.file);
  } catch (e) {
    return fail(e);
  }

  const data = {
    name: v.name.trim(),
    kind: v.kind,
    description: v.description,
    venue: v.venue,
    starts_at: starts,
    ends_at: ends,
    capacity: capacity || null,
    pass_access: competition ? false : v.pass_access,
    questions: v.questions
      .filter((q) => q.label.trim())
      .map((q) => ({ label: q.label.trim(), type: q.type, options: q.type === "select" ? q.options.map((o) => o.trim()).filter(Boolean) : [], required: q.required })),
    team_min: size.ok ? size.team_min : 1,
    team_max: size.ok ? size.team_max : 1,
    // One person per entry: "per team" and "per member" are the same, keep it simple
    fee_mode: !solo && v.fee_mode === "per_member" ? "per_member" : "per_team",
    fee_paisa: fee,
    needs_approval: competition && v.needs_approval,
    registration_ends_at: regEnds,
  };
  const supabase = await createClient();
  const { data: id, error } = await supabase.rpc("save_session", {
    p_event_id: eventId,
    p_session_id: sessionId,
    p_data: data as unknown as Json,
  });
  if (error) return fail(error);
  if (typeof v.listed === "boolean") {
    const { error: listError } = await supabase.rpc("set_session_listing", { p_session_id: String(id), p_listed: v.listed });
    if (listError) return fail(listError);
  }
  if (typeof v.style === "string") {
    const { error: styleError } = await supabase.rpc("set_session_style", { p_session_id: String(id), p_style: stylesForKind(v.kind).length ? style : "" });
    if (styleError) return fail(styleError, { style: "Choose one of the options" });
  }
  if (competition) {
    // D-072: the early-bird fee lives on the competition's entry ticket
    const { error: earlyError } = await supabase
      .from("ticket_types")
      .update({ early_price_paisa: earlyFee, early_until: earlyFee !== null ? earlyUntil : null })
      .eq("registration_session_id", String(id));
    if (earlyError) return fail(earlyError, { early_fee: "Check the early-bird fee" });
  }
  if (posterUrl) {
    const { error: posterError } = await supabase.rpc("set_session_poster", { p_session_id: String(id), p_url: posterUrl });
    if (posterError) return fail(posterError);
  }
  if (competition) {
    // D-068: the registration form (Postgres checks its structure and the rules once people registered)
    const { error: formError } = v.form
      ? await supabase.rpc("set_session_form", { p_session_id: String(id), p_form: v.form as Json })
      : await supabase.rpc("set_session_member_fields", {
          p_session_id: String(id),
          p_required: (v.member_required ?? []).filter((f) => ["phone", "email", "roll_no", "university"].includes(f)),
        });
    if (formError) return fail(formError, { form: "Check the registration form" });
  } else if (v.ticket_fields) {
    const { error: formError } = await supabase.rpc("set_ticket_form", { p_event_id: eventId, p_session_id: String(id), p_fields: v.ticket_fields as Json });
    if (formError) return fail(formError, { form: "Check the ticket details" });
  } else {
    const level = (v2: string | undefined) => (v2 === "optional" || v2 === "required" ? v2 : "off");
    const { error: holderError } = await supabase.rpc("set_session_attendee_fields", {
      p_session_id: String(id),
      p_names: level(v.attendee_names),
      p_university: level(v.attendee_university),
    });
    if (holderError) return fail(holderError);
  }
  // D-087: the session's own ticket (after the session exists, so a new one can open it)
  const ticketProblem = own ? await syncOwnTicket(supabase, eventId, String(id), own, ticket) : null;
  refresh(orgSlug);
  await runWaitlist(); // D-071: more places may have been added
  return ok(
    { id: String(id), ticketProblem: ticketProblem ?? undefined },
    ticketProblem ? "Session saved." : own?.enabled && !own.id ? "Session and its ticket saved." : sessionId ? "Session saved." : "Session added.",
  );
}

/** D-087: create, update or remove the one ticket that opens only this session. Returns a problem or null. */
async function syncOwnTicket(
  supabase: Awaited<ReturnType<typeof createClient>>,
  eventId: string,
  sessionId: string,
  own: OwnTicketValues,
  ticket: { name: string; price_paisa: number; quantity: number; early_price_paisa: number | null; early_until: string | null } | null,
): Promise<string | null> {
  const prefix = "Session saved, but its ticket was not: ";
  if (own.id) {
    const { data: cur } = await supabase
      .from("ticket_types")
      .select("id, all_sessions, registration_session_id")
      .eq("id", own.id)
      .eq("event_id", eventId)
      .maybeSingle();
    if (!cur || cur.all_sessions || cur.registration_session_id) return `${prefix}that ticket is not a ticket for this session. Change it on the tickets tab.`;
    if (!own.enabled) {
      const { error } = await supabase.from("ticket_types").delete().eq("id", own.id).eq("event_id", eventId);
      return error ? prefix + friendlyError(error) : null;
    }
    if (!ticket) return null;
    const { error } = await supabase.from("ticket_types").update(ticket).eq("id", own.id).eq("event_id", eventId);
    return error ? prefix + friendlyError(error) : null;
  }
  if (!own.enabled || !ticket) return null;
  const { count } = await supabase.from("ticket_types").select("id", { count: "exact", head: true }).eq("event_id", eventId);
  const { data: created, error } = await supabase
    .from("ticket_types")
    .insert({ ...ticket, event_id: eventId, sort_order: (count ?? 0) + 1, requires_student_card: false })
    .select("id")
    .single();
  if (error || !created) return prefix + friendlyError(error);
  const { error: accessError } = await supabase.rpc("set_ticket_type_access", { p_ticket_type_id: created.id, p_all: false, p_session_ids: [sessionId] });
  if (accessError) {
    // never leave it behind as a pass
    await supabase.from("ticket_types").delete().eq("id", created.id);
    return prefix + friendlyError(accessError);
  }
  return null;
}

export async function deleteSession(orgSlug: string, sessionId: string): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(sessionId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("delete_session", { p_session_id: sessionId });
  if (error) return fail(error);
  refresh(orgSlug);
  return ok(undefined, "Session deleted.");
}

/**
 * D-128: a festival session becomes its own draft event (only before anything was booked for it).
 * Opens the new event's details so the organizer can check it and send it for review.
 */
export async function moveSessionToEvent(orgSlug: string, sessionId: string): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(sessionId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { data: session } = await supabase.from("event_sessions").select("name, events!inner ( org_id )").eq("id", sessionId).maybeSingle();
  if (!session || session.events.org_id !== access.org.id) return { ok: false, error: "Session not found." };
  const { data: slug, error } = await supabase.rpc("move_session_to_event", {
    p_session_id: sessionId,
    p_slug: avoidReserved(slugify(session.name, 70), 80),
  });
  if (error || !slug) return fail(error);
  refresh(orgSlug);
  revalidatePath("/events");
  redirect(`/org/${orgSlug}/events/${slug}/details?moved=1`);
}

export async function setTicketTypeAccess(orgSlug: string, ticketTypeId: string, all: boolean, sessionIds: string[]): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(ticketTypeId).success) return { ok: false, error: "Not allowed." };
  const ids = sessionIds.filter((s) => uuid.safeParse(s).success);
  const supabase = await createClient();
  const { error } = await supabase.rpc("set_ticket_type_access", { p_ticket_type_id: ticketTypeId, p_all: all, p_session_ids: ids });
  if (error) return fail(error);
  refresh(orgSlug);
  return ok(undefined, "Access saved.");
}

export async function addSessionManager(orgSlug: string, sessionId: string, userId: string): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(sessionId).success || !uuid.safeParse(userId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("add_session_manager", { p_session_id: sessionId, p_user_id: userId });
  if (error) return fail(error);
  refresh(orgSlug);
  return ok(undefined, "Manager added.");
}

export async function removeSessionManager(orgSlug: string, sessionId: string, userId: string): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(sessionId).success || !uuid.safeParse(userId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("remove_session_manager", { p_session_id: sessionId, p_user_id: userId });
  if (error) return fail(error);
  refresh(orgSlug);
  return ok(undefined, "Manager removed.");
}

export async function setScannerSessions(orgSlug: string, eventId: string, userId: string, sessionIds: string[]): Promise<ActionResult> {
  const access = await staffContext(orgSlug);
  if (!access || !uuid.safeParse(eventId).success || !uuid.safeParse(userId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { error } = await supabase.rpc("set_scanner_sessions", {
    p_event_id: eventId,
    p_user_id: userId,
    p_session_ids: sessionIds.filter((s) => uuid.safeParse(s).success),
  });
  if (error) return fail(error);
  refresh(orgSlug);
  return ok(undefined, sessionIds.length ? "Gate volunteer limited to the chosen doors." : "Gate volunteer can scan at every door.");
}
