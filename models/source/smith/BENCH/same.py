"""Do two files have the same pictures' places? python3 same.py old.glb new.glb"""
import json,struct,sys,numpy as np
def rd(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bn=b[20+n+8:]; r={}
    for m in j['meshes']:
        a=j['accessors'][m['primitives'][0]['attributes']['TEXCOORD_0']];v=j['bufferViews'][a['bufferView']]; r[m['name']]=np.frombuffer(bn,np.float32,a['count']*2,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,2)
    return r
A,B=rd(sys.argv[1]),rd(sys.argv[2])
for k in A: print(k,A[k].shape,B[k].shape,float(np.abs(A[k]-B[k]).max()) if A[k].shape==B[k].shape else 'other')
