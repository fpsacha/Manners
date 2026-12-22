# Instructions for AI coding agents

This project's full guide is written for agents in general, whatever the tool.
Before doing anything, read these files, in this order:

1. `CLAUDE.md`: the project guide and its hard rules (the name is historical;
   it applies to every agent).
2. `STATUS.md`, its first section *Where I left off*: the last release, what is
   in flight, what waits on the owner and on players.
3. `.claude/docs/lessons.md`: what earlier sessions learned (the 1.11.41
   rollback, what WoW Forever hides from addons, releasing, answering players).

The topic files under `.claude/docs/` hold the detail for each area; `CLAUDE.md`
lists them. Player reports are GitHub issues
(`gh issue list --state open`).

Most important rules: Manners stays small (nothing new ON by default); never
name another addon anywhere; work in a git worktree, never on `master` in the
live tree.

Where things live on this machine (`D:/Projects/WOW_Addons/`):

- `Manners/`: the live tree on `master`. Merges and releases only.
- `Manners-wt-<name>/`: one worktree per piece of work, on its own branch
  (`git worktree add ../Manners-wt-<name> -b <name> master`). Remove it once its
  branch is merged (`git worktree remove`); the branch stays in git.
- `Manners-wt-handdrawn/`: the owner's own hand-drawn look. Never touch it.
- `.manners-selftest-tmp/`: scratch for test runs, and `looks-gemini/`, the paintings
  not chosen. Keep that one. New art is painted with `tools/gemini.py`.
- `GadgetzanBroker/`: a different project.

Keep it tidy: CLAUDE.md's *Housekeeping* section, and `python tools/housekeeping.py --github`
at the start and the end of a session.

Checks while building: `python tools/lint.py`, and the piece's own scenario
file with `python tests/runscenarios.py --file <file>.lua --jobs 2`. Before a
release: `python tools/check.py --lint --flavours --anchors --jobs 4` and
`python tests/runscenarios.py --jobs 4` to `failures: 0` on the exact commit,
then `python tools/release.py X.Y.Z --coauthor "<model> <noreply@anthropic.com>"`
from the live tree (`.claude/docs/release.md`).
