# Lessons

What earlier sessions learned the hard way, for the next one. Read it before
adding a feature, changing a default, releasing, or answering players.

## Scope: what Manners is, and the 1.11.41 lesson

Manners returns buffs, buffs your group and passers-by, and says thanks. In
1.11.41 it grew in-fight "buttons for the moment" (Counterspell, Blink, Ice
Block, a drink button, wards, Purge...), a falling prompt, card art, water for
the target and more, several ON by default. Players revolted within hours
("bloated", "uninstall", "a mess to turn it all off", "make it a separate
addon"). The owner rolled it back in 1.11.42, 1.12.0 and 1.12.1. Since then the extras are optional
modules (`plan-modules.md`), and the fight key, *Hide the prompt in a fight* and
the achievements are back, off by default.

Rules that follow, the owner's:

- **No new feature ON by default.** Anything beyond the core ships off.
- **Before building, ask: does it serve returning and giving buffs?** If not,
  say so and suggest a separate companion addon rather than building it in.
- **A rollback keeps fixes to existing features.** The cure button's
  aura-display workaround was dropped with 1.11.41's extras by mistake: it was
  a fix (the cure button is blind on Forever without it), not a new feature.
  Split a mixed change; never drop a fix with its package.
- Hunter pet interactions stay (players like them).

## What WoW Forever hides (settled by the owner's own check-ups)

- Other players' casts: UNIT_SPELLCAST_SUCCEEDED arrives with the spell id
  and the cast id withheld (10 heard, 10 withheld). The cast watch cannot name
  a buffer from a cast on Forever.
- The player's own health and mana are hidden even out of a fight.
- Aura contents are withheld in a fight; `C_UnitAuras.GetUnitAuraInstanceIDs`
  is refused to addons there ("Auras cannot be accessed when secret while
  tainted"), so the cure button cannot read who needs it. Reading a target's
  buffs by index in a fight throws the same taint error (1.11.41's Purge rows).
- Loss of control arrives as kind "? (secret)".
- Blizzard's `CustomAuraContainerTemplate` (Blizzard_AuraContainer on the
  `forever` branch of Gethe/wow-ui-source) may be created by an addon and draws
  auras under secrets: the route the cure's fix uses (`Modules/Combat/CureNeed.lua`).
- "It can't find who buffed me" (issue 44) was answered with a one-spell whisper
  between Manners users and, without it, the one player in sight who could have cast
  it (Favours.lua, `BuffClaimHeard`, `OnlyPossibleCaster`).

## Releasing

- Before a release: the whole suite green on the exact commit (`AGENTS.md`). Read a
  red CI with `gh run view <id> --log-failed`, fix, push, rerun `release.py` with
  the same version.
- A changed default breaks every scenario that assumed the old one: tests
  should tick what they test (`H.extrasOn(ns)` in tests/scenarios.lua), never
  rely on a default.
- Test-harness leaks: a scenario file can leave globals replaced for the next
  file in the same worker (97 false failures once). tests/scenarios.lua now
  restores every global function and `C_` table after each file; restore saved
  globals by NAME, not with `pairs` over saved values (nil ones are skipped).
  `Mock.reset` clears UIParent's and GameTooltip's `_kids` (a worker reached
  22 GB before).
- After a release: `python tools/install_package.py --zip ...` (`tools/README.md`).

## Working with agents

- Workflows with several review rounds are thorough but slow (hours); the
  owner found "late evening" unacceptable. For a release, prefer one focused
  builder with targeted tests.
- An agent cut off by a usage limit leaves uncommitted work: commit it to a
  `wip-*` branch before reusing the worktree.

## Answering players

- CurseForge shows a thread's newest reply at the TOP of the thread, under the
  first comment: a reply may look missing when it is there.
- The comment page loads 20 threads and often will not load more; older ones
  may need the owner.
- Ask players questions in a reply, never in release notes (1.12.1's notes
  asked a player for a debug, who would never see it there).
- Report a bug files GitHub issues with the full check-up; read them with
  `gh issue view N` (tools/read_report.py summarises one).
