"""spray.py: flat masks to paint out of a can: soft overspray, thin spots, specks. Writes <name>.png (1024, clear) and contact.png"""
import json,os,sys,numpy as np
from PIL import Image,ImageFilter,ImageDraw
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..');N=1024
plan=json.load(open(D+'/mask/plan.json'))
fx,fy=np.fft.rfftfreq(N),np.fft.fftfreq(N); R2=fx[None]**2+fy[:,None]**2
def blur(a,s): return np.fft.irfft2(np.fft.rfft2(a)*np.exp(-2*np.pi**2*s*s*R2),s=(N,N)).astype('f4')
def noise(rng,s):
    n=blur(rng.standard_normal((N,N)).astype('f4'),s) if s else rng.standard_normal((N,N)).astype('f4'); return n/n.std()
DARK=np.array([24,21,18],'f4')
def coat(m,rng,soft,halo,strength):
    wob=noise(rng,5)*.10+noise(rng,1.2)*.07
    core=np.clip((blur(m,soft)-.5+wob*.55)*2.6+.5,0,1)
    core*=np.clip(1-.05*np.maximum(noise(rng,38),0)-.05*np.maximum(noise(rng,2.2)-.8,0),0,1)     # thinner in places
    far=blur(m,halo); mist=np.clip(far*1.6,0,1)*strength
    specks=(rng.random((N,N))<far*.16).astype('f4'); specks=np.clip(blur(specks,.9)*3.2,0,1)*np.clip(far*2.2,0,1)
    big=(rng.random((N,N))<blur(m,halo*1.8)*.0011).astype('f4'); big=np.clip(blur(big,2.1)*26,0,1)
    return np.clip(np.maximum(core,np.maximum(mist*(.72+.28*np.clip(noise(rng,.8),-1,1)),np.maximum(specks*.7,big*.85))),0,1)
for n,layers in plan.items():
    rng=np.random.default_rng(abs(hash(n.encode().hex()))%1 + sum(n.encode()))
    ms=[(np.array(c,'f4'),np.asarray(Image.open(f'{D}/mask/{f}').convert('L'),'f4')/255) for c,f in layers]
    u=np.clip(sum(m for _,m in ms),0,1); im=Image.fromarray((u*255).astype('u1'))
    fat=np.asarray(im.resize((512,512)).filter(ImageFilter.MaxFilter(17)).filter(ImageFilter.GaussianBlur(4)).resize((N,N),Image.BICUBIC),'f4')/255
    fat=(fat>.5).astype('f4'); edge=np.ones((N,N),'f4'); g=np.minimum(np.arange(N),np.arange(N)[::-1]); q=np.clip(np.minimum.outer(g,g)/26,0,1).astype('f4')
    a=coat(fat,rng,5,26,.62)*.93; col=np.repeat(DARK[None,None],N,0).repeat(N,1).astype('f4')
    for c,m in ms:
        k=coat(m,rng,2.0,9,.10 if c.sum()<100 else .16); k=k*np.clip(blur(fat,3)*3,0,1); a2=k+a*(1-k)
        col=(c*k[...,None]+col*(a*(1-k))[...,None])/np.maximum(a2,1e-4)[...,None]; a=a2
    a=a*q; col*=1+.025*noise(rng,14)[...,None]
    Image.fromarray(np.dstack([np.clip(col,0,255),a*255]).astype('u1'),'RGBA').save(f'{D}/{n}.png')
if len(sys.argv)<2:
    fs=sorted(f for f in os.listdir(D) if f[:2].isdigit() and f.endswith('.png')); o=Image.new('RGB',(4*380,3*470),(168,92,58))
    for i,f in enumerate(fs):
        s=Image.open(D+'/'+f); x,y=i%4*380,i//4*470; t=s.resize((370,370),Image.LANCZOS); o.paste(t,(x+5,y+5),t)
        for j,bg in enumerate([(168,92,58),(204,180,96),(21,20,15)]): o.paste(bg,(x+20+j*90,y+385,x+100+j*90,y+465)); t=s.resize((60,60),Image.LANCZOS); o.paste(t,(x+30+j*90,y+395),t)
    o.save(D+'/art/contact.png')
