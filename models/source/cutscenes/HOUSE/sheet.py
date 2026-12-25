"""<S>/venv/bin/python -I sheet.py out.png a.png b.png cols=2 w=800"""
import sys; from PIL import Image
a = [x for x in sys.argv[1:] if '=' not in x]; o = dict(x.split('=') for x in sys.argv[1:] if '=' in x); I = [Image.open(x).convert('RGB') for x in a[1:]]; c = int(o.get('cols', 2)); w = int(o.get('w', 800)); I = [i.resize((w, round(i.height * w / i.width)), 1) for i in I]; h = max(i.height for i in I); r = (len(I) + c - 1) // c; s = Image.new('RGB', (c * w, r * h)); [s.paste(i, (k % c * w, k // c * h)) for k, i in enumerate(I)]; s.save(a[0])
