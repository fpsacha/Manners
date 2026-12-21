# Reactive wards must require a concrete UNIT_COMBAT damage event.

S = "runscenarios.py"
N = "combat-wards: "

mutate("Modules/Combat/Wards.lua",
       'if plain(unit) ~= "player" or plain(action) ~= "WOUND" then return nil end\n',
       "if plain(unit) ~= \"player\" then return nil end\n",
       "combat-wards: healing reveals a reactive ward",
       expect=N + "classic damage reveals only a known matching ward", script=S)

mutate("Modules/Combat/Wards.lua",
       "if not Wards.Known(row) then\n\t\tDisarmRow(row)\n\t\treturn\n\tend\n",
       "if not Wards.Known(row) then\n"
       "\t\trow.id, row.name = row.ranks[1], row.key == \"fire\" and \"Fire Ward\" or \"Frost Ward\"\n"
       "\tend\n",
       "combat-wards: an unknown ward is armed",
       expect=N + "classic damage reveals only a known matching ward", script=S)

mutate("Modules/Combat/Wards.lua",
       "local fire, frost = SchoolHas(mask, FIRE), SchoolHas(mask, FROST)\n",
       "local fire, frost = true, false\n",
       "combat-wards: the school mask is ignored",
       expect=N + "classic damage reveals only a known matching ward", script=S)

mutate("Modules/Combat/Wards.lua",
       "\tif not fightOn or not Wards.Applies() or WardAura() then return Hush() end\n",
       "\tif not fightOn or WardAura() then return Hush() end\n",
       "combat-wards: the option no longer gates damage",
       expect=N + "classic damage reveals only a known matching ward", script=S)

mutate("Modules/Combat/Wards.lua",
       "if usable ~= true or noMana == true then return false end\n",
       "if false then return false end\n",
       "combat-wards: an unusable ward is revealed",
       expect=N + "classic damage reveals only a known matching ward", script=S)

mutate("Modules/Combat/Wards.lua",
       "local ready, left = ns.CastReady(row.id)\n\treturn ready == true, left\n",
       "return true\n",
       "combat-wards: a cooling ward is revealed",
       expect=N + "classic damage reveals only a known matching ward", script=S)

KEYS = "combat-wards: each ward has a key binding that clicks its armed button"

mutate("Modules/Combat/Bindings.xml",
       "\t<Binding name=\"CLICK MannersFrostWard:LeftButton\" category=\"Manners: Combat\"/>\n",
       "",
       "combat-wards: no key binding for Frost Ward",
       expect=KEYS, script=S)

mutate("Modules/Combat/Wards.lua",
       "\t\t_G[\"BINDING_NAME_CLICK \" .. button .. \":LeftButton\"] = L[\"%s in a fight\"]:format(name)\n",
       "",
       "combat-wards: the ward bindings have no name",
       expect=KEYS, script=S)

mutate("Modules/Combat/Wards.lua",
       "or not Wards.Known(row)\n\t\tor slots[row.key].button:GetAttribute(\"type1\") ~= \"macro\"",
       "",
       "audit December: a disarmed ward key acts on a pending press",
       expect="an unlearned ward key disturbed", script="runscenarios.py")

mutate("Modules/Combat/Wards.lua",
       "plain(action) ~= \"WOUND\" then return nil end\n",
       "plain(action) ~= \"DAMAGE\" then return nil end\n",
       "combat-wards: the button waits for a word no client sends",
       expect=N + "classic damage reveals only a known matching ward", script=S)
mutate("Modules/Combat/Wards.lua",
       "\tif wanted and Supported() and settledOn ~= true then Wards.Learn() end\n",
       "",
       "combat-wards: a ward learned with the switch off is never armed",
       expect=N + "a ward learned after the options were opened is armed as the switch goes on", script=S)
