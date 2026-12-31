# Pictures to upload at release

Neither CurseForge nor Wago takes pictures through its API, so the galleries
are filled by hand. This is the checklist: every file, in the order the gallery
shows them, with the title and the description to paste beside it. The order,
titles, descriptions and each picture's alt text live in one place,
`GALLERY` in `tools/make-screenshots.py`; this table and `.github/gallery.md`
follow it, and `tests/validate.py` fails when either does not. This file is not
shipped (`.pkgmeta` ignores `.github`).

The order tells the story a browsing player needs, first picture first: the
moment the addon is for (somebody buffed you, one press, your buff lands); who
is offered; the looks, still and moving; what else it does; the favour ledger;
the list; the fight cards; the options window and its first setup; a key, a bar or a controller; then languages, the
plain looks and the colour-blind palette.

Redraw them first if anything in the addon's look changed since the last
commit of this folder:

```
python tools/game_art.py D:/somewhere/art        # the client's own faces and icons, outside the repository
MANNERS_GAME_ART=D:/somewhere/art python tools/make-screenshots.py --strict
git status .github/media      # clean: the files here are what the addon draws
```

## Where

- **CurseForge**: project 1705364, the images of its gallery. Each picture
  takes the title and the description below (256 characters at most).
- **Wago**: addon `rNkgzlNa`, its screenshots. Where a picture takes one line
  only, use the title.

The same order on both, so the first picture a visitor sees is the moment the
addon is for. Replace the copies that are there rather than adding beside
them, and put them in this order even where a file name was there before: the
order changed with the new first picture.

The animated pictures are GIFs, 800 pixels wide. If a gallery refuses a GIF or
shows it still, leave it out there: one plays in the CurseForge description and
one in the README.

## The files, in order

| # | File | Title | Description |
|---|---|---|---|
| 1 | `manners-prompt.png` | Somebody buffed you. One press. | Somebody buffed you in passing, and Manners puts them on the prompt. Click it or press your key: they get your buff back, your own target comes straight back, and the favour is returned. |
| 2 | `manners-reasons.png` | Why somebody is on the prompt | Your target, somebody who buffed you, somebody who asked in chat (if you switch it on), your group, and passers-by missing your buff: each in its own colour, offered in that order. |
| 3 | `manners-looks.png` | Thirty-one looks to choose from | Eight of the thirty-one, the same favour drawn in each: Glass, the default, Letter, Ribbon, Warchief, Gearworks, Frost Mage, Druid and Paladin. Click a card under Prompt look to switch. |
| 4 | `manners-looks-class.png` | A look for every class | One for each class, and three for mages. Any character can wear any of them. |
| 5 | `manners-look-glass.gif` | The look you start with | Animated: somebody buffed you, you press, and light runs across the glass as your buff lands. |
| 6 | `manners-look-lightbringer.gif` | The Paladin look, as a buff lands | Animated: somebody buffed you, you press, and the sun of the Light flares round your spell. |
| 7 | `manners-look-stormcaller.gif` | The Shaman look, as a buff lands | Animated: somebody buffed you, you press, and chain lightning arcs from the totem to the standing stone. |
| 8 | `manners-more.png` | More than buffs | A resurrection for your group's dead, a cure for a poison, disease, curse or harmful spell, water, food or a portal for whoever asks in chat, and one polite whisper for a buff you are missing. Each has its own switch, and only the resurrection starts on. |
| 9 | `manners-yourself.png` | Your own buffs too | When your own armor or buff is missing, you come up on the prompt as "You": a mage's armor, your own Arcane Intellect, and a rogue's poison for the main hand once you switch it on. |
| 10 | `manners-ledger.png` | The favour ledger | Who buffed you, whether you returned it, and who you buffed without being asked. Open it from Home, or Shift-click the minimap button. |
| 11 | `manners-list.png` | Click any name | Switch on List the next few below (Prompt look, Waiting list) and every name under the prompt is a button, with the icon of the buff they would get. Left-click buffs that person, right-click skips them for now, shift-right-click never offers them again. |
| 12 | `manners-fight.png` | In a fight, only what you need | Pick your interrupt, a defensive, a dispel or a heal, and its card lights up when it is needed, with one word that says why. One click casts it. Eighteen painted frames, or a plain gold edge. Each card is off until you pick it. |
| 13 | `manners-options.png` | Every setting, in plain words | One window, a few pages, and pictures that say what each setting does. Click a card to switch it on or off, type a word to find a setting, and stay in the Simple view until you want more. |
| 14 | `manners-setup.png` | Set up one question at a time | A guided setup opens at your first login: who to buff, which key, a look, what your character says and where the button stands, then a press to practise. It opens again under Help, and changes only what you pick. |
| 15 | `manners-actionbar.png` | On a key, a bar or a controller | Bind Buff the prompted player to a key, or drop the Manners macro on any action bar slot: the slot shows the spell a press would cast, with its cooldown. A controller button bound the same way works too, and the prompt shows the button's picture. |
| 16 | `manners-languages.png` | In your language | English and eight translations, chosen by your game client: German, Spanish, French, Italian, Korean, Brazilian Portuguese, Simplified and Traditional Chinese. |
| 17 | `manners-looks-simple.png` | Or keep it plain | The quieter looks: Framed, Player frame, Toast, Arcane, Minimal, Ghost, Hairline, Pill, Slate, Outline and Luxe. |
| 18 | `manners-palette.png` | A palette for colour blindness | The five reason colours redrawn for red-green colour blindness, one setting away under Prompt look > Colour. |

## After

- Open each gallery signed out and look: every picture in the table (but for a
  GIF you left out), in this order, none cut, and none that is not in it.
- The project's icon is `icon-512.png` (`icon-64.png` is the small one; a
  1024 one comes from `python tools/make-icon.py --size 1024 --out PATH`). It
  is new: the candle lit from another's flame. Upload it as the avatar on
  CurseForge and Wago.
- The card a link to the repository shows is `social-preview.jpg`: on GitHub,
  Settings, General, Social preview, Edit. Once is enough.
- The description's own pictures come from
  `https://raw.githubusercontent.com/fpsacha/Manners/master/.github/media/`:
  they show once `master` holds this folder, with nothing to upload.
