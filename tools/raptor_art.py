"""Pixel art for Raptor: the Barrens at sunset, three runners (raptor, kodo,
murloc), cacti, rocks, coins. Shapes are masks ('#' body, other letters accent
colours); bodies get an automatic darker outline."""
from PIL import Image, ImageDraw
import math, os, random
OUT = "/home/claude/flyinggamesforever/Media/Raptor"
os.makedirs(OUT, exist_ok=True)

def C(h): h = h.lstrip("#"); return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)

# ------------------------------------------------------------------ runners
RAPTOR_TOP = [
"...............#######..",
"..............##e#######",
"..............########..",
"..............####.##...",
".............####.......",
"............#####.......",
"#..........######.##....",
".#........########.#....",
"..#......##########.....",
"...###############......",
"....############........",
".......#######..........",
]
LEGS = {
 "stand": [".......###..##..........", ".......##....#..........", ".......#.....#..........", ".......##....##........."],
 "run1":  [".......###..##..........", "......##.....##.........", "......#.......#.........", ".......##.....##........"],
 "run2":  [".......###..##..........", "........##..#...........", ".........#..#...........", ".........##.##.........."],
}
DUCK_TOP = [
".......................#######.",
"#.....................##e######",
".##.........##########.#####...",
"...###..##################.....",
"....#################.##.......",
"......############.............",
]
DUCK_LEGS = {
 "duck1": [".......###...##................", ".......##.....##...............", ".......#.......#...............", "........##.....##.............."],
 "duck2": [".......###...##................", "........##..##.................", ".........#..#..................", ".........##.##................."],
}

KODO_TOP = [
"........................",
"........######..........",
"......##########........",
".....############...h...",
"....##############..h....",
"...################.h....",
"..#################hh....",
".##################MeM...",
"##################MMMMh..",
".#################MMMMhh.",
"..##############..MMM....",
"..####..#####.###........",
]
KODO_TOP = [r[:24] for r in KODO_TOP]
KODO_LEGS = {
 "stand": ["..###...###...###.......", "..###...###...###.......", "..###...###...###.......", "..ooo...ooo...ooo......."],
 "run1":  ["..###....###...###......", ".###.....###....###.....", ".###....###......###....", ".ooo....ooo......ooo...."],
 "run2":  ["...###..###..###........", "....###.###.###.........", "....###..##.###.........", "....ooo..oo.ooo........."],
}
KODO_DUCK_TOP = [
"..........##########...........",
"........##############.....h...",
"#.....#################...h....",
".#######################hhMeM..",
"..######################MMMMMh.",
"...####################..MMM.hh",
]
KODO_DUCK_LEGS = {
 "duck1": ["..####..#####..####............", "..###...####...###.............", "..###...###....###.............", "..ooo...ooo....ooo............."],
 "duck2": ["...###..####.####..............", "...###...###.###...............", "....###..##.###................", "....ooo..oo.ooo................"],
}

MURLOC_TOP = [
"..............######....",
".............########...",
"............####e#####..",
"............##########..",
"...........#####mmmm##..",
"..........f#######......",
".........ff########.....",
"........fff#######.a....",
"..........#######..aa...",
"..........#######.......",
"..........######........",
"...........####.........",
]
MURLOC_LEGS = {
 "stand": ["..........##..##........", "..........##..##........", "..........#....#........", ".........oo....oo......."],
 "run1":  ["..........##..##........", ".........##....##.......", "........##......##......", "........oo.......oo....."],
 "run2":  ["..........##.##.........", "...........###..........", "...........##...........", "..........ooo..........."],
}
MURLOC_DUCK_TOP = [
"......................######...",
".....................###e####..",
".........f..........#####mmm#..",
"........fff#################...",
"........ff################.....",
"...........#############.......",
]
MURLOC_DUCK_LEGS = {
 "duck1": ["............##....##...........", "...........##......##..........", "...........#........#..........", "..........oo........oo........."],
 "duck2": ["............##..##.............", ".............####..............", ".............##................", "............ooo..............."],
}

RUNNERS = {
 "raptor": dict(top=RAPTOR_TOP, legs=LEGS, dtop=DUCK_TOP, dlegs=DUCK_LEGS,
    body=C("5aa83c"), dark=C("2c5c20"), belly=C("d8d070"), bellyRows=(7, 12), acc={"e": C("1a1a1a")}),
 "kodo": dict(top=KODO_TOP, legs=KODO_LEGS, dtop=KODO_DUCK_TOP, dlegs=KODO_DUCK_LEGS,
    body=C("9a9184"), dark=C("4e4840"), belly=C("b8b0a2"), bellyRows=(9, 12),
    acc={"h": C("f0e6c8"), "e": C("1a1a1a"), "o": C("3a332c"), "M": C("6a6258")}),
 "murloc": dict(top=MURLOC_TOP, legs=MURLOC_LEGS, dtop=MURLOC_DUCK_TOP, dlegs=MURLOC_DUCK_LEGS,
    body=C("3fae86"), dark=C("1e5c48"), belly=C("b8e0a8"), bellyRows=(6, 11),
    acc={"f": C("e0703a"), "e": C("1a1a1a"), "m": C("f4f0e0"), "a": C("3fae86"), "o": C("1e5c48")}),
}

def render(rows, p, dead=False):
    w = max(len(r) for r in rows); h = len(rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    body = lambda x, y: 0 <= y < h and 0 <= x < len(rows[y]) and rows[y][x] in "#e"
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == "#":
                edge = not (body(x - 1, y) and body(x + 1, y) and body(x, y - 1) and body(x, y + 1))
                col = p["dark"] if edge else p["body"]
                if not edge and p["bellyRows"][0] <= y <= p["bellyRows"][1] and not body(x, y + 2): col = p["belly"]
                im.putpixel((x, y), col)
            elif ch in p["acc"]:
                im.putpixel((x, y), p["acc"][ch])
            if ch == "e" and dead:
                im.putpixel((x, y), C("c02020"))
    return im

# ------------------------------------------------------------------ things
CACTUS_S = [
"..gg..",
"..gg.g",
"g.gg.g",
"g.gg.g",
"g.gggg",
"gggg..",
"..gg..",
"..gg..",
"..gg..",
"..gg..",
]
CACTUS_L = [
"...gg...",
"..gggg..",
"..gggg.g",
"g.gggg.g",
"g.gggg.g",
"g.gggg.g",
"g.gggggg",
"g.gggg..",
"gggggg..",
"..gggg..",
"..gggg..",
"..gggg..",
"..gggg..",
"..gggg..",
]
ROCK_S = ["..rrrr...", ".rrRrrrrr", "rrRrrrrrr", "rrrrrrrrr"]
ROCK_L = ["....rrrrr....", "..rrrRrrrrrr.", ".rrRRrrrrrrrr", "rrRrrrrrrrrrr", "rrrrrrrrrrrrr", "rrrrrrrrrrrrr"]
COIN = ["..yyy..", ".yYYyy.", "yYyyyyy", "yYyyyyy", "yyyyyyy", ".yyyyy.", "..yyy.."]
CLOUD = ["......wwww......", "....wwwwwwww....", "..wwwwwwwwwwwww.", ".wwwwwwwwwwwwwww", "pppppppppppppppp"]
BAT1 = ["b..........b", "bb........bb", "bbb.bkkb.bbb", ".bbbbkkbbbb.", "..bb.bb.bb..", "......b....."]
BAT2 = ["............", "....bkkb....", "..bbbkkbbb..", ".bbbbbbbbbb.", "bb...bb...bb", "b.....b....b"]
RESTART = ["..#####..", ".#.....#.", "#.......#", "#....####", "#........", "#.......#", ".#.....#.", "..#####.."]
THING_COL = {"g": (C("3e8a3a"), C("1e4a1e")), "r": (C("a8583a"), C("5a2c1a")), "R": (C("d0805a"), None),
             "y": (C("f0c030"), C("8a6010")), "Y": (C("fff0a0"), None), "w": (C("fff4ec"), None), "p": (C("f0c8c0"), None),
             "#": (C("ffffff"), None), "b": (C("4a3060"), C("24142e")), "k": (C("ff4040"), None)}

def thing(rows):
    w = max(len(r) for r in rows); h = len(rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    same = lambda x, y, ch: 0 <= y < h and 0 <= x < len(rows[y]) and rows[y][x] != "."
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == ".": continue
            col, dark = THING_COL[ch]
            if dark and not (same(x - 1, y, ch) and same(x + 1, y, ch) and same(x, y - 1, ch) and same(x, y + 1, ch)): col = dark
            im.putpixel((x, y), col)
    return im

atlas = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
rects = {}
for row, (name, p) in enumerate(RUNNERS.items()):
    x = 0
    frames = [("stand", p["top"] + p["legs"]["stand"]), ("run1", p["top"] + p["legs"]["run1"]),
              ("run2", p["top"] + p["legs"]["run2"]), ("dead", p["top"] + p["legs"]["stand"]),
              ("duck1", p["dtop"] + p["dlegs"]["duck1"]), ("duck2", p["dtop"] + p["dlegs"]["duck2"])]
    for f, rows in frames:
        im = render(rows, p, dead=(f == "dead"))
        atlas.paste(im, (x, row * 16), im)
        rects[name + "_" + f] = (x, row * 16, im.width, im.height)
        x += im.width + 1
x = 0
for name, rows in (("cactusS", CACTUS_S), ("cactusL", CACTUS_L), ("rockS", ROCK_S), ("rockL", ROCK_L),
                   ("coin", COIN), ("cloud", CLOUD), ("restart", RESTART), ("bat1", BAT1), ("bat2", BAT2)):
    im = thing(rows)
    atlas.paste(im, (x, 48), im)
    rects[name] = (x, 48, im.width, im.height)
    x += im.width + 1
atlas.save(os.path.join(OUT, "Sprites.tga"))

# ------------------------------------------------------------------ sky: 190x140 art, shown at x2
W, H = 190, 140
sky = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(sky); rnd = random.Random(5)
top, mid, low = C("5a3a7a"), C("e8743a"), C("f8d890")
for y in range(H):
    t = y / H
    a, b, u = (top, mid, t / 0.55) if t < 0.55 else (mid, low, (t - 0.55) / 0.45)
    col = tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3)) + (255,)
    d.line((0, y, W, y), fill=col)
for _ in range(25):   # a few early stars
    sx, sy = rnd.randrange(W), rnd.randrange(0, 40); sky.putpixel((sx, sy), C("f8e8ff"))
d.ellipse((128, 78, 160, 110), fill=C("fff0b8"))
for y in range(84, 110, 5): d.line((128, y, 160, y), fill=C("f8c878"))
for x0, w, h in ((-6, 46, 26), (52, 30, 18), (100, 56, 32), (168, 40, 22)):    # mesas
    d.rectangle((x0, H - h, x0 + w, H), fill=C("b86e48")); d.rectangle((x0 - 3, H - h, x0 + w + 3, H - h + 2), fill=C("a05e3c"))
for x in range(0, W):                                                       # near ridge
    y = H - 8 - int(3 * math.sin(x / 13) + 2 * math.sin(x / 4.1))
    d.line((x, y, x, H), fill=C("9a5432"))
for x in (24, 86, 140):                                                     # acacias
    by = H - 9
    d.line((x, by, x, by - 9), fill=C("4a2a18")); d.line((x, by - 6, x + 4, by - 10), fill=C("4a2a18"))
    d.ellipse((x - 9, by - 14, x + 11, by - 8), fill=C("4c5a24"))
canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0)); canvas.paste(sky, (0, 0))
canvas.save(os.path.join(OUT, "Sky.tga"))

print("local SPR = {")
for n, (a, b, w, h) in rects.items(): print(f"\t{n} = {{ {a}, {b}, {w}, {h} }},")
print("}")
prev = Image.new("RGBA", (256, 64), (240, 200, 150, 255)); prev.alpha_composite(atlas)
prev.resize((256 * 4, 64 * 4), Image.NEAREST).save("/home/claude/rg/raptor_atlas.png")
