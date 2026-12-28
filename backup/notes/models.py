# New and changed files of the models folders in the builders' trees, without what can be made again.
import filecmp, os, shutil, sys, time
N, to = sys.argv[1:3]
repo = '/home/user/mygame/models'
total = 0
two = os.path.join(N, 'a80', 'two')
for name in sorted(os.listdir(two)):
    root = os.path.join(two, name, 'tree', 'models')
    if not os.path.isdir(root): continue
    for at, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in ('work', '__pycache__', 'shots', 'out')]
        for f in files:
            p = os.path.join(at, f); rel = os.path.relpath(p, root)
            if not f.endswith(('.py', '.md', '.json', '.glb', '.png', '.c', '.lua')): continue
            try: s = os.stat(p)
            except OSError: continue
            if s.st_size > 14e6 or f.endswith('.png') and s.st_size > 3e6: continue
            if f.endswith('.glb') and time.time() - s.st_mtime < 240: continue
            old = os.path.join(repo, rel)
            if os.path.isfile(old) and filecmp.cmp(old, p, False): continue
            out = os.path.join(to, name, rel); os.makedirs(os.path.dirname(out), exist_ok=True)
            total += s.st_size
            if total > 40e6: print('models: more than 40 MB, the rest is left out'); sys.exit(0)
            shutil.copy2(p, out)
