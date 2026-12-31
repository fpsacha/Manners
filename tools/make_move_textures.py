"""The move screen's textures (Textures/Move, drawn by Prompt/MoveStyle.lua and MoveArt.lua).

    python tools/make_move_textures.py            # written over the shipped ones
    python tools/make_move_textures.py --out DIR

Interface shapes only, worked out from distances: two texels to a unit of the screen, white,
and tinted by Mover.STYLE (Prompt/MoveStyle.lua), which is where a colour is changed. What a
tint cannot change is here: SHAPE, the radius of a corner and how thick a line is, in units.
Every file is the same bytes each time it is made.
"""
import argparse
import os

import numpy as np

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Textures", "Move")

# plate and line: a corner's radius; edge: the black outside a plate; rest and hot: how thick
# a grabbing corner is, and one pointed at or held; long and short: its arms.
SHAPE = {"plate": 5, "edge": 2, "line": 7, "thin": 1.5, "rest": 3.5, "hot": 5, "long": 10, "short": 6}


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x + 0.5, y + 0.5


def box(x, y, cx, cy, half_w, half_h, r):
    """How far each texel is from the edge of a rounded box, less than nothing inside it."""
    qx, qy = abs(x - cx) - half_w + r, abs(y - cy) - half_h + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def cover(d):
    return np.clip(0.5 - d, 0, 1)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def picture(alpha, grey=None):
    out = np.zeros(alpha.shape + (4,))
    out[..., :3] = 255 if grey is None else (grey * 255)[..., None]
    out[..., 3] = alpha * 255
    return out.clip(0, 255).round().astype("uint8")


def grained(alpha, rng):
    """One step of grain, against bands; none where it is empty or full, which meets plain
    rectangles."""
    noise = (rng.random(alpha.shape) - 0.5) * 2 / 255
    return np.where((alpha > 0) & (alpha < 1), np.clip(alpha + noise, 0, 1), alpha)


def lights(rng):
    x, y = grid(128, 128)
    r = np.hypot(x - 64, y - 64) / 64
    # How much of the dark is left: half in the middle, or white names were lost over snow, and
    # all of it at the rim.
    yield "Light", picture(grained(0.49 + 0.51 * smooth((r - 0.22) / 0.72), rng))
    yield "Pool", picture(grained(1 - smooth(r), rng))
    yield "Vignette", picture(grained(0.5 * smooth((r - 0.62) / 0.75), rng))


def plates(rng):
    x, y = grid(64, 64)
    yield "Shadow", picture(1 - smooth((box(x, y, 32, 32, 18, 18, 8) + 10) / 22))
    d = box(x, y, 32, 32, 32, 32, 2 * SHAPE["plate"])
    inside = d + 2 * SHAPE["edge"]
    yield "Plate", picture(cover(d), cover(inside))
    yield "Trim", picture(cover(abs(inside + 1) - 1))
    # Tiled over a panel: it meets itself at every edge.
    fine = rng.random((64, 64))
    for _ in range(2):
        fine = (fine + np.roll(fine, 1, 0) + np.roll(fine, 1, 1) + np.roll(fine, (1, 1), (0, 1))) / 4
    fine = (fine - fine.min()) / (fine.max() - fine.min())
    yield "Grain", picture(smooth(fine) * 0.07)


def outlines():
    """Laid four units outside the box they are drawn round."""
    x, y = grid(64, 64)
    radius = 2 * SHAPE["line"]
    d = box(x, y, 32, 32, 24, 24, radius)
    yield "Line", picture(cover(abs(d) - SHAPE["thin"]))
    yield "Halo", picture(np.exp(-(d / 4) ** 2))
    yield "Fill", picture(cover(d))
    # The upper left corner, 32 units a cell: long arms, short ones, the same two hot; under
    # each its dark.
    d = box(x, y, 68, 68, 60, 60, radius)
    top, under = [], []
    for thick in ("rest", "hot"):
        for arm in ("long", "short"):
            past = np.maximum(x, y) - (8 + radius + 2 * SHAPE[arm])
            e = np.hypot(d, np.maximum(past, 0)) - SHAPE[thick]
            top.append(cover(e))
            under.append(np.exp(-(np.maximum(e, 0) / 2.4) ** 2))
    yield "Corners", picture(np.vstack([np.hstack(top), np.hstack(under)]))


def marks():
    x, y = grid(32, 128)
    yield "Handle", picture(cover(box(x, y, 16, 64, 6, 32, 6)))
    # The toolbar's beak, pointing up: its body with the black outside, and its thin line.
    x, y = grid(64, 32)
    d = (abs(x - 32) - (y - 4)) * 0.707
    inside = d + 2 * SHAPE["edge"]
    body, trim = cover(d), cover(abs(inside + 1) - 1)
    yield "Beak", picture(np.vstack([body, trim]), np.vstack([cover(inside), np.ones_like(trim)]))
    # 32 a cell: play, undo, magnet, the magnet's tips.
    x, y = grid(32, 32)
    play = cover(np.maximum((abs(y - 16) + (x - 24) * 0.62) * 0.85, 8 - x) - 1)
    bend = np.where(x >= 6, np.minimum(abs(y - 12.5), np.where(x >= 13, abs(y - 25.5), 99)), 99)
    bend = np.where(x >= 18, abs(np.hypot(x - 18, y - 19) - 6.5), bend)
    head = np.minimum(abs((x - 6) - (y - 12.5)), abs((x - 6) + (y - 12.5))) / 1.414
    head = np.where((x >= 5) & (x <= 12.5), head, 99)
    undo = cover(np.minimum(bend, head) - 1.9)
    legs = np.where(y > 16, abs(np.hypot(x - 16, y - 16) - 8.5), abs(abs(x - 16) - 8.5)) - 3.2
    magnet = cover(np.maximum(legs, 9.5 - y))
    tips = cover(np.maximum(np.maximum(legs, y - 9.5), 3 - y))
    yield "Glyphs", picture(np.hstack([play, undo, magnet, tips]))
    # Which way a corner or a side is drawn: arrows both ways, level, and from the upper left
    # to the lower right; under each its dark.
    x, y = grid(64, 64)
    top, under = [], []
    for along, across in ((x - 32, y - 32), ((x - 32 + y - 32) / 1.414, (x - y) / 1.414)):
        far = abs(along)
        shaft = np.maximum(abs(across) - 2.2, far - 16)
        head = np.maximum((far + abs(across) - 24) / 1.414, 13 - far)
        d = np.minimum(shaft, head)
        top.append(cover(d))
        under.append(np.exp(-(np.maximum(d, 0) / 3) ** 2))
    yield "Arrows", picture(np.vstack([np.hstack(top), np.hstack(under)]))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=OUT)
    out = ap.parse_args().out
    os.makedirs(out, exist_ok=True)
    rng = np.random.default_rng(7)
    for part in (lights(rng), plates(rng), outlines(), marks()):
        for name, image in part:
            tga.save(image, os.path.join(out, name + ".tga"))
            print("%s.tga %dx%d" % (name, image.shape[1], image.shape[0]))


if __name__ == "__main__":
    main()
