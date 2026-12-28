"""join.py <step> : all the parts of 80a in a repository of its own (scratch only), so that git does the three-way work and
remembers every clash that was solved by hand (rerere).
  join.py init                 the bases: base <- base2 <- ground2 <- ground3
  join.py part <name>...       a fresh commit of a builder's tree on its own base (or of joined/tree with the name "joined")
  join.py part @<name>         the same for one who attacked it: a80/att/<name>/tree, on the base its file "base" names (t1); its branch is at-<name>
  join.py part %<name>         one of the 80b polish: a80/fix/<name>/tree on the release; its branch is fix-<name>
  join.py part attack-server   (or attack-screens) the first half's attackers, on the last state of "joined"
  join.py start                a new line called "all" from ground3
  join.py merge <name>         merge that part into "all"; says what clashes (markers are in work/)
  join.py done <name>          after the clashes were solved in work/: commit
  join.py show                 what is in "all" already
"""
import os, subprocess, sys
N = '/tmp/claude-0/s/685061719814/scratchpad/a80'
R = N + '/joinrepo'; W = R + '/work'
TOP = ['src', 'docs', 'scripts', 'studio-scripts', 'tests', 'README.md', 'default.project.json', 'selene.toml', 'stylua.toml', 'roblox.yml']
def git(*a, check=True, env=None, cwd=None):
    e = dict(os.environ, GIT_AUTHOR_NAME='join', GIT_AUTHOR_EMAIL='join@localhost', GIT_COMMITTER_NAME='join', GIT_COMMITTER_EMAIL='join@localhost'); e.update(env or {})
    p = subprocess.run(['git', *a], cwd=cwd or W, capture_output=True, text=True, env=e)
    if check and p.returncode: print(p.stdout[-2000:], p.stderr[-2000:]); sys.exit(p.returncode)
    return p
def tree(src):
    idx = R + '/idx'
    if os.path.exists(idx): os.remove(idx)
    e = {'GIT_INDEX_FILE': idx}
    have = [t for t in TOP if os.path.exists(os.path.join(src, t))]
    git('--git-dir=' + W + '/.git', '--work-tree=' + src, 'add', '-f', '-A', '--', *have, ':(exclude)**/__pycache__/**', ':(exclude)**/*.pyc', ':(exclude)**/*.orig', ':(exclude)**/*.rej', env=e, cwd=src)
    return git('--git-dir=' + W + '/.git', 'write-tree', env=e, cwd=src).stdout.strip()
def commit(name, src, parent=None):
    t = tree(src)
    c = git('commit-tree', t, *(['-p', parent] if parent else []), '-m', name).stdout.strip()
    git('branch', '-f', 'p/' + name, c) if git('symbolic-ref', '--short', 'HEAD', check=False).stdout.strip() != 'p/' + name else None
    print(name, c[:9], git('diff', '--shortstat', parent, c).stdout.strip() if parent else ''); return c
def onto(name, base):
    """A part that is in "all" already: its next state goes on top of its last one, so that only the difference comes in."""
    b = 'p/' + name
    if git('rev-parse', '-q', '--verify', b, check=False).returncode == 0 and git('rev-parse', '-q', '--verify', 'all', check=False).returncode == 0 and git('merge-base', '--is-ancestor', b, 'all', check=False).returncode == 0: return b
    return base
step = sys.argv[1]
if step == 'init':
    os.makedirs(W, exist_ok=True)
    git('init', '-q', '-b', 'none')
    for k, v in (('rerere.enabled', 'true'), ('rerere.autoupdate', 'true'), ('merge.conflictStyle', 'zdiff3'), ('merge.renames', 'false'), ('gc.auto', '0'), ('core.autocrlf', 'false'), ('core.fileMode', 'false')): git('config', k, v)
    b = commit('base', N + '/base'); q = commit('base2', N + '/base2', b); g = commit('ground2', N + '/ground2', q); commit('ground3', N + '/ground3', g)
elif step == 'part':
    for name in sys.argv[2:]:
        if name[0] == '%': commit('fix-' + name[1:], f'{N}/fix/{name[1:]}/tree', onto('fix-' + name[1:], 'p/rel80a')); continue
        if name == 'joined': commit(name, N + '/joined/tree', onto(name, 'p/base2')); continue
        if name.startswith('attack-'): commit(name, f'{N}/{name}/tree', onto(name, 'p/joined')); continue
        d = f'{N}/att/{name[1:]}' if name[0] == '@' else f'{N}/two/{name}'; b = open(d + '/base').read().strip() if os.path.isfile(d + '/base') else 't1' if name[0] == '@' else 'ground2'; name = name.replace('@', 'at-')
        commit(name, d + '/tree', onto(name, 'p/' + b))
elif step == 'start':
    git('checkout', '-q', '-f', '-B', 'all', 'p/ground3'); print('all starts at ground3')
elif step == 'merge':
    name = sys.argv[2]
    p = git('merge', '--no-ff', '-m', name, 'p/' + name, check=False)
    left = git('diff', '--name-only', '--diff-filter=U').stdout.split()
    if p.returncode == 0: print(name, 'is in;', git('diff', '--shortstat', 'HEAD~1', 'HEAD').stdout.strip()); sys.exit(0)
    if not left and os.path.exists(W + '/.git/MERGE_HEAD'):
        git('commit', '-q', '-a', '-m', name); print(name, 'is in, by what was solved before'); sys.exit(0)
    print(name, 'clashes in:')
    for f in left:
        s = open(os.path.join(W, f), errors='replace').read(); print(f'  {f}: {s.count(chr(10) + "<<<<<<< ") + s.startswith("<<<<<<< ")} places')
    print(p.stderr[-500:])
elif step == 'done':
    left = [f for f in git('diff', '--name-only', '--diff-filter=U').stdout.split() if '\n<<<<<<< ' in '\n' + open(os.path.join(W, f), errors='replace').read() or '\n>>>>>>> ' in '\n' + open(os.path.join(W, f), errors='replace').read()]
    if left: print('still marked:', left); sys.exit(1)
    git('add', '-A'); git('commit', '-q', '-m', sys.argv[2]); print(sys.argv[2], 'is in;', git('diff', '--shortstat', 'HEAD~1', 'HEAD').stdout.strip())
elif step == 'show':
    print(git('log', '--first-parent', '--format=%h %s', 'p/ground3~1..all', check=False).stdout)
