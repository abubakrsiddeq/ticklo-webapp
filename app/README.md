# TickLO app (Flutter, Android + iOS)

The student and gate app. It talks straight to the same Supabase project as the website: the
same tables (protected by Row Level Security), the same Postgres functions (`supabase.rpc`) and
the same Edge Functions. There is no separate backend. See DECISIONS D-004 and D-100.

## Run it

```bash
cd app
cp env.example.json env.json     # fill in SUPABASE_URL and SUPABASE_ANON_KEY (same as web/.env.local)
flutter pub get
flutter run --dart-define-from-file=env.json
```

`env.json` is git-ignored. Without it the app shows "TickLO needs its Supabase settings".
The anon / publishable key is public by design. The app refuses to start with a service role /
secret key or a plain `http://` address (see SECURITY.md).

> If `dart` on your PATH is an older Homebrew version, use Flutter's own:
> `/usr/local/share/flutter/bin/dart` (or put `/usr/local/share/flutter/bin` first on PATH).

## Checks

| Command | What |
|---|---|
| `flutter analyze` | lints and type errors |
| `flutter test` | unit tests (money, Pakistan time, form rules, search, unsafe settings, tickets, scanner, booking) |
| `flutter build ios --simulator --dart-define-from-file=env.json` | iOS simulator build |
| `flutter build apk --debug --dart-define-from-file=env.json` | Android debug build |

Store builds (obfuscated, signed with the upload key) and the release steps: see [store/README.md](store/README.md).

## Folder map

Feature-first: everything for one feature sits in one folder, split into three layers.

```
lib/
├── main.dart                     starts Supabase, then the app (nothing else)
├── app.dart                      MaterialApp: theme + router
├── core/                         shared by every feature, knows no feature
│   ├── api/                      AppApi: calls the website's /api/app routes with the user's token
│   ├── config/                   env.dart (settings from env.json), screen shown without them
│   ├── router/
│   │   ├── app_routes.dart       every screen's path (use these, never type a path)
│   │   ├── app_router.dart       which path opens which screen
│   │   └── app_shell.dart        bottom tabs
│   ├── security/                 SecureStore (Keychain / Keystore), secure login session storage
│   ├── supabase/                 supabaseClientProvider (the one client)
│   ├── theme/                    brand colours, light and dark theme
│   ├── utils/                    formatters (Rs, PKT dates), form validators
│   └── widgets/                  one shared widget per file (logo, poster, status chip, offline banner…)
└── features/
    ├── auth/                     login, signup, who is logged in
    ├── events/                   events list, event page
    ├── tickets/                  My tickets and ticket QR, saved on the phone for offline use
    ├── scanner/                  Event day: gate scanner (online only), find by name, undo
    ├── booking/                  book tickets, pay (accounts, reference code), upload the screenshot, order status
    └── account/                  profile, links, log out, delete my account

Inside a feature:
    data/                         repositories: the only code that talks to Supabase,
                                  plus their Provider
    domain/                       models (one per file) and errors; plain Dart,
                                  no Flutter widgets, no Supabase calls
    presentation/
        <feature>_providers.dart  state the screens watch (Riverpod)
        screens/                  one file per full screen, named *_screen.dart
        widgets/                  pieces used only by this feature's screens

test/                             mirrors lib/ (test/core/utils/formatters_test.dart
                                  tests lib/core/utils/formatters.dart)
assets/brand/                     logo and app icon (copied from brand/)
assets/sounds/                    scanner OK / fail sounds
store/                            store listing, privacy answers, review notes, release steps
scripts/create-upload-key.sh      makes the Android upload key (once)
```

## Where does new code go?

| Adding… | Put it in |
|---|---|
| A new screen | `features/<feature>/presentation/screens/<name>_screen.dart`, its path in `app_routes.dart`, the route in `app_router.dart` |
| A Supabase query or `rpc` / Edge Function call | a method on the feature's repository in `data/` |
| Something that must run with the website's server code (emails, file checks) | a route under `web/app/api/app/` using `withAppUser`, called through `AppApi` from the repository |
| A model for a table or RPC result | `features/<feature>/domain/<name>.dart` |
| State a screen watches | `features/<feature>/presentation/<feature>_providers.dart` |
| A widget used by one feature | that feature's `presentation/widgets/` |
| A widget used by two or more features | `core/widgets/` |
| A helper without UI (formatting, checks) | `core/utils/` with a test in `test/core/utils/` |
| A whole new area (scanner, booking) | a new folder in `features/` with the same three layers |

## Code rules

- **Security first: read [SECURITY.md](SECURITY.md)** and tick its checklist for every feature.
  Anything in the app is public; RLS and Postgres functions keep data safe.
- Private data on the phone only through `SecureStore`, never SharedPreferences or plain files.
- Imports are always `package:ticklo/...` (lint `always_use_package_imports`).
- Screens never call Supabase directly: screen → provider → repository.
- Repositories get the client from `supabaseClientProvider`, never `Supabase.instance`.
- Navigation uses `AppRoutes`, never a typed path string.
- One widget or model per file, file name = class name in snake_case (a Notifier sits next to
  its provider).
- `flutter analyze` clean and `flutter test` passing before every commit; format with
  `dart format lib test` (line width 120, set in `analysis_options.yaml`).

## VS Code

The repo has `.vscode/launch.json`: pick **TickLO app (debug)** in Run and Debug and press F5.
It passes `env.json` for you.

## Rules shared with the website

- Money is paisa (integer), shown as `Rs 1,500`. Times are UTC, shown in Pakistan time (PKT).
  `lib/core/utils/formatters.dart` matches `web/lib/format.ts`.
- Form rules in `lib/core/utils/validators.dart` match `web/lib/validation/auth.ts`.
- No em dashes in any text (D-058).

## App icon

`dart run flutter_launcher_icons` regenerates the Android and iOS icons from
`assets/brand/app-icon.png` (iOS, old Android) and `app-icon-foreground.png` (Android adaptive
icon: the ticket on transparent, on a `#0F9D58` background).

## IDs

Android application ID and iOS bundle ID: `com.bkrtechsolutions.ticklo`.
