# Manners: design system for the options window

A living guide written by an AI. Change it whenever it gets in the way.

The options window only (`Options/Window/`). The prompt and its looks have their own art
direction (painted, `art/looks/`), the move screen its own table (`Prompt/MoveStyle.lua`).
Sizes are units of the window. People, times and figures are examples.

**Built:** all of it. Where the build settled something the drawing left open, the page's own
paragraph says so (*As built*). Looked at in the renderer (`tools/render_options.py`) only: what
waits for a look in the client is in `STATUS.md`.

## The direction
**The guest hall by candlelight.** It is a hall kept ready for company, where one candle lights another and a kindness passed on costs nothing: that is the addon's own mark.
It looks like wine-red cloth with a stitched hem hanging over dark timber, lit by one warm flame, with your own character standing before it and the game's real icons as the only pictures.
It forbids navy and steel, metal inside the window, a second accent, gold on what is merely switched on, boxes round rows, painted scenes, and the display letter on any setting.

Four rules decide everything else. If a thing follows from none of them, leave it out.
1. **Cloth means "here", "chosen" or "yours".** The head of the page, the banner, the open page's ribbon, a card that is chosen or on, and the small ribbon before a setting you changed: the banner in small. And your character stands before it wherever it is shown (Home, the small screen of Fight). Nothing else is red.
2. **Stitches are only ever on cloth.** Headings have a plain hairline.
3. **Gold means "act" or "look here":** one gold thing a page (a button, or on Home the lit prompt itself once it has a key), links, what is owed. A switch that is on is a dull amber. **A lit flame means a kindness:** the mark, the candles of your rank. It marks nothing else; it is no bullet and no sign of a changed setting.
4. **An off part shows what it would do,** in one line with a picture. Never a page of greyed rows.

Five more, for every page:
- **One question, one control.** What a switch sets is not set again by a dropdown beside it. The same question looks the same wherever it is asked.
- **One change, one ribbon, and the count is what you can count.** `Show the 7 changed` means seven ribbons on this page.
- **A picture never lies.** It shows the state the switches beside it say, at every size of the window.
- **One card, one moment.** What is said when you are buffed and what is said when you buff are two questions, never one card.
- **A page is for the few things most people touch.** The rest is folded to a row that says in one line how it stands.

## Read at a glance (31 December 2026: where this and a line under it differ, this wins)
The owner tried the window in the game: letters thin, icons far too big, sections hard to tell apart, the links under a title no tabs and no links, the candles useless.
- **Letters:** all of it in the client's own plain face (`W.FontPath`). IM Fell is for the page's title and the name on the banner, nothing else. Section 16 in warm gold #ffdc9d, label 14 in #fbf3e5, second line and notes 12 in #beae9e, clearly quieter.
- **A section is a panel** (`WindowFlow.lua`, `LayBox`): ground (0.200, 0.145, 0.160), one line round it, and a bar of the cloth's red with the name at the left and its switch, count or link at the right. Rows stand 16 in (`UI.PANEL_PAD`), the ribbons in that gutter. A shut fold is a panel without its bar, open it has one. Picture cards without a name, a page's Right now line and what the window adds have no panel.
- **Rows** 36 to 40, in the tall window 38 to 48 (with an icon and two lines 42 to 46, and 44 to 58). Two panels side by side end on one line. A choice under a switch steps in 22 and hangs on a thin gold line. A dropdown or a slider stands at the right end of its label on the same line: the words take up to three lines, the field gives way to a long word.
- **Icons:** setting rows 26, plain ones 22, lists on Home, Extras and Achievements 28 to 30, tiles of Fight 28 to 30, rail 30 at a pitch of 42 to 50. A card that is a picture keeps its own.
- **All of it, where it fits** (`UI.PaintPage`, `Measured`): a page whose parts all stand in the window with its folds shut shows them whole, panels under each other and side by side, with no tabs. Measured as the page is opened, at another size and in the other view, never in between. What is left over opens its folds.
- **Tabs, not links** (`FindTabs`, `WindowChrome.lua`): a page that does not fit, of two parts or more, has a tab for each on the lower edge of the head, one part shown at a time, the chosen one in the page's dark running down over the hem with a gold line on top. No `All`. `with` keeps a section in the tab before it, a page's folds are one tab, `whole` is for a page short enough without (Extras, Services). Remembered for the session; what is searched for or led to chooses its tab; the changed settings alone have none.
- **No row of candles** anywhere. Home says the nearest goal in one slim row; Achievements has a thin mark a rank.
- **Right now** on Myself is a quiet block, a line for each thing, names in one column.

## Measures
A window nobody has dragged opens at 1240 x 980, or 86 % of a smaller screen, never under 1100 x 720 (`UI.USUAL`).
Two sets. **Tall** from 860 units of height and 1200 of width, else **short**. No values in between: only rows and cards stretch.
| | Short (1100 x 720) | Tall (the owner's 1291 x 1161) |
|---|---|---|
| Rail | 208 | 214 |
| Head: a page / with tabs / Home | 100 / 124 / 262 | 112 / 138 / 379 (new player 343) |
| Foot | 42 | 45 |
| Page inset left, right | 24, 26 | 30, 32 |
| Title, its top | 36, at 17 | 41, at 21 |
| Line under it | 14 | 14 |
| Section heading, height of its bar | 16, 32 | 16, 34 |
| Label / field, value / second line | 14 / 12 / 12 | 14 / 12 / 12 |
| Row: plain, with icon, with a face | 36 to 40, 42 to 46, 42 | 38 to 48, 44 to 58, 46 |
| Icons: rail, list, fight cards | 30, 26 to 28, 28 | 30, 26 to 30, 30 |
| Faces in a list | 30 | 34 |
| Rail pitch | 42 to 50 | 42 to 50 |

**Spaces:** 4, 8, 12, 16, 24, 32, 40. Between columns 40 (28 short). Above a heading 28 to 41, under it 0. Between cards 12 to 14. Text, headings, lines, cards and buttons share the page's left edge; controls end on the column's right edge. Only the ribbon of a changed setting stands outside, 15 to the left, in its own gutter.
**Columns:** two equal halves (Home 60 to 40). Both halves share the rows: row n left and right are the same height. An empty cell stays empty.
**Wide:** the page stops at 1160 units and stays at the left; the cloth and the hem go on to the edge. Never a third column but the fight cards (three from 780, else two).

### How the page fills any window
In this order, and no other: 1 rows and cards take their least height; is there more, the page scrolls. 2 Room left: rows grow to their most, then cards (People 279, Words 248, Extras 227, the first questions 202). 3 Then headings get up to 41 over them. 4 What is still left stays at the foot: at most 85 in the owner's window. A page that would leave more has parts that are too thin: put two off parts side by side, or give the picture more room, before leaving it empty.
The rail does the same: pitch = room / 7, between 48 and 81, counted once for the longest nested list, so it never jumps between pages. Below 48 the live words go, then it scrolls.
The window never changes its own size. A row cut by the foot is wanted: it says "there is more". The scroll bar is 5 wide, #8a6b55, 9 from the right edge, only when needed.

## Colours
| Name (`T`) | Value | For |
|---|---|---|
| page | #2b1e21 falling to #1a1214 at 62%, #1b1315 | ground |
| rail | #20151a to #120c0e | |
| foot | #191113 to #120c0e | |
| cloth | in the texture, about #681f36 to #4b1a28 | see rule 1 |
| ink / inkSoft / hint | #f4eadb / #e4d8ca / #d5c7b9 | labels / values / explanations: at least 13.5, 11.4, 9.7 to 1 on the lightest ground |
| onCloth, onClothSoft | #fff5e4, #f0ddcd | at least 5.7 to 1 on the brightest cloth |
| gold | #ecbd78 | rule 3 (called `gold` in the code, so nobody takes it for the flame) |
| ribbon | in the texture, about #ce5c76 | a changed setting, 4.1 to 1 on the ground |
| amber | #a0682f to #be8648 | switch on, slider, progress |
| rule | #eccdaa at 11.5% | between rows |
| headRule | #ecbd78 from 42% to 13% | beside a heading |
| danger | #e8836f, always with an icon and words | delete, errors |

Names of people wear their class colour, lifted toward white until it has 4.5 to 1 (a death knight has 3.1 and a shaman 3.8 as they come: `W.ClassInk(class, ground)`, one function, tested). On cloth it is measured against the cloth, #7e3649, so an orange or a purple comes out paler there. Emote and whisper samples keep the chat's own colours.

## Type
IM Fell English (in the addon) for the page title, `Manners`, section headings, card names (20) and the letter on the key's cap (27). Alegreya for all else. Cinzel leaves the window (looks keep it). Korean and Chinese: the client's own font at the same sizes, as `T.display` does today.
Both fonts have every letter of our nine translations but those three (checked against their tables for the accents of de, fr, es, it, pt). No capitals, no bold, no letter-spacing. Every text has a 1-unit black shadow. Nothing is under 15.5: a second line is 16. A label may take two lines, an explanation three; nothing is cut in the page.

## Textures: `Textures/Menu/`, from `tools/make_menu_textures.py`
`tools/make_menu_textures.py` makes them, saved through `tools/tga.py`: 27 files beside the three discs, 2 MB before packing, the same bytes each time. Two texels a unit unless said. White ones are tinted with `SetVertexColor`. `Options/Window/WidgetsPlates.lua` lays them (`W.Slice`, `W.Plate`, `W.Lifted`, `W.Glyph`, `W.Stitches`).
| File | Size | What it is, how it is laid |
|---|---|---|
| Cloth | 1024x256 | Hanging folds and a weave, colour in the file, repeats sideways. Head: 1024 units wide, as tall as the head |
| Damask | 128 | A small flame in an ogee, repeats: 64 units, white at 5.5%, over the cloth |
| Grain | 256 | Neutral, repeats: page and rail, at 50% |
| Glow | 128 | A round light. On cloth: tint #ff8a4a, `ADD`; candles and a lit card: #ffb052 |
| Fall | 8x64 | From full to none downward: the shadow under the hem (27 high, black 62%), the dark at the cloth's foot |
| Shadow | 64 | Soft square, nine-slice: chosen card, popovers, prompt sample |
| Edge | 64 | The outer line, nine-slice, corners 16 units: 4 thick in all (dark, dull warm, dark), corners hollowed |
| CornerTL TR BL BR | 32 | Masks: what a hollowed corner leaves of page, rail, cloth and foot |
| Button, Gold, Field, Panel, Pill | 64 | Plates, radius 6 units, nine-slice corners 7. Panel is a picture card not chosen, Pill one of a few that is chosen |
| Fill, Line, Focus | 64 | White, in the plates' shape: a wash, the line round a field under the pointer or in use, the gamepad's line |
| Stitch, StitchUp | 32x8, 8x32 | 9 on, 7 off, round ends; repeat. At 72% |
| BannerMask, BannerStitch | 256x64 | The banner's swallow tail, its foot 32 units high, and its stitches |
| RibbonMask | 64 | The notched right end of the open page's ribbon |
| Switch, Knob | 128x64, 32 | On at the left half, off at the right; 32 x 18 units; knob 13 |
| Flame | 32x64 | The candles, 11 x 22 the newest, 7 x 15 the others |
| Figure | 128x256 | Somebody from behind, dark with a warm line: on Fight until the client has drawn the character |
| Ribbon | 32x64 | A changed setting, 9 x 18: a swallow tail and one line of stitches |
| Glyphs | 256x32 | Eight small signs: caret, caret to the right, arrow, tick, cross, lens, grip, arrow down |
| Mark | 128 | The logo in a round, cut from `art/icon/manners-icon.jpg`, its blue made wine: the one picture here that is painted |

A nine-slice is nine textures. A candle is three plain rectangles, its foot and `Flame`.
The window's corners are cut by masks with `CLAMPTOWHITE` (`UI.CutCorner`), never seen in the client yet. If they fail there: leave the corners square and the edge straight; nothing else depends on it.

## Always there
**Banner** (rail less 14 each side, 168 high, short 134): cloth, light behind the mark, `Manners` under it, shadow.
**Search** under it, over the whole rail. `Ctrl F` stays; the results take the page, title `Find a setting`, their path as second line.
**Rail:** the sections of `Layout.rail`, each with its icon, name and a live word from `Layout.states` (Home's from `PromptNow`: `Anna is waiting`, else nothing). The pages of the open section stand under it, the open one in gold. Then at the foot Profiles, Help, Simple view. A module off: icon grey, word `Off`. A page that warns: red dot on the icon, the reason in the tooltip.
**Head:** title, one line, both always at the same place. The title is the word that was clicked in the rail; a page under a section says both, `Buffing: People`, the section in onClothSoft. Top right: Snooze, `Manners is on`, close. That is the only switch on the cloth's right. **A module's own switch stands on what it switches:** in the heading of its part (`Pick your cards`), or, where the whole page is the module (Myself, Services, Achievements, My companion), right behind the title.
The head is lower on a page without tabs; the banner hangs below it.
**Tabs** where a page has several parts: see *Read at a glance*.
**Foot:** the button `Show the 7 changed` with the ribbon (one: `Show the changed one`; none: no button), then `Reset this page`. The button filters this page to its changed settings, each under its heading; pressed again, or Escape, the page is whole. At the top of that list the link `Everything I changed: 14` opens What I changed. Right: `What is new in 1.17.3` (`ns.WhatsNew[1]`), gold on Home until it was opened once, else in inkSoft; then the grip. In a fight, or while something is unlocked, the status strip's sentence and its button stand at the foot's top, over the page's own words, and the foot is as much deeper.
**What the count counts:** the settings of this page that differ, each once, at the control where the page shows it: rows, icon rows, switches in headings, cards. A row of cards that is one choice is one setting. A changed card has its ribbon in the gutter at its left, at the height of its name.
**The ribbon explains itself.** Pointer on a changed row: the row is washed, `Reset` in gold stands before the control, and a tooltip says `You changed this. It was on.` (the default read from the profile's defaults, in the control's own words). `Reset` puts this one setting back, without a question. Gamepad: the focus shows the same, a button resets. A folded row whose settings were changed has one ribbon and says so in its tooltip: `2 changed in here.`; the count of the page counts each. A module that is on or off is no change. On a page that scrolls the count is of the whole page.

## Parts and their states
Every part: rest, pointer (row washed with gold 11%, 0.1 s), pressed (1 down, 8% darker), chosen, off with a reason, off in a fight, changed (ribbon, see Foot), found (wash 24% fading in 0.6 s), gamepad (ivory line 2, 2 outside: never gold, never stitched).
- **Row:** label left, control right, line under it. A choice under a switch steps in 16. Why it cannot be used is a second line under the label in `hint`, at most five words (`Off while you are asked first.`), never between label and switch. A state may stand after the label (`none learned yet`).
- **Switch:** no `On` or `Off` beside it. Off under a reason (another setting): drawn OFF, at 50%, whatever is saved; the saved value comes back with the reason gone. Greyed for a fight, or for a spell not learned, it is drawn as it is set.
- **Field, dropdown:** 28 high, 178 wide, caret in gold; short ones 125 or 160. A font, a frame, a sound shows its picture in the field. Open list: `Panel` plate, `Shadow`, rows of 28, chosen one with a small tick (`Glyphs`) before it, scrolls after 12.
- **Slider:** rail 4 high and 107 long, knob 15, box 55 beside it with its unit.
- **Tick-lists:** up to eight short names are pills on the row (raid groups: 27 x 25, dark amber with a thin line when on). More: a field with `4 chosen` or `All nine` that opens the list in columns.
- **Text box:** its label above, `Field` plate over the column. Accept appears at the first change.
- **Buttons:** 32 high, 39 the main one. One `Gold` a page. Danger: `Button` plate with words in danger and `Click again`.
- **Link:** words in gold, no line, lighter under the pointer.
- **Section heading:** name, hairline, then one thing at most: a count, a link, a dropdown, or the part's switch (which may have its count before it). Its settings are reset on their own rows.
- **Fold:** a row with an icon, its name, one line that says how it stands (`In a fight, and of my class`), and a caret. Open: its settings under it, over the whole width of the page, the row staying as their heading. The search and `/manners` words open it. Several folds stand together two by two under one heading (People: `The finer points`).
- **An off part:** half a page wide, 150 high, two beside each other: your portrait and what would be said (or two icons and an arrow), under it a sentence, and any button that works all the same. Its switch is in the heading. A single one takes the whole width: picture in the left half, sentence and button in the right.
- **Picture card with a switch** (who gets your buff, on People and in the first questions; Extras): picture above, name, a line, switch. On: cloth and stitches, as a chosen card. Off: `Panel`, picture grey. The switch is what says that several may be on.
- **Picture card to choose** (looks; out loud or whispered; what you say in the first questions): no switch, one of the row; `Panel`; the chosen one is cloth, stitched 6 in from its edge, with shadow. Pointer: `Panel` 8% lighter.
- **Speech card:** the words are the picture. Bubble 80 high over the whole card, 21 to 22 letters, in the chat's own colour; under it the faces of those who get it: several for what is said aloud, one for a whisper. Never your own face.
- **The prompt on Home:** the bar in the look worn, 464 x 95 (short 392 x 80). **No key:** the bar rests (thin dull line, no glow) and at its right end stands the page's gold button, `Set a key`. **With a key:** a gold line 2 thick, `Glow` behind it 80 out at 60%, and the key as a quiet cap (`Field` plate, the letter in the display type); pointer on the bar: the glow to 85%; a click on the cap sets another key. **First questions:** the bar rests, with a plain `Press it`. One picture card, one bar, one gold thing in each state.
- **List with faces:** the portrait 52 in a ring, name in class colour, second line.
- **List with icons:** 38 to 46 icon, name, second line, control.
- **Notes:** only two kinds. An explanation, `hint`, at most 65 letters a line. A warning: the game's own warning icon, `ink`, one button. No boxed notes.
- **Empty:** one candle not lit, 60 high, and one sentence that says what will come here and how. The same for all: ledger, goals, never list, search, errors (there: `No errors. All is well.` and the candle is lit).
- **Popover, tooltip, question:** `Panel` plate, `Shadow`, title in ink, no display letter. Yes and no: Gold for the safe one unless the other is what was asked.
- **Order lists, number boxes, colours, the report, the ruler, the buff table:** keep their working; new plates, lines and type only.

## Motion
Switch and ribbon 0.15 s, page change: the new page's rows from clear in 0.12 s, no travel. A favour returned while Home is open: its icon takes its colour in 0.3 s and the character bows. The newest candle breathes (4 s, its glow 45 to 62%). Nothing else moves by itself. As built (`WidgetsPlates.lua`: `W.FadeIn`, `W.Breathe`, `W.Calm`): the client's own animations, no frame of Lua; the bow and the slide of a switch count as travel.
The bow also comes once a session, when Home opens. *Animations*, *Calm (less movement)* (`prompt.effects`, which the move screen follows too) stops the bow, the breath and all travel.

## Home
Section by section; every fact exists in the code today.
| Part | From | With nothing to say |
|---|---|---|
| `Good evening, Mort.` | `date("%H")`: 5 to 12 morning, 12 to 18 afternoon, else evening; `ns.plain(UnitName("player"))` | no name: `Good evening.` |
| Line under it | `Page.PressLine()`; for a favour owed two new sentences: no key `%s was kind to you. Set a key, and one press returns the favour.`, with a key `%s was kind to you. Press %s to return the favour.` | `PromptNow().reason`, and it is calm: `Nobody near you needs a buff from you right now.` |
| The prompt | `Page.PromptNow()`, drawn by `ns.WindowStage.Lay` in the look worn, 464 wide; lit only once it has a key. It can be pressed: out of a fight a secure button with the prompt's own macro lies over the bar, but not over `Set a key` or the key's cap; `PLAYER_REGEN_DISABLED` hides it and clears its points before the lockdown, so the window stays free to move. Prove it in the client; until then a press makes the real prompt flash on the screen | your look with your own buff at 45%, no glow; its hint beside it |
| The key | `ns.Setup.Key()`. `Set a key` waits for a key; under it a small popover: `Put Manners on an action bar`, `Open key bindings`. It is the only place on Home that speaks of the key | |
| `Then`, two people | `ns.Prompt.state.pickedFrom` from the second on, without those in `entry.covers`; names through `ns.plain`; portrait only while a unit is there, else class icon | the whole block goes |
| Buttons | `general.previewStart`; `general.moveToggle`; `who.heldRetry` when there is one: all quiet | PromptNow's own button (`on`, `resume`, `lock`, `fix`) is gold and comes first; the bar is then not lit |
| Character | `PlayerModel`, `SetUnit("player")`; see below | `SetPortraitTexture` in a ring, 170 |
| Kindness, lately | `Ledger.RecentForModules(5)` (short: 3); the person's face (below); `Ledger.Ago`; icon of `spell`, arrow, icon of `gave`; `state` owed (`Waiting`), returned, letgo, back | the empty candle: `The next person who buffs you is written here.` |
| Its totals | `Ledger.Summary().totals`: received, returned, group, strangers, in one quiet sentence (short: none, the ledger has them). A figure of 0 is left out | goes |
| What is on | four switches people use most: My own buffs, Thank-yous (`click.thankEmote`, with the emote's name), Fight cards, Services. The other modules have theirs on Extras (link `All extras`). `Layout.states` for the words. A change that waits says `Reload UI` in its row | a module missing on this client gives its place to the next of `Layout.modules` |
| Rank | while `ns.ModuleActive("achievements")` and `A.Ready()`: `A.Standing(st)` for name and candles, `A.NextUp(st, 1)` with `A.Value`: over the whole width under both columns: the twelve candles, then the two nearest goals, `NextUp(st, 2)` (short: the candles alone in the first view, no figure cut off) | module off: the first step of `KIND.nextsteps` not done, as one card with its button; all done: goes |
| Chat and minimap | the `general.minimap` section, as the fifth row on the right: a fold, `My messages are hidden`. `restoreTarget`, the whole `general.key` section and `general.keyReminder` move to The prompt, heading `Key` | never empty |
| Release notes and support | the foot's right end; `general.support` moves to Help | |

**What leads.** First the character and the gold button in Anna's prompt (with a key: the lit prompt), second Kindness, lately, third the candles. The right column is quiet and short: it says what is on, it is no settings page.
**A face, wherever one is known:** `SetPortraitTexture` while a unit is there; else the game's own portrait for their race and sex (`TemporaryPortrait-*`, in use in `WidgetsPictures.lua`); else the class icon, round. The ledger does not keep race and sex today: write both beside `class` when an entry is made (`GetPlayerInfoByGUID`, or `UnitRace` and `UnitSex`). Old entries have the class icon. The same function for Home, `Then`, the ledger and the never list.
The row of thank-yous turns `prompt.thankEmote` on and off and nothing else, the same switch as the card on Words. Read the ledger when Home opens and when it changes, never each frame.
**The character.** 330 wide, from the hem up, standing right, looking a little to the left (`SetRotation`), cut by the head (`SetClipsChildren`). Camera by race and sex: one small table, filled by looking in the client; all others start from `SetPortraitZoom(0.35)`. Draw its level under the hem and over the cloth; a dark foot under it.
Bow and wave: animation numbers are to be read from the game's AnimationData table (wago.tools, build named beside them), each behind `HasAnimation`. No bow: it stands. Shapeshift, mount, vehicle: `SetUnit` again on `UNIT_MODEL_CHANGED`; nothing loaded after 1 s: the portrait. Hidden with the window, `ClearModel` when closed.
**A new player** (`ns.QuickSetup.Asking()`): `Welcome, Mort.`, the prompt as practice (a drawing; pressing it lets Anna answer `Thank you, Mort!` and the character bows), then the three questions, all in one view, each with its place in gold at the left of its heading: `First: who gets your buff?` with the very cards and switches of People (all on for a new profile; the picture shows one turned off), `Then: what do you say?` with three of `Quick.VoiceList()`, each line saying its moment (`/thank, when somebody buffs you.`, `Said aloud, as you buff them back.`; the others on Words), and `Last: which key returns the favour?`. The old-style 1 of our type reads as a letter, so words count here. The key's slot is a card's width and 110 high, its sentence beside it, then `Skip` and `Start using Manners` (the one gold button) on the same row. `Start using Manners` is `general.firstDone`, `Skip` is `general.firstSkip`.
**Until it is done the window holds its breath:** the rail at 42% without live words (it still works), no Snooze, no foot, no figure, no ledger, no goal. The search stays.
FirstSetup.lua's own window goes on opening for somebody with no settings at all, in the same plates and cards; it writes the same fields.
**A class with nothing for others:** the line is `Quick.OwnOnlySummary()`, `Then` goes, the prompt shows your own buffs. **Simple view:** hero, Kindness, What is on.

## The other pages
**People:** `Who gets your buff`: three cards, `who.owed`, `who.group`, `who.strangers`, each with its switch, and no dropdown. `general.quickWho` leaves the page: it asked the same thing. Its fourth choice (kept topped up) is `when.whenBuffed`, on Buffs I give; a search for its name leads to the cards, the slash words that pick one go on working. The rail's live word is read off the three switches: `All near me`, `My group`, `Only who buffs me`, `Nobody`. Under the cards `who.asked` and `advanced.skipSeconds`; then My party and raid (with Group buffs) beside Passers-by. These stay open. Under `The finer points` four folds two by two: Players to skip, Never buff these people, Returning favours, Who comes first, each saying how it stands. So the page fits the owner's window and has no jump links. The `Right now` line goes: Home says it. As built: *Skip passers-by above my level* and *Only in cities and inns* are among the Players to skip; what is in the bags stands after `Use group buffs`; `who.groupBuffsFix` is the fallback dialog's alone.
**Buffs I give:** the buffs as a list with icons, each with its switch; its own choices under it only while it is open. Order list beside Top-ups. **When I hold back:** Places beside While I'm busy; Low on mana under them. As built: the three places are picture cards with a switch (the place, an arrow, your buff crossed out), two short lists having left the page half empty; under them While I'm busy, a list with icons over both halves. A buff's second line says who is offered it; a class with one buff has it as a card over the page's width.
**Myself:** module switch in the head; reminders as a list with icons, on ones first. Supplies as a second list. As built: their switch is in the heading, *on ones first* is settled as the page opens, so that no row jumps.
**The prompt:** the prompt at full size on the cloth, Home's head height, `Show a sample` and `Move` (gold) under it; then `Key` (the key, the action bar, the bindings, the reminder); looks as cards, the chosen one on cloth. The colours' legend stands under Colour. As built (`WidgetsStage.lua`): the head does not scroll, so every change is seen as it is made; the line under the name says which look it is, worn or tried on, and what it is; beside the sample stands who waits behind it, and a note where there is one; the four moments are at the buttons' right. The links are inside Home's height. Key and Look stand open; the nine other parts are folds under *The finer points*, each saying how it stands. The looks' pictures lie on the window's own warm dark (`make_look_previews.py`), not on slate.
**Words:** the page is its two moments, side by side, each with its cards and under them its own rows.
*When somebody buffs you:* two cards with a switch, both may be on: `An emote` (`click.thankEmote`; the bubble is the sentence of the emote in use) and `A whisper` (`click.thankWhisper`, for people you can't buff back). Under them the thanks' settings.
*When you buff somebody:* its switch in the heading (`click.enabled`), two cards to choose from: `Out loud` and `Whispered`. Together they are the one control of `click.channel`: the whisper card is `WHISPER`, the other holds a small field for the rest (Say, Emote, Party, Raid, Yell). The words in the bubbles come from the line set chosen, never invented. Under them the line's settings; `Line set` first; `My own words` is a fold over the whole width. Switch off: the cards stay, grey, the rows go and one sentence stands there.
`general.quickVoice` leaves the page: it wrote both moments at once, so nobody could tell which control wins. Its choices are all here as what they set; a search for them leads to the card, the slash words and the first questions go on using `Quick.VoiceList()`. In character is a `Line set`. A class with nothing to give has only the first moment, over two halves. The rail's word: `Emote and a line`, `Only an emote`, `Only a line`, `A whisper`, `Silent`.
Then `Asking for a buff` over the whole width: off, your portrait and what would be said, and `Ask now`. It is the one place on this page with your face.
**Fight:** one page, not three. The small screen (width 58%, the real screen's shape as `SizeMap` gives it) with the real cards at `Groups.placed`, your character from behind: the live `PlayerModel`, `SetRotation` half a turn, full light (`SetLight`, from the front left), before the hall's cloth in shade, on a timber floor with one warm light behind it. **The pictures show a dark figure in its place,** because there is no clean capture from behind; the same is right in the client while the model loads or is missing (`SetLight` with no light). The words of the cards are drawn at every window size, not under 13, on the side `Groups.lua` gives them (beside cards that stand, under those that lie); a group slides in from the edge until its words fit, as on the real screen. `Show the word` off: they go at once. The chosen group in the move screen's own white line, round cards and words. Beside it that group's size, frame, word, click and sound, with none chosen all cards'. `Move on screen` is the gold one. `Try it` lights cards here too. As built (`FightStage.lua`): two thirds of the width in the tall window; cards up to 1.45 times their share, less where groups would touch; no light is set on the model; while the client has not drawn it, `Figure`, a plain dark shape. While no card is on, the offer stands on the picture and holds the one gold button.
Then `Pick your cards`, with the switch of the cards (`combatActionOn`, their picks kept) and the count in its heading; the module's own, which asks for a reload, is on Home and here while it is off: the cards by when they light, in three columns, icon 48, the word of `CardWords.lua` untouched; not learned yet: last, grey, its switch stays. Then Fight buttons and The buff prompt in a fight. `More` as today, on the new plate.
**Extras:** three cards (227 high, faces 75, icons 57), then what is alive: this week's goals beside the last three earned, then `What you offer`, the services as a list (each row opens its fold on the page; no second heading called Services). A module off has only its card. As built: each module brings its own part; a service's sign leads to its fold on Services.
**Achievements:** the twelve candles as large as the head allows, then what are tabs today as sections one under another, reached by the jump links. As built: candles on the page, not on the cloth; Next up beside This week, Lately earned under them; the board's cards are `Panel` plates with plain icons, no metal but on a hidden moment. **Services, Companion:** list with icons, folds as headings, a service's switch on its fold; over them one card over the whole width, picture left, words and switch right. **Profiles:** current profile in the head's line, Pick and Start afresh in pairs. As built (`WidgetsProfiles.lua`): every profile is a card, the picked one on cloth, your face on the one in use; *Switch automatically* is an off part with its switch in its heading. **Help:** the verdict in the head's line with a lit or unlit candle, then the five checks as rows. As built (`WidgetsDiag.lua`): the five beside Errors (none: the one lit candle of its kind), the two steps of a bug report beside The report, and under *More* what Manners sees, the news and the tools. The gold button is the one that mends what holds the prompt back, or else *Run a full check-up*.
**Find a setting, What I changed** (`WindowSearch.lua`): rows of 54 with the page's sign from the rail, as many as the window has room for (8 to 18); the head's line says the words and how much they found; a changed one has its ribbon; nothing found is the unlit candle. **The first setup** (`FirstSetup.lua`): a small window of the same cloth, plates and line; its question stands on the cloth, deeper on the first step and the last; what the character would say is written in the cards at the size of Words.

## Words
Labels shorter than the setting's (`Hide my messages in chat`, `Skip players of my class`, `Split the group with others of my class`, `Show the word` for `Word under card`) go in as `short` in Layout.lua, so the search, the tooltip and the chat keep the whole name. No name in the options table changes.

## Tests
Each with a mutation. Run by step, `--jobs 4` at most.
| What | How |
|---|---|
| Nothing lost | `layout.lua`: every control placed once. New: the list of paths before and after a step is the same, for all classes, in full and simple view |
| Fits | `render_options.py --check` for every page at 1100 x 720, 1291 x 1161, 1700 x 1000, in enUS, deDE, frFR, koKR: no word cut, no rows over each other, contrast 4.5 |
| One edge | new `window-hall.lua`: on every page title, headings, rows and cards have one left x; controls of a column one right x; title and line at the same y on all pages |
| Shared rows | row n of both halves has the same y and height |
| Fills | at each size what is empty under the last part is the rule's; the rail's pitch is the same on every page |
| One gold thing | gold buttons and the lit prompt together are 0 or 1, in each state of Home (nobody, off, snoozed, unlocked, no key, key, fight, new player) |
| Home's facts | `home-hall.lua`: ledger empty, 5 and 10,100 entries; module off; `pickedFrom` empty, with `covers`; secret names; no zero drawn |
| Character | mock `PlayerModel`: no `HasAnimation`, no model loaded, unit changed; falls back; cleared on close; no `OnUpdate` left |
| Modules | each switch works from Home, its page and Extras, and says the same in all three; waiting for Reload; greyed in a fight |
| One question, one control | on each page no two shown controls write the same path, without exception but the first questions |
| Pictures tell the truth | Fight: words shown = `combatActionWords` at 1100 and at 1291; a reasoned-off switch is drawn off; Words: the bubble is the emote or line set in use, one face for a whisper; each of the six channels shows on exactly one card |
| Changed, reset, search | ribbons shown on the page (folds open) = the number on the button, for each page and class; `Reset` on a row puts back that setting and no other; the tooltip names the default; Reset this page on each page, Extras too; search opens page, part and fold and washes the row |
| Gamepad and keys | `rest-hall.lua`: every control of every page reached with the directional pad; the line, a press, a slider, the way back; the buttons given back at the pull |
| Budget | opening Home: no scan of the ledger while it stays open and nothing changes (`perf-budget.lua`) |
| By eye | before the owner sees a step: the renderer's picture beside the drawing, and the squint test: Home character and greeting, gold button, list; Fight gold button, small screen, icons; Words chosen card, then the switches |

## What holds whatever the look
- Scene: a player mid-session at night, in a dim room, opens the window between pulls to change
  one thing and close it. Body text at 4.5:1, control boundaries and the focus line at 3:1.
- There is one window. Every setting that applies lives on its own page and is there once; the
  fallback dialog has them all too. A page shows useful settings or a state, never instructions
  to find them elsewhere. A page with nothing for a class is left out, or says why in one sentence.
- The search knows every control, those in shut folds, under a switch that is off and of a
  module that is off with them. A result opens the page and the fold and washes the row.
- Pictures are small worked examples made live of the game's own icons and portraits
  (`WidgetsPictures.lua`), by how the setting stands and for this character. No scenery.
- Prompt samples are non-secure frames of the look's own pieces. Nothing in the window casts,
  arms or moves the secure button in a fight, and no change of a module reloads by itself.
- The window takes no key but Ctrl F, and Escape while the results or the changed settings alone
  have the page; a key box takes keys only while it waits. With a gamepad on, and out of a fight,
  it borrows nine of its buttons (`WindowPad.lua`): the directional pad, the bottom, right and top
  face buttons and the shoulders. Every other one stays the game's.
- Measure the translated string, then set the height: nothing is fitted by shrinking an action's
  words. Only two things give way for room, the page's name (24 at least) and a live word in the
  rail (a shorter one, or none; its tip has it whole).
- At 1100 x 720 seven sections and the four pages of Extras leave a pitch of 48: the least with
  live words. Another section or page there costs them; `tests/scenarios/window-hall.lua` says so.
