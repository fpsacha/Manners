"""The combat cards as the addon draws them, without the game: a sheet of looks.

    python tools/render_cards.py OUT.png                       # every icon look and three bars
    python tools/render_cards.py OUT.png --looks dragon,frost --set neonText=true,wordsSide=below
    python tools/render_cards.py OUT.png --looks neon --at 0.05,0.4,0.8     # a film strip
    python tools/render_cards.py OUT.png --addon OTHER_TREE    # an older build's cards

--set takes moments.* settings by name (cards=N: how many cards, effects=calm|full: the
prompt's effects). Drawn by tools/render_prompt.py's renderer, with its limits.
"""
import argparse
import os

from PIL import Image, ImageDraw

import render_prompt as rp

LOOKS = ("neon,halo,onyx,steel,gilded,sunburst,iron,bone,frostbite,crystal,dragon,thornwood,runestone,clockwork,"
         "flamering,felfire,arcanecircle,lightning,glass,frost,fel")
TILES = {1001: ("Pummel", (0.35, 0.10, 0.05), (1.0, 0.65, 0.3)), 1002: ("Shield Bash", (0.08, 0.2, 0.4), (0.6, 0.8, 1.0)),
         1003: ("Shield Wall", (0.3, 0.25, 0.05), (1.0, 0.9, 0.5)), 1004: ("Last Stand", (0.35, 0.03, 0.08), (1.0, 0.4, 0.4))}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out")
    ap.add_argument("--looks", default=LOOKS)
    ap.add_argument("--set", default="", dest="settings")
    ap.add_argument("--at", default="0.25")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--size", default="420x200", help="the view, in the game's units")
    ap.add_argument("--addon", default=rp.ROOT)
    args = ap.parse_args()
    rp.SPELL_ICONS.update(TILES)
    rp.TILE_W, rp.TILE_H = (int(v) for v in args.size.split("x"))
    R = rp.load_states(os.path.abspath(args.addon))
    driver = os.path.join(rp.ROOT, "tools", "render_cards.lua").replace("\\", "/")
    shots = []
    for look in args.looks.split(","):
        for at in args.at.split(","):
            snap = rp.to_py(R.drive(driver, look, args.settings, float(at)))
            if snap.get("errors"):
                raise SystemExit("%s: the addon threw: %s" % (look, snap.get("firstError")))
            # The cards in the middle of the view.
            snap["lift"] = rp.TILE_H * 0.32 - 22
            img = rp.draw_state(snap, px=2 * rp.SUPER).convert("RGB")
            ImageDraw.Draw(img).text((8, 6), "%s %s" % (look, at if "," in args.at else ""), fill="white",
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
