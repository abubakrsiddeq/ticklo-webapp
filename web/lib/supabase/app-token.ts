import "server-only";
import { AsyncLocalStorage } from "node:async_hooks";

/**
 * D-133: while the Flutter app runs a website action through /api/app/action,
 * the request carries the app user's Supabase access token instead of the
 * session cookie. createClient() and getSession() read it from here, so the
 * action runs as that user with the same Row Level Security, checks, emails
 * and audit as on the website.
 *
 * Only that route sets it. Every other request (all website pages, forms and
 * server actions from the browser) never has a token here and keeps using cookies.
 */
const store = new AsyncLocalStorage<string>();

export function runAsAppUser<T>(accessToken: string, fn: () => Promise<T>): Promise<T> {
  return store.run(accessToken, fn);
}

export function appAccessToken(): string | null {
  return store.getStore() ?? null;
}
