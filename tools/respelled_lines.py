"""The earlier translations of every In character line, for the lines a player left out.

    python tools/respelled_lines.py            # write Locales/Respelled/<code>.lua
    python tools/respelled_lines.py --check    # only say whether they are current (exit 1)

A line left out (speech.leftOut) is saved as the player read it, in their language. When a
translation of it is mended, the saved text matches no line any more and the line would be
said again. So each language has a small file with every reading a release gave a line of
Phrases.lua and no longer gives, and the English line it stands for; RP.Now (Phrases.lua)
turns the saved text into today's. The English is RP.RESPELLED's, by hand.

The readings come from the release tags since the button that leaves a line out (v1.11.27).
Run it after changing a translation of a line of Phrases.lua. With no tags at hand (a
shallow checkout) --check has nothing to compare and says so.
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from build_locale import LANGUAGES, lua_string  # noqa: E402

FIRST = (1, 11, 27)
FOLDER = os.path.join(ROOT, "Locales", "Respelled")
ENTRY = re.compile(r'^L\["((?:[^"\\]|\\.)*)"\] = "((?:[^"\\]|\\.)*)"$', re.M)


def text(literal):
    return re.sub(r"\\(\d{1,3}|.)", lambda m: chr(int(m[1])) if m[1].isdigit()
                  else {"n": "\n", "t": "\t", "r": "\r"}.get(m[1], m[1]), literal)


def entries(source):
    """{English: translation} of a language file."""
    return {text(k): text(v) for k, v in ENTRY.findall(source.replace("\r\n", "\n"))}


def tags():
    out = subprocess.run(["git", "tag", "-l", "v*"], cwd=ROOT, capture_output=True, text=True).stdout.split()
    found = []
    for tag in out:
        m = re.fullmatch(r"v(\d+)\.(\d+)\.(\d+)", tag)
        if m and tuple(map(int, m.groups())) >= FIRST:
            found.append((tuple(map(int, m.groups())), tag))
    return [tag for _, tag in sorted(found)]


def old_files(names):
    """{name: text} of `tag:path` names, read in one go."""
    shas = subprocess.run(["git", "cat-file", "--batch-check=%(objectname)"], cwd=ROOT,
                          input="\n".join(names).encode() + b"\n", capture_output=True, check=True).stdout.decode().splitlines()
    shas = {name: sha for name, sha in zip(names, shas) if re.fullmatch(r"[0-9a-f]{40}", sha)}
    blobs = blob_texts(sorted(set(shas.values())))
    return {name: blobs[sha] for name, sha in shas.items()}


def blob_texts(names):
    run = subprocess.run(["git", "cat-file", "--batch"], cwd=ROOT, input="\n".join(names).encode() + b"\n",
                         capture_output=True, check=True).stdout
    out, at = {}, 0
    for name in names:
        end = run.index(b"\n", at)
        head = run[at:end].split()
        at = end + 1
        if head[-1] == b"missing":
            continue
        size = int(head[2])
        out[name] = run[at:at + size].decode("utf-8")
        at += size + 1
    return out


def english():
    """{an English line: the line it is today} for every line of Phrases.lua."""
    source = open(os.path.join(ROOT, "Phrases.lua"), encoding="utf-8").read()
    now = {text(k): text(k) for k in re.findall(r'L\["((?:[^"\\]|\\.)*)"\]', source)}
    start = source.index("\nRP.RESPELLED = {")
    block = source[start:source.index("\n}\n", start)]
    for old, new in re.findall(r'\["((?:[^"\\]|\\.)*)"\]\s*=\s*"((?:[^"\\]|\\.)*)"', block):
        now[text(old)] = text(new)
    return now


def files():
    """{code: the file's text}, or None with no release tag at hand."""
    releases = tags()
    if not releases:
        return None
    lines, out = english(), {}
    old = old_files(["%s:Locales/%s.lua" % (tag, code) for tag in releases for code in LANGUAGES])
    for code, (language, _) in LANGUAGES.items():
        today = entries(open(os.path.join(ROOT, "Locales", code + ".lua"), encoding="utf-8").read())
        reads, found = set(today.values()), {}
        # Most releases hold most lines as the one before did: each is read once.
        every = set()
        for tag in releases:
            every.update(old.get("%s:Locales/%s.lua" % (tag, code), "").replace("\r\n", "\n").split("\n"))
        for key, said in ENTRY.findall("\n".join(every)):
            key, said = text(key), text(said)
            # A text that is some line's reading today stays that line's.
            if key in lines and said not in reads and said != key:
                found.setdefault(said, set()).add(lines[key])
        guard = re.search(r"\n(if ns\.LOCALE[^\n]*)\n", open(os.path.join(ROOT, "Locales", code + ".lua"), encoding="utf-8").read())[1]
        body = ["-- %s. Written by tools/respelled_lines.py: what an In character line read in an" % language,
                "-- earlier release, and its English. A line left out then stays out (RP.Now).",
                "local _, ns = ...", guard, "ns.RESPELLED = {"]
        body += ["\t[%s] = %s," % (lua_string(said), lua_string(keys.pop()))
                 for said, keys in sorted(found.items()) if len(keys) == 1]
        out[code] = "\n".join(body + ["}", ""])
    return out


def stale():
    """The languages whose file is not what it should be; None with no tags."""
    want = files()
    if want is None:
        return None
    bad = []
    for code, body in want.items():
        path = os.path.join(FOLDER, code + ".lua")
        have = open(path, encoding="utf-8", newline="").read().replace("\r\n", "\n") if os.path.exists(path) else None
        if have != body:
            bad.append(code)
    return bad


def main():
    if "--check" in sys.argv[1:]:
        bad = stale()
        if bad is None:
            print("respelled: no release tags here, nothing to compare with")
        elif bad:
            print("respelled: out of date for %s: python tools/respelled_lines.py" % ", ".join(bad))
            return 1
        else:
            print("respelled: current")
        return 0
    want = files()
    if want is None:
        print("respelled: no release tags here (git fetch --tags)")
        return 1
    os.makedirs(FOLDER, exist_ok=True)
    for code, body in want.items():
        with open(os.path.join(FOLDER, code + ".lua"), "w", encoding="utf-8", newline="") as f:
            f.write(body)
        print("%s: %d earlier readings" % (code, body.count("\n\t[")))
    return 0


if __name__ == "__main__":
    sys.exit(main())
