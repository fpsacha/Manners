# Mutations for Battle Shout held in a fight (GitHub issue 97).

S = "runscenarios.py"

mutate("Prompt/Paint.lua",
       "\tif ShoutOnMe(buff) == true then\n",
       "\tif false then\n",
       "battleshout-fight: a shout on you never reads as up",
       expect="battleshout-fight: a held shout found on you reads as already up", script=S)

mutate("Prompt/Paint.lua",
       "\telse\n\t\tself:UngreyIcon()\n\tend\nend\n\nfunction Prompt:Paint(",
       "\tend\nend\n\nfunction Prompt:Paint(",
       "battleshout-fight: the icon stays grey after the shout drops",
       expect="battleshout-fight: the shout gone again is a ready prompt again", script=S)

mutate("Prompt/Paint.lua",
       "\t\tif not ok or (isSecret and isSecret(aura)) then return nil end\n",
       "\t\tif isSecret and isSecret(aura) then return true end\n",
       "battleshout-fight: a secret read counts as up",
       expect="battleshout-fight: a secret read leaves the held face as it was", script=S)

mutate("Modules/Combat/OwnBuffs.lua",
       "\t\t\t\t\tmoments[#moments + 1] = row\n",
       "",
       "battleshout-fight: no card for the shout",
       expect="battleshout-fight: the shout card is offered, off by default", script=S)

mutate("Modules/Combat/OwnBuffs.lua",
       "\t\t\t\t\tns.MOMENT_DEFAULTS[row.key] = false\n\t\t\t\t\tns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = row.key\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\tend\nend\n\nAddShouts()",
       "\t\t\t\t\tns.MOMENT_DEFAULTS[row.key] = true\n\t\t\t\t\tns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = row.key\n\t\t\t\tend\n\t\t\tend\n\t\tend\n\tend\nend\n\nAddShouts()",
       "battleshout-fight: the shout card on by default",
       expect="battleshout-fight: the shout card is offered, off by default", script=S)

# --- Take my shout off the prompt when a fight starts (buff.shoutOffFight) ---

mutate("Prompt/Fight.lua",
       "\t\t\tor (entry.buff and entry.buff.selfCast and ns.ShoutOffFight(entry.buff))\n",
       "",
       "battleshout-fight: off the prompt: the shout is held anyway",
       expect="battleshout-fight: off the prompt: the pull lets go of the shout", script=S)

mutate("Core.lua",
       "\t\t\tshoutOffFight = false,\n",
       "\t\t\tshoutOffFight = true,\n",
       "battleshout-fight: off the prompt: on by default",
       expect="battleshout-fight: off the prompt: off by default, the shout is held", script=S)

mutate("Prompt/Fight.lua",
       "\treturn b.shoutCombatInstances ~= true or (buff ~= nil and not buff.recipientMelee)\n",
       "\treturn true\n",
       "battleshout-fight: off the prompt: counts with the dungeon-fight reminders on",
       expect="battleshout-fight: off the prompt: not with reminders kept for dungeon fights", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\titems[#items + 1] = { \"who.shoutOffFight\", indent = true }\n",
       "",
       "battleshout-fight: off the prompt: the switch not placed",
       expect="battleshout-fight: off the prompt: not with reminders kept for dungeon fights", script=S)

# A read the client refuses with an error gets out of the repaint.
mutate("Prompt/Paint.lua",
       "\t\tlocal ok, aura = pcall(read, \"player\", id)\n",
       "\t\tlocal ok, aura = true, read(\"player\", id)\n",
       "battleshout-fight: a refused read of the shout throws",
       expect="battleshout-fight: a refused read leaves the held face as it was", script="runscenarios.py")
