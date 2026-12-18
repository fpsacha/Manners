# The Achievements page's heraldry (sources)

Paintings made with an image model in December 2026, in the style of a classic
fantasy MMO's own item icons: a bold dark outline, a few tones of hand-painted
shading, light from the upper left, each on a perfectly flat slate.
`python tools/make_achievement_textures.py` cuts them out and writes
`Modules/Achievements/Textures/*.tga`, which is what ships, and with that module
alone; this folder does not ship.

| File | What it is |
|---|---|
| `ranks/rank01.jpg` to `rank12.jpg` | the crests of the twelve ranks, Newcomer's plain wooden shield to Soul of Courtesy's crowned and winged one |
| `pieces/none.jpg`, `bronze.jpg`, `silver.jpg`, `gold.jpg` | the frame round an achievement's icon: nothing reached, then the three metals |
| `pieces/veiled.jpg` | the covered, sealed shield of a hidden moment |
| `pieces/emblems.jpg` | the emblems of Gratitude, Generosity, Fellowship, Courtesy and Devotion, on one sheet |
| `pieces/calling.jpg` | the emblem of Your Calling, cut to grey so a class colour tints it |
| `pieces/banner.jpg` | the notice's ribbon with its shield |
| `pieces/pin.jpg` | the star of a pinned achievement |
| `pieces.json` | written by the tool: where the openings lie, where the banner's words go |

To change one, replace its picture here and run the tool; never edit a texture.
A crest with dark metal the slate's own colour needs its points named in the
tool's `PAINT`, or they are cut out as gaps.
