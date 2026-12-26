# Mutations for the Neon look of the combat cards (Modules/Combat/MomentsCard.lua,
# Moments.lua's CardSize and Place, Init.lua's repair, the two controls in
# Modules/Combat/Options.lua). Caught by tests/scenarios/combat-neon.lua; each
# undoes one rule.

S = "runscenarios.py"
CARD = "Modules/Combat/MomentsCard.lua"
MOM = "Modules/Combat/Moments.lua"
OPT = "Modules/Combat/Options.lua"
INIT = "Modules/Combat/Init.lua"

mutate(MOM,
       "\t\treturn iw, ih, scale\n",
       "\t\treturn w, h, scale\n",
       "combat-neon: the card is not a square",
       expect="combat-neon: the card is a square of the slider's height", script=S)

mutate(CARD,
       "\tcard.shot:SetBlendMode(sq.light and \"ADD\" or \"BLEND\")\n",
       "\tcard.shot:SetBlendMode(\"BLEND\")\n",
       "combat-neon: the frame is not ADD blended",
       expect="combat-neon: the painted frame is the neon texture", script=S)

mutate(CARD,
       "\tOver(card.shot, card.anchor, inner, side, x, y)\n",
       "\tcard.shot:SetAllPoints(card.anchor)\n",
       "combat-neon: the frame stops at the square, its bloom cut",
       expect="combat-neon: the painted frame is the neon texture", script=S)

mutate(CARD,
       "r = (x + side) / w, b = (y + side) / h,",
       "r = 0.5, b = (y + side) / h,",
       "combat-neon: the icon does not fill the square",
       expect="combat-neon: the painted frame is the neon texture", script=S)

mutate(CARD,
       "\tif not Card.NeonText() then return { w = box, h = box, x = edge",
       "\tif false then return { w = box, h = box, x = edge",
       "combat-neon: the words show without the toggle",
       expect="combat-neon: the name and reason sit beside the square only with the toggle", script=S)

mutate(CARD,
       "\t\tlocal w = box + WORDS_WIDE\n",
       "\t\tlocal w = box\n",
       "combat-neon: the card is not wider with the words",
       expect="combat-neon: the name and reason sit beside the square only with the toggle", script=S)

mutate(MOM,
       "\tlocal dx, dy = W + gap, 0\n",
       "\tlocal dx, dy = H + gap, 0\n",
       "combat-neon: the row steps by the card's height, not its width",
       expect="combat-neon: the row's spacing uses the square's width", script=S)

mutate(CARD,
       "\tif slot.neon then return PulseIcon(slot, on, level, steady) end\n",
       "\tif slot.neon then return PulseIcon(slot, true, level, steady) end\n",
       "combat-neon: the glow pulses on a dark card",
       expect="combat-neon: the glow pulses only while the card is lit", script=S)

mutate(CARD,
       "\tlocal quiet = level == \"none\" or steady\n",
       "\tlocal quiet = steady\n",
       "combat-neon: the glow pulses with the alert off",
       expect="combat-neon: the glow pulses only while the card is lit", script=S)

mutate(CARD,
       "strong and sq.strongLow or sq.low, strong",
       "strong and sq.strongLow or 0.1, strong",
       "combat-neon: the pulse dips to near nothing",
       expect="combat-neon: the glow pulses only while the card is lit", script=S)

mutate(CARD,
       "\tlocal quiet = level == \"none\" or steady\n",
       "\tlocal quiet = level == \"none\" or steady\n\tslot.button:SetAttribute(\"type1\", nil)\n",
       "combat-neon: the glow writes on the secure button in a fight",
       expect="combat-neon: the glow pulses only while the card is lit", script=S)

mutate(CARD,
       "\tif key == \"same\" or Card.IsSquare(key) then return true end\n",
       "\tif key == \"same\" then return true end\n",
       "combat-neon: Neon is reset to the Manners look",
       expect="combat-neon: an unknown look still falls back", script=S)

mutate(CARD,
       "\treturn type(key) == \"string\" and Looks.Allowed()[key] == true\n",
       "\treturn true\n",
       "combat-neon: an unknown look is kept",
       expect="combat-neon: an unknown look still falls back", script=S)

mutate("Core.lua",
       "alert = \"pulse\", alertSound = false, neonText = false,",
       "alert = \"pulse\", alertSound = false, neonText = true,",
       "combat-neon: the name beside the icon is on by default",
       expect="combat-neon: an unknown look still falls back", script=S)

mutate(OPT,
       "width = \"full\", hidden = function() return Off() or not SquareLook() end,\n",
       "width = \"full\", hidden = Off,\n",
       "combat-neon: the name toggle shows with every look",
       expect="combat-neon: the controls", script=S)

mutate("Modules/Combat/Options.lua",
       "type(value) == \"string\" and (ns.Looks.COMBAT_ONLY[value] or ns.Looks.Allowed()[value]) and value or \"same\"",
       "type(value) == \"string\" and ns.Looks.Allowed()[value] and value or \"same\"",
       "combat-neon: choosing Neon in the gallery sets nothing",
       expect="choosing Neon in the gallery did not set the look", script=S)

# --- Neon is a look of the gallery, on the Icons shelf, and never the Manners prompt's ---
LOOKS = "Looks/Looks.lua"
CARD = "Modules/Combat/MomentsCard.lua"

mutate(LOOKS,
       "\tif withCombat then\n",
       "\tif true then\n",
       "combat-neon: the Manners prompt's gallery lists Neon",
       expect="the Manners prompt's gallery lists Neon", script=S)
mutate(OPT,
       "\tlocal values, sorting = ns.Looks.Choices(true)\n",
       "\tlocal values, sorting = ns.Looks.Choices()\n",
       "combat-neon: the combat prompt's look list has no Neon",
       expect="Neon is not in the gallery", script=S)
mutate("Options/Window/WidgetsTheme.lua",
       "\t\tlocal _, values = ns.Looks.Choices(combat)\n",
       "\t\tlocal _, values = ns.Looks.Choices(false)\n",
       "combat-neon: the window's combat gallery draws no Neon card",
       expect="the combat prompt's gallery has no Neon card", script=S)
mutate(CARD,
       "\tslot.tag:SetPoint(\"TOPRIGHT\", mark, \"TOPLEFT\", x + side - 4 * k, -y - 3 * k)\n",
       "",
       "combat-neon: the PREVIEW tag floats at the card's far right",
       expect="the tag is not pinned to the icon square", script=S)
mutate(CARD,
       "\tslot.tag:SetPoint(\"TOPRIGHT\", slot.mark, \"TOPRIGHT\", -4, -3)\n",
       "",
       "combat-neon: the PREVIEW tag stays on the square with another look",
       expect="the tag did not go back to the card's right", script=S)
mutate(LOOKS,
       "\ticon = { \"neon\", \"halo\", ",
       "\ticon = { \"halo\", ",
       "combat-neon: Neon is on no shelf of its own",
       expect="Neon is not on the Icons shelf", script=S)
