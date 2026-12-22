"""The Achievements module's painted textures, Modules/Achievements/Textures/*.tga, from the
sources in art/achievements/ (neither tools/ nor art/ ships; the textures ship with that
module alone).

    python tools/make_achievement_textures.py            # write them, and pieces.json beside the sources
    python tools/make_achievement_textures.py --check    # are the textures on disk what this writes? exit 1 if not
    python tools/make_achievement_textures.py --sheet F  # also a contact sheet of them over the window's ground

The sources are paintings on a flat slate (art/achievements/README.md). What is cut from them:

  Rank01 .. Rank12      128 x 128, the crests of the twelve ranks, the humble ones a little smaller
  ShieldNone, Bronze,   128 x 128, the four frames of an achievement's icon, one outline and one
  Silver, Gold          opening between them, the opening filled with the dark field
  ShieldMask            128 x 128, the opening alone, white: what an icon over a frame is clipped by
  Veiled                128 x 128, the covered shield of a hidden moment, the frames' outline
  Gratitude .. Calling  64 x 64, the emblems of the six kinds
  CallingField          64 x 64, the field left out of Calling, in grey, for a class colour
  Banner, BannerMask    512 x 128 and 128 x 128, the notice's ribbon and the opening of its shield
  Pin                   32 x 32, the star of a pinned achievement

The slate joined to a picture's border is the outside, the slate joined to a shield's middle is the
opening. Both edges are found at full size, the outline's own colour is spread over everything outside
(no slate is left in any edge, transparent or not), and colour and alpha are brought down apart from
each other. Where the openings and the words of the banner lie is written to
art/achievements/pieces.json; Modules/Achievements/Art.lua holds the numbers it draws with.

--check allows a difference of a few values in 255: another build of Pillow's JPEG reader or of scipy
rounds a texel its own way, and the picture is the same. Needs numpy, scipy and Pillow.
"""
import argparse
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art", "achievements")
OUT = os.path.join(ROOT, "Modules", "Achievements", "Textures")
FIELD = np.array([18, 18, 23], float)     # the empty field the icon is drawn over
WINDOW = (0x1C, 0x1A, 0x15)
TOLERANCE = 6
PAD = 200
# Every texture this writes, which tests/validate.py reads here: the folder holds these and nothing else.
SHIPS = ("Rank01", "Rank02", "Rank03", "Rank04", "Rank05", "Rank06", "Rank07", "Rank08", "Rank09", "Rank10",
         "Rank11", "Rank12", "ShieldNone", "ShieldBronze", "ShieldSilver", "ShieldGold", "ShieldMask", "Veiled",
         "Gratitude", "Generosity", "Fellowship", "Courtesy", "Devotion", "Calling", "CallingField", "Banner", "BannerMask", "Pin")


# ---------------------------------------------------------------- colour

def rgb_to_hsv(rgb):
    high, low = rgb.max(-1), rgb.min(-1)
    span = high - low
    some = np.where(span > 0, span, 1)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    hue = np.where(high == r, (g - b) / some, np.where(high == g, 2 + (b - r) / some, 4 + (r - g) / some))
    hue = np.where(span > 0, (hue / 6.0) % 1.0, 0)
    return np.dstack([hue, np.where(high > 0, span / np.where(high > 0, high, 1), 0), high])


def hsv_to_rgb(hsv):
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    i = (h * 6.0).astype(int)
    f = h * 6.0 - i
    p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
    i = (i % 6)[..., None]
    sides = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]
    return np.select([i == n for n in range(6)], [np.dstack(c) for c in sides])


def bronze(rgb, turn, sat, light):
    """The orange of a painted bronze brought to the brown bronze all the pieces share; the rest is left alone."""
    h = rgb_to_hsv(np.clip(rgb, 0, 255) / 255)
    w = np.clip((h[..., 0] - 0.015) / 0.015, 0, 1) * np.clip((0.105 - h[..., 0]) / 0.015, 0, 1) * np.clip((h[..., 1] - 0.36) / 0.12, 0, 1)
    h2 = np.dstack([h[..., 0] + turn, h[..., 1] * sat, h[..., 2] * light])
    return rgb + (hsv_to_rgb(np.clip(h2, 0, 1)) * 255 - rgb) * w[..., None]


# ---------------------------------------------------------------- the ranks

# rank: the longest side in the 128 box: the humble ranks sit a little smaller.
SIDES = {1: 102, 2: 108, 3: 112, 4: 118, 5: 122, 6: 120, 7: 122, 8: 124, 9: 124, 10: 122, 11: 124, 12: 126}
LO, HI = 13.0, 42.0      # distance from the slate: wholly slate, wholly paint
POCKET = 60              # slate shut in by the paint (between leaves and shield) larger than this goes too
# Dark grey metal shaded in the slate's own colour, told from true gaps by eye: (x, y) in the painting.
# "all": nothing inside this crest is a gap.
PAINT = {2: "all", 3: "all", 4: [(828, 415), (342, 732)], 9: [(544, 219), (528, 364), (417, 431)]}
BRONZE = {5: (0.010, 0.86, 0.88), 6: (0.008, 0.84, 0.89)}   # turn of the hue, colour, light


def key(rgb, paint=()):
    """Straight colour and alpha with the slate out, its shut-in pockets too."""
    c = np.concatenate([rgb[:60, :60], rgb[:60, -60:], rgb[-60:, :60], rgb[-60:, -60:]]).reshape(-1, 3)
    slate = np.median(c, axis=0)
    d = nd.gaussian_filter(np.sqrt(((rgb - slate) ** 2).sum(-1)), 0.6)
    lab, n = nd.label(d < LO)
    ids = np.arange(1, n + 1)
    size = nd.sum(d < LO, lab, ids)
    border = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    # A pocket is flat slate; dark paint that merely passes through the colour is thin or grainy.
    core = nd.maximum(nd.distance_transform_edt(d < LO), lab, ids)
    take = [i for i in ids if i in border or (size[i - 1] > POCKET and core[i - 1] >= 3)]

    def is_paint(i):
        if i in border or not paint:
            return False
        y, x = nd.center_of_mass(lab == i)
        return paint == "all" or any(abs(x - px) < 6 and abs(y - py) < 6 for px, py in paint)

    take = [i for i in take if not is_paint(i)]
    bg = np.isin(lab, take)
    reach = nd.distance_transform_edt(~bg) <= 4          # only the outline's own edge is soft
    a = np.ones(d.shape)
    a[reach] = np.clip((d[reach] - LO) / (HI - LO), 0, 1)
    a[bg] = 0
    lab, n = nd.label(a > 0.5)                           # specks off the crest
    size = nd.sum(a > 0.5, lab, range(1, n + 1))
    main = np.isin(lab, 1 + np.where(size > 300)[0])          # a wreath or a scroll may stand free
    a[nd.distance_transform_edt(~main) > 4] = 0
    # Edge texels take the nearest wholly painted colour, so no slate stays in them.
    solid = nd.binary_erosion(a >= 1, iterations=1)
    iy, ix = nd.distance_transform_edt(~solid, return_indices=True)[1]
    soft = a < 1
    col = rgb.copy()
    col[soft] = rgb[iy, ix][soft]
    return col, a


def fit(col, a, side):
    ys, xs = np.where(a > 0.05)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    s = max(x1 - x0, y1 - y0) * 128 / side                   # the square of the painting that fills the tile
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    box = (cx - s / 2, cy - s / 2, cx + s / 2, cy + s / 2)
    pad = 400
    box = tuple(v + pad for v in box)

    def down(ch):
        im = Image.fromarray(np.pad(ch, pad).astype(np.float32), "F")
        return np.asarray(im.resize((128, 128), Image.LANCZOS, box=box))

    alpha = np.clip(down(a), 0, 1)
    pre = np.stack([down(col[..., i] * a) for i in range(3)], -1)
    out = np.clip(pre / np.maximum(alpha, 1e-3)[..., None], 0, 255)
    alpha[alpha < 0.02] = 0
    good = alpha > 0.25                                       # bleed: the nearest sound colour under the clear
    iy, ix = nd.distance_transform_edt(~good, return_indices=True)[1]
    out = out[iy, ix]
    return np.dstack([out, alpha * 255]).round().astype(np.uint8)


def ranks():
    for rank, side in SIDES.items():
        rgb = np.asarray(Image.open(os.path.join(ART, "ranks", "rank%02d.jpg" % rank)).convert("RGB")).astype(np.float64)
        col, a = key(rgb, PAINT.get(rank, ()))
        if rank in BRONZE:
            col = bronze(col, *BRONZE[rank])
        yield "Rank%02d" % rank, Image.fromarray(fit(col, a, side), "RGBA")


# ---------------------------------------------------------------- the pieces

def load(name):
    return np.asarray(Image.open(os.path.join(ART, "pieces", name + ".jpg")).convert("RGB")).astype(float)


def slate_like(rgb):
    """The slate: past halfway from black to it, and near its blue-grey."""
    s = np.median(rgb[4:24].reshape(-1, 3), axis=0)
    near = np.sqrt(((rgb - s) ** 2).sum(2)) < 33
    return near & (rgb.sum(2) > s.sum() * 0.52) & (rgb[..., 2] > rgb[..., 0] + 2)


def joined(mask, seeds):
    lab, _ = nd.label(mask)
    ids = np.unique(lab[seeds])
    return np.isin(lab, ids[ids > 0])


def outside(rgb):
    m = slate_like(rgb)
    edge = np.zeros(m.shape, bool)
    edge[0], edge[-1], edge[:, 0], edge[:, -1] = True, True, True, True
    solid = ~joined(m, edge)
    lab, n = nd.label(nd.binary_opening(solid, iterations=1))     # no specks of the jpeg's
    size = nd.sum(np.ones(lab.shape), lab, range(1, n + 1))
    keep = np.isin(lab, 1 + np.where(size > 4000)[0])
    return ~nd.binary_fill_holes(keep)


def opening(rgb, cx, cy):
    seeds = np.zeros(rgb.shape[:2], bool)
    seeds[cy - 8:cy + 8, cx - 8:cx + 8] = True
    return nd.binary_fill_holes(nd.binary_opening(joined(slate_like(rgb), seeds), iterations=1))


def bleed(rgb, keep, inset=2):
    """The colour of the nearest texel well inside `keep`, for every texel outside it."""
    core = nd.binary_erosion(keep, iterations=inset)
    _, (iy, ix) = nd.distance_transform_edt(~core, return_indices=True)
    return rgb[iy, ix]


def box(mask):
    ys, xs = np.where(mask)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def bring(chan, src, size, how=Image.LANCZOS):
    """The source rectangle `src` (floats) brought to `size`."""
    return np.asarray(Image.fromarray(chan.astype(np.float32), "F").resize(size, how, box=src)).astype(float)


def down(rgb, mask, src, size):
    col = np.dstack([bring(rgb[..., i], src, size) for i in range(3)])
    return np.clip(col, 0, 255), np.clip(bring(mask.astype(float), src, size, Image.BOX), 0, 1)


def crisp(col, amount):
    soft = np.dstack([nd.gaussian_filter(col[..., i], 0.8) for i in range(3)])
    return np.clip(col + (col - soft) * amount, 0, 255)


def frame_of(bx, size, margin, pad):
    """The source rectangle that puts the box `bx` in the middle of `size` with `margin` texels left round it."""
    w, h = bx[2] - bx[0], bx[3] - bx[1]
    k = max(w / (size[0] - 2 * margin), h / (size[1] - 2 * margin))
    cx, cy = (bx[0] + bx[2]) / 2, (bx[1] + bx[3]) / 2
    r = (cx - size[0] * k / 2, cy - size[1] * k / 2, cx + size[0] * k / 2, cy + size[1] * k / 2)
    return tuple(v + pad for v in r)


def padded(a, pad, edge=True):
    p = ((pad, pad), (pad, pad)) + (((0, 0),) if a.ndim == 3 else ())
    return np.pad(a, p, mode="edge") if edge else np.pad(a, p)


def tile(col, alpha):
    a = np.round(alpha * 255).astype(np.uint8)
    return Image.fromarray(np.dstack([np.round(col).astype(np.uint8), a]), "RGBA")


def radii(mask, cx, cy, n=1440):
    """How far from (cx, cy) the filled shape reaches, at n angles."""
    t = np.arange(n) * 2 * np.pi / n
    r = np.arange(0, 720, 0.5)
    v = nd.map_coordinates(mask.astype(float), [cy + np.outer(np.sin(t), r), cx + np.outer(np.cos(t), r)], order=1)
    return nd.gaussian_filter1d(r[len(r) - 1 - np.argmax(v[:, ::-1] > 0.5, axis=1)], 1.5, mode="wrap")


def squeeze(rgb, hole, m_hole, solid, m_solid, cx, cy):
    """The painting's rim laid radially on the master's: opening on opening, outline on outline."""
    h, w = hole.shape
    yy, xx = np.mgrid[0:h, 0:w]
    dx, dy = xx - cx, yy - cy
    r = np.hypot(dx, dy) + 1e-6
    at = (np.arctan2(dy, dx) % (2 * np.pi)) / (2 * np.pi) * 1440

    def look(mask):
        v = radii(mask, cx, cy)
        return np.interp(at, np.arange(1441), np.append(v, v[0]))

    gi, mi, go, mo = look(hole), look(m_hole), look(solid), look(m_solid)
    # The black lines at both edges (10 and 16 pixels) keep their width; only the metal between them is squeezed.
    mid = gi + 10 + (r - mi - 10) * (go - gi - 26) / (mo - mi - 26)
    src = np.where(r < mi, r * gi / mi, np.where(r < mi + 10, r - mi + gi, np.where(r > mo - 16, r - mo + go, mid)))
    return np.dstack([nd.map_coordinates(rgb[..., i], [cy + dy * src / r, cx + dx * src / r], order=1, mode="nearest")
                      for i in range(3)])


def calmer(rgb, flame, seeds, light, sat, turn=0.0):
    """A theme's field, flooded from its two halves, taken down to the deep tone of the first emblems."""
    h = rgb_to_hsv(rgb / 255)
    m = np.zeros(h.shape[:2], bool)
    for x, y in seeds:
        hue = np.median(h[y - 4:y + 5, x - 4:x + 5, 0])
        near = (np.abs(h[..., 0] - hue) < 0.06) & (h[..., 1] > 0.72) & (h[..., 2] > 0.12) & ~flame
        s = np.zeros(m.shape, bool)
        s[y - 4:y + 5, x - 4:x + 5] = True
        m |= joined(near, s)
    w = nd.gaussian_filter(nd.binary_closing(m, iterations=1).astype(float), 1.0)[..., None]
    h[..., 0] = np.clip(h[..., 0] + turn, 0, 1)
    h[..., 1] *= sat
    h[..., 2] *= light
    return rgb + (hsv_to_rgb(h) * 255 - rgb) * w


def rect(mask_small):
    """The opening's rectangle in texels, to the half-covered edge."""
    x, y = mask_small.max(0), mask_small.max(1)
    xs, ys = np.where(x >= 0.5)[0], np.where(y >= 0.5)[0]
    return [int(xs[0]), int(ys[0]), int(xs[-1] + 1), int(ys[-1] + 1)]


def outline_points(mask, src, n=32):
    """The opening's shape as n points, fractions of the texture."""
    x0, y0, x1, y1 = box(mask)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rs = radii(mask, cx, cy)
    out = []
    for i in range(n):
        j = i * 1440 // n
        t = j * 2 * np.pi / 1440
        out.append([round(float((cx + rs[j] * np.cos(t) - src[0]) / (src[2] - src[0])), 4),
                    round(float((cy + rs[j] * np.sin(t) - src[1]) / (src[3] - src[1])), 4)])
    return out


def frac(r, w, h):
    return [round(r[0] / w, 5), round(r[1] / h, 5), round(r[2] / w, 5), round(r[3] / h, 5)]


def square(r):
    """The square round the middle of the opening `r` that a square icon covers all of it from."""
    side = max(r[2] - r[0], r[3] - r[1]) + 1
    mx, my = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
    return [mx - side / 2, my - side / 2, mx + side / 2, my + side / 2]


def shields(info):
    """The four frames and the veiled shield on one outline, the silver's, and the opening's mask."""
    master = load("silver")
    m_solid, m_hole = ~outside(master), opening(master, 512, 500)
    size = (128, 128)
    src = frame_of(box(m_solid), size, 2, 0)
    psrc = tuple(v + PAD for v in src)
    alpha = np.clip(bring(padded(m_solid, PAD, False).astype(float), psrc, size, Image.BOX), 0, 1)
    hole = np.clip(bring(padded(m_hole, PAD, False).astype(float), psrc, size, Image.BOX), 0, 1)
    hx = box(m_hole)
    middle = ((hx[0] + hx[2]) / 2, (hx[1] + hx[3]) / 2)
    for name, paint in (("ShieldNone", "none"), ("ShieldBronze", "bronze"), ("ShieldSilver", "silver"),
                        ("ShieldGold", "gold"), ("Veiled", "veiled")):
        rgb = load(paint)
        solid = ~outside(rgb)
        if paint == "veiled":
            col, _ = down(padded(bleed(rgb, solid), PAD), padded(solid, PAD, False), psrc, size)
            yield name, tile(crisp(col, 0.35), alpha)
            continue
        h = opening(rgb, 512, 500)
        if paint == "bronze":
            rgb = bronze(rgb, 0.018, 0.98, 1.0)
        if paint == "gold":
            # Its broader rim squeezed radially to the silver's.
            rgb = squeeze(rgb, h, m_hole, solid, m_solid, *middle)
            ring = m_solid & ~m_hole
        else:
            ring = solid & ~h
        col, _ = down(padded(bleed(rgb, ring), PAD), padded(ring, PAD, False), psrc, size)
        yield name, tile(crisp(col, 0.35) * (1 - hole[..., None]) + FIELD * hole[..., None], alpha)
    yield "ShieldMask", tile(np.full(size + (3,), 255.0), hole)
    r = rect(hole)
    info["shield"] = {
        "textures": ["ShieldNone", "ShieldBronze", "ShieldSilver", "ShieldGold"], "size": [128, 128],
        "mask": "ShieldMask", "opening_px": r, "opening": frac(r, 128, 128),
        "icon_square_px": square(r), "icon_square": frac(square(r), 128, 128),
        "icon_square_note": "a square icon laid here covers the whole opening; ShieldMask, drawn at the frame's own "
                            "rectangle, clips it",
        "outline": outline_points(m_hole, src), "shield_px": rect(alpha), "shield": frac(rect(alpha), 128, 128)}
    info["veiled"] = {"texture": "Veiled", "size": [128, 128], "shield_px": rect(alpha)}


THEMES = ("Gratitude", "Generosity", "Fellowship", "Courtesy", "Devotion", "Calling")
# Points in both halves of the loud fields, then how much light and colour they keep.
CALM = {"Generosity": ([(410, 200), (600, 180)], 0.66, 0.72), "Fellowship": ([(740, 200), (930, 190)], 0.78, 0.84),
        "Courtesy": ([(100, 650), (260, 780)], 0.74, 0.76), "Devotion": ([(420, 650), (600, 780)], 0.70, 0.95, -0.014)}


# Your Calling's silver and its book's paper, from its greys: as the other shields have them.
SILVER, PAPER = np.array([0.985, 1.0, 1.045]), np.array([1.0, 0.94, 0.80])


def calling(info, size):
    """Your Calling in two: the shield with its field left out, and that field alone in grey."""
    rgb = load("calling")
    one = ~outside(rgb)
    lum = nd.gaussian_filter(rgb @ np.array([0.30, 0.59, 0.11]), 1.0)
    grey = (lum > 72) & (lum < 170)
    field = np.zeros(one.shape, bool)
    for x, y in ((280, 300), (740, 300)):
        seed = np.zeros(one.shape, bool)
        seed[y - 4:y + 4, x - 4:x + 4] = True
        field |= joined(grey, seed)
    # The crease between the halves, and out to the middle of the black lines round it.
    field = nd.binary_closing(field, iterations=8)
    book = nd.binary_fill_holes(field) & ~field
    book = nd.binary_opening(book, iterations=3)
    under = nd.binary_dilation(field, iterations=4)
    flat = np.repeat(lum[..., None], 3, 2)
    s = tuple(v + PAD for v in frame_of(box(one), size, 1, 0))
    paint = np.clip(flat * np.where(nd.binary_dilation(book, iterations=3)[..., None], PAPER, SILVER), 0, 255)
    col, a = down(padded(bleed(paint, one & ~field, 1), PAD), padded(one & ~field, PAD, False), s, size)
    whole = rect(np.clip(bring(padded(one, PAD, False).astype(float), s, size, Image.BOX), 0, 1))
    info["emblems"]["textures"]["Calling"] = {"shield_px": whole, "field": "CallingField"}
    yield "Calling", tile(crisp(col, 0.55), a)
    col, a = down(padded(bleed(flat, field), PAD), padded(under, PAD, False), s, size)
    yield "CallingField", tile(col, a)


def emblems(info):
    sheet, size = load("emblems"), (64, 64)
    lab, n = nd.label(~outside(sheet))
    boxes = [(s[1].start, s[0].start, s[1].stop, s[0].stop) for s in nd.find_objects(lab)]
    order = sorted(range(n), key=lambda i: (boxes[i][1] > 500, boxes[i][0]))
    # The candle's flame has no black line round it: told from the field by its place and its blue.
    flame = np.zeros(sheet.shape[:2], bool)
    flame[606:692, 480:546] = nd.gaussian_filter(sheet[606:692, 480:546, 2], 1) > 14
    flame = nd.binary_dilation(nd.binary_fill_holes(nd.binary_opening(flame)), iterations=1)
    for how in CALM.values():
        sheet = calmer(sheet, flame, *how)
    info["emblems"] = {"size": list(size), "textures": {}}
    for i, name in enumerate(THEMES):
        if name == "Calling":
            yield from calling(info, size)
            continue
        # A little of the colour taken out, so no field outshouts the art round it.
        rgb, one, inset, grey = sheet, lab == order[i] + 1, 1, 0.05
        s = tuple(v + PAD for v in frame_of(box(one), size, 1, 0))
        col, a = down(padded(bleed(rgb, one, inset), PAD), padded(one, PAD, False), s, size)
        lum = (col @ np.array([0.30, 0.59, 0.11]))[..., None]
        col = col + (lum - col) * grey
        info["emblems"]["textures"][name] = {"shield_px": rect(a)}
        yield name, tile(crisp(col, 0.55), a)


def banner(info):
    rgb = load("banner")
    solid, h = ~outside(rgb), opening(rgb, 316, 250)
    size = (512, 128)
    src = frame_of(box(solid), size, 2, 0)
    s = tuple(v + PAD for v in src)
    # The ribbon's black line is barely one texel and broke up over a light ground: made as bold as the
    # shield's. The shield keeps its own: the added width grows from nothing where the ribbon leaves it.
    yy, xx = np.mgrid[0:rgb.shape[0], 0:rgb.shape[1]]
    grow = 4.5 * np.clip((xx - np.where(yy > 330, 420, 530)) / 25, 0, 1)
    line = solid | (nd.distance_transform_edt(~solid) <= grow)
    rgb[line & (nd.distance_transform_edt(line) < grow + 2) & (grow > 0)] = (5, 3, 5)
    col, a = down(padded(bleed(rgb, line & ~h), PAD), padded(line, PAD, False), s, size)
    bh = np.clip(bring(padded(h, PAD, False).astype(float), s, size, Image.BOX), 0, 1)
    ribbon = tile(crisp(col, 0.35) * (1 - bh[..., None]) + FIELD * bh[..., None], a)
    yield "Banner", ribbon
    yield "BannerMask", tile(np.full((128, 128, 3), 255.0), bh[:, :128])
    r = rect(bh)
    k = (src[2] - src[0]) / 512
    # The words' room, in the painting: past the rim's shade, short of the fold, inside both gold trims.
    room = (550, 156, 1520, 350)
    t = [int(np.ceil((room[0] - src[0]) / k)), int(np.ceil((room[1] - src[1]) / k)),
         int((room[2] - src[0]) / k), int((room[3] - src[1]) / k)]
    info["banner"] = {
        "texture": "Banner", "size": [512, 128], "mask": "BannerMask",
        "mask_note": "BannerMask (128x128) lies over the banner's left quarter, texel on texel",
        "opening_px": r, "opening": frac(r, 512, 128), "icon_square_px": square(r),
        "icon_square": frac(square(r), 512, 128), "text_px": t, "text": frac(t, 512, 128),
        "outline": outline_points(h, src), "banner_px": rect(a)}


def pin(info):
    rgb = load("pin")
    solid = ~outside(rgb)
    s = tuple(v + PAD for v in frame_of(box(solid), (32, 32), 1, 0))
    col, a = down(padded(bleed(rgb, solid), PAD), padded(solid, PAD, False), s, (32, 32))
    info["pin"] = {"texture": "Pin", "size": [32, 32]}
    yield "Pin", tile(crisp(col, 0.4), a)


# ---------------------------------------------------------------- all of them

def build():
    info = {"how": "Rectangles are [left, top, right, bottom]; fractions of the texture's width and height, y down. "
                   "The openings are opaque, filled with the dark field: draw the icon ABOVE the frame's texture, "
                   "clipped by the mask, whose edge is the opening's own."}
    made = dict(ranks())
    for part in (shields, emblems, banner, pin):
        made.update(part(info))
    assert sorted(made) == sorted(SHIPS), "SHIPS does not name what is made"
    return made, info


def sheet_of(made, path):
    """Every texture as stored, over the window's ground."""
    cell, gap, across = 128, 12, 8
    tiles = sorted(made)
    rows = -(-len(tiles) // across)
    im = Image.new("RGBA", (across * (cell + gap) + gap, rows * (cell + gap) + gap), WINDOW + (255,))
    for i, name in enumerate(tiles):
        one = made[name].convert("RGBa")
        one.thumbnail((cell, cell), Image.LANCZOS)
        im.alpha_composite(one.convert("RGBA"), (gap + i % across * (cell + gap), gap + i // across * (cell + gap)))
    im.convert("RGB").save(path)


def stale(made):
    """The textures on disk that are not what is made now, and the files nothing here makes."""
    out = []
    for name, im in made.items():
        path = os.path.join(OUT, name + ".tga")
        if not os.path.exists(path):
            out.append(name + " (missing)")
            continue
        a, b = tga.rounded(im).astype(int), np.asarray(Image.open(path).convert("RGBA")).astype(int)
        if a.shape != b.shape or np.abs(a - b).max() > TOLERANCE:
            out.append(name)
    for file in sorted(os.listdir(OUT)) if os.path.isdir(OUT) else []:
        if file.removesuffix(".tga") not in made:
            out.append(file + " (nothing makes it)")
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--check", action="store_true", help="say whether the textures on disk are current, writing nothing")
    ap.add_argument("--sheet", metavar="FILE", help="also write a contact sheet there")
    args = ap.parse_args()
    made, info = build()
    if args.sheet:
        sheet_of(made, args.sheet)
    if args.check:
        wrong = stale(made)
        print("make_achievement_textures: " + ("not current: " + ", ".join(wrong) if wrong
                                               else "current (%d textures)" % len(made)))
        return 1 if wrong else 0
    os.makedirs(OUT, exist_ok=True)
    for name, im in made.items():
        tga.save(im, os.path.join(OUT, name + ".tga"))
    with open(os.path.join(ART, "pieces.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(info, f, indent=1)
        f.write("\n")
    print("make_achievement_textures: wrote %d textures to Modules/Achievements/Textures" % len(made))
    return 0


if __name__ == "__main__":
    sys.exit(main())
