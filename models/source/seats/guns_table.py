#!/usr/bin/env python3
"""guns_table.py: what every gun out of Blender is made of, for the gunsmith. Reads the project only, writes guns.json
and guns_tables.md into work/.   python3 -I guns_table.py
Axes are the game's: barrel -Z, top +Y, right +X, (0,0,0) the middle of the closed hand, studs at full size (a shouldered
gun is drawn at 0.56 of that in first person).  Everything geometric is measured on the triangles in models/*.glb."""
import glob, json, os, re, struct, sys
import numpy as np
OWN = os.path.dirname(os.path.abspath(__file__)); P = os.path.normpath(os.path.join(OWN, '..', '..', '..')); HERE = os.path.join(OWN, 'work'); os.makedirs(HERE, exist_ok=True)
SRC = P + '/models/source/guns'
HIDDEN = {'Shell', 'Loader'}                       # GunPieces.Brought: transparent on every copy
KINDS = ('Sight', 'SightRear', 'SightFront', 'Muzzle', 'Stock', 'Grip', 'Guard', 'Mag', 'Rail', 'Barrel', 'Slide')
r4 = lambda v: [round(float(q), 4) for q in v]

# ---- glb ---------------------------------------------------------------------------------------------------------------
def read(path):
    d = open(path, 'rb').read(); assert d[:4] == b'glTF'
    n = struct.unpack_from('<I', d, 12)[0]; j = json.loads(d[20:20 + n]); return j, memoryview(d)[28 + n:]
def acc(j, b, i):
    a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
    ty = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}[a['componentType']]; w = {'SCALAR': 1, 'VEC3': 3, 'VEC2': 2, 'VEC4': 4}[a['type']]
    o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride'); sz = np.dtype(ty).itemsize * w
    if st and st != sz: return np.stack([np.frombuffer(b, ty, w, o + k * st) for k in range(a['count'])])
    q = np.frombuffer(b, ty, a['count'] * w, o); return q.reshape(-1, w) if w > 1 else q
def picture(b, j, i):
    im = j['images'][i]; v = j['bufferViews'][im['bufferView']]; o = v.get('byteOffset', 0); q = bytes(b[o:o + v['byteLength']])
    if q[:4] == b'\x89PNG': wh = struct.unpack('>II', q[16:24])
    else:
        k = 2; wh = (0, 0)
        while k < len(q):
            m, L = q[k + 1], struct.unpack('>H', q[k + 2:k + 4])[0]
            if m in (0xC0, 0xC1, 0xC2): h, w = struct.unpack('>HH', q[k + 5:k + 9]); wh = (w, h); break
            k += 2 + L
    return {'mime': im.get('mimeType'), 'px': list(wh), 'bytes': v['byteLength']}
def gather():
    out = {}
    for path in sorted(glob.glob(P + '/models/Guns-*.glb')) + [P + '/models/Sawn-Off.glb']:
        j, b = read(path)
        for n in j['nodes']:
            if 'mesh' not in n: continue
            pre, _, short = n['name'].partition('_')
            if not short: pre, short = 'SawnOff', n['name']
            t = np.array(n.get('translation', [0, 0, 0])); mesh = j['meshes'][n['mesh']]; tri, low, high, mats = [], [], [], set()
            for p in mesh['primitives']:
                a = j['accessors'][p['attributes']['POSITION']]; low.append(np.array(a['min']) + t); high.append(np.array(a['max']) + t)
                tri.append((acc(j, b, p['attributes']['POSITION']) + t)[acc(j, b, p['indices']).astype(int)].reshape(-1, 3, 3)); mats.add(p.get('material'))
            g = out.setdefault(pre, {'file': os.path.basename(path), 'pieces': {}, 'mats': set(), 'pics': {}})
            g['pieces'][short] = dict(low=np.min(low, 0), high=np.max(high, 0), tri=np.concatenate(tri)); g['mats'] |= mats
            for m in mats:
                if m is None: continue
                for i in re.findall(r"'index': (\d+)", str(j['materials'][m])): k = j['textures'][int(i)]['source']; g['pics'].setdefault(k, picture(b, j, k))
    return out

# ---- measuring ---------------------------------------------------------------------------------------------------------
def column(tri, xs, zs, top=True):
    """The highest (lowest) point of these triangles over every (x, z)."""
    X, Z = np.meshgrid(xs, zs); q = np.stack([X.ravel(), Z.ravel()], 1); best = np.full(len(q), -np.inf)
    lo, hi = tri[:, :, 2].min(1), tri[:, :, 2].max(1); xl, xh = tri[:, :, 0].min(1), tri[:, :, 0].max(1)
    keep = (xh >= xs[0]) & (xl <= xs[-1]) & (hi >= zs[0]) & (lo <= zs[-1])
    for t in tri[keep]:
        a, b, c = t[:, [0, 2]]; d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-12: continue
        near = np.flatnonzero((q[:, 1] >= t[:, 2].min()) & (q[:, 1] <= t[:, 2].max()) & (q[:, 0] >= t[:, 0].min()) & (q[:, 0] <= t[:, 0].max()))
        if not len(near): continue
        p = q[near] - a; u = (p[:, 0] * (c[1] - a[1]) - (c[0] - a[0]) * p[:, 1]) / d; v = ((b[0] - a[0]) * p[:, 1] - p[:, 0] * (b[1] - a[1])) / d
        ok = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6); y = t[0, 1] + u * (t[1, 1] - t[0, 1]) + v * (t[2, 1] - t[0, 1]); y = y if top else -y
        best[near[ok]] = np.maximum(best[near[ok]], y[ok])
    return (best if top else -best).reshape(len(zs), len(xs))
def teeth(y):
    """Cuts between teeth in a profile with 5 mm steps: how many, how deep."""
    y = np.where(np.isfinite(y), y, np.nanmin(np.where(np.isfinite(y), y, np.nan)) if np.isfinite(y).any() else 0)
    if len(y) < 30: return 0, 0
    crest = np.array([y[max(0, i - 9):i + 10].max() for i in range(len(y))]); low = (crest - y > .008) & (crest - y < .07)
    at = np.flatnonzero(low[1:] & ~low[:-1]) * .005; gap = np.diff(at)          # a rail's cuts come every .058 to .072 studs, vents and ribs do not
    if len(gap) < 4: return len(at), 0
    m = float(np.median(gap)); return len(at), round(m, 3) if .05 <= m <= .085 and np.mean(np.abs(gap - m) < .011) > .7 else 0
def runs(P_, names, top=True, xs=np.array([-.021, 0.0113, .023])):
    """The straight stretches along the top (bottom) of these pieces, once each cut between two teeth is bridged."""
    z = np.arange(-6, 3, .005); C = np.stack([column(P_[n]['tri'], xs, z, top).max(1) if top else column(P_[n]['tri'], xs, z, top).min(1) for n in names]) if names else np.zeros((0, len(z)))
    if not len(C): return [], z, np.full(len(z), np.nan)
    s = 1 if top else -1; raw = (s * C).max(0); who = (s * C).argmax(0)
    crest = np.array([raw[max(0, i - 6):i + 7].max() for i in range(len(z))]); out = []; i = 0
    while i < len(z):
        if not np.isfinite(crest[i]): i += 1; continue
        k = i
        while k + 1 < len(z) and np.isfinite(crest[k + 1]) and abs(crest[k + 1] - crest[i]) < .012: k += 1
        if (k - i) * .005 >= .22:
            w = who[i:k + 1][np.isfinite(raw[i:k + 1])]; y = float(np.median(crest[i:k + 1]))
            cuts, pitch = teeth(raw[i:k + 1])
            out.append({'z': [round(float(z[i]), 3), round(float(z[k]), 3)], 'long': round((k - i) * .005, 3), 'y': round(s * y, 4), 'teeth': cuts, 'pitch': pitch, 'on': sorted({names[q] for q in w})})
        i = k + 1
    return out, z, s * raw
def width_at(P_, names, z0, z1, y, deep=.03):
    T = np.concatenate([P_[n]['tri'] for n in names]).reshape(-1, 3); q = T[(T[:, 2] > z0) & (T[:, 2] < z1) & (T[:, 1] > y - deep) & (T[:, 1] < y + .01)]
    return round(float(q[:, 0].max() - q[:, 0].min()), 3) if len(q) else None

# ---- the config --------------------------------------------------------------------------------------------------------
def config():
    t = open(P + '/src/shared/Config/WeaponConfig.lua').read(); out = {}
    for m in re.finditer(r'\n\t\[Enums\.Weapon\.(\w+)\] = \{\n(.*?)\n\t\},', t, re.S):
        b = re.sub(r'--\[\[.*?\]\]', '', m[2], flags=re.S); b = re.sub(r'--[^\n]*', '', b); d = {}
        for k in ('displayName', 'modelName', 'class', 'fireMode', 'scope'):
            q = re.search(rf'\n?\t\t{k} = "([^"]*)"', b); d[k] = q and q[1]
        q = re.search(r'slot = Enums\.Slot\.(\w+)', b); d['slot'] = q and q[1]
        for k in ('magSize', 'reserveMax', 'aimFov', 'aimTime', 'muzzleFlashSize', 'worldLength', 'reloadPerShell', 'damage', 'rpm'):
            q = re.search(rf'\n?\t\t{k} = ([\d.]+)', b); d[k] = float(q[1]) if q else None
        for k in ('dualWield', 'floorOnly', 'nativeTool', 'codeOnly', 'suppressed'): d[k] = bool(re.search(rf'\t\t{k} = true', b))
        out[m[1]] = d
    e = re.sub(r'--\[\[.*?\]\]', '', open(P + '/src/shared/Config/EconomyConfig.lua').read(), flags=re.S)
    for m in re.finditer(r'\{\s*id = Enums\.Weapon\.(\w+),(.*?)\}', e, re.S):
        q = re.search(r'price = (\d+)', m[2])
        if m[1] in out and q: out[m[1]]['price'] = int(q[1]); out[m[1]]['soon'] = 'soon = true' in m[2]
    return out
def points():
    out = {}
    for f in ('ImportedGuns', 'ImportedModels'):
        t = open(P + f'/src/server/Assets/{f}.lua').read()
        if f == 'ImportedModels': t = 'X = {\n' + t[t.index('[Enums.Weapon.SawnOff] = {'):t.index('-- And all the others')].replace('[Enums.Weapon.SawnOff]', '\tSawnOff', 1)
        for m in re.finditer(r'\n\t+(\w+) = \{\n(\t\tfile = .*?)\n\t\},', t, re.S):
            d = {k: [float(q) for q in v.split(',')] for k, v in re.findall(r'\n\t\t(muzzle|sight|support|port|eject) = V\(([^)]*)\)', m[2])}
            rd = re.search(r'\n\t\trides = \{(.*?)\n\t\t\}', m[2], re.S); mv = re.search(r'\n\t\tmoves = \{(.*?)\n\t\t\}', m[2], re.S)
            d['rides'] = {a.split('_')[1]: b for a, b in re.findall(r'(\w+) = "(\w+)"', rd[1])} if rd else {}
            d['moves'] = {a.split('_')[1]: b for a, b in re.findall(r'\n\t+(\w+) = \{ (?:"|GunPieces\.)(\w+)', mv[1])} if mv else {}
            for k in ('lights', 'always'):
                q = re.search(rf'\n\t\t{k} = \{{(.*?)\n\t\t\}}', m[2], re.S); d[k] = len(re.findall(r'\n\t+\{', q[1])) if q else 0
            out[m[1]] = d
    return out

def one(gid, g, pt):
    P_ = g['pieces']; seen = [n for n in P_ if n not in HIDDEN]; low = np.min([P_[n]['low'] for n in seen], 0); high = np.max([P_[n]['high'] for n in seen], 0)
    d = dict(file=g['file'], pieces={}, points={k: pt[k] for k in ('sight', 'muzzle', 'support', 'port', 'eject') if k in pt}, moves=pt['moves'], rides=pt['rides'], lights=pt['lights'], always=pt['always'])
    d['points']['grip'] = [0, 0, 0]
    for n, p in P_.items(): d['pieces'][n] = {'middle': r4((p['low'] + p['high']) / 2), 'size': r4(p['high'] - p['low']), 'triangles': len(p['tri'])}
    d['kinds'] = {k: (k in P_) for k in KINDS}
    d['meshes'], d['triangles'] = len(P_), sum(len(p['tri']) for p in P_.values()); d['mostTriangles'] = max((len(p['tri']), n) for n, p in P_.items())
    d['textures'] = [q for q in g['pics'].values()]; d['materials'] = len(g['mats'])
    d['box'] = {'low': r4(low), 'high': r4(high)}; d['length'], d['height'], d['width'] = [round(float(v), 3) for v in (high - low)[[2, 1, 0]]]
    d['behindHand'] = round(float(high[2]), 3); d['shoulder'] = bool(high[2] >= .9)       # Guns/Held STOCK (lights, a few hundredths, left out)
    text = open(f'{SRC}/{"sawn-off" if gid == "SawnOff" else gid}/' + ('gun.py' if os.path.exists(f'{SRC}/{"sawn-off" if gid == "SawnOff" else gid}/gun.py') else 'build.py')).read()
    d['sourceSaysRail'] = len(re.findall(r'rail', text, re.I)); d['family'] = sorted(set(re.findall(r'\b(ak|ar15_long|ar15|belt|far|onehand|pair|pistols|poly|shot)\b', ' '.join(re.findall(r'(?:import|from) [^\n]*', text)))))
    s, mz = np.array(pt['sight']), np.array(pt['muzzle'])
    irons = [n for n in P_ if n.startswith('Sight')]; body = [n for n in seen if not n.startswith('Sight') and n not in ('Hammer', 'Charm', 'Cartridges', 'Rod', 'Belt', 'Rounds', 'Trigger', 'Frizzen')]
    top, z, prof = runs(P_, body); under, zu, pu = runs(P_, [n for n in body if n in ('Guard', 'Body', 'Barrel', 'Pump', 'Barrels', 'Gun')], False)
    ahead = [q for q in top if q['z'][0] < .3 and q['z'][1] > -1.6 and q['y'] > mz[1] - .02]        # [front, rear]; one that comes back to the action
    # where a sight would sit: the longest straight stretch on top of the gun over the action; one with teeth first
    for q in ahead: q['wide'] = width_at(P_, q['on'], q['z'][0], q['z'][1], q['y'])
    best = max(ahead, key=lambda q: (q['pitch'] > 0, q['long']), default=None)
    if best:
        a, b = best['z']; near = min(b - .14, max(a + .14, min(b - .14, -.55 if d['shoulder'] else (a + b) / 2)))
        y = best['y']; front = prof[(z < near - .15)]; hidden = float(np.nanmax(np.where(np.isfinite(front), front, -9))) if len(front) else -9
        zf = z[(z < near - .15)][int(np.nanargmax(np.where(np.isfinite(front), front, -9)))]
        d['seat'] = {'z': round(float(near), 3), 'y': y, 'from': best['z'], 'long': best['long'], 'teeth': best['teeth'], 'pitch': best['pitch'], 'on': best['on'], 'wide': best['wide'], 'sightOverSeat': round(float(s[1] - y), 3), 'highestAheadOfIt': [round(hidden, 3), round(float(zf), 3)]}
    d['topRail'] = bool(best and best['pitch'])
    d['topRuns'] = [q for q in top if q['y'] > mz[1] - .05]; d['underRuns'] = [q for q in under if q['z'][0] < -.6 and q['z'][0] > mz[2] - .02]
    # room round the axis for something longer or thicker at the front: how near the rest of the gun comes to it
    mouth = min([float(P_[n]['low'][2]) for n in ('Muzzle', 'Barrel', 'Barrels') if n in P_] or [float(low[2])]); own = {'Muzzle', 'Barrel', 'Barrels', 'Rocket', 'Flare'}
    v = np.concatenate([P_[n]['tri'].reshape(-1, 3) for n in seen if n not in own] or [np.full((1, 3), 9.)]); q = v[v[:, 2] < mouth + .30]; clear = round(float(np.hypot(q[:, 0] - mz[0], q[:, 1] - mz[1]).min()), 3) if len(q) else None
    # the muzzle: what stands on the axis at the front, and how thick
    T = {n: P_[n]['tri'].reshape(-1, 3) for n in seen}; last = [(float(v[:, 2].min()), n) for n, v in T.items()]; end, who = min(last)
    d['muzzle'] = {'ownPiece': 'Muzzle' in P_, 'frontmost': who, 'frontmostZ': round(end, 3), 'pointAheadOfFront': round(end - float(mz[2]), 3), 'nearestOtherThing': clear}
    for n in ('Muzzle', 'Barrel', 'Barrels', 'Guard'):
        if n not in P_: continue
        v = T[n]; q = v[(v[:, 2] < v[:, 2].min() + .10)]; d['muzzle'][n] = {'z': r4([v[:, 2].min(), v[:, 2].max()]), 'radiusAtFront': round(float(np.hypot(q[:, 0] - mz[0], q[:, 1] - mz[1]).max()), 3)}
    if 'Muzzle' in P_ and 'Barrel' in P_:
        v = T['Barrel']; z0 = P_['Muzzle']['high'][2]; q = v[(v[:, 2] < z0 + .06) & (np.hypot(v[:, 0] - mz[0], v[:, 1] - mz[1]) < .12)]
        d['muzzle']['barrelGoesOnUnderIt'] = bool(P_['Barrel']['low'][2] < z0 - .02); d['muzzle']['barrelRadiusBehindIt'] = round(float(np.hypot(q[:, 0] - mz[0], q[:, 1] - mz[1]).max()), 3) if len(q) else None
    d['lineOverBore'] = round(float(s[1] - mz[1]), 3); d['behindHandWithoutStock'] = round(max(float(P_[n]['high'][2]) for n in seen if n != 'Stock'), 3)
    d['irons'] = {n: r4([P_[n]['low'][1], P_[n]['high'][1], P_[n]['low'][2], P_[n]['high'][2]]) for n in irons}
    return d

def main():
    G, C, PT = gather(), config(), points(); out = {}
    ids = [q for q in PT if q not in ('DualBerettasL', 'DualBerettasR')] + ['DualBerettas']
    for gid in ids:
        c = C[gid]; base = {'id': gid, **c}
        if gid == 'DualBerettas': base.update(one('DualBerettasR', G['DualBerettasR'], PT['DualBerettasR'])); base['halves'] = {h: one(h, G[h], PT[h]) for h in ('DualBerettasL', 'DualBerettasR')}; base['meshes'] = 2 * base['meshes']; base['triangles'] = sum(q['triangles'] for q in base['halves'].values())
        else: base.update(one(gid, G[gid], PT[gid]))
        out[gid] = base
    order = ['Rifle', 'Marksman', 'SMG', 'LMG', 'Shotgun', 'Pistol', 'Launcher', 'Special']; ids = sorted(out, key=lambda q: (order.index(out[q]['class']) if out[q]['class'] in order else 9, q))
    out = {q: out[q] for q in ids}; said = {}      # (what makes sense on which gun was a judgement, and stands in GunsmithConfig now)
    for q in ids: out[q]['proposal'] = {k: {'fits': v[0], 'why': v[1]} for k, v in said.get(q, {}).items()}
    json.dump(out, open(HERE + '/guns.json', 'w'), indent=1); L = []; w = L.append
    n = lambda v: '-' if v is None else f'{v:g}'; V = lambda v: '-' if v is None else '(' + ', '.join(f'{q:g}' for q in v) + ')'
    w('### Table A: what each gun is\n\n| id | shown as | class / slot | mode | mag | price | aimFov | file | meshes | tris | L x H studs | behind hand |\n|---|---|---|---|---|---|---|---|---|---|---|---|')
    for i, d in out.items(): w(f'| {i} | {d["displayName"]} | {d["class"]} / {d["slot"]} | {d["fireMode"]} | {n(d["magSize"])} | {"floor only" if d["floorOnly"] and not d.get("price") else n(d.get("price"))} | {n(d["aimFov"])} | {d["file"][:-4]} | {d["meshes"]} | {d["triangles"]} | {d["length"]:.2f} x {d["height"]:.2f} | {d["behindHand"]:.2f}{" S" if d["shoulder"] else ""} |')
    w('\n### Table B: pieces and points\n\n| id | pieces (without the prefix) | Sight | Muzzle | Support |\n|---|---|---|---|---|')
    for i, d in out.items(): w(f'| {i} | {" ".join(d["pieces"])} | {V(d["points"].get("sight"))} | {V(d["points"]["muzzle"])} | {V(d["points"].get("support"))} |')
    w('\n### Table C: which named pieces it has\n\n| id | ' + ' | '.join(KINDS) + ' |\n|---' * 1 + '|---' * len(KINDS) + '|')
    for i, d in out.items(): w(f'| {i} | ' + ' | '.join('x' if d['kinds'][k] else '' for k in KINDS) + ' |')
    w('\n### Table D: the top, measured\n\n| id | toothed rail | rail z from..to | top y | wide | on | line of sight over it | highest thing ahead (own sight pieces left out) y @ z | "rail" in gun.py |\n|---|---|---|---|---|---|---|---|---|')
    for i, d in out.items():
        s = d.get('seat')
        w(f'| {i} | {"YES" if d["topRail"] else "no"} | ' + (f'{s["from"][0]:g}..{s["from"][1]:g} ({s["teeth"]} cuts) | {s["y"]:.3f} | {n(s["wide"])} | {"+".join(s["on"])} | {s["sightOverSeat"]:+.3f} | {s["highestAheadOfIt"][0]:g} @ {s["highestAheadOfIt"][1]:g}' if s else '- | - | - | - | - | -') + f' | {d["sourceSaysRail"]} |')
    w('\n### Table E: the front, measured\n\n| id | Muzzle piece | its z | its radius | barrel radius behind it | bare barrel end radius | Muzzle point ahead of the front | frontmost piece | line of sight over the bore | flat run under the fore-end: z, y, cuts | nearest other thing to the axis there |\n|---|---|---|---|---|---|---|---|---|---|---|')
    for i, d in out.items():
        m = d['muzzle']; q = m.get('Muzzle'); b = m.get('Barrel') or m.get('Barrels'); u = [r for r in d['underRuns'] if set(r['on']) & {'Guard', 'Pump', 'Body', 'Barrel'}]; u = max([r for r in u if 'Guard' in r['on']] or u, key=lambda r: (r['pitch'] > 0, r['long']), default=None)
        w(f'| {i} | {"yes" if q else "NO"} | {V(q["z"]) if q else "-"} | {n(q and q["radiusAtFront"])} | {n(m.get("barrelRadiusBehindIt"))} | {n(b["radiusAtFront"]) if b and not q else "-"} | {m["pointAheadOfFront"]:g} | {m["frontmost"]} | {d["lineOverBore"]:g} | ' + (f'{u["z"][0]:g}..{u["z"][1]:g}, y {u["y"]:g}, {"toothed" if u["pitch"] else "plain"}, {"+".join(u["on"])}' if u else '-') + f' | {n(m["nearestOtherThing"])} |')
    w('\n### Table F: triangles and pictures\n\n| id | most in one mesh | pictures | their px | MB in the file |\n|---|---|---|---|---|')
    for i, d in out.items(): w(f'| {i} | {d["mostTriangles"][1]} {d["mostTriangles"][0]} | {len(d["textures"])} | {sorted({q["px"][0] for q in d["textures"]})} | {sum(q["bytes"] for q in d["textures"]) / 1e6:.2f} |')
    w('\n### Table G: what makes sense on it (a judgement, not a measurement)\n')
    for i, d in out.items(): w(f'- **{i}**: ' + '; '.join(f'{k}: **{v["fits"]}**' + (f' ({v["why"]})' if v['why'] != '-' else '') for k, v in d['proposal'].items()))
    open(HERE + '/guns_tables.md', 'w').write('\n'.join(L) + '\n'); print(len(out), 'guns')
main()
