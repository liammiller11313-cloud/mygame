"""run.py: from the owner's files to the picture.

  python -I run.py read  [in/]      reads every file in the folder, writes the lists and the measuring tours
  python -I run.py look             each map alone: from above with a grid, and its piece from four sides
  python -I run.py try              the whole scene, small (three minutes)
  python -I run.py final            the whole scene, large, and the sketch with it (a quarter of an hour)
"""
import json, os, re, subprocess, sys, glob, time
H = os.path.dirname(os.path.abspath(__file__))+'/'; PY = sys.executable; READ = H+'reader/target/release/mapread'; SLOT = os.path.abspath(H+'../b80/guns/slot.sh'); MAPS = ['Zombieville', 'Clinton', 'Crossroads', 'Backrooms']
a = sys.argv[1:]; do = a[0] if a else 'help'; opt = dict(x.split('=', 1) for x in a[1:] if '=' in x); IN = next((x for x in a[1:] if '=' not in x), H+'in'); OUT = opt.get('out', H+'out/'); CFG = opt.get('cfg', H+'maps.json'); os.makedirs(OUT, exist_ok=True)
squash = lambda s: re.sub(r'\W|_', '', s).lower()
def slot(*c): return subprocess.run(([SLOT] if os.path.exists(SLOT) else [])+list(c), capture_output=True, text=True)
def show(p): [print('  ', l) for l in (p.stdout+p.stderr).splitlines() if l.strip() and not re.search(r'Saved:|Deprecation|use_nodes|INFO|^\d\d:\d\d', l)]
if do == 'read':
    files = [f for f in sorted(glob.glob(os.path.join(IN, '*'))) if f.lower().endswith(('.rbxm', '.rbxmx', '.rbxl', '.rbxlx'))]; got = {}
    if not files: sys.exit(f'no .rbxm or .rbxmx file in {IN}')
    for f in files:
        said = False
        for m in MAPS:
            t = OUT+f'.{m}.try.json'; r = subprocess.run([READ, f, t, '--map', m], capture_output=True, text=True)
            if r.returncode and squash(m) in squash(os.path.basename(f)) and 'nothing in it is called' in r.stdout: r = subprocess.run([READ, f, t], capture_output=True, text=True)    # the model has another name, but the file is called after the map
            if r.returncode == 0:
                n = len(json.load(open(t))['parts']); said = True
                if n > got.get(m, (0,))[0]: got[m] = (n, f, r.stdout); os.replace(t, OUT+m+'.json')
                else: os.remove(t)
            elif 'nothing in it is called' not in r.stdout and not said: said = True; print(r.stdout.strip())
        if not said: print('NO MAP IN', f); subprocess.run([READ, f, '-', '--names'])
    for m in MAPS:
        if m not in got: print(f'MISSING {m}: its made-up model stays in the picture'); continue
        n, f, s = got[m]; print(f'{m}: {n} parts from {f}'); [print('  ', l) for l in s.splitlines()[1:]]; r = subprocess.run([PY, '-I', H+'tour.py', OUT+m+'.json', OUT+m+'_tour', '--quiet'], capture_output=True, text=True); print('  ', (r.stdout or r.stderr[-300:]).strip(), '->', OUT+m+'_tour.md')
elif do == 'look':
    for m in MAPS:
        if os.path.exists(OUT+m+'.json') and (not opt.get('only') or m in opt['only']): show(slot(PY, '-I', H+'one.py', m, 'both', 'out='+OUT, 'cfg='+CFG, 'w='+opt.get('w', '800'), 's='+opt.get('s', '12'))); print('   ->', OUT+m+'_top.png', OUT+m+'_look.png')
elif do in ('try', 'final'):
    t = time.time(); big = do == 'final'; f = OUT+('map.png' if big else 'try.png'); show(slot(PY, '-I', H+'scene.py', 'w=2232' if big else 'w=1100', 'h=840' if big else 'h=414', 's='+opt.get('s', '64' if big else '14'), 'o='+f, 'in='+OUT, 'cfg='+CFG)); print(f'   {time.time()-t:.0f} s ->', f)
    if big: h = open(H+'sheet.html').read().replace('out/map.png', f); q = H+'.sheet.html'; open(q, 'w').write(h); r = subprocess.run(['node', os.path.abspath(H+'../beta/kit/shot.js'), q, OUT+'sketch12.png'], capture_output=True, text=True, cwd=os.path.abspath(H+'../beta/kit')); print('  ', (r.stdout+r.stderr)[-300:].strip())
else: print(__doc__)
