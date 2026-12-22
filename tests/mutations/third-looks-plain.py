# The third bug pass of 21 December 2026, the looks (Looks/Looks.lua, Painted.lua,
# Plain.lua, Toast.lua, Luxe.lua, Arcane.lua, Ribbon.lua, Letter.lua): every fault
# put back has to be caught by the scenario that names it
# (tests/scenarios/third-looks-plain.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
LOOKS = "Looks/Looks.lua"
PAINTED = "Looks/Painted.lua"
PLAIN = "Looks/Plain.lua"

# ------------------------------------------------ the key
SHORT = "third-looks-plain: a key the client only has a long name for is written short"
mutate(LOOKS,
       "\t\treturn own and Cut(key, own)\n",
       "\t\treturn own\n",
       "third-looks-plain: the wheel's whole name on the keycap",
       expect="third-looks-plain: the wheel on a keycap clears the name and the count on every look", script=S)
mutate(LOOKS,
       "\t\t\tcutText = own:sub(1, #own - #long) .. word\n",
       "\t\t\tcutText = word\n",
       "third-looks-plain: a cut key loses its modifiers",
       expect=SHORT, script=S)
mutate(LOOKS,
       "\t\tif own:find(\"|\", 1, true) or Letters(own) <= LONG then return own end\n",
       "\t\tif own:find(\"|\", 1, true) then return own end\n",
       "third-looks-plain: a key short enough is rewritten all the same",
       expect="third-looks-plain: a key the client only has a long name for is written short", script=S)
mutate(LOOKS,
       "\t})[part] or part:gsub(\"^BUTTON(%d+)$\", \"M%1\"):match(\"^M%d+$\")\n",
       "\t})[part]\n",
       "third-looks-plain: a twelfth mouse button spelled out",
       expect=SHORT, script=S)
mutate(PAINTED,
       "\t\t\tPainted.FitKey(self)\n",
       "",
       "third-looks-plain: a controller's two buttons spill off the keycap",
       expect="third-looks-plain: a key wider than its keycap is written smaller", script=S)
mutate(PAINTED,
       "\tlocal label = text == art.keyCut and art.keyLabel or text\n"
       "\tlocal glyphs",
       "\tif art.keyCut then return end\n\tlocal label = text\n"
       "\tlocal glyphs",
       "third-looks-plain: the next key keeps the last one's small letters",
       expect="third-looks-plain: a key wider than its keycap is written smaller", script=S)
mutate(PAINTED,
       "\tlocal font = art and art.g and art.keyFont\n",
       "\tlocal font = art and art.on and art.keyFont\n",
       "third-looks-plain: Luxe put on again fits its key to a painting not laid yet",
       expect="third-looks-plain: a key wider than its keycap is written smaller", script=S)
mutate(PAINTED,
       "\tlocal grow = math.max(1, KEY_LEAST / d.keycap.w)\n",
       "\tlocal grow = 1\n",
       "third-looks-plain: Paladin's keycap as small as it is painted",
       expect="third-looks-plain: every painted keycap is wide enough to read", script=S)
mutate(PAINTED,
       "\tlocal keyX = d.keycap.x + (keyW - d.keycap.w) / 2\n",
       "\tlocal keyX = d.keycap.x\n",
       "third-looks-plain: a grown keycap over the end ornament",
       expect="keycap moved over the end ornament", script=S)

# ------------------------------------------------ where the lines end
for style in ("slate", "toast", "ribbon", "letter"):
    mutate(PAINTED,
           "\tif art.data.band or (art.keyFits ~= false and Looks.KeyWanted(look) and Looks.BoundKey() ~= nil) then\n",
           "\tif true then\n",
           "third-looks-plain: %s's lines stop short of an empty place" % style,
           expect="third-looks-plain: %s's lines take the keycap's place while there is none" % style, script=S)
mutate(PAINTED,
       "\t\t\t\tif x ~= art.lineEnd then\n",
       "\t\t\t\tif false then\n",
       "third-looks-plain: a key bound since leaves the lines under its keycap",
       expect="third-looks-plain: slate's lines take the keycap's place while there is none", script=S)
mutate("Prompt/Text.lua",
       "\tlocal least = fit.least[fs] or math.max(7, math.floor(base * 0.8 + 0.5))\n",
       "\tlocal least = math.max(7, math.floor(base * 0.8 + 0.5))\n",
       "third-looks-plain: Ribbon cuts a name it could write smaller",
       expect="third-looks-plain: Ribbon and Letter write a long name smaller before they cut it", script=S)
BAND = "third-looks-plain: Demon Hunter's lines stop at the keycap's place and stand on a dark band"
mutate(PAINTED,
       "\tif art.data.band or (art",
       "\tif (art",
       "third-looks-plain: Demon Hunter's lines run on over the carving",
       expect=BAND, script=S)
mutate(PLAIN,
       "\tself.backed = (bare or band) ~= nil\n",
       "\tself.backed = bare ~= nil\n",
       "third-looks-plain: Demon Hunter's words straight on the carving",
       expect=BAND, script=S)

# ------------------------------------------------ a light panel colour
mutate(PAINTED,
       "\t\t\tGround(ink, d)\n",
       "",
       "third-looks-plain: a cream panel darkens the words on a dark painting",
       expect="third-looks-plain: a light panel colour leaves a painting's words readable", script=S)
mutate(PAINTED,
       "\t\t\t\tkit.name:SetTextColor(1, 1, 1, alpha)\n",
       "",
       "third-looks-plain: the name stays dark for a cream panel",
       expect="the name at", script=S)
SHEET = "third-looks-plain: the list's sheet follows the painting, not a light panel colour"
mutate("Looks/Toast.lua",
       "\tkit.Gradient(self.drawerBody, \"VERTICAL\", lo[1] * 0.9, lo[2] * 0.9, lo[3] * 0.9, 0.97,\n"
       "\t\thi[1] * 0.8, hi[2] * 0.8, hi[3] * 0.8, 0.97)\n",
       "",
       "third-looks-plain: Toast's list on a cream sheet",
       expect=SHEET, script=S)
mutate("Looks/Luxe.lua",
       "\tlocal c = ns.defaults.profile.prompt.bgColor\n",
       "\tlocal c = p.bgColor\n",
       "third-looks-plain: Luxe's list on a cream sheet",
       expect=SHEET, script=S)
mutate("Looks/Arcane.lua",
       "\tif self.lightGlass then\n\t\tself.lightGlass = false\n",
       "\tif false then\n\t\tself.lightGlass = false\n",
       "third-looks-plain: Arcane's painting taken for light glass",
       expect=SHEET, script=S)

# ------------------------------------------------ the icon in its socket
mutate(PAINTED,
       "asked / math.min(30, ns.IconCeiling(p))))\n",
       "asked / 30))\n",
       "third-looks-plain: a low prompt's icon shrinks twice",
       expect="third-looks-plain: at the most a low prompt allows, the icon fills its socket", script=S)
SIZE = "third-looks-plain: Icon size moves the icon exactly where its slider is live"
mutate(PAINTED,
       "\tif not look.IconSize then size = ",
       "\tif true then size = ",
       "third-looks-plain: a greyed slider still shrinks the icon",
       expect=SIZE, script=S)
mutate("Prompt/Panel.lua",
       "2 * g.socketR * ICON_FILL * Painted.IconScale(p))\n\t\t\tR.icon:ClearAllPoints()\n"
       "\t\t\tR.icon:SetSize(size, size)\n\t\t\tR.icon:SetPoint(\"CENTER\", R.art, \"TOPLEFT\", g.socketX, -g.socketY)\n"
       "\t\t\tlocal bezel",
       "2 * g.socketR * ICON_FILL)\n\t\t\tR.icon:ClearAllPoints()\n"
       "\t\t\tR.icon:SetSize(size, size)\n\t\t\tR.icon:SetPoint(\"CENTER\", R.art, \"TOPLEFT\", g.socketX, -g.socketY)\n"
       "\t\t\tlocal bezel",
       "third-looks-plain: Icon size does nothing on Framed",
       expect=SIZE, script=S)
mutate("Prompt/Panel.lua",
       "2 * g.socketR * ICON_FILL * Painted.IconScale(p))\n\t\t\tR.icon:ClearAllPoints()\n"
       "\t\t\tR.icon:SetSize(size, size)\n\t\t\tR.icon:SetPoint(\"CENTER\", R.art, \"TOPLEFT\", g.socketX, -g.socketY)\n"
       "\t\t\tlocal half",
       "2 * g.socketR * ICON_FILL)\n\t\t\tR.icon:ClearAllPoints()\n"
       "\t\t\tR.icon:SetSize(size, size)\n\t\t\tR.icon:SetPoint(\"CENTER\", R.art, \"TOPLEFT\", g.socketX, -g.socketY)\n"
       "\t\t\tlocal half",
       "third-looks-plain: Icon size does nothing on Minimal",
       expect=SIZE, script=S)

# ------------------------------------------------ the lines' words
GUILD = "third-looks-plain: Luxe keeps the reason when their guild does not fit beside it"
mutate("Looks/Luxe.lua",
       "\t\tif short and short ~= \"\" then\n",
       "\t\tif false then\n",
       "third-looks-plain: a long guild takes the reason off Luxe",
       expect=GUILD, script=S)
mutate("Looks/Luxe.lua",
       "\t\t\tself.cutFull, self.cutRoom = text, room\n",
       "",
       "third-looks-plain: Luxe measures a cut line at every repaint",
       expect=GUILD, script=S)
SHOUT = "third-looks-plain: a shout that reached them shows as landed"
mutate("Clicks.lua",
       "\tlocal landed = not how or (inferred == \"selfcast\" and not unheard)\n",
       "\tlocal landed = not how\n",
       "third-looks-plain: a shout that reached them never lands",
       expect=SHOUT, script=S)
mutate("Clicks.lua",
       "\tlocal landed = not how or (inferred == \"selfcast\" and not unheard)\n",
       "\tlocal landed = not how or inferred == \"selfcast\"\n",
       "third-looks-plain: a shout nobody measured shows as landed",
       expect=SHOUT, script=S)
mutate("Prompt/Paint.lua",
       "\t\tsub = S.outcomeDetail or L[\"the game confirmed it\"]\n",
       "\t\tsub = L[\"the game confirmed it\"]\n",
       "third-looks-plain: the game said to have confirmed a shout",
       expect=SHOUT + ", glass", script=S)

# ------------------------------------------------ the list
BLANK = "third-looks-plain: a list line held empty under the cursor has no mark on any look"
for file, line, look in (
        (PLAIN, "\t\tself.marks[i]:SetShown(not (rows[i] and rows[i].text == \"\"))\n", "slate"),
        ("Looks/Luxe.lua", "\t\tdot:SetShown(not (rows[i] and rows[i].text == \"\"))\n", "luxe"),
        ("Looks/Arcane.lua", "\t\tdot:SetShown(not (rows[i] and rows[i].text == \"\"))\n", "arcane")):
    mutate(file, line, line.replace("not (rows[i] and rows[i].text == \"\")", "true"),
           "third-looks-plain: a mark beside nothing in %s's list" % look,
           expect=BLANK, script=S)
for file in ("Toast", "Ribbon", "Letter"):
    mutate("Looks/%s.lua" % file,
           "\t\tlocal named = not (rows[i] and rows[i].text == \"\")\n",
           "\t\tlocal named = true\n",
           "third-looks-plain: a mark beside nothing in %s's list" % file.lower(),
           expect=BLANK, script=S)
for file in ("Archmage", "Ebon", "Fel", "Forge", "Frost", "Gearworks", "Lightbringer", "Stormcaller", "Warchief", "Wild"):
    mutate("Looks/%s.lua" % file,
           "\t\tself.beads[i]:SetShown(not (rows[i] and rows[i].text == \"\"))\n",
           "\t\tself.beads[i]:Show()\n",
           "third-looks-plain: a bead beside nothing in %s's list" % file.lower(),
           expect=BLANK, script=S)
mutate("Looks/Leather.lua",
       "\t\tself.tags[i].dot:SetShown(not (rows[i] and rows[i].text == \"\"))\n",
       "\t\tself.tags[i].dot:Show()\n",
       "third-looks-plain: a dot beside nothing in leather's list",
       expect=BLANK, script=S)

# ------------------------------------------------ the plain looks
mutate(PLAIN,
       "\tself.countUp = on\n",
       "\tself.countUp = self.countUp or on\n",
       "third-looks-plain: the count gone and Hairline's backing still under it",
       expect="third-looks-plain: Hairline's backing goes back to its words with the count", script=S)
mutate(PLAIN,
       "\tif secret or text ~= line.text or size ~= line.size then\n",
       "\tif secret or text ~= line.text then\n",
       "third-looks-plain: Hairline's backing kept at the size the count left the name",
       expect="stand past its backing", script=S)
BREATH = "third-looks-plain: a new favour flashes the socket first, and it breathes after"
mutate(PLAIN,
       "\tif self.flash:IsPlaying() then\n\t\tself.breathNext = breath\n\t\treturn\n\tend\n",
       "",
       "third-looks-plain: the breath starts under the flash",
       expect=BREATH, script=S)
mutate(PLAIN,
       "\t\tif self.breathNext and self.active and not self.combat then self:Breathe() end\n",
       "",
       "third-looks-plain: after the flash nothing breathes",
       expect=BREATH, script=S)
