# Manners: product context

register: product

## Product purpose

Manners is a World of Warcraft addon (WoW Forever, Classic Era, Burning
Crusade Classic, Mists of Pandaria Classic, retail) that returns buffs. It
notices who buffed you, works out what you owe, and puts one secure button,
*the prompt*, on screen: one press targets them, casts, and hands your target
back. It also offers your group, people who ask in chat, passers-by missing
your buff, your own buffs, resurrections, cures and a mage's or warlock's
services. The game lets no addon cast on its own, so Manners decides and the
player presses.

The options window, *the menu*, is where all of that is tuned: about 580
controls over 16 pages today, from a single on switch to per-service rules.

## Users

- **The everyday buffer.** A priest, mage, paladin or druid levelling or
  running dungeons who wants favours returned without hunting nameplates.
  Opens the menu once to set it up, then rarely. Wants the defaults to be
  right and two questions to be enough.
- **The tinkerer.** Plays one character for months, adjusts who comes first,
  which blessing each class gets, what is said, where it is quiet. Opens the
  menu between pulls for thirty seconds to change one thing and close it.
- **The roleplayer.** Cares about what their character says and how the
  prompt looks; picks a look, writes lines, tunes In character.

All of them use it in-game, mid-session, often in a dim room, with the game
paused around them only figuratively: a pull can start any moment. Many play
at 1080p with the UI scaled down, so small text is a real cost.

## Tone

Warm, plain, a little courteous, never cute. Settings are named for what the
player sees happen ("Hide the prompt while I'm mounted"), never for the
mechanism. Sentences, not jargon. British spelling as the addon uses it.

## Principles

1. **Manners stays small.** Nothing new is ON by default; a feature beyond
   returning and giving buffs ships off or in an optional module.
2. **One place per question.** A setting lives where a player would look for
   it, once. Cities, dungeons and battlegrounds are one view, not five pages.
3. **Lists, then detail.** Repeated things (buffs, services, own buffs,
   combat actions) are a list of rows with an icon, a summary and a switch;
   their settings open beside or under the row, never repeated in full for
   each.
4. **Say what is happening now.** The menu opens on the live state (who is
   next, why the prompt is empty), not on a wall of switches.
5. **Parity first.** A redesign keeps every saved setting and its meaning; it
   may add better ways to set them (a matrix, a "use for all"), never drop one.
6. **Never name another addon** in the menu, the listings or the code.

## Anti-references

- A generic AceConfig tree: a long column of checkboxes and grey paragraphs,
  every control at the same weight.
- A web dashboard dropped into the game: big rounded cards, hero numbers,
  gradients, glassy panels.
- Ornate fantasy chrome that costs legibility: parchment behind text, display
  fonts on labels, gold on everything.

## Constraints

- Lua 5.1 in the game's frame system; the options window is not secure, but
  some settings cannot take effect in a fight and must say so.
- Nine languages (English, German, Spanish, French, Italian, Korean,
  Brazilian Portuguese, Simplified and Traditional Chinese): German labels run
  about 30% longer; Korean and Chinese use the client's own font.
- Five clients with different spells and classes: a page shows only what this
  character and client can use.
- The window must fit 1100 x 720 at the default UI scale and stay usable down
  to 900 x 640.
