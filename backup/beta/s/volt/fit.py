import numpy as np
P=[((5.34,8.6,11.98),(419,260)),((5.34,8.6,15.98),(613,338)),((5.34,.6,15.98),(628,865)),((6.34,8.6,15.98),(545,338)),((6.34,.6,15.98),(563,865)),
((-4.66,8.6,11.98),(1483,263)),((-4.66,8.6,15.98),(1291,339)),((-5.66,8.6,15.98),(1358,339)),
((5.34,.6,40.98),(853,594)),((5.34,9.6,40.98),(853,413)),((-4.66,.6,40.98),(1053,595)),((-4.66,9.6,40.98),(1053,412))]
X=np.array([p[0] for p in P]);U=np.array([p[1] for p in P],float)
def proj(q,X):
    x,y,z,yaw,pit,roll,f=q;d=X-[x,y,z]
    # forward +z, right -x, up y
    cy,sy=np.cos(yaw),np.sin(yaw);fw=np.array([sy,0,cy]);rt=np.array([-cy,0,sy]);up=np.array([0,1,0])
    cp,sp=np.cos(pit),np.sin(pit);F=fw*cp+up*sp;V=up*cp-fw*sp
    cr,sr=np.cos(roll),np.sin(roll);R2=rt*cr+V*sr;V2=V*cr-rt*sr
    w=d@F;return np.c_[960+f*(d@R2)/w,521.5-f*(d@V2)/w]
q=np.array([.3,6,5,0,-.05,0,750.])
lam=1.
r=lambda q:(proj(q,X)-U).ravel()
for _ in range(300):
    e=r(q);J=np.array([(r(q+np.eye(7)[i]*1e-5)-e)/1e-5 for i in range(7)]).T
    H=J.T@J;s=np.linalg.solve(H+lam*np.diag(np.diag(H)),-J.T@e)
    if (r(q+s)**2).sum()<(e**2).sum():q=q+s;lam*=.3
    else:lam*=4
print(q,np.degrees(2*np.arctan(521.5/q[6])));print(np.c_[U,proj(q,X)].round(1))
