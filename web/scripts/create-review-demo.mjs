#!/usr/bin/env node
/**
 * Sets up the app store review demo (D-125) in the Supabase project from web/.env.local:
 *
 *   - "TickLO Demo Society (test)": approved, no university, owner = the TickLO admin
 *     (OWNER_EMAIL below) so the owner can approve the reviewer's paid booking
 *   - the gate review account on its team as gate volunteer (scanner)
 *   - "TickLO Demo Night (test event)": published, public, about 6 weeks ahead, with a
 *     Free pass (Rs 0) and a Standard ticket (Rs 500), a generated poster and a clearly
 *     fake "do not pay" bank account
 *   - the gate account added to the event (Event day > scan), the student account holding
 *     one confirmed Free pass so My tickets already shows a QR
 *
 *   cd web && node scripts/create-review-demo.mjs
 *
 * Safe to run again: it finds what exists by slug, moves the event date forward
 * (run it before every store submission) and books the free ticket only once.
 * Sends no emails (it writes the database directly, not through the website).
 * Needs NEXT_PUBLIC_SUPABASE_URL, NEXT_PUBLIC_SUPABASE_ANON_KEY and
 * SUPABASE_SERVICE_ROLE_KEY in .env.local, and the accounts from
 * create-review-accounts.mjs.
 */
import { randomUUID } from "node:crypto";
import { readFileSync } from "node:fs";
import sharp from "sharp";
import { createClient } from "@supabase/supabase-js";

const env = Object.fromEntries(
  readFileSync(new URL("../.env.local", import.meta.url), "utf8")
    .split("\n")
    .filter((l) => /^[A-Z_]+=/.test(l))
    .map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1).replace(/^"|"$/g, "")]),
);

const STUDENT_EMAIL = "ticklopakistan+review-student@gmail.com";
const GATE_EMAIL = "ticklopakistan+review-gate@gmail.com";
const ORG_SLUG = "ticklo-demo-society";
const EVENT_SLUG = "ticklo-demo-night";
const DAYS_AHEAD = 42;

const admin = createClient(env.NEXT_PUBLIC_SUPABASE_URL, env.SUPABASE_SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});

function must({ data, error }, what) {
  if (error) throw new Error(`${what}: ${error.message}`);
  return data;
}

async function profileByEmail(email) {
  const row = must(await admin.from("profiles").select("id").eq("email", email).maybeSingle(), email);
  if (!row) throw new Error(`No account ${email}. Run create-review-accounts.mjs first.`);
  return row.id;
}

// ---- accounts --------------------------------------------------------------
const studentId = await profileByEmail(STUDENT_EMAIL);
const gateId = await profileByEmail(GATE_EMAIL);
const admins = must(
  await admin.from("profiles").select("id").eq("is_admin", true).order("created_at").limit(1),
  "admin",
);
if (!admins.length) throw new Error("No TickLO admin account found.");
const ownerId = admins[0].id;

// ---- society ---------------------------------------------------------------
const now = new Date().toISOString();
let org = must(await admin.from("organizations").select("id").eq("slug", ORG_SLUG).maybeSingle(), "org");
const orgFields = {
  name: "TickLO Demo Society (test)",
  type: "society",
  university_id: null,
  about:
    "A test society used by app store reviewers to try TickLO. It is not a real society and its events are not real.",
  status: "approved",
  reviewed_by: ownerId,
  reviewed_at: now,
  review_note: "App store review demo (D-125).",
};
if (!org) {
  org = must(
    await admin
      .from("organizations")
      .insert({ slug: ORG_SLUG, created_by: ownerId, ...orgFields })
      .select("id")
      .single(),
    "create org",
  );
} else {
  must(await admin.from("organizations").update(orgFields).eq("id", org.id), "update org");
}

// Team: the admin as owner (only if the society has no owner yet), the gate account as scanner.
const owner = must(
  await admin.from("organization_members").select("user_id").eq("org_id", org.id).eq("role", "owner").maybeSingle(),
  "owner",
);
if (!owner) {
  must(
    await admin.from("organization_members").insert({ org_id: org.id, user_id: ownerId, role: "owner" }),
    "add owner",
  );
}
must(
  await admin
    .from("organization_members")
    .upsert({ org_id: org.id, user_id: gateId, role: "scanner" }, { onConflict: "org_id,user_id" }),
  "add gate volunteer",
);

// ---- payment account (fake, says so) ----------------------------------------
let account = must(
  await admin.from("payment_accounts").select("id").eq("org_id", org.id).limit(1).maybeSingle(),
  "account",
);
if (!account) {
  account = must(
    await admin
      .from("payment_accounts")
      .insert({
        org_id: org.id,
        kind: "bank",
        bank_name: "Demo Bank (test, do not pay)",
        account_title: "TickLO Demo Society (test)",
        account_number: "0000 0000 0000 0000",
        is_active: true,
      })
      .select("id")
      .single(),
    "create account",
  );
}

// ---- poster ----------------------------------------------------------------
async function makePoster(startsAt) {
  const day = new Intl.DateTimeFormat("en-GB", {
    weekday: "short",
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Asia/Karachi",
  }).format(startsAt);
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="1350" viewBox="0 0 1080 1350">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#0B1F3A"/><stop offset="1" stop-color="#0B7D47"/></linearGradient></defs>
  <rect width="1080" height="1350" fill="url(#g)"/>
  <circle cx="900" cy="220" r="260" fill="#3DDC97" opacity="0.18"/>
  <circle cx="120" cy="1180" r="300" fill="#0F9D58" opacity="0.25"/>
  <rect x="90" y="140" width="250" height="64" rx="32" fill="#3DDC97"/>
  <text x="215" y="183" font-family="Helvetica, Arial, sans-serif" font-size="30" font-weight="700" fill="#0B1F3A" text-anchor="middle">TEST EVENT</text>
  <text x="90" y="430" font-family="Helvetica, Arial, sans-serif" font-size="120" font-weight="800" fill="#FFFFFF">TickLO</text>
  <text x="90" y="560" font-family="Helvetica, Arial, sans-serif" font-size="120" font-weight="800" fill="#FFFFFF">Demo Night</text>
  <text x="90" y="660" font-family="Helvetica, Arial, sans-serif" font-size="44" fill="#3DDC97">${day}  ·  6:00 PM</text>
  <text x="90" y="1060" font-family="Helvetica, Arial, sans-serif" font-size="36" fill="#FFFFFF" opacity="0.85">For app store review only.</text>
  <text x="90" y="1115" font-family="Helvetica, Arial, sans-serif" font-size="36" fill="#FFFFFF" opacity="0.85">Not a real event. Please do not pay.</text>
  <text x="90" y="1250" font-family="Helvetica, Arial, sans-serif" font-size="32" font-weight="700" fill="#3DDC97">TickLO Demo Society (test)</text>
</svg>`;
  const jpg = await sharp(Buffer.from(svg)).jpeg({ quality: 88 }).toBuffer();
  const path = `${org.id}/${randomUUID()}.jpg`;
  must(await admin.storage.from("posters").upload(path, jpg, { contentType: "image/jpeg" }), "upload poster");
  return admin.storage.from("posters").getPublicUrl(path).data.publicUrl;
}

// ---- event -----------------------------------------------------------------
// 6:00 PM to 10:00 PM Pakistan time (UTC+5), DAYS_AHEAD days from today.
const startsAt = new Date();
startsAt.setUTCDate(startsAt.getUTCDate() + DAYS_AHEAD);
startsAt.setUTCHours(13, 0, 0, 0);
const endsAt = new Date(startsAt.getTime() + 4 * 3600 * 1000);
const posterUrl = await makePoster(startsAt);

let event = must(
  await admin.from("events").select("id,poster_url").eq("org_id", org.id).eq("slug", EVENT_SLUG).maybeSingle(),
  "event",
);
const eventFields = {
  name: "TickLO Demo Night (test event)",
  description:
    "This is a test event for app store reviewers. It is not a real event and nothing happens at the venue.\n\n" +
    "Try it: book the Free pass to get a QR ticket at once. The Standard ticket shows the paid flow: the " +
    "society's account, a reference code and the payment screenshot upload. Please do not send money; the " +
    "account is not real.",
  venue: "Demo Hall (test event, no real venue)",
  starts_at: startsAt.toISOString(),
  ends_at: endsAt.toISOString(),
  capacity: 500,
  visibility: "public",
  max_tickets_per_order: 2,
  status: "published",
  format: "single",
  poster_url: posterUrl,
  reviewed_by: ownerId,
  reviewed_at: now,
  submitted_at: now,
  published_at: now,
  cancelled_at: null,
  cancel_reason: null,
  sales_paused_at: null,
  sales_paused_reason: null,
};
let oldPoster = null;
if (!event) {
  event = must(
    await admin
      .from("events")
      .insert({ org_id: org.id, slug: EVENT_SLUG, created_by: ownerId, ...eventFields })
      .select("id")
      .single(),
    "create event",
  );
} else {
  oldPoster = event.poster_url;
  must(await admin.from("events").update(eventFields).eq("id", event.id), "update event");
}
// Remove the previous generated poster so re-runs do not pile up files.
const marker = "/storage/v1/object/public/posters/";
if (oldPoster?.includes(marker) && oldPoster.includes(org.id)) {
  await admin.storage.from("posters").remove([oldPoster.split(marker)[1]]);
}

must(
  await admin
    .from("event_payment_accounts")
    .upsert({ event_id: event.id, payment_account_id: account.id }, { onConflict: "event_id,payment_account_id" }),
  "link account",
);

// ---- ticket types ----------------------------------------------------------
const TYPES = [
  { name: "Free pass", description: "Free entry. Confirmed at once with a QR ticket.", price_paisa: 0, sort_order: 0 },
  {
    name: "Standard",
    description: "Shows the paid flow. Test only, please do not pay.",
    price_paisa: 50000,
    sort_order: 1,
  },
];
const existingTypes = must(await admin.from("ticket_types").select("id,name").eq("event_id", event.id), "types");
const typeIds = {};
for (const t of TYPES) {
  const fields = {
    ...t,
    quantity: 250,
    sale_starts_at: null,
    sale_ends_at: null,
    requires_student_card: false,
    early_price_paisa: null,
    early_until: null,
  };
  const found = existingTypes.find((x) => x.name === t.name);
  if (found) {
    must(await admin.from("ticket_types").update(fields).eq("id", found.id), `update ${t.name}`);
    typeIds[t.name] = found.id;
  } else {
    const row = must(
      await admin.from("ticket_types").insert({ event_id: event.id, ...fields }).select("id").single(),
      `create ${t.name}`,
    );
    typeIds[t.name] = row.id;
  }
}

// ---- gate volunteer on the event ---------------------------------------------
must(
  await admin.from("event_staff").upsert(
    {
      event_id: event.id,
      user_id: gateId,
      role: "scanner",
      assigned_by: ownerId,
      expires_at: new Date(endsAt.getTime() + 6 * 3600 * 1000).toISOString(),
    },
    { onConflict: "event_id,user_id" },
  ),
  "add gate volunteer to event",
);

// ---- the student's free ticket -----------------------------------------------
const held = must(
  await admin
    .from("tickets")
    .select("id")
    .eq("event_id", event.id)
    .eq("owner_id", studentId)
    .neq("status", "cancelled")
    .limit(1),
  "student tickets",
);
let booked = "already had a ticket";
if (!held.length) {
  // Book as the student through the same create_order the app uses, without touching the
  // password: a one-time login link made by the admin API (no email is sent).
  const link = must(
    await admin.auth.admin.generateLink({ type: "magiclink", email: STUDENT_EMAIL }),
    "student login link",
  );
  const student = createClient(env.NEXT_PUBLIC_SUPABASE_URL, env.NEXT_PUBLIC_SUPABASE_ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  must(
    await student.auth.verifyOtp({ type: "magiclink", token_hash: link.properties.hashed_token }),
    "student login",
  );
  const order = must(
    await student.rpc("create_order", {
      p_event_id: event.id,
      p_items: [{ ticket_type_id: typeIds["Free pass"], quantity: 1 }],
    }),
    "book free ticket",
  );
  await student.auth.signOut({ scope: "local" });
  booked = `order ${order?.ref_code ?? order?.order_id ?? ""} status ${order?.status ?? "?"}`;
}

console.log(`
Review demo ready:
  society  ${ORG_SLUG}  (${org.id})
  event    ${EVENT_SLUG}  ${startsAt.toISOString()}  (${event.id})
  link     https://ticklo.bkrtechsolutions.com/e/${ORG_SLUG}/${EVENT_SLUG}
  gate     ${GATE_EMAIL} on the team and the event
  student  ${STUDENT_EMAIL}: ${booked}
`);
