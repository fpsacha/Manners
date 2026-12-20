# Where this stands

Working notes. Not part of the shipped addon: `.pkgmeta` leaves it out. How to
work on the project: `CLAUDE.md`. How to release: `RELEASING.md`. The long
notes on every feature up to 1.11.36, with the questions only the game can
answer, are in `.claude/docs/status-history.md`. This file holds only what
stands now. Keep it short: what ships goes to the history file or away.

## Where I left off

*19 December 2026. Latest release: v1.16.1; GitHub, CurseForge and Wago succeeded, CI and the release workflow are green, and the game folder holds the release.*

- **Shipped:** issue 122's shared *Combat prompt* key/controller binding. It securely presses the most urgent
  plainly detected action; a game-painted-only card stays click-only. Issue 122 is closed "Fixed in v1.16.1".
- **Checks:** the 229-step release gate passed; the controller's focused scenarios and both new mutations passed,
  as did validate, anchors, locales, looks, fuzz and all five clients' release suites.
- **In flight:** issue 153 (unreleased): Forever's directed emote now uses the verified full name, not a unit
  token. The report showed both buffs, one attempt and zero echoes; the next report can identify the emote
  tried. Delivery in game remains unconfirmed. The same worktree fixes ignored givers, namesakes,
  the emote-only preset, the whisper-only filter and the *Only me* group summary. A 30-finding
  source audit is now in the branch with click, queue, combat, optional-module, ledger and
  release-tool fixes plus the repeatable audit method in `.claude/docs/audits.md`.
- `Manners-wt-german` holds `german-address` (German address
  wording, not merged as a branch; leave for the owner). `Manners-wt-handdrawn` is the owner's own look; never touch it.
- **Waiting on the owner:** whether `Manners-menu-spec/` can go, and the three menu icons still using fallbacks.
- **Waiting on players:** none. Issue 140 stays open only as a scope decision; its French player reply is posted.
- **Next:** 1. read the nightly selftest result if one arrives; 2. handle genuinely new player reports;
  3. take the owner's decision on the menu spec folder and three icons.
- **Watch out:** do not build the dead-player map marker; it is outside Manners' buffing core. Do not post a CurseForge
  or Discord reply twice; the 1.16.1 release and issue 122 close are already recorded.

## State

- **Released:** 1.16.1 on all five clients through CurseForge, Wago and GitHub. `CHANGELOG.md` says what each version brought.
- **Verified:** the local game install was refreshed after the tag from the exact 1.16.1 source, preserving its libraries.
- **The owner does not test in the game** (21 November). The code is taken as
  working once the suites pass; players' reports find the rest, with
  `/manners debug`, `/manners errors` and the full check-up as their evidence.
- **Tests:** the full selftest runs on GitHub (`selftest.yml`); `check.py --release` is the local release gate.
- **Players' reports** are GitHub issues labelled `player`; `/answer-comments` and `/handoff` run the pass.

## Open

- **Issue 140:** a map/minimap marker for a dead player's body. It is outside Manners' buffing core, so it is
  not built; the player has been answered in French and the issue stays open only as the recorded scope decision.
- **Other-client suite baselines remain conservative fixtures.** The exact data
  and client-specific focused files are green, but the whole off-Forever suites
  keep their historical failure baselines. New lines still fail a release;
  build/interface churn in those lines is normalized.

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
