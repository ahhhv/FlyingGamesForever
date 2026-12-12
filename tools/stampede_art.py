"""Pixel art for Estampida (Stampede): sky, kodo, obstacles, coin, power-ups."""
from PIL import Image, ImageDraw
import math, random, os

OUT = "/home/claude/flyinggamesforever/Media/Stampede"
os.makedirs(OUT, exist_ok=True)

def C(h, a=255):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)

def up(im, k):  # chunky pixels
    return im.resize((im.width * k, im.height * k), Image.NEAREST)

# ---------------------------------------------------------------- sky
def sky():
    W, H = 512, 128
    im = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(im); rnd = random.Random(3)
    top, bot = C("e8743a"), C("f8d890")
    for y in range(H):
        t = y / H
        d.line((0, y, W, y), fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))
    d.ellipse((360, 46, 420, 106), fill=C("fff0b8"))
    for y in range(52, 104, 9): d.line((360, y, 420, y), fill=C("f8c878"), width=2)
    # far mesas
    for x0, w, h in ((-10, 90, 34), (120, 60, 26), (230, 110, 40), (420, 100, 30)):
        d.rectangle((x0, H - h, x0 + w, H), fill=C("c4784a"))
        d.rectangle((x0 - 4, H - h, x0 + w + 4, H - h + 4), fill=C("b06a40"))
    # near ridge
    for x in range(0, W, 2):
        y = H - 12 - int(4 * math.sin(x / 23) + 3 * math.sin(x / 7.1))
        d.rectangle((x, y, x + 1, H), fill=C("a65a32"))
    # acacia trees (flat tops)
    for x in (60, 190, 300, 470):
        bx = x + rnd.randint(-8, 8); by = H - 12
        d.line((bx, by, bx, by - 16), fill=C("4a2a18"), width=2)
        d.line((bx, by - 10, bx + 6, by - 18), fill=C("4a2a18"), width=2)
        d.ellipse((bx - 16, by - 24, bx + 18, by - 14), fill=C("4c5a24"))
    return im

# ---------------------------------------------------------------- kodo (seen from behind)
GREY, DARK, LIGHT, HORN, HOOF, TAIL = C("8c8478"), C("5c564e"), C("aaa396"), C("e8dcc0"), C("3a332c"), C("4a4038")

def kodo(frame):
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if frame == 3:   # sliding: lying low, legs out
        d.ellipse((3, 17, 28, 30), fill=GREY, outline=DARK)
        d.ellipse((7, 18, 24, 24), fill=LIGHT)
        d.polygon([(6, 20), (1, 12), (3, 11), (9, 18)], fill=HORN)
        d.polygon([(25, 20), (30, 12), (28, 11), (22, 18)], fill=HORN)
        d.rectangle((15, 25, 16, 29), fill=TAIL)
        d.rectangle((1, 27, 5, 30), fill=HOOF); d.rectangle((26, 27, 30, 30), fill=HOOF)
        return im
    lift = {0: (0, 3), 1: (3, 0), 2: (2, 2)}[frame]
    # legs
    for (x, l) in ((7, lift[0]), (21, lift[1])):
        d.rectangle((x, 21, x + 4, 29 - l), fill=DARK)
        d.rectangle((x, 28 - l, x + 4, 30 - l), fill=HOOF)
    # horns over the back
    d.polygon([(9, 9), (2, 1), (5, 0), (12, 7)], fill=HORN)
    d.polygon([(22, 9), (29, 1), (26, 0), (19, 7)], fill=HORN)
    d.ellipse((10, 4, 21, 12), fill=DARK)           # head peeking
    # body (big rump)
    d.ellipse((3, 7, 28, 26), fill=GREY, outline=DARK)
    d.ellipse((7, 9, 20, 16), fill=LIGHT)            # light on the hump
    d.line((15, 12, 15, 24), fill=DARK)              # spine
    # tail swinging
    tx = {0: 13, 1: 17, 2: 15}[frame]
    d.line((15, 19, tx, 25), fill=TAIL, width=2)
    d.rectangle((tx - 1, 25, tx + 1, 27), fill=TAIL)
    return im

# ---------------------------------------------------------------- obstacles
WOOD, WOODD, WOODL = C("8a5a2e"), C("5a3818"), C("b07a44")
def log():      # low: jump it
    im = Image.new("RGBA", (32, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rectangle((3, 8, 6, 15), fill=WOODD); d.rectangle((25, 8, 28, 15), fill=WOODD)
    d.rounded_rectangle((0, 3, 31, 10), 3, fill=WOOD, outline=WOODD)
    d.line((3, 5, 28, 5), fill=WOODL)
    d.ellipse((0, 3, 5, 10), fill=WOODL, outline=WOODD); d.point((2, 6), fill=WOODD)
    return im

def rock():     # low: jump it
    im = Image.new("RGBA", (32, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(1, 15), (4, 6), (10, 2), (19, 1), (26, 4), (30, 10), (31, 15)], fill=C("9a6a4a"), outline=C("5a3a26"))
    d.polygon([(8, 6), (12, 3), (18, 3), (14, 7)], fill=C("c08e6a"))
    d.line((18, 8, 24, 13), fill=C("6a4430"))
    return im

def gate():     # high: slide under
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rectangle((1, 2, 4, 31), fill=WOODD); d.rectangle((27, 2, 30, 31), fill=WOODD)
    d.rectangle((0, 2, 31, 7), fill=WOOD, outline=WOODD)
    d.line((2, 4, 29, 4), fill=WOODL)
    # horde banner hanging from the bar
    d.polygon([(10, 8), (21, 8), (21, 17), (15, 15), (10, 17)], fill=C("a01818"))
    d.rectangle((13, 10, 18, 13), fill=C("1a1a1a")); d.point((15, 11), fill=C("e8c040"))
    # spikes on top
    for x in (3, 9, 15, 21, 27): d.polygon([(x, 2), (x + 2, 0), (x + 4, 2)], fill=C("e8dcc0"))
    return im

def wagon():    # blocks the lane
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rounded_rectangle((1, 1, 30, 14), 7, fill=C("d8c8a0"), outline=C("8a7a58"))   # canvas cover
    for x in (8, 15, 22): d.line((x, 2, x, 13), fill=C("b8a880"))
    d.rectangle((2, 14, 29, 24), fill=WOOD, outline=WOODD)
    d.line((2, 19, 29, 19), fill=WOODD)
    d.rectangle((12, 15, 19, 23), fill=C("3a2210"))                           # back opening
    for x in (1, 24):                                                          # wheels
        d.ellipse((x, 21, x + 7, 31), fill=C("4a3018"), outline=C("2a1a0a")); d.point((x + 3, 26), fill=C("c0a060"))
    return im

def spire():    # blocks the lane: tall rock
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(2, 31), (6, 12), (11, 3), (17, 0), (23, 5), (27, 16), (30, 31)], fill=C("a0603a"), outline=C("5a3420"))
    d.polygon([(11, 6), (16, 2), (19, 6), (14, 14)], fill=C("c88458"))
    for y in (14, 21, 27): d.line((5, y, 28, y + 1), fill=C("7a4428"))
    return im

def coin():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse((1, 1, 14, 14), fill=C("f0c030"), outline=C("8a6010"))
    d.ellipse((4, 4, 11, 11), outline=C("c89818"))
    d.point((5, 4), fill=C("fff0a0")); d.point((4, 5), fill=C("fff0a0"))
    return im

def powerups():  # magnet, shield, x2, boost on round glowing tokens
    im = Image.new("RGBA", (64, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    rims = [C("e04040"), C("4080f0"), C("b060f0"), C("40d060")]
    for i, rim in enumerate(rims):
        x = i * 16
        d.ellipse((x, 0, x + 15, 15), fill=C("1a1428"), outline=rim)
        d.ellipse((x + 1, 1, x + 14, 14), outline=rim)
    # magnet (horseshoe)
    d.arc((3, 3, 12, 13), 180, 360, fill=C("e04040"), width=3)
    d.rectangle((3, 8, 5, 12), fill=C("e04040")); d.rectangle((10, 8, 12, 12), fill=C("e04040"))
    d.rectangle((3, 11, 5, 12), fill=C("e0e0e0")); d.rectangle((10, 11, 12, 12), fill=C("e0e0e0"))
    # shield
    d.polygon([(19, 3), (28, 3), (28, 8), (23, 13), (19, 8)], fill=C("4080f0"), outline=C("c0d8ff"))
    d.line((23, 4, 23, 11), fill=C("c0d8ff"))
    # x2
    for (a, b) in (((35, 6), (38, 10)), ((38, 6), (35, 10))): d.line((a, b), fill=C("e8c8ff"))
    for (a, b) in (((40, 5), (43, 5)), ((43, 5), (43, 8)), ((43, 8), (40, 8)), ((40, 8), (40, 11)), ((40, 11), (43, 11))):
        d.line((a, b), fill=C("e8c8ff"))
    # boost (double chevron)
    for o in (0, 4):
        d.line((51 + o, 4, 55 + o, 8), fill=C("80ff90"), width=2); d.line((55 + o, 8, 51 + o, 12), fill=C("80ff90"), width=2)
    return im

sky().save(os.path.join(OUT, "Sky.tga"))
k = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
for f in range(4): k.paste(up(kodo(f), 2), (f * 64, 0))
k.save(os.path.join(OUT, "Kodo.tga"))
# obstacles atlas 256x64: log(0..63 x 0..31), rock(64..127 x 0..31), gate(128..191), wagon(192..255), spire in second atlas
ob = Image.new("RGBA", (256, 128), (0, 0, 0, 0))
ob.paste(up(log(), 2), (0, 0)); ob.paste(up(rock(), 2), (64, 0))
ob.paste(up(gate(), 2), (128, 0)); ob.paste(up(wagon(), 2), (192, 0)); ob.paste(up(spire(), 2), (0, 64))
ob.paste(up(coin(), 2), (64, 64))
ob.paste(up(powerups(), 2), (128, 64))
ob.save(os.path.join(OUT, "Things.tga"))
prev = Image.new("RGBA", (512, 320), (40, 30, 30, 255))
prev.paste(sky(), (0, 0)); prev.paste(up(k, 1), (0, 140), up(k, 1)); prev.paste(ob, (256, 140), ob)
up(prev, 2).save("/home/claude/rg/stampede_art.png")
