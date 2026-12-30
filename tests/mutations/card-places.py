# Mutations for where the combat cards and the fight buttons are put:
# tests/scenarios/card-places.lua.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
CARDS = "card-places: no card covers another, the buff prompt or the screen's edge, wherever the prompt is"
MIXED = "card-places: cards of mixed sizes cover nothing and stay on the screen, wherever the prompt is"
FULL = "card-places: with no clear place left a card is still on the screen"
BIGLAST = "card-places: a card of twice the size after small ones finds a clear place"
WARDS = "card-places: the wards cover neither the cure, nor break free, nor the prompt, wherever those are"

# A card with a size of its own (the move's wheel): looked for with its own size, not the cell's.
