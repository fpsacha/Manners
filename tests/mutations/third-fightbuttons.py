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
PLACED = "wherever the cure is put, none of its buttons lies on the prompt"
for _shape in ("left", "low", "up"):
    _m(CF, "\t\t\tif clear then return shape end\n",
       "\t\t\tif clear and shape ~= \"%s\" then return shape end\n" % _shape,
       "the cure's buttons never turn round (%s)" % _shape, PLACED)
_m(CF, "0, Layout.GAP + (people and size + PEOPLE_GAP or 0))\n", "0, Layout.GAP)\n",
   "stacked up, the second cure lies on the first's party buttons", PLACED)
_m(CF, "\tlocal secondKey = size .. \":\" .. shape .. \":\" .. tostring(people)\n",
   "\tlocal secondKey = tostring(size)\n",
   "the second cure is not put again when the shape turns", PLACED)
_m(CF, "\t\tif x then x = x + size + Layout.GAP end\n", "\t\tx = nil\n",
   "a cure hung on a moved break free never looks where it is",
   "the cure hung on a break free put under the prompt keeps its party buttons off it")
_m("Modules/Combat/Placement.lua",
   "\tif Layout.Spot(\"@breakfree\") or Layout.Spot(\"@cure\") then ReplaceFight() end\n",
   "\tif Layout.AttachGet(\"@breakfree\") or Layout.AttachGet(\"@cure\") then ReplaceFight() end\n",
   "a taller prompt grows into a dragged cure's buttons",
   "a prompt made taller moves the buttons of a cure dragged beside it")
EDGE = "near the screen's left edge a cure at the prompt's left keeps its party buttons apart"
_m(CF, "\tfor pass = 1, 2 do\n", "\tfor pass = 2, 2 do\n",
   "at the screen's edge the party buttons lie on each other", EDGE)
_m(LAY, "\tif screen and (x - w / 2 < screen[1] or ", "\tif false and (x - w / 2 < screen[1] or ",
   "nobody asks where the screen ends", EDGE)
_m(CF, "\tif not InCombatLockdown() then Place(Profile().prompt) end\n", "",
   "a prompt brought near the edge has the cure's party buttons on each other for a fight",
   "a prompt brought near the edge moves the cure's party buttons by the next pull")
for _client in ("forever", "classic era"):
    _m(BF, "\tbutton:SetFrameLevel(button:GetFrameLevel() + 20)\n", "",
       "a cover of the cure swallows the click on Will of the Forsaken (%s)" % _client,
       "%s: will of the forsaken lit is above every cover of the cure" % _client)
_m(LAY, "\tif not (hw and ns.BreakFree and ns.BreakFree.Applies()) then return true end\n", "\tif true then return true end\n",
   "the cure's buttons are put on the break-free button", "nothing of the cure is put on the break-free button")
PROFILE = "a profile's places count from its first fight"
_m("Modules/Combat/Init.lua", "\tif ns.BreakFree then api:Guard(\"combat break free place\", ns.BreakFree.Replace) end\n", "",
   "Will of the Forsaken stands where the old profile had it", PROFILE)
_m("Modules/Combat/Init.lua", "\tif ns.CureFight then api:Guard(\"combat cure place\", ns.CureFight.Replace) end\n", "",
   "the cure stands where the old profile had it", PROFILE)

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
_m(CF, "\t\tslot.nameText:SetText(WhoText(unit, rec) .. ", "\t\tslot.nameText:SetText(tostring(spell.name) .. WhoText(unit, rec) .. ",
   "the cure's first line opens with the spell", SAYS)
_m(CF, "\t\tslot.keyText:SetText(L[\"%s -- %s\"]:format(reason, what))\n", "\t\tslot.keyText:SetText(what)\n",
   "the cure says nothing of the debuff", SAYS)
_m(CF, "(count > 1 and (\" |cff999999+%d|r\"):format(count - 1) or \"\"))\n", "\"\")\n",
   "the cure says nothing of the others in need", SAYS)
for _who in ("Will of the Forsaken", "Mend Pet", "the cure"):
    _m(LAY, "\tlocal loops = on and ns.Prompt.lib.FullEffects()\n", "\tlocal loops = on\n",
       "calm animations, and it pulses (%s)" % _who, "calm animations: %s glows and does not pulse" % _who)
_m(LAY, "\t\tglow:SetAlpha(on and 0.6 or 1)\n", "",
   "the still glow stands at full strength", "calm animations: the cure glows and does not pulse")
BANNER = "calm animations: the achievement banner fades and neither slides nor shines"
_m("Modules/Achievements/Banner.lua", "\tlocal off = calm and 0 or 1 - into\n", "\tlocal off = 1 - into\n",
   "calm animations, and the banner slides", BANNER)
_m("Modules/Achievements/Banner.lua", "\tlocal lit = not calm and light > 0 and light < 1\n", "\tlocal lit = light > 0 and light < 1\n",
   "calm animations, and a light crosses the banner", BANNER)
