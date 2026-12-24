"""contact.py <folder> <out.png> <across> <cell width> [names or paths]: pictures side by side, each with its name. Runs in the python that has PIL."""
import sys, os, glob
from PIL import Image, ImageDraw
folder, out, wide, cell = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]); names = sys.argv[5:]; P = [n if os.path.isabs(n) else os.path.join(folder, 'pics', n + ('' if n.endswith('.png') else '.png')) for n in names] or sorted(p for p in glob.glob(os.path.join(folder, 'pics', '*.png')) if os.path.abspath(p) != os.path.abspath(out) and 'sheet' not in os.path.basename(p))
ims = [(os.path.splitext(os.path.basename(p))[0], Image.open(p).convert('RGB')) for p in P]; h = max(int(cell * i.size[1] / i.size[0]) for _, i in ims); rows = (len(ims) + wide - 1) // wide; S = Image.new('RGB', (wide * (cell + 8) + 8, rows * (h + 26) + 8), (14, 14, 15)); d = ImageDraw.Draw(S)
for n, (t, i) in enumerate(ims): i = i.resize((cell, int(cell * i.size[1] / i.size[0])), Image.LANCZOS); x, y = 8 + n % wide * (cell + 8), 8 + n // wide * (h + 26); S.paste(i, (x, y + 18)); d.text((x + 2, y + 3), t, fill=(255, 175, 60))
S.save(out); print(out, S.size)
