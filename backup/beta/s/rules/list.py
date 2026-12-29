import json,struct,sys
for f in sys.argv[1:]:
    b=open(f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n])
    N=j['nodes']; roots=j['scenes'][0]['nodes']
    print('==',f,len(N),'mats',len(j.get('materials',[])))
    def show(i,d):
        if d>2: return
        x=N[i]; print('  '*d+x.get('name','?'),'*' if 'mesh' in x else '',len(x.get('children',[])) or '')
        for c in x.get('children',[])[:14]: show(c,d+1)
    for r in roots: show(r,0)
