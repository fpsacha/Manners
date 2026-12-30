"""The row of fight cards as the addon draws it, without the game: a sheet of frames.

    python tools/render_cards.py OUT.png                       # the plain card and every frame
    python tools/render_cards.py OUT.png --frames plain --set "lit=1,3,6;pressed=1"
    python tools/render_cards.py OUT.png --frames plain,dragon --set "cards=10;lit=all;place=left"
    python tools/render_cards.py OUT.png --frames plain --set "lit=1;ring=1" --at 0.05,0.15,0.3

--set takes, parted by semicolons: cards, lit and pressed (which, counted from the first;
lit=all), place, size, words, ring, effects=calm|full. Drawn by tools/render_prompt.py's
renderer, with its limits.
"""
import argparse
import os

from PIL import Image, ImageDraw

import render_prompt as rp

FRAMES = ("plain,neon,halo,onyx,steel,gilded,sunburst,iron,bone,frostbite,crystal,dragon,thornwood,runestone,clockwork,"
          "flamering,felfire,arcanecircle,lightning")
TILES = {1001: ("Counterspell", (0.05, 0.02, 0.2), (0.6, 0.5, 1.0)), 1002: ("Blink", (0.3, 0.1, 0.35), (1.0, 0.9, 1.0)),
         1003: ("Ice Barrier", (0.02, 0.2, 0.2), (0.5, 1.0, 0.95)), 1004: ("Cold Snap", (0.02, 0.05, 0.3), (0.4, 0.7, 1.0)),
         1005: ("Evocation", (0.2, 0.08, 0.35), (0.9, 0.7, 1.0)), 1006: ("Mana gem", (0.4, 0.15, 0.03), (1.0, 0.8, 0.5))}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out")
    ap.add_argument("--frames", default=FRAMES)
    ap.add_argument("--set", default="", dest="settings")
    ap.add_argument("--at", default="0.4")
    ap.add_argument("--cols", type=int, default=3)
    ap.add_argument("--size", default="500x140", help="the view, in the game's units")
    ap.add_argument("--addon", default=rp.ROOT)
    args = ap.parse_args()
    rp.SPELL_ICONS.update(TILES)
    rp.TILE_W, rp.TILE_H = (int(v) for v in args.size.split("x"))
    R = rp.load_states(os.path.abspath(args.addon))
    driver = os.path.join(rp.ROOT, "tools", "render_cards.lua").replace("\\", "/")
    shots = []
    for frame in args.frames.split(","):
        for at in args.at.split(","):
            snap = rp.to_py(R.drive(driver, frame, args.settings, float(at)))
            if snap.get("errors"):
                raise SystemExit("%s: the addon threw: %s" % (frame, snap.get("firstError")))
            # The cards in the middle of the view.
            snap["lift"] = rp.TILE_H * 0.18
            img = rp.draw_state(snap, px=2 * rp.SUPER).convert("RGB")
            ImageDraw.Draw(img).text((8, 6), "%s %s" % (frame, at if "," in args.at else ""), fill="white",
                                     font=rp.get_font(20))
            shots.append(img)
    w, h = shots[0].size
    rows = (len(shots) + args.cols - 1) // args.cols
    sheet = Image.new("RGB", (w * args.cols, h * rows))
    for i, img in enumerate(shots):
        sheet.paste(img, ((i % args.cols) * w, (i // args.cols) * h))
    sheet.save(args.out)
    print(args.out, sheet.size)


if __name__ == "__main__":
    main()
