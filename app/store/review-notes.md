# Notes for app review (Apple App Review and Google Play)

Both stores need a working login to review the app. Prepare this **before** submitting.

## 1. Review accounts and a demo event (on TickLO Production)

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
There are no digital goods or in-app purchases (guideline 3.1.3(e) / 3.1.5).

Gate scanner (staff only): log in with the volunteer account <email> / <password>,
Account > Event day: scan tickets > the demo event > Main gate, and scan the demo student's QR.

Camera: used to scan QR codes at the gate and to photograph a student card.
Photos: used to pick the payment screenshot.
Account deletion: Account > Delete my account.
Login: email and password (demo account above), or Continue with Google / Continue with Apple.
```

- **Contact:** your name, phone (+92…) and email.

## 3. Google Play: App access

Play Console > App content > App access > "All or some functionality is restricted" > add
instructions with the same two accounts and the same steps as above.

## 4. Things reviewers often reject, already handled

| Rule | Where it is handled |
|---|---|
| Account deletion inside the app (Apple 5.1.1(v), Play policy) | Account > Delete my account (D-106) |
| Permission texts explain the purpose | Info.plist camera and photos texts |
| Privacy policy reachable in the app | Account > Privacy policy and Terms of use |
| No broken features: the app must work for the reviewer | Demo event and accounts above |
| Google login is offered, so Sign in with Apple must be too (Apple 4.8) | Continue with Apple, Apple's native button on iPhone (D-107) |
| Export compliance | `ITSAppUsesNonExemptEncryption = NO` (only standard HTTPS) |
