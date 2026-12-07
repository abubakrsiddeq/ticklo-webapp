import "server-only";
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";
import { requirePublicEnv } from "@/lib/env";
import type { Database } from "@/lib/database.types";
import { appAccessToken } from "@/lib/supabase/app-token";
import { createBearerClient } from "@/lib/supabase/bearer";

/**
 * Supabase client for Server Components, Server Actions and Route Handlers.
 * Acts as the signed-in user, so Row Level Security applies.
 * Create a new one per request (never share across requests).
 */
export async function createClient() {
  // Read cookies first: this marks the route as dynamic (rendered per request).
  const cookieStore = await cookies();
  // D-133: an app request through /api/app/action acts as the app user (Bearer token).
  const appToken = appAccessToken();
  if (appToken) return createBearerClient(appToken) as unknown as ReturnType<typeof cookieClient>;
  return cookieClient(cookieStore);
}

function cookieClient(cookieStore: Awaited<ReturnType<typeof cookies>>) {
  const { supabaseUrl, supabaseAnonKey } = requirePublicEnv();
  return createServerClient<Database>(supabaseUrl, supabaseAnonKey, {
    cookies: {
      getAll() {
        return cookieStore.getAll();
      },
      setAll(cookiesToSet) {
        try {
          cookiesToSet.forEach(({ name, value, options }) => cookieStore.set(name, value, options));
        } catch {
          // Called from a Server Component: cookies are read-only there.
          // proxy.ts refreshes the session, so this is safe to ignore.
        }
      },
    },
  });
}

export type ServerSupabase = Awaited<ReturnType<typeof createClient>>;
