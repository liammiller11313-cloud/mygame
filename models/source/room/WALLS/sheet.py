import sys; from PIL import Image
out=sys.argv[1]; H=int(sys.argv[2]); W=int(sys.argv[3]); ims=[Image.open(f).convert('RGB') for f in sys.argv[4:]]
ims=[i.resize((int(i.width*H/i.height),H)) for i in ims]; rows=[[]]; x=0
for i in ims:
    if x+i.width>W and rows[-1]: rows.append([]); x=0
    rows[-1].append(i); x+=i.width+6
o=Image.new('RGB',(W,len(rows)*(H+6)),(30,30,30))
for r,row in enumerate(rows):
    x=0
    for i in row: o.paste(i,(x,r*(H+6))); x+=i.width+6
o.save(out)
