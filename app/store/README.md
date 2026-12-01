# TickLO app: getting into the stores

Step by step, in order. Files in this folder:

| File | What |
|---|---|
| [listing.md](listing.md) | Store texts, categories, URLs, content rating answers |
| [privacy-answers.md](privacy-answers.md) | Google Data safety and Apple App Privacy answers |
| [review-notes.md](review-notes.md) | Review accounts, demo event and the notes for reviewers |
| [screenshots.md](screenshots.md) | Screenshot sizes and which screens |

## 1. Accounts (start now, they take days)

- **Google Play Console** ($25 once). As **BKR Tech Solutions (SMC-Private) Limited** (organization
  account): needs a D-U-N-S number for the company and a company email / website. A *personal*
  account would first need a closed test with at least 12 testers for 14 days before production.
- **Apple Developer Program** ($99 a year), also as the organization (D-U-N-S number again; Apple
  checks it can take 1 to 2 weeks).
- D-U-N-S: free from Dun & Bradstreet (search "D-U-N-S lookup"); use the exact legal name as SECP.

## 2. App identity (already set)

| | Value |
|---|---|
| Android application ID / iOS bundle ID | `com.bkrtechsolutions.ticklo` (cannot change after the first upload) |
| Name on the phone | TickLO |
| Version | `pubspec.yaml` `version: 1.0.0+1` (name + build number). Raise the build number (`+2`, `+3`…) for every upload; raise the name for each public release |
| Devices | Android phones; iPhone only (D-106) |
| Orientation | Portrait only |
| Minimum OS | Android 7.0 (API 24), iOS 13 |

## 3. Android release

1. Create the upload key once: `cd app && ./scripts/create-upload-key.sh` (keystore goes to
   `~/keys/`, `android/key.properties` is git-ignored). **Back up the keystore and the password.**
2. Build (needs about 5 GB free disk):

   ```bash
   cd app
   flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/1.0.0+1 \
     --dart-define-from-file=env.json
   ```

   Output: `build/app/outputs/bundle/release/app-release.aab`. Keep `build/symbols/<version>` (outside
   git) to read crash reports.
3. Play Console: create the app (name, default language English, App, Free), then **App content**:
   privacy policy, app access (review-notes.md), ads (none), content rating (listing.md), target
   audience (18+; not for children), data safety (privacy-answers.md), government app (no),
   financial features (none). **Account deletion** URL: listing.md.
4. **Play App Signing:** accept (Google keeps the app signing key; you upload with the upload key).
5. Upload the `.aab` to **Internal testing** first, install from the Play link on 2 or 3 phones, test
   the list in PROGRESS.md, then promote to Production (or closed testing for a personal account).

## 4. iOS release

1. App Store Connect > Apps > + New app: iOS, name from listing.md, bundle ID
   `com.bkrtechsolutions.ticklo`, SKU `ticklo-ios`.
2. Xcode: open `app/ios/Runner.xcworkspace` > Runner > Signing & Capabilities > Team = BKR Tech
   Solutions, "Automatically manage signing" on.
3. Build and upload:

   ```bash
   cd app
   flutter build ipa --release --obfuscate --split-debug-info=build/symbols/1.0.0+1 \
     --dart-define-from-file=env.json
   ```

   then upload `build/ios/ipa/*.ipa` with the **Transporter** app (or Xcode > Organizer).
4. TestFlight: add yourself and 2 or 3 testers, test on real iPhones.
5. App Store tab: texts and screenshots (listing.md, screenshots.md), App Privacy
   (privacy-answers.md), age rating, App Review Information (review-notes.md), then Submit.

## 5. Before every release

- [ ] `flutter analyze` clean, `flutter test` passing
- [ ] Build number raised in `pubspec.yaml`
- [ ] `env.json` points at **TickLO Production** and `SITE_URL=https://ticklo.bkrtechsolutions.com`
- [ ] Website deployed **and the Node.js app restarted** if the release needs new `/api/app` routes
- [ ] Edge Functions deployed if the release needs them (`supabase/functions/README.md`)
- [ ] Demo event date still in the future (review-notes.md)
- [ ] app/SECURITY.md checklist done for every new feature
- [ ] privacy-answers.md, `ios/Runner/PrivacyInfo.xcprivacy` and the website /privacy still match
