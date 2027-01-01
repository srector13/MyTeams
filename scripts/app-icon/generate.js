// myTeams app icons. Renders with Playwright (Chromium):
//   node scripts/app-icon/generate.js themes <outDir>            every theme: <theme>-light|dark|tinted.png, 1024 px
//   node scripts/app-icon/generate.js teams <outDir> <pairs.json> team icons: <FIELD>-<LANES>.png, 1024 px
//
// The art is the designer's mark on a field lit from above. Every gradient
// runs straight down, so each row of the field is one colour: the icons
// compress to a fraction of what a radial glow costs in the app's bundle.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');

// ---- OKLCH (as the app's TeamColors) ----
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
// A blue moved lighter or darker at a fixed OKLCH hue drifts to violet once
// sRGB clips it. Blues are turned a few degrees toward cyan as they move,
// so a blue field stays blue from its top to its foot.
function shade(hex, dl) {
  const o = toOKLCH(hex);
  let h = o.h;
  if (o.c > 0.04 && h > 245 && h < 285) h -= Math.min(Math.abs(dl) * 70, 12) * (1 - Math.abs(h - 265) / 40);
  return fromOKLCH({ l: Math.min(Math.max(o.l + dl, 0), 1), c: o.c, h });
}
const mixHex = (a, b, t) => '#' + [0, 1, 2].map(i => {
  const x = parseInt(a.replace('#', '').substr(i * 2, 2), 16), y = parseInt(b.replace('#', '').substr(i * 2, 2), 16);
  return Math.round(x + (y - x) * t).toString(16).padStart(2, '0');
}).join('').toUpperCase();
function luminance(hex) { const v = parseInt(hex.replace('#', ''), 16); return 0.2126 * lin((v >> 16 & 255) / 255) + 0.7152 * lin((v >> 8 & 255) / 255) + 0.0722 * lin((v & 255) / 255); }
const contrast = (a, b) => { const x = luminance(a), y = luminance(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };

// ---- Themes: the designer's palettes (BrandTheme.swift). Classic is the
// brand blue, a truer blue than cobalt's. ----
const THEMES = {
  classic:  { bg: '#0B5CE0', lanesDark: '#4C8DF6', ink: '#FFFFFF' },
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

// ---- The mark, on the designer's 1024 grid: three lanes, concentric
// arches round (328,446) and (696,446), each 34 wide; the tee between. ----
const RADII = [157, 103, 49];
const laneSide = (r, side) => side < 0
  ? `M ${328 - r} 751 V 446 A ${r} ${r} 0 0 1 328 ${446 - r}`
  : `M 696 ${446 - r} A ${r} ${r} 0 0 1 ${696 + r} 446 V 751`;
const bars = RADII.map(r => `<rect x="328" y="${446 - r - 17}" width="368" height="34"/>`).join('');
const stems = [441, 495, 549].map(x => `<rect x="${x}" y="380" width="34" height="371"/>`).join('');
// `lanes`: one colour and an opacity per lane, outermost first.
function mark(lanes, tee) {
  const ls = RADII.map((r, i) => [-1, 1].map(side =>
    `<path d="${laneSide(r, side)}" stroke="${lanes[i].color}" stroke-opacity="${lanes[i].opacity}" stroke-width="34" fill="none"/>`).join('')).join('');
  return `<g>${ls}</g><g fill="${tee}">${bars}${stems}</g>`;
}
// Glass lanes: one ink, three strengths, faintest outermost.
const glass = (color, strengths) => strengths.map(opacity => ({ color, opacity }));
// Coloured lanes: solid, a shade deeper toward the outside, so a second
// team colour never mixes with the field into a third.
const solid = color => [-0.07, -0.035, 0].map(dl => ({ color: shade(color, dl), opacity: 1 }));

const field = stops => `<linearGradient id="field" x1="0" y1="0" x2="0" y2="1">${stops.map(([at, c]) => `<stop offset="${at}" stop-color="${c}"/>`).join('')}</linearGradient>`;
const frame = (defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024"><defs>${defs}</defs><rect width="1024" height="1024" fill="url(#field)"/>${body}</svg>`;

function themeSVG(theme, mode) {
  const t = THEMES[theme], darkInk = t.ink !== '#FFFFFF', isGraphite = theme === 'graphite';
  if (mode === 'light') {
    // Lit from above: lightest a third of the way down, behind the mark's head.
    const stops = isGraphite
      ? [[0, '#FAFAFC'], [0.32, '#FFFFFF'], [1, shade(t.bg, -0.09)]]
      : [[0, shade(t.bg, 0.07)], [0.32, shade(t.bg, 0.09)], [1, shade(t.bg, -0.15)]];
    const lanes = isGraphite ? glass(t.lanesLight, [0.55, 0.75, 0.95]) : glass('#FFFFFF', darkInk ? [0.46, 0.66, 0.88] : [0.38, 0.56, 0.78]);
    return frame(field(stops), mark(lanes, t.ink));
  }
  if (mode === 'dark') {
    // Night: the page's near-black, the theme's light falling from above.
    const base = '#0E1016', k = isGraphite ? 0.10 : 0.20;
    const stops = [[0, mixHex(base, t.lanesDark, k * 0.7)], [0.34, mixHex(base, t.lanesDark, k)], [1, base]];
    return frame(field(stops), mark(glass(t.lanesDark, [0.62, 0.82, 1]), '#FFFFFF'));
  }
  // Tinted: greys on black; the system lays its tint over it.
  return frame(field([[0, '#000000'], [1, '#000000']]), mark(glass('#FFFFFF', [0.38, 0.55, 0.75]), '#FFFFFF'));
}

// A team's icon: its colour as the field, its second colour as the lanes.
function teamSVG(fieldHex, lanesHex) {
  const f = '#' + fieldHex, l = '#' + lanesHex, pale = toOKLCH(f).l > 0.82, black = toOKLCH(f).l < 0.18;
  const stops = pale ? [[0, shade(f, -0.01)], [0.32, f], [1, shade(f, -0.10)]]
    : black ? [[0, shade(f, 0.10)], [0.32, shade(f, 0.13)], [1, f]]
    : [[0, shade(f, 0.055)], [0.32, shade(f, 0.075)], [1, shade(f, -0.13)]];
  const tee = contrast(f, '#FFFFFF') >= 2.2 ? '#FFFFFF' : '#0E1016';
  const ink = lanesHex === 'FFFFFF' || lanesHex === '0E1016';
  return frame(field(stops), mark(ink ? glass(l, [0.40, 0.58, 0.80]) : solid(l), tee));
}

module.exports = { THEMES, themeSVG, teamSVG, shade, toOKLCH };
if (require.main === module) (async () => {
  const [mode, out, arg] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 1024, height: 1024 }, deviceScaleFactor: 1 });
  const render = async (svg, name) => {
    await page.setContent(`<html><body style="margin:0;background:#000">${svg}</body></html>`);
    await page.screenshot({ path: path.join(out, name), clip: { x: 0, y: 0, width: 1024, height: 1024 } });
  };
  if (mode === 'themes') {
    for (const theme of Object.keys(THEMES)) for (const m of ['light', 'dark', 'tinted']) await render(themeSVG(theme, m), `${theme}-${m}.png`);
  } else if (mode === 'teams') {
    for (const [f, l] of JSON.parse(fs.readFileSync(arg))) await render(teamSVG(f, l), `${f}-${l}.png`);
  } else {
    console.error('usage: generate.js themes <outDir> | teams <outDir> <pairs.json>'); process.exitCode = 1;
  }
  await browser.close();
})();
