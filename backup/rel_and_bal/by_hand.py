"""by_hand.py <tree> [go] : what the join does not carry: the model files, their sources, .gitignore, the models' README.
From two/can (Puzzle-1) and two/paints (Paint-3). Without `go` it only says what it would do."""
import sys,os,shutil,hashlib
N='/tmp/claude-0/s/685061719814/scratchpad'; T=sys.argv[1]; GO='go' in sys.argv[2:]
C=N+'/a80/two/can/tree/'; P=N+'/a80/two/paints/'
assert os.path.isdir(T+'/models') and not os.path.islink(T+'/models'),'models must be a real folder there'
todo=[(C+'models/Puzzle-1.glb','models/Puzzle-1.glb'),(C+'models/pack_puzzle.py','models/pack_puzzle.py'),
 (P+'models/Paint-3.glb','models/Paint-3.glb'),(P+'models/pack_coats.py','models/pack_coats.py'),(P+'models/README.md','models/README.md')]
for f in ('make_coats.py','paints.py','ray.c','README.md'): todo.append((P+'models/source/coats/'+f,'models/source/coats/'+f))
S=C+'models/source/puzzle/'
for d,ds,fs in os.walk(S):
    r=os.path.relpath(d,S); ds[:]=[x for x in ds if x not in ('work','__pycache__')]
    for f in sorted(fs):
        if f.endswith(('.glb','.png','.pyc','.blend','.blend1','.lib')): continue
        todo.append((os.path.join(d,f),'models/source/puzzle/'+(f if r=='.' else r+'/'+f)))
for a,b in todo:
    x=T+'/'+b; new=not os.path.exists(x); same=(not new) and open(a,'rb').read()==open(x,'rb').read()
    print(('same   ' if same else 'NEW    ' if new else 'CHANGED'),b,os.path.getsize(a))
    if GO and not same: os.makedirs(os.path.dirname(x),exist_ok=True); shutil.copyfile(a,x)
h=hashlib.sha256(open(P+'models/Paint-3.glb','rb').read()).hexdigest(); print('Paint-3 as the painter made it:',h=='05c1576e1091729dfcfd27a26c641248fa815b8159a31a616fd0f7fc33f15e94')
g=open(T+'/.gitignore').read()
add=[l for l in ('/models/source/coats/out_night/','/models/source/puzzle/*/work/','/models/source/puzzle/*/final/*.glb','/models/source/puzzle/*/final/*.png') if l not in g.split('\n')]
print('.gitignore gets',add)
if GO and add: open(T+'/.gitignore','w').write(g.rstrip('\n')+'\n'+'\n'.join(add)+'\n')
R=open((T+'/models/README.md') if GO else (P+'models/README.md')).read()
row='| `Cutscenes-2.glb` |'; assert R.count(row)==1
if 'Puzzle-1.glb' not in R:
    R=R.replace(row,'| `Puzzle-1.glb` | what the light towers\' puzzles ask for: the gas can, the key, the fuse, its case and the junction box: 21 meshes and five sets of 1024 textures. Without it the game lays them out of parts, as before |\n'+row)
    row2='| `pack_smith.py` |'; assert R.count(row2)==1
    R=R.replace(row2,'| `pack_puzzle.py` | the same for the things of the towers\' puzzles |\n'+row2)
    row3='| `source/smith/` |'; assert R.count(row3)==1
    R=R.replace(row3,'| `source/puzzle/` | what the can, the key, the fuse, its case and the junction box are made of, a folder each |\n'+row3)
    a="modeled in Blender. Rojo does\nnot bring these in"
    print('README gets three rows')
    if GO: open(T+'/models/README.md','w').write(R)
