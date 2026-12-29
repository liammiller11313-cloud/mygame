from PIL import Image,ImageDraw,ImageFilter
import numpy as np,glob
def load(n): return np.asarray(Image.open(glob.glob(f'ui/*{n}.png')[0]).convert('RGB')).astype(float).copy()
def fillv(a,x0,y0,x1,y1,pad=4):   # from what is above and below
    t=a[y0-pad,x0:x1]; b=a[y1+pad,x0:x1]; k=np.linspace(0,1,y1-y0)[:,None,None]; a[y0:y1,x0:x1]=t*(1-k)+b*k
def fillh(a,x0,y0,x1,y1,pad=4):
    l=a[y0:y1,x0-pad]; r=a[y0:y1,x1+pad]; k=np.linspace(0,1,x1-x0)[None,:,None]; a[y0:y1,x0:x1]=l[:,None]*(1-k)+r[:,None]*k
def head(a,cx,cy,r):
    S=4; im=Image.new('RGB',(2*r*S,2*r*S),(38,33,27)); d=ImageDraw.Draw(im); q=lambda *v:[x*r*S for x in v]
    d.rounded_rectangle(q(.35,1.55,1.65,2.4),r*S*.12,(58,74,92)); d.rounded_rectangle(q(.55,.5,1.45,1.5),r*S*.2,(214,170,132)); d.rounded_rectangle(q(.5,.42,1.5,.78),r*S*.14,(70,46,30))
    m=Image.new('L',im.size,0); ImageDraw.Draw(m).ellipse((0,0,*[v-1 for v in im.size]),fill=255); im=im.resize((2*r,2*r),1); m=m.resize((2*r,2*r),1); base=Image.fromarray(a.clip(0,255).astype('uint8')); base.paste(im,(cx-r,cy-r),m); return np.asarray(base).astype(float).copy()
a=load('pc1080__shop3')
fillv(a,1300,444,1352,464)
fillv(a,772,716,988,774)
fillv(a,774,175,1879,177,2)
fillv(a,985,732,1583,734,2); fillv(a,1793,732,1879,734,2)
fillh(a,853,0,858,1036,3)
for x in(773,1876): fillh(a,x,176,x+4,684); 
for x in(773,1876): fillh(a,x,684,x+4,732)
Image.fromarray(a.clip(0,255).astype('uint8')).save('clean/shop.png')
a=load('pc1080__root5'); fillv(a,165,788,420,846); fillv(a,1690,1034,1752,1052); a=head(a,210,497,38); Image.fromarray(a.clip(0,255).astype('uint8')).save('clean/root.png')
a=load('iphone14__root1'); fillv(a,1376,682,1464,706); a=head(a,261,367,32); Image.fromarray(a.clip(0,255).astype('uint8')).save('clean/phone.png')
