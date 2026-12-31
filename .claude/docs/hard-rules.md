# Manners -- the hard rules, long form

`CLAUDE.md` keeps the hard rules short; this is the full text they were cut
from, with every mechanism, switch and test named. Change both together. Moved
out of `CLAUDE.md`, word for word; `CLAUDE.md` is the index, read first.

## Hard rules

- **Lua 5.1.** 60 upvalues per function, 200 active locals. `tests/validate.py`
  fails a function over 55 upvalues or 190 active locals, or a file whose main
  chunk keeps fewer than 10 locals free. Fix by putting helpers in a
  `do ... end` block or lifting closures to file level. Tests run on
  `lupa.lua51`; test Lua stays 5.1-clean too.
- **Secret values.** Anything branched on passes through `ns.plain()` (secret ->
  nil). No `pcall`/`ns.safecall` on busy paths (per unit, per event, per
  repaint): call directly after a `type()` check. `pcall` only for restricted
  aura reads, library code, calls handed a possibly secret value, API drift
  and setup; `ns.Guard` at event, timer and module boundaries. The policy is at
  the top of `Core.lua`'s secret-safe section; `tests/scenarios/perf-budget.lua`
  caps pcalls, client calls and KB per scan for each of the five clients in six
  places (idle, city, dungeon, raid, city with a never-offer list, raid with
  group casts), at about measured + 25%; `MANNERS_PERF_REPORT=1 python
  tests/runscenarios.py --file perf-budget.lua` prints what each measures
  (Forever: idle 10, city 13, raid 18 pcalls). No file keeps its own copy of
  `pcall`.
- **Combat.** The secure button's attributes cannot change in combat: what is on the
  prompt when a fight starts stays until it ends. The exceptions are secure code.
  - *Hide the prompt in a fight.* With *Hide the prompt in a fight* on
    (`prompt.hideInFight`, off by default; gone in 1.12, back after 1.14.0),
    `Prompt/Fight.lua`'s snippet takes the macro off the prompt and its rows and only
    then hides the prompt, and only when the pull (`PLAYER_REGEN_DISABLED`, before the
    lockdown) has left the bar macro holding no cast (`ns.BarMacroDisarmed`; the
    header's `manners-hide` verdict); the repaint after the fight arms it afresh.
  - *The fight's rota.* The other is the fight's rota (`Prompt/Fight.lua`,
    `prompt.fightRota`, on, on the same header; none while the prompt is hidden): at the
    pull the header is handed the macro of everybody in the queue, and a
    `SecureHandlerWrapScript` round the prompt's OnClick writes the next one on the
    button at every left press, so a fight's presses go once round the people it began
    with (forty at most, the group's tanks first after the one on the button) rather
    than at one of them, and past the last it writes none and, a little over a second
    later, lets the mouse go (the button casts nothing and takes no click until the
    fight ends, and Lua draws the panel faint; secure code can read no cooldown and no
    aura, so "pressed for" is all it knows). It can count time: a second state driver on
    the header (`mannersbeat`) is a clock that looks every 0.2 s, and for a little over
    a second after a step a press is held back whole (the pre-body answers false: no
    click, no step, nothing filed, `FightPressHeld`), or a key pressed four times would
    spend three people's turns on the global cooldown. Shift, Ctrl and Alt going down or
    up wake the driver early, so a look that finds them changed counts for half of one;
    `SyncFightRota`, from the prompt's PostClick, then points `S.current` at whoever the
    button now casts at, or at nobody once the round is done (`Prompt:FightRotaDone`).
    The pull arms none of it from a passer-by offered from memory alone (`ForFight`,
    Queue.lua's `remembered`). Lua still writes nothing on the button in a fight.
  - *Break free, and Mend Pet.* The break-free button (`Modules/Combat/BreakFree.lua`,
    MannersBreakFree) casts only Will of the Forsaken, from its own key or a left click:
    armed out of combat whenever it applies, shown and hidden by its own state driver
    for every fight, whatever Hide the prompt in a fight, a snooze or the prompt's place
    at the pull say, but at alpha 0 (no tooltip, its highlight a region so it takes the
    alpha) and faded in by Lua (a plain OnUpdate, as the cure's) only while you are
    afflicted; in a fight Lua paints only its regions and alpha. Afflicted is a plain
    read of the loss of control (FEAR, FEAR_MECHANIC, CHARM, SLEEP) or of UnitIsCharmed;
    an added event's eventIndex (its second argument: the first is whose control, and
    only yours counts) is read first because a record can be present before the active
    count catches up. An empty first read is rechecked for ten seconds but is not
    guessed from by itself. Where the game withholds the read (secret) or has no API,
    losing control of your character in the fight (PLAYER_CONTROL_LOST, or a
    LOSS_OF_CONTROL_ADDED with a secret type) is the need, ended by
    PLAYER_CONTROL_GAINED, HasFullControl plainly true, the release, or ten seconds with
    HasFullControl unreadable; a plain read always wins, so a plain stun is no reason
    (`tests/scenarios/wotfneed.lua`). `prompt.fightButtons` = `always` keeps it dim
    (0.35) for the whole fight instead, and covers Mend Pet's button the same way; the
    cure button never reads it. Nothing Manners itself chooses may keep it from showing
    when it is needed and from being pressed, and the prompt's own key keeps to buffs.
    Off by default since 1.12 (`prompt.breakFree`), as are the Mend Pet button
    (`beast.fightMend`) and the cure button (`prompt.cureFight`). With no key bound and
    *Only when needed*, an unprotected cover takes the clicks while either button is out
    of sight, going by the mouse as `SetMouse` last left it (`mouseOn`), not by the live
    setting; never while a loss of control is still being read. Break free stands 20
    levels up when it is made, above the covers of the cure's buttons (+10), so none of
    them takes its click. The three fight buttons hear only the player's own casts
    (`RegisterUnitEvent`), and their glow is `Layout.Glow`, still on Calm.
  - *The cure button.* The cure button (`Modules/Combat/CureFight.lua`,
    MannersCureFight) is the other way round: nothing of it may be on the screen for
    nothing. It is armed out of combat and shown by its own state driver for every
    fight, but at alpha 0 (no tooltip, its highlight a region so it takes the alpha);
    Lua paints only its alpha and its own text and textures in a fight, fading it in
    once a read in the fight has found somebody in reach it can cure, and out again when
    nobody needs it. A class with two cures gets two buttons while
    `prompt.cureFightEach` is on (the default): MannersCureFight casts the first cure
    (its macro still holds the second behind Shift, so a key bound for the one cure
    keeps casting the second on Shift) and MannersCureFight2 the second, below it, with
    `CLICK MannersCureFight2:LeftButton` for a key. They are two slots of one file and
    one header drives both (`SetFrameRef("cure2", ...)` and the attribute `manners-two`,
    written out of combat in Refresh; the snippet shows or hides the second by the same
    newstate test); each shows only for the kinds its own cure removes, and Lua shows,
    hides, moves or arms neither in a fight. With the switch off, or one cure, there is
    one button and the second cure is on Shift. A click on a button casts at what is
    under the mouse, which is the button, so each slot also has five person buttons
    (`prompt.cureFightPeople`, on; `MannersCureWho<slot>_<n>`, units `player` and
    `party1` to `party4`): secure buttons armed out of combat with `type1 = "spell"`,
    the plain cure and a `unit` of their own (slot 1 mirrors its macro's Shift and Ctrl
    as `shift-spell1` and `ctrl-spell1`; no macro text, no `[@unit]`), anchored to the
    slot's button (above the first's, below the second's), shown by the same header
    (`manners-people`, `SetFrameRef("who<slot>_<n>")`) at alpha 0 with a cover each, and
    lit by Lua (alpha, icon, name, a Shift or Ctrl word) exactly while `needy[unit]`
    holds a record this slot casts, in reach. Lua never shows, hides, moves or arms them
    in a fight; in a raid `needy` is keyed by raidN, so none is shown there, nor alone:
    the header shows only you and the party members there were at the pull
    (`manners-party`, written when they are armed and at the pull). While they are on
    and the picked person is in the party the line says "click Name's button". Where
    only the game's display knows who needs a cure (`CureNeed.Has`) there are no person
    buttons. Its rows of person buttons
    hang on the frame of the group the cure's card is in (`PlacePeople`, `Groups.Strip`):
    on the screen, on no card, not on the prompt, asked again at the pull, and under every
    card in the client's stack. Switched
    off in a fight, the cure and Mend Pet paint on by what was armed.
  - *The keys lent for a fight.* The cure's optional route of the prompt's key
    (`prompt.cureFightPromptKey`, off): an override binding of the keys bound to
    `MannersPrompt` (and the keys of any action button holding the Manners macro,
    `ns.PromptKeys`, Clicks.lua, read only at the pull and in the debug lines) onto
    MannersCureFight, set at the pull (`CureFight:ArmPromptKey`, from
    `PLAYER_REGEN_DISABLED` after the hide and rota verdicts) only when the prompt holds
    nothing, and cleared at the release; never set or cleared under the lockdown. The
    fight key (`Modules/Combat/FightKey.lua`, *In a fight, my key casts*,
    `prompt.fightKeyPicks` / `prompt.fightKeyWho`, nothing picked) is the same route for
    a spell of the player's choosing: at the pull (`FightKey:Take`,
    `PLAYER_REGEN_DISABLED`, before the cure's `ArmPromptKey`) the prompt's keys get an
    override binding onto MannersFightKey, a button never shown whose Shift and Ctrl
    attributes hold the other two picks, whatever the prompt holds; `FightKey:Release`
    clears it at the release; Lua sets, clears and writes nothing under the lockdown (a
    main bar button's key, with the Manners macro on it, is bound on a secure header,
    `ns.KeyLoan` in Clicks.lua, whose snippet lets it go while that bar shows a page
    whose button there is not the macro's: a form, a stance, a page turned, a vehicle;
    the cure's route the same, and its button names the key only while it has it), and
    while a spell is picked the cure's route stands aside (`FightKey.Applies`) and keeps
    its own key. "Me" is a secure `unit = "player"` (no `[@player]` on Forever).
  - *Who needs a cure, where auras are withheld.* Where the client withholds auras Lua
    cannot read who needs a cure. On Forever even the game's list of the auras you can
    remove throws for an addon, so `Modules/Combat/CureNeed.lua` lays the game's own
    aura display (`CustomAuraContainerTemplate`, made out of combat, one box a unit,
    filter `HARMFUL` and the kinds your cures take off; `|RAID` asks the client, which may not count your spell) under each cure button: the game shows and hides it, and Lua
    never touches or asks it in a fight. Without it the button is blind there: it is a
    fix, never an extra to drop. Where every read of a fight throws and that display
    shows the need, no aura is read again until the next pull. Where the game's list
    does answer (plain), the contents of every aura are passed over, but the game's own
    list of the harmful auras you can remove (`C_UnitAuras.GetUnitAuraInstanceIDs(unit,
    "HARMFUL|RAID")`, plain: `AuraUtil.AuraFilters.Raid`) says somebody carries one: the
    group and focus are then read as on a plain client, and somebody on the list whose
    auras are all withheld is shown with the kind unnamed ("a debuff you can remove"),
    on both buttons. An empty list ends the read at once. A plain read that found
    nothing (deny list, under two seconds, the client's no) still wins. Naming the kind
    under secrecy through `GetAuraDispelTypeColor` and a color curve is noted, not built
    (the dispel-type ids are not documented). Its events (UNIT_AURA and the rest) are
    registered at the pull and dropped at the release, UNIT_AURA filtered by a table
    lookup outside the Guard, and a scan with the switch off and no button made pays one
    profile field and no question to the client. A value the client withholds is never
    compared or boolean-tested: a withheld debuff is passed over, and where the client
    withholds them (Forever, retail) with no list of what you can remove, only you and
    your target are read.
  - *The edge of a fight.* A withheld aura read offers nobody "unverified" at the edge
    of a fight (`ns.AtFightEdge(now, unit)`, Core.lua, asked by Queue.lua): the
    `UNVERIFIED_SECONDS` after one (Core.lua's `JustAfterFight`), the pull's own repaint
    (`Prompt.armedForFight`, before the lockdown), or you or that unit marked in a fight
    by `UnitAffectingCombat`. Inside the lockdown the walk is as it was, and a plain nil
    read is a real missing. Scenarios `fight-edge.lua`.
  - *The wards.* Reactive ward buttons (`Modules/Combat/Wards.lua`, Manners: Combat)
    pre-arm a known Fire Ward and Frost Ward out of combat. They reveal one macro only
    after `UNIT_COMBAT` supplies a plain player `WOUND` amount and an unambiguous
    numeric fire or frost school mask, and the ward is still known, usable with enough
    mana and ready off cooldown; a hit during your own cast or the global cooldown is
    judged again as that ends (six seconds at most). They never infer a school from
    secrets, names or the combat log. On clients with secret combat values the feature
    makes no runtime frame and no options control.
  - *The fight cards.* The detected actions (`Modules/Combat/Moments*.lua`, `Groups.lua`,
    Manners: Combat) cover every class through the client's action catalog. *Fight cards on* off
    (`moments.cardsOff`) arms none of them, out of a fight only, and leaves the fight buttons. Every action
    has an independent switch (off by default), a learned-spell gate and a secure button of
    its own at its own spot in one of the player's groups (`moments.groups`; `Groups.Place`);
    break free, the cure, Mend Pet and the wards are cards there too, each still its own
    button with its own driver and rules (`Layout.AddCard`). The whole card is the click
    target and no per-action binding is exposed. A place the player chose is never changed by
    Manners, over another card, the prompt or a bar included; only a group wholly off the
    screen is drawn within reach. Places Manners picks (the usual ones) keep clear of the
    prompt and of the other groups. Where two cards overlap the one on top has the click for
    the whole fight, dark or lit: at each placing every card gets a band of 20 levels, the most
    urgent highest (`Moments.Priority`, `rank`), break free over all, so nothing keeps it from
    being pressed; a dark card's cover never lets a click through to its own button, or it
    would cast unasked. Macros, points, size, level and mouse state are
    set out of a fight, the places looked at once more at the pull (`Moments:Take`); during
    lockdown only the unprotected art and the covers change. Everything seen of a card is on
    `inner`, whose alpha the game may paint, so a card lit from a hidden value looks as any
    other; the ring and the sound are extras for a need Lua plainly sees. Where only the
    game can judge, the icon shows faint under the pointer (`slot.peek`). A target-cast event is the
    safe positive for an interrupt, so a secret interruptible flag never inserts a
    reveal click: it is handed to the game, which paints the card at alpha 0 for a cast
    nobody can stop (`Sense.interruptible`, state "game", cover down); no flag, or a paint
    the game refuses, leaves the card lit. An explicit uninterruptible cast is dark, and on Forever so is
    one the client's spell data (`UninterruptibleData.lua`) says no interrupt stops,
    read by its plain spell id or English name; never a reveal click. Other withheld
    reads are never treated as a need without a safe positive signal. The alert's sound
    rings once for a card that goes plainly lit, never for one only the game may show, with
    one exception: an interrupt whose flag is hidden sounds once a cast, with no ring
    (`Heard`). Sounds are 1.5 s apart, 0.4 s for a more urgent card or a new cast. Two
    interrupts that did nothing darken the card for that creature's spell alone, for a
    minute (`Sense.Misses`; twenty seconds where the spell has no name). A spell the game
    locks under a loss of control is dark at once (`Sense.ready`, `LockRead`; never
    `LockFlag`, which is Blink's proof). A hidden bar is whole at the player's line and
    fades to nothing four points over it (`Sense.Curve`), steep for a card with a calm tile. A
    `peace` row (Slow Fall) works out of a fight too. A spell under a lockout
    (`Sense.locks`: Weakened Soul, Forbearance, a shared cooldown) or for the group
    alone stays dark. So does one its need does not hold for (`tests/scenarios/card-needs.lua`):
    a group heal for whoever is plainly out of reach (`FarOff`), a lasting shield on a friend who
    wears it or had it from you in the last half minute (`missingon`), Cold Snap while Ice Block
    holds (`row.lasts`). A wait that no event ends is named in `PENDING` (Moments.lua), or
    nobody looks again. A cast counts as on you only if it went to you (`Sense.CastOnYou`), a
    pet's spell has no `/stopcasting` (`entry.pets`), and a ward goes by the hit, whoever is
    targeted. The client's secure code reads no frame's alpha
    (RestrictedFrames.lua: `SetAlpha`, no getter), so a key cannot follow the lit card.
    The own-buff cards (`Modules/Combat/OwnBuffs.lua`, `category = "self_buff"`, off,
    a tile each on the Fight page) light when
    `Sense.owngone` finds your buff gone: a plain read by id where the client never
    withholds (or calls every rank NeverSecret), else a record kept out of a fight
    (instance, end time, a plain removed list, your own recast). Where the client hides
    your auras (issue 164: `UNIT_AURA` says nothing there in a fight) and the record knows
    of no loss, the card is lit all fight and THE GAME covers it while the buff is up:
    `OwnTile.lua`, the aura container of `CureNeed.lua` on `player`, filter `HELPFUL`,
    `includeSpellIDs` every rank, made out of a fight on the card's face above all of it.
    It is as big as the card; the word stands by it, uncovered, so it is the buff's name (or
    "Buff"), true with the buff up and gone, never "Buff gone" (`Named`, `MomentsCard.lua`). It never fades (half faded it would let the lit card through), is down in a preview,
    and is never asked anything. It is the one thing seen in a fight without a need. Never
    `C_UnitAuras.GetUnitAuraInstanceIDs` for this: refused to addons there in a fight.
    A defence that may still be on you when it is ready again (`row.tile`, written by
    `make_combat_actions.py`: Mana Shield, Ice Barrier) has the same tile on `slot.inner`, so it
    is painted away with the card while health is fine; `Sense.missingown` then answers "game".
    With nothing to pay for the spell the card rests (`OwnTile.Rests`, `slot.resting`): state
    dark, its own art at alpha 0, cover up, the tile left standing.
    Where the client refuses the container the record answers alone and is blind, so dark, with
    none (`tests/scenarios/own-tile.lua`); a secret removed list is never read as a removal and `/manners debug` names
    each row's route and rank secrecy, and the Pack warning lights only on a plain read
    or kept record of your own Pack. A selfCast, partyOnly group buff (Battle Shout)
    gets the same card (`AddShouts`, OwnBuffs.lua).
    Where the walk over your target's buffs or your debuffs is blind (`removable`,
    `stealable`, `selfcleanse`), the game draws the whole card (`NeedBox.lua`: `MakeBox` on
    the target or on you, by dispel kind or stealable flag, dressed as the lit card; state
    "game", `inner` at 0, no ring or sound); its wrap is up only while range, cooldown, mana and
    a living enemy are plainly met, and goes down and up on a new target. A plain read wins.
    Refused, dark (`tests/scenarios/need-box.lua`). Slows and roots have no filter: dark. The held prompt of a shout paints
    greyed and "already up" on a plain read of the aura (`Prompt:PaintShoutDone`,
    regions only), and back to held when it is gone or secret.
  - *Gone in 1.12 and not back.* *No flashes in a fight* and *Dim the prompt in combat*.
    ClampSettings also drops the first fight key's old fields (`fightKeySpell`,
    `fightKeySpells`, `fightKeyOn`); today's `fightKeyPicks` and `fightKeyWho` are kept,
    and so is `hideInFight`.
  - *Never.* Never hide the prompt by any route that leaves it, a row or the bar macro
    able to cast: a hidden secure button still fires from its binding and `/click`. The
    repaint after the fight arms the prompt afresh.
- **Secure frames never anchor to a region.** The client refuses a protected
  frame's `SetPoint` onto a font string or texture ("Cannot anchor protected
  frames to regions"); 1.8.0 did it for the list's names and threw in
  ApplyStyle at every login. Anchor secure buttons to frames (the prompt's
  art, its button); `tests/mockwidgets.lua` refuses the region anchor as the
  client does.
- **A frame holding or anchoring a secure frame is protected too.** The client
  counts the parent of a protected frame, and any frame one is anchored to, as
  protected, all the way up (Warcraft Wiki, API InCombatLockdown and
  ScriptRegion:IsProtected, read 20 December 2026). In a fight Lua never shows,
  hides, moves or resizes such a frame, so no plain frame can carry a verdict to
  secure code in a fight. 1.16.1's shared combat-prompt key showed and hid one
  on every repaint, and the client refused each with ADDON_ACTION_BLOCKED; it was
  removed. The move screen glides real buttons by their points, never by a scale, and
  out of a fight only: a pull ends every motion in the same call, before the lockdown
  (`Mover.ForgetMotion`, `tests/scenarios/move-motion.lua`). `tests/mockapi.lua`'s `Mock.isProtected` follows the rule, and
  `Mock.protectSecure` counts every secure template as marked
  (`combat-actions.lua`). Building the prompt at login is before the
  lockdown even in combat, by the wiki's order of events: the lockdown begins
  after `PLAYER_REGEN_DISABLED`, which on a /reload in combat follows
  `PLAYER_ENTERING_WORLD` (AddOn loading process, read 20 December 2026).
- **Macro.** 255 characters (`ns.MACRO_LIMIT`); the spoken line gets what the
  cast lines leave (`ns.PhraseBudget`). A press on anybody, yourself included,
  is `/target <name>`, `/cast <spell>` (`/cast [help] <spell>` for somebody
  outside your group, once `HelpReads` has seen the client's parser read
  `[help]`, Water Walking included, and `/use [help] item:<id>` for a Soulstone, so a `/target` that found nobody casts nothing instead of landing
  on you or a mob), and `/targetlasttarget` when your
  target is handed back (`Prompt/Macro.lua`, `STRATEGIES`); a self-cast shout
  is a bare `/cast`, a scroll `/use item:<id>`, and a scroll that needs a
  friendly target (Classic's stat scrolls, `STRATEGIES.allyscroll`) `/target
  <your name>`, `/use item:<id>` and the hand-back. No `[@player]` or any
  `[@unit]` conditional on Forever, where they do not resolve. The one
  exception is the fight's cure button (`Modules/Combat/CureFight.lua`), whose macro
  is `/cast [@mouseover,help,nodead][help,nodead][@player] <cure>` where
  `caps.conditionalTargeting` is true (every client but Forever) and a bare
  `/cast` on Forever; no `/target`, no spoken line, no hand-back. The
  prompt's conditional is bare: the macro armed for a fight hands back with `/targetlasttarget
  [help]` (`HandBack`), so a `/target` that found nobody leaves your mob
  targeted; `/manners selftest launch` (`launch.handback`) says whether the
  client's `[help]` reads the target as `UnitCanAssist` does. Secure buttons
  register `"AnyDown"`. Only the left mouse button casts: every other button
  (type2..type5 and the wildcards `*type2`..`*type31`) is set to `none` in
  `Prompt/Macro.lua` `SilenceOtherButtons`, because the client looks an
  attribute up modifier-prefixed first and shift-right-click would otherwise
  run the macro. No macro ever /clicks the prompt: the client refuses a macro
  that clicks a button which runs a macro (Blizzard, WoWUIBugs #552; Classic
  Era 1.15.9 cast nothing from `/click MannersPrompt LeftButton 1`). The bar
  macro carries the cast under `/click MannersBar` (Clicks.lua, click macro):
  the prompt's macro, spoken line included when one is armed and fits beside
  the bar line (the arming's own judgement: a bar press has no PreClick to
  hold it at the last moment, so one said over a cast that then fails cannot be
  taken back: while a copy carries a line it is held back to the bar line for the
  whole of a cooldown or a cast of yours, not its last moments alone (`HoldNow`);
  a line too long for the bar's copy leaves it the cast alone),
  written out of combat only, never during a bar press or with the macro
  window open, only into the macro named Manners while its body is Manners'
  own (the bar line first, then a shape Manners writes: at most one `/target
  <name>`, one `/cast <spell>` (or `/cast [help] <spell>`) with at most one spoken line after it, in a
  channel of `ns.CHANNEL_COMMANDS` and with no `[`, or `/use item:<id>` with at
  most one `/use 16|17` (after a `/target` of your own name for a scroll), or one `/use 13|14` alone (a
  worn trinket of your own), and
  after a `/target` at most one hand-back, bare or the fight's `[help]`, in
  that order; `#` lines kept on
  top; Clicks.lua `Shaped`). Hunter care and gestures also reach the bar out
  of combat. Their extra commands, and a Soulstone used on whoever asked for it,
  are accepted only as an exact match for
  the last such body Manners wrote (`global.petBarText`). Make room for the
  bar line by cutting optional words, preserving the food and hand-back.
  The press is filed by Press.lua's OnBarClick against `Prompt.bar`, and only
  when the macro running (`GetRunningMacro`) is the Manners one; a body a
  session before left, found in a fight, is read (`Look` runs in combat,
  writing nothing) and its presses said and never filed (`StaleBarPress`).
  `tests/validate.py` fails a `"/click MannersPrompt` literal anywhere but
  Clicks.lua's `LEGACY_BODIES`.
- **Auras.** `C_UnitAuras` on every client; never `UnitBuff`/`UnitAura`.
- **Public text** (README's player sections, CHANGELOG, listings, toc Notes):
  no "untested" / "mock client" / "not tried in game" disclaimers.
  `tests/validate.py` checks the toc Notes. Listing files hold only the page
  text.
- **Listings** are pasted by the user from `.github/curseforge-summary.txt`,
  `curseforge-description.md`, `wago-description.md` and `gallery.md`:
  neither CurseForge nor Wago has an API for the page text (uploads only).
  The pictures' order, titles, descriptions and alt text are one list,
  `GALLERY` in `tools/make-screenshots.py`: `gallery.md`, `media/UPLOAD.md`
  and every page's alt text follow it, and every page opens on its first
  picture, the moment the addon is for (`tests/validate.py`, "the listings
  tell the moment first"; mutations in `tests/mutations/storefront.py`).
  The CurseForge opening (down to *What you see*), the README's (down to
  *Installing*) and Wago's page each name every headline feature in
  validate.py's `_HEADLINES` ("the listings name what ships"): a release
  whose highlight is new adds it there and to the three pages. The summary
  is one line of 150 characters at most. Every picture's alt text is
  GALLERY's, the listings say passer-by (never "nearby"), and a count of
  looks or of In character lines ("Thirty looks", "over three thousand
  lines") is read against `Looks/` and `Phrases.lua` ("the listings' small
  facts are the addon's"): a new look or a thousandth line turns it red
  until the pages say so.
- **Secrets.** Never take, type or store an API key. The user sets them with
  `gh secret set CF_API_KEY` (and `WAGO_API_TOKEN`), which prompts.
- **CPU.** Leave 2 cores free across the machine. Run as many read-only agents as
  fit the available tool/session limit. Before parallel test work, set
  `MANNERS_JOBS` to a machine-wide budget and split that budget between agents;
  an agent running tests uses `--jobs` from its share. Stop adding agents if the
  owner is slowed, memory is short, or commands begin competing for workers.
- **Parallel agents** work in git worktrees, never the live tree. Read-only
  reviewers may share a revision and split by subsystem; builders each own a
  worktree and a disjoint set of files, scenarios and mutations. One integrator
  merges them in order. After merging, look for the same fix made twice (a chat
  line said twice, a mutation gone MISSED).
- **Files.** Write generated files with the Write tool, never bash heredocs
  (they eat backslashes; `scenarios.lua` is full of `\0`). Text is LF
  (`.gitattributes`); in Python write with `newline=''`. Lua is tab-indented,
  Python 4 spaces.
- Never hand-edit a generated toc or a version number: `tools/maketocs.py` and
  `tests/setversion.py` write them.
