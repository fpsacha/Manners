# Third-party notices

Manners bundles the libraries below. They are **not** covered by the addon's own
MIT licence — each keeps its own terms, reproduced or linked here.

The release workflow builds the package with the BigWigs packager, and
`.pkgmeta` has it pull these from their upstream repositories at build time,
each at the version named there, rather than redistributing copies from this project.

| Library | Author(s) | Licence |
|---|---|---|
| LibStub | Kaelten, Cladhaire, ckknight, Mikk, Ammo, Nevcairiel, joshborke | Public domain |
| CallbackHandler-1.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceAddon-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceEvent-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceTimer-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceConsole-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceDB-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceDBOptions-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceGUI-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| AceConfig-3.0 | Ace3 Development Team | BSD-style (Ace3) |
| LibSharedMedia-3.0 | Elkano | **LGPL v2.1** |
| LibDataBroker-1.1 | tekkub | BSD |
| LibDBIcon-1.0 | Rabbit | BSD-style |
| LibRangeCheck-3.0 | mitch0, WoW UI Dev Community | MIT |

## LibSharedMedia-3.0 — LGPL v2.1

This is the one copyleft dependency. LGPL v2.1 permits distribution alongside a
differently-licensed addon provided the library itself remains under the LGPL
and its source is available. Both hold here: the library ships as readable Lua,
unmodified, and its upstream is linked in `.pkgmeta`. Do not modify the bundled
copy without also publishing those changes under the LGPL.

Full text: https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html

## Ace3

Ace3 is distributed under a BSD-style licence permitting use, modification and
redistribution with attribution. Full text and source:
https://www.wowace.com/projects/ace3

## Fonts

The four fonts in `Fonts\`, offered for the prompt's text, are free fonts
shipped unmodified, each under the **SIL Open Font License 1.1** with its full
text beside it. They are not covered by the addon's MIT licence.

| Font | File | Copyright | Licence file |
|---|---|---|---|
| Cinzel | `Cinzel.ttf` | 2020 The Cinzel Project Authors | `OFL-Cinzel.txt` |
| Alegreya | `Alegreya.ttf` | 2011 The Alegreya Project Authors (Huerta Tipográfica) | `OFL-Alegreya.txt` |
| MedievalSharp | `MedievalSharp.ttf` | 2011 wmk69, Reserved Font Name "MedievalSharp" | `OFL-MedievalSharp.txt` |
| IM Fell English | `IMFellEnglish.ttf` | 2010 Igino Marini | `OFL-IMFellEnglish.txt` |

The licence lets them be bundled and redistributed with other software, never
sold on their own. A modified copy may not keep a Reserved Font Name.

Full text: https://openfontlicense.org

## Game assets

Spell icons and other textures the addon shows from the game (the icon of the
buff on the prompt, for example) are Blizzard Entertainment's, used from the
client's own files through the public addon API. None are redistributed with
this package.

The pictures in `Textures\` and in the modules' own `Textures` folders are this
project's own and ship under the addon's MIT licence: the logo, the seal, the
looks, the page icons and the achievement emblems, painted for Manners with an
image model and cut to size by the scripts in `tools/`, and a few plain lights
and edges the scripts draw.
