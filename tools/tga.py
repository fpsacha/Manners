"""Save a texture the way the addon ships it, and bring shipped ones to it.

    python tools/tga.py                  every shipped .tga
    python tools/tga.py Textures/Menu    those of a folder, or single files

A painting's colour wanders by a step or two of 256 from one pixel to the next. Nobody
can see it, and it does not compress: it was a quarter of the download (21.4 MB in
December 2026). So a colour is rounded to the nearest 4, and a dark one, under 64,
to the nearest 2, where the eye is finest: the wells behind the words showed streaks
at 4. One halfway goes to the darker: up, it lit the ground behind Druid's reason and
took the words under 4.5:1. Alpha is left as it is, and so is a full 255. Every tool that writes a
texture saves it through here, or the next run of it brings the grain back.

The file is an uncompressed 32-bit TGA, which every client loads. Run on what is
already rounded it changes nothing.
"""
import io
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHIPPED = ("Textures", os.path.join("Modules", "Achievements", "Textures"))
DARK = 64


def rounded(picture):
    """A picture (an image or an array, RGBA) as an array with its colours rounded."""
    out = np.array(picture.convert("RGBA") if isinstance(picture, Image.Image) else picture, dtype=np.uint8)
    colour = out[..., :3].astype(int)
    fine, coarse = colour // 2 * 2, (colour + 1) // 4 * 4
    out[..., :3] = np.where(colour == 255, 255, np.where(colour < DARK, fine, coarse))
    return out


def data(picture):
    """The bytes of the .tga a picture ships as."""
    buf = io.BytesIO()
    Image.fromarray(rounded(picture), "RGBA").save(buf, "TGA", compression=None)
    return buf.getvalue()


def save(picture, path):
    with open(path, "wb") as f:
        f.write(data(picture))


def main(given):
    files = []
    for place in given or [os.path.join(ROOT, folder) for folder in SHIPPED]:
        if os.path.isfile(place):
            files.append(place)
        for base, _, names in os.walk(place):
            files += [os.path.join(base, name) for name in names if name.endswith(".tga")]
    changed = 0
    for path in sorted(files):
        with Image.open(path) as im:
            had = np.array(im.convert("RGBA"))
        if not np.array_equal(rounded(had), had):
            save(had, path)
            changed += 1
    print("tga: %d of %d textures rounded" % (changed, len(files)))
    return 0 if files else 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
