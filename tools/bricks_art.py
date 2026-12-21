"""Pixel-art boss portraits for Bricks (24x16 each, atlas 128x64)."""
from PIL import Image
import os
OUT = "/home/claude/flyinggamesforever/Media/Bricks"
P = {"k": (20, 16, 16), "s": (230, 180, 140), "S": (190, 140, 105), "r": (200, 40, 40), "R": (130, 20, 20), "w": (240, 240, 240),
     "g": (140, 140, 150), "G": (90, 90, 100), "p": (120, 90, 160), "P": (70, 50, 100), "y": (240, 200, 60), "Y": (180, 130, 30),
     "b": (90, 60, 40), "e": (255, 60, 40), "o": (255, 150, 40), "O": (230, 90, 20), "l": (255, 230, 120), "d": (60, 50, 50),
     "c": (120, 200, 255), "h": (200, 200, 210)}
B = {
"vancleef": [
"......bbbbbbbbbbbb......",
".....bbbbbbbbbbbbbb.....",
"....bbsssssssssssssb....",
"....bsssssssssssssssb...",
"...RRRRRRRRRRRRRRRRRRR..",
"...RRkkRRRRRRRRRRkkRRR..",
"...RRRRRRRRRRRRRRRRRRR..",
"....ssssssssssssssss....",
"....ssSssssssssssSss....",
"....sssssskkkksssss.....",
".....sssssssssssss......",
".....bbbbbbbbbbbbbb.....",
"....bbbbbbbbbbbbbbbb....",
"...bbbbbbbbbbbbbbbbbb...",
"..bbbbbbbyybbbbbbbbbbb..",
"..bbbbbbbbbbbbbbbbbbbb..",
],
"arugal": [
"........PPPPPPPP........",
"......PPPPPPPPPPPP......",
".....PPPPhhhhhhPPPP.....",
"....PPPhhhhhhhhhhPPP....",
"....PPhhhhhhhhhhhhPP....",
"....PPhhcchhhhcchhPP....",
"....PPhhhhhhhhhhhhPP....",
"....PPPhhhhkkhhhhPPP....",
".....PPPhhhhhhhhPPP.....",
"......PPPwwwwwwPPP......",
".....PPPPwwwwwwPPPP.....",
"....PPPPPPwwwwPPPPPP....",
"...PPPPppPPPPPPppPPPP...",
"..PPPPpppPPPPPPpppPPPP..",
"..PPPPPPPPPPPPPPPPPPPP..",
"..PPPPPPPPPPPPPPPPPPPP..",
],
"herod": [
"........gggggggg........",
"......gggggrrggggg......",
".....ggggggrrgggggg.....",
"....ggggggggggggggggg...",
"....gggGGGGGGGGGGggg....",
"....ggGkkGGGGGGkkGgg....",
"....gggGGGGGGGGGGggg....",
"....ggggsssssssssgggg...",
".....gggsssssssssggg....",
".....ggssskkkksssgg.....",
"......ggsssssssssg......",
".....rrrrrrwwrrrrrr.....",
"....rrrrrrrwwrrrrrrr....",
"...rrrrrrwwwwwwrrrrrr...",
"..rrrrrrrrrwwrrrrrrrrr..",
"..rrrrrrrrrwwrrrrrrrrr..",
],
"emperor": [
"......y..y..y..y........",
"......yyyyyyyyyy........",
".....yYyyYyyYyyYy.......",
"....dddddddddddddd......",
"....dsssssssssssssd.....",
"....dskksssssskkssd.....",
"....dsssssssssssssd.....",
"....dssssseeesssssd.....",
"....ddddddddddddddd.....",
"...ddddddddddddddddd....",
"...ddddddddddddddddd....",
"....ddddddddddddddd.....",
"...GGGGGGGGGGGGGGGGGG...",
"..GGGGGGGGyyGGGGGGGGGG..",
"..GGGGGGGGGGGGGGGGGGGG..",
"..GGGGGGGGGGGGGGGGGGGG..",
],
"ragnaros": [
"...o.....oooooo.....o...",
"..oO....oOOOOOOo....Oo..",
"..oOO..oOOllllOOo..OOo..",
"...oOOoOOllllllOOoOOo...",
"....oOOOllllllllOOOo....",
"....OOOllkllllkllOOO....",
"....OOOlleellleellOO....",
"....OOOOllllllllOOOO....",
".....OOOOlkkkklOOOO.....",
"......OOOOllllOOOO......",
".....OOOOOOOOOOOOOO.....",
"....oOOOOOOOOOOOOOOo....",
"...oOOOOOOOllOOOOOOOo...",
"..oOOOOOOOllllOOOOOOOo..",
"..OOOOOOOOOOOOOOOOOOOO..",
"..OOOOOOOOOOOOOOOOOOOO..",
],
}
atlas = Image.new("RGBA", (128, 64), (0, 0, 0, 0))
for i, (n, rows) in enumerate(B.items()):
    ox, oy = (i % 5) * 25, 0 if i < 5 else 17
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in P: atlas.putpixel((ox + x, oy + y), P[ch] + (255,))
    print(n, ox, oy)
atlas.save(os.path.join(OUT, "Bosses.tga"))
p = Image.new("RGBA", (128, 20), (30, 30, 40, 255)); p.alpha_composite(atlas.crop((0, 0, 128, 20)))
p.resize((128 * 5, 100), Image.NEAREST).save("/home/claude/rg/bosses.png")
