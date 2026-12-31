"""Draw the prompt as the addon builds it, without the game.

This loads the addon on the mock client the way tests/runscenarios.py does,
puts the prompt into a state (tools/render_prompt.lua lists them), walks the
frame tree that tests/frametree.lua recorded -- frames, anchors, sizes,
textures with their colours, gradients, blend modes and masks, font strings
with their text and colours, animations and where they are in their run --
and draws it with Pillow.

It will never be pixel-true. The font is a stand-in for Friz Quadrata, spell
icons are drawn tiles, and Blizzard art is approximated. What it is faithful
about is layout, colour, text, size and what is shown or hidden, because all
of that is read from what the addon told the frames, never restated here.

    python tools/render_prompt.py                      # every state, to a temp folder
    python tools/render_prompt.py --out DIR --states owed,refused
    python tools/render_prompt.py --addon OTHER_TREE   # draw an older build
    python tools/render_prompt.py --locale deDE        # as a German client
    python tools/render_prompt.py --style toast        # a look other than the default
    python tools/render_prompt.py --style arcane --key F  # every state in a look
    python tools/render_prompt.py --compare BEFORE AFTER OUT.png
    python tools/render_prompt.py --states success --at 0.2     # 0.2 s into the animation
    python tools/render_prompt.py --states success --strip 0.05,0.15,0.3,0.5   # a film strip
    python tools/render_prompt.py --name "Elowen Thistledown"   # who is owed (two words)
    python tools/render_prompt.py --size large                  # 320 x 58, 17 pt, icon 40
    python tools/render_prompt.py --size 400x72x13x56            # any WIDTHxHEIGHTxFONTxICON
    python tools/render_prompt.py --size extreme                # 220 x 48, 17 pt, icon 40 (or tiny: icon 16)

Needs lupa and Pillow (and numpy, which Pillow users nearly always have).
"""
import argparse
import math
import os
import re
import tempfile

try:
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
except ImportError:  # drawing needs them; reading a tree's geometry (Tree) does not
    np = Image = ImageDraw = ImageFilter = ImageFont = None

from lupa import lua51 as lupa  # the game is Lua 5.1: the default runtime (5.5) refuses what 5.1 allows

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# The addon tree being drawn: where every texture and font the addon ships is
# read from. ROOT is the tree this script and the mock come from, which is not
# the one drawn under --addon (an older build drawn with today's renderer);
# its Lua named its own art, and the picture is of that art. load_states sets
# it; draw_from sets it for a tool that loads the states itself.
ADDON = ROOT


def draw_from(addon_dir):
    """Read the addon's art from `addon_dir` from here on."""
    global ADDON
    ADDON = os.path.abspath(addon_dir or ROOT)


def addon_file(path, extensions=("",)):
    """The file in the tree being drawn that an addon path names
    (Interface\\AddOns\\Manners\\Textures\\Glow, with or without an extension),
    or None when the path is not the addon's or the tree has no such file."""
    m = re.search(r"(?i)addons/+manners(?:_(\w+))?/+(.*)$", path.replace("\\", "/")) if isinstance(path, str) else None
    if m is None:
        return None
    # An optional module is an addon of its own in the game, a folder here
    # (.pkgmeta's move-folders): Manners_Achievements is Modules/Achievements.
    base = os.path.join(ADDON, *(["Modules", m.group(1)] if m.group(1) else []), *m.group(2).split("/"))
    for ext in extensions:
        if os.path.isfile(base + ext):
            return base + ext
    return None


# Render resolution: pixels per UI unit, and the supersampling factor on top of
# it. One UI unit is roughly one screen pixel at the scale most people play
# at; two makes a hairline visible in a picture meant to be studied.
ZOOM = 2
SUPER = 2

# The part of the screen each picture shows, in UI units around the button.
TILE_W, TILE_H = 420, 200

LAYER_ORDER = {"BACKGROUND": 1, "BORDER": 2, "ARTWORK": 3, "OVERLAY": 4, "HIGHLIGHT": 5}
STRATA_ORDER = {"BACKGROUND": 1, "LOW": 2, "MEDIUM": 3, "HIGH": 4, "DIALOG": 5,
                "FULLSCREEN": 6, "FULLSCREEN_DIALOG": 7, "TOOLTIP": 8}

notes = []


def note(msg):
    if msg not in notes:
        notes.append(msg)


# ---------------------------------------------------------------- lua side

def shown_path(path):
    """The path as printed: relative to the working directory, or the absolute one
    when there is no relative path (a temp folder on another drive)."""
    try:
        return os.path.relpath(path)
    except ValueError:
        return os.path.abspath(path)


def to_py(v):
    """A lupa table as plain Python: a list where the keys are 1..n."""
    if lupa.lua_type(v) != "table":
        return v
    items = list(v.items())
    if not items:
        return []
    keys = [k for k, _ in items]
    if all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [to_py(val) for _, val in sorted(items, key=lambda kv: kv[0])]
    return {k: to_py(val) for k, val in items}


def load_states(addon_dir, locale=None, style=None, key=None, size=None, earlier=False):
    """`earlier`: every state with Earlier art on (prompt.classicArt), as
    tools/make_look_previews.py draws a look's second picture."""
    draw_from(addon_dir)
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().MANNERS_RENDER_EARLIER = bool(earlier)
    printed = []
    lua.globals().print = lambda *a: printed.append(" ".join(str(x) for x in a))
    run = lua.eval("function(path, dir, addon, locale, style, key, size) "
                   "local f = assert(loadfile(path)) return f(dir, addon, locale, style, key, size) end")
    fwd = lambda p: p.replace("\\", "/")
    R = run(fwd(os.path.join(ROOT, "tools", "render_prompt.lua")), fwd(ROOT), fwd(addon_dir),
            locale or "", style or "", key or "", size or "")
    # The addon measures its lines to fit them, and what it is told has to be
    # the width this draws, or a line it shrank to fit is drawn not fitting.
    # Measured at four times the size and scaled back, because a font rounded
    # to a whole pixel at 10 is a tenth out either way.
    # In the face the line is set in: a look that asks for the game's narrow
    # one (Fonts\ARIALN.TTF) or its display serif (Fonts\MORPHEUS.TTF) is
    # measured in a stand-in for that face too.
    def measure(text, size, _path=None):
        face = lua.globals().FrameTree.fontPath
        return get_font(float(size) * 4, face=face).getlength(plain_text(text)) / 4
    lua.globals().FrameTree.measure = measure
    return R


# ---------------------------------------------------------------- layout

def fraction(point):
    fx, fy = 0.5, 0.5
    if "LEFT" in point:
        fx = 0.0
    elif "RIGHT" in point:
        fx = 1.0
    if "BOTTOM" in point:
        fy = 0.0
    elif "TOP" in point:
        fy = 1.0
    return fx, fy


class Tree:
    def __init__(self, snap):
        self.regions = {r["id"]: r for r in snap["tree"]}
        self.screen = snap["screen"]
        # UIParent: the one region with no parent.
        self.root = min(rid for rid, r in self.regions.items() if r.get("parent") is None)
        self._rect = {}
        self._scale = {}
        self.fonts = {}

    def parent(self, r):
        return self.regions.get(r.get("parent"))

    def eff_scale(self, r):
        rid = r["id"]
        if rid in self._scale:
            return self._scale[rid]
        s = r.get("scale") or 1
        p = self.parent(r)
        if p is not None:
            s *= self.eff_scale(p)
        self._scale[rid] = s
        return s

    def text_size(self, r):
        font = r.get("font") or {}
        size = font.get("size") or 12
        text = plain_text(r.get("text"))
        if not text:
            return 0, size
        f = get_font(size, face=font.get("path"))
        return f.getlength(text), size

    def rect(self, rid):
        """left, bottom, right, top in UI units of the screen, y up."""
        if rid in self._rect:
            return self._rect[rid]
        r = self.regions.get(rid)
        if r is None:
            return None
        if rid == self.root:
            out = (0.0, 0.0, float(self.screen["width"]), float(self.screen["height"]))
            self._rect[rid] = out
            return out
        self._rect[rid] = None  # a cycle draws nothing rather than recursing
        s = self.eff_scale(r)
        pts = r.get("points") or []
        if not pts:
            return None
        L = R = T = B = CX = CY = None
        for p in pts:
            point, relid, relpoint, x, y = (list(p) + [None] * 5)[:5]
            rel = self.rect(relid if relid is not None else r.get("parent"))
            if rel is None:
                continue
            rfx, rfy = fraction(relpoint or point)
            ax = rel[0] + (rel[2] - rel[0]) * rfx + (x or 0) * s
            ay = rel[1] + (rel[3] - rel[1]) * rfy + (y or 0) * s
            fx, fy = fraction(point)
            if fx == 0:
                L = ax
            elif fx == 1:
                R = ax
            else:
                CX = ax
            if fy == 0:
                B = ay
            elif fy == 1:
                T = ay
            else:
                CY = ay
        w = r.get("width")
        h = r.get("height")
        w = w * s if w else None
        h = h * s if h else None
        if r["kind"] == "FontString":
            tw, th = self.text_size(r)
            if w is None:
                w = tw * s
            if h is None:
                h = th * s
        # Edges win over a centre on the same axis. Which of the two the client
        # uses when a region has both is not settled here, so it is reported.
        if (L is not None or R is not None) and CX is not None and not (L is not None and R is not None):
            note("region %s (%s) has an edge and a centre on the x axis; drawn from the edge"
                 % (rid, r["kind"]))
        if (T is not None or B is not None) and CY is not None and not (T is not None and B is not None):
            note("region %s (%s) has an edge and a centre on the y axis; drawn from the edge"
                 % (rid, r["kind"]))
        if L is not None and R is not None:
            pass
        elif L is not None:
            R = L + (w or 0)
        elif R is not None:
            L = R - (w or 0)
        elif CX is not None:
            L, R = CX - (w or 0) / 2, CX + (w or 0) / 2
        else:
            return None
        if T is not None and B is not None:
            pass
        elif T is not None:
            B = T - (h or 0)
        elif B is not None:
            T = B + (h or 0)
        elif CY is not None:
            B, T = CY - (h or 0) / 2, CY + (h or 0) / 2
        else:
            return None
        out = (L, B, R, T)
        self._rect[rid] = out
        return out

    def chain(self, r):
        out, seen = [], set()
        while r is not None and r["id"] not in seen:
            seen.add(r["id"])
            out.append(r)
            r = self.parent(r)
        return out


# ---------------------------------------------------------------- animation

def smooth(t, how):
    if how == "IN":
        return t * t
    if how == "OUT":
        return 1 - (1 - t) * (1 - t)
    if how == "IN_OUT":
        return 3 * t * t - 2 * t * t * t
    return t


# Whether a Rotation animation's turn is drawn. tools/make_look_previews.py
# switches it off: a card is a still, and nothing on it is caught mid-turn.
TURNS = True


def group_effect(g, now):
    """What a playing group is doing to its frame at `now`: an alpha that
    replaces the frame's own, a translation, a scale and a turn (degrees,
    against the clock, about `pivot`: a point of the region and an offset)."""
    if not g.get("playing"):
        return None
    anims = g.get("anims") or []
    orders = sorted(set(a.get("order") or 1 for a in anims))
    lengths = {}
    for o in orders:
        lengths[o] = max(((a.get("delay") or 0) + (a.get("duration") or 0))
                         for a in anims if (a.get("order") or 1) == o)
    total = sum(lengths.values()) or 1e-6
    t = now - (g.get("startedAt") or now)
    looping = g.get("looping")
    if looping == "REPEAT":
        t = t % total
    elif looping == "BOUNCE":
        t = t % (2 * total)
        if t > total:
            t = 2 * total - t
    else:
        t = min(t, total)
    alpha, dx, dy, sc, origin = None, 0.0, 0.0, None, None
    rot, pivot = 0.0, None
    start = 0.0
    for o in orders:
        for a in anims:
            if (a.get("order") or 1) != o:
                continue
            a0 = start + (a.get("delay") or 0)
            d = a.get("duration") or 0
            if t < a0:
                p = 0.0
                if a.get("kind") == "Alpha" and alpha is None and o == orders[0]:
                    alpha = a.get("fromAlpha")
                continue
            p = 1.0 if d <= 0 else min(1.0, (t - a0) / d)
            p = smooth(p, a.get("smoothing"))
            kind = a.get("kind")
            if kind == "Alpha":
                fa, ta = a.get("fromAlpha") or 0, a.get("toAlpha")
                ta = 1 if ta is None else ta
                alpha = fa + (ta - fa) * p
            elif kind == "Translation":
                off = a.get("offset") or [0, 0]
                dx += off[0] * p
                dy += off[1] * p
            elif kind == "Scale":
                f = a.get("scaleFrom") or [1, 1]
                to = a.get("scaleTo") or [1, 1]
                sc = (f[0] + (to[0] - f[0]) * p, f[1] + (to[1] - f[1]) * p)
                # Where the scale is about: the frame's middle unless the
                # animation says another point (a bar growing from its edge).
                origin = a.get("origin")
            elif kind == "Rotation":
                rot += (a.get("degrees") or 0) * p
                pivot = a.get("origin")
        start += lengths[o]
    return {"alpha": alpha, "dx": dx, "dy": dy, "scale": sc, "origin": origin, "rot": rot, "pivot": pivot}


# ---------------------------------------------------------------- drawing

FONT_CANDIDATES = [
    # Friz Quadrata is the game's; none of these is it. Candara is the closest
    # humanist face Windows ships, and the rest are fallbacks.
    r"C:\Windows\Fonts\Candara.ttf",
    r"C:\Windows\Fonts\segoeui.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "DejaVuSans.ttf",
    "arial.ttf",
]
BOLD_CANDIDATES = [r"C:\Windows\Fonts\Candarab.ttf", r"C:\Windows\Fonts\segoeuib.ttf",
                   "DejaVuSans-Bold.ttf", "arialbd.ttf"]
_font_cache = {}


# The game's narrow face, Arial Narrow (Fonts\ARIALN.TTF in every client), which
# a look may ask for: drawn in the same face where this machine has one.
NARROW_CANDIDATES = [r"C:\Windows\Fonts\ARIALN.TTF", "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Regular.ttf",
                     "/usr/share/fonts/truetype/liberation2/LiberationSansNarrow-Regular.ttf", "ArialNarrow.ttf"]


# The game's calligraphic serif, Morpheus (Fonts\MORPHEUS.TTF in every client),
# which a look may ask for: drawn in a bold serif where this machine has one.
SERIF_CANDIDATES = [r"C:\Windows\Fonts\georgiab.ttf", r"C:\Windows\Fonts\timesbd.ttf",
                    "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", "DejaVuSerif-Bold.ttf"]


# A face named by its path in the addon, with or without its extension.
FONT_EXTENSIONS = ("", ".ttf", ".TTF", ".otf")


def font_path(bold=False, face=None):
    # A face the addon ships is read from the tree being drawn, as its art is.
    shipped = addon_file(face, FONT_EXTENSIONS)
    if shipped:
        try:
            ImageFont.truetype(shipped, 10)
            return shipped
        except OSError:
            pass
    if face and "MORPHEUS" in str(face).upper():
        candidates = SERIF_CANDIDATES
    elif face and "ARIALN" in str(face).upper():
        candidates = NARROW_CANDIDATES
    elif face and "MORPHEUS" in str(face).upper():
        candidates = SERIF_CANDIDATES
    else:
        candidates = BOLD_CANDIDATES if bold else FONT_CANDIDATES
    for path in candidates:
        try:
            ImageFont.truetype(path, 10)
            return path
        except OSError:
            continue
    return font_path(bold) if face else None


def get_font(size, bold=False, face=None):
    narrow = bool(face) and ("ARIALN" in str(face).upper() or "MORPHEUS" in str(face).upper())
    # A face the drawn tree ships is a face of its own, not the stand-in's.
    shipped = addon_file(face, FONT_EXTENSIONS) if face else None
    key = (round(size * 4) / 4, bold, narrow, str(face).upper() if narrow else "", shipped or "")
    if key not in _font_cache:
        path = font_path(bold, face)
        _font_cache[key] = (ImageFont.truetype(path, max(1, int(round(size))))
                            if path else ImageFont.load_default())
    return _font_cache[key]


COLOR_CODE = re.compile(r"\|c([0-9a-fA-F]{8})|\|r|\|n")


def plain_text(text):
    if text is None:
        return ""
    return COLOR_CODE.sub(lambda m: "\n" if m.group(0) == "|n" else "", str(text))


def runs(text, base):
    """(text, rgba) pieces from a string carrying |c colour codes."""
    out, stack, pos = [], [base], 0
    for m in COLOR_CODE.finditer(text):
        if m.start() > pos:
            out.append((text[pos:m.start()], stack[-1]))
        code = m.group(0)
        if code == "|r":
            if len(stack) > 1:
                stack.pop()
        elif code.startswith("|c"):
            hx = m.group(1)
            a, r, g, b = (int(hx[i:i + 2], 16) / 255 for i in (0, 2, 4, 6))
            stack.append((r, g, b, base[3]))
        pos = m.end()
    if pos < len(text):
        out.append((text[pos:], stack[-1]))
    return out


SPELL_ICONS = {
    # Texture file ids the mock hands back, drawn as a tile in the spell's own
    # colours. 135932 is Arcane Intellect, which the mock answers for every
    # spell, so every icon here is that one.
    135932: ("Arcane Intellect", (0.18, 0.10, 0.45), (0.55, 0.75, 1.0)),
}


def icon_tile(file, w, h):
    name, dark, light = SPELL_ICONS.get(file, (str(file), (0.25, 0.25, 0.25), (0.8, 0.8, 0.8)))
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = w * 0.5, h * 0.42
    d = np.sqrt(((xx - cx) / w) ** 2 + ((yy - cy) / h) ** 2)
    t = np.clip(1 - d * 2.2, 0, 1)[..., None]
    rgb = np.array(dark, np.float32) * (1 - t) + np.array(light, np.float32) * t
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(img)
    initials = "".join(word[0] for word in name.split()[:2]).upper()
    f = get_font(max(6, h * 0.42), bold=True)
    draw.text((w / 2, h * 0.58), initials, font=f, fill=(255, 255, 255), anchor="mm")
    return np.asarray(img).astype(np.float32) / 255


# The client's arrows (Interface\Buttons\Arrow-Down-Up and its kind) stand in as
# triangles: the corners, as fractions of the tile.
ARROWS = {"down": [(0.2, 0.3), (0.8, 0.3), (0.5, 0.75)], "up": [(0.2, 0.7), (0.8, 0.7), (0.5, 0.25)],
          "left": [(0.7, 0.2), (0.7, 0.8), (0.25, 0.5)], "right": [(0.3, 0.2), (0.3, 0.8), (0.75, 0.5)]}


def arrow_art(way, w, h):
    k = 4
    img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon([(x * w * k, y * h * k) for x, y in ARROWS[way]], fill=(220, 214, 200, 255))
    return np.asarray(img.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


_art_cache = {}


def load_image_file(file):
    """An art file shipped with the addon, if the path points at one: the
    part after AddOns/Manners/ is where it sits in the tree being drawn
    (ADDON), subfolders (Textures/Luxe/...) included."""
    if not isinstance(file, str) or "Textures" not in file:
        return None
    candidate = addon_file(file, ("", ".tga"))
    if candidate is None:
        return None
    if candidate not in _art_cache:
        _art_cache[candidate] = np.asarray(
            Image.open(candidate).convert("RGBA")).astype(np.float32) / 255
    return _art_cache[candidate]


def art_alpha(file, w, h):
    """A shipped file's alpha, stretched to w x h pixels, or None."""
    art = load_image_file(file)
    if art is None or w <= 0 or h <= 0:
        return None
    img = Image.fromarray((art[..., 3] * 255).astype(np.uint8), "L")
    return np.asarray(img.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3), np.float32)

    def backdrop(self, kind=None, seed=7):
        # Dusk over rough ground: enough texture that transparency shows, dark
        # enough that the panel's own darkness is still judged fairly.
        #
        # "bright" is snow under a pale sky with dark rocks through it, the
        # other half of what text with no panel has to survive: white text
        # that reads over dusk can vanish here, and the rocks are there so a
        # remedy that only works on white is caught too.
        # "cave" is the dark half taken further: near black, a few dim rocks.
        # "hall" is the wall behind the pictures on the options window's look cards: warm and
        # plain, falling into the dark.
        bright = kind == "bright"
        yy = np.linspace(0, 1, self.h, dtype=np.float32)[:, None, None]
        if bright:
            top = np.array([0.80, 0.86, 0.94], np.float32)
            bottom = np.array([0.93, 0.92, 0.89], np.float32)
        elif kind == "cave":
            top = np.array([0.020, 0.022, 0.030], np.float32)
            bottom = np.array([0.045, 0.038, 0.030], np.float32)
        elif kind == "hall":
            top = np.array([0.270, 0.205, 0.215], np.float32)
            bottom = np.array([0.165, 0.118, 0.128], np.float32)
        else:
            top = np.array([0.20, 0.24, 0.30], np.float32)
            bottom = np.array([0.16, 0.14, 0.10], np.float32)
        self.rgb[:] = top * (1 - yy) + bottom * yy
        if kind == "hall":
            return
        rng = np.random.default_rng(seed)
        blobs = Image.new("L", (self.w, self.h), 0)
        d = ImageDraw.Draw(blobs)
        for _ in range(40):
            x, y = rng.uniform(0, self.w), rng.uniform(self.h * 0.35, self.h)
            r = rng.uniform(self.w * 0.02, self.w * 0.08)
            fill = int(rng.uniform(60, 200)) if bright else int(rng.uniform(10, 40))
            d.ellipse((x - r, y - r * 0.4, x + r, y + r * 0.4), fill=fill)
        blobs = blobs.filter(ImageFilter.GaussianBlur(self.w * 0.012))
        b = np.asarray(blobs).astype(np.float32)[..., None] / 255
        if bright:
            self.rgb *= 1 - b * np.array([0.80, 0.80, 0.78], np.float32)
        elif kind == "cave":
            self.rgb += b * np.array([0.06, 0.05, 0.04], np.float32)
        else:
            self.rgb += b * np.array([0.25, 0.22, 0.12], np.float32)

    def composite(self, x0, y0, src, alpha, blend):
        """src: HxWx3, alpha: HxW, placed with its top-left at x0, y0."""
        h, w = alpha.shape
        x1, y1 = x0 + w, y0 + h
        cx0, cy0, cx1, cy1 = max(0, x0), max(0, y0), min(self.w, x1), min(self.h, y1)
        if cx0 >= cx1 or cy0 >= cy1:
            return
        s = src[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0]
        a = alpha[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0][..., None]
        dst = self.rgb[cy0:cy1, cx0:cx1]
        if blend == "ADD":
            dst += s * a
        elif blend == "MOD":
            dst[:] = dst * (1 - a) + dst * s * a
        else:
            dst[:] = dst * (1 - a) + s * a

    def image(self):
        return Image.fromarray((np.clip(self.rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")


def coverage(x0f, y0f, x1f, y1f):
    """Integer box plus fractional edge coverage, so a half-pixel hairline is
    drawn as a half-strength one rather than vanishing or doubling."""
    x0, y0 = int(math.floor(x0f)), int(math.floor(y0f))
    x1, y1 = int(math.ceil(x1f)), int(math.ceil(y1f))
    w, h = max(0, x1 - x0), max(0, y1 - y0)
    if w == 0 or h == 0:
        return x0, y0, None
    cov = np.ones((h, w), np.float32)
    xs = np.arange(x0, x1, dtype=np.float32)
    ys = np.arange(y0, y1, dtype=np.float32)
    cx = np.clip(np.minimum(xs + 1, x1f) - np.maximum(xs, x0f), 0, 1)
    cy = np.clip(np.minimum(ys + 1, y1f) - np.maximum(ys, y0f), 0, 1)
    cov *= cy[:, None] * cx[None, :]
    return x0, y0, cov


def draw_state(snap, px=ZOOM * SUPER, hover=False, skip=(), under=()):
    """The snapshot drawn. `skip`: ids of regions to lay out and record but not paint
    (tools/make_look_previews.py leaves the two text lines out of the cards' pictures,
    which the options window writes live in the player's language). `under`: ids of
    font strings drawn without their letters' fill, their shadow and outline only:
    what the letters stand on (tools/audit_look_contrast.py measures them against it)."""
    tree = Tree(snap)
    regions = tree.regions
    now = snap["now"]
    button = regions.get(snap.get("button"))
    brect = tree.rect(button["id"]) if button else None
    # Framed on the button, a little above centre so a list hanging under it
    # stays in the picture. The screen spot the button sits at is what the
    # rest of the picture is measured from.
    if brect:
        cx, cy = (brect[0] + brect[2]) / 2, (brect[1] + brect[3]) / 2
    else:
        cx, cy = snap["screen"]["width"] / 2, 322
    # A state with something tall over the panel asks for the view lifted.
    cy += snap.get("lift") or 0
    left, top = cx - TILE_W / 2, cy + TILE_H * 0.18 + 22
    # Where the picture sits on the screen, for whatever has to be laid on it
    # in screen units afterwards (a tooltip over a row): the screen point at
    # its top left, and the pixels to a unit.
    draw_state.frame = (left, top, px)
    # Where every region was drawn, animations applied, in screen units
    # (left, bottom, right, top): tools/make_look_previews.py reads where the
    # spell icon sits from here.
    draw_state.placed = {}
    # And the alpha each was drawn at, animations applied.
    draw_state.alphas = {}
    canvas = Canvas(int(TILE_W * px), int(TILE_H * px))
    canvas.backdrop(snap.get("backdrop"))

    def to_px(x, y):
        return (x - left) * px, (top - y) * px

    # The effects of playing animations, per frame, and what they add up to
    # down the chain: an alpha animation replaces its frame's own alpha while
    # it runs; a translation moves the frame and everything on it.
    effects = {}
    for r in regions.values():
        for g in r.get("groups") or []:
            e = group_effect(g, now)
            if e:
                prev = effects.get(r["id"])
                if prev:
                    if e["alpha"] is not None:
                        prev["alpha"] = e["alpha"]
                    prev["dx"] += e["dx"]
                    prev["dy"] += e["dy"]
                    if e["scale"] is not None:
                        prev["scale"] = e["scale"]
                        prev["origin"] = e.get("origin")
                    if e.get("rot"):
                        prev["rot"] = (prev.get("rot") or 0.0) + e["rot"]
                        prev["pivot"] = e.get("pivot")
                else:
                    effects[r["id"]] = e

    def visible(r):
        return all(c.get("shown", True) for c in tree.chain(r))

    def eff_alpha(r):
        a = 1.0
        for c in tree.chain(r):
            e = effects.get(c["id"])
            own = c.get("alpha")
            own = 1.0 if own is None else own
            if e and e["alpha"] is not None:
                own = e["alpha"]
            a *= own
        return a

    def place(r, rect):
        """The rect as the animations above it have moved and grown it: each
        animated frame from the innermost out scales what it holds about its
        own centre, then translates it."""
        L, B, R, T = rect
        for c in tree.chain(r):
            e = effects.get(c["id"])
            if not e:
                continue
            if e.get("scale"):
                crect = tree.rect(c["id"])
                if crect:
                    sx, sy = e["scale"]
                    # About the animation's origin (SetOrigin: a point of the
                    # frame and an offset from it), the middle by default.
                    point, ox, oy = (list(e.get("origin") or []) + ["CENTER", 0, 0])[:3]
                    ofx, ofy = fraction(point or "CENTER")
                    escale = tree.eff_scale(c)
                    ccx = crect[0] + (crect[2] - crect[0]) * ofx + (ox or 0) * escale
                    ccy = crect[1] + (crect[3] - crect[1]) * ofy + (oy or 0) * escale
                    L, R = ccx + (L - ccx) * sx, ccx + (R - ccx) * sx
                    B, T = ccy + (B - ccy) * sy, ccy + (T - ccy) * sy
            s = tree.eff_scale(c)
            L, R = L + e["dx"] * s, R + e["dx"] * s
            B, T = B + e["dy"] * s, T + e["dy"] * s
        return L, B, R, T

    def owner_frame(r):
        return r if r["kind"] not in ("Texture", "FontString", "MaskTexture") else tree.parent(r)

    def sort_key(r):
        f = owner_frame(r) or r
        strata = STRATA_ORDER.get(frame_strata(f), 3)
        level = f.get("level") or 0
        if r["kind"] == "Cooldown":
            return (strata, level, f["id"], 3.5, 0, r["id"])
        return (strata, level, f["id"], LAYER_ORDER.get(r.get("layer") or "ARTWORK", 3),
                r.get("sublevel") or 0, r["id"])

    def frame_strata(f):
        for c in tree.chain(f):
            if c.get("strata"):
                return c["strata"]
        return "MEDIUM"

    drawable = [r for r in regions.values()
                if r["kind"] in ("Texture", "FontString", "Cooldown")
                and (hover or r.get("layer") != "HIGHLIGHT")]
    drawable.sort(key=sort_key)

    def clip_box(r):
        """The edges of the nearest frame above `r` that cuts what it holds, in
        pixels, or None."""
        for c in tree.chain(r)[1:]:
            if c.get("clips"):
                crect = tree.rect(c["id"])
                if crect:
                    cl, cb, cr, ct = place(c, crect)
                    cx0, cy0 = to_px(cl, ct)
                    cx1, cy1 = to_px(cr, cb)
                    return (cx0, cy0, cx1, cy1)
        return None

    for r in drawable:
        if not visible(r):
            continue
        rect = tree.rect(r["id"])
        if rect is None:
            continue
        a = eff_alpha(r)
        if a <= 0.001:
            continue
        L, B, R, T = place(r, rect)
        draw_state.placed[r["id"]] = (L, B, R, T)
        draw_state.alphas[r["id"]] = a
        if r["id"] in skip:
            continue
        x0, y0 = to_px(L, T)
        x1, y1 = to_px(R, B)
        if r["kind"] == "FontString":
            # A scale animation on a frame scales the letters it holds as well as
            # the box they are laid in (the bloom of a name, the panel settling).
            ow = rect[2] - rect[0]
            grown = (R - L) / ow if ow > 1e-6 else 1.0
            if r["id"] in under:
                draw_text(canvas, tree, r, (x0, y0, x1, y1), a, px, grown, fill=False)
            else:
                # As ever, for a tool that draws its text through its own
                # function (make-screenshots.py notes the lines it cuts).
                draw_text(canvas, tree, r, (x0, y0, x1, y1), a, px, grown)
        elif r["kind"] == "Cooldown":
            draw_cooldown(canvas, r, (x0, y0, x1, y1), a, now)
        else:
            # A texture a Rotation animation is turning (its own: a turn of a
            # frame above it is not drawn), about the animation's origin.
            turn = None
            own = effects.get(r["id"])
            if TURNS and own and abs(own.get("rot") or 0.0) > 1e-6:
                point, ox, oy = (list(own.get("pivot") or []) + ["CENTER", 0, 0])[:3]
                ofx, ofy = fraction(point or "CENTER")
                s = tree.eff_scale(r)
                pvx, pvy = to_px(L + (R - L) * ofx + (ox or 0) * s, B + (T - B) * ofy + (oy or 0) * s)
                turn = (own["rot"], pvx, pvy)
            draw_texture(canvas, tree, r, (x0, y0, x1, y1), a, px, to_px, place, clip_box(r), turn)

    img = canvas.image()
    if SUPER > 1:
        img = img.resize((img.width // SUPER, img.height // SUPER), Image.LANCZOS)
    return img


def texture_colour(r, w, h):
    """Per-pixel RGBA for a plain texture: its colour, gradient and alpha."""
    base = r.get("colorTexture")
    color = r.get("color")
    grad = r.get("gradient")
    if grad and len(grad) >= 3 and isinstance(grad[1], dict) and isinstance(grad[2], dict):
        c1, c2 = grad[1], grad[2]
        a1 = [c1.get("r", 1), c1.get("g", 1), c1.get("b", 1), c1.get("a", 1)]
        a2 = [c2.get("r", 1), c2.get("g", 1), c2.get("b", 1), c2.get("a", 1)]
        a1 = [1 if v is None else v for v in a1]
        a2 = [1 if v is None else v for v in a2]
        if grad[0] == "HORIZONTAL":
            t = np.linspace(0, 1, w, dtype=np.float32)[None, :, None]
        else:
            # Vertical gradients run bottom to top: the first colour is the
            # bottom edge's.
            t = np.linspace(1, 0, h, dtype=np.float32)[:, None, None]
        rgba = np.array(a1, np.float32) * (1 - t) + np.array(a2, np.float32) * t
        return np.broadcast_to(rgba, (h, w, 4)).copy()
    rgba = [1.0, 1.0, 1.0, 1.0]
    if base:
        rgba = [v if v is not None else 1 for v in (base + [1])[:4]]
    if color:
        c = [v if v is not None else 1 for v in (color + [1, 1, 1, 1])[:4]]
        rgba = [rgba[i] * c[i] for i in range(4)]
    return np.broadcast_to(np.array(rgba, np.float32), (h, w, 4)).copy()


def turned(ix0, iy0, rgb, a, turn):
    """A drawn texture (its colour and its alpha, top left at ix0, iy0) turned
    `turn[0]` degrees against the clock about the pixel turn[1], turn[2]: the
    new top left, colour and alpha."""
    deg, pvx, pvy = turn
    h, w = a.shape
    th = math.radians(deg)
    c, s = math.cos(th), math.sin(th)
    xs, ys = [], []
    for cx, cy in ((ix0, iy0), (ix0 + w, iy0), (ix0, iy0 + h), (ix0 + w, iy0 + h)):
        dx, dy = cx - pvx, cy - pvy
        xs.append(pvx + dx * c + dy * s)
        ys.append(pvy - dx * s + dy * c)
    ox0, oy0 = int(math.floor(min(xs))) - 1, int(math.floor(min(ys))) - 1
    ow, oh = int(math.ceil(max(xs))) + 1 - ox0, int(math.ceil(max(ys))) + 1 - oy0
    # Where each pixel of the turned picture comes from in the one drawn.
    coeffs = (c, -s, (ox0 + 0.5 - pvx) * c - (oy0 + 0.5 - pvy) * s + pvx - ix0 - 0.5,
              s, c, (ox0 + 0.5 - pvx) * s + (oy0 + 0.5 - pvy) * c + pvy - iy0 - 0.5)
    planes = []
    for plane in (rgb[..., 0] * a, rgb[..., 1] * a, rgb[..., 2] * a, a):
        img = Image.fromarray(plane.astype(np.float32), "F")
        planes.append(np.asarray(img.transform((ow, oh), Image.AFFINE, coeffs, Image.BILINEAR)))
    na = planes[3]
    safe = np.maximum(na, 1e-6)[..., None]
    nrgb = np.stack(planes[:3], -1) / safe
    return ox0, oy0, nrgb.astype(np.float32), na.astype(np.float32)


def mask_cover(tree, r, ix0, iy0, w, h, to_px, place):
    """What the texture's mask leaves of it: a share for each of the w x h pixels
    from (ix0, iy0), or None when it has no mask, or one that does not show."""
    m = tree.regions.get(r.get("mask")) if r.get("mask") is not None else None
    if m is None or not all(c.get("shown", True) for c in tree.chain(m)):
        return None
    mrect = tree.rect(r["mask"])
    if not mrect:
        return None
    mL, mB, mR, mT = place(m, mrect)
    mx0, my0 = to_px(mL, mT)
    mx1, my1 = to_px(mR, mB)
    # A mask shipped with the addon is drawn from its own alpha; the client's
    # portrait mask is the circle it is.
    mw, mh = int(round(mx1 - mx0)), int(round(my1 - my0))
    shape = art_alpha(m.get("file"), mw, mh)
    if shape is None:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        xx += ix0 + 0.5
        yy += iy0 + 0.5
        ccx, ccy = (mx0 + mx1) / 2, (my0 + my1) / 2
        rx, ry = max(1e-3, (mx1 - mx0) / 2), max(1e-3, (my1 - my0) / 2)
        d = np.sqrt(((xx - ccx) / rx) ** 2 + ((yy - ccy) / ry) ** 2)
        return np.clip((1 - d) * rx, 0, 1)
    full = np.zeros((h, w), np.float32)
    ox, oy = int(round(mx0)) - ix0, int(round(my0)) - iy0
    sx0, sy0 = max(0, -ox), max(0, -oy)
    dx0, dy0 = max(0, ox), max(0, oy)
    dx1, dy1 = min(w, ox + mw), min(h, oy + mh)
    if dx0 < dx1 and dy0 < dy1:
        full[dy0:dy1, dx0:dx1] = shape[sy0:sy0 + dy1 - dy0, sx0:sx0 + dx1 - dx0]
    return full


def draw_texture(canvas, tree, r, box, alpha, px, to_px, place, clip=None, turn=None):
    x0f, y0f, x1f, y1f = box
    ix0, iy0, cov = coverage(x0f, y0f, x1f, y1f)
    if cov is None:
        return
    h, w = cov.shape
    if clip is not None:
        # A frame that cuts what it holds (SetClipsChildren): only the part of
        # the texture inside its edges is drawn.
        xs = np.arange(ix0, ix0 + w, dtype=np.float32)
        ys = np.arange(iy0, iy0 + h, dtype=np.float32)
        kx = np.clip(np.minimum(xs + 1, clip[2]) - np.maximum(xs, clip[0]), 0, 1)
        ky = np.clip(np.minimum(ys + 1, clip[3]) - np.maximum(ys, clip[1]), 0, 1)
        cov = cov * ky[:, None] * kx[None, :]
    file = r.get("file")
    rgba = texture_colour(r, w, h)
    if isinstance(file, (int, float)) and not isinstance(file, bool):
        tile = icon_tile(int(file), w, h)
        rgba[..., :3] *= tile
    elif isinstance(file, str) and "WHITE8X8" not in file.upper():
        art = load_image_file(file)
        if art is not None:
            img = Image.fromarray((art * 255).astype(np.uint8), "RGBA")
            # The four-number SetTexCoord -- left, right, top, bottom -- cuts
            # a piece out of the file before it is stretched, which is how
            # the halo's corners and sides come out of one glow. At least a
            # texel either way, so a line through the middle is still a line.
            tc = r.get("texCoord")
            # The eight-number SetTexCoord -- the four corners, upper left,
            # lower left, upper right, lower right -- read where it is a
            # quarter turn of a piece (Looks/Flow.lua lays a strip along a
            # box's four sides with it): the piece is cut as the four-number
            # form cuts it and turned afterwards. `quarter` is how many
            # quarter turns clockwise; any other eight numbers draw the file
            # whole.
            quarter = 0
            if tc and len(tc) == 8 and all(isinstance(v, (int, float)) for v in tc):
                ulx, uly, llx, lly, urx, ury, lrx, lry = tc
                if abs(ulx - llx) < 1e-9 and abs(uly - ury) < 1e-9:
                    tc = [ulx, urx, uly, lly]
                elif abs(uly - lly) < 1e-9 and abs(ulx - urx) < 1e-9:
                    if llx > ulx:
                        # The file's length runs down the screen.
                        quarter, tc = 1, [ulx, llx, ury, uly]
                    else:
                        quarter, tc = 3, [llx, ulx, uly, ury]
                    w, h = h, w
                else:
                    tc = None
            if tc and len(tc) == 4 and all(isinstance(v, (int, float)) for v in tc):
                iw, ih = img.size
                cl, cr = sorted((tc[0] * iw, tc[1] * iw))
                ct, cb = sorted((tc[2] * ih, tc[3] * ih))
                if cr - cl < 1:
                    cl, cr = (cl + cr) / 2 - 0.5, (cl + cr) / 2 + 0.5
                if cb - ct < 1:
                    ct, cb = (ct + cb) / 2 - 0.5, (ct + cb) / 2 + 0.5
                if cl < 0 or ct < 0 or cr > iw or cb > ih:
                    # A coordinate past the file's edge, drawn as the client
                    # draws a texture loaded with the wrap mode "REPEAT": the
                    # file tiled, a tag's grain or a stitch's period.
                    kx0, kx1 = int(math.floor(cl / iw)), int(math.ceil(cr / iw))
                    ky0, ky1 = int(math.floor(ct / ih)), int(math.ceil(cb / ih))
                    tiled = np.tile(np.asarray(img), (ky1 - ky0, kx1 - kx0, 1))
                    img = Image.fromarray(tiled, "RGBA")
                    cl, cr, ct, cb = cl - kx0 * iw, cr - kx0 * iw, ct - ky0 * ih, cb - ky0 * ih
                img = img.resize((w, h), Image.LANCZOS, box=(cl, ct, cr, cb))
                # Left past right, or top past bottom, is the piece mirrored:
                # how one wing, one facet or one strap end serves both sides.
                if tc[0] > tc[1]:
                    img = img.transpose(Image.FLIP_LEFT_RIGHT)
                if tc[2] > tc[3]:
                    img = img.transpose(Image.FLIP_TOP_BOTTOM)
                if quarter:
                    img = img.transpose(Image.ROTATE_270 if quarter == 1 else Image.ROTATE_90)
                    w, h = h, w
            else:
                img = img.resize((w, h), Image.LANCZOS)
            a = np.asarray(img).astype(np.float32) / 255
            rgba[..., :3] *= a[..., :3]
            rgba[..., 3] *= a[..., 3]
        else:
            arrow = re.search(r"\\Arrow-(Up|Down|Left|Right)-", file, re.I)
            if arrow:
                rgba *= arrow_art(arrow.group(1).lower(), w, h)
            else:
                note("art file %r drawn as a flat tile" % file)
    elif r.get("atlas"):
        note("atlas %r drawn as a flat tile" % r["atlas"])
    if r.get("desaturated"):
        # The game greys the art and then tints it: a desaturated texture
        # still takes its vertex colour (Wild's leaves, greyed and tinted
        # brown by a refusal). So the grey is the art's, not the product's.
        tint = np.maximum(texture_colour(r, rgba.shape[1], rgba.shape[0])[..., :3], 1e-6)
        grey = (rgba[..., :3] / tint) @ np.array([0.299, 0.587, 0.114], np.float32)
        rgba[..., :3] = grey[..., None] * tint
    cover = mask_cover(tree, r, ix0, iy0, w, h, to_px, place)
    if cover is not None:
        rgba[..., 3] *= cover
    if turn:
        ix0, iy0, rgb, a = turned(ix0, iy0, rgba[..., :3], rgba[..., 3] * cov * alpha, turn)
        canvas.composite(ix0, iy0, rgb, a, r.get("blend"))
        return
    canvas.composite(ix0, iy0, rgba[..., :3], rgba[..., 3] * cov * alpha, r.get("blend"))


def draw_cooldown(canvas, r, box, alpha, now):
    cd = r.get("cooldown")
    if not cd or not cd.get("duration"):
        return
    start, dur = cd.get("start") or 0, cd["duration"]
    left = start + dur - now
    if left <= 0 or left > dur:
        return
    frac = left / dur
    x0, y0, x1, y1 = box
    w, h = int(round(x1 - x0)), int(round(y1 - y0))
    if w <= 0 or h <= 0:
        return
    m = Image.new("L", (w * 4, h * 4), 0)
    d = ImageDraw.Draw(m)
    # Clockwise from twelve o'clock, the part still to run darkened -- the
    # client's default. Reversed, the part already run is.
    sweep = 360 * frac
    if r.get("reverse"):
        d.pieslice((-w * 2, -h * 2, w * 6, h * 6), -90, -90 + 360 - sweep, fill=255)
    else:
        d.pieslice((-w * 2, -h * 2, w * 6, h * 6), -90 + 360 - sweep, 270, fill=255)
    mask = np.asarray(m.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
    # The portrait mask as a swipe texture is how a round icon gets a round
    # sweep; anything else is the square default.
    shipped = art_alpha(r.get("swipeTexture"), w, h)
    if shipped is not None:
        mask *= shipped
    elif "PortraitAlphaMask" in str(r.get("swipeTexture") or ""):
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        d = np.sqrt(((xx + 0.5 - w / 2) / (w / 2)) ** 2 + ((yy + 0.5 - h / 2) / (h / 2)) ** 2)
        mask *= np.clip((1 - d) * w / 2, 0, 1)
    col = r.get("swipeColor") or [0, 0, 0, 0.8]
    col = [1 if v is None else v for v in (col + [1, 1, 1, 1])[:4]]
    src = np.broadcast_to(np.array(col[:3], np.float32), (h, w, 3))
    canvas.composite(int(round(x0)), int(round(y0)), src, mask * col[3] * alpha, None)
    if r.get("drawEdge"):
        e = Image.new("L", (w * 4, h * 4), 0)
        ed = ImageDraw.Draw(e)
        ang = math.radians(-90 + 360 - sweep if not r.get("reverse") else -90 + 360 - sweep)
        c = (w * 2, h * 2)
        ed.line((c, (c[0] + math.cos(ang) * w * 4, c[1] + math.sin(ang) * h * 4)), fill=255, width=4)
        em = np.asarray(e.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255
        canvas.composite(int(round(x0)), int(round(y0)),
                         np.ones((h, w, 3), np.float32), em * alpha, "ADD")


def draw_text(canvas, tree, r, box, alpha, px, grown=1.0, fill=True):
    """`fill` False: the shadow and the outline only, the letters themselves left
    out (an outline's black stands where they would be)."""
    text = r.get("text")
    if text is None or plain_text(text) == "":
        return
    font = r.get("font") or {}
    # The frame scale and what a playing animation has grown the letters by.
    s = tree.eff_scale(r) * grown
    size = (font.get("size") or 12) * s * px
    f = get_font(size, face=font.get("path"))
    x0, y0, x1, y1 = box
    base = r.get("textColor") or [1, 0.82, 0, 1]
    base = tuple(1 if v is None else v for v in (list(base) + [1, 1, 1, 1])[:4])
    pieces = runs(str(text), base)
    full = "".join(p[0] for p in pieces)
    width = x1 - x0
    # Word wrap off and a width to fit: the client cuts the line and puts an
    # ellipsis on it.
    if r.get("wordWrap") is False and width > 0 and f.getlength(full) > width + 0.5:
        keep = []
        budget = width - f.getlength("...")
        used = 0
        for t, c in pieces:
            out = ""
            for ch in t:
                l = f.getlength(ch)
                if used + l > budget:
                    break
                out += ch
                used += l
            keep.append((out, c))
            if len(out) < len(t):
                break
        keep.append(("...", keep[-1][1] if keep else base))
        pieces = keep
        full = "".join(p[0] for p in pieces)
    tw = f.getlength(full)
    jh = r.get("justifyH") or "CENTER"
    if jh == "LEFT":
        tx = x0
    elif jh == "RIGHT":
        tx = x1 - tw
    else:
        tx = x0 + (width - tw) / 2
    jv = r.get("justifyV") or "MIDDLE"
    asc, desc = f.getmetrics()
    line_h = asc + desc
    if jv == "TOP":
        ty = y0
    elif jv == "BOTTOM":
        ty = y1 - line_h
    else:
        ty = (y0 + y1) / 2 - line_h / 2
    pad = int(size) + 8
    lw, lh = int(tw) + pad * 2, int(line_h) + pad * 2
    layer = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    ds = ImageDraw.Draw(shadow)
    outline = "OUTLINE" in str(font.get("flags") or "")
    stroke = max(1, int(round(px * s * (2 if "THICK" in str(font.get("flags") or "") else 1)))) if outline else 0
    so = r.get("shadowOffset")
    sc = r.get("shadowColor")
    cx = pad
    for t, c in pieces:
        col = tuple(int(max(0, min(1, v)) * 255) for v in c[:3]) + (int(max(0, min(1, c[3])) * 255),)
        if stroke:
            d.text((cx, pad), t, font=f, fill=col if fill else (0, 0, 0, col[3]), stroke_width=stroke,
                   stroke_fill=(0, 0, 0, col[3]))
        elif fill:
            d.text((cx, pad), t, font=f, fill=col)
        if so and sc:
            scol = tuple(int(max(0, min(1, v if v is not None else 0)) * 255) for v in (sc + [1])[:4])
            ds.text((cx + so[0] * px * s, pad - so[1] * px * s), t, font=f, fill=scol)
        cx += f.getlength(t)
    ox, oy = int(round(tx)) - pad, int(round(ty)) - pad
    for img in (shadow, layer):
        a = np.asarray(img).astype(np.float32) / 255
        if a[..., 3].max() == 0:
            continue
        canvas.composite(ox, oy, a[..., :3] / np.maximum(a[..., 3:4], 1e-6) * (a[..., 3:4] > 0),
                         a[..., 3] * alpha, None)


# ---------------------------------------------------------------- sheets

def caption_font(size=16, bold=False):
    return get_font(size, bold)


def labelled(img, title, sub=None, width=None):
    width = width or img.width
    bar = 30
    out = Image.new("RGB", (width, img.height + bar), (24, 24, 28))
    out.paste(img, (0, bar))
    d = ImageDraw.Draw(out)
    d.text((10, bar / 2), title, font=caption_font(15, True), fill=(235, 235, 240), anchor="lm")
    if sub:
        d.text((width - 10, bar / 2), sub, font=caption_font(12), fill=(150, 150, 160), anchor="rm")
    return out


def sheet(images, cols, pad=8, bg=(14, 14, 16), heading=None):
    w = max(i.width for i in images)
    h = max(i.height for i in images)
    rows = (len(images) + cols - 1) // cols
    top = 44 if heading else 0
    out = Image.new("RGB", (cols * w + (cols + 1) * pad, top + rows * h + (rows + 1) * pad), bg)
    if heading:
        ImageDraw.Draw(out).text((pad + 4, top / 2 + 2), heading, font=caption_font(20, True),
                                 fill=(240, 240, 245), anchor="lm")
    for i, img in enumerate(images):
        r, c = divmod(i, cols)
        out.paste(img, (pad + c * (w + pad), top + pad + r * (h + pad)))
    return out


def render(addon_dir, out_dir, keys=None, label="", locale=None, style=None, key=None,
           size=None, at=None, strip=None):
    R = load_states(addon_dir, locale, style, key, size)
    all_keys = list(to_py(R["keys"]()))
    keys = keys or all_keys
    os.makedirs(out_dir, exist_ok=True)
    tiles = []
    for key in keys:
        if strip:
            # One picture per moment, side by side: how an effect moves.
            frames = []
            for t in strip:
                snap = R["run"](key, t)
                if snap is None:
                    break
                snap = to_py(snap)
                frames.append(labelled(draw_state(snap), "%s  t = %.2f s" % (key, t),
                                       snap["title"]))
            if not frames:
                print("  %-14s (this build has no such state)" % key)
                continue
            cols = 2 if len(frames) > 3 else len(frames)
            out = sheet(frames, cols, pad=6)
            path = os.path.join(out_dir, key + "-strip.png")
            out.save(path)
            print("  %-14s %s" % (key, shown_path(path)))
            continue
        snap = R["run"](key, at)
        if snap is None:
            print("  %-14s (this build has no such state)" % key)
            continue
        snap = to_py(snap)
        img = draw_state(snap)
        path = os.path.join(out_dir, key + ".png")
        img.save(path)
        err = snap.get("errors") or 0
        extra = ("  %d guarded error(s): %s" % (err, snap.get("firstError"))) if err else ""
        print("  %-14s %s%s" % (key, shown_path(path), extra))
        tiles.append(labelled(img.resize((img.width // 2, img.height // 2), Image.LANCZOS),
                              snap["title"], key))
    if tiles:
        sheet(tiles, 4, heading=("Manners prompt" + (" -- " + label if label else ""))).save(
            os.path.join(out_dir, "sheet.png"))
    for n in notes:
        print("  note: " + n)


def compare(before_dir, after_dir, out_path):
    """Before and after, one state per row, side by side."""
    keys = []
    for name in sorted(set(os.listdir(before_dir)) | set(os.listdir(after_dir))):
        if name.endswith(".png") and name != "sheet.png":
            keys.append(name[:-4])
    # The render order, where both trees know it, rather than the alphabet.
    try:
        order = list(to_py(load_states(ROOT)["keys"]()))
        keys.sort(key=lambda k: order.index(k) if k in order else len(order))
    except Exception:  # noqa: BLE001 - ordering is a nicety
        pass
    pairs = []
    for key in keys:
        cells = []
        for d, tag in ((before_dir, "before"), (after_dir, "after")):
            p = os.path.join(d, key + ".png")
            if os.path.exists(p):
                img = Image.open(p).convert("RGB")
                img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
            else:
                img = Image.new("RGB", (TILE_W * ZOOM // 2, TILE_H * ZOOM // 2), (30, 30, 34))
            cells.append(labelled(img, "%s -- %s" % (key, tag)))
        w = sum(c.width for c in cells) + 6
        row = Image.new("RGB", (w, max(c.height for c in cells)), (60, 60, 66))
        row.paste(cells[0], (0, 0))
        row.paste(cells[1], (cells[0].width + 6, 0))
        pairs.append(row)
    sheet(pairs, 2, heading="Manners prompt -- before (left) and after (right)").save(out_path)
    print("wrote " + out_path)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    # Outside the checkout by default, so a run leaves nothing for git to see.
    ap.add_argument("--out", default=os.path.join(tempfile.gettempdir(), "manners-renders"))
    ap.add_argument("--addon", default=ROOT, help="the addon tree to draw (default: this one)")
    ap.add_argument("--states", default="", help="comma-separated state keys (default: all)")
    ap.add_argument("--label", default="")
    # The client language, as GetLocale() spells it. The prompt's lines are
    # the translations', so this is how a German or French line that runs off
    # the panel is found without the game.
    ap.add_argument("--locale", default="", help="client language to load the addon as, e.g. deDE")
    # A look to draw every state in (a state that names its own keeps it), and
    # a key bound to the prompt, which the looks that show the key need.
    ap.add_argument("--style", default="", help="draw every state in this look, e.g. arcane")
    ap.add_argument("--key", default="", help="bind this key to the prompt first, e.g. F")
    # How far into its animation each picture is taken, in seconds after the
    # state's last act: one number for every state, or --strip for a film strip.
    ap.add_argument("--at", type=float, default=None, help="seconds into the animation (default: each state's own)")
    ap.add_argument("--strip", default="", help="comma-separated seconds: one film strip per state")
    ap.add_argument("--size", default="",
                    type=lambda v: v if v in ("", "default", "large", "extreme", "tiny") or re.fullmatch(r"\d+x\d+x\d+x\d+", v)
                    else (_ for _ in ()).throw(argparse.ArgumentTypeError("invalid size: " + v)),
                    help="large: 320 x 58, 17 pt, icon 40; extreme: 220 x 48, 17 pt, icon 40; tiny: icon 16; "
                         "or WIDTHxHEIGHTxFONTxICON, 160x32x13x24 say")
    ap.add_argument("--name", default="", help='who is owed, two words ("Elowen Thistledown"); default Anna Aim')
    ap.add_argument("--compare", nargs=3, metavar=("BEFORE", "AFTER", "OUT"))
    args = ap.parse_args()
    if args.name:
        os.environ["MANNERS_RENDER_NAME"] = args.name
    if args.compare:
        compare(*args.compare)
        return
    keys = [k for k in args.states.split(",") if k] or None
    label = args.label or " ".join(x for x in (args.style, args.locale) if x)
    strip = [float(x) for x in args.strip.split(",") if x] or None
    render(os.path.abspath(args.addon), os.path.abspath(args.out), keys, label, args.locale or None,
           args.style or None, args.key or None, args.size or None, args.at, strip)


if __name__ == "__main__":
    main()
