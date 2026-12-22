"""Which pieces of the scenario suite a run found green, for the next run of the same tree.

selftest.yml judges the mutations on 48 runners, and each of them ran every piece of
the suite on the same clean tree first. One job does that once (selftest.py --plan) and
keeps the answer here; a part (--clean-kept) takes it for its own when its own tree
hashes the same, file by file, and runs the pieces itself on any other.
"""
import json
import os


def keep(path, tree, pieces):
    """pieces: {name: seconds}, every one of them green on the tree hashed `tree`."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".tmp", "w", encoding="utf-8") as f:
        json.dump({"tree": tree, "pieces": pieces}, f)
    os.replace(path + ".tmp", path)


def kept(path, tree):
    """{name: seconds} of the pieces kept for this very tree; empty for any other."""
    try:
        with open(path, encoding="utf-8") as f:
            held = json.load(f)
        if held["tree"] != tree:
            return {}
        return {str(name): float(seconds) for name, seconds in held["pieces"].items()}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}
