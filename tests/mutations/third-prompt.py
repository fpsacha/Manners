# The third bug pass of 21 December 2026, the prompt itself (Prompt/Refresh.lua,
# Paint.lua, Button.lua, Panel.lua, List.lua, Rows.lua, Text.lua): every fault put
# back has to be caught by the scenario that names it
# (tests/scenarios/third-prompt.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
REFRESH = "Prompt/Refresh.lua"
BUTTON = "Prompt/Button.lua"

# ------------------------------------------------ as a fight starts
mutate(REFRESH,
       "\t\tif self:OutcomeLive() and not ArmingForFight() then\n",
       "\t\tif self:OutcomeLive() then\n",
       "third-prompt: the last verdict keeps the panel up for the fight",
       expect="third-prompt: a fight that starts under the last buff's verdict takes the prompt down", script=S)
mutate(REFRESH,
       "\tif S.testMode and ArmingForFight() then self:ExitTest(nil, true) end\n",
       "",
       "third-prompt: a preview is carried into the fight",
       expect="third-prompt: a preview gives way to the people waiting as a fight starts", script=S)
mutate(REFRESH,
       "\tif S.testMode and ArmingForFight() then self:ExitTest(nil, true) end\n",
       "\tif S.testMode and ArmingForFight() and #ns.BuildQueue() > 0 then self:ExitTest(nil, true) end\n",
       "third-prompt: a preview with nobody waiting is left up for the fight",
       expect="third-prompt: a preview with nobody waiting is not left up for a fight", script=S)

# ------------------------------------------------ the fight's lines
mutate(REFRESH,
       "\t\t\t\t\t\tor at and L[\"in a fight -- one press left\"]\n",
       "",
       "third-prompt: a round of one reads as if every press cast",
       expect="third-prompt: in a fight with one person left the prompt says one press is left", script=S)
mutate(REFRESH,
       "\t\t\t\t\t\tor at and L[\"in a fight -- one press left\"]\n\t\t\t\t\t\tor L[\"in a fight -- every press casts it\"]) .. \"|r\")\n",
       "\t\t\t\t\t\tor L[\"in a fight -- one press left\"]) .. \"|r\")\n",
       "third-prompt: with no round the prompt promises one press",
       expect="third-prompt: with no round to go, the prompt says every press casts it", script=S)
mutate("Prompt/Paint.lua",
       "\tif R.subText:IsShown() then SetLine(R.subText, \"|cffb0b0b0\" .. why .. \"|r\") end\n",
       "",
       "third-prompt: a held prompt keeps the last person's second line",
       expect="third-prompt: switched off in a fight, the prompt says in one breath that a press still casts", script=S)

# ------------------------------------------------ what locks it again
mutate(BUTTON,
       "\treturn editUnlocked and L[\"It locks when Edit Mode closes\"] or L[\"Save and close locks it\"]\n",
       "\treturn L[\"Save and close locks it\"]\n",
       "third-prompt: in Edit Mode the prompt names a button that is not there",
       expect="third-prompt: an unlocked prompt names what locks it, in Edit Mode too", script=S)

# ------------------------------------------------ the tooltip
mutate(BUTTON,
       "\t\tif entry.ask then return L[\"Click to ask them.\"] end\n",
       "",
       "third-prompt: a click that asks is said to cast",
       expect="third-prompt: the full tooltip of somebody to ask says a click asks", script=S)
mutate(BUTTON,
       "\t\tif entry.courtesy and entry.courtesy.stage == \"trade\" then return L[\"Click to open the trade.\"] end\n",
       "",
       "third-prompt: a click that opens a trade is said to cast",
       expect="third-prompt: the full tooltip says what a click does, over a trade they asked for", script=S)
mutate(BUTTON,
       "AddDoubleLine(ClickWords(S.current) or L[\"Click to cast.\"], L[\"Hold Shift for more\"],",
       "AddDoubleLine(L[\"Hold Shift for more\"], \"\",",
       "third-prompt: the short tooltip never says that a click casts",
       expect="third-prompt: the short tooltip says what a click does, over a buff", script=S)

# ------------------------------------------------ what a press came to
mutate("Clicks.lua",
       "how and how.sub or wasOwed and L[\"favour returned\"] or SpellLabel(spellId), pending.buffKey)",
       "how and how.sub or SpellLabel(spellId), pending.buffKey)",
       "third-prompt: a favour returned is not called one",
       expect="third-prompt: a buff the game confirms says what it was, for a favour", script=S)
mutate("Clicks.lua",
       "how and how.sub or wasOwed and L[\"favour returned\"] or SpellLabel(spellId), pending.buffKey)",
       "how and how.sub or L[\"favour returned\"], pending.buffKey)",
       "third-prompt: a buff nobody was owed is called a favour returned",
       expect="third-prompt: a buff the game confirms says what it was, for a passer-by", script=S)

# ------------------------------------------------ what went wrong, read
HOLD = "third-prompt: a refusal with nobody left is up long enough to be read (full)"
mutate(REFRESH,
       "\t\tself:HoldRefusal()\n",
       "",
       "third-prompt: a refusal is gone in six tenths of a second",
       expect=HOLD, script=S)
mutate("Prompt/Effects.lua",
       "S.outcomeAt + (S.outcomeHold or OUTCOME_SECONDS) - OUTRO_SECONDS - GetTime())",
       "S.outcomeAt + OUTCOME_SECONDS - OUTRO_SECONDS - GetTime())",
       "third-prompt: a refusal held to be read fades at once",
       expect=HOLD, script=S)
mutate("Prompt/Paint.lua",
       "\t\tC_Timer.After(math.max(0, S.outcomeAt + REFUSAL_SECONDS - GetTime()) + 0.05, function()\n",
       "\t\tC_Timer.After(math.max(0, S.outcomeAt + REFUSAL_SECONDS - GetTime()) + 9.05, function()\n",
       "third-prompt: a refusal waits for a scan to take it down",
       expect="third-prompt: a refusal with nobody left is up long enough to be read (calm)", script=S)
mutate(REFRESH,
       "\tS.outcomeHold = nil\n",
       "",
       "third-prompt: a held refusal stands over the next person",
       expect="third-prompt: somebody turning up ends a refusal held to be read", script=S)
mutate("Prompt/Paint.lua",
       "\tif S.outcomeKind ~= \"failed\" or S.outcomeHold then return end\n",
       "\tif not S.outcomeKind or S.outcomeHold then return end\n",
       "third-prompt: a landing is held as long as a refusal",
       expect="third-prompt: a buff that landed is off the screen as soon as ever", script=S)

# ------------------------------------------------ the list
mutate("Prompt/Rows.lua",
       "\t\tif row.held and type(row.heldListed) == \"number\" then last = math.max(last, row.heldListed) end\n",
       "\t\tif row.held and S.queueAbove and type(row.heldListed) == \"number\" then last = math.max(last, row.heldListed) end\n",
       "third-prompt: a blank line under the cursor costs the list its last name",
       expect="third-prompt: the list keeps everybody waiting while the cursor holds a line whose person left", script=S)

# ------------------------------------------------ one press for them all
WIDE = "third-prompt: one press for the whole group is one offer, for Battle Shout"
mutate(REFRESH,
       "\tif top.reason ~= \"group\" or not (covers or top.buff.selfCast) then return covers end\n",
       "\tif true then return covers end\n",
       "third-prompt: a shout is shown under one person's name",
       expect=WIDE, script=S)
mutate(REFRESH,
       "\t\telseif not (covers and covers[entry.name]) then\n",
       "\t\telse\n",
       "third-prompt: everybody a shout reaches is counted as waiting",
       expect=WIDE, script=S)
mutate(REFRESH,
       "\tif top.reason ~= \"group\" or not (covers or top.buff.selfCast) then return covers end\n",
       "\tif not (covers or top.buff.selfCast) then return covers end\n",
       "third-prompt: who buffed you is lost behind the party",
       expect="third-prompt: who buffed you keeps their name over a shout for everybody", script=S)
mutate(REFRESH,
       "\t\tif entry.name ~= top.name and entry.inGroup and not entry.groupCast\n",
       "\t\tif entry.name ~= top.name and not entry.groupCast\n",
       "third-prompt: a passer-by counts as reached by a group's buff",
       expect="third-prompt: somebody the press does not reach is still counted and listed", script=S)
mutate(REFRESH,
       "\ttop.display = not inRaid and L[\"Your party\"] or ns.PARTY_IS_SUBGROUP and L[\"Your group\"] or L[\"Your raid\"]\n",
       "\ttop.display = L[\"Your party\"]\n",
       "third-prompt: a raid's shout is said to be the party's",
       expect="third-prompt: one press for the whole group is one offer, for Battle Shout in a raid", script=S)
SAME = "third-prompt: Home and the launcher count nobody the same press reaches, for "
mutate(REFRESH,
       "\ttop.covers = covers\n\tif top.reason ~= \"group\" or not (covers or top.buff.selfCast) then return covers end\n",
       "\tif top.reason ~= \"group\" or not (covers or top.buff.selfCast) then return covers end\n\ttop.covers = covers\n",
       "third-prompt: whom the press reaches is kept for a group's reminder alone",
       expect=SAME + "who buffed you on Mists", script=S)
mutate("Options/Shared.lua",
       " and not (showing.covers and showing.covers[entry.name]) then others",
       " then others",
       "third-prompt: When to offer counts whom the same press reaches",
       expect=SAME + "your party on Mists", script=S)
mutate("Options/Shared.lua",
       " and not (state.entry.covers and state.entry.covers[entry.name]) then\n",
       " then\n",
       "third-prompt: Home counts whom the same press reaches",
       expect=SAME + "your party on Mists", script=S)
mutate("Options/Launcher.lua",
       "\t\t\tand not (showing and showing.covers and showing.covers[entry.name]) then\n",
       "\t\t\tthen\n",
       "third-prompt: the launcher lists whom the same press reaches",
       expect=SAME + "who buffed you and a shout", script=S)
mutate("Options/Shared.lua",
       "\tif entry.groupCast or entry.wide then return L[\"Your next press buffs your whole group.\"] end\n",
       "",
       "third-prompt: Home speaks of a person on a card that says your party",
       expect="third-prompt: Home says that a press for your party buffs the whole group", script=S)
mutate("Options/Launcher.lua",
       "\tlocal many = entry.groupCast or entry.wide\n",
       "\tlocal many = entry.groupCast\n",
       "third-prompt: Skip for now says the panel's title in the middle of its sentence",
       expect="third-prompt: Skip for now in the launcher's menu says your party inside its sentence", script=S)
mutate("GroupBuffs.lua",
       "\tlocal group = entry and (entry.groupCast or entry.wide)\n",
       "\tlocal group = entry and entry.groupCast\n",
       "third-prompt: a skip of the whole party's shout skips one of them",
       expect="third-prompt: a right-click on the whole party's shout skips it for all of them", script=S)
mutate("Prompt/Button.lua",
       "\t\tlocal many = S.current.groupCast or S.current.wide\n",
       "\t\tlocal many = S.current.groupCast\n",
       "third-prompt: the tooltip of a shout is about one person",
       expect=WIDE, script=S)
mutate("Prompt/Press.lua",
       "\t\tif not fresh and wide then fresh = top end\n",
       "",
       "third-prompt: a press on your party is turned away for another of them",
       expect="third-prompt: a press on your party goes out though the one it was aimed at has the buff now", script=S)

# ------------------------------------------------ how the list is drawn
mutate("Prompt/Panel.lua",
       "math.max(g.left, g.socketX - g.socketR * 1.35, ListLeft(textX)), wellEnd",
       "math.max(g.left, g.socketX - g.socketR * 1.35), wellEnd",
       "third-prompt: the glass's list starts under the icon",
       expect="third-prompt: the list's sheet starts at its marks (glass, below)", script=S)
mutate("Prompt/Panel.lua",
       "\t\t\t\t\tmath.max(0, ListLeft(g.textX)), 0)\n",
       "\t\t\t\t\t0, 0)\n",
       "third-prompt: the framed list starts under the icon",
       expect="third-prompt: the list's sheet starts at its marks (framed, below)", script=S)
mutate("Looks/Plain.lua",
       "\tself.listX0 = math.max(2, self.rowX - 15)\n",
       "\tself.listX0 = math.max(2, g.socketX - g.socketR)\n",
       "third-prompt: a plain look's list starts under the icon",
       expect="third-prompt: the list's sheet starts at its marks (demonhunter, below)", script=S)
mutate("Prompt/Panel.lua",
       "\t\t\tfs:SetPoint(\"LEFT\", R.art, \"BOTTOMLEFT\", textX, -3 - gap - (i - 0.5) * rowHeight)\n",
       "\t\t\tfs:SetPoint(\"TOPLEFT\", R.art, \"BOTTOMLEFT\", textX, -4 - gap - (i - 1) * rowHeight)\n",
       "third-prompt: the glass's lines hang from the top of their rows",
       expect="third-prompt: the list's sheet starts at its marks (glass, below)", script=S)
mutate("Prompt/Panel.lua",
       "\t\t\tfs:SetPoint(\"LEFT\", R.art, \"BOTTOMLEFT\", x, -3 - (i - 0.5) * rowHeight)\n",
       "\t\t\tfs:SetPoint(\"TOPLEFT\", R.art, \"BOTTOMLEFT\", x, -4 - (i - 1) * rowHeight)\n",
       "third-prompt: the framed lines hang from the top of their rows",
       expect="third-prompt: the list's sheet starts at its marks (framed, below)", script=S)
mutate("Prompt/List.lua",
       "\t\t\t\tfs:SetPoint(\"LEFT\", R.art, \"TOPLEFT\",\n\t\t\t\t\tS.queueTextX, 3 + (S.queueGap or 0) + (shown - i + 0.5) * rowHeight)\n",
       "\t\t\t\tfs:SetPoint(\"BOTTOMLEFT\", R.art, \"TOPLEFT\",\n\t\t\t\t\tS.queueTextX, 4 + (S.queueGap or 0) + (shown - i) * rowHeight)\n",
       "third-prompt: the lines above stand on the foot of their rows",
       expect="third-prompt: the list's sheet starts at its marks (framed, above)", script=S)
ONESIZE = "third-prompt: the names in the list are written at one size"
mutate("Prompt/List.lua",
       "\tFitRows(shown)\n",
       "",
       "third-prompt: each name in the list has a size of its own",
       expect=ONESIZE, script=S)
mutate("Prompt/Text.lua",
       "\t\tlocal own = memo and memo.own or fit.size[fs]\n",
       "\t\tlocal own = fit.size[fs]\n",
       "third-prompt: the list never grows back",
       expect=ONESIZE, script=S)
mutate("Prompt/Text.lua",
       "\t\t\tif fit.memo[fs] then fit.memo[fs].size = least end\n",
       "",
       "third-prompt: the list sets its fonts at every repaint",
       expect=ONESIZE, script=S)
ONCE = "third-prompt: the list says a reason once, not on every line"
mutate("Prompt/List.lua",
       "\t\t\tif row.detail and row.detail ~= said then\n",
       "\t\t\tif row.detail then\n",
       "third-prompt: the list says the reason on every line",
       expect=ONCE, script=S)
mutate("Prompt/List.lua",
       "\tlocal said = S.current and R.subText:IsShown() and self:ReasonText(S.current) or nil\n",
       "\tlocal said = S.current and self:ReasonText(S.current) or nil\n",
       "third-prompt: with the second line off nothing says why",
       expect=ONCE, script=S)

# ------------------------------------------------ beside the words
mutate("Prompt/Panel.lua",
       "\t\t\t-- they stop short of it (fit.edgeRoom, as on the framed look).\n\t\t\tfit.edgeRoom = keyUp and",
       "\t\t\tfit.edgeRoom = false and",
       "third-prompt: Minimal's words run under the key",
       expect="third-prompt: a long second line stops before the key (minimal)", script=S)
mutate("Prompt/Panel.lua",
       "\t\t\t-- from the prompt's edge).\n\t\t\tfit.edgeRoom = keyUp and",
       "\t\t\tfit.edgeRoom = false and",
       "third-prompt: the framed look's words run under the key",
       expect="third-prompt: a long second line stops before the key (framed)", script=S)
mutate("Prompt/Panel.lua",
       "\tself:PlaceHits(look)\n",
       "",
       "third-prompt: the hanging ends of a look take no click",
       expect="third-prompt: the ends of a painted bar take the click", script=S)
mutate("Prompt/Panel.lua",
       "\tself:PlaceHits(dress)\n",
       "",
       "third-prompt: the glass keeps the last look's click area",
       expect="third-prompt: the ends of a painted bar take the click", script=S)
mutate("Prompt/Panel.lua",
       "\t\t\tBox(R.resultFill, g.textX - 6, g.top + 2, x1, g.wellBottom - 2)\n",
       "\t\t\tBox(R.resultFill, g.socketX - g.socketR, g.top, x1, g.wellBottom)\n",
       "third-prompt: Minimal's verdict veils the icon",
       expect="third-prompt: a verdict on Minimal leaves the icon alone", script=S)
mutate("Prompt/Panel.lua",
       "{ earlier = line, washFades = true, paintedIconFill",
       "{ earlier = line, paintedIconFill",
       "third-prompt: Minimal's verdict is a box",
       expect="third-prompt: a verdict on Minimal leaves the icon alone", script=S)
mutate("Prompt/Paint.lua",
       "\tR.countText:SetText(showCount and \"+\" .. extra or \"\")\n",
       "\tR.countText:SetText(showCount and tostring(extra) or \"\")\n",
       "third-prompt: the count is a bare number",
       expect="third-prompt: a long second line stops before the key and the count (framed)", script=S)
mutate("Prompt/Text.lua",
       "\treturn thin[code] and \"OUTLINE\" or fit.flags\n",
       "\treturn fit.flags\n",
       "third-prompt: a death knight's name sinks into the cloth",
       expect="third-prompt: a class colour too near its ground is outlined (DEATHKNIGHT, ribbon)", script=S)
mutate("Prompt/Text.lua",
       "tonumber(b, 16) / 255) < 3\n",
       "tonumber(b, 16) / 255) < 30\n",
       "third-prompt: every class name is outlined",
       expect="third-prompt: a class colour too near its ground is outlined (MAGE, glass)", script=S)
mutate("Prompt/Text.lua",
       "or fit.flat or fit.flags",
       "or fit.flags",
       "third-prompt: a flat name is outlined all the same",
       expect="third-prompt: a class colour too near its ground is outlined (SHAMAN, ribbon)", script=S)
mutate("Locales/deDE.lua",
       "\"|cffff8080Nicht gestärkt:|r |cffffffff%s|r\"",
       "\"|cffffffff%s|r |cffff8080nicht gestärkt|r\"",
       "third-prompt: German says no after the name",
       expect="third-prompt: in every language the verdict stands before the name", script=S)
