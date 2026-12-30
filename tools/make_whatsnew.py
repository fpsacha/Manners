#!/usr/bin/env python3
"""Write WhatsNew.lua, the options window's "What's new" fold, from CHANGELOG.md.

    python tools/make_whatsnew.py           # rewrite WhatsNew.lua
    python tools/make_whatsnew.py --check   # exit 1 when it is not current
    python tools/make_whatsnew.py --selftest  # the cutting, and the top notes' entries

The fold at the foot of Start here shows the newest release's notes in short
-- each `###` section's title in the changelog's own order (Highlights first),
and under it each entry's bold lead with its first sentence -- and under them
the RELEASES - 1 releases before it, the highlights of each alone (its first
section where it has none). The newest release is
the first `## ` section of CHANGELOG.md that holds an entry and has a version:
"Unreleased" is passed over, and tests/setversion.py runs this tool once it has
given that heading its version.

A release's date is the line in italics right under its heading where there is
one (`*14 November 2026*`, written with the notes), else the date of its tag
(`git log -1 vX.Y.Z`), else none. A clone without tags therefore writes the
earlier releases without their dates: run it where the tags are.

The text is the changelog's own English: release notes are not among the
translated strings. Run it after any change to the top of CHANGELOG.md;
tests/scenarios/whatsnew.lua holds WhatsNew.lua to the changelog. --selftest
also shortens the entries still under "Unreleased", which no other check draws
before the release that names them.
Standard library only.
"""
import io
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHANGELOG = os.path.join(ROOT, "CHANGELOG.md")
OUT = os.path.join(ROOT, "WhatsNew.lua")

# How many releases the fold shows: the newest in sections, the rest in brief.
RELEASES = 4
# The longest an entry may be drawn: its lead and first sentence, or this much.
LONGEST = 220
# The most the notes of one release may be: entries, and characters, where the Discord
# post of them stops (.github/workflows/discord.yml).
MOST_ENTRIES, MOST_CHARS = 20, 3900
# Sections whose title starts so come last and are the whole list: for the pages
# (CurseForge, Wago, GitHub) alone, outside the two limits and never in the game.
WHOLE = "Every fix"
# An entry's lead in the game's yellow, which the options window draws as its own
# ink (Options/Window/Bind.lua), as it does the sections' titles
# (Options/Start.lua, News): one colour, as a title says what it holds.
LEAD, WHITE, END = "|cffffd100", "|cffffffff", "|r"
# What is ours and no player's: an entry about it does not belong in the notes.
OURS = re.compile(r"\bCI\b|\bmutations?\b|\bbaselines?\b", re.I)


MONTHS = ("January February March April May June July August September October"
          " November December").split()
DATE_LINE = re.compile(r"^\*(\d{1,2} [A-Z][a-z]+ \d{4})\*$")


def tag_date(version):
    """The day `v<version>` was tagged, as "13 November 2026", or None."""
    try:
        r = subprocess.run(["git", "log", "-1", "--format=%cs", "v" + version, "--"], cwd=ROOT,
                           capture_output=True, text=True)
    except OSError:
        return None
    m = re.match(r"(\d{4})-(\d{2})-(\d{2})", r.stdout.strip()) if r.returncode == 0 else None
    if not m:
        return None
    return "%d %s %s" % (int(m.group(3)), MONTHS[int(m.group(2)) - 1], m.group(1))


def releases(text, limit=RELEASES):
    """[{version, date, sections: [(title, [entry, ...])]}], newest first: the
    first `limit` `## ` sections of the changelog that hold an entry."""
    out = []
    parts = re.split(r"(?m)^## (\S+)[ \t]*$", text)
    for i in range(1, len(parts) - 1, 2):
        version, block = parts[i], parts[i + 1]
        if version.lower() == "unreleased":
            continue
        sections, title, entry, date = [], None, None, None
        for line in block.splitlines():
            if title is None and date is None and DATE_LINE.match(line.strip()):
                date = DATE_LINE.match(line.strip()).group(1)
            elif line.startswith("### "):
                title, entry = line[4:].strip(), None
                sections.append((title, []))
            elif line.startswith("- ") and title is not None:
                entry = [line[2:].strip()]
                sections[-1][1].append(entry)
            elif line.startswith("  ") and line.strip() and entry is not None:
                entry.append(line.strip())
            elif not line.strip():
                entry = None
        sections = [(t, [" ".join(e) for e in es]) for t, es in sections if es and not t.startswith(WHOLE)]
        if sections:
            out.append({"version": version, "date": date or tag_date(version), "sections": sections})
            if len(out) == limit:
                break
    return out


def clip(body):
    """`body`, or its first LONGEST characters up to a whole word. A name in
    `**bold**` or `*italics*` the cut would split is left out whole: half a
    pair of asterisks reaches the player as asterisks."""
    if len(body) <= LONGEST:
        return body
    cut = body[:LONGEST].rsplit(" ", 1)[0]
    for mark in (r"\*\*", r"(?<!\*)\*(?!\*)"):
        found = [m.start() for m in re.finditer(mark, cut)]
        if len(found) % 2:
            cut = cut[:found[-1]]
    return cut.rstrip(" ,;:(") + "..."


def short(entry):
    """An entry's bold lead and its first sentence, in the game's colour codes."""
    lead, rest = "", entry
    gap = ""
    m = re.match(r"\*\*(.+?)\*\*(\s*)(.*)$", entry)
    if m:
        lead, gap, rest = m.groups()
    first = re.match(r"(.+?[.!?])(\s|$)", rest)
    body = clip(first.group(1) if first else rest).replace("`", "")
    body = re.sub(r"\*\*(.+?)\*\*", lambda x: WHITE + x.group(1) + END, body)
    body = re.sub(r"\*(.+?)\*", lambda x: WHITE + x.group(1) + END, body)
    lead = lead.replace("*", "").replace("`", "")
    if lead and body:
        return LEAD + lead + END + (" " if gap else "") + body
    return (LEAD + lead + END) if lead else body


def quote(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def build():
    text = io.open(CHANGELOG, encoding="utf-8").read()
    out = ["-- GENERATED by tools/make_whatsnew.py from the top of CHANGELOG.md. Do not",
           "-- edit by hand: change the changelog and run the tool. The newest releases'",
           "-- notes in short, newest first, for the \"What's new\" fold on Start here",
           "-- (Options/Start.lua, News).",
           "local _, ns = ...",
           "",
           "ns.WhatsNew = {"]
    for i, release in enumerate(releases(text)):
        sections = release["sections"]
        if i:
            sections = [s for s in sections if s[0].lower() == "highlights"] or sections[:1]
        out.append("\t{ version = %s, date = %s, sections = {" % (
            quote(release["version"]), quote(release["date"]) if release["date"] else "nil"))
        for title, entries in sections:
            out.append("\t\t{ title = %s, entries = {" % quote(title))
            for e in entries:
                out.append("\t\t\t%s," % quote(short(e)))
            out.append("\t\t} },")
        out.append("\t} },")
    out.append("}")
    out.append("")
    return "\n".join(out)


def too_long(text):
    """What is too much about the notes under "Unreleased", as a list of one or none."""
    top = re.search(r"(?ims)^## unreleased[ \t]*$(.*?)(?=^## |\Z)", text)
    body = (top.group(1) if top else "").split("\n### " + WHOLE, 1)[0].strip()
    count = len(re.findall(r"(?m)^- ", body))
    if count <= MOST_ENTRIES and len(body) <= MOST_CHARS:
        return []
    return ["Unreleased has %d entries and %d characters; %d and %d are the most"
            % (count, len(body), MOST_ENTRIES, MOST_CHARS)]


def selftest():
    """The cut beside, inside and after a name, and every entry of the
    changelog's top section, "Unreleased" or not, with no Markdown left and no
    more of them than a player reads."""
    pad = "word " * 42  # 210 characters: the cut falls in what follows
    end = "word..."
    cases = [
        ("a short line", "**A** and *b*.", "**A** and *b*."),
        ("inside a bold name", pad + "**Gift of the Naaru** at last.", end),
        ("inside a name in italics", pad + "*In a fight, my key* casts.", end),
        ("after a whole name", "**Stoneform** and *In a fight* " + pad, None),
    ]
    missed = [what for what, body, want in cases
              if want is not None and not clip(body).endswith(want)]
    for what, body, _ in cases:
        drawn = short(body)
        if "*" in drawn or drawn.count("|c") != drawn.count(END):
            missed.append(what + ": " + drawn[-60:])
    for body, bad in (("**A thing**, such as this.", END + " ,"), ("**A thing**: this.", END + " :")):
        if bad in short(body):
            missed.append("a gap before the point: " + short(body))
    text = io.open(CHANGELOG, encoding="utf-8").read()
    for release in releases(text):
        for title, entries in release["sections"]:
            missed += ["%s: an entry about our own tools: %s" % (release["version"], e)
                       for e in entries if OURS.search(e)]
    missed += too_long(text)
    text = re.sub(r"(?mi)^## unreleased[ \t]*$", "## 0.0.0", text, count=1)
    for release in releases(text, 1):
        for title, entries in release["sections"]:
            for entry in entries:
                drawn = short(entry)
                if OURS.search(entry):
                    missed.append("%s: an entry about our own tools: %s" % (title, entry))
                if "*" in drawn or "`" in drawn:
                    missed.append("%s: an entry still holds Markdown: %s" % (title, drawn))
    if missed:
        print("make_whatsnew selftest: MISSED " + "; ".join(missed))
        return 1
    print("make_whatsnew selftest: ok")
    return 0


def main(argv):
    if "--selftest" in argv:
        return selftest()
    want = build()
    if "--check" in argv:
        have = io.open(OUT, encoding="utf-8", newline="").read() if os.path.exists(OUT) else ""
        if have != want:
            print("make_whatsnew: WhatsNew.lua is not current with CHANGELOG.md -- run python tools/make_whatsnew.py")
            return 1
        print("make_whatsnew: ok -- WhatsNew.lua is current")
        return 0
    io.open(OUT, "w", encoding="utf-8", newline="").write(want)
    print("make_whatsnew: wrote WhatsNew.lua")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
