"""rig_readme.py <tree> [go] : adds a row for every scene and scenario that tests/rig/README.md does not name yet,
out of the first sentence of its own head, and the lines about the bots and the bench that came with alpha 80a."""
import sys, re, glob, os
T = sys.argv[1]; GO = 'go' in sys.argv
P = T + '/tests/rig/README.md'; s = open(P, encoding='utf8').read()
def rows(kind):
    r, lib = [], []
    for f in sorted(glob.glob(f'{T}/tests/rig/{kind}/*.luau')):
        n = os.path.basename(f)[:-5]
        if f'`{n}`' in s or f'use("{n}")' in s or f'/{n}.luau' in s: continue
        t = open(f, encoding='utf8').read()
        m = re.match(r'--\[=*\[(.*?)\]=*\]', t, re.S) or re.match(r'((?:--[^\n]*\n)+)', t)
        if not m: print('no head:', kind, n); continue
        t = re.sub(r'\s+', ' ', m[1].replace('--', ' ')).strip()
        t = re.sub(r'^(?:%s|%s\.luau)\s*(?:—|:|-|,)\s*' % (re.escape(n), re.escape(n)), '', t)
        k = re.match(r'(.*?[.!?])(?= [A-Z(`"]|$)', t); t = (k[1] if k else t).rstrip('.:').strip().replace('|', '/')
        t = re.split(r'\s(?:python3 -I|local [A-Z]\w* = |case=<|only=<)', t)[0].rstrip('.: ')
        w = t.split(' ')[0]
        if len(w) > 1 and w[1:].islower() or w in ('A', 'I'):
            if w not in ('Wally', 'Roblox', "Roblox's", 'I') and not w.startswith('Roblox') : t = t[0].lower() + t[1:]
        if len(t) > 330: t = t[:t.rfind(' ', 0, 320)].rstrip(',;:') + ' ...'
        r.append(f'| `{n}` | {t} |')
    return r
sc, sn = rows('scenarios'), rows('scenes')
a = '''A line `-- all also runs it with: datastore=down`'''
b = '### How to write a scene\n'
assert s.count(a) == 1 and s.count(b) == 1, (s.count(a), s.count(b))
s = s.replace(a, '''What came with alpha 80a, one part of it each:

| Scenario | Looks at |
|---|---|
''' + '\n'.join(sc) + '''

Those that end in `_off` want a copy of the project in which the part is switched off in its config.

''' + a)
s = s.replace(b, '''What came with alpha 80a:

| Scene | Looks at |
|---|---|
''' + '\n'.join(sn) + '''

Those that end in `_base` or `_kit`, and `buttons_pages`, are used by others and not started. Those that end in `_off` want a copy of the project in which the part is
switched off. All `street_` scenes and `killer_hold` want `boot=0`, which their heads say. `buttons_every` takes some minutes a device: give it `limit_s=1800`.

''' + b)
a = '**The bench**' if '**The bench**' in s else '### The bench\n'
assert s.count(a) == 1
s = s.replace(a, '''They step out of acid and fire, wait at the edge of a pool for it to dry, and break off what they hold USE for when they burn. They do not do the jobs the radio asks
for and nail up no boards, so what a job or a set of boards is worth cannot be read off their rounds.

''' + a)
a = '- **It compares.**'
assert s.count(a) == 1
s = s.replace(a, '''- **`played`** is how many rounds everybody in it has finished before (5 when nothing is said). With 0 they are newcomers: the game gives them a medkit and pills, and
  whoever is alone plays on EASY, whatever `difficulty` says.
''' + a)
print(len(sc), 'scenarios', len(sn), 'scenes'); print('\n'.join(x[:200] for x in sc[:6] + sn[:6]))
if GO: open(P, 'w', encoding='utf8').write(s)
