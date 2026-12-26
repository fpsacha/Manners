# Mutations for the icon looks of the combat cards, a card's own size, the space between
# cards, the wheel of the move mode and the colour of the glow. Caught by
# tests/scenarios/combat-icons.lua; each undoes one rule.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
CARD = "Modules/Combat/MomentsCard.lua"
MOM = "Modules/Combat/Moments.lua"
P = "combat-icons: "
LAID = P + "every icon look holds its icon and its frame on the card"
SIZE = P + "a card's own size"
GAP = P + "the space between the cards"
WHEEL = P + "the wheel over a card"
GLOW = P + "a lit card's glow"
MOVES = P + "a lit card lands once"
MENDED = P + "settings gone wrong are mended"

mutate(CARD, "SOLID_ICON / (frame.hi - frame.lo) * FRAME_FILL\n", "SOLID_ICON\n",
       P + "a frame laps over the card beside it", expect=LAID, script=S)
mutate(CARD, "round = sq.round, mask = sq.at.mask }", "round = nil, mask = sq.at.mask }",
       P + "a square icon pokes out of a round frame", expect=LAID, script=S)
mutate(CARD, "l = right and box + WORDS_GAP or 0.08,", "l = box + WORDS_GAP,",
       P + "words on the left are written on the right", expect=LAID, script=S)
mutate(CARD, "\tlocal top = side == \"above\" and 0 or box\n", "\tlocal top = box\n",
       P + "words above are written under", expect=LAID, script=S)
mutate("Looks/IconFrames.lua", "\tdragon = { lo = 0.2515,", "\tdragon = { lo = 0.2015,",
       P + "a frame's opening is not where its icon is", expect=LAID, script=S)

mutate(MOM, "\tif key ~= nil then percent = percent * Moments.SizeOf(key) end\n", "",
       P + "a card's own size does nothing", expect=SIZE, script=S)
mutate(MOM, "\t\t\tW, H = math.max(W or 0, size[1]), math.max(H or 0, size[2])\n", "\t\t\tW, H = W or size[1], H or size[2]\n",
       P + "the row makes no room for a bigger card", expect=SIZE, script=S)
mutate(MOM, "\t\tlocal x, y = JustClear(slot, ox, oy)\n", "\t\tlocal x, y = ox, oy\n",
       P + "a dragged card grows over its neighbour", expect=SIZE, script=S)
mutate(MOM, "\tif InCombatLockdown() or not (factor and db and", "\tif not (factor and db and",
       P + "a card is resized in a fight", expect=SIZE, script=S)
mutate(MOM, "\tdb.moments.sizes = nil\n", "",
       P + "Reset all keeps the cards' own sizes", expect=SIZE, script=S)

mutate(MOM, "tonumber(db.moments.gap) or ROW_GAP\n", "ROW_GAP\n",
       P + "the space between the cards does nothing", expect=GAP, script=S)

mutate("Prompt/Move.lua", "\tif not (spec and spec.scaleSet) or not open or drag", "\tif not (spec and spec.scaleSet) or drag",
       P + "the wheel sizes a card out of the move mode", expect=WHEEL, script=S)
mutate("Prompt/Move.lua", "\tMover.Checkpoint(true)\n\tspec.scaleSet(value)\n", "\tspec.scaleSet(value)\n",
       P + "a size cannot be undone", expect=WHEEL, script=S)
mutate("Modules/Combat/Placement.lua", "\t\tm.sizes, m.cardSize = CopyFlat(d.sizes), d.cardSize\n", "",
       P + "Undo forgets the sizes", expect=WHEEL, script=S)
mutate("Prompt/MoveBar.lua", "\tlocal sized = spec.scaleSet ~= nil\n", "\tlocal sized = isPrompt\n",
       P + "a card's panel has no size slider", expect=WHEEL, script=S)

mutate(CARD, "\tslot.card.icon:SetDrawLayer(\"OVERLAY\", 3)\n", "",
       P + "the stand-in icon of the picture lights up over the spell's", expect=GLOW, script=S)
mutate(CARD, "\tcard.icon:SetDrawLayer(\"ARTWORK\", 3)\n", "",
       P + "the icon stays over an icon look's frame", expect=GLOW, script=S)
mutate(CARD, "self_defense = \"red\"", "self_defense = \"gold\"",
       P + "a defence glows like an interrupt", expect=GLOW, script=S)
mutate(CARD, "\tif Card.GLOWS[glow] then return Card.GLOWS[glow], true end\n", "",
       P + "the colour picked does nothing", expect=GLOW, script=S)

mutate(CARD, "\t\tlocal lands = not quiet and (slot.neonLevel == nil or slot.neonLevel == \"dark\")\n", "\t\tlocal lands = false\n",
       P + "a frame does not land", expect=MOVES, script=S)
mutate(CARD, "\tlocal steady = lib and lib.FullEffects and not lib.FullEffects()\n\tif slot.neon", "\tlocal steady = false\n\tif slot.neon",
       P + "calm effects do not still an icon card", expect=MOVES, script=S)
mutate(CARD, "\tslot.spin:Stop()\n\tslot.flareSpin:Stop()\n\tslot.halo:Hide()\n", "\tslot.flareSpin:Stop()\n\tslot.halo:Hide()\n",
       P + "a dark frame goes on turning", expect=MOVES, script=S)
mutate(CARD, "\tif sq.light then\n\t\tif not neon:IsPlaying()", "\tif true then\n\t\tif not neon:IsPlaying()",
       P + "a solid frame fades as it breathes", expect=MOVES, script=S)

INIT = "Modules/Combat/Init.lua"
mutate(INIT, "\t\tif Card and not Card.SIDES[moments.wordsSide] then moments.wordsSide = \"right\" end\n", "",
       P + "a side nobody can pick is kept", expect=MENDED, script=S)
mutate(INIT, "\t\t\tmoments.glow = \"own\"\n", "",
       P + "a glow nobody can pick is kept", expect=MENDED, script=S)
mutate("Core.lua", "\t{ \"moments\", \"gap\", 0, 60 },\n", "",
       P + "a gap off the slider is kept", expect=MENDED, script=S)
mutate(INIT, "if type(key) ~= \"string\" or type(size) ~= \"number\" or size ~= size then moments.sizes[key] = nil end", "",
       P + "a size that is no number is kept", expect=MENDED, script=S)

# --- what the review found ---
mutate("Prompt/Move.lua", "EnableMouseWheel(on and frame.mover ~= nil and", "EnableMouseWheel(frame.mover ~= nil and",
       P + "the cards' spot keeps the wheel from the camera", expect=P + "out of the move mode", script=S)
mutate(MOM, "\tplacedSize = moments.cardSize\n", "",
       P + "sizing the one spot ends its move", expect=P + "the box of one spot", script=S)
mutate(MOM, "from.py == own.y then ox, oy = from.x, from.y end\n", "from.py == own.y then end\n",
       P + "a card grown and shrunk stays pushed aside", expect=P + "a card grown and shrunk", script=S)
mutate(MOM, "\tif Layout.AttachGet(key) and type(m.places) == \"table\" then\n", "\tif false then\n",
       P + "an attached card grows over its neighbour", expect=P + "a card grown and shrunk", script=S)
mutate("Prompt/MoveBar.lua", "\t\tlocal at = spec.where()\n\t\tpanel.x:SetText", "\t\tlocal at = { 0, 0 }\n\t\tpanel.x:SetText",
       P + "the place beside the slider goes stale", expect=P + "the size slider", script=S)
mutate("Prompt/MoveBar.lua", "\tif type(left) == \"number\" and type(top) == \"number\" then\n", "\tif false then\n",
       P + "the panel moves with the card it sizes", expect=P + "the size slider", script=S)
mutate("Options/Window/WidgetsTheme.lua", "\tif ns.Looks.COMBAT_ONLY[card.key] then x, w = (w - h) / 2, h end\n", "",
       P + "a gallery icon spills out of its frame", expect=P + "the gallery's icon", script=S)
