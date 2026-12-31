# Every detected combat action starts off, including Counterspell.

S = "runscenarios.py"
N = "combat-actions: "

mutate("Modules/Combat/MomentsData.lua",
       "ns.MOMENT_DEFAULTS = { counterspell = false,",
       "ns.MOMENT_DEFAULTS = { counterspell = true,",
       "combat actions: Counterspell is on by default",
       expect=N + "every client and class has an off-by-default detected action", script=S)

mutate("Modules/Combat/Options.lua",
       "hidden = function() return Off() or not ns.Moments.Has(row.key) end,\n\t\t\tget = function() return ns.db",
       "hidden = function() return Off() end,\n\t\t\tget = function() return ns.db",
       "combat actions: unlearned spells are shown in the menu",
       expect=N + "enabling a learned action exposes its option and one secure button", script=S)






mutate("Modules/Combat/Options.lua",
       "if lights then on = on + 1 else hidden = hidden + 1 end",
       "if lights then on = on else hidden = hidden + 1 end",
       "combat actions: the Combat page's status does not count what is on",
       expect="the status line does not count what is on", script=S)

mutate("Modules/Combat/Options.lua",
       '"moments.row.words",\n\t\t\t"moments.alertSound",',
       '"moments.row.words",\n\t\t\t"moments.groups", "moments.alertSound",',
       "combat actions: Reset this page on Combat moves the prompt",
       expect="Reset this page on Combat does not put back the actions and the frame, or moves the row", script=S)

mutate("Modules/Combat/MomentsSense.lua",
       'local rawName, _, _, _, _, _, _, rawNotInt, rawId = UnitCastingInfo("target")',
       "local rawName, rawNotInt, rawId = nil, nil, nil",
       "combat actions: an interruptible target cast is ignored",
       expect=N + "a generated interrupt uses a plain target-cast signal without secure writes", script=S)

mutate("Modules/Combat/Moments.lua",
       "\tMoments.selected = best\n",
       "\tMoments.selected = nil\n",
       "combat actions: the routed combat action is not exposed to one prompt",
       expect=N + "simultaneous needs each show in their own place, with no secure frame raised in a fight", script=S)

# A secure frame hung under a piece of the card Lua paints in a fight (1.16.1's
# route gate did this): the client counts the piece as protected and refuses it.
mutate("Modules/Combat/Moments.lua",
       'local mark = CreateFrame("Frame", nil, face)',
       'local mark = CreateFrame("Button", nil, face, "SecureActionButtonTemplate")',
       "combat actions: a piece of the card Lua paints in a fight holds a secure frame",
       expect=N + "a fight's repaints touch no frame the client counts as protected", script=S)

# In Moments:Resume, not where the frame is made.
mutate("Modules/Combat/Moments.lua",
       'function Moments:Resume()\n\tdirtyRefresh = true\n\tif ev then\n\t\tev:RegisterEvent("PLAYER_REGEN_DISABLED")\n',
       'function Moments:Resume()\n\tdirtyRefresh = true\n\tif ev then\n',
       "combat actions: restoring Combat leaves the pull listener off",
       expect=N + "suspending and restoring Combat restores the pull listener", script=S)

mutate("Modules/Combat/ActionsData.lua",
       'needs = {"fight", "ready", "usable", "lowpower", "healthabove"}',
       'needs = {"fight", "ready", "usable", "lowpower"}',
       "combat actions: Life Tap is usable while health is dangerously low",
       expect=N + "generated categories keep dangerous and pet-owned spells correct", script=S)

mutate("Modules/Combat/MomentsSense.lua",
       'if worn == nil then return "blind", "your auras" end',
       'if worn == nil then worn = false end',
       "combat actions: a refused aura read claims a protection is missing",
       expect=N + "generated friend, group, resource and own-aura signals read plain state", script=S)

mutate("Modules/Services/Courtesy.lua",
       "local function PlanItem(row, level)",
       "local function PlanItem(row, level)\n\treturn nil\nend\nlocal function OldPlanItem(row, level)",
       "services: the prompt uses a conjure spell icon instead of bread or water",
       expect="courtesy: water asked for is conjured, then traded, and the trade is never accepted",
       script=S)

mutate("Modules/Combat/Moments.lua",
       "\t\t\tif not best or Priority(slot) < Priority(best)",
       "\t\t\tif not best or Priority(slot) > Priority(best)",
       "combat actions: the least urgent action takes the prompt",
       expect=N, script=S)

mutate("Modules/Combat/ActionsData.lua",
       '{ key = "combat-interrupt-call-felhunter", category = "interrupt", ranks = {212619}',
       '{ key = "combat-self_resource-dark-transformation", category = "self_resource", ranks = {1233448}, needs = {"fight", "ready", "usable", "lowpower"}, cooldown = 30, fast = true, guard = "twice", self = true, stop = true },\n\t\t\t{ key = "combat-interrupt-call-felhunter", category = "interrupt", ranks = {212619}',
       "combat actions: a pet-targeted resource cast is made self-targeted",
       expect=N + "generated categories keep dangerous and pet-owned spells correct", script=S)

mutate("Modules/Combat/Moments.lua",
       'ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "pet")',
       'ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")',
       "combat actions: a pet cast never starts its cooldown clock",
       expect=N + "generated categories keep dangerous and pet-owned spells correct", script=S)

mutate("Modules/Combat/ActionsData.lua",
       '{ key = "combat-party_heal-light-of-dawn", category = "party_heal", ranks = {85222}, needs = {"fight", "ready", "usable", "partylowhealth"}, cooldown = 0, fast = true, guard = "twice", stop = true }',
       '{ key = "combat-party_heal-light-of-dawn", category = "party_heal", ranks = {85222}, needs = {"fight", "ready", "usable", "partylowhealth"}, cooldown = 0, fast = true, guard = "twice", partyOnly = true, stop = true }',
       "combat actions: a raid-wide heal is limited to the player's subgroup",
       expect=N + "generated categories keep dangerous and pet-owned spells correct", script=S)

mutate("Modules/Combat/MomentsSense.lua",
       '\t\t\treturn "game", "whether it can be interrupted"\n\t\tend\n\t\treturn "yes"\n',
       '\t\t\treturn "game", "whether it can be interrupted"\n\t\tend\n\t\treturn "no", "whether it can be interrupted"\n',
       "combat actions: a secret interruptibility nobody can paint leaves the card dark",
       expect=N + "a generated interrupt uses a plain target-cast signal without secure writes", script=S)




mutate("Modules/Combat/Moments.lua",
       "\tpreviewing, moving = false, false\n\tif wasMoving",
       "\tpreviewing, moving = true, false\n\tif wasMoving",
       "combat actions: ending the move leaves the cards shown",
       expect="Done moving did not end the preview", script=S)

mutate("Modules/Services/Courtesy.lua",
       'local cache = key .. "\\0" .. tostring(item or 0)',
       'local cache = key',
       "services: different recipients share and overwrite one service item icon",
       expect="courtesy: mists: one refreshment spell keeps each recipient's item icon",
       script=S)


mutate("Prompt/Move.lua",
       "\tif window and ns.CloseOptions and db.enabled then ns.Guard(\"options close\", ns.CloseOptions) end\n",
       "",
       "combat actions: the settings stay open over the prompt being moved",
       expect="the settings stayed open over the prompt being moved", script=S)

mutate("Prompt/Move.lua",
       "\t\tns.Guard(\"options reopen\", ns.OpenOptions, page, true)\n",
       "",
       "combat actions: the settings never come back after a move",
       expect="the settings did not come back on the Combat page", script=S)



mutate("Modules/Combat/Options.lua",
       'if section.key == "combat.rota" or section.key == "combat.buttons" then',
       'if section.key == "combat.buttons" then',
       "combat actions: the fight's rota stays alone on In a fight",
       expect="appearance.fightRota is not on the Combat page alone", script=S)
mutate("Modules/Combat/ActionsData.lua",
       '{ key = "combat-self_defense-shield-wall",',
       '{ key = "combat-self_defense-shield-wall-gone",',
       "combat actions: Forever's warrior loses Shield Wall",
       expect="WARRIOR has no combat-self_defense-shield-wall", script=S)



# A learned spell's icon is found by its name as well (Widgets.lua,
# W.SpellIcon); a mana gem, no spell, has only this.
mutate("Modules/Combat/Options.lua",
       "\t\t\timage = function() return ns.Moments.IconOf(row.key) end,\n",
       "",
       "combat actions: a combat action's switch has no spell icon",
       expect=N + "a combat action's switch wears its spell's icon", script=S)

mutate("Options/Window/Widgets.lua",
       "\trow.icon:SetShown(image ~= nil)\n\treturn image and ICON_SIZE",
       "\trow.icon:SetShown(false)\n\treturn image and ICON_SIZE",
       "options window: a switch's spell icon is never shown",
       expect=N + "a combat action's switch wears its spell's icon", script=S)

mutate("Options/Window/Widgets.lua",
       "\treturn image and ICON_SIZE + ICON_GAP or 0\n",
       "\treturn 0\n",
       "options window: a switch's name is drawn over its spell icon",
       expect=N + "a combat action's switch wears its spell's icon", script=S)


mutate("Prompt/Macro.lua",
       "\treturn TargetCommand() .. \" \" .. name\nend",
       "\treturn nil\nend",
       "combat actions: a self row on Forever has no macro",
       expect="combat-actions: a self row has a macro that lands on you", script=S)


mutate("Modules/Combat/ActionsData.lua",
       "\"combat-interrupt-silence\", category = \"interrupt\", ranks = {15487}",
       "\"combat-interrupt-silence\", category = \"interrupt\", ranks = {15488}",
       "combat actions: a priest's Silence is not found on its client",
       expect=N + "a priest's Silence is an interrupt", script=S)

mutate("Modules/Combat/ActionsData.lua",
       "ranks = {15487, 226452}",
       "ranks = {226452}",
       "combat actions: retail's Silence is missing its main id",
       expect=N + "a priest's Silence is an interrupt (mainline)", script=S)

mutate("Modules/Combat/ActionsData.lua",
       "\"combat-interrupt-silence\", category = \"interrupt\", ranks = {15487}, needs = {\"fight\", \"ready\", \"enemy\", \"casting\", \"interruptible\"",
       "\"combat-interrupt-silence\", category = \"interrupt\", ranks = {15487}, needs = {\"fight\", \"ready\", \"enemy\", \"casting\"",
       "combat actions: Silence fires at a cast that cannot be interrupted",
       expect=N + "a priest's Silence is an interrupt", script=S)


# Blink: lit only on a stun it breaks, never on a loss of control nobody read
# (the owner's Blink lit at the pull with nothing on him, 29 November).
BLINK = N + "Blink lights only on a stun it breaks, never on a loss of control nobody read"
mutate("Modules/Combat/BreakFree.lua",
       "BreakFree.ReadLoss = ReadLoss\n",
       "",
       "combat actions: Blink is never handed the loss-of-control reader",
       expect=BLINK, script=S)
mutate("Modules/Combat/MomentsData.lua",
       "needs = { \"fight\", \"ready\", \"usable\", \"lowhealth\" } },\n\t\tRow { key = \"blink\", slot = 3, fast = true, ranks = { 1953 }, stop = true, cooldown = 15,",
       "needs = { \"fight\", \"ready\", \"usable\", \"lowhealth\" } },\n\t\tRow { key = \"blink\", slot = 3, fast = true, ranks = { 1953 }, stop = true, blind = \"weak\", cooldown = 15,",
       "combat actions: Blink passes over a loss of control nobody read and lights",
       expect=BLINK, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif flag == false and full == false then return \"yes\" end\n",
       "\tif flag == false then return \"yes\" end\n",
       "combat actions: Blink lights for a withheld loss of control that leaves you in control",
       expect=BLINK, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif flag == true then return \"no\", \"the game locks it under this loss of control\" end\n",
       "",
       "combat actions: Blink lights while the game locks it (a fear)",
       expect=BLINK, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\tif slot.lockFlag == true then return \"no\", \"the game locks it under this loss of control\" end\n",
       "",
       "combat actions: Blink lights for a plain stun the game locks it under",
       expect=BLINK, script=S)

mutate("Modules/Combat/Moments.lua",
       "\tif state ~= \"dark\" and slot.armedMacro == nil then\n",
       "\tif false then\n",
       "combat actions: a card with no macro lights and its click does nothing",
       expect=N + "a card with no macro on it never lights", script=S)

PLACED = N + "no card sits on another card or on the buff prompt, or off the screen"
