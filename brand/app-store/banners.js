// Builds the App Store product page "Header" and "Search Result" artwork (iOS 27 creative assets).
// Run from the repo root:
//   node brand/app-store/banners.js
// Output: brand/app-store/banners/header-3840x1646.png, search-result-3840x2560.png
//
// Both are opaque PNGs at the exact sizes App Store Connect asks for. Apple crops them per
// device, so everything that matters sits inside the centred safe areas from Apple's templates:
//   header 3840 x 1646: x 1097..2743, y 493..1154
//   search 3840 x 2560: x 836..3004, y 765..1795
// The header has no text: the app name, icon and Get button sit right under it. No prices or
// "free" claims (App Store rule for these assets).
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { posterSvg, ROOT } = require('../play-store/generate.js');
const { chromium } = require('../../web/node_modules/playwright');
const QRCode = require('../../web/node_modules/qrcode');

const OUT = path.join(__dirname, 'banners');
const TMP = path.join(__dirname, '.build');
const SAFE = {
  header: { x: 1097, y: 493, w: 1646, h: 661 },
  search: { x: 836, y: 765, w: 2168, h: 1030 },
};
const FONTS = `<link href="https://fonts.googleapis.com/css2?family=Instrument+Sans:wght@400;500;600;700&family=Wix+Madefor+Display:wght@700;800&display=block" rel="stylesheet">
<link href="https://fonts.googleapis.com/css2?family=Material+Symbols+Rounded:opsz,wght,FILL@24,500,1&display=block" rel="stylesheet">`;
const dataUri = (file) => 'data:image/png;base64,' + fs.readFileSync(file).toString('base64');

// ---------- header: one big ticket in the middle, event posters floating around it ----------
function headerHtml(qrSvg) {
  const W = 3840, H = 1646, s = SAFE.header;
  // ticket fills the safe area (with a little air)
  const tw = 1610, th = 620, tx = (W - tw) / 2, ty = s.y + (s.h - th) / 2;
  const posters = [
    { alt: 'Sufi Night', x: 180, y: 150, w: 470, r: -11, z: 1 },
    { alt: 'TechFest', x: 560, y: 780, w: 420, r: 7, z: 2 },
    { alt: 'Startup Pitch', x: -60, y: 1010, w: 360, r: -5, z: 1, dim: true },
    { alt: 'Theatre', x: 3200, y: 140, w: 470, r: 10, z: 1 },
    { alt: 'Aurex', x: 2870, y: 790, w: 430, r: -8, z: 2 },
    { alt: 'Winter Gala', x: 3540, y: 1000, w: 360, r: 6, z: 1, dim: true },
  ];
  const posterImgs = posters.map((p) => `<img class="poster${p.dim ? ' dim' : ''}" src="${posterSvg(p.alt, false)}" alt=""
    style="left:${p.x}px;top:${p.y}px;width:${p.w}px;height:${Math.round(p.w * 1.25)}px;transform:rotate(${p.r}deg);z-index:${p.z}">`).join('');
  return `<!doctype html><html><head><meta charset="utf-8">${FONTS}<style>
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:${W}px;height:${H}px;overflow:hidden}
body{position:relative;font-family:'Instrument Sans',sans-serif;
  background:radial-gradient(60% 90% at 50% 50%,#14456A 0%,#0C2A47 45%,#071827 100%)}
.dots{position:absolute;inset:0;background:radial-gradient(circle,rgba(255,255,255,.07) 2.4px,transparent 3px) 0 0/44px 44px;
  -webkit-mask-image:radial-gradient(70% 80% at 50% 50%,transparent 30%,#000 75%)}
.glow{position:absolute;left:50%;top:50%;width:2600px;height:1500px;transform:translate(-50%,-50%);
  background:radial-gradient(closest-side,rgba(100,222,140,.30),rgba(100,222,140,.10) 55%,transparent)}
.poster{position:absolute;border-radius:36px;box-shadow:0 40px 80px -20px rgba(0,0,0,.6),0 0 0 2px rgba(255,255,255,.08);object-fit:cover}
.poster.dim{filter:blur(3px) brightness(.75)}
.confetti{position:absolute;border-radius:50%}
.ticket{position:absolute;left:${tx}px;top:${ty}px;width:${tw}px;height:${th}px;display:flex;z-index:5;
  filter:drop-shadow(0 50px 70px rgba(0,0,0,.55)) drop-shadow(0 0 2px rgba(255,255,255,.15))}
.stub{width:${Math.round(tw * 0.5)}px;height:100%;border-radius:44px 0 0 44px;overflow:hidden;position:relative;
  -webkit-mask:radial-gradient(circle 34px at 100% 0,transparent 33px,#000 34px) top/100% 51% no-repeat,radial-gradient(circle 34px at 100% 100%,transparent 33px,#000 34px) bottom/100% 51% no-repeat}
.stub img{width:100%;height:100%;object-fit:cover;object-position:0 50%;display:block}
.stub .valid{position:absolute;left:40px;top:38px;display:flex;align-items:center;gap:10px;height:56px;padding:0 24px;border-radius:999px;
  background:#D8F5E3;color:#006A36;font:700 28px 'Instrument Sans',sans-serif}
.stub .valid span{font-family:'Material Symbols Rounded';font-size:34px;font-variation-settings:'FILL' 1}
.main{flex:1;height:100%;background:#fff;border-radius:0 44px 44px 0;position:relative;display:flex;align-items:center;gap:36px;padding:0 48px 0 64px;
  -webkit-mask:radial-gradient(circle 34px at 0 0,transparent 33px,#000 34px) top/100% 51% no-repeat,radial-gradient(circle 34px at 0 100%,transparent 33px,#000 34px) bottom/100% 51% no-repeat}
.main::before{content:'';position:absolute;left:0;top:50px;bottom:50px;border-left:5px dashed #C9D4CD}
.info{flex:1;color:#0A1F33}
.info b{display:block;font:800 56px/1.05 'Wix Madefor Display',sans-serif;letter-spacing:-1px}
.info .when{margin-top:18px;font:600 29px/1.35 'Instrument Sans',sans-serif;color:#42504A}
.info .pass{margin-top:26px;font:700 28px 'Instrument Sans',sans-serif;color:#089B52}
.info .ref{margin-top:8px;font:600 24px ui-monospace,Menlo,monospace;color:#6A7A72;letter-spacing:2px}
.qr{width:262px;height:262px;padding:20px;border-radius:28px;border:3px solid #E3ECE6;flex:0 0 auto}
.qr svg{width:100%;height:100%;display:block}
</style></head><body>
<div class="dots"></div><div class="glow"></div>
${confetti(W, H, s, 46)}
${posterImgs}
<div class="ticket">
  <div class="stub"><img src="${posterSvg('Winter Gala', true)}" alt=""><div class="valid"><span>check_circle</span>Valid</div></div>
  <div class="main">
    <div class="info"><b>Winter Gala<br>2026</b><div class="when">Sat, 19 Dec, 7:00 PM<br>LUMS Main Lawn</div>
      <div class="pass">Early Bird Pass</div><div class="ref">#TL-048213-01</div></div>
    <div class="qr">${qrSvg}</div>
  </div>
</div>
</body></html>`;
}

// little brand-coloured dots, kept out of the safe area so they never sit on the ticket
function confetti(W, H, s, n) {
  let seed = 11, out = '';
  const rnd = () => ((seed = (seed * 9301 + 49297) % 233280) / 233280);
  const colours = ['#64DE8C', '#089B52', '#F5D88A', '#FFFFFF'];
  for (let i = 0, made = 0; made < n && i < n * 20; i++) {
    const x = rnd() * W, y = rnd() * H, r = 6 + rnd() * 14;
    if (x > s.x - 120 && x < s.x + s.w + 120 && y > s.y - 120 && y < s.y + s.h + 120) continue;
    out += `<div class="confetti" style="left:${x.toFixed(0)}px;top:${y.toFixed(0)}px;width:${(r * 2).toFixed(0)}px;height:${(r * 2).toFixed(0)}px;background:${colours[made % 4]};opacity:${(0.25 + rnd() * 0.5).toFixed(2)}"></div>`;
    made++;
  }
  return out;
}

// ---------- search result: billboard, short headline + one big iPhone on Explore ----------
function searchHtml(phone) {
  const W = 3840, H = 2560, s = SAFE.search;
  const phoneH = 2080, phoneW = Math.round(phoneH * phone.w / phone.h);
  const phoneX = s.x + s.w - phoneW + 40, phoneY = Math.round(s.y + s.h / 2 - phoneH * 0.46);
  return `<!doctype html><html><head><meta charset="utf-8">${FONTS}<style>
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:${W}px;height:${H}px;overflow:hidden}
body{position:relative;font-family:'Instrument Sans',sans-serif;
  background:radial-gradient(85% 95% at 70% 45%,#14B866 0%,#089B52 38%,#006A36 80%,#00552B 100%)}
.dots{position:absolute;inset:0;background:radial-gradient(circle,rgba(255,255,255,.10) 2.6px,transparent 3.2px) 0 0/48px 48px;
  -webkit-mask-image:linear-gradient(100deg,#000 0%,transparent 55%)}
.ring{position:absolute;border-radius:50%;border:3px solid rgba(255,255,255,.12)}
.phone{position:absolute;left:${phoneX}px;top:${phoneY}px;width:${phoneW}px;height:${phoneH}px;
  filter:drop-shadow(0 70px 90px rgba(0,40,20,.55)) drop-shadow(0 20px 30px rgba(0,40,20,.35))}
.copy{position:absolute;left:${s.x + 60}px;top:${s.y}px;height:${s.h}px;width:${phoneX - s.x - 120}px;display:flex;flex-direction:column;justify-content:center;color:#fff}
h1{font:800 210px/1.0 'Wix Madefor Display',sans-serif;letter-spacing:-6px}
h1 em{font-style:normal;color:#0A1F33}
</style></head><body>
<div class="dots"></div>
<div class="ring" style="left:${phoneX + phoneW / 2 - 1100}px;top:${s.y + s.h / 2 - 1100}px;width:2200px;height:2200px"></div>
<div class="ring" style="left:${phoneX + phoneW / 2 - 800}px;top:${s.y + s.h / 2 - 800}px;width:1600px;height:1600px"></div>
<div class="copy"><h1>Every<br>campus event,<br><em>one app.</em></h1></div>
<img class="phone" src="${phone.src}" alt="">
</body></html>`;
}

(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  fs.rmSync(TMP, { recursive: true, force: true });
  fs.mkdirSync(TMP, { recursive: true });

  // the iPhone with the Explore screen, rendered by the screenshot generator
  execFileSync(process.execPath, [path.join(ROOT, 'brand/play-store/generate.js'), '--ios', '--bare', '--only=01-explore', `--out=${TMP}`], { stdio: 'inherit' });
  const phoneFile = path.join(TMP, '01-explore.png');

  const qrSvg = await QRCode.toString('TL-048213.3f9a6c1e8b2d4a7f90c5e1b37d62a8f4', {
    type: 'svg', margin: 0, errorCorrectionLevel: 'M', color: { dark: '#0A1F33', light: '#FFFFFF00' },
  });

  const browser = await chromium.launch();
  const jobs = [
    { name: 'header-3840x1646', w: 3840, h: 1646, html: () => headerHtml(qrSvg) },
    { name: 'search-result-3840x2560', w: 3840, h: 2560, html: async (page) => {
      const dims = await page.evaluate(async (src) => {
        const i = new Image(); i.src = src; await i.decode(); return { w: i.naturalWidth, h: i.naturalHeight };
      }, dataUri(phoneFile));
      return searchHtml({ src: dataUri(phoneFile), ...dims });
    } },
  ];
  for (const job of jobs) {
    const page = await browser.newPage({ viewport: { width: job.w, height: job.h }, deviceScaleFactor: 1 });
    const file = path.join(TMP, job.name + '.html');
    fs.writeFileSync(file, await job.html(page));
    await page.goto('file://' + file, { waitUntil: 'networkidle', timeout: 90000 });
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(500);
    const out = path.join(OUT, job.name + '.png');
    await page.screenshot({ path: out, type: 'png' });
    await page.close();
    console.log('wrote', path.relative(ROOT, out));
  }
  await browser.close();
  fs.rmSync(TMP, { recursive: true, force: true });
})();
