---
version: alpha
name: TickLO Daylight
description: Light-mode design system for the TickLO native app (Android and iPhone). Bright paper surfaces, deep navy ink, one confident green, event posters as the colour source and the physical ticket as the signature motif.
colors:
  primary: "#0B7D47"
  on-primary: "#FFFFFF"
  primary-pressed: "#096B3C"
  primary-container: "#E3F4EA"
  on-primary-container: "#075C34"
  brand-green: "#0F9D58"
  mint: "#3DDC97"
  ink: "#0B1F3A"
  ink-2: "#16335C"
  on-ink: "#FFFFFF"
  white: "#FFFFFF"
  background: "#F6F8FA"
  surface: "#FFFFFF"
  surface-sunken: "#F1F4F7"
  outline: "#E3E8EF"
  outline-strong: "#C5CED9"
  text-primary: "#0B1F3A"
  text-secondary: "#4A5A6E"
  text-tertiary: "#5F6F83"
  success: "#0B7D47"
  success-container: "#E3F4EA"
  warning: "#8A5A00"
  warning-container: "#FFF3D6"
  info: "#1D4ED8"
  info-container: "#E8EEFD"
  danger: "#C62828"
  danger-container: "#FDECEC"
  neutral: "#546E7A"
  neutral-container: "#EEF1F4"
  amber: "#F5A524"
  on-amber: "#0B1F3A"
  scan-ok: "#0B7D47"
  scan-fail: "#C62828"
  qr-dark: "#0B1F3A"
  qr-light: "#FFFFFF"
typography:
  display-xl:
    fontFamily: Space Grotesk
    fontSize: 44px
    fontWeight: 700
    lineHeight: 48px
    letterSpacing: -0.02em
  display:
    fontFamily: Space Grotesk
    fontSize: 32px
    fontWeight: 700
    lineHeight: 38px
    letterSpacing: -0.02em
  headline:
    fontFamily: Space Grotesk
    fontSize: 24px
    fontWeight: 700
    lineHeight: 30px
    letterSpacing: -0.01em
  title:
    fontFamily: Space Grotesk
    fontSize: 20px
    fontWeight: 700
    lineHeight: 26px
  title-sm:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
  body:
    fontFamily: Inter
    fontSize: 15px
    fontWeight: 400
    lineHeight: 22px
  body-sm:
    fontFamily: Inter
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
  label-lg:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: 600
    lineHeight: 20px
  label:
    fontFamily: Inter
    fontSize: 13px
    fontWeight: 600
    lineHeight: 16px
  overline:
    fontFamily: Inter
    fontSize: 11px
    fontWeight: 700
    lineHeight: 14px
    letterSpacing: 0.12em
  numeric-xl:
    fontFamily: Space Grotesk
    fontSize: 40px
    fontWeight: 700
    lineHeight: 44px
    fontFeature: "tnum"
  numeric:
    fontFamily: Space Grotesk
    fontSize: 20px
    fontWeight: 600
    lineHeight: 24px
    fontFeature: "tnum"
  code:
    fontFamily: Space Grotesk
    fontSize: 22px
    fontWeight: 700
    lineHeight: 28px
    letterSpacing: 0.06em
    fontFeature: "tnum"
  scan-result:
    fontFamily: Space Grotesk
    fontSize: 48px
    fontWeight: 700
    lineHeight: 52px
    letterSpacing: -0.02em
rounded:
  xs: 8px
  sm: 12px
  md: 16px
  lg: 20px
  xl: 24px
  xxl: 32px
  full: 9999px
spacing:
  xxs: 4px
  xs: 8px
  sm: 12px
  md: 16px
  lg: 20px
  xl: 24px
  xxl: 32px
  xxxl: 48px
  screen-margin: 20px
  touch-target: 48px
motion:
  instant: 90ms
  fast: 150ms
  base: 240ms
  slow: 380ms
  celebrate: 900ms
  scan-result-hold: 2000ms
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 20px
  button-primary-pressed:
    backgroundColor: "{colors.primary-pressed}"
    textColor: "{colors.on-primary}"
  button-secondary:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 20px
  button-tonal:
    backgroundColor: "{colors.primary-container}"
    textColor: "{colors.on-primary-container}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 20px
  button-danger:
    backgroundColor: "{colors.danger}"
    textColor: "{colors.white}"
    typography: "{typography.label-lg}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 20px
  chip:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 36px
    padding: 14px
  chip-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.on-ink}"
  input:
    backgroundColor: "{colors.surface-sunken}"
    textColor: "{colors.text-primary}"
    typography: "{typography.body}"
    rounded: "{rounded.md}"
    height: 54px
    padding: 16px
  card:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.xl}"
    padding: 16px
  ticket-card:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.xl}"
    padding: 20px
  ticket-header:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.on-ink}"
    typography: "{typography.headline}"
    rounded: "{rounded.xl}"
    padding: 20px
  money-card:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.on-ink}"
    typography: "{typography.numeric-xl}"
    rounded: "{rounded.xl}"
    padding: 20px
  qr-panel:
    backgroundColor: "{colors.qr-light}"
    textColor: "{colors.qr-dark}"
    rounded: "{rounded.lg}"
    padding: 16px
  status-success:
    backgroundColor: "{colors.success-container}"
    textColor: "{colors.success}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 26px
    padding: 10px
  status-warning:
    backgroundColor: "{colors.warning-container}"
    textColor: "{colors.warning}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 26px
    padding: 10px
  status-info:
    backgroundColor: "{colors.info-container}"
    textColor: "{colors.info}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 26px
    padding: 10px
  status-danger:
    backgroundColor: "{colors.danger-container}"
    textColor: "{colors.danger}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 26px
    padding: 10px
  status-neutral:
    backgroundColor: "{colors.neutral-container}"
    textColor: "{colors.neutral}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 26px
    padding: 10px
  count-badge:
    backgroundColor: "{colors.danger}"
    textColor: "{colors.white}"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    height: 20px
    padding: 6px
  bottom-nav:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.text-secondary}"
    typography: "{typography.label}"
    rounded: "{rounded.xxl}"
    height: 68px
  bottom-nav-active:
    backgroundColor: "{colors.primary-container}"
    textColor: "{colors.on-primary-container}"
  sheet:
    backgroundColor: "{colors.surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.xxl}"
    padding: 24px
  toast:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.on-ink}"
    typography: "{typography.body}"
    rounded: "{rounded.lg}"
    padding: 16px
  band-entry:
    backgroundColor: "{colors.scan-ok}"
    textColor: "{colors.on-primary}"
    typography: "{typography.overline}"
    height: 44px
    padding: 16px
  band-selling:
    backgroundColor: "{colors.amber}"
    textColor: "{colors.on-amber}"
    typography: "{typography.overline}"
    height: 44px
    padding: 16px
  scan-result-ok:
    backgroundColor: "{colors.scan-ok}"
    textColor: "{colors.on-primary}"
    typography: "{typography.scan-result}"
  scan-result-fail:
    backgroundColor: "{colors.scan-fail}"
    textColor: "{colors.white}"
    typography: "{typography.scan-result}"
  sale-result:
    backgroundColor: "{colors.amber}"
    textColor: "{colors.on-amber}"
    typography: "{typography.scan-result}"
---

# TickLO Daylight

## Overview

TickLO is the ticket and gate-entry app for events at Pakistani universities, run by student
societies: concerts, qawwali and sufi nights, mushaira, galas, DJ nights, sports, trips, melas,
convocation and farewell, workshops, talks, tech competitions and multi-day festivals.
Tagline, always spelled exactly: "TickLO se ticket lo, befikar raho!"

**Concept: "Daylight ticket".** A bright, airy, premium light interface where:

1. **Navy ink gives trust.** Money and entry are serious, so text, icons and a few deep "night"
   surfaces (the ticket header, the money card, scanner chrome) are navy. They anchor the light UI
   and give it contrast and drama.
2. **Green is the one confident action.** Primary buttons, selection and success use the darker
   brand green. Nothing else competes with it.
3. **Posters bring the colour.** Societies upload loud, colourful posters (often English and Urdu).
   The chrome stays white and navy so every poster looks great, and each event screen borrows a soft
   ambient tint from its poster.
4. **The physical ticket is the signature.** Perforations, semicircle notches, dashed tear lines,
   stubs and serial-number micro-type appear in the right places (tickets, confirmations, empty
   states), never as decoration everywhere.

Personality: trustworthy like a banking app, joyful like a festival, calm under pressure at a
crowded gate. It must feel like a flagship 2026 app, not a template.

## Colors

- **Layered whites.** Canvas `background` #F6F8FA, cards and sheets pure white `surface`, inputs
  and wells `surface-sunken` #F1F4F7. Depth comes from these layers and hairlines (`outline`),
  not from heavy shadows.
- **Ink.** `ink` #0B1F3A for text, icons and night surfaces; `ink-2` #16335C only as the far end of
  a navy gradient (money card, ticket header). Secondary text #4A5A6E, tertiary #5F6F83 (both pass
  WCAG AA on white and on the canvas).
- **Green.** `primary` #0B7D47 for buttons, links, selected states and success (white text passes
  AA). `brand-green` #0F9D58 is the logo green: the "LO" of the wordmark, the tick, big
  illustrations and progress fills. Never use it for small text on white (3.5:1). `mint` #3DDC97 is
  for accents on navy only.
- **Status tones** (pill = container background + tone text):
  success "Approved", "Valid" · warning "Awaiting payment" · info "Review mein hai" · danger
  "Rejected", "Cancelled" · neutral "Expired", "Used".
- **Job colours with meaning.** Green = entry, let them in. Amber `amber` #F5A524 with navy text =
  selling at the desk, never entry. Red `danger` #C62828 = stop, do not let in.
- **Poster tint.** Event screens sample the poster's dominant colour and use it at 6 to 12% opacity
  as an ambient glow behind the poster and as a faint wash at the top of the screen. Never for text,
  buttons or status.
- **QR codes.** Always `qr-dark` on pure white with a 4-module quiet zone. Never tinted, gradient,
  rounded-module or covered by a logo. (The organizer's share QR may carry the TickLO mark in the
  middle; a ticket QR never does.)

## Typography

- **Space Grotesk Bold** for display, headlines and titles, and for every number that matters:
  prices, totals, timers, counts, reference codes, serials, ranks. Use tabular figures for any number
  that changes.
- **Inter** for everything else. Body 15/22. Nothing below 11px; 13px is the smallest running text.
- **Overline micro-labels** (11px, bold, uppercase, wide tracking) for ticket metadata: ADMIT ONE,
  TICKET TYPE, GATE, DATE, VENUE, SERIAL.
- **Codes** (TL-048213, QWL-0042, promo codes, ambassador code ALI) use the `code` style so they are
  easy to read aloud and copy.
- Roman Urdu phrases use the same Latin fonts. Urdu script (Nastaliq) only appears inside posters
  and in the paper ticket designer.
- Layouts must survive Dynamic Type / font scale up to 130% without hiding prices, times or actions.

## Layout

- **Frames:** phone portrait 390 x 844 (iPhone), also checked at 360 x 800 (common Android).
  Respect safe areas, the home indicator and Android gesture navigation.
- **Grid:** 4px base, 20px screen margins, rhythm of 8 / 12 / 16 / 24 / 32. Sections separated by
  32px; cards in a list 12px apart.
- **Thumb zone first.** The main action sits at the bottom (sticky action bar or bottom sheet).
  The top of the screen is for context and reading.
- **Bottom navigation:** a floating frosted island, 68px tall, 12px above the home indicator, 3 to 5
  tabs that adapt to the person's roles. The active tab shows a soft green pill behind a filled icon.
- **Headers:** large title on first view that collapses into a compact frosted bar on scroll.
- **Organizer and admin data:** stacked rows and cards, never wide tables. Stats in a two-column
  bento with mixed spans. Lists can be filtered with chips and searched.

## Elevation & Depth

- Mostly flat with hairlines. Elevation is reserved for floating things: bottom navigation, sticky
  action bars, sheets, toasts, the open ticket.
- Shadows are navy-tinted and soft:
  level 1 `0 1px 2px rgba(11,31,58,0.06), 0 1px 1px rgba(11,31,58,0.04)`;
  level 2 `0 8px 24px rgba(11,31,58,0.08), 0 2px 6px rgba(11,31,58,0.05)`;
  level 3 (sheets, the active ticket) `0 24px 48px rgba(11,31,58,0.14)`.
- Frosted glass: white at 80 to 88% with 20 to 24px background blur for sticky headers and the
  bottom bar. Over the camera, use navy at 60% instead.
- Scrim behind sheets and dialogs: navy at 40%.

## Shapes

- Radii: 8 (thumbnails, small tiles), 12 (inner elements), 16 (buttons, inputs), 20 (QR panel),
  24 (cards, tickets), 32 (sheet top corners, bottom bar), full pill (chips, badges, status).
  Use smooth continuous corners.
- **Ticket shape:** rounded rectangle with a semicircle notch (10px radius) on each side at the tear
  line and a dashed perforation (1.5px, 6px dash, 6px gap) between the event part and the QR stub.
- **Poster frames follow the poster's own shape** (portrait 4:5, square, landscape 16:9) inside the
  soft tinted backdrop. Never crop the text of a poster.
- **Icons:** rounded line icons, 1.75px stroke at 24px (also 20 and 16), filled variant for the
  active tab. Emoji are welcome as small accents for session kinds (🛠 workshop, 🏆 competition,
  🎤 concert / night, 🎙 talk / panel, 📌 other) and event formats (🎟 single, 🎪 festival,
  🏆 competition).

## Motion & Micro-interactions

- Easing: standard `cubic-bezier(0.2, 0, 0, 1)`; entrances `cubic-bezier(0.05, 0.7, 0.1, 1)`.
  Durations: 150ms taps, 240ms most transitions, 380ms sheets and hero transitions, 900ms
  celebrations.
- **Shared-element transitions:** event card poster grows into the event page hero; a ticket card
  grows into the full ticket.
- **Signature moments:** payment approved: the ticket slides out of a slot with a tick and a short
  burst of green confetti. Valid scan: the frame floods green with a big tick, two short beeps and a
  success haptic. Failed scan: red flood, one long buzz. The 60-minute hold timer drains as a ring.
  Live counts roll up digit by digit.
- Copy buttons morph into a tick with "Copied". Pull to refresh uses the ticket mark.
- Respect Reduce Motion: swap movement for fades. Haptics: light for selection, success for approvals
  and valid scans, error for failures.

## Voice & Content Strategy

- Simple English that a first-year student or a non-technical society member understands at a
  glance. Short sentences. Buttons are verbs: "Get tickets", "Upload screenshot", "Send for
  approval", "Let people in".
- A few Roman Urdu touches where the product already uses them: "Review mein hai", the tagline,
  WhatsApp share messages, "No internet, scan nahi ho rahe".
- **Never use em dashes.** Use a hyphen, an en dash, a colon or the middle dot "·".
- **Formats:** money "Rs 1,500" (no decimals, "Free" for zero) · Pakistan time "Sat, 19 Dec ·
  7:00 PM" · mobile "+92 300 1234567" · CNIC "35202-1234567-1" · universities "LUMS (Lahore)" ·
  reference codes "TL-048213" · paper ticket serials "QWL-0042".
- **Role names:** Owner, Member, Gate volunteer (never "scanner" on screen), Seller, Ambassador,
  Session manager, "TickLO team" for admins.
- **Event status words:** Draft, Waiting for approval, Sent back, Live, Sales paused, Cancelled,
  Ended. Say "Paper tickets", not "printed tickets".
- TickLO is completely free for societies and students. Never show plans, prices, fees or
  commission for TickLO itself.
- **Sample content (use the same people and events everywhere):**
  student Ayesha Khan, LUMS (Lahore) · organizer Hamza Ali, Owner of LUMS Music Society ·
  event "Winter Gala 2026", Sat, 19 Dec · 7:00 PM, Sports Complex, LUMS, tickets General Rs 1,500
  (early bird Rs 1,200 until 10 Dec), Student card Rs 1,000, VIP Rs 3,000 · festival "Aurex 2.0",
  3 days, sessions Sufi Night, AI Workshop (40 seats), Web Development Competition (teams of 2–3,
  Rs 1,500 per team), Startup Panel · ambassador Ali, code ALI, "Ali invited you · Rs 100 off" ·
  society accounts Meezan Bank (title: LUMS Music Society), JazzCash 0300 1234567, Easypaisa
  0345 1234567 · reference code TL-048213 · paper serial QWL-0042.

## Components

- **Event card:** poster in its own shape on a soft tinted backdrop, format badge, title, society ·
  university, date and time, venue, price line ("From Rs 1,200" with an Early bird tag, "Free",
  "Sold out", "12 left"). Variants: hero carousel, standard list card, compact search row, session
  card (sessions inside festivals).
- **Ticket (signature component):** navy header with event title, date, venue and the TickLO mark;
  perforation with notches; white stub with the QR panel; holder name, ticket type and ticket code
  in overline + value pairs; status pill; "1 of 3" pager for tickets in the same order.
- **Sticky action bar:** frosted, summary on the left (price or count), one primary button on the
  right.
- **Hold timer:** ring with mm:ss in `numeric-xl`; amber under 10 minutes, red under 2 minutes.
- **Copy row:** overline label, value in `code` style, Copy button that turns into "Copied".
- **Payment account card:** method slot (Bank, JazzCash, Easypaisa), account title, number with copy,
  selectable as "I paid into this one".
- **Upload tile:** dashed outline, rules (jpg, png or webp, up to 5 MB), preview after picking,
  replace and remove.
- **Status pill** (5 tones), **count badge** (red), **stepper** for order status and event setup.
- **Stat tile and bento,** rolling numbers, small bar charts for "sold by ticket type".
- **Scanner:** full-bleed camera, top band (green ENTRY or amber SELLING), frame with animated
  corners in the band colour, frosted bottom controls (live count, Find by name, flashlight, change
  door).
- **Full-screen results:** green OK, red fail, amber sale. Giant icon, `scan-result` headline, name
  and ticket type, one extra line, a draining bar that closes it after 2 seconds.
- **Sheets and dialogs:** bottom sheets with a grabber; destructive actions ask for confirmation,
  the big ones by typing a word (cancel event, delete, hand over a society).
- **Empty states:** a small geometric illustration made of brand shapes (ticket, tick, QR glyph),
  one sentence, one action.
- **Feedback:** skeletons that match the real layout; a quiet offline banner with "updated 5 min ago"
  on normal screens versus the loud red offline bar on the scanner; navy toasts for action results;
  never a full-page error after sending a form, the form stays filled.

## Do's and Don'ts

**Do**
- One primary action per screen, in the thumb zone.
- Let posters carry the colour; keep the chrome white and navy.
- Show money, times and codes big and unambiguous.
- Design every state: loading, empty, offline, error, success, disabled, locked.
- Pair colour with an icon and words, never colour alone (scan results, status, badges).
- Keep gate screens readable at arm's length in direct sunlight.

**Don't**
- Don't use em dashes anywhere.
- Don't put mint #3DDC97 on white, or brand green #0F9D58 as small text.
- Don't stylise, tint, crop or cover the ticket QR, or place it on a coloured background.
- Don't show card payments, in-app purchases, wallets inside the app, subscriptions, ads or TickLO
  fees.
- Don't use green for anything on gate screens that could be read as "let them in" when it is not.
  Desk sales are amber.
- Don't stretch, recolour or add effects to the TickLO logo (wordmark: "Tick" in navy, "LO" in brand
  green, with a ticket and tick mark).
- Don't design dark mode yet: light mode only.
- No stock photos of people as decoration; real event posters and simple illustrations only.
