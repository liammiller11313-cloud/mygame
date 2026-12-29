# menu board (no words), crayon drawing, cork photos
from PIL import Image,ImageDraw
import random,math
random.seed(4)
# menu: three panels, gray lines, simple food shapes
W,H=900,560;im=Image.new('RGB',(W,H),(38,34,30));d=ImageDraw.Draw(im)
for p in range(3):
    x=14+p*296;d.rectangle([x,14,x+280,H-14],fill=[(226,214,186),(196,58,44),(226,214,186)][p])
    ink=[(70,56,44),(250,232,200),(70,56,44)][p]
    d.rectangle([x+40,40,x+240,62],fill=ink)
    y=96
    for r in range(6 if p!=1 else 4):
        d.rectangle([x+24,y,x+24+random.randint(90,150),y+11],fill=ink);d.rectangle([x+212,y,x+254,y+11],fill=ink);y+=36
    if p==0: # egg on plate
        d.ellipse([x+60,340,x+220,500],fill=(250,248,240),outline=ink,width=5);d.ellipse([x+100,385,x+165,445],fill=(246,184,40))
    if p==1: # cup with steam
        d.rounded_rectangle([x+80,330,x+180,440],14,fill=(250,240,220));d.arc([x+160,350,x+215,415],-90,90,fill=(250,240,220),width=13)
        d.rectangle([x+60,456,x+200,468],fill=(250,240,220))
        for k in(100,130,160):d.line([(x+k,315),(x+k+10,298),(x+k-4,282),(x+k+8,264)],fill=(250,240,220),width=6)
    if p==2: # pie slice
        d.polygon([(x+60,440),(x+220,470),(x+215,380)],fill=(214,150,70));d.polygon([(x+60,440),(x+215,380),(x+200,350),(x+70,410)],fill=(178,60,44))
im.save('t_menu.png')
# crayon drawing
W,H=800,600;im=Image.new('RGB',(W,H),(244,238,220));d=ImageDraw.Draw(im)
def cr(pts,c,w=9,n=3):
    w=int(w*1.75)
    for k in range(n):
        q=[(x+random.uniform(-4,4),y+random.uniform(-4,4)) for x,y in pts];d.line(q,fill=c,width=w,joint='curve')
def fill(x0,y0,x1,y1,c):
    x=x0
    pts=[]
    while x<x1: pts+=[(x,y0+random.uniform(-8,8)),(x+12,y1+random.uniform(-8,8))];x+=22
    cr(pts,c,8,1)
for x in range(0,W,26):cr([(x,H-10),(x+14,H-64-random.random()*24)],(70,150,60),9,1)
fill(300,300,560,520,(222,170,60));cr([(300,300),(560,300),(560,530),(300,530),(300,300)],(150,70,40))
cr([(270,305),(430,170),(590,305)],(200,50,40),14);cr([(400,530),(400,430),(460,430),(460,530)],(110,60,40),12)
cr([(330,340),(380,340),(380,390),(330,390),(330,340)],(50,100,190))
cr([(490,340),(540,340),(540,390),(490,390),(490,340)],(50,100,190))
cr([(700+60*math.cos(a/10),100+60*math.sin(a/10)) for a in range(64)],(240,170,30),14)
for a in range(0,360,45):cr([(700+80*math.cos(math.radians(a)),100+80*math.sin(math.radians(a))),(700+112*math.cos(math.radians(a)),100+112*math.sin(math.radians(a)))],(240,170,30),11)
for x,h,c in((60,150,(40,80,170)),(140,140,(190,60,120)),(215,95,(60,140,70)),(655,85,(220,110,40))):
    b=530;cr([(x+18*math.cos(a/10)*1.1,b-h-20+20*math.sin(a/10)) for a in range(64)],(60,45,40),7,2)
    cr([(x,b-h),(x,b-h*.4)],c,16);cr([(x-22,b),(x,b-h*.4),(x+22,b)],c,10);cr([(x-32,b-h*.6),(x+32,b-h*.75)],c,9)
im.save('t_crayon.png')
