"use server";

import { redirect } from "next/navigation";
import { cookies } from "next/headers";
import { z } from "zod";
import { getCurrentUser } from "@/lib/auth";
import { createClient } from "@/lib/supabase/server";
import { fail, type ActionResult } from "@/lib/errors";
import { refCookieName } from "@/lib/referrals";
import { registerTeamCore } from "@/lib/teams";
import { readUpload, uploadPrivate } from "@/lib/storage";
import { rateLimit } from "@/lib/rate-limit";

type RegisterTeamInput = {
  eventId: string;
  sessionId: string;
  teamName: string;
  members: unknown[];
  answers: Record<string, unknown>;
  code: string | null;
  /** D-064: the lead's own name and phone when the account has none yet */
  leaderProfile?: { full_name: string; phone: string } | null;
};

/** FES-10: register a team for a competition (pays at once, or waits for shortlisting). */
export async function registerTeam(input: RegisterTeamInput): Promise<ActionResult> {
  let next: string;
  try {
    const res = await registerTeamOrFail(input);
    if (!res.ok) return res;
    next = res.data!;
  } catch (e) {
    // D-074: never the full-page error screen; the registration may or may not have been saved
    console.error("registerTeam failed", e);
    return { ok: false, error: "We could not confirm your registration. Open My tickets to check, then try again if it is not there." };
  }
  redirect(next);
}

/** The registration itself; returns where to go next. */
async function registerTeamOrFail(input: RegisterTeamInput): Promise<ActionResult<string>> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, error: "Please log in to register." };
  if (!z.string().uuid().safeParse(input.eventId).success || !z.string().uuid().safeParse(input.sessionId).success) return { ok: false, error: "Competition not found." };
  const res = await registerTeamCore(await createClient(), user.id, {
    sessionId: input.sessionId,
    teamName: input.teamName,
    members: input.members,
    answers: input.answers,
    code: input.code,
    ref: (await cookies()).get(refCookieName(input.eventId))?.value ?? null,
    leaderProfile: input.leaderProfile ?? null,
  });
  if (!res.ok) return res;
  const order = res.data!.order;
  if (!order) return { ok: true, data: `/me/tickets?team=applied#teams` };
  return { ok: true, data: order.status === "approved" ? `/checkout/${order.order_id}/status?new=1` : `/checkout/${order.order_id}` };
}

/** D-068: a file for a registration form field (CV, student card…), stored privately under the user's folder. */
export async function uploadRegistrationFile(form: FormData): Promise<ActionResult<{ path: string }>> {
  const user = await getCurrentUser();
  if (!user) return { ok: false, error: "Please log in again." };
  if (!(await rateLimit(`regfile:${user.id}`, 30, 3600))) return { ok: false, error: "Too many uploads. Please wait a while." };
  const file = await readUpload(form.get("file"), { label: "File", required: true, allowPdf: true });
  if (file.error || !file.file) return { ok: false, error: file.error ?? "Choose a file." };
  try {
    return { ok: true, data: { path: await uploadPrivate("registration-files", user.id, file.file) } };
  } catch (e) {
    return fail(e);
  }
}
