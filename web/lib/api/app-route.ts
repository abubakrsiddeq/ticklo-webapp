import "server-only";
import type { ActionResult } from "@/lib/errors";
import { getAppUser, type AppUser } from "@/lib/supabase/bearer";

/**
 * D-105: shared plumbing for the Flutter app's /api/app/* routes.
 *
 * - The caller proves who they are with their Supabase access token (Bearer).
 * - Suspended accounts are refused (AUTH-09), like requireUser on the website.
 * - Answers are JSON. Business results use the website's ActionResult shape
 *   ({ ok, error, fieldErrors }) with HTTP 200; HTTP errors are only for
 *   "not logged in" (401), "suspended" (403), bad input (400) and rate limits (429).
 * - Responses are never cached (private, per user).
 */
export function appJson(body: unknown, status = 200): Response {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
}

export const appResult = <T>(result: ActionResult<T>): Response => appJson(result);

export async function withAppUser(request: Request, handler: (user: AppUser) => Promise<Response>): Promise<Response> {
  const user = await getAppUser(request);
  if (!user) return appJson({ ok: false, error: "Please log in again.", code: "not_authenticated" }, 401);
  if (user.profile.is_suspended) return appJson({ ok: false, error: "Your account is suspended.", code: "suspended" }, 403);
  try {
    return await handler(user);
  } catch (e) {
    console.error("app route error", e instanceof Error ? e.message : "unknown");
    return appJson({ ok: false, error: "Something went wrong. Please try again." }, 500);
  }
}

/** Reads a JSON body of at most `maxBytes`, or null. */
export async function readAppJson<T>(request: Request, maxBytes = 64_000): Promise<T | null> {
  const length = Number(request.headers.get("content-length") ?? "0");
  if (length > maxBytes) return null;
  try {
    const text = await request.text();
    if (text.length > maxBytes) return null;
    return JSON.parse(text) as T;
  } catch {
    return null;
  }
}

export const tooMany = (message = "Too many tries. Please wait a few minutes.") =>
  appJson({ ok: false, error: message, code: "rate_limited" }, 429);
