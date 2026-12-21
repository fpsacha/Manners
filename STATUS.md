# Where this stands

Working notes. Not part of the shipped addon: `.pkgmeta` leaves it out. How to
work on the project: `CLAUDE.md`. How to release: `RELEASING.md`. The long
notes on every feature up to 1.11.36, with the questions only the game can
answer, are in `.claude/docs/status-history.md`. This file holds only what
stands now. Keep it short: what ships goes to the history file or away.

## Where I left off

*21 December 2026. Latest release: v1.16.3; GitHub, CurseForge and Wago succeeded, CI and the release workflow are green, and the game folder holds the release.*

- **Shipped in 1.16.2:** issue 153's verified full-name emote on WoW Forever, plus the ignored-giver, namesake, preset,
  filter and *Only me* fixes. The 30-finding source audit and both review edge cases shipped with focused
  scenarios and mutations. Issue 153 is closed "Fixed in v1.16.2".
- **Checks for 1.16.3:** `check.py --release` (229 steps), the Nightly and the full Selftest (48 parts) passed on the
  code before the version commit. That commit's CI was red once: the *What's new* cutter split a bold name in the
  racials line. `tools/make_whatsnew.py` no longer splits one and its `--selftest` reads the Unreleased notes too; CI
  passed on the tagged commit.
- **In 1.16.3 (the owner's word, 20 December: release when green):** antarek's, vanima81's and chimpoforevah's
  CurseForge asks, all off or unchanged by default: *Cures before everything else* (`priority.cures`), the cure's
  seconds one by one, *Only with the rage for it* (`ownBuffs.shoutRage`), *Change my aura when another paladin has
  the same one* (`ownBuffs.auraSwap`; it sees the other paladin's copy only where the game shows it on you), and
  racials on the combat prompt, each off: Stoneform, Escape Artist, Will to Survive and Gift of the Naaru, where each
  client has them (`Modules/Combat/Racials.lua`, `MomentsData.lua`). The game tables read at Forever 1.60.1.71542 and
  retail 12.1.7.71586; the 52 mutations Selftest run 50607475345 missed, re-aimed; the fuzzer reads Forever's emote
  by full name; 1.16.2's scenarios and the baselines fit the other four clients; three section icons (the key, the
  PvP banner, the riding horse).
- **Fixed in 1.16.3:** Putzaroo's CurseForge error (ADDON_ACTION_BLOCKED, `Frame:SetShown()` from Moments.lua's
  Route, every repaint of a fight since 1.16.1). The shared combat-prompt key (`CLICK MannersMoment:LeftButton`)
  showed and hid a plain gate holding a secure marker; the client counts such a frame as protected, so the key never
  followed the card in a fight. Removed: the combat prompt is click-only again, as in 1.16.0, and *In a fight, my key
  casts* is the key route. The mock now counts parents and anchor targets of a protected frame as protected
  (`Mock.isProtected`, `Mock.protectSecure`); a new combat-actions scenario fails on 1.16.2's code. With every secure
  frame marked, the 216 scenario files with a fight in them and `scenarios.lua` made no other such call, but for the
  prompt built at login, which is before the lockdown.
- **Replies:** Putzaroo, vanima81 and chimpoforevah were told on CurseForge that 1.16.3 is out (21 December, each a
  201). antarek had already updated and asked how the cure and fight settings fit together: answered the same day
  (201, seen on the page), with the fight key for one key and how to get a single icon. Open, not answered:
  Meta1337 (built, below; tell them when it is out) and vanima81, who is happy with the shout switch and meant the racials that boost a fight (Eureka!, Elune's Light, Blood Fury, Berserking).
  `Modules/Combat/Racials.lua` leaves those out: a fight shows them no need to read. Scope is the owner's call.
- **On master for the next release:** Meta1337's asks (`Ask.lua`, `tests/scenarios/ask-emote.lua`; `Speech.lua`,
  `WithClass`, `tests/scenarios/class-lines.lua`): `{class}` in every line the player writes (with a buff, mixed in with
  In character, own thank-yous, own asking words; unsaid where the class is not known), a ready line to any of their class that names nobody (`ask.line` = `any`, said even with
  In character on), and *Ask in* > an emote (`ask.channel` = `EMOTE`; the addon's lines are quoted, the player's go as
  typed). A whisper stays the default.
  Two CurseForge comments of 21 December: *Read Leyline* for a Skyborne with a mana bar, off (`MomentsData.lua`,
  `Leyline`; its own share of mana, half until picked, `moments.manaBy`), and the chat line "could not tell who
  buffed you" (`Hints.lua`, `UnmatchedBuffHint`), which repeated every session without saying that the nameplates
  were off. The Skyborne was answered on 21 December (201). The other wrote again that nameplates on changed nothing:
  the game's second setting, *Always Show Nameplates* (`nameplateShowAll`, off from the start on retail), leaves them
  to fights. `ns.FriendlyPlatesOff()` now answers "fights" for it and every line and button says so
  (`Speech.lua`, `tests/scenarios/plates-cta.lua`); one click turns on both. It was not this player's
  cause: they wrote a third time that the character they tested with had learned no buff yet, and that they took the
  spoken line for a thank-you. So `ns.NothingToGiveHint` (`Hints.lua`) says that instead of blaming the nameplates.
  Answered on 21 December (201).
  ValanAsair (CurseForge, 21 December) asked for one key for the prompt and the combat prompt: answered (201) with
  *In a fight, my key casts*. The client's secure code reads no frame's alpha (RestrictedFrames.lua, Forever
  1.60.1.71542: `SetAlpha`, no getter), so a key cannot follow the lit card.
- **Bug hunt, 21 December, two passes.** The first: 19 faults, each with a scenario and a mutation. The worst: a refused cast stayed noted as a gift (`ns.DropGave`), so the person's next favour was thrown
  away; a summon was refused to anybody out of sight (`Courtesy.lua`, Plan); the reactive ward buttons waited for
  UNIT_COMBAT's "DAMAGE", and the client says "WOUND" (Blizzard_FrameXML, CombatFeedback.lua). The mock's frames went on
  hearing events after `UnregisterAllEvents`, which hid Mend Pet's: `mockwidgets.lua` forgets them now.
  Not proven, left alone: whether the Chinese and Korean emote lines put a letter straight against a name
  (`Favours.lua`, `Names`), which would keep the double-thank guard from seeing it.
  The second, over the parts the first did not reach and over the first's own fixes: 43 more (`tests/mutations/second-pass.py`
  holds a mutation for each). The worst: a settings string holding a fight action could not be read back; a class with no
  prompt had none of the fight's switches; no group member was ever asked for a buff on Forever or retail (`UnitInRange`
  is always hidden there); the bar button's key was lost whenever the Manners macro showed a spell (`GetActionInfo` answers
  the spell's id then); and six faults of the first pass, one of them new (a second press cut your own heal). A reviewer who had written none of
  it then read the second pass alone: nine more, two of which would have put a ward button or the cure's on something
  else's place; and a second reader of those nine, seven small ones. All fixed the same way.
  Not proven, left alone: retail's housing instance types ("neighborhood", "interior"), which count as a dungeon for
  the thanks; whether `UNIT_AURA`'s removed list is hidden in a Forever fight, which would leave the own-buff cards to
  their clock (their tooltip says so).
- **Coming:** Forever's test realm 1.60.2 is interface 16002: a toc update when it goes live.
- Branch `german-address` (German address wording, not merged as a branch; leave for the owner); its
  folder was removed on 20 December. `Manners-wt-handdrawn` is the owner's own look; never touch it.
- **Done on the owner's word, 20 December:** `Manners-menu-spec/` deleted (the hand-off kit for the 1.15.19 menu).
- **Waiting on players:** none. Issue 140 stays open only as a scope decision; its French player reply is posted.
- **Next:** 1. read the nightly selftest result if one arrives; 2. handle genuinely new player reports;
  3. vanima81's comment above, and Meta1337's reply once this is out.
- **Watch out:** do not build the dead-player map marker; it is outside Manners' buffing core. Do not post a CurseForge
  or Discord reply twice; the 1.16.1 release and issue 122 close are already recorded.

## State

- **Released:** 1.16.3 on all five clients through CurseForge, Wago and GitHub. `CHANGELOG.md` says what each version brought.
- **Verified:** the local game install was refreshed after the tag from the exact 1.16.3 package, preserving its libraries.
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
