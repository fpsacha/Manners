# The Services module's third pass (22 December 2026): what its page shows each
# class, and which requests are answered, by whom and how. Every fault put back
# has to be caught by the scenario of tests/scenarios/third-services.lua that
# names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-services: "
PAGE = "Modules/Services/Options.lua"
MODULE = "Modules/Services/Courtesy.lua"

# ------------------------------------------------ the page
SWITCH = P + "each service shows its switch, and what it waits for, before anybody may ask"
mutate(PAGE,
       "\t\thidden = function() return not Courtesy.Has(key) end,\n\t\tdisabled = Waits,\n",
       "\t\thidden = function() return not (Profile().sources.asked and Courtesy.Has(key)) end,\n\t\tdisabled = Waits,\n",
       "third-services: portals, stones and summons have no switch until chat is listened to",
       expect=SWITCH, script=S)
mutate(PAGE,
       "\t\t\tif profile and not profile.sources.asked then\n",
       "\t\t\tif false then\n",
       "third-services: a greyed service does not say what to turn on",
       expect=SWITCH, script=S)
mutate(PAGE,
       "\t\t\tif InCombatLockdown() then return L[\"Available after the fight.\"] end\n",
       "",
       "third-services: a service greyed in a fight says nothing",
       expect=SWITCH, script=S)
FOLD = P + "a shut fold says whether its service is on"
mutate(PAGE,
       "\tif section.fold then section.summary = Summary(section.key) end\n",
       "",
       "third-services: a shut service counts its settings",
       expect=FOLD, script=S)
mutate(PAGE,
       "\t\t\tif on and not (profile and profile.sources.asked) then return L[\"Waiting for the switch above\"] end\n",
       "",
       "third-services: a service nobody can ask for says On",
       expect=FOLD, script=S)
mutate(PAGE,
       "\tnoCaption = true,\n",
       "",
       "third-services: the page says to leave its services alone",
       expect=FOLD, script=S)
mutate(PAGE,
       "\tnoCaption = true,\n",
       "\tnoCaption = true,\n\tsubpages = { { \"services.module\", \"services.water\" }, { \"services.healthstone\" },\n"
       "\t\t{ \"services.waterwalking\" } },\n",
       "third-services: a nameless tab over the services",
       expect=P + "no class finds a nameless tab over the services", script=S)
mutate(MODULE,
       "profile.sources[LEGACY[name] or SETTING[name]] == true",
       "profile.sources[SETTING[name]] == true",
       "third-services: an old profile's water and food are gone",
       expect=P + "water and food have one switch each, and an old profile keeps both", script=S)
mutate(PAGE,
       "\t\t\ttarget = L[\"My target\"],\n",
       "\t\t\ttarget = L[\"Your target.\"],\n",
       "third-services: the box for your target is a sentence",
       expect=P + "the box for your target is a whole word in every language", script=S)
mutate(PAGE,
       "\t\t\"who.courtesyHealthstones\", \"who.courtesySummons\", \"who.courtesySoulstone\", \"who.courtesyLevitate\",\n"
       "\t\t\"who.courtesyWaterWalking\" }) do\n",
       "\t\t}) do\n",
       "third-services: the simple view has a mage's services alone",
       expect=P + "the simple view has every class's own service switches", script=S)
PETS = P + "the simple view of Pets has its switches"
mutate("Modules/Pets/Options.lua",
       "\t\tcoreLayout.simple.items[\"who.beastAll\"] = true\n\t\tcoreLayout.simple.items[\"who.beastBond\"] = true\n",
       "",
       "third-services: a hunter's simple Pets page is empty",
       expect=PETS, script=S)
mutate("Modules/Pets/Options.lua",
       "\tlayout.simple.items[\"who.beastCompanion\"] = true\n",
       "",
       "third-services: the companion is not in the simple view",
       expect=PETS, script=S)
NONE = P + "a class with no service is told so, and has no switch that does nothing there"
mutate(PAGE,
       "\t\thidden = Nothing,\n",
       "",
       "third-services: a class with no service is asked who may ask for one",
       expect=NONE, script=S)
mutate(PAGE,
       "order = 13.984, hidden = function() return not Nothing() end,\n",
       "order = 13.984, hidden = function() return true end,\n",
       "third-services: a class with no service finds an empty page",
       expect=NONE, script=S)
ALONE = P + "a class with no prompt finds its services, or the word that it has none"
mutate("Options/Who.lua",
       " and key ~= \"servicesNone\" then\n",
       " then\n",
       "third-services: a rogue finds an empty page",
       expect=ALONE, script=S)
mutate("Options/Who.lua",
       "\t\t\tand not key:find(\"^courtesy\") and key ~= \"servicesAsked\" and",
       "\t\t\tand",
       "third-services: a retail warlock without My Buffs finds no service to turn on",
       expect=ALONE, script=S)
RESET = P + "the page's reset leaves a switch that is not on it"
mutate("Options/Advanced.lua",
       "\t\treturn path == \"sources.asked\" and #(_G.MannersAPI:ServiceKinds() or {}) == 0\n",
       "",
       "third-services: the reset turns off a switch that is not on the page",
       expect=RESET, script=S)
mutate("Options/Advanced.lua",
       "\t\treturn path == \"sources.asked\" and #(_G.MannersAPI:ServiceKinds() or {}) == 0\n",
       "\t\treturn path == \"sources.asked\"\n",
       "third-services: the reset leaves the switch that leads the page",
       expect=RESET, script=S)

# ------------------------------------------------ what each client gives
SELF = P + "Slow Fall and Levitate are given only where the game casts them at somebody else"
mutate(MODULE,
       "\t\tportal = { spells = { 10059, 11416, 11419, 11417, 11418, 11420 }, reagent = RUNE_OF_PORTALS },\n",
       "\t\tslowfall = { spell = 130, aura = 130, reagent = 17056, targeted = true },\n"
       "\t\tportal = { spells = { 10059, 11416, 11419, 11417, 11418, 11420 }, reagent = RUNE_OF_PORTALS },\n",
       "third-services: Slow Fall offered where it lands on the mage",
       expect=SELF, script=S)
mutate(MODULE,
       "\tSHAMAN = { waterwalking = CLASSIC_WATER_WALKING },\n",
       "\tPRIEST = { levitate = { spell = 1706, aura = 1706, reagent = 17056, targeted = true } },\n"
       "\tSHAMAN = { waterwalking = CLASSIC_WATER_WALKING },\n",
       "third-services: Levitate offered where it lands on the priest",
       expect=SELF, script=S)
mutate(MODULE,
       "\t\t\tif Known(row.spell) and ItemCooling(row.item) then return nil, \"cooldown\" end\n",
       "",
       "third-services: a Soulstone made while the last one cools down",
       expect=P + "a Soulstone still cooling down is not made again", script=S)
GROUP = P + "a spell for your party or raid is not offered to a passer-by"
mutate(MODULE,
       "\tif kind.groupOnly and not inGroup then return nil, \"group\" end\n",
       "",
       "third-services: a spell for the group offered to a passer-by",
       expect=GROUP, script=S)
mutate(MODULE,
       "\t\t\treagent = SOUL_SHARD, targeted = true, groupOnly = true },\n",
       "\t\t\treagent = SOUL_SHARD, targeted = true },\n",
       "third-services: a Burning Crusade Soulstone made for a passer-by",
       expect=GROUP, script=S)
mutate(MODULE,
       "\tif not kind.auras then return AuraUp(unit, kind.aura or kind.spell) end\n",
       "\tif true then return AuraUp(unit, kind.aura or kind.spell) end\n",
       "third-services: Levitate looked for by an id nobody wears",
       expect=P + "somebody already floating is not offered Levitate again", script=S)

# ------------------------------------------------ who is heard
NAMES = P + "with full names only, the service's own name is heard and a nickname is not"
mutate(MODULE,
       "\t\t\t\tfor _, entry in ipairs(FULL[name] or {}) do split(ask.names, entry) end\n",
       "",
       "third-services: full names are not read",
       expect=NAMES, script=S)
mutate(MODULE,
       "\t\t\t\t\tfor _, item in ipairs(row.items or { row.item }) do own(ns.ReagentName(item)) end\n",
       "",
       "third-services: the item's own name is not read",
       expect=NAMES, script=S)
mutate(MODULE,
       "\t\t\t\tif Courtesy.ServiceSetting(name, \"matching\", \"aliases\") == \"aliases\" then\n",
       "\t\t\t\tif true then\n",
       "third-services: nicknames read with full names only",
       expect=NAMES, script=S)
mutate(MODULE,
       "\tsoulstone = { \"soulstone pls\" },\n",
       "",
       "third-services: a soulstone asked for in a longer sentence is not heard",
       expect=NAMES, script=S)
WHO = P + "a choice about fights or places leaves who is answered as it was"
mutate(MODULE,
       "\tif config == nil or (config.scopes == nil and config.enabled == nil) then return true end\n",
       "\tif config == nil then return true end\n",
       "third-services: any choice under a service stops it answering /say",
       expect=WHO, script=S)
mutate(MODULE,
       "\tif config == nil or (config.scopes == nil and config.enabled == nil) then return true end\n",
       "\tif config == nil or config.scopes == nil then return true end\n",
       "third-services: a service with a switch of its own answers /say",
       expect=WHO, script=S)

mutate(MODULE,
       "\tif value and SourceOn(name) then value = nil end\n",
       "",
       "third-services: an old profile's water, off and on again, stops answering /say",
       expect=WHO, script=S)

# ------------------------------------------------ the press
HELP = P + "a service for a passer-by asks for a friendly target first"
mutate("Prompt/Macro.lua",
       "\tlocal lands = not stage or stage == \"targetcast\" or stage == \"item\"\n",
       "\tlocal lands = not stage\n",
       "third-services: a service cast at whoever is targeted",
       expect=HELP, script=S)
mutate(MODULE,
       "\t\tlines[2] = \"/use \" .. (record.guarded and \"[help] \" or \"\") .. \"item:\" .. plan.item\n",
       "\t\tlines[2] = \"/use item:\" .. plan.item\n",
       "third-services: a Soulstone used on whoever is targeted",
       expect=HELP, script=S)

# ------------------------------------------------ a trade called off
OFF = P + "a trade called off is offered again, and one that went through is not"
mutate(MODULE,
       "\tif trade and trade.closed then TakeBack(trade) end\n",
       "",
       "third-services: a trade called off counts as given",
       expect=OFF, script=S)
mutate(MODULE,
       "\tif trade.who ~= nil then rest[trade.who] = nil end\n",
       "",
       "third-services: your target is left alone after a trade called off",
       expect=OFF, script=S)
mutate(MODULE,
       "\t\t\t\tback.expires = math.max(back.expires or 0, now + 30)\n",
       "",
       "third-services: a request put back has run out already",
       expect=OFF, script=S)
mutate(MODULE,
       "\t\tlocal done = given\n\t\tForgetTrade()\n",
       "\t\tlocal done = given\n",
       "third-services: a trade that went through is offered again",
       expect=OFF, script=S)
mutate(MODULE,
       "\t\t\tif not newer then\n",
       "\t\t\tif true then\n",
       "third-services: a trade called off brings back an older request",
       expect=P + "a trade called off does not bring back what they have asked again", script=S)
mutate(MODULE,
       "\t\t\t\tif other == request or other == back then\n",
       "\t\t\t\tif other == request then\n",
       "third-services: of two requests in one trade called off one is lost",
       expect=P + "two requests answered in one trade both come back when it is called off", script=S)
HELD = P + "a trade called off in a fight is held through it, once, as every request is"
mutate(MODULE,
       "\t\t\t\tif InCombatLockdown() and not back.held then back.fight = true end\n",
       "",
       "third-services: a trade called off in a fight has run out by its end",
       expect=HELD, script=S)
mutate(MODULE,
       "\t\t\t\tif InCombatLockdown() and not back.held then back.fight = true end\n",
       "\t\t\t\tif InCombatLockdown() then back.fight = true end\n",
       "third-services: a trade called off is held through one fight after another",
       expect=HELD, script=S)
mutate(MODULE,
       "\t\tCalledOff()\n\t\tns.Guard(\"courtesy trade\", Courtesy.TradeOpened)\n",
       "\t\tForgetTrade()\n\t\tns.Guard(\"courtesy trade\", Courtesy.TradeOpened)\n",
       "third-services: a trade opened again at once is left empty",
       expect=P + "a trade opened again a moment after it closed is filled again", script=S)
