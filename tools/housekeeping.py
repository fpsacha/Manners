"""What is left lying around: worktrees, branches, stray files and stale issues.

    python tools/housekeeping.py           # a report, changes nothing
    python tools/housekeeping.py --github  # also the remote branches and the open issues

Report only: it never deletes. Each line says what to do with what it found, as
CLAUDE.md's *Housekeeping* section asks:

  - a worktree whose branch is merged into master: `git worktree remove <path>`;
  - a worktree with uncommitted work: commit it (or ask the owner) first;
  - a worktree on no branch: whether it holds commits nothing else has;
  - a local branch merged into master and out of every worktree: `git branch -d`;
  - a branch not merged and untouched for STALE_DAYS: tag it `archive/<name>`,
    then delete it (`git tag archive/<b> <b> && git branch -D <b>`);
  - an untracked file at the repository's root or under .claude/worktrees;
  - the tests' scratch, in the temporary folder and in SCRATCH, once it is large;
  - with --github: a nightly workflow that is red or has not been green for
    NIGHT_DAYS (what goes red there is fixed the next day, if somebody is told),
    a remote branch merged into master, a player's issue nobody has answered or
    that has no `player` label, and an issue labelled `waiting` with no activity
    for WAITING_DAYS (close it with a comment that invites the player back).

The owner's hand-drawn look (branch `hand-drawn`) is never reported.
"""
import argparse
import datetime
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STALE_DAYS = 14
WAITING_DAYS = 7
NEVER = {"master", "hand-drawn"}
OWNER = "fpsacha"  # who answers the issues, on GitHub
NIGHTS = ("nightly.yml", "selftest.yml", "fuzz.yml")
NIGHT_DAYS = 2
# Where the suites are pointed on the owner's machine (TMP), beside the checkouts.
SCRATCH = os.path.join(os.path.dirname(ROOT), ".manners-selftest-tmp")
SCRATCH_ENTRIES, SCRATCH_GB = 500, 1.0
# Kept from one run to the next on purpose: downloads, the trace, the logs.
KEPT = ("manners-audit-", "manners-selftest-trace", "manners-check", "manners-locale-todo")


def git(*args, cwd=ROOT, check=True):
    done = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, encoding="utf-8")
    if check and done.returncode != 0:
        return ""
    return done.stdout.strip()


def merged(branch):
    return subprocess.run(["git", "merge-base", "--is-ancestor", branch, "master"], cwd=ROOT,
                          capture_output=True).returncode == 0


def age_days(ref):
    stamp = git("log", "-1", "--format=%ct", ref)
    if not stamp:
        return None
    return (datetime.datetime.now().timestamp() - int(stamp)) / 86400


def worktrees():
    out, path, branch = [], None, None
    for line in git("worktree", "list", "--porcelain").splitlines() + [""]:
        if line.startswith("worktree "):
            path = line[9:]
        elif line.startswith("branch "):
            branch = line[7:].replace("refs/heads/", "")
        elif line == "" and path:
            out.append((path, branch))
            path, branch = None, None
    return out


def night_words(workflow, runs, now):
    """What is wrong with a nightly workflow, in a line, or None. `runs` as
    `gh run list --json databaseId,conclusion,status,createdAt` gives them. A
    cancelled run said nothing either way."""
    when = lambda r: datetime.datetime.fromisoformat(r["createdAt"].replace("Z", "+00:00"))
    done = sorted((r for r in runs if r.get("status") == "completed" and r.get("conclusion") != "cancelled"),
                  key=when, reverse=True)
    red = []
    for r in done:
        if r["conclusion"] == "success":
            break
        red.append(r)
    green = done[len(red)] if len(red) < len(done) else None
    if red:
        return "%s has been red since %s%s (%d run%s): gh run view %s --log-failed" % (
            workflow, "" if green else "before ", when(red[-1]).date(), len(red), "" if len(red) == 1 else "s",
            red[0]["databaseId"])
    if green is None:
        return "%s has no finished run to read" % workflow
    if (now - when(green)).days >= NIGHT_DAYS:
        return "%s was last green on %s and has not finished since" % (workflow, when(green).date())
    return None


def nights():
    """The lines for every nightly workflow on master, by asking GitHub."""
    out = []
    now = datetime.datetime.now(datetime.timezone.utc)
    for workflow in NIGHTS:
        try:
            done = subprocess.run(["gh", "run", "list", "--workflow", workflow, "--branch", "master", "--limit", "20",
                                   "--json", "databaseId,conclusion,status,createdAt"],
                                  cwd=ROOT, capture_output=True, text=True, encoding="utf-8")
            words = done.returncode and "gh could not list the runs of %s: %s" % (
                workflow, done.stderr.strip() or "no answer") or night_words(
                    workflow, json.loads(done.stdout or "[]"), now)
        except (OSError, ValueError) as error:
            words = "gh could not list the runs of %s: %s" % (workflow, error)
        if words:
            out.append(words)
    return out


def issue_words(issues, now):
    """What is left to do about the open issues, a line each. `issues` as
    `gh issue list --json number,title,updatedAt,labels,author,comments` gives them.
    One the owner opened is a note of his own, and waits for no answer."""
    out = []
    for issue in issues:
        number, title = issue["number"], issue["title"][:60]
        labels = {label["name"] for label in issue["labels"]}
        updated = datetime.datetime.fromisoformat(issue["updatedAt"].replace("Z", "+00:00"))
        days = (now - updated).days
        if "waiting" in labels:
            if days >= WAITING_DAYS:
                out.append("issue #%d waiting %d days with no word: close it, inviting the player back (%s)"
                           % (number, days, title))
        elif (issue.get("author") or {}).get("login") == OWNER:
            continue
        elif not any((c.get("author") or {}).get("login") == OWNER for c in issue["comments"]):
            out.append("issue #%d has no answer yet: read it and answer (%s)" % (number, title))
        elif "player" not in labels:
            out.append("issue #%d has no player label (%s)" % (number, title))
    return out


def detached(path):
    """A worktree on no branch: its commits are lost with the folder unless a
    branch or a tag holds them."""
    own = git("rev-list", "--count", "HEAD", "--not", "--branches", "--tags", "--remotes", cwd=path)
    if own and int(own) > 0:
        return ("worktree %s is on no branch and holds %s commit(s) nothing else has: git branch <name> there,"
                " or check they are merged another way" % (path, own))
    return "worktree %s is on no branch and holds nothing of its own: git worktree remove" % path


def holder(branch):
    """Another branch that holds the whole of this one and more."""
    tip = git("rev-parse", branch)
    for line in git("branch", "--contains", branch, "--format=%(objectname) %(refname)").splitlines():
        commit, _, name = line.partition(" ")
        if commit != tip and name.startswith("refs/heads/"):
            return name[len("refs/heads/"):]
    return None


def scratch_size(folder):
    """(entries, GB) of what the suites left in a folder."""
    entries = size = 0
    try:
        for item in os.scandir(folder):
            if not item.name.startswith("manners-") or item.name.startswith(KEPT):
                continue
            entries += 1
            if item.is_dir(follow_symlinks=False):
                for top, _, names in os.walk(item.path):
                    for name in names:
                        try:
                            size += os.path.getsize(os.path.join(top, name))
                        except OSError:
                            pass
            else:
                size += item.stat().st_size
    except OSError:
        pass
    return entries, size / 2.0 ** 30


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--github", action="store_true", help="also remote branches and waiting issues")
    args = parser.parse_args()
    todo = []

    live = os.path.normcase(os.path.abspath(ROOT))
    # The branch this runs from is the work in hand, whatever it holds.
    in_worktree = {git("branch", "--show-current")}
    for path, branch in worktrees():
        if os.path.normcase(os.path.abspath(path)) == live:
            continue
        in_worktree.add(branch)
        if not os.path.isdir(path):
            todo.append("worktree %s is gone from the disk: git worktree prune" % path)
            continue
        if branch in NEVER:
            continue
        dirty = git("status", "--porcelain", cwd=path)
        if dirty:
            todo.append("worktree %s (%s) has uncommitted work: commit it or ask the owner" % (path, branch))
        elif branch is None:
            todo.append(detached(path))
        elif merged(branch):
            todo.append("worktree %s: %s is merged, remove it (git worktree remove)" % (path, branch))
        elif holder(branch):
            todo.append("worktree %s: all of %s is in %s: if its work is done, remove it and delete the branch"
                        % (path, branch, holder(branch)))

    for branch in git("branch", "--format=%(refname:short)").splitlines():
        if branch in NEVER or branch in in_worktree:
            continue
        if merged(branch):
            todo.append("branch %s is merged: git branch -d %s" % (branch, branch))
        else:
            days = age_days(branch)
            if holder(branch):
                todo.append("all of branch %s is in %s: git branch -D %s once that is merged" % (branch, holder(branch), branch))
            elif days is not None and days > STALE_DAYS:
                todo.append("branch %s untouched for %d days: tag archive/%s, then delete it" % (branch, days, branch))

    for line in git("status", "--porcelain", "--untracked-files=all").splitlines():
        if line.startswith("?? "):
            name = line[3:]
            if "/" not in name.rstrip("/") or name.startswith(".claude/worktrees/"):
                todo.append("untracked %s: delete it, or commit it where it belongs" % name)

    for folder in {os.path.normcase(p): p for p in (tempfile.gettempdir(), SCRATCH)}.values():
        entries, gb = scratch_size(folder)
        if entries > SCRATCH_ENTRIES or gb > SCRATCH_GB:
            todo.append("the tests left %d things, %.1f GB, in %s: clear its manners-* folders older than a"
                        " day (not %s)" % (entries, gb, folder, ", ".join(KEPT)))

    if args.github:
        todo.extend(nights())
        git("fetch", "--prune", "--quiet", "origin")
        for ref in git("branch", "-r", "--merged", "origin/master", "--format=%(refname:short)").splitlines():
            name = ref.split("/", 1)[-1]
            if ref in ("origin", "origin/master", "origin/HEAD") or name in NEVER:
                continue
            todo.append("remote branch %s is merged: git push origin --delete %s" % (name, name))
        done = subprocess.run(["gh", "issue", "list", "--state", "open", "--limit", "100",
                               "--json", "number,title,updatedAt,labels,author,comments"], cwd=ROOT, capture_output=True, text=True,
                              encoding="utf-8")
        if done.returncode == 0:
            todo.extend(issue_words(json.loads(done.stdout or "[]"), datetime.datetime.now(datetime.timezone.utc)))
        else:
            todo.append("gh could not list the issues: %s" % (done.stderr.strip() or "no answer"))

    if not todo:
        print("housekeeping: nothing left lying around")
        return 0
    print("housekeeping: %d thing(s) to tidy" % len(todo))
    for line in todo:
        print("  - " + line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
