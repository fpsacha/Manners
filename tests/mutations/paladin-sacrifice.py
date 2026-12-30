# A paladin's Blessing of Sacrifice and Divine Intervention as combat cards.
S = "runscenarios.py"
P = "paladin-sacrifice: "
OFF = P + "off by default"
LEARN = P + "learned by a paladin who knows the spells (camelot)"
LEARN_TBC = P + "learned by a paladin who knows the spells (tbc)"
MISTS = P + "not offered on mists"
LIT = P + "lit on a friendly party member at low health"
SELF = P + "dark when targeting yourself"
GROUP = P + "Intervention is dark for a friendly target outside the group"
RANK = P + "with the heals lit, Lay on Hands is chosen over Sacrifice and Intervention"

mutate("Modules/Combat/MomentsData.lua",
       "\tsacrifice = false, intervention = false }",
       "\tsacrifice = true, intervention = false }",
       "paladin-sacrifice: Sacrifice on by default",
       expect=OFF, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\tsacrifice = false, intervention = false }",
       "\tsacrifice = false, intervention = true }",
       "paladin-sacrifice: Intervention on by default",
       expect=OFF, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "key = \"sacrifice\", slot = 12,",
       "key = \"sacrifice\", slot = 14,",
       "paladin-sacrifice: Sacrifice in another slot",
       expect=LEARN, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "[TBC] = { { 27148, 27147, 20729, 6940 }, 30 }",
       "[TBC] = { { 27148, 27147, 20729, 6940 }, 0 }",
       "paladin-sacrifice: Burning Crusade's Sacrifice has no cooldown",
       expect=LEARN_TBC, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "for set, spec in pairs({ [OLD] = { { 20729, 6940 }, 0 }, [TBC] =",
       "for set, spec in pairs({ [OLD] = { { 20729, 6940 }, 0 }, [MISTS] = { { 6940 }, 0 }, [TBC] =",
       "paladin-sacrifice: offered on Mists too",
       expect=MISTS, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "order = 3.4,",
       "order = 2.5,",
       "paladin-sacrifice: Sacrifice ranks ahead of the heals",
       expect=RANK, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "order = 3.6,",
       "order = 3.2,",
       "paladin-sacrifice: Intervention ranks before Sacrifice",
       expect=RANK, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "local FRIEND_LOW = { \"fight\", \"ready\", \"usable\", \"friendly\", \"notself\", \"ingroup\", \"friendlowhealth\", \"inrange\" }",
       "local FRIEND_LOW = { \"fight\", \"ready\", \"usable\", \"friendly\", \"notself\", \"friendlowhealth\", \"inrange\" }",
       "paladin-sacrifice: Intervention needs no group",
       expect=GROUP, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "local FRIEND_LOW = { \"fight\", \"ready\", \"usable\", \"friendly\", \"notself\", \"ingroup\", \"friendlowhealth\", \"inrange\" }",
       "local FRIEND_LOW = { \"fight\", \"ready\", \"usable\", \"friendly\", \"ingroup\", \"friendlowhealth\", \"inrange\" }",
       "paladin-sacrifice: Sacrifice may be cast on yourself",
       expect=SELF, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "if plain(UnitIsUnit(\"target\", \"player\")) == true then return \"no\", \"your target is you\" end",
       "",
       "paladin-sacrifice: notself never says no",
       expect=SELF, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "if plain(UnitInParty(\"target\")) == true or plain(UnitInRaid(\"target\")) ~= nil then return \"yes\" end\n",
       "do return \"yes\" end\n",
       "paladin-sacrifice: ingroup always yes",
       expect=GROUP, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "if plain(UnitInParty(\"target\")) == true or plain(UnitInRaid(\"target\")) ~= nil then return \"yes\" end\n",
       "do return \"no\", \"your target is not in your group\" end\n",
       "paladin-sacrifice: ingroup always no",
       expect=LIT, script=S)
mutate("Modules/Combat/Moments.lua",
       "if row and type(row.order) == \"number\" then return row.order end",
       "",
       "paladin-sacrifice: a row's own order is ignored",
       expect=RANK, script=S)

OWN = P + "an action's own health line decides when it lights"
OWN_PAGE = P + "an action that is on offers a health line of its own on the Combat page"

mutate("Modules/Combat/MomentsSense.lua",
       "\tlocal by = db and db.moments and db.moments.healthBy\n",
       "\tlocal by = nil\n",
       "paladin-sacrifice: an action's own health line is never read",
       expect=OWN, script=S)

mutate("Modules/Combat/Options.lua",
       "\t\t\t\thidden = function() return not OwnHealth.Shown(row) end,\n",
       "\t\t\t\thidden = function() return false end,\n",
       "paladin-sacrifice: the health line of its own shows for an action that is off",
       expect=OWN_PAGE, script=S)

mutate("Modules/Combat/Options.lua",
       "\t\t\tfor _, path in ipairs(OwnHealth.paths) do section.items[#section.items + 1] = { path, columns = 2 } end\n",
       "",
       "paladin-sacrifice: the health lines of their own are on no section",
       expect=OWN_PAGE, script=S)

mutate("Modules/Combat/Options.lua",
       "\"moments.health\", \"moments.healthBy\", \"moments.mana\",",
       "\"moments.health\", \"moments.mana\",",
       "paladin-sacrifice: Reset this page on Combat keeps the lines of their own",
       expect=OWN_PAGE, script=S)
