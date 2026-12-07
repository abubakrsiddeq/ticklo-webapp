import { appJson, tooMany, withAppUser } from "@/lib/api/app-route";
import { APP_ACTIONS } from "@/lib/api/app-actions";
import { navigationOf, readActionCall } from "@/lib/api/app-action-call";
import { rateLimit } from "@/lib/rate-limit";
import { runAsAppUser } from "@/lib/supabase/app-token";

export const dynamic = "force-dynamic";

/**
 * D-133: POST /api/app/action runs one website action for the Flutter app
 * (organizer dashboard and TickLO admin), as the app user.
 * Body: { "name": "orders.approve", "args": ["tech-society", "<order id>"] }
 * or multipart with "$name", "$args" (JSON, "$form" where the FormData goes) and the form fields.
 * Answer: the action's own result ({ ok, error, fieldErrors, data }), plus
 * "redirect" when the website would have gone to another page.
 */
export async function POST(request: Request) {
  return withAppUser(request, async (user) => {
    if (!(await rateLimit(`app-action:${user.id}`, 300, 60))) return tooMany();
    const call = await readActionCall(request, (name) => Object.prototype.hasOwnProperty.call(APP_ACTIONS, name));
    if (!call) return appJson({ ok: false, error: "Bad request.", code: "bad_request" }, 400);
    const token = (request.headers.get("authorization") ?? "").slice("Bearer ".length);
    try {
      const result = await runAsAppUser(token, () => APP_ACTIONS[call.name](...call.args));
      return appJson(result ?? { ok: true });
    } catch (e) {
      const nav = navigationOf(e);
      if (nav?.redirect) return appJson({ ok: true, redirect: nav.redirect });
      if (nav?.notFound) return appJson({ ok: false, error: "We could not find that.", code: "not_found" });
      throw e;
    }
  });
}
