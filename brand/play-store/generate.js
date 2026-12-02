// Builds the Google Play phone screenshots (1080 x 1920, 9:16 PNG) from the
// Stitch designs in design/phase-a-b. Run from the repo root:
//   node brand/play-store/generate.js
// Output: brand/play-store/screenshots/*.png
//
// Same shots in an iPhone frame for the App Store, one set per App Store Connect display slot:
//   node brand/play-store/generate.js --ios        6.9" slot, 1290 x 2796 PNG
//   node brand/play-store/generate.js --ios=6.3    6.1"/6.3" slot, 1206 x 2622 PNG
// Output: brand/app-store/screenshots/<slot>/*.png
//
// --bare (with --ios) renders only the iPhone, on a transparent background at 2x, for
// brand/app-store/banners.js. --only=01-explore,... limits the shots, --out=<dir> sets the folder.
const fs = require('fs');
const path = require('path');
const { chromium } = require('../../web/node_modules/playwright');
const QRCode = require('../../web/node_modules/qrcode');

const ROOT = path.resolve(__dirname, '../..');
const DESIGNS = path.join(ROOT, 'design/phase-a-b/stitch_ticklo_onboarding_and_authentication_flow');
const IOS_ARG = process.argv.find((a) => a === '--ios' || a.startsWith('--ios='));
const IOS = Boolean(IOS_ARG);
// App Store Connect only accepts these exact pixel sizes per slot.
const IOS_SIZES = { '6.9': [1290, 2796], '6.3': [1206, 2622] };
const IOS_SLOT = IOS ? (IOS_ARG.split('=')[1] || '6.9') : null;
if (IOS && !IOS_SIZES[IOS_SLOT]) throw new Error(`--ios=${IOS_SLOT}: use one of ${Object.keys(IOS_SIZES).join(', ')}`);
const argVal = (name) => (process.argv.find((a) => a.startsWith(`--${name}=`)) || '').split('=')[1];
const BARE = IOS && process.argv.includes('--bare');
const ONLY = argVal('only') ? argVal('only').split(',') : null;
const OUT = argVal('out') ? path.resolve(argVal('out'))
  : IOS ? path.join(ROOT, 'brand/app-store/screenshots', IOS_SLOT + 'in') : path.join(__dirname, 'screenshots');
const TMP = path.join(__dirname, BARE ? '.build-bare' : IOS ? '.build-ios' : '.build');
const MARK = 'data:image/png;base64,' + fs.readFileSync(path.join(ROOT, 'brand/logo/ticklo-mark.png')).toString('base64');

// Layout is done on a 1080 px wide canvas. iOS is taller (App Store 6.9" ratio) and the
// whole canvas is scaled up to 1290 x 2796 when it is captured.
const [OUT_W, OUT_H] = IOS ? IOS_SIZES[IOS_SLOT] : [1080, 1920];
const W = 1080, ZOOM = OUT_W / W, H = Math.round(OUT_H / ZOOM);
// Android: phone body width and bezel in canvas px. iPhone: metal rim + black bezel.
const PHONE_W = IOS ? 780 : 640, RIM = IOS ? 5 : 0, BEZEL = IOS ? 13 : 11, FRAME = RIM + BEZEL;
// design viewport, status bar and nav bar (iOS: home indicator strip) in CSS px
const VW = 390, VH = IOS ? 844 : 800, SB = IOS ? 54 : 28, NB = IOS ? 34 : 40;
const SCALE = (PHONE_W - FRAME * 2) / VW;
const PHONE_H = Math.round(VH * SCALE + FRAME * 2);
const PHONE_TOP = H - PHONE_H - (IOS ? 95 : 70);
const SCREEN_R = IOS ? Math.round(53 * SCALE) : 56;   // iPhone display corner radius is about 53 pt at 390 wide
// Chip tops in SHOTS are set against the Android layout; move them onto the same spot of the iPhone screen.
const chipTop = (top) => {
  if (!IOS) return top;
  const aScale = (640 - 22) / 390, aScreenTop = 1920 - Math.round(800 * aScale + 22) - 70 + 11;
  return Math.round(PHONE_TOP + FRAME + ((top - aScreenTop) / aScale + (SB - 28)) * SCALE);
};

// Themes alternate light, dark, light... (index 0 is light).
// chip: floating callout next to the phone. side left|right, top in canvas px.
const SHOTS = [
  { file: '01-explore', screen: '8._explore_home', pill: 'TickLO', mark: true,
    title: 'Every campus event,<br>in <em>one app.</em>',
    sub: 'Concerts, festivals and competitions from verified university societies.',
    chip: { icon: 'verified', title: 'Verified societies', text: 'Every event is checked', side: 'left', top: 1590 } },
  { file: '02-event-page', screen: '14._event_page', pill: 'Event pages',
    title: 'Know the event<br><em>before you go.</em>',
    sub: 'Date, venue, tickets and the society behind it, all in one place.',
    chip: { icon: 'calendar_add_on', title: 'Sat, 19 Dec', text: 'Add it to your calendar', side: 'right', top: 1180 } },
  { file: '03-digital-ticket', screen: '46._ticket_signature_qr', pill: 'Digital tickets',
    title: 'Your ticket<br>works <em>offline.</em>',
    sub: 'Show your QR at the gate, even when there is no internet.',
    chip: { icon: 'wifi_off', title: 'No internet?', text: 'Your QR still works', side: 'left', top: 1160 } },
  { file: '04-pay-society', screen: '30._pay_the_society', pill: 'Direct payments',
    title: 'Pay the society<br><em>directly.</em>',
    sub: 'Money goes straight to the society\'s verified account.',
    chip: { icon: 'savings', title: 'Rs 0 booking fee', text: 'TickLO is free', side: 'left', top: 1600 } },
  { file: '05-festivals', screen: '20._festival_page_aurex_2.0', pill: 'Festivals', scroll: { heading: 'Aurex 2.0', offset: 230 },
    title: 'Big festivals,<br>one <em>simple pass.</em>',
    sub: 'Pick an all-access pass, a single day or just the session you want.',
    chip: { icon: 'confirmation_number', title: '20 sessions', text: 'One all-access pass', side: 'left', top: 760 } },
  { file: '06-competitions', screen: '23._competition_page', pill: 'Competitions',
    title: 'Compete with<br><em>your team.</em>',
    sub: 'See the rules, register your team and track your application.',
    chip: { icon: 'emoji_events', title: 'Past winners', text: 'See last year\'s podium', side: 'right', top: 1390 } },
  { file: '07-societies', screen: '12._societies_directory', pill: 'Verified societies',
    title: 'Only societies<br>you can <em>trust.</em>',
    sub: 'Every society and event is checked by TickLO before it goes live.',
    chip: { icon: 'verified_user', title: 'Checked by TickLO', text: 'Before it goes live', side: 'right', top: 1560 } },
  { file: '08-gate-scanner', screen: '64._gate_scanner', pill: 'For society teams',
    title: 'Fast entry<br>at the <em>gate.</em>',
    sub: 'Volunteers scan tickets in seconds and see who is already inside.',
    chip: { icon: 'check_circle', title: 'Valid ticket', text: 'Zainab Tariq, Early Bird', side: 'left', top: 1000, good: true } },
];

// Society logos on the Societies screen. These are drawn TickLO-style badges, not the real
// societies' or universities' logos: Play rejects screenshots that use other organisations'
// marks without permission. To use a real logo you have the right to use, drop it in
// brand/play-store/logos/<slug>.png (slug = name in lower case with dashes, e.g.
// lums-music-society.png) and it replaces the badge.
const SOCIETIES = [
  { name: 'LUMS Music Society', uni: 'LUMS (Lahore)', events: '3 upcoming events', icon: 'music_note', a: '#0A1F33', b: '#2D5A9E' },
  { name: 'NUST ACM Chapter', uni: 'NUST (Islamabad)', events: '2 upcoming events', icon: 'code', a: '#00552B', b: '#14B866' },
  { name: 'IBA Entrepreneurship', uni: 'IBA (Karachi)', events: '4 upcoming events', icon: 'rocket_launch', a: '#9A4A00', b: '#F0A12E' },
  { name: 'FAST Dramatics Club', uni: 'FAST NUCES (Karachi)', events: '1 upcoming event', icon: 'theater_comedy', a: '#4B1F7A', b: '#B0457A' },
  { name: 'GIKI Robotics Society', uni: 'GIKI (Topi)', events: '2 upcoming events', icon: 'smart_toy', a: '#0B4F66', b: '#22A6C7' },
  { name: 'UET Literary Circle', uni: 'UET (Lahore)', events: '1 upcoming event', icon: 'auto_stories', a: '#6E1630', b: '#D0506F' },
].map((x) => ({ ...x, slug: x.name.toLowerCase().replace(/[^a-z0-9]+/g, '-') }));

function logoOverrides() {
  const dir = path.join(__dirname, 'logos');
  const out = {};
  if (!fs.existsSync(dir)) return out;
  const types = { '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.svg': 'image/svg+xml', '.webp': 'image/webp' };
  for (const f of fs.readdirSync(dir)) {
    const ext = path.extname(f).toLowerCase();
    if (types[ext]) out[path.basename(f, ext)] = `data:${types[ext]};base64,` + fs.readFileSync(path.join(dir, f)).toString('base64');
  }
  return out;
}

// ---------- generated posters (the Stitch image links have expired) ----------
const POSTERS = [
  { match: /winter gala/i, a: '#0A1F33', b: '#23417A', ink: '#F5D88A', l1: 'WINTER', l2: 'GALA', l3: '2026', foot: 'LUMS MUSIC SOCIETY  ·  19 DEC', deco: 'stars' },
  { match: /sufi|qawwali/i, a: '#4A0D1F', b: '#A33448', ink: '#F7D9A0', l1: 'SUFI &', l2: 'QAWWALI', l3: 'NIGHT', foot: 'PDC COURTYARD  ·  25 DEC', deco: 'rings' },
  { match: /techfest/i, a: '#003B22', b: '#089B52', ink: '#FFFFFF', l1: 'LUMS', l2: 'TECH', l3: 'FEST 26', foot: '9 TO 11 JAN  ·  SSE', deco: 'grid' },
  { match: /pitch/i, a: '#7A3300', b: '#E07B16', ink: '#FFF4E0', l1: 'STARTUP', l2: 'PITCH', l3: 'CUP', foot: 'IBA KARACHI  ·  18 JAN', deco: 'rings' },
  { match: /theatre|kissa/i, a: '#2A1048', b: '#6B3FA0', ink: '#FFE3F0', l1: 'KISSA-E', l2: 'SHEHAR', l3: 'THEATRE', foot: 'FAST DRAMATICS  ·  24 JAN', deco: 'stars' },
  { match: /aurex/i, a: '#3B0A57', b: '#E0457B', ink: '#FFFFFF', l1: 'AUREX', l2: '2.0', l3: 'FESTIVAL', foot: 'NUST H-12  ·  6 TO 8 FEB', deco: 'grid' },
];

function posterSvg(alt, wide) {
  const p = POSTERS.find((x) => x.match.test(alt)) || { a: '#0A1F33', b: '#089B52', ink: '#FFFFFF', l1: 'CAMPUS', l2: 'EVENT', l3: '2026', foot: 'TICKLO', deco: 'grid' };
  const PW = wide ? 1200 : 800, PH = wide ? 640 : 1000;
  const cx = wide ? 930 : 620, cy = wide ? 190 : 190;
  let deco = '';
  if (p.deco === 'stars') {
    let s = 7;
    const rnd = () => ((s = (s * 9301 + 49297) % 233280) / 233280);
    for (let i = 0; i < 80; i++) deco += `<circle cx="${(rnd() * PW).toFixed(0)}" cy="${(rnd() * PH * 0.6).toFixed(0)}" r="${(rnd() * 2.6 + 0.6).toFixed(1)}" fill="#fff" opacity="${(rnd() * 0.6 + 0.25).toFixed(2)}"/>`;
    deco += `<circle cx="${cx}" cy="${cy}" r="90" fill="${p.ink}" opacity="0.9"/><circle cx="${cx + 40}" cy="${cy - 25}" r="86" fill="${p.a}" opacity="0.92"/>`;
  } else if (p.deco === 'rings') {
    for (let i = 1; i < 10; i++) deco += `<circle cx="${wide ? 920 : 400}" cy="${wide ? 320 : 300}" r="${i * 46}" fill="none" stroke="${p.ink}" stroke-width="2" opacity="${(0.42 - i * 0.04).toFixed(2)}"/>`;
  } else {
    for (let x = 0; x <= PW; x += 50) deco += `<line x1="${x}" y1="0" x2="${x}" y2="${PH}" stroke="#fff" stroke-opacity="0.08"/>`;
    for (let y = 0; y <= PH; y += 50) deco += `<line x1="0" y1="${y}" x2="${PW}" y2="${y}" stroke="#fff" stroke-opacity="0.08"/>`;
    deco += `<circle cx="${cx + 20}" cy="${cy - 20}" r="150" fill="${p.ink}" opacity="0.12"/><circle cx="${wide ? 760 : 140}" cy="${wide ? 500 : 380}" r="90" fill="${p.ink}" opacity="0.10"/>`;
  }
  const font = "Futura, 'Avenir Next', 'Helvetica Neue', Arial, sans-serif";
  const y = wide ? [250, 352, 424, 468, 520] : [640, 748, 836, 884, 936];
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${PW}" height="${PH}" viewBox="0 0 ${PW} ${PH}">
<defs><linearGradient id="g" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="${p.a}"/><stop offset="1" stop-color="${p.b}"/></linearGradient></defs>
<rect width="${PW}" height="${PH}" fill="url(#g)"/>${deco}
<g font-family="${font}" fill="${p.ink}" text-anchor="start">
<text x="64" y="${y[0]}" font-size="${wide ? 92 : 104}" font-weight="700" letter-spacing="2">${p.l1}</text>
<text x="64" y="${y[1]}" font-size="${wide ? 106 : 120}" font-weight="800" letter-spacing="2">${p.l2}</text>
<text x="64" y="${y[2]}" font-size="${wide ? 58 : 70}" font-weight="500" letter-spacing="8" opacity="0.9">${p.l3}</text>
<rect x="64" y="${y[3]}" width="${wide ? 560 : 672}" height="2" opacity="0.5"/>
<text x="64" y="${y[4]}" font-size="${wide ? 26 : 28}" font-weight="600" letter-spacing="4" opacity="0.85">${p.foot}</text>
</g></svg>`.replace(/&(?!amp;)/g, '&amp;');
  return 'data:image/svg+xml;base64,' + Buffer.from(svg).toString('base64');
}

// ---------- page pieces ----------
const STATUS_ICONS = `
<svg width="17" height="12" viewBox="0 0 17 12"><path d="M8.5 11.5 0 3.2A12 12 0 0 1 17 3.2z" fill="currentColor"/></svg>
<svg width="14" height="12" viewBox="0 0 14 12"><path d="M14 0v12H0z" fill="currentColor"/></svg>
<svg width="9" height="14" viewBox="0 0 9 14"><rect x="2.5" y="0" width="4" height="2" rx="0.6" fill="currentColor"/><rect x="0" y="1.6" width="9" height="12.4" rx="1.8" fill="currentColor"/></svg>`;

const IOS_STATUS_ICONS = `
<svg width="18" height="12" viewBox="0 0 18 12"><rect x="0" y="7.5" width="3.2" height="4.5" rx="1" fill="currentColor"/><rect x="4.8" y="5.2" width="3.2" height="6.8" rx="1" fill="currentColor"/><rect x="9.6" y="2.7" width="3.2" height="9.3" rx="1" fill="currentColor"/><rect x="14.4" y="0" width="3.2" height="12" rx="1" fill="currentColor"/></svg>
<svg width="16" height="12" viewBox="0 0 16 12"><path d="M8 2.3c2.3 0 4.5.9 6.1 2.4l1.3-1.3A10.5 10.5 0 0 0 8 .4 10.5 10.5 0 0 0 .6 3.4l1.3 1.3A8.7 8.7 0 0 1 8 2.3zm0 3.6c1.4 0 2.6.5 3.6 1.4l1.3-1.3A7 7 0 0 0 8 4 7 7 0 0 0 3.1 6l1.3 1.3c1-.9 2.2-1.4 3.6-1.4zm0 3.6c.5 0 1 .2 1.3.5L8 11.6 6.7 10c.3-.3.8-.5 1.3-.5z" fill="currentColor"/></svg>
<svg width="27" height="13" viewBox="0 0 27 13"><rect x=".5" y=".5" width="23" height="12" rx="3.8" fill="none" stroke="currentColor" stroke-opacity=".4"/><rect x="2" y="2" width="20" height="9" rx="2.4" fill="currentColor"/><path d="M25 4.4v4.2c.8-.3 1.4-1.1 1.4-2.1S25.8 4.7 25 4.4z" fill="currentColor" fill-opacity=".45"/></svg>`;

// Phone body, status bar and bottom strip for each platform. The status bar (#sb) and the
// bottom strip (#nb) are painted later with the design's own top and bottom colours.
function deviceCss(dark) {
  if (!IOS) return `
.phone{position:absolute;left:50%;transform:translateX(-50%);top:${PHONE_TOP}px;width:${PHONE_W}px;height:${PHONE_H}px;border-radius:${Math.round(SCREEN_R + BEZEL)}px;
  background:linear-gradient(145deg,#3a3d41 0%,#16181a 40%,#0d0e10 100%);padding:${BEZEL}px;
  box-shadow:0 0 0 2px #2b2e31 inset,0 0 0 ${dark ? '2px #6A7480' : '1px #5a5e63'},0 50px 90px -20px var(--shadow),0 18px 40px -12px rgba(10,31,51,.28)}
.btn{position:absolute;right:-6px;width:6px;border-radius:0 4px 4px 0;background:linear-gradient(90deg,#2a2c2f,#4a4d51)}
.screen-clip{width:100%;height:100%;border-radius:${SCREEN_R}px;overflow:hidden;position:relative;background:#fff}
.sb{height:${SB}px;display:flex;align-items:center;justify-content:space-between;padding:0 22px 0 26px;font:600 13.5px 'Instrument Sans',sans-serif;position:relative}
.sb .icons{display:flex;gap:5px;align-items:center}
.cam{position:absolute;left:50%;top:7px;width:15px;height:15px;margin-left:-7.5px;border-radius:50%;background:#050505;box-shadow:0 0 0 1.5px #1a1a1a}
.nb{height:${NB}px;display:flex;align-items:center;justify-content:space-around;padding:0 70px 2px}
.nb svg{display:block}`;
  const metal = 'linear-gradient(135deg,#a4a8ad 0%,#55595e 14%,#2a2c30 38%,#1d1f22 55%,#4a4e53 82%,#b3b7bc 100%)';
  return `
.phone{position:absolute;left:50%;transform:translateX(-50%);top:${PHONE_TOP}px;width:${PHONE_W}px;height:${PHONE_H}px;border-radius:${SCREEN_R + FRAME}px;
  background:${metal};padding:${RIM}px;
  box-shadow:inset 0 0 0 1px rgba(255,255,255,.28),0 0 0 1px ${dark ? 'rgba(160,172,184,.55)' : 'rgba(0,0,0,.55)'},0 60px 100px -24px var(--shadow),0 20px 44px -14px rgba(10,31,51,.30)}
.bezel{width:100%;height:100%;border-radius:${SCREEN_R + BEZEL}px;background:#000;padding:${BEZEL}px;box-shadow:inset 0 0 0 1.5px #1c1c1e}
.btn{position:absolute;width:7px;background:${metal};box-shadow:inset 0 0 0 1px rgba(255,255,255,.18)}
.btn.l{left:-6px;border-radius:4px 0 0 4px}
.btn.r{right:-6px;border-radius:0 4px 4px 0}
.btn.cc{width:5px;right:-4px;background:linear-gradient(90deg,#3a3d41,#1d1f22)}
.screen-clip{width:100%;height:100%;border-radius:${SCREEN_R}px;overflow:hidden;position:relative;background:#fff}
.sb{height:${SB}px;display:flex;align-items:center;justify-content:space-between;padding:4px 18px 0 22px;position:relative}
.sb .t{flex:0 0 108px;text-align:center;font:600 17px/1 -apple-system,'SF Pro Text',system-ui,sans-serif;letter-spacing:-.2px}
.sb .icons{flex:0 0 108px;display:flex;gap:6px;align-items:center;justify-content:center}
.island{position:absolute;left:50%;top:11px;width:124px;height:36px;margin-left:-62px;border-radius:20px;background:#000;z-index:3}
.nb{height:${NB}px;display:flex;align-items:flex-end;justify-content:center;padding-bottom:8px}
.nb i{display:block;width:136px;height:5px;border-radius:3px;background:currentColor}`;
}

function deviceHtml(src) {
  const frame = `<iframe id="f" src="${src}" scrolling="no"></iframe>`;
  if (!IOS) return `
<div class="phone">
  <div class="btn" style="top:250px;height:110px"></div>
  <div class="btn" style="top:400px;height:70px"></div>
  <div class="screen-clip"><div class="screen">
    <div class="sb" id="sb"><span>9:30</span><span class="cam"></span><span class="icons">${STATUS_ICONS}</span></div>
    ${frame}
    <div class="nb" id="nb">
      <svg width="18" height="18" viewBox="0 0 18 18"><path d="M14 2.5v13L3.5 9z" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/></svg>
      <svg width="18" height="18" viewBox="0 0 18 18"><circle cx="9" cy="9" r="7" fill="none" stroke="currentColor" stroke-width="2"/></svg>
      <svg width="18" height="18" viewBox="0 0 18 18"><rect x="2.5" y="2.5" width="13" height="13" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/></svg>
    </div>
  </div></div>
</div>`;
  // side buttons, as a share of phone height: action, volume up, volume down (left);
  // side button and camera control (right)
  const at = (f) => Math.round(PHONE_H * f);
  return `
<div class="phone">
  <div class="btn l" style="top:${at(0.17)}px;height:${at(0.04)}px"></div>
  <div class="btn l" style="top:${at(0.24)}px;height:${at(0.075)}px"></div>
  <div class="btn l" style="top:${at(0.335)}px;height:${at(0.075)}px"></div>
  <div class="btn r" style="top:${at(0.27)}px;height:${at(0.115)}px"></div>
  <div class="btn cc" style="top:${at(0.56)}px;height:${at(0.07)}px"></div>
  <div class="bezel"><div class="screen-clip"><div class="screen">
    <div class="sb" id="sb"><span class="t">9:41</span><span class="icons">${IOS_STATUS_ICONS}</span></div>
    <div class="island"></div>
    ${frame}
    <div class="nb" id="nb"><i></i></div>
  </div></div></div>
</div>`;
}

function composer(shot, dark) {
  const T = dark
    ? { bg: 'radial-gradient(120% 75% at 50% 0%,#14365A 0%,#0A1F33 48%,#05111D 100%)', ink: '#FFFFFF', em: '#64DE8C', sub: '#B9C8D6', pillBg: 'rgba(255,255,255,.07)', pillBorder: 'rgba(255,255,255,.16)', pillInk: '#64DE8C', dot: 'rgba(255,255,255,.07)', glow: 'rgba(100,222,140,.20)', shadow: 'rgba(0,0,0,.55)' }
    : { bg: 'radial-gradient(120% 75% at 50% 0%,#F6FBF8 0%,#E7F1EB 52%,#D9E8DF 100%)', ink: '#0A1F33', em: '#089B52', sub: '#42504A', pillBg: '#FFFFFF', pillBorder: '#C9D4CD', pillInk: '#006A36', dot: 'rgba(10,31,51,.07)', glow: 'rgba(8,155,82,.16)', shadow: 'rgba(10,31,51,.38)' };
  const c = shot.chip;
  const src = 'file://' + path.join(DESIGNS, shot.screen, 'code.html');
  return `<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Instrument+Sans:wght@400;500;600;700&family=Wix+Madefor+Display:wght@700;800&display=block" rel="stylesheet">
<link href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL@24,500,1&display=block" rel="stylesheet">
<style>
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:${OUT_W}px;height:${OUT_H}px;overflow:hidden}
body{background:${BARE ? 'transparent' : T.bg};font-family:'Instrument Sans',sans-serif;color:${T.ink}}
${BARE ? '.dots,.glow,.head,.chip{display:none!important}.phone{box-shadow:none!important}' : ''}
.stage{position:relative;width:${W}px;height:${H}px;transform:scale(${ZOOM});transform-origin:0 0;--shadow:${T.shadow}}
.dots{position:absolute;inset:0 0 auto 0;height:760px;background:radial-gradient(circle,${T.dot} 1.7px,transparent 2px) 0 0/30px 30px;-webkit-mask-image:linear-gradient(to bottom,#000 0%,transparent 100%);pointer-events:none}
.glow{position:absolute;left:50%;top:${PHONE_TOP - 40}px;width:900px;height:900px;transform:translateX(-50%);background:radial-gradient(circle,${T.glow} 0%,transparent 62%);pointer-events:none}
.head{position:absolute;top:104px;left:0;right:0;text-align:center;padding:0 70px}
.pill{display:inline-flex;align-items:center;gap:12px;height:54px;padding:0 24px;border-radius:999px;background:${T.pillBg};border:1.5px solid ${T.pillBorder};font-weight:600;font-size:25px;color:${T.pillInk};box-shadow:0 2px 10px rgba(10,31,51,.05)}
.pill img{width:30px;height:30px}
h1{text-wrap:balance;margin-top:34px;font-family:'Wix Madefor Display',sans-serif;font-weight:800;font-size:80px;line-height:1.06;letter-spacing:-2px}
h1 em{font-style:normal;color:${T.em}}
p.sub{text-wrap:balance;margin:26px auto 0;max-width:820px;font-size:34px;line-height:1.36;color:${T.sub}}
${deviceCss(dark)}
.screen{position:absolute;top:0;left:0;width:${VW}px;height:${VH}px;transform:scale(${SCALE});transform-origin:0 0}
.chip{position:absolute;top:${chipTop(c.top)}px;${c.side}:58px;display:flex;align-items:center;gap:20px;padding:22px 30px 22px 22px;border-radius:30px;background:rgba(255,255,255,.97);box-shadow:0 24px 50px -14px rgba(10,31,51,.40),0 0 0 1px rgba(10,31,51,.06);z-index:5}
.chip .ic{width:66px;height:66px;border-radius:20px;display:flex;align-items:center;justify-content:center;background:${c.good ? '#089B52' : '#D8F5E3'};color:${c.good ? '#fff' : '#006A36'}}
.chip .ic span{font-family:'Material Symbols Rounded';font-size:38px;line-height:1;font-variation-settings:'FILL' 1,'wght' 500}
.chip b{display:block;font:700 29px/1.15 'Instrument Sans',sans-serif;color:#0A1F33}
.chip small{display:block;margin-top:4px;font:500 22px/1.2 'Instrument Sans',sans-serif;color:#42504A}
iframe{display:block;width:${VW}px;height:${VH - SB - NB}px;border:0}
</style></head><body><div class="stage">
<div class="dots"></div>
<div class="glow"></div>
<div class="head">
  <span class="pill">${shot.mark ? `<img src="${MARK}" alt="">` : ''}${shot.pill}</span>
  <h1>${shot.title}</h1>
  <p class="sub">${shot.sub}</p>
</div>
${deviceHtml(src)}
<div class="chip"><div class="ic"><span>${c.icon}</span></div><div><b>${c.title}</b><small>${c.text}</small></div></div>
</div></body></html>`;
}

// Runs inside the design frame.
async function prepDesign({ posters, qrSvg, screen, scroll, societies, logos }) {
  document.querySelectorAll('img').forEach((img) => {
    if (img.src.startsWith('data:')) return;
    const set = posters[img.alt] || posters.__default;
    img.src = img.classList.contains('h-auto') ? set.tall : set.wide;
  });
  document.documentElement.style.scrollbarWidth = 'none';
  const style = document.createElement('style');
  style.textContent = '::-webkit-scrollbar{display:none}';
  document.head.appendChild(style);

  if (screen === '8._explore_home') {
    document.getElementById('team-banner')?.remove();
    [...document.querySelectorAll('a')].find((a) => /gate team/i.test(a.textContent))?.remove();
    const w = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    for (let n; (n = w.nextNode());) if (n.nodeValue.includes('Ayesha')) n.nodeValue = n.nodeValue.replace('Ayesha', 'Abubakar');
  }
  if (screen === '12._societies_directory') {
    const list = document.getElementById('society-list');
    const cards = [...list.querySelectorAll('.soc-card')];
    const template = cards[2]; // a verified card
    cards.forEach((c) => c.remove());
    for (const s of societies) {
      const card = template.cloneNode(true);
      card.querySelector('h2').textContent = s.name;
      card.querySelector('p').textContent = s.uni;
      card.querySelector('span.text-light-primary.mt-0\\.5, span.mt-0\\.5').textContent = s.events;
      const logo = document.createElement('div');
      logo.className = 'w-14 h-14 rounded-md shrink-0 overflow-hidden flex items-center justify-center';
      if (logos[s.slug]) {
        logo.style.cssText = 'background:#fff;border:1px solid #C9D4CD';
        logo.innerHTML = `<img src="${logos[s.slug]}" alt="${s.name} logo" style="width:100%;height:100%;object-fit:contain">`;
      } else {
        logo.style.cssText = `background:linear-gradient(140deg,${s.b},${s.a});box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.18),0 4px 10px -4px ${s.a}`;
        logo.innerHTML = `<span class="material-symbols-outlined" style="font-size:28px;color:#fff;font-variation-settings:'FILL' 1">${s.icon}</span>`;
      }
      card.firstElementChild.replaceWith(logo);
      list.appendChild(card);
    }
  }
  if (qrSvg) {
    const old = document.querySelector('svg[aria-label="Gate entry QR code"]');
    if (old) {
      const holder = document.createElement('div');
      holder.innerHTML = qrSvg;
      const svg = holder.firstElementChild;
      svg.setAttribute('class', old.getAttribute('class'));
      svg.setAttribute('aria-label', 'Gate entry QR code');
      old.replaceWith(svg);
    }
  }
  // wait for the swapped posters to lay out before measuring or scrolling
  await Promise.all([...document.images].map((i) => i.decode().catch(() => {})));
  if (scroll) {
    // scroll so the named heading sits `offset` CSS px below the top
    const h = [...document.querySelectorAll('h1,h2')].find((e) => e.textContent.trim() === scroll.heading);
    if (h) window.scrollTo(0, h.getBoundingClientRect().top + window.scrollY - scroll.offset);
  }
  // status bar / nav bar colours = colours at the very top and bottom of the design
  const colourAt = (y) => {
    let el = document.elementFromPoint(195, y);
    while (el) {
      const c = getComputedStyle(el).backgroundColor;
      if (c && c !== 'transparent' && !c.endsWith(', 0)')) return c;
      el = el.parentElement;
    }
    return 'rgb(247, 250, 248)';
  };
  return { top: colourAt(2), bottom: colourAt(window.innerHeight - 2) };
}

if (require.main === module) (async () => {
  fs.mkdirSync(OUT, { recursive: true });
  fs.mkdirSync(TMP, { recursive: true });
  const qrSvg = await QRCode.toString('TL-048213.3f9a6c1e8b2d4a7f90c5e1b37d62a8f4', {
    type: 'svg', margin: 0, errorCorrectionLevel: 'M', color: { dark: '#0A1F33', light: '#FFFFFF00' },
  });

  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: OUT_W, height: OUT_H }, deviceScaleFactor: BARE ? 2 : 1 });

  const logos = logoOverrides();
  for (const [i, shot] of SHOTS.entries()) {
    if (ONLY && !ONLY.includes(shot.file)) continue;
    const file = path.join(TMP, shot.file + '.html');
    fs.writeFileSync(file, composer(shot, i % 2 === 1));
    await page.goto('file://' + file, { waitUntil: 'networkidle', timeout: 90000 });
    const frame = page.frames().find((f) => f.url().includes(shot.screen));
    await frame.waitForLoadState('networkidle');
    const alts = await frame.evaluate(() => [...document.querySelectorAll('img')].map((i) => i.alt));
    const both = (a) => ({ tall: posterSvg(a, false), wide: posterSvg(a, true) });
    const posters = { __default: both('') };
    alts.forEach((a) => { posters[a] = both(a); });
    const bg = await frame.evaluate(prepDesign, {
      posters, screen: shot.screen, scroll: shot.scroll || null, societies: SOCIETIES, logos, qrSvg: shot.screen.startsWith('46.') ? qrSvg : null,
    });
    await page.evaluate((bg) => {
      const paint = (id, c) => {
        const m = c.match(/\d+(\.\d+)?/g).map(Number);
        const lum = (0.299 * m[0] + 0.587 * m[1] + 0.114 * m[2]) / 255;
        const el = document.getElementById(id);
        el.style.background = c;
        el.style.color = lum > 0.6 ? '#0A1F33' : '#FFFFFF';
      };
      paint('sb', bg.top);
      paint('nb', bg.bottom);
    }, bg);
    await page.evaluate(() => document.fonts.ready);
    await frame.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(700);
    const out = path.join(OUT, shot.file + '.png');
    if (BARE) {
      // phone box plus the side buttons that stick out of it
      const b = await page.locator('.phone').boundingBox();
      const pad = 12;
      await page.screenshot({ path: out, type: 'png', omitBackground: true,
        clip: { x: b.x - pad, y: b.y - pad, width: b.width + pad * 2, height: b.height + pad * 2 } });
    } else {
      await page.screenshot({ path: out, type: 'png' });
    }
    console.log('wrote', path.relative(ROOT, out));
  }
  await browser.close();
  fs.rmSync(TMP, { recursive: true, force: true });
})();

module.exports = { posterSvg, ROOT, MARK };
