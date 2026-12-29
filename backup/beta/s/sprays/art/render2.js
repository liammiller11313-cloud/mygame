// Turns dumps of a screen into pictures.
//
//   node render.js <dump.json> [more dumps]        writes <dump>.png beside each and prints its path
//
// A dump (dump.luau) is a flat list of what is drawn, the lowest first, every number in points of the glass.
// Pictures come from pictures/pictures.json (asset id -> file) and from env PICTURES, a JSON of the same kind.
// What has no picture is a thin box with its id. env NOBUTTONS=1 leaves Roblox's own buttons and the notch out,
// env BACK is another CSS background for what stands behind the screens (the 3D world is not drawn).
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const FONTS = '/home/user/mygame/tests/rig/client/fonts';
const PICTURES = '/home/user/mygame/tests/rig/client/pictures';

const mime = (file) => (/\.jpe?g$/i.test(file) ? 'image/jpeg' : 'image/png');
const uri = {};
function pictures(table, folder) {
  for (const [id, file] of Object.entries(table)) {
    const full = path.isAbsolute(file) ? file : path.join(folder, file);
    if (fs.existsSync(full)) uri[id] = `data:${mime(full)};base64,` + fs.readFileSync(full).toString('base64');
  }
}
pictures(JSON.parse(fs.readFileSync(path.join(PICTURES, 'pictures.json'), 'utf8')), PICTURES);
if (process.env.PICTURES) pictures(JSON.parse(process.env.PICTURES), process.cwd());

// One family name per file, so that a sign the first file lacks is looked for in the next.
let faces = '';
const chain = {};
for (const file of fs.readdirSync(FONTS)) {
  const m = /^(\w+)-(\d+)-(\w+)-(.+)\.woff2$/.exec(file);
  if (!m) continue;
  const [, family, weight, style, subset] = m;
  const name = `${family}_${subset.replace('-', '_')}`;
  (chain[family] = chain[family] || new Set()).add(name);
  faces += `@font-face{font-family:${name};font-weight:${weight};font-style:${style};src:url(data:font/woff2;base64,${fs.readFileSync(path.join(FONTS, file)).toString('base64')})}\n`;
}
const familyOf = (family) => {
  const own = [...(chain[family] || [])].sort((a, b) => (a.endsWith('_latin') ? -1 : b.endsWith('_latin') ? 1 : 0));
  return [...own, ...(family === 'Roboto' ? [] : ['Roboto_latin', 'Roboto_latin_ext', 'Roboto_math', 'Roboto_symbols']), 'sans-serif'].join(',');
};

const CSS = `${faces}
*{box-sizing:border-box;margin:0;padding:0}
html,body{background:transparent}
.a{position:absolute}
.f{position:absolute;inset:0}
.l{position:absolute;white-space:pre;font-kerning:normal;font-variant-ligatures:none}
.b{border:1px dashed rgba(120,170,220,.6);color:rgba(170,200,230,.85);font:9px/11px sans-serif;overflow:hidden;display:flex;align-items:center;justify-content:center;text-align:center;word-break:break-all}
`;
const rgba = (c, t) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, Math.min(1, 1 - t)).toFixed(4)})`;
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const px = (v) => `${Number(v).toFixed(3)}px`;

function at(keys, t) {
  for (let i = 1; i < keys.length; i++) {
    if (t <= keys[i][0]) {
      const [t0, a] = keys[i - 1], [t1, b] = keys[i];
      const k = t1 === t0 ? 1 : (t - t0) / (t1 - t0);
      return Array.isArray(a) ? a.map((v, j) => v + (b[j] - v) * k) : a + (b - a) * k;
    }
  }
  return keys[keys.length - 1][1];
}
// A UIGradient over a box: 0 degrees runs left to right, 90 top to bottom, the offset is in shares of the box.
function gradient(g, w, h, make) {
  const times = [...new Set([...g.alpha.map((k) => k[0]), ...g.color.map((k) => k[0])])].sort((a, b) => a - b);
  const r = (g.rot * Math.PI) / 180;
  const long = Math.abs(w * Math.cos(r)) + Math.abs(h * Math.sin(r)) || 1;
  const off = (g.off[0] * w * Math.cos(r) + g.off[1] * h * Math.sin(r)) / long;
  const list = times.map((t) => `${make(at(g.color, t), at(g.alpha, t))} ${((t + off) * 100).toFixed(3)}%`);
  return `linear-gradient(${(g.rot + 90).toFixed(3)}deg,${list.join(',')})`;
}
const tinted = (base, baseT) => (c, a) =>
  rgba(base.map((v, i) => Math.round((v * c[i]) / 255)), 1 - (1 - baseT) * (1 - a));

const filters = {};
function tint(color) {
  if (color[0] === 255 && color[1] === 255 && color[2] === 255) return '';
  const id = 'k' + color.map(Math.round).join('_');
  const c = color.map((v) => (v / 255).toFixed(4));
  filters[id] = `<filter id="${id}" color-interpolation-filters="sRGB"><feColorMatrix type="matrix" values="${c[0]} 0 0 0 0 0 ${c[1]} 0 0 0 0 0 ${c[2]} 0 0 0 0 0 1 0"/></filter>`;
  return `filter:url(#${id});`;
}

function stroke(s, item) {
  if (!s || s.transparency >= 1 || s.thickness <= 0) return '';
  const t = s.thickness, r = item.radius || 0;
  const outer = s.join === 'Miter' && r === 0 ? 0 : r + t;
  const w = item.w + 2 * t, h = item.h + 2 * t;
  if (s.grad) {
    const bg = gradient(s.grad, w, h, tinted(s.color, s.transparency));
    return `<div class="a" style="left:${px(-t)};top:${px(-t)};width:${px(w)};height:${px(h)};border-radius:${px(outer)};padding:${px(t)};background:${bg};-webkit-mask:linear-gradient(#000 0 0) content-box,linear-gradient(#000 0 0);-webkit-mask-composite:xor;mask-composite:exclude"></div>`;
  }
  return `<div class="a" style="left:${px(-t)};top:${px(-t)};width:${px(w)};height:${px(h)};border-radius:${px(outer)};border:${px(t)} solid ${rgba(s.color, s.transparency)}"></div>`;
}

function words(t, item) {
  let s = '';
  const edge = t.edge ? `text-shadow:${[[-1, 0], [1, 0], [0, -1], [0, 1], [-0.7, -0.7], [0.7, 0.7], [-0.7, 0.7], [0.7, -0.7]].map(([x, y]) => `${x}px ${y}px ${rgba(t.edge.color, t.edge.transparency)}`).join(',')};` : '';
  const line = t.stroke ? `-webkit-text-stroke:${px(t.stroke.thickness * 2)} ${rgba(t.stroke.color, t.stroke.transparency)};paint-order:stroke fill;stroke-linejoin:round;` : '';
  for (const l of t.lines) {
    const runs = l.runs.map((r) => {
      const st = `font-family:${familyOf(r.family)};font-weight:${r.weight};font-style:${r.italic ? 'italic' : 'normal'};font-size:${px(r.em)};` +
        (item.grad ? '' : `color:${rgba(r.color, r.transparency)};`) + (r.under ? 'text-decoration:underline;' : r.struck ? 'text-decoration:line-through;' : '');
      return `<span style="${st}">${esc(r.text)}</span>`;
    }).join('');
    let fill = '';
    if (item.grad) {
      const first = l.runs[0] || { color: [255, 255, 255], transparency: 0 };
      fill = `background-image:${gradient(item.grad, item.w, item.h, tinted(first.color, first.transparency))};background-size:${px(item.w)} ${px(item.h)};background-position:${px(item.x - l.x)} ${px(item.y - l.y)};background-repeat:no-repeat;-webkit-background-clip:text;color:transparent;`;
    }
    s += `<div class="l" style="left:${px(l.x - item.x)};top:${px(l.y - item.y)};height:${px(l.h)};line-height:${px(l.h)};${edge}${line}${fill}">${runs}</div>`;
  }
  return s;
}

function draw(item, ox, oy) {
  let s = '';
  const round = item.radius ? `border-radius:${px(item.radius)};` : '';
  if (item.bgT < 1 && !item.children) {
    const bg = item.grad ? gradient(item.grad, item.w, item.h, tinted(item.bg, item.bgT)) : rgba(item.bg, item.bgT);
    s += `<div class="f" style="background:${bg};${round}"></div>`;
  }
  if (item.view) s += `<div class="f b" style="${round}border-color:rgba(200,180,130,.6);color:rgba(220,205,170,.9);opacity:${1 - (item.viewT || 0)}">${esc(item.view)}</div>`;
  const im = item.image;
  if (im && im.transparency < 1) {
    if (!uri[im.id]) {
      if (item.w > 6 && item.h > 6) s += `<div class="f b" style="${round}opacity:${1 - im.transparency}">${item.w > 40 ? esc(im.id.replace('rbxassetid://', '')) : ''}</div>`;
    } else {
      const mask = item.grad ? `-webkit-mask-image:${gradient(item.grad, item.w, item.h, (_, a) => `rgba(0,0,0,${1 - a})`)};` : '';
      if (im.scaleType === 'Tile') {
        s += `<div class="f" style="${round}background:url(${uri[im.id]});background-size:${px(im.tile[0])} ${px(im.tile[1])};opacity:${1 - im.transparency};${tint(im.color)}${mask}"></div>`;
      } else {
        const fit = im.scaleType === 'Crop' ? 'cover' : im.scaleType === 'Fit' ? 'contain' : 'fill';
        s += `<img src="${uri[im.id]}" style="position:absolute;width:100%;height:100%;object-fit:${fit};${round}opacity:${1 - im.transparency};${tint(im.color)}${mask}">`;
      }
    }
  }
  for (const each of item.strokes || []) s += stroke(each, item);
  if (item.text) s += words(item.text, item);
  if (item.children) {
    const bg = item.bgT < 1 ? `background:${item.grad ? gradient(item.grad, item.w, item.h, tinted(item.bg, item.bgT)) : rgba(item.bg, item.bgT)};` : '';
    const mask = item.grad ? `-webkit-mask-image:${gradient(item.grad, item.w, item.h, (_, a) => `rgba(0,0,0,${1 - a})`)};` : '';
    s = `<div class="f" style="overflow:hidden;${round}${bg}${mask}${tint(item.groupColor || [255, 255, 255])}">${item.children.map((c) => draw(c, item.x, item.y)).join('')}</div>` + s;
  }
  const turn = item.m ? `transform-origin:${px(-(item.x))} ${px(-(item.y))};transform:matrix(${item.m.map((v) => v.toFixed(6)).join(',')});` : '';
  const fade = item.children && item.opacity < 1 ? `opacity:${item.opacity};` : '';
  const c = item.clip;
  const left = c ? c[0] : ox, top = c ? c[1] : oy;
  let out = `<div class="a" style="left:${px(item.x - left)};top:${px(item.y - top)};width:${px(item.w)};height:${px(item.h)};${turn}${fade}">${s}</div>`;
  if (c) out = `<div class="a" style="left:${px(c[0] - ox)};top:${px(c[1] - oy)};width:${px(c[2])};height:${px(c[3])};overflow:hidden">${out}</div>`;
  return out;
}

const BACK = process.env.BACK || 'linear-gradient(#2b3036 0%,#3a3f42 46%,#4b463c 47%,#2f2b25 100%)';

function chrome(d) {
  if (process.env.NOBUTTONS) return '';
  let s = '';
  const x = d.left + 12, y = d.top + 11;
  s += `<div class="a" style="left:${x}px;top:${y}px;width:44px;height:44px;border-radius:22px;background:rgba(18,18,21,.72);display:flex;align-items:center;justify-content:center"><div style="width:18px;height:18px;border:3px solid #fff;transform:rotate(15deg)"></div></div>`;
  s += `<div class="a" style="left:${x + 54}px;top:${y}px;width:88px;height:44px;border-radius:22px;background:rgba(18,18,21,.72);color:#fff;font:700 15px/44px sans-serif;text-align:center;letter-spacing:9px">&#9993;&#8943;</div>`;
  if (d.left > 0) s += `<div class="a" style="left:0;top:${d.h / 2 - 81}px;width:32px;height:162px;background:#000;border-radius:0 20px 20px 0"></div>`;
  if (d.top > 0) s += `<div class="a" style="top:0;left:${d.w / 2 - 81}px;height:32px;width:162px;background:#000;border-radius:0 0 20px 20px"></div>`;
  if (d.bottom > 0) s += `<div class="a" style="left:${d.w / 2 - Math.min(d.w * 0.18, 76)}px;bottom:8px;height:5px;width:${2 * Math.min(d.w * 0.18, 76)}px;border-radius:3px;background:rgba(255,255,255,.75)"></div>`;
  if (d.left > 0 || d.top > 0) s += `<div class="f" style="border-radius:47px;box-shadow:0 0 0 60px #000"></div>`;
  return s;
}

(async () => {
  const browser = await chromium.launch();
  for (const file of process.argv.slice(2)) {
    const dump = JSON.parse(fs.readFileSync(file, 'utf8'));
    const d = dump.device;
    const page = await browser.newPage({ viewport: { width: Math.ceil(d.w), height: Math.ceil(d.h) }, deviceScaleFactor: 2.5 });
    const body = dump.items.map((item) => draw(item, 0, 0)).join('');
    await page.setContent(`<!doctype html><meta charset="utf-8"><style>${CSS}</style><svg width="0" height="0" style="position:absolute">${Object.values(filters).join('')}</svg><div style="position:relative;overflow:hidden;width:${d.w}px;height:${d.h}px;background:${BACK}">${body}${chrome(d)}</div>`);
    await page.evaluate(() => document.fonts.ready);
    if (process.env.WIDTHS) {
      // For a check of text.luau: how wide the browser finds each line.
      fs.writeFileSync(file.replace(/\.json$/, '.widths.json'), JSON.stringify(await page.evaluate(() => [...document.querySelectorAll('.l')].map((e) => [e.textContent, e.getBoundingClientRect().width]))));
    }
    const out = file.replace(/\.json$/, '') + '.png';
    await page.screenshot({ path: out, omitBackground: true });
    await page.close();
    console.log(out);
  }
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
