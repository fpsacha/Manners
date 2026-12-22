"""The seal shown to somebody on WoW Forever who buffs the author's character.

A wax seal in Manners' colours: crimson wax, a gold ring pressed into it, the
icon's two candles under one flame struck in gold, a laurel branch either side,
and two ribbon tails underneath. No words: the line under it is the player's
own language (Clicks.lua, ns.NoteBuffedAuthor).

The painting is art/icon/author-seal.jpg (2048 square, painted with an image
model from the icon, not shipped). This tool takes its flat ground away, crops
it square round the seal and scales it.

    python tools/make_author_seal.py           write Textures/AuthorSeal.tga
    python tools/make_author_seal.py --check   say whether the file is current
"""
import io
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "icon", "author-seal.jpg")
OUT = os.path.join(ROOT, "Textures", "AuthorSeal.tga")

S = 256
# How far from the ground's own colour a pixel is still ground, of 255.
REACH = 8
# The empty edge left round the seal, as a share of its longer side.
MARGIN = 0.02


def build():
    img = Image.open(SRC).convert("RGB")
    # The ground is what is reached from the corners without crossing the
    # painting's black outline, so a slate shade inside the seal stays.
    flat = img.filter(ImageFilter.MedianFilter(5))
    key = (255, 0, 255)
    for corner in ((0, 0), (img.width - 1, 0), (0, img.height - 1), (img.width - 1, img.height - 1)):
        if flat.getpixel(corner) != key:
            ImageDraw.floodfill(flat, corner, key, thresh=REACH * 3)
    ground = ImageChops.difference(flat, Image.new("RGB", img.size, key)).convert("L").point(lambda v: 255 if v else 0)
    # A pixel in from the outline, softened: no slate fringe on a bright screen.
    alpha = ground.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.5))
    left, top, right, bottom = alpha.point(lambda v: 255 if v > 127 else 0).getbbox()
    side = round(max(right - left, bottom - top) * (1 + 2 * MARGIN))
    x, y = (left + right - side) // 2, (top + bottom - side) // 2
    cut = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    cut.paste(img, (-x, -y), alpha)
    return cut.resize((S, S), Image.LANCZOS)


def encoded(img):
    buf = io.BytesIO()
    img.save(buf, format="TGA", compression=None)
    return buf.getvalue()


def main():
    data = encoded(build())
    if "--check" in sys.argv:
        current = os.path.exists(OUT) and open(OUT, "rb").read() == data
        print("current" if current else "out of date: python tools/make_author_seal.py")
        return 0 if current else 1
    with open(OUT, "wb") as f:
        f.write(data)
    print("wrote", os.path.relpath(OUT, ROOT), f"({S}x{S})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
