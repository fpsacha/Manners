# Tests

No part of this can talk to a running client, so these check the things that
can be checked from outside it. Between them they catch every fault class that
actually cost time building this addon — none of which a syntax check can see.

Run them from the project root. Every path is resolved relative to the test
file rather than named outright — hardcoded ones passed here and failed the
first time CI ran them on a machine that was not this one.

`python tools/check.py --lint --flavours --anchors` runs them together, one
line per suite (`tools/README.md`); `python tools/check.py --release` adds the
locales, the looks' previews and contrast, `bughunt.py` and the quick fuzzer:
everything that can be checked here, about forty minutes at `--jobs 6`; the Nightly
runs it on GitHub. Before any of it,
`python tools/lint.py` says in a few seconds whether every Lua and Python
file compiles, and `python tools/anchors_for.py FILE:LINE` says which
mutations sit on a line you are about to change.

A new mutation is proven with `python tools/prove.py "<label>"` (seconds: its
own scenario files, no trace), not with the full run below.

## `runharness.py` — load the addon for real

Loads `harness.lua`, a mock WoW API, then loads every addon file `Manners.toc`
names, in its order (`tests/addonfiles.lua` reads the list). Scenario tests
load optional addon tocs through the same reader; `H.load(scenario)` includes
Manners: Combat for the old combat scenarios, while `H.load(scenario, true)` keeps the core alone for the no-module boundary test;
without `true`, scenarios load Combat, Achievements, Pets, My Buffs and
Services after the core. Each migration also has its own focused scenario and
mutation file. Then it drives
the main paths: `OnInitialize`, `OnEnable`, `PLAYER_ENTERING_WORLD`,
`BuildQueue`, `Tick`, the aura handler that stands in for the combat log this
client does not have, `ScanOwnBuffs`, `ApplyStyle`, `Refresh`, and the slash
commands.

Catches:

- **calls to names that do not exist** — a function local to one file
  (`Queue.lua`, say) called from another that took no copy of it off `ns` is
  a nil global, and throws only when that line runs
- **handlers registered for events this client lacks** — the mock knows which
  events exist, and registering anything else fails. This is what stopped the
  scanner from ever starting.
- **misspelled API calls**
- anything the addon's own guards caught while running

```
python tests/runharness.py
```

## `selftest.py` — check the suites can still fail

Reintroduces each fault the suites exist to catch — more than 9,000 of them,
in `selftest.py` and `tests/mutations/<topic>.py` — confirms the check each one
names is among what fails, and restores the file. A test that passes vacuously
is worse than no test.

```
python tests/selftest.py            # the full run can take many hours
python tests/selftest.py --anchors  # only that every mutation still finds its text: seconds
python tests/selftest.py --plan     # which scenarios would judge each mutation, then stop
python tests/selftest.py --whole    # every mutation on the whole suite, as it used to be
python tests/selftest.py --jobs 4   # fewer at once (default: tools/jobs.py -- the cores less two,
                                    # fewer when memory is short, MANNERS_JOBS at most)
python tests/selftest.py --fresh-trace  # trace the scenarios again, kept trace or not
python tests/selftest.py --changed  # only the mutations of files that differ from master
python tests/selftest.py --changed master --jobs 4 --minutes 55  # bounded local pass with checkpoints
python tests/selftest.py --only "groupbuffs:" --minutes 5 --checkpoint ../checks
python tests/selftest.py --changed v1.5.4  # ... or from any commit or tag
python tests/selftest.py --only "window:"  # only mutations whose label or file holds the text
python tests/selftest.py --part 3/48  # every 48th mutation from the 3rd: one CI runner's share (selftest.yml)
```

Use `--minutes N` to bound a local mutation run. The clock includes setup,
the clean runs and judging. At the limit the runner stops the running tests,
restores the copies, and reports `INCOMPLETE` with exit code 2. Allow time
for cleanup. Never count this as a pass. The nightly job stays unbounded
by this flag.

Timed runs save results under `%LOCALAPPDATA%/Manners/mutations` on Windows
and the user's cache directory elsewhere. Use `--checkpoint DIR` to choose
a private directory outside the checkout, also available without a time limit.
Repeat the same command to resume. Clean checks run again. Only confirmed
catches on the same inputs are reused. A `searching` row records a pending
search. A partial row, a miss or a wrong check is retried.

`python tools/anchors_for.py FILE:LINE` lists the mutations anchored on a line
before it is changed, and `--check-after` the ones that lost their text after:
`--anchors` with only the gone ones printed.

**`--only` and `--changed` without a saved trace.** During the clean run,
`--catalog` records each scenario name and the lines that called the loader.
This avoids running the suite a second time under a line hook. The catalog
only suggests which tests to try first. Each selection must pass on clean
code and produce the expected failure on the mutation.

For up to 128 mutations the runner tries the relevant files first, as
`tools/prove.py` does. A miss widens the search. Larger runs collect the
catalog alongside the clean baseline of every piece. The runner still
searches every remaining piece before reporting a miss or a wrong check.
`--fresh-trace` explicitly requests a full line trace. CI's full mutation
job keeps its normal trace and partitioning.

The whole run takes many hours on one machine, so GitHub runs it at night in 48 parts.
What makes it fast enough, and why none of it loosens the rule:

- **Parallel, in copies.** Mutations edit files in place, so each worker gets
  its own copy of the tree in a temporary folder, and never two mutations run
  in one directory. After each one, its file must come back byte for byte, or
  it is reported NOT RESTORED. The real tree is never edited; the "after
  restore" line checks it is still what the baseline ran.
- **Only the scenarios the check lives in.** A mutation judged by
  `runscenarios.py` runs only the scenarios its `expect` can come from. The
  scenario files are run once under a line trace (`runscenarios.py --trace`,
  split across the cores), which records the scenario running on each line.
  The line hook is on only while a function of a scenario file runs — a
  call/return hook switches it — so the addon's own lines cost nothing; the
  old hook asked `debug.getinfo` on every line of everything and made a run
  eight times slower, which was half the full run.
  `expect` is found in the scenario files — as written, joined across `..`,
  as the tail of a scenario's name before its colon, or failing those as the
  string literal sharing the most words with it — and the lines around each
  place it is found name the scenarios. Text that cannot be found anywhere (the
  addon's own error text, say) is judged on the whole suite.
- **Checked both ways.** A narrowed selection is first run on the clean tree
  and must come back green, or a failure of its own would count as the
  mutation caught; if it is red, every scenario in its files is tried, then
  the whole suite. A narrowed run that comes back MISSED or WRONG CHECK is
  judged again on the whole suite before anything is reported. The summary
  lists both, since each is a mutation the trace sent to the wrong place.
- **The same trace.** The new hook was checked against the old one by what
  they write: the whole suite traced in one process, and one file traced
  alone, come out identical (202,591 line-and-scenario pairs), and
  `selftest.py --plan --jobs 8` printed the same selection for every one of
  the 2,216 mutations, byte for byte, before and after. The full runs agreed
  on every verdict, and on every mutation judged again on a wider run.
- **The trace kept.** It is saved in `%TEMP%/manners-selftest-trace`, keyed
  on every file in the tree but `selftest.py` and `tests/mutations/`, and on
  the number of shards (one per worker: a scenario can leave state behind for
  the next one in its process, so the shard count is part of what the trace
  says). Fixing a mutation and running again reuses it; any change to the
  addon, a scenario, a mock or `runscenarios.py` traces afresh, since which
  scenario lines run depends on all of them. `--fresh-trace` ignores it.
- **The locales once.** `tests/scenarios/locales.lua` drives the addon in nine
  client locales. The baseline runs it; a mutation runs it only when the
  mutation is in `Locales/` or its text is traced there.

The judging itself is unchanged: MISSED (nothing went red), WRONG CHECK
(something went red, but not the named check), ANCHOR GONE and NOT RESTORED
fail the run, and CI greps for those words at the start of a line.

## `runscenarios.py` — the states it has to survive

Several hundred scenarios (`tests/scenarios.lua`, the old main file, and
`tests/scenarios/<topic>.lua`, one file per topic) through the mock client
(`mockapi.lua`, `mockwidgets.lua`, `mockwindow.lua`), whose behaviour is
configurable so the client can be made to misbehave on purpose: withhold every
value as a secret, remove every API, put the player in the graveyard or in
combat, or be any of the five clients (`Mock.FLAVOURS`, `Mock.setFlavour`).

They cover a class with no buffs to give, a dead player, combat lockdown, all
values secret, a stripped client, a profile full of nonsense, the modes that
must never arm the button, speech that could break the macro, a buff pinned
from another class, odd names, and everything a bug hunt has fixed since.

Each drives the whole lifecycle including `PreClick` and `PostClick`, and fails
on anything thrown — in game that would be a timer that silently stops, or a
prompt sitting there doing nothing.

```
python tests/runscenarios.py           # spread over one process per core but two
python tests/runscenarios.py --jobs 1  # in one process, as it used to run
```

A run ends with `failures: N`.

The regular parallel run shares bundles of topic files across workers.
Each worker can take another bundle as soon as it finishes one. Fixed client
baselines retain their existing pieces. Within each Lua runtime the loader
reuses the compiled addon chunks and module manifests. Each call runs them
again with fresh locals, a fresh namespace and fresh module tables.
Mock widgets share the implementation of their methods. Each widget keeps
its own fields, scripts and method slots. The appearance comparisons keep
one reference frame tree per starting look and situation. Every transition
still gets its own client and compares the result to that reference.

Scenarios can also live in `tests/scenarios/<topic>.lua`, one file per topic,
so that two pieces of work do not both append to the end of `scenarios.lua`.
They run after the main file, in name order. Each is called with the addon
directory and a table of the main file's helpers:

```lua
local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
```

Their mutations go in `tests/mutations/<topic>.py`, which `selftest.py` runs
with `mutate()` in scope.

A run can be narrowed, which is how `selftest.py` judges a mutation by the
scenarios its check lives in:

```
python tests/runscenarios.py --scenario "emptied queue disarms"
python tests/runscenarios.py --file look.lua          # one file's scenarios
python tests/runscenarios.py --file scenarios.lua     # the main file's only
python tests/runscenarios.py --select pick.json       # {"scenarios": [...], "files": [...]}
python tests/runscenarios.py --trace lines.json       # which scenario ran each line
python tests/runscenarios.py --flavour vanilla        # every scenario as Classic Era
python tests/runscenarios.py --flavour vanilla --baseline         # only what is new red
python tests/runscenarios.py --flavour vanilla --update-baseline  # write the reds down
python tests/runscenarios.py --flavour vanilla --baseline --part 3/8  # one eighth of it, a few minutes
python tests/runscenarios.py --flavour vanilla --update-baseline --file asked.lua  # one file's own section
python tests/runscenarios.py --shard 2/8              # the names that hash to 2 of 8
```

`--flavour` makes another client the one `Mock.reset()` starts from (camelot
otherwise; `Mock.setFlavour` lists the five). It is a diagnostic rather than a
suite to keep green: the scenarios about Forever's own scrolls, surnames and
secret values go red on any other client by design. What is red there is
written down in `tests/baselines/<client>.txt`, so `--flavour X --baseline`
prints only a failure that is not in it, and an entry that now passes; the
list is what is left to read. The file holds one section per piece of the
run (`## scenarios.lua 3/8`, `## <topic file>`), and a red is known only in
the section of the piece that printed it; `--part I/K` runs, compares or
writes only every K-th piece, and `python tools/check.py --baselines` (and
`--release`) runs all of them, red on anything new. Each client's own scenarios, which run in every
normal run, are `tests/scenarios/era.lua`, `tbc.lua`, `mists.lua` and
`mainline.lua`; `python tools/check.py --flavours` also runs every
`*-fixes.lua` as each client, and `unverified.lua`, `hunt23-queue.lua` and
`hunt23-favours.lua` as mainline: they follow the client the suite runs as and
file their stranger as it does ("Anna Aim" on Forever, "Anna-Aim" off it). A
scenario about something a client does not have (ranks, on Mists and retail)
returns without a line there: a "SKIPPED" fail() is a failure.

`load()` draws the pages of the options window whole, without their tabs, so that a
scenario about a setting finds it on its page; `H.tabs(ns)` gives the tabs back, as they
ship (`scenarios/window-tabs.lua` holds every setting to being reached through them). It also
opens the window at its least size, 1100 x 720; `H.usual(ns)` gives back the one it ships with.

A scenario left out gets `nil` from `load()`, which every scenario reads as
"skip"; the few that report an empty load as a failure of their own
("SKIPPED -- the session would not start") are excused only for a name that
was left out on purpose. A narrowed run that lets nothing through fails, so a
selection that no longer names anything cannot pass for a green one.

### `frametree.lua` — what the frames were told

The mock's frames remember only what a scenario has needed to read back. A
scenario about how the prompt looks or moves can load this first and call
`FrameTree.install()` before loading the addon: every frame, texture, font
string, animation group and cooldown is then recorded with its parent, its
anchors and every Play and Stop, while the mock underneath still sees every
call (so a protected call in combat is still written down).
`FrameTree.playing()` says what is animating, `FrameTree.settle()` finishes the
one-shot animations the clock has reached, and `FrameTree.uninstall()` puts the
mock's own `CreateFrame` back. `tests/scenarios/look.lua` uses it, and so does
`tools/render_prompt.py`.

### Protected frames in a fight

`tests/mockapi.lua` writes down, in `Mock.protectedCalls`, every protected
method (Show, Hide, SetShown, SetAttribute, SetPoint and the rest) the addon
calls in a fight on a frame `Mock.isProtected` names: one a scenario marked
with `Mock.protect`, one made from a secure template, or, as in the client, the
parent of one or a frame one is anchored to, all the way up. Nothing needs asking:
`Mock.refusedCalls` keeps the addon's own such calls with the file and line, and a
scenario that ends with one fails (`run.refused` in `scenarios.lua`; 1.16.1's
combat-prompt key showed and hid a plain frame holding a secure marker on every
repaint). A scenario whose subject is such a call sets `Mock.expectProtected`. What
the addon does while it logs in is left out.

### What the client hides

`Mock.reset()` starts from what WoW Forever and retail really withhold, so a
scenario there cannot prove a thing no player has:

- **A hidden value** (`Mock.SECRET`, or `Mock.secretOf(kind)`) says by `type()` the
  kind it is of, and indexing, arithmetic, `<`, `#` and a call on it raise an error.
  `==` and a truth test raise in the game too, and cannot here.
- **Your own mana** is hidden always (`Mock.manaPlain` shows it).
- **In a fight** your aura list throws, an aura asked for by id is answered with
  nothing, and a cooldown's start and length are hidden (`Mock.fightHides = false`
  for a scenario about one reading refused on its own).
- **Another unit's casts** reach a frame (`Mock.deliver`) with the token and all the
  rest hidden.
- **Chat** is plain unless `Mock.chatHidden` is on, as in a dungeon or a raid;
  `Mock.chatLine` makes the event's payload.
- **`UnitIsUnit`** answers nothing for a pair with neither you nor your target in it,
  on every client.

A scenario about noticing a favour while the fight lasts is Classic Era's:
`Mock.setFlavour("vanilla")`, with `H.full` for the names.

## `validate.py` — structure

Lua syntax for every file including bundled libraries, XML well-formedness,
that every path in `embeds.xml` and the `.toc` resolves, and that no stale name
survives a rename. Our own files are the `.lua` files `Manners.toc` names,
read from it, so a file split out of another is checked the moment it is
listed; each has to keep 10 of the 200 file-level locals Lua 5.1 allows free.

It also reads Lua 5.1's two per-function limits out of the bytecode
(`tools/lua51_limits.py`, from `string.dump` in `lupa.lua51`): the game allows
a function 60 upvalues and 200 locals active at once, and a file past either
does not load. beta.6 shipped with `Prompt:Create()` at 69 upvalues. Any
function in a shipped file over 55 upvalues or 190 active locals fails, named
by file and line, and the five tightest are printed every run so the next
merge to cross can be seen coming.

It also audits the translations (`tools/locale_keys.py`): every `Locales/*.lua`
has to load, keep each line's `%s`, `{tokens}` and `|c` codes as the English
has them, set no key the code no longer asks for, and translate every key the
code does ask for. A missing key fails the run (`MISSING deDE: ...`), so no
release ships with a line that shows in English on a translated client;
`python tools/locale_keys.py --missing <code>` lists what to translate.

The rest of what it prints, one `== heading ==` section each: the generated
tocs are what `tools/maketocs.py` would write and no staged toc ships; the
toc's Notes carry no testing disclaimer; every file reference resolves; the
libraries `.pkgmeta` declares are the ones `embeds.xml` loads; the changelog's
sections are whole and the current version has notes; the AceConfig tables hold
no function where a number belongs; both workflows fail when `selftest.py`
does; `setversion.py` takes only versions the packager files the same way; the
version agrees in every toc, `ns.BUILD` and the changelog; no `ns.X` is written
and never read. It takes about four seconds; `python tools/lint.py` is the
sub-second subset for the middle of an edit.

## Other files here

- `project_rules.py`: what the repository's own text is held to (actions pinned, no list of
  looks written out by hand with some left out, comments that name files that exist, a
  ceiling on the baselines). `validate.py` runs it, and `release-gates.py` for its mutations.
- `clean_pieces.py`: which pieces of the suite `selftest.yml`'s first job found green, and
  on which tree; its parts pass `--clean-kept` and run them again on any other.
- `release-gates.py` (fixtures in `fixtures/release-gates/`): focused regression checks for the
  release tool's gates; `tests/mutations/release-gates.py` mutates them.
- `baseline.py` / `baseline.lua`: a fingerprint of what Forever decides and
  arms. `python tests/baseline.py > before.txt`, make a change meant for
  another client, again to `after.txt`, and `diff`: it must be empty.
- `baselines/<client>.txt`: each client's known reds (see `--flavours` above).
- `setversion.py`: writes the version into every toc, `ns.BUILD` and the
  changelog heading. Never edit those by hand (`RELEASING.md`).
- `addonfiles.lua`: a tocs' files in load order, read from `Manners.toc` or an
  optional module source toc, for every loader. `harness.lua`: what
  `runharness.py` drives.
- `frametree.lua`, `mockwidgets.lua`, `mockwindow.lua`: the mock's frames.
  The game's aura container is there with `Mock.auraContainer` on: it draws
  `Mock.hiddenDebuffs` (`HARMFUL`) or `Mock.hiddenBuffs[unit]`, a list of
  `{ spellId = id }` (`HELPFUL`), as last redrawn (`Mock.auraEvent`,
  `Mock.auraSweep`); `Mock.auraShows(box)` says whether it shows one.
  `mockwidgets.lua` also models Blizzard's secure handlers ("secure handlers
  and state drivers"): `RegisterStateDriver` and `RegisterAttributeDriver`
  (refused in a fight; answered at once, then on `Mock.runTimers` every 0.2 s
  and the frame after `Mock.frameEvent` of a `PLAYER_REGEN_*`), a
  `SecureHandlerStateTemplate` header running `_onstate-<id>` in an
  environment of its own with frame handles, and `SecureCmdOptionParse`
  (mockapi.lua) reading `[combat]` from `Mock.affectingCombat`, else
  `Mock.inCombat`. Secure code's calls in a fight are not the addon's
  (`Mock.secureCode`).
- `Mock.stateDriverCatchUp` runs the state driver's 0.2 s looks the clock has passed,
  before a wrapped click and with the timers; one an event woke starts the 0.2 s afresh.
  `Mock.bonusPage` and `Mock.vehicleBar` put another bar over the main one, and a snippet
  may ask `IsShiftKeyDown`, `IsControlKeyDown` and `IsAltKeyDown` (`Mock.modifiers`).
- `GetStringHeight` answers no more than a height the string was held to, as the client's
  does.
- `Mock.logout()` runs a logout as the settings library does; use it for anything saved
  there (`.claude/docs/tests.md`).
- Breaking free (`scenarios/breakfree.lua`, and `scenarios/wotfneed.lua` for the need where the game withholds the type; it overrides `HasFullControl` with `rawset`): `Mock.knownSpells` (ids the
  player knows beyond 1459, e.g. `{ [7744] = true }`, read by `IsSpellKnown`
  and `IsPlayerSpell`), `Mock.playerRace = "Scourge"` (the race file name),
  `Mock.charmed` (`UnitIsCharmed("player")`: true or `Mock.SECRET`),
  `Mock.lossOfControl` (a list of `{ locType = "FEAR" }`, a type may be
  `Mock.SECRET`) in the shape `Mock.lossOfControlShape` names (`"data"`, the
  default: `GetActiveLossOfControlDataCount`/`GetActiveLossOfControlData`;
  `"events"`: `GetNumEvents`/`GetEventInfo`; `"none"`: no `C_LossOfControl`,
  and its events refused by `RegisterEvent`), `Mock.lossOfControlCount` (the
  count answered instead, `Mock.SECRET`), `HasFullControl`, and the events
  `PLAYER_CONTROL_LOST`/`GAINED` and `LOSS_OF_CONTROL_ADDED`/`UPDATE` in
  `KNOWN_EVENTS`. All are put back by `Mock.reset`.
- `fxgeometry.lua`: where an effect's region sits at a moment (what a playing
  group does to the frame that owns it, a Scale about the origin it names),
  dofile'd after `frametree.lua` by `scenarios/hunt37-effects.lua` and
  `scenarios/entrance-light.lua`.
- `achievements_clock.lua`: one session of Manners: Achievements on a clock of
  its own (`clocked`: a date to start at, the clocks changing, a ledger or an
  older save to begin with) and the dates to set it to, dofile'd by
  `scenarios/achievements-*.lua`.
- `materials_check.lua`: the reader for the shipped textures (`readTGA`,
  `capOK`, `underText`, `isGrey`, `pow2`), dofile'd by each look's own scenario
  file; see `tools/README.md` under `materials.py`.

Each look has a scenario file of its own, `scenarios/look-<key>.lua`, with its
mutations in `mutations/look-<key>.py`: the looks with art of their own, and Minimal's
dressing (`look-minimal.lua`); a look painted over its earlier art also has
`painted-<key>.lua`. A new look also joins the shared
lists (`looks.lua`, `looks-alpha.lua`, `looks-read.lua`, `hunt35-effects.lua`,
`hunt37-effects.lua`, `hunt38-picker.lua`, `hunt38-shared.lua`,
`hunt40-layout.lua`, `perf-budget.lua`, `options-appearance.lua`,
`selftest-launch.lua`) and `LOOKS` in `tools/audit_look_contrast.py`;
`tools/LOOKS.md` has the whole list.

The menu pass has a scenario file of its own for each step, `menupass-search`,
`-pointers`, `-skip`, `-snooze`, `-fight`, `-quiet`, `-self`, `-say`, `-blurb`,
`-changed`, `-words` and `-words2`, with the mutation file of the same name in
`mutations/`. A page added to the options window also goes in `layout.lua`'s
`GROUPS` and `window-classes.lua`'s `TABLE`.

The 1.15.19 menu has a scenario file for each part, with its mutation file of the
same name: `menu-structure.lua` (the pages' groups, the rail and the pages' old names as
search words), `menu-rail.lua` (the rail's icons, the short list and cards), `menu-pictures.lua` (live setting examples), `first-setup.lua` (the guided first setup: who meets it, what it keeps, a class
with no buff to give, Home's next steps), `every-page.lua` (every page for a character who knows nothing yet, and what is still to be learned for a fight), `window-style.lua` (the flat frame, its palette and sizes; the
gilt `window-dress.lua` is gone), `menu-tooltips.lua` (the delayed tooltip and
the sub-menus), `look-studio.lua` (the sample on The prompt's cloth and what it follows)
and `move-editor.lua` with `move-motion.lua` and `move-free.lua` (the move screen's hand and look; how it moves, sounds
and ends; several groups at once, typed numbers, shapes that keep clear). Home
is held by `home-hall.lua`, `home.lua`, the last pages, the motion and the gamepad by `rest-hall.lua`, People and Words by `people-words.lua` (one control a question, what each bubble says, how a fold stands), Extras, Services, Myself, Buffs I give and Hold back by `lists-hall.lua`, Fight by `fight-page.lua`, and `third-page-home.lua` (`Mock.modelLoads`, `Mock.modelMoves`: a character that
never loads, or cannot bow),
Diagnostics and Achievements by `menu-overhaul.lua`, `options-diagnostics.lua`
and `achievements*.lua`.

The menu put in order (after 1.15.28) has five more, each with its mutation file:
`menu-review-fixes.lua` (the gold marks on controls with a getter of their own, Only
me without My Buffs, the page map), `section-icons.lua` (a titled section's icon:
where it sits, its crop, greyed with its rows), `menu-home.lua` (Home, People and
Top-ups and favours), `menu-holdback.lua` (When I hold back, Words and emotes, where
your own reminders appear) and `menu-give.lua` (Buffs I give, the fix buttons of
Home's card and Diagnostics, the search words). The minimap menu's Move and Hide are
in `minimap.lua`, their mutations in `menu-give.py`.

The features of 1.11.25 each have a file of their own too: `res.lua`,
`cures.lua`, `courtesy.lua`, `services-utilities.lua`, `ask.lua`, `ask-now.lua`, `ask-emote.lua`, `class-lines.lua`, `raidsplit.lua`, `battleground.lua`,
`battle-tracking.lua`, `bg-hidden.lua`, `grouppets.lua`, `journalpet.lua` and
`resting-hint.lua`, with the mutation file of the same name.

`buff-tags.lua` covers issue 162 in the two editable buff line boxes, private previews, name privacy
on import, and the pressed macro after a spell changes name.

## `bughunt.py` — patterns

Greps for fault shapes seen here: `a and b or c` where `b` can legitimately be
false, cross-file local calls (a name local to one of the toc's files, called
from another without a copy of its own), event handlers whose first parameter
is not the event name, registered events with no handler and vice versa, unit
APIs compared without passing through `plain()`, and arithmetic on settings
with no default.

It reports some known false positives — `0` and `28` are truthy in Lua, so
those collapses are correct, and `UnitInParty and UnitInParty(unit)` is an
existence check rather than an unguarded compare.

## Requirements

`pip install lupa` for the Lua runtime. Every suite loads `lupa.lua51`, the
same Lua the game runs: on a newer one the suites passed a build that could not
load in game, because 5.1 allows a function 60 upvalues where 5.4 allows 255.
Test code has to stay 5.1-clean for the same reason. Python 3.12. The GitHub
CLI (`gh`, logged in) only for `tools/release.py` and `tools/clients_watch.py`.
