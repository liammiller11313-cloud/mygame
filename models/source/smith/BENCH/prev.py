from PIL import Image
im=Image.open('paint/top_c.png');im.resize((1700,int(1700*im.height/im.width)),Image.LANCZOS).save('work/v_top.png')
im.crop((1250,740,2350,1026)).save('work/v_top2.png')
a=Image.open('paint/mat_c.png');b=Image.open('paint/lip_c.png').crop((1700,0,2620,150));c=Image.open('paint/felt_c.png')
o=Image.new('RGB',(1420,524+150+380));o.paste(a,(0,0));o.paste(b,(0,530));o.paste(c,(0,685));o.save('work/v_mat.png')
a=Image.open('paint/planks_c.png').resize((800,900));b=Image.open('paint/peg_c.png').resize((586,715));o=Image.new('RGB',(1400,900));o.paste(a,(0,0));o.paste(b,(810,0))
x=810
for n in 'screw hole label stroke cut print'.split(): i=Image.open(f'paint/{n}_c.png');i=i.resize((i.width*2,i.height*2));o.paste(i,(x,730));x+=i.width+8
o.save('work/v_pl.png')
