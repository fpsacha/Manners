"""The options window's paintings (Textures/Scenes), cut from art/scenes.

    python tools/make_scenes.py            # write them
    python tools/make_scenes.py --check    # say whether they are current

A SCENE stands behind a page's title and shows what that page is about (Layout.lua, `scenes`):
the painting whole but for a strip at its top or foot, 1024 x 512, faded out to the left, where
the title is, and at its foot, where the page begins. is a
picture with a switch under it (Options/Window/WidgetsCards.lua): 512 x 512, its corners round,
its lowest third darkened for the words. Both fades are baked in, so the window lays one
texture and nothing over it. Painted through the Gemini image API (art/scenes/prompts-*.py).
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART, OUT = os.path.join(ROOT, "art", "scenes"), os.path.join(ROOT, "Textures", "Scenes")
# Each page's scene, and how far down the painting its strip starts (0 the top, 1 the foot).
SCENES = {"general": 0.0, "who": 0.1, "when": 0.4, "quiet": 0.4, "click": 0.2, "self": 0.4, "combat": 0.0,
          "services": 0.4, "pet": 0.4, "companion": 0.5, "profiles": 0.0, "diagnostics": 0.0,
          # The first setup's (Options/Window/FirstSetup.lua).
          "setup-hero": 0.4, "setup-key": 0.2, "setup-where": 0.2, "setup-ready": 0.6}
CARDS = ("friend", "party", "passer", "services", "pets", "achievements", "mirror", "ask", "companion")
# The cards of the first setup's question about speaking.
SETUP = ("silent", "thank", "polite", "character")
WIDE, TALL, FILE = 1024, 512, 512
# The card: its corners' radius, where its darkening starts, how dark its foot is, on what.
RADIUS, DARK_FROM, DARK_FULL, DARK, PAPER = 22, 0.52, 0.74, 0.93, np.array([9, 13, 23], np.float32)


# The paint's grain is not worth its bytes behind a menu: a pixel takes its neighbours' middle
# value and the nearest STEP of 256 (6.2 MB of the download without it, 2.4 with).
STEP = 8


def plain(picture):
    rgb = np.asarray(Image.fromarray(picture[..., :3]).filter(ImageFilter.MedianFilter(3)), int)
    rgb = np.clip((rgb + STEP // 2) // STEP * STEP, 0, 255)
    return np.dstack([np.where(picture[..., 3:] > 0, rgb, 0), picture[..., 3]]).astype(np.uint8)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


def scene(name):
    with Image.open(os.path.join(ART, name + ".jpg")) as im:
        im = im.convert("RGB")
        im = im.resize((WIDE, round(WIDE * im.height / im.width)), Image.LANCZOS)
    top = round((im.height - TALL) * SCENES[name])
    rgb = np.asarray(im.crop((0, top, WIDE, top + TALL)), np.float32)
    x, y = np.arange(WIDE) / WIDE, np.arange(TALL) / TALL
    alpha = np.outer(1 - smooth((y - 0.64) / 0.28), smooth((x - 0.02) / 0.44) * smooth((1 - x) / 0.05))
    out = np.zeros((FILE, WIDE, 4), np.uint8)
    out[:TALL, :, :3], out[:TALL, :, 3] = np.round(rgb), np.round(alpha * 255)
    return out


def card(name):
    with Image.open(os.path.join(ART, "card-%s.jpg" % name)) as im:
        rgb = np.asarray(im.convert("RGB").resize((FILE, FILE), Image.LANCZOS), np.float32)
    y = np.arange(FILE) / FILE
    dark = (smooth((y - DARK_FROM) / (DARK_FULL - DARK_FROM)) * DARK)[:, None, None]
    rgb = rgb * (1 - dark) + PAPER * dark
    # The window shows the lowest 92% of it (WidgetsCards.lua, SHAPE): round there.
    top = FILE * 0.08
    p = np.abs(np.arange(FILE) + 0.5 - FILE / 2) - (FILE / 2 - RADIUS)
    q = np.maximum(top + RADIUS - np.arange(FILE) - 0.5, np.arange(FILE) + 0.5 - (FILE - RADIUS))
    px, py = np.maximum(p, 0)[None, :], np.maximum(q, 0)[:, None]
    alpha = np.clip(RADIUS + 0.5 - np.hypot(px, py), 0, 1)
    return np.dstack([np.round(rgb), np.round(alpha * 255)]).astype(np.uint8)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="say whether the shipped files are current")
    args = ap.parse_args()
    files = {"_".join(w.capitalize() for w in n.split("-")): scene(n) for n in SCENES}
    files.update({"Card_" + n.capitalize(): card(n) for n in CARDS})
    files.update({"Setup_" + n.capitalize(): card("setup-" + n) for n in SETUP})
    stale = []
    os.makedirs(OUT, exist_ok=True)
    for name, picture in files.items():
        path, body = os.path.join(OUT, name + ".tga"), tga.data(plain(picture))
        if args.check:
            try:
                with open(path, "rb") as f:
                    same = f.read() == body
            except OSError:
                same = False
            if not same:
                stale.append("  Textures/Scenes/%s.tga is not what its painting gives" % name)
        else:
            with open(path, "wb") as f:
                f.write(body)
    print("\n".join(stale) if stale else "  %d scene(s) and card(s) %s" % (len(files), "current" if args.check else "written"))
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
