"""The client's own icons and portraits, read off the game installed on this PC, for
tools/render_options.py and tools/walk_options.py to draw with instead of their stand-ins.

    python tools/game_art.py D:/somewhere/art             # Forever's
    MANNERS_GAME_ART=D:/somewhere/art python tools/render_options.py ...

Every client file the addon's code names under Interface/Icons, CharacterFrame, ChatFrame,
RaidFrame, TargetingFrame, Buttons, PaperDollInfoFrame, Cursor and Glues, and every spell icon of
the addon numbers, is written as a PNG named by its path. It reads the
install and changes nothing in it. The files are Blizzard's: the folder stays outside the
repository and is never committed (it refuses one inside).
"""
import glob
import io
import os
import re
import struct
import sys
import zlib

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audit_ids  # noqa: E402
from PIL import Image  # noqa: E402

DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.environ.get("MANNERS_GAME", "D:/wow/World of Warcraft/")
FOLDERS = ("icons", "characterframe", "chatframe", "raidframe", "targetingframe", "buttons", "paperdollinfoframe", "cursor", "glues")


class Casc:
    """Reads files by their number out of an installed game."""

    def __init__(self, product):
        with open(GAME + ".build.info", encoding="utf-8") as f:
            lines = f.read().split("\n")
        head = [h.split("!")[0] for h in lines[0].split("|")]
        rows = [dict(zip(head, x.split("|"))) for x in lines[1:] if x]
        build = next(r for r in rows if r.get("Product") == product)
        config = self.config(build["Build Key"])
        self.index = {}
        for i in range(16):
            self.read_index(sorted(glob.glob(GAME + "Data/data/%02x*.idx" % i))[-1])
        self.keys = self.encoding(self.by_ekey(bytes.fromhex(config["encoding"][1])))
        self.root = self.read_root(self.by_ckey(bytes.fromhex(config["root"][0])))

    @staticmethod
    def config(h):
        out = {}
        with open(GAME + "Data/config/%s/%s/%s" % (h[:2], h[2:4], h), encoding="utf-8") as f:
            for line in f:
                if " = " in line:
                    k, v = line.strip().split(" = ", 1)
                    out[k] = v.split()
        return out

    def read_index(self, path):
        with open(path, "rb") as f:
            d = f.read()
        n = struct.unpack_from("<I", d, 0)[0]
        p = (8 + n + 15) & ~15
        size = struct.unpack_from("<I", d, p)[0]
        p += 8
        for o in range(p, p + size - 17, 18):
            low = struct.unpack_from(">I", d, o + 10)[0]
            self.index.setdefault(d[o:o + 9], ((d[o + 9] << 2) | (low >> 30), low & 0x3FFFFFFF,
                                               struct.unpack_from("<I", d, o + 14)[0]))

    def by_ekey(self, k):
        a, o, s = self.index[k[:9]]
        with open(GAME + "Data/data/data.%03d" % a, "rb") as f:
            f.seek(o)
            return self.blte(f.read(s)[30:])

    def blte(self, d):
        h = struct.unpack(">I", d[4:8])[0]
        if h == 0:
            return self.chunk(d[8:])
        p, out = h, []
        for i in range(int.from_bytes(d[9:12], "big")):
            c = struct.unpack_from(">I", d, 12 + i * 24)[0]
            out.append(self.chunk(d[p:p + c]))
            p += c
        return b"".join(out)

    def chunk(self, c):
        if c[:1] == b"N":
            return c[1:]
        if c[:1] == b"Z":
            return zlib.decompress(c[1:])
        if c[:1] == b"F":
            return self.blte(c[1:])
        raise ValueError("a chunk of kind %r" % c[:1])

    @staticmethod
    def encoding(d):
        ck, ek = d[3], d[4]
        page = struct.unpack(">H", d[5:7])[0] * 1024
        n = struct.unpack(">I", d[9:13])[0]
        p = 22 + struct.unpack(">I", d[18:22])[0] + n * 32
        out = {}
        for i in range(n):
            q, end = p + i * page, p + (i + 1) * page
            while q < end and d[q]:
                out[d[q + 6:q + 6 + ck]] = d[q + 6 + ck:q + 6 + ck + ek]
                q += 6 + ck + ek * d[q]
        return out

    def by_ckey(self, k):
        return self.by_ekey(self.keys[k])

    @staticmethod
    def read_root(d):
        out = {}
        size, version = struct.unpack_from("<2I", d, 4)
        p = size if size < 100 else 12
        while p < len(d):
            n = struct.unpack_from("<I", d, p)[0]
            if version == 2 and size < 100:
                locale, a, b, c = struct.unpack_from("<IIIB", d, p + 4)
                flags = a | b | (c << 17)
                p += 17
            else:
                flags, locale = struct.unpack_from("<II", d, p + 4)
                p += 12
            ids = struct.unpack_from("<%di" % n, d, p)
            p += 4 * n
            keys, number = p, -1
            p += 16 * n
            if not flags & 0x10000000:
                p += 8 * n
            for i, step in enumerate(ids):
                number += step + 1
                if locale & 0x202 or locale == 0xFFFFFFFF:
                    out.setdefault(number, d[keys + 16 * i:keys + 16 * i + 16])
        return out

    def file(self, number):
        return self.by_ckey(self.root[number])


def picture(data):
    """A BLP as an image. Pillow reads all but the plain, uncompressed kind."""
    if data[:4] == b"BLP2" and data[8] == 3:
        width, height, start = struct.unpack_from("<3I", data, 12)
        return Image.frombytes("RGBA", (width, height), data[start:start + 4 * width * height], "raw", "BGRA")
    if data[:4] == b"BLP2" and data[8] == 1 and data[9] == 1:
        # A palette with one bit of alpha a pixel, which Pillow reads as all clear.
        width, height, start = struct.unpack_from("<3I", data, 12)
        colours, bits = data[148:148 + 1024], data[start + width * height:]
        pixels = bytearray()
        for i, c in enumerate(data[start:start + width * height]):
            pixels += colours[4 * c:4 * c + 3] + (b"\xff" if bits[i >> 3] >> (i & 7) & 1 else b"\0")
        return Image.frombytes("RGBA", (width, height), bytes(pixels), "raw", "BGRA")
    image = Image.open(io.BytesIO(data))
    image.load()
    return image


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = os.path.abspath(sys.argv[1])
    if os.path.commonprefix([out.lower() + os.sep, DIR.lower() + os.sep]) == DIR.lower() + os.sep:
        sys.exit("game_art: %s is inside the repository; the client's art is never committed" % out)
    os.makedirs(out, exist_ok=True)
    cache = os.path.join(os.environ.get("TEMP", "."), "manners-audit-cache")
    ids = {(r["FilePath"] + r["FileName"]).replace("/", "\\").lower(): int(r["ID"])
           for r in audit_ids.rows(audit_ids.fetch("camelot", "ManifestInterfaceData", cache))}
    want, numbers = set(), set()
    for path in glob.glob(DIR + "/**/*.lua", recursive=True):
        if (os.sep + "tests" + os.sep) in path:
            continue
        with open(path, encoding="utf-8", errors="ignore") as f:
            text = f.read()
        want |= {m.replace("\\\\", "\\").lower() for m in re.findall(r"Interface\\\\[\w\\-]+", text)}
        want |= {"interface\\icons\\" + m.lower() for m in re.findall(r'"((?:INV|Spell|Ability|Trade)_[\w&-]+)"', text)}
        numbers |= {int(n) for n in re.findall(r"\b\d{2,7}\b", text)}
    want = {w for w in want if w.split("\\")[1] in FOLDERS}
    want |= {k[:-4] for k in ids if "\\temporaryportrait-" in k}
    game, written, missing = Casc("wowf"), 0, []
    # Each spell the addon numbers, and its icon by its own number.
    spells = {int(r["SpellID"]): audit_ids.num(r["SpellIconFileDataID"])
              for r in audit_ids.rows(audit_ids.fetch("camelot", "SpellMisc", cache)) if int(r["SpellID"]) in numbers}
    with open(os.path.join(out, "spells.txt"), "w", encoding="utf-8", newline="") as f:
        f.write("".join("%d %d\n" % x for x in sorted(spells.items())))
    for icon in set(spells.values()):
        ids["icon~%d.blp" % icon] = icon
        want.add("icon~%d" % icon)
    for name in sorted(want):
        number = ids.get(name + ".blp")
        try:
            image = picture(game.file(number))
        except (KeyError, OSError, ValueError, NotImplementedError):
            missing.append(name)
            continue
        image.convert("RGBA").save(os.path.join(out, name.replace("\\", "~") + ".png"))
        written += 1
    print("game_art: %d files in %s; %d not on this PC: %s" % (written, out, len(missing), ", ".join(missing[:8])))


if __name__ == "__main__":
    main()
