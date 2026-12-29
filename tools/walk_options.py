"""Go through the options window step by step, as a player does, without the game.

    python tools/walk_options.py --class MAGE --out DIR login open "click Use these"

A new install logs in first ("login"); each step after it is one thing a player does, and
each gives a picture, DIR/01-login.png and on, with what the chat window said. The session
starts again on every run, so give every step from the first.

  open              type /manners
  slash WORDS       type /manners WORDS
  click WORDS       click the words on the screen (the whole of a label, or a part of it)
  at X Y            click at X Y of the last picture, in its own pixels
  type WORDS        type into the box that has the cursor, then Enter (click the box first)
  key K             press a key, while the window waits for one
  scroll N          the wheel, N units down the page (negative: up)
  wait N            N seconds go by

--screen draws the whole screen in the last picture, the prompt with it. Spell icons are
stand-ins.
"""
import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_options as ro  # noqa: E402
import render_prompt as rp  # noqa: E402


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0], epilog="steps: see the top of this file")
    ap.add_argument("--class", dest="cls", default="MAGE")
    ap.add_argument("--locale", default="")
    ap.add_argument("--out", required=True)
    ap.add_argument("--screen", action="store_true", help="the whole screen in the last picture")
    ap.add_argument("--last", action="store_true", help="only the last step's picture")
    ap.add_argument("steps", nargs="+")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    ro.use_faces(args.locale)
    R = ro.load(ro.ROOT, args.locale or None, args.cls, None)
    steps = args.steps if args.steps[0] == "login" else ["login"] + args.steps
    frame = None
    for n, step in enumerate(steps, 1):
        kind, _, arg = step.partition(" ")
        if kind == "at":
            x, y = (float(v) for v in re.findall(r"[-\d.]+", arg)[:2])
            # The picture's pixels to the screen's units, whose y runs up.
            arg = "%f %f" % (frame[0] + x / ro.PX, frame[3] - y / ro.PX)
        snap = rp.to_py(R["step"](kind, arg))
        last = n == len(steps)
        scene = ro.Scene(snap)
        whole = (0.0, 0.0, float(snap["screen"]["width"]), float(snap["screen"]["height"]))
        frame = whole if (args.screen and last) or not snap.get("window") else ro.window_frame(scene)
        path = os.path.join(args.out, "%02d-%s.png" % (n, re.sub(r"[^a-z0-9]+", "-", step.lower())[:40].strip("-")))
        if last or not args.last:
            ro.draw_scene(scene, ro.PX, frame=frame).save(path)
        print("%d. %s" % (n, step))
        if last or not args.last:
            print("   picture: %s" % path)
        for label, key in (("page", "page"), ("nothing happened", "said"), ("FAILED", "failed"), ("error", "firstError")):
            if snap.get(key):
                print("   %s: %s" % (label, snap[key]))
        for line in (snap.get("chat") or "").split("\n"):
            if line:
                print("   chat: %s" % ro.plain(line))
    return 0


if __name__ == "__main__":
    sys.exit(main())
