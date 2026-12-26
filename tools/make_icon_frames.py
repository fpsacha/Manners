"""The combat cards' icon frames: each painting cut out, squared on its opening, and measured.

    python tools/make_icon_frames.py            # Textures/Cards/Icon_<key>.tga, Looks/IconFrames.lua
    python tools/make_icon_frames.py --check    # are the shipped files current? exit 1 if not

THE SOURCES. art/looks/icon-frames/<key>.jpg, painted by prompts.py beside them: a frame
round an empty opening, on one flat key colour, or for the frames made of light on black.
Neither the paintings nor art/ ship.

WHAT IT DOES, for each:
  1. A solid frame: the key colour is unmixed (how much of it a pixel holds is its
     transparency) and its spill taken off the edges. A frame of light: black stays black,
     its floor taken off; the game adds it to what is behind.
  2. Measures the opening from its middle outward: the median radius of a round one, the
     median of each side of a square one.
  3. Crops a square centred on the opening that holds the whole frame, and scales it to SIZE.
  4. Writes the texture, and one row a frame in Looks/IconFrames.lua: the opening as fractions
     of the texture (the spell's icon fills it, LIP under the frame's edge), its shape, whether
     it is light, and its own glow's colour.

Needs Pillow and numpy.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art", "looks", "icon-frames")
OUT = os.path.join(ROOT, "Textures", "Cards")
LUA = os.path.join(ROOT, "Looks", "IconFrames.lua")

SIZE = 256
LIP = 0.012       # the icon under the frame's edge, as a share of the texture
PAD = 0.03        # room kept round the frame
FLOOR = 8         # a light frame's black
LINE = 110        # a light frame's inner line starts at this luminance (of 255)

# key: shape, ground (None for light), and how fast a lit one turns (seconds a turn, 0 still).
FRAMES = [
    ("onyx", "square", "green", 0), ("steel", "round", "green", 0),
    ("gilded", "square", "green", 0), ("sunburst", "round", "green", 0),
    ("iron", "square", "green", 0), ("bone", "square", "green", 0),
    ("frostbite", "square", "magenta", 0), ("crystal", "square", "green", 0),
    ("dragon", "round", "green", 0), ("thornwood", "round", "magenta", 0),
    ("runestone", "round", "magenta", 0), ("clockwork", "round", "green", 14),
    ("flamering", "round", None, 9), ("felfire", "round", None, 9),
    ("arcanecircle", "round", None, 16), ("lightning", "square", None, 0),
]


def unmix(rgb, ground):
    """(colour, alpha): the key colour taken out."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    spill = g - np.maximum(r, b) if ground == "green" else np.minimum(r, b) - g
    n = rgb.shape[0]
    border = np.concatenate([spill[:8].ravel(), spill[-8:].ravel(), spill[:, :8].ravel(), spill[:, -8:].ravel()])
    full = float(np.median(border))
    if full < 120:
        sys.exit("make_icon_frames: the painting is not on its flat %s" % ground)
    mid = float(np.median(spill[n // 2 - 8:n // 2 + 8, n // 2 - 8:n // 2 + 8]))
    if mid < full * 0.85:
        sys.exit("make_icon_frames: the middle is not open")
    alpha = 1.0 - np.clip((spill - 0.06 * full) / (0.80 * full), 0, 1)
    key = np.median(rgb[:8].reshape(-1, 3), axis=0)
    a = np.maximum(alpha, 0.02)[..., None]
    col = np.clip((rgb - (1 - alpha)[..., None] * key) / a, 0, 255)
    # What spill is left on the paint itself.
    if ground == "green":
        limit = np.maximum(col[..., 0], col[..., 2])
        # A green leaf is never on green: any green over the others is spill.
        col[..., 1] = np.minimum(col[..., 1], limit * 1.04)
    else:
        over = np.clip(np.minimum(col[..., 0], col[..., 2]) - col[..., 1], 0, None) * (alpha < 0.98)
        col[..., 0] -= over
        col[..., 2] -= over
    return col, alpha


def opening(solid, shape):
    """(cx, cy, half): the opening, in picture pixels. `solid`: True where the frame is."""
    n = solid.shape[0]
    cx = cy = n / 2.0
    half = 0.0

    def ray(ax, ay, dx, dy):
        for d in range(int(n * 0.12), n // 2):
            x, y = int(ax + dx * d), int(ay + dy * d)
            if not (0 <= x < n and 0 <= y < n) or solid[y, x]:
                return d
        return n // 2
    for _ in range(4):
        if shape == "round":
            t = np.linspace(0, 2 * np.pi, 361)[:-1]
            d = np.array([ray(cx, cy, np.cos(v), np.sin(v)) for v in t], float)
            cx += float(np.mean(d * np.cos(t)) * 2) * 0.8
            cy += float(np.mean(d * np.sin(t)) * 2) * 0.8
            half = float(np.median(d))
        else:
            span = [int(v * n) for v in np.linspace(-0.17, 0.17, 41)]
            left = np.median([ray(cx, cy + s, -1, 0) for s in span])
            right = np.median([ray(cx, cy + s, 1, 0) for s in span])
            up = np.median([ray(cx + s, cy, 0, -1) for s in span])
            down = np.median([ray(cx + s, cy, 0, 1) for s in span])
            cx += (right - left) / 2.0
            cy += (down - up) / 2.0
            half = (left + right + up + down) / 4.0
    return cx, cy, half


def build(key, shape, ground):
    rgb = np.asarray(Image.open(os.path.join(ART, key + ".jpg")).convert("RGB")).astype(np.float64)
    n = rgb.shape[0]
    if ground:
        col, alpha = unmix(rgb, ground)
        solid = alpha > 0.5
        seen = alpha > 0.12
    else:
        col = np.clip(rgb - FLOOR, 0, None) * (255.0 / (255.0 - FLOOR))
        lum = col @ np.array([0.30, 0.59, 0.11])
        solid = np.asarray(Image.fromarray(np.clip(col.max(axis=2), 0, 255).astype(np.uint8)).filter(
            ImageFilter.MedianFilter(3))) > LINE
        seen = lum > 10
        alpha = np.ones((n, n))
    cx, cy, half = opening(solid, shape)
    ys, xs = np.nonzero(seen)
    reach = max(np.percentile(np.abs(xs - cx), 99.95), np.percentile(np.abs(ys - cy), 99.95))
    side = reach * 2 * (1 + 2 * PAD)
    # Premultiplied while it is scaled, so no colour of the ground bleeds in.
    pre = np.dstack([col * alpha[..., None], alpha * 255])
    box = (cx - side / 2, cy - side / 2, cx + side / 2, cy + side / 2)
    out = np.dstack([np.asarray(Image.fromarray(pre[..., c].astype(np.float32), "F").transform(
        (SIZE * 2, SIZE * 2), Image.EXTENT, box, Image.BICUBIC).resize((SIZE, SIZE), Image.LANCZOS)) for c in range(4)])
    a = np.clip(out[..., 3], 0, 255)
    if ground:
        pic = out[..., :3] / np.maximum(a, 1)[..., None] * 255
        # The colour carried a little past the edge, for the game's own filtering.
        near = Image.fromarray(np.clip(pic, 0, 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))
        pic = np.where((a < 8)[..., None], np.asarray(near), pic)
        a = np.where(a < 5, 0, a)
    else:
        pic = out[..., :3]
        ramp = np.clip((0.5 - np.abs((np.arange(SIZE) + 0.5) / SIZE - 0.5)) / 0.05, 0, 1)
        pic = pic * ramp[:, None, None] * ramp[None, :, None]
        a = np.full_like(a, 255)
    rgba = np.dstack([np.clip(pic + 0.5, 0, 255), a + 0.5]).clip(0, 255).astype(np.uint8)
    # Its own glow: the most coloured of what it is painted in, taken to full brightness.
    flat = rgb[seen & (alpha > 0.9)] if ground else col[lum > 40]
    weight = (flat.max(axis=1) - flat.min(axis=1)) * flat.max(axis=1) + 1
    tone = (flat * weight[:, None]).sum(axis=0) / weight.sum()
    tone = tone / max(tone.max(), 1)
    lip = half / side + LIP
    return tga.data(rgba), (0.5 - lip, 0.5 + lip), tone


HEAD = """-- Manners -- the icon frames of the combat cards. GENERATED by tools/make_icon_frames.py from
-- the paintings in art/looks/icon-frames: never edited. Each row: `lo` and `hi`, the opening's
-- edges as fractions of the texture on both axes (the spell's icon fills it); round, the icon
-- is cut to a circle; light, drawn with ADD blending; glow, its own glow's colour; turn, the
-- seconds a lit one takes to turn once; bare, the card is the opening alone and the light
-- spills out round it.

local _, ns = ...

ns.Looks.ICON_FRAMES = {
	-- Neon and Halo: tools/make_neon_card.py and make_halo_card.py cut and measure these two.
	neon = { file = "Card_neon", lo = 0.1708, hi = 0.8301, light = true, bare = true, glow = { 1.00, 0.12, 0.10 } },
	halo = { file = "Card_halo", lo = 0.1171, hi = 0.8837, light = true, bare = true, glow = { 1.00, 0.70, 0.25 } },
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="say whether the shipped files are current")
    args = ap.parse_args()
    files, rows = {}, []
    for key, shape, ground, turn in FRAMES:
        data, (lo, hi), tone = build(key, shape, ground)
        files[os.path.join(OUT, "Icon_%s.tga" % key)] = data
        rows.append("\t%s = { lo = %.4f, hi = %.4f,%s%s glow = { %.2f, %.2f, %.2f }%s },\n" % (
            key, lo, hi, " round = true," if shape == "round" else "", " light = true," if not ground else "",
            tone[0], tone[1], tone[2], ", turn = %d" % turn if turn else ""))
    files[LUA] = (HEAD + "".join(rows) + "}\n").encode()
    stale = 0
    for path, data in files.items():
        if args.check:
            if not os.path.exists(path) or open(path, "rb").read() != data:
                print("stale: " + os.path.relpath(path, ROOT))
                stale += 1
        else:
            with open(path, "wb") as f:
                f.write(data)
    if not stale:
        print("icon frames: %d %s" % (len(FRAMES), "current" if args.check else "written"))
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
