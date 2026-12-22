"""Make each look's card picture with a transparent background.

The look gallery's pictures (Textures/Previews/Preview_<key>.tga, from
make_look_previews.py) are framed on the gallery's slate backdrop, which is
right for a card in the options window and wrong for the combat prompt, which
stands over the world: it showed as a grey box round the look. This draws every
look twice, the same way, over flat black and over flat white, and works out
from the two how much of each pixel is the look (alpha) and its colour, then
writes Textures/Cards/Card_<key>[_earlier].tga at the same size, so every
place the preview's icon and lines were recorded (Looks/Previews.lua) still
holds. Modules/Combat/MomentsCard.lua wears these.

A card holds other words than the prompt did, and in a fight, so what was measured
on the prompt's words or belongs to a favour alone is changed first (DRESS): the
backing under words on nothing runs to the end of the lines' room, and Warchief's
crest and its soot, Glass's running sparks, the snowflakes, the vine and its flowers, and whatever drifts
over a look at rest are left out.

    python tools/make_card_cutouts.py           write them
    python tools/make_card_cutouts.py k1 k2     only these looks'
    python tools/make_card_cutouts.py --check   are the shipped cards what is drawn now? (draws; exit 1 if not)
"""
import argparse
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_look_previews as mlp  # noqa: E402
import tga  # noqa: E402

OUT = os.path.join(mlp.ROOT, "Textures", "Cards")
# What a look keeps on `self` that a card leaves out: frames, textures or lists of them.
DRESS = """
local LEFT_OUT = {
	warchief = { "sootFrame", "crest", "crestGlow", "crestHot", "coalA", "coalB" },
	frost = { "rimeFrame" },
	wild = { "vineFrame" },
	glass = { "ants" },
}
return function(ns)
	local key = ns.db.profile.prompt.style
	-- (Framed, minimal and glass are Prompt/Panel.lua's own, each with a dress over it.)
	local look = ns.Looks.Get(key) or ns.Looks.Dress(key)
	if not look then return end
	for _, field in ipairs(LEFT_OUT[key] or {}) do
		local held = look[field]
		if type(held) ~= "table" then error(key .. " has no " .. field) end
		if held.Hide then held = { held } end
		for _, region in ipairs(held) do region:Hide() end
	end
	-- What drifts, falls or runs along it at rest: a still of it is a speck.
	if look.idleFrame then look.idleFrame:Hide() end
	if look.backed and look.PlaceBacking then look:PlaceBacking(look.backMost) end
end
"""
# The square looks' cards, paintings of their own (make_neon_card.py, make_halo_card.py).
SQUARES = {"Card_neon.tga", "Card_halo.tga"}
# A pixel that differs by more than this (of 255) from the shipped card's, and how many
# of them make it an old one: another machine's rounding is neither.
APART, MANY = 12, 40


def cutout(rp, snap, skip):
    """The look's picture with its true alpha: drawn over black and over white."""
    from PIL import Image

    shots = []
    for kind in ("black", "white"):
        snap["backdrop"] = kind
        shots.append(np.asarray(mlp.picture(rp, snap, skip).convert("RGB")).astype(np.float32) / 255)
    snap["backdrop"] = None
    black, white = shots
    # Over black a pixel is a*c, over white a*c + (1 - a): their difference is 1 - a.
    alpha = np.clip(1.0 - (white - black).mean(axis=2), 0.0, 1.0)
    colour = np.where(alpha[..., None] > 1e-3, black / np.maximum(alpha[..., None], 1e-3), 0.0)
    rgba = np.dstack([np.clip(colour, 0, 1), alpha])
    return Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA")


def drawn(rp, key, late):
    """A look's card as it is drawn now, and the box of its icon's tile (in pixels),
    where the renderer writes initials that the live icon covers."""
    snap = mlp.to_py(mlp.states(key, earlier=late)["run"](mlp.STATE, None, DRESS))
    snap["look"] = key
    lines = mlp.texts({key: snap}, earlier=late)
    image = cutout(rp, snap, mlp.hidden(snap, lines.get(key)))
    tile = mlp.icon_entry(snap)
    w, h = mlp.SIZE
    return image, tile and (int(tile["l"] * w) - 1, int(tile["t"] * h) - 1, int(tile["r"] * w) + 2, int(tile["b"] * h) + 2)


def current(image, tile, path):
    """Is the file what is drawn now? Compared as it looks over a ground, so the
    colour of a clear pixel counts for nothing; the icon's tile not at all."""
    from PIL import Image

    if not os.path.exists(path):
        return False
    with Image.open(path) as im:
        held = np.asarray(im.convert("RGBA")).astype(np.float32)
    now = np.asarray(image).astype(np.float32)
    if held.shape != now.shape:
        return False
    a, b = (np.dstack([v[..., :3] * v[..., 3:] / 255, v[..., 3:]]) for v in (held, now))
    apart = np.abs(a - b).max(axis=2) > APART
    if tile:
        apart[max(0, tile[1]):tile[3], max(0, tile[0]):tile[2]] = False
    return int(apart.sum()) <= MANY


def names(keys, earlier):
    return ["Card_%s.tga" % k for k in keys] + ["Card_%s%s.tga" % (k, mlp.EARLIER) for k in earlier]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("looks", nargs="*", help="only these looks (default: every one)")
    ap.add_argument("--check", action="store_true", help="say whether the shipped cards are what is drawn now")
    args = ap.parse_args()
    keys, earlier = mlp.registry()
    unknown = set(args.looks) - set(keys)
    if unknown:
        ap.error("no such look: " + ", ".join(sorted(unknown)))
    rp = mlp.renderer()
    old = 0
    for group, late in ((keys, False), (earlier, True)):
        for key in group:
            if args.looks and key not in args.looks:
                continue
            name = "Card_%s%s.tga" % (key, mlp.EARLIER if late else "")
            image, tile = drawn(rp, key, late)
            if not args.check:
                tga.save(image, os.path.join(OUT, name))
                print("  Textures/Cards/" + name)
            elif not current(image, tile, os.path.join(OUT, name)):
                old += 1
                print("  Textures/Cards/%s is not what is drawn now" % name)
    if args.check:
        print("run python tools/make_card_cutouts.py" if old else "the cards are current")
        return 1 if old else 0
    wanted = set(names(keys, earlier)) | SQUARES
    for name in sorted(os.listdir(OUT)):
        if name.startswith("Card_") and name.endswith(".tga") and name not in wanted:
            os.remove(os.path.join(OUT, name))
            print("  removed %s, which belongs to no look" % name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
