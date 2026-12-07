/**
 * D-133: reading an app action call (pure, no server imports, so it is unit tested).
 */
/** Marks where a FormData argument goes in a multipart call's args. */
export const FORM_ARG = "$form";

export interface ActionCall {
  name: string;
  args: unknown[];
}

const NAME = /^[a-z]+\.[A-Za-z]+$/;
const MAX_ARGS = 6;

/**
 * Reads { name, args } from JSON, or from multipart (fields "$name" and
 * "$args" as JSON; every other field and file becomes the FormData that
 * replaces the "$form" argument). Null when the request is malformed.
 */
export async function readActionCall(
  request: Request,
  isKnown: (name: string) => boolean,
  maxJsonBytes = 1_000_000,
): Promise<ActionCall | null> {
  const type = request.headers.get("content-type") ?? "";
  let name: unknown;
  let args: unknown;
  let form: FormData | null = null;
  try {
    if (type.startsWith("multipart/form-data")) {
      const data = await request.formData();
      name = data.get("$name");
      args = JSON.parse(String(data.get("$args") ?? "[]"));
      form = new FormData();
      for (const [k, v] of data.entries()) if (k !== "$name" && k !== "$args") form.append(k, v);
    } else {
      const length = Number(request.headers.get("content-length") ?? "0");
      if (length > maxJsonBytes) return null;
      const text = await request.text();
      if (text.length > maxJsonBytes) return null;
      const body = JSON.parse(text) as { name?: unknown; args?: unknown };
      name = body.name;
      args = body.args ?? [];
    }
  } catch {
    return null;
  }
  if (typeof name !== "string" || !NAME.test(name) || !Array.isArray(args) || args.length > MAX_ARGS) return null;
  if (!isKnown(name)) return null;
  const filled = args.map((a) => (a === FORM_ARG ? (form ?? new FormData()) : a));
  return { name, args: filled };
}

/** A redirect() or notFound() thrown by an action, as data (the app navigates itself). */
export function navigationOf(e: unknown): { redirect?: string; notFound?: boolean } | null {
  const digest = typeof e === "object" && e !== null && "digest" in e ? String((e as { digest: unknown }).digest) : "";
  if (digest.startsWith("NEXT_REDIRECT;")) return { redirect: digest.split(";")[2] ?? "/" };
  if (digest.startsWith("NEXT_HTTP_ERROR_FALLBACK;404") || digest === "NEXT_NOT_FOUND") return { notFound: true };
  return null;
}
