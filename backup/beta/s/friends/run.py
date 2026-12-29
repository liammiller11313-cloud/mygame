# run.py <tree> <scene> <device> <new folder> [k=v]: the scene's pictures at 2 (computer, tablet) or 3 times the points
import sys,subprocess,json,glob,os
tree,scene,dev,out,*kv=sys.argv[1:]
R='/home/user/mygame/tests/rig'; os.makedirs(out)
r=subprocess.run(['python3','-I',R+'/screens.py',tree,scene,dev,'out='+out,*kv],capture_output=True,text=True,cwd='/home/user/mygame')
print('\n'.join(l for l in r.stdout.splitlines() if not l.startswith('SHOT')),r.stderr[-1500:])
fs=sorted(glob.glob(out+'/*.json'))
for f in fs:
    d=json.load(open(f)); d['dsf']=3 if dev=='iphone14' else 2; json.dump(d,open(f,'w'))
r=subprocess.run(['node',R+'/client/render.js',*fs],capture_output=True,text=True,cwd=out); print(r.stdout,r.stderr[-1500:])
