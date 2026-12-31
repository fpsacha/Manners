# The third bug pass of 21 December 2026, the press (Clicks.lua, Prompt/Press.lua,
# Prompt/Fight.lua): every fault put back has to be caught by the scenario that
# names it (tests/scenarios/third-press.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
FIGHT = "Prompt/Fight.lua"

# ------------------------------------------------ the fight's round
mutate(FIGHT,
       "\tS.heldEntry = entry\n",
       "",
       "third-press: the panel's name for a right-click stays on whoever the pull had",
       expect="third-press: in a fight a right-click is about the person the panel names now", script=S)
mutate(FIGHT,
       "\t\tS.heldEntry = nil\n",
       "",
       "third-press: a right-click after the round is about the last one pressed for",
       expect="third-press: with the fight's round over a right-click is about nobody", script=S)
QUICK = "third-press: quick presses in a fight spend nobody else's turn"
mutate(FIGHT,
       "\t\tcontrol:SetAttribute(\"manners-rest\", %d)\n",
       "\t\tcontrol:SetAttribute(\"manners-rest\", %d * 0)\n",
       "third-press: a step rests for no time at all",
       expect=QUICK, script=S)
mutate(FIGHT,
       "\t\tcontrol:SetAttribute(\"manners-held\", held)\n\t\treturn false\n",
       "\t\tcontrol:SetAttribute(\"manners-held\", held)\n\t\treturn nil, \"step\"\n",
       "third-press: a press in the rest steps all the same",
       expect=QUICK, script=S)
mutate(FIGHT,
       "\t\tself:SetAttribute(\"state-mannersbeat\", 0)\n",
       "",
       "third-press: the clock beats once and the rest never ends",
       expect=QUICK, script=S)
mutate(FIGHT,
       " and held <= %d then\n",
       " and held > %d - 100 then\n",
       "third-press: a round whose clock stands still keeps the key dead",
       expect="third-press: a round whose clock never runs still gives the key back", script=S)
MODIFIED = "third-press: a prompt key with shift in it spends nobody else's turn"
mutate(FIGHT,
       " and 2 or 1)\n",
       " and 2 or 2)\n",
       "third-press: Shift going down or up takes a whole look off the rest",
       expect=MODIFIED, script=S)
mutate(FIGHT,
       "\tself:SetAttribute(\"manners-mods\", mods)\n",
       "",
       "third-press: the clock never notes what is held now",
       expect=MODIFIED, script=S)
mutate(FIGHT,
       " + (IsControlKeyDown() and 2 or 0)",
       "",
       "third-press: Ctrl is not one of the keys that wake the clock",
       expect="third-press: a prompt key with ctrl in it spends nobody else's turn", script=S)
mutate(FIGHT,
       " + (IsAltKeyDown() and 4 or 0)",
       "",
       "third-press: Alt is not one of the keys that wake the clock",
       expect="third-press: a prompt key with alt in it spends nobody else's turn", script=S)
mutate(FIGHT,
       "\tself:SetAttribute(\"manners-held\", nil)\n\tif left > 0 then\n",
       "\tif left > 0 then\n",
       "third-press: presses held back are counted past a look of the clock",
       expect="third-press: the prompt on the mouse wheel spends nobody else's turn", script=S)
mutate("Prompt/Press.lua",
       "\t\tand Prompt:FightPressHeld() then\n",
       "\t\tand false then\n",
       "third-press: a press held back is filed as one that went out",
       expect="third-press: a press held back in a fight files nothing", script=S)
mutate(FIGHT,
       "\tS.clickAt = nil\n",
       "",
       "third-press: a quick press of the round is taken for the first one's echo",
       expect="third-press: a quick second press in a fight is filed on the person it cast at", script=S)
RAID = "third-press: in a raid the fight's round holds everybody, the tanks first"
mutate(FIGHT,
       "local ROTA_MAX = 40\n",
       "local ROTA_MAX = 12\n",
       "third-press: the round stops at twelve",
       expect=RAID, script=S)
mutate(FIGHT,
       "\tfor _, entry in ipairs(TanksFirst(queue)) do\n",
       "\tfor _, entry in ipairs(queue) do\n",
       "third-press: the tanks wait their turn by the alphabet",
       expect=RAID, script=S)
mutate(FIGHT,
       " and entry.ranged ~= false and ns.IsTankUnit(entry.unit)\n",
       " and ns.IsTankUnit(entry.unit)\n",
       "third-press: a tank out of reach is given the first press",
       expect=RAID, script=S)
SPENT = "third-press: with the round over the prompt steps back and lets clicks through"
mutate(FIGHT,
       "\t\tif prompt then prompt:EnableMouse(false) end\n",
       "",
       "third-press: a spent prompt goes on taking the clicks",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\telseif i > n then\n\t\tself:EnableMouse(false)\n",
       "",
       "third-press: with no clock a spent prompt goes on taking the clicks",
       expect="third-press: with no clock a spent prompt lets the mouse go at once", script=S)
mutate(FIGHT,
       "\telseif i > n then\n\t\tself:EnableMouse(false)\n\tend\n",
       "\tend\n\tif i > n then self:EnableMouse(false) end\n",
       "third-press: the second click of a double-click falls through the prompt",
       expect=SPENT, script=S)
mutate("Prompt/Button.lua",
       "\t\tif Prompt:FightRotaDone() then return end\n",
       "",
       "third-press: a cursor back on a spent prompt is held for after the mouse is gone",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\t\t\tif leave then leave(R.button) end\n",
       "",
       "third-press: a spent prompt still holds for a cursor it cannot feel",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\tR.button:EnableMouse(true)\n",
       "",
       "third-press: the mouse is not given back after the fight",
       expect=SPENT, script=S)
mutate("Prompt/Effects.lua",
       "\tif Prompt:FightRotaDone() and not S.outcomeKind then return SPENT_ALPHA end\n",
       "",
       "third-press: a spent prompt stays bright",
       expect=SPENT, script=S)
mutate("Prompt/Effects.lua",
       "\tif Prompt:FightRotaDone() and not S.outcomeKind then return SPENT_ALPHA end\n",
       "\tif Prompt:FightRotaDone() then return SPENT_ALPHA end\n",
       "third-press: the last verdict is drawn faint",
       expect=SPENT, script=S)
mutate("Prompt/Refresh.lua",
       "\t\tif self:FightRotaDone() then self:ReapplyCombatDim() end\n",
       "",
       "third-press: the spent prompt's step back is never drawn",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\tif header.hideDriven then header:SetAttribute(\"state-\" .. STATE, \"peace\") end\n",
       "",
       "third-press: a prompt to hide stays up when the driver had read the fight already",
       expect="third-press: hidden for the fight though the driver already read it", script=S)

# ------------------------------------------------ the bar macro
C, P = "Clicks.lua", "Prompt/Press.lua"
mutate(C,
       "\t\tlocal hold = left <= window or P.state.barSpoke == true\n",
       "\t\tlocal hold = left <= window\n",
       "third-press: the bar macro says its line at every press of a cooldown",
       expect="third-press: the bar macro says its line once for each buff it gives", script=S)
mutate(C,
       " or (plan and plan.stage == \"item\" and bar.macro) or nil end\n",
       " or nil end\n",
       "third-press: a Soulstone's lines are taken for the player's",
       expect="third-press: a Soulstone on the bar macro stays Manners' own", script=S)
TOP = "third-press: a tooltip line on the bar macro outlives one long spoken line"
mutate(C,
       "\t\tif text ~= body.mine then SetPrefix(prefix) end\n",
       "\t\tSetPrefix(prefix)\n",
       "third-press: a body with no room for the # lines takes them off for good",
       expect=TOP, script=S)
mutate(C,
       "\t\tif text ~= body.mine then SetPrefix(prefix) end\n",
       "\t\tif prefix ~= \"\" then SetPrefix(prefix) end\n",
       "third-press: a # line taken off by hand comes back",
       expect=TOP, script=S)
mutate(C,
       "(key:match(\"^(.-) %- \") or key)\n",
       "key:match(\"^(.-) %- \")\n",
       "third-press: another character of yours on Forever is nobody of yours",
       expect="prompt-fix: an alt's bar macro body is rewritten at login (", script=S)
mutate(C,
       "(key:match(\"^(.-) %- \") or key)\n",
       "key\n",
       "third-press: another character of yours is looked for with the realm in the name",
       expect="prompt-fix: an alt's bar macro body is rewritten at login (", script=S)

# ------------------------------------------------ what a press is told
mutate(C,
       "\t\tand (spellId == nil or SpellNameFor(spellId) == ns.lastClickSpell or SpellIsOurs(spellId, ns.lastClickKey)) then\n",
       "\t\tthen\n",
       "third-press: any spell of the player's that fails is said to be ours",
       expect="third-press: after a press only its own spell is said to have failed", script=S)
mutate(C,
       "\t\tand (spellId == nil or SpellNameFor(spellId)",
       "\t\tand (SpellNameFor(spellId)",
       "third-press: a failure whose spell is withheld is not said",
       expect="third-press: after a press only its own spell is said to have failed", script=S)
mutate(P,
       "\tif not (S.current and S.current.name) then return end\n\t-- Lets the error",
       "\tns.lastClickTime = now\n\tif not (S.current and S.current.name) then return end\n\t-- Lets the error",
       "third-press: a press of an empty prompt opens the second for failures",
       expect="third-press: a press of an empty prompt has no spell to fail", script=S)
mutate("Prompt/Macro.lua",
       "\tlocal name = ns.TargetName(ns.UnitFullName(\"player\"))\n",
       "\tlocal name = ns.plain(UnitName(\"player\"))\n",
       "third-press: a card on yourself targets your first name",
       expect="third-press: yourself is targeted by your whole name", script=S)

# ------------------------------------------------ cures
LOST = "cures: cures lost to somebody quicker never take the person off the prompt"
mutate(C,
       "\t\tlanded = not unheard or pending.cure ~= nil, gaveWas",
       "\t\tlanded = not unheard, gaveWas",
       "third-press: a cure that landed leaves the refusals standing",
       expect=LOST, script=S)
mutate("Queue.lua",
       "\"SPELL_FAILED_OUT_OF_RANGE\",\n\t\t\"SPELL_FAILED_NOTHING_TO_DISPEL\" }\n",
       "\"SPELL_FAILED_OUT_OF_RANGE\" }\n",
       "third-press: nothing left to dispel is a refusal of the person",
       expect=LOST, script=S)
OWNCURE = "cures: skipping a cure on yourself does not speak of all your buffs"
mutate(P,
       "\t\t\tif ownKey and not buff and shown and shown.name == victim and shown.buff and shown.buff.key == ownKey then\n",
       "\t\t\tif false then\n",
       "third-press: a cure of your own skipped goes unnamed",
       expect=OWNCURE, script=S)
mutate(P,
       "\t\t\t\tor ownKey and L[\"skipping |cffffffff%s|r for now.\"]:format(L[\"You\"])\n",
       "",
       "third-press: under its own words a cure skipped is all your buffs",
       expect=OWNCURE, script=S)

# ------------------------------------------------ the sleeping bag's circle
RING = "wellrested: the circle on the ground is waited for, not called a failure"
mutate(P,
       "\t\tground = S.current.buff and S.current.buff.family and S.current.buff.family.rest or nil,\n",
       "",
       "third-press: the press of the bag does not know it waits for the ground",
       expect=RING, script=S)
mutate(C,
       "\t\tpending.groundSaid = true\n",
       "",
       "third-press: what the circle waits for is said at every scan",
       expect=RING, script=S)
mutate(C,
       "\tlocal late = pending.ground and SETTLE_SECONDS\n\t\tor math.min(",
       "\tlocal late = math.min(",
       "third-press: a bag placed between two scans is nobody's",
       expect=RING, script=S)

mutate(C,
       "\tlocal late = pending.ground and SETTLE_SECONDS\n",
       "\tlocal late = pending.groundSaid and SETTLE_SECONDS\n",
       "third-press: a bag placed before a scan saw its circle is nobody's",
       expect="the bag was placed before a scan saw the circle", script=S)

# ------------------------------------------------ the move mode
mutate("Prompt/Move.lua",
       "\tns.addon:Print(L[\"A fight began. Everything you placed is kept.\"])\n",
       "",
       "third-press: a fight ends the move without a word",
       expect="move-mode: a fight in the middle of a drag keeps what the hand has, closes, and it comes back with its undo", script=S)
mutate("Prompt/Move.lua",
       "\t\tMover.ShowArt(false)\n\t\treturn\n\tend\n\tMover.EndTry()\n",
       "\t\tMover.ShowArt(false)\n\tend\n\tMover.EndTry()\n",
       "third-press: every pull says that the moving stopped",
       expect="move-mode: a fight does not bring it back where the player went another way, nor speaks of it unasked", script=S)

# ------------------------------------------------ the keys lent for a fight
PAGE = "fightkey: bar key: the key is the bar's while it shows another page"
mutate("Modules/Combat/FightKey.lua",
       "HoldsModifier(key) and PLAIN_CLICK or \"LeftButton\", paged[key])\n",
       "HoldsModifier(key) and PLAIN_CLICK or \"LeftButton\")\n",
       "third-press: the fight key keeps the main bar's key whatever the bar shows",
       expect=PAGE, script=S)
mutate("Modules/Combat/FightKey.lua",
       "\t\t\t\t\towner:Bind(combo, NAME, MOD_CLICK[slot], paged[key])\n",
       "\t\t\t\t\towner:Bind(combo, NAME, MOD_CLICK[slot])\n",
       "third-press: the fight key keeps Shift with the main bar's key",
       expect=PAGE, script=S)
mutate("Modules/Combat/CureFight.lua",
       "\"LeftButton\", paged[keys[i]])\n",
       "\"LeftButton\")\n",
       "third-press: the cure keeps the main bar's key whatever the bar shows",
       expect="curefight-promptkey: bar key: the key is the bar's while it shows another page", script=S)
mutate(C,
       "\t\tif page == 1 and HasBonusActionBar() then page = GetBonusBarIndex() end\n",
       "",
       "third-press: a form's own bar is not seen",
       expect=PAGE, script=S)
mutate(C,
       "\t\tif HasVehicleActionBar() or HasOverrideActionBar() or HasTempShapeshiftActionBar() then page = 0 end\n",
       "",
       "third-press: a vehicle's bar is not seen",
       expect=PAGE, script=S)
mutate(C,
       "\t\tself:SetAttribute(\"state-mannerspage\", 0)\n",
       "",
       "third-press: the bar is looked at once a fight",
       expect=PAGE, script=S)
mutate(C,
       "\t\t\t\tfor i = had + 1, paged and #keys or had do",
       "\t\t\t\tfor i = 1, paged and #keys or had do",
       "third-press: the prompt's own key goes with the main bar's page",
       expect="fightkey: bar key: the prompt's own key stays taken whatever the bar shows", script=S)
FORM = "fightkey: bar key: the key stays taken on a form's bar that holds the macro too"
mutate(C,
       "\t\tfor page = 1, LAST_PAGE do\n",
       "\t\tfor page = MainPage(), MainPage() do\n",
       "third-press: the fight key is given back in a form whose bar holds the macro too",
       expect=FORM, script=S)
mutate(C,
       "if pages == true or (pages and page and pages:find(\",\" .. page .. \",\", 1, true)) then return key end",
       "if pages then return key end",
       "third-press: the cure's button names a key the form's bar has back",
       expect="curefight-promptkey: bar key: the key is the bar's while it shows another page", script=S)
mutate(C,
       "\t\t\theader:SetAttribute(\"manners-n\", 0)\n\t\t\t_G.ClearOverrideBindings(header)\n",
       "\t\t\theader:SetAttribute(\"manners-n\", 0)\n",
       "third-press: a main bar key is not given back at the end",
       expect=PAGE, script=S)
