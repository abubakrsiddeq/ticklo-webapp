import "server-only";
import { z } from "zod";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { fail, ok, type ActionResult } from "@/lib/errors";
import { notifyTeamDecision } from "@/lib/emails/notify";
import { runWaitlist } from "@/lib/waitlist";

// Session managers (D-044), shared by the website's /manage actions and the app's
// /api/app/manage routes (D-111). Postgres checks can_manage_session.

type Db = SupabaseClient<Database>;
const uuid = z.string().uuid();

export async function decideTeamCore(supabase: Db, registrationId: string, approve: boolean, reason: string | null): Promise<ActionResult> {
  if (!uuid.safeParse(registrationId).success) return { ok: false, error: "Not allowed." };
  const { data, error } = await supabase.rpc("decide_team_registration", { p_registration_id: registrationId, p_approve: approve, p_reason: reason });
  if (error) return fail(error);
  if ((data as { changed?: boolean } | null)?.changed) await notifyTeamDecision(registrationId);
  if (!approve) await runWaitlist(); // D-071: a declined team may free a place
  return ok(undefined, approve ? "Team accepted – they have been emailed to pay." : "Team declined – they have been emailed.");
}

export async function saveResultsCore(
  supabase: Db,
  sessionId: string,
  results: { label: string; name: string; registration_id: string | null }[],
  publish: boolean,
): Promise<ActionResult> {
  if (!uuid.safeParse(sessionId).success) return { ok: false, error: "Not allowed." };
  const clean = results
    .filter((r) => r.name.trim())
    .slice(0, 10)
    .map((r) => ({ label: r.label.trim().slice(0, 40), name: r.name.trim().slice(0, 120), ...(r.registration_id && uuid.safeParse(r.registration_id).success ? { registration_id: r.registration_id } : {}) }));
  const { error } = await supabase.rpc("save_session_results", { p_session_id: sessionId, p_results: clean, p_publish: publish });
  if (error) return fail(error);
  return ok(undefined, publish ? "Results published on the event page." : "Results saved (not public yet).");
}
