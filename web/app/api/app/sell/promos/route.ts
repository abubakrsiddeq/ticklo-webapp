import { appResult, appJson, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { rateLimit } from "@/lib/rate-limit";
import { printedSalePromosCore } from "@/lib/sell";

export const dynamic = "force-dynamic";

export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`sell:user:${user.id}`, 600, 3600))) return tooMany();
    const body = await readAppJson<{ event_id?: unknown; token?: unknown }>(request, 4_000);
    if (
      !body
      || typeof body.event_id !== "string"
      || !/^[0-9a-f-]{36}$/i.test(body.event_id)
      || typeof body.token !== "string"
      || body.token.length > 100
    ) {
      return appJson({ ok: false, error: "Bad request." }, 400);
    }
    return appResult(await printedSalePromosCore(user.supabase, body.event_id, body.token));
  });
}
