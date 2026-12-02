import { revalidatePath } from "next/cache";
import { appJson, appResult, readAppJson, withAppUser } from "@/lib/api/app-route";
import { saveResultsCore } from "@/lib/manage";

export const dynamic = "force-dynamic";

/** D-111: a session manager saves (and publishes) competition results from the app. */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    const b = await readAppJson<{ session_id?: unknown; results?: unknown; publish?: unknown }>(request, 16_000);
    if (!b || typeof b.session_id !== "string" || !Array.isArray(b.results)) return appJson({ ok: false, error: "Bad request." }, 400);
    const results = (b.results as unknown[]).slice(0, 10).map((r) => {
      const x = (r ?? {}) as Record<string, unknown>;
      return {
        label: String(x.label ?? ""),
        name: String(x.name ?? ""),
        registration_id: typeof x.registration_id === "string" ? x.registration_id : null,
      };
    });
    const res = await saveResultsCore(user.supabase, b.session_id, results, b.publish === true);
    if (res.ok) {
      revalidatePath(`/manage/${b.session_id}`);
      revalidatePath("/e", "layout");
    }
    return appResult(res);
  });
}
