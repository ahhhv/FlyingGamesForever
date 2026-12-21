"""Pixel art for the puzzle reskins: gems, elemental orbs, stone blocks,
gnomish mines and goblin flags, arcane crystals, a Booty Bay warehouse.
All 16x16 cells in one 256x32 atlas."""
from PIL import Image, ImageDraw
import math, os
OUT = "/home/claude/flyinggamesforever/Media/Puzzles"
atlas = Image.new("RGBA", (256, 32), (0, 0, 0, 0))
pos = {}
slot = [0, 0]
def put(name, im):
    x, y = slot
    atlas.paste(im, (x, y), im)
    pos[name] = (x, y)
    slot[0] += 16
    if slot[0] >= 256: slot[0], slot[1] = 0, slot[1] + 16

def rgb(h, a=255): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)
def shade(c, k): return tuple(max(0, min(255, int(v * k))) for v in c[:3]) + (255,)

# gems: cut shapes with facets, light top-left
def gem(shape, base):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    c = rgb(base); dark = shade(c, 0.55); light = shade(c, 1.35)
    if shape == "round":
        d.ellipse((1, 1, 14, 14), fill=c, outline=dark)
        d.ellipse((4, 4, 11, 11), outline=light)
    elif shape == "square":
        d.polygon([(4, 1), (11, 1), (14, 4), (14, 11), (11, 14), (4, 14), (1, 11), (1, 4)], fill=c, outline=dark)
        d.rectangle((5, 5, 10, 10), outline=light)
    elif shape == "diamond":
        d.polygon([(7.5, 0), (15, 7.5), (7.5, 15), (0, 7.5)], fill=c, outline=dark)
        d.polygon([(7.5, 4), (11, 7.5), (7.5, 11), (4, 7.5)], outline=light)
    elif shape == "tri":
        d.polygon([(7.5, 1), (15, 14), (0, 14)], fill=c, outline=dark)
        d.polygon([(7.5, 6), (10.5, 11), (4.5, 11)], outline=light)
    elif shape == "hex":
        d.polygon([(4, 1), (11, 1), (15, 7.5), (11, 14), (4, 14), (0, 7.5)], fill=c, outline=dark)
        d.line((4, 7.5, 11, 7.5), fill=light)
    elif shape == "drop":
        d.ellipse((2, 5, 13, 15), fill=c, outline=dark)
        d.polygon([(7.5, 0), (12, 8), (3, 8)], fill=c)
        d.line((7, 2, 4, 9), fill=light)
    elif shape == "star":
        pts = []
        for i in range(10):
            r = 7.5 if i % 2 == 0 else 3.5
            a = -math.pi / 2 + i * math.pi / 5
            pts.append((7.5 + r * math.cos(a), 8 + r * math.sin(a)))
        d.polygon(pts, fill=c, outline=dark)
    d.point((4, 3), fill=(255, 255, 255, 255)); d.point((3, 4), fill=(255, 255, 255, 230)); d.point((5, 3), fill=(255, 255, 255, 180))
    return im
# ruby, citrine, topaz, emerald, sapphire, amethyst, diamond: same order as the old colours
for shape, base in (("round", "e02838"), ("hex", "f08a20"), ("tri", "f2d22c"), ("square", "2ec44a"), ("diamond", "2e78f0"), ("drop", "a048f0"), ("star", "eef2ff")):
    put("gem_" + shape, gem(shape, base))

# elemental orbs: glowing ball with a symbol
def orb(base, sym):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    c = rgb(base)
    for r in range(8, 0, -1):
        k = 0.55 + 0.6 * (1 - r / 8)
        d.ellipse((7.5 - r, 7.5 - r, 7.5 + r, 7.5 + r), fill=shade(c, k))
    s = (255, 255, 255, 235)
    if sym == "fire": d.polygon([(8, 3), (11, 8), (10, 12), (6, 12), (5, 8), (7, 9)], fill=s)
    elif sym == "frost":
        for a in range(0, 180, 60):
            t = math.radians(a); d.line((7.5 - 4 * math.cos(t), 7.5 - 4 * math.sin(t), 7.5 + 4 * math.cos(t), 7.5 + 4 * math.sin(t)), fill=s)
    elif sym == "nature": d.ellipse((5, 4, 10, 11), outline=s); d.line((7.5, 4, 7.5, 12), fill=s)
    elif sym == "arcane":
        d.polygon([(7.5, 3), (9, 6.5), (12.5, 7.5), (9, 8.5), (7.5, 12), (6, 8.5), (2.5, 7.5), (6, 6.5)], fill=s)
    elif sym == "shadow": d.ellipse((4, 4, 11, 11), outline=s); d.ellipse((6, 6, 9, 9), fill=(20, 0, 30, 255))
    elif sym == "holy": d.line((7.5, 3, 7.5, 12), fill=s); d.line((4, 6, 11, 6), fill=s)
    d.point((4, 4), fill=(255, 255, 255, 255)); d.point((5, 4), fill=(255, 255, 255, 160))
    return im
# same order as the old colours: red, blue, yellow, green, purple, orange
for base, sym in (("e03020", "fire"), ("3a8af0", "frost"), ("f0d040", "holy"), ("40c040", "nature"), ("b050f0", "arcane"), ("7a2aa0", "shadow")):
    put("orb_" + sym, orb(base, sym))
# second row
slot[0], slot[1] = 0, 16
# stone block (tinted per piece): light bevel, cracks
im = Image.new("RGBA", (16, 16), (200, 200, 200, 255)); d = ImageDraw.Draw(im)
d.line((0, 0, 15, 0), fill=(255, 255, 255, 255)); d.line((0, 0, 0, 15), fill=(245, 245, 245, 255))
d.line((15, 1, 15, 15), fill=(120, 120, 120, 255)); d.line((1, 15, 15, 15), fill=(110, 110, 110, 255))
d.line((4, 4, 6, 7), fill=(160, 160, 160, 255)); d.line((10, 9, 12, 12), fill=(165, 165, 165, 255))
d.rectangle((6, 6, 9, 9), outline=(175, 175, 175, 255))            # a faint rune
put("stone", im)
# empty cell: dark wall brick
im = Image.new("RGBA", (16, 16), (40, 38, 46, 255)); d = ImageDraw.Draw(im)
d.line((0, 7, 15, 7), fill=(28, 26, 32, 255)); d.line((0, 15, 15, 15), fill=(28, 26, 32, 255))
d.line((7, 0, 7, 7), fill=(28, 26, 32, 255)); d.line((3, 8, 3, 15), fill=(28, 26, 32, 255)); d.line((12, 8, 12, 15), fill=(28, 26, 32, 255))
put("wall", im)
# gnomish mine
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.ellipse((2, 5, 13, 14), fill=(90, 96, 110, 255), outline=(40, 40, 50, 255))
d.rectangle((6, 2, 9, 5), fill=(150, 150, 160, 255)); d.point((7, 1), fill=(255, 80, 40, 255)); d.point((8, 1), fill=(255, 200, 60, 255))
for x in (4, 7, 10): d.point((x, 9), fill=(255, 210, 60, 255))
d.point((4, 7), fill=(200, 210, 230, 255))
put("mine", im)
# goblin flag
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.line((5, 2, 5, 14), fill=(90, 60, 30, 255), width=1); d.rectangle((3, 13, 8, 14), fill=(70, 70, 80, 255))
d.polygon([(6, 2), (13, 4), (6, 7)], fill=(60, 180, 60, 255)); d.point((8, 4), fill=(240, 210, 60, 255))
put("flag", im)
# covered tile: riveted metal plate
im = Image.new("RGBA", (16, 16), (110, 116, 130, 255)); d = ImageDraw.Draw(im)
d.line((0, 0, 15, 0), fill=(160, 166, 180, 255)); d.line((0, 0, 0, 15), fill=(150, 156, 170, 255))
d.line((15, 1, 15, 15), fill=(70, 74, 86, 255)); d.line((1, 15, 15, 15), fill=(66, 70, 82, 255))
for (x, y) in ((2, 2), (13, 2), (2, 13), (13, 13)): d.point((x, y), fill=(190, 194, 205, 255))
put("plate", im)
# arcane crystal (white, tinted per colour)
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.polygon([(7.5, 0), (13, 6), (7.5, 15), (2, 6)], fill=(220, 220, 220, 255), outline=(120, 120, 120, 255))
d.polygon([(7.5, 0), (7.5, 15), (2, 6)], fill=(255, 255, 255, 255)); d.line((2, 6, 13, 6), fill=(150, 150, 150, 255))
put("crystal", im)
# warehouse floor: planks
im = Image.new("RGBA", (16, 16), (120, 84, 50, 255)); d = ImageDraw.Draw(im)
for y in (0, 5, 10, 15): d.line((0, y, 15, y), fill=(86, 58, 34, 255))
d.point((3, 2), fill=(70, 46, 26, 255)); d.point((11, 7), fill=(70, 46, 26, 255)); d.point((6, 12), fill=(70, 46, 26, 255))
put("floor", im)
# warehouse wall: dark beams
im = Image.new("RGBA", (16, 16), (64, 50, 40, 255)); d = ImageDraw.Draw(im)
d.rectangle((0, 0, 15, 2), fill=(90, 70, 54, 255)); d.line((0, 8, 15, 8), fill=(44, 34, 28, 255))
d.line((7, 3, 7, 15), fill=(44, 34, 28, 255)); d.point((2, 5), fill=(150, 150, 160, 255)); d.point((12, 11), fill=(150, 150, 160, 255))
put("bwall", im)
# goblin crate
def crate(body, edge, mark):
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 15, 15), fill=body, outline=edge)
    d.line((1, 1, 14, 14), fill=edge); d.line((14, 1, 1, 14), fill=edge)
    d.rectangle((0, 0, 15, 2), fill=edge); d.rectangle((0, 13, 15, 15), fill=edge)
    d.ellipse((5, 5, 10, 10), fill=mark)
    return im
put("crate", crate((176, 120, 60, 255), (110, 70, 34, 255), (240, 200, 60, 255)))
put("crate_done", crate((110, 170, 80, 255), (50, 100, 40, 255), (255, 230, 90, 255)))
# goal: a gold coin mark on the floor
im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
d.ellipse((3, 3, 12, 12), fill=(240, 196, 50, 200), outline=(170, 120, 20, 255)); d.ellipse((6, 6, 9, 9), outline=(255, 235, 140, 255))
put("goal", im)
atlas.save(os.path.join(OUT, "Atlas.tga"))
print("local PZ = {")
for n, (x, y) in pos.items(): print(f"\t{n} = {{ {x}, {y} }},")
print("}")
p = Image.new("RGBA", (256, 32), (30, 30, 40, 255)); p.alpha_composite(atlas)
p.resize((256 * 4, 128), Image.NEAREST).save("/home/claude/rg/puzzles.png")
