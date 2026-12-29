"""d80/join.py: the parts of alpha 80d, joined in the same repository as 80a to 80c (scratch only).
  join.py ground                 d80/ground as p/d80ground on top of 80c
  join.py part <name>...         d80/<name>/tree as p/d80-<name>, on the ground (or on its last state, once it is in "all")
  join.py on <name> <branch>     d80/<name>/tree as p/d80-<name>, on that state of "all" it was taken from (mine)
  join.py att <name>...          d80/att/<name>/tree as p/d80a-<name>, on the branch its file "base" names (p/<that>)
  join.py start                  "all" goes on from the ground
  join.py merge <branch>         p/<branch> into "all"; says what clashes (markers are in work/)
  join.py done <branch>          after the clashes were solved in work/: commit
  join.py mark <name>            p/<name> = all as it is now (a base for those who attack it)
  join.py export <folder>        "all" as files, with models/ as a link
"""
import os, subprocess, sys
D = '/tmp/claude-0/s/685061719814/scratchpad/d80'
todo, names = sys.argv[1], sys.argv[2:]
sys.argv = ['join.py', 'none']
exec(compile(open('/tmp/claude-0/s/685061719814/scratchpad/a80/join/join.py').read(), 'join.py', 'exec'))
rev = lambda b: git('rev-parse', b).stdout.strip()
if todo == 'ground': commit('d80ground', D + '/ground', rev('p/rel80c'))
elif todo == 'part':
    for n in names: commit('d80-' + n, f'{D}/{n}/tree', onto('d80-' + n, 'p/d80ground'))
elif todo == 'att':
    for n in names:
        b = open(f'{D}/att/{n}/base').read().strip(); commit('d80a-' + n, f'{D}/att/{n}/tree', onto('d80a-' + n, 'p/' + b))
elif todo == 'on': commit('d80-' + names[0], f'{D}/{names[0]}/tree', onto('d80-' + names[0], names[1]))
elif todo == 'start':
    git('checkout', '-q', '-f', 'all'); print(git('merge', '--no-ff', '-m', 'd80ground', 'p/d80ground').stdout.strip()[-300:])
elif todo == 'merge':
    n = names[0]; p = git('merge', '--no-ff', '-m', n, 'p/' + n, check=False)
    left = git('diff', '--name-only', '--diff-filter=U').stdout.split()
    if p.returncode == 0: print(n, 'is in;', git('diff', '--shortstat', 'HEAD~1', 'HEAD', check=False).stdout.strip() or p.stdout.strip()[-200:])
    elif not left and os.path.exists(W + '/.git/MERGE_HEAD'): git('commit', '-q', '-a', '-m', n); print(n, 'is in, by what was solved before')
    else: print('CLASHES', left, p.stdout[-600:], p.stderr[-400:])
elif todo == 'done':
    bad = [f for f in git('diff', '--name-only', 'HEAD').stdout.split() if os.path.exists(W + '/' + f) and any(l.startswith(('<<<<<<< ', '>>>>>>> ', '||||||| ')) for l in open(W + '/' + f, encoding='utf-8', errors='replace'))]
    if bad: print('markers are left in', bad); sys.exit(1)
    git('add', '-A'); git('commit', '-q', '-m', names[0]); print(names[0], 'is in,', git('diff', '--shortstat', 'HEAD~1', 'HEAD').stdout.strip())
elif todo == 'mark': git('branch', '-f', 'p/' + names[0], 'all'); print('p/' + names[0], rev('all')[:9])
elif todo == 'export':
    t = os.path.abspath(names[0]); assert not os.path.exists(t), t + ' is there'; os.makedirs(t)
    subprocess.run(f'git -C {W} archive all | tar -x -C {t}', shell=True, check=True)
    if not os.path.exists(t + '/models'): os.symlink('/home/user/mygame/models', t + '/models')
    print(t, rev('all')[:9])
