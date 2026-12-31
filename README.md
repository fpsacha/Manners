<h1><img src=".github/media/manners-banner.jpg" alt="Manners: a bare hand tilts its burning candle to light the one that went out in a plate gauntlet" width="100%"></h1>

**A buff given is a favour owed. Manners, a World of Warcraft addon, repays it
in one press.**

[![CI](https://github.com/fpsacha/Manners/actions/workflows/ci.yml/badge.svg)](https://github.com/fpsacha/Manners/actions/workflows/ci.yml)
[![CurseForge](https://img.shields.io/badge/CurseForge-Manners-f16436)](https://www.curseforge.com/wow/addons/manners)
[![Wago](https://img.shields.io/badge/Wago-Manners-c1272d)](https://addons.wago.io/addons/rNkgzlNa)
[![Discord](https://img.shields.io/badge/Discord-Manners-5865f2)](https://discord.gg/JHc8YSDvur)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

<img src=".github/media/manners-prompt.png" alt="Somebody buffed you: the prompt names Mort Defrette, who buffed you; the same prompt with a mouse pointer on it and a key beside it; one press, and it reads buffed Mort Defrette, favour returned" width="640">

A priest buffs you in passing. By the time you find them among a dozen
nameplates, they are gone. Manners saw who it was and put them on one button,
*the prompt*. Press your key: they have your buff, and your own target comes
straight back. Nothing casts without your press.

Runs on **WoW Forever**, **Classic Era**, **Burning Crusade Classic**, **Mists
of Pandaria Classic** and **retail**, in nine languages.

## What it does for you

- **Returns a favour with one press.** Whoever buffed you, a stranger
  included, comes up on the prompt with the buff you owe them, remembered
  through a reload.
- **Your group and passers-by.** Group members missing your buff first, then
  passers-by within reach, with one group cast when you carry the reagent and top-ups
  timed to each buff.
- **Resurrection and cures** on the same button (cures once you switch them on), and
  **courtesies** on request (water, portals, summons) with **Manners: Services**.
- **Asking.** If you switch it on, a press whispers one polite line to somebody who
  could give you a buff you lack, or asks aloud or by emote.
- **A blessing for each class.** A paladin picks the blessing each class is
  offered first.
- **Profiles that switch by themselves** for the world, dungeons, raids and
  battlegrounds, with a profile manager and *Undo*.
- **Thirty-one looks**, and options that start short: a Simple view, and
  pictures that say what each setting does.
- **In character, if you like.** A line when you buff somebody, fitted to your
  race and class: the Forsaken alone have about a hundred.

Optional modules, each with its own switch (Achievements starts off): **Combat** (one prompt that
lights up in a fight when an action you picked is needed), **My Buffs** (your
own buffs, food, flasks, scrolls and items), **Services**, **Achievements** and
**Pets** (a hunter's pet care, and small moments with your pets).

<img src=".github/media/manners-reasons.png" alt="Five prompts, each a different colour: your target, somebody who buffed you, somebody who asked in chat, a group member and a passer-by" width="640">

## New lately

- **Ask a whole class**: a line that names nobody ("Could any Priest here spare me
  Power Word: Fortitude?"), by whisper, `/say` or emote.
- **More on the combat prompt** (with **Manners: Combat**): your race's own abilities, a health
  line for each defensive, and a tooltip that says why a card lit up.
- **Requests in chat** (*Answer people who ask me in chat*, off) recognise spell names with or without
  accents in all nine languages. A request that names a realm stays with that realm. On WoW Forever,
  a public Manners request addressed to you by your full name checks your surname too.
- **Cures before everything else** (off): a cure ahead of your target and of
  anybody you owe.
- **Every look at once** on *Prompt look*: point at one to try it, click to wear it.
- **Achievements**, made over: painted shields, twelve ranks and weekly goals.

## Installing

Install from **[Wago](https://addons.wago.io/addons/rNkgzlNa)** (and WowUp),
**[CurseForge](https://www.curseforge.com/wow/addons/manners)**, or unzip a
[release](https://github.com/fpsacha/Manners/releases) into `Interface/AddOns`.
The optional modules come in the same zip and are switched on at the left of the options: *Fight*, *Myself*, and *Extras* for the other three.

> **Do not install from a clone of this repository.** `Libs/` is fetched at
> build time, so a zip made from a checkout will not load. Use a release.

## The first minute

1. **Follow the guided setup.** It opens at your first login: who you buff, the key, a
   look, what your character says and where the button stands, then a press to practise.
   A class with no buff to give is asked what else it would like. *Run the guided setup*,
   under **Help**, opens it again.
2. **Another way to press.** Besides a key (also under **Options > Keybindings >
   Manners**), *Put Manners on an action bar* (`/manners macro`) makes a macro.
   A controller button works too, and so does a click on the prompt.
3. **Turn on friendly nameplates**, in the game's own options or with *Show friendly
   nameplates* on Home (the button is there while passers-by are offered and the nameplates
   are off). Manners sees passers-by mostly through them, and on WoW Forever and retail the
   game needs them to say which stranger buffed you.
4. **Put it where you like.** *Show a sample* previews it and *Move* lets you
   drag it.

Stay in the *Simple view* until you want more: the search box finds any setting.

<img src=".github/media/manners-setup.png" alt="The guided first setup asking who you want to buff, with three picture cards: people who buff me, my group too, and everyone near me" width="640">

## How it works

**Who comes first.** A dead group member you can raise, your target, your group
at a ready check, somebody who buffed you, somebody who asked in chat, you, your
group, then passers-by. *Myself first in line* (People, off) puts your own buffs right
after your target. Each reason has its own colour.

**The waiting list.** Turn on *List the next few below* (Prompt look, *Waiting list*) to see who is next.
Click a name to buff that person, right-click to skip them, shift-right-click to
never offer them again. The name under your cursor keeps its place while the queue
changes, and a press is stopped if the action on screen no longer matches what is
ready to run.

<img src=".github/media/manners-list.png" alt="Click any name in the list: left-click buffs that person, right-click skips them, shift-right-click never offers them again" width="640">

**The tooltip** says who, what and why in one line; hold Shift for everything.

**Keys, bars and controllers.** The action bar macro's first line is
`/click MannersBar`; under it Manners writes what a press would cast, so the
slot shows its icon, cooldown and range. With **Manners: Pets**, the same
macro also handles your hunter pet's care and gestures outside a fight.

<img src=".github/media/manners-actionbar.png" alt="A row of action bar slots with the Manners macro on one, showing the spell a press would cast with its cooldown sweep; under it the prompt with a key on its chip, and with a controller button's picture" width="640">

**In a fight** the game locks the prompt, so Manners hands it everybody who still
needed a buff as the fight began, and each press casts at the next of them, your group's tanks first, once
round (*In a fight, each press buffs the next person in line*, on). The Manners macro on an
action bar keeps to the one the prompt was on. The cure button, the combat prompt and
the other fight buttons come with **Manners: Combat**: see [In a fight](#in-a-fight).

## Your own buffs

With **Manners: My Buffs**, your own buffs come up on the prompt as "You", each with its own switch:

- your armor, aura, aspect, shield or form, and tracking;
- weapon enhancements, food, flasks, elixirs and scrolls;
- the sleeping bag and a companion pet;
- *Make a mana gem* (off): a mage is reminded outside a fight when the best gem they know is not in their bags,
  or with *Every kind of mana gem I can make* (off) when any kind is missing;
- *Make a Soulstone* (off): for a warlock; it only makes the stone;
- *Change my aura when another paladin has the same one* (off, under *Aura*): the next aura you
  know, when another paladin's copy of yours is on you too;
- any other buff spell, or an item, a toy or a worn trinket whose use gives a buff, under *Add a spell or an item*.

<img src=".github/media/manners-yourself.png" alt="Your own buffs on the prompt: a mage's armor, a rogue's poison for the main hand, your own Arcane Intellect" width="640">

## The favour ledger

Who buffed you, what you gave back, and who you buffed first: every favour, and the
last 10,000 buffs you gave. *Copy names*, at the foot, opens the names on the tab you are
reading in a box, one per line with the class: press Ctrl+C and paste them where you like.

For the count without the window, turn on *Show a small box counting the
buffs I give* (Home, or the minimap button's menu, under *Favour ledger*): a small
box, always on screen, with today's buffs given and the count in all. Drag it
where you like; a click opens the ledger.

<img src=".github/media/manners-ledger.png" alt="The favour ledger: today's count and all-time totals, then rows of favours still owed, returned and let go, and buffs given to the group and to strangers" width="640">

## The prompt's look

Thirty-one looks, from dark glass to a death knight's runeblade, each with its
own animation, picked from a gallery of cards.

<img src=".github/media/manners-looks.png" alt="Eight of the thirty-one looks for the prompt, the same favour drawn in each: Glass, the default, Letter, Ribbon, Warchief, Gearworks, Frost Mage, Druid and Paladin" width="640">

<img src=".github/media/manners-looks-class.png" alt="The fifteen class looks: Frost Mage, Fire Mage, Arcane Mage, Warlock, Priest, Druid, Rogue, Monk, Demon Hunter, Hunter, Shaman, Evoker, Warrior, Paladin and Death Knight" width="640">

<img src=".github/media/manners-look-glass.gif" alt="The Glass look as a buff lands: light runs across the glass" width="640">

<img src=".github/media/manners-palette.png" alt="The same prompt and list in the standard reason colours and in the colour-blind friendly set, with the five colours of each side by side" width="640">

## The options window

<img src=".github/media/manners-options.png" alt="The options window on who gets your buff, with three picture cards: people who buff me, my party and raid, and passers-by" width="640">

At the left: *Home*; *Buffing* (People, Buffs I give, When I hold back); *Myself* (My own
buffs, and a hunter's Pets); *The prompt* (Prompt look); *Words* (Words and emotes); *Fight* (In a
fight); *Extras* (Services, My companion, Achievements); and at the foot *Profiles*, *Help*
(Diagnostics) and *Simple view*. Under each name stands how it is set, and the pages of the one you are in are listed below
it. An optional module has its switch behind the page's name. A page too long for the window has a tab for each of its parts. A small
red ribbon marks each setting you changed: point at it to see what it was and to *Reset* it, or press *Show the
changed* at the foot. The search box is on every page. Search also knows the old page names.

With a gamepad on, the directional pad goes from one setting to the next, the bottom button presses it, left and right
move a slider, the top button puts a changed setting back, the right one goes back a step and the shoulders turn the page.
The other buttons stay the game's, and in a fight all of them.

Press **Ctrl+F** to search. Use the up and down arrows and **Enter** to open a setting. Go back to the search box to pick up where you left off. For longer lists, use *Back* and *Next* or the mouse wheel. The wheel works in *What I changed* too.

Below, "off" means off until you turn it on.

### Home
Home greets you, with your own character beside the prompt as it is now: who is on it and who comes after, or
why it is empty and the button that helps. With no key yet, *Set a key* stands on it. A new profile starts with
two questions and a sample to practise on. Under it:

- *Kindness, lately*: the last buffs given and returned, off the favour ledger.
- *What is on*: *My own buffs*, *Thank-yous*, *Fight cards* and *Services*, each with its switch.
- *Chat and minimap*: the chat lines, the minimap button and the small box of buffs given.
- The next goal of **Manners: Achievements** with how far you are, or else one thing worth a look next.

The key, the bar macro and what a press does to your target are under *Key* on *The prompt*.


- *Offer held-back buffs again* is there while the game has refused a buff on somebody.
- *Move* shows everything Manners puts on screen, where it is and as big as it is. The white outline is
  what will move: drag it, or drag a corner to make it bigger or smaller (the mouse wheel does it too).
  The arrow keys nudge, with Shift ten points; one card chosen in a group they take a place along. Things line up with each other; hold Alt, or switch *Snap*
  off, to put one exactly where you like. *Undo* takes back one step, *Cancel* all of them, *Done* keeps them.
  If a fight starts, everything you placed is kept, and the screen comes back after it.
- *Show a line in my chat window when I log in* (on) is under *Chat and minimap*.
- A module's switch, with *Cancel change* and *Reload now* while a change waits, is on the module's
  own page while it is off or waiting: nothing reloads by itself.

### Buffs I give
What to cast, in what order, and, under *Top-ups*, when somebody who already has your buff is offered
it again. The page opens with who is on the prompt right now. How long Manners waits before it tries
again is in *Timing and retries*. Each buff is a row with its icon and its switch; the sign after the
switch opens the choices that are that buff's own, such as who gets it. A class with nothing for others has these on *My own buffs*.

- **Each buff has its own switch** under *What to cast*: switch one off and it is never offered. Under a
  buff that is on, *Offer it to* picks who gets it: *Everyone*, *My group* or *Only me*. Somebody who asks for
  it by name still gets it.
- **Paladins:** a blessing for each class, and the order they are tried in.
- **Resurrection and cures:** *Cures before everything else* (off) puts a cure ahead of your target and
  of anybody you owe. *Only when it has at least this long left* goes second by second.
- **Battle Shout:** for melee and tanks only if you like. *Take my shout off the prompt when a fight
  starts* (off) leaves nothing of your shout on screen in a fight; its card under *In a fight* lights if it drops.
- **Thorns:** *Not to hunters and warlocks with their pet out* (off) leaves a group's hunters and
  warlocks alone while their pet takes the hits. A request by name, or your target under *Also offer
  it to my target*, still gets it.
- **Fear Ward** (off) goes to one tank of your group at a time, only while none of yours is on anybody
  in it. A member of your group who asks for it by name gets it too.

### People
Three cards say who gets your buff: *People who buff me*, *My party and raid* and *Passers-by*. Click
one to switch it. Under them: who asks in chat, how long a right-click skips, your group and the
passers-by. *The finer points* are four rows that say how they stand and open at a click.

- **Use group buffs** says after its name what is in your bags. *Warn when this many reagents are left* sets the heads-up, and *Also remind me in a
  city or an inn* repeats it when you arrive.
- **Returning favours:** what counts as one and how long it is kept.
- **Never buff these people** takes names, **Players to skip** goes by kind.
- **Who comes first:** your target, friends and guildmates, a ready check, the just revived, yourself.
- *Skip passers-by above my level* (off) follows your level as you gain it. It leaves your group,
  favours, requests, target and focus alone.
- *My group's pets too* (off) adds the pets of your party and raid.
- *Passers-by's pets too* (off, under *Passers-by*) adds a hunter's beast or a warlock's demon outside
  your group, when you target or focus it or its nameplate shows. A pet is reached by its name, so one
  that shares its name with anything near you is left out.

### When I hold back
Where and when nothing is offered. Snooze is at the top of the window.

- **Places,** three cards with a switch each: *Cities and inns*, *Dungeons and raids*, *Battlegrounds
  and arenas* (each off). Somebody you target or focus is still offered, until *These places hold back my
  target and focus too* is switched on.
- *Hide the prompt while I'm mounted* (off).
- *Hide the prompt while I'm fishing* (off): a press never ends a cast. A lure for the pole still comes up.
- *Hide the prompt while I'm crafting* (off): a press never gets in the way of the next make. It holds
  nothing back in a fight.
- *Hide the prompt in a fight* (off), the same switch as on *In a fight*.
- *Save mana below* a share of your mana you pick, with what is still offered under it.
- **In a battleground on WoW Forever** the game hides your team's buffs. A group version that costs no
  reagent (Gift of the Wild, Arcane Brilliance) is offered for the team all the same. Once the game
  says a stronger one is on a team-mate, the single buff is left off everybody that group version
  reaches for ten minutes.

### Words and emotes
What you say at two moments, side by side, and asking for a buff under them. The cards show the words
themselves: the emote you use, the line of the set you chose.

**When somebody buffs you**
- *An emote* (*/thank people who buff me*), with *Emote to use* and others picked at random. On WoW Forever it uses the giver's full name while Manners can
  still see who it belongs to. A pending thank is skipped if you ignore the giver.
- *A whisper* (*Whisper a thank-you to people I can't buff back*), with *My own thank-you lines*, one per
  line, with `{name}`, `{class}` and `{buff}`. Both cards may be on.
- *Look puzzled at a buff that does nothing for me* (off) answers Blessing of Might on a caster, or
  Arcane Intellect on a warrior or rogue, with a puzzled emote instead.
- *Thank people while grouped* keeps the thanks out of a raid, or out of a party too. *Thank people in
  battlegrounds and arenas* (on) decides there.
- *Only class buffs count as favours*, on *People*, applies to both the emote and the whisper.

**When you buff somebody**
- *Say a line when I buff someone* (off) is the switch in the heading. *Out loud* (say, emote, party, raid
  or yell) or *Whispered*, from a line set, the In character lines or your own. Your
  lines can include `{name}`, `{buff}` and `{class}`. By default a line that needs an unknown class is skipped.
- *Use buff tags in my lines* (off) under *Words → My own words* lets you reserve
  a line for a spell. Try `[Might] Strength to your arm, {class}.` or
  `[Might/Kings] The Light goes with you, {name}.` Use part of the spell's name in your game's
  language. Matching ignores case and looks at the spell you cast, including a Greater Blessing.
  Lines without tags still fit any buff. When a matching line fits, it gets at least half the
  chances among your own lines, including those mixed into *In character*.
  With tags on, `{class}` and `{race}` give “mage” and “night elf”, while `{Class}` and `{Race}`
  keep the game's capitals. Unknown words become “friend”, or “friends” for a group.
  *Try a few lines* shows matching examples privately.
- *Say names of* (Everyone): your lines name everyone, only your friends and guildmates, or nobody. For
  anybody else a line leaves the name out.
- *How often I say a line* can say one with only one buff in two, three or five. A thank-you whisper or
  an ask is never held back.
- *Say it while grouped* can keep your line out of a party, a raid or both, and *Say my line in
  battlegrounds and arenas* (off) is for those.

**Asking for a buff** (off)
- *Ask in* picks a whisper (the default), `/say` or an emote. *What the ask says* has a line to any of
  their class that names nobody, and your own words take `{class}` beside `{name}` and `{buff}`.
- *Wait between asks* (two minutes, 0 for none), *Someone I target can be asked at once* and *Lowest
  level to ask* set the pace. A paladin is asked for blessings in the order you pick.
- *Ask for my missing buffs now* (here, and the minimap menu) puts an ask first for a minute, in a city
  too, one person a press, even with asking off.

### In a fight
Every page of the options is there from level one. Actions your class can still learn are grey tiles marked
*Not learned yet*: turn one on, and its card is ready the day you learn it.

**The prompt**
- *In a fight, each press buffs the next person in line* (on). Off, every press casts at the one person
  the prompt was on.
- *Hide the prompt in a fight* (off) takes it and its list off the screen until the fight ends; nothing
  casts from it meanwhile.

The rest comes with **Manners: Combat**, and each card and button is off until you turn it on.

The page opens with a small screen: your character from behind, and your cards where they stand on the real one.

<img src=".github/media/manners-fight.png" alt="Four fight cards lit for a mage, each with its reason: casting, no control, low health and low mana; under them a card in eight of the painted frames" width="640">

**The fight cards**, a row each under *Pick your cards*: a card lights up only when an action you picked is
needed, one click casts it, and its tooltip says why it lit up.
- **Interrupts, dispels, defensives and heals.** An action that waits for low health, mana, rage or energy
  shows its limit in a small box before its switch: click it to set that action's own. An
  interrupt card stays dark for a creature your interrupt did nothing to twice in that fight.
- **Your own buffs**: Inner Fire, Touch of Weakness, Lightning or Water Shield, your armor, Demon Skin or Armor, Shadowguard and
  a warrior's Battle Shout. A card lights once that buff is gone, clicked off or used up. On WoW Forever
  and retail its icon stands dim in its place while the buff is on, so you can see it go.
- **Your race's abilities**, where your client has them: Stoneform for a poison or disease on you, Escape Artist
  when you are slowed or rooted, Will to Survive when you are stunned (on Mists, any loss of control), Gift
  of the Naaru when your health is low, a Skyborne's Read Leyline when your mana is below half (*Read
  Leyline: mana below* sets the share).
- *Warn me while my Aspect of the Pack is on*, for a hunter: one click switches you to Aspect
  of the Hawk, or the aspect you picked in My own buffs.
- With no card on yet, *Start with these* turns on a few that suit your class, and *Take these back* turns them off again.
- Each row says when its card lights. Those still to be learned, then those your client can never light, stand last, in grey. Point at a row to see how often its
  card lit up since you logged in, or why it did not.
- The switch beside *Pick your cards* turns them all off and keeps your picks. The fight buttons have their own switches.
- A new player has one row, under you, over you or at your left or right (under *More*). *Move on screen* puts it
  anywhere, and a card you drag where you like stays there. Drag a card and its whole group comes; drag the
  grip by its name and just that card does. Drop it on another group to join it. Draw a box round several, or Ctrl-click them,
  to move, size or group them together. *One row* puts them all back in one line, *Tidy up* evens out the gaps. Cards stand in groups: a row, lines, a column, or one by itself, each as big as you want, and
  a card keeps its place for the whole fight. Your cure, breaking free and Mend Pet are cards among them. The most urgent stands first until you put them in an order: drag a card on the small screen, or click it and use the two arrows. *Try it*
  plays through what a fight brings, right where the cards stand. A lit card is the spell's icon in a gold edge, with one short word that says why.
  *Frame* has eighteen painted frames instead of the gold edge, and *Size* makes them bigger or smaller.
- Beside the small screen are the size, the frame, the word, the click and the sound of all cards. With more than one group, click one to set it by itself. *More* has the usual places, the gap,
  *Cards per line*, *One row* and *Tidy up* for whoever would rather not drag.
- *Click casts* off: the cards only remind you, and every click goes to what is behind them.
- A card stays dark wherever the game hides what it would need to read.

**The fight buttons**, among your fight cards
- **Cure:** a card that appears while somebody needs your cure. A class with two cures gets
  a button for each (*A button for each cure*). With that off there is one button, and Shift casts the second.
  A bound key can use mouseover where the game supports it.
- *A button for each person in my party*, on Classic Era, Burning Crusade and Mists: a small button with
  their name beside the cure button for each one who needs it. In a raid, and on your own, there are none.
- **On WoW Forever and retail** the game hides who needs a cure, so without a key the button takes two
  clicks: the first wakes it, a second one right after casts. A key casts at once. Target the person first;
  with no friend targeted, it cures you.
- **Will of the Forsaken**, **Mend Pet**, and on Classic Era and Burning Crusade a mage's **Fire Ward or
  Frost Ward** when fire or frost hits you.
- Each takes a key or a controller button in **Options > Keybindings > Manners: Combat**.

**The prompt's own key in a fight**, behind *The buff prompt in a fight*
- *In a fight, my key casts* set to a spell (Nothing by default) makes the key cast that spell for the whole
  fight instead of buffing: a shield on yourself, a heal on your target, anything you can cast. *Who it
  lands on* is beside it, and the key with Shift or Ctrl has a spell of its own. A click on the prompt
  still buffs, and the choices are kept for each class.
- *In a fight where the prompt holds nothing, its key casts my cure*: for a fight that starts with nobody
  to buff. It stands aside while a spell is picked above.
- An action bar button with the Manners macro works for either choice. Turn the page or change form
  and the shortcut follows the macro, even if it was on a hidden page when the fight began. A vehicle
  keeps its own keys. A separate key bound directly to the prompt still works.

### Prompt look
A big sample stays at the top while you change things, with the moments it can show (*Buffed me*, *My group*, *A
passer-by*, *Others waiting*), *Show a sample* and *Move*. It follows your size, icon and key. Under it the *Key*,
then every look, and folded under *The finer points*: *The colours*, *Text*, *Words on the prompt*, *Icon*,
*On your screen*, *Size*, *Alerts* (flash, sound), *Waiting list* and *Tooltip*. Each says how it stands.

- *Look* shows every look at once, *For my class* first: point at a card to try it on the sample, click
  to keep it. *Use my class's look on each character* and what holds for every look sit over the cards.
- *Font* lists every font your game has, and on English, German, French, Spanish, Italian and Portuguese
  clients four that come with Manners: Cinzel, Alegreya, MedievalSharp and IM Fell English.

### Profiles
Every profile is a card that says who is on it. Click one, then *Use*, *Copy into the profile in use* or *Delete* it.
Automatic profile switches wait while you edit a colour or move the prompt. A settings string includes your
*Services* choices. Pasting keeps your active thank-you lines and the wording and channel of a buff request,
including during *Ask now*. Changing profiles ends that one-minute request.

### Diagnostics
*Help* says in one line whether Manners is working, with a lit candle while it is. Under it stand the five things the
prompt needs, with a button that mends the one that is missing (Home has the same), *Mark this moment*,
*Report a bug*, the errors, and *Run a full check-up* under *The report*. *Tools* has the links to Discord, CurseForge and
GitHub to copy.

### My own buffs
A list of your own buffs, the ones you are reminded of first, then food, flasks and scrolls, spells or
items of your own, when the reminders appear and where: cities and inns, dungeons, battlegrounds
(Manners: My Buffs).

### Services
Water, food, portals, stones and the other courtesies you give on request
(Manners: Services), each a row with its own switch, all off until you turn them on; a row opens on who may ask and where. The same list
is on *Extras*, under *What you offer*. *Answer people who ask me in chat* is
the one they wait for. A mage's Slow Fall and a priest's Levitate are there on Mists and retail.

When a trade opens, Manners checks who asked and what they want before putting items in the window.
If the window is full, the request stays open. You always decide whether to accept the trade.

### Pets
For a hunter: Call Pet, Feed Pet, Mend Pet and small moments with your pet (Manners: Pets), and what
*My companion* has.

### My companion
The same page for every other class, on WoW Forever, Mists and retail: moments with the companion pet
that follows you (off), on the prompt, or by themselves as an /emote.

### Achievements
Quiet achievements for good manners (Manners: Achievements, off until you turn it on): a candle for each
of the twelve ranks, what comes next, this week's three and the last ones earned (these two are on *Extras* too), a card for each achievement with a star to pin it, a journal of what you
reached, and your statistics.
- **Telling you:** nothing by default. Under *When you reach a goal* pick a painted banner or one
  line in chat, and a sound if you want one. They wait until a fight ends.
- *Show pinned goals on screen* (off): a small list of up to three goals with how far each is. The
  spyglass on a card pins it and turns the list on. It is gone in a fight.
- **This week:** three small goals, new every Monday. All three done keeps the week, and eight weeks
  of a season earn its seal. A week missed costs nothing; *Weekly goals* hides them.
- **All characters:** with more than one, the switch at the top shows each one's rank and points, and
  the cards say who got further.
- **Hidden moments** have a hint that gets clearer after two weeks of play. *Keep hidden moments
  secret* leaves them as they are.

## Commands

```
/manners                    the options
/manners on | off           switch it on or off
/manners snooze [min|off]   hide the prompt for a while
/manners test | move        preview the prompt, or drag it
/manners macro              the macro for your action bar
/manners ledger             the favour ledger
/manners spell [add|remove] your own spells and items
/manners never | allow      the never-offer list
/manners restore [on|off]   hand your target back after a buff, or not
/manners verbose [on|off]   chat lines about who buffed you
/manners quiet [on|off]     hide every message of Manners' in your chat window
/manners export | import    share your settings
/manners debug | errors     what Manners sees, and what broke
/manners bug | mark         report a bug, or mark this moment for one
/manners selftest           check Manners against your game
/manners help               every command
```

`/mnr` works in place of `/manners`.

## Languages

<img src=".github/media/manners-languages.png" alt="The prompt in German, Spanish, French, Italian, Korean, Brazilian Portuguese, Simplified Chinese and Traditional Chinese" width="640">

English, German, Spanish, French, Italian, Korean, Brazilian Portuguese,
Simplified and Traditional Chinese.

## The five clients

| Client | Version |
|---|---|
| WoW Forever | 1.60.1 |
| Classic Era, Season of Discovery included | 1.15.9 |
| Burning Crusade Classic (Anniversary) | 2.5.6 |
| Mists of Pandaria Classic | 5.5.4 |
| Retail (Midnight) | 12.1.7 |

One download holds all five, and each offers what its own game gives.

## Within the game's rules

- **Every cast is your press.** The game casts for a key press or a click only;
  Manners decides who and parks it on a secure button.
- **A fight locks the button**: it works through the people who still needed a
  buff when the fight began, and looks for new ones when the fight ends.
- **Targeting is by name**, then your target comes back. `/target` matches the
  start of a name, so offering Mort could find Mortimer beside him; where the
  game does not say who received the spell, the favour is counted as repaid
  on the strength of the `/target` line alone.
- **Line of sight** is not something the game tells addons, so somebody behind a
  wall can still come up.
- **Friendly nameplates** are how Manners sees most passers-by. If the
  game's *Always Show Nameplates* is off, they show only in a fight. Turn it on in the
  game's own options, or with *Always show nameplates* on *Home* while passers-by are offered.

## Troubleshooting

Press your key on the empty prompt, or read the first line of *Diagnostics*:
both say what holds it back. `/manners debug` says what Manners sees.
To report a bug press **Report a bug** (`/manners bug`): it gives you a link to a GitHub
form that is already filled in and a report to paste, with every player's name left out. Questions:
[Discord](https://discord.gg/JHc8YSDvur).

## For developers

Start with [CONTRIBUTING](.github/CONTRIBUTING.md), a page long, for a bug, a translation or a
change. [CLAUDE.md](CLAUDE.md) and [.claude/docs/](.claude/docs/) hold the design;
[tests/README.md](tests/README.md) and [tools/README.md](tools/README.md)
explain the suites and the tools.

```
python tools/lint.py                every file compiles, the tocs are current
python tools/check.py --release     everything a release is checked against
python tools/release.py X.Y.Z       release (--dry-run prints every step)
```

`.pkgmeta` declares all 14 libraries as build-time externals.

## Licence

MIT, see `LICENSE`. Bundled libraries keep their own terms, see
`THIRD-PARTY-NOTICES.md`.
