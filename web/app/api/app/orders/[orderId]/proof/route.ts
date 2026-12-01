import { revalidatePath } from "next/cache";
import { z } from "zod";
import { appJson, appResult, tooMany, withAppUser } from "@/lib/api/app-route";
import { getPaymentProvider } from "@/lib/payments";
import { clientIp, rateLimit } from "@/lib/rate-limit";

export const dynamic = "force-dynamic";

// Screenshot + student card are 5 MB each at most (checked again per file); a little room for the form.
const MAX_BODY_BYTES = 11 * 1024 * 1024;

/**
 * D-105: the app uploads the payment screenshot (multipart form: screenshot, student_card,
 * transaction_id, sender_name, payment_account_id). Exactly the website's path (PAY-04..PAY-09):
 * the SERVER reads the file, checks its real type and size, computes the image hash for
 * duplicate detection, stores it privately and calls the service-role-only submit_payment_proof.
 * Nothing the app says about the file is trusted.
 */
export async function POST(request: Request, { params }: { params: Promise<{ orderId: string }> }) {
  const { orderId } = await params;
  return withAppUser(request, async (user) => {
    if (!z.string().uuid().safeParse(orderId).success) return appJson({ ok: false, error: "Order not found." }, 400);
    if (!(await rateLimit(`proof:user:${user.id}`, 10, 3600)) || !(await rateLimit(`proof:ip:${await clientIp()}`, 30, 3600))) {
      return tooMany("Too many uploads. Please wait a while and try again.");
    }
    const length = Number(request.headers.get("content-length") ?? "0");
    if (!length || length > MAX_BODY_BYTES) {
      return appJson({ ok: false, error: "The photos are too big. Each must be 5 MB or smaller." }, 400);
    }
    let form: FormData;
    try {
      form = await request.formData();
    } catch {
      return appJson({ ok: false, error: "Bad request." }, 400);
    }

    const result = await getPaymentProvider().submitProof({ userId: user.id, orderId, form });
    if (!result.ok) return appResult({ ok: false, error: result.error, fieldErrors: result.fieldErrors });
    revalidatePath(`/checkout/${orderId}`);
    revalidatePath("/me/tickets");
    return appResult({ ok: true, data: { possibleDuplicate: result.possibleDuplicate } });
  });
}
