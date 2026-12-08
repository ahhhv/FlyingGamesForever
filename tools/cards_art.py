"""Suit symbols for Solitaire: Media/Cards/Suits.tga, 64x16 (spades, hearts, diamonds, clubs), white so they can be tinted."""
from PIL import Image
SUITS = {
 "spade": ["......XX........", ".....XXXX.......", "....XXXXXX......", "...XXXXXXXX.....", "..XXXXXXXXXX....", ".XXXXXXXXXXXX...",
           ".XXXXXXXXXXXX...", ".XXXXXXXXXXXX...", "..XXXX.XX.XXX...", "......XX........", ".....XXXX.......", "....XXXXXX......",
           "................", "................", "................", "................"],
 "heart": ["................", "..XXX....XXX....", ".XXXXX..XXXXX...", "XXXXXXXXXXXXXX..", "XXXXXXXXXXXXXX..", "XXXXXXXXXXXXXX..",
           ".XXXXXXXXXXXX...", "..XXXXXXXXXX....", "...XXXXXXXX.....", "....XXXXXX......", ".....XXXX.......", "......XX........",
           "................", "................", "................", "................"],
 "diamond": ["......XX........", ".....XXXX.......", "....XXXXXX......", "...XXXXXXXX.....", "..XXXXXXXXXX....", ".XXXXXXXXXXXX...",
           "..XXXXXXXXXX....", "...XXXXXXXX.....", "....XXXXXX......", ".....XXXX.......", "......XX........", "................",
           "................", "................", "................", "................"],
 "club":  [".....XXXX.......", "....XXXXXX......", "....XXXXXX......", ".....XXXX.......", ".XXX.XXXX.XXX...", "XXXXXXXXXXXXXX..",
           "XXXXXXXXXXXXXX..", ".XXX..XX..XXX...", "......XX........", ".....XXXX.......", "....XXXXXX......", "................",
           "................", "................", "................", "................"],
}
im = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
for i, name in enumerate(["spade", "heart", "diamond", "club"]):
    for y, row in enumerate(SUITS[name]):
        for x, ch in enumerate(row):
            if ch == "X": im.putpixel((i * 16 + x, y), (255, 255, 255, 255))
im.save("/home/claude/flyinggamesforever/Media/Cards/Suits.tga")
im.resize((256, 64), Image.NEAREST).save("/home/claude/rg/suits.png")
