import sys
from PIL import Image
for p in sys.argv[1:]:
    i=Image.open(p).convert('RGBA');b=Image.new('RGBA',i.size,(21,18,15,255));b.alpha_composite(i);b.convert('RGB').save(p.replace('.png','-f.png'))
