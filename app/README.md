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
The anon / publishable key is public by design; never put the service role key in the app.

In VS Code add `"args": ["--dart-define-from-file=env.json"]` to the launch configuration.

> If `dart` on your PATH is an older Homebrew version, use Flutter's own:
> `/usr/local/share/flutter/bin/dart` (or put `/usr/local/share/flutter/bin` first on PATH).

## Checks

| Command | What |
|---|---|
| `flutter analyze` | lints and type errors |
| `flutter test` | unit tests (money, Pakistan time, form rules, search cleaning) |
| `flutter build ios --simulator --dart-define-from-file=env.json` | iOS simulator build |
| `flutter build apk --debug --dart-define-from-file=env.json` | Android debug build |

## Folder map

```
lib/
├── main.dart                 starts Supabase, then the app
├── core/                     env, theme (brand colours), router, formatting, form rules, shared widgets
└── features/
    ├── auth/                 login + signup (same rules and messages as the website)
    ├── events/               events list with search, event page with ticket types
    ├── tickets/              My tickets (next milestone)
    └── account/              profile, links to the website, log out
assets/brand/                 logo and app icon (copied from brand/)
```

## Rules shared with the website

- Money is paisa (integer), shown as `Rs 1,500`. Times are UTC, shown in Pakistan time (PKT).
  `lib/core/format.dart` matches `web/lib/format.ts`.
- Form rules in `lib/core/validation.dart` match `web/lib/validation/auth.ts`.
- No em dashes in any text (D-058).

## App icon

`dart run flutter_launcher_icons` regenerates the Android and iOS icons from
`assets/brand/app-icon.png` (iOS, old Android) and `app-icon-foreground.png` (Android adaptive
icon: the ticket on transparent, on a `#0F9D58` background).

## IDs

Android application ID and iOS bundle ID: `com.bkrtechsolutions.ticklo`.
