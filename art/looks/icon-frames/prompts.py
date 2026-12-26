"""The paintings behind the combat cards' icon frames (tools/make_icon_frames.py cuts them).

    python art/looks/icon-frames/prompts.py DIR [key ...]     # paints into DIR, one picture a key

`light` frames are painted on pure black (the game draws them ADD); the others on a flat key
colour that is cut out. The one kept of each is <key>.jpg beside this file.
"""
import concurrent.futures
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
SCRIPT = os.path.join(ROOT, "tools", "gemini.py")

SHAPE = {
    "square": "a perfectly SQUARE frame seen exactly from the front, with a large empty SQUARE opening in its"
              " middle, the opening about 56 percent of the picture's width",
    "round": "a perfectly ROUND ring seen exactly from the front, with a large empty perfectly CIRCULAR opening"
             " in its middle, the opening about 56 percent of the picture's width",
}
SOLID = ("A clean final game asset, hand-painted in the style of World of Warcraft's interface art: %s, made to go"
         " round a spell icon. %s Crisp readable silhouette, strong light from above, rich painted material, no thin"
         " fussy detail: it must read at 48 pixels. The opening in the middle and everything outside the frame are"
         " one completely flat, uniform, pure %s (%s) with no shadow, glow, gradient or texture on it. The frame is"
         " centred, symmetrical in weight, and fills about 84 percent of the picture without touching its edges."
         " No spell icon, no letters, no words, no numbers, no other object.")
LIGHT = ("A clean final game asset, a glowing spell effect in the style of World of Warcraft: %s, made only of light,"
         " to go round a spell icon. %s The opening in the middle and everything outside are PURE BLACK (#000000),"
         " flat, no smoke, no texture, no reflections; the glow fades to pure black well before the picture's edges."
         " Centred, even all round, fills about 80 percent of the picture. No spell icon, no letters, no words, no"
         " numbers, no other object.")
MAGENTA, GREEN = ("magenta", "#FF00FF"), ("green", "#00FF00")

FRAMES = {
    "gilded": ("square", GREEN, "Heavy polished gold with a bevelled inner lip, a small ruby set in the middle of the"
               " top edge and tiny gryphon-wing flourishes at the four corners: Stormwind's royal gilding."),
    "iron": ("square", GREEN, "Dark battered iron plate with big round rivets, four short spikes at the corners and a"
             " strip of red war paint across one edge: the Horde's Orgrimmar ironwork."),
    "onyx": ("square", GREEN, "A slim, simple, modern frame of glossy black stone with one fine bright silver line"
             " round the opening and gently rounded corners. Plain and elegant, no ornament at all."),
    "frostbite": ("square", MAGENTA, "Pale blue glacier ice, thick jagged ice shards growing outward from the corners,"
                  " a frosted inner edge: Icecrown."),
    "crystal": ("square", GREEN, "Faceted violet arcane crystal shards clustered at the corners over a slim silver"
                " frame, bright facets, Dalaran's magic."),
    "bone": ("square", GREEN, "Yellowed bones lashed together, a small skull in the middle of the top edge with faint"
             " icy blue eyes: the Scourge."),
    "steel": ("round", GREEN, "A slim, simple ring of brushed steel with one fine bright highlight and a dark inner"
              " lip. Plain and elegant, no ornament at all."),
    "sunburst": ("round", GREEN, "Polished gold, a ring of short bold sun rays all round, a warm white-gold inner"
                 " lip: the paladins of the Silver Hand."),
    "thornwood": ("round", MAGENTA, "A wreath of twisted living branches with fresh green leaves and three tiny pale"
                  " blossoms: the druids of Teldrassil."),
    "dragon": ("round", GREEN, "A bronze dragon coiled in a full circle, its head resting at the upper left, scales"
               " catching the light: the bronze dragonflight."),
    "clockwork": ("round", GREEN, "Brass clockwork: a bold toothed gear ring with copper pipes, small bolts and one"
                  " little glass pressure gauge at the bottom right: the gnomes of Gnomeregan."),
    "runestone": ("round", MAGENTA, "Weathered grey carved stone with eight large simple rune grooves glowing soft"
                  " blue: a shaman's standing stone."),
    "flamering": ("round", None, "A ring of living orange fire, tongues of flame licking outward all round, a"
                  " white-hot inner edge: a fire mage's ring of fire."),
    "felfire": ("round", None, "A ring of acid-green fel fire, flames curling outward all round, a pale yellow-green"
                " inner edge: a warlock's fel magic."),
    "arcanecircle": ("round", None, "A violet-pink magic circle: two thin bright concentric rings with simple"
                     " abstract arcane glyph shapes evenly spaced between them: a mage's summoning circle."),
    "lightning": ("square", None, "Crackling electric blue-white lightning running along a square, small forks"
                  " jumping outward, a bright straight inner edge: a shaman's lightning shield."),
}


def paint(out, key):
    shape, ground, words = FRAMES[key]
    if ground:
        prompt = SOLID % (SHAPE[shape], words, ground[0], ground[1])
    else:
        prompt = LIGHT % (SHAPE[shape], words)
    r = subprocess.run([sys.executable, SCRIPT, "--out", out, "--prefix", key, "--count", "2", "--aspect", "1:1",
                        "--size", "1K", "--prompt", prompt], capture_output=True, text=True)
    return key, (r.stdout + r.stderr).strip()[-300:]


if __name__ == "__main__":
    keys = sys.argv[2:] or list(FRAMES)
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        for key, said in pool.map(lambda k: paint(sys.argv[1], k), keys):
            print(key, said, flush=True)
