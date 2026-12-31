# The options window's examples: tests/scenarios/menu-pictures.lua.
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
F = "Options/Window/WidgetsPictures.lua"
P = "menu-pictures: "


mutate(F, "\t\tif held then kit:Mark(false, x + 24, 58, 26) end\n", "",
       P + "a rule that is on is not crossed out", expect=P + "When I hold back crosses out", script=S)

mutate(F, "kit:Mark(not (mana and i == 3 and On(\"who.relevantOnly\")), x + 26, 46, 22)", "kit:Mark(not (mana and i == 3), x + 26, 46, 22)",
       P + "the warrior is turned down whatever the switch says", expect=P + "Buffs I give turns the warrior down", script=S)

mutate(F, "\t\tkit:Mark(false, 312, 72, 28)\n", "",
       P + "a silent character is drawn talking", expect=P + "Words says what is said", script=S)

mutate(F, "\treturn PEOPLE[side] or PEOPLE.Alliance\n", "\treturn PEOPLE.Alliance\n",
       P + "a human buffs a Horde player", expect=P + "the face of the player", script=S)

mutate(F, "\tif who == \"me\" and type(SetPortraitTexture) == \"function\" then\n", "\tif false then\n",
       P + "the player wears somebody else's face", expect=P + "the face of the player", script=S)

mutate("Options/Window/WidgetsCards.lua", "\tns.WindowPictures.Grey(self.art, off or self.box ~= nil and not self.on)\n", "",
       P + "a card that is off keeps its colours", expect=P + "a card that is off loses its colours", script=S)


mutate(F, "\tused.BACKGROUND, used.BORDER, used.ARTWORK, used.OVERLAY, used.words, used.plates = 0, 0, 0, 0, 0, 0\n",
       "\tused.BACKGROUND, used.BORDER, used.ARTWORK, used.OVERLAY, used.words, used.plates = 0, 0, #kit.pool.ARTWORK, 0, 0, 0\n",
       P + "every drawing makes its pieces anew", expect=P + "drawn again and again", script=S)


mutate(F, "\tt:SetTexture(\"Interface\\\\Buttons\\\\WHITE8X8\")\n", "",
       P + "a flat piece has no file, and the game draws nothing", expect=P + "every piece shown has a file", script=S)

mutate(F, "\tfs:SetHeight(0)\n", "",
       P + "a name keeps the height of the bubble before it", expect=P + "every piece shown has a file", script=S)

mutate(F, "FirstOf(speech.phrases) or ", "",
       P + "a line of the player's own is drawn as the set's", expect=P + "Words says what is said", script=S)


mutate("Options/Window/WidgetsCards.lua", "\tif self.stale or not self.art.drawn then\n", "\tif true then\n",
       P + "a drag draws the cards again", expect=P + "a drag of the window's grip", script=S)

mutate(F, "\tkit:Face(buff and \"anna\" or \"me\", 262, 102, 76)\n", "\tkit:Face(\"anna\", 262, 102, 76)\n",
       P + "a hunter's press goes to Anna", expect=P + "a class with no buff for others", script=S)
