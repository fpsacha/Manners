import os, subprocess, sys

# python art/looks/halo-card/prompt.py DIR: the pictures go into DIR.
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
SCRIPT = os.path.join(ROOT, "tools", "gemini.py")
OUT = sys.argv[1]

PROMPT = (
    "A clean final game asset: a square frame made only of soft warm golden light, for a spell icon in a"
    " fantasy game. One thin, elegant golden line, perfectly straight and square, with gently rounded corners,"
    " a soft warm near-white core, and a delicate even golden glow fading outward from the line and faintly"
    " inward. Understated and calm, not neon, not harsh: like candlelight on gilded trim. The four corners are"
    " very slightly brighter. The background everywhere, inside and outside the frame, is PURE BLACK (#000000),"
    " flat, with no texture, no vignette, no reflections. The frame is centred and fills about 70 percent of the"
    " picture, the glow fading to pure black well before the picture's edges. Perfectly symmetrical. No letters,"
    " words, numbers, symbols, ornaments, flames or sparks."
)

# halo-02 of three was chosen (2 December 2026 session, 4 December): the warmest gold.
subprocess.run([sys.executable, SCRIPT, "--out", OUT, "--prefix", "halo", "--count", "3",
                "--aspect", "1:1", "--size", "2K", "--prompt", PROMPT], check=False)
