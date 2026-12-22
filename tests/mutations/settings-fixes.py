# Round 30, the settings (Commands.lua, Options/Start.lua, Buffs.lua,
# Core.lua): the raid groups in a settings string, an own profile only
# visited, a string from another game client, and NaN in a bounded number.
# Each fault is caught by the scenario in tests/scenarios/settings-fixes.lua
# that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ raid groups

# Not a set of its own: the walk goes into the empty default and finds nothing,
# so the groups never travel and an import never puts them back.
mutate("Commands.lua",
       "\t\t\t\t\t\telseif name == \"filters.skipRaidGroups\" then\n",
       "\t\t\t\t\t\telseif false then\n",
       "settings-fix: raid groups not shared",
       expect="settings-fix: an export carries the raid groups switched off", script=S)

# Read back as the text "2" rather than group 2, which the repair then drops.
mutate("Commands.lua",
       "\t\t\t\tout[tonumber(part)] = true\n",
       "\t\t\t\tout[part] = true\n",
       "settings-fix: raid groups read as text",
       expect="settings-fix: a string's raid groups are read as group numbers", script=S)

# Any digit taken for a raid group, a ninth among them.
mutate("Commands.lua",
       "\t\t\t\tif not part:match(\"^[1-8]$\") then return nil end\n",
       "\t\t\t\tif not part:match(\"^%d$\") then return nil end\n",
       "settings-fix: raid group 9 read",
       expect="settings-fix: a string's raid groups are read as group numbers", script=S)

# ------------------------------------------------ own profile

# Back on the old rule: anything in it, the repair's stamps included, counts.
mutate("Options/Start.lua",
       "\treturn type(own) == \"table\" and not OnlyVisited(own)\n",
       "\treturn type(own) == \"table\" and next(own) ~= nil\n",
       "settings-fix: an own profile only visited counts",
       expect="settings-fix: an own profile only visited is filled from the shared one", script=S)

# Every phrase box taken for the one the repair fills, the player's own too.
mutate("Options/Start.lua",
       "\t\t\t\tif k ~= \"phrases\" or not (v == ns.PhraseSetText(\"roleplay\")\n"
       "\t\t\t\t\tor ns.EnglishPhraseSet(v) == \"roleplay\") then\n",
       "\t\t\t\tif k ~= \"phrases\" then\n",
       "settings-fix: typed lines taken for the repair's",
       expect="settings-fix: an own profile with lines typed on it is gone back to", script=S)

# The battlegrounds' stamp (Battle.lua, `carried`) counted as a setting made.
mutate("Options/Start.lua",
       "\t\telseif key == \"battle\" and type(value) == \"table\" then\n",
       "\t\telseif false then\n",
       "settings-fix: the battlegrounds' stamp counts as a setting somebody made",
       expect="settings-fix: an own profile only visited is filled from the shared one", script=S)

# ------------------------------------------------ other clients

# Another client's own buff counted as a later version's setting.
mutate("Commands.lua",
       "\t\t\t\telseif (ns.OWN_FAMILY_ANY_CLIENT or {})[name:match(\"^ownBuffs%.pick%.([%w_]+)$\") or \"\"]\n\t\t\t\t\tor (ns.OWN_SPELL_ANY_CLIENT or {})[name:match(\"^ownBuffs%.leave%.([%w_]+)$\") or \"\"] then\n",
       "\t\t\t\telseif false then\n",
       "settings-fix: another client's family called newer",
       expect="settings-fix: a camelot string read on tbc is not called newer", script=S)

# ...or every own buff skipped without a word, a later version's included.
mutate("Commands.lua",
       "\t\t\t\telseif (ns.OWN_FAMILY_ANY_CLIENT or {})[name:match(\"^ownBuffs%.pick%.([%w_]+)$\") or \"\"]\n\t\t\t\t\tor (ns.OWN_SPELL_ANY_CLIENT or {})[name:match(\"^ownBuffs%.leave%.([%w_]+)$\") or \"\"] then\n",
       "\t\t\t\telseif name:match(\"^ownBuffs%.pick%.([%w_]+)$\") then\n",
       "settings-fix: every own buff skipped silently",
       expect="settings-fix: an own buff no client has is still called newer", script=S)

# The families of this client only, which are fields already.
mutate("Buffs.lua",
       "for _, set in pairs(SETS) do\n\tfor _, families in pairs(set.own or {}) do\n",
       "for _, set in pairs({ chosen }) do\n\tfor _, families in pairs(set.own or {}) do\n",
       "settings-fix: other clients' families unknown",
       expect="settings-fix: a tbc string read on camelot is not called newer", script=S)

# ------------------------------------------------ NaN

# NaN taken for a number, which no bound then catches.
mutate("Core.lua",
       "\t\t\t\tif type(value) ~= leaf[3] or value ~= value then\n",
       "\t\t\t\tif type(value) ~= leaf[3] then\n",
       "settings-fix: NaN kept in a bounded number",
       expect="settings-fix: a NaN in a saved number is put back to its default", script=S)

# ------------------------------------------------ list rows

# A fractional row count kept: the preview and the prompt list different counts.
mutate("Core.lua",
       "\tprofile.prompt.queueRows = math.floor(profile.prompt.queueRows)\n",
       "",
       "settings-fix: a fractional list length kept",
       expect="settings-fix: a fractional list length is a whole number of rows", script=S)

# ------------------------------------------------ hunt 1216: the resets

# Buffs I give's reset knows one Battle Shout switch of the three again.
mutate("Options/Advanced.lua",
       "\"buff.skipCasters\", \"buff.shoutOffFight\", \"buff.shoutMelee\", \"buff.shoutCombatInstances\",\n",
       "\"buff.skipCasters\", \"buff.shoutOffFight\",\n",
       "settings-fix: the reset leaves two Battle Shout switches",
       expect="settings-fix: camelot: Buffs I give's reset puts the Battle Shout switches back", script=S)

# First name only held back with the spoken line for a class with nothing to give.
mutate("Options/Advanced.lua",
       "\t\t\tif path == \"speech.firstNameOnly\" then return false end\n",
       "",
       "settings-fix: a rogue's reset keeps First name only",
       expect="settings-fix: camelot: a rogue's reset puts First name only back", script=S)

# Services' reset without the switch that leads its page.
mutate("Options/Advanced.lua",
       "\t\"sources.asked\",\n\tkeep = function(path)\n\t\tif not ModuleActive(\"services\") then return true end\n",
       "\tkeep = function(path)\n\t\tif not ModuleActive(\"services\") then return true end\n",
       "settings-fix: Services' reset leaves People who ask me in chat",
       expect="settings-fix: Services' reset puts People who ask me in chat back", script=S)

# Move it in Edit Mode kept as if it were the prompt's place.
mutate("Options/Advanced.lua",
       "\t\t\"prompt.moveInEditMode\",\n",
       "",
       "settings-fix: Prompt look's reset leaves Move it in Edit Mode",
       expect="settings-fix: Prompt look's reset puts Move it in Edit Mode back", script=S)

# ------------------------------------------------ hunt 1216: rows for a module that is not there

# Consumables there too drawn, greyed, with nothing loaded that could un-grey it.
mutate("Options/When.lua",
       "\t\t\t\thidden = function() return not (ns.ModuleActive and ns.ModuleActive(\"mybuffs\")) end,\n\t\t\t\tdisabled = function() return ns.db.profile.sources.self ~= true or ns.db.profile.ownBuffs.itemsInDungeons ~= true end,\n",
       "\t\t\t\tdisabled = function() return ns.db.profile.sources.self ~= true or ns.db.profile.ownBuffs.itemsInDungeons ~= true end,\n",
       "settings-fix: Consumables there too drawn without My Buffs",
       expect="settings-fix: Consumables there too is not drawn without My Buffs", script=S)

# The own-buff skip's length, its four choices and its wording, each drawn
# whatever is loaded.
mutate("Options/Advanced.lua",
       "\t\t\t\torder = 21.6,\n\t\t\t\twidth = \"double\",\n\t\t\t\thidden = NoOwnEntry,\n",
       "\t\t\t\torder = 21.6,\n\t\t\t\twidth = \"double\",\n",
       "settings-fix: the own-buff skip's length drawn with no module",
       expect="settings-fix: the own-buff skip and wording are not drawn without My Buffs", script=S)
mutate("Options/Advanced.lua",
       "\t\t\t\torder = 21.61,\n\t\t\t\twidth = \"full\",\n\t\t\t\thidden = NoOwnEntry,\n",
       "\t\t\t\torder = 21.61,\n\t\t\t\twidth = \"full\",\n",
       "settings-fix: the own-buff skip's choices drawn with no module",
       expect="settings-fix: the own-buff skip and wording are not drawn without My Buffs", script=S)
mutate("Options/Advanced.lua",
       "\t\t\t\torder = 55.5,\n\t\t\t\thidden = NoOwnEntry,\n",
       "\t\t\t\torder = 55.5,\n",
       "settings-fix: For my own buff drawn with no module",
       expect="settings-fix: the own-buff skip and wording are not drawn without My Buffs", script=S)
# ...and not hidden from somebody with Combat alone, whose cure for themselves
# a right-click skips and that line words.
mutate("Options/Advanced.lua",
       "\treturn not (ModuleActive(\"mybuffs\") or ModuleActive(\"combat\"))\n",
       "\treturn not ModuleActive(\"mybuffs\")\n",
       "settings-fix: the own-buff rows hidden with Combat alone",
       expect="settings-fix: the own-buff skip and wording stay with Combat alone", script=S)

# The consumables button's size drawn from a switch left on in the profile.
mutate("Options/Look.lua",
       "\t\t\t\t\tif not (ns.ModuleActive and ns.ModuleActive(\"mybuffs\")) then return true end\n\t\t\t\t\treturn not (ns.db.profile.ownBuffs and ns.db.profile.ownBuffs.apart == true)\n",
       "\t\t\t\t\treturn not (ns.db.profile.ownBuffs and ns.db.profile.ownBuffs.apart == true)\n",
       "settings-fix: the consumables button's size drawn without My Buffs",
       expect="settings-fix: the consumables button's size is not drawn without My Buffs", script=S)

# ------------------------------------------------ hunt 1216: passer-by filters for a class with none

mutate("Options/Who.lua",
       "\t\t\t\torder = 43.68,\n\t\t\t\twidth = \"full\",\n\t\t\t\thidden = OnlyReachesGroup,\n",
       "\t\t\t\torder = 43.68,\n\t\t\t\twidth = \"full\",\n",
       "settings-fix: a warrior is drawn Skip passers-by above my level",
       expect="settings-fix: camelot: a warrior is not drawn the passer-by filters", script=S)
mutate("Options/Who.lua",
       "\t\t\t\t\tif OnlyReachesGroup() then return true end\n",
       "",
       "settings-fix: a warrior is drawn the lowest rank for passers-by",
       expect="settings-fix: camelot: a warrior is not drawn the passer-by filters", script=S)
mutate("Options/Who.lua",
       "\t\t\t\tdisabled = function() return not S().strangers end,\n\t\t\t\thidden = OnlyReachesGroup,\n",
       "\t\t\t\tdisabled = function() return not S().strangers end,\n",
       "settings-fix: a warrior is drawn the classes for passers-by",
       expect="settings-fix: camelot: a warrior is not drawn the passer-by filters", script=S)

# ------------------------------------------------ hunt 1216: Mend Pet and the Pets master

# The switch greyed by a master no page draws.
mutate("Options/Look.lua",
       "\t\t\t\tdisabled = function() return ns.db.profile.beast.all == false and ns.ModuleActive(\"pets\") end,\n",
       "\t\t\t\tdisabled = function() return ns.db.profile.beast.all == false end,\n",
       "settings-fix: Mend Pet's switch greyed by the master with Pets off",
       expect="settings-fix: Mend Pet in a fight is not held by a Pets master with Pets off", script=S)
# The switch live and the button still held by it.
mutate("Modules/Combat/MendPet.lua",
       "\tif db.beast.fightMend == false or (db.beast.all == false and ns.ModuleActive(\"pets\")) then return false end\n",
       "\tif db.beast.fightMend == false or db.beast.all == false then return false end\n",
       "settings-fix: the Mend Pet button held by the master with Pets off",
       expect="settings-fix: Mend Pet in a fight is not held by a Pets master with Pets off", script=S)
# The debug line on the old rule, saying off for a button that is armed.
mutate("Modules/Combat/MendPet.lua",
       "db.beast.fightMend ~= false and not (db.beast.all == false and ns.ModuleActive(\"pets\"))) and \"on\" or \"off\",",
       "db.beast.fightMend ~= false and db.beast.all ~= false) and \"on\" or \"off\",",
       "settings-fix: the Mend Pet debug line reads the master with Pets off",
       expect="settings-fix: Mend Pet in a fight is not held by a Pets master with Pets off", script=S)

# ------------------------------------------------ hunt 1216: the place rows' reasons, and search

# Consumables only names itself although the reminders' switch greys it.
mutate("Options/Window/Layout.lua",
       "\t\t[\"who.ownDungeons\"] = function() return L[\"Needs %s ticked.\"]:format(NameOf(\"who.self\")) end,\n",
       "\t\t[\"who.ownDungeons\"] = function() return L[\"Needs %s ticked.\"]:format(NameOf(\"who.ownDungeons\")) end,\n",
       "settings-fix: Food outside names a switch that is ticked",
       expect="settings-fix: Places says which switch greys the consumables rows", script=S)
# The two rows beside it greyed without a word.
mutate("Options/Window/Layout.lua",
       "\t\t[\"who.ownCities\"] = function() return L[\"Needs %s ticked.\"]:format(NameOf(\"who.self\")) end,\n"
       "\t\t[\"who.ownDungeons\"] = function() return L[\"Needs %s ticked.\"]:format(NameOf(\"who.self\")) end,\n",
       "",
       "settings-fix: Places' own-buff rows greyed with no reason",
       expect="settings-fix: Places says which switch greys the consumables rows", script=S)

# The consumables button's settings lost to search while its switch is off.
mutate("Options/Window/Layout.lua",
       "\t\t[\"who.ownApartName\"] = \"who.ownApart\",\n\t\t[\"who.ownApartMove\"] = \"who.ownApart\",\n\t\t[\"who.ownApartKey\"] = \"who.ownApart\",\n",
       "",
       "settings-fix: search loses the consumables button's settings",
       expect="settings-fix: search finds the consumables button's settings behind its switch", script=S)
mutate("Options/Window/Layout.lua",
       "\t\t[\"appearance.suppliesSize\"] = \"who.ownApart\",\n",
       "",
       "settings-fix: search loses the consumables button's size",
       expect="settings-fix: search finds the consumables button's settings behind its switch", script=S)

mutate("Options/When.lua",
       "disabled = function() return ns.db.profile.sources.self ~= true or ns.db.profile.ownBuffs.itemsInDungeons ~= true end,\n",
       "disabled = function() return ns.db.profile.ownBuffs.itemsInDungeons ~= true end,\n",
       "settings-fix: the battleground's consumables live with the reminders off",
       expect="settings-fix: Places says which switch greys the consumables rows", script=S)

# ------------------------------------------------ the fight's own choices
CARRIED = "settings-fix: a settings string carries the fight's own choices"
REFUSED = "settings-fix: a damaged fight choice in a string is refused, and changes nothing"
mutate("Commands.lua",
       "\t\t\t\t\t\t\tkind = \"lines\"\n",
       "\t\t\t\t\t\t\tkind = nil\n",
       "settings-fix: an action's own health line is lost on the way",
       expect=CARRIED + ": healthBy", script=S)
mutate("Commands.lua",
       "\t\t\t\t\t\t\tkind = \"slotids\"\n",
       "\t\t\t\t\t\t\tkind = nil\n",
       "settings-fix: the cures of Shift and Ctrl are lost on the way",
       expect=CARRIED + ": cureFightMods", script=S)
mutate("Commands.lua",
       "\t\t\t\t\t\t\tkind = \"slots\"\n",
       "\t\t\t\t\t\t\tkind = nil\n",
       "settings-fix: the fight key's spells are lost on the way",
       expect=CARRIED + ": fightKey", script=S)
mutate("Commands.lua",
       "\t\t\t\tif not n or n <= 0 or n >= 100 or out[key] ~= nil then return nil end\n",
       "\t\t\t\tif not n then return nil end\n",
       "settings-fix: a share past the bar is taken from a string",
       expect=REFUSED, script=S)
mutate("Commands.lua",
       "\t\t\t\t\t\tif not SLOT[word] or slots[word] ~= nil then return nil end\n",
       "",
       "settings-fix: a press that does not exist is taken from a string",
       expect=REFUSED, script=S)
