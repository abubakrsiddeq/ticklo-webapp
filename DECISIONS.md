# TickLO – Decisions log

Decisions taken while building v1 where the requirements doc was silent, ambiguous,
or technically impossible as written. Newest decisions are appended at the bottom.
IDs in brackets refer to the requirements doc (e.g. PAY-09).

---

## D-001 Repo layout
- The Next.js app lives in `web/` (as the doc's folder structure says), the Supabase
  project (migrations, seed, Edge Functions) lives in `supabase/` at the repo root so the
  future Flutter app can share it.
- Hostinger: set the Node.js app "root directory" to `web/` (build `npm run build`,
  start `npm run start`).

## D-002 Next.js version
- Next.js 16.4.6 (latest stable on 2026-11-26), React 19.3, Tailwind CSS 4, shadcn/ui
  (Radix base, "nova" preset), Lucide icons.
- Next 16 renamed `middleware.ts` to `proxy.ts`; the session refresh lives in `web/proxy.ts`.

## D-003 Cache Components switched off
- `create-next-app` enables `cacheComponents`. Almost every TickLO page reads the Supabase
  session cookie (header, tickets, dashboards), which under Cache Components must be pushed
  behind `<Suspense>` everywhere or it is a build error. We use the classic dynamic
  rendering model instead (pages that read cookies render per request). It can be enabled
  later for the public event pages if speed requires it.

## D-004 Money/ticket logic in Postgres functions (RPC), secrets in Edge Functions
- The doc says "paise aur tickets wala kaam Edge Functions ko call karke" so that the
  Flutter app can reuse it. We put the money/ticket state machine (create order with holds,
  submit proof, approve/reject, check-in, expiry) in **Postgres functions** instead:
  they run in one transaction with row locks (no overselling, no double approval, atomic
  check-in), and both Next.js and Flutter call them the same way (`supabase.rpc(...)`).
- Edge Functions are used where a secret or the user's JWT must be checked outside the DB:
  `ticket-token` (signs rotating QR tokens; the signing key exists only there – NFR-06),
  `scan-verify` (verifies the token and calls the atomic check-in), and `release-holds`
  (optional HTTP trigger for hold expiry; pg_cron also runs it every minute).
- Payment proof upload goes through a Next.js server action (`web/lib/payments/manual.ts`)
  because the server must compute the image hash itself (a browser could lie about it).
  Only the service role can call `submit_payment_proof`.

## D-005 Order reference code
- Format `TL-` + 6 digits (e.g. `TL-048213`), unique across all orders. The doc example
  `TL-4821` has only 4 digits which would collide after a few thousand orders.

## D-006 One ticket type or many per order
- An order can contain several ticket types (quantity per type); the per-order limit
  (default 5) applies to the total. Student card is required if any type in the order
  requires it.

## D-007 One open booking per event
- A user can have at most one unpaid ("awaiting payment") order per event at a time. If
  they press Book again they are taken to the existing order. This stops one account from
  holding a whole event's stock. Student cancellation is out of scope (doc), so an
  unwanted unpaid order simply expires after 60 minutes.

## D-008 Rejected orders and holds
- Rule 1 says the hold lasts until the organizer approves or rejects. After a rejection
  the tickets go back to stock. When the student uploads a new screenshot (PAY-08) the
  order goes back to "under review" only if the sale is still open AND the tickets are
  still available; otherwise they get a clear "sold out / sale closed" error.

## D-009 Free tickets that require a student card
- PAY-12 (free ticket = issued instantly) and PAY-04 (card photo when the type requires
  it) conflict for a free type with "student card required". Such orders go through the
  normal review flow with only the card photo (no screenshot/transaction ID); fully free
  orders without a card requirement are approved instantly.

## D-010 Duplicate detection uses an exact image hash
- PAY-09 "image hash" = SHA-256 of the uploaded file bytes, computed on the server.
  Perceptual hashes were rejected: bank receipt screenshots from the same app look almost
  identical, so they would flag honest students constantly. A re-compressed copy of the
  same screenshot is not caught by SHA-256, but the transaction ID check still catches it.
  Transaction IDs are normalised (upper-case, only letters and digits) before comparing.

## D-011 Ticket type edits after booking (ORG-07, rule 7)
- Once a ticket type has any non-expired order: price and "student card required" are
  locked, the type cannot be deleted, and quantity can change but never below the number
  already sold or held. (The doc only says "quantity badha sakte hain"; allowing a
  decrease down to what is sold/held is safe and fixes typos.)

## D-012 Who can scan
- `/scan` is open to users with an unexpired scanner assignment for a published event
  (event_staff, expires 6 h after the event ends – ORG-10) **and** to the society's owner
  and members for their own events (they can already do everything else for the event).

## D-013 QR token format
- `T1.<ticket uuid, base64url>.<issued-at unix seconds, base36>.<HMAC-SHA256 truncated to
  128 bits, base64url>` (~56 characters → a small, fast-to-scan QR). Only IDs and time,
  no personal data (NFR-06). The browser asks `ticket-token` for a new token every 30 s;
  `scan-verify` accepts tokens up to 60 s old by server time (rule 8), 5 s future skew.
- An expired token (e.g. a screenshot) shows red **"Not valid here"** (as the acceptance
  criteria say), with a second line "QR code expired – ask for the live ticket".

## D-014 Uploads
- All uploads (posters, logos, avatars, payment screenshots, student cards, society proof)
  go through server actions, which check type (by magic bytes) and size (5 MB), then write
  to Storage with the service role. Posters and logos are re-encoded to JPEG (max 1600 px)
  with `sharp` to keep pages light (NFR-02); `next/image` then serves WebP. JPEG (not
  WebP) is stored so WhatsApp/Instagram link previews always work (EVT-04).
- Storage policies are still written so a future Flutter app can upload directly.

## D-015 Rate limiting (NFR-05)
- Supabase Auth already rate-limits sign-in/sign-up per IP. On top of that our server
  actions use a small Postgres-backed limiter (`rate_limit_hit`) for login, signup,
  password reset, payment proof submission and invites.

## D-016 Brand green and contrast (NFR-10 vs NFR-12)
- White text on the logo green #0F9D58 is only ~3.4:1 (fails WCAG AA for normal text). Buttons
  and green text use a darker shade `#0B7D47` ("brand-strong", ~5.3:1); #0F9D58 is kept for
  large accents, icons and the logo.

## D-017 Per-ticket links (TKT-05)
- Every ticket has its own page and QR (`/me/tickets/<id>`) with a "Ticket link" share button.
  The link only opens for the logged-in owner ("login ke saath"); giving a ticket to a friend's
  account would be ticket transfer, which is out of scope for v1. Friends are shown each QR
  separately from the buyer's phone.

## D-018 Who decides payments
- Only the event's organizers (owner/member) approve or reject payments. Admins see
  everything, handle disputes, contact the organizer, suspend fraud accounts and can cancel an
  event, but do not approve payments themselves (money goes to the society, not TickLO).

## D-019 Editing published events
- Organizers can edit a published event's details (time, venue, description, poster) without
  re-approval in v1; ticket type rules (D-011) still apply. Every change is visible on the
  public page at once. Revisit if abused.

## D-020 Report as PDF (ORG-12)
- The report page is print-friendly; "Print / save as PDF" uses the browser. CSV is a real
  download. No server-side PDF library (keeps the Hostinger build light).

## D-021 Offline at the gate (SCN-09)
- Offline scanning is out of scope (Flutter app). When the scanner goes offline it shows a big
  red banner and the manual list, which is cached on the phone for name/code lookup; the actual
  check-in still needs internet so a ticket can never be used twice.

## D-022 Scheduled jobs
- Hold expiry: pg_cron inside Supabase every minute (`expire_stale_orders`). Availability
  ignores expired holds even if the cron is late.
- Reminder emails (EML-04), proof clean-up (NFR-15) and a hold-expiry fallback are HTTP
  endpoints under `/api/cron/*`, protected by `CRON_SECRET`, called by Hostinger cron jobs.

## D-023 Email budget (Resend free plan: 100/day)
- "New screenshot to review" (EML-08) goes only to the society owner, not every member.
- Each recipient gets a separate email (no shared To: lists) so addresses stay private.

## D-024 Auth email links
- Supabase Auth templates in `supabase/templates` use `token_hash` links to `/auth/confirm`,
  which work even if the email is opened on another device. The default Supabase templates also
  work (same-browser PKCE code flow).

## D-025 Account deletion (AUTH-08)
- "Request account deletion" sets a flag that admins see on the overview and users pages; the
  admin deletes the user in the Supabase dashboard after checking open orders (societies may need
  past order records).

## D-026 Proof retention (NFR-15, open question)
- `/api/cron/cleanup-proofs` deletes payment screenshots and student card photos N days after
  the event, where N = `PROOF_RETENTION_DAYS`. Until the period is decided the variable is unset
  and nothing is deleted.

## D-027 Which account the student paid into
- When several accounts are shown, the upload form asks which one the money went to. This makes
  the report "payment account ke hisaab se" (ORG-12) possible and helps organizers find the
  transfer in the right statement.

## D-028 Database types without Docker
- `supabase gen types` needs Docker, so `web/scripts/gen-db-types.mjs` generates
  `web/lib/database.types.ts` in the same format from a local Postgres with the migrations
  applied. With a hosted project the official command can replace it.

## D-029 Universities
- Universities have an email domain field (ADM-07) for future use; it is not used to verify
  students (AUTH-05).

## D-030 Cancelling an event
- Valid tickets → cancelled, unpaid orders → expired, orders under review → rejected with reason
  "Event cancelled". Everyone with an approved order or a payment under review is emailed.

## D-031 Stable links
- Society and event slugs are generated from the name at creation and do not change when the
  name is edited, so shared WhatsApp/Instagram links never break.

## D-032 Live data without Supabase locally
- The local environment has no Docker, so the full stack (Auth, PostgREST, Storage, Realtime,
  Edge Functions) could not be run here. All SQL is covered by DB tests on a real Postgres
  with a Supabase stub; the app passes type-check, lint, unit tests and production build. The
  first run against a real Supabase project is listed as a manual check in PROGRESS.md.

## D-033 Name on each ticket
- All tickets of an order carry the buyer's name (the doc has no per-ticket attendee names and
  ticket transfer is out of scope). Gate volunteers see the ticket type and code too, and the
  holder can show each ticket's QR separately (TKT-05).

## D-034 Applying migrations to the hosted project
- The database password given for the TICkLO project was rejected, so migrations and the seed
  were applied with `supabase db query --linked -f <file>` (Management API, uses the logged-in
  CLI account – no DB password). The versions were then recorded in
  `supabase_migrations.schema_migrations` exactly like `supabase db push` does, so future
  `db push` runs only new migrations.
- Migration `0800_hardening` came from `supabase db advisors`: RLS policies use
  `(select auth.uid())` (evaluated once per query), logged-out visitors can execute only the
  three helpers their policies need, and `can_scan_event` only answers about the caller.

## D-035 Auth email templates on the free tier
- Supabase free tier refuses custom auth email templates while the default email provider is
  used. The templates stay in `supabase/templates` (commented out in `config.toml`); after
  Resend SMTP is configured, uncomment them and run `supabase config push`.

## D-036 Building on Hostinger (old glibc)
- Hostinger's build server has glibc < 2.29; Next 16's native SWC/Turbopack binary needs
  glibc 2.30, so `next build` failed ("Failed to load next.config.ts").
- Production builds now use `next build --webpack` with Next's WebAssembly compiler
  (`@next/swc-wasm-nodejs`, installed as a dependency so nothing is downloaded at build time).
  Turbopack has no WASM version, which is why Webpack is used for builds.
- `next.config.ts` → `next.config.mjs` (a TypeScript config needs the native compiler to load).
- Tailwind runs through PostCSS (`postcss.config.mjs`, `@tailwindcss/postcss`) instead of the
  Turbopack-only loader; works for Webpack builds and Turbopack `next dev`.
- `@img/sharp-wasm32` is installed so sharp (uploads + `next/image`) falls back to WebAssembly if
  its native libvips (needs glibc 2.28) cannot load. Tailwind's oxide/lightningcss binaries only
  need glibc 2.14, so they work natively.
- Verified locally with `NEXT_TEST_WASM=1 npm run build` (forces the WASM compiler), then served
  against the live Supabase project.

## D-037 Admins can change anyone's role
- Asked for by Abubakar: an admin can change any user's role. `/admin/users/<id>` (open from the
  Users list → "Roles") shows the user's TickLO admin access and every society they are in.
- **Platform admin** on/off (`admin_set_platform_admin`). An admin cannot change their own flag,
  so there is always at least one admin left.
- **Society role** owner / member / scanner for any society, including adding the user to a
  society (`admin_set_org_role`). A society keeps exactly one owner: making someone owner turns
  the old owner into a member; the owner cannot be demoted or removed directly.
- **Remove** from a society (`admin_remove_org_member`), also clears their scanner assignments
  for that society's events. Every change is in the audit log.
- Real admin accounts are created with `web/scripts/create-admin.mjs` (service role). Supabase
  Auth on the hosted project needs passwords of 8+ characters.

## D-038 Fast page changes
- Problem: the Supabase project is in Seoul (ap-northeast-2); each round trip took 300–900 ms
  from Pakistan, and every click made ~4 of them one after another (proxy `getUser`, page
  `getUser`, profile, header menu), with no `loading.tsx` – the old page sat frozen ~1.3–1.9 s.
- The project signs JWTs with ES256, so `proxy.ts` and `getSession()` (lib/auth.ts) use
  `auth.getClaims()`: the token is verified locally with the cached public key – no network
  call for a valid session. Expired tokens are still refreshed in the proxy. Suspended users are
  still blocked by `profiles.is_suspended` (checked in `requireUser` and RLS).
- Profile + header menu, society + membership, event + access check, event page + user, and
  My tickets lists now load in parallel.
- `SiteHeader` streams inside `<Suspense>` with a matching shell, and `loading.tsx` skeletons
  sit at each level (root, public, event page, me, ticket, org, society, event dashboard, admin,
  checkout, invite, scan): the new page appears on click and fills in when the data arrives.
- `experimental.staleTimes.dynamic = 30` – pages visited in the last 30 s reopen instantly;
  Server Actions already `revalidatePath` / `router.refresh`, which clears that cache.
- Measured on the production build, logged in: first paint ~20 ms (was 1.3–1.9 s), full page
  0.35–0.9 s.
- Moving the Supabase project closer (e.g. Mumbai ap-south-1) would cut every remaining query
  roughly in half; that needs a new project + data move, so it is listed for Abubakar.

## D-037 Fixed QR per ticket instead of a rotating QR (owner decision, 2026-11-26)
- Abubakar decided to drop the 30-second rotating QR because venues often have no internet.
  Each ticket now has ONE fixed, signed QR: `T2.<ticket id>.<HMAC>` (no time, no personal data).
- The QR is shown on the ticket page without any network call (plus "Download QR"), and the
  confirmation email (EML-03) carries every ticket's QR as an inline image + PNG attachment.
- Trade-off (accepted): a screenshot/forward of the QR is a valid copy. Single use still holds –
  check-in is an atomic `valid → checked_in` update, so only the first scan of any copy gets in;
  the next shows "Already used at …". Students are told not to share their QR.
- This replaces TKT-02/TKT-03 (rotation, countdown), TKT-07's "no QR image in email" and business
  rule 8; acceptance criterion "screenshot after 60 s → Not valid here" no longer applies.
- The signing key `QR_SIGNING_SECRET` is now shared by the Edge Functions and the web server
  (needed to put the QR in emails); NFR-06's "key only in the Edge Function" is relaxed. It is a
  server-only env var, never sent to the browser.
- Legacy rotating `T1` tokens are still verified (with the 60 s limit) but are no longer issued.

## D-039 Printed (paper) tickets (owner request, 2026-11-26)
Abubakar asked for on-the-spot paper tickets: the organizer picks a designed template (Qawwali,
trip, auto show, DJ night …), edits it like Canva, chooses how many, and gets a print-ready PDF
where every ticket has its own QR; at the gate they scan like online tickets and a copy shows
"Already used". He asked for all phases at once. Decisions taken:
- **Same `tickets` table** (`source = 'printed'`, `batch_id`, `serial_no`, no order/owner) so
  scanner, "Already used", live counts, attendee list, CSV and event cancellation work unchanged.
  Batches live in `print_batches` (design JSON stored, so the same PDF can be downloaded again).
- **Same QR** as online tickets (`T2.<id>.<HMAC>`): unforgeable, works offline. Error correction
  level Q for print (a smudge still scans).
- **Capacity:** printed tickets use up the ticket type's quantity (`ticket_type_taken` counts them;
  `create_print_batch` takes the same row lock as `create_order`), so online + printed never
  oversell. Voided printed tickets give their place back. Printed tickets also lock the price
  (it is on the paper) and block deleting the type.
- **Only for approved (published), not-ended events**; sale windows do not apply (gate sales
  happen after online sales close). 1–2000 tickets per batch.
- **Serial numbers** run on per event across batches (batch 2 starts after batch 1), shown as
  `PREFIX-0001` (prefix 1–6 letters/numbers, suggested from the event name). The serial is printed
  under the QR and on the stub, and the scanner's manual list can find it (damaged ticket).
- **QR + "Ticket partner: TickLO" logo are mandatory**: exactly one QR ≥ 20 mm, not rotated, fully
  on the ticket; a TickLO logo ≥ 18 mm wide, ≥ 60 % opacity. Checked in the editor, in the server
  action and again in Postgres (`print_design_problem`) because the browser can be bypassed. The
  renderer always draws QR and logo on top, so nothing can be placed over them.
- **Templates are original vector artwork in code** (11 designs, 180 × 65 mm with a tear-off stub
  for the seller: serial + buyer name/phone). The reference pictures Abubakar sent are stock
  designs (Behance/Graphic Mega) and were not copied.
- **Editor:** Konva (imperative, no react-konva) – one renderer for editor, thumbnails and PDF, so
  what you see is what prints. Self-hosted fonts (@fontsource, incl. Noto Nastaliq Urdu). Long
  event names shrink to fit (`fitHeight`). Uploaded images go to the society's `posters` folder
  (PNG transparency kept); posters are loaded through `/api/print-image` (same-origin, only our
  public buckets) because a canvas with cross-origin images cannot be exported.
- **PDF is built in the browser** (pdf-lib) – no load on Hostinger: artwork rendered once at
  400 DPI with bleed and reused; QR drawn as vector rectangles; serial as real text; texts with
  `{{serial}}`/`{{code}}` rendered at 600 DPI per ticket. Layouts: A4/A3 sheets (2 mm bleed,
  5 mm gap, cut marks, footer with serial range) or one ticket per page with 3 mm bleed (press).
  Measured: 400 tickets ≈ 11 s, 6 MB.
- **Every PDF download is counted and logged** (`record_print_download`); signed tokens are only
  sent for that download. Voided tickets are left out of the PDF.
- **Void** by serial range with a required reason (audit log); no "un-void" (reprint instead).
- **Fix the design after creating** is allowed (`update_print_batch_design`): QR codes belong to
  the tickets, so already printed tickets keep working.
- **Cash is not tracked** in "Collected"; the report shows printed / used / voided / face value.
- My templates: a society can save designs (`ticket_templates`, RLS: organizers of that society).

## D-040 More templates, society logo, fixed-size TickLO logo (owner request, 2026-11-26)
- **Categories** grew from 9 to 16: added Mushaira / Poetry, Gala / Dinner, Convocation / Farewell,
  Workshop, Competition, Exhibition / Expo, Theatre / Comedy (Conference also covers seminars).
- **6 templates per category (96 in total):** the 11 hand-made designs stay; the rest come from six
  modern layouts (Split, Boarding Pass, Glass, Diagonal, Big Type, Minimal) combined with a kit per
  category – two colour palettes, title font, an original vector icon, a background pattern and
  six different headlines (`lib/print/templates-modern.ts`). Generating them from layouts keeps
  every design consistent and easy to fix in one place.
- **Society logo:** new `{{logo}}` image placeholder = the society's logo from Settings. Every modern
  layout has a logo slot (white circle plate). If the society has no logo, the slot prints nothing
  (editor shows a "Society logo" box). Editor: "+ Society logo" button and "Use society logo" for
  any image; images can get a coloured plate behind them. Society logo uploads now keep PNG
  transparency (were turned into JPEG with a black background).
- **"Ticket partner: TickLO" has one fixed size (29 × 10.2 mm, full opacity) – it can only be
  moved.** No resize handles, no width/opacity controls; old designs are put back to this size when
  opened (`normalizeDesign`). Enforced in the browser, the server action and Postgres
  (migration `20261126001100_brand_fixed_size.sql`).
- Gallery thumbnails render only when visible and one at a time (100 designs on a phone).

## D-041 Printed ticket sales and cash (owner request, 2026-11-26)
Problem: printed tickets were counted, but nothing said which were sold or where the money was.
- **Printed ≠ sold.** Each printed ticket has a sale status: in stock / sold / free pass /
  returned (plus voided). Only sold tickets count as "Tickets sold" and as revenue; free passes
  get in but bring no money. A sold ticket that is voided later (buyer lost it) still counts as
  paid.
- **Sellers** per event: a team member (sells on their own phone via `/sell/<event>`) or an
  outside person with just name + phone (organizer records their sales). Serial ranges are given
  to sellers; only unsold tickets move between sellers.
- **Three ways a sale is known:** the seller scans the QR on the Sell screen and taps the payment
  method (cash / JazzCash / EasyPaisa / bank / card / other); the organizer marks a range; or the
  gate scans a ticket nobody marked → counted as sold automatically ("found at the gate", price
  = ticket price, method unknown) and charged to that seller.
- **Returned** (unsold, given back) tickets stop working at the gate and their places go back on
  sale. **Undo sale** exists for mistakes (not for tickets already used).
- **Settlement per seller:** should hand over = sold × price; money received is a list of entries
  (several handovers, minus amount to correct a mistake); difference shown in red/green; "Close
  account" locks that seller's tickets and money until reopened. A warning shows if a ticket of a
  closed account is scanned later.
- **"Valid only after sale"** is an option per batch (default off): the gate answers "Not sold"
  for unsold tickets, so stolen stock is worthless. Off by default because sellers then need
  internet for every sale.
- **Printing cost** per batch (optional) → net amount on Sales & cash and the report.
- Dashboard: "Tickets sold" = online + paper sold; "Collected" = online approved + paper money
  received (paper sales value shown next to it). Report and a CSV show the seller-by-seller account.
- All sale and money actions are Postgres functions (organizer or that seller only, audit log).
- While building this, the 1000-row limit of the Supabase API was found to cut big batches (PDF,
  batch list, attendee list): those lists now page through all rows (`lib/queries/fetch-all.ts`).

## D-042 Sellers find the scanner in one or two taps (owner request, 2026-11-27)
Problem: the Sell screen had no link anywhere (only a small one under /scan).
- **Header "Sell"** link and **"Sell tickets"** in the account menu for anyone who can sell
  printed tickets for a live event (sellers and organizers).
- **Banner** on the home page and My tickets for sellers (not organizers): "You sell tickets for
  … – N left – Open scanner".
- **After login** (password or Google, when no other page was asked for) a seller whose event is
  today/tomorrow (starts within 36 h) lands straight on the Sell screen; several events → list.
- **Sell screen opens the camera at once**; payment buttons sit right under the camera.
- **Sales & cash:** each seller with an account has "Send link on WhatsApp" (wa.me with their
  Pakistani number turned into +92 form, ready-made Roman Urdu message); the card also shows a QR
  code of the Sell link for the desk.
- **Home screen:** manifest shortcut "Sell tickets" (long-press the app icon) and an "add to home
  screen" hint on the Sell screen.
- **Gate sale:** the scanner shows "Gate sale: Off / Cash / JazzCash / EasyPaisa" for events with
  printed tickets (remembered on that phone). An unsold paper ticket scanned in is recorded as
  sold with that method and moved to the organizer's desk (the money was taken at the gate):
  `perform_check_in` now returns `gate_sold`, `record_gate_sale` fills in the method (only the
  person who just scanned it, within 15 minutes, not for closed seller accounts). The Edge
  Function passes the new fields through – no redeploy needed. Migration `…001300_gate_sales`.

## D-043 Ambassadors, referral links, promo codes and rewards (owner request, 2026-11-27)
Owner asked for the full ambassador system ("sab kar do"): all three phases in one go.
- **One person = one seller row.** Ambassadors are the D-041 sellers (`print_sellers`), so one
  person has one code and one account for paper AND online sales. Every seller gets a code made
  from their first name (`ALI`, `ALI2`…), changeable by the organizer (3–16 letters/digits,
  unique per event, never the same as a promo code of that event).
- **Link and code.** `/e/<society>/<event>?ref=ALI` is remembered for **7 days** in a cookie per
  event; a code typed at checkout wins over the link. Unknown links are ignored silently, an
  unknown typed code is an error. The order stores `seller_id` + `referral_source` (link/code) at
  creation and it never changes. Closed (settled) ambassadors get no new bookings.
- **Credit** counts only for **approved** orders (default) – rejected/expired/cancelled orders
  drop out on their own because all numbers are computed live. Organizer option: credit only
  tickets **scanned at the gate** (fake bookings become worthless). Paper tickets count when sold
  (or sold + scanned in that mode). Free passes never count.
- **No self-referral:** no credit when the buyer is the ambassador's account or has the same phone
  (last 10 digits compared, so 0300… = +92300…). Typing your own code is an error; your own link
  is silently ignored.
- **Rewards are calculated, never paid, by TickLO** (TickLO holds no money – same as D-041):
  none / fixed rupees per ticket / whole percent of the money the ambassador brought, plus up to
  10 milestones ("10 tickets → Free ticket"). The society records payouts (amount, or 0 with a
  note like "VIP pass"); "Due" = reward − paid.
- **Discounts.** Ambassador link/code can give the buyer a discount (event setting). Promo codes:
  fixed rupees off **each ticket** (never below 0) or whole percent; optional max uses (held, in
  review and approved orders count; expired holds free the use), dates, ticket types, minimum
  tickets (group deals). **One discount per order – the bigger one**; when the ambassador
  discount is bigger the promo code is not recorded as used. 100% off → free order → tickets at
  once (PAY-12). Used codes cannot be deleted, only turned off. `order_items.unit_price_paisa`
  stays the list price; `orders.discount_paisa` holds the discount and `total_paisa` what is paid.
- **Clicks** are counted per ambassador per day (one row per day – free tier), once per browser per
  day, rate-limited per IP. They are only a hint, never money.
- **Fraud hints:** "N orders from the same phone" shown when one phone has 3+ orders for one
  ambassador.
- **Leaderboard** (default on, organizer can hide): ambassadors see the top 10 as "First L." and
  their own rank; phone numbers are never shown to other ambassadors.
- **Applications** (off by default): "Become an ambassador" on the event page → organizer approves
  → the student becomes a seller with their own account even if not in the team (they can then
  also sell paper tickets the organizer gives them). Organizers see the applicant's record at
  other events (events, tickets brought).
- **Ambassador screen** lives in the Sell area (`/sell/<event>/promote`), so the existing entry
  points (header "Sell", banner, post-login landing) work; events without paper tickets show only
  this screen. `/me/ambassador` lists all events + totals.
- **TickLO campus ambassadors** (platform level): admins give a user a code; a society owner can
  add that code once within 30 days of registering (also on the register form). Admin page shows
  societies brought, approved, events published and paid tickets sold.

## D-044 Festivals: sessions, session tickets, competitions (owner request, 2026-11-27)
Owner: an event like "Aurex" has workshops, competitions, a qawwali night… with separate
tickets. Asked for everything except certificates.
- **One event with sessions** (not separate events): one page, one checkout, one dashboard;
  ambassadors, promo codes and printed tickets work across the festival. An event without
  sessions behaves exactly as before.
- **Session** = name, kind (workshop / competition / concert / talk / other), time (inside the
  event's start–end), venue (empty = event venue), optional seats, description, questions.
  "Included in all-access passes" per session (default on; competitions never).
- **Ticket type access:** a *pass* (opens every session included in passes – existing ticket types
  are passes) or *only chosen sessions*. Once tickets are sold, access can only grow (no taking
  away what people paid for).
- **Seats:** every ticket that opens a session uses one of its seats – online holds/sales and
  printed tickets alike – so selling a 40-seat workshop through several ticket types (and passes,
  if the workshop is included in passes) never oversells. Ticket availability shows the smaller
  of the ticket type's and the sessions' remaining places.
- **Scanning:** the scanner picks *Main entry* (once per ticket, as before) or a session (once
  per ticket per session; "Not valid for this session" when the ticket does not open it). The
  first scan anywhere marks the ticket as "came" (all existing numbers keep working); main entry
  keeps its own time (`tickets.entry_at`) so a workshop scan never blocks the main gate. Session
  scans are verified by the web server with the same QR secret (`QR_SIGNING_SECRET`, already on
  Hostinger) and recorded by `session_check_in` – the `scan-verify` Edge Function did not change
  and needs no redeploy.
- **Scanners** can be limited to some sessions (then they cannot scan main entry). **Session
  managers** (any team member, also scanner-role members) run their session at `/manage/<id>`:
  attendees + answers, check-in list, team registrations, shortlisting, results, CSV.
- **Questions** (up to 10: short text, long text, number, choice, yes/no; required or not) are
  answered when booking a ticket that opens the session *by name* (passes don't ask) and when
  registering a team. Stored on the order (`orders.answers`) / registration.
- **Competitions:** max teams, team size min–max, entry fee per team (one ticket "Team X") or
  per member (one ticket per member, named after them). The entry fee is a ticket type linked to
  the competition, created and kept in step by the session form (not shown in the normal ticket
  list, cannot be printed or booked directly). Registration closes at the chosen time or when the
  competition starts. Without shortlisting the team pays at once; with shortlisting the team waits
  → organizer/manager accepts or declines (reason) → the team pays. A place is held by a paid /
  in-review / unpaid-but-on-hold order (like tickets), so unpaid teams don't block places
  forever. One active registration per person per competition; team names unique per competition.
  Team payments are separate from the person's other bookings (D-007 still applies to normal
  bookings). Results (1st/2nd/3rd… or own labels, optionally linked to a team) are shown on the
  event page once published.
- **Duplicate event** copies sessions (same offset from the start), access and competition entry
  types.
- **Not built (owner said skip):** certificates.

## D-045 Ask the kind of event first (owner request, 2026-11-27)
Owner: when adding a new event, ask whether it is a single event or several events (festival)
and guide the rest from that.
- **First question on "New event":** 🎟 Single event · 🎪 Festival – many sessions · 🏆
  Competition / registration (hackathon, MUN, tournament). Stored as `events.format` (default
  `single`; events that already had sessions became festival/competition). It can be changed later
  on Event details; switching back to single is refused while sessions exist.
- **The format only guides the screens** – rules still come from sessions and ticket types, so
  nothing breaks if a "single" event has sessions.
- **Next step after creating:** single → Edit & tickets; festival → Schedule ("add the
  sessions"); competition → Competition tab with the competition form already open.
- **Setup checklist** on Edit & tickets and Schedule until the event is live, with steps per
  format (single: details → ticket types → payment accounts → submit; festival: details →
  sessions → tickets & passes → payment accounts → submit; competition: details → competition
  setup → audience tickets (optional) → payment accounts → submit). Payment accounts count as done
  when everything is free.
- **Ticket form asks "What does this ticket open?"** (pass / only these sessions) for festival and
  competition events, so the separate "Opens" dialog was removed. Competition events don't open a
  new ticket form by default ("Audience tickets (optional)").
- The Schedule tab is shown only for festival/competition events (or events that already have
  sessions) and is called "Competition" for competition events. Labels and hints in the event
  form follow the format (e.g. "Festival starts (first day)").

## D-046 Societies page in the header (owner request, 2026-11-27)
- Header (desktop, mobile menu, loading skeleton) and footer get **Societies** next to Events →
  `/societies`: every **approved** society (TickLO-verified), A–Z, search by name, filter by
  university, tab "With upcoming events". Cards show logo, name, society/department, university,
  about (3 lines) and the number of upcoming public events, and open the existing society page
  `/s/<society>`. 24 per page with "Show more"; a "Register your society" call to action at the end.
- Pending/rejected societies never show (same rule as the society page). No migration needed.

## D-047 Event cards never crop the poster (owner request, 2026-11-27)
- Event cards (home "Upcoming events", `/events`, society page) show the **whole** poster whatever
  its shape: square frame, poster `object-contain` over a blurred, zoomed copy of itself (same
  treatment as the event page). `Poster` gained `fit="contain"`; thumbnails (My tickets) keep cover.
- Card footer now shows the price ("From Rs 1,000" / Free) next to the arrow instead of a pill
  over the poster; ended/cancelled say "Booking closed".
- A list with a **single** event shows one wide featured card (poster left, date range, venue,
  price, "Get tickets") instead of one small card and an empty row. Home always links to `/events`.

## D-048 Light hero and floating header (owner request, 2026-11-27)
- Header: logo on its own, the links in a glass pill (active link green with a green underline
  bar – replaced by D-049) and the account in a second glass pill (avatar, name, chevron; or Log in / Get started).
  A blurred band behind it fades out downwards so content scrolling under it stays readable.
  Same header on every page (public, dashboard, admin, checkout) and in the loading skeleton.
- Home hero is light instead of the navy card: soft mint blobs that run behind the header, a large
  "Campus events, tickets you can trust." heading, the search bar with an arrow button, three stats
  with icons, and a tilted ticket over layered cards with "Available" and "Entry OK" stickers
  (desktop only). The ticket's QR is a drawn pattern, not a real code.

## D-049 Active header link is a filled pill (owner request, 2026-11-27)
- The active link in the header pill is a solid brand-green pill with white text (owner's
  reference was blue; green keeps the brand). Replaces the green underline from D-048.

## D-050 Modern mobile menu (owner request, 2026-11-27)
- The phone menu (slides in from the right, where the menu button is) is a rounded glass panel
  with a soft green glow and a blurred backdrop. Signed in: a profile card at the top (avatar,
  name, email → /me/profile) and "Log out" at the bottom. Signed out: a navy card at the bottom
  with "Create free account" and "Log in".
- Each link has an icon and a chevron; the active link is a solid green pill like the desktop
  header (D-049). Rows fade in one after another (off when the user prefers reduced motion).
- `SheetContent` gained an `overlayClassName` prop for the backdrop.

## D-051 Emails go through Hostinger SMTP (owner request, 2026-11-27)
App emails are sent with nodemailer over the Hostinger mailbox
`noreply@ticklo.bkrtechsolutions.com` (smtp.hostinger.com:465, TLS/SSL). Order in
`lib/emails/send.ts`: SMTP when `SMTP_HOST` is set → Resend when `RESEND_API_KEY` is
set → console. Resend code is kept as a fallback. The same mailbox is the suggested
Supabase Auth SMTP so signup/reset emails stop hitting the built-in rate limit.
Hostinger's per-mailbox sending limit replaces the Resend 100/day note in D-023.

## D-052 Email links that never show "expired" by mistake (owner report, 2026-11-27)
Seen on TICkLO: signups were confirmed seconds after the email went out, but the PKCE
`flow_state` was never used, so people saw "link invalid or expired" even though the
account was confirmed. Two causes: (1) mail scanners open links first and burn the
one-time token; (2) the default template's `?code=` only works in the browser that signed up.
- `/auth/confirm?token_hash=` no longer uses the token on GET. It redirects to
  `/confirm-email`, and the token is used only when the person presses the button (server
  action, POST). Scanners don't submit forms.
- `/auth/confirm?code=` that fails → the email IS confirmed (Supabase verified it before
  giving the code), so show "Your email is confirmed. Please log in" (`/login?confirmed=1`).
  For password reset, `/reset-password?error=device` asks for the same browser or a new link.
- Login with an unconfirmed email shows "Send a new link" (`auth.resend`, rate-limited,
  same answer for every email).
- Needs the TickLO templates (token_hash) pasted in Supabase → Auth → Emails; until then
  the default template still works through the `?code=` path, but without the scanner fix.

## D-053 Sign in with Apple (owner request, 2026-11-27)
- Login and signup show "Continue with Google" and "Continue with Apple" (`components/oauth-buttons.tsx`,
  replaces `google-button.tsx`). Both use Supabase OAuth and the existing `/auth/callback`, so the
  first login creates the account (no separate signup), the profile trigger fills name/photo, suspended
  users are blocked and the person returns to `next`. Same verified email → Supabase links the identity
  to the existing account.
- Apple often sends no name on the web, and "Hide my email" gives a `@privaterelay.appleid.com`
  address (a separate account from an email/password one). No extra "add your name" page: checkout
  already asks for name and phone when the profile lacks them (AUTH-06).
- Supabase needs a JWT client secret made from the `.p8` key; Apple caps it at ~6 months.
  `web/scripts/apple-client-secret.mjs` makes it locally (180 days) and copies it to the clipboard.
  `*.p8` is git-ignored.
- Apple only forwards mail to relay addresses from registered senders: register
  `noreply@ticklo.bkrtechsolutions.com` under "Sign in with Apple for Email Communication" (SPF on
  `ticklo.bkrtechsolutions.com` already includes Hostinger).
- The Apple button shows even before Apple is turned on in Supabase; deploy after it is set up.

## D-053 Keeping emails out of spam (owner report, 2026-11-27)
Checked on 2026-11-27: SPF, DKIM and DMARC pass; the Hostinger relay IP and both domains are on
no blacklist; reverse DNS is fine. The main cause is domain age – bkrtechsolutions.com was
registered on 2026-11-15, and Gmail/Outlook distrust brand-new senders until people open,
reply and click "Not spam". Code side: auth templates got a proper <head>, preview text, a
copy-paste link and a "why you got this" footer; app emails can send a Reply-To
(`EMAIL_REPLY_TO`, optional). Reputation steps (Postmaster Tools, DMARC quarantine, warm-up)
are listed in PROGRESS "Needs from Abubakar". No code can promise 0 % spam.

## D-054 Signup with an already-registered email (owner report, 2026-11-27)
Supabase does not send any email when someone signs up again with a registered email; it
returns a fake user with an empty `identities` list (anti-enumeration). The app showed
"Check your email" and nothing ever arrived (seen with an account first made via Google).
Signup now detects the empty `identities` and shows "This email already has a TickLO
account" with Log in / Google / Set a password links. This tells a visitor that the email is
registered – the same thing the existing "already registered" error already did, so no new leak.

## D-055 Production Supabase in Mumbai (owner request, 2026-11-27)
- Supabase cannot change a project's region, so a new project **TickLO Production**
  (`qfawucwisnygbwcqwglq`, ap-south-1) was created; the Seoul project held only test data, so
  nothing was copied except the 15 universities (reference data from `seed.sql`).
- The free plan allows 2 active projects, so the Seoul project was paused first (owner's choice
  over pausing another project or upgrading). It can be restored within 90 days.
- Same `QR_SIGNING_SECRET` / `CRON_SECRET` as before. Auth config copied through the
  Management API; OAuth secrets are not returned by the API, so Google/Apple stay off until
  re-entered. All users must log in again (new project, new JWT keys).

## D-056 Mobile overflow sweep (owner request, 2026-11-27)
- Every public/auth page was measured in headless Chrome at 320, 360, 375 and 768 px (no
  sideways scroll). Logged-in pages could not be rendered (production has real data only, no
  seed accounts), so they were audited in code.
- Root cause found: grid items default to `min-width: auto`, so a wide table inside an
  `overflow-x-auto` box (min-w 460–760 px) stretched its `grid gap-*` parent and the whole
  organizer/admin page scrolled sideways on phones (reproduced: 360 px viewport → 736 px page).
  Fix in `globals.css`: `.grid > * { min-width: 0 }` (base layer, so `min-w-[…]` utilities still
  win) plus `overflow-wrap: break-word` on body so long emails/links/codes wrap.
- Dialogs got `max-h-[calc(100dvh-2rem)] overflow-y-auto`, so tall forms (ambassador application,
  promo code) scroll on short phones instead of being cut off at top and bottom.
- Ticket design canvas: `justify-center-safe` (zoomed or wider-than-box canvas was clipped on the
  left with no way to scroll) and padding no longer subtracted twice in the fit width.
- Smaller fixes: `min-w-0` on flex rows with emails (team invites, admin, fraud, manage teams),
  `break-all` on big ambassador codes, promote screen buttons stack icon over label to fit 320 px,
  admin ambassador stat cards tighter on phones.

## D-057 "Other" university, reviewed by admins (owner request, 2026-11-27)
- The university picker (profile and society register/edit) ends with "Other – my university is
  not listed". Choosing it asks for the university's name and city.
- The typed university is saved in `universities` with `status = 'pending'` and `requested_by`
  (no separate requests table, so profiles and societies link to it straight away and nothing
  has to be moved on approval). `request_university` reuses an existing university when the
  name or short name matches (typing "LUMS" links to LUMS) and an existing pending request with
  the same name, so the same "Other" typed by many students becomes one request. Max 3 open
  requests per person.
- Until approved it is hidden from public pages, filters and society pages (RLS). Visible only to
  the requester, admins, people whose profile picked it and members of a society linked to it
  (`can_see_pending_university`, security definer so anonymous visitors never read profiles).
  The forms show it as "– under review".
- Admin → Universities shows "New university requests" (count also on the tab): **Check &
  approve** (fix name / short name / city / email domain first), **Merge** into an existing
  university (moves profiles, societies and campus ambassadors, then removes the request) or
  **Reject** (removed; linked profiles/societies keep working without a university). Society
  approvals show "(new university – check in Universities)" next to a pending one.
- No email to the requester on approval (the name simply appears on their profile/society).


## D-058 No em dashes anywhere (owner request, 2026-11-27)
- The app's text and code use no em dashes. Empty table cells / values show "-", the campus
  picker's empty option says "None", the sales buyer picker says "Outside person (no account)".
- `tests/unit/no-em-dash.test.ts` scans app, components, lib, emails, public, scripts, tests and
  the Supabase migrations/functions and fails if one comes back. En dashes stay as they are.
- Left alone: `web/AGENTS.md` (rewritten by `next dev`) and `supabase/config.toml` (CLI
  template comments). Neither is shown to users.

## D-059 Register society form: LinkedIn instead of Facebook, stricter checks (owner request, 2026-11-27)
- Facebook link removed from the society form and the public society page; **LinkedIn link is
  required** (create and edit, so existing societies add it the next time they save). Stored in
  `social_links.linkedin` (jsonb, no migration). Old `facebook` values stay in the database but
  are not shown and are dropped when the society saves its profile.
- Links (`linkField`): `https://` is added when left out; only http(s), no `user:pass@`, host
  must have a dot; Instagram must be on instagram.com and LinkedIn on linkedin.com
  (subdomains like pk.linkedin.com allowed). The public page renders only http(s) links, also
  for older data.
- Society name must contain letters and cannot contain links, `< > { }` or control characters;
  About has no control characters. Inputs carry `maxLength` matching the schema.
- **Logo is required** when registering, and when editing a society that has no logo yet (a
  society with a logo may keep it). Checked on the server (`readUpload` with `required`).
- Logo and proof are checked in the browser (type, 5 MB, required) for quick feedback; the
  server still checks the real file bytes (`readUpload`).
- University lists show "Name (City)" only when the name does not already contain the city
  (`universityLabel`), so "Bahria University (Karachi)" is not followed by "(Karachi)" again.
  Replaced by D-089.
- Typing in the "Other" university name box suggests matching approved universities (name,
  short name, city); a click selects it, so people do not file duplicates. Same in the profile
  form.
- `FormField` packs its rows at the top (`content-start`), which fixes side-by-side fields
  sliding down when the neighbour has a hint (City next to University name, Proof next to Logo).

## D-060 Society head details when registering (owner request, 2026-11-27)
- Registering a society asks who leads it (president / chairperson / lead / head) so TickLO can
  call or email them to verify. Two choices, one required:
  - **I am the head**: name and email are filled from the account and locked; phone is filled
    from the profile and can be changed. The database takes name and email from the account
    itself (`profiles`, falling back to `auth.users.email`), so a changed form cannot put
    someone else's details there. If the account has no name yet, the name box is open.
  - **Someone else leads it**: name, mobile and email are typed.
  All three are required (zod on both sides + checks in `create_organization`; phone stored as
  `+92…` via `normalizePhone`, email lower-cased).
- Stored in a separate private table `organization_heads` (one row per society). RLS: TickLO
  admins and the society's owners can read; nobody writes directly; it is filled only by
  `create_organization`, in the same transaction as the society.
- `create_organization` gets 4 new parameters that default to null, so the build that is live
  while the migration runs keeps working (it just stores no head). The app always sends them.
- Admin → Approvals shows the head with call and email links, and whether it was entered by the
  head from their own account or by someone else. Editing it later: D-061.

## D-061 Society owners change the society head from Settings (owner request, 2026-11-27)
- Settings has a "Who leads the society?" card, **for owners only** (members cannot read the head
  details, D-060 RLS). Same two choices and checks as registering; "I am the head" means the
  owner who is saving, and the database takes their account name and email.
- Societies registered without a head (old build) can add one here; the card says so.
- `set_organization_head` (owner check inside, upsert, audit `organization.head_change`). Members,
  other users and logged-out visitors are refused. Changing the head does not send an approved
  society back for review; admins can see the change in the audit log.
- If the saved head is "someone else" (or "self" by a different owner), the form opens on
  "Someone else" with the saved details, and switching back to it restores them.

## D-062 Festivals are not asked for capacity or max tickets per order (owner request, 2026-11-27)
- A festival's seats live on its sessions, so the event form hides **Capacity** and **Max
  tickets per order** when "Festival – many sessions" is picked. Single events and
  competitions still ask for both.
- The columns are still `not null`, so the server saves a festival with `capacity = 100000`
  (the column's max: no festival-wide limit, the ticket-quantity check never blocks passes or
  competition entry tickets) and `max_tickets_per_order = 10`
  (`FESTIVAL_CAPACITY` / `FESTIVAL_MAX_PER_ORDER` in `lib/sessions.ts`).
- Switching an existing festival back to a single event or competition shows the fields again,
  with capacity empty, so the organizer types a real number.
- "x / capacity" is hidden for festivals on the society events list, the event dashboard's
  live numbers, the ticket types editor and Admin → Approvals (shows "festival (seats per
  session)").
- Migration `20261127002000_festival_capacity.sql` raises existing festivals to 100000.

## D-063 Competitions ask "individuals or teams" with min/max members (owner request, 2026-11-27)
- The competition dialog (used for a competition event and for competitions inside a festival)
  asks **Who can take part?**: 🙋 Individuals (one person per entry) or 👥 Teams / groups.
  Teams show **Min members** and **Max members**. New competitions start on Teams (2–4).
- Rules (`parseTeamSize` in `lib/sessions.ts`, checked in `saveSession`): individuals are saved
  as 1/1; teams need whole numbers with 1 ≤ min ≤ max ≤ 20 and max at least 2 (min 1 allows solo
  entries in a team competition). The database check (`team_min between 1 and 20`, `team_max
  between team_min and 20`) stays as it was, so no migration.
- For individuals the dialog says "Max participants" and "Entry fee per person", hides the
  "per team / per member" choice (saved as per_team) and the shortlist text says participants.
  Public cards say "places left" instead of "team places left".
- The event form shows a note under a new competition: the next step asks individuals or teams,
  team size, entry fee and how many can register. The public registration form already asks
  only for the participant when the competition is individual.

## D-064 Registration fixes after reviewing all three formats (owner request, 2026-11-27)
- **Team tickets:** every member gets their own ticket with their name (and university), also
  when the fee is per team (the bill stays one team entry). Gate and session scans are once per
  ticket, so one "Team X" ticket let only one person in. `tickets.team_member_index` links a
  ticket to its member; members with an email get their own QR by email.
- **Festival sale ends:** a ticket without "sale ends" sells until its session starts (session
  tickets) or until the last pass session starts (passes); a festival ticket with no sessions
  until the festival ends (`ticket_type_default_sale_end`, mirrored by `ticketSaleEnd`). Single
  events and competitions keep "until the event starts".
- **Shortlisting:** accepting sets `pay_by = least(now + 48h, competition start)` and that team
  holds a place until then; accepting is refused once paid + paying + held teams reach the
  places. An accepted team pays until its competition starts (registration closing does not
  block it). After `pay_by` it may still pay if a place is free.
- **Individuals:** the participant's name is the entry name and the unique-name rule applies only
  to teams, so two "Ali Khan"s can enter a quiz.
- **Member details:** the organizer ticks which are required (`event_sessions.member_required`;
  mobile, email, roll / student ID, university). New competitions start with mobile +
  university (owner asked for university). Phones must be +92… after normalising, emails valid;
  the same mobile / email / roll no + university cannot be in two active teams of one
  competition, nor twice in one team.
- **Editing a team:** the lead changes members and the team name until the competition starts
  (`update_team_members`). After paying (or sending payment) the member count stays; names on
  tickets that were not scanned yet follow. A per-member unpaid booking is expired when the
  count changes (book again for the new amount).
- **Lead not playing:** "I am registering the team but not taking part" leaves member 1 empty.
- **Profile:** when the lead's account has no name / phone, the team form asks and saves them.
- **Codes for shortlisted teams:** "Pay now" in My tickets takes a promo / ambassador code and
  keeps the remembered ambassador link.
- **Ticket holder details are the organizer's choice:** `events.attendee_names` and
  `attendee_university` (off / optional / required, default off). Off keeps D-033 (buyer's name
  on every ticket). Stored per ticket (`tickets.holder_university`, `orders.attendees`).
- **Session questions per ticket:** answers are asked and stored per ticket (`tickets.answers`);
  `orders.answers` keeps the first ticket's answers for older screens.
- **Cancel a booking:** the buyer can cancel an unpaid booking without a payment sent
  (`cancel_my_order`, status expired) to book something else (D-007 still allows one at a time).
- **Event page:** sessions with their own ticket show "Get ticket" (opens the ticket list with it
  selected); competition buttons share one rule (`competitionState`): Register / Register team /
  Apply, "Full" only without shortlisting, closed from the registration end or the start.
  Competition events show a Register card in the sidebar.
- **Review:** a festival needs at least one session and a competition event a competition before
  it can be sent for review (`TL:NO_SESSIONS`), instead of "add a ticket type".
- Not built (larger features, offered separately): waitlist and winner certificates / emails.

## D-065 Festivals ask ticket-holder details per session (owner request, 2026-11-27)
- A festival does not show "Details on each ticket" on the event form; each workshop / concert /
  talk session sets **Name of the person** and **University** (off / optional / required) in its
  dialog (`event_sessions.attendee_names`, `attendee_university`, `set_session_attendee_fields`).
  Competitions keep their member details (D-064) instead.
- A ticket asks what the strictest of the sessions it opens asks: a session ticket its own
  session(s), a pass the sessions included in passes (`session_grants`). A festival ticket that
  opens no session asks nothing (buyer's name).
- Single events and competition events keep the event-level setting (D-064). Saving a festival
  stores the event-level setting as off.

## D-066 Every session has a poster / banner (owner request, 2026-11-27)
- The session dialog (workshop, competition, concert, talk) has **Poster / banner** (JPG, PNG or
  WebP, up to 5 MB, same upload as event posters). Required when adding a session, and when
  saving an older session that has none; with a poster saved, uploading again replaces it.
  Checked in the browser and in `saveSession` (uploaded before the session is saved, then
  stored with `set_session_poster`, organizers only, https URLs only).
- The database column `event_sessions.poster_url` stays nullable (sessions made before this have
  none); the organizer schedule marks them "Poster missing".
- Shown on the public festival schedule (thumbnail per session), on the competition register
  page, and in the organizer schedule list. `event_schedule` returns it.

## D-067 Dashboard shows festivals as festivals (owner request, 2026-11-27)
- The organizer dashboard lists "Events & festivals" ("New event / festival"). Each item shows
  🎪 Festival or 🏆 Competition, a festival's full date range and its number of sessions (and
  competitions in it), a competition event's number of competitions, and a warning while a
  festival has no sessions or a competition event no competition. The event pages show the
  same badge.

## D-068 Registration form builder for competitions (owner request, 2026-11-27)
- Each competition has a Google-Form-like **registration form** (`event_sessions.form`) with two
  parts: **asked for every participant** and **asked once per team** (individuals: "extra
  questions"). It replaces D-064's required-detail checkboxes and the competition questions.
- **Built-in member fields** come pre-filled: Full name (always required, cannot be hidden),
  Mobile, University (both required by default), Email, Roll / student ID (optional), and a
  hidden "Department / semester". Built-ins can be renamed, made optional or hidden; their type is
  fixed. They stay on the member object (`name`, `phone`, `email`, `roll_no`, `university`) so
  tickets, duplicate checks and emails keep working; other answers go to `member.answers` and
  team answers to `team_registrations.answers`.
- **Field types:** short text, paragraph, number, dropdown, checkboxes, yes/no, email, mobile,
  link, date, file (PDF or image, 5 MB, private `registration-files` bucket under the uploader's
  folder; organizers open it through 15-minute signed links). Settings: label, help, required /
  optional / hidden, options (1–20), min / max (numbers or characters), and a **condition**
  ("show only if an earlier choice question is …").
- **Builder:** add / reorder (up / down, works on phones) / delete fields, 4 templates (Hackathon,
  MUN, Sports, Quiz / speech), copy the form of another competition of the society (custom field
  ids are renewed), live preview, 25-field limit, warning on sensitive labels (CNIC, gender,
  address…).
- **After people registered** (`set_session_form` refuses otherwise): fields cannot be removed
  (hide them), their type cannot change, and nothing can become required; new fields must be
  optional. The builder shows this and disables those options.
- Postgres checks every answer (`validate_form_answers`, `clean_members_form`): types, options,
  ranges, required, conditions; hidden and not-shown fields are dropped. The app checks the same
  in the browser. File answers must be in the uploader's own folder.
- Competitions without a saved form use the default form built from their older settings
  (`session_form`), so the live build and older competitions keep working.
- The manager page and the teams CSV show every answer under its label (files as links on the
  page). The team lead can change the team's answers too ("Change members").
- Not in this step: the same builder for workshop / event tickets (they keep D-064 / D-065).

## D-069 The form builder for every ticket, not only competitions (owner request, 2026-11-27)
- Every session (workshop, concert, talk, qawwali night…) and every single / competition event
  has a **ticket form**: the D-068 builder in "ticket" mode – one part, "asked for every ticket
  holder". Built-in details (name, university, mobile, email, roll no) start hidden (the buyer's
  name goes on the ticket, as D-033); the organizer turns them on and adds own fields (same 11
  types, conditions, limits). Ticket templates: buyer's name only, name on every ticket,
  students (name + university + roll no), workshop. Unlike competitions the name may stay hidden.
- Replaces the D-064 / D-065 off-optional-required selects and the session questions editor.
  Older settings become the form automatically (`ticket_fields_of_session`, `..._of_event`,
  mirrored by `ticketFieldsOf`), so nothing saved before changes behaviour.
- **What a ticket asks:** single / competition events: the event's form, plus the forms of any
  sessions the ticket opens; festivals: only the forms of the sessions it opens. A session
  ticket asks its session's whole form; a **pass asks only the built-in details** of the
  sessions in passes (not every session's own questions). Built-ins are asked once per ticket,
  as strictly as the strictest form.
- Stored per ticket: `holder_name`, `holder_university`, `holder_phone`; everything else in
  `tickets.answers` under the session id or `"event"`. Files go to the private
  registration-files bucket (uploader's own folder).
- **Locked once tickets are booked** (session: seats taken; event: an active booking): fields are
  hidden instead of removed, types stay, nothing becomes required (`set_ticket_form`).
- Festivals keep no event-level form (D-065). Session manager pages and CSV exports, and the
  event attendee export, show the answers under their labels (files as links on the page).

## D-070 Festivals: sidebar in parts, session pages, sessions on the Events page (owner request, 2026-11-27)
- **Festival sidebar ("Get in"):** "From Rs …" (cheapest ticket on sale), then **🎟 Festival
  passes** (with "Includes: …"), **🎫 Tickets for one event** (sorted by the event's start) and
  **🚪 Entry tickets** (no session). Competitions of a festival are also shown in the sidebar as
  **Compete** (with the card's trophy icon) and Register buttons. Single and competition events keep their layout.
- **Phones:** a sticky bottom bar "From Rs … · Get tickets" (or Register) jumps to the sidebar.
- **Schedule cards:** the session name opens its own page; "Get ticket · Rs …" when it has its
  own ticket on sale; "✓ Included in pass" only while a pass is on sale.
- **Session pages:** `/e/<society>/<event>/s/<slug>` with the session poster, time, venue,
  "Part of 🎪 …", the way in (register / own ticket / included in a pass), description, results
  and its own share preview (Open Graph with the session poster). `event_sessions.slug` is made
  from the name when the session is created and does not change on rename (shared links keep
  working); unique per event (`-2`, `-3`).
- **Events page:** type filters (All, 🎪 Festivals, 🏆 Competitions, 🛠 Workshops, 🎤 Concerts &
  nights). Sessions an organizer lists (`event_sessions.listed`, "Show on the Events page" in the
  session dialog; on by default for competitions, workshops and concerts) appear as their own
  cards under "🎪 Inside festivals" (upcoming, public, approved societies; first page), and
  alone for Workshops / Concerts. Search matches session names. Event cards show 🎪 / 🏆.
- **Home page:** a "🎪 Inside festivals" row (up to 6 listed sessions) under Upcoming events, with
  "See all" to the Events page.
- **Organizer help (schedule):** "No way in yet" on sessions without their own ticket or a pass,
  "On Events page" and "Open page ↗" per session, and a note when passes include only one event
  (suggests naming it after that event).

## D-071 Waitlist in line order (owner request, 2026-11-27)
- When a ticket type is sold out, or a competition without shortlisting is full, logged-in
  people can **join its waitlist** ("You are #3 in line", leave any time). Joining is refused
  while places are free (`TL:NOT_FULL`) or after the sale / registration closed.
- **Line order:** when a place opens, `waitlist_process()` offers it to the next person in line
  for **2 hours** (or until the sale ends, if sooner). The offered place is **held**: ticket
  counts (`ticket_type_taken`, `session_teams_taken`) include active offers for everybody except
  the person offered, so only they can book it. If they do not book in time the offer expires
  and the next person is offered. Booking / registering closes the offer (triggers on
  `order_items` and `team_registrations`), so the booking functions did not change.
- **When it runs:** right after places open in the app (buyer cancels a booking, a team
  withdraws, an organizer declines a team or rejects a payment, ticket quantity or competition
  places are raised) and every 5 minutes by cron (`/api/cron/waitlist`, for expired 60-minute
  holds and 48-hour pay windows). Offered people get an email with a "Book now" link.
- **Where:** sold-out tickets in the booking widget, the Compete / Register card, the register
  page and "Full · Join waitlist" on the schedule; a "Waitlists" section in My tickets with
  "Book now – held for you"; organizers see "N on the waitlist" on the schedule and per ticket
  type on the event edit page (a sign to add places).
- Not for competitions with shortlisting (they keep taking applications while full).

## D-072 Early-bird prices (owner request, 2026-11-28)
- Any ticket type – including a competition's entry fee – can have an **early-bird price until a
  date** (`ticket_types.early_price_paisa`, `early_until`; both or neither, lower than the normal
  price). Set in the ticket editor ("🐦 Early-bird price", "Early bird until") and in the
  competition dialog next to the entry fee.
- **The database charges it:** `create_order` and the promo / ambassador maths use the price in
  force (`ticket_type_price_at`), so a promo code works on top of the early price. A team that
  applied (shortlisting) before the early-bird date keeps the early fee when it pays later.
- **Shown:** booking widget (early price, normal price struck through, "🐦 Early bird until …"),
  "From Rs …", "Get ticket · Rs …", and competition fees everywhere ("Rs 2,000 🐦 early bird ·
  Rs 3,000 after 1 Dec"); the team form total uses the early fee.

## D-073 Strict validation on every form (owner request, 2026-11-28)
- **Mobile numbers: Pakistani mobiles only**, stored as `+92` followed by 10 digits (`+923XXXXXXXXX`).
  Typed as `0300 1234567`, `+92 300 1234567`, `92300…` or `0092300…`. International numbers are no
  longer accepted anywhere (profile, checkout, society head, competition and ticket forms, printed
  ticket buyers and sellers). Phone inputs drop letters while typing. Numbers saved earlier stay.
- **Emails:** `name@domain.tld` (one pattern in the app and the database). **Links:** http(s) with
  a real domain, no spaces or login part; `github.com/me` becomes `https://github.com/me`.
  **Dates:** a real date between 1900 and 2100.
- **Names** (signup, profile, buyer, society head, team members, ticket holders): letters in any
  script plus spaces and `. ' -`; no numbers, symbols or links. **Team names:** letters or digits,
  no links or `< > { }`. **Roll numbers:** letters, digits and `- / . _`.
- **New passwords:** 8–72 characters with at least one letter and one number, not the email.
  Login is unchanged, so older passwords still work.
- **Competition registrations:** the browser now checks everything the database checks (same
  person twice, checkbox and yes/no choices, files), and the server actions share one member
  schema (`lib/validation/team.ts`).
- **Database:** `validate_form_answers` takes only Pakistani mobiles, the strict email and link
  patterns and real dates. New society heads must use a Pakistani mobile (`not valid` constraint,
  so older rows are kept).
- Also: payment proof transaction ID (letters, digits, `- / . #`) and sender name are checked in
  the browser too; the buyer's name and phone are checked before booking; ambassador application
  messages and session forms get server-side length and character checks.

## D-074 No full-page error screen after a form is sent (owner request, 2026-11-28)
- **What happened:** a team was registered for a web dev competition with both members' details
  the same, and the page turned into "Something went wrong" (no Ref code, so the browser threw:
  React 19 sends an error inside a transition to the error boundary). Any server action that
  throws (no internet, the server failing or timing out behind Hostinger, or a new version
  deployed while the page was open) did the same on all 40+ forms.
- **Forms:** every client form now uses `useActionTransition` (`lib/use-action-transition.ts`)
  instead of `useTransition`. If the action throws, a toast says what to do and the form keeps
  what was typed; `redirect()` and `notFound()` from actions still work (`unstable_rethrow`).
  Messages (`lib/action-errors.ts`): no internet / "TickLO was just updated, refresh the page" /
  "Something went wrong on our side, try again in a moment". Booking and registration say "Open
  My tickets to check, then try again if it is not there", since the order may already exist.
  `ActionButton` and the ticket editor's image upload use the same messages.
- **Server:** `registerTeam` catches anything unexpected and returns that message instead of
  throwing. Order emails (QR codes, SMTP) for bookings, registrations and team payments are sent
  with `after()`, after the response, so a slow mail server never holds up the page.
- **Same person twice in a team:** besides the same mobile number or email, the same roll number
  at the same university and two members with every detail the same are refused, in the browser
  (under the field), the server action and Postgres (`clean_members_form`), with which members
  repeat: "Member 2 has the same mobile number as member 1. Each member must be a different
  person." Two people may still share a name.
- The error page itself says "refresh the page or start again from the home page" (it said
  "check your internet connection", which was usually wrong) and has a Go to home button.


## D-075 App cron jobs run by Supabase, not Hostinger (owner request, 2026-11-28)
- Setting up Hostinger cron jobs was confusing, so Supabase calls the app instead: `pg_net` is
  enabled and `pg_cron` runs `public.call_app_cron(path)`, which requests
  `https://ticklo.bkrtechsolutions.com/api/cron/<job>` with the cron secret.
  - `ticklo-waitlist` every 5 minutes → `/api/cron/waitlist` (D-071)
  - `ticklo-reminders` every 15 minutes → `/api/cron/reminders` (EML-04)
  - `ticklo-expire-holds` (every minute, in the database) stays as it was.
- The secret and site URL live in Supabase **Vault** (`ticklo_cron_secret`, `ticklo_site_url`),
  not in code. The setup is in `supabase/ops/app-cron.sql` (not a migration: the local test
  database has no pg_net / Vault / pg_cron); run it once per project after storing the secrets.
- Checked on TICkLO: a test call to `/api/cron/reminders` returned 200. If `CRON_SECRET`
  changes on Hostinger, update the Vault secret too. Hostinger cron jobs are no longer needed
  (remove any reminders job there to avoid double calls – reminders are not sent twice anyway).

## D-076 Every accept / reject stays on record for admins (owner request, 2026-11-28)
- The audit log already stored approve/reject for societies, events, payments, teams,
  ambassadors, universities, disputes and users, but admins only saw raw JSON in Logs and a
  decided request vanished from Approvals. Now:
  - **Admin → Decisions** (`/admin/decisions`): every decision with who decided, when and the
    reason, filter by type (Societies, Events, Payments, Team registrations, Ambassadors,
    Universities, Disputes, Users) and result (Approved / Rejected), search by society, event,
    team, `TL-` reference or person, 50 per page. Names come from the live record, or from the
    name saved in the log when the society / event / university was deleted.
  - **Approvals** shows a "History" box on a request that was decided before (e.g. a society
    rejected for "proof unreadable" and resubmitted), open by default when there was a rejection.
- Migration `20261128000300_decision_history.sql`:
  - The audit log is **append-only**: update, delete and truncate are refused for everyone,
    including the service role. Only exception: `actor_id` becomes null when that account is
    deleted (the existing ON DELETE SET NULL), so the row itself is never lost.
  - The steps between decisions are recorded by triggers (no existing function changed):
    `org.register`, `org.resubmit` (with the reason it was rejected for), `event.submit`
    (with `resubmitted`). So a history reads registered → rejected → resubmitted → approved.
  - `admin_delete_university` now keeps the deleted university's name, city and status.
- Organizer-side history was not added; this request was about the admin record.

## D-077 Organizers see their society's decision history too (owner request, 2026-11-28)
- **Society dashboard → History** (`/org/<society>/history`) and **event → History**
  (`/org/<society>/events/<event>/history`): every approval and rejection for the society, with
  who decided, when and the reason. Covers TickLO's society review (registered, rejected,
  resubmitted, approved), event reviews (sent, approved, rejected, cancelled), payments
  (approved / rejected, with `TL-` reference and buyer), team registrations and ambassador
  applications. Filters by type and result, search, 50 per page. The rejected-society alert
  links to it.
- Shown to the society's owners and members (same people who see the dashboard), not scanners.
- The audit log stays admins-only. Organizers read it only through
  `org_decision_history(org, actions, event, q, limit, offset)` (migration
  `20261128000400_org_decision_history.sql`), which checks `is_org_staff` and returns only rows
  about that society, its events and its events' orders.
- A TickLO admin who decided is shown as **"TickLO team"**, not by name (admins' names are not
  shared with organizers). Organizers who decided are shown by name.
- Rows about an event that was later deleted drop out of the organizer view (they stay in the
  admin Decisions page). Only drafts can be deleted, so this hides nothing that was reviewed.

## D-078 Students see their own decision history (owner request, 2026-11-28)
- **My history** (`/me/history`, in the user menu and on My tickets): every decision about the
  student's own payments (approved / not approved, or cancelled by them), payment reports
  (TickLO's note), team registrations (as team lead) and ambassador applications, with who
  decided, when and the reason. 50 per page.
- **Order status page**: a "Decisions on this order" card when an order had more than one
  decision (e.g. not approved → report answered → approved).
- Who decided is shown as the **society's name** for organizer decisions and **"TickLO team"**
  for TickLO admins; organizers' personal names are not shown to students. The student's own
  cancellations show "By you".
- Read through `my_decision_history(order, limit, offset)` (migration
  `20261128000500_my_decision_history.sql`), which only returns rows about the caller's own
  orders, reports, team registrations and applications. Team members other than the lead do not
  see the team's decisions (only the lead's account is linked to the registration).
- `order.cancel_by_buyer` now also shows in the admin Decisions page under Payments as
  "Cancelled by buyer" (a step, not a decision).

## D-079 Printed festival tickets show what they get you in (owner request, 2026-11-28)
- Problem: a printed "Sufi Night Ticket" of the festival Aurex 2.0 said AUREX 2.0 in big letters
  with the festival's start (1 Dec, 12:00 AM), the festival's venue and poster, so the gate and
  the buyer could not tell it was the qawwali night ticket.
- Rule: the big name is what the ticket gets you in; the festival goes in a small line above it.
  Worked out from the ticket type's access (D-044), so organizers set nothing new:
  - **One session** (Sufi Night Ticket → Qawwali Night): headline = session name; date, time,
    venue and poster = the session's (venue / poster fall back to the festival's).
    Top line "AUREX 2.0 PRESENTS".
  - **Some chosen sessions** (combo): headline = the ticket type's name, `{{includes}}` = the
    session names, date = first to last session day, time = first session, venue = shared
    venue or the festival's. Top line "AUREX 2.0 PRESENTS".
  - **Festival pass:** headline = festival, top line "FESTIVAL PASS", date = festival range
    ("1 – 2 Dec 2026"), time = first pass session (reads better than "12:00 AM").
  - **Entry ticket** (no session): headline = festival, top line "ENTRY TICKET", festival range.
  - Single events and competition events print exactly as before.
- New placeholders `{{presents}}`, `{{festival}}`, `{{includes}}`, and fallbacks:
  `{{presents|LIVE IN CONCERT}}` prints the fallback when the value is empty (the fallback may
  contain plain placeholders such as `{{society}}`). Every built-in template's top line
  ("kicker") is wrapped this way and shrinks to one line, so festival tickets say
  "AUREX 2.0 PRESENTS" and other events keep the template's words. Royal Qawwali got a small
  festival line (empty outside festivals).
- Older batches and saved designs: re-downloading an existing festival batch now prints the
  session's details too (values are filled at download time). QR codes do not change, so
  already printed tickets keep scanning. Saved designs keep their own top line until edited.

## D-080 Printed tickets start with "Which tickets do you want to print?" (owner request, 2026-11-28)
- The "Ticket type" dropdown only showed "Sufi Night Ticket · Rs 1,000 · 498 left", so an
  organizer could not see which session it was for. Step 1 is now cards: the session's emoji
  and name (Qawwali Night), the ticket's own name under it when different, the date · time ·
  venue that will be printed, the price and "N can be printed". Sold-out tickets show "None
  left. Raise its quantity on Edit & tickets." and cannot be picked.
- Festivals group the cards like the festival page (D-070) with a one-line hint each:
  🎫 Tickets for one event, 🎟 Festival passes, 🚪 Entry tickets. Single events show a plain list.
- The wizard has four steps: 1. Ticket, 2. Design, 3. Edit, 4. How many. Earlier steps can be
  opened again from the step pills. Steps 2 to 4 show "Printing Qawwali Night · Sufi Night
  Ticket · Rs 1,000 · Wed, 2 Dec 2026 · 8:00 PM · Main Lawn" with **Change**; changing the ticket
  keeps the design (only the details change).
- The ticket is chosen once: the second "Ticket type" select on "How many" was removed (changing
  it after designing was confusing).
- With a single ticket type there is nothing to pick: the wizard starts at Design (3 steps).
- The serial prefix is suggested from the headline (Qawwali Night → QN) and follows the picked
  ticket until the organizer types their own; the quantity likewise.

## D-081 "What kind of night?" and suggested designs (owner request, 2026-11-28)
- Session kinds stay five (Workshop, Competition, Concert / night, Talk / panel, Other), but
  "Concert / night" covers qawwali, DJ nights, mushairas and galas, so printing could not know
  which designs fit. The session dialog now asks, only for those two kinds:
  - Concert / night → **What kind of night?** Qawwali / Sufi night, Mushaira / Poetry,
    Concert / live music, DJ night / party, Gala / Dinner, Theatre / Comedy, Convocation / Farewell.
  - Other → **What kind of event?** Sports / match, Exhibition / Expo, Trip / Tour, Auto show,
    Mela / Fun fair, Theatre / Comedy, Gala / Dinner, Something else.
  - "Not sure" is allowed (optional). It starts from a guess from the name while typing
    ("Qawwali Night" → Qawwali, "Futsal match" → Sports), so most organizers only check it.
- Stored in `event_sessions.style` (migration `20261128000600_session_style.sql`: nullable,
  check constraint on the printed-ticket category keys) through `set_session_style`
  (organizers only; only Concert / Other sessions keep a style, other kinds are cleared).
  `event_schedule` is unchanged; the organizer schedule reads the style separately.
- **Suggested designs:** step 2 shows only the six designs of the ticket's category ("Designs
  for Qawwali"), already filled in, plus the society's own templates, with "See all 96
  designs" / "Not quite right? See designs for other kinds of events" for the full gallery.
  Category = the session's style, else a guess from its name, else its kind (workshop →
  Workshop, competition → Competition, talk → Conference / Seminar, concert → Concert);
  festival passes and entry tickets → Festival / Mela; competition events → Competition;
  single events → a guess from the event name. When nothing fits, the full gallery opens as before.

## D-082 "What the ticket says" and a simpler "How many" (owner request, 2026-11-28)
- **Step 3 "Text & look"** starts with a card **What the ticket says**: the details this design
  prints as plain fields (Big name, Small line above the name, Date, Time, Place, and Festival
  name / Sessions included / Society when the design uses them). Each starts from the ticket
  (D-079) and can be retyped; changed fields say "Changed by you. Original: …" with
  **Use original**. Emptying a field prints the original. The ticket's name and price are shown
  as fixed ("cannot be changed here, so the paper always matches what is sold").
- Below it, "Colours, pictures and layout" is the existing editor (optional). Text layers with
  `{{ }}` show a hint pointing to the card instead of making organizers edit placeholders.
- The retyped words are stored on the batch's design as `design.texts` (keys limited to
  event_name, presents, festival, includes, date, time, venue, society; 200 characters each;
  checked by the design schema). They win over the event's values in the preview, the PDF and
  re-downloads (`withTexts`). They belong to the batch only: changing the picked ticket clears
  them, and "Save as my template" never stores them. "Edit design" on a batch shows the same card.
  Postgres needed no change (`print_design_problem` ignores extra keys).
- **Step 4 "How many"** asks one thing: the number (with 25 / 50 / 100 / 200 / 500 quick picks,
  only those that fit). A summary says "100 tickets numbered QN-0001 to QN-0100. Each Rs 1,000,
  together worth Rs 1,00,000 when sold. After this, 398 more Qawwali Night tickets can be printed
  or sold online." The serial prefix ("Letters before the number", made from the headline) and the
  batch name moved under **More options**, which opens by itself when the prefix has a problem.
  An empty batch name shows the headline in the batch list (D-083).

## D-083 Printed tickets page in plain words (owner request, 2026-11-28)
- The ticket table shows each ticket as on the picker (D-080): emoji, what it prints (Qawwali
  Night), the ticket's own name under it, and for festivals the printed date · time · venue,
  grouped 🎫 Tickets for one event / 🎟 Festival passes / 🚪 Entry tickets.
- Columns renamed: Ticket, Price, Total, Printed, **Can still print or sell** (was "Places
  left"). The footnote "Places left = quantity − sold online − on hold − printed" became a
  sentence: "the total minus tickets sold online, waiting for payment, or printed. A cancelled
  (voided) paper ticket gives its place back."
- The three how-it-works steps say Create (pick the ticket, choose a design, check the words,
  say how many) / Print / Sell & scan without jargon ("one per page for a printing press").
- An unnamed batch is called after what it prints ("Qawwali Night QN-0001 – QN-0100") instead
  of "Sufi Night Ticket batch", on the list and the batch page; a named batch shows the headline
  in its second line.
- Polish found while checking the screens: pass and entry tickets print "From 9:00 PM" (the
  first pass session, or the festival's first session for entry) instead of "12:00 AM", and
  "All day" when the festival has no sessions yet and starts at midnight. On every built-in
  template the ticket-and-price chip and the date / time lines shrink to one line (a long
  "Sufi Night Ticket · Rs 1,000" used to wrap out of its chip). "← Templates" in step 3 is
  "← Designs", as the step is called.

## D-084 Admins can do everything (owner request, 2026-11-28)
"Admin panel ma har chiz ki access honi chahiye ... society ko delete and suspend bi kr skta ho."
The plan was agreed in chat and built in one go. Migration `20261128000700_admin_full_control.sql`.
- **Admins act as owner of every society.** `org_role_of()` returns `owner` for the signed-in
  admin (only for their own session, never when asking about someone else), and `getOrgAccess`
  does the same in the app. So every organizer screen and function works for an admin: events,
  ticket types, sessions, payments review, team, payment accounts, printed tickets, reports.
  A blue banner on the dashboard says "You are working in this society as TickLO admin" and links
  back. `can_manage_session` also lets admins in. `my_sell_events` was changed so the admin's
  Sell menu does not list every event on TickLO.
  - Real impersonation ("log in as this student") was not built: it would mean signing in as
    someone else, which is risky and hard to audit. The admin user page shows the person's
    orders, tickets, societies and roles instead.
- **Suspend a society** (approved or pending): status `suspended`, reason saved, the status it had
  before is kept for the restore. Effects:
  - No new bookings, team registrations, waitlist places or printed batches (trigger
    `guard_event_sales` on insert). Organizers cannot create or change anything (trigger
    `guard_frozen_org` on organizations, events, ticket types, sessions, payment accounts,
    invites, ticket designs). They may still cancel an event and review payments already sent.
  - **Tickets already sold stay valid and scanning keeps working** (agreed in chat).
  - Its public page and events are hidden from visitors. People who booked or hold a ticket
    still see the event and society (new policy helpers `holds_ticket_for_event/org`), so My
    tickets keeps working.
  - Events waiting for approval go back to draft. A checkbox also cancels the upcoming events
    (normal cancel flow, ticket holders emailed).
  - The owner gets an email (new template `society-status`) and sees the reason on the dashboard.
  - "Lift suspension" restores the old status and emails the owner.
- **Delete a society.** Type the society's name to confirm, give a reason.
  - Never sold anything (no orders, tickets, printed batches or team registrations): deleted for
    good with its events, team and payment accounts; the proof file and logo are removed from
    storage (best effort).
  - Sold something: `deleted_at` is set instead, so orders, tickets and payment records stay
    for disputes (the database refuses to delete events with orders anyway). Upcoming events are
    cancelled and ticket holders emailed. The society disappears everywhere, and its team loses
    access (`org_role_of` returns nothing for a deleted society). "Bring back" restores it
    **at any time** (the plan said 30 days; there was no reason to remove the option later).
    Its link stays reserved.
  - The name, link and reason are saved in the audit log, so Decisions still shows the name.
- **Edit a society:** name, link, university, type (admin-only fields). Logo, about and social
  links: through the dashboard as owner.
- **Payment accounts:** turn any account off or on from the society page.
- **Events:** pause / resume ticket sales (new columns `events.sales_paused_at/_reason`; the
  event page says "Ticket sales are paused for now. Tickets already bought still work.");
  unpublish (back to draft with the reason) and delete only when nobody booked; cancel as
  before. Everything else (date, venue, tickets, capacity) through the dashboard as owner.
- **Orders and tickets:** approve or reject any payment, send the tickets email again, correct the
  buyer's name / email / phone, cancel one ticket, mark an order refunded. A refund sets the
  order to `rejected` with "Refunded: <note>" plus `refunded_at/refund_note/refunded_by`, cancels
  its unused tickets and frees its places (then the waitlist runs). Refused if a ticket was
  already used at the gate. Free orders have no refund button (cancel the ticket instead).
- **Users:** edit name, phone, university and login email (changed in Supabase Auth with
  `email_confirm`, a trigger copies it to the profile); send a password reset link; sign out of
  every device (`auth.sessions` deleted, takes effect within the hour the current token lasts);
  delete the account (type DELETE). No orders, tickets, payments, disputes or societies created:
  deleted for good. Otherwise personal details are wiped (name "Deleted user", email, phone,
  identities, password), the login is banned, they leave every team, and their orders and
  tickets stay as "Deleted user". Society owners must hand over first; admins must lose admin
  access first; nobody can delete themselves. Deletion requests (AUTH-08) are now handled here
  instead of the Supabase dashboard.
- **Site settings:** an announcement banner (navy or amber, up to 300 characters) above every
  page, table `site_settings` (one row, readable by everyone, written by `admin_save_site_settings`).
- **Emails:** failed ticket, payment and team emails get "Send again" in Logs → Emails.
- **Overview:** new tiles for societies, suspended societies, upcoming events and paused sales.
- Every new action needs a reason where something is taken away, writes the audit log and shows
  in Decisions (new labels: Suspended, Restored, Deleted, Unpublished, Sales paused / resumed,
  Refunded, Account deleted). Organizers see their society's suspension in History too.
- Public lists (events, sessions, societies, society page) skip deleted societies explicitly,
  because admins can read them.
- Applied to TickLO Production on 2026-11-28 with follow-up `20261128000800_admin_helpers_private`:
  revoking EXECUTE from `public, anon` is not enough on Supabase, because its default privileges
  grant new functions to `authenticated` directly. Internal helpers must also be revoked from
  `authenticated`.

## D-085 Mobile menu opens with everything at once (owner request, 2026-11-28)
"Mobile ma menu flyout ma items load hony ma time lgta hy."
- Two causes: (1) each row of the menu panel faded in one after another (60 ms + 35 ms per row,
  300 ms each), so the last rows and Log out finished about 0.6 s after the tap and it looked like
  loading; (2) while the signed-in part of the header was still coming from the database, the
  quick version of the header had no menu button at all on phones.
- Now the rows show together with the panel (checked in headless Chrome at 390 px: every row fully
  visible 20 to 50 ms after the tap, the panel's own 200 ms slide stays). The quick header has the
  menu button too: Events and Societies plus grey placeholder rows until the rest arrives.
  Open / closed is shared between the two versions, so a menu opened early stays open and fills in.

## D-086 Event day: one entry point, two clearly different jobs (owner request, 2026-11-28)
Organizers complained they could not tell which scanner is for what. Causes found: `/scan`
(let people in) and `/sell` (sell paper tickets) looked the same (same camera box, same green
result), the words overlapped ("Scan & sell", "Gate sale" inside the entry scanner, "scanner" as a
role and a screen), and organizers saw both "Scan" and "Sell" in the header. Owner picked
suggestions 1, 2, 4, 5, 6 and 7 ("point 3 k ilawa sab kr do"); 3 (the app noticing a wrong screen
and asking for the gate-sale payment at scan time) is not built, so the "Gate sale: Off / Cash…"
choice on the entry scanner stays as it was (D-042).
- **One link "Event day"** (`/event-day`) replaces "Scan" and "Sell" in the header, the account
  menu, the footer and the home-screen shortcut ("Sell tickets" shortcut stays because the Sell
  screen's install hint names it). It lists each event with big cards per job: **At the gate**
  (green, "Let people in…") and **At the desk** (amber, "Sell paper tickets… Nobody goes in from
  here"), plus "Ambassador: my link & rank". With exactly one job in total it opens that screen
  (like `/scan` and `/sell` did). The card of the job this phone did last is marked "Last time"
  (localStorage, no auto-redirect, so nobody gets stuck on a screen). `/scan` and `/sell` without
  an event now redirect here; invite acceptance for volunteers and the seller login landing with
  several events go here too. Event-level links `/scan/<id>` and `/sell/<id>` are unchanged, so
  links already sent on WhatsApp keep working.
- **Colour per job:** a wide band at the top of each screen: green "ENTRY · People go in when the
  screen turns green" (with the door name for festivals) or amber "SELLING · Nobody goes in from
  this screen". Camera frame green / amber. A successful sale is now an amber full screen with
  "Give the ticket. Entry is at the gate." (green stays reserved for "let them in").
- **Plain words:** "Start entry scanning", "Which door are you at?", "Main gate" (session doors
  say "Only tickets that include this session", a "Now" badge on the running session), "Change
  door", "Back to Event day", "QR not working? Find by name" (was Manual check-in), "Sell
  tickets" tab (was Scan & sell), seller banner "Sell tickets" (was Open scanner). The role
  `scanner` is shown as **Gate volunteer** everywhere (team, invites, invite email, admin,
  volunteer list on the event page); the database value stays `scanner`. The app's language
  stays English; WhatsApp messages are Roman Urdu like D-042.
- **Organizer "Event day" card** on the event overview (published events, until gate access ends
  6 h after the event): gate panel and desk panel (desk only when the event has printed tickets,
  otherwise a pointer to Printed tickets), each with who can open it, the link + Copy, a QR code,
  "Send on WhatsApp" (ready-made Roman Urdu steps, recipient chosen in WhatsApp), "Print guide"
  and "Open". The old "Open scanner" button there is replaced by this card; "Gate scanners" is
  now "Gate volunteers".
- **First-time guide:** the first time a phone opens the gate or desk screen it shows 3 steps and
  3 tips for that job (remembered per job on that phone); "How it works" in the band opens it
  again. **Printable guide** at `…/events/<event>/guide?mode=gate|desk`: one page with the job
  colour, a QR that opens the screen, the steps, what each colour means and the tips, to stick at
  the gate or the desk.
- **Session doors:** the session page's button (`/manage/<id>`) is now "Let people in at this
  door" (green) and only shows to people who may scan that session (it used to lead managers
  without scan access to "Not allowed"); others see how to get access and that the check-in
  list below still works.
- No database change.

## D-087 Festival tickets set up next to their session (owner request, 2026-11-28)
Organizers complained that after adding a night like "DJ Night" on Schedule they had to go to a
different tab (Edit & tickets), add a ticket and tick DJ Night under "What does this ticket open?".
Competitions already set their fee inside the session form (D-044); workshops, nights and talks did
not. Owner asked for all five suggestions ("sab bana do").
- **"How do people get in?" in the session form** (workshop, concert, talk, other): *Festival pass
  holders get in* (was "Included in all-access passes", now names the passes that open it) and
  *Sell a ticket for this session* with ticket name (empty = "<session> ticket"), price, how many
  (empty = the session's seats; one of the two is needed), early-bird price + date. New workshops
  start with it ticked (limited seats), new nights/talks with passes ticked, as before. A warning
  shows when neither is ticked.
- **What the form edits:** a normal ticket type that opens only this session, so it is also listed
  on the tickets tab and can be edited in either place. The form edits it in place only when it is
  the *one* ticket for this session alone; with several prices (Student, General) or a ticket for
  several sessions the form lists them with a link to the tickets tab. Student card, sale dates
  and extra prices stay on the tickets tab ("Add another ticket" link opens that form ready).
- **Server:** `saveSession` checks the ticket with the same rules as the ticket form *before*
  saving the session (errors show under the fields), then creates it (`set_ticket_type_access`
  to this session; if that fails the new ticket is deleted, so it never stays a pass), updates
  name / price / quantity / early bird (description, sale dates and student card are kept), or
  deletes it when unticked. Database rules did not change: price locked after the first booking,
  no delete with bookings, quantity not below sold (the box is locked in the form once sold). If
  the session saved but its ticket did not, the dialog closes (no duplicate session on retry) and
  says why. Sale ends when the session starts (D-064 default).
- **After adding a session nobody can get into:** a short dialog "DJ Night saved. How do people get
  in?" → *Sell a ticket for DJ Night* (opens the session form at that section via
  `?ticket=<session>`), *Let festival pass holders in* (saves the session with passes on), *Create a
  festival pass* when there is none, *Later*.
- **Schedule cards:** a "Way in" row lists its tickets (price, sold) and the passes that open it, with
  **Add a ticket** / **Edit ticket** buttons; red "Nobody can get in yet" when there is none, and
  "Included in passes, but no pass yet · Create a pass". It replaces the long red pill and the
  "In passes" pill.
- **Tickets tab grouped** like the public sidebar (D-070): 🎟 Festival passes, 🎫 Tickets for one
  event (by the session's start), 🚪 Entry tickets, 🏆 Competition entries. For events with sessions,
  adding a ticket asks first: *Festival pass* or *Ticket for one event* (pick the session; the
  form opens with that session ticked and the name filled in). Links: `?new=pass`,
  `?new=session&session=<id>`. Single events keep the plain "Add ticket type" button.
- **Details tab:** event details (and Duplicate event) move from Edit & tickets to a new
  `…/details` tab. `…/edit` stays the tickets page (links in emails and bookmarks keep working)
  and is called **Passes & tickets** for festivals, **Tickets** otherwise. Tab order: Overview,
  Payments, Details, Schedule, tickets, Attendees, … Texts that said "Edit & tickets" now say "the
  tickets tab".
- **Setup checklist (festivals):** the step is "Passes & tickets" and is done only when every
  non-competition session has a way in; otherwise it says "N sessions with no way in yet" and links
  to Schedule.
- No database change. Booked = non-expired orders *or* printed tickets (the tickets tab only looked
  at orders before; the database already counted both).

## D-088 Emails to TickLO admins: instant alerts and a morning digest (owner request, 2026-11-28)
Admins got no email at all; everything waited on the dashboard. Owner picked parts 1 and 2 of the
suggestion ("1 and 2 kar do bss"); the weekly report and 48-hour reminder were not built.
- **Who gets them:** every account with admin access that is not suspended or deleted, one email
  each (recipients stay private). No setting to turn them off yet.
- **Instant emails, only when an admin has to act** (one layout `emails/admin-alert.tsx`, one
  button straight to the page, sent after the response with `after()` so nobody waits for SMTP):
  - New society registered / rejected society resubmitted (with the earlier rejection reason,
    university, who registered, society head) → Approvals.
  - Event sent for review (or resubmitted). When it starts within 3 days the subject starts with
    "Starts in N days:" and the email asks to review it today → Approvals.
  - Possible duplicate payment proof (what matched) → the order page. The society still gets its
    own warning email as before.
  - New dispute (with the student's message) → the order page.
  - A buyer reaches 3 rejected payments (same rule as the Fraud page: "Event cancelled" does not
    count) → the user page. Sent once per person (checked in the email log), not when suspended.
- **Morning digest** at 9:00 PKT (`/api/cron/admin-digest`, Supabase cron `0 4 * * *`):
  waiting societies, events and "Other" universities with how long each has waited (red after
  24 hours, or when an event starts within 3 days); open disputes, unreviewed duplicate payments,
  account deletion requests and emails that failed in the last 24 hours; events today and
  tomorrow; yesterday's new accounts, bookings and tickets. Subject e.g. "TickLO daily: 4 waiting,
  2 need attention".
  - **Not sent on quiet days** (nothing waiting, nothing needing attention), so it is never noise.
  - At most once per Pakistan day, checked in the email log, so a double cron call does not repeat it.
- Not emailed to admins: single orders, proofs, tickets, other admins' decisions (Decisions page).

## D-089 University names always shown as "Name (City)" (owner request, 2026-11-28)
Owner: "universities ka naam then bracket ma city", and a city already in the name should be taken
out, e.g. "Bahria University Islamabad" shows as "Bahria University (Islamabad)". Replaces the
D-059 rule that skipped the city whenever the name contained it.
- `universityLabel` takes a city off the end of the name (plain, after a comma or dash, or in
  brackets) and then adds "(City)". An all-lowercase city is capitalised ("islamabad" → "Islamabad").
- A city that is part of the real name stays and no bracket is added: it sits at the start
  ("Lahore University of Management Sciences") or follows "of", "the", "at", "in", "for", "and"
  ("University of Karachi").
- Stored names are cleaned too (owner follow-up "database ma bhi names clean kr do"), migration
  `20261128000900_university_names_without_city`:
  - `university_clean_name(name, city)` applies the same rule in SQL; a trigger runs it on every
    insert/update (admin form, approval, "Other" request), and capitalises an all-lowercase city.
  - Existing rows are cleaned: Bahria, COMSATS and FAST campuses become "Bahria University",
    "COMSATS University", "FAST National University", each with its own city.
  - Because campuses now share a name, the unique index is on (name, city) instead of name.
  - `request_university` matches a typed name after cleaning and within its city, so
    "Bahria University Karachi" links to the Karachi campus. The same name with another city files
    a new request (could be a real new campus); an admin can merge it.
  - `universityLabel` still strips a city from the end, so the old live build and any unclean
    name both show correctly.
- Now used everywhere a full university name is listed: pickers, admin society/user pages,
  Approvals, Campus ambassador campus list, the public society page, the event filter dropdown and
  the admin alert and digest emails. Cards that show the short name (LUMS, NUST) are unchanged.

## D-090 Privacy policy, Terms, About us and Contact us (owner request, 2026-11-28)
Owner: "Privacy policy aur terms professional bana do, … About Us and Contact us pages bi".
- `/privacy` and `/terms` are final (no "Draft" banner). Shared layout `components/legal/legal-page.tsx`:
  hero with "Last updated" (`LEGAL_UPDATED` in `lib/site.ts`), an "At a glance" summary, numbered
  sections with a sticky contents list on desktop and a folded one on phones, contact card at the end.
- Both name the operator as **BKR Tech Solutions (SMC-Private) Limited** (SECP CUIN 0332540), governing
  law Pakistan, courts of Islamabad. They describe what the code really does (societies are the
  organizers and receive the money, who sees what, Supabase Mumbai / Hostinger / Cloudflare, sign-in and
  7-day referral cookies, account deletion from the profile). They are a careful plain-language draft,
  not reviewed by a lawyer.
- Retention: payment screenshots and student card photos are deleted **90 days after the event ends**
  (answers the open question). Needs `PROOF_RETENTION_DAYS=90` on Hostinger and the new
  `ticklo-cleanup-proofs` job (daily 2:30 AM PKT) from `supabase/ops/app-cron.sql`.
- `/about`: TickLO story (before / with TickLO), values, how it works for students and societies, and
  "Built by BKR Tech Solutions" with facts from bkrtechsolutions.com (SECP, PSEB, Islamabad and Oslo,
  120+ projects, 60+ clients, 25+ specialists) and the founder card (Abubakar Siddique, Founder & CEO).
  The site's "8+ years" claim was left out because it does not match the 2024 founding.
- `/contact`: support email (ticklopakistan@gmail.com), business email (info@bkrtechsolutions.com.pk),
  call / WhatsApp +92 (320) 6068300 (Abubakar Siddique), address Bahria University H-11 Campus with the
  owner's Google Maps link and an embedded map, a contact form and quick answers.
  - The form (name, email, optional mobile, topic, message 20–2000) emails the support inbox with
    Reply-To set to the sender (`EmailMessage.replyTo`, new). Hidden honeypot field, 5 per hour per IP
    and 3 per hour per email. Logged-in people get their name, email and phone filled in, and the
    email says which account sent it.
- Footer "TickLO" column: About us, Contact us, Privacy policy, Terms of use (the mailto link is gone);
  copyright line uses the legal company name.
- Header (owner follow-up): "About" and "Contact" after the main links. Always in the mobile menu; in the
  desktop pill from 1024 px when there are up to 6 links, from 1280 px when there are 7 (a signed-in
  organizer who also scans), so the pill never pushes the account button off the row.
- Social pages (owner follow-up): Instagram @tickloapp, Facebook and LinkedIn (`SOCIAL` in `lib/site.ts`)
  as round icon links in the footer, a "Follow TickLO" card on Contact, the About page call-to-action,
  text links in every email footer, and Organization structured data (`sameAs`) in the root layout.
  lucide 1.x has no brand icons, so `components/social-links.tsx` draws them in the same stroke style.
  The Instagram link is stored without its `?dmpr=` share-tracking part.

## D-091 Share event button for organizers (owner request, 2026-11-29)
Owner: "organizers k pass aik option hona chahiye share event jis py click kr link bi share hota ho qr
code bi generate hota ho". Agreed scope after discussion: link and QR only (no poster, no story image,
no editable message box, no tracking of where bookings came from), plus a good English message.
- **Where:** a "Share event" button in the event dashboard header (layout, so every tab) and in the
  Overview Share card. Published and not ended: opens the box. Draft / pending / rejected: greyed out
  ("once TickLO approves it"). Cancelled or ended: not shown. Link-only events get a note.
- **Message** (`lib/share.ts`, not shown in the box, sent with the share): title, "by <society>",
  date (one day: date · time, several days: "date to date"), venue, a ticket line and a call line, then
  the link. Ticket line: lowest price on sale now ("Tickets from Rs 500", "Tickets Rs 500" when there is
  one price, a free ticket next to paid ones does not make it "free"), "Free entry, ticket required",
  sold out → "Join the waitlist" (the waitlist is always open for sold-out tickets on open events),
  sale not started → "Tickets go on sale soon", competition registration open → "Registration is open",
  otherwise "See all the details". Sales paused by TickLO → details line only. No "PKT" in the time,
  it is for students.
- **Channels:** WhatsApp gets the message with the title in `*bold*`. The phone share sheet ("More
  apps", only where `navigator.share` exists) gets the plain text and the link separately. Facebook and
  LinkedIn share URLs accept only a link, so clicking them copies the plain message and says "paste it
  in your post"; their preview card comes from the page's Open Graph tags (poster, name, date).
- **QR:** drawn in the browser (`components/share/qr-art.ts`), error correction H with the TickLO
  ticket mark on a white plate in the middle (plate under 8 % of the code, on the module grid). PNG
  1024 px (canvas), SVG with the mark embedded as a data URL (works offline and in design tools), full
  screen (a full-viewport dialog plus the browser Fullscreen API where allowed). The JS zxing decoder in
  the repo fails on any level-H code, even one without a logo, so scanning was checked with the macOS
  CoreImage QR detector instead: all pass at 1024, 300 and 150 px.
- **Sessions:** festivals and competitions get a "What to share" picker: the whole event or any session
  that has not ended (hidden sessions too, marked), each with its own page link, message and QR. A
  session's price counts tickets that open it (passes only for sessions that passes cover).
- Small cleanup: `lib/clipboard.ts` `copyText` is now shared by CopyButton, the ambassador screen and
  the share box.

## D-092 Basic SEO (owner request, 2026-11-29)
Owner: "ticklo ki basic seo kr do, meta title, meta description etc basic kr do".
- **Titles:** root template `%s | TickLO` (was `%s · TickLO`), default and home title "TickLO |
  University Event Tickets in Pakistan" (under 60 characters). Events page "University Events in
  Pakistan", Societies "University Societies". Event pages "<event> Tickets", competitions
  "<event> Registration". Society pages add the university short name: "Music Society (NUST)".
- **Descriptions:** home "Book tickets for concerts, qawwali nights, festivals and competitions by
  university societies across Pakistan. Free for societies, QR tickets that work offline." (TickLO is
  free for societies). Event descriptions lead with date, venue, society and university, then the
  event's own text; society descriptions lead with name and university unless their about text
  already starts with the name. Everything is clipped to 160 characters on a word boundary.
- **One helper** (`lib/seo.ts` `pageMetadata`) gives a page its title, description, canonical link,
  Open Graph (site name, en_PK, url, image) and Twitter card, because Next replaces the whole
  `openGraph` object of the layout when a page sets its own. Default share image
  `/brand/ticklo-og.png`; society pages use their logo, events and sessions their poster.
- **No canonical in the root layout:** it would be inherited by pages without their own and point
  them at the home page. Each indexable page sets its own.
- **Indexing:** private areas get `noindex, nofollow` in their layouts (org, me, checkout, scan, sell,
  event-day; admin and manage already had it; invite, not-allowed, offline pages). Login and the
  password pages are noindex (login keeps `follow`). Sign up stays indexable (societies search for it).
  Link-only events stay noindex (unchanged).
- **robots.txt:** allow `/`, disallow the private prefixes and `/e/*/*/register`; points to the
  sitemap. A localhost `NEXT_PUBLIC_SITE_URL` blocks everything, so a local or misconfigured build is
  never indexed. It is generated at build time.
- **sitemap.xml:** force-dynamic (fresh on every request, no database call during the build). Static
  pages, approved and not deleted societies, published public events of approved societies ending in
  the last 365 days or later, listed sessions of upcoming public events. Cancelled, draft and
  link-only events are left out. If the database fails, the static pages are still listed.
- **Structured data:** the root JSON-LD is now a graph of Organization and WebSite (with SearchAction
  to `/events?q=`). Public event pages (not previews, not link-only) get a schema.org Event: start
  and end, Scheduled or Cancelled, offline, Place with venue + university + city + PK, poster,
  organizer (society page), AggregateOffer in PKR (lowest and highest current price, InStock /
  SoldOut / PreSale / Discontinued, earliest sale start). Session pages keep only meta tags.
- **Keywords meta:** a short list (university events Pakistan, concert tickets, qawwali night
  tickets, city names). Search engines mostly ignore it; it is harmless.
- **Search Console:** optional `GOOGLE_SITE_VERIFICATION` env var renders the verification meta tag.


## D-093 Team roles: hand-over, leaving, Members invite gate volunteers, undo at the gate (owner request, 2026-11-29)
Owner asked what each society role should be allowed to do and whether the owner ("admin") can be
transferred; after the suggestion they said "kar do" (build all of it).
- **Roles stay three:** Owner, Member (core team), Gate volunteer (database value `scanner`). No
  "co-owner" role; letting Members invite gate volunteers covers the event-day need.
- **Owner hand-over:** Team page → "Hand over the society" (real owner only; a TickLO admin keeps the
  instant path in Admin → Users → Roles, D-037). Only a **Member** can be picked (a gate volunteer is
  made Member first); the owner types the society name to confirm. The Member gets an email and an
  amber banner on every dashboard page with **Accept and become owner** / **Decline**. Nothing
  changes until they accept; on accept the old owner becomes a Member in the same transaction, both
  are emailed, it is in the audit log, and the new owner lands on Society profile to update "Who
  leads the society?". One open request per society, it ends after 7 days, a new request replaces
  the old one, the owner can cancel it, and it closes by itself when the team changes (owner
  changed, the Member left, was removed or became a gate volunteer). Table `org_owner_transfers`;
  functions `request_owner_transfer`, `respond_owner_transfer`, `cancel_owner_transfer`,
  `org_owner_transfer`.
- **Leaving:** Members and gate volunteers leave from the Team page (Members) or Profile → "Your
  society teams" (everyone; gate volunteers have no dashboard). The owner sees "Hand over to leave"
  instead. Leaving removes their gate assignments and session-manager places for that society's
  events (`leave_org`). `remove_member` now also removes session-manager places (before, a removed
  person kept scanning the sessions they managed).
- **Members:** keep everything they had (events, payments, printed tickets, desk selling, scanning,
  ambassadors, history, society profile) and now see the **Team** tab: the team list (read only)
  and the invite form with **Gate volunteer** only; they can revoke gate volunteer invites. They
  cannot see or replace the owner's Member invites (`ALREADY_INVITED`). Adding Members, changing
  roles, removing people, payment accounts, the society head and the hand-over stay owner-only.
- **Cancelling a published event is owner-only** (and TickLO admins): it hits every buyer and the
  society has to return money itself. Members see "Only the society owner can do that". Deleting a
  draft stays with Members.
- **Gate volunteers:** unchanged access (only events they are added to, until 6 h after the event;
  no dashboard, no payments, no full phone or email). The live count was already on the gate screen.
  New: **Undo** for a check-in made by mistake. The gate screen lists the last 5 people this phone
  let in ("Just let in on this phone"); a gate volunteer can undo **their own** check-in for
  **2 minutes**, the owner, Members, admins and that session's managers can undo any check-in any
  time while the event is on (also from Find by name and the dashboard Attendees list). An undo is
  logged in `checkins` with the new result `undone` and in the audit log; the ticket can be scanned
  again. Undoing a festival door only removes that door's check-in; the ticket stays "checked in"
  if it was used at the main gate or another door. A paper ticket that the scan counted as sold
  stays sold (undo the sale on the Printed tickets page if it was not paid).
- **Find by name** shows the last 4 digits of the phone and the university next to each name (and
  searches by those 4 digits) so two people with the same name can be told apart. The full number
  is never sent to the gate phone (`phone_last4`, NFR-07).
- Migration `20261129000100_team_roles.sql`; DB tests `tests/db/team-roles.test.ts`.

## D-094 Event poster frame follows the poster's shape (owner request, 2026-11-30)

- The event page hero used a fixed 4:5 frame, so a square poster (e.g. Mushkpuri Snow Trip) showed
  empty navy bands above and below it.
- **Phone:** the poster fills the full width at its own ratio (square stays square), no height cap.
- **Tablet and up:** the frame keeps the old size (full column width, 560px tall). The poster is
  shown whole in the middle, never cropped, and a full-colour blurred copy of it fills the space
  left on the sides (top and bottom for a landscape poster), so nothing looks empty. A faded blur
  over navy (the first try) read as empty strips; showing the poster at full column width with no
  cap made a square poster too tall and pushed the title below the fold.
- **Tap the poster** to open it full size in a dialog, with a link to the original file
  (`components/poster-hero.tsx`).
- We do not store poster dimensions; `width`/`height` on the image (1080x1350) only reserve space
  until the file loads, then the real ratio takes over.
- Same fix on the session page and the competition registration page: the poster shrinks to its
  own shape instead of sitting in a full-width navy box.

## D-095 CNIC field type in forms (owner request, 2026-12-01)

- New field type **CNIC (XXXXX-XXXXXXX-X)** in the registration and ticket form builders.
- Format: the Pakistani CNIC is 13 digits in **5-7-1** groups (e.g. `35202-1234567-1`). The request
  said "XXXXXX-YYYYYYY-Z" (6 digits first), which would be 14 digits; we used the real NADRA format.
- Accepted: 13 plain digits or exactly `XXXXX-XXXXXXX-X`; the first digit is never 0. Dashes in
  other places are refused. Stored always as `XXXXX-XXXXXXX-X`.
- While typing, the box takes digits only and adds the dashes itself (numeric keypad on phones).
- Checked in the browser (`lib/cnic.ts`, `checkAnswers`) and again in Postgres
  (`validate_form_answers`); `set_session_form` and `check_ticket_fields` accept the new type
  (migration `20261201000100_cnic_field.sql`).
- A CNIC field always shows the "Sensitive detail" note in the builder, whatever its label.
- **Same CNIC twice in one team is refused** (owner follow-up, same day), like the D-074 mobile /
  email / roll number check: "Member 2 has the same CNIC as member 1." Compared per CNIC field of
  the form, after formatting, so `3520212345671` and `35202-1234567-1` count as the same. The
  register and edit-team screens mark the repeated box ("Same CNIC as member 1"); Postgres
  refuses it too (`clean_members_form`, migration `20261201000200_team_repeat_cnic.sql`). The
  server actions do not load the form, so there the database message is what people see.
  Only within one team: the same CNIC in two different teams is still allowed.

## D-096 Easier organizer dashboard: sidebar, bottom bar, next step, to-do list (owner request, 2026-12-01)

Organizers said the app is detailed and useful but a bit hard to find your way around. The
features stay; only the way to reach them changes. No database change.

- **Navigation.** The society tab row (5) and the event tab row (10) are gone.
  - **Desktop (lg and up):** a left sidebar with the society (logo, name, status, public page),
    its pages (Events, Team, Payment accounts for owners, Profile, History), **Your events** (live,
    upcoming and drafts, up to 6, plus the open event) and **New event**. The open event expands
    into its 4 groups.
  - **Phones and tablets:** a fixed **bottom bar** like an app. Inside an event it shows the
    event's 4 groups; elsewhere the society pages ("Payment accounts" is shortened to
    "Accounts"). No hamburger menu: people who are not used to apps do not open one. A
    **Switch event** menu sits next to "All events" at the top of an event.
  - The paper ticket designer (`/print/<batch>/design`) hides both, it needs the width.
- **4 event groups instead of 10 tabs:** Overview; **Setup** (Details, Schedule or Competition,
  Tickets); **Sales** (Payments, Attendees, Paper tickets, Ambassadors); **Report** (Report,
  History). The pages of the open group show as sub-tabs, with one plain line under them saying
  what the page is for. The URLs did not change, so old links and emails still work.
- **Red count badges** for payments waiting to be checked: on Events (whole society), on each event
  in the sidebar and switcher, on Sales and on the Payments sub-tab.
- **Event overview follows the event's stage** (`eventStage`): setup (draft or rejected), waiting
  for approval, selling, event day (from 24 h before the start), ended, cancelled. Each stage puts
  **one next step** on top: the first missing setup step with "Do this now" (or "Send for
  approval" when everything is ticked; "Change the date first" when the start has passed), the
  rejection reason, "TickLO is checking your event", "N payments to check", "Share your event",
  the Event day card, "See how it went" (Report), or the cancellation reason. Numbers are hidden
  while the event is not live (they would all be 0). The setup checklist now also shows on Details.
- **Society dashboard:** a **to-do list** (payments to check, events TickLO sent back, the next
  step of each upcoming draft, event day, events that ended in the last 7 days), "All caught up"
  when empty, then the events in **Live and upcoming** (soonest first), **Drafts** and **Past and
  cancelled**. A draft whose date has passed gets no task (it can only be fixed or deleted).
- **How TickLO works** (3 steps, the current one highlighted) shows on the dashboard until the
  society's first event goes live.
- **Help:** "Need help? WhatsApp us" in the sidebar and under the society name on phones, opening
  TickLO's support WhatsApp with "Hi TickLO, I need help with my TickLO organizer dashboard. My society is <society>." (first
  version said "the dashboard of <society>", which read like the society's own dashboard)
- **Simple English, no Urdu toggle** (owner: English stays the main language; a toggle maybe later):
  the event status "Published" is now **Live** everywhere; "Printed tickets" is **Paper tickets**;
  "Submit for approval" is **Send for approval**; the visibility field asks **Who can find this
  event?** with "Public: anyone can find it on TickLO" and "Hidden: only people with the link".
  Requirement IDs that showed on screen ("(FES-14)", "(ORG-06)") are removed.
- Pure helpers in `lib/org-nav.ts` (unit tests `tests/unit/org-nav.test.ts`), the cached query
  `lib/queries/org-nav.ts` (events and payments waiting, shared by the layouts and the dashboard in
  one request) and the components in `components/org/org-nav.tsx`.

## D-097 Modern organizer app shell (owner request, 2026-12-01)

Builds on D-096. The organizer dashboard now looks and behaves like an app, not a page of the
website. No database change.

- **Own app shell:** `/org/<society>/...` no longer shows the website header and footer. The
  sidebar runs the full height on the left edge and the page is white. `/org` (My societies) and
  `/org/new` keep the website header (route group `app/org/(site)`, same URLs). The admin
  announcement banner still shows, above the page.
- **Light sidebar** (`#F7F9FB`, hairline border) instead of a navy one: navy sidebars read as
  older admin templates; navy stays for headings and the money card.
  - Top: **society switcher** (logo, name; menu lists every society the person runs with their
    role, Your public page, Register a society, TickLO website). An admin working in a society they
    are not a member of sees it there too.
  - **Search** button (Ctrl K / Cmd K anywhere).
  - Society pages, then **Your events** with a small poster thumbnail (or the format emoji) and a
    status dot: green Live, amber Waiting for approval, grey Draft, red Sent back. A red badge
    replaces the dot when payments wait. The open event expands into Overview, Setup, Sales,
    Report (short fade-in).
  - Bottom: Need help? WhatsApp us, the **account menu** (My profile, My tickets, Admin for admins,
    Help on WhatsApp, TickLO website, Log out) and **Collapse**.
- **Active item:** soft green background, green icon and a thin green bar on the left (no bar on
  the nested event groups, where the indent line already shows the level). Icons 20 px, labels
  14 px.
- **Collapse to an icon rail** (72 px) with tooltips; the choice is kept in the `ticklo_sidebar`
  cookie (1 year) so the server draws the right width on the first paint, no jump. The cookie name
  lives in `lib/org-nav.ts`: a constant exported from a `"use client"` file is a client reference
  on the server, so the layout could not read it (found in the visual check).
- **Top bar** (sticky, blurred white): breadcrumbs on desktop ("Society › Event › Sales ›
  Payments", each step a link, the page you are on in bold) and New event outside an event.
  Phones: society switcher, search and the account menu. Inside an event on phones the
  "← All events" and Switch event row stays; desktop has the breadcrumbs instead.
- **Search (command palette):** jumps to the open event's pages (with the Event day guide), every
  event, events with payments to check, the society pages, Create a new event, your public page
  and WhatsApp help. Every typed word must match the name or a few extra words (e.g. "jazzcash"
  finds Payment accounts for owners, "volunteers" finds Team and the Event day guide). Arrow keys,
  Enter, Esc. No new library.
- **Flat cards in the shell:** only the shadow part of `shadow-card` is replaced (`--tw-shadow`),
  so a card keeps its own ring colour; boxes without a ring get a hairline border so they do not
  melt into the white page. Public pages are unchanged.
- **Dashboard home:** "Good morning / afternoon / evening, <first name>" (Pakistan time) and an
  **At a glance** bento: a big navy card with the money collected (online + paper cash received)
  for live events and those that ended in the last 7 days, and tiles for tickets sold, payments to
  check (red, opens that event's Payments), live events and drafts. Shown once the society has had
  an event live; before that "How TickLO works" shows instead.
- **Phone bottom bar:** a green pill slides to the open tab (300 ms, off with reduced motion).
- Simple English: the "Review baqi" labels on the Payments tab and the live numbers are now "To
  check" and "Payments to check". The order status badge "Review mein hai" stays: students see it
  too and it comes from the requirements.
- Checked with a temporary preview page (sample data, removed) in Chromium at 1440 px (sidebar,
  rail, switcher, account menu, search) and 390 px (top bar, bottom bar): no console errors. Not
  yet seen with real data inside an event (needs an organizer login).

## D-098 About page links to TickLO's page on the BKR website (owner request, 2026-12-01)

- BKR Tech Solutions now has a TickLO product page at bkrtechsolutions.com/products/ticklo (plus
  /products and a case study at /portfolio/ticklo). The About page's company card now shows two
  links: "TickLO on bkrtechsolutions.com" (the product page) and "About BKR Tech Solutions" (the
  company homepage). The two sites link to each other, which helps search engines connect TickLO
  to the company that built it.
- The URL lives in `COMPANY.productPage` in `web/lib/site.ts`.

## D-099 Built-in form details can change type or be deleted (owner request, 2026-12-01)

- In the ticket and registration form builders, the built-in details (University, Mobile number,
  Email, Roll / student ID, and Name on ticket forms) now have a **delete** button, and their
  **type can be changed** like any other field. Example: an organizer renamed "University" to
  "CNIC as per Govt. of Pakistan" and could not make it a CNIC field.
- A built-in detail fills the ticket's or member's own columns (holder_university, phone…), so
  the database still keeps its type. When its type changes, the builder turns it into the
  organizer's **own question**: same label, help text, required / optional and place, a new id.
  No database change.
- **Name** keeps its type (it goes on the ticket and the team list). On a competition form it can
  still not be deleted (always asked and required); on a ticket form deleting it means the
  buyer's name goes on the ticket, as when it is hidden.
- A deleted built-in detail (or one turned into an own question) shows as a **"+ University"**
  style button next to "Add field", to add it back (shown, optional).
- Once tickets are sold or people registered, nothing changes: fields already saved can only be
  renamed or hidden, not deleted or given a new type (their answers exist).
- Helpers `withType` and `missingBuiltins` in `lib/registration-form.ts` (unit tests in
  `tests/unit/registration-form.test.ts`).

## D-100 Flutter app started in `app/` (owner request, 2026-12-01)

- The Android and iOS app lives in `app/` next to `web/` and `supabase/`, so it shares the
  migrations and Edge Functions. Flutter 3.44.1, package `ticklo`, ID `com.bkrtechsolutions.ticklo`.
- **No separate backend.** The app uses `supabase_flutter` with the anon / publishable key and
  reads the same tables (RLS decides what each user sees) and calls the same Postgres functions
  and Edge Functions as the website (D-004).
- Packages: `flutter_riverpod` (state), `go_router` (screens), `cached_network_image` (posters),
  `google_fonts` (Space Grotesk headings, Inter text, like the brand sheet), `url_launcher`.
- Settings come from `env.json` at build time (`--dart-define-from-file`), git-ignored, with
  `env.example.json` as the template.
- **First version:** events list (upcoming public events, soonest first, search; same filters as
  `listPublicEvents`), event page (ticket types, price, how many left, cancelled), login and signup,
  account tab, My tickets placeholder. Bottom tabs: Events, My tickets, Account.
- **Login/signup** use Supabase Auth from the app with the website's rules and messages (suspended
  users blocked, D-054 "already has an account", password rules). The confirmation link still opens
  the website (`/auth/confirm`, D-052); then the student logs in in the app. "Forgot password?"
  opens the website's reset page. The web's extra per-IP rate limits run in Next.js and do not
  apply to the app; Supabase Auth's own rate limits do.
- **Booking opens the website for now.** Payment proof upload goes through a Next.js server action
  that computes the image hash (D-004), and the booking emails are sent by Next.js. Before booking
  works inside the app, both need an endpoint the app can call (an Edge Function or an `/api` route
  with the user's JWT).
- Next milestones: My tickets with QR codes saved on the phone (works offline, D-037), then the
  gate scanner with offline check-in (left to the app in D-021), then booking in the app.
- App icon from `brand/icon/ticklo-app-icon-1024.png`; Android adaptive icon uses the ticket on
  transparent over brand green `#0F9D58`. App name "TickLO" on both platforms.

## D-101 Flutter app folder structure (owner request, 2026-12-01)

- Before building more of the app, it was reorganised feature-first: `lib/core/` (config, router,
  supabase, theme, utils, widgets) for shared code, and `lib/features/<feature>/` with three layers:
  `data/` (repositories, the only code that talks to Supabase), `domain/` (models and errors, one
  per file) and `presentation/` (`<feature>_providers.dart`, `screens/`, `widgets/`).
- Screens go through providers to repositories; repositories get the client from one
  `supabaseClientProvider` so tests can swap it.
- All screen paths live in `AppRoutes`; `main.dart` only starts Supabase, `app.dart` holds the
  MaterialApp; the bottom tabs are `AppShell`.
- Lints added: package imports only, sorted imports, single quotes, final locals, unawaited
  futures, strict casts. Line width 120. Tests mirror `lib/`.
- `app/README.md` has a "Where does new code go?" table so new features (tickets, scanner,
  booking) follow the same layout.
- A shared `.vscode/launch.json` runs the app with `env.json` (F5).

## D-102 Flutter app security baseline (owner request, 2026-12-01)

- `app/SECURITY.md` is the app's security guide: anything inside the app is public, so RLS (38 of
  38 tables), Postgres functions and Edge Functions keep data safe, never the app. It has a
  checklist that is part of "done" for every feature.
- **Login session** (access + refresh token) and the PKCE verifier are kept in iOS Keychain /
  Android Keystore (`flutter_secure_storage`) instead of Supabase's default SharedPreferences
  (a plain file). Keychain items are `first_unlock_this_device` (no iCloud sync or restore on
  another phone) and are wiped on the first start after an install, because iOS keeps them
  after the app is deleted.
- **Unsafe settings are refused at start:** a `service_role` JWT or `sb_secret_` key, or a plain
  `http://` Supabase / site address (local Supabase over http allowed in debug builds only).
  Supabase debug logging off.
- **Android:** INTERNET permission added to the main manifest (Flutter only puts it in debug, so
  release builds had no internet); backups and device transfer off; `usesCleartextTraffic="false"`;
  release code shrunk and obfuscated (R8); release signing from `android/key.properties`
  (git-ignored, template `key.properties.example`), debug key only when that file is missing.
  iOS: App Transport Security stays on with no exceptions.
- Store builds use `--obfuscate --split-debug-info`.
- **Offline gate scanner:** the app must never verify the QR HMAC itself (that would ship
  `QR_SIGNING_SECRET`). Proposed instead: assigned scanners download their event's valid ticket
  list through a permission-checked RPC and queue check-ins until online. Needs an owner decision
  before it is built (SECURITY.md).

## D-103 My tickets in the app, offline first (2026-12-01)

- **My tickets tab** (TKT-01): Bookings in progress (awaiting payment, in review, rejected; a tap
  opens the website's checkout or status page, D-100), Upcoming (soonest first) and Past (dimmed),
  grouped by event like the web. **Ticket screen** (TKT-02..05): navy event header, QR, name,
  ticket type, code, student card note, "Tickets in this order" to switch between friends' tickets.
- **Offline first.** Tickets and their QR tokens are saved on the phone (`SecureStore`, one copy
  per user). The tab opens from the saved copy at once and refreshes from the server in the
  background; without internet the saved copy stays, with a "No internet, saved on this phone
  (updated …)" banner. QR tokens never change (D-037), so a saved token is reused and only missing
  ones are asked from `ticket-token` (4 at a time).
- The QR is drawn on the phone from the token (same settings as the web: level M, navy on white,
  always a white background in dark mode). The screen goes to **full brightness** while a QR is
  shown and back when it closes (`screen_brightness`).
- **Live "Used at…":** while a ticket screen is open and online, a Realtime subscription on that
  ticket row flips it to "Used at 6:00 PM" when the gate scans it, and the saved copy is updated.
- **Festival tickets** (event has sessions, D-044) keep their QR after the first scan. The
  `ticket-token` Edge Function now also returns the token for a `checked_in` ticket when its event
  has sessions (the web already did this on its own ticket page). Deployed to TickLO Production on
  2026-12-01 (v3, at the owner's request).
- **Security** (D-102): queries filter by the user's own id (RLS lets organizers read all tickets of
  their events); a token is kept only if it has the `T2` shape and carries this ticket's id; the
  saved copy is wiped on logout and whenever the session ends (`SecureStore.clearUserData`).
- Not in the app yet (still on the website): waitlists, competition team registrations, the
  "This ticket opens" session list, Download QR, My history.

## D-104 Gate scanner in the app, online only (owner decision, 2026-12-01)

- **Online only.** Asked in D-102 whether an offline scanner (two offline phones could both let the
  same ticket in) was acceptable, Abubakar decided the scanner works only with internet. Every QR
  goes to the server, which checks the signature and lets each ticket in once. Without an answer the
  screen is red ("No internet, scan nahi ho rahe"), never green. A loud red bar shows while offline.
- **Event day** (Account tab, only shown when `my_scan_events` has events): pick an event, then the
  door (main gate or a festival session, auto-opened when there is only one), then the scanner.
  Selling paper tickets at the desk stays on the website.
- **Scanner** (same behaviour as the web scanner): camera (`mobile_scanner`, QR only, flashlight),
  full-screen green / red result for 2 seconds with the same wording as `describeScan`, sound and
  vibration (two beeps / one buzz, generated WAVs), the same QR ignored for 5 seconds, live count
  (`event_stats` / `session_counts`, Realtime on `checkins` + 15 s polling), green ENTRY band,
  "Just let in" with Undo (volunteers 2 minutes, organizers any time; the server enforces it),
  gate sale of paper tickets (Cash / JazzCash / EasyPaisa, remembered per event), Find by name with
  manual check-in and (organizers) undo, Change door. The phone stays awake (`wakelock_plus`).
- **Festival sessions:** the web scans sessions through a Next.js server action the app cannot call.
  New Edge Function **`scan-session`** (not a `session_id` on `scan-verify`, so an app talking to an
  older `scan-verify` can never record a main-entry check-in by mistake; if `scan-session` is not
  deployed the app says "Not ready yet"). It takes the session's event from the database, checks
  `can_scan_session` before writing anything, then verifies the QR and calls `session_check_in`.
  Deployed to TickLO Production on 2026-12-01 (v1, at the owner's request); without a login both
  functions answer 401 `not_authenticated` as expected.
- **Privacy:** the Find by name list (names, last phone digits, university) is fetched fresh and kept
  in memory only; unlike the web it is never saved on the phone. The device label for SCN-10 is
  "Android app #k3x9qa" with a random id.

## D-105 Booking in the app (2026-12-01)

- **Where the server work runs.** Booking, code checks, payment screenshot upload and cancel need
  the website's server code (emails through Hostinger SMTP, image hashing, service-role RPCs, rate
  limits). Instead of copying that into Edge Functions, the website has **`/api/app/*` routes** the
  app calls with its Supabase access token (`Authorization: Bearer`), checked by Supabase Auth on
  every call (`web/lib/supabase/bearer.ts`, `web/lib/api/app-route.ts`). Suspended accounts are
  refused. Answers use the website's ActionResult shape.
  - `POST /api/app/orders`: create_order + the "how to pay" / "confirmed" email (30 per hour per user).
  - `POST /api/app/codes`: promo / ambassador code preview (20 per 10 minutes per user, like the web).
  - `POST /api/app/orders/[id]/proof`: multipart screenshot + student card, the website's exact path
    (`getPaymentProvider().submitProof`): real file type, 5 MB, hash, private bucket, emails.
  - `POST /api/app/orders/[id]/cancel`: cancel_my_order + waitlist run.
- The event page's server actions now call the same `web/lib/booking.ts` (`createBooking`,
  `previewCode`), so website and app check exactly the same things. No behaviour change on the web.
- **App:** Book button on the event page (login first) opens **Book tickets**: ticket types with
  early-bird price, sale windows, remaining and the per-order limit; the event's ticket form for each
  ticket (all field types except file upload, with show_if, same checks as the web); name and phone
  when the profile lacks them; promo / ambassador code (the real discount is computed by Postgres and
  shown at payment); student card note. Then **Your booking**: hold timer, total, reference code and
  the society's accounts with copy buttons, upload form (transaction ID, paid from, which account,
  screenshot, student card photo), cancel; then "Review mein hai" (checks again every 30 seconds),
  approved (to My tickets), rejected with the reason (new upload while the sale is open) or expired.
  Bookings in progress on My tickets now open here instead of the website.
- **Still on the website:** festivals with sessions, forms with a file upload, waitlists, ambassador
  links (`?ref=`), disputes ("Report a problem" opens the website). The app says so and links there.
- Photos are picked with `image_picker` and re-encoded as JPEG (max 2000 px, quality 85) so they stay
  under 5 MB in a type the server accepts; the server checks the real type anyway.
- **Needs a website deploy** (Hostinger) before booking works in the app; until then the app answers
  "Booking in the app is not ready yet" (404) and the student can use the website.

## D-106 Getting the app ready for the stores (2026-12-02)

- **Account deletion in the app** (Apple 5.1.1(v) and Google Play require it when an app lets
  people make an account): Account > Delete my account calls the same `request_account_deletion`
  as the website (AUTH-08), with the website's wording; afterwards it shows "Account deletion
  requested". No website change needed (the RPC acts as the logged-in user). Terms of use link added.
- **Portrait only** on phones (tickets, QR and the scanner are used upright): `SystemChrome` in
  `main.dart` and the iPhone orientations in Info.plist.
- **iPhone only** for v1 (`TARGETED_DEVICE_FAMILY = 1`): no iPad layouts or iPad screenshots to
  prepare; iPads can still run the iPhone app. Can be widened later.
- **iOS:** `ITSAppUsesNonExemptEncryption = NO` (only standard HTTPS, no export paperwork);
  `PrivacyInfo.xcprivacy` added to the Runner target (no tracking; name, email, phone, user ID,
  photos, purchase history and form answers, all linked to the account, for app functionality only;
  UserDefaults reason CA92.1); Podfile platform iOS 13.0 written out.
- **Store kit** in `app/store/`: listing texts (free, no em dashes), Google Data safety and Apple App
  Privacy answers, review notes with demo accounts and a demo event, screenshot sizes and order,
  and the release steps. `app/scripts/create-upload-key.sh` makes the Android upload key outside
  the repo (`~/keys/`) and the git-ignored `key.properties`.
- Version stays `1.0.0+1` for the first upload.
- **Android release build verified** (2026-12-02, second try after the disk filled on the first):
  `flutter build appbundle --release --obfuscate` with R8 builds `app-release.aab` (62.5 MB, all
  ABIs; each phone downloads less). Final manifest: permissions INTERNET, ACCESS_NETWORK_STATE,
  CAMERA (+ AndroidX's internal receiver permission), no storage / location / contacts;
  allowBackup false, cleartext off, minSdk 24, targetSdk 36, version 1.0.0 (1). Signed with the
  debug key because no upload key exists yet, so it was only a check and was deleted.
- The iOS release build (`flutter build ipa`) needs the Apple team set in Xcode first.

## D-107 Google and Apple login in the app (owner request, 2026-12-02)

- The login screen shows **Continue with Google** and **Continue with Apple** above the email form
  (like the website, D-053). The first login makes the account; suspended accounts are signed out
  after any kind of login (`ensureNotSuspended`).
- **Google (Android and iPhone):** Supabase OAuth in the browser, the same Google client the website
  uses, so nothing new in Google Cloud. It comes back to the app on
  `com.bkrtechsolutions.ticklo://login-callback` (PKCE; the verifier sits in `SecureStore`, D-102).
  Native Google Sign-In (account picker without the browser) would need new iOS / Android OAuth
  clients and the Play signing SHA-1; can be added later.
- **Apple on iPhone:** Apple's own sheet (`sign_in_with_apple`, Face ID), the identity token goes to
  Supabase `signInWithIdToken` with a fresh random nonce (SHA-256 to Apple, raw to Supabase). Apple
  sends the name only on the first login: the app writes it to the profile when it is empty. Uses
  Apple's own button (design rules) and the "Sign in with Apple" entitlement (`Runner.entitlements`).
  Apple 4.8 needs this because Google login is offered.
- **Apple on Android:** the browser flow, like Google.
- The callback link: URL scheme in Info.plist and an intent filter on Android; Flutter's own deep
  linking is turned off on both so go_router never tries to open the login link as a page (Supabase's
  `app_links` handles it).
- **Needs from the owner (Supabase dashboard, TickLO Production):** add
  `com.bkrtechsolutions.ticklo://login-callback` to Authentication > URL Configuration > Redirect
  URLs (without it the browser login ends on the website instead of the app), and add the bundle ID
  `com.bkrtechsolutions.ticklo` to Authentication > Providers > Apple > Client IDs next to the
  website's Services ID (without it native Apple tokens are refused). Both done by the owner on
  2026-12-02.

## D-108 Play Store readiness: privacy policy and public account deletion page (2026-12-02)

- Checked the live privacy policy against what the app does before the first Play submission.
  It already covered screenshots, student cards, Google / Apple sign in, deletion and the service
  providers, but not the app itself. New section **"The TickLO app (Android and iPhone)"**: camera
  (gate scanning, optional student card photo, nothing saved unless sent), photos (only the picked
  screenshot / card), tickets and QR codes in the phone's secure storage and deleted on logout, the
  device label saved with gate check-ins, no ads / tracking / analytics. The Delete bullet now names
  the app path (Account > Delete my account). `LEGAL_UPDATED` is 2 December 2026.
- New public page **`/account-deletion`** ("Delete your TickLO account"): the app, website and email
  ways, what is deleted, what stops working, what is kept and when files are removed. Google Play's
  Data safety form needs a deletion link that works without logging in; `/me/profile` needs a login.
  Linked from the privacy policy, the footer and the sitemap.
- Review notes fix: the demo event must be **public** (the app lists only public events), clearly
  named as a test event.
- Needs a website deploy and a Node.js restart before submitting to Play.

## D-109 App store review accounts (owner request, 2026-12-02)

- `web/scripts/create-review-accounts.mjs` makes (or resets) two accounts on the project in
  `web/.env.local` with confirmed emails and new random 16-character passwords, printed once and
  never saved: `ticklopakistan+review-student@gmail.com` ("App Review Student") and
  `ticklopakistan+review-gate@gmail.com` ("App Review Gate"). Plus-addresses deliver to the TickLO
  support inbox, so booking emails to reviewers arrive there; no new mailboxes, nobody else's email.
- Profile phone is the company number from the Contact page so checkout does not ask the reviewer.
- Created on TickLO Production on 2026-12-02; both logged in with the anon key as a test. Running the
  script again gives new passwords (update Play Console / App Store Connect).
- Still needed for review: the demo society and public demo event, the gate account added to its team
  as scanner, and one free ticket booked with the student account (app/store/review-notes.md).

## D-110 Native app redesign brief for Google Stitch / Figma (owner request, 2026-12-02)

- The owner wants an advanced, modern light-mode design for the native app, made in Google Stitch or
  Figma, covering every feature, because the native app will be used more than the website from now
  on. New folder `design/`:
  - `design/DESIGN.md`: the design system "TickLO Daylight" in Google's DESIGN.md format (alpha spec:
    YAML tokens for colours, typography, radii, spacing, motion and 28 components, then the prose
    sections in the spec's order), so it can be imported into a Stitch project. Brand colours and
    fonts from `brand/README.md`; every text colour pair passes WCAG AA (brand green #0F9D58 only for
    the logo, ticks and large graphics, 3.5:1 on white). The npm linter `@google/design.md` was not run
    (blocked in this session); tokens, references and section order were checked with a script.
  - `design/stitch-prompts.md`: how to use it, Step 0 (design system message, full or compact),
    Prompt 0 (project brief, creative freedom, rules that cannot change, roles, navigation, 5 hero
    screens) and 23 batch prompts of 5 or 6 screens each (134 screens), follow-up prompts and a
    coverage checklist. One area per prompt because design tools skip parts of very long prompts.
- **Scope = everything.** Students and buyers (incl. waitlists, competitions, ambassador, history),
  Event day (gate, desk, session doors), organizers (whole dashboard incl. paper ticket designer,
  ambassadors, reports, team) and the TickLO admin panel. New native-only ideas are offered as
  options, not features: push notifications that mirror today's emails, a live activity for the
  60-minute hold, home-screen widgets, app icon quick actions.
- **Proposed navigation:** role-aware floating bottom bar: Explore · Tickets · Event day (only with a
  gate, desk, ambassador or session job) · Organize (only for Owners and Members) · Account (Admin
  inside for the TickLO team). Students without roles see three tabs. Stitch may improve it.
- **Fixed for the designer:** payments stay manual transfers with a reference code and screenshot
  (no cards, no in-app purchases), TickLO is free, one fixed QR per ticket, online-only gate scanner,
  green = entry / red = stop / amber = desk sale, navy-on-white QR, no em dashes, phones portrait.
- A private claude.ai page with Copy buttons for every prompt was published for the owner
  (generated from `design/stitch-prompts.md`).

## D-111 Native app built to the Stitch designs (owner request, 2026-12-02)

- The owner made Phase A and B in Google Stitch (`design/phase-a-b/`, 73 screens, exported HTML) and
  asked to build the app to them, fill gaps and adjust where needed, with database changes only if
  required and without any effect on the website.
- **Stitch's own design system wins over D-110's DESIGN.md** where they differ, because the owner
  approved these screens: fonts Wix Madefor Display (headings), Instrument Sans (text), Source Code Pro
  (codes and phone numbers); primary green #006A36, brand green #089B52, navy #0A1F33, mint-white
  background #F7FAF8, white cards with #C9D4CD hairlines, dark amber #9A5000 for desk selling.
  Implemented in `app/lib/core/theme/` (Material scheme + `TickloTokens` extension, light and dark).
- Shared pieces in `app/lib/core/widgets/`: TCard, Pill, TAppBar, CircleIconButton, SectionHeader,
  BottomActionBar, InfoBanner, SegmentedTabs, ChipTabs, StepProgress, CopyChip, TicketFrame, Avatar.
- Stitch showed sample-only toggles ("Preview state", "Preview empty campus", "Scan result preview");
  these are design aids and are not built.
- **Built (2026-12-02), all Phase A and B screens:** intro, login, sign up, check email, reset, complete
  profile with university picker; Explore with sections, search and filters, Societies tab and society
  profile; event page with states, share sheet, waitlist, ambassador application; festival schedule,
  session and competition pages with results; three-step booking with festival sessions and clash
  warnings, promo code sheet; pay the society, upload proof, review mein hai, approved / free, rejected,
  expired, decisions on an order, report a problem; competition team registration, change members,
  withdraw; My tickets with In progress, Waitlists, Competitions and Past, ticket screen with swipe,
  share / save QR and festival sessions; account with roles, edit profile, my history, society teams,
  settings and help, log out / delete; ambassador page, promote, leaderboard, share kit, live cheer;
  Event day hub, first-time guide, door picker, gate scanner, results, find by name, desk selling,
  my sales, my sessions and session manager.
- **Bottom tabs:** Explore, Tickets, Societies, Profile (Stitch). Event day opens from the home banner,
  the Profile roles and the account menu.
- **Website work, no change for website users.** Code the website runs after a request was moved into
  shared modules (`web/lib/teams.ts`, `web/lib/sell.ts`, `web/lib/manage.ts`), the website's actions call
  them as before, and new `/api/app/*` routes call the same code for the app: `teams` (register),
  `teams/<id>/pay`, `teams/<id>/withdraw`, `sell` (desk sale by QR, signature checked on the server),
  `manage/decide`, `manage/results`, `contact`. Until the website is deployed, these app features say
  "not ready yet" (like D-105). No database change was needed.
- **Not built / kept simple:** no fake notification toggles (updates are emails; the settings screen says
  so); the organizer dashboard and society registration stay on the website (Phase C) and open in the
  browser; form fields of type file upload still send the booking to the website; a seller cannot undo
  a desk sale (the database allows organizers only), so Undo shows for organizers.

## D-112 The app is always light (owner request, 2026-12-02)

- The app stays in light mode even when the phone is set to dark mode: `themeMode: ThemeMode.light`
  in `app/lib/app.dart` (no dark theme passed), `UIUserInterfaceStyle = Light` in the iOS Info.plist
  (keyboard, date pickers, share sheets stay light) and the Android night launch / window theme set to
  the light one.
- The gate and desk scanner screens keep their navy camera chrome: that is part of the Stitch design
  (screens 64 to 70), not the phone's dark mode. The dark theme code stays in `app_theme.dart` unused,
  in case dark mode is wanted later.

## D-113 Profile and browser login fixes (owner report, 2026-12-02)

- **Edit profile showed "No internet"** although the phone was online: the profile query embedded
  `universities`, which `profiles` reaches through two foreign keys (`university_id` and the
  university requests' `requested_by`), so PostgREST refused it (PGRST201). The app now names the key
  (`universities!profiles_university_id_fkey`). The error screens now say "Could not load your profile"
  instead of blaming the internet.
- **After Google / Apple login in the browser the app stayed on the login screen** although it was
  logged in. Now the whole app listens for the login: whenever someone is logged in while a login /
  sign-up / reset / intro screen is open, it goes on to where they were heading (via Complete your
  profile when the mobile number is missing), with the router itself so it works even if the screen is
  rebuilt. The Android activity uses `singleTask` so the login link comes back to the running app
  instead of starting a second copy.

## D-114 Smoother app: transitions and animations (owner request, 2026-12-02)

- Screen changes: iOS keeps its swipe-back slide; Android uses the fade-forward transition with
  predictive back (`pageTransitionsTheme` in `app_theme.dart`). Tabs fade in when switched.
- The event poster flies from the card into the event page (Hero `poster-<event id>`).
- Cards shrink a touch while pressed (`PressScale` inside `TCard`), lists fade and slide in with a
  small stagger (`Appear`), loading shows card-shaped pulsing skeletons instead of spinners on Explore,
  Search, Societies and My tickets.
- Booking and team registration steps slide between each other; the order screen cross-fades when the
  status changes (for example Review mein hai to Approved); the gate / desk result pops in.
- Bouncy, always-scrollable lists everywhere; posters fade in quickly and thumbnails decode small so
  long lists scroll without stutter. Light haptics on tab and quantity taps.
- All animations are skipped when the phone asks for reduced motion (`Appear`), and nothing waits on
  an animation before it can be used.

## D-115 iOS signing with the company team (owner report, 2026-12-02)

- The iOS build failed: the Runner target was signed with "Abubakar Siddique (Personal Team)"
  (8Y33C472FU). Free personal teams cannot use the Sign in with Apple capability (D-107), so Xcode could
  not make a provisioning profile. The project now uses the paid company team
  "BKR TECH SOLUTIONS (SMC-PRIVATE) LIMITED" (P6L37ZAQ5N) for Debug, Profile and Release, with automatic
  signing as before. Not built here: the Mac had about 200 MB free.

## D-116 Event page did not open (owner report, 2026-12-02)

- Tapping an event spun for a long time, then said "Could not load this event". The event page query
  asked for `organizations` twice (once inside the shared card columns, once for status / deleted_at);
  PostgREST refuses that ("table name specified more than once", 42712). The page now has its own select
  with one `organizations` embed. Every other app query was run against TickLO Production with the anon
  key and answers.
- The long wait came from Riverpod 3's default retry. `main.dart` now retries only network problems,
  once, after 0.8 s; a refused query (Postgrest / Auth error) shows its error screen at once.

## D-117 Poster on the event page follows its own shape (owner report, 2026-12-02)

- The event, session and competition pages showed the poster in a fixed 320 px tall box, so a square
  poster sat small in the middle, and the blurred backdrop ended in a hard line above the event name.
- `PosterHero` now reads the poster's real width and height (same cached, 1080 px decode as `Poster`,
  so it loads once) and draws it at the full screen width (20 px sides) in its own shape, capped at 60%
  of the screen height so the name stays in view. Nothing is cropped: the box matches the poster.
  The height eases in (260 ms) once the size is known; the old fixed height is the starting size.
- The blurred backdrop fades into the page colour at the bottom instead of ending in a line.

## D-118 Share and save the whole ticket, not only the QR (owner report, 2026-12-02)

- "Share QR" and "Save image" on the ticket screen made a bare QR picture. Both now make one picture of
  the whole digital ticket: TickLO logo and "Digital ticket", the navy header (status, society, event,
  dates, venue), the tear line, the QR, holder name, ticket type, code, the student card note when
  needed, a one-line gate hint and the website address. The button now says "Share ticket".
- `TicketShareCard` is a normal widget (same TicketFrame and TicketQrView as the screen, so the QR is
  identical to the one the gate scans). `core/utils/widget_png.dart` draws it in the root overlay far
  off screen for one frame and turns it into a PNG at 3x (380 px wide card, 1140 px image), with text
  scaling fixed so it looks the same on every phone. The logo is precached first.
- No secret is added: the picture holds the same signed QR token the screen already shows.

## D-119 Desk scanner froze after a cancelled sale (owner report, 2026-12-02)

- At the desk, scanning a paper ticket and then cancelling the sale sheet left the scanner dead: no QR
  was read again until the screen was reopened. The scan guard (one scan at a time) was only freed when
  a result was closed, and a cancel or a failed sale shows no result.
- Now a cancel frees the scanner at once; the same QR stays ignored for the guard's 5 seconds so the
  sheet does not pop up again while that ticket is still in front of the camera (another ticket scans
  straight away). A failed sale (desk error, network, anything else) frees the scanner and lets the same
  QR be tried again at once. The gate scanner was not affected: every scan there ends in a result.

## D-120 Gate volunteer saw no Event day (owner report, 2026-12-02)

- Cause in data, not code: the only gate volunteer in production (BKRTech team) was never added to an
  event (`event_staff` empty for Aurex 2026 and Qawali Night). Access stays as designed (D-093): a
  society gate volunteer scans only the events the owner or a Member adds them to, on the event page
  under "Gate volunteers", until 6 h after the event.
- So the volunteer is not left guessing, the app now says it: Event day shows "Not added to an event
  yet. You are a gate volunteer for <society>. The organizer also has to add you to each event…" and
  the Profile team card says "Not added to an event yet. Ask the organizer to add you." (amber)
  instead of "Scan tickets at the gate". Pull to refresh on Event day also reloads the team list.

## D-121 Google Play phone screenshots from the phase A/B designs (2026-12-02)

- 8 screenshots, 1080 x 1920 PNG (9:16, Play limits: PNG/JPEG, 8 MB, 320 to 3840 px per side), in
  `brand/play-store/screenshots/`. Style follows the owner's reference: mint background, pill label,
  two-line headline, one-line benefit, modern Android phone (punch-hole camera, 9:30 status bar).
- Screens: Explore, Event page, Digital ticket (offline QR), Pay the society, Festival, Competition,
  Verified societies, Gate scanner. Copy says "No booking fee, ever" (TickLO is free) and no em dashes.
- `node brand/play-store/generate.js` rebuilds them from `design/phase-a-b` (Stitch HTML) with the web
  workspace's Playwright. The Stitch poster image links have expired, so the script draws simple poster
  art per event; the ticket QR is a real, scannable code with a dummy payload, not a production token.
- The designs are ahead of the app in places; before uploading, check every shown screen exists in the
  release build (Play asks that screenshots show the real app).

## D-122 App Store iPhone screenshots from the same designs (owner request, 2026-12-03)

- The 8 Play shots, same copy, chips and themes, in a current iPhone Pro style frame: thin black
  bezel, metal rim, Dynamic Island, iOS status bar (9:41), home indicator instead of Android nav
  buttons, action button and volume on the left, side button and camera control on the right. The
  frame is drawn in CSS, not Apple's device artwork, and does not name a model.
- Two sets, because App Store Connect only takes exact pixel sizes per display slot:
  1290 x 2796 for the 6.9" slot (`brand/app-store/screenshots/6.9in/`) and 1206 x 2622 for the
  6.1"/6.3" slot (`brand/app-store/screenshots/6.3in/`). The owner's first upload of the 6.9" files
  into the 6.1"/6.3" slot failed with "File dimensions are invalid", which is why both exist.
- `node brand/play-store/generate.js --ios` (6.9") and `--ios=6.3` build them. Layout stays on a
  1080 px wide canvas (taller, height from the slot's ratio) and is scaled to the slot size on capture. The phone is larger than on Play
  to use the extra height; chip positions are moved onto the same spot of the iPhone screen.
  Without `--ios` the script produces the Play set exactly as before.
- Same caveat as D-121: check every shown screen is in the iOS release build before uploading.

## D-123 App Store product page header and search result artwork (owner request, 2026-12-03)

- App Store Connect's iOS 27 creative assets. Header 3840 x 1646 and Search Result 3840 x 2560
  (the largest accepted 3:2 size), opaque PNGs, in `brand/app-store/banners/`.
- Safe areas follow the template figures quoted by third-party guides (Apple's own page not checked):
  header x 1097..2743, y 493..1154; search x 836..3004, y 765..1795. Everything important sits
  inside them; the rest is background that can be cropped.
- Header has no text, because the app name, icon and Get button sit right under it: one big
  digital ticket (Winter Gala poster, real-looking QR with the dummy payload from D-121) in the
  safe area, other event posters and brand dots around it.
- Search Result is a billboard: green background (shows on both light and dark mode), short
  headline "Every campus event, one app." and one large iPhone on the Explore screen.
- No prices or "free" claims in either (App Store rule for these assets).
- `node brand/app-store/banners.js` builds both. It reuses the poster art from the Play generator
  and gets the iPhone from `generate.js --ios --bare` (phone only, transparent, 2x).
- Before submitting, check both in App Store Connect's preview, since the crop differs per device.

## D-124 Apple asked for more information (Guideline 2.1, 2026-12-03)

- iOS 1.0.2 (3) came back as **2.1 Information Needed**: not a bug, Apple's newer review wants a
  screen recording on a physical iPhone (starting at launch, with login, account deletion and the
  paid flow) plus written answers on purpose and audience, setup and demo logins, external services,
  regions and regulation.
- `app/store/review-notes.md` section 2a has the recording shot list and a paste-ready Notes block
  (about 2.5k of Apple's 4000 characters) covering all six points, including content moderation
  (societies and events are approved by TickLO admins, no user-to-user content) and payments outside
  the app (3.1.3(e); the old note also cited 3.1.5, which is about crypto, removed).
- The deletion path in the store docs was out of date: it is **Account > Settings and help > Delete
  my account**.
- Still needed from the owner: the demo society and public demo event, the gate account on its team,
  the recording, then Resubmit. The app itself does not change.

## D-125 App review demo society and event on Production (owner request, 2026-12-03)

- `web/scripts/create-review-demo.mjs` (service role, idempotent, sends no emails) makes
  **TickLO Demo Society (test)** (`ticklo-demo-society`, approved, no university so it is not tied
  to a real campus, owner = the TickLO admin so the owner can approve a reviewer's paid booking) and
  **TickLO Demo Night (test event)** (`ticklo-demo-night`, published, public, 6 PM to 10 PM PKT,
  42 days ahead; Free pass Rs 0 and Standard Rs 500, 250 each, max 2 per order).
- The payment account is plainly fake ("Demo Bank (test, do not pay)", 0000 0000 0000 0000) and the
  event text and generated poster say "not a real event, please do not pay" so real students skip it.
- The gate review account is a gate volunteer on the team **and** on the event (`event_staff`,
  D-120), so Event day lists it. The student's Free pass is booked through `create_order` as the
  student (one-time admin login link, password untouched): order TL-927860, approved, ticket valid.
- Checked as the apps see it: anon sees the event with its society and ticket types; the gate
  account's `my_scan_events` lists it with event entry; the student has one valid ticket.
- Re-running moves the date 42 days ahead and swaps the poster (old file removed): run it before
  every store submission.

## D-126 Talk / Chai Bethak paper ticket designs (owner request, 2026-12-04)

- The owner sent a Chai Bethak ticket (purple and lime, speaker lineup) and asked for it as a paper
  ticket design with the QR and "Ticket partner" logo, plus 5 or 6 more like it. Added a new
  template category **Talk / Chai Bethak** (`talk`) with six hand-made designs in
  `web/lib/print/templates-talk.ts`: Chai Bethak, Speaker Spotlight, Podcast Live, Youth Club Talk,
  Panel Discussion and Fireside Chat. Each has the QR, the fixed-size Ticket partner logo, the
  society-logo slot, ticket type and price, and the usual tear-off stub (D-039, D-040).
- **Guest lineup**: three guests (name and role) are new placeholders `guest_one`,
  `guest_one_role` … `guest_three_role`, editable in "What the ticket says" (D-082). The event has no
  value for them, so the layers carry a fallback (`{{guest_one|Speaker Name}}`) that prints until the
  organizer types the names; a guest field added from the editor gets the same fallback. To print no
  lineup, delete those layers in the editor.
- Event names with chai / bethak / baithak / fireside / podcast / youth club / guest speaker /
  in conversation suggest the talk designs first, and festival sessions of kind "talk" now open on
  them (they opened on Conference before). No database change.

## D-127 "Other wallet" payment accounts (owner request, 2026-12-04)

- Payment account type now has **Other wallet** next to Bank account, JazzCash and Easypaisa, for
  NayaPay, SadaPay, UPaisa and the like. New enum value `wallet` (migration
  `20261204000100_other_wallet.sql`); the wallet's name is kept in `bank_name` (no new column) and is
  required for this kind (form check and a DB check constraint). The number is called
  "Wallet / mobile number" and accepts letters too, since some wallets use an ID.
- Everywhere an account is shown (checkout, emails, payments, reports, admin) it reads by its typed
  name through `accountLabel`; the Flutter model does the same. Copies of the app released before
  this show the label "wallet" for such accounts until they update.

## D-128 Paper ticket designs are kept on the device while editing (owner request, 2026-12-04)

- The owner asked that the paper ticket design be saved as it is made, so a page refresh does not
  lose it. Both editors now keep a **draft in the browser** (localStorage, `web/lib/print/draft.ts`),
  written a moment after each change and again when the page is left:
  - **New printed tickets** wizard (one draft per event): ticket picked, design chosen, artwork,
    "What the ticket says" texts, quantity, letters and batch name. After a refresh it opens on
    the same step with a "Start fresh" action. The draft is removed once the tickets are created.
  - **Edit a batch design** (one draft per batch): only kept when it differs from the saved design.
    It is restored only if the saved design has not changed since (checked by a fingerprint), with
    an "Undo changes" action; removed after Save design.
- Device only, not the server: no database change, works without a network, and nothing is shared
  until the organizer creates the tickets or saves. Drafts older than 14 days are dropped. Pictures
  are uploaded first and kept as links, so a draft stays small. Undo history is not kept.

## D-129 Move a session out of a festival, or an event into a festival (owner request, 2026-12-04)

- The owner asked that a festival session can become its own single event, and a single event can
  become a session of a festival. Two Postgres functions (migration
  `20261204000200_move_sessions_events.sql`), both checking that the person is an organizer of the
  society:
  - `move_session_to_event`: Schedule → the new "Make it its own event" icon on a session (festivals
    only). A workshop / talk / night / other becomes a **single** draft event: name, description,
    poster, venue, time, seats (or the total of its tickets), ticket form and the festival's payment
    accounts. Its own tickets (those that open only this session) move with it; tickets that open
    more sessions stay and just stop opening it. A competition becomes a **competition** draft event
    and the session itself moves (registration form, entry fee, managers, results). The new event is
    a draft, so it is published through the normal TickLO review.
  - `move_event_to_festival`: Event details → "Move into a festival" (single and competition events,
    only offered when the society has a festival that has not ended). A single event becomes one
    session (the organizer picks workshop / concert / talk / other); its tickets become that
    session's own tickets, and "included in passes" is off when it brings tickets (on when it has
    none). An event that already has sessions (competition) moves them all; session links get a
    number if the festival already uses that link. The old event and its link are deleted.
- **Only before anything was booked** for what moves: no order other than an expired hold, no
  printed ticket, no pending/approved team, no check-in. For a session, sold festival passes count
  when the session is "included in passes". So nothing a buyer paid for ever changes event, and
  ticket codes, payments and reports stay where they were. After the first booking the organizer
  gets a clear message instead.
- Ticket types cannot change event (`ticket_types_guard`), so they are copied (price, quantity,
  sale window, early bird, student card) and the old ones deleted; expired holds that point at them
  are deleted first (they were dead orders). Waitlist entries follow their ticket or session.
- Not moved: scanner assignments and ambassador settings of a deleted event, and session managers
  of a non-competition session (the new event has no sessions). The festival's payment accounts are
  not changed when an event moves in.
- Applied to TickLO Production on 2026-12-04 with `supabase db push` (owner request), together with
  the pending D-127 migration. Checked: both migrations listed as remote; only the two move functions
  can be run by signed-in users, the helpers by nobody outside the database.

## D-130 Moves take printed tickets along (owner request, 2026-12-04)

- The owner asked that a session (or event) can still move after paper tickets were printed. Printed
  tickets have no order, payment or email, and their QR holds only the ticket's id, so the same
  paper keeps working at the gate after a move. Migration `20261204000300_move_with_printed.sql`
  replaces the two D-129 functions:
  - Printed tickets of what moves go along with their batch, serials, sale status and printing cost
    (same ticket ids, so the QR on the paper is unchanged). Voided ones too.
  - **Session → event:** sellers of the moved tickets get a copy in the new event. Cash a seller
    already handed in for the moved sold tickets moves as well (up to what was handed in): a minus
    entry in the festival and the same plus entry in the new event, both method "other" with a
    note, so both sales reports still add up. Gate volunteers of the whole festival or of that
    session are copied to the new event.
  - If the festival is live and printed tickets move, the new event is **live at once** instead of a
    draft, because draft events cannot be scanned and the paper is already in people's hands. Its
    details were public as part of the approved festival; the audit log records the status.
  - **Event → festival:** all sellers and cash entries move (merged into the same person's seller in
    the festival). Refused when the event's printed serial numbers are already used in the festival
    (the serial is printed on the paper and must stay unique in an event), and when printed tickets
    would move into a festival that is not live yet.
- Still refused, now with the exact reason in the message: online bookings, sold or printed festival
  passes that include the session, printed tickets that also open other sessions, people already let
  in, pending or approved teams. Online bookings stay blocked because payment proofs, approval
  emails and the buyer's ticket screen belong to the event they were bought for.
- The paper still shows the festival's name; organizers who have not handed tickets out yet can edit
  the batch design and download the PDF again.
- Applied to TickLO Production on 2026-12-04 with `supabase db push` (owner request). Checked: only
  the two move functions can be run by signed-in users; `move_printed_tickets` by nobody outside the
  database.

## D-131 Modern event page and ticket form (owner request, 2026-12-05)

- The owner asked for a more modern public event page (`/e/<society>/<event>`) and booking form.
  Booking logic, validation and server actions are unchanged; only layout and wording moved.
- **Header:** society chip (logo, name, university) with one status pill next to it (Tickets on
  sale with a live dot, Happening now, Sale opens soon, Sales paused, Sold out, Ended, Cancelled,
  Preview). A facts card under the title: calendar tile (month, day), date and time in PKT, an "In
  3 days" / "Tomorrow" / "Today" badge (calendar days in Pakistan time, up to 30 days), venue with a
  Google Maps search link (venue + university city), and the starting price with "No TickLO fees".
- **Share:** attendees get Share (the phone's share sheet) or WhatsApp when the browser has no
  share sheet, plus Copy link. Not shown on cancelled events or previews.
- **Organised by** card at the end of the main column, linking to the society page.
- **Ticket form:** ticket types are cards that turn green when chosen; "Add" becomes a − n +
  stepper (the + button keeps its place so keyboard focus stays on it; + is disabled at the
  per-order or remaining limit). Numbered steps (Choose tickets, Your details, Ticket holder(s)),
  one card per ticket holder, an order summary with a line per ticket type, discount and total, and
  the button says "Book · Rs 500".
- **Form fields side by side only when there is room:** `FormRenderer` now uses a container query
  (two columns from 28rem of its own width) instead of the screen width. In the 400px ticket sidebar
  every field gets the full width, so long labels ("University Registration Number") and phone
  placeholders no longer get cut. Wide forms (team registration) still use two columns.
- `FormField` labels wrap as one line of text, so the required `*` stays right after the last word
  instead of floating at the far right of a wrapped label.
- Phone bottom bar is now a floating navy card above the safe area.

## D-132 Event and society links open in the app (owner request, 2026-12-05)

- The owner asked that a TickLO link shared on WhatsApp (for example
  `https://ticklo.bkrtechsolutions.com/e/an-nakhlah/chai-bethak`) opens in the app when it is
  installed, and on the website when it is not. Same link everywhere; no new link format.
- **How:** verified Android App Links and iOS Universal Links on the TickLO domain (the plan in
  `app/SECURITY.md`). Not a custom URL scheme, which any app can claim.
- **Website:** `/.well-known/assetlinks.json` and `/.well-known/apple-app-site-association`
  are route handlers built from `web/lib/app-links.ts` (static JSON, `application/json`, cached an
  hour, never a redirect). `proxy.ts` skips `/.well-known/` (no session needed).
- **Fingerprints:** the Play app signing key (classical) and the upload key, so both Play
  installs and hand-installed release builds open links. Play also shows a post-quantum key; it is
  not listed yet and can be added to `ANDROID_CERT_SHA256` if Play starts signing with it.
  iOS app id `P6L37ZAQ5N.com.bkrtechsolutions.ticklo` (Team ID from the Xcode project).
- **Only `/e/*` and `/s/*`** go to the app. Checkout, login, email confirmation, invites,
  dashboards and the web scanner stay in the browser, so Supabase email links never open the app
  by surprise. The three lists (`APP_PATHS`, the Android intent filter, `web_links.dart`) are kept
  in step by hand.
- **App:** `app_links` (already used by Supabase) feeds `webLinksProvider`. `/e/<society>/<event>`
  becomes `/events/<id>` (slug lookup), `/e/.../s/<session>` the session or competition page,
  `/e/.../register/<id>` the competition page, `/s/<society>` the society page. A link only opens a
  screen: it never books, registers, joins or accepts anything.
- **Event not found (deleted, moved, draft):** the society's page opens instead of an error. When
  offline, the society page opens and shows its own "try again".
- **Start link:** Supabase subscribes to the link stream before the app does and receives the link
  that started the app, so the app reads it once with `getInitialLink()` after the first frame. The
  same link reported twice within 3 seconds is opened once.
- **Ambassador links (`?ref=ALI`)** work like the website cookie: the code is kept 7 days per event
  (last link wins, SharedPreferences, a public code), the open is counted once a day per phone with
  `track_referral_click`, and the booking sends it as `ref` to `/api/app/orders` (now accepted),
  where `create_order` checks it as on the website. The app does not add the website's per-IP limit
  on counting: the function is already open to anon callers and caps clicks per day.
- **Not done (later):** an "Open in app" banner on the website (needs the App Store id), and
  opening the same event after a fresh install (deferred deep links; needs a service such as
  Branch, worth it only with more installs).
- **To make it live:** deploy the website, check both files at their public URLs, and ship a new
  app build. iOS also needs "Associated Domains" on the App ID in the Apple Developer portal
  (automatic signing in Xcode turns it on).

## D-133 Organizer screens in the app, through the website's own actions (owner request, 2026-12-08)

- The owner placed Stitch designs for phase C (society organizers) and phase D (TickLO admin,
  notifications, system screens) in `design/phase-c-d/` (screens 74 to 125) and asked for the app
  to follow them, without changing anything for website users.
- **One bridge for every write:** `POST /api/app/action` with `{ name, args }` (or multipart with
  `$name`, `$args`, `$form` for forms with files). It runs the exact website server action listed
  in `web/lib/api/app-actions.ts`, so validation, emails, audit rows, rate limits and permission
  checks are the same code the website runs. Only listed names run; at most 6 arguments; 1 MB JSON;
  300 calls a minute per user.
- **How the action sees the app user:** the route checks the Bearer token (`withAppUser`) and runs
  the action inside `runAsAppUser(token, ...)` (AsyncLocalStorage). Only inside that context do
  `createClient()` and `getSession()` use the token instead of cookies. Website requests never
  enter the context, so they behave exactly as before. React `cache()` has no request store in a
  route handler and does not share results between calls, so one user never sees another's data.
- **Redirects and "not found"** thrown by an action come back as data (`{ ok: true, redirect }`,
  `not_found`) so the app can open the matching screen (`AppRoutes.fromWebPath`).
- **Reads stay direct:** the app reads organizer data from Supabase with the user's own session,
  under the same row level security as the website (no new policies, no migrations).
- **Organize tab:** shows only for people on a society team (Owner or Member), between Societies
  and Profile. It opens the society used last (remembered on the phone), with a switcher, at a
  glance numbers (after a first live event), the to-do list ported from `lib/org-nav.ts`, and the
  society's events. People without a society see "How TickLO works" and Register a society.
- **Native now:** Register a society (3 steps, same fields and files as the website), the society
  review states (waiting, sent back with "Send again", suspended), and Invitations (team invites
  and owner hand-overs). Profile links to them instead of the website.
- **The website must be deployed** before these app screens can save anything; until then the app
  shows "This needs a TickLO website update."

## D-134 Every TickLO link opens in the app, not only event pages (owner request, 2026-12-08)

- The owner asked that any link to `https://ticklo.bkrtechsolutions.com`, whatever the path,
  opens in the app when it is installed. D-132 only claimed `/e/*` and `/s/*`.
- **Why links still opened the website:** the live `/.well-known/` files were correct, so the
  phone itself had not accepted the link. Android checks the files when the app is installed or
  updated: a build installed before the files went live, or one signed with the debug key
  (`flutter run`), stays unverified and opens the browser. A new build fixes it; for testing, Settings
  > Apps > TickLO > Open by default > Add link, or `adb shell pm verify-app-links --re-verify`.
- **iOS:** `apple-app-site-association` now gives every path (`*`) except, in order first,
  `/auth/*`, `/reset-password*`, `/confirm-email*`, `/api/*`, `/.well-known/*`, `/_next/*`,
  `/brand/*`, `/icons/*` (`WEB_ONLY_PATHS`).
- **Android** cannot leave paths out (before Android 15), so the intent filter lists the home page
  (`/` and the empty path, for `https://ticklo.bkrtechsolutions.com` without a slash) and a prefix for
  every top-level page (`ANDROID_PATH_PREFIXES`). A unit test reads `AndroidManifest.xml` and checks it
  matches. `http` is claimed too, because WhatsApp turns a typed address into an http link. A new
  top-level website page needs a line in both lists and a mapping in `web_links.dart`.
- **Login and email links stay in the browser on purpose:** Google login on the website and the
  confirm / reset emails finish in the browser, where the PKCE verifier and session cookie are. If
  the app took them, the website login would break.
- **Which screen:** `/`, `/events`, unknown paths: Explore. `/societies`, `/s/<x>`, `/e/<x>`: societies.
  `/me/*`: tickets, ticket, history, profile, ambassador. `/checkout/<id>`: the order. `/event-day`,
  `/scan/<id>`, `/sell/<id>[/promote]`, `/manage[/<id>]`: the event-day, desk, ambassador and session
  manager screens. `/org`, `/org/new`, `/org/invitations`, `/org/<society>`: the D-133 organizer
  screens. Pages about the person's own things open the login first and return there.
- **No app screen yet** (deeper `/org/...` pages, `/admin`, `/invite`, about, contact, privacy,
  terms, account deletion): the app opens them in its built-in browser (Custom Tab / Safari view).
  When D-133's event and admin screens land, the `org` case can use `AppRoutes.fromWebPath`.
- **The app's own website buttons** (Settings legal pages, signup terms, "Book on the website",
  account deletion, society team) now use `openSite` (built-in browser, `?in_app=1`) instead of the
  external browser: with the links claimed, an external launch would come straight back into the app.
- **"Open in the TickLO app" bar** on the website, Android only, on attendee pages (`/`, `/events`,
  `/e/`, `/s/`, `/societies`, `/me`, `/checkout`): for when the phone opened the website anyway
  (Instagram's browser, a typed address, an unverified install). It uses an `intent://` link with
  the app's package, which opens the app even before Android has verified the links, and Google Play
  when the app is not installed. Hidden inside the app's built-in browser (`in_app=1`, remembered for
  the tab), in the installed web app, and for 14 days after ×. No iPhone version yet: Apple's Smart
  App Banner needs the App Store id.
- **Not tested on a phone yet:** the empty-path entry for the bare domain, and that a Custom Tab the
  app opens on its own domain stays in the tab. Both need a check on a real Android phone.

## D-135 Event screens for organizers in the app: overview, payments, attendees (owner request, 2026-12-08)

- Follows D-133, designs 86, 87 and 91 to 96 in `design/phase-c-d/`.
- **Inside an event** (`/org/<society>/events/<event>`): designs 86 (overview by stage) and 87
  (menu) are one screen. On top, the event card (poster, status, date, venue, link to the public
  page). Below it, one clear next step for the stage, ported from the website's overview: setup
  (next missing step, or "Send for approval"), with TickLO, selling (payments to check, else
  share), event day (gate and desk), ended (report), cancelled (reason). Then the live numbers
  from `event_stats` (money online plus paper, check-ins, capacity, tickets by type) and the
  per-session numbers. Last, every page of the event in groups: Setup, Sales, Event day, Report,
  Actions. The stage chips at the top of design 86 only show the states in the design file, so
  they are not in the app.
- **Setup checklist:** `setupSteps` in `org_logic.dart` is a copy of `lib/queries/setup.ts`
  (festival "no way in" sessions included). Unit tests cover both.
- **Payments** (design 91): the same four tabs as the website, counts on the chips (head
  requests), search by buyer, code, transaction ID or phone, "Start checking queue", and the list
  refreshes every 45 seconds like the website. Possible duplicates have a red border.
- **Payment review** (designs 92, 93): "1 of 6 to check" with previous and next. "Approve & next"
  moves to the next order still to check, and the queue ends with "All checked". The screenshot
  and student card come from `orders.proofUrls` (10-minute signed links) and are shown with
  `Image.network`, so they stay in memory and are never saved on the phone. For a possible
  duplicate, the buttons become "Reject duplicate" and "Approve anyway", and approving asks
  again. Matching orders of another society are not readable (RLS), so the screen says only TickLO
  can see them.
- **Reject** (design 94): the website's quick reasons, each with a message the organizer can
  edit, sent to `orders.reject`. The buyer gets it by email as before.
- **Attendees** (designs 95, 96): every ticket, read 1000 rows at a time, with filters (checked
  in, not in, online, paper) and the same search as the website. Export CSV makes the file on the
  phone (the same escaping as `lib/csv.ts`) and hands it to the share sheet, so the website's
  cookie-only export route is not needed. The detail page shows the ticket, contact, the custom
  form answers, and "Check in manually" or "Undo gate check-in" (D-093) while the gate window is
  open.
- **Pages not in the app yet** (details, tickets, schedule, paper tickets, ambassadors, report,
  history, event day setup, share, actions) open the same website page in the built-in browser
  (D-134) until their screens are added.
- **Tests:** widget smoke tests render the Organize home, Register a society, the event screen in
  every stage, Payments, Payment review and Attendees on a 360-wide phone, so overflow mistakes
  fail in `flutter test`. They found and fixed three overflows in the top bars.

## D-136 Creating and setting up an event in the app (owner request, 2026-12-08)

- Follows D-133 and D-135, designs 80 to 84 in `design/phase-c-d/`. Every save goes through the
  website's own actions (`events.create`, `events.update`, `events.saveTicketType`,
  `events.deleteTicketType`, `events.setAccounts`, `sessions.save`, `sessions.delete`), so the
  rules, RLS and Postgres checks stay in one place. No database change was needed.
- **New event** (design 80, `/org/<society>/events/new`): pick single event, festival or
  competition, then the details form. A society that is not approved sees why it cannot create
  events yet. The website decides the next step after create, like on the web: tickets for a
  single event, the schedule for a festival, and the schedule with the competition form already
  open for a competition (`?add=competition`). The app opens the event screen under it, so back
  goes to the event, not to the empty form.
- **Event details** (design 81, also the edit page): poster in its own shape, name, description,
  start and end in Pakistan time (the same `YYYY-MM-DDTHH:mm` value the website's form sends),
  venue, seats and max per order (not for festivals), Public or Hidden, and the details asked on
  each ticket. Like the website, only `ticket_form` is sent; Postgres sets the name and university
  columns from it. Problems scroll the form back to the top.
- **Form builder** (design 84): one screen for ticket forms and competition forms (per
  participant and per team). Cards show who is asked, the type, Required / Optional / Hidden and
  "Show only if". Tapping a card opens its settings (type, help, options, min and max, condition,
  move, delete). Templates and "copy from another competition" are the website's, with fresh ids
  for copied questions. Once people have booked or registered, the same lock rules as the website
  apply: no delete, no type change, new questions stay optional. Preview shows the form as the
  buyer sees it, with conditions working.
- **Passes and tickets** (design 82): ticket types grouped like the website (passes, single
  session tickets, entry, competition entries), each with price, early bird, student card and
  what it opens. A booked ticket shows the lock (price and card setting) and cannot be deleted.
  Festivals first ask "pass or ticket for one session", like the web. The payment accounts card
  picks which society accounts this event shows. The design's bottom "Save tickets" became
  "Done", because each ticket saves on its own.
- **Schedule** (design 83): sessions by day with their kind, time, place, seats and how people get
  in, and red "Poster missing" and "No way in" badges (the same check as the setup steps). The
  session editor has the poster (required, as on the website), kind and style, time and place,
  "How do people get in?" (in passes, its own ticket), the ticket details or the competition
  rules (individuals or teams, size, fee, early bird, closing time, shortlist) and the form.
- **Links:** `/org/<society>/events/new` from the website now opens the app's screen (D-134).
- **Tests:** smoke tests render every new screen on a 360-wide phone, open the sheets, and check
  that an empty form shows its problems instead of being sent. They found overflows in the
  Off / Optional / Required picker and the field sheet (fixed: the picker shrinks a little, Done
  has its own row). Unit tests cover the form builder rules, team size, ticket groups and
  session ticket names.

## D-137 Share, event day setup and event actions in the app (owner request, 2026-12-08)

- Follows D-136, designs 88 to 90 in `design/phase-c-d/`. All writes use the website's actions
  (`scanners.assign`, `scanners.unassign`, `scanners.setSessions`, `events.duplicate`,
  `events.moveToFestival`, `events.deleteDraft`, `events.cancel`). No database change.
- **Share event** (design 88): pick the whole event or one of its sessions, copy the link, and a
  WhatsApp message that changes with what is on sale (from price, free, sold out, registration
  open, not started). The message and offer rules are a copy of `web/lib/share.ts`; WhatsApp gets
  the title in bold, other apps the plain text. Facebook, LinkedIn, More apps, "Save QR image"
  (the phone's share sheet, so it can be saved to Photos) and "Full screen stall" (a big QR for a
  laptop or phone at a stall). Drafts say they can be shared after approval. The design's offer
  chips became one chip that shows the current offer, because the message adapts by itself.
- **Event day setup** (design 89): the gate link (entry only, green) and the desk link (sells
  paper, amber, only when the event has paper tickets), each with a QR, Open (the app's own gate
  and desk screens), the Roman Urdu WhatsApp message of `web/lib/event-day.ts` and the printable
  1-page guide (website page). The links show while the gate window is open (live, until 6 hours
  after the end), like the website. Gate volunteers: add from the team, limit to some doors, or
  remove. Inviting new volunteers stays on the Team page until the team screen exists (M5).
- **Event actions** (design 90): duplicate (opens the copy's details, because the date moves a
  week), move into a festival (only before anyone booked, as on the website), delete a draft, and
  cancel a live event (owner only). The design asks to type the event name to confirm, so the app
  does that and sends the website's own confirm word; the reason goes to every ticket holder.
- **Session links:** `FestivalSession` now reads the session `slug`, so a shared session opens
  its own page (`/e/<society>/<event>/s/<slug>`).
- **Tests:** smoke tests for the three screens on a 360-wide phone (one overflow fixed in the
  action titles) and unit tests for the share offer, message and event day texts.

## D-138 Society pages in the app: team, payment accounts, profile, history, report (owner request, 2026-12-08)

- Follows D-137, designs 108 to 113 in `design/phase-c-d/`. Reads go straight to Supabase under
  RLS (`org_team`, `org_invites`, `org_owner_transfer`, `payment_accounts`, `organization_heads`,
  `org_decision_history`, `orders`, `print_batches`, `ambassador_summary`); every change uses the
  website's own actions (`team.*`, `accounts.save`, `accounts.setActive`, `org.update`,
  `org.updateHead`, `org.setReferral`). No database change, so the website is not affected.
- **Routes:** `/org/<society>/team`, `/payment-accounts`, `/settings` (also `/profile`) and
  `/history` open app screens, and website links to them open the app too. The org home has a
  new "Society" menu (Payment accounts only for the owner). The tickets screen and event day
  setup now open the app's accounts and team screens instead of the website.
- **Team** (design 110): invite by email (Members invite gate volunteers only, the owner also
  Members), pending invites with Revoke and an "Expired" mark, people with their role in one line,
  Role and Remove for the owner, hand over to a Member (type the society name, 7 days to accept,
  Cancel), and Leave for everyone but the owner. A TickLO admin acting as owner sees the website's
  note about changing the owner from the admin panel instead of the handover card.
- **Payment accounts** (design 111): every account with an on/off switch and Edit for the owner,
  read only for Members. The add/edit sheet has Bank, JazzCash, Easypaisa and Other wallet (D-127)
  with the website's checks (title, number, Pakistani IBAN). The design's "IBAN or mobile number"
  field became the website's separate number and optional IBAN fields.
- **Society profile** (design 112): logo with Change logo, the public link with Copy, the details
  form (name, university picker, type, about, LinkedIn, Instagram, website), an optional new proof
  photo while the society is not approved, and the society head card (owner only, change in a
  sheet). The design's "Campus ambassador code" card is the real AMB-14 meaning: the owner enters
  the code of the TickLO ambassador who helped them sign up, once, in the first 30 days, with the
  days left shown. A society does not get its own code to share.
- **History** (design 109): the society's (or one event's, from the event menu) approvals and
  rejections, newest first, with chips All, TickLO reviews (society and event reviews), Payments,
  Teams & apps (teams and ambassadors), Everything / Approved / Rejected, search and "Show older".
  Payment rows open the payment, event rows open the event.
- **Report** (design 108): net after printing cost (or collected), gross, check-ins, by payment
  account (plus paper desk cash), by ticket type with discounts, order counts, paper tickets,
  ambassadors and promo codes, and per-session numbers. Export CSV is made on the phone with the
  website's columns and formula-safe cells, and goes to the share sheet (it holds buyer phone
  numbers, the same as the website's download for organizers). Export PDF opens the website's
  printable report in the built-in browser, so no PDF library was added to the app.
- **Suspended society** (design 113): the status card now lists what still works (gate scanner,
  reports and history) and what is locked (create event, accounts and team, society details). The
  team, accounts and profile screens turn read only while suspended, as the website says nothing
  can be changed then.
- **Tests:** smoke tests for every new screen on a 360-wide phone (one overflow fixed in the
  Role / Remove buttons), unit tests for the history filters, the report sums and the CSV, and
  the web link test for the new society paths.

## D-139 Ambassadors, program settings, applications, promo codes and rewards in the app (owner request, 2026-12-08)

- Follows D-138, designs 103 to 107 in `design/phase-c-d/`. Reads are the website's
  getAmbassadorPage reads (`ambassador_summary`, `referral_settings`, `promo_codes`, promo use
  from `orders`, `referral_payouts`, `ambassador_applications_for`, `org_team`, ticket types).
  Every change uses the website's actions (`ambassadors.saveSettings`, `ambassadors.setCode`,
  `ambassadors.decideApplication`, `ambassadors.addPayout`, `ambassadors.deletePayout`,
  `promo.save`, `promo.setActive`, `promo.delete`, `print.saveSeller`, `print.deleteSeller`).
  No database change.
- **Repeated form fields:** `OrgActions.runForm` can now send one field name more than once
  (as plain text parts), because the website reads milestones and promo ticket types with
  `form.getAll`. The action route already keeps every entry, so the website needed no change.
- **Ambassadors** (design 103): ambassadors, tickets brought (online and paper), money brought
  and rewards due, quick links to Add & apps, Rewards given and Promo codes, and each ambassador
  ranked with link (copy), code (change), link opens, online / paper, counted, money, reward,
  due, milestones hit, the same-phone warning and "Send link on WhatsApp" (the website's Roman
  Urdu invite to their own number). The design's "34% of total sales" is left out because the
  website does not compute it.
- **Program settings** (design 104): reward (none, Rs per ticket, % of money), buyer discount,
  when a ticket counts (payment approved or scanned at the gate), leaderboard, applications and
  up to 10 milestones, saved together.
- **Add & applications** (design 105): accept or decline applications, with the applicant's past
  record from the website. Add an ambassador as a team member or an outside person, and change a
  code. The design's "Ambassador code" field when adding is left out: the website gives every new
  ambassador a code, which can be changed right after in the list below. The design's warning
  about orders from one phone on a past event is not shown for applications, because the website
  only has that number for current ambassadors (shown on their card).
- **Promo codes** (design 106): code, Rs or % off, uses and limits, dates and ticket types. A
  used code shows only its on/off switch (no edit or delete) so past orders stay accurate.
- **Rewards given** (design 107): earned, given and due in total and per ambassador, "Give Rs X"
  opens the log with the due amount filled in, money or a gift note, and the entries with delete.
  TickLO never holds or sends money; this is the society's own record.
- **Routes:** `/org/<s>/events/<e>/ambassadors` with `/settings`, `/add`, `/rewards`, and `promo`,
  so website links open these screens too.
- **Tests:** smoke tests for the five screens on a 360-wide phone and unit tests for the labels,
  milestones, codes and the WhatsApp invite.

## D-140 Paper tickets in the app: overview, batches, sellers and cash (owner request, 2026-12-08)

- Follows D-139, designs 97 to 102 in `design/phase-c-d/`. Reads are the website's Paper
  tickets and Sales & cash reads (`print_batches`, printed `tickets` paged by 1000, ticket
  types without competition entry fees, `event_availability`, `print_sellers`,
  `print_cash_entries`, `org_team`, the next serial number). Every change uses the website's
  actions (`print.createBatch`, `print.void`, `print.setBuyer`, `print.batchOptions`,
  `print.saveSeller`, `print.deleteSeller`, `print.range`, `print.addCash`, `print.deleteCash`,
  `print.settleSeller`). No database change and no website change.
- **The numbers:** `computeSalesSummary` from `web/lib/print/sales.ts` is ported as it is
  (seller accounts, organizer account, totals, by ticket type, by payment method, "changed after
  closing"), so the app, the website page and its CSV always agree. Unit tests pin it.
- **Paper tickets** (design 97): sales value with money received and what sellers still hold,
  sold / in stock / can still print, each ticket type with its prefix and stage (Active, Ready,
  Not printed), the batches with sold, in stock, used, voided and the PDF download count, the
  three steps when nothing is printed yet, and "Sell on this phone" (the desk screen).
- **New batch** (designs 98 to 100): the ticket design editor and the print-ready PDF stay on
  the website. They are one renderer (`web/lib/print/render.ts`, `pdf.ts`, 1,200 lines of
  templates) that draws exactly what the server checks and what the printer gets: fonts, bleed,
  cut marks, the fixed "Ticket partner: TickLO" mark and the QR rules. A second renderer in
  Flutter could print tickets that look different from the preview. So "New batch" offers:
  - **Same design as before** (in the app): for a ticket that already has a batch, pick how many
    (50 / 100 / 200 / 500 or any number up to the places left and 2,000), the serial prefix and
    an optional batch name, see "Creates 100 General Entry tickets numbered QWL-0101 to
    QWL-0200", and create. The design is the earlier batch's saved design, sent to
    `print.createBatch`, which checks it again. Also on a batch as "Print more with this design".
  - **New design**: opens the website's ticket editor inside the app (D-134). The new batch
    shows up when the person comes back.
- **Batch** (design 101): range, type, price, downloads, "Edit design (same QRs)" and "Download
  PDF" (the website's batch page inside the app, where each download is logged), filters All /
  In stock / Sold / Used / Returned / Voided with counts, search by serial, buyer or phone, the
  buyer sheet (the gate shows that name), "Valid only after sale" and the printing cost, and
  voiding a serial range with a reason after a warning. The design's per-ticket void reason is
  not shown: the website does not keep it on the ticket (it is in the log).
- **Sellers & cash** (design 102): expected from sales, cash received, difference due, printing
  cost and net paper revenue, free passes, in stock, returned / voided, found at the gate,
  "Update tickets" (give to seller, mark sold, free pass, return unsold, undo sale), CSV (the
  website's columns, made on the phone and shared), the Sell link (copy, open the Sell screen),
  each seller with their serials, sold / free / returned / in stock, received and the
  difference, "Mark range sold/free", "Record cash" (the amount still due filled in), close or
  reopen the account (closed accounts are locked) and "Send link on WhatsApp" for sellers with
  an account. Money entries can be deleted while the seller's account is open.
- **Festival headlines:** the website names a festival ticket after the session it opens
  (D-083). The app shows the ticket type's name; the printed ticket itself is not affected.
- **Routes:** `/org/<s>/events/<e>/print`, `/print/sales` and `/print/<batch id>`, so website
  links and the website's own redirects open these screens.
- **Tests:** screens on a 360-wide phone (home, empty, draft, sellers & cash, update sheet,
  batch, how many) and unit tests for the hisaab, serials, labels, WhatsApp link and CSV.

## D-141 TickLO admin in the app (owner request, 2026-12-08)

- Follows D-140, designs 114 to 119 in `design/phase-c-d/`. The app gets the website's admin
  pages for the TickLO team. Reads go straight to the database under the existing rules (admins
  read everything through `is_admin()`; proofs, payment screenshots and student cards are opened
  with 10 minute signed links and never saved). Every change uses the website's admin actions
  through the app bridge (D-133), which check `is_admin` again and write the audit log:
  `admin.reviewOrg`, `reviewEvent`, `approveOrder`, `rejectOrder`, `resendTickets`,
  `markRefunded`, `cancelTicket`, `updateBuyer`, `resolveDispute`, `setUserSuspended`,
  `updateUser`, `passwordReset`, `signOutUser`, `setPlatformAdmin`, `deleteUser`, `setOrgRole`,
  `removeOrgMember`, `suspendOrg`, `restoreOrg`, `deleteOrg`, `updateOrg`, `setAccountActive`,
  `setSalesPaused`, `unpublishEvent`, `cancelEvent`, `deleteEvent`, `saveSettings`,
  `approveUniversity`, `saveUniversity`, `mergeUniversity`, `deleteUniversity`,
  `saveCampusAmbassador`, `resendEmail`. No database change and no website change.
- **Who sees it:** "TickLO admin" in Account only when `profiles.is_admin`. Anyone else who opens
  an admin link sees "TickLO team only". That only hides screens: the website refuses every
  action from a non-admin.
- **Home** (design 114): waiting approvals, open disputes, possible duplicates, deletion requests
  and failed emails (each opens its list), this week's money to societies, tickets and events,
  upcoming events, societies and users, events today and tomorrow, deletion requests and recent
  admin activity.
- **Approvals** (design 115): events and societies, how long each has waited (red after 24
  hours), the details to check (ticket types, venue, head of society and whether they entered it
  themselves, links, the proof file, earlier decisions), approve, or reject with a reason that is
  emailed.
- **Orders** (design 116): one search box for TL reference, email, phone, name or order id (the
  website's rules). An order shows buyer, payment proofs with duplicate warnings and links to the
  other orders, screenshot and student card, tickets with their scans, disputes, the society team
  and the audit trail, with approve, reject, resend, mark refunded, cancel ticket, edit buyer and
  suspend or restore the buyer.
- **Disputes & fraud** (design 117): open disputes with "Resolve with note", duplicate flags with
  Inspect, buyers with 3 or more rejected proofs with Suspend, and recently resolved disputes.
- **Directory** (design 118): Users, Societies and Events with search and the website's filters.
  A user page has edit profile, password reset, sign out everywhere, make or remove admin,
  suspend or restore, society roles (change, remove, add to a society), orders and delete account
  (type DELETE). A society page has "Open dashboard as owner" (the organizer screens, which admins
  can already open), public page, edit (name, link, university, type), suspend (with "also cancel
  its upcoming events"), lift suspension or bring back, team, events with their actions, payment
  accounts on or off, delete (type the name) and history. Event actions everywhere follow the
  website: Open, Pause or Resume sales, Unpublish (no bookings), Cancel (upcoming), Delete (no
  bookings, type DELETE). The reason sheets use the website's words.
- **More** (design 119): announcement banner (300 characters, info or warning, on or off),
  university requests (approve with the spelling fixed, merge, reject) and adding a university,
  campus ambassadors (on or off, add by email), the decisions log with All, Approvals, Disputes
  and Suspensions, and email logs with "Failed only" and "Send again" for the four email kinds
  the website can resend.
- **Links:** `/admin` and every `/admin/...` page now open these screens (they were website only),
  with the website's query words (`q`, `filter`, `status`, `show`, `tab`); `/admin/logs` opens the
  email logs and `/admin/universities`, `/ambassadors`, `/decisions`, `/settings` open their part
  of More. `/admin` was already in the Android link prefixes.
- **Tests:** the gate, home, approvals with the reject sheet, fraud, an order, the directory with
  event actions and More on a 360-wide phone, plus the order search rules, event action rules,
  resendable emails, link and reason rules, audit labels and the page map.

## D-142 Notifications inbox, permission explainers and edge screens in the app (owner request, 2026-12-08)

- Follows D-141, designs 120 to 125 in `design/phase-c-d/`.
- **Notifications inbox** (design 120): a bell on Explore (dot when something is unread) and
  "Notifications" in Account open one list with All, My tickets, Organizer and TickLO team
  (chips only for the groups that have lines), Today and Earlier, and "Mark all read". It is made
  on the phone from what the app already reads, so there is no new table and nothing to keep in
  step with the website: running holds ("Hold ends in 10 minutes", pay and upload), decisions
  from My history (payment approved or not, team accepted or not, report answered, ambassador
  application), a waitlist ticket held for me, my events today and tomorrow (Pakistan time),
  team invites and owner hand-overs, payments to check per event for my societies, events
  TickLO sent back with its note, and for admins the approvals queue and open disputes. Lines
  that need doing now (hold, held waitlist ticket, payments to check, admin queue, owner
  hand-over) stay on top while they last. "Read" is kept on the phone: a time for normal lines
  and the keys of live lines (a new proof makes "payments to check" new again). A part that
  fails to load is left out instead of hiding the whole inbox.
- **Push and Live Activity** (design 121) and **home screen widgets and app icon shortcuts**
  (design 125) are not built. They need native parts the app does not have yet: Apple Push
  Notification keys or Firebase, a server job that sends pushes, a WidgetKit / Live Activity
  extension with an App Group, and Android widget code, each set up in Xcode or the Apple
  developer account. The inbox is the in-app version of the same alerts until then.
- **Permission explainers** (design 122): the first time the camera opens (gate and desk
  scanner, "Take a photo") and the first time photos are picked (payment screenshot, student
  card, logos, profile photo), TickLO says why before the phone asks, with Continue and Not now
  ("Not now" asks again next time). Shown once per phone (SharedPreferences, nothing personal).
  The notifications explainer waits for push.
- **System patterns** (design 123): offline banner, retry on errors, skeletons and empty states
  were already in place; the inbox uses the same ones ("No notifications yet").
- **Edge screens** (design 124): one `EdgeState` layout. "Not allowed" now uses it on the
  society home, event, team, payment accounts, profile and history screens, with "Go to
  Organize". "Update required" and "Quick maintenance" are new and cover the whole app:
  - Migration `20261208000100_app_gate.sql` adds two optional columns to the one
    `site_settings` row, `app_min_build` and `app_maintenance` (300 characters), and
    `admin_save_app_gate(p_min_build, p_maintenance)`, which checks `is_admin()` and writes the
    audit log (`site.app_gate`). Additive only: the website reads its own columns by name and is
    not affected. Applied to TickLO Production on 2026-12-08 with `supabase db push` (only this
    migration was new; the list was checked first).
  - The app reads them at start and whenever it comes back to the front, and never blocks
    because of its own error (offline means open). Below the minimum build: "Update required"
    with "Update TickLO" (Play Store on Android; the App Store link is set in `AppInfo` once the
    listing exists, until then the TickLO website). With a maintenance message: "Quick
    maintenance" with the message, "Open my saved tickets" (saved tickets work offline) and
    "Try again". TickLO admins are let through maintenance so they can turn it off.
  - Admins set both in Admin > More > Banner > Mobile app (asks before turning maintenance on).
  - `AppInfo.version` / `AppInfo.build` must match pubspec.yaml's `version`; a test checks it.
  - "Invite link expired" stays on the website, where invite links open (D-134).
- **Tests:** inbox rules (order, words, events tomorrow, read state), the inbox screen (filters,
  mark all read, empty, logged out), the update and maintenance gate, the build number check and
  the explainer card.

## D-143 Organizer, admin and invite links open app screens (owner request, 2026-12-08)

- The owner asked, once the organizer and admin screens were in the app (D-133 to D-142), to make
  sure every TickLO link opens in the app for anyone who has it installed.
- **Checked:** every website page (`web/app/**/page.tsx`) against `web_links.dart` and the app's
  routes. Android verification was confirmed with Google's Digital Asset Links API: both
  fingerprints (Play key and upload key) are listed for the site. Flutter's own deep linking is off
  on both platforms, so only `webLinksProvider` handles links.
- **`/org/...`:** `AppRoutes.fromWebPath` now handles everything under a society, not only event
  pages: society pages, every event page (`edit` is Tickets, `guide` the overview, `print/<id>/design`
  the batch), and any other address opens the society's home. Before, an unknown page opened the
  website; nothing under `/org` does now. `/org/new/...` and `/org/<x>/events/new` stay register and
  new event.
- **`/invite/<token>`** (the team invite email, EML-09): a new `InviteLinkScreen` at the website's own
  path. It reads `get_invite` (the same RPC as the website page) and shows the same states: not valid,
  accepted / revoked / expired, sent to another email (with "Log out and switch account", which asks
  first because saved tickets leave the phone, then returns to the invite after login), and open
  with "Accept invite". Accept runs the website's `org.acceptInvite` action through the bridge, which
  checks the token and the email again; the code is shared with the Invitations screen
  (`acceptTeamInvite`). Opening the link never joins anything. Tokens are 64 hex characters, so they
  pass the slug check before going into the path. This replaces the D-142 note that expired invite
  links stay on the website.
- **Still in the built-in browser:** about, contact, privacy, terms and account deletion (no app
  screens; the app shows them the same way from Settings). Login, password reset and email confirm
  links stay in the phone's browser (D-134).
- **"Open in the TickLO app" bar:** now also on `/org`, `/admin`, `/event-day`, `/scan`, `/sell`,
  `/manage` and `/invite/...`. Not on the paper ticket editor (`print/new`, `print/<id>/design`),
  because the app opens that page on the website anyway.
- **Live site, 2026-12-08:** `assetlinks.json` is correct, and `apple-app-site-association` serves the
  D-134 version (every page except the login, email and file paths). Phones still need the new app
  build: Android reads the claimed paths from the app's intent filter, and the invite screen is new.

## D-144 Posters, logos and avatars load through the website, not Supabase (2026-12-15)

- **Why:** on 2026-12-15 Supabase restricted the whole organization (`exceed_egress_quota`, Free plan,
  cycle 24 Nov to 24 Dec). Most of the uncached egress (13.88 of 14.06 GB), log ingestion and all
  realtime messages came from another project in the same organization (`bo_trygt_hjemme`), but
  TickLO Production alone used 5.16 GB of *cached* egress (the 5 GB limit): posters, logos and
  avatars read straight from Supabase Storage.
- **Web:** `lib/images.ts` `optimizedImageUrl(src, width)` turns a public Supabase Storage URL into
  `/_next/image?url=...&w=...&q=75`; anything else (local files, data URLs, signed private URLs) is
  left alone. Used for the raw `<img>` posters (session page, competition register page, public
  schedule, organizer schedule and session form), the poster pop-up and its "Full size" link, the
  share preview (`og:image` / Twitter) of event and session pages, and the header avatar. The rest
  already used `next/image`.
- **Cache:** `images.minimumCacheTTL` is 30 days (was the 4 hour default), so the web server keeps
  each resized copy and asks Supabase again rarely. Safe because uploads never change in place:
  web uploads get a random UUID name, app avatars a timestamped name.
- **App:** `core/images/optimized_image.dart` does the same with the site address from `Env`, only for
  our own project's public files (never signed private URLs or other hosts) and only for widths the
  site accepts. Posters (384 thumbnail, 1080 full; `Poster` and `PosterHero` share one URL so it
  downloads once), avatars and logos (128 / 256), organizer event cards (256) and the form previews
  (640). Asks for WebP (`Accept: image/webp`). Payment proofs and student cards stay on signed URLs.
- **Checked live:** the site's optimizer works on Hostinger (64 KB PNG became a 6.7 KB WebP, second
  request `x-nextjs-cache: HIT`).
- **Not changed:** `/api/print-image` (ticket editor, organizers only, browser-cached for a day).
- **Trade-off:** images now depend on the website being up; if it is down the app shows its
  placeholder. The app part reaches phones only with the next store build.

## D-145 TickLO moves to its own Supabase organization and project (2026-12-15)

- **Why:** the BKR Tech Solutions organization was restricted for egress on 2026-12-15 because of
  another project (D-144). Supabase support: no lift before the quota resets on 2026-12-24 (plus up
  to 24 h), transfers are blocked while restricted, and Pro was not an option. The owner asked to
  move TickLO to a new project overnight with everything copied.
- **New project:** organization **TickLO** (`tttxjivxnonmtdqxbwfn`, Free), project **TickLO**
  (`gblubkjeligewvmhcvyp`, ap-south-1 Mumbai, Postgres 17, ES256 JWT keys like the old one). DB
  password, URL and legacy anon / service role keys are in `env.txt` under the usual names
  (ready to import on Hostinger); the old project's values are in `.env.supabase-old-project`
  (git-ignored).
- **Schema:** all 47 migrations pushed. Schema dump of `public` matches the old project except
  Supabase's internal `pg_attver` options; RLS policies identical (66, same hash).
- **Data:** the restriction blocks the API, not direct database connections, so the old database
  was read with `pg_dump` 18 (session pooler) and loaded in one transaction with
  `session_replication_role = replica`. Copied: every `public` table and every non-empty `auth`
  table, including users (password hashes), identities, sessions, refresh tokens, MFA claims, flow
  state and pending one-time tokens, so users keep their passwords and logged-in clients should
  refresh into the new project without logging in again. `organization_heads_phone_pk` is
  recreated `NOT VALID`, as on the old project (one landline row predates it).
- **Checked:** content checksums of all 64 `public` + `auth` tables (2,109 rows) identical old vs
  new; storage bucket settings identical (7 buckets).
- **Outside migrations, recreated:** Vault secrets `ticklo_site_url` and `ticklo_cron_secret`
  (copied from the old Vault), `public.call_app_cron` and the same 4 cron jobs as the old project
  (`supabase/ops/app-cron.sql`; the old project never had `ticklo-cleanup-proofs`, so neither does
  the new one).
- **Auth settings:** pushed with `supabase config push` from a temporary copy of `config.toml` with
  the production values switched on: site URL, redirect URLs plus
  `com.bkrtechsolutions.ticklo://login-callback`, Hostinger SMTP, TickLO confirmation and recovery
  templates, 8-character passwords. `email_sent` rate limit set to 30 per hour (the repo's 2 is
  for the built-in mailer; the old value could not be read while restricted). The repo's
  `config.toml` is unchanged.
- **Edge Functions:** all 4 deployed; `QR_SIGNING_SECRET` and `CRON_SECRET` set and confirmed equal
  to the old project's (same secret digests), so every existing QR code stays valid.
- **Smoke tests on the new project:** anon sees the 7 published events and is refused `tickets`;
  `ticket-token` answers 401 without login; a temporary user signed up, logged in, read only its
  own profile, got `not_found` from `ticket-token`, and was deleted. The website built against the
  new project served `/`, `/events`, `/societies`, an event page, `/login` and `/api/health`
  (`supabase: true`) locally.
- **Not copied yet:** the 55 Storage files (posters, logos, avatars, payment proofs, org proofs,
  about 8 MB). The old Storage API answers 402 until the restriction lifts. Image URLs in the data
  still point at the old project, so posters return when it comes back; then copy the files and
  rewrite the URLs. Google and Apple provider settings: their client secrets cannot be read back,
  so the owner re-enters them and adds the new callback URL.
- **App:** `env.json` points at the new project; version 1.0.6 (build 7) so installed apps can be
  told to update.


## D-147 The website moves to tickloapp.site (owner request, 2026-12-25)

- **New address:** `https://tickloapp.site` replaces `https://ticklo.bkrtechsolutions.com` everywhere:
  app default `SITE_URL`, Android App Links host, iOS Associated Domains, Supabase Site URL and
  redirect URLs (`supabase/config.toml`), cron site URL, auth email templates, Privacy policy, store
  texts. Older entries in this file and in PROGRESS.md keep the old address as history.
- **App IDs do not change:** `com.bkrtechsolutions.ticklo` (and its login callback) is fixed after the
  first store upload.
- **Emails still come from `noreply@ticklo.bkrtechsolutions.com`:** tickloapp.site has no mailbox, MX,
  SPF or DKIM yet, so mail from it would not be delivered. Only the website part of the old domain moved;
  its mail DNS must stay. Moving the sender is a separate step (mailbox, DNS, `EMAIL_FROM`, `SMTP_USER`,
  `SMTP_PASS`, Supabase SMTP, Apple "Email Communication").
- **The old address redirects, plus a small forwarding file for the old app:** the owner cannot run the
  website on `ticklo.bkrtechsolutions.com` any more, so its folder on Hostinger gets the three files in
  `scripts/old-domain/`. `.htaccess` sends every link to the same path on tickloapp.site (301), so shared
  links, QR codes, email links and the app's posters keep working. App 1.0.6 (live on Google Play) sends
  bookings and payment proofs as POST, and Dart does not follow a redirect for POST, so
  `ticklo-app-api.php` passes `POST /api/app/...` on to the new website and returns its answer.
  - It talks only to tickloapp.site, only for `/api/app/`, tries once (a repeat could book twice), and
    stores or logs nothing. The website still checks the login token and every permission.
  - `.user.ini` turns off PHP's own form reading: PHP keeps only the last of several fields with one name
    (promo code ticket types, ambassador settings), so the form is passed on byte for byte. If the setting
    is not active (Hostinger), payment proofs and the 14 forms of app 1.0.6 without such fields (create
    event, register society and so on) are rebuilt; promo codes and ambassador settings are refused and
    point to the website, never sent half. The message names no app store: 1.0.6 is also in Apple's review.
  - `https://ticklo.bkrtechsolutions.com/ticklo-app-api.php` in a browser shows `"forms":"full"` when it
    is installed correctly. Delete the files once nobody uses app 1.0.6 or older.
- **The app claims only the new domain:** Android 11 and older verify a host list all or nothing, so an
  old host that stops answering would switch off app links for the new one too. Old links open in the
  browser.
- **App 1.0.8 (9)** carries the new address.

## D-148 Emails come from noreply@tickloapp.site (owner request, 2026-12-25)

- **New sender:** `TickLO <noreply@tickloapp.site>`, a Hostinger mailbox (same host and port as D-051). It
  replaces `noreply@ticklo.bkrtechsolutions.com` and completes the sender step left open in D-147.
- **The password lives in two places:** `SMTP_PASS` on Hostinger (tickets, payments, reminders, admin
  emails) and Supabase Auth SMTP (signup confirmation, password reset). Change both together, plus the
  local `env.txt` and `web/.env.local`.
- **DNS first, then the switch:** the domain is on Cloudflare, so MX, SPF, DKIM (3 CNAMEs, "DNS only") and
  DMARC were added there by hand. Supabase was switched only after public resolvers returned them;
  without them signup emails would land in spam or be refused.
- **How Supabase was changed:** `supabase config push --project-ref gblubkjeligewvmhcvyp` from a temporary
  `config.toml` holding only `[auth.email.smtp]`. The CLI leaves settings that are not in the file alone;
  only the sender, user and password changed. The CLI in this repo is linked to the old project, so
  always pass `--project-ref`.
- **Rollback:** the old sender values are in `.env.smtp-old` (git-ignored). Keep the old mailbox and its
  mail DNS until the new sender is confirmed in real inboxes.

## D-149 A search for "Ticklo" should show tickloapp.site first (owner request, 2026-12-25)

- **Audit of the live site:** redirects, canonical links, robots.txt and the sitemap were already right after
  D-147. Missing: Search Console for the new domain (no verification in DNS or in the page), the "Ticklo"
  spelling, any link between the site and its app or company page, and the test event was open to Google.
- **One brand graph** (`siteJsonLd` in `lib/seo.ts`, every page): Organization, WebSite and
  MobileApplication point at each other by `@id`. Organization and WebSite share the same `alternateName`
  list (Ticklo, TickLO Pakistan, TickLO App, tickloapp.site), as Google's site name guide asks. `sameAs`
  adds Google Play and the page on bkrtechsolutions.com. No ratings or user counts. The iPhone app is
  added once Apple has approved it.
- **Facebook link** is the page's own address, not a share link, on the site and in emails.
- **"About TickLO" on the home page:** four short questions with visible answers. No FAQPage data: Google
  shows that only for government and health sites. The About page title now starts with the name.
- **Demo society `ticklo-demo-society` is noindex** (its page, events and sessions) and not in the sitemap,
  so the brand search never shows "test event". The pages stay open: Apple's reviewers use them.
- **Sitemap dates are real:** home, events and societies use the latest change in the database, not "now",
  because Google ignores dates that are always "now".
- **BKR website** (other repo): all TickLO links point to tickloapp.site.
- **Not promised:** Google decides the ranking. "Ticklo" is close to "tickle", so Google may correct the
  spelling until people search for the name and other sites link to it.
