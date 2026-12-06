"""Backgrounds, floor and block textures for Globos (Pang)."""
from PIL import Image, ImageDraw
import math, random, os

OUT = "/home/claude/flyinggamesforever/Media/Pang"
os.makedirs(OUT, exist_ok=True)

def C(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

def sky(d, top, bottom, h=256):
    for y in range(h):
        t = y / h
        d.line((0, y, 512, y), fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,))

def hills(d, base, amp, period, col, phase=0):
    for x in range(0, 512, 2):
        y = base + int(amp * math.sin(x / period + phase) + amp * 0.5 * math.sin(x / (period * 0.37) + phase * 2))
        d.rectangle((x, y, x + 1, 256), fill=col)

def tree(d, x, y, s, leaf, trunk):
    d.rectangle((x - s // 6, y - s // 2, x + s // 6, y), fill=trunk)
    d.polygon([(x - s // 2, y - s // 3), (x, y - s * 1.3), (x + s // 2, y - s // 3)], fill=leaf)
    d.polygon([(x - s // 2.4, y - s * 0.75), (x, y - s * 1.6), (x + s // 2.4, y - s * 0.75)], fill=leaf)

def stage(n):
    im = Image.new("RGBA", (512, 256), (0, 0, 0, 255)); d = ImageDraw.Draw(im); rnd = random.Random(n)
    if n == 1:   # Elwynn: blue sky, green hills, pines
        sky(d, C("5aa0e8"), C("bfe0f8"))
        for cx in (80, 300, 440): d.ellipse((cx, 30, cx + 70, 55), fill=C("f4f8ff")); d.ellipse((cx + 25, 20, cx + 85, 50), fill=C("f4f8ff"))
        hills(d, 150, 14, 50, C("78b050"))
        hills(d, 185, 10, 35, C("5a9a3a"), 1)
        for x in range(10, 512, 38): tree(d, x + rnd.randint(-6, 6), 230 + rnd.randint(-8, 4), 36, C("2e6a2a"), C("5a3a22"))
        d.rectangle((0, 236, 512, 256), fill=C("6aa040"))
    elif n == 2:  # Durotar: orange sky, red canyons
        sky(d, C("f0a060"), C("f8d8a0"))
        d.ellipse((400, 40, 450, 90), fill=C("fff0c0"))
        for x0, w, h in ((0, 120, 110), (150, 90, 140), (300, 140, 95), (430, 90, 130)):
            d.rectangle((x0, 256 - h, x0 + w, 256), fill=C("b04a2a")); d.rectangle((x0, 256 - h, x0 + w, 256 - h + 8), fill=C("d0683a"))
            for y in range(256 - h + 20, 256, 18): d.rectangle((x0, y, x0 + w, y + 2), fill=C("8a3420"))
        d.rectangle((0, 226, 512, 256), fill=C("c8784a"))
        for x in range(30, 512, 90):  # spiky orc huts
            d.polygon([(x, 228), (x + 20, 196), (x + 40, 228)], fill=C("8a5a2a"))
            d.line((x + 20, 196, x + 26, 186), fill=C("f0e8d8"), width=2)
    elif n == 3:  # Tanaris: desert, dunes, ruins
        sky(d, C("f0c870"), C("fff0c8"))
        d.ellipse((60, 30, 120, 90), fill=C("fff8e0"))
        hills(d, 175, 18, 60, C("e8c070"))
        hills(d, 205, 12, 40, C("d8a858"), 2)
        for x in (200, 380):
            d.rectangle((x, 150, x + 16, 210), fill=C("c89050")); d.rectangle((x + 40, 160, x + 56, 210), fill=C("c89050"))
            d.rectangle((x - 4, 146, x + 60, 156), fill=C("b07840"))
        d.rectangle((0, 236, 512, 256), fill=C("e0b868"))
    elif n == 4:  # Winterspring: night snow
        sky(d, C("1a2a5a"), C("6a8ac8"))
        for _ in range(70): x, y = rnd.randrange(512), rnd.randrange(150); d.rectangle((x, y, x + 1, y + 1), fill=C("f0f0ff"))
        hills(d, 140, 26, 45, C("c8d8f0"))
        hills(d, 185, 12, 30, C("e8f0ff"), 1)
        for x in range(20, 512, 50): tree(d, x + rnd.randint(-8, 8), 232, 34, C("2a4a5a"), C("3a2a22"))
        for x in range(20, 512, 50): d.polygon([(x - 10, 214), (x, 200), (x + 10, 214)], fill=C("f0f8ff"))
        d.rectangle((0, 236, 512, 256), fill=C("f0f6ff"))
    else:         # Stormwind: castle walls, blue banners
        sky(d, C("6a9ad8"), C("d0e4f8"))
        d.rectangle((0, 120, 512, 256), fill=C("a8acb8"))
        for x in range(0, 512, 24): d.rectangle((x, 110, x + 12, 122), fill=C("a8acb8"))
        for y in range(130, 256, 14):
            off = 0 if (y // 14) % 2 else 12
            for x in range(-off, 512, 24): d.rectangle((x, y, x + 22, y + 12), outline=C("8a8e9a"))
        for x in (60, 250, 440):
            d.rectangle((x, 60, x + 46, 256), fill=C("b8bcc8")); d.polygon([(x - 6, 62), (x + 23, 20), (x + 52, 62)], fill=C("3a5aa8"))
            d.rectangle((x + 16, 140, x + 30, 200), fill=C("2a4aa0")); d.polygon([(x + 16, 200), (x + 23, 192), (x + 30, 200)], fill=C("a8acb8"))
            d.rectangle((x + 20, 150, x + 26, 158), fill=C("e8c840"))
    return im.convert("RGB")

for n in range(1, 6):
    stage(n).save(os.path.join(OUT, f"Stage{n}.tga"))

# floor: stone bricks 64x64
fl = Image.new("RGB", (64, 64), C("6a6a78")[:3]); d = ImageDraw.Draw(fl)
for y in range(0, 64, 16):
    off = 0 if (y // 16) % 2 == 0 else 16
    for x in range(-off, 64, 32):
        d.rectangle((x + 1, y + 1, x + 30, y + 14), fill=C("8a8a98")[:3]); d.rectangle((x + 1, y + 1, x + 30, y + 3), fill=C("a8a8b6")[:3])
fl.save(os.path.join(OUT, "Floor.tga"))

# block: 32x32 stone block for platforms
bl = Image.new("RGBA", (32, 32), C("3a3a48")); d = ImageDraw.Draw(bl)
d.rectangle((1, 1, 30, 30), fill=C("9a8a6a")); d.rectangle((1, 1, 30, 4), fill=C("c8b48a")); d.rectangle((1, 27, 30, 30), fill=C("6a5a40"))
d.rectangle((4, 8, 6, 10), fill=C("7a6a50")); d.rectangle((20, 16, 23, 18), fill=C("7a6a50"))
bl.save(os.path.join(OUT, "Block.tga"))

prev = Image.new("RGB", (512 * 2, 256 * 3))
for n in range(1, 6):
    prev.paste(stage(n), (((n - 1) % 2) * 512, ((n - 1) // 2) * 256))
prev.save("/home/claude/rg/pang_bgs.png")
print("ok")
