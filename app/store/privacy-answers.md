# Privacy answers: Google Play "Data safety" and Apple "App Privacy"

Based on what the app and the TickLO servers actually do (see app/SECURITY.md). Keep this file,
`app/ios/Runner/PrivacyInfo.xcprivacy` and the website's /privacy page saying the same thing. If a
feature starts collecting something new, update all three before the release.

## Short version

- **No ads, no tracking, no analytics SDKs, no data sold.**
- Everything collected is **linked to the student's account** and used **only to run TickLO**
  (bookings, tickets, gate check-in, emails about bookings).
- All traffic is **encrypted in transit** (HTTPS only; the app refuses plain http).
- **Deletion:** in the app (Account > Settings and help > Delete my account) and on the website. TickLO deletes the
  account and emails the person; records a society needs for payments may be kept as the law requires.
- Service providers (not "sharing"): Supabase (database, login, storage), Hostinger (website and
  email). The **society running an event** sees the booking details for its own event: the student
  books that event and expects the organizer to see them (a user-initiated transfer, not "sharing").

## What is collected

| Data | Why | Required? |
|---|---|---|
| Name | Account, name on tickets | Yes |
| Email address | Login, booking emails | Yes |
| Phone number | Society contacts the buyer about the booking | When booking (asked once) |
| User ID (account id) | Links bookings and tickets to the account | Yes |
| Payment screenshot (photo) | The society checks the payment | When paying for a paid ticket |
| Student card photo | Some societies sell student tickets | Only when the ticket asks for it |
| Purchase history (orders, tickets) | My tickets, the society's sales list | Yes |
| Transaction ID and payer's account name | The society matches the bank transfer | When paying |
| Form answers the society asks for (university, roll number, CNIC, T-shirt size…) | The society's event registration | Only when the society's form asks |
| Camera | Scanning QR codes at the gate (volunteers), photo of the student card | Not stored as data; photos only when the user sends one |

Not collected: location, contacts, browsing history, advertising ID, health, financial account
numbers of the student (only the society's own account details are shown).

## Google Play: Data safety form

**Does your app collect or share any of the required user data types?** Yes.
**Is all of the user data collected by your app encrypted in transit?** Yes.
**Do you provide a way for users to request that their data is deleted?** Yes (in-app and URL
https://ticklo.bkrtechsolutions.com/account-deletion).

| Category > type | Collected | Shared | Processed ephemerally | Required / optional | Purposes |
|---|---|---|---|---|---|
| Personal info > Name | Yes | No | No | Required | App functionality, Account management |
| Personal info > Email address | Yes | No | No | Required | App functionality, Account management, Developer communications |
| Personal info > Phone number | Yes | No | No | Optional | App functionality |
| Personal info > User IDs | Yes | No | No | Required | App functionality, Account management |
| Personal info > Other info (university, roll number, CNIC when a society asks) | Yes | No | No | Optional | App functionality |
| Financial info > Purchase history | Yes | No | No | Required | App functionality |
| Financial info > Other financial info (transaction ID, payer name) | Yes | No | No | Optional | App functionality |
| Photos and videos > Photos | Yes | No | No | Optional | App functionality |
| Device or other IDs | Yes (a random id per install, saved with check-ins made by gate volunteers) | No | No | Optional | App functionality, Fraud prevention, security, and compliance |

Not collected: Location, Web browsing, App activity, App info and performance, Messages, Audio,
Files and docs, Calendar, Contacts, Health and fitness.

## Apple: App Privacy ("nutrition label")

**Do you or your third-party partners collect data from this app?** Yes.
**Used for tracking?** No, for every type below.
**Linked to the user's identity?** Yes, for every type below.
**Purpose:** App Functionality for every type below (plus Account management where Apple offers it).

| Apple category | Data types |
|---|---|
| Contact Info | Name, Email Address, Phone Number |
| User Content | Photos or Videos (payment screenshot, student card), Other User Content (form answers) |
| Identifiers | User ID |
| Purchases | Purchase History |

Not collected: Health & Fitness, Financial Info (Apple means card or bank numbers of the user:
TickLO never takes them), Location, Sensitive Info, Contacts, Browsing History, Search History,
Usage Data, Diagnostics.
