"""What the store pictures were drawn from, in one hash. Not shipped.

tools/make-screenshots.py writes it to .github/media/drawn.json after a full
run, and tests/validate.py works it out again: a picture nobody drew again
after the tool, a backdrop or an icon changed is then a failure and not a page
that quietly shows last month's words. Ten of the sixteen were five weeks old
when this was written. It does not see a change of the addon's own look; that
one is a line in RELEASING.md. No Pillow here: validate.py runs without it.
"""
import hashlib
import io
import json
import os
import re

RECORD = os.path.join(".github", "media", "drawn.json")


def source_hash(root):
    """The tool's source without GALLERY, whose titles and alt texts are on no
    picture, then every backdrop and icon, by name."""
    with io.open(os.path.join(root, "tools", "make-screenshots.py"), encoding="utf-8") as f:
        source = f.read()
    source = re.sub(r"^GALLERY = \[\n.*?^\]\n", "", source, count=1, flags=re.M | re.S)
    h = hashlib.sha1(source.encode("utf-8"))
    for folder in ("backdrops", "icons", os.path.join("icons", "painted")):
        path = os.path.join(root, "tools", folder)
        for name in sorted(os.listdir(path)):
            if name.endswith(".jpg"):
                with io.open(os.path.join(path, name), "rb") as f:
                    h.update(name.encode("utf-8") + f.read())
    return h.hexdigest()


def write(root, names):
    with io.open(os.path.join(root, RECORD), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps({"source": source_hash(root), "pictures": names}, indent=1) + "\n")


def read(root):
    try:
        with io.open(os.path.join(root, RECORD), encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}
