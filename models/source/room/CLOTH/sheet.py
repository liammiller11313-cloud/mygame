import sys
from PIL import Image
ims=[Image.open(p).convert('RGB') for p in sys.argv[3:]]; c=int(sys.argv[2]); w=int(2000/c); ims=[i.resize((w,int(i.height*w/i.width)),Image.LANCZOS) for i in ims]; h=max(i.height for i in ims); r=-(-len(ims)//c); A=Image.new('RGB',(w*c,h*r))
for k,i in enumerate(ims): A.paste(i,(k%c*w,k//c*h))
A.save(sys.argv[1])
