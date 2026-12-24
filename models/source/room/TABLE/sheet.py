from PIL import Image, ImageDraw
import glob, os
H = os.path.dirname(os.path.abspath(__file__)); f = sorted(glob.glob(H + '/pics/alone_*.png')); n = 4; w, h = 480, 360; S = Image.new('RGB', (n * w, (len(f) + n - 1) // n * h))
for i, p in enumerate(f): S.paste(Image.open(p).convert('RGB').resize((w, h), 3), (i % n * w, i // n * h)); ImageDraw.Draw(S).text((i % n * w + 10, i // n * h + 8), os.path.basename(p)[6:-4], fill=(255, 255, 255))
S.save(H + '/pics/sheet.png')
