from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np,random,math
R=random.Random(4); np.random.seed(4); W,H=4800,2080
def noise(n): 
    a=np.random.rand(n*H//W+2,n+2)*255; return np.asarray(Image.fromarray(a.astype('uint8')).resize((W,H),Image.BICUBIC)).astype(float)/255
n=.55*noise(6)+.3*noise(20)+.15*noise(120)
base=np.array([206,184,142.])[None,None]*(0.84+.26*n[...,None]); im=Image.fromarray(np.clip(base,0,255).astype('uint8')); d=ImageDraw.Draw(im,'RGBA')
hf=.5*noise(5)+.5*noise(9); lv=(hf*16); ed=np.abs(lv-np.round(lv))<.035
a=np.asarray(im).copy().astype(float); a[ed]=a[ed]*.8+np.array([128,92,52])*.2; im=Image.fromarray(a.astype('uint8')); d=ImageDraw.Draw(im,'RGBA')
for x in range(0,W,240): d.line([(x,0),(x,H)],fill=(90,72,50,60),width=3)
for y in range(0,H,240): d.line([(0,y),(W,y)],fill=(90,72,50,60),width=3)
def spl(p,n=60):
    out=[]; p=[p[0]]+p+[p[-1]]
    for i in range(1,len(p)-2):
        for t in [k/n for k in range(n)]:
            out.append(tuple(.5*((2*p[i][j])+(-p[i-1][j]+p[i+1][j])*t+(2*p[i-1][j]-5*p[i][j]+4*p[i+1][j]-p[i+2][j])*t*t+(-p[i-1][j]+3*p[i][j]-3*p[i+1][j]+p[i+2][j])*t**3) for j in (0,1)))
    return out
riv=spl([(-50,330),(700,250),(1500,420),(2300,200),(3000,420),(3700,260),(4900,430)]); d.line(riv,fill=(110,140,140,190),width=46,joint='curve'); d.line(riv,fill=(150,176,170,200),width=30,joint='curve')
for p in ([(-50,1500),(700,1250),(1500,1050),(2500,1250),(3300,1000),(4200,1180),(4900,900)],[(1500,1050),(1700,1700),(1650,2200)],[(3300,1000),(3150,1700),(3300,2200)],[(700,1250),(560,1800),(700,2200)],[(2500,1250),(2350,700),(2500,-50)]):
    q=spl(p); d.line(q,fill=(110,80,50,220),width=30,joint='curve'); d.line(q,fill=(222,204,166,255),width=17,joint='curve')
for _ in range(240):
    x,y=R.randrange(W),R.randrange(H); s=R.randrange(16,26); d.polygon([(x,y-2*s),(x-s*.8,y),(x+s*.8,y)],outline=(70,90,50,170)); d.line([(x,y),(x,y+s*.6)],fill=(80,60,40,170),width=4)
cx,cy,r=4480,1760,150
for k in range(16):
    t=k*math.pi/8; L=r if k%4==0 else r*.62 if k%2==0 else r*.35; w=.13
    d.polygon([(cx+math.sin(t)*L,cy-math.cos(t)*L),(cx+math.sin(t+math.pi/2)*r*.09,cy-math.cos(t+math.pi/2)*r*.09),(cx-math.sin(t+math.pi/2)*r*.09,cy+math.cos(t+math.pi/2)*r*.09)],fill=(80,56,36,210))
d.ellipse([cx-r*.8,cy-r*.8,cx+r*.8,cy+r*.8],outline=(80,56,36,200),width=5)
F=lambda n,s: ImageFont.truetype('fonts/'+n,s)
d.text((cx,cy-r-60),'N',font=F('Elite.ttf',90),fill=(80,56,36,230),anchor='mm')
for q,o in ((0,90),(1,60)): d.ellipse([3480+q*4,1560+q*3,3860+q*4,1930+q*3],outline=(96,54,22,o),width=20-q*8)
# folds
f=np.ones((H,W)); xs=np.arange(W)
for k in range(1,6):
    x0=W*k/6; g=np.exp(-((xs-x0)/60)**2)*.12*np.sign(xs-x0); f+= (g if k%2 else -g)[None,:]; f-= (np.exp(-((xs-x0)/5)**2)*.28)[None,:]
ys=np.arange(H); y0=H/2; f-= (np.exp(-((ys-y0)/5)**2)*.2)[:,None]
edge=np.minimum(np.minimum(xs[None,:],W-xs[None,:]),np.minimum(ys[:,None],H-ys[:,None])); f*=.72+.28*np.clip(edge/170,0,1)
a=np.asarray(im).astype(float)*f[...,None]; Image.fromarray(np.clip(a,0,255).astype('uint8')).save('r/paper.png')
