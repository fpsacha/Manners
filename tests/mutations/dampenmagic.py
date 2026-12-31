# Mutations for Dampen Magic and Amplify Magic on yourself (Buffs.lua,
# magicmod; GitHub issue #14). Caught by tests/scenarios/dampenmagic.lua.

S = "runscenarios.py"

mutate("Buffs.lua",
       "\t\t{ key = \"magicmod\", label = L[\"Dampen or Amplify Magic\"], optIn = true,\n\t\t\tspells = {\n\t\t\t\t{ key = \"dampenmagic\", ranks = { 10174,",
       "\t\t{ key = \"magicmod\", label = L[\"Dampen or Amplify Magic\"],\n\t\t\tspells = {\n\t\t\t\t{ key = \"dampenmagic\", ranks = { 10174,",
       "dampenmagic: on for every mage who never asked",
       expect="on a new profile, not off", script=S)

mutate("Buffs.lua",
       "\t\t\t\t{ key = \"amplifymagic\", ranks = { 10170, 10169, 8455, 1008 }, solo = \"amplifyAlone\", foe = \"amplifyFoe\" },\n",
       "",
       "dampenmagic: Amplify Magic left out on Classic Era and Forever",
       expect="dampenmagic: a mage's family on Forever", script=S)

mutate("Buffs.lua",
       "\t\t\t\t{ key = \"dampenmagic\", ranks = { 33944, 10174,",
       "\t\t\t\t{ key = \"dampenmagic\", ranks = { 10174,",
       "dampenmagic: Burning Crusade's sixth rank forgotten",
       expect="dampenmagic: a mage's family on Forever", script=S)

mutate("Buffs.lua",
       "\t\t{ 600, 10174, 10173, 8451, 8450, 604 }, -- Dampen Magic (10 min)\n\t\t{ 600, 10170, 10169, 8455, 1008 }, -- Amplify Magic (10 min)\n\t\t{ 3600, 1302303,",
       "\t\t{ 3600, 1302303,",
       "dampenmagic: Forever has no length for it",
       expect="its length is not ten minutes", script=S)

# --- only when alone ---

mutate("Core.lua",
       "\t\tif spell.solo and addon.db.profile.ownBuffs[spell.solo] ~= false\n",
       "\t\tif false and addon.db.profile.ownBuffs[spell.solo] ~= false\n",
       "dampenmagic: offered in a group with the switch on",
       expect="offered in a group with the switch on", script=S)

mutate("Core.lua",
       "\t\tif spell.solo and addon.db.profile.ownBuffs[spell.solo] ~= false\n",
       "\t\tif spell.solo\n",
       "dampenmagic: the switch never read",
       expect="the switch off, not offered in a group", script=S)

mutate("Core.lua",
       "\t\t\tand (plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0 then\n\t\t\treturn nil, up, left, \"grouped\", spell\n",
       "\t\t\tthen\n\t\t\treturn nil, up, left, \"grouped\", spell\n",
       "dampenmagic: held back alone too",
       expect="dampenmagic: in a group Dampen Magic waits", script=S)

mutate("Buffs.lua",
       "\t\t\t\t{ key = \"dampenmagic\", ranks = { 10174, 10173, 8451, 8450, 604 }, solo = \"dampenAlone\", foe = \"dampenFoe\" },\n",
       "\t\t\t\t{ key = \"dampenmagic\", ranks = { 10174, 10173, 8451, 8450, 604 }, foe = \"dampenFoe\" },\n",
       "dampenmagic: Forever's not marked solo",
       expect="offered in a group with the switch on", script=S)

mutate("Core.lua",
       "\t\t\tdampenAlone = true,\n",
       "\t\t\tdampenAlone = false,\n",
       "dampenmagic: the switch off by default",
       expect="a new profile's switch is", script=S)

mutate("Commands.lua",
       "\t\telseif why == \"grouped\" then\n",
       "\t\telseif false then\n",
       "dampenmagic: /manners debug quiet about the group",
       expect="/manners debug says", script=S)

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tns.db.profile.ownBuffs.dampenAlone = value == true\n",
       "\t\t\t\t\tns.db.profile.ownBuffs.dampenAlone = true\n",
       "dampenmagic: the switch writes nothing",
       expect="turning it off wrote nothing", script=S)

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\thidden = function() return Moot(\"dampenmagic\", \"magicmod\") end,\n",
       "\t\t\t\thidden = function() return false end,\n",
       "dampenmagic: the switch shown to every mage",
       expect="shown to a mage without Dampen Magic", script=S)

mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t{ \"who.ownDampenAlone\", indent = true },\n",
       "",
       "dampenmagic: the switch not placed on the page",
       expect="ownDampenAlone", script=S)

mutate("Buffs.lua",
       "\t\t\t\t{ key = \"amplifymagic\", ranks = { 10170, 10169, 8455, 1008 }, solo = \"amplifyAlone\", foe = \"amplifyFoe\" },\n",
       "\t\t\t\t{ key = \"amplifymagic\", ranks = { 10170, 10169, 8455, 1008 }, foe = \"amplifyFoe\" },\n",
       "dampenmagic: Amplify Magic not held by its switch",
       expect="dampenmagic: Amplify Magic waits in a group", script=S)

mutate("Buffs.lua",
       "8455, 1008 }, solo = \"amplifyAlone\", foe = \"amplifyFoe\" },\n",
       "8455, 1008 }, solo = \"dampenAlone\", foe = \"amplifyFoe\" },\n",
       "dampenmagic: Amplify Magic follows Dampen's switch",
       expect="Dampen's switch off let Amplify Magic through", script=S)

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tns.db.profile.ownBuffs.amplifyAlone = value == true\n",
       "\t\t\t\t\tns.db.profile.ownBuffs.amplifyAlone = true\n",
       "dampenmagic: Amplify's switch writes nothing",
       expect="Amplify's switch off wrote nothing", script=S)

mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t{ \"who.ownAmplifyAlone\", indent = true },\n",
       "",
       "dampenmagic: Amplify's switch not placed on the page",
       expect="ownAmplifyAlone", script=S)

# With no enemy near, offered anyway (the spell's own switch never read).
mutate("Core.lua",
       "\t\tif spell.foe and addon.db.profile.ownBuffs[spell.foe] ~= false and not ns.EnemyNear() then\n",
       "\t\tif false then\n",
       "dampenmagic: offered with no enemy near",
       expect="offered with no enemy near", script=S)

# The enemy switch off by default.
mutate("Core.lua",
       "\t\t\tdampenFoe = true,\n",
       "\t\t\tdampenFoe = false,\n",
       "dampenmagic: the enemy switch off by default",
       expect="the enemy switch is not on on a new profile", script=S)

# An enemy on a nameplate never counts.
mutate("Favours.lua",
       "\tfor token in pairs(ns.nameplateUnits) do\n\t\tif Foe(token) and Close(token) then return true end\n\tend\n",
       "",
       "dampenmagic: an enemy's nameplate never counts",
       expect="an enemy on a nameplate, and not offered", script=S)

# Any nameplate on screen counts as near, 45 yards off.
mutate("Favours.lua",
       "\t\tif Foe(token) and Close(token) then return true end\n",
       "\t\tif Foe(token) then return true end\n",
       "dampenmagic: an enemy far off counts as near",
       expect="offered for an enemy whose nameplate is out of Fire Blast's reach", script=S)

# With Fire Blast silent, nobody is near.
mutate("Favours.lua",
       "\treturn ns.ShoutSure(unit)\nend\nfunction ns.EnemyNear()\n",
       "\treturn false\nend\nfunction ns.EnemyNear()\n",
       "dampenmagic: with Fire Blast silent nobody is near",
       expect="Fire Blast silent, and an enemy 15 yards off brings nothing", script=S)

# With Fire Blast silent, everybody is near.
mutate("Favours.lua",
       "\treturn ns.ShoutSure(unit)\nend\nfunction ns.EnemyNear()\n",
       "\treturn true\nend\nfunction ns.EnemyNear()\n",
       "dampenmagic: with Fire Blast silent everybody is near",
       expect="Fire Blast silent, offered for an enemy 35 yards off", script=S)

# A targeted enemy never counts.
mutate("Favours.lua",
       "\tif Foe(\"target\", true) then return true end\n",
       "",
       "dampenmagic: a targeted enemy never counts",
       expect="an enemy targeted, and not offered", script=S)

# Dampen Magic not marked as wanting an enemy.
mutate("Buffs.lua",
       "{ key = \"dampenmagic\", ranks = { 10174, 10173, 8451, 8450, 604 }, solo = \"dampenAlone\", foe = \"dampenFoe\" },",
       "{ key = \"dampenmagic\", ranks = { 10174, 10173, 8451, 8450, 604 }, solo = \"dampenAlone\" },",
       "dampenmagic: Dampen Magic offered with no enemy near",
       expect="offered with no enemy near", script=S)

# --- a switch each (Buffs.lua, `foe`; ns.SplitFoeOnly) ---

# The old shared switch, off, carried to Dampen Magic's alone.
mutate("Core.lua",
       "\t\town.dampenFoe, own.amplifyFoe, own.barrierFoe = false, false, false\n",
       "\t\town.dampenFoe = false\n",
       "dampenmagic: the old enemy switch off carried to one spell",
       expect="the old shared enemy switch, off, turns each of the three off", script=S)

# Amplify Magic held by Dampen Magic's enemy switch.
mutate("Buffs.lua",
       "{ key = \"amplifymagic\", ranks = { 10170, 10169, 8455, 1008 }, solo = \"amplifyAlone\", foe = \"amplifyFoe\" },",
       "{ key = \"amplifymagic\", ranks = { 10170, 10169, 8455, 1008 }, solo = \"amplifyAlone\", foe = \"dampenFoe\" },",
       "dampenmagic: Amplify Magic follows Dampen's enemy switch",
       expect="Dampen's switch off let Amplify Magic through with nobody near", script=S)

# An enemy switch that writes nothing.
mutate("Modules/MyBuffs/Options.lua",
       "\t\t\tns.db.profile.ownBuffs[key] = value == true\n",
       "\t\t\tns.db.profile.ownBuffs[key] = true\n",
       "dampenmagic: an enemy switch writes nothing",
       expect="turning the enemy switch off wrote nothing", script=S)

# Ice Barrier's switch shown to a mage who never learned it.
mutate("Modules/MyBuffs/Options.lua",
       "\tif not (spell and family and ns.OwnSpellKnown(spell)) then return true end\n",
       "",
       "dampenmagic: the enemy switches shown to every mage",
       expect="Ice Barrier's switch shown to a mage without it", script=S)

# Ice Barrier's switch left off the page.
mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t{ \"who.ownBarrierFoe\", indent = true },\n",
       "",
       "dampenmagic: Ice Barrier's enemy switch not placed on the page",
       expect="ownBarrierFoe", script=S)
