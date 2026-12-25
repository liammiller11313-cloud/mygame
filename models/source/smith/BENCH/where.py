import json,struct,sys,numpy as np
b=open('final/BENCH1.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bn=b[20+n+8:]
def acc(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);t={5126:np.float32,5123:np.uint16,5125:np.uint32}[a['componentType']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(bn,t,a['count']*k,o).reshape(-1,k)
for s in sys.argv[1:]:
    q=np.array([float(x) for x in s.split(',')])/1024
    for m in j['meshes']:
        p=m['primitives'][0];u=acc(p['attributes']['TEXCOORD_0']);x=acc(p['attributes']['POSITION']);f=acc(p['indices']).reshape(-1,3);t=u[f];a,b_,c=t[:,0],t[:,1],t[:,2]
        d=(b_[:,0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(b_[:,1]-a[:,1]);d=np.where(abs(d)<1e-12,1e-12,d);U=((q[0]-a[:,0])*(c[:,1]-a[:,1])-(c[:,0]-a[:,0])*(q[1]-a[:,1]))/d;V=((b_[:,0]-a[:,0])*(q[1]-a[:,1])-(q[0]-a[:,0])*(b_[:,1]-a[:,1]))/d
        for i in np.nonzero((U>=0)&(V>=0)&(U+V<=1))[0]: print(s,m['name'],np.round(x[f[i]],2).tolist())
