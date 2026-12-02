"use server";

import { revalidatePath } from "next/cache";
import { z } from "zod";
import { getCurrentUser } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { fail, ok, type ActionResult } from "@/lib/errors";
import { decideTeamCore, saveResultsCore } from "@/lib/manage";

// Session managers and organizers (D-044). Postgres checks can_manage_session.
const uuid = z.string().uuid();

export async function decideTeam(sessionId: string, registrationId: string, approve: boolean, reason: string | null): Promise<ActionResult> {
  const user = await getCurrentUser();
  if (!user || !uuid.safeParse(registrationId).success) return { ok: false, error: "Not allowed." };
  const res = await decideTeamCore(await createClient(), registrationId, approve, reason);
  if (res.ok) revalidatePath(`/manage/${sessionId}`);
  return res;
}

export async function saveResults(sessionId: string, results: { label: string; name: string; registration_id: string | null }[], publish: boolean): Promise<ActionResult> {
  const user = await getCurrentUser();
  if (!user || !uuid.safeParse(sessionId).success) return { ok: false, error: "Not allowed." };
  const res = await saveResultsCore(await createClient(), sessionId, results, publish);
  if (res.ok) {
    revalidatePath(`/manage/${sessionId}`);
    revalidatePath("/e", "layout");
  }
  return res;
}

export async function checkInForSession(sessionId: string, ticketId: string): Promise<ActionResult<{ result: string }>> {
  const user = await getCurrentUser();
  if (!user || !uuid.safeParse(sessionId).success || !uuid.safeParse(ticketId).success) return { ok: false, error: "Not allowed." };
  const supabase = await createClient();
  const { data, error } = await supabase.rpc("manual_session_check_in", { p_ticket_id: ticketId, p_session_id: sessionId, p_device: "session page" });
  if (error) return fail(error);
  const res = data as { result: string };
  revalidatePath(`/manage/${sessionId}`);
  if (res.result === "ok") return ok(res, "Checked in.");
  if (res.result === "already_used") return { ok: false, error: "Already checked in." };
  if (res.result === "not_allowed") return { ok: false, error: "Check-in is open from when the event is live until 6 hours after it ends." };
  return { ok: false, error: "This ticket can't be checked in here." };
}
