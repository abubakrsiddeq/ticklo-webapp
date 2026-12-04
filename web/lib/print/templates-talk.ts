/**
 * D-126: "Talk / Chai Bethak" printed-ticket templates. Speaker evenings (chai bethak, fireside
 * chats, panels, podcasts, youth club talks) with a three-guest lineup the organizer types in
 * "What the ticket says" ({{guest_one}}, {{guest_one_role}} …). Same rules as every template:
 * one QR, the fixed-size "Ticket partner: TickLO" logo, a society-logo slot and the tear-off
 * stub. All artwork is original vector art.
 */
import type { Layer } from "./design";
import type { TicketTemplate } from "./templates";
import { bars, brand, circle, design, dotGrid, ellipse, image, line, linear, path, qr, rect, stub, text } from "./template-kit";

// ---------------------------------------------------------------------------
// Icons and helpers
// ---------------------------------------------------------------------------

/** A cup of chai on a saucer with three wisps of steam. */
const CUP =
  "M30 92H152V128C152 166 124 190 91 190C58 190 30 166 30 128Z " +
  "M152 104H166C186 104 198 118 198 134C198 154 182 166 162 166H146V150H162C172 150 180 144 180 134C180 124 174 120 166 120H152Z " +
  "M8 196H174C174 200 170 204 162 204H20C12 204 8 200 8 196Z " +
  "M58 8C46 26 70 40 58 66L68 70C82 42 56 28 68 12Z M90 0C78 22 104 38 90 70L100 74C116 40 88 24 100 4Z M122 8C110 26 134 40 122 66L132 70C146 42 120 28 132 12Z";
const PIN = `M12 0C5.4 0 0 5.4 0 12C0 21 12 32 12 32S24 21 24 12C24 5.4 18.6 0 12 0Z${circle(12, 12, 4.5)}`;
const FLAME =
  "M50 0C62 30 92 48 92 88C92 118 74 140 50 140C26 140 8 118 8 88C8 64 20 50 30 38C32 56 38 66 46 70C40 46 42 20 50 0Z";
const FLAME_INNER = "M50 62C56 78 70 88 70 106C70 122 61 132 50 132C39 132 30 122 30 106C30 94 37 86 42 80C43 90 46 95 50 97C48 84 48 72 50 62Z";
const MIC =
  "M80 0h40a20 20 0 0 1 20 20v80a20 20 0 0 1-20 20H80a20 20 0 0 1-20-20V20A20 20 0 0 1 80 0Z M40 90h12c0 30 20 50 48 50s48-20 48-50h12c0 36-24 60-54 62v26h30v12H70v-12h30v-26c-30-2-54-26-54-62Z";

/** Thin grid lines (one path). */
function gridLines(w: number, h: number, gap: number): string {
  let d = "";
  for (let x = 0; x < w; x += gap) d += `M${x} 0h2v${h}h-2Z`;
  for (let y = 0; y < h; y += gap) d += `M0 ${y}h${w}v2H0Z`;
  return d;
}

/** The three guests: name and role, each with the words printed until the organizer types theirs. */
const GUESTS = [
  { name: "{{guest_one|Speaker Name}}", role: "{{guest_one_role|KEYNOTE SPEAKER}}" },
  { name: "{{guest_two|Guest Name}}", role: "{{guest_two_role|SPECIAL GUEST}}" },
  { name: "{{guest_three|Host Name}}", role: "{{guest_three_role|HOST}}" },
] as const;

interface GuestStyle {
  nameFont: string;
  nameSize: number;
  nameColour: string;
  roleColour: string;
  roleSize?: number;
  roleGap?: number; // name top → role top
}

/** One guest's name and role at (x, y), both shrinking to one line. */
function guest(i: number, x: number, y: number, width: number, s: GuestStyle): Layer[] {
  const roleSize = s.roleSize ?? 18;
  const g = GUESTS[i];
  return [
    text(`guest-${i + 1}-name`, g.name, x, y, width, s.nameSize, s.nameFont, s.nameColour, { fitHeight: Math.round(s.nameSize * 1.25), name: `Guest ${i + 1} name` }),
    text(`guest-${i + 1}-role`, g.role, x, y + (s.roleGap ?? Math.round(s.nameSize * 1.4)), width, roleSize, "poppins-600", s.roleColour, {
      uppercase: true,
      letterSpacing: 3,
      fitHeight: Math.round(roleSize * 1.35),
      name: `Guest ${i + 1} role`,
    }),
  ];
}

/** Society logo slot – prints only when the society has a logo. */
const logo = (x: number, y: number, size: number, plate?: string): Layer =>
  image("logo", "{{logo}}", x, y, size, size, { fit: "contain", cornerRadius: plate ? size / 2 : 0, plate, name: "Society logo" });

/** White card behind the QR on dark tickets. */
const qrPlate = (fill = "#FFFFFF"): Layer => rect("qr-plate", 1030, 50, 330, 400, fill, { cornerRadius: 20, name: "QR background" });

// ---------------------------------------------------------------------------
// Templates
// ---------------------------------------------------------------------------

const LIME = "#D4FF3A";
const CORAL = "#FF7A59";
const CREAM = "#FFE8D6";
const ORANGE = "#FF6B2C";
const MINT = "#5EF2B4";
const INDIGO = "#4338CA";
const AMBER = "#FFB347";

export const TALK_TEMPLATES: TicketTemplate[] = [
  {
    key: "talk-chai-bethak",
    name: "Chai Bethak",
    category: "talk",
    design: design(linear(20, [0, "#3B0A8C"], [0.5, "#6425D6"], [1, "#4A12A8"]), [
      ellipse("glow", 480, -380, 900, 700, linear(90, [0, "rgba(212,255,58,0.22)"], [1, "rgba(212,255,58,0)"]), { name: "Glow" }),
      path("dots", dotGrid(1380, 650, 36, 3), [1380, 650], 0, 0, 1380, 650, "#FFFFFF", { opacity: 0.06, name: "Dots" }),
      path("cup", CUP, [200, 206], 836, 130, 150, 154, LIME, { opacity: 0.13, name: "Chai cup" }),
      text("society", "{{society}}", 70, 48, 820, 24, "poppins-600", LIME, { uppercase: true, letterSpacing: 3, fitHeight: 32 }),
      logo(930, 34, 70, "#FFFFFF"),
      line("rule", 70, 100, 840, "#FFFFFF", 2, { opacity: 0.22 }),
      text("kicker", "EVENING SPECIAL", 70, 120, 560, 22, "poppins-600", "#FFFFFF", { letterSpacing: 8, opacity: 0.85 }),
      text("urdu", "چائے بیٹھک", 640, 92, 360, 34, "nastaliq-700", "#FFFFFF", { align: "right", opacity: 0.5, name: "Urdu" }),
      text("title", "{{event_name}}", 70, 156, 930, 104, "grotesk-700", LIME, { uppercase: true, lineHeight: 1.0, fitHeight: 118 }),
      rect("date-chip", 70, 292, 320, 64, LIME, { cornerRadius: 32 }),
      text("date", "{{date}}", 70, 308, 320, 28, "poppins-800", "#2A0866", { align: "center" }),
      rect("time-chip", 405, 292, 240, 64, "rgba(0,0,0,0)", { stroke: LIME, strokeWidth: 3, cornerRadius: 32 }),
      text("time", "{{time}}", 405, 308, 240, 28, "poppins-600", "#FFFFFF", { align: "center" }),
      rect("price-chip", 660, 292, 340, 64, "rgba(255,255,255,0.14)", { cornerRadius: 32 }),
      text("price", "{{ticket_type}} · {{price}}", 670, 310, 320, 26, "poppins-600", "#FFFFFF", { align: "center" }),
      path("pin", PIN, [24, 32], 72, 380, 24, 32, LIME, { name: "Pin" }),
      text("venue", "{{venue}}", 110, 377, 890, 28, "poppins-600", "#FFFFFF", { opacity: 0.92, fitHeight: 36 }),
      rect("lineup-bg", 70, 440, 930, 150, "rgba(16,4,46,0.5)", { cornerRadius: 18, name: "Lineup background" }),
      rect("lineup-bar", 70, 440, 10, 150, LIME, { cornerRadius: 5, name: "Lineup accent" }),
      line("lineup-div-1", 400, 470, 90, "#FFFFFF", 2, { rotation: 90, opacity: 0.2 }),
      line("lineup-div-2", 690, 470, 90, "#FFFFFF", 2, { rotation: 90, opacity: 0.2 }),
      ...guest(0, 110, 478, 270, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: LIME }),
      ...guest(1, 420, 478, 250, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: LIME }),
      ...guest(2, 710, 478, 270, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: LIME }),
      qrPlate(),
      qr("#2A0866"),
      brand("dark", 1050, 495),
      ...stub({ bg: "#1C0A45", ink: "#FFFFFF", accent: LIME, title: "grotesk-700", body: "poppins-600", rule: "rgba(212,255,58,0.55)", perf: LIME }),
    ]),
  },
  {
    key: "talk-spotlight",
    name: "Speaker Spotlight",
    category: "talk",
    design: design(linear(90, [0, "#16131F"], [1, "#07070C"]), [
      path("cone", "M150 0H210L360 650H0Z", [360, 650], 640, 0, 360, 650, linear(90, [0, "rgba(255,214,165,0.30)"], [1, "rgba(255,214,165,0)"]), { name: "Spotlight" }),
      ellipse("floor", 600, 560, 440, 110, "rgba(255,214,165,0.10)", { name: "Spotlight floor" }),
      text("society", "{{society}}", 70, 52, 540, 20, "poppins-600", CREAM, { uppercase: true, letterSpacing: 4, opacity: 0.65, fitHeight: 28 }),
      text("kicker", "SPEAKER SESSION", 70, 88, 540, 22, "poppins-600", CORAL, { letterSpacing: 8 }),
      text("title", "{{event_name}}", 70, 124, 560, 84, "playfair-700", "#FFFFFF", { lineHeight: 1.05, fitHeight: 180 }),
      line("rule", 72, 322, 80, CORAL, 6, { lineCap: "round" }),
      text("date", "{{date}}", 70, 346, 560, 30, "poppins-600", "#FFFFFF"),
      text("time", "{{time}}", 70, 390, 560, 26, "poppins-400", CREAM, { opacity: 0.85 }),
      text("venue", "{{venue}}", 70, 428, 560, 24, "poppins-400", CREAM, { opacity: 0.7, fitHeight: 60 }),
      rect("price-chip", 70, 520, 380, 64, CORAL, { cornerRadius: 12 }),
      text("price", "{{ticket_type}} · {{price}}", 80, 538, 360, 26, "poppins-800", "#1A0B05", { align: "center" }),
      logo(536, 516, 72, "#FFFFFF"),
      text("lineup-label", "ON STAGE", 660, 58, 340, 18, "poppins-600", CORAL, { letterSpacing: 6 }),
      text("num-1", "01", 660, 110, 60, 18, "grotesk-700", CORAL, { name: "Number" }),
      ...guest(0, 660, 136, 340, { nameFont: "playfair-700", nameSize: 32, nameColour: "#FFFFFF", roleColour: CREAM, roleGap: 46 }),
      line("row-div-1", 660, 236, 340, "#FFFFFF", 2, { opacity: 0.15 }),
      text("num-2", "02", 660, 258, 60, 18, "grotesk-700", CORAL, { name: "Number" }),
      ...guest(1, 660, 284, 340, { nameFont: "playfair-700", nameSize: 32, nameColour: "#FFFFFF", roleColour: CREAM, roleGap: 46 }),
      line("row-div-2", 660, 384, 340, "#FFFFFF", 2, { opacity: 0.15 }),
      text("num-3", "03", 660, 406, 60, 18, "grotesk-700", CORAL, { name: "Number" }),
      ...guest(2, 660, 432, 340, { nameFont: "playfair-700", nameSize: 32, nameColour: "#FFFFFF", roleColour: CREAM, roleGap: 46 }),
      qrPlate(),
      qr("#16131F"),
      brand("dark", 1050, 495),
      ...stub({ bg: CREAM, ink: "#1A0B05", accent: "#D9480F", title: "playfair-700", body: "poppins-600", rule: "#F4A27E" }),
    ]),
  },
  {
    key: "talk-podcast",
    name: "Podcast Live",
    category: "talk",
    design: design("#FFF6E9", [
      path("mic", MIC, [200, 200], 790, 150, 210, 210, ORANGE, { opacity: 0.08, name: "Microphone" }),
      rect("on-air", 70, 52, 150, 46, "#E5383B", { cornerRadius: 23, name: "On air" }),
      ellipse("on-air-dot", 90, 68, 14, 14, "#FFFFFF", { name: "On air dot" }),
      text("on-air-text", "ON AIR", 112, 63, 100, 20, "poppins-800", "#FFFFFF", { letterSpacing: 3 }),
      text("kicker", "LIVE PODCAST RECORDING", 240, 62, 640, 20, "poppins-600", "#111111", { letterSpacing: 6, opacity: 0.7 }),
      logo(930, 36, 70, "#FFFFFF"),
      text("title", "{{event_name}}", 70, 120, 930, 124, "bebas-400", "#111111", { uppercase: true, lineHeight: 0.95, fitHeight: 120 }),
      text("society", "Hosted by {{society}}", 70, 254, 550, 24, "poppins-400", "#4B4B4B", { italic: true, fitHeight: 32 }),
      rect("price-chip", 640, 244, 360, 52, "#111111", { cornerRadius: 26 }),
      text("price", "{{ticket_type}} · {{price}}", 650, 257, 340, 22, "poppins-600", "#FFFFFF", { align: "center" }),
      text("date-label", "DATE", 70, 314, 260, 16, "poppins-800", ORANGE, { letterSpacing: 4 }),
      text("date", "{{date}}", 70, 338, 290, 26, "poppins-600", "#111111"),
      text("time-label", "TIME", 380, 314, 200, 16, "poppins-800", ORANGE, { letterSpacing: 4 }),
      text("time", "{{time}}", 380, 338, 200, 26, "poppins-600", "#111111"),
      text("venue-label", "VENUE", 600, 314, 300, 16, "poppins-800", ORANGE, { letterSpacing: 4 }),
      text("venue", "{{venue}}", 600, 338, 400, 26, "poppins-600", "#111111", { fitHeight: 34 }),
      path("wave", bars(930, 46, 62, 4), [930, 46], 70, 392, 930, 46, ORANGE, { opacity: 0.55, name: "Sound wave" }),
      rect("card-1-shadow", 76, 466, 300, 124, "#111111", { cornerRadius: 14, name: "Card shadow" }),
      rect("card-1", 70, 460, 300, 124, "#FFFFFF", { stroke: "#111111", strokeWidth: 3, cornerRadius: 14, name: "Guest card" }),
      rect("card-2-shadow", 389, 466, 300, 124, "#111111", { cornerRadius: 14, name: "Card shadow" }),
      rect("card-2", 383, 460, 300, 124, "#FFFFFF", { stroke: "#111111", strokeWidth: 3, cornerRadius: 14, name: "Guest card" }),
      rect("card-3-shadow", 702, 466, 300, 124, "#111111", { cornerRadius: 14, name: "Card shadow" }),
      rect("card-3", 696, 460, 300, 124, "#FFFFFF", { stroke: "#111111", strokeWidth: 3, cornerRadius: 14, name: "Guest card" }),
      ...guest(0, 92, 486, 256, { nameFont: "poppins-800", nameSize: 28, nameColour: "#111111", roleColour: ORANGE, roleSize: 17 }),
      ...guest(1, 405, 486, 256, { nameFont: "poppins-800", nameSize: 28, nameColour: "#111111", roleColour: ORANGE, roleSize: 17 }),
      ...guest(2, 718, 486, 256, { nameFont: "poppins-800", nameSize: 28, nameColour: "#111111", roleColour: ORANGE, roleSize: 17 }),
      rect("qr-frame", 1036, 56, 318, 390, "#FFFFFF", { stroke: "#111111", strokeWidth: 3, cornerRadius: 18, name: "QR frame" }),
      qr("#111111"),
      brand("light", 1050, 495),
      ...stub({ bg: "#111111", ink: "#FFFFFF", accent: "#FF8A3D", title: "bebas-400", body: "poppins-600", rule: "#5A5A5A", perf: ORANGE }),
    ]),
  },
  {
    key: "talk-youth-club",
    name: "Youth Club Talk",
    category: "talk",
    design: design(linear(30, [0, "#022C22"], [1, "#065F46"]), [
      path("grid", gridLines(1380, 650, 40), [1380, 650], 0, 0, 1380, 650, "#FFFFFF", { opacity: 0.04, name: "Grid" }),
      ellipse("ring", 700, -240, 520, 520, "rgba(0,0,0,0)", { stroke: MINT, strokeWidth: 36, opacity: 0.14, name: "Ring" }),
      ellipse("ring-small", 880, -60, 200, 200, "rgba(0,0,0,0)", { stroke: MINT, strokeWidth: 14, opacity: 0.2, name: "Ring" }),
      text("kicker", "YOUTH CLUB TALK", 70, 54, 780, 22, "poppins-600", MINT, { letterSpacing: 8 }),
      logo(930, 34, 70, "#FFFFFF"),
      text("title", "{{event_name}}", 70, 94, 840, 92, "montserrat-800", "#FFFFFF", { lineHeight: 1.0, fitHeight: 184 }),
      text("society", "{{society}}", 70, 290, 930, 24, "poppins-600", MINT, { opacity: 0.9, fitHeight: 32 }),
      rect("info", 70, 336, 930, 72, "rgba(255,255,255,0.08)", { stroke: "rgba(94,242,180,0.35)", strokeWidth: 2, cornerRadius: 14, name: "Info strip" }),
      text("date", "{{date}}", 98, 357, 300, 26, "poppins-600", "#FFFFFF"),
      line("info-div-1", 410, 352, 40, MINT, 2, { rotation: 90, opacity: 0.4 }),
      text("time", "{{time}}", 432, 357, 190, 26, "poppins-600", "#FFFFFF"),
      line("info-div-2", 636, 352, 40, MINT, 2, { rotation: 90, opacity: 0.4 }),
      text("venue", "{{venue}}", 658, 357, 322, 26, "poppins-600", "#FFFFFF", { fitHeight: 34 }),
      line("guest-line-1", 70, 444, 296, MINT, 4, { name: "Guest accent" }),
      line("guest-line-2", 387, 444, 296, MINT, 4, { name: "Guest accent" }),
      line("guest-line-3", 704, 444, 296, MINT, 4, { name: "Guest accent" }),
      ...guest(0, 70, 464, 296, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: MINT }),
      ...guest(1, 387, 464, 296, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: MINT }),
      ...guest(2, 704, 464, 296, { nameFont: "poppins-800", nameSize: 30, nameColour: "#FFFFFF", roleColour: MINT }),
      text("price", "{{ticket_type}} · {{price}}", 70, 560, 700, 26, "poppins-800", MINT),
      qrPlate(),
      qr("#022C22"),
      brand("dark", 1050, 495),
      ...stub({ bg: "#ECFDF5", ink: "#022C22", accent: "#047857", title: "montserrat-800", body: "poppins-600", rule: "#6EE7B7" }),
    ]),
  },
  {
    key: "talk-panel",
    name: "Panel Discussion",
    category: "talk",
    design: design("#FFFFFF", [
      rect("band", 0, 0, 24, 650, INDIGO, { name: "Band" }),
      ellipse("shape-1", 620, -220, 380, 380, "#EEF2FF", { name: "Shape" }),
      ellipse("shape-2", 780, -100, 200, 200, "#C7D2FE", { opacity: 0.6, name: "Shape" }),
      path("dots", dotGrid(300, 120, 30, 3), [300, 120], 700, 190, 300, 120, INDIGO, { opacity: 0.12, name: "Dots" }),
      text("kicker", "PANEL DISCUSSION", 80, 60, 460, 22, "montserrat-800", INDIGO, { letterSpacing: 6 }),
            logo(930, 36, 70, "#FFFFFF"),
      text("title", "{{event_name}}", 80, 102, 800, 80, "montserrat-800", "#0F172A", { lineHeight: 1.05, fitHeight: 172 }),
      text("society", "Hosted by {{society}}", 80, 288, 540, 24, "poppins-400", "#475569", { fitHeight: 32 }),
      rect("price-chip", 640, 276, 360, 50, "#EEF2FF", { stroke: "#C7D2FE", strokeWidth: 2, cornerRadius: 25 }),
      text("price", "{{ticket_type}} · {{price}}", 650, 289, 340, 22, "poppins-800", INDIGO, { align: "center" }),
      text("lineup-label", "THE PANEL", 80, 340, 400, 16, "poppins-800", "#64748B", { letterSpacing: 5 }),
      ellipse("seat-1", 80, 374, 60, 60, "#EEF2FF", { name: "Seat" }),
      text("seat-1-num", "01", 80, 393, 60, 20, "grotesk-700", INDIGO, { align: "center", name: "Number" }),
      ellipse("seat-2", 390, 374, 60, 60, "#EEF2FF", { name: "Seat" }),
      text("seat-2-num", "02", 390, 393, 60, 20, "grotesk-700", INDIGO, { align: "center", name: "Number" }),
      ellipse("seat-3", 700, 374, 60, 60, "#EEF2FF", { name: "Seat" }),
      text("seat-3-num", "03", 700, 393, 60, 20, "grotesk-700", INDIGO, { align: "center", name: "Number" }),
      ...guest(0, 154, 376, 220, { nameFont: "poppins-800", nameSize: 24, nameColour: "#0F172A", roleColour: INDIGO, roleSize: 15, roleGap: 34 }),
      ...guest(1, 464, 376, 220, { nameFont: "poppins-800", nameSize: 24, nameColour: "#0F172A", roleColour: INDIGO, roleSize: 15, roleGap: 34 }),
      ...guest(2, 774, 376, 226, { nameFont: "poppins-800", nameSize: 24, nameColour: "#0F172A", roleColour: INDIGO, roleSize: 15, roleGap: 34 }),
      rect("info-bar", 80, 472, 920, 120, "#0F172A", { cornerRadius: 16, name: "Info bar" }),
      text("date-label", "DATE", 112, 496, 280, 15, "poppins-800", "#A5B4FC", { letterSpacing: 4 }),
      text("date", "{{date}}", 112, 522, 290, 26, "poppins-600", "#FFFFFF"),
      text("time-label", "TIME", 420, 496, 160, 15, "poppins-800", "#A5B4FC", { letterSpacing: 4 }),
      text("time", "{{time}}", 420, 522, 170, 26, "poppins-600", "#FFFFFF"),
      text("venue-label", "VENUE", 610, 496, 360, 15, "poppins-800", "#A5B4FC", { letterSpacing: 4 }),
      text("venue", "{{venue}}", 610, 522, 365, 26, "poppins-600", "#FFFFFF", { fitHeight: 60 }),
      rect("qr-frame", 1036, 56, 318, 390, "#FFFFFF", { stroke: "#C7D2FE", strokeWidth: 3, cornerRadius: 18, name: "QR frame" }),
      qr("#0F172A"),
      brand("light", 1050, 495),
      ...stub({ bg: "#EEF2FF", ink: "#0F172A", accent: INDIGO, title: "montserrat-800", body: "poppins-600", rule: "#A5B4FC" }),
    ]),
  },
  {
    key: "talk-fireside",
    name: "Fireside Chat",
    category: "talk",
    design: design(linear(90, [0, "#2B1105"], [1, "#120703"]), [
      ellipse("fire-glow", -120, 330, 1300, 700, linear(270, [0, "rgba(255,122,24,0.30)"], [0.6, "rgba(255,122,24,0.06)"], [1, "rgba(255,122,24,0)"]), { name: "Glow" }),
      path("flame", FLAME, [100, 140], 850, 130, 143, 200, linear(270, [0, "#FF7A18"], [1, "#FFD166"]), { opacity: 0.85, name: "Flame" }),
      path("flame-inner", FLAME_INNER, [100, 140], 850, 130, 143, 200, "#FFF1C1", { opacity: 0.7, name: "Flame" }),
      text("kicker", "FIRESIDE CHAT", 70, 58, 760, 22, "poppins-600", AMBER, { letterSpacing: 8 }),
      logo(930, 34, 70, "#FFFFFF"),
      text("title", "{{event_name}}", 70, 98, 750, 88, "playfair-700", "#FCEBD5", { lineHeight: 1.05, fitHeight: 186 }),
      text("society", "An evening with {{society}}", 70, 298, 760, 24, "poppins-400", "#FCEBD5", { italic: true, opacity: 0.75, fitHeight: 32 }),
      text("date", "{{date}}  ·  {{time}}", 70, 346, 760, 28, "poppins-600", "#FFFFFF"),
      text("venue", "{{venue}}", 70, 388, 760, 24, "poppins-400", "#FCEBD5", { opacity: 0.75, fitHeight: 32 }),
      text("lineup-label", "IN CONVERSATION", 70, 446, 400, 16, "poppins-800", AMBER, { letterSpacing: 5 }),
      ...guest(0, 70, 474, 290, { nameFont: "poppins-800", nameSize: 28, nameColour: "#FCEBD5", roleColour: AMBER, roleSize: 16, roleGap: 38 }),
      text("x-1", "×", 360, 470, 20, 30, "poppins-400", AMBER, { align: "center", opacity: 0.7, name: "Divider" }),
      ...guest(1, 385, 474, 290, { nameFont: "poppins-800", nameSize: 28, nameColour: "#FCEBD5", roleColour: AMBER, roleSize: 16, roleGap: 38 }),
      text("x-2", "×", 675, 470, 20, 30, "poppins-400", AMBER, { align: "center", opacity: 0.7, name: "Divider" }),
      ...guest(2, 700, 474, 300, { nameFont: "poppins-800", nameSize: 28, nameColour: "#FCEBD5", roleColour: AMBER, roleSize: 16, roleGap: 38 }),
      text("price", "{{ticket_type}} · {{price}}", 70, 570, 700, 24, "poppins-800", AMBER),
      qrPlate("#FCEBD5"),
      qr("#2B1105"),
      brand("dark", 1050, 495),
      ...stub({ bg: "#FCEBD5", ink: "#2B1105", accent: "#C2410C", title: "playfair-700", body: "poppins-600", rule: "#F0B37E" }),
    ]),
  },
];
