import sys
from PIL import Image
for f in sys.argv[1:]:
    a=Image.open(f+'.png').convert('RGBA');b=Image.new('RGBA',a.size,(24,20,17,255));b.alpha_composite(a);b.convert('RGB').resize((a.width*1400//a.width,a.height*1400//a.width)).save(f+'_p.png')
