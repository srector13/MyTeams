// App icon generator. Renders every theme's icon (light, dark, tinted) as 1024 px PNGs with Playwright:
//   node scripts/app-icon/generate.js <outDir> [A|B|C] [theme,theme]
// A is the shipped design; B and C are the alternatives it was chosen over.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');

// ---- OKLCH helpers (as the app's TeamColors) ----
const lin = c => (c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
const enc = c => { c = Math.min(Math.max(c, 0), 1); return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055; };
function toOKLCH(hex) {
  const v = parseInt(hex.replace('#', ''), 16);
  const [r, g, b] = [(v >> 16) & 255, (v >> 8) & 255, v & 255].map(x => lin(x / 255));
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  const A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  const B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
  let h = Math.atan2(B, A) * 180 / Math.PI; if (h < 0) h += 360;
  return { l: L, c: Math.hypot(A, B), h };
}
function fromOKLCH({ l, c, h }) {
  if (l <= 0) return '#000000'; if (l >= 1) return '#FFFFFF';
  const a = c * Math.cos(h * Math.PI / 180), b = c * Math.sin(h * Math.PI / 180);
  const L = Math.pow(l + 0.3963377774 * a + 0.2158037573 * b, 3);
  const M = Math.pow(l - 0.1055613458 * a - 0.0638541728 * b, 3);
  const S = Math.pow(l - 0.0894841775 * a - 1.2914855480 * b, 3);
  const rgb = [4.0767416621 * L - 3.3077115913 * M + 0.2309699292 * S,
    -1.2684380046 * L + 2.6097574011 * M - 0.3413193965 * S,
    -0.0041960863 * L - 0.7034186147 * M + 1.7076147010 * S];
  return '#' + rgb.map(x => Math.round(enc(x) * 255).toString(16).padStart(2, '0')).join('').toUpperCase();
}
const shift = (hex, dl, cs = 1) => { const o = toOKLCH(hex); return fromOKLCH({ l: Math.min(Math.max(o.l + dl, 0), 1), c: o.c * cs, h: o.h }); };
const atL = (hex, l, cmax = 1) => { const o = toOKLCH(hex); return fromOKLCH({ l, c: Math.min(o.c, cmax), h: o.h }); };

// ---- Themes: the designer's palettes (BrandTheme.swift) ----
const THEMES = {
  classic:  { bg: '#2443F2', lanesDark: '#5673FF', ink: '#FFFFFF' },
  cobalt:   { bg: '#2443F2', lanesDark: '#5673FF', ink: '#FFFFFF' },
  sky:      { bg: '#168FE0', lanesDark: '#5CC0FF', ink: '#FFFFFF' },
  teal:     { bg: '#0E8F84', lanesDark: '#2DD4BF', ink: '#FFFFFF' },
  green:    { bg: '#15964A', lanesDark: '#3DDC84', ink: '#FFFFFF' },
  gold:     { bg: '#F5B81F', lanesDark: '#FFC83D', ink: '#0E1016' },
  orange:   { bg: '#E85A10', lanesDark: '#FF8A3D', ink: '#FFFFFF' },
  red:      { bg: '#D92B3A', lanesDark: '#FF5F66', ink: '#FFFFFF' },
  pink:     { bg: '#DB3287', lanesDark: '#FF74B5', ink: '#FFFFFF' },
  purple:   { bg: '#7A3FF2', lanesDark: '#A283FF', ink: '#FFFFFF' },
  graphite: { bg: '#F2F2F5', lanesDark: '#9698A6', ink: '#0E1016', lanesLight: '#A9ABB8' },
};

// ---- The mark, on the designer's 1024 grid ----
// Three lanes: concentric arches round (328,446) and (696,446), stroke 34.
const RADII = [157, 103, 49];
const laneSide = (r, side) => side < 0
  ? `M ${328 - r} 751 V 446 A ${r} ${r} 0 0 1 328 ${446 - r}`
  : `M 696 ${446 - r} A ${r} ${r} 0 0 1 ${696 + r} 446 V 751`;
const bars = RADII.map(r => `<rect x="328" y="${446 - r - 17}" width="368" height="34"/>`).join('');
const stems = [441, 495, 549].map(x => `<rect x="${x}" y="380" width="34" height="371"/>`).join('');

function mark({ lanes, laneOpacity, tee, teeFill }) {
  const ls = RADII.map((r, i) =>
    `<path d="${laneSide(r, -1)}" stroke="${lanes}" stroke-opacity="${laneOpacity[i]}" stroke-width="34" fill="none"/>` +
    `<path d="${laneSide(r, 1)}" stroke="${lanes}" stroke-opacity="${laneOpacity[i]}" stroke-width="34" fill="none"/>`).join('');
  return `<g>${ls}</g><g fill="${teeFill || tee}">${bars}${stems}</g>`;
}

function svg(theme, mode, concept) {
  const t = THEMES[theme];
  const darkInk = t.ink !== '#FFFFFF';            // gold, graphite: dark tee on a light field
  const isGraphite = theme === 'graphite';
  let defs = '', body = '';
  const S = 1024;
  if (mode === 'light') {
    // The hero's field: the theme colour lit from above, deeper at its foot.
    const top = shift(t.bg, isGraphite ? 0.02 : 0.05), foot = shift(t.bg, isGraphite ? -0.10 : -0.16);
    const glow = isGraphite ? '#FFFFFF' : atL(t.bg, 0.93, 0.09);
    // Light lanes on every colour; on graphite's pale field, the designer's grey.
    const lanes = isGraphite ? t.lanesLight : '#FFFFFF';
    const laneOpacity = isGraphite ? [0.55, 0.75, 0.95] : darkInk ? [0.46, 0.66, 0.88] : [0.38, 0.56, 0.78];
    defs = `
      <linearGradient id="field" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${foot}"/>
      </linearGradient>
      <radialGradient id="glow" cx="0.5" cy="0.36" r="0.62">
        <stop offset="0" stop-color="${glow}" stop-opacity="${isGraphite ? 0.9 : 0.55}"/>
        <stop offset="0.55" stop-color="${glow}" stop-opacity="${isGraphite ? 0.3 : 0.14}"/>
        <stop offset="1" stop-color="${glow}" stop-opacity="0"/>
      </radialGradient>
      <linearGradient id="tee" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="${darkInk ? '#1B1E28' : '#FFFFFF'}"/>
        <stop offset="1" stop-color="${darkInk ? '#0E1016' : atL(t.bg, 0.93, 0.03)}"/>
      </linearGradient>
      <filter id="lift" x="-20%" y="-20%" width="140%" height="150%">
        <feGaussianBlur in="SourceAlpha" stdDeviation="20"/><feOffset dy="22"/>
        <feComponentTransfer><feFuncA type="linear" slope="${darkInk ? 0.22 : 0.30}"/></feComponentTransfer>
        <feFlood flood-color="${shift(t.bg, -0.42)}" result="c"/><feComposite in="c" in2="SourceAlpha" operator="in"/>
      </filter>`;
    body = `<rect width="${S}" height="${S}" fill="url(#field)"/><rect width="${S}" height="${S}" fill="url(#glow)"/>`;
    const shadowColor = shift(t.bg, -0.45);
    const m = mark({ lanes, laneOpacity, tee: t.ink, teeFill: 'url(#tee)' });
    if (concept === 'B') {
      // The page rising under the hero.
      body += `<path d="M0 ${S} V 760 Q 0 650 110 650 H 914 Q 1024 650 1024 760 V ${S} Z" fill="#FFFFFF" fill-opacity="0.16"/>`;
    }
    if (concept === 'C') {
      body += `<rect x="112" y="112" width="800" height="800" rx="200" fill="#FFFFFF" fill-opacity="0.14" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="3"/>`;
    }
    body += `<g style="filter: drop-shadow(0 22px 26px ${shadowColor}66)">${m}</g>`;
  } else if (mode === 'dark') {
    // Night: the page's near-black, lit from behind the mark in the theme's light.
    const base = '#0E1016', lift = '#181B26';
    const glow = t.lanesDark;
    defs = `
      <linearGradient id="field" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="${lift}"/><stop offset="1" stop-color="${base}"/>
      </linearGradient>
      <radialGradient id="glow" cx="0.5" cy="0.44" r="0.6">
        <stop offset="0" stop-color="${glow}" stop-opacity="${isGraphite ? 0.28 : 0.46}"/>
        <stop offset="0.5" stop-color="${glow}" stop-opacity="${isGraphite ? 0.08 : 0.14}"/>
        <stop offset="1" stop-color="${glow}" stop-opacity="0"/>
      </radialGradient>
      <linearGradient id="tee" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="${atL(glow, 0.9, 0.04)}"/>
      </linearGradient>`;
    body = `<rect width="${S}" height="${S}" fill="url(#field)"/><rect width="${S}" height="${S}" fill="url(#glow)"/>`;
    if (concept === 'B') {
      body += `<path d="M0 ${S} V 760 Q 0 650 110 650 H 914 Q 1024 650 1024 760 V ${S} Z" fill="#FFFFFF" fill-opacity="0.06"/>`;
    }
    if (concept === 'C') {
      body += `<rect x="112" y="112" width="800" height="800" rx="200" fill="#FFFFFF" fill-opacity="0.05" stroke="#FFFFFF" stroke-opacity="0.16" stroke-width="3"/>`;
    }
    const m = mark({ lanes: glow, laneOpacity: [0.62, 0.82, 1], tee: '#FFFFFF', teeFill: 'url(#tee)' });
    body += `<g style="filter: drop-shadow(0 18px 28px #00000080)">${m}</g>`;
  } else {
    // Tinted: greys on black; the system lays the tint over it.
    defs = `
      <radialGradient id="glow" cx="0.5" cy="0.44" r="0.6">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.16"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </radialGradient>`;
    body = `<rect width="${S}" height="${S}" fill="#000000"/><rect width="${S}" height="${S}" fill="url(#glow)"/>`;
    body += mark({ lanes: '#FFFFFF', laneOpacity: [0.38, 0.55, 0.75], tee: '#FFFFFF' });
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${S}" height="${S}" viewBox="0 0 ${S} ${S}"><defs>${defs}</defs>${body}</svg>`;
}

(async () => {
  const out = process.argv[2], concept = process.argv[3] || 'A';
  const themes = (process.argv[4] || Object.keys(THEMES).join(',')).split(',');
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  for (const theme of themes) for (const mode of ['light', 'dark', 'tinted']) {
    await page.setContent(`<html><body style="margin:0;background:#000">${svg(theme, mode, concept)}</body></html>`);
    await page.screenshot({ path: path.join(out, `${theme}-${mode}.png`), clip: { x: 0, y: 0, width: 1024, height: 1024 }, omitBackground: false });
  }
  await browser.close();
})();
