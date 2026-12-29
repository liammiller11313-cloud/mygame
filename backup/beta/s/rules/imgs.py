import json,struct
for f in ['Cutscenes-2','Gold-1']:
    b=open('/home/user/mygame/models/%s.glb'%f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); base=20+n+8
    for i,m in enumerate(j['images']):
        if f=='Gold-1' and 'UMP' not in m.get('name',''): continue
        v=j['bufferViews'][m['bufferView']]; o=base+v.get('byteOffset',0)
        nm='r/tex_%s_%s.%s'%(f,m.get('name',i),m['mimeType'].split('/')[1]); open(nm,'wb').write(b[o:o+v['byteLength']]); print(nm)
