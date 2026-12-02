import { revalidatePath } from "next/cache";
import { appJson, appResult, readAppJson, withAppUser } from "@/lib/api/app-route";
import { decideTeamCore } from "@/lib/manage";

export const dynamic = "force-dynamic";

/** D-111: a session manager accepts or declines a team from the app (the team is emailed). */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    const b = await readAppJson<{ session_id?: unknown; registration_id?: unknown; approve?: unknown; reason?: unknown }>(request, 4_000);
    if (!b || typeof b.registration_id !== "string") return appJson({ ok: false, error: "Bad request." }, 400);
    const reason = typeof b.reason === "string" && b.reason.trim() ? b.reason.trim().slice(0, 500) : null;
    const res = await decideTeamCore(user.supabase, b.registration_id, b.approve === true, reason);
    if (res.ok && typeof b.session_id === "string") revalidatePath(`/manage/${b.session_id}`);
    return appResult(res);
  });
}
