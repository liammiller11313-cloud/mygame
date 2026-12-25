"""Which way the faces of a piece look: python facing.py <piece> ; for the bores: walls toward their middle?"""
import json,struct,sys,numpy as np
b=open('final/BENCH1.glb','rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bn=b[20+n+8:]
def acc(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);t={5126:np.float32,5123:np.uint16,5125:np.uint32}[a['componentType']];k={'SCALAR':1,'VEC2':2,'VEC3':3}[a['type']]
    return np.frombuffer(bn,t,a['count']*k,o).reshape(-1,k)
m=next(m for m in j['meshes'] if m['name']=='GS_Block')['primitives'][0];x=acc(m['attributes']['POSITION']);N=acc(m['attributes']['NORMAL']);f=acc(m['indices']).reshape(-1,3)
c=x[f].mean(1);g=np.cross(x[f[:,1]]-x[f[:,0]],x[f[:,2]]-x[f[:,0]]);g/=np.linalg.norm(g,axis=1,keepdims=True)+1e-12
hx=-3.55+.3*np.round((c[:,0]+3.55)/.3);hz=np.where(c[:,2]<1.87,1.76,1.98);r=np.hypot(c[:,0]-hx,c[:,2]-hz)
w=(r<.07)&(np.abs(g[:,1])<.3)&(c[:,1]<.215); d=np.stack([hx-c[:,0],0*r,hz-c[:,2]],1);print('walls',w.sum(),'inward',((d*g).sum(1)[w]>0).sum(),'corner normals inward',((d*N[f[:,0]]).sum(1)[w]>0).sum())
fl=(r<.07)&(np.abs(g[:,1])>.7)&(c[:,1]<.215);print('floors',fl.sum(),'up',(g[fl,1]>0).sum())
