# Building a look

A look is how the prompt is drawn. Since 15 November 2026 every new one is a PAINTING
made through the Gemini image API: `art/looks/<key>/` (`final-empty.jpg`, `meta.json`),
cut by `tools/make_painted_look.py`, and a row in `Looks/Plain.lua`. `INTEGRATION.md` is
that recipe: follow it. Nothing is drawn in code any more; the
`make_<name>_textures.py` scripts only rebuild the older looks' earlier art.
`Looks/Looks.lua` documents the interface a
look answers (Build, Apply, Hide, PaintReason, Attention, Flourish, ...) and
the kit it is handed. This file holds the taste, the measures and
the lists every look joins.

## What the author asks of a look

- **It comes from Warcraft.** Name the source in the file's header and in the
  changelog: a class, a people, a place, a piece of the game's own interface.
  A player should recognise it. Lightbringer is the Silver Hand's plate and
  the paladin's sun; Glass is the action bar of 2004, gryphons and all.
- **It is bold.** Art with relief and material, light that moves, a prompt
  that is alive at rest. "Careful" was judged "pretty good, can you make it
  better". When one of the project's own rules for looks is in the way, lift
  it for that look by name (below) rather than ship the tamer version.
- **It is its own.** Not another dark card, not another medallion on a
  banner. Look at the picker (`python tools/render_options.py --pages
  appearance`) before deciding a shape.
- **It reads.** Words in a display face only where they are large: Morpheus
  draws its small letters as hair-thin capitals, and a reason line set in it
  could not be read in the game (1.11.18, Ribbon). The renderer's stand-in
  fonts are bolder than the game's, so a picture is no proof of legibility.
  The small second line is the one players lose: give it a full dark shadow
  and hold it to a contrast of 7 on the look's own ground (`SUB_CONTRAST` in
  Archmage and Frost), and leave the two lines room clear of any bright rim
  (`python tools/render_options.py --check --pages appearance` measures the
  card's).
- **A colour keeps its alpha.** The game keeps one alpha for a texture:
  `SetVertexColor(r, g, b, 1)` writes over what `SetAlpha` set (an alpha left
  out is documented as 1), and a light meant to be faint or parked at nothing
  stands at full strength (Glass, 1.11.19, in a player's screenshot; nine more
  looks did the same until the release after 1.11.24). A look never calls `SetVertexColor` on its own art: it
  colours through `ns.Looks.Colour(t, r, g, b)` (the colour, at the alpha the
  texture rests at), gives an alpha of its own with the colour as
  `Colour(t, r, g, b, alpha)`, lays a fight's dim over that with
  `ns.Looks.Dim(t, by)`, and ends `Build` with `ns.Looks.HoldAll(self.own)`
  (`Looks/Looks.lua`, ONE ALPHA). A light's strength is its animation's
  alpha, never its colour's. The shared icon is the one thing left on
  `SetVertexColor`: it is every look's, at full alpha wherever it is
  coloured. `tests/scenarios/looks-alpha.lua` takes the looks with art of their own through
  their states on a mock that keeps one alpha, and fails on any texture that
  differs.
- **The words are measured.** `python tools/audit_look_contrast.py` draws
  every look through its states at three sizes and holds each line's colour
  against the pixels beside its letters: 4.5:1 for the name, the reason line,
  the tags and the list's rows, by the 10th percentile. A look with a ground
  of its own states how bright it is under the words (`kit.ink.lo`,
  `kit.ink.hi`, relative luminance, in `Styled`; the tool's `--json` holds
  the measured `ground`), so every colour in the lines is held to the ground
  that is drawn (`tests/scenarios/looks-read.lua`). A tag gives way before
  the name is drawn smaller than the player set it.

## The tools

| Tool | For |
|---|---|
| `tools/materials.py` | the older looks only: height field to lit material: `shade(material, height, alpha, seed, tpu)`, the SDF helpers, `save` (32-bit TGA, powers of two up to 256) |
| `tools/figures.py` | the older looks only: a hero piece from drawn outlines: `curve`, `blade`, `Figure.part` (rolled relief), `Figure.facet` (cut relief, a ridge down a feather; needs scipy), `cut`, `line` |
| `Looks/Flow.lua` | art that moves by its texture coordinates: `flow:Scroll(tex, du, dv, uSpan, vSpan, turn)` for a REPEAT texture (lava, caustics, a border run round a box with `turn`), `flow:Sheet(tex, cols, rows, frames, fps, loop)` for a drawn animation. The one OnUpdate a look may run |
| `tools/render_prompt.py` | the prompt as a picture: `--style KEY --states owed,stranger,queue,success,refused --at T --size large --out DIR` |
| `tools/look_gif.py` | an animation as a GIF: `STYLE STATE OUT.gif [--start --end --step --box]`, or `--all STYLE DIR`. Look at the frames: a GIF you have not looked at proves nothing |
| `tools/make_look_previews.py` | the picker's cards; run it after any change to a look or to a shipped texture |
| `tools/audit_look_contrast.py` | the words' contrast on every look, measured on the pictures: `--check` exits 1 under a floor, `--looks a,b --sizes default` narrows it, `--worst DIR` saves each worst moment |

The renderer understates additive light: the game draws ADD far brighter. Keep
ADD for flashes under 0.6 s; draw what rests BLEND. It draws Alpha,
Translation, Scale and Rotation animations (a turn about the animation's
origin, offset and all) and every Flow handle as it stands at the picture's
moment; the picker's cards are drawn with turns off. A desaturated texture
is greyed and then takes its vertex colour, as in the game (Wild browns its
leaves so). Art that hangs under the panel (Wild's sprigs) is cut by
`look_gif.py`'s default box: give `--box` a taller one
(`--box 0.08,0,0.83,0.58`).

## Named exemptions

Shared scenarios hold every look to rules written for quieter looks. A look
that breaks one on purpose says so in a field the scenario reads:

- `look.idle` (or a dressing's `dress.idle`): the animation groups that loop
  with nobody owed. `hunt35-effects.lua` and `look.lua` let these through.
- `look.skyward`: scaled lights allowed to leave the panel or cross the text
  (`hunt37-effects.lua`).
- A dressing's `outside`: art that stands outside the panel (Glass's gryphons).

Stop every loop on Calm (`kit.FullEffects()` false), in a fight, and when the
prompt is down. Flow handles are not animation groups: stop them yourself.

## The checklist for a new look `<key>`

1. The painting and its cut: `INTEGRATION.md`, "Adding a plain look".
2. Its row in `Looks/Plain.lua`'s `PLAIN` and its key in `Looks/Looks.lua`'s
   `SHELVES`. A look with moving parts of its own gets a `Looks/<Key>.lua` too (model: `Lightbringer.lua` for a look, `Glass.lua` for a
   dressing over a built-in one), registered with `ns.Looks.Register`, with
   `name`, `title`, `description` (all `L["..."]`), `order`.
3. Only with a file of its own: `Manners.toc`, the file after the other looks, then `python
   tools/maketocs.py`.
4. The strings in all eight locales: `python tools/locale_todo.py --out DIR`,
   translate, `python tools/locale_add.py <code> <file>`
   (`.claude/docs/translations.md`).
5. `tests/scenarios/look-<key>.lua` and `tests/mutations/look-<key>.py` (model:
   `look-lightbringer.*`, `look-glass.*`): what this look promises beyond what
   every look does. Every scenario name starts `look-<key>:`.
6. The shared lists that name every look: `tests/scenarios/looks.lua`,
   `hunt35-effects.lua`, `hunt37-effects.lua`, `hunt38-picker.lua`,
   `hunt38-shared.lua`, `hunt40-layout.lua`, `perf-budget.lua`,
   `options-appearance.lua`, `selftest-launch.lua` (its count of cards),
   `tools/make-screenshots.py`; `Looks.roundAlways` in `Looks/Looks.lua` when
   the look cuts its icon round whatever the switch says.
7. `python tools/make_card_cutouts.py` (the combat prompt's cards), then
   `python tools/make_look_previews.py`, whose check reads the cards too. A look with
   art measured on its words, or shown only while somebody is owed, leaves it out of
   the card (`LEFT_OUT` there).
8. Docs: `CHANGELOG.md` under `## Unreleased` (for players, naming the Warcraft
   source), the README's list of looks, `STATUS.md` (what only the game can
   say), the file map (`.claude/docs/file-map.md`), the
   listings in `.github/` (the count of looks and the new one's line).
9. Checks, sparing the machine (`--jobs 2`, one suite at a time): the look's
   own scenario file, `looks-alpha.lua` and `looks-read.lua` (add the key to
   both lists), `python tools/audit_look_contrast.py --check` (add the key to
   its `LOOKS`), then `python tools/check.py --lint --flavours --anchors
   --jobs 2`, then `python tests/selftest.py --only "look-<key>" --jobs 2`.
10. GIFs of the five moments for the author: `python tools/look_gif.py --all
    <key> DIR`.

Removing a look: give it `fallback = "<another key>"` in the registry rather
than deleting its key (a saved `style` must still draw something), take its
file and textures out, and its card goes with it.
