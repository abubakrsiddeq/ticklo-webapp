import { z } from "zod";
import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { rateLimit } from "@/lib/rate-limit";
import { payTeamCore } from "@/lib/teams";

export const dynamic = "force-dynamic";

/**
 * D-111: an accepted team pays from the app (same as payTeam on the website, FES-11), optionally
 * with a promo / ambassador code. Answers { ok: true, data: { order_id, status, existing } }.
 */
export async function POST(request: Request, { params }: { params: Promise<{ registrationId: string }> }) {
  const { registrationId } = await params;
  return withAppUser(request, async (user) => {
    if (!z.string().uuid().safeParse(registrationId).success) return appJson({ ok: false, error: "Not allowed." }, 400);
    if (!(await rateLimit(`teampay:user:${user.id}`, 30, 3600))) return tooMany();
    const body = await readAppJson<{ code?: unknown }>(request);
    return appResult(await payTeamCore(user.supabase, registrationId, typeof body?.code === "string" ? body.code : null));
  });
}
