"""Pixel art for the Stormwind pinball table (drawn at half size, scaled x2)."""
from PIL import Image, ImageDraw
import math, os
OUT = "/home/claude/flyinggamesforever/Media/Pinball"
os.makedirs(OUT, exist_ok=True)
def C(h): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)
W, H = 128, 176
im = Image.new("RGBA", (W, H), C("0d1a3a")); d = ImageDraw.Draw(im)
h = lambda p: (p[0] / 2, p[1] / 2)

# playfield: deep blue with a lighter centre and a checker of stone tiles
for y in range(H):
    for x in range(W):
        cx, cy = x - 59.5, y - 100
        r = math.hypot(cx, cy * 0.8)
        base = (28, 58, 122) if r < 70 else (22, 46, 100)
        if (x // 8 + y // 8) % 2 == 0: base = tuple(max(0, c - 6) for c in base)
        im.putpixel((x, y), base + (255,))
# top arc wall (gold trim on stone)
cx, cy, R = 64, 64, 62
for a in range(180, 361):
    t = math.radians(a)
    for rr, col in ((R + 1, C("8a8a96")), (R + 2, C("6a6a78")), (R + 3, C("4a4a58")), (R, C("e8c040"))):
        d.point((cx + rr * math.cos(t), cy + rr * math.sin(t)), fill=col)
# outside the arc: stone
for y in range(0, 64):
    for x in range(W):
        if math.hypot(x - cx, y - cy) > R + 3: im.putpixel((x, y), C("2a2a36"))
def wall(a, b, col=C("e8c040"), w=2): d.line((h(a), h(b)), fill=col, width=w)
# side walls
wall((4, 128), (4, 352), C("8a8a96"), 2); d.rectangle((0, 64, 1, H), fill=C("2a2a36"))
wall((252, 128), (252, 342), C("8a8a96"), 2); d.rectangle((127, 64, 127, H), fill=C("2a2a36"))
# plunger lane
d.rectangle((118, 75, 125, 171), fill=C("14142a"))
wall((234, 150), (234, 342), C("e8c040"), 2)
wall((234, 342), (252, 342), C("8a8a96"), 2)
for y in range(80, 168, 6): d.point((121.5, y), fill=C("3a3a5a"))
# inlane guides and slingshots
for g in (((26, 276), (74, 306)), ((212, 276), (164, 306)), ((26, 272), (26, 352)), ((212, 272), (212, 352))): wall(*g, C("e8c040"), 2)
for tri, kick in ((((26, 232), (26, 272), (54, 288)), C("ff6060")), (((212, 232), (212, 272), (184, 288)), C("ff6060"))):
    d.polygon([h(p) for p in tri], fill=C("f0f0f0"), outline=C("c0c0c8"))
    d.line((h(tri[0]), h(tri[2])), fill=kick, width=2)
# bottom apron
d.polygon([h(p) for p in ((27, 277), (27, 352), (100, 352), (74, 306))], fill=C("2a2a36"))
d.polygon([h(p) for p in ((211, 277), (211, 352), (138, 352), (164, 306))], fill=C("2a2a36"))
for ox in (5, 213):   # outlanes
    d.rectangle((h((ox, 272))[0], h((ox, 272))[1], h((ox + 19, 352))[0], h((ox + 19, 352))[1]), fill=C("10183a"))
    for yy in range(140, 172, 5): d.point((h((ox + 10, 0))[0], yy), fill=C("3a3a5a"))
d.rectangle((0, 172, W, H), fill=C("1a1a26"))
for g in (((26, 276), (74, 306)), ((212, 276), (164, 306)), ((26, 272), (26, 352)), ((212, 272), (212, 352))): wall(*g, C("e8c040"), 2)
wall((4, 104), (28, 132), C("c0c0c8"), 3)
# top lane posts
for x in (97, 132): wall((x, 22), (x, 48), C("c0c0c8"), 2)
# Alliance lion crest in the middle: shield + lion head
sx, sy = 59, 104
d.polygon([(sx - 13, sy - 14), (sx + 13, sy - 14), (sx + 13, sy + 2), (sx, sy + 15), (sx - 13, sy + 2)], fill=C("1e3f8f"), outline=C("e8c040"))
d.polygon([(sx - 10, sy - 11), (sx + 10, sy - 11), (sx + 10, sy + 1), (sx, sy + 11), (sx - 10, sy + 1)], outline=C("b89020"))
lion = [
"....##.##....",
"...#######...",
"..#########..",
".###.###.###.",
".###########.",
"..###...###..",
"...##.#.##...",
"....#####....",
".....###.....",
]
for yy, row in enumerate(lion):
    for xx, ch in enumerate(row):
        if ch == "#": d.point((sx - 6 + xx, sy - 9 + yy), fill=C("e8c040"))
# saucer (castle gate) on the left
d.ellipse((h((34, 150))[0] - 5, h((34, 150))[1] - 5, h((34, 150))[0] + 5, h((34, 150))[1] + 5), fill=C("0a0a14"), outline=C("e8c040"))
# STORMWIND-ish banners on the side walls
for bx in (6, 112):
    d.rectangle((bx, 40, bx + 6, 52), fill=C("1e3f8f")); d.polygon([(bx, 52), (bx + 3, 55), (bx + 6, 52)], fill=C("1e3f8f"))
    d.point((bx + 3, 45), fill=C("e8c040")); d.point((bx + 2, 46), fill=C("e8c040")); d.point((bx + 4, 46), fill=C("e8c040"))

full = im.resize((256, 352), Image.NEAREST)
canvas = Image.new("RGBA", (256, 512), (0, 0, 0, 0)); canvas.paste(full, (0, 0))
canvas.save(os.path.join(OUT, "Table.tga"))
full.resize((512, 704), Image.NEAREST).save("/home/claude/rg/pinball_table.png")
