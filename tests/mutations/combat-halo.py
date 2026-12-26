# Mutations for the Halo look of the combat cards, the second square look
# (Modules/Combat/MomentsCard.lua's SQUARE table and DressFrame, Moments.lua's
# CardSize, Looks/Looks.lua's Alarm shelf). Caught by tests/scenarios/combat-halo.lua;
# each undoes one rule. Neon's are in combat-neon.py.

S = "runscenarios.py"
CARD = "Modules/Combat/MomentsCard.lua"
MOM = "Modules/Combat/Moments.lua"
LOOKS = "Looks/Looks.lua"

mutate(CARD,
       "\tif key == \"same\" or Card.IsSquare(key) then return true end\n",
       "\tif key == \"same\" or key == Card.NEON then return true end\n",
       "combat-halo: Halo is not a valid look",
       expect="combat-halo: a valid look, a square", script=S)

mutate(MOM,
       "\tif Card.IsSquare(wears) then\n",
       "\tif wears == Card.NEON then\n",
       "combat-halo: Halo is not shown as a square",
       expect="combat-halo: a valid look, a square", script=S)

mutate(CARD,
       "\tlocal text = Card.NeonText()\n\tlocal at =",
       "\tlocal text = true\n\tlocal at =",
       "combat-halo: Halo shows its words without the switch",
       expect="combat-halo: a valid look, a square", script=S)

mutate(CARD,
       "\tif Card.NeonText() then return math.floor(h * TEXT_WIDE + 0.5) end\n\treturn h\n",
       "\treturn h\n",
       "combat-halo: Halo is not wider with its words",
       expect="combat-halo: a valid look, a square", script=S)

mutate(CARD,
       "\t\tfile = \"Interface\\\\AddOns\\\\Manners\\\\Textures\\\\Cards\\\\Card_halo\",\n",
       "\t\tfile = \"Interface\\\\AddOns\\\\Manners\\\\Textures\\\\Cards\\\\Card_neon\",\n",
       "combat-halo: Halo wears Neon's picture",
       expect="combat-halo: the painted frame is the halo texture", script=S)

mutate(CARD,
       "\tcard.shot:SetBlendMode(\"ADD\")\n",
       "\tcard.shot:SetBlendMode(\"BLEND\")\n",
       "combat-halo: Halo's frame is not ADD blended",
       expect="combat-halo: the painted frame is the halo texture", script=S)

mutate(CARD,
       "\tlocal fresh = not slot.neonOn or slot.sq ~= sq\n",
       "\tlocal fresh = not slot.neonOn\n",
       "combat-halo: a card changing between the square looks keeps the other's dimness",
       expect="combat-halo: the painted frame is the halo texture", script=S)

mutate(CARD,
       "\t\tdim = 0.35, low = 0.6, strongLow = 0.4, half = 1.1, strongHalf = 0.6,\n",
       "\t\tdim = 0.45, low = 0.6, strongLow = 0.4, half = 1.1, strongHalf = 0.6,\n",
       "combat-halo: a dark Halo card is not as dim as it should be",
       expect="combat-halo: the frame's alpha, dark, steady", script=S)

mutate(CARD,
       "\t\tdim = 0.35, low = 0.6, strongLow = 0.4, half = 1.1, strongHalf = 0.6,\n",
       "\t\tdim = 0.35, low = 0.6, strongLow = 0.4, half = 0.6, strongHalf = 0.6,\n",
       "combat-halo: Halo breathes at Neon's pace",
       expect="combat-halo: the frame's alpha, dark, steady", script=S)

mutate(CARD,
       "\t\tdim = 0.35, low = 0.6, strongLow = 0.4, half = 1.1, strongHalf = 0.6,\n",
       "\t\tdim = 0.35, low = 0.6, strongLow = 0.6, half = 1.1, strongHalf = 0.6,\n",
       "combat-halo: a strong alert breathes no deeper on Halo",
       expect="combat-halo: the frame's alpha, dark, steady", script=S)

mutate(CARD,
       "\t\tif level == \"none\" or steady then\n\t\t\tneon:Stop()\n",
       "\t\tif steady then\n\t\t\tneon:Stop()\n",
       "combat-halo: Halo breathes with the alert off",
       expect="combat-halo: the frame's alpha, dark, steady", script=S)

mutate(LOOKS,
       "\talarm = { \"neon\", \"halo\" },\n",
       "\talarm = { \"neon\" },\n",
       "combat-halo: Halo is on no shelf",
       expect="combat-halo: never a buff prompt's look", script=S)

mutate(LOOKS,
       "\talarm = { \"neon\", \"halo\" },\n",
       "\talarm = { \"halo\", \"neon\" },\n",
       "combat-halo: Halo comes before Neon on the shelf",
       expect="combat-halo: never a buff prompt's look", script=S)

mutate(LOOKS,
       "\tif withCombat then\n",
       "\tif true then\n",
       "combat-halo: the Manners prompt's gallery lists Halo",
       expect="combat-halo: never a buff prompt's look", script=S)

mutate("Options/Window/WidgetsTheme.lua",
       "file = COMBAT_PICTURE[key] end",
       "file = COMBAT_PICTURE.neon end",
       "combat-halo: the Halo card in the window shows Neon's painting",
       expect="combat-halo: never a buff prompt's look", script=S)

mutate("Modules/Combat/Options.lua",
       "hidden = function() return Off() or not SquareLook() end,\n",
       "hidden = function() return Off() or ns.db.profile.moments.look ~= \"neon\" end,\n",
       "combat-halo: the words switch hides for Halo",
       expect="combat-halo: never a buff prompt's look", script=S)

# --- it scales with the card ---
mutate(CARD,
       "\tlocal side = h / (inner.r - inner.l)\n",
       "\tlocal side = 50 / (inner.r - inner.l)\n",
       "combat-halo: the frame keeps one size whatever the card's",
       expect="combat-halo: the frame spans the square's side", script=S)

mutate(CARD,
       "\tOver(slot.hover, slot.inner, inner, side)\n",
       "\tslot.hover:SetAllPoints(slot.inner)\n",
       "combat-halo: the hover does not follow the card's size",
       expect="combat-halo: the frame spans the square's side", script=S)

mutate(CARD,
       "\tOver(slot.flare, slot.inner, inner, side)\n",
       "\tslot.flare:SetAllPoints(slot.inner)\n",
       "combat-halo: the flare does not follow the card's size",
       expect="combat-halo: the frame spans the square's side", script=S)
