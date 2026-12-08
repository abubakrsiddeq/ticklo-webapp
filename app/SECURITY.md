# TickLO app security

Read this before adding a feature. The checklist at the bottom is part of "done".

## The one rule to remember

**Anything inside the app file is public.** Anyone can download the APK/IPA and unpack it, read
every string in it, change it, and call Supabase directly with their own login. So the app is
never what keeps data safe. The server is:

| What protects TickLO | Where |
|---|---|
| Who can read or change which rows | Row Level Security on every table (38 of 38) in `supabase/migrations` |
| Money and ticket rules (holds, approval, check-in once) | Postgres functions, atomic, with their own permission checks (D-004) |
| QR signing secret | Only in the Edge Function and the web server, never in the app (D-037) |
| Image hashes for duplicate payment proofs | Computed on the server, a phone could lie (D-004) |

The app only gets the **anon / publishable key** and the user's own login. If a feature only
works when the app "promises" to behave, it is not secure: move the check into a Postgres function
or Edge Function.

## What the app does today

| Risk | What we do | Where |
|---|---|---|
| Someone puts the service role key in `env.json` | The app refuses to start with a `service_role` JWT or an `sb_secret_` key | `lib/core/config/env.dart`, tested |
| Traffic read on public Wi-Fi | `https` only; plain `http` is refused (local Supabase allowed in debug builds only). Native code: `usesCleartextTraffic="false"`; iOS App Transport Security on (no exceptions) | `env.dart`, `AndroidManifest.xml`, `Info.plist` |
| Login stolen from the phone's files | Session (access + refresh token) and PKCE verifier in iOS Keychain / Android Keystore, not SharedPreferences | `lib/core/security/` |
| Login copied to another phone | Keychain: `first_unlock_this_device` (no iCloud sync, no restore elsewhere); Android: backups and device transfer turned off | `secure_store.dart`, `data_extraction_rules.xml` |
| Old login comes back after reinstall (iOS keeps Keychain items) | Keychain wiped on the first start after an install | `SecureStore.wipeOnFreshInstall` |
| Tokens in logs | Supabase debug logging off; `avoid_print` lint; never log tokens, emails, phone numbers, CNICs or payment details | `main.dart`, `analysis_options.yaml` |
| Someone else's tickets showing as "mine" (organizers may read all tickets of their events) | Ticket and order queries always filter by the user's own id too | `tickets_repository.dart` |
| Saved tickets and QR codes read from the phone | Saved copy in `SecureStore`, one per user, deleted on logout and when the session ends | `tickets_cache.dart`, `SecureStore.clearUserData` |
| A wrong or broken QR shown | A token is kept only if it has the T2 shape and carries this ticket's id (the signature is checked by the scanner's server call) | `qr_token.dart`, tested |
| A phone letting someone in on its own | Scanner is online only (owner decision, D-104): every QR goes to `scan-verify` / `scan-session`, the server checks the signature and lets each ticket in once. No answer = red screen, never green | `scanner_repository.dart`, `scan_view.dart`, tested |
| Scanning without permission | The server checks `can_scan_event` / `can_scan_session` before anything; `scan-session` takes the session's event from the database, not from the request | Edge Functions |
| Undo abused | Volunteers: own check-ins within 2 minutes; organizers: any. Enforced by `undo_check_in` in Postgres; the app only hides buttons | `undo_check_in` |
| Guest list (names, phone digits) left on the phone | Find by name loads the list fresh into memory each time, never saved (the web keeps a copy in the browser; the app does not) | `find_by_name_sheet.dart` |
| Booking prices changed by a modified app | The app never sends a price: `create_order` in Postgres computes the total, early-bird price and discount | `/api/app/orders`, `create_order` |
| Fake or reused payment screenshots | Uploads go to the website's `/api/app/orders/[id]/proof`, the same code as the website: real file type sniffed, 5 MB limit, image hash for duplicates, private bucket, service-role-only `submit_payment_proof`. Nothing the app says about the file is trusted | `web/lib/payments/manual.ts` |
| Calls to the website as someone else | `/api/app/*` takes the Supabase access token as `Bearer`, checked by Supabase Auth on every call; suspended accounts refused; rate limits per user (and per IP for uploads) | `web/lib/supabase/bearer.ts`, `web/lib/api/app-route.ts` |
| Booking form answers (CNIC, phone) left on the phone | Kept in memory while the booking screen is open, never saved | `booking_cart.dart` |
| Google / Apple login hijacked | PKCE for the browser flow (verifier in the Keychain / Keystore); Sign in with Apple on iPhone uses a fresh random nonce (SHA-256 to Apple, raw to Supabase) so a stolen token cannot be replayed; suspended accounts are signed out after any login | `auth_repository.dart`, `apple_nonce.dart`, tested |
| Search text breaking database filters | Characters with meaning in PostgREST filters are removed | `cleanSearch`, tested |
| Same rules as the website | Password rules, suspended accounts blocked, "already has an account" | `auth_repository.dart`, `validators.dart` |
| Release signed with a shared key | Real upload key from `android/key.properties` (git-ignored); debug key only for test phones | `android/app/build.gradle.kts` |
| Website links opening the app | Verified App Links / Universal Links for every page except `/auth/`, `/reset-password` and `/confirm-email`, which finish logins and email links in the browser. The host must be the TickLO site; slugs, ids and `?ref=` codes are checked before they go into an app path. A link only opens a screen, never books or accepts anything; pages about the person's own things ask for a login first. A team invite link (`/invite/<token>`) only shows the invite; joining needs a tap on Accept, and the website action checks the token and email again. Website pages the app opens itself use the built-in browser (`openSite`), never the external one, which would bounce back into the app (D-132, D-134, D-143) | `web_links.dart`, `web/lib/app-links.ts`, tested |
| Reverse engineering | Release Android code shrunk and obfuscated (R8); Dart code obfuscated in store builds (command below) | `build.gradle.kts`, README |

## Store builds

```bash
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
flutter build ipa       --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=env.json
```

Keep `build/symbols` (per version, outside git) to read crash reports. The Android upload key:
`scripts/create-upload-key.sh` (or `android/key.properties.example`). Full steps: `store/README.md`. Losing it means asking Google to reset it; leaking it means
someone else can sign updates. Turn on **Play App Signing** so Google holds the real app key.

## Never put in the app

- `SUPABASE_SERVICE_ROLE_KEY` / any `sb_secret_` key
- `QR_SIGNING_SECRET`, `CRON_SECRET`, SMTP or Resend keys
- Any other key that gives more access than a logged-in student has

## Plans for the features still to build

(My tickets offline is built, D-103. The gate scanner is built and works **online only**, D-104. Booking is built, D-105. The fixed QR can be screenshotted and shared like on the web;
the gate still lets it in only once, D-037.)

**Links into the app (deep links):** for links that carry anything a stranger could use (tickets,
orders), use verified Android App Links (`assetlinks.json`) and iOS Universal Links on the TickLO
domain, not a custom scheme any app can claim. The one exception is the Google / Apple login callback
`com.bkrtechsolutions.ticklo://login-callback` (D-107): it uses PKCE, so the code in it is useless
without the verifier kept in `SecureStore`. Flutter's own deep linking is off (Supabase handles that link).
Every page of the website now opens in the app through verified links (D-132, D-134). Ticket and order
links only open the person's own screen after login; the database still decides what they may see.

**Push notifications:** a notification may name the event, never contain a QR, ticket link token
or payment detail.

## Checklist for every feature

- [ ] Every table or function it uses has RLS / permission checks that work **without** the app
      (try the call with another user's login)
- [ ] Money, seats, check-ins and roles are decided in Postgres functions, not in Dart
- [ ] No secret added to `env.json`, the code or assets
- [ ] Anything private kept on the phone goes in `SecureStore`, and is deleted on logout
- [ ] Nothing private printed or logged (tokens, names, phone numbers)
- [ ] No green / "allowed" screen without the server's answer
- [ ] User input is checked in the app (for nice messages) **and** on the server (for safety)
- [ ] Error messages follow the website: login says "Wrong email or password" for both, reset and
      resend never say whether an email exists
- [ ] New packages: well known, maintained, version locked in `pubspec.lock`
