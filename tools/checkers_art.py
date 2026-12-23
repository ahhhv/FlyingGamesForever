"""Pixel-art checkers pieces (16x16): man and king, white and black. Atlas 64x16."""
from PIL import Image, ImageDraw
import os
OUT = "/home/claude/flyinggamesforever/Media/Checkers"
atlas = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
COLS = {"w": ((244, 240, 228), (200, 194, 178), (42, 40, 44)), "b": ((60, 56, 66), (34, 32, 40), (226, 222, 214))}
for i, (side, king) in enumerate((("w", False), ("w", True), ("b", False), ("b", True))):
    fill, dark, line = COLS[side]
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse((1, 3, 14, 14), fill=dark + (255,), outline=line + (255,))      # side of the disc
    d.ellipse((1, 1, 14, 12), fill=fill + (255,), outline=line + (255,))      # top
    d.ellipse((4, 3, 11, 10), outline=dark + (255,))                            # groove
    if king:   # a little gold crown
        g, G = (240, 200, 60, 255), (170, 120, 20, 255)
        d.polygon([(4, 9), (4, 5), (6, 7), (7.5, 4), (9, 7), (11, 5), (11, 9)], fill=g, outline=G)
    atlas.paste(im, (i * 16, 0), im)
atlas.save(os.path.join(OUT, "Pieces.tga"))
p = Image.new("RGBA", (64, 16), (168, 120, 78, 255)); p.alpha_composite(atlas)
p.resize((64 * 8, 128), Image.NEAREST).save("/home/claude/rg/checkers.png")
