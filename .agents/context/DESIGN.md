# Manners: design system for the menu

The options window only. The prompt and its thirty looks have their own art
direction (painted through Gemini, `art/looks/`); the menu stays quiet so the
looks are the colour.

Scene: a player mid-session at night, in a dim room, opens the window between
pulls to change one thing and close it. Dark, calm, scannable in seconds.

Colour strategy: **Restrained.** Warm near-black neutrals, one accent (the
game's gold) for selection, an on state and the one primary action. Gold
covers well under a tenth of any screen.

## Colour

All neutrals lean warm (hue 70 to 85), the game's own leather-and-gold rather
than a cold grey. Never pure black or white.

| Token | OKLCH | Use |
|---|---|---|
| ground | 0.165 0.010 70 | content area |
| side | 0.135 0.009 70 | sidebar, list column |
| raised | 0.205 0.011 72 | grouped rows, detail pane |
| raised-2 | 0.235 0.013 74 | selected or opened row |
| field | 0.13 0.008 70 | inputs, selects, off switches |
| line | 0.29 0.014 76 | borders of controls |
| line-soft | 0.235 0.012 74 | dividers between rows |
| ink | 0.935 0.012 85 | labels |
| ink-2 | 0.76 0.016 80 | secondary labels, inactive nav |
| ink-3 | 0.60 0.014 78 | hints, group labels (meets 4.5:1 on ground) |
| gold | 0.84 0.155 86 | on, selected, primary |
| gold-tint | gold at 10% | selected nav and list rows, on chips |
| gold-line | gold at 35% | outline of a selected row or on chip |
| good | 0.78 0.14 150 | working state |
| held | 0.80 0.13 70 | held back, waiting |

Reason colours on the prompt (owed, group, passer-by...) belong to the looks,
not the menu; the menu shows them only inside a prompt preview.

## Type

One family: **Friz Quadrata**, the game's own (the mockups use Candara as a
stand-in, as `tools/render_options.py` does). Korean and Chinese use the
client's font. No display face.

| Step | Size | Use |
|---|---|---|
| page | 22 | page title, once per page |
| item | 18 | detail-pane title |
| label | 14 | every control's label |
| body | 13.5 | sentences, summaries |
| hint | 12.5 | one-line hints under a label |
| caps | 11, tracked 0.09em, upper | group labels, matrix sections |

Ratio about 1.2. Hints are one line; anything longer is a tooltip.

## Space

4 px base. Rows 44 px tall (9 px padding), list items 48 px, sidebar items
30 px. Page padding 20 x 28. 18 px between groups, 6 px from a group label to
its group. Radius 5 px on controls, 6 px on groups and panes. No nested
groups.

## Structure

- **Title bar** (44 px): the Manners mark and name, then Snooze, the master
  on switch, close. Nothing else: Move and Show the prompt live on Home and
  Look, Reset page in the page's own menu.
- **Sidebar** (212 px): search first (searches every setting), Home, then
  Buffing (Buffs I give, People, Favours and top-ups, Places), Manners
  (Voice, Look), Modules (each with its own small switch: off greys the row
  and its page offers to turn it on), and at the foot Profiles, Diagnostics,
  the version, Links and Report a bug. Replaces the footer.
- **Page head**: title, one line of what the page is for, page tools at the
  right (a segmented choice that governs the page, the page menu).
- **No tabs over a page.** A page short enough to need none; a long one uses
  groups and a list.

## Components

- **Row**: label (and a one-line hint) left, one control right. Sub-options of
  a switch appear as indented rows under it only while it is on.
- **Group**: rows in a raised block with hairline dividers, under a caps
  label. The unit of a page.
- **List + detail**: for any set of like things (buffs, services, own buffs,
  combat actions). The list row: icon, name, a summary of its settings, a
  small switch. Selecting shows its settings in the detail pane (wide
  windows) or opens them under the row (narrow, or an ordered list where
  dragging matters). A detail pane may offer "Use these for every ..." when
  the items share the same settings.
- **Ordered list**: a list whose order matters (the buff order, the blessing
  order for asks) shows rank numbers and a grip; up and down arrows remain
  for keyboard and controller.
- **Matrix**: rows of behaviours against columns of places, ticks in the
  cells. A cell that one saved setting spans across columns is drawn as one
  merged tick with a dashed line.
- **Switch** for a setting that turns something on; **tick** inside a matrix;
  **chips** for a multiple choice of a few named things; **segmented** for two
  or three exclusive values that read as words; **select** for more than
  three; **slider** with its value at the right for numbers.
- **Changed mark**: a 6 px gold dot after a label whose value differs from
  the default; the search can filter to changed settings.
- **Prompt preview**: the real prompt drawn in the menu wherever a setting
  changes how it looks or what it says.

Every interactive control has default, hover, focus (a 1 px gold ring),
pressed, disabled (ink-3, no hover) and "not in a fight" (disabled with a
hint) states.

## Motion

150 to 200 ms, ease-out (quart). Only for a state: a switch's knob, a row
opening, a pane's content changing. No page entrances.

## Bans

- Side-stripe borders as accents (use a tint and an outline).
- Gold on inactive states; full gold fills except an on switch and the one
  primary button.
- Paragraphs under controls; a hint is one line.
- Tabs that repeat the section headings under them.
