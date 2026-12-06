"""Pixel art for Gnomeregan (platformer): one 256x256 sheet of 16px cells,
backgrounds, and GnomeFrames.lua with every frame's texture coordinates."""
from PIL import Image, ImageDraw
import math, random, os

OUT = "/home/claude/flyinggamesforever/Media/Gnome"
os.makedirs(OUT, exist_ok=True)

def C(h):
    h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

PAL = {
    ".": (0, 0, 0, 0), "k": C("141018"),
    # gnome
    "h": C("ff5ab4"), "H": C("c83a8a"),          # hair
    "s": C("f6c8a0"), "S": C("d89a78"),          # skin
    "g": C("3a3a48"), "l": C("8ae8ff"),          # goggles, lens
    "b": C("3a78e0"), "B": C("2a54a8"),          # overalls
    "w": C("f0f0f0"), "r": C("e03a3a"),          # shirt white / red (ray suit)
    "o": C("6a4022"),                            # boots
    # enemies
    "t": C("8a7a6a"), "T": C("5a4a3a"), "e": C("ffd040"),   # trogg
    "m": C("9aa8b8"), "M": C("5a6878"), "R": C("ff4030"),   # robot metal, red eye
    "z": C("7ae050"), "Z": C("4aa030"), "q": C("c8ff98"),   # ooze
    "y": C("ffd040"), "Y": C("c89a20"),                     # coin / gold
    "n": C("e8a040"),                                        # bronze
}

def grid(rows, pal=PAL):
    h, w = len(rows), len(rows[0])
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        assert len(row) == w, (row, w)
        for x, ch in enumerate(row):
            if ch != ".": im.putpixel((x, y), pal[ch])
    return im

def outline(im):
    src = im.copy(); px = src.load(); o = im.load(); w, h = src.size
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    a, b = x + dx, y + dy
                    if 0 <= a < w and 0 <= b < h and px[a, b][3] and px[a, b] != PAL["k"]:
                        o[x, y] = PAL["k"]; break
    return im

# ---------------------------------------------------------------- gnome, small (16x16)
SMALL_TOP = [
    "....h.h.h.......",
    "...hhhhhhh......",
    "..hhhhhhhhH.....",
    "..hHssssssH.....",
    "..ggggglgl......",
    "...sssssss......",
    "...ssSssss......",
    "....sssss.......",
    "...wbbbbbw......",
    "..swbbbbbws.....",
    "...wBbbbBw......",
    "....bbbbb.......",
]
SMALL_LEGS = {
    "idle": ["....bb.bb.......", "....bb.bb.......", "...ooo.ooo......", "................"],
    "run1": ["...bb...bb......", "..bb.....bb.....", ".ooo.....ooo....", "................"],
    "run2": ["....bb.bb.......", "....bbbb........", "....ooooo.......", "................"],
    "run3": [".....bbb........", "....bb.bb.......", "...ooo.ooo......", "................"],
    "jump": ["...bb....bb.....", "..ooo....bb.....", ".........ooo....", "................"],
}
def small(name, ray=False):
    top = SMALL_TOP[:]
    if name == "jump":   # arm up
        top = top[:8] + ["...wbbbbbws.....", "...wbbbbbw.s....", "...wBbbbBw......", "....bbbbb......."]
    rows = top + SMALL_LEGS[name]
    rows = [r[:16].ljust(16, ".") for r in rows][:16]
    while len(rows) < 16: rows.append("." * 16)
    im = grid(rows, ray_pal() if ray else PAL)
    return outline(im)

def ray_pal():
    p = dict(PAL); p["b"] = C("f0f0f0"); p["B"] = C("c8c8d0"); p["w"] = C("e03a3a"); return p

def dead_small():
    rows = [
        "................", "....h.h.h.......", "...hhhhhhh......", "..hhhhhhhhH.....",
        "..hHssssssH.....", "..ggggglgl......", "...sskssks......", "...ssssss.......",
        "....skkks.......", "..swbbbbbws.....", ".s.wbbbbbw.s....", "...wBbbbBw......",
        "....bbbbb.......", "....bb.bb.......", "...ooo.ooo......", "................"]
    return outline(grid(rows))

# ---------------------------------------------------------------- gnome, big (16x32): small scaled up in the body
BIG_TOP = [
    "...h..h..h......",
    "...hh.hh.hh.....",
    "..hhhhhhhhhh....",
    "..hhhhhhhhhhH...",
    "..hHHssssssHH...",
    "..hssssssssH....",
    "..ggggggglgl....",
    "..gggggggllg....",
    "...ssssssssS....",
    "...sssSsssss....",
    "...ssssssss.....",
    "....ssssss......",
    "...wwbbbbbww....",
    "..wwbbbbbbbww...",
    ".swwbbbbbbbwws..",
    ".ssw.bbbbb.wss..",
    "..sw.bbybb.ws...",
    "...w.bbbbb.w....",
    "....bbbbbbb.....",
    "....bBbbbBb.....",
    "....bbbbbbb.....",
    "....bbbbbbb.....",
]
BIG_LEGS = {
    "idle": ["....bbb.bbb.....", "....bbb.bbb.....", "....bbb.bbb.....", "....bbb.bbb.....", "....bbb.bbb.....",
             "....bbb.bbb.....", "...oooo.oooo....", "...oooo.oooo....", "................", "................"],
    "run1": ["...bbb...bbb....", "..bbb.....bbb...", "..bbb.....bbb...", ".bbb.......bbb..", ".bbb.......bbb..",
             ".bbb.......bbb..", "oooo.......oooo.", "oooo.......oooo.", "................", "................"],
    "run2": ["....bbbbbbb.....", "....bbb.bbb.....", "....bbbbbb......", ".....bbbbb......", ".....bbbb.......",
             ".....bbbb.......", "....ooooo.......", "....ooooo.......", "................", "................"],
    "run3": [".....bbbbb......", "....bbb.bbb.....", "...bbb...bbb....", "...bbb...bbb....", "...bbb...bbb....",
             "...bbb...bbb....", "..oooo...oooo...", "..oooo...oooo...", "................", "................"],
    "jump": ["...bbb....bbb...", "..bbb.....bbb...", ".bbb......bbb...", "oooo......bbb...", "oooo......bbb...",
             "..........oooo..", "..........oooo..", "................", "................", "................"],
}
def big(name, ray=False):
    top = BIG_TOP[:]
    if name == "jump":
        top = top[:12] + ["...wwbbbbbwws...", "..wwbbbbbbbwss..", "..wwbbbbbbbww...", "...w.bbbbb.w....",
                          "...w.bbybb.w....", "...w.bbbbb.w....", "....bbbbbbb.....", "....bBbbbBb.....",
                          "....bbbbbbb.....", "....bbbbbbb....."]
    rows = top + BIG_LEGS[name]
    rows = [r.ljust(16, ".")[:16] for r in rows][:32]
    while len(rows) < 32: rows.append("." * 16)
    return outline(grid(rows, ray_pal() if ray else PAL))

# ---------------------------------------------------------------- enemies (16x16)
TROGG = {
    "1": ["................", "................", "....TTTTTT......", "...TttttttT.....", "..TtteettetT....", "..TttttttttT....",
          "..TtkkkkkktT....", "..Tttkttkt.T....", "...TttttttT.....", "..tTTttttTTt....", ".tt.TttttT.tt...", ".t..TttttT..t...",
          "....TttttT......", "...TT....TT.....", "..TTT....TTT....", "................"],
    "2": ["................", "................", "....TTTTTT......", "...TttttttT.....", "..TtteettetT....", "..TttttttttT....",
          "..TtkkkkkktT....", "..Tttkttkt.T....", "...TttttttT.....", "..tTTttttTTt....", ".tt.TttttT.tt...", ".t..TttttT..t...",
          "....TttttT......", "....TT..TT......", "....TTT.TTT.....", "................"],
    "flat": ["................"] * 11 + ["...TTTTTTTTT....", "..TtteettettT...", "..TtttttttttT...", "..TTTTTTTTTTT...", "................"],
}
ROBOT = {
    "1": ["................", ".....MMMM.......", "....MmmmmM......", "...MmRmmRmM.....", "...MmmmmmmM.....", "...MMmkkmMM.....",
          "..MmmmmmmmmM....", ".MmMmmmmmmMmM...", ".Mm.MmmmmM.mM...", "....MMMMMM......", "....M....M......", "...MM....MM.....",
          "..MMM....MMM....", "................", "................", "................"],
    "2": ["................", ".....MMMM.......", "....MmmmmM......", "...MmRmmRmM.....", "...MmmmmmmM.....", "...MMmkkmMM.....",
          "..MmmmmmmmmM....", ".MmMmmmmmmMmM...", ".Mm.MmmmmM.mM...", "....MMMMMM......", ".....M..M.......", "....MM..MM......",
          "....MMM.MMM.....", "................", "................", "................"],
    "shell": ["................"] * 6 + ["....MMMMMM......", "...MmmmmmmM.....", "..MmmMmmMmmM....", "..MmMRmmRMmM....", "..MmmMmmMmmM....",
              "...MmmmmmmM.....", "....MMMMMM......", "................", "................", "................"],
}
OOZE = {
    "1": ["................"] * 6 + ["......zzzz......", "....zzqqzzzz....", "...zzqzzzzzzz...", "..zzzkzzzkzzzz..", "..zzzzzzzzzzzZ..",
         ".zzzzzzzzzzzzZZ.", ".ZzzzzzzzzzzzzZ.", "..ZZZZZZZZZZZZ..", "................", "................"],
    "2": ["................"] * 3 + ["......zz........", ".....zqzz.......", "....zqzzzz......", "....zzzzzzz.....", "...zzkzzkzzz....",
         "...zzzzzzzzz....", "...zzzzzzzzZ....", "....zzzzzzZ.....", "....ZzzzzZZ.....", ".....ZZZZZ......", "................", "................", "................"],
    "flat": ["................"] * 12 + ["..zzzzzzzzzzzz..", ".ZzzqzzzzzzzzzZ.", "..ZZZZZZZZZZZZ..", "................"],
}
DRONE = {
    "1": ["................", ".MMMM......MMMM.", "..MM........MM..", "....MMMMMMMM....", "...MmmmmmmmmM...", "..MmmmRRmmmmmM..",
          "..MmmmRRmmmmmM..", "...MmmmmmmmmM...", "....MMMMMMMM....", ".....M....M.....", "....M......M....", "................",
          "................", "................", "................", "................"],
    "2": ["................", "MMMMM....MMMMM..", ".....M..M.......", "....MMMMMMMM....", "...MmmmmmmmmM...", "..MmmmRRmmmmmM..",
          "..MmmmRRmmmmmM..", "...MmmmmmmmmM...", "....MMMMMMMM....", ".....M....M.....", ".....M....M.....", "................",
          "................", "................", "................", "................"],
}

# ---------------------------------------------------------------- items
GEAR = ["................", "......nn........", "..n..nnnn..n....", "...nnnnnnnn.....", "...nnnYYnnn.....", "..nnnY..Ynnn....",
        "nnnnY....Ynnnn..", "nnnnY....Ynnnn..", "..nnnY..Ynnn....", "...nnnYYnnn.....", "...nnnnnnnn.....", "..n..nnnn..n....",
        "......nn........", "................", "................", "................"]
RAYGUN = ["................", "................", ".......llll.....", "..MMMMMMmmml....", ".MmmmmmmmmmlR...", ".MmRmRmmmmml....",
          "..MMMMMmMMl.....", "......Mm........", ".....Mmm........", ".....MmM........", ".....MMM........", "................",
          "................", "................", "................", "................"]
def coin(f):
    w = [6, 4, 2, 4][f]
    a = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(a)
    d.ellipse((8 - w // 2 - 1, 2, 8 + w // 2, 13), fill=PAL["y"])
    if w > 2: d.rectangle((8 - 1, 5, 8, 10), fill=PAL["Y"])
    return outline(a)
def spark(f):
    a = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(a)
    d.ellipse((4, 4, 11, 11), fill=C("8ae8ff")); d.rectangle((6, 6, 9, 9), fill=C("ffffff"))
    if f: d.point([(3, 7), (12, 8), (7, 3), (8, 12)], fill=C("8ae8ff"))
    return a
def debris():
    a = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(a)
    d.rectangle((4, 4, 11, 9), fill=C("b06a3a")); d.rectangle((4, 4, 11, 5), fill=C("d08a5a"))
    return outline(a)

# ---------------------------------------------------------------- tiles (16x16)
def tile(name, f=0):
    a = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(a)
    if name == "ground":
        d.rectangle((0, 0, 15, 15), fill=C("4a5266")); d.rectangle((0, 0, 15, 2), fill=C("8a96b0")); d.rectangle((0, 3, 15, 3), fill=C("2a3040"))
        for x in (2, 13): d.point((x, 6), fill=C("9aa6c0"))
        d.rectangle((0, 15, 15, 15), fill=C("3a4052"))
    elif name == "fill":
        d.rectangle((0, 0, 15, 15), fill=C("3a4052"))
        for x, y in ((3, 3), (11, 9), (6, 12)): d.point((x, y), fill=C("4a5266"))
    elif name == "girder":
        d.rectangle((0, 0, 15, 15), fill=C("c87a2a")); d.rectangle((0, 0, 15, 2), fill=C("f0a040")); d.rectangle((0, 13, 15, 15), fill=C("8a4a1a"))
        d.line((1, 12, 7, 3), fill=C("8a4a1a"), width=2); d.line((8, 3, 14, 12), fill=C("8a4a1a"), width=2)
    elif name == "brick":
        d.rectangle((0, 0, 15, 15), fill=C("8a4a2a"))
        for y in (0, 8):
            off = 0 if y == 0 else 4
            for x in range(-off, 16, 8): d.rectangle((x + 1, y + 1, x + 6, y + 6), fill=C("b06a3a")); d.rectangle((x + 1, y + 1, x + 6, y + 1), fill=C("d08a5a"))
    elif name == "qblock":
        d.rectangle((0, 0, 15, 15), fill=C("e8a020") if f == 0 else C("f0b840")); d.rectangle((0, 0, 15, 0), fill=C("fff0a0")); d.rectangle((0, 15, 15, 15), fill=C("8a5a10"))
        for x, y in ((1, 1), (14, 1), (1, 14), (14, 14)): d.point((x, y), fill=C("8a5a10"))
        q = ["..kkk.", ".kk.kk", "....kk", "...kk.", "..kk..", "......", "..kk.."]
        for j, row in enumerate(q):
            for i, ch in enumerate(row):
                if ch == "k": d.point((5 + i, 4 + j), fill=C("ffffff") if f else C("8a3a10"))
    elif name == "used":
        d.rectangle((0, 0, 15, 15), fill=C("6a5040")); d.rectangle((0, 0, 15, 0), fill=C("8a7060"))
        for x, y in ((1, 1), (14, 1), (1, 14), (14, 14)): d.point((x, y), fill=C("3a2a20"))
    elif name.startswith("pipe"):
        green, light, dark = C("3aa86a"), C("7ae0a0"), C("1a6a3a")
        if name in ("pipeTL", "pipeTR"):
            d.rectangle((0, 0, 15, 15), fill=green); d.rectangle((0, 0, 15, 1), fill=light); d.rectangle((0, 14, 15, 15), fill=dark)
            if name == "pipeTL": d.rectangle((0, 0, 1, 15), fill=dark); d.rectangle((3, 2, 5, 13), fill=light)
            else: d.rectangle((14, 0, 15, 15), fill=dark)
        else:
            x0 = 2 if name == "pipeL" else 0; x1 = 15 if name == "pipeL" else 13
            d.rectangle((x0, 0, x1, 15), fill=green)
            if name == "pipeL": d.rectangle((x0, 0, x0 + 1, 15), fill=dark); d.rectangle((x0 + 3, 0, x0 + 5, 15), fill=light)
            else: d.rectangle((x1 - 1, 0, x1, 15), fill=dark)
    elif name == "spikes":
        d.rectangle((0, 12, 15, 15), fill=C("4a5266"))
        for x in range(0, 16, 4): d.polygon([(x, 12), (x + 2, 4 - (f % 2)), (x + 3, 12)], fill=C("c8d0e0"))
        d.point((2, 5), fill=C("8ae8ff")); d.point((10, 6), fill=C("8ae8ff"))
    elif name == "sludge":
        d.rectangle((0, 3, 15, 15), fill=C("4ac83a")); d.rectangle((0, 3, 15, 4), fill=C("a8ff80"))
        for x in range(0, 16, 5): d.ellipse(((x + f * 2) % 16, 7, (x + f * 2) % 16 + 2, 9), fill=C("a8ff80"))
    elif name == "platform":
        d.rectangle((0, 0, 15, 7), fill=C("9aa8b8")); d.rectangle((0, 0, 15, 1), fill=C("d0dae8")); d.rectangle((0, 6, 15, 7), fill=C("5a6878"))
        d.point((3, 3), fill=C("5a6878")); d.point((12, 3), fill=C("5a6878"))
    elif name == "pole":
        d.rectangle((7, 0, 8, 15), fill=C("c8d0e0")); d.rectangle((6, 0, 6, 15), fill=C("8a96b0"))
    elif name == "poletop":
        d.rectangle((7, 6, 8, 15), fill=C("c8d0e0")); d.ellipse((4, 0, 11, 7), fill=C("ffd040"))
    elif name == "flag":
        d.polygon([(0, 1), (12, 5), (0, 10)], fill=C("ff5ab4")); d.point((3, 5), fill=C("ffffff"))
    elif name == "lever":   # the goal teleporter base
        d.rectangle((1, 8, 14, 15), fill=C("5a6878")); d.rectangle((3, 4, 12, 8), fill=C("8ae8ff")); d.rectangle((1, 8, 14, 9), fill=C("9aa8b8"))
    return outline(a) if name not in ("ground", "fill", "brick", "qblock", "used", "sludge", "girder") and not name.startswith("pipe") else a

# ---------------------------------------------------------------- bosses (48x48)
def boss(kind, f):
    a = Image.new("RGBA", (48, 48), (0, 0, 0, 0)); d = ImageDraw.Draw(a)
    metal, dark, glow = (C("9aa8b8"), C("5a6878"), C("ff4030")) if kind == 1 else (C("c8a040"), C("7a5a20"), C("8ae8ff"))
    step = 2 if f == 1 else 0
    d.rectangle((10, 34, 17, 45 - step), fill=dark); d.rectangle((30, 34, 37, 45 - (2 - step)), fill=dark)
    d.rectangle((7, 43 - step, 19, 47 - step), fill=C("3a4052")); d.rectangle((28, 43 - (2 - step), 40, 47 - (2 - step)), fill=C("3a4052"))
    d.rectangle((6, 14, 41, 36), fill=metal); d.rectangle((6, 32, 41, 36), fill=dark)
    for x in range(9, 41, 6): d.point((x, 17), fill=dark); d.point((x, 30), fill=dark)
    d.rectangle((14, 2, 33, 15), fill=metal); d.rectangle((17, 6, 21, 10), fill=glow); d.rectangle((26, 6, 30, 10), fill=glow)
    d.rectangle((18, 12, 29, 13), fill=dark)
    d.rectangle((22, 0, 25, 2), fill=dark)
    # arms: a cannon on the right
    d.rectangle((0, 18, 6, 30), fill=dark)
    d.rectangle((41, 20, 47, 26), fill=dark); d.rectangle((44, 18, 47, 28), fill=C("3a4052"))
    if kind == 2:  # crown of the master engineer
        for x in (14, 20, 26, 32): d.polygon([(x, 2), (x + 2, -2), (x + 4, 2)], fill=C("ffd040"))
        d.rectangle((14, 0, 37, 2), fill=C("ffd040"))
    if f == 2:  # hurt flash
        a2 = Image.new("RGBA", a.size, (0, 0, 0, 0))
        px = a.load(); p2 = a2.load()
        for y in range(48):
            for x in range(48):
                if px[x, y][3]: p2[x, y] = (255, 255, 255, 255)
        a = a2
    return outline(a)

# ---------------------------------------------------------------- background (512x256)
def background(variant):
    im = Image.new("RGB", (512, 256)); d = ImageDraw.Draw(im); rnd = random.Random(variant)
    tint = [(0, 0, 0), (10, -10, 20), (30, 10, -20)][variant]
    def c(h): r, g, b, _ = C(h); return (max(0, min(255, r + tint[0])), max(0, min(255, g + tint[1])), max(0, min(255, b + tint[2])))
    d.rectangle((0, 0, 512, 256), fill=c("1e2234"))
    for y in range(0, 256, 32):   # wall panels
        for x in range(0, 512, 64):
            d.rectangle((x + 2, y + 2, x + 61, y + 29), fill=c("262c42")); d.rectangle((x + 2, y + 2, x + 61, y + 3), fill=c("323a54"))
            for px_, py_ in ((x + 5, y + 5), (x + 58, y + 5), (x + 5, y + 26), (x + 58, y + 26)): d.point((px_, py_), fill=c("4a5470"))
    for _ in range(7):            # big gears
        cx, cy, r = rnd.randrange(512), rnd.randrange(30, 220), rnd.choice([22, 30, 40])
        for k in range(12):
            ang = k * math.pi / 6
            d.rectangle((cx + math.cos(ang) * r - 4, cy + math.sin(ang) * r - 4, cx + math.cos(ang) * r + 4, cy + math.sin(ang) * r + 4), fill=c("3a4260"))
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=c("343c58")); d.ellipse((cx - r // 3, cy - r // 3, cx + r // 3, cy + r // 3), fill=c("1e2234"))
    for x in range(0, 512, 96):   # pipes
        d.rectangle((x + 40, 0, x + 50, 256), fill=c("2e5a48")); d.rectangle((x + 41, 0, x + 43, 256), fill=c("3e7a5e"))
        for y in range(20, 256, 70): d.rectangle((x + 38, y, x + 52, y + 5), fill=c("3a4260"))
    for x in range(30, 512, 128):  # green lamps
        d.rectangle((x, 60, x + 8, 70), fill=c("3a4260")); d.ellipse((x - 2, 68, x + 10, 80), fill=(140, 255, 120))
    return im

# ---------------------------------------------------------------- assemble the sheet
SHEET = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
frames = {}
cursor = [0, 0]   # in 16px cells
def place(name, img):
    w, h = img.size[0] // 16, img.size[1] // 16
    # find a spot: simple left-to-right packing in rows of the tallest item
    x, y = cursor
    if x + w > 16: x, y = 0, y + place.rowh; place.rowh = 0
    SHEET.paste(img, (x * 16, y * 16))
    frames[name] = (x * 16, y * 16, img.size[0], img.size[1])
    place.rowh = max(place.rowh, h)
    cursor[0], cursor[1] = x + w, y
place.rowh = 1

# 16x16 things first
tiles = [("ground", 0), ("fill", 0), ("girder", 0), ("brick", 0), ("qblock", 0), ("qblock", 1), ("used", 0),
         ("pipeTL", 0), ("pipeTR", 0), ("pipeL", 0), ("pipeR", 0), ("spikes", 0), ("spikes", 1), ("sludge", 0), ("sludge", 1),
         ("platform", 0), ("pole", 0), ("poletop", 0), ("flag", 0), ("lever", 0)]
for name, f in tiles: place(f"{name}{f}", tile(name, f))
for n in ("idle", "run1", "run2", "run3", "jump"):
    place(f"small_{n}", small(n)); place(f"ray_small_{n}", small(n, True))
place("small_dead", dead_small())
for k, v in TROGG.items(): place(f"trogg_{k}", outline(grid(v)))
for k, v in ROBOT.items(): place(f"robot_{k}", outline(grid(v)))
for k, v in OOZE.items(): place(f"ooze_{k}", outline(grid(v)))
for k, v in DRONE.items(): place(f"drone_{k}", outline(grid(v)))
place("gear", outline(grid(GEAR))); place("raygun", outline(grid(RAYGUN)))
for f in range(4): place(f"coin{f}", coin(f))
place("spark0", spark(0)); place("spark1", spark(1)); place("debris", debris())
# 16x32 big gnome
cursor[0], cursor[1] = 16, cursor[1]
for n in ("idle", "run1", "run2", "run3", "jump"):
    place(f"big_{n}", big(n)); place(f"ray_big_{n}", big(n, True))
# 48x48 bosses
cursor[0] = 16
for kind in (1, 2):
    for f in range(3): place(f"boss{kind}_{f}", boss(kind, f))
SHEET.save(os.path.join(OUT, "Sheet.tga"))
for v in range(3): background(v).save(os.path.join(OUT, f"Back{v + 1}.tga"))

lines = ["-- Generated by gnome_art.py: frame = { left, right, top, bottom (texture coords), width, height }",
         "local _, ns = ...", "ns.GN_FRAMES = {"]
for name, (x, y, w, h) in frames.items():
    lines.append(f'\t["{name}"] = {{ {x / 256:.6f}, {(x + w) / 256:.6f}, {y / 256:.6f}, {(y + h) / 256:.6f}, {w}, {h} }},')
lines.append("}")
open("/home/claude/flyinggamesforever/GnomeFrames.lua", "w").write("\n".join(lines) + "\n")

prev = SHEET.resize((768, 768), Image.NEAREST)
bg = Image.new("RGBA", prev.size, (40, 40, 60, 255)); bg.alpha_composite(prev); bg.save("/home/claude/rg/gnome_sheet.png")
background(0).save("/home/claude/rg/gnome_bg.png")
print(len(frames), "frames; last row", cursor)
