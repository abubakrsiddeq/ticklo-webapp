import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { previewCode } from "@/lib/booking";
import { rateLimit } from "@/lib/rate-limit";

export const dynamic = "force-dynamic";

/**
 * D-105: the app checks a promo / ambassador code before booking (AMB-03/AMB-07).
 * Same per-account rate limit as the website, so codes cannot be guessed.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`code:u:${user.id}`, 20, 600))) return tooMany();
    const body = await readAppJson<{ event_id?: unknown; code?: unknown }>(request, 2_000);
    if (!body || typeof body.event_id !== "string" || typeof body.code !== "string") {
      return appJson({ ok: false, error: "Bad request." }, 400);
    }
    return appResult(await previewCode(user.supabase, body.event_id, body.code));
  });
}
