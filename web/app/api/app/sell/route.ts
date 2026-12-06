import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { rateLimit } from "@/lib/rate-limit";
import { sellByTokenCore } from "@/lib/sell";

export const dynamic = "force-dynamic";

/**
 * D-111: a seller marks a paper ticket sold by scanning its QR in the app (same as the
 * website's Sell screen, SAL-03). The QR signature is checked on the server.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`sell:user:${user.id}`, 600, 3600))) return tooMany();
    const b = await readAppJson<{ token?: unknown; method?: unknown; comp?: unknown; buyer_name?: unknown; buyer_phone?: unknown; promo_id?: unknown }>(request, 4_000);
    if (!b || typeof b.token !== "string") return appJson({ ok: false, error: "Bad request." }, 400);
    return appResult(
      await sellByTokenCore(user.supabase, b.token, {
        method: typeof b.method === "string" ? b.method : "cash",
        comp: b.comp === true,
        buyerName: typeof b.buyer_name === "string" ? b.buyer_name : undefined,
        buyerPhone: typeof b.buyer_phone === "string" ? b.buyer_phone : undefined,
        promoId: typeof b.promo_id === "string" ? b.promo_id : undefined,
      }),
    );
  });
}
