# Manners -- release

The release steps and versions; the manual steps are in `RELEASING.md`. Moved
out of `CLAUDE.md`, word for word; `CLAUDE.md` is the index, read first.

## Release

**Version number: bump the patch only** (1.15.0 -> 1.15.1), even for a
release with new features; the owner wants small numbers (28 November 2026).

1. Documentation first, in the same change as the code: notes under
   `## Unreleased` at the top of `CHANGELOG.md`, for players: `### Highlights` first,
   one line or two; a section named after each page with something new; `### Fixes`
   last. Twenty entries and 3,900 characters at most (the Discord post stops there;
   `tools/make_whatsnew.py --selftest` fails more), but for `### Every fix: ...` sections at the
   very end, a full list for the pages alone (the owner asked for one, 30 December 2026). A fix gets a line when a player
   would have noticed the fault; the others share one last line. An entry's first
   sentence says it all, since What's new in the game shows no more, and the bold lead
   holds its own colon or comma (`**Offer to:**`). `tests/setversion.py` writes the day
   and WhatsNew.lua at the release; the README's
   player sections for every new or changed setting; `STATUS.md` (version,
   open items, what only the live game can say); the three listing files in
   `.github/` where a feature is new; `CLAUDE.md`, `.claude/docs/`, `tools/README.md` and
   `tests/README.md` where a file, tool or rule changed.
2. The full selftest (`selftest.yml`, 48 parts) and the other clients' whole suites
   (`nightly.yml`) run at night on GitHub; a release does not wait for them.
   `release.py --full` does: it reads `selftest.yml`'s last green run and runs the
   mutations changed since.
3. `python tools/release.py X.Y.Z` (`--dry-run` prints the steps). It checks
   master, a clean tree, the notes and `tools/check.py`; runs
   `tests/setversion.py`; commits "Manners X.Y.Z" with the Co-Authored-By line
   from `--coauthor` or `MANNERS_COAUTHOR`; pushes master and waits for CI;
   tags `vX.Y.Z` (annotated) and pushes it; waits for `release.yml`; prints
   the packager's "Game version:" line and the upload results.

## Discord

The Manners Discord (invite `https://discord.gg/JHc8YSDvur`, never expires;
server id 1575227984262988058) is fed one way from GitHub by
`.github/workflows/discord.yml`: a release goes to #releases with its body
when the Release workflow's tag build succeeds (`workflow_run`; a release made
with GITHUB_TOKEN never fires `release: published` for other workflows) (so the GitHub release notes are what players read there too); a new
issue goes to #bug-reports, or #suggestions when it carries `enhancement`; an
issue labelled `enhancement` later goes to #suggestions. The three webhook URLs
are the secrets `DISCORD_RELEASES_WEBHOOK`, `DISCORD_BUGS_WEBHOOK`,
`DISCORD_SUGGESTIONS_WEBHOOK`; never print or commit them. A missing secret
skips its post. Notes too long for one post end on a whole line, with a link to the
rest. "Run workflow" on the Discord workflow posts the latest release
again, or the one named in its *tag* input (`gh workflow run discord.yml -f
tag=vX.Y.Z`). Renaming the `enhancement` label, or deleting a webhook in Discord,
breaks the pipe silently. Player questions arrive in the #help forum, and since
8 December 2026 players can write in #bug-reports and #suggestions too (Send
Messages allowed on those two channels alone; #releases stays read-only); the
nightly pass reads #help, #general, #bug-reports and #suggestions (see the
nightly task's prompt) and answers only players, never the webhook's posts.

Versions: `X.Y.Z`, `X.Y.Z-alpha.N`, `X.Y.Z-beta.N` only. Never edit a version
by hand: `tests/setversion.py` writes every toc, `ns.BUILD` in
`Prompt/Prompt.lua` and the changelog heading. The manual steps, and how to take
back a failed tag, are in `RELEASING.md`.
