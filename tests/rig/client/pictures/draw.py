"""Draws the stand-ins for the game's own uploaded pictures, which are not in the repository.

    python3 -I tests/rig/client/pictures/draw.py

bulb.jpg is the main menu's photograph (UITheme.Backdrop.Image): a dark brown wall and an old warm bulb whose
glass is 49% across and 56% down and 16.6% of the width wide, which is where the game's own lights look for it.
The maps are plain cards in the colour of each place. pictures.json says which id is which file.
"""
import json
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(7)


def bulb(w=1280, h=802):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    cx, cy, r = 0.49 * w, 0.56 * h, 0.083 * w
    far = np.hypot((x - cx), (y - cy) * 1.05) / w
    glow = np.exp(-(far / 0.16) ** 1.3)
    wall = np.zeros((h, w, 3))
    # Rows of old boards, a stain or two.
    boards = 0.86 + 0.14 * np.sin(x / w * 40) ** 2 + 0.05 * np.sin(x / 7 + 2 * np.sin(y / 60))
    for i, (dark, light) in enumerate(((22, 190), (13, 116), (8, 58))):
        wall[..., i] = (dark + light * glow) * boards
    wall += rng.normal(0, 2.2, (h, w, 1))
    image = Image.fromarray(np.clip(wall, 0, 255).astype("uint8"))
    lamp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(lamp)
    d.line((cx, 0, cx, cy - r * 1.75), fill=(12, 9, 7, 255), width=7)
    d.rounded_rectangle((cx - r * 0.36, cy - r * 1.8, cx + r * 0.36, cy - r * 0.92), 8, fill=(34, 26, 18, 255))
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 206, 128, 235))
    d.ellipse((cx - r * 0.62, cy - r * 0.6, cx + r * 0.62, cy + r * 0.66), fill=(255, 238, 196, 255))
    d.line([(cx - r * 0.3, cy + r * 0.1), (cx - r * 0.12, cy - r * 0.25), (cx, cy + r * 0.1), (cx + r * 0.12, cy - r * 0.25), (cx + r * 0.3, cy + r * 0.1)], fill=(214, 120, 40, 255), width=5)
    lamp = lamp.filter(ImageFilter.GaussianBlur(2.2))
    image.paste(lamp, (0, 0), lamp)
    image.save(os.path.join(HERE, "bulb.jpg"), quality=86)


def place(name, sky, ground, blocks, w=512, h=300):
    image = Image.new("RGB", (w, h), sky)
    d = ImageDraw.Draw(image)
    for i in range(h):
        k = i / h
        d.line((0, i, w, i), fill=tuple(int(a * (1 - k * 0.5) + 22 * k) for a in sky))
    at = 0
    while at < w:
        wide = int(rng.integers(36, 90))
        high = int(rng.integers(60, 170))
        d.rectangle((at, h * 0.72 - high, at + wide - 6, h * 0.72), fill=blocks)
        for wx in range(at + 8, at + wide - 14, 14):
            for wy in range(int(h * 0.72 - high + 10), int(h * 0.72 - 10), 20):
                if rng.random() < 0.2:
                    d.rectangle((wx, wy, wx + 6, wy + 9), fill=(236, 190, 110))
        at += wide
    d.rectangle((0, h * 0.72, w, h), fill=ground)
    image.save(os.path.join(HERE, name + ".png"), optimize=True)


bulb()
place("zombieville", (74, 82, 92), (44, 42, 38), (30, 30, 32))
place("clinton", (92, 84, 74), (58, 52, 44), (46, 36, 32))
place("crossroads", (58, 74, 88), (36, 38, 40), (24, 28, 34))
place("backrooms", (168, 152, 84), (122, 108, 60), (150, 134, 72))
table = {
    "rbxassetid://78563803199573": "bulb.jpg",
    "rbxassetid://133615664807337": "zombieville.png",
    "rbxassetid://78058733807837": "zombieville.png",
    "rbxassetid://83650761275509": "clinton.png",
    "rbxassetid://77101509538933": "clinton.png",
    "rbxassetid://111409477664761": "crossroads.png",
    "rbxassetid://104163115479249": "crossroads.png",
    "rbxassetid://81534538414243": "backrooms.png",
    "rbxassetid://94199484442800": "backrooms.png",
}
json.dump(table, open(os.path.join(HERE, "pictures.json"), "w"), indent=1)
