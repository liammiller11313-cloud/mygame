import json,struct,sys,glob
for f in sorted(glob.glob('/home/user/mygame/models/Guns-*.glb')):
    b=open(f,'rb').read(20); n=struct.unpack('<I',b[12:16])[0]
    d=open(f,'rb').read(20+n)[20:]
    j=json.loads(d); print(f.split('/')[-1],[ (x.get('name'),len(x.get('children',[]))) for x in j['nodes']][:60])
