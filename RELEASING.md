# Releasing

`Libs/` is not in this repository. `.pkgmeta` declares all 14 libraries as
build-time externals, each at a tag or a commit, so the packager fetches the
versions we chose under their own licences, and the same version built twice is the
same. `python tools/libraries_watch.py` says which have moved upstream; take a newer
one by reading what changed and writing it in `.pkgmeta`.

**A zip built from a clone has no libraries and the addon will not load.**
Build through the workflow.

When the build is copied locally, use `tools/install_package.py --zip` for a
release archive or `--source` for a checkout. Both verify the six installed
addon folders with SHA-256. Source mode preserves the installed `Manners/Libs`
verbatim; zip mode refuses an archive with any declared library missing.

## Each release

In this order. The tag goes last and on its own, because the moment it reaches
origin the release workflow starts, and a tag whose build fails is still there
afterwards — pushing it again only says it already exists.

1. **Update the documentation, and write the notes.** Put the notes under
   `## Unreleased` at the top of `CHANGELOG.md`, written for the people who play
   the game: this section is exactly what CurseForge, Wago and the GitHub release
   show. Twenty entries and 3,900 characters at most
   (`tools/make_whatsnew.py --selftest`), but for sections titled `### Every fix: ...`, last:
   the whole list, which the pages show and the game does not. In the same change, and before the release: `README.md`'s player
   sections for every new or changed setting or behaviour; `STATUS.md` (the
   state's version, what is open and what only the live game can say);
   `.github/curseforge-description.md`, `wago-description.md` and
   `curseforge-summary.txt` where a feature a player would look for is new (the
   user pastes them); `CLAUDE.md` and its topic files under `.claude/docs/`,
   `tools/README.md` and `tests/README.md` where a
   file, a tool or a rule changed. `Looks.NEW` (`Looks/Looks.lua`) names only
   looks these notes bring, and is empty with none: a New from an earlier release
   comes off. A release with the changelog written and the
   README, status and listings left behind is not ready.
2. **Check everything, here and in the game.** `python tools/check.py
   --release` is the one command: lint, structure, the addon loading, the
   anchors, the locales, the looks' previews and contrast, the known fault
   shapes, every scenario on Forever, the quick fuzzer on five clients and each
   other client's own files; one line per step and what to run to see a red
   one, about forty minutes at `--jobs 6`, longer at `--jobs 4`. `RELEASE-CHECK.md` (optional; the owner does not test in
   the game) lists five minutes in the real client for whoever chooses to look.
3. **The long tests run at night on GitHub**, and a release does not wait
   for them: `selftest.yml` (the full mutation suite, in 48 parts) and
   `nightly.yml` (`python tools/check.py --release`: each other client's
   whole suite against its baseline, the fuzzer, the looks' contrast). A red
   night is fixed the next day. `gh workflow run selftest.yml` or
   `nightly.yml` runs one on demand. `python tools/release.py X.Y.Z --full`
   is the old, long way: `check.py --release` here and a green selftest.
4. **Release with `python tools/release.py X.Y.Z`.** Try it with `--dry-run`
   first, which makes the checks, prints the exact list of commands and changes
   nothing. It:
   - checks it is on `master` with a clean tree, that `## Unreleased` has
     notes, and that CI passed on this commit (it waits for a run still going;
     only a commit CI has not passed, unpushed or red, gets
     `python tools/check.py --quick` here instead, under a minute: lint,
     structure, the addon loading, the anchors, the locales, the looks'
     previews and the known fault shapes);
   - sets the version with `tests/setversion.py`, which renames
     `## Unreleased` to the version and writes the day under it;
   - commits "Manners X.Y.Z", with the Co-Authored-By line given by
     `--coauthor` or the `MANNERS_COAUTHOR` environment variable;
   - pushes master and waits for CI on that commit (`gh run watch`), unless
     the commit changes nothing but the version, its day and `WhatsNew.lua` (the
     notes over again, checked here) since a commit CI passed: then it tags at once, and CI runs on unwaited for;
   - tags `vX.Y.Z`, annotated "Manners X.Y.Z", and pushes the tag;
   - waits for `release.yml` (structure, the addon loading and the anchors,
     about a minute: the scenarios are CI's) and prints the packager's
     "Game version:" line and the upload results.

   **How long**: under a minute of checks here, CI on the pushed commit
   (about fifteen minutes), then the tag and the uploads (about three): twenty
   minutes from unpushed work, three when CI has already passed on it.

The same steps by hand, if the tool cannot be used. `validate` fails with "no
notes under" if step 1 was skipped, which is the same check the release makes.
Push the tag only once CI has passed on the pushed commit:

```
python tests/setversion.py X.Y.Z-beta.N
python tools/check.py
git commit -am "Manners X.Y.Z-beta.N"
git push origin master
git tag vX.Y.Z-beta.N
git push origin vX.Y.Z-beta.N
```

`setversion.py` writes the version into every toc (`Manners.toc` and the five
generated `Manners_<Flavour>.toc`), into `ns.BUILD` in `Prompt/Prompt.lua`, and
onto the changelog heading. Never edit those by hand: doing it that way produced
a mismatch twice, each time by correcting a value that was already the wrong
one. If the top heading is not `## Unreleased` it adds a new, empty section
instead and says so; the notes then go under that before you go on.

It takes `X.Y.Z`, `X.Y.Z-alpha.N` and `X.Y.Z-beta.N`, and nothing else. The
packager reads "alpha" or "beta" out of the tag to mark a pre-release, and
anything without one of them — `-rc.1` included — goes out as a full release on
every site. A release candidate is spelled as the next beta.

Pushing the tag runs `.github/workflows/release.yml`, which:

1. runs `validate`, `runharness` and `selftest --anchors` (the scenarios were CI's,
   before the tag)
2. reports which upload destinations have tokens configured
3. builds `RELEASE_NOTES.md` from this version's changelog section, and stops
   if that section is missing or empty
4. packages with the libraries fetched as externals, uploads nothing yet, and opens
   the zip (`tools/install_package.py --check-zip`): every file a toc or an xml
   names, all 14 libraries, no stray picture, and no larger than `ZIP_BUDGET` in that
   tool. Over it on purpose: raise the number in the commit that made it grow
5. packages again and makes a GitHub release and uploads to CurseForge and Wago (and WoWInterface,
   if it is ever given a token and an id)

Every ordinary push runs these and the scenarios through `.github/workflows/ci.yml`,
so a tag should never be the first time a problem is heard about.

## When a tag's build fails

The tag is on origin and has to come off before the same version can be tagged
again. Delete it in both places, fix, and tag the fixed commit:

```
git push origin :refs/tags/vX.Y.Z-beta.N
git tag -d vX.Y.Z-beta.N
git commit -am "..."
git push origin master
git tag vX.Y.Z-beta.N
git push origin vX.Y.Z-beta.N
```

That is only safe when nothing was published: the suites and the notes run
before the packager, so a failure there uploaded nothing. If the packager had
already put a file on any site, use the next version number instead.

## Game versions

Each generated toc carries one client's interface number, and the packager tags
the upload with every client it finds a `Manners_<Flavour>.toc` for in the
checkout's top folder:

| toc | Interface | Client |
|---|---|---|
| `Manners_Camelot.toc` | 16001 | WoW Forever 1.60.1 |
| `Manners_Vanilla.toc` | 11509 | Classic Era 1.15.9 |
| `Manners_TBC.toc` | 20506 | Burning Crusade Classic Anniversary 2.5.6 |
| `Manners_Mists.toc` | 50504 | Mists of Pandaria Classic 5.5.4 |
| `Manners_Mainline.toc` | 120107 | retail 12.1.7 |

`tools/release.py` prints the packager's "Game version:" line. If the packager
cannot map a new interface number to a CurseForge game version, the upload
still succeeds and the version is set by hand on the file page.

## Setup, already done

Kept as a record of how it was wired, and for anyone forking this.

| | |
|---|---|
| Repository | <https://github.com/fpsacha/Manners>, default branch `master` |
| CurseForge project | 1705364, id set in `Manners.toc` as `X-Curse-Project-ID` |
| Wago project | `rNkgzlNa`, id set in `Manners.toc` as `X-Wago-ID` |
| Upload tokens | `CF_API_KEY` and `WAGO_API_TOKEN`, GitHub Actions secrets |

`WOWI_API_TOKEN` and an `X-WoWI-ID` in the toc would add WoWInterface the same
way. Any destination without a token is skipped rather than failing the build,
which looks identical to a successful upload in the log — hence step 2 of the
workflow above.

Tokens are created at <https://legacy.curseforge.com/account/api-tokens> and on
Wago's account page, and added under Settings → Secrets and variables → Actions.
Set them with `gh secret set CF_API_KEY`, which prompts for the value rather
than taking it on the command line where it would land in your shell history.
Nobody else types or keeps a token.

## The listing

Neither CurseForge nor Wago has an API for the project page's text (only for
uploads), so the page is pasted by hand. Each listing file holds only what goes
on the page, so it can be pasted whole and nothing meant for us ends up in
public:

| Site | Field | File |
|---|---|---|
| CurseForge | Summary | `.github/curseforge-summary.txt` |
| CurseForge | Description (Markdown) | `.github/curseforge-description.md` |
| Wago | Description (Markdown, shorter) | `.github/wago-description.md` |
| Both | Gallery titles and descriptions | `.github/gallery.md` |

The README is written for people reading the source, not for the listings. No
listing carries a testing disclaimer ("untested", "mock client", "not tried in
game"), and none claims more than the addon does. The descriptions embed the
images from `https://raw.githubusercontent.com/fpsacha/Manners/master/.github/media/`,
so they show inline only once `master` holds them.

The images are generated rather than captured: `python tools/make-icon.py` and
`python tools/make-screenshots.py`. See `tools/README.md`.

The pictures `.github/media/UPLOAD.md` lists, screenshots and animated GIFs of a look
as a buff lands, go into the CurseForge and Wago
galleries by hand; neither upload in the release workflow carries images.
That file is the checklist: every file in order, with its title
and description (the same table as `.github/gallery.md`).

Draw them again (`python tools/make-screenshots.py --strict`) and look at each
before a release that changed how anything in `Prompt/`, `Looks/`, `Options/` or
`Ledger.lua` looks: `tests/validate.py` notices a change of the tool, the
backdrops and the icons, not of the addon. Then replace the gallery copies too.

## Moderation

A new CurseForge project is not publicly visible until a moderator approves it,
and new files are scanned on upload. Automated analysis runs first; anything it
flags goes to a person. Their published figures are around 2,000 new projects a
week and "several hours to several days" for a manual review — there is no
committed turnaround.

Uploads succeed and are downloadable by direct link during this; it is
visibility in search and in WowUp that waits. If nothing has moved after about
three days it has probably been flagged for manual review, and a support ticket
is faster than waiting longer.
