# The third pass's "own" package: the core, your own buffs and the tables. Every
# fault put back has to be caught by the scenario that names it
# (tests/scenarios/third-own.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ modules and profiles
mutate("Core.lua",
       "event == \"OnProfileChanged\" and not carried\n",
       "event == \"OnProfileChanged\"\n",
       "third-own: a change of profile switches a module back on",
       expect="third-own: a profile another character carried over leaves this one's modules as they are", script=S)
mutate("Core.lua",
       "event == \"OnProfileChanged\" and not carried\n",
       "event == \"OnProfileLost\" and not carried\n",
       "third-own: an old profile switched to is never carried over",
       expect="third-own: a profile from before the modules is still carried over when it is switched to", script=S)

# ------------------------------------------------ the first login
SHORT = "third-own: the first login says two lines while the window it opened is over the prompt"
mutate("Commands.lua",
       "\tlocal brief = not force and addon.db.profile.enabled and (ns.OptionsOpen and ns.OptionsOpen()\n",
       "\tlocal brief = false and (ns.OptionsOpen and ns.OptionsOpen()\n",
       "third-own: the whole tour is said under the open window",
       expect=SHORT, script=S)
mutate("Core.lua",
       "\t\tif not off and (greeted or self.db.profile.loginLine == false) then\n",
       "\t\tif not off and self.db.profile.loginLine == false then\n",
       "third-own: the login line is said on top of the greeting",
       expect=SHORT, script=S)
mutate("Core.lua",
       "\t\tlocal greeted = not met and (char.welcomed or char.welcomeWaits)\n",
       "\t\tlocal greeted = char.welcomed or char.welcomeWaits\n",
       "third-own: the login line is never said again after the greeting",
       expect="third-own: the login line is back on the login after the greeting", script=S)
mutate("Prompt/Refresh.lua",
       "\tquiet = quiet or S.testQuiet\n",
       "",
       "third-own: the end of the greeting's sample is said",
       expect=SHORT, script=S)
mutate("Prompt/Refresh.lua",
       "\t\tS.testQuiet = quiet\n",
       "",
       "third-own: /manners test puts the sample away without a word",
       expect="third-own: /manners welcome still tells the whole of it", script=S)

# ------------------------------------------------ the words beside the buttons
WORDS = "third-own: the words beside a fight button grow with it, and a name keeps to its own button"
mutate("Modules/Combat/Layout.lua",
       "\tbutton:SetSize(size, size)\n\tLayout.Words(button, size)\nend\n\n-- The glow",
       "\tbutton:SetSize(size, size)\nend\n\n-- The glow",
       "third-own: a fight button at twice its size keeps its small words",
       expect=WORDS, script=S)
mutate("Modules/Combat/CureFight.lua",
       "\t\t\t\tLayout.Words(person.button, size)\n",
       "",
       "third-own: the names on the party's buttons stay small",
       expect=WORDS, script=S)
mutate("Modules/Combat/CureFight.lua",
       "\t\tnameText:SetWordWrap(false)\n",
       "",
       "third-own: a long name on a party member's button is not cut",
       expect=WORDS, script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\tcaption:SetTextScale(k)\n",
       "",
       "third-own: a bigger consumables button keeps its small name",
       expect="third-own: the consumables button's name grows with it", script=S)

# ------------------------------------------------ the outline of what is dragged
OUTLINE = "third-own: what is dragged keeps its outline for the whole drag"
mutate("Modules/MyBuffs/Supplies.lua",
       "\thandle:SetPoint(\"CENTER\", button, \"CENTER\", 0, 0)\n\thandle:SetSize(button:GetWidth(), button:GetHeight())\n",
       "\thandle:SetAllPoints(button)\n",
       "third-own: the consumables button is dragged with no outline",
       expect=OUTLINE, script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\tif joined and handle then handle:SetSize(s.size, s.size) end\n",
       "",
       "third-own: the consumables button grows out of its outline in the move",
       expect=OUTLINE, script=S)
mutate("Modules/Achievements/Place.lua",
       "\t\t\thandle:SetPoint(\"CENTER\", f, \"CENTER\", 0, 0)\n\t\t\tp.Fit()\n",
       "\t\t\thandle:SetAllPoints(f)\n",
       "third-own: the banner is dragged with no outline",
       expect=OUTLINE, script=S)
mutate("Modules/Achievements/Strip.lua",
       "\tplace.Fit()\n",
       "",
       "third-own: a goal pinned in the move stands out of the outline",
       expect=OUTLINE, script=S)

# ------------------------------------------------ the key a removed control left
LOST = "third-own: a key still bound to the old combat prompt says so once"
mutate("Hints.lua",
       "\t\tns.Guard(\"lost key hint\", ns.LostKeyHint)\n",
       "",
       "third-own: nobody is told that their combat prompt key does nothing",
       expect=LOST, script=S)
mutate("Hints.lua",
       "\thints.momentKey = true\n",
       "",
       "third-own: the lost key is told at every login",
       expect=LOST, script=S)

# ------------------------------------------------ a buff another folder adds
KEPT = "third-own: Fire Shield's place in the order and a pin on it outlive a login"
mutate("Core.lua",
       "cache.base == base and cache.size == #base and cache.count == count\n",
       "cache.base == base and cache.count == count\n",
       "third-own: a buff added to the list is not seen by a saved order",
       expect="third-own: Fire Shield joins a warlock's own buff order as it is switched on", script=S)
mutate("Buffs.lua",
       "for key, class in pairs(ns.OPTIONAL_BUFFS) do ns.BUFF_KEY_ANY_CLIENT[class][key] = true end\n",
       "",
       "third-own: a login drops Fire Shield from the buff order",
       expect=KEPT, script=S)
mutate("Buffs.lua",
       "\treturn ns.OPTIONAL_BUFFS[key] ~= nil\n",
       "\treturn false\n",
       "third-own: a login puts a pin on Fire Shield back to Automatic",
       expect=KEPT, script=S)

# ------------------------------------------------ the repairs of the folders
mutate("Modules/MyBuffs/Init.lua",
       "if ns.db then ns.Guard(\"own spells repair\", ns.OwnSpells.Repair, ns.db.char) end\n",
       "",
       "third-own: a damaged list of your own spells is not repaired at a login",
       expect="third-own: a damaged list of your own spells is repaired at the login", script=S)

# ------------------------------------------------ what a switch holds back
mutate("Modules/MyBuffs/Options.lua",
       "\t\tif not family then return text end\n",
       "\t\tif true then return text end\n",
       "third-own: Magical Awareness waits for a dungeon and no switch says so",
       expect="third-own: a switch over your consumables names Magical Awareness where there is one", script=S)

mutate("Modules/MyBuffs/Options.lua",
       "L[\"%s is held back with your consumables too.\"]",
       "L[\"%s waits with them.\"]",
       "third-own: Magical Awareness waits with the poisons that do not wait",
       expect="third-own: a switch over your consumables names Magical Awareness where there is one", script=S)

# ------------------------------------------------ buffs nobody can read
mutate("Prompt/Button.lua",
       "L[\"Manners cannot see their buffs right now, so they may already have it.\"]",
       "L[\"The game is hiding their buffs, so they may already have it.\"]",
       "third-own: the game is blamed for somebody who walked off",
       expect="third-own: a favour from somebody out of sight is not put down to the game hiding their buffs",
       script=S)

# ------------------------------------------------ the saved file's diagnostic trails
TRAILS = "third-own: another character's trail goes a week after its last line"
mutate("Core.lua",
       "\tns.Guard(\"old trails\", ns.DropOldTrails, self.db)\n",
       "",
       "third-own: every character's trail is kept for ever",
       expect=TRAILS, script=S)
mutate("Core.lua",
       "\t\tlocal trail = key ~= mine and type(char) == \"table\" and char.trail\n",
       "\t\tlocal trail = type(char) == \"table\" and char.trail\n",
       "third-own: this character's own trail goes with the old ones",
       expect=TRAILS, script=S)
mutate("Core.lua",
       "\t\t\tif not at or time() - at > TRAIL_KEPT then char.trail = nil end\n",
       "\t\t\tchar.trail = nil\n",
       "third-own: a trail of last week goes too",
       expect=TRAILS, script=S)

# ------------------------------------------------ a quiet scan
mutate("Core.lua",
       "\t\tif family.bagged and not auto then\n",
       "\t\tif false then\n",
       "third-own: every scan walks the hundreds of consumables that are off",
       expect="third-own: a quiet scan does not walk the consumables that are off", script=S)
