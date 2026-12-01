import { after } from "next/server";
import { revalidatePath } from "next/cache";
import { z } from "zod";
import { appJson, appResult, withAppUser } from "@/lib/api/app-route";
import { fail } from "@/lib/errors";
import { runWaitlist } from "@/lib/waitlist";

export const dynamic = "force-dynamic";

/**
 * D-105: the buyer cancels an unpaid booking from the app (same as cancelBooking on the
 * website, D-064). cancel_my_order checks it is their own order and still unpaid.
 */
export async function POST(request: Request, { params }: { params: Promise<{ orderId: string }> }) {
  const { orderId } = await params;
  return withAppUser(request, async (user) => {
    if (!z.string().uuid().safeParse(orderId).success) return appJson({ ok: false, error: "Order not found." }, 400);
    const { error } = await user.supabase.rpc("cancel_my_order", { p_order_id: orderId });
    if (error) return appResult(fail(error));
    after(() => runWaitlist()); // D-071: a place may have opened
    revalidatePath("/me/tickets");
    return appResult({ ok: true });
  });
}
