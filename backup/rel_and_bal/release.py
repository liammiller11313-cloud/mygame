"""release.py <export> [go] : the joined tree into the release worktree. src, docs, scripts and studio-scripts become exactly the export's;
tests are only added to (the engine lives in the worktree). Without `go` it only says what would happen."""
import os,shutil,filecmp,sys
S=os.path.realpath(sys.argv[1]); go='go' in sys.argv[2:]; A='/home/user/mygame/.claude/worktrees/alpha80'
def files(root,top):
    out=set()
    for d,ds,fs in os.walk(os.path.join(root,top)):
        ds[:]=[x for x in ds if x!='__pycache__']
        out|={os.path.relpath(os.path.join(d,f),root) for f in fs if not f.endswith(('.pyc','.orig','.rej'))}
    return out
new=[];changed=[];gone=[]
def put(rel):
    s,t=os.path.join(S,rel),os.path.join(A,rel)
    if not os.path.exists(t): new.append(rel)
    elif filecmp.cmp(s,t,False): return
    else: changed.append(rel)
    if go: os.makedirs(os.path.dirname(t),exist_ok=True); shutil.copy(s,t)
for top in ('src','docs','scripts','studio-scripts'):
    want,have=files(S,top),files(A,top)
    for r in sorted(want): put(r)
    for r in sorted(have-want):
        gone.append(r)
        if go: os.remove(os.path.join(A,r))
for r in sorted(files(S,'tests')): put(r)
for r in ('README.md','default.project.json','roblox.yml','selene.toml','stylua.toml'): put(r)
print(f'new {len(new)}, changed {len(changed)}, gone {len(gone)}'+('' if go else ' (nothing written)'))
for n,l in (('NEW',new),('GONE',gone),('CHANGED',changed)):
    for r in l: print(n,r)
