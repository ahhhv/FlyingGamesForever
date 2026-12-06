"""Pixel art for Fusilero (run and gun). Draws at small resolution, scales x2 with
nearest-neighbour, and saves power-of-two TGAs the WoW client can load."""
from PIL import Image, ImageDraw
import math, os, random, json

OUT = "/home/claude/flyinggamesforever/Media/Rifleman"
os.makedirs(OUT, exist_ok=True)

def C(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

K = C("140c1c")           # outline
T = (0, 0, 0, 0)

class Art:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), T)
        self.d = ImageDraw.Draw(self.im)
    def r(self, x0, y0, x1, y1, c):  # inclusive
        if x1 < x0 or y1 < y0: return
        self.d.rectangle((x0, y0, x1, y1), fill=c)
    def p(self, x, y, c):
        if 0 <= x < self.im.width and 0 <= y < self.im.height: self.im.putpixel((x, y), c)
    def outline(self):
        src = self.im.copy(); px = src.load(); o = self.im.load()
        w, h = src.size
        for y in range(h):
            for x in range(w):
                if px[x, y][3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        a, b = x + dx, y + dy
                        if 0 <= a < w and 0 <= b < h and px[a, b][3] and px[a, b] != K:
                            o[x, y] = K
                            break
        return self

# ---------------------------------------------------------------- humanoids
PAL = {
    "dwarf":   dict(skin=C("f2b38a"), hair=C("c8602c"), shirt=C("3a6fc4"), shirt2=C("2a4f94"), pants=C("5a4630"), boot=C("3a2a1c"), hat=C("9aa0aa"), hat2=C("6e747e"), gun=C("4a4a52"), wood=C("8a5a2c")),
    "bandit":  dict(skin=C("e8b090"), hair=C("3a2a1c"), shirt=C("6e4a2a"), shirt2=C("50341c"), pants=C("3c3c46"), boot=C("2a2a2a"), hat=C("b8282c"), hat2=C("8a1c20"), gun=C("b8bcc8"), wood=C("6a4a2a")),
    "gunner":  dict(skin=C("e8b090"), hair=C("3a2a1c"), shirt=C("4a5a3a"), shirt2=C("344028"), pants=C("3c3c46"), boot=C("2a2a2a"), hat=C("b8282c"), hat2=C("8a1c20"), gun=C("5a5a62"), wood=C("7a4a22")),
    "goblin":  dict(skin=C("6cc048"), hair=C("2a2a2a"), shirt=C("8a5a2c"), shirt2=C("6a4220"), pants=C("4a3a5a"), boot=C("2a2a2a"), hat=C("d8a030"), hat2=C("a87820"), gun=C("2a2a30"), wood=C("6a4a2a")),
    "pirate":  dict(skin=C("e0a070"), hair=C("2a1c14"), shirt=C("f0f0f0"), shirt2=C("c83030"), pants=C("2c3a6a"), boot=C("2a1a10"), hat=C("c83030"), hat2=C("8a1c20"), gun=C("c8ccd8"), wood=C("6a4a2a")),
    "captain": dict(skin=C("e0a070"), hair=C("1a1a1a"), shirt=C("a8202a"), shirt2=C("781820"), pants=C("2a2a3a"), boot=C("1a1010"), hat=C("1a1a22"), hat2=C("e8d070"), gun=C("d8dce8"), wood=C("6a4a2a")),
}

def humanoid(kind, pose, frame=0):
    """32x32 art, facing right, feet on y=31."""
    P = PAL[kind]
    a = Art(32, 32)
    short = kind in ("dwarf", "goblin")
    top = 10 if short else 6          # top of head
    if pose == "crouch": top += 7
    if pose == "dead":
        # lying on the ground
        a.r(6, 26, 20, 29, P["shirt"]); a.r(20, 27, 26, 29, P["pants"]); a.r(26, 27, 28, 29, P["boot"])
        a.r(1, 25, 6, 30, P["skin"])
        if kind == "dwarf": a.r(4, 28, 9, 31, P["hair"])
        if kind in ("bandit", "gunner"): a.r(1, 28, 6, 30, P["hat"])
        if kind == "pirate": a.r(1, 24, 6, 25, P["hat"])
        if frame: a.r(8, 30, 30, 31, C("5a2018"))
        return a.outline().im
    hx = 12 if not short else 11
    # legs
    legy0 = top + (14 if short else 17)
    if pose == "crouch":
        a.r(11, 26, 21, 29, P["pants"]); a.r(10, 30, 14, 31, P["boot"]); a.r(18, 30, 23, 31, P["boot"])
    elif pose == "jump":
        a.r(12, legy0, 15, 26, P["pants"]); a.r(17, legy0, 20, 24, P["pants"])
        a.r(11, 27, 15, 28, P["boot"]); a.r(18, 25, 22, 26, P["boot"])
    elif pose == "run":
        off = [(-3, 2), (0, 0), (3, -2), (0, 0)][frame % 4]
        a.r(13 + off[0], legy0, 15 + off[0], 29, P["pants"]); a.r(17 + off[1], legy0, 19 + off[1], 29, P["pants"])
        a.r(12 + off[0], 30, 16 + off[0], 31, P["boot"]); a.r(17 + off[1], 30, 21 + off[1], 31, P["boot"])
    else:
        a.r(13, legy0, 15, 29, P["pants"]); a.r(17, legy0, 19, 29, P["pants"])
        a.r(12, 30, 16, 31, P["boot"]); a.r(17, 30, 21, 31, P["boot"])
    # body
    by0 = top + 8
    by1 = legy0 - 1 if pose != "crouch" else 26
    wide = 2 if short else 0
    if kind == "pirate":
        for y in range(by0, by1 + 1):
            a.r(12 - wide, y, 20 + wide, y, P["shirt"] if (y - by0) % 2 == 0 else P["shirt2"])
    else:
        a.r(12 - wide, by0, 20 + wide, by1, P["shirt"]); a.r(12 - wide, by1 - 1, 20 + wide, by1, P["shirt2"])
    if kind == "captain":
        a.r(10, by0 + 1, 12, by1 + 3, P["shirt"]); a.r(20, by0 + 1, 22, by1 + 3, P["shirt"])  # coat tails
        a.r(15, by0, 17, by1, C("f0e0b0"))
    # head
    a.r(hx + 1, top + 1, hx + 7, top + 7, P["skin"])
    a.p(hx + 6, top + 3, K)
    if kind == "dwarf":
        a.r(hx, top - 1, hx + 8, top + 2, P["hat"]); a.r(hx + 3, top - 2, hx + 5, top - 2, P["hat2"])   # helmet
        a.r(hx + 2, top + 5, hx + 8, top + 10, P["hair"]); a.r(hx + 3, top + 11, hx + 7, top + 12, P["hair"])  # beard
        a.p(hx + 7, top + 4, P["hair"])
    elif kind in ("bandit", "gunner"):
        a.r(hx + 1, top, hx + 7, top + 1, P["hat"]); a.r(hx + 1, top + 5, hx + 7, top + 7, P["hat"])   # bandana mask
        a.p(hx, top + 1, P["hat2"]); a.p(hx - 1, top + 2, P["hat2"])
    elif kind == "goblin":
        a.r(hx - 1, top + 2, hx, top + 3, P["skin"]); a.r(hx - 2, top + 1, hx - 1, top + 2, P["skin"])  # ear
        a.r(hx + 1, top - 1, hx + 7, top + 1, P["hat"]); a.r(hx + 2, top + 1, hx + 6, top + 1, P["hat2"])  # goggles strap
        a.p(hx + 6, top + 3, C("ffe060"))
        a.r(hx + 7, top + 4, hx + 8, top + 5, P["skin"])  # nose
    elif kind == "pirate":
        a.r(hx + 1, top, hx + 7, top + 1, P["hat"]); a.p(hx, top + 2, P["hat2"]); a.p(hx - 1, top + 3, P["hat2"])
        a.r(hx + 3, top + 6, hx + 7, top + 7, P["hair"])
    elif kind == "captain":
        a.r(hx - 2, top - 1, hx + 10, top + 1, P["hat"]); a.r(hx + 1, top - 4, hx + 7, top - 1, P["hat"])
        a.r(hx + 3, top - 3, hx + 5, top - 2, P["hat2"])  # skull badge
        a.r(hx + 3, top + 6, hx + 8, top + 7, P["hair"]); a.r(hx + 7, top + 8, hx + 8, top + 9, P["hair"])  # beard
    # arms + weapon
    ay = by0 + 2
    if kind == "dwarf":
        if pose == "up":
            a.r(17, top - 12 if top > 12 else 0, 18, ay + 2, P["gun"]); a.r(16, ay - 2, 19, ay + 3, P["wood"]); a.r(17, ay, 19, ay + 1, P["skin"])
        elif pose == "down":
            a.r(16, ay, 17, 31, P["gun"]); a.r(15, ay - 1, 18, ay + 3, P["wood"]); a.r(15, ay + 1, 18, ay + 2, P["skin"])
        else:
            a.r(14, ay, 22, ay + 2, P["wood"]); a.r(22, ay, 30, ay + 1, P["gun"]); a.p(31, ay, P["gun"])
            a.r(16, ay + 1, 17, ay + 3, P["skin"]); a.r(21, ay + 1, 22, ay + 2, P["skin"])
    elif kind == "bandit" or kind == "pirate" or kind == "captain":
        if pose == "attack":
            ext = 7 if frame else 3
            a.r(18, ay, 21 + ext - 3, ay + 1, P["skin"])
            blade = 6 if kind == "bandit" else 9
            a.r(21 + ext - 3, ay - 1, 21 + ext - 3 + blade, ay, P["gun"])
        else:
            a.r(19, ay + 1, 20, ay + 5, P["skin"]); a.r(20, ay + 4, 22, ay + 5, P["gun"])
    elif kind == "gunner":
        a.r(15, ay, 24, ay + 2, P["wood"]); a.r(24, ay - 1, 29, ay + 2, P["gun"])
        a.r(17, ay + 1, 18, ay + 3, P["skin"])
        if pose == "attack": a.r(30, ay - 2, 31, ay + 3, C("ffd040"))
    elif kind == "goblin":
        if pose == "attack":
            a.r(17, ay - 6, 18, ay, P["skin"]); a.r(16, ay - 9, 19, ay - 6, P["gun"]); a.p(19, ay - 10, C("ff6020"))
        else:
            a.r(19, ay + 1, 20, ay + 4, P["skin"]); a.r(20, ay + 3, 23, ay + 6, P["gun"])
    return a.outline().im

def roll(frame):
    """The dwarf curled into a ball, turning a quarter each frame."""
    P = PAL["dwarf"]
    a = Art(32, 32)
    cx, cy, r = 16, 23, 8
    a.d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=P["shirt"])
    base = frame * math.pi / 2
    def blob(ang, dist, size, col):
        x, y = cx + math.cos(ang) * dist, cy + math.sin(ang) * dist
        a.d.ellipse((x - size, y - size, x + size, y + size), fill=col)
    blob(base, 6, 3.5, P["hat"])                    # helmet
    blob(base + 0.9, 5, 3, P["skin"])               # face
    blob(base + 1.6, 6, 3.2, P["hair"])             # beard
    blob(base + math.pi, 6, 3, P["boot"])           # boots
    blob(base + math.pi + 0.7, 6, 2.5, P["pants"])
    return a.outline().im

# ---------------------------------------------------------------- effects
def effect(name, frame=0):
    a = Art(32, 32)
    if name == "bullet":
        a.r(12, 15, 19, 16, C("ffe060")); a.r(18, 15, 19, 16, C("fffff0"))
    elif name == "ebullet":
        a.r(13, 13, 18, 18, C("ff7a30")); a.r(14, 14, 16, 16, C("ffd080"))
    elif name == "bomb":
        a.r(12, 14, 19, 21, C("2a2a32")); a.r(11, 15, 20, 20, C("2a2a32")); a.r(13, 15, 14, 16, C("6a6a78"))
        a.r(16, 11, 17, 13, C("8a5a2c")); a.p(17, 10, C("ffd040") if frame else C("ff6020"))
    elif name == "grenade":
        a.r(13, 13, 18, 19, C("4a6a3a")); a.r(14, 12, 17, 12, C("2a2a2a")); a.r(17, 11, 19, 11, C("b8bcc8")); a.p(14, 14, C("7a9a5a"))
    elif name == "rocket":
        a.r(10, 14, 21, 17, C("c8ccd8")); a.r(20, 15, 23, 16, C("c83030")); a.r(8, 13, 10, 18, C("6a6a78"))
        a.r(5, 15, 7, 16, C("ffd040") if frame else C("ff7a30"))
    elif name == "cannonball":
        a.r(11, 11, 20, 20, C("2a2a32")); a.r(10, 13, 21, 18, C("2a2a32")); a.r(13, 10, 18, 21, C("2a2a32")); a.r(13, 12, 15, 14, C("6a6a78"))
    elif name == "flash":
        a.r(8, 13, 23, 18, C("ffd040")); a.r(12, 10, 19, 21, C("ffd040")); a.r(11, 14, 20, 17, C("fffff0"))
        return a.im
    elif name == "boom":
        r = [5, 9, 13, 15][frame]
        cols = [C("fffff0"), C("ffd040"), C("ff7a30"), C("8a8a8a")]
        for i, rr in enumerate((r, r - 3, r - 6)):
            if rr <= 0: continue
            a.d.ellipse((16 - rr, 16 - rr, 16 + rr, 16 + rr), fill=cols[min(3, i + (frame // 2))])
        if frame == 3:
            for i in range(6):
                ang = i * math.pi / 3
                a.r(int(16 + math.cos(ang) * 12) - 1, int(16 + math.sin(ang) * 12) - 1, int(16 + math.cos(ang) * 12) + 1, int(16 + math.sin(ang) * 12) + 1, C("6a6a6a"))
        return a.im
    elif name in ("crateH", "crateS", "crateG"):
        a.r(6, 14, 25, 31, C("a8743a")); a.r(6, 14, 25, 15, C("c8945a")); a.r(6, 22, 25, 22, C("7a5028"))
        letter = {"crateH": "H", "crateS": "S", "crateG": "G"}[name]
        glyph = {"H": ["101", "101", "111", "101", "101"], "S": ["111", "100", "111", "001", "111"], "G": ["111", "100", "101", "101", "111"]}[letter]
        col = {"H": C("ffd040"), "S": C("60c0ff"), "G": C("70e070")}[letter]
        for j, row in enumerate(glyph):
            for i, b in enumerate(row):
                if b == "1": a.r(13 + i * 2, 17 + j * 2, 14 + i * 2, 18 + j * 2, col)
    elif name == "cannon":
        a.r(4, 24, 24, 29, C("6a4a2a")); a.r(6, 28, 10, 31, C("3a2a1a")); a.r(18, 28, 22, 31, C("3a2a1a"))
        a.r(2, 16, 22, 23, C("3a3a44")); a.r(0, 17, 3, 22, C("2a2a32")); a.r(20, 15, 23, 24, C("4a4a54"))
    return a.outline().im

# ---------------------------------------------------------------- bosses (64x64 art)
def boss(name, frame=0):
    a = Art(64, 64)
    if name == "golem":
        body, body2, rust, eye = C("a8743a"), C("7a5028"), C("5a3a1c"), C("ff4020")
        step = (frame % 2) * 3 if frame < 2 else 0
        # legs
        a.r(20, 46, 27, 61 - step, body2); a.r(36, 46, 43, 61 - (3 - step if frame < 2 else 0), body2)
        a.r(18, 60 - step, 29, 63 - step, rust); a.r(34, 60 - (3 - step if frame < 2 else 0), 45, 63 - (3 - step if frame < 2 else 0), rust)
        # body (barrel of riveted plates)
        a.r(14, 20, 49, 47, body); a.r(14, 30, 49, 31, body2); a.r(14, 40, 49, 41, body2)
        for x in range(17, 48, 6): a.p(x, 23, rust); a.p(x, 34, rust); a.p(x, 44, rust)
        # head
        a.r(22, 6, 41, 20, body); a.r(25, 11, 29, 14, eye); a.r(34, 11, 38, 14, eye); a.r(26, 17, 37, 18, rust)
        a.r(30, 2, 33, 6, body2)
        # left arm
        a.r(8, 22, 14, 40, body2)
        # scythe arm
        if frame == 2:      # raised
            a.r(48, 8, 54, 24, body2); a.r(51, 0, 53, 9, C("6a6a72")); a.r(36, 0, 53, 3, C("c8ccd8"))
        elif frame == 3:    # strike
            a.r(48, 24, 62, 30, body2); a.r(58, 26, 61, 40, C("6a6a72")); a.r(52, 40, 63, 44, C("c8ccd8")); a.r(46, 44, 63, 46, C("c8ccd8"))
        else:
            a.r(48, 22, 54, 40, body2); a.r(51, 38, 53, 56, C("6a6a72")); a.r(53, 54, 63, 57, C("c8ccd8"))
    elif name == "shredder":
        metal, metal2, dark = C("8a9aa8"), C("5a6a78"), C("2a2a32")
        step = (frame % 2) * 3
        # legs
        a.r(18, 40, 23, 60 - step, metal2); a.r(40, 40, 45, 60 - (3 - step), metal2)
        a.r(14, 58 - step, 27, 63 - step, dark); a.r(36, 58 - (3 - step), 49, 63 - (3 - step), dark)
        # body / cockpit
        a.r(12, 18, 51, 42, metal); a.r(12, 38, 51, 42, metal2)
        a.r(20, 6, 43, 20, metal2); a.r(23, 8, 40, 18, C("80c8e8"))
        # goblin pilot
        a.r(27, 10, 34, 17, C("6cc048")); a.p(32, 12, K); a.r(24, 11, 26, 12, C("6cc048"))
        a.r(26, 9, 35, 10, C("d8a030"))
        for x in (16, 24, 32, 40, 47): a.p(x, 22, dark); a.p(x, 34, dark)
        a.r(4, 22, 12, 28, metal2); a.r(0, 20, 6, 30, dark)   # rocket pod (left/back)
        # saw arm
        a.r(51, 26, 56, 32, metal2)
        cx, cy, rr = 58, 30 if frame < 2 else 36, 6
        a.d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=C("c8ccd8"))
        teeth = [(0, -7), (5, -5), (7, 0), (5, 5), (0, 7), (-5, 5), (-7, 0), (-5, -5)]
        for i, (dx, dy) in enumerate(teeth):
            if (i + frame) % 2 == 0: a.p(cx + dx, cy + dy, C("f0f0f0"))
        a.r(cx - 1, cy - 1, cx + 1, cy + 1, dark)
    elif name == "captain":
        small = humanoid("captain", ["idle", "run", "run", "attack"][frame], [0, 0, 2, 1][frame])
        big = small.resize((64, 64), Image.NEAREST)
        return big
    return a.outline().im

# ---------------------------------------------------------------- backgrounds 512x256 and ground 64x64
def background(stage):
    im = Image.new("RGBA", (512, 256), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    rnd = random.Random(stage)
    if stage == 1:     # Westfall dusk
        for y in range(256):
            t = y / 256
            col = (int(250 - 90 * t), int(170 - 90 * t), int(110 - 40 * t), 255) if y < 180 else (90, 70, 60, 255)
            d.line((0, y, 512, y), fill=col)
        d.ellipse((380, 60, 430, 110), fill=C("ffe8a0"))
        for x in range(0, 512, 4):  # far hills
            h = 150 + int(14 * math.sin(x / 40) + 8 * math.sin(x / 17))
            d.line((x, h, x, 256), fill=C("8a6a5a")); d.line((x + 1, h, x + 1, 256), fill=C("8a6a5a"))
            d.line((x + 2, h, x + 2, 256), fill=C("8a6a5a")); d.line((x + 3, h, x + 3, 256), fill=C("8a6a5a"))
        for x in range(0, 512, 4):
            h = 190 + int(10 * math.sin(x / 30 + 1))
            d.rectangle((x, h, x + 3, 256), fill=C("6e8a3a"))
        # windmill
        d.rectangle((90, 110, 112, 200), fill=C("6a4a3a")); d.polygon([(86, 112), (101, 92), (116, 112)], fill=C("8a3a2a"))
        for ang in (0.4, 2.0, 3.55, 5.1):
            ex, ey = 101 + math.cos(ang) * 42, 104 + math.sin(ang) * 42
            d.line((101, 104, ex, ey), fill=C("d8c8a0"), width=5)
        # fences
        for x in range(0, 512, 32):
            d.rectangle((x + 4, 214, x + 6, 236), fill=C("7a5a3a"))
        d.rectangle((0, 218, 512, 219), fill=C("7a5a3a")); d.rectangle((0, 228, 512, 229), fill=C("7a5a3a"))
        # crops
        for x in range(0, 512, 8):
            d.rectangle((x, 240, x + 3, 256), fill=C("c8a040"))
    elif stage == 2:   # mine
        d.rectangle((0, 0, 512, 256), fill=C("2a2228"))
        for _ in range(260):
            x, y = rnd.randrange(512), rnd.randrange(256); s = rnd.choice([2, 4, 6])
            d.rectangle((x, y, x + s, y + s // 2), fill=rnd.choice([C("3a3038"), C("221a20"), C("443a40")]))
        for x in range(0, 512, 128):
            d.rectangle((x + 20, 40, x + 30, 256), fill=C("6a4a2a")); d.rectangle((x + 98, 40, x + 108, 256), fill=C("6a4a2a"))
            d.rectangle((x + 14, 36, x + 114, 48), fill=C("7a5a32"))
            d.rectangle((x + 60, 50, x + 66, 60), fill=C("3a3a3a")); d.rectangle((x + 58, 60, x + 68, 74), fill=C("ffc040"))
            d.rectangle((x + 60, 62, x + 66, 72), fill=C("fff0a0"))
        for x in range(0, 512, 16):  # ore glints
            if rnd.random() < 0.3:
                y = rnd.randrange(80, 230); d.rectangle((x, y, x + 2, y + 2), fill=rnd.choice([C("d8b040"), C("80c0e0")]))
    else:              # ship deck at night
        for y in range(256):
            t = y / 256
            d.line((0, y, 512, y), fill=(int(20 + 30 * t), int(24 + 30 * t), int(60 + 50 * t), 255))
        d.ellipse((60, 30, 100, 70), fill=C("f0f0d8"))
        for _ in range(60):
            d.point((rnd.randrange(512), rnd.randrange(150)), fill=C("c8c8f0"))
        d.rectangle((0, 170, 512, 256), fill=C("1c2a50"))
        for y in range(176, 256, 10):
            for x in range(rnd.randrange(0, 30), 512, 40):
                d.rectangle((x, y, x + 12, y + 1), fill=C("3a5090"))
        # masts and sails
        for mx in (120, 360):
            d.rectangle((mx, 10, mx + 8, 210), fill=C("5a3a22"))
            d.rectangle((mx - 70, 30, mx + 78, 32), fill=C("5a3a22")); d.rectangle((mx - 60, 100, mx + 68, 102), fill=C("5a3a22"))
            d.polygon([(mx - 64, 34), (mx + 72, 34), (mx + 62, 96), (mx - 54, 96)], fill=C("d8ccb0"))
            d.polygon([(mx - 54, 104), (mx + 62, 104), (mx + 52, 150), (mx - 44, 150)], fill=C("c8bca0"))
        # railing
        d.rectangle((0, 214, 512, 218), fill=C("6a4a2a"))
        for x in range(0, 512, 24): d.rectangle((x, 218, x + 4, 256), fill=C("6a4a2a"))
    return im

def ground(stage):
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 255))
    d = ImageDraw.Draw(im)
    rnd = random.Random(10 + stage)
    if stage == 1:
        d.rectangle((0, 0, 64, 64), fill=C("6a4a30"))
        for _ in range(40):
            x, y = rnd.randrange(64), rnd.randrange(10, 64); d.rectangle((x, y, x + 2, y + 1), fill=rnd.choice([C("5a3a22"), C("7a5a3a")]))
        d.rectangle((0, 0, 64, 6), fill=C("7aa040"));
        for x in range(0, 64, 4): d.rectangle((x, 6, x + 1, 8 + (x * 7) % 4), fill=C("6a9030"))
    elif stage == 2:
        d.rectangle((0, 0, 64, 64), fill=C("4a4048"))
        for _ in range(50):
            x, y = rnd.randrange(64), rnd.randrange(64); d.rectangle((x, y, x + 3, y + 2), fill=rnd.choice([C("3a3038"), C("5a5058")]))
        d.rectangle((0, 0, 64, 3), fill=C("6a6068"))
        d.rectangle((0, 8, 64, 10), fill=C("8a8a96")); d.rectangle((0, 18, 64, 20), fill=C("8a8a96"))   # rails
        for x in range(4, 64, 16): d.rectangle((x, 6, x + 6, 22), fill=C("6a4a2a"))
        d.rectangle((0, 8, 64, 10), fill=C("9a9aa6")); d.rectangle((0, 18, 64, 20), fill=C("9a9aa6"))
    else:
        d.rectangle((0, 0, 64, 64), fill=C("8a5a30"))
        for y in range(0, 64, 8):
            d.rectangle((0, y, 64, y), fill=C("5a3a1c"))
        for y in range(0, 64, 8):
            x = (y * 5) % 64; d.rectangle((x, y, x, y + 8), fill=C("5a3a1c"))
        d.rectangle((0, 0, 64, 2), fill=C("a87440"))
    return im

def platform_tex():
    im = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 63, 11), fill=C("8a5a30")); d.rectangle((0, 0, 63, 2), fill=C("b07a44")); d.rectangle((0, 11, 63, 11), fill=C("4a2e16"))
    for x in (2, 30, 58): d.rectangle((x, 3, x + 3, 15), fill=C("6a4220"))
    return im

# ---------------------------------------------------------------- assemble sheets
def scale2(im):
    return im.resize((im.width * 2, im.height * 2), Image.NEAREST)

frames = {}   # name -> (sheet, col, row)
def build_sheet(entries, cell, cols, fname):
    rows = (len(entries) + cols - 1) // cols
    size = 1
    while size < max(cols, rows) * cell: size *= 2
    sheet = Image.new("RGBA", (size, size), T)
    for i, (name, img) in enumerate(entries):
        c, r = i % cols, i // cols
        sheet.paste(img, (c * cell, r * cell))
        frames[name] = (fname, c * cell, r * cell, cell, size)
    sheet.save(os.path.join(OUT, fname + ".tga"))
    return sheet

chars = []
for kind, poses in [("dwarf", [("idle", 0), ("run", 0), ("run", 1), ("run", 2), ("run", 3), ("jump", 0), ("crouch", 0), ("up", 0), ("down", 0), ("dead", 0), ("dead", 1)]),
                    ("bandit", [("idle", 0), ("run", 0), ("run", 1), ("run", 2), ("run", 3), ("attack", 0), ("attack", 1), ("dead", 1)]),
                    ("gunner", [("idle", 0), ("attack", 0), ("dead", 1)]),
                    ("goblin", [("idle", 0), ("run", 0), ("run", 2), ("attack", 0), ("dead", 1)]),
                    ("pirate", [("idle", 0), ("run", 0), ("run", 1), ("run", 2), ("run", 3), ("attack", 0), ("attack", 1), ("dead", 1)])]:
    for pose, f in poses:
        chars.append((f"{kind}_{pose}{f}", scale2(humanoid(kind, pose, f))))
for f in range(4):
    chars.append((f"dwarf_roll{f}", scale2(roll(f))))
for name, n in [("bullet", 1), ("ebullet", 1), ("bomb", 2), ("grenade", 1), ("rocket", 2), ("cannonball", 1), ("flash", 1), ("boom", 4),
                ("crateH", 1), ("crateS", 1), ("crateG", 1), ("cannon", 1)]:
    for f in range(n):
        chars.append((f"{name}{f}", scale2(effect(name, f))))
build_sheet(chars, 64, 8, "Sprites")

bosses = []
for name in ("golem", "shredder", "captain"):
    for f in range(4):
        bosses.append((f"{name}{f}", scale2(boss(name, f))))
build_sheet(bosses, 128, 4, "Bosses")

for s in (1, 2, 3):
    background(s).convert("RGB").save(os.path.join(OUT, f"Stage{s}.tga"))
    scale = ground(s)
    scale.convert("RGB").save(os.path.join(OUT, f"Ground{s}.tga"))
platform_tex().save(os.path.join(OUT, "Platform.tga"))

# Lua table with every frame's texture coordinates
lines = ["-- Generated by art.py: sprite frames (file, left, right, top, bottom in texture coords, size in px)",
         "local _, ns = ...", "ns.RG_FRAMES = {"]
for name, (f, x, y, cell, size) in frames.items():
    lines.append(f'\t{name} = {{ "{f}", {x / size:.6f}, {(x + cell) / size:.6f}, {y / size:.6f}, {(y + cell) / size:.6f}, {cell} }},')
lines.append("}")
open("/home/claude/flyinggamesforever/RiflemanFrames.lua", "w").write("\n".join(lines) + "\n")

# preview
prev = Image.new("RGBA", (64 * 12, 64 * 8 + 128 * 3), (30, 30, 40, 255))
for i, (n, img) in enumerate(chars):
    prev.alpha_composite(img, ((i % 12) * 64, (i // 12) * 64))
for i, (n, img) in enumerate(bosses):
    prev.alpha_composite(img, ((i % 6) * 128, 64 * 6 + (i // 6) * 128))
prev.save("/home/claude/rg/preview.png")
print(len(chars), "sprite frames,", len(bosses), "boss frames")
