import { after } from "next/server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { appJson, appResult, withAppUser } from "@/lib/api/app-route";
import { fail } from "@/lib/errors";
import { runWaitlist } from "@/lib/waitlist";

export const dynamic = "force-dynamic";

/** D-111: the lead withdraws a team from the app (same as withdrawTeam on the website). */
export async function POST(request: Request, { params }: { params: Promise<{ registrationId: string }> }) {
  const { registrationId } = await params;
  return withAppUser(request, async (user) => {
    if (!z.string().uuid().safeParse(registrationId).success) return appJson({ ok: false, error: "Not allowed." }, 400);
    const { error } = await user.supabase.rpc("withdraw_team_registration", { p_registration_id: registrationId });
    if (error) return appResult(fail(error));
    after(() => runWaitlist()); // D-071: a place may have opened
    revalidatePath("/me/tickets");
    return appResult({ ok: true });
  });
}
