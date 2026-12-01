import "server-only";
import { createClient as createSupabaseClient, type SupabaseClient } from "@supabase/supabase-js";
import { requirePublicEnv } from "@/lib/env";
import type { Database } from "@/lib/database.types";
import type { Profile } from "@/lib/auth";

/**
 * D-105: the Flutter app calls /api/app/* routes with its Supabase access token
 * (`Authorization: Bearer <jwt>`) instead of cookies. This client acts as that
 * user, so Row Level Security and auth.uid() in Postgres work exactly as on the website.
 */
export function createBearerClient(accessToken: string): SupabaseClient<Database> {
  const { supabaseUrl, supabaseAnonKey } = requirePublicEnv();
  return createSupabaseClient<Database>(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: `Bearer ${accessToken}` } },
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}

export interface AppUser {
  id: string;
  email: string;
  profile: Profile;
  supabase: SupabaseClient<Database>;
}

const BEARER = /^Bearer ([A-Za-z0-9._-]{20,4096})$/;

/**
 * The signed-in app user, or null. The token is checked by Supabase Auth
 * (getUser asks the Auth server, so a forged or expired token is refused).
 * Never logs the token.
 */
export async function getAppUser(request: Request): Promise<AppUser | null> {
  const m = BEARER.exec(request.headers.get("authorization") ?? "");
  if (!m) return null;
  const supabase = createBearerClient(m[1]);
  const { data, error } = await supabase.auth.getUser(m[1]);
  if (error || !data.user) return null;
  const { data: profile } = await supabase.from("profiles").select("*").eq("id", data.user.id).maybeSingle();
  if (!profile) return null;
  return { id: data.user.id, email: data.user.email ?? profile.email ?? "", profile, supabase };
}
