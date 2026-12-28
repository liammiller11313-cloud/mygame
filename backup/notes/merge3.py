"""merge3.py <base tree> <their tree> <my tree> [--write]: what they changed since the base goes into my tree, three ways (git merge-file). Without --write only a report."""
import sys, os, subprocess, filecmp, shutil
B, T, M = (os.path.realpath(p) for p in sys.argv[1:4]); W = '--write' in sys.argv; TOP = ('src', 'docs', 'scripts', 'studio-scripts', 'tests', 'README.md', 'default.project.json')
def files(r):
    out = set()
    for t in TOP:
        p = os.path.join(r, t)
        if os.path.isfile(p): out.add(t)
        for d, ds, fs in os.walk(p):
            ds[:] = [q for q in ds if q not in ('__pycache__', 'target', 'out')]; out |= {os.path.relpath(os.path.join(d, f), r) for f in fs if not f.endswith(('.pyc', '.orig', '.rej'))}
    return out
fb, ft, fm = files(B), files(T), files(M); took = merged = 0; clash = []; new = []; gone = []
for f in sorted(fb | ft):
    b, t, m = (os.path.join(r, f) for r in (B, T, M))
    if f in fb and f in ft and filecmp.cmp(b, t, False): continue
    if f not in ft: gone.append(f); continue
    if f not in fb:
        if f in fm and not filecmp.cmp(t, m, False): clash.append((f, 'new on both sides')); continue
        new.append(f)
        if W: os.makedirs(os.path.dirname(m), exist_ok=True); shutil.copyfile(t, m)
        continue
    if f not in fm: clash.append((f, 'not in my tree')); continue
    if filecmp.cmp(b, m, False):
        took += 1
        if W: shutil.copyfile(t, m)
        continue
    p = subprocess.run(['git', 'merge-file', '-p', '-L', 'mine', '-L', 'base', '-L', 'theirs', m, b, t], capture_output=True)
    if p.returncode > 0: clash.append((f, f'{p.returncode} places'))
    elif p.returncode < 0: clash.append((f, 'merge-file failed')); continue
    else: merged += 1
    if W: open(m, 'wb').write(p.stdout)
print(f'new {len(new)}: {new}\ntaken whole {took}, merged {merged}, clashes {len(clash)}: {clash}\ntaken away by them: {gone}')
