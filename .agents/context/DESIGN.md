# Manners: design system for the menu

This is a living guide written by an AI. Change it whenever it gets in the way.

The options window only. The prompt and its thirty looks have their own art
direction (painted through Gemini, `art/looks/`). Since the end of December 2026 the menu has
paintings of its own, the owner's choice: a scene beside each title, cards for the main switches.

Scene: a player mid-session at night, in a dim room, opens the window between
pulls to change one thing and close it. Dark, calm, scannable in seconds.

Colour strategy: **Restrained** outside the paintings. Midnight blue neutrals, one accent (the
game's gold) for selection, an on state and the one primary action. Gold
covers well under a tenth of any screen.

## Colour and type

Use dark blues for surfaces and fine rules, warm neutrals for text: ground
`#0e1422`, list `#0a0f1a`, rail `#060a12`, field `#1e283e`, rule `#202a3f`, ink `#f3ede1`,
secondary ink `#d1c7b5` and hint `#b3aa99`. Gold `#f0c257` marks a checked
control, current selection or one primary action. A status reads *Ready*,
*Off*, *Waiting for reload* or *Changed*: it does not need its own hue.
A pale two-pixel focus outline is not a selection. Keep spell art in colour.
Check body text at 4.5:1, control boundaries and focus at 3:1 where needed.

One family: Friz Quadrata in game, Candara in the mockup, the client's font
for Korean and Chinese. At default scale use 32 for a page title (Cinzel, the client's own face in Korean and Chinese), 18 for a
section or selected item, 14 for labels, 13 for explanations, 12 for
secondary navigation or metadata (the owner found 30, 21, 16 and 15 too large,
6 December 2026). A fold stands on a panel of its own, the dropdowns of one
section share a width, and a switch, a slider's knob and a pill are cut from
one smooth disc, shipped at 16, 32 and 64 pixels (`Textures/Menu/Disc16`, `Disc32`, `Disc`) and drawn from
the smallest at least as large as it is on screen (`W.SetDisc`): the client shrinks a texture without smoothing
it. A clicked switch slides in 0.12 s, the wheel glides the page, a switch row has a faint wash under the pointer. Do not fit an action by shrinking its label.
Allow two lines and measure the translated FontString before setting the row
height. Consequences, dependencies and recovery never live only in a tooltip.

## Window and navigation

The frame is 1100 by 720. Use a 54-pixel title bar, an 86-pixel rail of icons, a 204-pixel
list beside it (none on Home), 28-pixel horizontal page insets. The header identifies the character and profile. Keep
Snooze (every existing duration and resume), the master switch and Close there.
Home has one current prompt, why it is there, the next press, the binding, Show
and Move or Lock. When empty, replace them with the reason and the useful next
action. Do not show an empty explanation on a ready prompt. On a first run
it opens with the questions, their presets staged, with Use these and Not now. Put infrequent tools below.

- A picture is a small worked example of its setting, laid live from the game's own icons and
  portraits (`WidgetsPictures.lua`), by how it is set and for this character: who buffs whom, who is
  missing it, what is crossed out. No scenery, nothing painted (the owner, 29 December). It never
  runs behind a setting, and a title keeps clear of it.
- Rail: Home; Buffing (People, Buffs I give, Top-ups and favours, When I hold back); Myself; The
  prompt (Prompt look, Words and emotes); Fight; Extras (Services, Pets, Achievements); Help
  (Diagnostics, Profiles) at the foot. Under a page's name the list says how it is set. Find a
  setting, Simple view and Snooze stand in the title bar. Pets includes hunter pet care,
  not only companions. Combat is a search alias for In a fight, not a second
  destination. Voice, Look and the previous page names remain search aliases.
- The page link only navigates. An optional module has a separate switch
  in the list; switching requests a change and marks Reload pending without
  selecting the page. A quiet Off or Pending label still has full text contrast. Explain a module on its destination; request the change explicitly,
  distinguish active from requested, keep Cancel and Reload here. Respect the
  actual loaded module's combat gate. Never reload automatically. Show one module action.
- There is one menu. Every applicable setting lives on its actual page. Use
  short, named inline groups or a list with an adjacent editor. Section headings
  stay visible, the most relevant groups start open, and expansion choices are
  remembered per page. Opening a page must show useful settings or state, never
  instructions to find them somewhere else. If a class has no relevant ability,
  omit the destination or explain why in one sentence.
- Search indexes every eligible control, including controls inside folded groups,
  inactive items and unloaded modules. Activate a result to select the right
  item, open its section, focus the actual control and reveal its prerequisite.
  Returning to results restores the query, scroll position and focused result. A disabled match receives row focus with its cause.
- One canonical editor per stored choice. Any purposeful shortcut uses the very
  same binding. Module state and change controls live on the module page beside
  the settings, not in a separate management screen. Off is readable, not empty.
  Reset names the existing scope and exclusions before it invokes the real handler.
- Tabs are not banned. Use them for genuine alternative views, never to repeat
  a page's sections under an All tab. Do not nest containers just to group text.

## Controls and states

Rows have one task and one trailing control. A hairline, heading and a change
in spacing are usually enough. Settings rows are at least 40 pixels; list rows
50 or more; rail rows at least 29, with the whole row active. Once translations
wrap, let the content scroll. Keep navigation, status and Close accessible.

- Use the same labelled switch for independent yes/no values in the rail,
  list and editor. Keep checkboxes for named membership of a multi-select.
  Give switches a larger hit target than the visible track and expose their state. A value picker selects exactly one existing choice, even when there
  are only two long alternatives. A numeric control states its value and unit.
- Repeated objects: one list, one detail view. Row click selects; it never
  switches the item off. Give each row a separate trailing switch bound to
  the same value as the detail editor; neither control changes the selection.
  For a spell family such as Aspect the switch writes the picker’s existing off
  value and restores the last non-off choice. Never add a second stored setting.
  Use the exact game icon alongside a named spell, item or class, including
  picker choices, selected values and search results. For ordered items supply explicit Move up and Move down.
- When I hold back is an editor for real rules, not every theoretical intersection of
  place and behaviour. Show a coupled effect before changing it. A comparison
  matrix is safe only if every editable cell has a distinct backing value;
  otherwise use labelled rules, with exceptions and inherited outcomes in text.
- Display Changed in neutral ink and offer the default in context. Search can
  filter changed values. Undo a safe edit; preview the scope of shared resets
  and other destructive operations. A greyed control needs a nearby reason.
  Browsing, filtering and selecting must never enable a service or module.
- Prompt samples are non-secure, non-casting renderers using the same layout
  and textures as the prompt. Previewing a line must not speak in chat. Never
  reparent, move or edit the secure live button to produce a preview in combat.

The favour ledger, Copy names, Report a bug and Manners links wear this window's theme.

## Implementation and checks

Use anchored frames, ordinary buttons, FontStrings, textures and scroll children.
Measure, lay out, then set the scroll child's height. At 900 by 640 stack the
list before the detail; preserve selection and give it focus. Wrap translated
controls below labels, rather than clipping with ellipses. Scroll the rail
independently if necessary. Give long pages a visible scroll thumb. Search
results share a page and group heading rather than repeating the same path
on every row. Standard menus also need width-aware option text.
Rebind a small pool of visible rows on large pages or result lists, rather
than creating hundreds of frames on open. There is no web layout engine in game.

Provide visible focus and a per-window traversal order, directional navigation,
activation and Back for keyboard or controller. Bind only while the menu has
focus. Text entry and key capture opt in explicitly; release input on Escape,
close and reload. Do not swallow gameplay keys. Opening the menu, choosing a
row and browsing while in combat never cast or rearm anything. Prefer direct
updates over animation. Test ready, empty, off, pending, restricted and changed
states at natural scale, then with long German labels at both window sizes.
