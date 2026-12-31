# Manners -- translations and the options window's layout

How a player-facing string gets its eight translations, the addon's own words,
and the layout keys of the options window. Moved out of `CLAUDE.md`, word for
word; `CLAUDE.md` is the index, read first.

## Translations

Every player-facing string is `L["English text"]`, a literal (validate fails on
`L[variable]`). The key is the English; changing the English is a new key.
Validate fails on any locale missing a key or holding one the code no longer
asks for, so no new or changed string lands without all eight translations
(deDE esES frFR itIT koKR ptBR zhCN zhTW). No Russian, ever.

1. `python tools/locale_todo.py [--out DIR]`: `<code>.todo.json` per locale,
   each missing key mapped to `""`, and the counts.
2. Translate the values. Keep every `%s`, `{token}` and `|c...|r` as the English
   has them. Game terms -- spell, item, class, race and zone names, and the
   client's own UI words (nameplates, Key Bindings) -- use that client's
   official localized name (Wowhead in that language; GlobalStrings from
   Ketho/BlizzardInterfaceResources), never a free translation. Slash
   commands stay English.
3. `python tools/locale_add.py <code> <file.json> [...]` per locale: merges
   into `Locales/<code>.lua` without losing a line, checks with
   `tools/check_translation.py`, rebuilds with `tools/build_locale.py`.
4. `python tests/validate.py`.

The addon's own words, the same in every string: "passer-by" (never "nearby")
for somebody near you who is not in your group; "buff back" and *Buffing back*
for returning a favour; *Favour ledger* stays the ledger's name. A retired
string is removed from every locale by hand before `locale_add.py`, which
refuses to drop a line. A new line in `Ask.LINES` or `Ask.POOL` holds `{buff}` once and
`{name}` at most once, in every translation too, or the other side's Manners does not
understand it (`tests/scenarios/third-chat.lua`). A line that says the nameplates are off
is followed by `ns.PlatesHow(path)` (Speech.lua), a sentence of its own that names the
button and its page.

The options window's layout (`Options/Window/Layout.lua`, documented in its
header) gives every page a `blurb = L[...]` (one line, 120 characters at most,
drawn under the title by `PaintBlurb` in `WindowPage.lua`;
`tests/scenarios/menupass-blurb.lua` holds it) and has, since round 37: `buttons` (a run of buttons left to right),
`match` (two fields of one width), `offNotes` (path -> why a greyed row is
greyed, drawn by `W.OffNote`), `units` (path -> `{ kind, zero }`: the unit a slider's box shows and parses; `kind` is `seconds` (12 s, 5 min, 1 min 30 s), `minutes` (45 min, 2 h, 1 h 30 min), `percent`, `times` or `number` (a plain number, for the word its 0 has), `zero` the word for 0; a typed 5m or 1h is converted into the setting's own unit), `keywords` (search words), `answers` (path -> the button of a control's question; the other is always the game's Cancel) and `parents` (a
hidden control found by search, with the switch to turn on first: only while
that switch is off, and only where `parentsIf`, path -> function, does not
say the switch would show nothing, as for a courtesy another class has). A
fold marked `plain = true` holds no setting and gets no heading over it (What's new). An item may carry `short` (its words under the buff it is
about), `needs` (the switches it belongs to when more than one) and `lines` (a text box's
fewest and most rows). A page's heading and kicker may be functions, `blurbNow` answering
`""` draws no line, a fold's summary may answer a second, shorter text, and a dropdown may
wear an icon through its definition's `icon`. `head` puts a part's own switch in its heading, and the
section's `off` (`picture`, `says`, `press`) is what stands there while it is off; `pills` draws a list of
ticks on its row; on Home, `hero` (the page's head is a scene), `split` (uneven halves), a section's `cloth` (its rows stand
on the head, each at its `slot`), `half`, `beside` (a fold that ends its half in a tall window), `shows` (a rule for when it is there, of a section or an item)
and `aside` (words, or a link, at a heading's end); an item's `again` draws a switch that has its place on another page; a note marked `warn` has the game's warning sign and the next item, `mends`, at its end. A list with icons: `big`, `icon`, `says`, `opens`, `leads`, a section's
`onFirst` and a page's `caption`, `stage` and `candle` (Layout.lua's header says each). One marked `asRow = true` is the last row of the part
before it (*My own words*), opened under both halves. `state` on a switch is a function for a few words after its
label, and `waits` names the switch that cards which stay on the page while their part is off (`off` with no
`picture`) are waiting for. A page is one long page: its titled
sections are the links in its head while it scrolls, and `UI.ShowPart` leads to one by its key. They live
in the layout, not the AceConfig definition, which rejects unknown keys.

The pages, by the rail's sections (page ids; titles in brackets): `general`
(Home); Buffing: `people` (People: who gets your buffs, who
comes first, who is skipped, the never-offer list), `who` (Buffs I give), `when` (Top-ups and favours),
`quiet` (When I hold back); The prompt: `appearance` (Prompt look), `click` (Words
and emotes); Myself: `self` (My own buffs); Fight: `combat` (In a fight); Extras: `extras`,
`services`, `pet` (Pets), `achievements`; and Help at the foot: `diagnostics`, `profiles`.
An optional module's switch stands behind its page's name. Every module page exists
whether the module is loaded or not and leads with the module's own controls
(`ModuleLead`: its switch, state, Cancel change and Reload now, never reloading by
itself); a loaded module's own layout replaces the page's body
(`api:RegisterOptionsPage`). The old ids `skip`, `modules` and `fight` are
`pageAliases`; the old titles (Who to buff, Who to skip, When to offer, Favours and top-ups, Quiet
times, Places, What I say, Look, Combat, Start here, Choose modules, My pet) are
`pageNames`, search words for the page that has the controls now. A section key
always starts with its page id and changes when the section moves (`layout.lua`
checks it); a setting key never does, so a move needs no migration.
`renamedFolds` (old section key -> new) carries a fold's saved open state across
such a move.

Text that points at a control names its page through `Page.TabOf(path)` and
`Page.RefTo(label, path)` (`Options/Shared.lua`). Both read `L` when they are
called, never a copy made at load; a file loaded before `Options/` (the root
files, `Prompt/`) calls them only when a line is said, and builds its tooltip
then (`ns.TabName`, `ns.AddSettingsLine`).

The window's search (`Options/Window/Search.lua`) ranks a label at the start
of a word first, then a label with the query inside a word, a choice or a
keyword at a word start, the tooltip at a word start, then the section or
page. The query is ranked as typed and with US spellings folded to the UK
ones (`SPELLING`), and the better rank wins: Spanish and Portuguese write
"color" and "favor". A query that finds nothing and holds a space is tried
again without its filler words (`FILLER`, one whole translated string split on
spaces, built when first used); every word left must rank.

`ns.SnoozeEndsAt()` answers a whole phrase, `L["until %s"]` with the clock time or `L["until you log out"]`
for the session snooze, and every snooze line drops it in as it is ("Snoozed %s"): no frame holds an "until"
of its own, so each language words both phrases in its own grammar ("hasta las %s" and "hasta que cierres sesión").

`python tools/locale_keys.py --missing <code>` lists the gaps of one locale.
