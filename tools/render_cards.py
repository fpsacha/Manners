"""The row of fight cards as the addon draws it, without the game: a sheet of frames.

    python tools/render_cards.py OUT.png                       # the plain card and every frame
    python tools/render_cards.py OUT.png --frames plain --set "lit=1,3,6;pressed=1"
    python tools/render_cards.py OUT.png --frames plain,dragon --set "cards=10;lit=all;place=left"
    python tools/render_cards.py OUT.png --frames plain --set "lit=1;ring=1" --at 0.05,0.15,0.3
    python tools/render_cards.py OUT.png --frames plain,neon --set "own=up;cards=2"  # the game's calm tile
    python tools/render_cards.py OUT.png --scene move --set "layout=owner;others=true;act=pull"  # the move screen
    python tools/render_cards.py OUT.png --scene try --at 1,2,4,5.85                # Try it, seconds in
    python tools/render_cards.py OUT.png --scene fight                              # the four moments

--set takes, parted by semicolons: cards, lit and pressed (which, counted from the first;
lit=all), place, size, words, font, ring, effects=calm|full, own=up|gone. A scene is the whole screen:
the pull, one needed, three needed, one pressed; `--world PICTURE` puts one behind it, and `--window X,Y`
says that one pixel of it is one unit, the middle of the game's screen at x X and its top edge at Y (a part
of the screen may lie past the picture): the drawing then has the picture's own size. `--hand PICTURE` draws
a hand where the pointer is. `--icons DIR` reads real spell icons, named as in TILES, from a folder of your own. The move screen takes `layout`
(owner, row, over), `act` (first, rest, only, chosen, one, pull,
drag, line, corner, onecorner, side, over, ask, try, rope, several, all, grip, grab), `cards`, `others`, `size`, `gap`, `undo=1` (something changed before). Drawn by tools/render_prompt.py's
renderer, with its limits.
"""
import argparse
import os

from PIL import Image, ImageDraw, ImageOps

import render_prompt as rp

FRAMES = ("plain,neon,halo,onyx,steel,gilded,sunburst,iron,bone,frostbite,crystal,dragon,thornwood,runestone,clockwork,"
          "flamering,felfire,arcanecircle,lightning")
TILES = {1001: ("Counterspell", (0.05, 0.02, 0.2), (0.6, 0.5, 1.0)), 1002: ("Blink", (0.3, 0.1, 0.35), (1.0, 0.9, 1.0)),
         1003: ("Ice Barrier", (0.02, 0.2, 0.2), (0.5, 1.0, 0.95)), 1004: ("Cold Snap", (0.02, 0.05, 0.3), (0.4, 0.7, 1.0)),
         1005: ("Evocation", (0.2, 0.08, 0.35), (0.9, 0.7, 1.0)), 1006: ("Mana gem", (0.4, 0.15, 0.03), (1.0, 0.8, 0.5))}

# The game's letters are about a seventh wider than those render_prompt.py stands in for them
# with (measured on a player's own picture, 30 December 2026: "Cursed" at 13 points is 46 wide,
# Candara's is 38), and so its pictures showed words whole that the game cut. Verdana's are as
# wide as the game's to a few hundredths. Another of the fonts a player may pick, to see it:
# --set "font=Cinzel".
AS_WIDE = [r"C:\Windows\Fonts\verdana.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]

MOMENTS = [("At the pull", "lit=none"), ("One needed", "lit=1"), ("Three needed", "lit=1,3,6"),
           ("Just pressed", "lit=1,3,6;pressed=1")]


def two_lines():
    """A word written on two lines is measured and drawn so: render_prompt.py knows one."""
    size, draw = rp.Tree.text_size, rp.draw_text

    def lines(r):
        return [dict(r, text=line) for line in str(r.get("text") or "").split("\n")]

    def text_size(self, r):
        each = [size(self, one) for one in lines(r)]
        return max(w for w, _ in each), sum(h for _, h in each)

    def draw_text(canvas, tree, r, box, *more, **named):
        each = lines(r)
        x0, y0, x1, y1 = box
        high = (y1 - y0) / len(each)
        for i, one in enumerate(each):
            draw(canvas, tree, one, (x0, y0 + i * high, x1, y0 + (i + 1) * high), *more, **named)
    rp.Tree.text_size, rp.draw_text = text_size, draw_text


def game_icons():
    """The game's own icons by their file id, where MANNERS_GAME_ART has them."""
    drawn, folder = rp.icon_tile, os.environ.get("MANNERS_GAME_ART") or ""

    def tile(file, w, h):
        path = os.path.join(folder, "icon~%d.png" % file)
        if not folder or not os.path.exists(path):
            return drawn(file, w, h)
        img = Image.open(path).convert("RGB").resize((max(1, w), max(1, h)), Image.LANCZOS)
        return rp.np.asarray(img).astype(rp.np.float32) / 255
    rp.icon_tile = tile
    # And those named by their path, as a bag or an achievement's are.
    read = rp.load_image_file

    def load(file):
        path = os.path.join(folder, str(file).lower().replace("\\", "~") + ".png")
        if folder and str(file).lower().startswith("interface\\icons\\") and os.path.exists(path):
            return rp.np.asarray(Image.open(path).convert("RGBA")).astype(rp.np.float32) / 255
        return read(file)
    rp.load_image_file = load


def real_icons(folder):
    """Spell icons from pictures in `folder`, where there is one for the spell."""
    drawn = rp.icon_tile

    def tile(file, w, h):
        name = TILES.get(file, ("",))[0].lower().replace(" ", "")
        path = os.path.join(folder, name + ".png")
        if not name or not os.path.exists(path):
            return drawn(file, w, h)
        img = Image.open(path).convert("RGB").resize((max(1, w), max(1, h)), Image.LANCZOS)
        return rp.np.asarray(img).astype(rp.np.float32) / 255
    rp.icon_tile = tile


def on_window(snap, world, window, hand):
    """The whole screen drawn over the picture a player took of it: `window`, the middle of
    the game's screen in the picture and its top edge."""
    behind = Image.open(world).convert("RGB")
    middle, top = window
    wide, high = snap["screen"]["width"], snap["screen"]["height"]
    left = int(middle - wide / 2)
    rp.TILE_W, rp.TILE_H = wide, high
    snap["lift"], snap["backdrop"] = high * 0.82 - 22 - 322, None
    paint = rp.Canvas.backdrop

    def put(self, kind=None, seed=7):
        page = Image.new("RGB", (wide, high))
        page.paste(behind, (-left, -top))
        self.rgb[:] = rp.np.asarray(page.resize((self.w, self.h), Image.LANCZOS)).astype(rp.np.float32) / 255
    rp.Canvas.backdrop = put
    try:
        drawn = rp.draw_state(snap, px=rp.SUPER).convert("RGB")
    finally:
        rp.Canvas.backdrop = paint
    out = behind.copy()
    out.paste(drawn, (left, top))
    if hand:
        at = snap["cursor"]
        cursor = Image.open(hand).convert("RGBA").resize((32, 32), Image.LANCZOS)
        out.paste(cursor, (int(middle + at["x"]), int(top + high / 2 - at["y"])), cursor)
    return out


def whole_screen(snap, world):
    """The whole screen, on a picture of the world if there is one, with two action bars."""
    rp.TILE_W, rp.TILE_H = snap["screen"]["width"], snap["screen"]["height"]
    # draw_state looks a little above the middle of the view, which is 322 up.
    snap["lift"] = rp.TILE_H * 0.82 - 22 - 322
    snap["backdrop"] = None
    behind = rp.Canvas.backdrop

    def put(self, kind=None, seed=7):
        behind(self, kind, seed)
        h, w = self.rgb.shape[:2]
        if world:
            self.rgb[:] = rp.np.asarray(ImageOps.fit(Image.open(world).convert("RGBA"), (w, h)).convert("RGB")).astype(rp.np.float32) / 255
        px = h / rp.TILE_H
        for line in (0, 1):
            for i in range(12):
                x, y = (rp.TILE_W / 2 - 250 + i * 42) * px, h - (52 + line * 42) * px
                self.rgb[int(y):int(y + 37 * px), int(x):int(x + 37 * px)] = (0.05, 0.07, 0.12)
    rp.Canvas.backdrop = put
    try:
        return rp.draw_state(snap, px=2).convert("RGB")
    finally:
        rp.Canvas.backdrop = behind


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out")
    ap.add_argument("--frames", default=FRAMES)
    ap.add_argument("--set", default="", dest="settings")
    ap.add_argument("--at", default="0.4")
    ap.add_argument("--cols", type=int, default=3)
    ap.add_argument("--size", default="500x140", help="the view, in the game's units")
    ap.add_argument("--scene", choices=("move", "fight", "try"))
    ap.add_argument("--world")
    ap.add_argument("--window", help="X,Y in --world: the middle of the game's screen and its top edge")
    ap.add_argument("--hand", help="a picture of the pointer, drawn where it is")
    ap.add_argument("--icons")
    ap.add_argument("--addon", default=rp.ROOT)
    ap.add_argument("--locale")
    args = ap.parse_args()
    rp.SPELL_ICONS.update(TILES)
    rp.FONT_CANDIDATES[:0] = AS_WIDE
    two_lines()
    rp.TILE_W, rp.TILE_H = (int(v) for v in args.size.split("x"))
    R = rp.load_states(os.path.abspath(args.addon), args.locale)
    game_icons()
    driver = os.path.join(rp.ROOT, "tools", "render_cards.lua").replace("\\", "/")
    if args.icons:
        real_icons(args.icons)
    shots = []
    if args.scene:
        frame = "plain" if args.frames == FRAMES else args.frames
        takes = [(title, settings, 0.4) for title, settings in MOMENTS]
        if args.scene != "fight":
            takes = [("", "", float(at)) for at in args.at.split(",")]
        window = tuple(int(v) for v in args.window.split(",")) if args.window else None
        if window:
            if not args.world:
                ap.error("--window needs --world")
            with Image.open(args.world) as im:
                args.settings += ";screen=%dx%d" % (2 * max(window[0], im.width - window[0]), im.height - window[1])
        for title, settings, at in takes:
            snap = rp.to_py(R.drive(driver, frame, ";".join(filter(None, ["scene=" + args.scene, settings, args.settings])), at))
            if snap.get("errors"):
                raise SystemExit("the addon threw: %s" % snap.get("firstError"))
            img = on_window(snap, args.world, window, args.hand) if window else whole_screen(snap, args.world)
            ImageDraw.Draw(img).text((24, 20), title, fill="white", font=rp.get_font(34))
            shots.append(img)
        args.cols = min(2, len(shots))
        args.frames = ""
    for frame in filter(None, args.frames.split(",")):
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
