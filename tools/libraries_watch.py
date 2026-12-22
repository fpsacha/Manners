"""Have the libraries in .pkgmeta moved on from the versions named there?

    python tools/libraries_watch.py

Each library is pinned to a tag or a commit, so a release ships what somebody chose
and not what its project holds that night. This asks each project what it has now
and prints one line a library: `ok`, or what is newer. Nothing is changed: read what
the project changed, write the new tag or commit in .pkgmeta, and look at the addon
with it (tools/install_package.py puts a built zip in the game).

A git project is asked with `git ls-remote`: a pinned commit against the tip of its
main branch, a pinned tag against its newest version tag. CurseForge's SVN lists its
tags as a web page. Exit 0 when none has moved, 1 when one has, 2 when a project
could not be read.
"""
import os
import re
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENTRY = re.compile(r"^  Libs/([^:\s]+):\s*\n\s+url: (\S+)\n\s+(tag|commit): (\S+)", re.M)


def newest(tags):
    """The highest vX.Y.Z of a list of tags, or None."""
    versions = [t for t in tags if re.fullmatch(r"v\d+(\.\d+)*", t)]
    return max(versions, key=lambda t: [int(n) for n in t[1:].split(".")], default=None)


def upstream(url, kind):
    """What the project has now where .pkgmeta names a tag or a commit, or None."""
    if url.startswith("https://github.com/"):
        repository = "/".join(url.split("/")[:5])       # a folder may stand behind it
        what = ["HEAD"] if kind == "commit" else ["refs/tags/*"]
        r = subprocess.run(["git", "ls-remote", repository] + what, capture_output=True, text=True, timeout=60)
        lines = [line.split("\t") for line in r.stdout.splitlines()]
        if kind == "commit":
            return lines[0][0] if lines else None
        return newest(name.split("/")[-1] for _, name in lines)
    page = urllib.request.urlopen(url.split("/trunk")[0] + "/tags/", timeout=60).read().decode("utf-8", "replace")
    return newest(re.findall(r'href="([^"/]+)/"', page))


def main():
    with open(os.path.join(ROOT, ".pkgmeta"), encoding="utf-8") as f:
        entries = ENTRY.findall(f.read())
    moved, unread, asked = 0, 0, {}
    for name, url, kind, pinned in entries:
        project = (url.rsplit("/", 1)[0] if url.count("/") > 4 else url, kind)
        if project not in asked:
            try:
                asked[project] = upstream(url, kind)
            except (OSError, subprocess.SubprocessError) as error:
                asked[project] = None
                print("  (%s: %s)" % (url, error))
        now = asked[project]
        if now is None:
            unread += 1
            said = "could not be read"
        elif now == pinned:
            said = "ok"
        else:
            moved += 1
            said = "MOVED: now %s" % now
        print("  %-22s %-42s %s" % (name, pinned, said))
    print("libraries_watch: %d of %d moved%s" % (
        moved, len(entries), ", %d could not be read" % unread if unread else ""))
    return 2 if unread or not entries else 1 if moved else 0


if __name__ == "__main__":
    sys.exit(main())
