# Notes for app review (Apple App Review and Google Play)

Both stores need a working login to review the app. Prepare this **before** submitting.

## 1. Review accounts and a demo event (on TickLO Production)

**Done on 2026-12-03 (D-125):** `cd web && node scripts/create-review-demo.mjs` made "TickLO Demo
Society (test)" and "TickLO Demo Night (test event)" (14 January 2027, Free pass and Rs 500
Standard, fake "do not pay" account), put the gate account on the team and the event, and booked
the student's Free pass. **Run it again before every submission**: it moves the date 6 weeks ahead.
Event: https://ticklo.bkrtechsolutions.com/e/ticklo-demo-society/ticklo-demo-night

The steps below are what the script does, kept for reference.

Create on https://ticklo.bkrtechsolutions.com (not in code, never commit the passwords):

1. A student account, e.g. `appreview.student@…` (a mailbox you control), confirmed.
2. A gate volunteer account, e.g. `appreview.gate@…`, added to the demo society's team as **scanner**.
3. A demo society (approved) with a published event **at least 2 weeks in the future**, named clearly
   (e.g. "TickLO Demo Night (test event)"), with:
   - one **free** ticket type (so the reviewer gets a QR ticket at once) and one paid type,
   - one payment account (any real-looking test account of the society),
   - visibility **public**: the app's Events list shows only public events, so a link-only event
     cannot be found by the reviewer. Name and describe it clearly as a test event (for example
     "TickLO Demo Night (test event, not a real event)") so real students skip it.
4. With the student account, book one free ticket so My tickets already shows a QR.
5. Keep the event alive: move its date forward before every new submission.

## 2. Apple: App Review Information

- **Sign-in required:** Yes. User name / password: the student account above.
- **Notes** (paste and fill in):

```
TickLO is a ticketing app for events run by university societies in Pakistan.

Demo student account: <email> / <password>
- Events tab: open "TickLO Demo Night (test event)" > Book tickets.
- The free ticket is confirmed immediately and appears in My tickets with its QR code.
- For the paid ticket the app shows the society's bank account and a reference code; the student
  transfers money outside the app and uploads a screenshot. The society approves it on the website.

Payments: tickets are for real-world events. Students pay the society directly by bank or mobile
wallet transfer outside the app; TickLO and the app never process the payment and take no fee.
There are no digital goods or in-app purchases (guideline 3.1.3(e)).

Gate scanner (staff only): log in with the volunteer account <email> / <password>,
Account > Event day: scan tickets > the demo event > Main gate, and scan the demo student's QR.

Camera: used to scan QR codes at the gate and to photograph a student card.
Photos: used to pick the payment screenshot.
Account deletion: Account > Settings and help > Delete my account.
Login: email and password (demo account above), or Continue with Google / Continue with Apple.
```

- **Contact:** your name, phone (+92…) and email.

## 2a. Apple asked for more (Guideline 2.1 Information Needed, 1.0.2 (3), 2026-12-03)

Apple's newer review wants six things in the Notes field plus a screen recording. Replace the
whole Notes field with the block below (stays under Apple's 4000 character limit), fill the
`<...>` parts, attach the recording, then press **Resubmit to App Review**.

### Screen recording (physical iPhone, latest iOS)

Control Center > Screen Recording (add it in Settings > Control Center if missing). One take,
about 3 to 4 minutes. Delete the app first so it starts fresh. Shot list:

1. Home screen > tap TickLO (the recording **must** start with the launch). Intro screens.
2. Explore: scroll events, open the demo event, show the poster and ticket types.
3. Sign up: show the sign up screen and the Google / Apple buttons, then log in with the demo
   student account (do not show the password on screen; type it with the keyboard hidden or cut).
4. Book the **free** ticket > My tickets > open the ticket with its QR.
5. Book the **paid** ticket > Your booking: society account, reference code, upload screenshot
   screen (show it, you may cancel the booking after).
6. Societies tab > open the demo society.
7. Account > Settings and help > Report a problem / contact, Privacy policy, Terms.
8. Account > Settings and help > **Delete my account** > show the confirm step (on a throwaway
   account you made in step 3, not the demo account, so the demo login keeps working).
9. Log out, log in with the gate account > Account > Event day > demo event > Main gate > scan
   the student QR on a second phone or a printout (shows the green "valid" result).

Upload: App Review Information > **Attachment** (accepts .mov / .mp4). If the file is too big,
put it on Google Drive as "anyone with the link can view" and paste the link in the Notes.

### Notes field (paste this)

```
SCREEN RECORDING: attached in App Review Information (iPhone, iOS <version>). <or Drive link>

1. PURPOSE AND AUDIENCE
TickLO is a free ticketing app for events run by university student societies in Pakistan (concerts, festivals, competitions, seminars). Audience: university students (18+) and the society members who run the events. Problem it solves: societies used to sell tickets over WhatsApp and paper lists, with fake screenshots, lost lists and long queues. In TickLO students find events, book, pay the society and get a QR ticket; society volunteers scan tickets at the gate so each ticket is used once.

2. HOW TO USE / DEMO ACCOUNTS
Student: <email> / <password>
- Explore > "TickLO Demo Night (test event)" > Book tickets.
- Free ticket: confirmed at once, appears in My tickets with a QR code.
- Paid ticket: the app shows the society's bank account and a reference code. The student pays outside the app and uploads the payment screenshot; the society approves it.
Gate volunteer: <email> / <password>
- Account > Event day > the demo event > Main gate > scan the student's QR.
Account deletion: Account > Settings and help > Delete my account.
Sign up: email and password, Sign in with Apple, or Google.

3. PAYMENTS
Tickets are for real-world events. Students pay the society directly by bank or mobile wallet transfer outside the app. TickLO never processes or holds money and takes no fee. No digital goods, subscriptions or in-app purchases (3.1.3(e)).

4. CONTENT AND MODERATION
There is no chat, comments or user-to-user content. Events are published by societies only after TickLO's team approves the society and then reviews each event. TickLO admins can unpublish events and suspend societies or accounts. Users can report a problem with any order in the app (Report a problem), and contact TickLO from Settings and help.

5. EXTERNAL SERVICES
- Supabase: database, login (email, Apple, Google) and private file storage
- TickLO website (ticklo.bkrtechsolutions.com, hosted on Hostinger): booking and upload API, emails
- Sign in with Apple and Google Sign-In: login
- Google Fonts: app typography
No payment processor, no AI services, no ads, analytics or tracking SDKs.

6. REGIONS
The app works the same in every region where it is offered. The events listed are in Pakistan and prices are in PKR.

7. REGULATION
Not a regulated industry. TickLO is not a payment service or bank and does not hold funds. No protected third-party material; posters are uploaded by the societies that own the events.
```

## 3. Google Play: App access

Play Console > App content > App access > "All or some functionality is restricted" > add
instructions with the same two accounts and the same steps as above.

## 4. Things reviewers often reject, already handled

| Rule | Where it is handled |
|---|---|
| Account deletion inside the app (Apple 5.1.1(v), Play policy) | Account > Settings and help > Delete my account (D-106) |
| Permission texts explain the purpose | Info.plist camera and photos texts |
| Privacy policy reachable in the app | Account > Privacy policy and Terms of use |
| No broken features: the app must work for the reviewer | Demo event and accounts above |
| Google login is offered, so Sign in with Apple must be too (Apple 4.8) | Continue with Apple, Apple's native button on iPhone (D-107) |
| Export compliance | `ITSAppUsesNonExemptEncryption = NO` (only standard HTTPS) |
