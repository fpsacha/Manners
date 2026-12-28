"""The paintings behind the Player frame look (final-empty.jpg, badge.jpg).

    python art/looks/playerframe/prompt.py DIR          # the first, plain frame
    python art/looks/playerframe/prompt.py DIR REF      # over it: the knotted ring, the two bars, and the badge

Asked for by a player (issue 160): a look in the manner of the game's own player frame.
"""
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
PROMPT = (
    "A clean final game interface asset, hand-painted in the style of the 2004 World of Warcraft unit frames (the "
    "player frame of the original game). One single very wide, thin horizontal bar seen exactly from the front, perfectly "
    "level, on one completely flat uniform dark slate background, colour #20222a, with no shadow, glow or texture on it. "
    "At its left end a large perfectly ROUND portrait ring, a little taller than the bar: worn dark bronze and "
    "antique gold metal, bevelled, softly scratched, with a thin bright gold inner lip, round an empty, plain, very dark "
    "circle. Joined to the ring, a long bar whose frame is the same worn grey-bronze metal: a slim bevelled "
    "border with a fine dark outline and a soft gold highlight along the top edge, gently rounded at the right end. "
    "Inside the border one long, plain, empty, near-black well, completely even. Near the right end of the well one small "
    "blank rounded SQUARE key button of the same dark bronze with a slightly lighter blank dark face. At the foot of the "
    "portrait ring, a small empty round bronze level badge, dark inside. Sober, solid, familiar, old-school, no gems, no wings, "
    "no flames, no glowing light. The bar is perfectly straight and unchanging along its whole middle. The whole object fills "
    "about 88 percent of the picture's width and is centred, never touching the edges. No text, no letters, no numbers, no icon, "
    "no face, no health colours, no other object.")

# Over the plain frame, its own small badge taken off: the one kept is the first of these.
COMMON = ("One single very wide, thin horizontal bar seen exactly from the front, perfectly level, on one completely flat uniform dark slate background, colour #20222a, no shadow, glow or texture on the background. "
 "Same layout, same proportions and same positions as the reference picture: the round portrait ring at the left, the long bar joined to it, the small blank square key button near the right end. "
 "Inside the bar's border the long well is split, one above the other, into two long recessed channels of equal height like the health bar and the mana bar of a World of Warcraft unit frame: the upper channel is very dark "
 "translucent green glass, the lower channel very dark translucent blue glass, both deep, muted and nearly black so that white letters read on them, with a faint glossy highlight along the top edge of each; a very thin dark bronze line parts them. "
 "The two channels run on perfectly straight and even from the left end of the well to its right end, passing behind the key button. No text, no letters, no numbers, no icon, no face, no small level badge, no other object. ")
ORNATE = "Hand-painted World of Warcraft interface art, rich and heroic. The portrait ring is heavy antique gold and bronze with a deep bevel, an engraved band of small Warcraft knotwork round it and a bright polished gold inner lip; the bar's border is worn bronze with gold trim, with a small sculpted gold bracket where the ring grips the bar and a small matching one at the bar's right end. " + COMMON
BADGE = ("A clean final World of Warcraft interface asset, hand-painted: one small perfectly ROUND level badge seen exactly from the front, a thick bevelled ring of worn antique bronze and gold with a bright gold inner lip, round one flat, empty, very dark, almost black disc. "
 "Centred, filling 80 percent of the picture, on a completely flat uniform pure green (#00FF00) background with no shadow, glow or gradient. No text, no number, no other object.")


def paint(prefix, count, aspect, size, prompt, *more):
    subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "gemini.py"), "--out", sys.argv[1], "--prefix", prefix,
                           "--count", str(count), "--aspect", aspect, "--size", size, "--prompt", prompt, *more])


if __name__ == "__main__":
    if len(sys.argv) > 2:
        paint("ornate", 2, "21:9", "2K", ORNATE, "--ref", sys.argv[2])
        paint("badge", 2, "1:1", "1K", BADGE)
    else:
        paint("playerframe", 3, "21:9", "2K", PROMPT)
