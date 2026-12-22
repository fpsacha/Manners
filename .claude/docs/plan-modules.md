# Manners -- the optional modules: what belongs where

Which feature lives in which addon folder, and what rules them. The surfaces they
use are in `modules-api.md`, their files in `file-map.md`.

## Why

Manners returns buffs, buffs your group and passers-by, and says thanks. In 1.11.41
it grew far past that and players revolted (`lessons.md`). The extras came back as
separate addon folders in the same download, so that each can be switched off whole
and Manners itself stays small.

- One release, one zip, `Manners` and one folder a module. No second listing.
- Each module is its own addon: its own `.toc` with `## Dependencies: Manners` and a
  `## DefaultState`, a title such as "Manners: Combat", the same five interface numbers.
- The core behaves the same with every module present or absent. A module plugs in
  through what the core publishes; the core never requires one.
- A module's options are on its own page, there whether it is loaded or not, with the
  module's own switch at its row in the sidebar.
- **A new switch in a module ships off**, whatever the module's own state.

## The modules

| Folder | Contents | Default |
|---|---|---|
| `Manners` (core) | Returning favours; group and passer-by buffs; top-ups; the prompt and its key; the fight's rota; thanks and the In character lines; the favour ledger; the never-offer list, quiet times, People; resurrection; asking for a buff; battlegrounds; profiles; Report a bug; all the looks | on |
| `Manners_Combat` | The cures, out of a fight and in one, with the aura display that makes the button work on WoW Forever (`CureNeed.lua`); Will of the Forsaken; Mend Pet in a fight; the Fire Ward and Frost Ward buttons; the combat prompt; *In a fight, my key casts* | on since 1.12.5; the fight buttons, the cures and every action off |
| `Manners_Achievements` | The achievements (below) | disabled since 18 December 2026 |
| `Manners_Pets` | A hunter's pet out of a fight (Call, Revive, Feed, Mend, Bond with my pet, its lines and moments) and, for any class where the client has a pet journal, moments with a companion | on; it makes no frame, event or page for a class it has nothing for |
| `Manners_MyBuffs`, titled **Manners: My Buffs** | Your own class buffs, consumables and their button, the fishing lure, Well-Rested, the companion pet, tracking, a mage's scrolls, Make a healthstone, spells of your own | on since 1.12.5; the extras off |
| `Manners_Services`, titled **Manners: Services** | What a class does for somebody who asks: water and food, portals, healthstones and the Soulwell, summons, Soulstones, Water Walking, Slow Fall and Levitate (Mists, retail), Fire Shield | on since 1.12.5; every service off, and one that is off makes no frame, event or queue entry |

## Achievements: what they may and may not do

Goals: off by default (the module ships disabled since 18 December 2026; a saved
choice stands, and tools/maketocs.py writes it from Manners_Achievements.toc),
zero cost and zero risk when off, rewards good manners rather than grinding,
never noisy.

- Read-only: built from the favour ledger's records and a few events the core
  publishes ("you buffed X", "X buffed you", "you thanked X"). It never
  touches the prompt, the queue or casting. Its own saved data and its own
  error guard.
- Themes: Gratitude (favours returned, thanks), Generosity (strangers buffed,
  first buffs of the day), Fellowship (groups kept buffed, resurrections),
  Courtesy (asking politely, water given), Devotion (day after day) and Your
  Calling (two for your own class). Since 18 December 2026 fifty-three for
  everybody, each with its own one to three goals worth points by how hard it
  is, fourteen of them hidden with a hint; one your class or modules cannot earn
  is left out of the list, the points and the ranks. Twelve ranks, at shares of
  what this character can earn; a goal or a rank reached is never lost.
- No grind: only real exchanges with other players count; daily caps per
  person; nothing rewards spamming buffs at nameplates. A cast the server
  refuses is taken back before a goal is looked for (two and a half seconds after
  the last cast), a pet counts for nothing, and
  being buffed is no day of good manners of yours.
- Quiet: since 27 November everything is on the module's own options page
  (the owner: "the achievement tab should have everything, no external
  ledger"): rank, points, what comes next, earned lately, every achievement with
  filters, a search and sorting, a journal, statistics; no ledger tab. Nothing is told by default (choice: none, a
  painted banner, or one chat line, held until a fight ends; no sound unless picked); nothing on the
  minimap or in the ledger itself. Goals are per achievement (one goal, or
  bronze, silver and gold of its own), not 10 / 100 / 1000 for all.
- Added 18 December, each with its own control: pinned goals on screen (off), this
  week's three with the seasons' seals (*Weekly goals*, on the page only: a week
  missed costs nothing, there is no daily goal), All characters (each keeps its own
  progress; there is no rank for the account), and hidden ones whose hint clears and
  whose shield warms (*Keep hidden moments secret*, off). No other player is ever
  ranked, listed or compared with.
- There is no share card, no hall of fame and no ledger tab (the owner's word). The
  ledger's last 200 entries are credited when the module is first switched on.

## How it is wired

- Settings: a moved feature's saved keys stay where they were, in Manners' profile, so
  nobody loses a choice. Achievements alone keeps a file of its own.
- Secure frames: a module makes its secure buttons at its own load, out of combat; the
  combat rules of `hard-rules.md` hold there too.
- Packaging: `.pkgmeta`'s `move-folders` ships `Modules/<Name>/` as `Manners_<Name>`.
  `tools/maketocs.py` writes each module's five tocs from its source toc, and
  `tools/install_package.py` copies and checks the six folders.
- Tests: `tests/scenarios.lua` loads the modules after the core, and
  `H.load(scenario, true)` the core alone. A module's scenarios and mutations are in
  files of their own.
- Which blessing to ask a paladin for is the core's (`Ask.lua`): `ask.blessingOrder`, a
  list with arrows under *Asking for a buff*, Automatic until it is touched. A worn
  blessing frees a paladin to be asked for the next only when Favours.lua named another
  player as its giver (`ns.AskNoteGiver`, `GiverOf`).
