import { appJson, appResult, readAppJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { rateLimit } from "@/lib/rate-limit";
import { sendEmail } from "@/lib/emails/send";
import { CONTACT } from "@/lib/site";
import { fieldErrors } from "@/lib/validation/common";
import { contactSchema, topicLabel } from "@/lib/validation/contact";
import ContactMessageEmail from "@/emails/contact-message";

export const dynamic = "force-dynamic";

/**
 * D-111: "Contact us" from the app's Settings and help. Same email as the website's contact
 * page (to TickLO support, Reply-To the sender); name, email and phone come from the account.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`contact:user:${user.id}`, 3, 3600))) {
      return tooMany(`You have sent several messages already. Please wait an hour or email us at ${CONTACT.supportEmail}.`);
    }
    const body = await readAppJson<{ topic?: unknown; message?: unknown }>(request, 8_000);
    if (!body) return appJson({ ok: false, error: "Bad request." }, 400);
    const parsed = contactSchema.safeParse({
      name: user.profile.full_name ?? "",
      email: user.email,
      phone: user.profile.phone ?? "",
      topic: typeof body.topic === "string" ? body.topic : "other",
      message: typeof body.message === "string" ? body.message : "",
    });
    if (!parsed.success) {
      const errs = fieldErrors(parsed.error);
      if (errs.name || errs.email) return appResult({ ok: false, error: "Add your full name in your profile first." });
      return appResult({ ok: false, error: errs.message ?? errs.topic ?? "Please check your message.", fieldErrors: errs });
    }
    const v = parsed.data;
    const topic = topicLabel(v.topic);
    const res = await sendEmail({
      to: CONTACT.supportEmail,
      replyTo: v.email,
      subject: `Contact: ${topic} (${v.name}, app)`,
      template: "contact-message",
      react: ContactMessageEmail({ name: v.name, email: v.email, phone: user.profile.phone ?? null, topic, message: v.message, account: user.email }),
    });
    if (!res.ok) return appResult({ ok: false, error: `We could not send your message right now. Please email us at ${CONTACT.supportEmail}.` });
    return appResult({ ok: true, message: "Message sent" });
  });
}
