"""The moving art of the painted looks: paintings of what grows and burns, cut into the sheets the game steps through.

    python tools/make_painted_sheets.py            # write them all
    python tools/make_painted_sheets.py --check    # are the shipped files current? exit 1 if not

A look's frame is one painting (tools/make_painted_look.py). What moves on it was still
the drawn art of before, and stood on the painting like stickers. These are painted in
the paintings' own hand (art/looks/<key>/, on flat black, not shipped), and only cut,
scaled and turned here; Earlier art keeps the drawn sheets.

  Ebon_PaintFlame, Ebon_PaintHeart   art/looks/ebon/flame.jpg: eight flames, each open
      below where the skull's dome stands. Greys, the reason's colour laid over them. The
      heart is the hot middle of the same frames, for a paler colour over the first.
      256 x 128, 4 by 2 frames.
  Wild_PaintVineA, Wild_PaintVineB   art/looks/wild/vine.jpg: one vine, its near half and
      its far half, each growing from the left. 256 x 256, 2 by 8 frames.
  Wild_PaintBlossomA, B, C           art/looks/wild/blossom.jpg: one blossom from bud to
      open, turned three ways, so that three in a row are not one flower three times.
      128 x 128, 4 by 4 frames.
  Frost_PaintFlake                   art/looks/frost/flake.jpg: a crystal of ice growing.
      256 x 256, 4 by 4 frames.
  Warchief_PaintSoot                 the drawn Warchief_Soot in white, to be coloured as
      the painted well behind the words.

The numbers the looks place these by are in their own files: Ebon's PAINT (ARCH below is
where the flame's hollow lies in a frame), Wild's PAINT.stem (STEM below).

--check rebuilds everything in memory and compares. Deterministic on one machine.
Needs Pillow, numpy and scipy.
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

import tga

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "art", "looks")
OUT = os.path.join(ROOT, "Textures")

# The flame's frames: a square of SIDE picture pixels each, the top of its hollow brought to
# ARCH of the frame's height and its middle to the frame's (HOLLOW: the hollow's
# middle in a cell of the picture, the same in all eight).
SIDE, ARCH, HOLLOW = 768, 0.61, 345
# The vine's stem lies this far down a frame; the vine is taken from this far along the
# picture to its end, and is this much of that length tall (Wild's PAINT.vine); and a
# touch of the painted frame's own warm green, for it came out greyer.
STEM, VINE_FROM, VINE_TALL = 0.58, 0.20, 1 / 6
VINE_GREEN = (1.10, 1.22, 0.86)
# The soft front a half of the vine grows by, as a share of the half.
FRONT = 0.16
# Which of the four stages each frame of a blossom shows, and how large.
STAGES = [(0, 0.55), (0, 0.70), (0, 0.85), (0, 1.0), (1, 0.75), (1, 0.85), (1, 0.93), (1, 1.0),
          (2, 0.84), (2, 0.92), (2, 1.0), (3, 0.80), (3, 0.88), (3, 0.94), (3, 0.98), (3, 1.0)]
TURNS = {"A": 14, "B": -58, "C": 131}
# How a flake grows: its size in each frame, against the last.
FLAKE = [0.10, 0.16, 0.24, 0.33, 0.42, 0.51, 0.59, 0.67, 0.74, 0.80, 0.86, 0.90, 0.94, 0.97, 0.99, 1.0]


def picture(*path):
    with Image.open(os.path.join(ART, *path)) as im:
        return np.asarray(im.convert("RGB"), np.float32)


def cut_out(rgb):
    """A painting on flat black as premultiplied RGBA, 0 to 1: the black joined to the border
    goes, a dark fold inside stays."""
    top = ndimage.gaussian_filter(rgb.max(axis=2), 1.0)
    lab, _ = ndimage.label(top < 26)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    out = np.isin(lab, edge[edge > 0])
    alpha = np.where(out, 0.0, 1.0).astype(np.float32)
    # The rim of the paint is mixed with the black round it: one pixel in, then soft.
    alpha = ndimage.gaussian_filter(ndimage.grey_erosion(alpha, 3), 0.8)
    return np.dstack([rgb / 255 * alpha[..., None], alpha])


def scaled(pre, w, h):
    w, h = max(1, int(round(w))), max(1, int(round(h)))
    return np.stack([np.asarray(Image.fromarray(pre[..., i], "F").resize((w, h), Image.LANCZOS)) for i in range(4)], -1)


def centred(pre, side):
    """What is painted, in the middle of a square `side` pixels across."""
    ys, xs = np.where(pre[..., 3] > 0.2)
    piece = pre[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    out = np.zeros((side, side, 4), np.float32)
    h, w = piece.shape[:2]
    y, x = (side - h) // 2, (side - w) // 2
    out[y:y + h, x:x + w] = piece
    return out


def cell(pre, size, n):
    """A square painting drawn `size` (0 to 1) of an n x n frame, in its middle."""
    side = max(2, int(round(n * size)))
    out = np.zeros((n, n, 4), np.float32)
    a = (n - side) // 2
    out[a:a + side, a:a + side] = scaled(pre, side, side)
    return out


def sheet(frames, cols):
    rows = [np.concatenate(frames[i:i + cols], axis=1) for i in range(0, len(frames), cols)]
    return np.concatenate(rows, axis=0)


def finish(pre):
    """Premultiplied floats as the straight RGBA a texture holds: under nothing, the
    nearest paint's colour, so a filtered edge takes no black in."""
    a = np.clip(pre[..., 3], 0, 1)
    colour = np.clip(pre[..., :3] / np.maximum(a[..., None], 1e-3), 0, 1)
    _, (iy, ix) = ndimage.distance_transform_edt(a < 0.05, return_indices=True)
    colour = colour[iy, ix]
    a = np.where(a < 0.004, 0, a)
    return np.round(np.dstack([colour, a]) * 255).astype(np.uint8)


def flames():
    lum = picture("ebon", "flame.jpg").max(axis=2) / 255
    ch, cw = lum.shape[0] // 2, lum.shape[1] // 4
    flame, heart = [], []
    for i in range(8):
        y0, x0 = i // 4 * ch, i % 4 * cw
        c = lum[y0:y0 + ch, x0:x0 + cw]
        # The hollow's top: up from its dark middle to the first light.
        y = int(ch * 0.78)
        while c[y, HOLLOW - 8:HOLLOW + 8].mean() < 0.35:
            y -= 1
        frame = np.zeros((SIDE, SIDE), np.float32)
        dx, dy = SIDE // 2 - HOLLOW, int(round(SIDE * ARCH)) - y
        for ty in range(SIDE):
            if 0 <= ty - dy < ch:
                frame[ty, dx:dx + cw] = c[ty - dy]
        # Nothing touches a frame's edge, where the next one would show.
        n = np.arange(SIDE, dtype=np.float32) + 0.5
        fade = np.clip(np.minimum(n, SIDE - n) / (SIDE * 0.07), 0, 1)
        frame = np.clip((frame - 0.03) / 0.97, 0, 1) * np.outer(fade, fade)
        for out, light, alpha in ((flame, 0.62 + 0.38 * frame, frame ** 0.7),
                                  (heart, np.ones_like(frame), np.clip((frame - 0.60) / 0.35, 0, 1) * 0.9)):
            pre = np.dstack([light * alpha] * 3 + [alpha]).astype(np.float32)
            out.append(np.clip(scaled(pre, 64, 64), 0, 1))
    return {"Ebon/Ebon_PaintFlame": sheet(flame, 4), "Ebon/Ebon_PaintHeart": sheet(heart, 4)}


def vines():
    pre = cut_out(np.clip(picture("wild", "vine.jpg") * np.array(VINE_GREEN, np.float32), 0, 255))
    pre = pre[:, int(pre.shape[1] * VINE_FROM):]
    w = pre.shape[1]
    tall = int(round(w * VINE_TALL))
    # The stem runs the whole way, a leaf does not: the row with the most paint on it.
    rows = pre[..., 3].sum(axis=1)
    stem = int(np.argmax(ndimage.gaussian_filter1d(rows, w * 0.006)))
    top = stem - int(round(tall * STEM))
    strip = pre[top:top + tall]
    # Its near end is cut, not grown: tapered away.
    strip = strip * np.clip(np.arange(w) / (w * 0.02), 0, 1)[None, :, None].astype(np.float32)
    small = np.clip(scaled(strip, 256, 32), 0, 1)
    out = {}
    for name, half in (("A", small[:, :128]), ("B", small[:, 128:])):
        x = (np.arange(128) + 0.5) / 128
        frames = []
        for f in range(16):
            at = (f + 1) / 16 * (1 + FRONT)
            frames.append(half * np.clip((at - x) / FRONT, 0, 1)[None, :, None].astype(np.float32))
        out["Wild/Wild_PaintVine" + name] = sheet(frames, 2)
    return out


def blossoms():
    pre = cut_out(picture("wild", "blossom.jpg"))
    h, w = pre.shape[0] // 2, pre.shape[1] // 2
    side = int(max(h, w) * 0.86)
    stages = [centred(pre[i // 2 * h:(i // 2 + 1) * h, i % 2 * w:(i % 2 + 1) * w], side) for i in range(4)]
    out = {}
    for name, turn in TURNS.items():
        turned = [np.clip(ndimage.rotate(s, turn, reshape=False, order=1), 0, 1) for s in stages]
        frames = [cell(turned[stage], size, 32) for stage, size in STAGES]
        out["Wild/Wild_PaintBlossom" + name] = sheet([np.clip(f, 0, 1) for f in frames], 4)
    return out


def flake():
    pre = cut_out(picture("frost", "flake.jpg"))
    whole = centred(pre, int(max(pre.shape[:2]) * 1.02))
    # Turned a little, as the painting's own light has it: an icon stands straight.
    whole = np.clip(ndimage.rotate(whole, 11, reshape=False, order=1), 0, 1)
    return {"Frost/Frost_PaintFlake": sheet([np.clip(cell(whole, s, 64), 0, 1) for s in FLAKE], 4)}


def soot():
    with Image.open(os.path.join(OUT, "Warchief", "Warchief_Soot.tga")) as im:
        a = np.array(im.convert("RGBA"))
    a[..., :3] = 255
    return {"Warchief/Warchief_PaintSoot": a}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="say whether the shipped files are current")
    args = ap.parse_args()
    stale = 0
    for make in (flames, vines, blossoms, flake, soot):
        for name, made in make().items():
            body = tga.data(made if made.dtype == np.uint8 else finish(made))
            path = os.path.join(OUT, *name.split("/")) + ".tga"
            if args.check:
                try:
                    with open(path, "rb") as f:
                        same = f.read() == body
                except OSError:
                    same = False
                if not same:
                    print("  Textures/%s.tga is not what its painting gives" % name)
                    stale += 1
            else:
                with open(path, "wb") as f:
                    f.write(body)
                print("  Textures/%s.tga" % name)
    if args.check:
        print("run python tools/make_painted_sheets.py" if stale else "the painted sheets are current")
    return 1 if stale else 0


if __name__ == "__main__":
    sys.exit(main())
