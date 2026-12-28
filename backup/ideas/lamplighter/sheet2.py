from PIL import Image, ImageDraw, ImageFont, ImageFilter
R='/tmp/claude-0/s/685061719814/scratchpad/ideas/lamplighter/'; F=lambda n,s: ImageFont.truetype(R+f'fonts/{n}.ttf',s)
W=1920; BG=(20,15,12); CARD=(33,25,19); INK=(244,230,205); SOFT=(206,186,155); GOLD=(240,170,70)
T=dict(A=('THE LONG POLE','What it is: the old lamplighter\u2019s brass pole, cut down to a gun, with a street lantern hanging on its end.','How it shoots: tosses little flames that stick to walls and zombies and keep burning.','Reload: screw in a new copper gas bottle.'),
 B=('MIDNIGHT MATINEE','What it is: the drive-in\u2019s film projector with a grip, two reels, a crank and a cut cable.','How it shoots: a rattling beam throws Wally\u2019s cartoon on whatever you aim at. Hold it there and it burns a hole, like a stuck film.','Reload: put on a new reel of film.'),
 C=('A JAR OF JUNE','What it is: a jar of fireflies in an old rifle stock, with a bellows and a record player\u2019s horn.','How it shoots: squeeze, and a glowing swarm pours out, curls around zombies and burns them.','Reload: a fresh jar, full of light.'))
def wrap(d,s,f,w):
    O=[]; l=''
    for q in s.split(): 
        if d.textlength((l+' '+q).strip(),font=f)>w: O.append(l); l=q
        else: l=(l+' '+q).strip()
    return O+[l]
def rnd(im,size,r=14):
    k=max(size[0]/im.width,size[1]/im.height); im=im.convert('RGB').resize((round(im.width*k),round(im.height*k)),Image.LANCZOS); x,y=(im.width-size[0])//2,(im.height-size[1])//2; im=im.crop((x,y,x+size[0],y+size[1])); m=Image.new('L',(size[0]*2,size[1]*2),0); ImageDraw.Draw(m).rounded_rectangle([0,0,size[0]*2-1,size[1]*2-1],r*2,fill=255); return im,m.resize(size,Image.LANCZOS)
M=30; NW=250; G=20; CW=(W-2*M-NW-3*G)//3; PH=round(CW*2/3); top=170
im=Image.new('RGB',(W,2000),BG); d=ImageDraw.Draw(im)
d.text((M,22),'LAMPLIGHTER',font=F('oswald',92),fill=GOLD); x=M+d.textlength('LAMPLIGHTER',font=F('oswald',92))+34; d.text((x,46),'three new ideas for how it looks and how it shoots',font=F('rc',42),fill=INK); d.text((x,96),'Same name, same strength. Pick A, B or C.',font=F('rc',34),fill=SOFT)
f1,f2=F('oswald',46),F('rc',31); 
# how tall
H=0
for k in 'ABC': H=max(H,sum(len(wrap(d,s,f2,CW-40))*37+14 for s in T[k][1:]))
bot=top+PH+PH+12+76+H+16
for i,k in enumerate('ABC'):
    x=M+NW+G+i*(CW+G); d.rounded_rectangle([x,top,x+CW,bot],18,fill=CARD)
    p,m=rnd(Image.open(R+f'out/{k}_front.png'),(CW,PH),18); im.paste(p,(x,top),m)
    p,m=rnd(Image.open(R+f'out/{k}_hands_big.png'),(CW,PH),4); im.paste(p,(x,top+PH+6),m)
    d.rounded_rectangle([x+14,top+14,x+88,top+88],14,fill=GOLD); f=F('oswald',56); tw=d.textlength(k,font=f); d.text((x+51-tw/2,top+8),k,font=f,fill=BG)
    y=top+2*PH+16; d.text((x+20,y),T[k][0],font=f1,fill=GOLD); y+=70
    for s in T[k][1:]:
        a=s.split(':')[0]+':'
        for j,l in enumerate(wrap(d,s,f2,CW-40)):
            if j==0: d.text((x+20,y),a,font=F('rcb',31),fill=GOLD); w0=d.textlength(a+' ',font=F('rcb',31)); d.text((x+20+w0,y),l[len(a)+1:],font=f2,fill=INK)
            else: d.text((x+20,y),l,font=f2,fill=INK)
            y+=37
        y+=14
# now
x=M; d.rounded_rectangle([x,top,x+NW,top+NW+190],18,fill=CARD); ic=Image.open('/tmp/claude-0/s/685061719814/scratchpad/icons/2133763900.png').convert('RGBA').resize((NW-24,NW-24),Image.LANCZOS); im.paste(ic,(x+12,top+74),ic)
f=F('oswald',46); d.text((x+(NW-d.textlength('NOW',font=f))/2,top+4),'NOW',font=f,fill=INK)
for j,l in enumerate(wrap(d,'the searchlight with a crank',F('rc',29),NW-30)): d.text((x+(NW-d.textlength(l,font=F('rc',29)))/2,top+NW+66+j*34),l,font=F('rc',29),fill=SOFT)
# in black
y=top+NW+214; d.rounded_rectangle([x,y,x+NW,bot],18,fill=(222,205,170)); d.text((x+(NW-d.textlength('IN BLACK',font=F('oswald',34)))/2,y+8),'IN BLACK',font=F('oswald',34),fill=BG)
h=(bot-y-70)/3
for i,k in enumerate('abc'):
    q=Image.open(R+f'pics/{k}_black.png').convert('L').point(lambda v:max(0,min(255,int((150-v)*2.4)))); q=q.crop(q.getbbox()); s=min((NW-60)/q.width,(h-24)/q.height); q=q.resize((int(q.width*s),int(q.height*s)),Image.LANCZOS); im.paste((18,13,10),(int(x+24+(NW-34-q.width)/2),int(y+60+i*h+(h-q.height)/2)),q); d.text((x+10,y+60+i*h),k.upper(),font=F('oswald',32),fill=(150,85,20))
im=im.crop((0,0,W,bot+M)); im.save(R+'SHEET.png'); print(im.size)
