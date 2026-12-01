#!/usr/bin/env node
/**
 * Creates the two app store review accounts (D-109) in the Supabase project from
 * web/.env.local, with confirmed emails and new random passwords:
 *
 *   - student:  ticklopakistan+review-student@gmail.com
 *   - gate:     ticklopakistan+review-gate@gmail.com
 *
 *   cd web && node scripts/create-review-accounts.mjs
 *
 * Running it again gives both accounts NEW passwords (update the store consoles).
 * The passwords are printed once and never saved. Plus-addresses deliver to the
 * TickLO support inbox, so booking emails to the reviewers arrive there.
 * Needs NEXT_PUBLIC_SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in .env.local.
 */
import { randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";
import { createClient } from "@supabase/supabase-js";

const env = Object.fromEntries(
  readFileSync(new URL("../.env.local", import.meta.url), "utf8")
    .split("\n")
    .filter((l) => /^[A-Z_]+=/.test(l))
    .map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1).replace(/^"|"$/g, "")]),
);

const ACCOUNTS = [
  { key: "student", email: "ticklopakistan+review-student@gmail.com", name: "App Review Student" },
  { key: "gate", email: "ticklopakistan+review-gate@gmail.com", name: "App Review Gate" },
];
// The company number shown on the website's Contact page, so checkout does not ask the reviewer.
const PHONE = "+923206068300";

/** 16 characters: letters and digits (always at least one of each), easy to type in a console. */
function newPassword() {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789";
  for (;;) {
    const bytes = randomBytes(16);
    const pw = Array.from(bytes, (b) => alphabet[b % alphabet.length]).join("");
    if (/[A-Za-z]/.test(pw) && /\d/.test(pw)) return pw;
  }
}

const admin = createClient(env.NEXT_PUBLIC_SUPABASE_URL, env.SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

const results = [];
for (const a of ACCOUNTS) {
  const password = newPassword();
  let userId;
  const { data: created, error: createError } = await admin.auth.admin.createUser({
    email: a.email,
    password,
    email_confirm: true,
    user_metadata: { full_name: a.name },
  });
  if (created?.user) {
    userId = created.user.id;
  } else {
    const { data: existing } = await admin.from("profiles").select("id").eq("email", a.email).maybeSingle();
    if (!existing) throw new Error(`Could not create ${a.email}: ${createError?.message}`);
    userId = existing.id;
    const { error } = await admin.auth.admin.updateUserById(userId, {
      password,
      email_confirm: true,
      user_metadata: { full_name: a.name },
    });
    if (error) throw error;
  }
  const { error: profileError } = await admin
    .from("profiles")
    .update({ full_name: a.name, phone: PHONE, is_suspended: false })
    .eq("id", userId);
  if (profileError) throw profileError;
  results.push({ ...a, userId, password, created: Boolean(created?.user) });
}

console.log("\nReview accounts (passwords are shown only now):\n");
for (const r of results) {
  console.log(`${r.key.padEnd(8)} ${r.created ? "created " : "updated "} ${r.email}  ${r.password}  (user ${r.userId})`);
}
console.log("");
