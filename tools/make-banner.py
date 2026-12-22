"""The README's banner and the social preview, cut from one painting.

The icon a moment later: the stranger's candle has gone out, and the bare hand
gives the flame back. The painting is art/banner/manners-banner.jpg (3168 x
1344, painted with an image model from the icon, not shipped; its prompt is in
art/banner/README.md). This tool only crops and scales it, and sets the words
in a font Manners ships: no letter is ever painted.

    python tools/make-banner.py              # writes both into .github/media
    python tools/make-banner.py --out DIR    # somewhere else

manners-banner.jpg (1280 x 400) stands at the top of the README alone, where
GitHub shows it 838 px wide on a desktop and about 309 on a phone, so it says
one word. social-preview.jpg (1280 x 640) is the card a link to the repository
shows; no page text stands beside it, so it says what Manners does. GitHub
takes it by hand, under Settings, Social preview, and wants it under 1 MB.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "banner", "manners-banner.jpg")
OUT = os.path.join(ROOT, ".github", "media")
NAME_FONT = os.path.join(ROOT, "Fonts", "IMFellEnglish.ttf")
TEXT_FONT = os.path.join(ROOT, "Fonts", "Alegreya.ttf")

CREAM, GOLD, SHADE = (243, 237, 225), (239, 198, 108), (4, 3, 12)

# Left, top, right, bottom, as shares of the painting: a bigger painting cuts
# the same. The banner keeps the flame's tip and both fists, and loses the
# curl of smoke; the card keeps the whole height and loses the empty left end.
BANNER = (0.0, 0.135, 1.0, 0.135 + 3168 / 3.2 / 1344)
SOCIAL = (1 - 2 * 1344 / 3168, 0.0, 1.0, 1.0)


def cut(img, share, size):
    w, h = img.size
    box = (round(share[0] * w), round(share[1] * h), round(share[2] * w), round(share[3] * h))
    return img.crop(box).resize(size, Image.LANCZOS)


def words(img, lines):
    """Each (text, font path, size, colour, left, baseline) over a soft shade
    of its own shape, which keeps it readable on the lighter brushwork."""
    shade = Image.new("L", img.size, 0)
    draw = ImageDraw.Draw(shade)
    for text, face, size, _, x, y in lines:
        draw.text((x, y), text, font=ImageFont.truetype(face, size), fill=255, anchor="ls")
    img.paste(Image.new("RGB", img.size, SHADE), (0, 0), shade.filter(ImageFilter.GaussianBlur(9)))
    draw = ImageDraw.Draw(img)
    for text, face, size, colour, x, y in lines:
        draw.text((x, y), text, font=ImageFont.truetype(face, size), fill=colour, anchor="ls")
    return img


def banner(img):
    return words(cut(img, BANNER, (1280, 400)), [("Manners", NAME_FONT, 150, CREAM, 84, 246)])


def social(img):
    return words(cut(img, SOCIAL, (1280, 640)), [
        ("Manners", NAME_FONT, 140, CREAM, 70, 292),
        ("Somebody buffs you.", TEXT_FONT, 40, GOLD, 76, 362),
        ("One press buffs them back.", TEXT_FONT, 40, GOLD, 76, 412),
    ])


def main(argv):
    out = argv[argv.index("--out") + 1] if "--out" in argv else OUT
    os.makedirs(out, exist_ok=True)
    img = Image.open(SRC).convert("RGB")
    for name, made in (("manners-banner.jpg", banner(img)), ("social-preview.jpg", social(img))):
        path = os.path.join(out, name)
        made.save(path, "JPEG", quality=90, subsampling=0, optimize=True)
        print("wrote %s (%d x %d, %d KB)" % (name, made.width, made.height, os.path.getsize(path) // 1024))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
