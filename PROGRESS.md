# TickLO v1 – Progress

Source of truth: "TickLO Web App Requirements (v1)". Decisions: see `DECISIONS.md`.
If a session stops, resume from the first unchecked milestone below.

## Milestones

- [x] **M1 Repo setup** – Next.js 16 app in `web/`, Tailwind 4 + shadcn/ui, Supabase folder,
      `.env.example`, README, PROGRESS, DECISIONS.
- [x] **M2 Database** – migrations, RLS on every table, critical functions, storage buckets
      and policies, realtime, pg_cron, seed, DB tests (51 passing).
- [x] **M3 Edge Functions** – `ticket-token`, `scan-verify`, `release-holds` + QR token tests.
- [x] **M4 App foundation** – Supabase clients, proxy (session refresh), auth guards, layout,
      branding, formatting helpers, email infrastructure.
- [x] **M5 Auth + public pages** – login/signup/reset, Google, home, events list, event page,
      society page, share previews.
- [x] **M6 Booking + tickets** – checkout, payment proof upload, status page, My tickets,
      rotating QR.
- [x] **M7 Organizer dashboard** – society register, events, ticket types, payment accounts,
      team, payments review, live dashboard, attendees, scanners, cancel, report.
- [x] **M8 Web scanner** – `/scan`, camera scan, results, offline warning, manual list.
- [x] **M9 Admin panel** – approvals, orders/disputes, fraud list, users, universities, logs.
- [x] **M10 "Should" items + polish** – PWA, reminders, cron endpoints, unit tests, final README.
- [x] **M11 Printed tickets (D-039)** – templates, Canva-style editor, batches with unique QR +
      serial, print-ready PDF, void/buyer records, scanner + reports. Migration `…001000`.
- [x] **M12 Ambassadors (D-043)** – referral links + codes, promo codes and discounts, rewards
      and milestones, leaderboard, organizer tab, ambassador screen, applications, campus
      ambassadors. Migration `…001400` applied to TICkLO (2026-11-27).
- [x] **M13 Festivals (D-044)** – sessions (workshops, competitions, nights, talks), ticket access
      (pass / chosen sessions), session seats, session scanning, questions, team registration with
      shortlisting and results, session managers. Migration `…001500` applied to TICkLO (2026-11-27).

## Done (by requirement ID)

### Database (M2)
- Roles data in `profiles`, `organization_members`, `event_staff` (Users & roles section).
- Orders with 60-minute holds and no overselling (PAY-01, PAY-02, rules 1–3), free tickets
  issued at once (PAY-12), proof submission with duplicate flags (PAY-04, PAY-05, PAY-09,
  rule 6), approve/reject idempotent (PAY-06, PAY-07, PAY-08, NFR-13), hold expiry (PAY-10)
  via pg_cron + `expire_stale_orders()`.
- Atomic check-in, every attempt logged (SCN-03, SCN-06, SCN-10, rule 9), manual check-in
  (ORG-13), scanner assignment expiring 6 h after the event (ORG-10, rule 11), live stats
  (ORG-08, SCN-08).
- Society register/review (ORG-01, ADM-01), team invites (ORG-03), event submit/review/cancel
  (ORG-06, ADM-02, ORG-11, EVT-06), ticket type rules (ORG-05, ORG-07, rule 7), capacity
  (rule 2), admin suspend/universities/disputes/audit (ADM-04..08, AUTH-09), account deletion
  request (AUTH-08), rate limiting (NFR-05).
- RLS on every table, column-level grants, private buckets (NFR-04, NFR-07, NFR-15).

### Edge Functions (M3)
- `ticket-token` signs a fresh QR token every 30 s (TKT-02); `scan-verify` checks scanner
  permission, signature, 60 s freshness, then the atomic check-in (SCN-03, SCN-06, SCN-10);
  `release-holds` HTTP trigger (PAY-10). Signing key only in the Edge Function (NFR-06).

### App foundation (M4)
- Supabase clients (server/browser/service-role, service key server-only – NFR-04),
  `proxy.ts` session refresh, Data Access Layer with server-side role checks for every
  protected page, PKR/PKT formatting (NFR-08, NFR-09), zod schemas shared by client and
  server (NFR-05), Postgres-backed rate limiting (NFR-05), branded UI with 44 px touch
  targets (NFR-10, NFR-12), payments module (`web/lib/payments`), storage helpers with
  magic-byte checks and image optimisation (NFR-02).
- Emails (React Email + Resend, console fallback, every email logged): EML-02…EML-09;
  Supabase Auth templates for EML-01 in `supabase/templates`.

### Auth + public pages (M5)
- AUTH-01 email/password signup + confirmation link, AUTH-02 Google + Apple (D-053), AUTH-03 reset,
  AUTH-05 any email, AUTH-07 return to the page you came from (`?next=`, open-redirect safe),
  AUTH-09 suspended users signed out.
- EVT-01 home, EVT-02 university filter + search, EVT-03 event page with remaining tickets
  and "Sold out", EVT-04 clean link `/e/<society>/<event>` + share preview, EVT-05
  student-card notice, EVT-06 cancelled banner, EVT-07 society page, EVT-08 Google
  Calendar button, EVT-09 past events tab, link-only visibility.
- Booking widget (PAY-01) with inline name/phone (AUTH-06).

### Booking + tickets (M6)
- PAY-02 60-minute hold with on-screen timer, PAY-03 payment screen (amount, reference code,
  accounts, Copy buttons, remarks instruction), PAY-04 upload (screenshot ≤5 MB jpg/png/webp,
  transaction ID, sender name, account paid into, student card when required), PAY-05
  "Review mein hai" status page (auto-refresh), PAY-08 re-upload after rejection, PAY-10
  expired view, PAY-12 free tickets straight to "ready", NFR-13 retry button on failed upload.
- Disputes from the order page (ADM-04, "paise bheje magar approve nahi hua").
- TKT-01 My tickets (upcoming/past + bookings in progress), TKT-02 live QR (new signed token
  every 30 s), TKT-03 countdown ring + ticking PKT clock + pulsing border + sheen, TKT-04
  "Used at 4:12 PM" (realtime flip), TKT-05 one QR + own link per ticket, AUTH-04 profile
  (name, phone, university, photo), AUTH-08 deletion request. Other people's tickets/orders →
  "Not allowed".

### Organizer dashboard (M7)
- ORG-01 register society (+ proof upload, pending until approved, resubmit after rejection),
  society profile editing, ORG-02 payment accounts (owner) + per-event selection, ORG-03 team
  invites by email with roles, change/remove (owner), invite acceptance page, ORG-04 event
  form (poster ≤5 MB, PKT times, capacity, visibility, max per order), ORG-05 ticket types
  (price, quantity, sale window, student card), ORG-06 draft → submit, ORG-07 locked
  price/eligibility after booking (DB trigger + UI), ORG-08 live dashboard (realtime + 20 s
  polling): review count, sold by type, collected, check-ins, capacity %, ORG-09 attendee list
  with search + CSV, ORG-10 scanner assignment (expires 6 h after event), ORG-11 cancel with
  confirmation + emails, ORG-12 report (by account, by type, orders; print-to-PDF + CSV),
  ORG-13 manual check-in logged with name, ORG-14 duplicate event.
- PAY-06 verification list (zoomable screenshot + card, expected amount, ref code, TID, sender,
  upload time, approve / reject with reason), PAY-07 emails, PAY-09 red "Possible duplicate"
  banner linking the other orders, PAY-14 "Review baqi" counts + organizer email.

### Web scanner (M8)
- SCN-01 `/scan` event picker (only current scanner access), SCN-02 camera via @zxing/browser
  with clear permission help, SCN-03 server verification, SCN-04 full-screen green/red results
  ("Entry OK", "Invalid", "Not valid here", "Already used at …"), SCN-05 sound + vibration,
  SCN-06 atomic (DB), SCN-07 auto-close after 2 s, SCN-08 live count, SCN-09 big offline
  banner + manual list (cached for lookup), SCN-10 every scan logged with device label.

### Admin panel (M9)
- ADM-01 pending societies with details + proof (signed link) → approve/reject with reason +
  email, ADM-02 pending events (preview link, ticket types) → approve/reject + email (EML-07),
  ADM-03 order search by order ID / reference / email / phone / name + full order history
  (proofs with images and hashes, tickets, scans, audit entries), ADM-04 disputes (open list,
  resolve with note, organizer contacts), ADM-05 fraud page (duplicate flags + accounts with 3+
  rejections, suspend), ADM-06 users (search, suspend/restore incl. Supabase Auth ban,
  AUTH-09), ADM-07 universities add/edit/delete, ADM-08 audit log (every admin action) +
  email log with failed emails, ADM-09 weekly overview, AUTH-08 deletion requests list.
- D-037 admin role management: `/admin/users/<id>` – make/remove TickLO admin, set any society
  role (owner/member/scanner, owner transfer), add to / remove from a society (migration 0900).

### "Should" items + polish (M10)
- TKT-06 PWA: manifest (opens My tickets), icons, minimal service worker (offline page only,
  never caches tickets), iOS/Android "add to home screen" hint.
- EML-04 reminders via `/api/cron/reminders`; `/api/cron/expire-holds` fallback;
  `/api/cron/cleanup-proofs` for NFR-15 (off until `PROOF_RETENTION_DAYS` is decided);
  `/api/health`.
- 25 unit tests (QR, money/time, phone, slugs, safe redirects, CSV, scanner wording, schemas).

## Requirement coverage
Every **Must**, **Should** and **Could** in the requirements doc is implemented. Details and
deviations: `DECISIONS.md`.

## Production Supabase project – Mumbai (2026-11-27, D-055)
Project **TickLO Production** (`qfawucwisnygbwcqwglq`, ap-south-1 Mumbai). Replaces the Seoul
project below, which is **paused** (free plan allows 2 active projects; restorable for 90 days).
- All 16 migrations pushed (34 tables, all with RLS; 154 functions; pg_cron hold expiry every
  minute; realtime on orders/tickets/checkins; 6 storage buckets). Only the 15 universities
  from `seed.sql` loaded – no test accounts or events.
- Edge Functions deployed; `QR_SIGNING_SECRET` and `CRON_SECRET` are the same values as before
  (existing QRs and `hostinger-cron.txt` keep working).
- Auth settings copied from Seoul (site URL, redirect URLs, Hostinger SMTP, email templates and
  subjects, rate limits, 8-char passwords). JWTs signed with ES256 (local `getClaims` works).
- Apple provider **on** (new client secret, expires 2027-05-26); new domain + return URL added
  to the Services ID and accepted by Apple (checked 2026-11-27).
- Google provider **on**; new redirect URI accepted by Google (checked 2026-11-27).
- `env.txt` and `web/.env.local` point at the new project; DB password is
  `SUPABASE_DB_PASSWORD_MUMBAI` in `env.txt`.

## Staging Supabase project – Seoul, paused 2026-11-27 (was connected 2026-11-26)
Project **TICkLO** (`jquhutbruqevnilbthkb`, ap-northeast-2):
- 8 migrations applied (19 tables, all with RLS; 60 functions; pg_cron hold expiry every
  minute; realtime on orders/tickets/checkins; 6 storage buckets + policies) and recorded in
  the CLI migration history. `seed.sql` loaded (5 test accounts, 15 universities, events).
- Edge Functions `ticket-token`, `scan-verify`, `release-holds` deployed; secrets
  `QR_SIGNING_SECRET` and `CRON_SECRET` set.
- Auth: Site URL `https://ticklo.bkrtechsolutions.com`, redirect URLs for that domain + localhost, 8-character passwords. (Was `http://localhost:3000`
  before the domain existed.) Google provider off until credentials exist.
- Hostinger: `env.txt` (env import) and `hostinger-cron.txt` (cron commands) in the repo root, both git-ignored.
- `web/.env.local` written (not in git) – `cd web && npm run dev` runs against staging.
- **Live end-to-end test passes 24/24** (`cd web && npm run smoke:remote`): real login, free
  ticket, signed QR from the Edge Function, scan OK → "Already used", forged QR rejected,
  paid order + private upload + duplicate-safe approval, signed URLs, live stats, privacy.
- **All 33 pages load per role against live data** (anon, student, organizer, scanner, admin)
  with correct "Not allowed" redirects and no server errors.
- `supabase db advisors`: only expected warnings remain (signed-in users can execute the
  RPC functions, which check permissions themselves; leaked-password protection is an
  account setting).

## Change 2026-12-25: SEO for the name "Ticklo" (D-149)

- **Done in the repo:** brand structured data, "About TickLO" on the home page, About title, demo society
  out of search, real dates in the sitemap, Facebook page address. No migration, no environment variable.
- **Checks:** typecheck, lint, 217 unit tests and `npm run build` pass; the built pages were checked locally.
- **Needs from Abubakar (in this order):**
  1. **Google Search Console, new domain:** Add property > Domain > `tickloapp.site`, put the TXT record in
     Cloudflare, Verify. Then Sitemaps > `https://tickloapp.site/sitemap.xml`, and URL Inspection >
     `https://tickloapp.site/` > Request indexing. This works before the deploy.
  2. **Search Console, old domain:** with the same Google account add `ticklo.bkrtechsolutions.com` (also by
     DNS; the HTML file method fails because everything there redirects), then Settings > Change of
     address > tickloapp.site. Keep the redirects for at least a year.
  3. **Play Console:** website and privacy links still show the old domain; change them to tickloapp.site.
  4. **Instagram, Facebook, LinkedIn:** set the website field to `https://tickloapp.site`.
  5. **Deploy** the website, and the BKR website (`bkrtechsolutions-website`).
- **How to test:** Google's Rich Results Test on `https://tickloapp.site/`; search `site:tickloapp.site`
  after a few days, then `ticklo` and `ticklo pakistan`.

## Change 2026-12-25: emails come from noreply@tickloapp.site (D-148)

- **Done:** mail DNS for tickloapp.site checked on public resolvers (MX, SPF, DKIM, DMARC); Supabase Auth
  SMTP (`gblubkjeligewvmhcvyp`) uses the new mailbox; `env.txt` and `web/.env.local` updated and their
  login tested. No migration, no app build.
- **Not tested yet:** a real email in an inbox, from Supabase or from the live website.
- **Needs from Abubakar:**
  1. ~~**Hostinger:** `EMAIL_FROM`, `SMTP_USER` and `SMTP_PASS` on the new mailbox~~ Done: the live website
     sent two emails from tickloapp.site on 2026-12-25 (email log "sent"). Inbox or spam not confirmed yet.
  2. **Apple Developer:** add `noreply@tickloapp.site` under "Sign in with Apple for Email Communication".
- **How to test:** "Forgot password" (Supabase) and a free ticket booking (website). Both must arrive from
  `noreply@tickloapp.site`, not in spam; Admin > Logs shows the ticket email as "sent".

## Change 2026-12-25: website address is now tickloapp.site (D-147)

- **Done in the repo:** new address in the website, app (App Links, Universal Links, `SITE_URL`),
  Supabase config, email templates, store texts, and the local `env.txt`, `app/env.json` and
  `hostinger-cron.txt`. The email sender moved the same day (D-148). App 1.0.8 (9).
- **Live since 2026-12-25 (checked):** website redeployed with the new address (login return, robots.txt,
  sitemap and pages name only tickloapp.site), cron jobs answer 200, old links redirect.
- **Checks:** typecheck, lint, 230 unit tests, `npm run build` with the new address, Flutter analyze and 259
  tests all pass. The app 1.0.8 store build is not made yet.
- **Needs from Abubakar (in this order):**
  1. ~~**Old domain**~~ **Done on 2026-12-25:** the files from `scripts/old-domain/` are in its
     `public_html`, with SSL, and `/ticklo-app-api.php` shows `"forms":"full"`. Checked live without
     logging in: links keep path and query; bookings, 3 MB payment proofs and all organizer forms reach
     the new website. The owner then booked
     a paid ticket and uploaded a 780 KB screenshot in app 1.0.6: order under review, file stored. Do not
     remove the domain's mail DNS records. Until Apple has approved 1.0.6, leave the app update gate (`app_min_build`) off.
  2. ~~**Hostinger and www**~~ **Done on 2026-12-25:** `NEXT_PUBLIC_SITE_URL` set and redeployed;
     `www.tickloapp.site` redirects (301, path and query kept) to `tickloapp.site` with a Cloudflare
     redirect rule. Only the `www` DNS record is proxied by Cloudflare.
  3. ~~**Supabase**~~ **Done by Claude on 2026-12-25** (`gblubkjeligewvmhcvyp`): Site URL, redirect URLs
     (new domain added; old domain, localhost and the app login callback kept), both email templates and
     the Vault `ticklo_site_url` for the cron jobs. SMTP, Google and Apple settings not touched. The cron
     jobs had failed since 13:15 UTC that day; the waitlist job answers 200 again on the new domain.
  4. **Stores:** build and upload the app 1.0.8 (9), and change the website, support, privacy and account
     deletion URLs in Play Console and App Store Connect (`app/store/listing.md`).
  5. **Google Search Console:** see D-149 above.
- **How to test:** `https://tickloapp.site/auth/callback` ends on `tickloapp.site/login`;
  `https://tickloapp.site/robots.txt` names the new sitemap; `https://ticklo.bkrtechsolutions.com/events`
  opens tickloapp.site; log in with Google; book a ticket in app 1.0.6 and in 1.0.8.

## Change 2026-12-15: TickLO on its own Supabase project (D-145)

- **Done overnight:** new org **TickLO** and project `gblubkjeligewvmhcvyp` (Mumbai). Schema,
  all data (users with passwords, sessions, tickets, orders, everything in `public` and `auth`;
  64 tables checked identical), Vault secrets, cron jobs, auth settings (SMTP, templates, redirect
  URLs) and the 4 Edge Functions with the same QR secret. Website tested locally against it.
- **App:** version 1.0.6 (7) built against the new project (`env.json`).
- **Needs from Abubakar (morning, in this order):**
  1. **Hostinger** (hPanel > Node.js app > Environment variables): import `env.txt` (its
     Supabase values are now the new project's). Redeploy (the `NEXT_PUBLIC_*` values are baked in at build time), then **restart**.
     Check `https://ticklo.bkrtechsolutions.com/api/health` says `"supabase":true` and the events load.
  2. **Then tell Claude:** stop the 3 app cron jobs on the old project (otherwise both projects
     call `/api/cron/*`), and switch on the app update gate on the old project so phones on
     build 6 or older are asked to update once it comes back.
  3. **Google / Apple login** (if used): in the new project, Authentication > Providers, turn on
     Google and Apple with the same client IDs and secrets as before (Apple Client IDs: the
     Services ID and `com.bkrtechsolutions.ticklo`). Add
     `https://gblubkjeligewvmhcvyp.supabase.co/auth/v1/callback` to the Google OAuth client and to
     the Apple Services ID return URLs (and the domain `gblubkjeligewvmhcvyp.supabase.co`).
  4. **Stores:** upload `app/build/app/outputs/bundle/release/app-release.aab` (1.0.6, build 7) to
     Play, and the iOS build to App Store Connect.
  5. **After 2026-12-24** (old project back): Claude copies the 55 Storage files and rewrites their
     URLs to the new project.

## Change 2026-12-15: posters and logos load through the website (D-144)

- **Done:** web and app read public posters, logos and avatars through `/_next/image` (resized, cached
  30 days on the web server) instead of straight from Supabase Storage; share previews too.
- **Tests:** `web/tests/unit/images.test.ts`, `app/test/core/images/optimized_image_test.dart`.
- **Needs from Abubakar:** deploy the website (no migration). The app part ships with the next store
  build. Supabase itself: move `bo_trygt_hjemme` out of the organization (or pause it); it used most
  of the egress, logs and realtime that got every project restricted on 2026-12-15.

## Change 2026-12-08: organizer, admin and invite links open app screens (D-143)

- Now that the organizer and admin screens are in the app (D-133 to D-142), every `/org/...` and
  `/admin/...` link opens an app screen, never the website. Team invite links from the email
  (`/invite/<token>`) open a new "Team invite" screen with Accept. Only about, contact, privacy,
  terms and account deletion still open in the app's built-in browser.
- Website: the "Open in the TickLO app" bar also shows on `/org`, `/admin`, `/event-day`, `/scan`,
  `/sell`, `/manage` and `/invite/...` (not on the paper ticket editor).
- How to test (after deploy + new app build): from WhatsApp or Gmail tap an organizer event link
  (`/org/<society>/events/<event>/payments`), an admin link and a team invite link; each opens its
  app screen (log in first if needed). An invite sent to another email shows "This invite is for
  another email" with "Log out and switch account".

## Change 2026-12-08: every TickLO link opens in the app (D-134)

- Any page of the website opens in the app when it is installed (iOS: every path; Android: the
  home page and every top-level page). Login, password reset and email confirmation links stay in
  the browser. Pages without an app screen open in the app's built-in browser.
- Website: "Open in the TickLO app" bar on Android phones (opens the app, or Google Play).
- How to test (after deploy + new app build): tap `https://ticklo.bkrtechsolutions.com`,
  `/events`, `/me/tickets` and an event link on WhatsApp; each opens the app. In Chrome on Android
  the bar shows on the home page; Open goes to the app. Website Google login and a password reset
  email still finish in the browser.

## Change 2026-12-05: links open in the app (D-132)

- `https://ticklo.bkrtechsolutions.com/e/...` and `/s/...` links open in the TickLO app when it is
  installed (Android App Links, iOS Universal Links), otherwise on the website.
- Website serves `/.well-known/assetlinks.json` and `/.well-known/apple-app-site-association`.
  App: intent filter, Associated Domains entitlement, `webLinksProvider`. Ambassador `?ref=` codes
  carry into app bookings.
- How to test (after deploy + new app build): open both `/.well-known/` URLs (JSON, no redirect).
  Android: `adb shell pm get-app-links com.bkrtechsolutions.ticklo` shows `verified`; send yourself
  an event link on WhatsApp and tap it. iPhone: long-press the link in Notes or WhatsApp, "Open in
  TickLO" appears. Without the app the same link opens the website.

## Change 2026-12-05: modern event page and ticket form (D-131)

- Event page header with status pill, date tile, countdown badge, venue map link, price row,
  Share / WhatsApp / Copy link, and an "Organised by" card.
- Ticket widget: selectable ticket cards with Add / stepper, numbered steps, one card per ticket
  holder, order summary, "Book · Rs X" button. Form fields are single column in the sidebar
  (container query in `FormRenderer`); long required labels keep the `*` next to the text.
- How to test: open any event page logged out (Log in to book) and logged in; add tickets of two
  types, fill the holder form, try a promo code, check on a 390px phone width.

## Change 2026-11-26: fixed QR per ticket (D-037)
- Rotating QR removed on request (no internet at venues). Ticket page shows one fixed signed QR
  (download button, works offline); confirmation email carries each ticket's QR (inline + PNG).
- Scanner unchanged for users; each ticket still enters only once (atomic check-in).
- **Hostinger:** add env var `QR_SIGNING_SECRET` (value is in `env.txt`, same as the Supabase
  secret) and redeploy – without it the ticket page shows "QR code is not available".
- Staging now holds real data (seed accounts removed), so `npm run smoke:remote` cannot run there
  anymore; it needs a project with `seed.sql` loaded.

## Change 2026-11-26: printed (paper) tickets (D-039)
Event dashboard → **Printed tickets** tab.
- PRT-01 Template gallery by category (Qawwali ×2, DJ Night, Concert, Trip, Auto Show, Sports,
  Conference, Festival, Minimal, Poster photo) + "My templates".
- PRT-02/03/04 Choose ticket type → design → quantity (1–2000) + serial prefix →
  `create_print_batch` makes N tickets with consecutive serials, each its own signed QR; they use
  up the ticket type's quantity (no overselling with online sales).
- PRT-05 Editor: text + event fields, fonts (incl. Urdu Nastaliq), colours/gradients, shapes,
  images/poster, drag/resize/rotate, snapping, layers, lock/hide, undo/redo, shortcuts,
  auto-shrink. QR + "Ticket partner: TickLO" cannot be removed (also enforced in Postgres).
- PRT-06 PDF in the browser: A4/A3 sheets with cut marks or press pages with 3 mm bleed; vector QR.
- PRT-07 Void lost/stolen tickets by serial range (reason, audit) → scan shows "voided".
- PRT-08 Batch page: ticket list (not used / used / voided), optional buyer name + phone, edit
  design later (QRs stay the same), download log.
- PRT-09 Scanner: result shows "Printed QWL-0042"; manual list searches the serial.
- PRT-10 Dashboard "Printed" column, attendees + CSV include printed tickets, report section
  "Printed (paper) tickets".
- Verified: 11 DB tests + 16 unit tests; templates, PDFs (A4 + press) and the editor were driven
  in headless Chrome – every QR in the PDF decodes to its own T2 token, QR can't be deleted or
  dragged off the ticket, undo works.
- Migration applied to TICkLO (2026-11-26). No new env vars; the Edge Functions need no
  redeploy (scan-verify passes the new `serial` through). Hostinger needs the new web build.

## Change 2026-11-26: 96 templates, society logo, fixed TickLO logo (D-040)
- 16 template categories × 6 designs; modern layouts with the society logo; TickLO logo is a
  fixed size and can only be moved. Rendered all 96 in headless Chrome (long names too) and
  checked that the logo cannot be resized in the editor. 17 print unit tests, 11 DB tests.
- Migration `20261126001100_brand_fixed_size.sql` applied to TICkLO (2026-11-26) and checked.

## Change 2026-11-26: printed ticket sales and cash (D-041)
- SAL-01 Sellers (team member or outside name/phone) and serial ranges.
- SAL-02/03 Mark sold / free pass by range (organizer) or by scanning the QR on the Sell screen
  (`/sell`, sellers' phones), with payment method and optional buyer.
- SAL-04 Returns (ticket dead, place back on sale), undo sale.
- SAL-05/06 Money received entries per seller, difference, close/reopen account.
- SAL-07 Gate: unmarked printed ticket → counted as sold; optional "valid only after sale" →
  "Not sold"; returned ticket → "returned unsold".
- SAL-08/09 Dashboard, report, Sales & cash page, CSV; printing cost and net.
- Fixed: lists of more than 1000 tickets (2000-ticket batch PDF, batch list, attendees) were cut
  at 1000 by the Supabase API – now paged.
- Tests: 6 DB tests (incl. 50 printed / 40 sold / 38 used / 10 returned / Rs 78,000), 4 unit tests.
  Not yet clicked through in a real browser against Supabase.
- Migration `20261126001200_printed_sales.sql` applied to TICkLO (2026-11-26) and checked; the 50
  printed tickets already there are now "in stock".

## Change 2026-11-27: easy access to the Sell screen + gate sales (D-042)
- Header "Sell" + menu item, seller banner (home, My tickets), post-login landing on the Sell
  screen, camera auto-start, WhatsApp link + QR per seller, home-screen shortcut, gate-sale switch
  in the scanner. 1 DB test (gate sale), 1 unit test (WhatsApp link). Not clicked through in a
  real browser yet.
- Migration `20261126001300_gate_sales.sql` applied to TICkLO (2026-11-27) and checked.

## Change 2026-11-27: ambassadors, referral links, promo codes, rewards (D-043)
Event dashboard → **Ambassadors** tab; ambassadors use **Sell → My link & rank**.
- AMB-01 Ambassadors are the event's sellers (one person = one code for online + paper). Program
  settings per event: reward, buyer discount, credit rule, leaderboard, applications, milestones.
- AMB-02 Every seller gets a code from their first name (`ALI`, `ALI2`); organizer can change it.
- AMB-03 Share link `/e/<society>/<event>?ref=ALI`: "Ali invited you · Rs 100 off" banner, link
  opens counted (once per browser per day, IP-limited).
- AMB-04 Link remembered 7 days (cookie per event); a typed code wins; stored on the order for
  good. Closed ambassadors get nothing new.
- AMB-05 Ambassador screen `/sell/<event>/promote`: code, WhatsApp share (ready Roman Urdu
  message), copy, native share, downloadable QR, rank, tickets, link opens, live refresh with a
  cheer on new tickets. Events without paper tickets open straight on this screen.
- AMB-06 Rewards: none / Rs per ticket / % of money brought, up to 10 milestones with progress
  bar, "Reward given" entries (money or a gift note), earned / given / due.
- AMB-07 Discounts: ambassador discount + promo codes (Rs off each ticket or %, max uses, dates,
  ticket types, minimum tickets for group deals). One discount per order – the bigger one. Code
  box with live preview in the booking widget; discount shown on checkout, status, payment
  review, admin order page, report + CSV.
- AMB-08 Organizer tab: tiles, ranked ambassador cards (link, code, clicks, online + paper,
  counted, money, reward, due, milestones, WhatsApp "here is your link"), promo codes, rewards
  given, CSV export; report section "Ambassadors & promo codes".
- AMB-09 Credit when approved (paper: when sold) or – option – only when scanned at the gate.
- AMB-10 Leaderboard: top 10 as "First L." + own rank; organizer can hide it.
- AMB-11 Applications: "Become an ambassador" on the event page → organizer accepts/declines
  (sees name, phone, university, message and record at other events).
- AMB-12 No self-referral (same account or same phone), "N orders from one phone" warning,
  rate-limited code checks, used promo codes can only be turned off.
- AMB-13 `/me/ambassador`: all my events, totals, "#1" count; menu link "My ambassador page".
- AMB-14 TickLO campus ambassadors: admin → Ambassadors (add by email, code, campus, on/off,
  societies brought / approved / events live / paid tickets); code on the society register form
  or later in Society profile (owner, first 30 days).
- Tests: 12 DB tests (codes, links, own code, preview + clicks, discounts, max uses, 100 % off,
  credit approved vs gate, rewards, payouts, same-phone flag, settings, applications, own view,
  campus ambassadors) and 8 unit tests (discount maths, labels, milestones, share text).
  `npm run check` passes (typecheck, lint, 57 unit tests, production build); 86 DB tests pass.
- Migration `20261127001400_ambassadors.sql` applied to TICkLO (2026-11-27) in one transaction
  (D-034 method, recorded in the migration history) and checked: 6 new tables with RLS, new
  `create_order` (only one version), grants as intended, existing orders untouched; advisors show
  only the expected "can execute" warnings (3 new public ones are on purpose: link preview,
  click count, event ambassador info).
- **Not yet clicked through in a real browser.** Hostinger still runs the old web build – it
  keeps working; deploy the new build to switch the feature on.

## Change 2026-11-27: festivals – sessions, session tickets, competitions (D-044)
Event dashboard → **Schedule** tab; managers use **/manage**; buyers see the schedule on the event page.
- FES-01 Sessions per event (kind, time inside the event, venue, seats, description, "included in
  passes"); Schedule tab grouped by day; duplicate event copies the schedule.
- FES-02 Ticket access: pass or chosen sessions ("Opens" on Edit & tickets); after sales access
  can only grow.
- FES-03 Session seats shared by every ticket that opens the session (online + printed);
  availability shows the smaller limit; print batches respect seats.
- FES-04 Event page schedule: day tabs, kind filter, seats left / sold out, "Included in passes",
  calendar link per session; booking widget shows what each ticket opens and warns about clashes.
- FES-05 Competition entry types are hidden from the ticket list and the print wizard.
- FES-06 Session scanning: once per ticket per session, "Not for this session", main entry kept
  separate (`entry_at`); festival tickets keep their QR and list sessions with ✓ times.
- FES-07 Scanner picks main entry or a session; scanners can be limited to sessions; manual list
  and live count per session. Session scans go through a server action (no Edge Function change).
- FES-08 Session form: competition settings (team size, fee per team/member, max teams,
  registration close, shortlisting).
- FES-09 Up to 10 questions per session (short/long text, number, choice, yes/no), asked when
  booking a session ticket or registering a team; answers on the session page and CSV.
- FES-10 Team registration page (members with roll no/university/phone, questions, code); pays
  at once (60-minute hold) or applies; per-member tickets named after each member.
- FES-11 Shortlisting: accept/decline with reason (team gets an email), then "Pay now" in My
  tickets → My competitions; withdraw; places held only by paid/in-review/on-hold teams.
- FES-12 Session managers (any team member): `/manage` and `/manage/<session>` with attendees,
  answers, check-in, teams, CSV; menu "My sessions".
- FES-13 Results (1st/2nd/3rd or own labels, linked to teams) published on the event page.
- FES-14 Per-session numbers on the event overview and the report; payment review shows team
  entries.
- FES-15 (D-045) "What kind of event is this?" first on New event (single / festival /
  competition) → next step, setup checklist, format-aware labels; ticket form asks what the
  ticket opens. Migration `…001600_event_format` applied to TICkLO. 1 DB test.
- Not built (owner said skip): certificates.
- Tests: 11 DB tests (sessions + dates, seats across types/printed, questions, direct entry refused,
  access lock, session scanning + main entry, scanner limits + managers, free team, per-member
  team, shortlisting/pay/decline/withdraw, results, duplicate) and 5 unit tests (days in PKT,
  clashes, answers, labels, scan wording). `npm run check` passes (62 unit tests, build);
  97 DB tests pass.
- Migration `20261127001500_festival_sessions.sql` applied to TICkLO (2026-11-27) in one transaction
  (D-034 method, recorded in the migration history) and checked: 5 new tables with RLS, one
  `create_order` (8 arguments), `wrong_session` scan result, `entry_at` filled for the 25 tickets
  already checked in, the 2 existing ticket types are passes, the live event's availability
  unchanged (443 / 199), orders and tickets untouched. Advisors: only the expected "can execute"
  warnings (1 new public one on purpose: `event_schedule`).
- **Not clicked through in a real browser yet.** Hostinger still runs the old build – it keeps
  working; deploy the new build to switch festivals on.

## Change 2026-12-02: native app built to the Stitch designs, Phase A and B (D-111)
- Design system from `design/phase-a-b/.../ticklo_design_system.md` in `app/lib/core/theme` and shared
  widgets in `app/lib/core/widgets`. Every student and event-day screen of the 73 Stitch screens is built
  (list in D-111), plus festival booking and team registration in the app.
- Website: shared `lib/teams.ts`, `lib/sell.ts`, `lib/manage.ts` and new `/api/app/teams`, `/sell`,
  `/manage/*`, `/contact` routes. Web typecheck, lint, 191 unit tests and the production build pass.
- App: `flutter analyze` clean, 121 tests pass (new: festival cart, team form).
- **Needs from Abubakar:** deploy the website (no migration) so team registration, desk selling, session
  manager decisions/results and Contact us work from the app; then click through on a phone.

## Change 2026-12-02: native app redesign brief for Google Stitch / Figma (D-110)
- `design/DESIGN.md` (design system "TickLO Daylight" in Stitch's DESIGN.md format) and
  `design/stitch-prompts.md` (Prompt 0 brief + 23 batch prompts, 134 screens, every website and app
  feature, light mode). No code change.
- Next (owner): run the prompts in Stitch, pick the look from the 5 hero screens, then the batches.
  The chosen design later replaces the Flutter theme in `app/lib/core/theme/`.

## Change 2026-12-01: Flutter app started (D-100)
- New `app/` folder: Flutter app for Android and iOS on the same Supabase project. See `app/README.md`.
- Done: events list with search, event page with ticket types (booking opens the website), login
  and signup with the website's rules, account tab, My tickets placeholder, brand theme (light and
  dark), app icon and name.
- Checks: `flutter analyze` clean, 19 unit tests pass, iOS simulator build passes. The Android
  build could not run: the Mac's disk was full (148 MB free).
- Structure (D-101): feature-first folders (`core/` + `features/<feature>/data|domain|presentation`),
  package imports, stricter lints, tests mirror `lib/`, VS Code launch config. See `app/README.md`.
- Security (D-102): login session in Keychain / Keystore, unsafe settings refused, Android backups
  off, INTERNET permission for release, release signing via key.properties, R8. `app/SECURITY.md`
  has the rules and a checklist per feature. 29 unit tests, iOS simulator build passes. The Android
  build (manifest, signing, R8 changes) is not yet verified: the disk filled up again during the build.
- My tickets (D-103): bookings in progress, upcoming and past tickets, ticket screen with QR, all
  saved on the phone (works offline), full brightness for the QR, live "Used at…", festival tickets
  keep their QR. 50 unit tests.
- Gate scanner (D-104), online only: Event day, door picker, camera scanner with full-screen
  result, sound, live count, Just let in + Undo, gate sale, Find by name. New Edge Function
  `scan-session` for festival sessions. 71 unit tests, `flutter analyze` clean. Not yet built with
  the new camera / sound / wakelock plugins: the iOS build stopped because the disk was full.
- Booking (D-105): book tickets with the ticket form and codes, pay (accounts, reference code, hold
  timer), upload screenshot and student card, cancel, order status. Website: new `/api/app/*` routes
  and shared `lib/booking.ts` (web typecheck, lint, 191 tests and the production build pass). App:
  109 unit tests, analyzer clean. Native build with `image_picker` not verified (disk space).
- Store prep (D-106): in-app account deletion, portrait only, iPhone only, iOS privacy manifest and
  encryption flag, store kit in `app/store/` (listing, privacy answers, review notes, screenshots,
  release steps), upload key script. Android release build verified (62.5 MB .aab, minimal
  permissions, targetSdk 36); iOS release build waits for the Apple team in Xcode.
- Google and Apple login in the app (D-107): Google by Supabase OAuth in the browser (both phones),
  Apple native on iPhone with a nonce, browser on Android. 111 unit tests.
- Next: first store builds, then festival booking in the app with offline check-in, then booking in the app
  (needs payment proof upload and booking emails reachable from the app, D-100).

## Change 2026-12-01: modern organizer app shell (D-097)
- The society dashboard is its own app: no website header or footer, full-height light sidebar,
  white page with flat cards. `/org` and `/org/new` keep the website header.
- Sidebar: society switcher, search (Ctrl K), society pages, Your events with poster thumbnails and
  status dots, the open event's 4 groups, WhatsApp help, account menu (profile, tickets, log out),
  Collapse to an icon rail (remembered in a cookie).
- Top bar with breadcrumbs (desktop); society switcher, search and account on phones. Search box
  jumps to pages, events and actions.
- Dashboard: greeting and an At a glance bento (money collected, tickets sold, payments to check,
  live events, drafts). Bottom bar pill slides to the open tab.
- No migration. Unit tests in `tests/unit/org-nav.test.ts` (17 in total). Typecheck, lint, all 187
  unit tests and the production build pass. Seen in Chromium with sample data at 1440 px and 390 px;
  not yet with a real organizer login.

## Change 2026-12-01: easier organizer dashboard (D-096)
- **Desktop:** left sidebar (society, its pages, Your events with the open event's 4 groups, New
  event, WhatsApp help). **Phones:** bottom bar (society pages, or the event's 4 groups inside an
  event) and a Switch event menu. Both tab rows are gone.
- Event pages grouped: **Overview, Setup** (Details, Schedule, Tickets), **Sales** (Payments,
  Attendees, Paper tickets, Ambassadors), **Report** (Report, History). Sub-tabs with one line
  explaining each page. Same URLs as before.
- Red badges for payments to check (Events, each event, Sales, Payments).
- **Overview by stage:** one "next step" card on top (setup step, send for approval, waiting for
  TickLO, payments to check, share, event day, report, cancelled).
- **Society dashboard:** to-do list, events split into Live and upcoming / Drafts / Past and
  cancelled, "How TickLO works" until the first event goes live.
- Simple English: Live (was Published), Paper tickets, Send for approval, "Who can find this
  event?"; on-screen requirement IDs removed. No Urdu toggle (owner).
- No migration. Unit tests `tests/unit/org-nav.test.ts` (13). Typecheck, lint, all 183 unit tests
  and the production build pass. **Not yet looked at in a real browser** (needs an organizer login).

## Change 2026-11-29: team roles, owner hand-over, undo at the gate (D-093)
- **Hand over the society:** Team page → pick a Member → type the society name → they get an email
  and a banner on the dashboard → Accept → they are the owner, the old owner is a Member. Ends after
  7 days; cancel any time.
- **Leave:** Members (Team page) and gate volunteers (Profile → Your society teams) can leave. The
  owner hands over first.
- **Members** now see the Team tab and can invite (and revoke) gate volunteers. Only the owner adds
  Members, changes payment accounts, hands over and **cancels a published event** (Members could
  before).
- **Gate:** "Just let in on this phone" with **Undo**: gate volunteers 2 minutes for their own
  scans, organizers any time (also in Find by name and Attendees). Find by name shows phone ···1234
  and the university.
- Migration `20261129000100_team_roles.sql` applied to TickLO Production on 2026-11-29 (`supabase db
  push`, with the pending D-089 migration before it). DB tests:
  `tests/db/team-roles.test.ts` (12). All 176 DB tests, 163 unit tests, lint, typecheck and the
  production build pass.

## Change 2026-11-29: basic SEO (D-092)
- Every public page has a title ("About us | TickLO"), a meta description, a canonical link, Open
  Graph and Twitter tags (`lib/seo.ts` `pageMetadata`). Home: "TickLO | University Event Tickets in
  Pakistan". Event pages: "<event> Tickets" (competitions: "Registration") with date, venue, society
  and university in the description. Society pages: name, university and their about text.
- `robots.txt` (`app/robots.ts`): public pages allowed; dashboards, checkout, scanner, sell, invites,
  auth, API and team registration forms blocked; a localhost build blocks everything.
- `sitemap.xml` (`app/sitemap.ts`, built per request): static pages, approved societies, public
  events (upcoming and the last year) and listed session pages of upcoming public events.
- Structured data: Organization + WebSite with a search box (opens Events) on every page; schema.org
  Event on public event pages (date, place, organizer, poster, price range in PKR, availability).
- Private areas (organizer, My tickets, checkout, scanner, sell, event day, invites, login, password
  pages) are marked noindex.
- Optional `GOOGLE_SITE_VERIFICATION` env var adds the Search Console verification tag.
- Checked on a local production build: titles, descriptions, canonical, OG tags, robots.txt,
  sitemap.xml and the Event JSON-LD. Unit tests: `tests/unit/seo.test.ts`. No migration.

## Change 2026-11-29: Share event button for organizers (D-091)
- Event dashboard header (every tab) and the Overview "Share" card: **Share event**. Live events open
  the share box; events waiting for approval show it greyed out; cancelled or finished events hide it.
- Share box: the link with Copy; **Share on WhatsApp** (link + ready English message, title in bold);
  **More apps** (phone share sheet, shown only where the browser has it); **Facebook** and
  **LinkedIn** (they only take the link, so the message is copied for the post first).
- The message changes with the tickets: "Tickets from Rs 500" / "Tickets Rs 500", free, sold out
  (join the waitlist), sale not started yet, or competition registration open.
- QR code with the TickLO mark in the middle (error correction H): PNG 1024 px, SVG for print, and
  **Full screen** for a stall or desk. Drawn in the browser, no server work. Checked with the macOS
  QR detector at 1024, 300 and 150 px for short and long links.
- Festivals and competitions: "What to share" picks the whole event or one session (session page,
  its own message and QR).
- Unit tests: `tests/unit/share.test.ts`. No migration.

## Change 2026-11-28: emails to TickLO admins (D-088)
- Instant emails to every admin for: new or resubmitted society, event sent for review (subject
  warns when it starts within 3 days), possible duplicate payment, new dispute, a buyer with 3
  rejected payments (once). One button each, straight to the right admin page.
- Morning digest at 9:00 PKT with everything waiting (red after 24 h), disputes, duplicates,
  deletion requests, failed emails, events today / tomorrow and yesterday's numbers. Skipped on
  quiet days; once per day.
- Typecheck, lint, unit tests (new `admin-digest.test.ts`) and build pass; both templates rendered
  with sample data. **Not tried against the live database** (no local database). No migration.

## Change 2026-11-28: festival tickets set up next to their session (D-087)
- Session form (workshop / night / talk) asks **"How do people get in?"**: festival pass holders
  and/or **its own ticket** with price, how many and early bird. Saved together with the session,
  also listed on the tickets tab. Several prices or shared tickets are shown with a link instead.
- A new session nobody can get into gets a follow-up: sell a ticket / let pass holders in / create a
  pass / later. Schedule cards show a **Way in** row with **Add a ticket** / **Edit ticket**.
- Tickets tab for festivals is **Passes & tickets**, grouped (passes, tickets for one event, entry,
  competition entries); "Add" asks *pass* or *ticket for one event* first. Event details moved to a
  new **Details** tab. Setup checklist counts sessions with no way in.
- Typecheck, lint, unit tests (new `ticket-groups.test.ts`, 134 total) and build pass. **Not
  clicked through in a logged-in browser yet** (no local database; `.env.local` points at the live
  project). No migration; needs the next Hostinger deploy.

## Change 2026-11-28: Event day, gate vs desk made obvious (D-086)
- One **Event day** link (header, menu, footer, app shortcut) instead of "Scan" and "Sell". It
  shows each event with two big cards: **At the gate** (green, let people in) and **At the desk**
  (amber, sell paper tickets); one job only opens it straight away; the last job is marked.
- Gate screen has a green "ENTRY" band, desk screen an amber "SELLING" band, matching camera frames,
  and a sale now shows amber ("Give the ticket. Entry is at the gate."). Plain words everywhere,
  "Scanner" role shown as "Gate volunteer".
- Organizer event overview: **Event day card** with gate and desk links, QR codes, WhatsApp
  message and a **printable one-page guide** per job. First-time 3-step guide on both screens.
- Session page button opens the scanner at that session's door only for people who may scan it.
- Typecheck, lint, unit tests (new `event-day.test.ts`) and build pass. **Not clicked through in a
  logged-in browser yet.** No migration; needs the next Hostinger deploy.

## Change 2026-11-28: mobile menu opens at once (D-085)
- The phone menu's rows no longer come in one by one (last row used to finish ~0.6 s after the
  tap); they show with the panel. The menu button also works while the header is still loading
  (public links and placeholders first, the rest fills in without closing the menu).
- Checked in headless Chrome (390 px): all rows visible 20 to 50 ms after tapping; tapping a link
  closes the menu. Typecheck, lint, unit tests and build pass. Needs the next Hostinger deploy.

## Change 2026-11-28: admins can do everything (D-084)
- **Societies tab:** search and filter (approved, pending, suspended, rejected, deleted). Society
  page: edit name / link / university / type, **Suspend** (reason, optional "also cancel upcoming
  events"), **Lift suspension**, **Delete** (type the name; for good when nothing was sold,
  otherwise hidden with records kept and **Bring back** later), team, events with controls,
  payment accounts on / off, history. "Open dashboard as owner" opens any society's dashboard
  with full owner rights.
- **Events tab:** every event (upcoming, paused, waiting, drafts, past, cancelled, all) with Pause /
  Resume sales, Unpublish, Cancel, Delete (the last two only when nobody booked).
- **Orders:** Approve / Reject payment, Send tickets again, Edit buyer, Mark refunded, Cancel one
  ticket. **Users:** Edit profile (incl. login email), Send password reset, Sign out everywhere,
  Delete account (type DELETE), their orders listed. **Settings tab:** announcement banner.
  **Logs → Emails:** Send again for failed ticket / payment / team emails.
- A suspended or deleted society cannot sell or change anything; tickets already sold keep
  working. Owners are emailed on suspend, restore and delete.
- Migration `20261128000700_admin_full_control.sql` (new columns, `site_settings`, guards, 15 admin
  functions, `org_role_of` / visibility policy changes). **Applied to TickLO Production
  (2026-11-28, D-034 method, one transaction, recorded in the migration history)**, followed by
  `20261128000800_admin_helpers_private.sql`: Supabase's default privileges had given signed-in
  users EXECUTE on four internal helpers (one of them returns a society owner's email), now
  revoked. Checked live: 15 admin functions, 11 guard triggers, 6 new columns, the settings row;
  visitors see the same 2 societies and 1 event as before; the admin is owner of every society;
  visitors cannot call admin functions and signed-in users cannot call the helpers.
- DB tests: new `admin-full-control.test.ts` (16 tests), all 161 pass. Unit tests 125 pass.
  Typecheck, lint and build pass. The new screens were not clicked through in a browser (the
  local setup has no API in front of the test database, and the live database does not have
  the migration yet).
- Test (after the migration and deploy): Admin → Societies → open a test society → Suspend with
  "Test" → the owner gets an email, its event page is gone for visitors, booking as another user
  says "This society is suspended" → Lift suspension → booking works. Admin → Events → Pause
  sales → event page says "Ticket sales are paused" → Resume. Admin → Settings → banner text →
  Show → every page shows it.

## Change 2026-11-28: easier printed tickets for festivals (D-079 to D-083)
- **Right details on the paper (D-079):** a printed session ticket shows the session (QAWWALI
  NIGHT, its date, time, venue and poster) with "AUREX 2.0 PRESENTS" above it; passes show the
  festival with "FESTIVAL PASS" and its dates ("From 9:00 PM"); entry tickets "ENTRY TICKET".
  Single and competition events print as before. Re-downloading an older festival batch also
  prints the session's details (QR codes unchanged).
- **Wizard in four steps (D-080, D-082):** 1. Ticket (cards grouped like the festival page, with
  what each prints) → 2. Design → 3. Text & look ("What the ticket says": retype the headline,
  top line, date, time, place; then the optional editor) → 4. How many (one number, quick picks,
  a plain summary; prefix and batch name under More options).
- **Suggested designs (D-081):** Concert / night and Other sessions ask "What kind of night?" /
  "What kind of event?" (guessed from the name). Step 2 shows that category's six designs first.
- **Printed tickets page (D-083):** tickets grouped by what they print, "Can still print or sell",
  unnamed batches called after their headline.
- Migration `20261128000600_session_style.sql` (column `event_sessions.style`, function
  `set_session_style`). Applied to TICkLO (2026-11-28, D-034 method, one transaction, recorded
  in the migration history) and checked: column + check constraint + function exist, logged-in
  users can call it, visitors cannot.
- Unit tests: 2 new files (23 tests), 125 pass. DB tests: 2 new, registration-fixes 24 pass.
  Typecheck, lint and build pass. The wizard was checked in headless Chrome with sample festival
  data (desktop and phone), and the 96 templates with festival and normal values.
- Test (after the migration): festival → Schedule → edit "Qawwali Night" (Concert / night) → "What
  kind of night?" shows Qawwali → Edit & tickets → a ticket that opens only Qawwali Night →
  Printed tickets → New → pick the Qawwali Night card → "Designs for Qawwali" → Use → change the
  big name → Next → 4 → Create → Download PDF: QAWWALI NIGHT (or your name), 2 Dec, 8:00 PM,
  Main Lawn, "AUREX 2.0 PRESENTS".

## Change 2026-11-28: decision history for students (D-078)
- **My history** (`/me/history`, user menu + My tickets): payments, payment reports, team
  registrations and ambassador applications with who / when / reason. Deciders are shown as the
  society or "TickLO team". Order status page shows all decisions on that order.
- Migration `20261128000500_my_decision_history.sql` (function `my_decision_history`). Applied to
  TICkLO (2026-11-28, D-034 method, recorded in the migration history) and checked: logged-in
  users can call it, visitors cannot, and a call without a login gets "Please log in.".
- Unit tests: 1 new, 102 pass. DB tests: 2 new, 143 pass. Typecheck, lint and build pass.
- Test: book a paid ticket → organizer rejects with a reason → My history shows "Payment not
  approved" by the society with the reason → upload again → approve → order status page shows
  "Decisions on this order".

## Change 2026-11-28: decision history for organizers (D-077)
- **Society dashboard → History** and **event → History**: society review, event reviews,
  payments, team registrations and ambassador applications with who / when / reason. TickLO admins
  are shown as "TickLO team". Owners and members only.
- Migration `20261128000400_org_decision_history.sql` (function `org_decision_history`).
  Applied to TICkLO (2026-11-28, D-034 method, recorded in the migration history) and checked:
  logged-in users can call it, visitors cannot, and a caller who is not in the society gets
  "Only this society's organizers can see its history.".
- Unit tests: 1 new, 101 pass. DB tests: 2 new, 141 pass. Typecheck, lint and build pass.
- Test: as owner, Society dashboard → History shows "Registered" and TickLO's decision; reject a
  payment with a reason in an event → event → History shows it with the reason and your name.

## Change 2026-11-28: decision history for admins (D-076)
- **Admin → Decisions** lists every approve / reject (societies, events, payments, teams,
  ambassadors, universities, disputes, users) with who, when and the reason; filters by type and
  result, search, pages. Approvals shows the earlier history of a resubmitted society or event.
- Migration `20261128000300_decision_history.sql`: audit log append-only (no edit / delete /
  truncate), society registered / resubmitted and event sent-for-review recorded, deleted
  university keeps its name. Applied to TICkLO (2026-11-28, D-034 method, recorded in the
  migration history) and checked: all 6 triggers exist, and an edit to the log is refused with
  "The audit log is a permanent record and cannot be changed.".
- Unit tests: 4 new, 100 pass. DB tests: 5 new, 139 pass. Typecheck, lint and build pass.
- Test: Admin → Approvals → reject a society with a reason → Decisions shows it as Rejected with
  the reason → owner resubmits → Approvals shows the "History" box → approve → Decisions → filter
  Societies shows Registered, Rejected, Resubmitted, Approved.

## Change 2026-11-28: no full-page error screen after sending a form (D-074)
- Every form shows a toast instead of the "Something went wrong" page when a server action
  cannot run (no internet, server error or timeout, new version deployed). Registration and
  booking emails go out after the response.
- The same person twice in a team is also caught by roll number (same university) and by
  identical details, with "Member 2 has the same … as member 1." in the browser, server and DB.
- Migration `20261128000200_team_repeat_members.sql` applied to TICkLO (2026-11-28, D-034 method,
  recorded in the migration history) and checked: a team with the same mobile twice is refused
  with "Member 2 has the same mobile number as member 1.". Unit tests: 2 new, 96 pass. DB tests: 1 new, 134 pass.
- How to test: register a team with member 2 a copy of member 1: the fields are marked "Same
  mobile number as member 1" and nothing is sent. Turn off Wi-Fi and press Register: a toast says
  there is no internet and the form stays filled.

## Change 2026-11-28: strict validation on every form (D-073)
- Mobile numbers are Pakistani mobiles only (+92 and 10 digits); emails must be name@domain.tld;
  links need http(s) and a real domain (https:// is added when left out); names take letters
  only; new passwords need a letter and a number. Same rules in the browser, server actions and,
  for form answers, the database.
- Competition registrations: the same person cannot be listed twice, team names checked,
  checkbox / yes-no / date / file answers checked like the database does.
- Migration `20261128000100_strict_form_formats.sql` applied to TICkLO (2026-11-28, D-034 method;
  checked live: a `+44…` number is refused, `+92300…` accepted). Unit tests: 9 new, 94 pass. DB tests: 133 pass.
- How to test: register for a competition with `+44…`, `ali@gmail`, `abc` in a link field or the
  same number twice: each is refused with a message under the field.

## Change 2026-11-28: app cron jobs run by Supabase (D-075)
- Supabase pg_cron + pg_net call `/api/cron/waitlist` (every 5 min) and `/api/cron/reminders`
  (every 15 min) with the secret from Vault; set up on TICkLO and tested (200). No Hostinger cron
  jobs needed. Setup script: `supabase/ops/app-cron.sql`.

## Change 2026-11-28: early-bird prices (D-072)
- Early-bird price until a date for any ticket and competition fee; charged by the database;
  shown with the normal price struck through.
- Migration `20261127002800_early_bird.sql` applied to TICkLO (2026-11-28, D-034 method). DB tests: 2 new, 133 pass.

## Change 2026-11-27: waitlist in line order (D-071)
- Join the waitlist of sold-out tickets / full competitions; the next person in line gets a
  2-hour held offer by email, then the next. My tickets lists waitlists; organizers see counts.
- Migration `20261127002700_waitlist.sql` applied to TICkLO (2026-11-28, D-034 method). DB tests: 2 new, 131 pass.

## Change 2026-11-27: festival sidebar, session pages, sessions on Events (D-070)
- Festival sidebar in parts (passes / one-event tickets / entry, From price, Compete), phone
  bottom bar, session pages with their own share preview, Events page type filters and
  "Inside festivals" cards (organizer switch per session), organizer warnings.
- Migration `20261127002600_session_pages.sql` applied to TICkLO (2026-11-27, D-034 method;
  Aurex sessions got `sufi-night` and `web-development-competition`, both listed). DB test: 1 new,
  129 pass.

## Change 2026-11-27: form builder for every session and event ticket (D-069)
- Workshops, concerts, talks, qawwali nights and single / competition events have a ticket form
  (builder in ticket mode; default asks nothing). Session tickets ask their session's form,
  passes only built-in details. Replaces the D-064/D-065 selects and session questions (older
  settings carried over). Locked once tickets are booked. Managers / CSV show answers by label.
- Migration `20261127002500_ticket_forms.sql` applied to TICkLO (2026-11-27, D-034 method,
  recorded in the migration history). DB tests: 2 new, 128 pass; unit tests: 3 new, 85 pass.

## Change 2026-11-27: registration form builder (D-068)
- Competitions have a Google-Form-like registration form: built-in member details + organizer
  fields (11 types incl. file upload and conditions), per participant and per team, templates,
  copy from another competition, preview, locked rules once people registered. Register form,
  "Change members", manager page and CSV follow it.
- Migration `20261127002400_registration_forms.sql` applied to TICkLO (2026-11-27, D-034 method,
  recorded in the migration history; private `registration-files` bucket created). DB tests: 2 new, 126 pass; unit tests: 5 new, 82 pass.

## Change 2026-11-27: session posters (D-066)
- Every session needs a poster / banner (required for new sessions and older ones without one);
  shown on the public schedule, the register page and the organizer schedule ("Poster missing").
- Migration `20261127002300_session_posters.sql` applied to TICkLO (2026-11-27, D-034 method,
  recorded in the migration history). DB test: 1 new, 124 pass.

## Change 2026-11-27: festival sessions ask ticket-holder details (D-065)
- Festival event form no longer shows "Details on each ticket"; each non-competition session
  sets name / university (off / optional / required). A ticket asks what its strictest session
  asks (passes: the sessions in passes). Single and competition events keep the event setting.
- Migration `20261127002200_session_ticket_details.sql` applied to TICkLO (2026-11-27, D-034
  method, recorded in the migration history; no festivals existed yet). DB test: 1 new, 123 pass.

## Change 2026-11-27: registration fixes across all formats (D-063, D-064)
- Competitions ask Individuals or Teams (min/max members); organizers choose required member
  details (mobile, email, roll no, university; new competitions: mobile + university).
- Every team member gets their own ticket (also with a per-team fee) and, with an email, their
  own QR by email. Individuals: no team name, same names allowed. Nobody in two teams.
- Shortlisting: accepting holds the place 48 hours to pay; no accepting past the places.
  Accepted teams pay with a promo/ambassador code from My tickets.
- Leads change members until the competition starts (count fixed after paying, ticket names
  follow); "registering but not taking part"; lead's own name/phone asked when missing.
- Festivals: tickets sell until their session starts (passes: last pass session).
- Event form: name / university of the person on each ticket (off / optional / required);
  session questions per ticket. Schedule: "Get ticket", consistent Register/Apply/Full/Closed;
  competition events show a Register card in the sidebar. Checkout: cancel an unpaid booking.
- A festival needs a session and a competition event a competition before review.
- Migration `20261127002100_registration_fixes.sql` applied to TICkLO (2026-11-27, D-034 method,
  recorded in the migration history; no registrations or sessions existed yet). The live
  build keeps working after it (new parameters are optional; per-team entries simply get one
  ticket per member from then on). DB tests: 10 new (`registration-fixes.test.ts`), 122 pass.
- Not built: waitlist ("notify me when a place opens") and winner certificates / results emails.

## Change 2026-11-27: festivals without capacity (D-062)
- Migration `20261127002000_festival_capacity.sql` applied to TICkLO (2026-11-27, D-034 method,
  recorded in the migration history). There were no festival events yet, so no rows changed.

## Change 2026-11-27: register society form (D-059, D-060)
- LinkedIn link required (Facebook removed), logo required, stricter link/name checks,
  university suggestions under "Other", no repeated city in university lists.
- Society head (president / chairperson / lead): "I am the head" (name + email from the
  account, locked; phone editable) or "Someone else" (all three typed). All required. Stored
  in `organization_heads` (admins + society owners only). Shown on Admin → Approvals.
- Owners change or add the society head in Settings (D-061). Migration
  `20261127001900_org_head_edit.sql` applied to TICkLO (2026-11-27, D-034 method; only adds a function, the live
  build is not affected). DB tests: 3 more, 112 pass.
- Migration `20261127001800_org_heads.sql` applied to TICkLO (2026-11-27) in one transaction
  (D-034 method, recorded in the migration history) and checked: RLS on, read policy only,
  anon has no access, no direct insert. The live build keeps working (head params default to null). DB tests: 5 new (`org-heads.test.ts`), 109 pass.

## Change 2026-11-27: "Other" university with admin review (D-057)
- Profile and society forms: "Other – my university is not listed" → name + city. Saved as a
  pending university (hidden publicly), reused when the name already exists or someone else
  asked for the same one.
- Admin → Universities: "New university requests" with Check & approve / Merge / Reject; tab
  shows the open count. Once approved the name shows everywhere (event cards, filters, society
  pages, profile).
- Migration `20261127001700_university_requests.sql` applied to TICkLO (2026-11-27) in one
  transaction (D-034 method, recorded in the migration history) and checked: 15 universities
  `approved`, 4 new functions, new read policy, anon cannot call `request_university`.
- Tests: 6 DB tests (`universities.test.ts`: visibility, reuse, validation + cap, approve,
  merge) and unit checks for the schema. `npm run check` passes; 104 DB tests pass.

## Left to do / known gaps
1. Click-through in a real browser (forms, uploads, camera) – the server side and pages are
   verified, the interactive UI has not been driven by a browser yet.
2. Visual check on real phones (Android Chrome, iPhone Safari) at 360 px, especially the
   camera scanner and the live QR page.
3. Privacy policy and terms are written (D-090) but not reviewed by a lawyer.
4. Open questions from the doc are still open: pilot society/date, review time limit for
   organizers. (Screenshot retention: 90 days, D-090.)

## How to test

### Automated
- **DB tests (no Docker needed):** a local Postgres 15+ must be running.
  `cd web && npm run test:db` – recreates the `ticklo_test` database from
  `supabase/tests/local_stub.sql` + all migrations + seed, then runs `web/tests/db` (98 tests).
- **Unit tests:** `cd web && npm test` (62 tests).
- **All checks:** `cd web && npm run check` (typecheck + lint + unit tests + build).
- **Edge Functions type-check:** `npx deno@2.9.6 check supabase/functions/*/index.ts`.

### Smoke test already done (production build, placeholder Supabase URL)
`next start` + curl on 29 routes: all public pages return 200 (home, events, login, signup,
reset, privacy, terms, offline, manifest, service worker, icons, health); every protected
route (`/me/*`, `/checkout/*`, `/org/*`, `/scan`, `/admin/*`, `/invite/*`) redirects to
`/login?next=<page>`; `/api/cron/*` returns 401 without the secret; event/society pages fall
back to 404 when the database is unreachable; React Email renders inside server code.

### Manual – acceptance criteria walkthrough (staging with `seed.sql`)
> 2026-11-26: the TICkLO project was wiped on request – all seed users, societies, events and
> orders deleted; only Abubakar's admin account and the 15 universities remain. The seed
> accounts below and `npm run smoke:remote` no longer work there unless `seed.sql` is loaded again.
Password for all seed accounts: `TickLO@12345`. Set up per README sections 2–3 first.

| # | Acceptance criterion | How to check |
|---|---|---|
| 1 | Signup with any email, login from an event page returns there | Log out → open `/e/lums-music-society/winter-gala-2026` → "Log in to book" → sign up with a Gmail address → confirm email → you land back on the event page |
| 2 | Society registers, admin approves, owner adds accounts, invites member | As student: `/org/new` → as `admin@`: `/admin/approvals` approve → as owner: Payment accounts → add; Team → invite an email |
| 3 | Event with free + paid types, admin approves, share link opens | Owner: New event → add "Free" (0) and "Paid" types → select account → Submit → admin approves → open the share link logged out |
| 4 | Paid booking → accounts + reference → upload → approve → My tickets + email; free ticket instant | `student@` books VIP → checkout shows amount/ref/accounts → upload any screenshot + TID → `organizer@` → event → Payments → Approve → student sees ticket; book "General (Free)" → tickets immediately |
| 5 | No screenshot in 60 min → expired + stock back; rejected → new screenshot | Book, wait 60 min (or in SQL: `update orders set hold_expires_at = now() where ref_code='TL-…'`) → page shows expired, availability restored; reject an order → student uploads again |
| 6 | Same screenshot/TID → "Possible duplicate"; double Approve → tickets once | Two students upload the same file/TID → red banner on the second; click Approve twice quickly → one set of tickets (also covered by DB tests) |
| 7 | Scan: first green, second "Already used" | `scanner@` → `/scan` on a phone → scan the student's live QR twice |
| 8 | Screenshot of the QR after 60 s → red "Not valid here" | Take a screenshot of the QR, wait 61 s, scan it |
| 9 | Two phones scan at once → one green | Two scanners scan the same QR together (DB test proves the atomic update) |
| 10 | Dashboard check-ins update live; attendee CSV downloads | Keep the event dashboard open while scanning; Attendees → Download CSV |
| 11 | Report shows approved orders and collected amount | Event → Report (print to PDF or CSV) |
| 12 | Other society's dashboard / someone else's ticket → "Not allowed" | As `student@` open `/org/lums-music-society` and another user's `/me/tickets/<id>` |
| 13 | All pages fine at 360 px (D-056: public pages auto-checked at 320–768; logged-in pages audited in code) | Chrome DevTools device mode 360×740 – especially organizer Attendees/Report/Payments, Admin tables, ticket designer, ambassador Promote screen: page must not scroll sideways, tables scroll inside their card |
| 14 | Ambassador link + reward (D-043) | Organizer: event → Ambassadors → Add ambassador (team member) → Program: Rs 50 per ticket, Rs 100 off for buyers → Save. Copy the card's link → open it logged out as another user → banner "… invited you" → book → price is Rs 100 less per ticket → approve → card shows 1 counted, reward Rs 50; the ambassador opens Sell → My link & rank and sees rank #1 |
| 15 | Promo code | Ambassadors → New promo code `FAST20`, 20 %, min 2 tickets → book 1 ticket with the code (error) → 2 tickets (20 % off) |
| 16 | Applications | Program → tick "Take applications" → student opens the event page → Apply → organizer Accepts → student gets "My ambassador page" in the menu |
| 22 | Session ticket in the session form (D-087) | Festival → Schedule → Add session "DJ Night" (concert) → untick passes, tick "Sell a ticket", price 1500, How many 300 → Save → card shows "Way in: 🎫 DJ Night ticket · Rs 1,500 · 0 sold"; Passes & tickets lists it under "Tickets for one event". Add "Talk" with nothing ticked → follow-up dialog → "Sell a ticket" opens its form. Book one DJ ticket → Edit ticket: price locked, cannot untick |
| 21 | Kind of event first (D-045) | New event → choose 🎪 Festival → you land on Schedule with the checklist; choose 🏆 Competition → the competition form opens; choose 🎟 Single → Edit & tickets as before |
| 18 | Festival sessions (D-044) | Event → Schedule → add "AI Workshop" (workshop, 2 seats, not in passes, question "Laptop?" required) and "Qawwali" (concert, in passes) → Edit & tickets → add "Workshop" ticket → Opens → only AI Workshop. Event page shows the schedule; book 1 Workshop (answer the question) and 1 pass; try 3 workshop tickets → "Only 2 seats left" |
| 19 | Session scanning | Scanner → choose AI Workshop → scan the workshop ticket (OK), again (Already checked in), scan the pass (Not for this session) → choose Main entry → the workshop ticket still gets in once |
| 20 | Competition | Schedule → add "Speed Coding" (competition, 10 teams, 2–3 members, Rs 1,500 per team, shortlisting on) → event page → Apply → organizer: /manage/<id> → Accept → team lead: My tickets → Pay now → approve payment → ticket "Team …"; publish results → event page shows 🏆 |
| 17 | Campus ambassador | Admin → Ambassadors → add a user's email + code → register a new society with that code → admin page shows 1 society |
| 23 | Owner hand-over (D-093) | As owner: Team → Hand over the society → pick a Member → type the society name → Send. Log in as that Member: banner on the dashboard → Accept → you land on Society profile as owner; the old owner is now a Member and got an email. Try again and Decline: nothing changes |
| 24 | Member limits + leave | As a Member: Team tab shows the team, invite only offers Gate volunteer; a published event shows "Only the society owner can cancel". Profile → Your society teams → Leave → the dashboard is gone |
| 25 | Undo at the gate | As a gate volunteer scan a ticket → "Just let in on this phone" → Undo → scan the same QR again (green). Wait 2 minutes: Undo disappears. As an organizer: Find by name → a used ticket → Undo; Attendees → Undo. Find by name shows phone ···1234 |
| 26 | Move sessions and events (D-129) | Festival → Schedule → on a workshop with no bookings click the "Make it its own event" icon → confirm → you land on the new draft event's Details with the workshop's tickets on the tickets tab; the festival no longer lists it. Then on a single draft event inside the festival's dates: Details → Move into a festival → pick the festival and "Concert / night" → you land on the festival's Schedule with it as a session and its ticket as the session's own ticket; the old event is gone. Book one ticket for a session and try again → "...has to stay in the festival" |
| 27 | Move with printed tickets (D-130) | Live festival → print 5 tickets for a workshop's own ticket, add a seller, mark 2 sold, add Rs cash → Schedule → "Make it its own event" → the new event is live, its Printed sales shows the seller with the 2 sold tickets and the moved cash; the festival shows a minus entry. Scan one of the printed tickets at the new event: green. Try on a session that a sold festival pass includes: the message names the passes |

## Needs from Abubakar

- **Deploy the new web build (D-127, D-129, D-130).** Migrations `20261204000100_other_wallet.sql` and
  `20261204000200_move_sessions_events.sql` and `20261204000300_move_with_printed.sql` were applied to TickLO Production on 2026-12-04 (CLI
  `supabase db push`). The "Other wallet" account type and the "Make it its own event" / "Move into a
  festival" buttons appear once the new web build is live.
(things only you can provide – the app runs with placeholders until then)
- **Review accounts (D-109):** created on Production 2026-12-02 (`web/scripts/create-review-accounts.mjs`;
  passwords were given to the owner, not stored). Still to do: demo society + public demo event, gate
  account as scanner in it, one free ticket booked by the student account.
- **Before the Play submission (D-108):** deploy the website (privacy policy app section + new public
  `/account-deletion` page) and restart the Node.js app; check https://ticklo.bkrtechsolutions.com/account-deletion opens
  without logging in.
- **Google / Apple login in the app (D-107):** the two Supabase settings (redirect URL
  `com.bkrtechsolutions.ticklo://login-callback`, Apple client ID `com.bkrtechsolutions.ticklo`) were made by
  the owner in the dashboard on 2026-12-02; they cannot be checked from outside (Supabase checks the
  redirect only when the login finishes). Test both buttons with the new APK (Desktop/TickLO) and an iPhone.
- **Store release (D-106), see `app/store/README.md`:** (1) the Google Play Console and Apple Developer
  accounts already exist (owner, 2026-12-02); (2) free about 5 GB of disk
  (TickLO uses Gradle 9.1.0; the 5.7 GB `~/.gradle/caches/8.11.1` belongs to bo-trygt-hjemme);
  (3) run `app/scripts/create-upload-key.sh` and back up the key and password; (4) make the review
  accounts and demo event from `app/store/review-notes.md`; (5) take the screenshots.
- **Website deploy for app booking (D-105):** deploy the web build with the new `/api/app/*` routes to
  Hostinger (no migration). `SITE_URL` is set to https://ticklo.bkrtechsolutions.com (app default and
  the local `app/env.json`, 2026-12-01). Live since 2026-12-01 18:45 UTC (deployed by the owner, then the Node.js app restarted):
  all four `/api/app/*` routes answer 401 `not_authenticated` without a login; the website pages still
  load. Then on a phone: book a paid ticket, copy the reference code, upload
  a screenshot (the organizer gets the email and sees it in Payments), approve it on the website (the
  ticket must appear in My tickets), book a free ticket, cancel a booking, try a promo code.
- **App scanner test (D-104):** `scan-session` is deployed to TickLO Production (2026-12-01, v1). Test the
  app scanner on a phone at a test event: allow the camera, scan a valid ticket (green, beeps), scan
  it again (red, Already used), Undo it, scan a ticket of another event, turn off Wi-Fi and data and
  scan (must be red, never green), Find by name check-in, and a festival session door.
- **My tickets test (D-103):** the new `ticket-token` is deployed to TickLO Production (2026-12-01, v3). Test My tickets on a phone: open a
  ticket online, turn on airplane mode, open it again (QR must show); scan it at the gate with the
  ticket open online (it must flip to "Used at…"); log out (tickets must be gone).
- **Flutter app (D-100):** free disk space (the Mac had 148 MB left; `~/.gradle` alone is 14 GB and
  can be cleared with `rm -rf ~/.gradle/caches`), then run `flutter doctor --android-licenses`.
  Copy `app/env.example.json` to `app/env.json` with the Supabase URL and anon key from
  `web/.env.local` and run `flutter run --dart-define-from-file=env.json`. For the stores:
  Google Play Console ($25 once) and Apple Developer Program ($99 a year). Before the first store
  build: create the Android upload key (`app/android/key.properties.example`), keep it and its
  passwords backed up outside the repo, and turn on Play App Signing (D-102).
- **Modern app shell (D-097):** comes with the same deploy as D-096. On a laptop also try: the
  society switcher, Ctrl K search (type "pay"), Collapse and reload (it stays folded), the account
  menu's Log out, and breadcrumbs inside an event. On the phone: the top bar menus and the sliding
  pill in the bottom bar.
- **Easier dashboard (D-096):** deploy the new web build (no migration). Then log in as an organizer
  and check on a laptop (sidebar, badges, Overview next step on a draft, a live event and an ended
  one) and on your phone (bottom bar, Switch event, the bottom of the page is not hidden under the
  bar). Show it to 2 or 3 organizers and ask them to: create an event, approve a payment, send the
  gate link to a volunteer.
- **CNIC field (D-095):** migrations `20261201000100_cnic_field.sql` and
  `20261201000200_team_repeat_cnic.sql` are applied to TickLO Production (2026-12-01, `supabase db
  push`). Deploy the new web build: until then the live builder has no CNIC type. Then add a
  "CNIC" field to a competition or ticket form and try `3520212345671` (saved as
  `35202-1234567-1`), a wrong one like `35202-123456-1`, and the same CNIC for two members of one
  team (refused: "Same CNIC as member 1").
- **Team roles (D-093):** the migration is applied to TickLO Production (2026-11-29). Deploy the new
  web build: until then the live site has no hand-over, Leave or Undo screens, and Members still see
  the Cancel event button but get "Only the society owner can cancel" (the database already refuses).
  Then try checks #23 to #25 under "How to test".
- **Basic SEO (D-092):** deploy the new web build (no migration). Make sure `NEXT_PUBLIC_SITE_URL` on
  Hostinger is the live address (now `https://ticklo.bkrtechsolutions.com`) before building, otherwise
  robots.txt blocks Google.
  - **Later, after the domain change (owner, 2026-11-29):** set `NEXT_PUBLIC_SITE_URL` to the new
    domain and rebuild (canonical links, sitemap, robots.txt and share links all follow it). Then in
    Google Search Console: add the new domain, choose "HTML tag", put the code in
    `GOOGLE_SITE_VERIFICATION` on Hostinger, redeploy, verify, submit `<new domain>/sitemap.xml`, and
    test an event page in Google's Rich Results Test.
- **Share event (D-091):** deploy the new web build (no migration). Then on a live event open
  Share event on your phone: send it to yourself on WhatsApp (check the preview and message), scan
  the QR with the phone camera, download the PNG and SVG, and try Full screen on a laptop.
- **Privacy, Terms, About, Contact (D-090):** deploy the new web build (no migration). Then:
  (1) on Hostinger set `PROOF_RETENTION_DAYS=90` (the Privacy policy promises it);
  (2) in Supabase SQL editor on TickLO Production run the `ticklo-cleanup-proofs` line at the end of
  `supabase/ops/app-cron.sql`; (3) send a test message from `/contact` and check it reaches
  ticklopakistan@gmail.com and Reply goes to the sender; (4) if possible have a lawyer read
  `/privacy` and `/terms`.
- **University names without the city (D-089):** the migration is applied to TickLO Production
  (2026-11-29, together with D-093; no university name ends in its city any more). Deploy the new
  web build.
- **Admin emails (D-088):** deploy the new web build. The cron job `ticklo-admin-digest`
  (`0 4 * * *` = 9:00 PKT) is already scheduled on TickLO Production (2026-11-28); until the
  build is deployed its call just gets a 404. Make sure your admin account has the right email.
  To test the digest after deploy:
  `curl -H "Authorization: Bearer <CRON_SECRET>" https://ticklo.bkrtechsolutions.com/api/cron/admin-digest`.
- **Deploy the new web build on Hostinger (D-087):** no migration or env vars. Then try check #22
  (session ticket in the session form) and the new Details / Passes & tickets tabs.
- **Deploy the new web build on Hostinger (D-086):** no migration or env vars. Then open Event day
  as an organizer (both cards), as a gate volunteer (goes straight to the gate screen) and as a
  seller, and print a gate guide from the event overview.
- **Deploy the new web build on Hostinger (D-084):** the migrations are applied; until the build is
  deployed the live admin panel does not have the Societies, Events and Settings tabs or the new
  buttons. No new env vars. Then try the D-084 test steps.
- **Deploy the new web build on Hostinger (D-079 to D-083):** the migration is applied; until the
  build is deployed the live site still prints the festival name on session tickets.
- **Deploy the new web build on Hostinger (D-073, D-074, D-076, D-077, D-078):** the migrations are applied; until the
  build is deployed the live site still shows the full-page error screen when a form fails, and
  the admin Decisions tab, organizer History tab and student My history are not there yet.
- **Emails landing in spam (D-053):** (1) set `EMAIL_REPLY_TO=ticklopakistan@gmail.com` on Hostinger
  (already in `env.txt`; support inbox, also linked in the site footer); (2) add the domain to Google Postmaster Tools
  (postmaster.google.com, TXT record in Cloudflare); (3) for the first weeks, open TickLO emails
  in Gmail/Outlook, press "Not spam", add the sender to contacts and reply once; (4) after ~2
  weeks of clean sending change `_dmarc.ticklo` to `v=DMARC1; p=quarantine; adkim=s; aspf=s`.
  Re-paste the updated templates (step below) – they changed.
- **Auth email templates + confirm-link fix (D-052):** deploy the new web build, then in
  Supabase → Auth → Emails → Templates paste `supabase/templates/confirmation.html`
  ("Confirm sign up", subject `Confirm your TickLO account`) and `recovery.html`
  ("Reset password", subject `Reset your TickLO password`). In Auth → URL Configuration make
  sure Redirect URLs include `https://ticklo.bkrtechsolutions.com/**`. Test: sign up → open the
  email (even on another phone) → "Confirm my email" button → logged in with welcome.
- **Hostinger SMTP for emails (D-051):** in the Hostinger Node.js app settings add
  `SMTP_HOST=smtp.hostinger.com`, `SMTP_PORT=465`, `SMTP_USER=noreply@ticklo.bkrtechsolutions.com`,
  `SMTP_PASS=<mailbox password>` and set `EMAIL_FROM=TickLO <noreply@ticklo.bkrtechsolutions.com>`
  (all already in `env.txt`), then redeploy. Also enter the same mailbox in Supabase →
  Auth → SMTP (sender name `TickLO`) so signup/reset emails use it. Local `.env.local` is set
  and the SMTP login was verified on 2026-11-27.
- **Deploy the new web build on Hostinger** to switch on festivals (migration `…001500` is
  already applied to TICkLO; no new env vars – session scans use the existing
  `QR_SIGNING_SECRET` – and no Edge Function redeploy). Then try checks #18–20.
- **Deploy the new web build on Hostinger** to switch on ambassadors and promo codes
  (migration `…001400` is already applied to TICkLO; no new env vars, no Edge Function
  redeploy). Then try checks #14–17 under "How to test".
- ~~Apply migrations `…000900_admin_roles` and `…001000_printed_tickets`~~ – applied to TICkLO
  on 2026-11-26 (D-034 method, recorded in the migration history). Please try it: event →
  Printed tickets → New → pick a template → Create 4 → Download PDF (A4) → print at 100 % → scan.
- ~~Staging Supabase project~~ – done (TICkLO). A production project later (same steps).
- The database password you sent was rejected by Supabase (maybe a typo – it contains "ą").
  Not needed right now, but reset it (Dashboard → Project Settings → Database → Reset
  password) and keep it in a password manager; it was shared in chat.
- Turn on "Leaked password protection" (Authentication → Sign In / Providers → Email) if your
  plan allows it.
- Supabase's built-in email sends only ~2 emails per hour, so new signups/password resets will
  be slow until Resend SMTP is set up (then uncomment the email templates in `config.toml` and
  run `supabase config push`).
- Resend API key + a verified sending domain (`EMAIL_FROM`), and Resend SMTP in Supabase Auth.
- Google OAuth client ID/secret (Supabase → Authentication → Providers → Google).
- Sign in with Apple (D-053, README 2.3): App ID + Services ID + key in Apple Developer, secret from
  `web/scripts/apple-client-secret.mjs` pasted in Supabase → Providers → Apple, sender registered for
  Apple's private email relay. Renew the secret every 6 months (next: ~2027-05).
- Domain name and Hostinger Node.js app setup (root `web/`), cron jobs (README section 4).
- After the Mumbai move (D-055): Hostinger env updated and rebuilt (done 2026-11-27); create the admin with `web/scripts/create-admin.mjs`.
- Decisions on the doc's open questions (retention days → `PROOF_RETENTION_DAYS`, review time
  limit, privacy/terms author, pilot society).
