# pictures drawn with Pillow: the film's walrus, the film strip
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
import random, math, numpy as np
R='/tmp/claude-0/s/685061719814/scratchpad/ideas/lamplighter/'
F=lambda n,s: ImageFont.truetype(R+f'fonts/{n}.ttf',s)
def walrus(d,cx,cy,s,wave=0):
    E=lambda x,y,rx,ry,f,o=None,w=0: d.ellipse([cx+(x-rx)*s,cy+(y-ry)*s,cx+(x+rx)*s,cy+(y+ry)*s],fill=f,outline=o,width=int(w*s))
    K,G,L,W=18,120,176,240
    # body, flippers
    E(0,95,104,92,K); E(0,95,97,85,G); E(0,112,60,60,L)
    d.polygon([(cx+(x)*s,cy+(y)*s) for x,y in ((80,60),(150,5-wave),(168,18-wave),(150,60-wave*.5),(96,104))],fill=K); d.polygon([(cx+x*s,cy+y*s) for x,y in ((84,66),(148,14-wave),(159,21-wave),(143,56-wave*.5),(96,94))],fill=G)
    d.polygon([(cx-x*s,cy+y*s) for x,y in ((84,70),(140,120),(128,138),(88,118))],fill=K); d.polygon([(cx-x*s,cy+y*s) for x,y in ((86,78),(131,121),(125,130),(90,110))],fill=G)
    E(0,-5,86,78,K); E(0,-5,79,71,G)
    # eyes
    for q in (-1,1): E(q*30,-28,17,21,W,K,4); E(q*27,-23,8,11,K); E(q*24,-28,3,4,W)
    # tusks, then the muzzle over them
    for q in (-1,1): d.polygon([(cx+(q*9)*s,cy+34*s),(cx+(q*45)*s,cy+34*s),(cx+(q*32)*s,cy+104*s),(cx+(q*24)*s,cy+104*s)],fill=W,outline=K,width=int(3*s))
    for q in (-1,1): E(q*27,22,35,27,K); E(q*27,22,30,22,L)
    E(0,2,16,11,K); E(-4,-2,4,3,W)
    for q in (-1,1):
        for i in range(3): d.line([cx+q*38*s,cy+(16+i*8)*s,cx+q*(88-i*3)*s,cy+(8+i*15)*s],fill=K,width=int(3*s))
        for i in range(3): E(q*(22+i*8),18+(i%2)*9,2.4,2.4,K)
    # a sailor's cap
    d.rounded_rectangle([cx-46*s,cy-94*s,cx+46*s,cy-68*s],int(8*s),fill=W,outline=K,width=int(4*s)); d.ellipse([cx-52*s,cy-122*s,cx+52*s,cy-84*s],fill=W,outline=K,width=int(4*s)); d.line([cx-44*s,cy-78*s,cx+44*s,cy-78*s],fill=K,width=int(5*s))
def card(w=960,h=720,title=True):
    im=Image.new('L',(w,h),205); d=ImageDraw.Draw(im); cx,cy=w/2,h*.50
    for i in range(24):                                  # sun rays behind him
        if i%2: a,b=math.radians(i*15),math.radians(i*15+15); d.polygon([(cx,cy),(cx+w*math.cos(a),cy+w*math.sin(a)),(cx+w*math.cos(b),cy+w*math.sin(b))],fill=158)
    walrus(d,cx,cy-20,1.75*h/720,30)
    for j in range(3):
        y=h*(.80+j*.08); P=[(x,y+14*math.sin(x/38+j*1.7)) for x in range(0,w+20,8)]; d.polygon(P+[(w,h),(0,h)],fill=(110,80,55)[j]); d.line(P,fill=(235,170,140)[j],width=5)
    if title: f=F('oswald',int(h*.115)); s='WALLY AT SEA'; tw=d.textlength(s,font=f); d.text((cx-tw/2+4,h*.838+4),s,fill=10,font=f); d.text((cx-tw/2,h*.838),s,fill=250,font=f)
    return im
def old(im,seed=1,sc=5):
    rnd=np.random.default_rng(seed); a=np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)),float); a+=rnd.normal(0,11,a.shape); im=Image.fromarray(np.clip(a,0,255).astype('uint8')); d=ImageDraw.Draw(im); random.seed(seed)
    for _ in range(sc): x=random.random()*im.width; d.line([x,0,x+random.uniform(-6,6),im.height],fill=random.choice((250,30)),width=1)
    for _ in range(26): x,y,r=random.random()*im.width,random.random()*im.height,random.uniform(1,4); d.ellipse([x-r,y-r,x+r,y+r],fill=random.choice((250,15)))
    return im
c=old(card()); w,h=c.size
m=Image.new('L',(w,h),0); ImageDraw.Draw(m).rounded_rectangle([26,26,w-26,h-26],46,fill=255); m=m.filter(ImageFilter.GaussianBlur(9)); yy,xx=np.mgrid[0:h,0:w]; v=1-.55*(((xx/w-.5)**2+(yy/h-.5)**2)*2)
g=np.asarray(c,float)/255*v; rgb=np.stack([g*1.0,g*.93,g*.78],-1); Image.fromarray(np.dstack([np.clip(rgb*255,0,255),np.asarray(m)*1.0]).astype('uint8'),'RGBA').save(R+'pics/tex_wally.png')
# the strip: eight frames, holes on both sides, runs along x
fw,fh=150,112; W=8*fh; H=200; s=Image.new('RGB',(W,H),(34,20,12)); d=ImageDraw.Draw(s)
for i in range(8):
    q=card(480,360,False).resize((fw,fh-10)); q=Image.merge('RGB',[q.point(lambda v,k=k:int(v*k)) for k in (.92,.70,.42)]).rotate(90,expand=True); s.paste(q,(i*fh+5,25))
    for k in range(4):
        for y in (6,H-19): d.rounded_rectangle([i*fh+6+k*28,y,i*fh+20+k*28,y+13],3,fill=(235,190,120))
s.save(R+'pics/tex_strip.png')

# the burn: the film has stuck and melts, brown at the rim, then orange, then white light
t=np.asarray(Image.open(R+'pics/tex_wally.png'),float); rnd=np.random.default_rng(3); nz=np.zeros((h,w))
for k,a_ in ((5,60),(11,30),(23,16)): nz+=a_*(np.asarray(Image.fromarray((rnd.random((k,k))*255).astype('uint8')).resize((w,h),Image.BICUBIC),float)/255-.5)
def burn(t,x0,y0,r):
    dd=np.hypot(xx-x0,(yy-y0)*.9)+nz*1.3-r; f=lambda a,b:np.clip((dd-a)/(b-a),0,1)[...,None]; q=t[...,:3]
    q=q*(.12+.88*f(10,70)); q=q*f(0,14)+np.array([255,96,12.])*(1-f(0,14)); q=q*f(-26,-6)+np.array([255,214,120.])*(1-f(-26,-6)); t[...,:3]=q
for q in ((190,440,120),(345,585,24),(60,250,16),(300,250,14)): burn(t,*q)
Image.fromarray(np.clip(t,0,255).astype('uint8'),'RGBA').save(R+'pics/tex_wally_burn.png')
