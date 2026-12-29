# Mutations for the art of the looks in the game: tests/scenarios/third-art-game.lua,
# where each fault of the pass of 22 December 2026 has its scenario.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one fault back
# and names the scenario that objects.

T = "third-art-game: "


def _t(file, old, new, label, expect):
    mutate(file, old, new, T + label, expect=T + expect, script="runscenarios.py")


# ------------------------------------------------ painted or drawn
_FIRE = "the Death Knight's fire is the painted one"
_t("Looks/Ebon.lua", '\tself.flame:SetTexture(ART .. "PaintFlame")\n', "", "the drawn fire on the painted skull", _FIRE)
_t("Looks/Ebon.lua", '\tself.flame:SetTexture(ART .. "Flame")\n\tself.heart:SetTexture(ART .. "Flame")\n', "",
   "the painted fire stays in Earlier art", _FIRE)
_ICE = "the Frost Mage's painting has two crystals of ice"
_t("Looks/Frost.lua", "\t\tt:SetShown(not painted or i <= PAINTED_FLAKES.up)\n", "", "a third crystal on the painting", _ICE)
_t("Looks/Frost.lua", "\tself:PlaceGrowth(showIcon, above, true)\n", "\tself:PlaceGrowth(showIcon, above)\n",
   "drawn snowflakes on the painting", _ICE)
_VINE = "the Druid's painted vine starts past the painted flower"
_t("Looks/Wild.lua", "\tif g and showIcon then x0 = x0 + PAINT.from * g.unit end\n", "", "the vine lies on the painted flower", _VINE)
_t("Looks/Wild.lua", "g and PAINTED_BLOSSOM[i] or", "g and PAINTED_BLOSSOM[1] or", "one blossom three times", _VINE)

# ------------------------------------------------ colour
_DARK = "on the painting the Druid's water and the Gearworks' dial are the reason's colour held dark"
_t("Looks/Wild.lua",
   "\tif ns.Looks.Painted.On(self) then r, g, b = r ^ PAINT.deep * PAINT.water, g ^ PAINT.deep * PAINT.water, b ^ PAINT.deep * PAINT.water end\n",
   "", "the water a flat yellow band", _DARK)
_t("Looks/Gearworks.lua", "Colour(self.dial, cr ^ d * k, cg ^ d * k, cb ^ d * k)", "Colour(self.dial, cr, cg, cb)",
   "the dial a flat yellow band", _DARK)
_SOOT = "the Warchief's words lie on the painted well's own colour"
_t("Looks/Warchief.lua", '(painted and "PaintSoot" or "Soot")', '"Soot"', "a black box behind the words", _SOOT)
_t("Looks/Warchief.lua", "\t\t\t\t\tr, g, b = grey, grey, grey\n", "", "a violet patch on the grey of a fight", _SOOT)
_t("Looks/Warchief.lua", "\t\t\t\tColour(t, 1, 1, 1)\n", "", "the drawn soot keeps the painted well's colour", _SOOT)

# The larger icon must not push what lies round it out of the painted socket.
mutate("Looks/Wild.lua", "\tself.circle = g.socketR / PAINT.pool\n", "\tself.circle = g.iconSize * CIRCLE_SCALE / ICON_FRAME\n",
       T + "the water over the painted wreath", expect="painted-wild: the icon sits in the socket", script="runscenarios.py")
mutate("Looks/Gearworks.lua", "\tlocal gz = 2 * g.socketR * PAINT.dial / DIAL_OUT\n", "\tlocal gz = iconSize / ICON_FRAME\n",
       T + "the dial over the painted brass", expect="painted-gearworks: the icon sits in the socket", script="runscenarios.py")

# ------------------------------------------------ the icon
_ROUND = "the Hunter's icon is round in its painted porthole"
_t("Looks/Leather.lua", "(p.roundIcon or ns.Looks.Painted.On(self)) and true or false", "p.roundIcon and true or false",
   "a square icon in the porthole", _ROUND)
_t("Looks/Looks.lua", "Looks.roundPainted = { leather = true, warchief = true }", "Looks.roundPainted = { warchief = true }",
   "Round the icon off live where it changes nothing", _ROUND)
_t("Looks/Looks.lua", " and not Looks.EarlierShown(look.key))", ")", "the switch greyed in Earlier art", _ROUND)
_t("Looks/Painted.lua", "2 * g.socketR * (reach or 1), size * scale", "2 * g.socketR, size * scale",
   "a large icon covers the water and the dial", "at the largest Icon size the Druid's water")
_LIGHT = "the light round the icon reaches as far on every side: "
_t("Prompt/Panel.lua", "PlaceHalo(R.glowHalo, R.glowFrame, reach, reach, gap,", "PlaceHalo(R.glowHalo, R.glowFrame, reach, reach + 3, gap,",
   "Framed's light taller than it is wide", _LIGHT + "framed")
_t("Prompt/Panel.lua", "PlaceHalo(R.glowHalo, R.glowFrame, reach, reach, outer, roundSize, 0)",
   "PlaceHalo(R.glowHalo, R.glowFrame, reach, math.max(0, math.min(8, math.floor(limitV - half) - outer)), outer, roundSize, 0)",
   "Minimal's light two loose bars", _LIGHT + "minimal")

# ------------------------------------------------ the cards
_CARD = "the combat prompt's cards hold any words"
_t("tools/make_card_cutouts.py", "\tif look.backed and look.PlaceBacking then look:PlaceBacking(look.backMost) end\n", "",
   "Hairline's backing ends with the sample's words", _CARD)
_t("tools/make_card_cutouts.py", '"sootFrame", "crest", "crestGlow",', '"sootFrame", "crestGlow",',
   "the crest stands behind the Warchief's words", _CARD)

# ------------------------------------------------ Your Calling
_BOOK = "Your Calling's shield keeps its silver and its book"
_ART = "Modules/Achievements/Art.lua"
_t(_ART, "\tW.Colour(tex, T.white)\n\tif theme.tint", "\tW.Colour(tex, theme.tint and Art.Rgb(theme.colour) or T.white)\n\tif theme.tint",
   "the rim and the book in the class's colour", _BOOK + ", and its field alone has the class's colour: MAGE")
_t(_ART, "math.min(c[1], c[2], c[3]) > 0.9 and DUSK or c", "c", "a priest's shield white on white",
   _BOOK + ", and its field alone has the class's colour: PRIEST")
