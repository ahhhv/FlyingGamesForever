"""Pixel art for Invaders: the Scourge against Stormwind. Sprites atlas
(256x128) and a night background (190x180, shown at x2)."""
from PIL import Image, ImageDraw
import math, os, random
OUT = "/home/claude/flyinggamesforever/Media/Invaders"
os.makedirs(OUT, exist_ok=True)
def C(h, a=255): h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (a,)

PAL = {
 "k": C("141018"), "g": C("7a9a6a"), "G": C("4e6a44"), "e": C("ff3030"), "w": C("e8e0d0"), "W": C("b8b0a0"),
 "p": C("8a6aa8"), "P": C("5a3e78"), "b": C("6a6a7a"), "B": C("3e3e4c"), "y": C("f0d060"), "Y": C("c09020"),
 "s": C("d8d4c4"), "S": C("9a9688"), "c": C("70d8ff"), "C": C("3a8ac0"), "r": C("a83030"), "o": C("f08030"),
 "m": C("b0c8a0"), "M": C("7a9070"), "n": C("2a6040"), "u": C("4878d0"), "U": C("2a4a90"), "l": C("90ff90"),
}
def spr(rows):
    w = max(len(r) for r in rows); h = len(rows)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in PAL: im.putpixel((x, y), PAL[ch])
    return im

S = {}
# ghoul: hunched, claws (12x12)
S["ghoul1"] = ["....GGGG....","...GggggG...","..GgeggegG..","..GggggggG..","...GgkkgG...",".G.GggggG.G.","GgGGggggGGgG","g..GggggG..g","...GggggG...","...Gg..gG...","..GG....GG..","..k......k.."]
S["ghoul2"] = ["....GGGG....","...GggggG...","..GgeggegG..","..GggggggG..","...GgkkgG...","...GggggG...","..GGggggGG..",".Gg.GggG.gG.","g...GggG...g","...Gg..gG...","...G....G...","...k....k..."]
# gargoyle: wings spread / folded
S["garg1"] = ["P....pp....P","Pp..pPPp..pP","PpppPePePppP",".PppPPPPppP.","..PpPppPpP..","....PppP....","....pPPp....","...pP..Pp...","...P....P...","..k......k..","............","............"]
S["garg2"] = ["............","....pp......","...pPPp.....","..ppPePeP...",".PpPPPPPpP..","PppPPppPPppP","P...PppP...P","....pPPp....","...pP..Pp...","...P....P...","..k......k..","............"]
# skeleton archer with bow
S["skel1"] = ["....ssss....","...sSssSs...","...skssks...","....ssss....",".y..sSSs....","y.sssssss...","y...sSSs.s..","y...ssss....",".y..s..s....","....s..s....","...ss..ss...","............"]
S["skel2"] = ["....ssss....","...sSssSs...","...skssks...","....ssss....","..y.sSSs....",".y.ssssss...",".y..sSSs..s.","..y.ssss....","....s..s....","...s....s...","..ss....ss..","............"]
# abomination: big, stitched
S["abom1"] = ["...MMMMMM...","..MmmmmmmM..",".MmemmmmemM.",".MmmmrrmmmM.","MmmmmmmmmmmM","MmMmmmmmmMmM","MmmmrmmrmmmM","MmMmmmmmmMmM",".MmmmmmmmmM.","..MmmmmmmM..","..MM....MM..","..kk....kk.."]
S["abom2"] = ["...MMMMMM...","..MmmmmmmM..",".MmemmmmemM.",".MmmmrrmmmM.","MmmmmmmmmmmM","MmmMmmmmMmmM","MmmmrmmrmmmM","MmmMmmmmMmmM",".MmmmmmmmmM.","..MmmmmmmM..","...MM..MM...","...kk..kk..."]
# necromancer: robe, glowing hands
S["necro1"] = ["....PPPP....","...PPPPPP...","...PkllkP...","...PPkkPP...","..PPpppPPP..","l.PpppppPP.l","lPPpppppPPPl","..PpppppPP..","..PpppppPP..","..PPpppPPP..",".PPPPPPPPPP.","............"]
S["necro2"] = ["....PPPP....","...PPPPPP...","...PkllkP...","...PPkkPP...","l.PPpppPPP.l",".lPpppppPPl.","..PpppppPP..","..PpppppPP..","..PpppppPP..","..PPpppPPP..",".PPPPPPPPPP.","............"]
# the player: Stormwind cannon (16x10)
S["cannon"] = [".......yy.......","......yYYy......","......uUUu......","......uUUu......","....uuuUUuuu....","...uUUUyyUUUu...","..uUUUUUUUUUUu..",".bbbbbbbbbbbbbb.","bBbBbBbBbBbBbBbB",".kk..........kk."]
# power-ups 10x10: spread, laser, shield, bomb, slow
S["pw_spread"] = ["..yyyyyy..",".y......y.","y.y.y.y..y","y..yyy...y","y...y....y","y...y....y","y...y....y","y........y",".y......y.","..yyyyyy.."]
S["pw_laser"]  = ["..cccccc..",".c......c.","c...cc...c","c...cc...c","c...cc...c","c...cc...c","c...cc...c","c...cc...c",".c......c.","..cccccc.."]
S["pw_shield"] = ["..uuuuuu..",".u......u.","u.uuuuu..u","u.uwwwu..u","u.uwwwu..u","u..uwu...u","u...u....u","u........u",".u......u.","..uuuuuu.."]
S["pw_bomb"]   = ["..oooooo..",".o......o.","o....y...o","o...y....o","o..rrr...o","o.rrrrr..o","o.rrrrr..o","o..rrr...o",".o......o.","..oooooo.."]
S["pw_slow"]   = ["..llllll..",".l......l.","l..lll...l","l.l.l.l..l","l.l.ll.l.l","l.l...l..l","l..lll...l","l........l",".l......l.","..llllll.."]
# frost wyrm boss (40x24)
S["wyrm"] = [
"........................................",
"..cC..............ccc..............Cc...",
".cCCc...........ccCCCcc...........cCCc..",
"cCCCCc.........cCwwwwwCc.........cCCCCc.",
"cCCCCCc.......cCwSwwwSwCc.......cCCCCCc.",
"cCCCCCCc......cwwewwwewwc......cCCCCCCc.",
".cCCCCCCcc....cwwwwwwwwwc....ccCCCCCCc..",
"..cCCCCCCCcc...cwwkkkwwc...ccCCCCCCCc...",
"...cCCCCCCCCcc..cwwwwwc..ccCCCCCCCCc....",
"....cCCCCCCCCCcccwwwwwcccCCCCCCCCCc.....",
".....cCCCCCCCCCCwwSwSwwCCCCCCCCCCc......",
"......ccCCCCCCCCwwwwwwwCCCCCCCCcc.......",
"........ccCCCCCwwSwSwSwwCCCCCcc.........",
"..........cccCCwwwwwwwwwCCccc...........",
"..............wwSwSwSwSww...............",
"...............wwwwwwwww................",
"................wSwSwSw.................",
".................wwwwww.................",
"..................wSww..................",
"...................www..................",
"...................ww...................",
"....................w...................",
"........................................",
"........................................",
]
# the lich boss (28x28)
S["lich"] = [
"............................",
"........cc..cccc..cc........",
"........cCccCCCCccCc........",
"........cCCCCCCCCCCc........",
".........PPPPPPPPPP.........",
"........PPwwwwwwwwPP........",
"........PwwkwwwwkwwP........",
"........PwwclwwlcwwP........",
"........PPwwwkkwwwPP........",
".........PPwwwwwwPP.........",
"......PPPPPPwwwwPPPPPP......",
".....PPpppPPPPPPPPpppPP.....",
"....PPpppppPPccPPpppppPP....",
"...lPpppppppPccPpppppppPl...",
"..llPpppppppPPPPpppppppPll..",
"...lPPpppppppppppppppPPPl...",
"....PPPpppppppppppppPPP.....",
".....PPpppppppppppppPP......",
".....PPpppppppppppppPP......",
"....PPpppppppppppppppPP.....",
"....PPppppppcppppppppPP.....",
"...PPpppppppcppppppppPPP....",
"...PPppppppcccpppppppPPP....",
"..PPPpppppppcppppppppPPPP...",
"..PPPPPPPPPPPPPPPPPPPPPPP...",
"..PPPP.PPPP.PPPP.PPPP.PPP...",
"............................",
"............................",
]
atlas = Image.new("RGBA", (256, 128), (0, 0, 0, 0))
rects = {}
x, y, rowh = 0, 0, 0
for name in ["ghoul1","ghoul2","garg1","garg2","skel1","skel2","abom1","abom2","necro1","necro2","cannon",
             "pw_spread","pw_laser","pw_shield","pw_bomb","pw_slow","wyrm","lich"]:
    im = spr(S[name])
    if x + im.width > 256: x, y, rowh = 0, y + rowh + 1, 0
    atlas.paste(im, (x, y), im)
    rects[name] = (x, y, im.width, im.height)
    x += im.width + 1; rowh = max(rowh, im.height)
atlas.save(os.path.join(OUT, "Sprites.tga"))
print("local SPR = {")
for n, r in rects.items(): print(f"\t{n} = {{ {r[0]}, {r[1]}, {r[2]}, {r[3]} }},")
print("}")

# background: night over Stormwind, plague clouds
W, H = 190, 180
bg = Image.new("RGBA", (W, H)); d = ImageDraw.Draw(bg); rnd = random.Random(7)
for yy in range(H):
    t = yy / H
    d.line((0, yy, W, yy), fill=(int(10 + 14 * t), int(10 + 10 * t), int(24 + 30 * t), 255))
for _ in range(70): bg.putpixel((rnd.randrange(W), rnd.randrange(0, 130)), (200, 200, 230, 255) if rnd.random() < 0.3 else (120, 120, 160, 255))
for cx, cy, rr in ((30, 14, 22), (95, 8, 26), (160, 16, 22), (60, 22, 14), (130, 24, 16)):   # plague clouds
    for k in range(rr, 0, -1):
        a = int(70 * (1 - k / rr)) + 20
        d.ellipse((cx - k * 1.6, cy - k * 0.5, cx + k * 1.6, cy + k * 0.5), fill=(40 + a // 3, 70 + a // 2, 40, 255))
d.ellipse((150, 40, 166, 56), fill=(200, 230, 190, 255)); d.ellipse((154, 42, 168, 56), fill=(18, 18, 34, 255))  # moon
# Stormwind skyline
base = H - 10
for x0, w, h, roof in ((0, 18, 26, 1), (20, 12, 40, 1), (34, 26, 22, 0), (62, 10, 52, 1), (74, 30, 30, 0), (106, 12, 46, 1),
                       (120, 24, 24, 0), (146, 10, 38, 1), (158, 32, 28, 0)):
    d.rectangle((x0, base - h, x0 + w, base), fill=(40, 40, 54, 255))
    if roof: d.polygon([(x0 - 2, base - h), (x0 + w / 2, base - h - 10), (x0 + w + 2, base - h)], fill=(40, 70, 140, 255))
    for wy in range(base - h + 6, base - 4, 8):
        for wx in range(x0 + 3, x0 + w - 2, 6):
            if rnd.random() < 0.4: d.rectangle((wx, wy, wx + 1, wy + 2), fill=(240, 200, 90, 255))
d.rectangle((0, base, W, H), fill=(60, 58, 70, 255))
for xx in range(0, W, 6): d.rectangle((xx, base - 3, xx + 3, base), fill=(60, 58, 70, 255))   # crenellations
canvas = Image.new("RGBA", (256, 256), (0, 0, 0, 0)); canvas.paste(bg, (0, 0)); canvas.save(os.path.join(OUT, "Background.tga"))
prev = Image.new("RGBA", (256, 128), (30, 30, 40, 255)); prev.alpha_composite(atlas)
prev.resize((256 * 4, 128 * 4), Image.NEAREST).save("/home/claude/rg/inv_atlas.png")
bg.resize((380, 360), Image.NEAREST).save("/home/claude/rg/inv_bg.png")
