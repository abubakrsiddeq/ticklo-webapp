# TickLO native app redesign: prompts for Google Stitch (or Figma)

A prompt pack to design the full TickLO native app (Android and iPhone, light mode) in Google Stitch
or Figma. It covers every feature of the website and the current Flutter app, because the native app
becomes the main product. Design system: [`DESIGN.md`](DESIGN.md) (Stitch's DESIGN.md format).

Why a pack and not one giant prompt: design tools skip parts of very long prompts and make only a
few screens per request. One area per prompt, in the same project, gets every feature designed in
one consistent look.

## How to use

1. **Google Stitch:** create a new project for a **mobile app**. Pick the strongest model or mode
   your Stitch offers (Pro / thinking / experimental). Upload the logo
   (`brand/logo/ticklo-logo-primary.png`), the app icon (`brand/icon/ticklo-app-icon-1024.png`) and
   2 or 3 real event posters as references if your mode accepts images.
2. **Design system:** if your Stitch project has a design system / DESIGN.md import, import
   `design/DESIGN.md`. If not, send the "Step 0" message below as your first message (Option B, the
   compact version, if the full file is too long for the text box).
3. **Prompt 0:** send it, then iterate on the 5 hero screens until you love the look (use the
   follow-up prompts at the end). Everything after builds on these.
4. **Batches 1 to 23:** send one per message, in order, in the same project. After each batch, check
   the screens against its list and use "Missing items check" if something was skipped.
5. **Figma:** either send the Stitch screens to Figma (Stitch's Figma export) and polish there, or in
   **Figma Make** paste Step 0 + Prompt 0 first, then the batches (Make takes longer prompts, so you
   can send two batches at once).

Rules baked into every prompt (owner rules): TickLO is completely free, payments stay manual
transfers with a screenshot, no em dashes anywhere, simple English with a few Roman Urdu touches.

---

## Step 0 · Design system message (only if DESIGN.md import is not available)

**Option A (full):** paste this line, then the full contents of `design/DESIGN.md` under it, as one
message.

```text
This is the design system for this project, in DESIGN.md format. Use it for every screen you create in this project: colours, typography, radii, spacing, motion, components, voice and the do's and don'ts. Don't design any screens yet; the project brief comes in my next message.
```

### Step 0 (compact) · if the full DESIGN.md is too long for the text box

**Option B:** the same design system in about 4,000 characters.

```text
Design system for this project: "TickLO Daylight", light mode only. Use it for every screen. Don't design screens yet; the project brief comes in my next message.

CONCEPT: "Daylight ticket". Bright layered whites, deep navy ink for trust, one confident green for actions and success, event posters bring the colour, and the physical ticket (perforations, side notches, dashed tear line, stub, serial micro-type) is the signature motif. Trustworthy like a bank, joyful like a festival, calm at a crowded gate.

COLOURS: canvas #F6F8FA; cards and sheets #FFFFFF; inputs #F1F4F7; hairlines #E3E8EF and #C5CED9. Ink navy #0B1F3A for text, icons and a few night surfaces (ticket header, money card; gradient to #16335C). Secondary text #4A5A6E, tertiary #5F6F83. Primary green #0B7D47 (pressed #096B3C; container #E3F4EA with text #075C34) for buttons, links, selection, success. Brand green #0F9D58 only for the logo "LO", the tick, illustrations and progress fills, never small text. Mint #3DDC97 only on navy. Status pills (background / text): success #E3F4EA / #0B7D47, warning #FFF3D6 / #8A5A00, info #E8EEFD / #1D4ED8 ("Review mein hai"), danger #FDECEC / #C62828, neutral #EEF1F4 / #546E7A. Job colours: green #0B7D47 = entry; amber #F5A524 with navy text = desk sale, never entry; red #C62828 = stop. Event screens borrow a 6–12% ambient tint from the poster. Ticket QR: navy on pure white with a quiet zone, never stylised.

TYPE: Space Grotesk Bold for display (44/48, 32/38), headline 24/30, title 20/26 and every number that matters (prices, timers, counts, codes; tabular figures). Inter for UI: 16/22 semibold titles, body 15/22, small 13/18, labels 13 semibold, overline 11 bold uppercase with wide tracking for ticket metadata (ADMIT ONE, GATE, SERIAL). Codes like TL-048213 in Space Grotesk 22 bold, letter-spaced.

SHAPE AND SPACE: 4px grid, 20px margins, rhythm 8 / 12 / 16 / 24 / 32. Radii 8, 12, 16 (buttons and inputs, 54px tall), 20 (QR panel), 24 (cards, tickets), 32 (sheets, bottom bar), pills for chips and status. Ticket: 10px semicircle notches at the tear line and a dashed perforation. Posters keep their own shape on a tinted backdrop. Rounded line icons 1.75px, filled when active; emoji accents for kinds (🛠 🏆 🎤 🎙 📌) and formats (🎟 🎪 🏆).

DEPTH: mostly flat with hairlines. Soft navy-tinted shadows only for floating things (bottom bar, sticky action bar, sheets, the open ticket). Frosted white glass (80–88%, blur 20–24px) for sticky headers and the floating bottom bar island (68px). Navy 40% scrim.

MOTION: 150ms taps, 240ms transitions, 380ms sheets, 900ms celebrations. Shared-element poster to event hero and ticket card to ticket. Payment approved: the ticket slides out with a tick and green confetti. Valid scan: green flood, tick, two beeps. Failed scan: red flood, buzz. Hold timer drains as a ring; numbers roll. Respect Reduce Motion.

COMPONENTS: event card (hero, standard, compact, session), ticket, sticky action bar, hold timer ring (amber under 10 min, red under 2 min), copy row, payment account card, upload tile, status pill, red count badge, stepper, bento stat tiles, scanner (camera, green ENTRY or amber SELLING band, frosted controls), full-screen results (green OK, red fail, amber sale, 2-second draining bar), bottom sheets, typed confirmation for destructive actions, navy toasts, skeletons, geometric empty-state illustrations made of ticket, tick and QR shapes.

VOICE: simple English, verbs on buttons, a few Roman Urdu touches ("Review mein hai", "TickLO se ticket lo, befikar raho!"). Never em dashes. Rs 1,500 · Sat, 19 Dec · 7:00 PM · +92 300 1234567 · LUMS (Lahore). Roles: Owner, Member, Gate volunteer, Seller, Ambassador, Session manager, TickLO team. TickLO is completely free: no plans, fees or ads. No card payments or in-app purchases. No dark mode yet. No stock photos of people.

SAMPLE CONTENT: Ayesha Khan (student, LUMS (Lahore)); Hamza Ali (Owner, LUMS Music Society); Winter Gala 2026, Sat, 19 Dec · 7:00 PM, Sports Complex, LUMS: General Rs 1,500 (early bird Rs 1,200 until 10 Dec), Student card Rs 1,000, VIP Rs 3,000; Aurex 2.0 festival (Sufi Night, AI Workshop with 40 seats, Web Development Competition for teams of 2–3 at Rs 1,500 per team, Startup Panel); ambassador Ali, code ALI, Rs 100 off; Meezan Bank, JazzCash 0300 1234567, Easypaisa 0345 1234567; reference TL-048213; paper serial QWL-0042.
```

---

## Prompt 0 · Project brief and hero screens

```text
TickLO native app: project brief. Read all of it before designing.

You are the principal product designer for TickLO's native mobile app: one app for Android and iPhone, built in Flutter, phone portrait, LIGHT MODE ONLY. Follow the design system "TickLO Daylight" (DESIGN.md) in this project.

WHAT TICKLO IS
TickLO is the ticketing and gate-entry app for events at Pakistani universities, run by student societies: concerts, qawwali and sufi nights, mushaira, galas, DJ nights, sports, trips, melas, convocation and farewell, workshops, talks, tech competitions and multi-day festivals. Tagline: "TickLO se ticket lo, befikar raho!". TickLO is completely free for societies and students.
Today there is a website and a first version of the app. From now on the native app becomes the main product, so it must do everything: for students, gate volunteers, sellers, ambassadors, session managers, society organizers and the TickLO admin team.

YOUR ROLE AND FREEDOM
My prompts list what the app must do. They are requirements, not wireframes. You own the layouts, hierarchy, navigation patterns, motion and details. Think deeply, like a world-class product team designing a flagship app in 2026:
- For every screen ask: who is here, what is the one thing they came to do, what can go wrong, and what do they need to feel safe?
- Merge, split or reorder screens when that makes a flow better. Add the shortcuts, loading, empty, offline and error states, micro-interactions and small delights that make an app feel premium.
- Propose ideas better than mine. Examples you may use, change or reject: a Wallet-style ticket stack, poster-tinted ambient backgrounds, a live activity for the 60-minute payment hold, a home-screen widget for the next ticket, swipe-to-approve payments with undo.
- Put a one-line design note next to any notable decision.
- Flutter can build almost anything (custom shapes, blur, rich animation), so don't hold back on craft.
Only three things are fixed: every feature I list must appear somewhere; the rules below; the basics of DESIGN.md.

RULES THAT CANNOT CHANGE
1. Money: no card payments, no in-app purchases. The buyer sends money to the society's own bank, JazzCash or Easypaisa account outside the app, writes the booking's reference code (like TL-048213) in the transfer remarks, then uploads the payment screenshot. The society approves it, or rejects it with a reason. Tickets are held for 60 minutes while the buyer pays. Free tickets are issued at once.
2. TickLO is free: never show plans, fees, commission, paywalls or ads.
3. Every ticket has one fixed QR code that works offline. Each ticket gets in once (festival tickets once per session). The TickLO server decides every entry.
4. The gate scanner works online only: without internet the result is red, never green.
5. Colours with meaning: full-screen green = let them in; red = do not let in; amber = a desk sale, never entry. Gate screens carry a green ENTRY band, desk screens an amber SELLING band.
6. Ticket QR codes are always dark navy on pure white with a quiet zone, never stylised.
7. Simple English with a few Roman Urdu touches the product already uses ("Review mein hai"). No em dashes anywhere. Money as "Rs 1,500"; Pakistan time like "Sat, 19 Dec · 7:00 PM"; +92 mobile numbers; universities as "LUMS (Lahore)".
8. Phones only, portrait, 44pt minimum touch targets, WCAG AA contrast, usable one-handed and in bright sunlight at a gate.

PEOPLE AND ROLES (one person can hold several at once)
- Student / buyer: finds events, books, pays, uploads proof, keeps QR tickets, joins waitlists, registers teams for competitions, can become an ambassador.
- Gate volunteer: scans tickets at the gate or at a festival session door, finds guests by name.
- Seller: sells paper tickets at a desk or around campus and records the cash.
- Ambassador: shares a personal link and code, earns rewards, climbs a leaderboard.
- Session manager: runs one festival session or competition (attendees, answers, teams, results).
- Society organizer (Owner or Member): runs the society's events from setup to report.
- TickLO team (admin): approves societies and events, handles disputes, fraud and users.

NAVIGATION (a starting point, improve it if you can)
A floating frosted bottom bar that adapts to the person's roles:
Explore · Tickets · Event day (only for people with a gate, desk, ambassador or session job; highlights "Today") · Organize (only for society Owners and Members; red badge = payments to check) · Account (the TickLO team reaches Admin from here).
A student with no roles sees only Explore, Tickets and Account. Event links shared on WhatsApp open straight in the app. Browsing works without an account; login is asked only when needed.

THE QUALITY BAR FOR LIGHT MODE
Bright, airy and premium, never flat or generic. White cards layered on the cool canvas, navy ink typography, green used with discipline, a few navy "night" surfaces (ticket header, money card) as contrast anchors, posters bringing the colour through soft ambient tints, and the physical ticket (perforations, notches, stubs, serial micro-type) as the signature motif. As polished as the best wallet, fintech and live-event apps in the world, and unmistakably TickLO.

FIRST TASK: LOCK THE VISUAL LANGUAGE
Design these 5 hero screens with the sample content from DESIGN.md:
1. Explore home for Ayesha (student).
2. Event page for Winter Gala 2026 (selling, early bird active).
3. Ticket with QR: Winter Gala 2026, General, Valid, ticket 1 of 2.
4. Gate scan result "Entry OK": full-screen green, holder name, ticket type, "Check student card".
5. Organize home for LUMS Music Society: greeting, money card, to-do list.
After this, each of my prompts adds one area of the app in this same visual language.
```

---

## Phase A · Students and buyers

### Batch 1 of 23 · Welcome and sign in

```text
TickLO app · Batch 1 of 23 · Welcome and sign in.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Splash and intro: a short brand moment (TickLO wordmark, ticket mark), then 3 intro steps: "Find events at your university", "Pay the society directly", "Your QR works even without internet". Buttons: Get started, and "Just browse events" (no account needed to look around).
2. Log in: Continue with Google, Continue with Apple (Apple's own button style), or email and password; "Forgot password?"; link to Sign up. Error states: wrong email or password, "This account is suspended", no internet.
3. Sign up: full name (letters only), email, password (at least 8 characters with a letter and a number, live checklist), terms and privacy note. State: "This email already has an account. Log in instead?"
4. Check your email: where the link went, Open mail app, Resend (with a cooldown), Change email. Explain that the link can be opened on any device, then come back and log in.
5. Forgot password: enter email, "Check your email", set a new password.
6. Complete your profile (after sign up or before the first booking): photo (optional), name, Pakistani mobile (+92), university picker sheet (search, labels like "LUMS (Lahore)", "Other: my university is not listed" with name and city, then shown as "Waiting for TickLO review").

Think about: asking for login only at the moment it is needed (a sheet like "Log in to book Winter Gala 2026") and returning to exactly that place afterwards.
```

### Batch 2 of 23 · Explore

```text
TickLO app · Batch 2 of 23 · Explore: discover events and societies.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Explore home for Ayesha: greeting, search, notifications bell, an optional announcement banner from the TickLO team, a "Your next event" ticket peek, and an Event day banner when she has a job today ("You are on the gate team for Winter Gala today · Open Event day"). Sections: This week, At your university, Festivals, Competitions open for registration, Inside festivals (single sessions shown as their own cards), All upcoming.
2. Event card system: hero, standard, compact and session variants. Each shows the poster in its own shape, a format badge (🎟 / 🎪 / 🏆), title, society · university, date and time, venue, price line (From Rs 1,200 with an Early bird tag, Free, Sold out, 12 left), plus Cancelled and Ended looks.
3. Search and filters: live search; filter sheet with university (All universities or one), type (Festivals, Competitions, Concerts and nights, Workshops, Talks, Other), Upcoming or Past; active filters as removable chips.
4. Results and empty state ("Nothing of this kind yet", with ways to widen the search).
5. Societies: directory with search; society cards (logo, name, university, upcoming events).
6. Society profile: logo, name, university, about, links (LinkedIn, Instagram, website), upcoming and past events, share.

Think about: a poster-heavy feed that still feels calm and premium in light mode, and the first-run state when nothing is happening at the user's university yet.
```

### Batch 3 of 23 · Event page

```text
TickLO app · Batch 3 of 23 · Event page.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Event page (Winter Gala 2026, selling): adaptive poster hero (the frame follows the poster's shape) on a poster-tinted backdrop; title; society (opens its profile) and university; date and time with Add to calendar; venue; about; ticket types (name, price, early bird price with the normal price struck through and "until 10 Dec", "12 left", Sold out, "Sale opens Fri, 4 Dec", "Bring your student card" on student-card tickets, max per order); share; sticky bar "From Rs 1,200 · Get tickets".
2. Opened from an ambassador link: the same page with a banner "Ali invited you · Rs 100 off" (the discount is applied at booking).
3. Page states as compact variants: Sold out (Join the waitlist), Ticket sales are paused, Cancelled (reason and what happens to bookings), Ended, Sale not started yet.
4. Share sheet: link with Copy, Share on WhatsApp (message preview), More apps, a QR to show a friend.
5. Become an ambassador (when the society takes applications): what you get (reward, discount for your friends), a short message, Apply; states Applied, Accepted, Declined.
6. Waitlist: join sheet; your place in line; "A ticket is held for you for 2 hours" offer with countdown and Book now; offer expired.

Think about: what a first-time buyer needs to trust a society they have never heard of (approved by TickLO, money goes straight to the society, the ticket works offline).
```

### Batch 4 of 23 · Festivals and competitions

```text
TickLO app · Batch 4 of 23 · Festivals and competitions (public side).
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Festival page (Aurex 2.0, 3 days): festival hero, date range, Festival passes (open every session included in passes), tickets for one session, entry tickets, "From" price, schedule preview, a Compete section.
2. Schedule: day tabs, kind filter (🛠 Workshop, 🏆 Competition, 🎤 Concert / night, 🎙 Talk / panel, 📌 Other), session cards with banner, time, venue, seats left or Full, "Included in passes", a "Now" badge, and one clear action: Get ticket, Register, Apply, Full or Closed; add to calendar per session.
3. Session page (Sufi Night): banner, time, venue, seats, description, how to get in (festival pass or its own ticket), share.
4. Competition page (Web Development Competition): individuals or teams (2–3 members), fee per team or per member, places left, registration closes, shortlisting explained ("Apply first. If you are accepted, pay within 48 hours"), rules, Register or Apply.
5. Results: podium (1st, 2nd, 3rd or the organizer's own labels) linked to teams, shown on the event page once the organizer publishes them.

Think about: making a 3-day festival with 20 sessions easy to scan and plan, including clashes between sessions.
```

### Batch 5 of 23 · Booking

```text
TickLO app · Batch 5 of 23 · Booking.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Choose tickets: ticket types with a stepper, early bird price, remaining, per-order limit, what each ticket opens (festivals), clash warning ("AI Workshop and Startup Panel overlap"), total updating live.
2. Ticket details: for each ticket, the society's form (short text, paragraph, number, dropdown, checkboxes, yes / no, email, mobile, CNIC, link, date, file upload; some questions appear only after an earlier answer), holder name and university when the event asks, the buyer's name and mobile if the profile lacks them, a "Same as ticket 1" shortcut.
3. Promo or ambassador code: code box with live preview ("FAST20 · 20% off each ticket · minimum 2 tickets", "ALI · Rs 100 off each ticket") and errors ("Code expired", "Needs at least 2 tickets", "Not valid for this ticket"). Only one discount per order: the bigger one wins; say so.
4. Review and hold: tickets, details summary, subtotal, discount, total, "We hold your tickets for 60 minutes while you pay", button "Hold my tickets". A free order says "Get free tickets".
5. Free tickets confirmed: a "You're in!" moment with the tickets ready to open.

Think about: long forms on a phone (progress, autosave, a keyboard-friendly flow) and buying for a group of friends.
```

### Batch 6 of 23 · Pay and upload proof

```text
TickLO app · Batch 6 of 23 · Pay the society and upload proof.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Pay the society: 60-minute hold timer ring; amount to pay (very big); reference code TL-048213 with Copy and "Write this code in the remarks of your transfer"; 3 short steps; the society's accounts (Meezan Bank with account title and account number or IBAN, JazzCash, Easypaisa), each with Copy; "Pay only into these accounts"; Upload screenshot; Cancel booking.
2. Upload proof: screenshot picker (jpg, png or webp, up to 5 MB) with preview, transaction ID, sender name ("Paid from"), which account you paid into, student card photo when the order has a student-card ticket, Submit.
3. Uploading and failure: progress; "Upload failed. Try again" keeps everything filled; no internet.
4. Timer running out: amber under 10 minutes, red under 2. Expired: "Your hold ended and the tickets went back on sale" with Book again.
5. Coming back later: the booking waits in Tickets › In progress with its timer (propose a live activity or an ongoing notification for the hold).

Think about: switching between a banking app and TickLO; copy everything in one tap and come back to the exact spot.
```

### Batch 7 of 23 · Order status

```text
TickLO app · Batch 7 of 23 · Order status after the upload.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Review mein hai: what happens next, a status timeline (Booked · Proof uploaded · Society checks · Tickets ready), "We check again automatically", what to do if it takes long.
2. Approved: celebration moment, the tickets appear, Open tickets.
3. Rejected: the society's reason, Upload a new screenshot (while the sale is open), contact the society.
4. Decisions on this order: timeline of every decision with who decided (the society or the TickLO team), when, and the reason.
5. Report a problem: "I sent the money but my payment is not approved" form, then its status (Open, or Resolved with a note).

Think about: keeping people calm and confident while a human checks their payment.
```

### Batch 8 of 23 · Competition registration

```text
TickLO app · Batch 8 of 23 · Competition registration.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Register a team: team name, members (2–3), the lead's own details, the details the organizer asks for each member (mobile, email, roll number, university, CNIC), and an "I am registering but not taking part" option for the lead.
2. Registration questions: per participant and per team (all field types including file upload), promo or ambassador code.
3. Review and submit: "Register and pay" (60-minute hold, same payment flow) or "Apply" when the competition shortlists.
4. My competitions: Applied · Accepted (pay within 48 hours, countdown, Pay now) · Declined (reason) · Paid · Withdrawn. Every member gets a ticket in their own name.
5. Change members (until the competition starts) and Withdraw (confirm).

Think about: entering three people's details on a phone without pain.
```

### Batch 9 of 23 · My tickets

```text
TickLO app · Batch 9 of 23 · My tickets.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Tickets home: segments Upcoming · In progress · Waitlists · Competitions · Past; tickets grouped by event (poster thumbnail, title, date, "2 tickets"); In progress shows bookings awaiting payment (with timer), in review and rejected; a badge when something needs action; offline banner "No internet. Saved on this phone (updated 5 min ago)".
2. Ticket, the signature screen: navy header (event, date, venue), perforation, big QR on white, holder name, ticket type, ticket code, status Valid, student card note, swipe between the tickets of the order ("1 of 2"), share this ticket's QR with a friend, save the QR image. Screen brightness goes to full automatically.
3. Used and other states: live flip to "Used at 7:42 PM" when the gate scans it; Cancelled; event cancelled.
4. Festival ticket: "This ticket opens" list of sessions, with a tick and the time for each one already entered; the QR stays active for the next session.
5. Empty and past: no tickets yet (Explore events); past tickets dimmed.

Think about: the moment at the gate: a crowd, night or sunlight, one hand, low battery, no internet. The QR must be at most two taps from opening the app.
```

### Batch 10 of 23 · Account

```text
TickLO app · Batch 10 of 23 · Account.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Account home: profile card (photo, name, university, email), my roles (like "Gate volunteer · Winter Gala 2026", "Member · LUMS Music Society"), links: My history, My ambassador page, Your society teams, Register a society, Event day.
2. Edit profile: photo, name, mobile, university (picker with Other), email.
3. My history: timeline of decisions about me (payments approved or rejected, payment reports, team registrations, ambassador applications) with who decided, when and why.
4. Your society teams: each society with my role; Leave (an Owner must hand over first).
5. Settings and help: notifications, Help on WhatsApp, Contact us form, About TickLO, Privacy policy, Terms, app version.
6. Log out (warns that saved tickets are removed from this phone) and Delete my account (what is deleted, confirm, then "Account deletion requested").

Think about: making roles easy to understand for someone who is a student, a gate volunteer and a society member at the same time.
```

### Batch 11 of 23 · Ambassador

```text
TickLO app · Batch 11 of 23 · Ambassador (student side).
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. My ambassador page: every event I promote, totals (tickets brought, money brought, rewards earned), "#1" badges.
2. Promote (one event): my code ALI, my link, Share on WhatsApp (ready Roman Urdu message), Copy, More apps, QR to download, my rank, tickets (online and paper), link opens, reward earned / given / due, milestones progress.
3. Leaderboard: top 10 shown as short names like "Ayesha K.", with my own rank highlighted (organizers can hide it).
4. Share kit: preview of the WhatsApp message with the poster, a QR to show in person.
5. Live cheer: "New ticket! You're #2 now".

Think about: motivating ambassadors honestly; show what counts (approved payments, or only gate scans if the society chose that).
```

---

## Phase B · Event day

### Batch 12 of 23 · Event day hub and gate scanner

```text
TickLO app · Batch 12 of 23 · Event day hub and gate scanner.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Event day hub: events where I have a job, today first. For each event, big job cards: At the gate (green, "Let people in"), At the desk (amber, "Sell paper tickets. Nobody goes in from here"), Ambassador: my link and rank, and session doors I manage. A "Last time" marker on the job this phone did last.
2. First-time guide for a job: 3 steps and 3 tips; "How it works" opens it again.
3. Which door are you at?: Main gate and festival session doors ("Only tickets that include this session"), a "Now" badge on the running session.
4. Gate scanner: full-bleed camera, green ENTRY band ("People go in when the screen turns green" and the door name), animated frame, flashlight, live count (inside / sold, per session), "QR not working? Find by name", a "Just let in on this phone" list with Undo (2 minutes for volunteers), a gate sale switch for unmarked paper tickets (Off / Cash / JazzCash / Easypaisa), Change door. The phone stays awake.
5. Offline: loud red bar "No internet, scan nahi ho rahe", scanning paused.
6. Find by name sheet: search; results with name, mobile ···1234, university, ticket type and status; Let in (logged with my name); Undo for organizers.

Think about: a volunteer with zero training at a crowded gate at night.
```

### Batch 13 of 23 · Scan results

```text
TickLO app · Batch 13 of 23 · Scan results.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, but keep every item below.

Design one full-screen result system with variants. Readable from 2 metres in sunlight, closes after 2 seconds with a draining bar, with sound and haptics. Each reason gets its own icon so volunteers learn them fast.
1. Entry OK (green): holder name, ticket type, and "Printed QWL-0042" for paper tickets.
2. Entry OK with a strong "Check student card" reminder (green).
3. OK: Sufi Night (green, festival session door).
4. Already used at 7:42 PM (red): "This ticket was checked in before", or for paper "This paper ticket was scanned before. It may be a copy."
5. Red variants: Not for this session ("This ticket does not open Sufi Night"), Not valid here ("This ticket is for a different event"), Invalid (cancelled, or a paper ticket voided or returned unsold), Not sold ("Paper ticket QWL-0042 was never sold. Send the guest to the ticket desk."), Not allowed ("You are not a gate volunteer for this event right now").
6. No internet and Could not check (red, "Scan again").
```

### Batch 14 of 23 · Desk sales and session managers

```text
TickLO app · Batch 14 of 23 · Desk sales and session managers.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Desk scanner: amber SELLING band ("Nobody goes in from this screen"), amber frame, my sales count.
2. Sale sheet after scanning a paper ticket: serial, ticket type, price, payment method (Cash / JazzCash / Easypaisa), buyer name and mobile (optional), free pass option, Confirm sale.
3. Sold (amber full screen): "Give the ticket. Entry is at the gate.", Undo.
4. My sales: my serial ranges, sold / free / returned, money I hold by method, list of sales with Undo.
5. My sessions (session manager): the sessions I run with time, seats and check-ins.
6. Session page: attendees and check-in list, answers to the session's questions, teams (accept, or decline with a reason; places left), results (1st, 2nd, 3rd or own labels linked to teams, Publish), export CSV, "Let people in at this door".

Think about: making amber (sell) and green (entry) impossible to confuse.
```

---

## Phase C · Society organizers

### Batch 15 of 23 · Organize home and society

```text
TickLO app · Batch 15 of 23 · Organize home and the society.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Society switcher sheet: societies I run with my role, our public page, Register a society.
2. Organize home for Hamza: "Good evening, Hamza"; At a glance bento (big navy money card: collected online plus paper cash; tiles: tickets sold, payments to check in red, live events, drafts); a to-do list (payments to check, an event TickLO sent back with its reason, the next setup step of a draft, event day today, a report ready to see) or "All caught up"; events in Live and upcoming · Drafts · Past and cancelled, with status dots (green Live, amber Waiting for approval, grey Draft, red Sent back) and red payment badges; "Need help? WhatsApp us".
3. Before the first live event: "How TickLO works" in 3 steps with the current one highlighted.
4. Register a society (steps): name, university, logo (required), LinkedIn (required) and other links, about, society head ("I am the head" or "Someone else": name, email, mobile), proof document, campus ambassador code (optional), review and send.
5. Review states: Waiting for TickLO, Sent back (reason, fix and resubmit), Approved (welcome and first steps: add payment accounts, invite the team, create an event).
6. Invitations: "You are invited to LUMS Music Society as Gate volunteer" (Accept / Decline), and an owner hand-over request (Accept within 7 days).

Think about: a society president who has never used a dashboard and is doing this on a phone between classes.
```

### Batch 16 of 23 · Create and set up an event

```text
TickLO app · Batch 16 of 23 · Create and set up an event.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. What kind of event is this?: 🎟 Single event, 🎪 Festival (sessions inside), 🏆 Competition.
2. Event details: poster upload (preview in its own shape, up to 5 MB), name, description, start and end (Pakistan time), venue, capacity and max tickets per order (not for festivals), "Who can find this event?" (Public: anyone on TickLO / Hidden: only people with the link), payment accounts to use, details asked on each ticket (holder name, university: off / optional / required).
3. Tickets (festivals: "Passes and tickets"): grouped list (passes, tickets for one session, entry, competition entries) and an add / edit sheet: name, price (0 = free), how many, sale window, early bird price until a date, student card required, what it opens (festivals). Fields lock after the first booking (lock icon with the reason).
4. Schedule (festivals): sessions by day with warnings (Poster missing, No way in). Add / edit session: kind, title, banner (required), time, venue, seats, description, included in passes, "How do people get in?" (pass holders and / or its own ticket with price, how many, early bird), "What kind of night?", session managers. Competition settings: individuals or teams, min–max members, fee per team or per member, max teams, registration close, shortlisting, member details asked.
5. Form builder: add fields (all types including CNIC and file upload), required, options, "Show only if…", per participant or per team, templates, copy from another competition, preview. Locked once people have registered.
6. Setup checklist and approval: progress, each step with "Do this now", Send for approval; Waiting for approval ("TickLO is checking your event"); Sent back with the reason; Live.

Think about: making setup feel like five minutes, with smart defaults and one obvious next step.
```

### Batch 17 of 23 · Event overview, sharing and event day setup

```text
TickLO app · Batch 17 of 23 · Event overview, sharing and event day setup.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Event overview by stage: one next-step card on top (the next setup step, Send for approval, "TickLO is checking your event", "4 payments to check", Share your event, Event day, See how it went, or the cancellation reason). Once live: tickets sold by type (bars), money collected, live check-ins, capacity used, paper tickets sold, per-session numbers.
2. Inside an event: navigation between Overview · Setup (Details, Schedule or Competition, Tickets) · Sales (Payments, Attendees, Paper tickets, Ambassadors) · Report (Report, History), plus Switch event and All events.
3. Share event: link and Copy, Share on WhatsApp (the message adapts: "Tickets from Rs 500", free, sold out with waitlist, sale not started, registration open), More apps, Facebook, LinkedIn, a QR with the TickLO mark (save as image, full screen for a stall), and what to share: the whole event or one session.
4. Event day setup: a gate panel and a desk panel, each with who can open it, the link, a QR, Send on WhatsApp (ready Roman Urdu steps), a printable one-page guide and Open; gate volunteers for this event (add from the team, optionally only some session doors); access ends 6 hours after the event.
5. Cancel event (Owner only; type the event name and give a reason; buyers are emailed) and Duplicate event.

Think about: what an organizer needs at 11 PM the night before, and in the middle of the event.
```

### Batch 18 of 23 · Payments and attendees

```text
TickLO app · Batch 18 of 23 · Payments and attendees.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Payments to check: queue with count, filters (To check, Approved, Rejected, All), rows with buyer, amount, tickets and time waiting.
2. Payment review: big zoomable screenshot; expected amount; reference code; transaction ID; sender name; account paid into; uploaded at; tickets and any discount code; student card photo; team entries; Approve or Reject; quick move to the next one (swipe or buttons) with Undo.
3. Possible duplicate: red banner "Same transaction ID as order TL-051177" or "Same screenshot as…", linking the other orders.
4. Reject with a reason: quick reasons (amount does not match, reference code missing, screenshot unclear, money not received) plus own text; the buyer sees it and can upload again.
5. Attendees: search, filters (ticket type, checked in or not, online or paper, session), rows with name, type, status and check-in time, export CSV.
6. Attendee detail: ticket info, form answers, Check in manually (logged with my name), Undo check-in.

Think about: checking 200 payments the night before the event, quickly and without mistakes.
```

### Batch 19 of 23 · Paper tickets

```text
TickLO app · Batch 19 of 23 · Paper tickets.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Paper tickets home: tickets grouped by what they print, "Can still print or sell", batches, sales and cash summary.
2. New batch, steps 1 and 2: which ticket (cards showing what each one prints), then design: template gallery by category (Qawwali / Sufi night, Mushaira / Poetry, Concert / live music, DJ night / party, Gala / Dinner, Theatre / Comedy, Convocation / Farewell, Sports / match, Exhibition / Expo, Trip / Tour, Auto show, Mela / Fun fair, Something else), suggested designs first, My templates.
3. Step 3, "What the ticket says": headline, top line, date, time, place, with a live preview. Optional editor on the phone: select, move, resize, rotate, text with fonts (including Urdu Nastaliq), colours and gradients, shapes, images and the poster, layers, lock and hide, undo and redo. The QR and "Ticket partner: TickLO" cannot be removed; the society logo is placed.
4. Step 4, how many: number with quick picks (50, 100, 200, 500), serial prefix and batch name under More options, a plain summary, then Create, then PDF choices (A4 or A3 sheets with cut marks, or press pages with 3 mm bleed), save or share.
5. Batch detail: tickets by serial (in stock, sold, used, returned, voided), buyer name and mobile, edit the design later (QR codes stay the same), void a serial range with a reason.
6. Sellers and cash: sellers (team member, or outside name and mobile) with serial ranges, mark sold or free by range, returns, money received from each seller, difference, close or reopen a seller's account, printing cost and net.

Think about: a Canva-like editor that is genuinely usable on a phone screen.
```

### Batch 20 of 23 · Ambassadors and promo codes

```text
TickLO app · Batch 20 of 23 · Ambassadors and promo codes (organizer side).
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Ambassadors: tiles (ambassadors, tickets brought, money brought, rewards due) and ranked cards (code, link, link opens, online and paper tickets, counted, money, reward, due, milestones, Send link on WhatsApp).
2. Program settings: reward (none, Rs per ticket, or % of money brought), discount for buyers, when a ticket counts (payment approved, or only when scanned at the gate), leaderboard on or off, take applications, up to 10 milestones.
3. Add an ambassador (team member, or outside name and mobile), edit a code; applications (accept or decline; name, mobile, university, message, record at other events); warning "3 orders from one phone".
4. Promo codes: list (uses, on or off) and a new code sheet: code, Rs off or %, max uses, dates, ticket types, minimum tickets for group deals. A used code can only be turned off.
5. Rewards given: entries (money or a gift note) and earned / given / due per ambassador.

Think about: helping a society run a referral campaign that feels fair and transparent.
```

### Batch 21 of 23 · Report, history, team, accounts, society profile

```text
TickLO app · Batch 21 of 23 · Report, history, team, payment accounts and society profile.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Report: totals, by payment account, by ticket type, orders, paper tickets, ambassadors and promo codes, per-session numbers, printing cost and net; export PDF and CSV.
2. History: timeline of decisions for the society and its events (TickLO reviews, payments, team registrations, ambassador applications) with who, when and the reason.
3. Team: Owner, Members, Gate volunteers; pending invites (revoke); invite by email with a role (Members can only invite Gate volunteers); change role or remove (Owner); Hand over the society (pick a Member, type the society name, they have 7 days to accept, cancel any time); Leave.
4. Payment accounts (Owner only): bank, JazzCash and Easypaisa cards, add / edit sheet, turn on or off.
5. Society profile: logo, name, about, university, links, society head (change), public page link, campus ambassador code (first 30 days).
6. Suspended society: a banner explaining it cannot sell or change anything, and that tickets already sold keep working.

Think about: trust and control for the Owner, without making Members feel locked out.
```

---

## Phase D · TickLO team and system

### Batch 22 of 23 · TickLO admin

```text
TickLO app · Batch 22 of 23 · TickLO admin (internal tool for the TickLO team).
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. Compact and data-dense, still beautiful. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Admin home: waiting items (red after 24 hours), open disputes, possible duplicates, deletion requests, failed emails, events today and tomorrow, yesterday's numbers, weekly overview.
2. Approvals: societies and events queue; detail with proof document, society head, ticket types and earlier history; Approve, or Reject with a reason.
3. Orders: search by order ID, reference code, email, mobile or name; order detail with proofs (image and hash), tickets, scans and audit trail; actions: Approve or Reject payment, Send tickets again, Edit buyer, Mark refunded, Cancel one ticket.
4. Disputes and fraud: open disputes (resolve with a note, organizer contacts), duplicate flags, accounts with 3 or more rejected payments, Suspend.
5. Users, societies and events: search and detail. Users: edit profile, password reset, sign out everywhere, suspend or restore, make admin, society roles, delete (type DELETE). Societies: suspend (optionally cancel upcoming events), lift, delete or bring back, open dashboard as owner. Events: pause or resume sales, unpublish, cancel, delete.
6. More: universities and new university requests (approve, merge, reject), campus ambassadors (code, campus, results), decisions log with filters, audit and email logs (send again), announcement banner on or off.
```

### Batch 23 of 23 · Notifications and system states

```text
TickLO app · Batch 23 of 23 · Notifications and system states.
Same project: follow DESIGN.md and the visual language of the approved hero screens. Light mode, phone portrait, real sample content, no em dashes in any copy. This is a list of requirements, not a wireframe: think it through, merge, split or add screens if that makes the flow better, but keep every item below.

Screens:
1. Notifications inbox: Today and Earlier; payment approved or rejected, hold ends in 10 minutes, waitlist offer, event tomorrow reminder, team accepted or declined, new ambassador ticket; for organizers: payments to check, event approved or sent back; for the TickLO team: new society to review.
2. Push notifications on the lock screen, and an optional live activity for the 60-minute payment hold.
3. Permission primers shown before the system dialog: camera (scanning, student card), photos (payment screenshot), notifications.
4. Patterns: skeleton loading, empty states, toast after a failed action (the form stays filled), offline banner, retry.
5. Edge screens: Not allowed, Update required, invite link expired, maintenance.
6. App icon quick actions (My tickets, Event day) and home-screen widgets (next ticket; payments to check for organizers).

Think about: every message should say what happened and what to do next, in one short sentence.
```

---

## Follow-up prompts (use any time)

### Missing items check

```text
Compare the screens you just made with every item in my last batch prompt. Add each missing item, screen or state, without changing what already works. Then list what you added.
```

### More states for a screen

```text
For the [screen name] screen, add these states in the same style: loading (skeleton), empty, offline, error, success, and a disabled or locked version where it applies.
```

### Push the creativity

```text
Give me two alternative takes on the [screen name] screen with the same content: one calmer and more premium, one bolder and more playful. Keep DESIGN.md, the rules and every element. Add a one-line note on what each take improves.
```

### Make it more premium

```text
Make this screen feel more premium in light mode: more whitespace, fewer borders, clearer hierarchy, one primary action in the thumb zone, softer navy-tinted shadows, and let the poster colour carry the energy. Keep every element.
```

### Android width and large text

```text
Show the [screen name] screen at 360 x 800 (Android) and again with the font scale at 130%. Fix anything that wraps badly, overflows or hides prices, times or actions.
```

### Consistency pass (after a few batches)

```text
Review every screen in this project for consistency: header style, bottom bar, spacing, radii, cards, status pills, buttons, icons, money and date formats, and copy (no em dashes). Fix the screens that drift from DESIGN.md and the hero screens.
```

### Clickable prototype

```text
Connect the screens of the [flow name] flow into a clickable prototype, from the first screen to the last, including the back paths.
```

---

## Coverage checklist

Tick each batch when its screens are designed and checked.

| Done | Batch | Area | Main roles |
|---|---|---|---|
| [ ] | 0 | Hero screens: Explore, Event page, Ticket, Entry OK, Organize home | all |
| [ ] | 1 | Welcome, log in, sign up, Google / Apple, profile, university picker | everyone |
| [ ] | 2 | Explore, event cards, search and filters, societies, society profile | everyone |
| [ ] | 3 | Event page, ambassador link, sold out / paused / cancelled / ended, share, apply as ambassador, waitlist | buyer |
| [ ] | 4 | Festival page, schedule, session page, competition page, results | buyer |
| [ ] | 5 | Choose tickets, ticket forms, promo / ambassador code, review and hold, free tickets | buyer |
| [ ] | 6 | Pay the society, reference code, accounts, upload proof, hold timer, expired | buyer |
| [ ] | 7 | Review mein hai, approved, rejected, decisions on an order, report a problem | buyer |
| [ ] | 8 | Team registration, questions, apply or pay, my competitions, change members, withdraw | buyer |
| [ ] | 9 | My tickets, ticket QR, used / cancelled, festival sessions, offline | buyer |
| [ ] | 10 | Account, edit profile, my history, society teams, settings and help, log out, delete account | everyone |
| [ ] | 11 | My ambassador page, promote, leaderboard, share kit, cheer | ambassador |
| [ ] | 12 | Event day hub, first-time guide, door picker, gate scanner, offline, find by name | gate volunteer |
| [ ] | 13 | Scan results: OK, student card, session OK, already used, not for this session, not valid, invalid, not sold, not allowed, no internet | gate volunteer |
| [ ] | 14 | Desk scanner, sale sheet, sold, my sales, my sessions, session page | seller, session manager |
| [ ] | 15 | Society switcher, Organize home, how TickLO works, register a society, review states, invites and hand-over | organizer |
| [ ] | 16 | Kind of event, details, tickets, schedule and sessions, form builder, checklist and approval | organizer |
| [ ] | 17 | Event overview by stage, event navigation, share event, event day setup, cancel and duplicate | organizer |
| [ ] | 18 | Payments queue, payment review, duplicates, reject with reason, attendees, attendee detail | organizer |
| [ ] | 19 | Paper tickets: home, wizard, editor, how many and PDF, batch detail, sellers and cash | organizer |
| [ ] | 20 | Ambassadors, program settings, applications, promo codes, rewards given | organizer |
| [ ] | 21 | Report, history, team, payment accounts, society profile, suspended state | organizer |
| [ ] | 22 | Admin home, approvals, orders, disputes and fraud, users / societies / events, universities, logs, banner | TickLO team |
| [ ] | 23 | Notifications, push, permission primers, system patterns, edge screens, quick actions and widgets | everyone |
