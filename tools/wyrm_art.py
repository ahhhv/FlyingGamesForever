"""8x8 pixel sprites for Wyrm: food, portal and each zone's obstacle. Atlas 128x16."""
from PIL import Image
import os
OUT = "/home/claude/flyinggamesforever/Media/Wyrm"
P = {"r": (220, 40, 40), "R": (140, 20, 20), "g": (60, 150, 50), "G": (30, 90, 30), "b": (110, 70, 30), "y": (250, 210, 60),
     "Y": (190, 140, 20), "w": (255, 255, 255), "o": (250, 120, 30), "u": (70, 120, 230), "U": (30, 60, 150), "c": (170, 230, 255),
     "C": (110, 170, 220), "s": (150, 150, 160), "S": (90, 90, 100), "p": (190, 80, 230), "P": (110, 40, 150), "l": (255, 140, 30),
     "L": (200, 40, 20), "k": (40, 30, 30), "t": (200, 170, 120), "T": (150, 110, 70), "e": (110, 180, 90)}
SP = {
 "apple":  ["...g....", "...bg...", ".rrrrr..", "rrwrrrr.", "rrrrrrr.", "rrrrrRr.", ".rrRRr..", "..rrr..."],
 "golden": ["...g....", "...bg...", ".yyyyy..", "yywyyyy.", "yyyyyyy.", "yyyyyYy.", ".yyYYy..", "..yyy..."],
 "pepper": [".....g..", "....gg..", "...ooo..", "..oolo..", ".oollo..", ".olllo..", "oll o...", "oo......"],
 "potion": ["...ss...", "...ss...", "..sUUs..", ".suuuus.", ".uucuuu.", ".uuuuuu.", ".UuuuuU.", "..UUUU.."],
 "portal": ["..pppp..", ".pPPPPp.", "pPppppPp", "pPpwwpPp", "pPpwwpPp", "pPppppPp", ".pPPPPp.", "..pppp.."],
 "tree":   ["...gg...", "..gggg..", ".gggGgg.", "ggGggggg", ".gggggG.", "..gGgg..", "...bb...", "...bb..."],
 "grave":  ["..ssss..", ".ssSSss.", ".sSssSs.", ".ssSSss.", ".ssssss.", ".ssssss.", ".SSSSSS.", "GGGGGGGG"],
 "cactus": ["...ee...", "e..ee...", "e..ee..e", "eeeee..e", "...eeeee", "...ee...", "...ee...", "..TTTT.."],
 "ice":    ["cccccccc", "cwwcccCc", "cwcccCCc", "ccccCCcc", "cccCCccc", "ccCCcccc", "cCCccccc", "CCCCCCCC"],
 "lava":   ["kkLkkLkk", "kLlLkLlk", "LllllllL", "lllyllll", "llllllyl", "LllllllL", "kLlLLlLk", "kkLkkLkk"],
}
atlas = Image.new("RGBA", (128, 16), (0, 0, 0, 0))
rects = {}
for i, (n, rows) in enumerate(SP.items()):
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in P: atlas.putpixel((i * 9 + x, y), P[ch] + (255,))
    rects[n] = i * 9
atlas.save(os.path.join(OUT, "Items.tga"))
print(rects)
