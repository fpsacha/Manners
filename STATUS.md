# Where this stands

Working notes. Not part of the shipped addon: `.pkgmeta` leaves it out. How to
work on the project: `CLAUDE.md`. How to release: `RELEASING.md`. The long
notes on every feature up to 1.11.36, with the questions only the game can
answer, are in `.claude/docs/status-history.md`. This file holds only what
stands now. Keep it short: what ships goes to the history file or away.

## Where I left off

*30 December 2026. Latest release: v1.17.4 (30 December), on GitHub, CurseForge and Wago and in the game folder. The tag v1.17.2 has no release: its build stopped at the size limit, before any upload.*

- **The options window made new (branch `hall`, not merged).** Owner's yes to the design, 31 December.
  Its rules: `.agents/context/DESIGN.md`. Built whole: frame, rows, every page, the search, *What I changed*, the first
  setup's window, motion (`W.FadeIn`, `W.Breathe`, `W.Calm`), a gamepad's way through it (`WindowPad.lua`), a page whole where it fits and tabs where it does not (`UI.PaintPage`), and the hall's colours in the
  move screen's table (`Prompt/MoveStyle.lua`). The branch rewrites `Modules/Combat/FightPage.lua`, which the branch
  `onerow` has in an older shape. To see in the client: the character from behind on Fight (`BEHIND` in `WidgetsFigure.lua`), the
  character's framing by race (`CAMERA`, one entry for all so far), the hollowed corners (two masks a texture,
  `CLAMPTOWHITE`; the client throws at a fourth, and so do the mocks), the text at a small interface scale, the red of three switched-on cards on People, and the pad with a real one.
  Not done: the move screen's words are still the client's font (the design wants Alegreya, a size up); the painted
  shields, crests and emblems of Achievements are drawn by the notice alone, and some of its `Textures/` by nothing; the look
  gallery's tabs (`WidgetsTheme.lua`, a gallery not marked `dense`) are drawn by no page.
- **Issue 166 (on `hall`).** The consumables button never heard the game turn an item down, so two refused
  elixirs came round all evening. Now `ns.NoteItemRefusal` (Queue.lua) holds the item off you, and a weaker elixir
  under a stronger of its kind is not offered (`ns.CoveredBy`). No client table says whether an elixir stands beside a
  class buff (Divine Spirit) or beside a scroll of the same stat: the first is left to the game's refusal, the second is taken as covered.
  Which events Forever sends for a refused elixir is not known: all of them are heard, and no word at all counts too.
- **1.17.4 (30 December, his word: release, with the full changelog).** All of the below down to 1.17.1. Two
  reviewers' finds went in: a favour on file no longer ends a remembered cure, a pet put away stays away. The
  changelog's `### Every fix` sections are the whole list, for the pages; the game shows the short notes.
- **Scope, issue 163.** Keep Manners focused on buffs and thanks. The owner wants no expansion
  into party healing. The unreleased party cards and settings were withdrawn. Keep existing target
  actions. A request to fix bugs does not approve new features.
- **Issues 157, 159 and 162.** Tagged lines keep their priority even with preset
  wording. Fixed missed returns after death, stale offers and missed thanks to unseen casters.
  The exact setups for 157 and 159 still need player
  confirmation. Not answered yet.
- **Requests and filters.** Checked chat namesakes, repeated requests, battleground
  transitions and delayed thanks. Remembered players follow changes to filters. A missing map
  reading is retried. The separate consumables button tracks the cast it started.
- **Profiles.** Checked delayed switches over reloads, renames and edits, module
  migration with a missing folder, and old edits and bindings across profile changes. Pasting
  keeps active requests private. The realm clock shows a steady snooze end time.
- **Combat.** Checked key changes across action bar pages, forms and vehicles, cure
  credit across group swaps and consecutive fights, death and revival, interrupt timing, pet range,
  wards, disabled bindings and tooltips in the simulator.
- **Gameplay fixes.** Checked buff messages across overlapping spell families and stale
  caster sightings, trades after a changed request or a skip, and pets changing while food or praise
  waits. Interrupted checks preserve custom buffs. Spell and item links select their own kind.
- **Options.** Search and *What I changed* share their rows, as many as the window has room for, and page in both
  directions. Checked keyboard focus, profile changes during confirmation, pastes, number arrows,
  Home's checklist and service counts. The new window still needs a look in the game.
- **More fixes.** Group sharing picks up newly enabled buffs and gives back Unending Breath
  when it is reserved for requests. Mass resurrection returns for a second set of deaths. Refused
  asks stay closed, and the chosen template tells whether an ask is public. Checked achievement
  credit for replies and late refusals across midnight, and ledger counts after Clear.
  Delayed thanks stop at zoning, a combined thank covers every spell and clearing
  a target can still thank a vanished caster. Added cases for moving a trinket, changing the mana floor,
  automatic profiles during setup and dragging, combat focus and open tooltips.
  Covered conflicting death readings, explicit requests hidden by a favour,
  pet and service changes between display and click, name privacy after a friendship changes,
  search and profile switches, guided practice keys and interrupted moves. The action bar still
  runs its prewritten macro.
- **Issue 162:** *Use buff tags in my lines* is off by default. It covers both buff line boxes,
  group spell names, class and race words, and private previews. Imports protect active speech and whisper
  privacy settings. The issue awaits an owner-approved reply.
- On 25 December the whole of the code was audited again (hunt 41): about ninety faults mended, each
  with a scenario and a mutation, and 163 checks for behaviour nothing watched (`gaps41-*`). Out as 1.17.1. `hand-drawn` is his own look: never touch it.
- **After 1.17.1:** the combat module's dead code is out (the out-of-fight drink, the cast-school table, the first of two
  clicks on a card), 600 lines; `card-places` and `look-switch` sweep where the cards go and how every look follows every other.
- **One row (30 December, his choice), being built on branch `onerow`:** the fight cards began as one row, now groups
  (below), in a plain gold edge or one of the 18 frames with one short word (`MomentsCard.lua`). The words are never cut
  and all of one size (`CardWords.lua`, after his picture of "Low he..."): beside the cards or on two lines under them.
  Looks, glows, pulses and the old layouts are out.
  The Fight page is rebuilt round it (`FightPage.lua`, `TryIt.lua`): one part over the whole width, a tile an action, the
  limits on the tiles, the order dragged; the prompt in a fight and the fight buttons are two parts behind a button.
  Own-buff cards on Forever and retail are covered by the game's own aura display
  while the buff is up (`OwnTile.lua`, issue 164): not seen in the game yet; `/manners debug` says which way is used.
  Timing (WORK items 1 to 6): a hidden interrupt flag is the game's to paint, two misses count for one spell and a minute, a
  stun or a silence darkens the cards it shuts out, the calm tile stands through no rage, a hidden bar fades at its line; and
  Purge, Dispel Magic, Tranquilizing Shot, Shield Slam, Spellsteal and Stoneform are drawn by the game where auras are hidden
  (`NeedBox.lua`). **Not proven in the game:** that its aura box draws an enemy's buffs, and whether an enrage's kind is "" or
  "Enrage" (both are asked for). Escape Artist and Blessing of Freedom still stay dark there: no filter names a slow.
  Timing, second half (titles 7 to 13): a defence that can outlast its own cooldown (`row.tile`, generated: Mana Shield, Ice
  Barrier) has the calm tile on `slot.inner`; Slow Fall minds whom it went to; Blink is read again until the game explains a loss
  of control; Spell Lock from the pet's book has no `/stopcasting`; the wards need no target; a group heal skips who is out of
  reach, `missingon` who has Earth Shield or a beacon; Life Tap has its own limit; Cold Snap waits out the block
  (`card-needs.lua`). **Not proven in the game:** that the tile draws under a frame whose alpha is a hidden value; refused, the
  half minute after your own cast answers.
  **Groups (his word, the same day: total freedom).** Cards stand in groups anywhere, each group and each card any size from 32 to
  112 (`Groups.lua`), the cure, break free, Mend Pet and the wards among them as cards like the others; `Carry.lua` brings a
  profile over with every icon where it stood. **Cannot be done under the hard rules:** a dark card over a lit one lets no click through; the urgent one is on top instead.
  **The move screen is new** (EDITOR.md's rules: the white outline is what will move): one glass over a dimmed game with its own hit
  testing (`Prompt/Move.lua`), its drawing (`MoveArt.lua`) and one bar (`MoveBar.lua`); the grid, names, coordinates, the typed-place
  panel, attaching to the prompt and Reset all are gone. It closes at a pull with everything kept and comes back half a second after
  the fight, undo included. The banner has a size of its own there (`banner.share`), the pinned goals none. The prompt, the banner, the
  goals and the consumables button are kept whole on the screen by the client; only cards may stand partly off it.
  **Not seen in the game:** the key that closes it (Escape, Enter) staying from the game, and the feel of the hand.
  **Its look, second pass (30 December, EDITOR2.md: "this need to be AAA"):** look and motion are built. One light in a
  dark game, shadows, plates like the cards' own edge, all from one table (`Mover.STYLE`, `MoveStyle.lua`) and 15 white textures
  (`make_move_textures.py`); the top bar the same from opening to end, Undo, Redo and Cancel on its left, One row and Tidy up on its right;
  the chosen thing's own toolbar beside it (`MoveTools.lua`), which never runs from the hand; a card in the hand is a larger copy,
  guides say how far. **How it moves** (`MoveMotion.lua`): every picture is drawn from what is true and how far each motion is, so
  what the hand holds is never behind it and nothing runs once all is at rest; a fight ends all of it in one call. Calm effects
  (*Look*) leave only short fades: there is no switch of its own. The client's own sounds and drag cursor; a new player is told twice,
  once each, what to drag (`db.global.moveSeen`, `moveOne`). *All cards* goes by one share; a card sized by hand keeps its size.
  **After the review of it (30 December):** several groups at once (a box from empty ground, Ctrl and a click; *Group them*, *Ungroup*);
  numbers that are typed, steps onto even ones, by one with Shift; a shape's button slides its group clear of others, no further than
  the group is long, and its picture shows where; *One row* and *Tidy up* are shown when pointed at, and *Tidy up* leaves every size
  alone; a run of steps never takes another change back; Cancel asks when more than one step would go, Escape takes a question back;
  the light keeps half the dark and every word has a dark ground, for snow; equal gaps are caught; a covered word is marked.
  **Kept against the review:** a size or a gap never slides a group (its middle is the player's), and *One row* and *Tidy up* are
  there from the first frame (the coordinator's word).
  **Left as it is:** the buff prompt, the banner and the consumables button jump on Undo, Escape and *Usual place*; only cards glide.
  **Only the game can say:** how the sounds go together, whether the drag cursor holds, the feel of the speeds.
  **The Fight page, finished** (titles 20 to 25): one row as before, the cure and the others in it, at its real size; more groups drawn
  as icons on a small screen, one clicked set by itself (`Groups.Choose`); gap, cards per line, usual places, One row and Tidy up
  behind *More*. Tiles say when they light (`Card.WhenOf`), what this client hides stands last (`Moments.CanLight`), a tip tells
  what a card did (`Moments.Told`), and somebody with no card is offered a few (`ns.MOMENT_STARTERS`). *Fight cards on* is
  `moments.cardsOff` now, no longer the module's switch. While it is off the page shows groups as one row.
  **The review (30 December), mended:** old places are worked out by the released version's own rules (`CarryOld.lua`: a row that
  wrapped, stepped over the prompt or was attached), for every class on a shared profile (`moments.row.was`); nothing new joins a
  group before the actions were gone through. Left as it is: icons that lay edge on edge in an old row need a few points more now, and
  a racial two classes share stands where the first of them had it.
- **Icon looks (26 December, his ask):** 16 painted frames for the combat cards beside Neon and Halo (`Looks/IconFrames.lua`,
  `tools/make_icon_frames.py`), now the frames a row may wear.
  `tools/render_cards.py` draws the cards. Out in 1.17.3.
- **Sweep 42 (26 December, his ask):** three reviewers, then fixes: eight faults in the new cards (mixed sizes off the screen,
  a sized row jumping with the prompt, attached cards overlapping, the glow's blue), about twenty of the options' wording
  and feedback (two buttons that replaced without asking, greyed chat switches, module search words), plates read again
  after a loading screen, and `/manners debug target` naming the rule that holds a target back (issue 157's question).
  Left: the build-keyed memory of whether the client names your blessings starts over at every client patch, on purpose;
  seven long labels (60-70 characters) kept, their keys being named in tests and pages. Out in 1.17.3.
- **The options window made over (28 December):** a rail of seven icons, a short list that says how
  each page is set, picture cards on People and Extras, search and Simple view in the title bar
  (`WindowRail.lua`, `WidgetsCards.lua`). The candidate
  paintings are on the local branch
  `looks44` in `art/ideas/`: 124 MB, never to be merged or pushed.
- **Five looks painted again (29 December):** Warchief, Letter, Ribbon, Hunter, Arcane.
- **The guided first setup (29 December, his ask):** `Options/Window/FirstSetup.lua`, judged by two test players over five
  rounds (4 and 5.5 out of 10 at first, 9.3 and 9.4 at the last). A new install meets it, nobody with settings does. Home's
  card draws the prompt as worn, and *Next steps* follows the setup. The two place names were swapped, the places were not.
- **Every page for every character (29 December, his screenshots of a low hunter):** the menu hid Prompt look, Buffing, Move
  and Snooze from whoever had nothing to cast yet (`OptionsPage.HasPrompt`). Gone, but for the key reminder and the fight's
  line. A script went through every setting of 1.17.3's menu for nine classes, trained and not: none is lost. Services stays
  off the list for a class with none. `later` in `ActionsData.lua` says what a class is taught (`tests/scenarios/every-page.lua`).
- **The menu's pictures explain it (29 December, his yes to the drawing):** painted people were "ai slop", the game's loading
  screens "mean nothing in the context". Now each is a small example laid live from the game's own icons and portraits
  (`WidgetsPictures.lua`), following the settings, the class and the side; the page icons are the game's too. The
  paintings (46 MB) are out of the addon. `tools/game_art.py` reads the real icons for our drawings.
- **The menu rearranged (29 December, his ask):** four sub-agents judged it (7 of 10 each), a fifth weighed what they said, two
  judged the result (7.5) and the rest of their points went in. The page Top-ups and favours is gone, Words and Profiles are
  on the rail, group buffs and favours on People. A class with nothing for others (`WindowLayout.gives`) has its leftovers
  on My own buffs. Compared with 1.17.3 setting by setting, for nine classes: none is lost.
- **Players' reports (28 December):** the cards that strip an enemy's buff say so and lead to the cure for friends (a priest
  on Discord); Gift of the Wild is sent to *Use group buffs* (issue 161); a thank to somebody unseen waits for your target
  to go (issues 157 and 159, a part of them); Player frame, a painted look (issue 160: two bars for the lines, a level badge for the count); a blessing one paladin did not
  cast is asked of the next after half a minute (Oxah on Discord, who took it for Rallying Cry). Out in 1.17.3.
- **Left on purpose:** Mark of Doom (Forever) is still offered a cure: lifted it hurts those beside, left on it kills the wearer.
- **Decided 23 December:** the racials that boost a fight (Eureka!, Elune's Light, Blood Fury, Berserking) stay out:
  a fight shows no need for them to read (the asker is answered). German says Ihr to its user, as the game's own client
  does; du stays in what is said to another player or a pet.
- **CurseForge page:** the text, the summary and the 16 pictures of 1.17.0 went up on 23 December, through the
  built-in browser, which is signed in there; the old pictures are deleted.
- **Next:** players' first reports on 1.17.1 and 1.17.3; xh43k (CurseForge) is not told that the Player frame look is out. Look hardest at: the options window's own scale, *Save mana below* on
  Forever and retail (it acts there for the first time), the fight's round of forty.
- **Watch out:** never build the dead-player map marker (issue 140: outside Manners' core). Look for a reply before
  posting one.

## State

- **Released:** 1.17.4 on all five clients through CurseForge, Wago and GitHub. `CHANGELOG.md` says what each version brought.
- **The owner does not test in the game** (21 November). The code is taken as
  working once the suites pass; players' reports find the rest, with
  `/manners debug`, `/manners errors` and the full check-up as their evidence.
- **Tests:** a release needs the whole scenario suite green on the exact commit. The full selftest (`selftest.yml`)
  and `check.py --release` (`nightly.yml`) run at night on GitHub.
- **Players' reports** are GitHub issues; `/answer-comments` and `/handoff` run the pass.

## Open

- **Forever 1.60.2** (on its test realm) is interface 16002: a toc update when it goes live.
- **Not proven:** whether the Chinese and Korean emote lines put a letter straight against a name (`Favours.lua`,
  `Names`), which would keep the double-thank guard from seeing it.
- **Other-client suite baselines remain conservative fixtures.** The exact data
  and client-specific focused files are green, but the whole off-Forever suites
  keep their historical failure baselines. New lines still fail a release;
  build/interface churn in those lines is normalized.

## Decisions

Code comments point here (`STATUS.md`) for these. They are decisions rather
than code; do not undo them.

- **`verbose` is off by default since 1.12.1** (it was on, decided 2026-10-17;
  players' chat filled up running past a crowd). AceDB stores no value equal to
  its default, so moving it again would flip everybody who never touched the
  setting.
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
  `/target`, carrying the full name. `CHANGELOG.md` 1.3.0 argues for the bare
  first name as well and is marked superseded; the note above
  `ExpirePendingClick` in `Clicks.lua` says why. Do not restore it.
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
