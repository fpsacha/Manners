---
description: Release flow: notes and docs, the whole suite green, tools/release.py, no question asked
argument-hint: "X.Y.Z[-alpha.N|-beta.N]"
---
Release `$ARGUMENTS` (only `X.Y.Z`, `X.Y.Z-alpha.N`, `X.Y.Z-beta.N`; a release
candidate is the next beta). RELEASING.md has the reasons. In order, stopping
at the first red:

1. On `master`, clean tree (`git status`), every worktree branch merged.
   `python tools/clients_watch.py`: a drifted interface number is changed first
   (`tools/maketocs.py` FLAVOURS, then `python tools/maketocs.py`).
2. The documentation is current before anything else: `README.md`'s player
   sections for every new or changed setting, `STATUS.md` (version, open items),
   the listing files in `.github/` where a feature is new, `CLAUDE.md` and
   its topic files under `.claude/docs/`, `tools/README.md` and `tests/README.md` where a file, tool or rule changed.
   Top of `CHANGELOG.md` is `## Unreleased` with notes written for players (they
   are the CurseForge, Wago and GitHub text): no "untested", "mock client" or
   "not tried in game". `release.py` refuses an empty section.
3. The whole suite is green on the exact commit: `python tests/runscenarios.py
   --jobs 4` ends with `failures: 0`, or CI passed on it. The mutation selftest and
   the other clients' whole suites run at night on GitHub (`gh run list --workflow
   nightly.yml --limit 1`, the same for `selftest.yml`): say so if one is red; it
   does not stop a release.
4. `python tools/check.py --quick` (under a minute).
5. Dry run, and read it: `python tools/release.py $ARGUMENTS --dry-run`
6. Release without asking (the owner, 21 November), with the Co-Authored-By line (`--coauthor` reads the same in bash and in PowerShell;
   an environment prefix does not):
   `python tools/release.py $ARGUMENTS --coauthor "<this session's name and address>"`
   It sets the version (`tests/setversion.py`), commits "Manners X.Y.Z", pushes
   master, waits for CI (not when only the version changed since a green CI run),
   tags `vX.Y.Z`, pushes the tag, waits for `release.yml`
   and prints the packager's `Game version:` line (all five clients) and the
   uploads. Never edit a version by hand.
7. If it stops, read what it says about where that leaves the release. A red CI
   run: fix, commit, push, run it again with the same version. A red release
   build: RELEASING.md's "When a tag's build fails", only when nothing uploaded.
8. The listing text (`.github/curseforge-summary.txt`, `curseforge-description.md`,
   `wago-description.md`, `gallery.md`) is pasted by the user: no API exists for it.

Never take, type or store an API key (`CF_API_KEY`, `WAGO_API_TOKEN` are set by
the user with `gh secret set`).
