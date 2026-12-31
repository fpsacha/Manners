"""The options window's textures (Textures/Menu, laid by Options/Window/WidgetsPlates.lua and WindowHall.lua).

    python tools/make_menu_textures.py            # written over the shipped ones
    python tools/make_menu_textures.py --out DIR

Cloth, light, plates and small signs, worked out from arithmetic: nothing is painted, but for
Mark, which is cut from the logo's own source (art/icon/manners-icon.jpg) and set on wine in
place of its blue. Two texels to a unit of the window unless said. White ones are tinted where
they are laid (.agents/context/DESIGN.md has the table). Every file is the same bytes each time.
"""
import argparse
import os

import numpy as np
from PIL import Image

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Textures", "Menu")
LOGO = os.path.join(ROOT, "art", "icon", "manners-icon.jpg")
STITCH = (236, 189, 120)


def grid(w, h):
    y, x = np.mgrid[0:h, 0:w]
    return x + .5, y + .5


def box(x, y, cx, cy, half_w, half_h, r):
    """How far each texel is from the edge of a rounded box, less than nothing inside it."""
    qx, qy = abs(x - cx) - half_w + r, abs(y - cy) - half_h + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def cover(d):
    return np.clip(.5 - d, 0, 1)


def smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)


def picture(alpha, colour=(255, 255, 255)):
    out = np.zeros(alpha.shape + (4,))
    out[..., :3] = colour
    out[..., 3] = alpha * 255
    return out.clip(0, 255).round().astype("uint8")


def noise(w, h, cx, cy, seed):
    """Soft noise that repeats at its edges: cx by cy random points, joined smoothly."""
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = grid(w, h)
    u, v = x / w * cx, y / h * cy
    i, j = u.astype(int) % cx, v.astype(int) % cy
    fu, fv = smooth(u - np.floor(u)), smooth(v - np.floor(v))
    a, b = g[j, i], g[j, (i + 1) % cx]
    c, d = g[(j + 1) % cy, i], g[(j + 1) % cy, (i + 1) % cx]
    return (a * (1 - fu) + b * fu) * (1 - fv) + (c * (1 - fu) + d * fu) * fv


def grounds():
    # Cloth, 1024 units wide and as tall as what it hangs on, repeats sideways: folds that hang,
    # and a weave. Its colour is in the file.
    x, y = grid(1024, 256)
    t = 2 * np.pi * x / 1024
    hang = noise(1024, 256, 7, 2, 3) - .5
    fold = (.52 * np.sin(5 * t + 1.1 * np.sin(2 * t) + 1.3 * hang) + .30 * np.sin(11 * t + 1.7 * np.sin(3 * t + 1))
            + .18 * np.sin(23 * t + 2 * hang))
    fold = smooth(fold * .5 + .5)
    weave = ((((x.astype(int) + y.astype(int)) % 4 < 2) * 1. - .5) * .020
             + (np.random.default_rng(5).random(x.shape) - .5) * .030)
    light = .74 + .30 * fold + weave + .05 * (noise(1024, 256, 40, 6, 9) - .5)
    yield "Cloth", picture(np.ones_like(x), np.array((104, 36, 54.))[None, None] * light[..., None])

    # Damask, 64 units, repeats both ways: a small flame in an ogee, laid at a twentieth over cloth.
    x, y = grid(128, 128)

    def motif(cx, cy):
        X, Y = (x - cx + 64) % 128 - 64, (y - cy + 64) % 128 - 64
        w = 13 * np.sin(np.pi * np.clip((Y + 30) / 50, 0, 1)) * (1 - .28 * np.clip((-Y) / 30, 0, 1))
        flame = np.where((Y > -30) & (Y < 20), abs(X) - w, 9.)
        iw = 5.2 * np.sin(np.pi * np.clip((Y + 10) / 25, 0, 1))
        inner = np.where((Y > -10) & (Y < 15), abs(X) - iw, 9.)
        ring = abs(abs(X) - (27 * np.cos(np.pi * Y / 84) + 1.5)) - 1.3
        ring = np.where(abs(Y) < 42, ring, 9.)
        foot = np.maximum(abs(Y - 27) - 1.4, abs(X) - 9)
        return np.maximum(np.maximum(cover(flame) * (1 - cover(inner)), .8 * cover(ring)), cover(foot))

    yield "Damask", picture(np.maximum(motif(32, 32), motif(96, 96)))

    # Grain, repeats: dark and light, for the page and the rail.
    n = (noise(256, 256, 5, 5, 21) * .5 + noise(256, 256, 128, 10, 22) * .5
         + (np.random.default_rng(23).random((256, 256)) - .5) * .55 - .5)
    yield "Grain", picture(np.clip(abs(n) * .11, 0, .2), np.where(n > 0, 255, 0)[..., None] * np.ones(3))


def lights():
    x, y = grid(128, 128)
    yield "Glow", picture(1 - smooth(np.hypot(x - 64, y - 64) / 64))
    x, y = grid(64, 64)
    yield "Shadow", picture(1 - smooth((box(x, y, 32, 32, 18, 18, 8) + 10) / 22))
    x, y = grid(8, 64)
    yield "Fall", picture((1 - y / 64) ** 1.7)


def edge():
    # Nine-slice, corners of 16 units: 4 units in all, corners hollowed. Dark, dull warm metal, dark.
    x, y = grid(64, 64)
    u, v = np.minimum(x, 64 - x), np.minimum(y, 64 - y)
    inside = np.minimum(np.minimum(u, v), np.hypot(u, v) - 22)
    col = np.zeros((64, 64, 3))
    col[:] = (8, 4, 5)
    m = (np.clip(inside - 1.5, 0, 1) * np.clip(6.5 - inside, 0, 1))[..., None]
    t = (y / 64)[..., None]
    col = col * (1 - m) + (np.array((156, 125, 98.)) * (1 - t) + np.array((92, 70, 56.)) * t) * m
    yield "Edge", picture(np.clip(inside + .5, 0, 1) * np.clip(8.5 - inside, 0, 1), col)
    # What the hollowed corner leaves of a ground: masks.
    hollow = np.clip(np.hypot(x, y) - 22 + .5, 0, 1)[:32, :32]
    yield "CornerTL", picture(hollow)
    yield "CornerTR", picture(hollow[:, ::-1])
    yield "CornerBL", picture(hollow[::-1])
    yield "CornerBR", picture(hollow[::-1, ::-1])


def plates():
    x, y = grid(64, 64)

    def plate(top, foot, line, light):
        """Radius 6 units, laid as a nine-slice with corners of 7."""
        d = box(x, y, 32, 32, 31, 31, 12)
        body = cover(d + 2.4)[..., None]
        t = ((y - 1) / 62).clip(0, 1)[..., None]
        c = np.array(top, float) * (1 - t) + np.array(foot, float) * t
        hair = (cover(abs(d + 3.4) - 1) * np.clip((14 - y) / 12, 0, 1))[..., None] * light
        c = c + (255 - c) * hair
        return picture(cover(d), np.array(line, float) * (1 - body) + c * body)

    yield "Button", plate((62, 42, 45), (45, 28, 32), (104, 80, 70), .10)
    yield "Gold", plate((246, 208, 146), (216, 158, 88), (255, 230, 184), .5)
    yield "Field", plate((17, 10, 12), (22, 14, 16), (77, 58, 53), 0)
    yield "Panel", plate((30, 19, 22), (24, 15, 17), (66, 48, 44), .05)
    # One of a few that is chosen: dark amber with a thin line.
    yield "Pill", plate((75, 48, 36), (58, 37, 29), (176, 132, 81), .06)
    # Any plate's shape, white, for a tint over it.
    yield "Fill", picture(cover(box(x, y, 32, 32, 31, 31, 12)))
    # A line round any plate, white: under the pointer, with the cursor in it, refused. And the
    # gamepad's, twice as thick, laid two units outside.
    d = box(x, y, 32, 32, 31, 31, 12)
    yield "Line", picture(cover(abs(d + 1.4) - 1.2))
    yield "Focus", picture(cover(abs(d + 2.4) - 2.2))
    # What the round corners of a plate leave of the cloth of a card: masks, 8 units each.
    round_ = cover(d)[:16, :16]
    yield "RoundTL", picture(round_)
    yield "RoundTR", picture(round_[:, ::-1])
    yield "RoundBL", picture(round_[::-1])
    yield "RoundBR", picture(round_[::-1, ::-1])
    # An icon's corners, over the whole of it: a mask; and the dark plate with a thin warm line it
    # lies on, 3 units out all round. The same lit, its line gold.
    yield "IconMask", picture(cover(box(x, y, 32, 32, 32, 32, 6)))
    d = box(x, y, 32, 32, 31.5, 31.5, 8)
    for name, line in (("IconPlate", (96, 76, 66.)), ("IconLit", (236, 189, 120.))):
        body = cover(d + (1.5 if name == "IconPlate" else 2.6))[..., None]
        yield name, picture(cover(d), np.array(line) * (1 - body) + np.array((9, 5, 7.)) * body)
    # A bubble's tail, pointing left, 8 by 16 units: its ground and its line, to lie over the edge
    # of a Field plate.
    x, y = grid(16, 32)
    out = abs(y - 16) - (x - 1) * .82
    yield "Tail", picture(cover(out), np.where((out > -2.4)[..., None], np.array((130, 118, 112.)), np.array((19, 12, 14.))))


def stitches():
    # 9 units on and 7 off, round ends, lit from above.
    x, y = grid(32, 8)
    lit = (np.array(STITCH) * (1.08 - .05 * y)[..., None]).clip(0, 255)
    yield "Stitch", picture(cover(box(x, y, 11, 4, 8.5, 1.9, 1.9)), lit)
    x, y = grid(8, 32)
    yield "StitchUp", picture(cover(box(x, y, 4, 11, 1.9, 8.5, 1.9)), STITCH)
    # The banner's swallow tail, its foot 32 units high: its mask, and its stitches.
    x, y = grid(256, 64)
    up = 48 * (1 - abs(x - 128) / 128)
    yield "BannerMask", picture(cover((y - 64 + up) * .94))
    near = abs(y - (64 - up - 15)) * .936 - 1.9
    dash = abs((abs(x - 128) - 8) % 32 - 16) - 8.5
    yield "BannerStitch", picture(cover(np.where(abs(x - 128) < 113, np.maximum(near, dash), 9.)), STITCH)
    # The notched right end of the open page's ribbon, a mask.
    x, y = grid(64, 64)
    yield "RibbonMask", picture(cover((x - (34 + 30 * abs(y - 32) / 32)) * .75))
    # The ribbon before what was changed, 9 by 18: the banner in small.
    x, y = grid(32, 64)
    tail = 14 * (1 - abs(x - 16) / 13)
    d = np.maximum(np.maximum(abs(x - 16) - 13, 2 - y), y - (62 - tail))
    body = cover(d + 1.6)[..., None]
    c = np.array((206, 92, 118.)) * (1.12 - .42 * y / 64)[..., None]
    c = np.array((44, 10, 20.)) * (1 - body) + c * body
    st = cover(np.maximum(abs(x - 16) - 1.9, abs((y - 6) % 15 - 5) - 4.4))[..., None] * (y < 46)[..., None]
    yield "Ribbon", picture(cover(d), c * (1 - st) + np.array((250, 214, 156.)) * st)


def signs():
    # The switch, on in its left half and off in its right, 32 by 18 units each; and its knob.
    x, y = grid(64, 64)

    def track(on):
        d = box(x, y, 32, 32, 30, 15.5, 15.5)
        t = ((y - 16) / 32).clip(0, 1)[..., None]
        c = np.array((160, 104, 48.)) * (1 - t) + np.array((190, 134, 72.)) * t if on else np.array((15, 9, 11.)) * np.ones(3)
        line = np.array((226, 180, 120.)) if on else np.array((92, 72, 64.))
        b = cover(d + 2)[..., None]
        return picture(cover(d), line * (1 - b) + c * b)

    yield "Switch", np.hstack([track(True), track(False)])
    x, y = grid(32, 32)
    knob = (np.array((255, 246, 230)) * (1.03 - .006 * y)[..., None]).clip(0, 255)
    yield "Knob", picture(cover(np.hypot(x - 16, y - 16) - 13), knob)

    # The candles' flame, 11 by 22 units: a drop with a pale heart.
    def drop(x, y, cx, top, foot, w):
        t = np.clip((y - top) / (foot - top), 0, 1)
        half = w * np.sin(np.pi * t ** 1.45) ** .8
        return np.where((y > top) & (y < foot), abs(x - cx) - half, 9.)

    x, y = grid(32, 64)
    a, b = cover(drop(x, y, 16, 3, 61, 13)), cover(drop(x, y, 16, 28, 58, 6.5))[..., None]
    yield "Flame", picture(a, np.array((255, 198, 112.)) * (1 - b) + np.array((255, 246, 222.)) * b)

    # Eight small signs in a row, white, each 16 units of its own: a caret down and one to the
    # right, an arrow, a tick, a cross, a lens, the grip, an arrow down.
    x, y = grid(32, 32)

    def line(ax, ay, bx, by, thick=1.5):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        return cover(np.hypot(x - ax - t * dx, y - ay - t * dy) - thick)

    def all_of(*lines):
        out = lines[0]
        for one in lines[1:]:
            out = np.maximum(out, one)
        return out

    lens = np.maximum(cover(abs(np.hypot(x - 13, y - 13) - 8) - 1.4), line(19, 19, 27, 27, 1.7))
    cells = [
        all_of(line(8, 12, 16, 20), line(16, 20, 24, 12)),
        all_of(line(12, 8, 20, 16), line(20, 16, 12, 24)),
        all_of(line(3, 16, 28, 16, 1.3), line(21, 9, 28, 16, 1.3), line(21, 23, 28, 16, 1.3)),
        all_of(line(7, 17, 13, 23, 1.8), line(13, 23, 25, 9, 1.8)),
        all_of(line(9, 9, 23, 23, 1.6), line(9, 23, 23, 9, 1.6)),
        lens,
        all_of(line(6, 28, 28, 6, 1.2), line(14, 28, 28, 14, 1.2), line(22, 28, 28, 22, 1.2)),
        all_of(line(16, 4, 16, 28, 1.3), line(9, 21, 16, 28, 1.3), line(23, 21, 16, 28, 1.3)),
    ]
    yield "Glyphs", picture(np.hstack(cells))


def figure():
    """Somebody standing with their back to you, 48 by 96 units: dark, with a warm line of the light
    before them. Where the client has not drawn the player's own character yet, or never does."""
    x, y = (.75 * v for v in grid(128, 256))

    def limb(ax, ay, bx, by, ra, rb):
        dx, dy = bx - ax, by - ay
        t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        return np.hypot(x - ax - t * dx, y - ay - t * dy) - (ra + (rb - ra) * t)

    # A hood, shoulders and a long cloak: how wide it is at each height; the hem hangs in folds,
    # and two boots stand under it.
    high = (8, 11, 15, 22, 29, 34, 38, 43, 48, 55, 66, 90, 125, 156, 170)
    wide = (0, 5, 8.5, 10.5, 10, 8.5, 9.5, 15, 21.5, 26, 27.5, 26.5, 30, 35, 36)
    half = np.interp(y, high, wide)
    half = (half + np.interp(y - 2, high, wide) + np.interp(y + 2, high, wide)) / 3
    hem = 155 + 2.5 * np.sin(x * .42 + 1)
    cloak = np.maximum(np.maximum(abs(x - 48) - half, 8 - y), y - hem)
    far = np.minimum(cloak, np.minimum(limb(37, 150, 35, 178, 8, 6), limb(59, 150, 62, 178, 8, 6)))
    far = np.minimum(far, np.minimum(limb(35, 181, 31, 184, 6, 4.5), limb(62, 181, 66, 184, 6, 4.5)))
    rim = smooth(1 + far / 4.5)[..., None] * (1 - .55 * y[..., None] / 192)
    yield "Figure", picture(cover(far / .75), np.array((26., 14, 18)) * (1 - rim) + np.array((150., 82, 58)) * rim)


def mark():
    """The logo in a round, its blue ground made wine: a pixel as blue as the ground takes the
    ground's own light in wine, and the flame, the wax and the hands keep their colours."""
    cut = Image.open(LOGO).convert("RGB").crop((215, 30, 1855, 1670)).resize((512, 512), Image.LANCZOS)
    c = np.asarray(cut).astype(float)
    blue = smooth((c[..., 2] - np.maximum(c[..., 0], c[..., 1])) / 34 + .25)[..., None]
    light = c.max(axis=2, keepdims=True)
    wine = np.array((.98, .30, .46)) * light * 1.15
    c = c * (1 - blue) + wine * blue
    im = Image.fromarray(c.clip(0, 255).round().astype("uint8"), "RGB").resize((128, 128), Image.LANCZOS)
    x, y = grid(128, 128)
    yield "Mark", picture(cover(np.hypot(x - 64, y - 64) - 62.5), np.asarray(im).astype(float))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--out", default=OUT)
    out = parser.parse_args().out
    os.makedirs(out, exist_ok=True)
    for family in (grounds, lights, edge, plates, stitches, signs, figure, mark):
        for name, made in family():
            tga.save(made, os.path.join(out, name + ".tga"))
            print("%s.tga %dx%d" % (name, made.shape[1], made.shape[0]))


if __name__ == "__main__":
    main()
