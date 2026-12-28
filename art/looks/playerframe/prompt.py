"""The painting behind the Player frame look (final-empty.jpg).

    python art/looks/playerframe/prompt.py DIR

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

# The one kept (the third) had its badge taken off in a second pass: the icon lay over its rim.
SECOND = (
    "The same picture, unchanged in every way, except that the small round level badge at the lower left of the portrait "
    "ring is gone: the ring's worn bronze metal and its thin gold inner lip carry on there, whole and even all round. Same size, same "
    "place, same colours, same flat dark slate background. Nothing else added.")

if __name__ == "__main__":
    if len(sys.argv) > 2:  # DIR REF: the second pass over the picture kept
        subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "gemini.py"), "--out", sys.argv[1],
                               "--prefix", "whole", "--count", "2", "--aspect", "21:9", "--size", "2K",
                               "--ref", sys.argv[2], "--prompt", SECOND])
        sys.exit(0)
    subprocess.check_call([sys.executable, os.path.join(ROOT, "tools", "gemini.py"), "--out", sys.argv[1],
                           "--prefix", "playerframe", "--count", "3", "--aspect", "21:9", "--size", "2K",
                           "--prompt", PROMPT])
