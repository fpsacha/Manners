# The third pass over the fight buttons: every fault put back has to be caught by the
# scenario of tests/scenarios/third-fightbuttons.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-fightbuttons: "
CF = "Modules/Combat/CureFight.lua"
BF = "Modules/Combat/BreakFree.lua"
MP = "Modules/Combat/MendPet.lua"
NEED = "Modules/Combat/CureNeed.lua"
LAY = "Modules/Combat/Layout.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


# ------------------------------------------------ WoW Forever: only the game knows
AGAIN = "forever: the first of two clicks says to click again"
_m(NEED, "\tagain:SetText(L[\"Click again to cure\"])\n", "",
   "nothing on the screen asks for the second click", AGAIN)
_m("Options/Look.lua", "\t\t\t\t\tlocal twice = ns.CureNeed and ns.CureNeed.TwoClicks()\n",
   "\t\t\t\t\tlocal twice = false\n",
   "the switch's tooltip never speaks of two clicks", AGAIN)
_m(NEED, "\treturn caps.secretRestrictions == true and probed ~= false\n", "\treturn true\n",
   "two clicks are spoken of where one casts", "classic era: one click casts, and nothing speaks of two")
_m("Selftest.lua", " or ns.CureNeed and ns.CureNeed.Has(index) and \"no key: two clicks cast\"\n", "\n",
   "the self-test says a click casts where two do", AGAIN)
COVERS = "forever: no unseen button of a party member takes clicks where nobody can be read"
_m(CF, "\treturn db.prompt.cureFightPeople == true and not (CureNeed ~= nil and CureNeed.Has(1))\n",
   "\treturn db.prompt.cureFightPeople == true\n",
   "party buttons that can never light swallow clicks", COVERS)
_m("Options/Look.lua", " or (ns.CureNeed ~= nil and ns.CureNeed.Has(1))\n", "\n",
   "the party buttons' switch is offered where it does nothing", COVERS)
_m("Options/Window/Layout.lua", "ns.CureLearned() and not ns.CureNeed.TwoClicks()\n", "ns.CureLearned()\n",
   "the search box promises the party buttons' switch where it never comes", COVERS)
_m(CF, "\treturn db.prompt.cureFightPeople == true and not (CureNeed ~= nil and CureNeed.Has(1))\n",
   "\treturn false\n",
   "no client has a button for each person", "classic era: a party member's button is there and lights")
READS = "forever: reads that all throw are not made again in the same fight"
_m(CF, "\tif flushDue or refused then return end\n", "\tif flushDue then return end\n",
   "a new target still asks for auras nobody may have", READS)
_m(CF, "\t\tCureFight.frame:UnregisterEvent(\"UNIT_AURA\")\n", "",
   "every aura of a raid is still heard after the reads were refused", READS)
_m(CF, "\tfightOn, refused = true, false\n", "\tfightOn = true\n",
   "one refused fight stops the reads for good", READS)

# ------------------------------------------------ a button nobody can see
WOTF = "no key: a click on an unseen Will of the Forsaken casts nothing"
_m(BF, "\tcover:SetShown(fightOn and fadeTo == 0 and mouseOn and not retrying)\n",
   "\tcover:SetShown(false)\n",
   "a click on empty ground casts Will of the Forsaken", WOTF)
_m(BF, "and mouseOn and not retrying)\n", "and mouseOn)\n",
   "a loss still being read refuses the click", WOTF)
_m(BF, "\tcover:SetShown(fightOn and fadeTo == 0 and", "\tcover:SetShown(fightOn and",
   "the lit Will of the Forsaken button refuses the click", WOTF)
_m(BF, "cover:SetShown(fightOn and fadeTo == 0 and mouseOn and", "cover:SetShown(fightOn and fadeTo == 0 and",
   "with a key bound Will of the Forsaken's cover takes the world's clicks", WOTF)
_m(BF, "and mouseOn and not retrying)\n", "and keyLabel == nil and not Always() and not retrying)\n",
   "Will of the Forsaken put out of sight in a fight is cast by a click on empty ground", WOTF)
PET = "no key: a click on an unseen Mend Pet button casts nothing"
_m(MP, "\tcover:SetShown(fightOn and fadeTo == 0 and mouseOn)\n",
   "\tcover:SetShown(false)\n",
   "a click on empty ground casts Mend Pet", PET)
_m(MP, "\tcover:SetShown(fightOn and fadeTo == 0 and", "\tcover:SetShown(fightOn and",
   "the lit Mend Pet button refuses the click", PET)
_m(MP, "cover:SetShown(fightOn and fadeTo == 0 and mouseOn)", "cover:SetShown(fightOn and fadeTo == 0)",
   "with a key bound Mend Pet's cover takes the world's clicks", PET)
_m(MP, "cover:SetShown(fightOn and fadeTo == 0 and mouseOn)", "cover:SetShown(fightOn and fadeTo == 0 and keyLabel == nil and not Always())",
   "Mend Pet put out of sight in a fight is cast by a click on empty ground", PET)

# ------------------------------------------------ where the buttons stand
PLACED = "wherever the cure is put, its party buttons lie on no card and not on the prompt"
GROUPS = "Modules/Combat/Groups.lua"
_m(GROUPS, "\t\t\tif math.abs(x - c.x) < w + c.cell / 2 and", "\t\t\tif false and math.abs(x - c.x) < w + c.cell / 2 and",
   "the party buttons lie on a card", PLACED)
_m(GROUPS, "\t\tif prompt and math.abs(x - prompt[1]) < w", "\t\tif false and math.abs(x - prompt[1]) < w",
   "the party buttons lie on the buff prompt", PLACED)
_m(GROUPS, "\ttaken[#taken + 1] = { pick[1]", "\ttaken = { pick[1]",
   "the second cure's party buttons lie on the first's", PLACED)
_m(GROUPS, "\t\tif screen and (x - w < -sw / 2", "\t\tif false and (x - w < -sw / 2",
   "the party buttons leave the screen", PLACED)
_m(CF, "\t\tperson.cover:SetFrameLevel(11)\n", "\t\tperson.cover:SetFrameLevel(400)\n",
   "an unseen party button's cover is over the cards", PLACED)
_m("Modules/Combat/Moments.lua", "\t-- Once more clear of whatever moved since, and whole on the screen.\n\tPlace()\n", "",
   "a prompt brought onto the party buttons takes their clicks for a fight",
   "a prompt brought onto them moves the cure's party buttons by the next pull")
for _client in ("forever", "classic era"):
    _m(BF, "Layout.AddCard({ key = KEY, rank = -1,", "Layout.AddCard({ key = KEY, rank = 9,",
       "a cover of the cure swallows the click on Will of the Forsaken (%s)" % _client,
       "%s: will of the forsaken lit is above every cover of the cure" % _client)
_m("Modules/Combat/Init.lua", "\tif ns.Moments and ns.Moments.Resume then api:Guard(\"combat actions resume\", ns.Moments.Resume, ns.Moments) end\n", "",
   "the buttons stand where the old profile had them", "a profile's places count from its first fight")

# ------------------------------------------------ switched off in a fight
_m(CF, "\tif not Active() or slots[1].armedMacro == nil then return false end\n",
   "\tif not CureFight.Applies(Profile()) then return false end\n",
   "the cure switched off in a fight stays lit", "the cure switched off in a fight goes on till its end")
_m(MP, "\tif not Active() or armedMacro == nil then return false end\n",
   "\tif not button or not MendPet.Applies(Profile()) then return false end\n",
   "Mend Pet switched off in a fight stays lit", "mend pet switched off in a fight goes on till its end")

# ------------------------------------------------ other people's casts
_m(CF, "\tframe:RegisterUnitEvent(\"UNIT_SPELLCAST_SUCCEEDED\", \"player\")\n",
   "\tframe:RegisterEvent(\"UNIT_SPELLCAST_SUCCEEDED\")\n",
   "the cure button hears everybody's casts", "forever: only your own casts are heard (the cure)")
_m(CF, "\tframe:UnregisterEvent(\"UNIT_SPELLCAST_SUCCEEDED\")\n", "",
   "the cure button hears casts out of a fight", "forever: only your own casts are heard (the cure)")
_m(MP, "\t\tframe:RegisterUnitEvent(\"UNIT_SPELLCAST_SUCCEEDED\", \"player\")\n",
   "\t\tframe:RegisterEvent(\"UNIT_SPELLCAST_SUCCEEDED\")\n",
   "Mend Pet hears everybody's casts", "forever: only your own casts are heard (Mend Pet)")
_m(BF, "\tBreakFree.frame:RegisterUnitEvent(\"UNIT_SPELLCAST_SUCCEEDED\", \"player\")\n",
   "\tBreakFree.frame:RegisterEvent(\"UNIT_SPELLCAST_SUCCEEDED\")\n",
   "Will of the Forsaken hears everybody's casts", "forever: only your own casts are heard (break free)")

# ------------------------------------------------ the wards
WARDS = "a class with no ward pays nothing for the ward switch"
_m("Modules/Combat/Wards.lua", "\tif not hearing and ROWS.fire.id == nil", "\tif ROWS.fire.id == nil",
   "a class with no ward learns its spells at every scan", WARDS)

# ------------------------------------------------ what is never to be cured
HURTS = "a debuff that hurts when it is cured lights no button"
_m("Modules/Combat/Cures.lua",
   "\t\t[34438] = true, [34439] = true, [35183] = true, [43522] = true,\n\t\t-- Curse of Boundless Agony", "\t\t-- Curse of Boundless Agony",
   "Burning Crusade cures a creature's Unstable Affliction", "tbc: %s (Magic)" % HURTS)
_m("Modules/Combat/Cures.lua", "\t\t[45032] = true, [45034] = true,\n", "",
   "Burning Crusade cures a curse that jumps", "tbc: %s (Curse)" % HURTS)
_m("Modules/Combat/Cures.lua", "\t\t[89421] = true, [89435] = true,\n", "",
   "Mists cures a debuff that bounces", "mists: %s (Magic)" % HURTS)
_m("Modules/Combat/Cures.lua", "\t\t[45032] = true, [45034] = true, -- Curse of Boundless Agony, as above\n", "",
   "Mists cures a curse that jumps", "mists: %s (Curse)" % HURTS)

# ------------------------------------------------ what it says, and how it moves
SAYS = "the cure's first line is who needs it, in their class colour"
_m(CF, "\t\tslot.says = who .. (count", "\t\tslot.says = tostring(spell.name) .. who .. (count",
   "the cure's first line opens with the spell", SAYS)
_m(CF, ".. L[\"%s -- %s\"]:format(reason, what)\n", ".. what\n",
   "the cure says nothing of the debuff", SAYS)
_m(CF, "(count > 1 and (\" |cff999999+%d|r\"):format(count - 1) or \"\")", "\"\"",
   "the cure says nothing of the others in need", SAYS)
_m(CF, "slot.look.word:SetText(told and (rec.kind and ns.CureWord(rec.kind) or L[\"Debuff\"]) or who)", "slot.look.word:SetText(who)",
   "the cure's card does not say what they have", SAYS)
STILL = " lit has a card's gold edge and its word, and nothing on it moves"
_m(BF, "\tlook.word:SetText(bright and word or \"\")\n", "", "Will of the Forsaken's card has no word", "Will of the Forsaken" + STILL)
_m(MP, "\tlook.word:SetText(lit and L[\"Pet low\"] or \"\")\n", "", "Mend Pet's card has no word", "Mend Pet" + STILL)
_m(LAY, "\tCard.Picture(look.art, frame, size)\n", "", "a fight button's icon is not a card's", "the cure" + STILL)
BANNER = "calm animations: the achievement banner fades and neither slides nor shines"
_m("Modules/Achievements/Banner.lua", "\tlocal off = calm and 0 or 1 - into\n", "\tlocal off = 1 - into\n",
   "calm animations, and the banner slides", BANNER)
_m("Modules/Achievements/Banner.lua", "\tlocal lit = not calm and light > 0 and light < 1\n", "\tlocal lit = light > 0 and light < 1\n",
   "calm animations, and a light crosses the banner", BANNER)
