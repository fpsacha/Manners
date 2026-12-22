# The icon and the seal (sources)

- `manners-icon.jpg` (2048 square): a plate gauntlet tips its lit candle to light the
  candle in a bare hand; one favour, one flame. Painted with an image model in November
  2026; its prompt was not kept, so a new painting takes this picture as the one to
  follow. `python tools/make-icon.py` crops and scales it into the store avatar, the
  addon list's icon and the minimap button's. On 22 December 2026 four repaints meant to
  read better at 32 px were set beside it, and none did.
- `author-seal.jpg` (2048 square): the same two candles struck in a wax seal, painted
  from the icon on 22 December 2026. `python tools/make_author_seal.py` takes its flat
  ground away and writes `Textures/AuthorSeal.tga`.

This folder does not ship.
