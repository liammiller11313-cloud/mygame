"""imgs.py : the sketches as pictures for the page (2200 wide), from beta/s/*/ by number; what is not there yet gets a gray stand-in"""
import json,os,sys
from PIL import Image, ImageDraw
N='/tmp/claude-0/s/685061719814/scratchpad/beta'; M=json.load(open(N+'/page/map.json'))
for n in range(1,14):
    k='%02d'%n; p=M.get(k); o=f'{N}/page/img/{k}.jpg'
    if p and os.path.exists(p): im=Image.open(p).convert('RGB').resize((2200,1375),Image.LANCZOS)
    else: im=Image.new('RGB',(2200,1375),(40,34,28)); ImageDraw.Draw(im).text((60,60),f'sketch {k} is not here yet',fill=(200,180,140))
    im.save(o,quality=86,optimize=True,progressive=True); print(k,os.path.getsize(o)//1024,'KB','' if p and os.path.exists(p) else 'STAND-IN')

h=N+'/s/road/hero.png'; im=Image.open(h).convert('RGB').resize((2200,1169),Image.LANCZOS); im.save(N+'/page/img/hero.jpg',quality=87,optimize=True,progressive=True); print('hero',os.path.getsize(N+'/page/img/hero.jpg')//1024,'KB')
