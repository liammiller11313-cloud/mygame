from PIL import Image, ImageDraw, ImageFont, ImageFilter
H = '/tmp/claude-0/s/685061719814/scratchpad/'; D = H + 'ideas/july/'; F = lambda n, s: ImageFont.truetype(D + 'fonts/' + n + '.ttf', s)
W = 1920; BG = (18, 14, 12); CARD = (31, 25, 21); CREAM = (240, 226, 200); GOLD = (240, 178, 84); DIM = (190, 172, 148); RED = (196, 48, 38)
IDEAS = [('A', 'SPECIAL DELIVERY', 'mailbox', 'An old mailbox on a plank.', 'One pull: five whistling rockets curl away and burst in five colors. Flag down means empty.'),
         ('B', 'PINWHEEL', 'pinwheel', "The front half of a kid's bike.", 'Hold the brake: the wheel spins and throws red, white and blue stars down the street, faster and faster.'),
         ('C', 'GRAND FINALE', 'trombone', 'A school band trombone.', 'Pump the slide: a wide fan of stars, and every shot plays the next note of a march.')]
def wrap(d, t, f, w):
    L = ['']
    for q in t.split():
        s = (L[-1] + ' ' + q).strip()
        if d.textlength(s, f) <= w: L[-1] = s
        else: L.append(q)
    return L
def fit(im, w, h): k = max(w / im.width, h / im.height); im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS); x, y = (im.width - w) // 2, (im.height - h) // 2; return im.crop((x, y, x + w, y + h))
def rounded(im, r): m = Image.new('L', (im.width * 2, im.height * 2), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, im.width * 2 - 1, im.height * 2 - 1), r * 2, fill=255); return m.resize(im.size, Image.LANCZOS)
M, NW, GAP = 36, 288, 22; CW = (W - 2 * M - NW - 3 * GAP) // 3; PH = round(CW * 2 / 3); HT = 1206
S = Image.new('RGB', (W, HT), BG); d = ImageDraw.Draw(S)
d.text((M, 26), 'FOURTH OF JULY', font=F('oswald700', 84), fill=CREAM); x = M + d.textlength('FOURTH OF JULY', F('oswald700', 84)) + 34
d.text((x, 72), 'three new ideas. Same strength, new look, new way to shoot.', font=F('rc400', 40), fill=DIM); y0 = 164
now = Image.open(H + 'icons/both.png').convert('RGB'); now = now.crop((460, 0, 910, 450)); now = fit(now, NW, NW); d.rounded_rectangle((M, y0, M + NW, HT - 36), 14, fill=(24, 19, 17)); S.paste(now, (M, y0), rounded(now, 14))
d.text((M + 20, y0 + NW + 16), 'NOW', font=F('oswald700', 58), fill=DIM); y = y0 + NW + 104
for t in wrap(d, 'A steel firework tube with one red rocket in it.', F('rc400', 35), NW - 40): d.text((M + 20, y), t, font=F('rc400', 35), fill=DIM); y += 43
for i, (k, name, f, what, how) in enumerate(IDEAS):
    x = M + NW + GAP + i * (CW + GAP); d.rounded_rectangle((x, y0, x + CW, HT - 36), 14, fill=CARD); im = fit(Image.open(D + f'{k}_{f}.png').convert('RGB'), CW, PH); S.paste(im, (x, y0), rounded(im, 14)); y = y0 + PH + 14
    d.rounded_rectangle((x + 18, y + 6, x + 78, y + 70), 8, fill=RED); d.text((x + 48, y + 37), k, font=F('oswald700', 50), fill=(255, 244, 224), anchor='mm'); n = 50
    while d.textlength(name, F('oswald700', n)) > CW - 116: n -= 1
    d.text((x + 94, y + 37), name, font=F('oswald700', n), fill=GOLD, anchor='lm'); y += 88
    for t in wrap(d, what, F('rc600', 36), CW - 36): d.text((x + 18, y), t, font=F('rc600', 36), fill=CREAM); y += 44
    y += 4
    for t in wrap(d, how, F('rc400', 34), CW - 36): d.text((x + 18, y), t, font=F('rc400', 34), fill=CREAM); y += 42
    hh = HT - 36 - 16 - (y + 14); hw = CW - 36; h2 = round(hw * 2 / 3); im = Image.open(D + f'{k}_{f}_hands.png').convert('RGB'); im = im.resize((hw, h2), Image.LANCZOS); print(k, 'text ends', y, 'room', hh, 'pic', h2)
    yy = HT - 36 - 18 - min(h2, HT); im = im; S.paste(im, (x + 18, yy), rounded(im, 10)); d.rounded_rectangle((x + 28, yy + h2 - 50, x + 28 + d.textlength('IN YOUR HANDS', F('oswald500', 24)) + 24, yy + h2 - 10), 6, fill=(0, 0, 0)); d.text((x + 40, yy + h2 - 30), 'IN YOUR HANDS', font=F('oswald500', 24), fill=CREAM, anchor='lm')
S.save(D + 'SHEET.png'); print(S.size)
