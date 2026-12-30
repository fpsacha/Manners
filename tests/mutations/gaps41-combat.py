# Mutations for tests/scenarios/gaps41-combat.lua, 25 December 2026: small faults of the
# combat module and the list under the prompt that no test noticed.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "gaps41-combat: "
SENSE = "Modules/Combat/MomentsSense.lua"
MOMENTS = "Modules/Combat/Moments.lua"
CURES = "Modules/Combat/Cures.lua"
CUREFIGHT = "Modules/Combat/CureFight.lua"
WARDS = "Modules/Combat/Wards.lua"


def fault(file, was, now, label, name):
    mutate(file, was, now, "gaps41-combat: " + label, expect=N + name, script=S)


# ------------------------------------------------ the mana gem
GEM = "a mana gem lights on low mana with one in the bags and off its wait"
fault(SENSE, "\t\tif counts and (counts[id] or 0) > 0 then\n", "\t\tif true then\n",
      "the gem's card lights with no gem in the bags", GEM)
fault(MOMENTS, "\t\t\tgem.readyAt = now + (gem.row.cooldown or 0)\n", "",
      "a gem just used is asked for again at once where the game hides its wait", GEM)
fault(MOMENTS, "\t\t\t\tif make and ns.SpellKnown(make) then lines", "\t\t\t\tif make then lines",
      "the gem's macro names gems the mage cannot make", GEM)
fault(MOMENTS, '\t\t\tif needs.itemready then Register("BAG_UPDATE_DELAYED") end\n', "",
      "a gem made in the fight is not seen", GEM)
fault(MOMENTS, '\t\t\tif needs.lowmana or needs.lowpower then\n\t\t\t\tRegister("UNIT_POWER_UPDATE", "player")\n',
      "\t\t\tif needs.lowmana or needs.lowpower then\n",
      "mana dropping in a fight is not heard", GEM)

# ------------------------------------------------ Ice Block and Cold Snap
COLD = "Cold Snap waits for Ice Block to be spent, and brings its card back"
fault(MOMENTS, "\t\tif other.row.key == key then other.readyAt = nil end\n", "",
      "Cold Snap leaves Ice Block's clock running", COLD)
SHADOW = "Cold Snap knows Ice Block's wait with Ice Block's card off"
fault(SENSE, '\tif cooling == true and OnlyGcd(partner, now) then return "no", "the spell it brings back is ready" end\n', "",
      "the global cooldown alone lights Cold Snap", SHADOW)
fault(MOMENTS, "\t\t\t\t\tbyId[entry.id] = holder\n", "",
      "Ice Block cast with its card off starts no clock for Cold Snap", SHADOW)
fault(MOMENTS, "\t\tif left > 0 then slot.readyAt = now + left end\n", "",
      "a wait begun before the pull is forgotten once hidden", SHADOW)

# ------------------------------------------------ the mage's ward cards
WARD = "a mage's ward goes by the kind that hit last, for ten seconds or while the enemy casts"
fault(SENSE, '\tif plain(action) ~= "WOUND" then return end\n', "", "a heal of a school lights its ward", WARD)
fault(SENSE, "\t\tif other ~= school and when > at and", "\t\tif other ~= school and when < at and",
      "a ward stays up for the kind before the last", WARD)
fault(SENSE, "\tlocal recent = now - at <= HIT_SECONDS\n", "\tlocal recent = true\n",
      "one hit keeps a ward up for the fight", WARD)
fault(SENSE, "\tif EnemyCasting(slot) then return \"yes\", nil, false end\n", "", "an enemy's cast lights no ward after ten seconds", WARD)
fault(MOMENTS, "\twipe(Sense.lastHit)\n", "", "the last fight's fire lights a ward in the next", WARD)

# ------------------------------------------------ the target
TARGET = "the target card checks legacy range and waits for a slow cast"
fault(SENSE, '_G.IsSpellInRange(slot.name, "target")', '_G.IsSpellInRange(slot.id, "target")',
      "legacy target range takes an id", TARGET)
fault(SENSE, "if range == nil and slot.name and", "if slot.name and",
      "legacy target range replaces a known answer", TARGET)
fault(MOMENTS, "now + PRESS_WINDOW + castTime", "now + PRESS_WINDOW",
      "the target card forgets a slow cast", TARGET)
fault(MOMENTS, "timer.After(SILENT_SECONDS + castTime,", "timer.After(SILENT_SECONDS,",
      "the target card reports silence mid cast", TARGET)
CS = "Counterspell follows the enemy's cast, its flag, its range and your mana"
fault(SENSE, "\tif range == false or range == 0 then return \"no\", \"out of range\" end\n", "",
      "a card lights out of range", CS)
fault(SENSE, "\tif usable == false then\n\t\tif noMana", "\tif false then\n\t\tif noMana",
      "a card lights for a spell there is no mana for", CS)
fault(MOMENTS, '["cooling down"] = true, ["out of range"] = true, ', '["cooling down"] = true, ',
      "an enemy walking into range is not looked at again", CS)
fault(MOMENTS, '\t\tDarken("casting", "your target is not casting")\n', "",
      "the interrupt's card outlives the cast", CS)
fault(SENSE, '\tif plain(UnitIsDeadOrGhost("target")) == true then return "no", "your target is dead" end\n\treturn "yes"\nend\n\n-- A spell that does',
      '\treturn "yes"\nend\n\n-- A spell that does',
      "a dead enemy is one to interrupt", CS)
STEAL = "Spellsteal lights for a buff that can be stolen and no other"
fault(SENSE, "\t\t\t\tif plain(rawFlag) == true then return \"yes\" end\n", "\t\t\t\treturn \"yes\"\n",
      "any buff of the enemy's can be stolen", STEAL)
fault(SENSE, "EvaluateColorValueFromBoolean(rawSteal, 1, acc)", "EvaluateColorValueFromBoolean(rawSteal, 1, 0)",
      "only the last of the hidden buffs counts", STEAL)
fault(MOMENTS, "if needs.stealable or needs.removable or needs.impaired or needs.missingon then auraTarget = true end",
      "if needs.removable or needs.impaired then auraTarget = true end",
      "a buff the enemy gains is not heard for Spellsteal", STEAL)
KINDS = "with the kinds hidden an enrage is removed on the game's word, alone but not in a group"
fault(SENSE, "\tif type(_G.IsInGroup) == \"function\" and plain(_G.IsInGroup()) == false then return \"yes\" end\n",
      "\treturn \"yes\"\n", "in a group a buff another can remove lights your card", KINDS)
fault(SENSE, "\tif listRefused then return nil end\n\tif listTried", "\tif listTried",
      "a filter the game refused is asked again", KINDS)

# ------------------------------------------------ hidden health and mana
HIDDEN = "with health and mana hidden the game paints a card at its line and not over it"
fault(SENSE, "\t\tc:AddPoint(0, 1)\n\t\tc:AddPoint(steep and math.max(0, t - 0.001 * Sense.scale) or t, 1)\n\t\tc:AddPoint(over, 0)\n\t\tif over < Sense.scale then c:AddPoint(Sense.scale, 0) end\n",
      "\t\tc:AddPoint(0, 0)\n\t\tc:AddPoint(t, 0)\n\t\tc:AddPoint(over, 1)\n",
      "the hidden card shows at full health and goes at low", HIDDEN)
fault(SENSE, "\tif type(value) == \"number\" and value > 1.5 then Sense.scale = 100 end\n", "",
      "a client that answers in percent never lights a hidden card", HIDDEN)
fault(SENSE, "\tlocal by = db and db.moments and db.moments.healthBy\n", "\tlocal by = nil\n",
      "an action's own health line is not used", HIDDEN)
REFUSED = "a paint the game refuses leaves the card dark, its cover up, and is not tried again"
fault(SENSE, "\tif refused[kind] then return false end\n\tif tried[kind] then\n", "\tif tried[kind] then\n",
      "a paint the game refused is made again and throws", REFUSED)
TAP = "a bar you do not have is not low, and Life Tap is not asked for in danger"
fault(SENSE, "\t\treturn cur / max * 100 >= line and \"yes\" or \"no\", \"your health is too low\"\n",
      "\t\treturn \"yes\"\n", "Life Tap is asked for at five percent health", TAP)
RAID = "in a raid Prayer of Healing is lit by your own five alone"
fault(SENSE, "\t\t\tmine = plain(subgroup) == own\n", "",
      "somebody low in another five lights the group heal", RAID)
fault(SENSE, "first, last = 5, math.min(count, 40) end", "first, last = 5, math.min(count, 40) - 1 end",
      "the last of the raid is never looked at", RAID)
fault(SENSE, "\t\tif mine and plain(UnitExists(unit)) == true and plain(UnitIsDeadOrGhost(unit)) ~= true\n",
      "\t\tif mine and plain(UnitExists(unit)) == true\n", "the dead light a group heal", RAID)

# ------------------------------------------------ Blink and Slow Fall
BLINK = "Blink lights on a stun or a root it can be cast under, named or not"
fault(SENSE, "\tif flag == false and full == false then return \"yes\" end\n", "\tif flag == false then return \"yes\" end\n",
      "Blink lights with you in control", BLINK)
fault(SENSE, "\t\tif slot.lockFlag == true then return \"no\", \"the game locks it under this loss of control\" end\n", "",
      "Blink lights under a stun the game locks it in", BLINK)
fault(SENSE, "\t\tif now - lostAt > (full == true and LAG_SECONDS or UNSURE_SECONDS) then\n",
      "\t\tif full == true and now - lostAt > LAG_SECONDS then\n",
      "one lost control lights Blink for the fight", BLINK)
FALL = "Slow Fall is for a fall of your own, a second long, and not twice"
fault(SENSE, "\tif not since or now - since < FALL_SECONDS then", "\tif not since then",
      "every hop asks for Slow Fall", FALL)
fault(SENSE, "\tif type(_G.IsFlying) == \"function\" and plain(_G.IsFlying()) == true then return \"no\", \"you are flying\" end\n", "",
      "a mount coming down asks for Slow Fall", FALL)
fault(SENSE, "then return \"no\", \"it is on you\" end\n", "then return \"yes\" end\n",
      "Slow Fall is asked for again while it is on you", FALL)
fault(MOMENTS, "\t\t\t\tkeepLit = true\n", "", "a fight ending in the air takes Slow Fall away", FALL)
fault(MOMENTS, "now < watchHold) then watch:Hide() end\n", "now < watchHold) then return end\n",
      "the watch of a fall never stops", FALL)

# ------------------------------------------------ a card's clicks and place
CLICK = "a card's presses are told apart, and a dark one's tooltip says nothing"
fault(MOMENTS, "\t\ttip:SetItemByID(held)\n", "\t\ttip:AddLine(tostring(slot.name), 1, 1, 1)\n",
      "the gem's tooltip does not show the gem", CLICK)
fault(MOMENTS, "\t\tLayout.HideTip(slot.button)\n", "", "a card's tooltip stays after the mouse", CLICK)
fault(MOMENTS, "\t\tns.ExpirePendingClick(pending, L[\"you cast %s instead\"]:format(slot.name))\n", "",
      "a card's cast settles the prompt's own press", CLICK)
fault(MOMENTS, "\t\t\t\tif slot.pressSerial == serial and not slot.went then\n", "\t\t\t\tif slot.pressSerial == serial then\n",
      "a press that cast is counted as one that did nothing", CLICK)
ORDER = "cards that join together stand by urgency, those with one word side by side"
fault(MOMENTS, "\tif category == \"self_heal\" or category == \"party_heal\" or category == \"target_heal\" then return 3 end\n",
      "\tif category == \"target_heal\" then return 3 end\n", "a group's heal stands last of the cards", ORDER)
TEXT = "each action's switch says what lights it"
OPTIONS = "Modules/Combat/Options.lua"
fault(OPTIONS, "\tif category == \"enemy_self_heal\" or category == \"self_heal\" then\n\t\treturn",
      "\tif category == \"self_heal\" then\n\t\treturn", "a strike that heals you says it is a defence not on you", TEXT)
fault(OPTIONS, "\tif row.school then\n\t\treturn L[\"Lights up when fire", "\tif false then\n\t\treturn L[\"Lights up when fire",
      "a ward says it lights on low health", TEXT)

# ------------------------------------------------ the buttons beside the prompt
BUTTON = "the ward button stays for another spell of yours, and goes with the ward or a press"
fault(WARDS, "\t\t\t\tif (active or due) and type(id) == \"number\" and RANK[id] then Hush() end\n", "\t\t\t\tif active or due then Hush() end\n",
      "any spell of yours puts the ward button away", BUTTON)
fault(WARDS, "\tHush()\n\tns.Trail(\"press\"", "\tns.Trail(\"press\"", "a pressed ward button stays up", BUTTON)
fault(WARDS, "\tif not slot.visible then return end\n", "", "a ward button out of sight has a tooltip", BUTTON)
BREAK = "the break-free button fades both ways, waits out its spell and lets its tooltip go"
fault("Modules/Combat/BreakFree.lua", "\tif left and left > 0 then return false end\n", "",
      "the break-free button lights with its spell cooling down", BREAK)
fault("Modules/Combat/BreakFree.lua", "\tif duration <= 1.5 then return 0 end\n", "",
      "the global cooldown keeps the break-free button dark", BREAK)
fault("Modules/Combat/BreakFree.lua", '\tbutton:SetScript("OnLeave", Layout.HideTip)\n', "",
      "the break-free button's tooltip stays after the mouse", BREAK)
MEND = "Mend Pet is for a pet that is there, alive and under half its health"
fault("Modules/Combat/MendPet.lua", "\tif health / most >= MEND_BELOW then", "\tif health / most > MEND_BELOW then",
      "Mend Pet is up at half", MEND)
fault("Modules/Combat/MendPet.lua", '\tbutton:SetScript("OnLeave", Layout.HideTip)\n', "", "Mend Pet's tooltip stays after the mouse", MEND)

# ------------------------------------------------ the list, the cures and the key
ROWS = "the name under the cursor keeps its line as the list grows and shrinks, over the prompt or under it"
fault("Prompt/Rows.lua", '\t\t\tif S.queueAbove and type(row.heldListed) == "number" then\n', '\t\t\tif type(row.heldListed) == "number" then\n',
      "a list that grows under the prompt moves the name under the cursor", ROWS)
LONG = "in a fight the cure picks the debuff with the longest left, of a kind its button takes"
fault(CURES, "\t\t\t\tif chosen and (bestKind == nil or expires > untilOf[bestKind]) then\n", "\t\t\t\tif chosen then\n",
      "the cure goes for the last kind, not the longest", LONG)
fault(CURES, "\t\t\tif expires and (allowed == nil or allowed[kind]) then\n", "\t\t\tif expires then\n",
      "a button lights for a kind it does not take", LONG)
fault(CURES, "\t\tif blind then return nil, nil, nil, secret, true, listed end\n", "",
      "a debuff nobody could read does not hold the cure back", LONG)
FOCUS = "a cursed focus out of the group brings the cure up, and somebody who left the group does not"
fault(CUREFIGHT, "\t\tif watched.focus then dirty.focus = true Schedule() end\n", "", "a cursed focus is not seen", FOCUS)
fault(CUREFIGHT, "\twipe(watched)\n\twatched.player", "\twatched.player", "somebody who left the group is still to be cured", FOCUS)
fault(CUREFIGHT, "\tif unit == nil then\n\t\tfor token in pairs(watched) do dirty[token] = true end\n", "\tif unit == nil then\n",
      "an aura event with the person hidden reads nobody",
      "a debuff told of with the person hidden still brings the cure up")
PASSER = "a passer-by remembered for a cure is let go when told never, and waits while the cure cools"
fault(CURES, "\t\t\tor ns.IsNeverOffered(name)\n", "", "somebody told never is still offered a cure", PASSER)
fault(CURES, "\t\telseif not seen[name] and Ready(cure) == true then\n", "\t\telseif not seen[name] then\n",
      "a remembered passer-by is offered a cure that cools down", PASSER)
KEY = "the fight key casts on you unless told your target, and a key you bound with Shift keeps the plain pick"
fault("Modules/Combat/FightKey.lua", 'if who == "mouse" and not caps.conditionalTargeting then', "if not caps.conditionalTargeting then",
      "on WoW Forever the fight key casts at your target whatever is picked", KEY)
fault("Modules/Combat/FightKey.lua", "\t\tbound[key:upper()] = true\n", "",
      "Shift-F, bound to the prompt, takes the Shift pick", KEY)

# The two faults these checks found (25 December 2026), put back.
mutate("Modules/Combat/Moments.lua",
       "\t\tJudgeAll(\"interruptible\")\n\t\treturn Schedule()\n",
       "\t\treturn JudgeAll(\"interruptible\")\n",
       "gaps41-combat: a cast now interruptible is not looked at again",
       expect="gaps41-combat: a cast that becomes interruptible while you walk into range lights the interrupt", script="runscenarios.py")
mutate("Modules/Combat/Moments.lua",
       "slot.needs.friendlowhealth or slot.needs.healthabove\n",
       "slot.needs.friendlowhealth\n",
       "gaps41-combat: Life Tap does not hear a heal",
       expect="gaps41-combat: healed, Life Tap comes back without waiting for your mana to move", script="runscenarios.py")
