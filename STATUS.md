# Where this stands

Working notes. Not part of the shipped addon: `.pkgmeta` leaves it out. How to
work on the project: `CLAUDE.md`. How to release: `RELEASING.md`. The long
notes on every feature up to 1.11.36, with the questions only the game can
answer, are in `.claude/docs/status-history.md`. This file holds only what
stands now. Keep it short: what ships goes to the history file or away.

## Where I left off

*16 December 2026. 1.15.28 is out. Master holds the next batch, unreleased.*

- **DO NOT RELEASE.** The owner said "wait, batch it" (16 December). This holds for the nightly pass too:
  commit and answer as usual, but make no release until the owner asks for one. Remove this line then.
- **Unreleased:** *Give passers-by the lowest rank* (144), *Righteous Fury only when I'm in a group* (146),
  the ledger's *Copy names* (143), names in Cyrillic (PR 127), Dragonbreath Chili out of the Well Fed foods (147:
  comment "Fixed in vX.Y.Z" and close it at the release), *Offer to* under each buff with *My group* (148: the same). Also clearer chat lines, Quick setup's /thank waits a moment, and three tooltips. See `## Unreleased` in `CHANGELOG.md`.
  Those three issues are closed already; their comments say "next update".
  Also 149 (a few levels above yours), 150 (group buffs at 1), and two CurseForge asks of 18 December: the sleeping
  bag before weapon stones (xh43k), and the way to the fight's cure from Buffs I give (xevas001).
- **Prompt look rebuilt, gallery first** (on master, unreleased; the owner's word that the page's UX was
  disliked): no title over the page; the stage's arrows gone, its sample 300 wide, Wearing, the name and the shelf
  on one line over the look's description; a hairline after the Look tab; Look leads with *Use my class's look*
  and every look at once (Panel style's gallery `dense`: no tabs, For my class first, four to a row, no line on a
  card), the look's own settings under it. The combat prompt's gallery keeps its tabs. Scenarios `lookpage:` in
  `tests/scenarios/lookpage.lua`.
- **The menu, put in order** (branch `feedback-menu`, unreleased): Places is *When I hold back*, four cards with no tabs;
  each rule sits with the switch it depends on (the thanks and the line's on Words and emotes, your own reminders' on
  My own buffs); every titled section has an icon (`SECTION_ICONS`, names the shipped Lua already uses only); each
  page's reset is that page's alone; Home's card and Diagnostics share one fix button per state (`Page.FixOf`).
  Page ids, setting keys and old page names are unchanged; `renamedFolds` carries the folds. Three icons
  wait to be looked up in the game's own file list before use, each with another in its place: INV_Misc_Key_03 (the
  key), INV_BannerPVP_02 (dungeons and battlegrounds), Ability_Mount_RidingHorse (while I'm busy)
  (`ICONS_CHECKED`, tests/validate.py).
- **Achievements overhauled** (branch `feedback-achievements`; ships disabled for new installs, the owner's word of
  18 December): fifty-three achievements and a pair per class, twelve ranks, data version 3 with nothing earned lost,
  the heraldry page (`art/achievements/`), the notice's banner, pinned goals on screen, this week's three with the
  seasons' seals, All characters, and hints that warm. How it is built: `.claude/docs/file-map.md`,
  `.claude/docs/plan-modules.md`. Translated; spell names checked on wago.tools.
  **Ideas, not built** (the owner chooses; none is promised to players): *Familiar faces* (a list of the people you
  exchange buffs with, and an optional tooltip line); *Records and Your year* (dated personal bests, and a look back at
  twelve months); *looks for the banner and the shields* earned by rank; *Travel book* (a stamp for each zone you were
  kind in). Also wanted: a painting of a broken seal for a hidden moment that was found, which now is a gold shield
  like any other.
- **Issues:** 122 and 140 are open (not built). 125, 128, 132, 141 and 142 were closed as unreproduced at
  the owner's word; a player who comments reopens theirs.
- **Bug hunt, 16 December** (branches `hunt1216/*`, merged): 19 fixes, in `recent-fixes`, `settings-fixes` and
  `edges-fixes` (scenarios and mutations). Left open: in a fight, a press for somebody the client can no longer
  target casts at a friend you have targeted and hands your target back wrongly (Prompt/Macro.lua,
  `STRATEGIES.target`); no macro conditional tells the two apart.
- **Waiting on the owner:** whether the `Manners-menu-spec` folder can go (not in git: ask before deleting).
- **The menu, as shipped in 1.15.19:** Phases 1 to 12 of `Manners-menu-spec/HANDOFF.md`. Adapted from the mockup:
  tooltips not on keyboard focus and the look map click-only; sub-menus only on Pets; no "changed" dots on Look's
  tabs; the Diagnostics lamp square; the move editor's Undo/Redo/Hide as words; a spell not learned reads only
  "(not learned)" in Buff order.
- **Waiting on the owner:** whether the `Manners-menu-spec` folder can go (not in git: ask before deleting).
- **Also waiting on players** for 103 (companion targeting, separate from the emote error)
  and 94 (Demon Skin, own buffs wait in cities and inns).
- **Issue 99 settled from Forever 1.60.1.71309's data:** Read Leyline and Skysight are 2-minute racial cooldowns of
  15 and 30 s (no reminder); Attuned and Charged come from a leyline spot (SpellCastingRequirements focus 2246 and
  2271), with no spell to cast; a campsite buff that blocks a class buff is the game's refusal, already kept
  ten minutes per person.
- **The window since 1.15.22:** sizes 24, 18, 14, 13 and 12 (`.agents/context/DESIGN.md`); every fold and titled
  section on a panel (`FoldCard`, WindowPage.lua); one section's dropdowns share a width; switches, slider knobs and
  pills from `Textures/Menu/Disc16`, `Disc32`, `Disc` (`W.SetDisc`); a switch slides, the wheel glides (`UI.WheelBy`).
  Judged on the renders only: a player's word on the switch edges in the client is wanted.
- **Next:** player comments on the new menu; read the first Selftest run in 48 parts.
- **Watch out:**
  - Selftest now runs in 48 parts of about 190 mutations on two workers, 17 runners at a time (three left for CI) (16 parts on three
    workers ran out of time or lost their runners from 22 November to 5 December). A run takes most of a day.
  - The cited builds are Forever 1.60.1.71309, Classic Era 1.15.9.71313, TBC 2.5.6.71321, Mists 5.5.4.71317,
    retail 12.1.7.71319 (`.claude/docs/data-sources.md`); PTR2 is 120200.
  - `tests/mockwidgets.lua` hands frame events out in registration order: the old walk by address made
    `autoprofile.lua` fail one run in twenty (issue 110).
  - The whole scenario suite takes about 21 minutes on four workers; `selftest.py` gives the clean tree's whole run an
    hour (`WHOLE_TIMEOUT`, 7 December), so `--changed` no longer reports a green tree as "already failing".
  - `tests/setversion.py` writes no date: put `*D Month YYYY*` under the new heading before `release.py`, or CI's
    whatsnew scenario stops the release (1.15.20's first run).
  - The screenshot tool draws with DejaVu Sans on CI, wider than Candara here: a label that fits locally can be cut
    there.

## State

- **Unreleased (issues 115, 116):** in a match the game hides the team's buffs. A "more powerful spell" refusal of a
  single buff with a group version covers everybody the group version reaches for ten minutes (`SpreadBounce`,
  Queue.lua, through `ns.NoteCover`); a hidden member counts towards a group version whose reagent is waived
  (`HiddenFree`, GroupBuffs.lua). `tests/scenarios/bg-hidden.lua` 10 and 11.
- **Bug hunt, round 10 (7 December):** person line only for a shown button and with its modifier, the row below
  the buttons when attached under the prompt (above the prompt, the second slot's row still stands over it: open);
  both echo watches take a sender only by exact name, full name or name-realm; the thank echo keeps a list of open
  watches; the companion echo passes over an echo naming somebody else (English "You ..." form only: other
  languages decide on the first echo as before); toggles carry `row.lastInPanel` and measure the On/Off word.
  The core flow's finder (secret values, lockdown, roster changes) returned nothing.
- **Since 1.15.23 (issue 113):** a button for each person in the party for the fight's cure
  (`prompt.cureFightPeople`, on; `MannersCureWho<slot>_<n>`, shown by the cure's own header, lit by Lua from
  `needy`; `tests/scenarios/cure-people.lua`). Whether the client lets a click on a Lua-lit secure button cast
  at its `unit` in a fight is a game-only question: a report with `/manners debug` settles it.
- **Released:** 1.15.19 (6 December 2026), on all five clients through
  CurseForge, Wago and GitHub. `CHANGELOG.md` says what each version brought.
- **The owner does not test in the game** (21 November). The code is taken as
  working once the suites pass; players' reports find the rest, with
  `/manners debug`, `/manners errors` and the full check-up as their evidence.
  The game-only questions in the history file are notes for when a report
  comes in, not a to-do list.
- **Tests:** the whole scenario suite (`tests/runscenarios.py --jobs 4`, about
  15 minutes) runs before every release. The full selftest runs on GitHub
  (`selftest.yml`). Off Forever, `runscenarios.py --flavour X --baseline` shows
  only the reds not already in `tests/baselines/<X>.txt`. `check.py
  --baselines` runs that for all four other clients (about 95 minutes of two
  cores), so it is a release-time step, not one for every change.
- **Players' reports** are GitHub issues labelled `player`. `/answer-comments`
  and `/handoff` run the pass. The Wago page text is set aside by the owner:
  releases still upload there.

## Open

- **KoriKaiMoon: party members missing a paladin's blessings ignored in a
  dungeon (Forever).** Not reproduced. `tests/scenarios/dungeon-party.lua`
  walks a five-man in an instance out of a fight with the defaults: everybody
  missing a blessing is offered, also with the spell's range check silent and
  the follow prompt withheld, with Greater Blessing of Kings and its symbols
  (too few of one class for it), and again after a pull.
  `tests/scenarios/forclass.lua` already covers another paladin's blessing.
  Left to look at: range or aura reads that the game answers differently inside
  an instance (a "no" from `IsSpellInRange` or the follow prompt, or reads
  withheld after the fight is over), and *Only offer people whose buffs can be
  read*. A `/manners debug` from inside a dungeon while it happens is needed.

- **GitHub issue 28 (first press of a CLICK bind errors).** Nothing in the press
  path fails on a first press: the mock casts once on it. Waiting on the
  player's error text or a `/manners clicks` log. Meanwhile the key boxes take a
  controller button (`WidgetsChoice.lua`, `tests/scenarios/gamepad-key.lua`).
- **Other-client suite baselines remain conservative fixtures.** The exact data
  and client-specific focused files are green, but the whole off-Forever suites
  keep their historical failure baselines. New lines still fail a release;
  build/interface churn in those lines is normalized.
- **Release boundary.** Full Forever scenarios, the final quick gate, the
  package round trip and the game-folder hash install are the last pre-release
  steps. Commit, merge, publish and closing/replying to player issues remain the
  owner's call.

## Decisions

Code comments point here (`STATUS.md`) for these. They are decisions rather
than code; do not undo them.

- **`verbose` stays on by default** (decided 2026-10-17). Every player gets
  "X buffed you" and the line saying why a cast failed: a new player sees the
  addon notice favours. AceDB stores no value equal to its default, so changing
  the default would flip everybody who never touched the setting.
- **The real player names in git history stay** (decided 2026-10-17): nine
  names in two commits from before the v0.9.5 scrub, plus the pre-scrub
  screenshots as blobs. All of it was public long before, a rewrite would
  change every hash and tag and still leave copies in clones and GitHub's
  caches.

- **The bar macro carries the cast** (decided 2026-11-02): the client refuses a
  macro that /clicks a button which runs a macro (Blizzard, WoWUIBugs #552;
  retail 11.0.2, the Classic clients since), so no macro may /click
  MannersPrompt. Do not go back to a /click body. The bar's copy says no line:
  only a press of the prompt judges the line at the last moment (HoldLine).

- **The first-name fallback was removed deliberately.** The macro sends one
  `/target`, carrying the full name. Both `CHANGELOG.md` 1.3.0 and
  `.github/AUDIT.md` argue for offering the bare first name as well; both are
  marked superseded, and there is a note above `ExpirePendingClick` in
  `Clicks.lua` saying why. Do not restore it.
- **The aura scan corroborates rather than recognises.** It does not try to
  tell a refusal from an empty list — it cannot, because the shape a refusal
  arrives in is unknown. Nothing primes, prunes or announces on one reading.
  A refusal that repeats identically across two readings is indistinguishable
  from holding nothing, and that residue is documented in the code.
- **A favour names who was there when the aura landed**, not who holds that
  nameplate token when it is noticed. A sighting nobody could name is never
  announced.
- **The never-offer list does not apply to a favour owed.** Somebody on it
  who buffs you is still offered the return, because returning a favour is
  the point of the addon; the options page says so. Shift-right-clicking an
  owed person lets that one favour go too, or they would come straight back
  when the skip ran out -- including somebody who was already on the list.
  Friends-first orders people *within* a kind of offer (group, passers-by)
  and never across one, and below the range key: a friend known to be out of
  range never leads over somebody in range.
- **The mute list (Who to skip, `filters.skipMuted`, off) follows the never-offer
  list**: a favour owed and its thank are excepted, and, as with the other skip
  switches, your target and focus are still offered (a resurrection included;
  an ask holds a muted player regardless). Read live, never copied or written;
  its own muting switched off skips nobody. Shown only while its saved table is
  there (GitHub issue 30).
- **The combat log is an addition, never a replacement.** It is registered only
  on Classic Era, Burning Crusade and Mists — Forever and retail refuse it — and
  it exists for the one thing the aura scan cannot do anywhere: name a stranger
  with no unit token, from `SPELL_AURA_APPLIED`'s GUID via
  `GetPlayerInfoByGUID`. It goes through the same `NoteFavour`, not a queue of
  its own, and none of the aura scan's corroboration applies to it: a log line
  is an event, not a reading that might be wrong. Where both sources run they
  agree through one claimed-and-consumed mark, so a landing both of them see is
  announced once and a genuine recast still counts.
