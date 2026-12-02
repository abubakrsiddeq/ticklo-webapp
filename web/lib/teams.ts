import "server-only";
import { after } from "next/server";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/database.types";
import { fail, type ActionResult } from "@/lib/errors";
import { normalizePhone } from "@/lib/phone";
import { normalizeCode } from "@/lib/referrals";
import { notifyOrderConfirmed, notifyPaymentInstructions } from "@/lib/emails/notify";
import { buyerDetailsSchema } from "@/lib/validation/profile";
import { parseRegMembers, regAnswersSchema, teamNameError } from "@/lib/validation/team";

// Team registration shared by the website's server actions and the app's /api/app/teams
// routes (D-111, like lib/booking.ts in D-105): same checks, same emails. Postgres checks again.

type Db = SupabaseClient<Database>;

export interface TeamOrder {
  order_id: string;
  status: string;
  existing: boolean;
}

/** Every file answer must be one this person uploaded (their own folder). */
export function ownFiles(userId: string, values: unknown[]): boolean {
  return values.every((v) => typeof v !== "string" || !/^[0-9a-f-]{36}\//.test(v) || v.startsWith(`${userId}/`));
}

function emailsFor(order: TeamOrder | null) {
  if (!order || order.existing) return;
  // after the response, so a slow mail server never holds up the page
  after(() => (order.status === "approved" ? notifyOrderConfirmed(order.order_id) : notifyPaymentInstructions(order.order_id)));
}

export interface RegisterTeamCoreInput {
  sessionId: string;
  teamName: string;
  members: unknown[];
  answers: Record<string, unknown>;
  code: string | null;
  /** the ambassador link remembered on the website (cookie); the app has none */
  ref?: string | null;
  /** D-064: the lead's own name and phone when the account has none yet */
  leaderProfile?: { full_name: string; phone: string } | null;
}

/** FES-10: register a team (pays at once, or waits for shortlisting). */
export async function registerTeamCore(
  supabase: Db,
  userId: string,
  input: RegisterTeamCoreInput,
): Promise<ActionResult<{ registration_id: string; status: string; order: TeamOrder | null }>> {
  const teamName = String(input.teamName ?? "").trim().replace(/\s+/g, " ");
  const teamProblem = teamNameError(teamName);
  if (teamProblem) return { ok: false, error: teamProblem };
  const parsed = parseRegMembers(input.members);
  if (!parsed.ok) return { ok: false, error: parsed.error };
  const members = parsed.members;
  const teamAnswers = regAnswersSchema.safeParse(input.answers ?? {});
  if (!teamAnswers.success) return { ok: false, error: "Please check your answers." };
  if (!ownFiles(userId, [...members.flatMap((m) => Object.values(m.answers ?? {})), ...Object.values(teamAnswers.data)])) {
    return { ok: false, error: "Please upload the files again." };
  }
  const typed = normalizeCode(input.code);
  const remembered = normalizeCode(input.ref ?? null);
  if (input.leaderProfile) {
    const lp = buyerDetailsSchema.safeParse(input.leaderProfile);
    if (!lp.success) return { ok: false, error: "Please add your full name and mobile number." };
    const { error: profileError } = await supabase
      .from("profiles")
      .update({ full_name: lp.data.full_name, phone: normalizePhone(lp.data.phone) })
      .eq("id", userId);
    if (profileError) return fail(profileError);
  }
  const { data, error } = await supabase.rpc("register_team", {
    p_session_id: input.sessionId,
    p_team_name: teamName,
    p_members: members,
    p_answers: teamAnswers.data,
    p_code: typed && typed.length <= 16 ? typed : null,
    p_ref: remembered && remembered.length <= 16 ? remembered : null,
  });
  if (error) return fail(error);
  const res = data as unknown as { registration_id: string; status: string; order: TeamOrder | null };
  emailsFor(res.order);
  return { ok: true, data: res };
}

/** FES-11: an accepted team (or one whose unpaid order expired) pays now, optionally with a code. */
export async function payTeamCore(
  supabase: Db,
  registrationId: string,
  code: string | null,
  ref: string | null = null,
): Promise<ActionResult<TeamOrder>> {
  const typed = normalizeCode(code);
  if (typed && typed.length > 16) return { ok: false, error: "This code is not valid for this event." };
  const remembered = normalizeCode(ref);
  const { data, error } = await supabase.rpc("pay_team_registration", {
    p_registration_id: registrationId,
    p_code: typed,
    p_ref: remembered && remembered.length <= 16 ? remembered : null,
  });
  if (error) return fail(error);
  const order = data as unknown as TeamOrder;
  emailsFor(order);
  return { ok: true, data: order };
}
