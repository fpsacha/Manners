# Helping with Manners

Thank you. Three ways, the easiest first.

## Something went wrong

In the game, press **Report a bug** on *Diagnostics* (`/manners`, or `/manners bug`). It gives you a
link to a form that is already filled in, and a report to paste into it, with every player's name left
out. A press of **Mark this moment** the second something goes wrong helps the most.

An idea? Open an issue and say what you were doing in the game when you missed it, or bring it to the
[Discord](https://discord.gg/JHc8YSDvur).

## A line reads wrong in your language

Open an issue with your language, the line as the game shows it, and how you would say it. That is
enough. To change it yourself, find the line in `Locales/<your language>.lua` and edit the text after the
`=`. Keep every `%s`, `%d`, `{name}` and `|cff...|r`, in the same order. Names of spells, items and places are the
ones your game client uses.

## Code

- Manners is Lua 5.1 and runs on five game clients. `Libs/` is fetched when a release is built, so a
  checkout does not load in the game: install a release and copy your changed files over it.
- The checks need Python and one package: `python -m pip install lupa`.

```
python tools/lint.py                               every file compiles, in a few seconds
python tests/runscenarios.py --file <name>.lua     one file of tests/scenarios
python tests/validate.py                           what a review would ask for
```

- One change in each pull request, with a scenario in `tests/scenarios/` that fails without it.
- Every line a player reads is `L["..."]`, in plain English. Translations can follow in the review.
- Manners stays small: it returns buffs, buffs your group and passers-by, and says thank you. Anything
  new starts off, with its own switch in the options. For something bigger, open an issue first.

[CLAUDE.md](../CLAUDE.md) and [.claude/docs/](../.claude/docs/) hold the design and the rules of the game's
secure buttons, [tests/README.md](../tests/README.md) the tests.
