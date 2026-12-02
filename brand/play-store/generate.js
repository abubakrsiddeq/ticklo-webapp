// Builds the Google Play phone screenshots (1080 x 1920, 9:16 PNG) from the
// Stitch designs in design/phase-a-b. Run from the repo root:
//   node brand/play-store/generate.js
// Output: brand/play-store/screenshots/*.png
const fs = require('fs');
const path = require('path');
const { chromium } = require('../../web/node_modules/playwright');
const QRCode = require('../../web/node_modules/qrcode');

const ROOT = path.resolve(__dirname, '../..');
const DESIGNS = path.join(ROOT, 'design/phase-a-b/stitch_ticklo_onboarding_and_authentication_flow');
const OUT = path.join(__dirname, 'screenshots');
const TMP = path.join(__dirname, '.build');
const MARK = 'data:image/png;base64,' + fs.readFileSync(path.join(ROOT, 'brand/logo/ticklo-mark.png')).toString('base64');

const W = 1080, H = 1920;           // canvas (9:16)
const PHONE_W = 640, BEZEL = 13;    // phone body width and bezel in canvas px
const VW = 390, VH = 800, SB = 28;  // design viewport and status bar in CSS px
const SCALE = (PHONE_W - BEZEL * 2) / VW;

const SHOTS = [
  { file: '01-explore', screen: '8._explore_home', pill: 'TickLO', mark: true,
    title: 'Every campus event,<br>in one app.',
    sub: 'Concerts, festivals and competitions from verified university societies.' },
  { file: '02-event-page', screen: '14._event_page', pill: 'Event pages',
    title: 'Know the event<br>before you go.',
    sub: 'Date, venue, tickets and the society behind it, all in one place.' },
  { file: '03-digital-ticket', screen: '46._ticket_signature_qr', pill: 'Digital tickets',
    title: 'Your ticket<br>works offline.',
    sub: 'Show your QR at the gate, even when there is no internet.' },
  { file: '04-pay-society', screen: '30._pay_the_society', pill: 'Direct payments',
    title: 'Pay the society<br>directly.',
    sub: 'Send money to the society\'s verified account. No booking fee, ever.' },
  { file: '05-festivals', screen: '20._festival_page_aurex_2.0', pill: 'Festivals', scroll: { heading: 'Aurex 2.0', offset: 230 },
    title: 'Big festivals,<br>one simple pass.',
    sub: 'Pick an all-access pass, a single day or just the session you want.' },
  { file: '06-competitions', screen: '23._competition_page', pill: 'Competitions',
    title: 'Compete with<br>your team.',
    sub: 'See the rules, register your team and track your application.' },
  { file: '07-societies', screen: '12._societies_directory', pill: 'Verified societies',
    title: 'Only societies<br>you can trust.',
    sub: 'Every society and event is checked by TickLO before it goes live.' },
  { file: '08-gate-scanner', screen: '64._gate_scanner', pill: 'For society teams',
    title: 'Fast entry<br>at the gate.',
    sub: 'Volunteers scan tickets in seconds and see who is already inside.' },
];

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

function composer(shot) {
  const src = 'file://' + path.join(DESIGNS, shot.screen, 'code.html');
  const phoneH = Math.round(VH * SCALE + BEZEL * 2);
  return `<!doctype html><html><head><meta charset="utf-8">
<link href="https://fonts.googleapis.com/css2?family=Instrument+Sans:wght@400;500;600;700&family=Wix+Madefor+Display:wght@700;800&display=block" rel="stylesheet">
<style>
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:${W}px;height:${H}px;overflow:hidden}
body{background:radial-gradient(120% 70% at 50% 8%,#F4FAF6 0%,#E6F0EA 55%,#DCE9E1 100%);font-family:'Instrument Sans',sans-serif;color:#0A1F33;position:relative}
.glow{position:absolute;left:50%;top:${H - phoneH - 40}px;width:900px;height:900px;transform:translateX(-50%);background:radial-gradient(circle,rgba(8,155,82,.16) 0%,rgba(8,155,82,0) 62%);pointer-events:none}
.head{position:absolute;top:104px;left:0;right:0;text-align:center;padding:0 70px}
.pill{display:inline-flex;align-items:center;gap:12px;height:54px;padding:0 24px;border-radius:999px;background:#fff;border:1.5px solid #C9D4CD;font-weight:600;font-size:25px;color:#006A36;box-shadow:0 2px 10px rgba(10,31,51,.05)}
.pill img{width:30px;height:30px}
h1{text-wrap:balance;margin-top:34px;font-family:'Wix Madefor Display',sans-serif;font-weight:800;font-size:80px;line-height:1.06;letter-spacing:-2px}
p.sub{text-wrap:balance;margin:26px auto 0;max-width:820px;font-size:34px;line-height:1.36;color:#42504A}
.phone{position:absolute;left:50%;transform:translateX(-50%);top:${H - phoneH - 70}px;width:${PHONE_W}px;height:${phoneH}px;border-radius:${Math.round(56 + BEZEL)}px;
  background:linear-gradient(145deg,#3a3d41 0%,#16181a 40%,#0d0e10 100%);padding:${BEZEL}px;
  box-shadow:0 0 0 2px #2b2e31 inset,0 0 0 1px #5a5e63,0 50px 90px -20px rgba(10,31,51,.38),0 18px 40px -12px rgba(10,31,51,.28)}
.btn{position:absolute;right:-6px;width:6px;border-radius:0 4px 4px 0;background:linear-gradient(90deg,#2a2c2f,#4a4d51)}
.screen-clip{width:100%;height:100%;border-radius:56px;overflow:hidden;position:relative;background:#fff}
.screen{position:absolute;top:0;left:0;width:${VW}px;height:${VH}px;transform:scale(${SCALE});transform-origin:0 0}
.sb{height:${SB}px;display:flex;align-items:center;justify-content:space-between;padding:0 22px 0 26px;font:600 13.5px 'Instrument Sans',sans-serif;position:relative}
.sb .icons{display:flex;gap:5px;align-items:center}
.cam{position:absolute;left:50%;top:7px;width:15px;height:15px;margin-left:-7.5px;border-radius:50%;background:#050505;box-shadow:0 0 0 1.5px #1a1a1a}
iframe{display:block;width:${VW}px;height:${VH - SB}px;border:0}
</style></head><body>
<div class="glow"></div>
<div class="head">
  <span class="pill">${shot.mark ? `<img src="${MARK}" alt="">` : ''}${shot.pill}</span>
  <h1>${shot.title}</h1>
  <p class="sub">${shot.sub}</p>
</div>
<div class="phone">
  <div class="btn" style="top:250px;height:110px"></div>
  <div class="btn" style="top:400px;height:70px"></div>
  <div class="screen-clip"><div class="screen">
    <div class="sb" id="sb"><span>9:30</span><span class="cam"></span><span class="icons">${STATUS_ICONS}</span></div>
    <iframe id="f" src="${src}" scrolling="no"></iframe>
  </div></div>
</div>
</body></html>`;
}

// Runs inside the design frame.
async function prepDesign({ posters, qrSvg, screen, scroll }) {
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
  // status bar colour = colour at the very top of the design
  let el = document.elementFromPoint(195, 2);
  let bg = 'rgb(247, 250, 248)';
  while (el) {
    const c = getComputedStyle(el).backgroundColor;
    if (c && c !== 'transparent' && !c.endsWith(', 0)')) { bg = c; break; }
    el = el.parentElement;
  }
  return bg;
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  fs.mkdirSync(TMP, { recursive: true });
  const qrSvg = await QRCode.toString('TL-048213.3f9a6c1e8b2d4a7f90c5e1b37d62a8f4', {
    type: 'svg', margin: 0, errorCorrectionLevel: 'M', color: { dark: '#0A1F33', light: '#FFFFFF00' },
  });

  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });

  for (const shot of SHOTS) {
    const file = path.join(TMP, shot.file + '.html');
    fs.writeFileSync(file, composer(shot));
    await page.goto('file://' + file, { waitUntil: 'networkidle', timeout: 90000 });
    const frame = page.frames().find((f) => f.url().includes(shot.screen));
    await frame.waitForLoadState('networkidle');
    const alts = await frame.evaluate(() => [...document.querySelectorAll('img')].map((i) => i.alt));
    const both = (a) => ({ tall: posterSvg(a, false), wide: posterSvg(a, true) });
    const posters = { __default: both('') };
    alts.forEach((a) => { posters[a] = both(a); });
    const bg = await frame.evaluate(prepDesign, {
      posters, screen: shot.screen, scroll: shot.scroll || null, qrSvg: shot.screen.startsWith('46.') ? qrSvg : null,
    });
    await page.evaluate((bg) => {
      const m = bg.match(/\d+(\.\d+)?/g).map(Number);
      const lum = (0.299 * m[0] + 0.587 * m[1] + 0.114 * m[2]) / 255;
      const sb = document.getElementById('sb');
      sb.style.background = bg;
      sb.style.color = lum > 0.6 ? '#0A1F33' : '#FFFFFF';
    }, bg);
    await page.evaluate(() => document.fonts.ready);
    await frame.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(700);
    const out = path.join(OUT, shot.file + '.png');
    await page.screenshot({ path: out, type: 'png' });
    console.log('wrote', path.relative(ROOT, out));
  }
  await browser.close();
  fs.rmSync(TMP, { recursive: true, force: true });
})();
