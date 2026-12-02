import { z } from "zod";
import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { rateLimit } from "@/lib/rate-limit";
import { registerTeamCore } from "@/lib/teams";

export const dynamic = "force-dynamic";

interface Body {
  session_id?: unknown;
  team_name?: unknown;
  members?: unknown;
  answers?: unknown;
  code?: unknown;
  leader_profile?: unknown;
}

/**
 * D-111: the app registers a team for a competition (same as registerTeam on the website, FES-10):
 * register_team, then the "how to pay" or "confirmed" email. Answers
 * { ok: true, data: { registration_id, status, order: { order_id, status, existing } | null } }.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`team:user:${user.id}`, 20, 3600))) return tooMany();
    const body = await readAppJson<Body>(request);
    if (!body || typeof body.session_id !== "string" || !z.string().uuid().safeParse(body.session_id).success) {
      return appJson({ ok: false, error: "Competition not found." }, 400);
    }
    const lp = body.leader_profile && typeof body.leader_profile === "object" ? (body.leader_profile as Record<string, unknown>) : null;
    const res = await registerTeamCore(user.supabase, user.id, {
      sessionId: body.session_id,
      teamName: typeof body.team_name === "string" ? body.team_name : "",
      members: Array.isArray(body.members) ? body.members : [],
      answers: body.answers && typeof body.answers === "object" ? (body.answers as Record<string, unknown>) : {},
      code: typeof body.code === "string" ? body.code : null,
      leaderProfile: lp ? { full_name: String(lp.full_name ?? ""), phone: String(lp.phone ?? "") } : null,
    });
    return appResult(res);
  });
}
