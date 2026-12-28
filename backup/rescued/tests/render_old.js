// node render.js <dump.json> <out.png> [deviceScaleFactor]
const { chromium } = require('playwright');
const fs = require('fs');
const D = '/tmp/claude-0/-home-user-mygame/385d5d39-ccd8-5af1-b7ea-089d4d63fc8b/scratchpad/menu3/';
const IMG = {
  'rbxassetid://78563803199573': 'bulb.png',
  'rbxassetid://133615664807337': 'zombieville.png',
  'rbxassetid://78058733807837': 'zombieville.png',
  'rbxassetid://83650761275509': 'clinton.png',
  'rbxassetid://77101509538933': 'clinton.png',
  'rbxassetid://111409477664761': 'crossroads.png',
  'rbxassetid://104163115479249': 'crossroads.png',
  'rbxassetid://81534538414243': 'backrooms_card.png',
  'rbxassetid://94199484442800': 'backrooms.png',
};
const uri = {};
for (const [id, file] of Object.entries(IMG)) {
  uri[id] = 'data:image/png;base64,' + fs.readFileSync(D + 'sim/img/' + file).toString('base64');
}
for (const [id, file] of Object.entries(JSON.parse(process.env.XIMG || '{}'))) uri[id] = 'data:image/png;base64,' + fs.readFileSync(file).toString('base64');
const font = (f) => 'data:font/ttf;base64,' + fs.readFileSync(D + 'fonts/' + f).toString('base64');
const CSS = `
@font-face{font-family:Oswald;src:url(${font('oswald.ttf')});font-weight:200 700}
@font-face{font-family:RobotoCondensed;src:url(${font('robotocondensed.ttf')});font-weight:100 900}
@font-face{font-family:SpecialElite;src:url(${font('specialelite.ttf')})}
*{box-sizing:border-box;margin:0;padding:0}
html,body{background:#000}
.r{position:relative;overflow:hidden}
.n{position:absolute}
.f{position:absolute;inset:0}
.t{position:absolute;inset:0;display:flex;font-kerning:normal}
.t>span{display:block;white-space:pre}
`;
const rgba = (c, t) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, Math.min(1, 1 - t)).toFixed(4)})`;
const lerpKeys = (keys, at) => {
  for (let i = 1; i < keys.length; i++) {
    if (at <= keys[i][0]) {
      const [t0, a] = keys[i - 1], [t1, b] = keys[i];
      const k = t1 === t0 ? 1 : (at - t0) / (t1 - t0);
      return Array.isArray(a) ? a.map((v, j) => v + (b[j] - v) * k) : a + (b - a) * k;
    }
  }
  return keys[keys.length - 1][1];
};
function stops(g, make) {
  const times = [...new Set([...g.alpha.map((k) => k[0]), ...g.color.map((k) => k[0])])].sort((a, b) => a - b);
  const list = [];
  // Both keypoints of a hard edge are kept, a hair apart.
  for (const t of times) {
    list.push(`${make(lerpKeys(g.color, t), lerpKeys(g.alpha, t))} ${((t + g.offset[0]) * 100).toFixed(3)}%`);
  }
  return `linear-gradient(${g.rotation + 90}deg, ${list.join(', ')})`;
}
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
function rich(raw, limit, em) {
  let out = '', shown = 0, i = 0;
  const stack = [];
  while (i < raw.length) {
    if (raw[i] === '<') {
      const end = raw.indexOf('>', i);
      const body = raw.slice(i + 1, end);
      if (body[0] === '/') { out += '</span>'; stack.pop(); }
      else {
        let style = '';
        const c = /color="(rgb\([^"]+\))"/.exec(body), s = /size="(\d+)"/.exec(body);
        if (c) style += `color:${c[1]};`;
        if (s) style += `font-size:${(em.scale * s[1] / em.ratio).toFixed(3)}px;`;
        if (body === 'i') style += 'font-style:italic;';
        if (body === 'b') style += 'font-weight:700;';
        out += `<span style="${style}">`; stack.push(1);
      }
      i = end + 1; continue;
    }
    let ch = raw[i];
    if (ch === '&') { const end = raw.indexOf(';', i); ch = raw.slice(i, end + 1); i = end; }
    else { const cp = String.fromCodePoint(raw.codePointAt(i)); i += cp.length - 1; ch = esc(cp); }
    if (limit < 0 || shown < limit) out += ch;
    shown++; i++;
  }
  return out;
}
function draw(n, ox, oy) {
  let s = '';
  const rot = n.rotation ? `transform:rotate(${n.rotation}deg);` : '';
  const clip = n.clip && !n.rotation ? 'overflow:hidden;' : '';
  const fade = n.opacity !== undefined && n.opacity < 1 ? `opacity:${n.opacity};` : '';
  s += `<div class="n" style="left:${n.x - ox}px;top:${n.y - oy}px;width:${n.w}px;height:${n.h}px;${rot}${fade}">`;
  const radius = n.radius ? `border-radius:${n.radius}px;` : '';
  if (n.bgT < 1) {
    const bg = n.gradient
      ? `background:${stops(n.gradient, (c, a) => rgba([n.bg[0] * c[0] / 255, n.bg[1] * c[1] / 255, n.bg[2] * c[2] / 255].map(Math.round), 1 - (1 - n.bgT) * (1 - a)))};`
      : `background:${rgba(n.bg, n.bgT)};`;
    s += `<div class="f" style="${bg}${radius}"></div>`;
  }
  if (n.viewport) s += `<div class="f" style="display:flex;align-items:center;justify-content:center;border:1px dashed rgba(180,170,150,.55);color:rgba(200,190,170,.8);font:9px sans-serif;opacity:${1 - n.viewport.transparency}">${esc(n.viewport.label)}</div>`;
  if (n.image && n.image.id && !uri[n.image.id] && n.image.transparency < 1 && n.w > 6 && n.h > 6) s += `<div class="f" style="border:1px dashed rgba(120,170,220,.5);opacity:${1 - n.image.transparency}"></div>`;
  if (n.image && n.image.id && uri[n.image.id] && n.image.transparency < 1) {
    const c = n.image.color.map((v) => (v / 255).toFixed(4));
    const id = 'k' + n.image.color.join('_');
    const mask = n.gradient ? `-webkit-mask-image:${stops(n.gradient, (_, a) => `rgba(0,0,0,${1 - a})`)};` : '';
    s += `<svg width="0" height="0" style="position:absolute"><filter id="${id}" color-interpolation-filters="sRGB"><feColorMatrix type="matrix" values="${c[0]} 0 0 0 0 0 ${c[1]} 0 0 0 0 0 ${c[2]} 0 0 0 0 0 1 0"/></filter></svg>`;
    s += `<img src="${uri[n.image.id]}" style="${radius}position:absolute;width:100%;height:100%;object-fit:${n.image.scaleType === 'Crop' ? 'cover' : n.image.scaleType === 'Fit' ? 'contain' : 'fill'};opacity:${1 - n.image.transparency};filter:url(#${id});${mask}">`;
  }
  if (n.border && n.border.transparency < 1 && n.border.gradient) {
    const t = n.border.thickness, m = stops(n.border.gradient, (_, a) => `rgba(0,0,0,${1 - a})`);
    s += `<div style="position:absolute;inset:${-t}px;border:${t}px solid ${rgba(n.border.color, 0)};border-radius:50%;box-sizing:border-box;-webkit-mask-image:${m};-webkit-mask-clip:border-box;-webkit-mask-origin:border-box"></div>`;
  } else if (n.border && n.border.transparency < 1) {
    s += `<div class="f" style="${radius}box-shadow:0 0 0 ${n.border.thickness}px ${rgba(n.border.color, n.border.transparency)}"></div>`;
  }
  if (n.text && n.text.transparency < 1 && n.text.visible !== 0) {
    const t = n.text, ratio = t.size / t.em;
    const jx = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[t.xAlign];
    const jy = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[t.yAlign];
    const limit = t.visible;
    let html;
    if (t.rich) html = rich(t.raw, limit, { scale: n.scale, ratio });
    else {
      let left = limit < 0 ? Infinity : limit;
      html = t.lines.map((line) => { const cut = [...line].slice(0, left).join(''); left -= [...line].length; return esc(cut); }).join('\n');
    }
    const edge = t.edge && t.edge.transparency < 1 ? `text-shadow:-1px 0 ${rgba(t.edge.color, t.edge.transparency)},1px 0 ${rgba(t.edge.color, t.edge.transparency)},0 -1px ${rgba(t.edge.color, t.edge.transparency)},0 1px ${rgba(t.edge.color, t.edge.transparency)};` : '';
    const stroke = t.stroke && t.stroke.transparency < 1 ? `-webkit-text-stroke:${t.stroke.thickness * 2}px ${rgba(t.stroke.color, t.stroke.transparency)};paint-order:stroke fill;` : '';
    const cut = t.truncate ? 'overflow:hidden;text-overflow:ellipsis;max-width:100%;' : '';
    // A typed-on line keeps its full width, so centred text does not slide as it types.
    s += `<div class="t" style="justify-content:${jx};align-items:${jy};text-align:${t.xAlign.toLowerCase()}"><span style="font-family:${t.family};font-weight:${t.weight};${t.italic ? 'font-style:italic;' : ''}font-size:${t.em}px;line-height:${t.size}px;color:${rgba(t.color, t.transparency)};${stroke}${edge}${cut}${t.rich && t.wrapped ? 'white-space:pre-wrap;' : ''}">${html}</span></div>`;
  }
  if (n.children) {
    s += `<div class="f" style="${clip}">` + n.children.map((c) => draw(c, n.x, n.y)).join('') + '</div>';
  }
  return s + '</div>';
}

const BACK = process.env.BACK || 'linear-gradient(#2b3036 0%,#3a3f42 46%,#4b463c 47%,#2f2b25 100%)';
function page_(data) {
  const { w, h } = data.device;
  let body = `<div class="r" style="width:${w}px;height:${h}px;background:${BACK}">`;
  for (const g of data.guis) {
    body += `<div class="n" style="left:${g.x}px;top:${g.y}px;width:${g.w}px;height:${g.h}px">` + g.children.map((c) => draw(c, g.x, g.y)).join('') + '</div>';
  }
  if (data.device.left > 0) {
    body += `<div class="n" style="left:0;top:${h / 2 - 81}px;width:32px;height:162px;background:#000;border-radius:0 20px 20px 0"></div>`;
    body += `<div class="n" style="inset:0;border-radius:47px;box-shadow:0 0 0 60px #000"></div>`;
  }
  if (!process.env.NOTOPBAR) {
    const x = data.device.left + 12, y = 11;
    body += `<div class="n" style="left:${x}px;top:${y}px;width:44px;height:44px;border-radius:22px;background:rgba(18,18,21,.72);display:flex;align-items:center;justify-content:center"><div style="width:18px;height:18px;border:3px solid #fff;transform:rotate(15deg)"></div></div>`;
    body += `<div class="n" style="left:${x + 54}px;top:${y}px;width:88px;height:44px;border-radius:22px;background:rgba(18,18,21,.72)"></div>`;
  }
  if (process.env.MARKS) for (const m of JSON.parse(process.env.MARKS)) body += `<div class="n" style="left:${m[0]}px;top:${m[1]}px;width:${m[2]}px;height:${m[3]}px;border:2px solid #0ff"></div>`;
  return body + '</div>';
}
(async () => {
  const [, , dsf, ...list] = process.argv;
  const browser = await chromium.launch();
  for (const src of list) {
    const data = JSON.parse(fs.readFileSync(src, 'utf8'));
    const { w, h } = data.device;
    const page = await browser.newPage({ viewport: { width: Math.ceil(w), height: Math.ceil(h) }, deviceScaleFactor: Number(dsf) || 1 });
    await page.setContent(`<!doctype html><meta charset="utf-8"><style>${CSS}</style>${page_(data)}`);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(120);
    await page.screenshot({ path: src.replace(/\.json$/, '.png') });
    await page.close();
  }
  await browser.close();
})();
