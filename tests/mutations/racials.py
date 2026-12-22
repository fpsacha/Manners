# Racial abilities on the combat prompt (Modules/Combat/MomentsData.lua, RACIALS;
# Modules/Combat/Racials.lua; the senses selfcleanse and selfimpaired in
# MomentsSense.lua; the race gate in Moments.lua's Learn).
S = "runscenarios.py"
ROWS = "racials: each client's rows are its own data, off by default, on every class's list"
OFF = "racials: off by default, a dwarf's Stoneform has a switch and no card until it is on"
STONE = "racials: a dwarf with a poison sees Stoneform, one with nothing does not"
BLEED = "racials: retail's Stoneform lights for a bleed, the others' do not read one"
ESCAPE = "racials: a gnome rooted sees Escape Artist"
RACE = "racials: a non-dwarf never has the switch"
WILL = "racials: Will to Survive breaks a stun on Forever and retail, any loss of control on Mists"
NAARU = "racials: Gift of the Naaru lights at your health line, cast on you"
PLACE = "racials: the switches sit under Other actions on the In a fight page"

mutate("Modules/Combat/Racials.lua",
       "\t\tns.MOMENT_DEFAULTS[racial.key] = false\n",
       "\t\tns.MOMENT_DEFAULTS[racial.key] = true\n",
       "racials: on by default",
       expect=ROWS, script=S)
mutate("Modules/Combat/Racials.lua",
       "\t\tns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = racial.key\n",
       "",
       "racials: the Combat page's reset leaves them out",
       expect=ROWS, script=S)
mutate("Modules/Combat/Racials.lua",
       "\t\t\t\trow.slot = last\n",
       "\t\t\t\trow.slot = racial.slot or 64\n",
       "racials: every racial takes one slot",
       expect=ROWS, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\tand (row.race == nil or row.race == race)\n",
       "",
       "racials: offered to every race that knows the spell",
       expect=RACE, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t[OLD] = { Stoneform(180, POISON_DISEASE), EscapeArtist(120),",
       "\t[OLD] = { Stoneform(180, POISON_DISEASE), EscapeArtist(60),",
       "racials: Forever's Escape Artist counts Classic Era's minute",
       expect=ROWS, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t[TBC] = { Stoneform(180, POISON_DISEASE), EscapeArtist(105), Naaru({ 28880 }, 180) },",
       "\t[TBC] = { Stoneform(180, POISON_DISEASE), EscapeArtist(105) },",
       "racials: no Gift of the Naaru on Burning Crusade",
       expect=NAARU, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "local NAARU_RETAIL = { 28880, 59542, 59543, 370626, 59544, 59545, 59547, 59548, 416250, 121093 }",
       "local NAARU_RETAIL = { 28880, 59542, 59543, 370626, 59544, 59545, 59547, 416250, 121093 }",
       "racials: retail's mage has no Gift of the Naaru",
       expect=NAARU, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\treturn Row { key = \"racial_naaru\", race = \"Draenei\", category = \"self_heal\", ranks = ranks, self = true,",
       "\treturn Row { key = \"racial_naaru\", race = \"Draenei\", category = \"self_heal\", ranks = ranks,",
       "racials: Gift of the Naaru lands on the target, not on you",
       expect=NAARU, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t[MAINLINE] = { Stoneform(120, { Poison = true, Disease = true, Bleed = true }), EscapeArtist(60),",
       "\t[MAINLINE] = { Stoneform(120, POISON_DISEASE), EscapeArtist(60),",
       "racials: retail's Stoneform never reads a bleed",
       expect=BLEED, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t[OLD] = { Stoneform(180, POISON_DISEASE), EscapeArtist(120), WillToSurvive(1259718, 180, STUNS, \"stunned\"),",
       "\t[OLD] = { Stoneform(180, POISON_DISEASE), EscapeArtist(120), WillToSurvive(1259718, 180, { STUN = true, FEAR = true }, \"stunned\"),",
       "racials: Forever's Will to Survive lit by a fear",
       expect=WILL, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t\tWillToSurvive(59752, 120, { STUN = true, STUN_MECHANIC = true, FEAR = true, FEAR_MECHANIC = true, CHARM = true,",
       "\t\tWillToSurvive(59752, 120, { STUN = true, STUN_MECHANIC = true, CHARM = true,",
       "racials: Mists' human is not freed from a fear",
       expect=WILL, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "local STUNS = { STUN = true, STUN_MECHANIC = true }",
       "local STUNS = { STUN = true }",
       "racials: a stun by mechanic is no stun",
       expect=WILL, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\t\t\treturn \"yes\"\n\t\t\tend\n\t\tend\n\tend\n\tif withheld then",
       "\t\t\t\treturn \"no\"\n\t\t\tend\n\t\tend\n\tend\n\tif withheld then",
       "racials: a poison on you is never seen",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\treturn \"no\", \"no poison, disease or bleed on you\"\n",
       "\treturn \"yes\"\n",
       "racials: Stoneform lit with nothing on you",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif withheld then return \"blind\", \"your debuffs\" end\n",
       "",
       "racials: a withheld debuff counts as none",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\t\t\tand expires - now > CLEANSE_SECONDS then\n",
       "\t\t\t\tthen\n",
       "racials: a poison about to run out lights Stoneform",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\t\tif type(kind) == \"string\" and kinds[kind] and type(expires) == \"number\"\n",
       "\t\t\tif type(kind) == \"string\" and type(expires) == \"number\"\n",
       "racials: any kind of debuff lights Stoneform",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\tif Secret(rec) or Secret(rec.dispelName) or Secret(rec.expirationTime) then\n\t\t\twithheld = true\n\t\telse\n",
       "\t\tdo\n",
       "racials: a withheld kind is read as a plain one",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tlocal ok, verdict, why = pcall(CleanseWalk, slot.row.kinds or {}, now)\n"
       "\tif not ok then return Refused(verdict, \"your debuffs\") end\n"
       "\treturn verdict, why\n",
       "\treturn CleanseWalk(slot.row.kinds or {}, now)\n",
       "racials: a refused read of your debuffs throws",
       expect=STONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tlocal ok, verdict, why = pcall(ImpairWalk, \"player\", \"your debuffs\")\n",
       "\tlocal ok, verdict, why = pcall(ImpairWalk, \"target\", \"your debuffs\")\n",
       "racials: Escape Artist reads your target's debuffs",
       expect=ESCAPE, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\tif needs.missingown or needs.owngone or needs.packup or needs.selfcleanse or needs.selfimpaired then\n",
       "\t\t\tif needs.missingown or needs.owngone or needs.packup then\n",
       "racials: no aura event for your own debuffs in a fight",
       expect="racials: a debuff landing in a fight lights the card", script=S)
mutate("Modules/Combat/Options.lua",
       "\tif row.race then return \"racial\" end\n",
       "",
       "racials: a racial that heals is away from the others",
       expect=PLACE, script=S)
mutate("Modules/Combat/MomentsCard.lua",
       "\tif says == \"cleanse\" then return Pair(L[\"a poison, disease or bleed is on you\"]) end\n",
       "",
       "racials: Stoneform's card says nothing of the poison",
       expect="racials: each card says what it saw", script=S)

# Read Leyline, the Skyborne's (MomentsData.lua, Leyline; `mana` in Racials.lua,
# `manaLine` in MomentsSense.lua and Options.lua).
LEY = "racials: a skyborne mage sees Read Leyline under half mana, not over it"
LEYLINE = "racials: Read Leyline's share of mana is the one picked on the Combat page"
LEYHID = "racials: with your mana hidden, Read Leyline's share goes to the game's own read"
LEYNONE = "racials: a skyborne warrior or rogue, with no mana, has no switch for Read Leyline"

mutate("Modules/Combat/MomentsData.lua",
       "\t\tLeyline(120) },\n",
       "\t\tLeyline(60) },\n",
       "racials: Read Leyline counts one minute",
       expect=ROWS, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t\tmana = true, manaLine = 50, guard = \"twice\",",
       "\t\tmana = true, manaLine = 60, guard = \"twice\",",
       "racials: Read Leyline starts over half mana",
       expect=LEY, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\t\tmana = true, manaLine = 50, guard = \"twice\",",
       "\t\tmana = true, manaLine = 50, stop = true, guard = \"twice\",",
       "racials: Read Leyline throws away the cast under way",
       expect=LEY, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\telseif which == \"mana\" and slot and slot.row and slot.row.manaLine then\n",
       "\telseif false then\n",
       "racials: Read Leyline waits for the shared mana line",
       expect=LEYHID, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif own and own > 0 and own < 100 then return own end\n\treturn row.manaLine\n",
       "\treturn row.manaLine\n",
       "racials: the share of mana picked for Read Leyline is never read",
       expect=LEYLINE, script=S)
mutate("Modules/Combat/Racials.lua",
       "\t\t\tif last < LAST_SLOT and not (racial.mana and not ns.MANA_CLASSES[class]) then\n",
       "\t\t\tif last < LAST_SLOT then\n",
       "racials: a class with no mana gets Read Leyline",
       expect=LEYNONE, script=S)
mutate("Modules/Combat/Options.lua",
       "if SHARED[line][need] and not (need == \"lowmana\" and row.manaLine) then return true end",
       "if SHARED[line][need] then return true end",
       "racials: the shared mana line shows for Read Leyline, which does not read it",
       expect=LEYLINE, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tfor _, path in ipairs(OwnMana.paths) do section.items[#section.items + 1] = path end\n",
       "",
       "racials: Read Leyline's share of mana is on no page",
       expect=LEYLINE, script=S)
mutate("Modules/Combat/Options.lua",
       "\"moments.mana\", \"moments.manaBy\",",
       "\"moments.mana\",",
       "racials: Reset this page on Combat keeps the share of mana picked",
       expect=LEYLINE, script=S)

STOPS = "racials: Gift of the Naaru stops a cast under way before it goes out"
mutate("Modules/Combat/Moments.lua",
       "\t\t\treturn stop .. \"/cast [@player] \" .. slot.name\n",
       "\t\t\treturn \"/cast [@player] \" .. slot.name\n",
       "racials: a cast on yourself waits for the one under way",
       expect=STOPS, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\treturn stop .. line .. \"\\n/cast \" .. slot.name .. \"\\n/targetlasttarget\"\n",
       "\t\treturn line .. \"\\n/cast \" .. slot.name .. \"\\n/targetlasttarget\"\n",
       "combat-actions: Forever's cast on yourself waits for the one under way",
       expect="a self row on Forever has no macro", script=S)
