# Mutations for your cure in a fight (Modules/Combat/CureFight.lua, Cures.lua's
# CureFightSpells and CureFightRead, and the places that place its controls).
# Caught by tests/scenarios/curefight.lua; each undoes one rule.

S = "runscenarios.py"
CF = "Modules/Combat/CureFight.lua"
CU = "Modules/Combat/Cures.lua"
ARMED = "curefight: armed out of combat, shown by its own driver at alpha 0"

# --- 1. out of sight until somebody needs a cure; armed out of combat; off by default

mutate(CF,
       "\tlocal to = on and (ready and 1 or 0.6) or 0\n",
       "\tlocal to = on and (ready and 1 or 0.6) or 0.35\n",
       "curefight: dim for the whole fight",
       expect="curefight: nothing shows until somebody needs a cure", script=S)

mutate(CF,
       "\tif on then\n\t\tcure:Show(true)\n",
       "\tif on then\n",
       "curefight: the snippet never shows it",
       expect=ARMED, script=S)

mutate(CF,
       "function CureFight:Refresh()\n\tif InCombatLockdown() then return end\n",
       "function CureFight:Refresh()\n",
       "curefight: armed and placed from Lua under the lockdown",
       expect=ARMED, script=S)

mutate("Core.lua",
       "\t\t\tcureFight = false,\n",
       "\t\t\tcureFight = true,\n",
       "curefight: on out of the box",
       expect="curefight: off out of the box; switched on, nothing shown until needed", script=S)

mutate(CF,
       "db.prompt.cureFight == true) then return false end",
       "db.prompt.cureFight ~= nil) then return false end",
       "curefight: armed with the switch off",
       expect="curefight: switched off, nothing is shown or armed", script=S)

# --- 2. what the cure may be offered for

mutate(CU,
       " and Removable(kind, aura.canActivePlayerDispel)\n\t\t\t\t\tand type(expires)",
       "\n\t\t\t\t\tand type(expires)",
       "curefight: offered for a debuff the client says you cannot remove",
       expect="curefight: what the cure cannot take off", script=S)

mutate(CU,
       "\t\t\t\t\tif type(kind) == \"string\" then deniedKind[kind] = true else blind = true end\n",
       "\t\t\t\t\tblind = false\n",
       "curefight: a debuff never removed is forgotten",
       expect="curefight: what the cure cannot take off", script=S)

mutate(CU,
       "and expires - now > FIGHT_SECONDS\n",
       "and expires > now\n",
       "curefight: offered for a debuff about to end",
       expect="curefight: what the cure cannot take off", script=S)

mutate(CU,
       "\t\t\t\t\tif kinds and kinds[denied] then spares = false break end\n",
       "",
       "curefight: a cure that would lift a debuff never removed is offered",
       expect="curefight: what the cure cannot take off", script=S)

# The button restricts both the kinds and the ranks available in this fight.
mutate(CU,
       "\tfunction ns.CureFightRead(unit, now, allowed, armedRanks)\n",
       "\tfunction ns.CureFightRead(unit, now, allowed, armedRanks)\n\t\tallowed, armedRanks = nil, nil\n",
       "curefight: a kind the macro cannot cast hides one it can",
       expect="curefight: only what the armed macro can cast is chosen", script=S)

mutate(CU,
       "\t\tif not bestKind then return nil, nil, nil, secret, candidate == true, listed end\n",
       "\t\tif not bestKind then return nil, nil, nil, secret, false, listed end\n",
       "curefight: a cure held back by a debuff never removed is not remembered",
       expect="curefight: a debuff never removed that goes lets the cure show", script=S)

mutate(CF,
       "\tif not needy[unit] and not held[unit] and type(info)",
       "\tif not needy[unit] and type(info)",
       "curefight: a held-back unit is read only when a debuff is added",
       expect="curefight: a debuff never removed that goes lets the cure show", script=S)

mutate(CU,
       "\t\t\t\tlocal chosen\n"
       "\t\t\t\tfor _, cure in ipairs(state.all) do\n",
       "\t\t\t\tlocal chosen = byKind[kind]\n"
       "\t\t\t\tfor _, cure in ipairs({}) do\n",
       "curefight: a safer learned cure is never selected",
       expect="curefight: paladin poison uses Purify when Cleanse would take a debuff never removed",
       script=S)

mutate(CF,
       "\tlocal spell = kind and SpellFor(kind, cure) or nil\n",
       "\tlocal spell = kind and SpellFor(kind) or nil\n",
       "curefight: a safe cure reading still casts the dangerous spell",
       expect="curefight: paladin poison uses Purify when Cleanse would take a debuff never removed",
       script=S)

# --- 3. where the client hides debuffs, and what a fight costs

mutate(CF,
       "\tif secret then last.secret = last.secret + 1 end\n",
       "",
       "curefight: withheld reads are not counted",
       expect="curefight: forever: the game hides debuffs", script=S)

mutate(CF,
       "\tif caps.secretRestrictions == true and not CanList() then\n\t\twatched.focus = nil\n\t\treturn\n\tend\n",
       "",
       "curefight: the group is read where the client withholds auras",
       expect="curefight: forever: the game hides debuffs", script=S)

mutate(CF,
       "\t\tif not harmful then return end\n",
       "",
       "curefight: a buff in a raid asks for a read",
       expect="curefight: a raid's buffs in a fight read nobody's debuffs", script=S)

mutate(CF,
       "\tif flushDue or refused then return end\n",
       "\tif refused then return end\n",
       "curefight: every event queues its own flush",
       expect="curefight: a burst of debuffs is read once a person", script=S)

mutate(CF,
       "\t\tif reads >= MAX_READS then break end\n",
       "",
       "curefight: a flush reads everybody",
       expect="curefight: a burst of debuffs is read once a person", script=S)

mutate(CF,
       "\t\t\tif plain(UnitIsUnit(RAID[i], \"player\")) ~= true then watched[RAID[i]] = true end\n",
       "\t\t\twatched[RAID[i]] = true\n",
       "curefight: your own raid token is read as well",
       expect="curefight: a burst of debuffs is read once a person", script=S)

# --- 4. who is shown, and when they stop being

mutate(CF,
       "\t\tif rec.ends - now <= 0 then\n",
       "\t\tif false then\n",
       "curefight: a debuff that ran out stays shown",
       expect="curefight: it fades when the debuff runs out with no event", script=S)

mutate(CF,
       "\t\t\tand (unit == \"player\" or ns.InRange(unit, rec.spell and rec.spell.cure or slot.list[1].cure) ~= false) then\n",
       "\t\t\tthen\n",
       "curefight: somebody out of reach is shown",
       expect="curefight: somebody out of reach is not shown", script=S)

mutate(CF,
       "\tif fighting and next(needy) then Recheck() end\n",
       "",
       "curefight: nobody is asked again for reach",
       expect="curefight: somebody out of reach is not shown", script=S)

mutate(CF,
       "\t\tif plain(UnitIsDeadOrGhost(unit)) == true or plain(UnitIsConnected(unit)) == false then return false end\n",
       "",
       "curefight: the dead and the offline are shown",
       expect="curefight: a dead or offline member is not shown", script=S)

# --- 5. what a press casts, and what the lines say

mutate(CF,
       "[%s@mouseover,help,nodead][%shelp,nodead][%s@player] %s",
       "[%s@mouseover,help][%shelp][%s@player] %s",
       "curefight: the macro casts at the dead and the hostile",
       expect="curefight: the macro cures your mouseover, else your target, else you", script=S)

mutate(CF,
       "\tif caps.conditionalTargeting then\n\t\treturn (\"[%s@mouseover",
       "\tif true then\n\t\treturn (\"[%s@mouseover",
       "curefight: Forever's macro names a unit",
       expect="curefight: forever: the macro is a bare cast", script=S)

mutate(CF,
       "return out[1], out[2], out[3]\n",
       "return out[2], out[1], out[3]\n",
       "curefight: the cures are the wrong way round",
       expect="curefight: a druid's second cure is on Shift", script=S)

mutate(CF,
       "\tlocal mod = slot.index == 1 and modOf[spell] or nil\n",
       "\tlocal mod = nil\n",
       "curefight: the key line never names Shift",
       expect="curefight: the key line names Shift for the second cure", script=S)

mutate(CF,
       "\tif slots[1].shiftKey then shiftSpell = nil end\n",
       "\tif false then shiftSpell = nil end\n",
       "curefight: a key bound with Shift casts the second cure",
       expect="curefight: a key bound with Shift casts the first cure alone", script=S)

mutate(CF,
       "local friendTarget = canAssist and not (caps.conditionalTargeting and plain(UnitIsDeadOrGhost(\"target\")) == true)\n",
       "local friendTarget = canAssist\n",
       "curefight: a dead friend targeted is taken for the one the press lands on",
       expect="curefight: on yourself the key line says so", script=S)

mutate(CF,
       "canAssist and not (caps.conditionalTargeting and plain(UnitIsDeadOrGhost",
       "canAssist and not (true and plain(UnitIsDeadOrGhost",
       "curefight: Forever's bare cast is said to pass a dead friend by",
       expect="curefight: forever: a dead friend targeted still takes a bare cast", script=S)

mutate(CF,
       "and not (hostileTarget and spell.anyTarget and not caps.conditionalTargeting)",
       "and true",
       "curefight: a hostile target is not said to take Dispel Magic",
       expect="curefight: forever: a priest's own cure with a hostile target", script=S)

# --- 6. the button's own behaviour

mutate(CF,
       "\tif not slot.visible then return end\n\tlocal tip = _G.GameTooltip\n",
       "\tlocal tip = _G.GameTooltip\n",
       "curefight: a tooltip for a button nobody can see",
       expect="curefight: no tooltip while it is out of sight", script=S)

mutate(CF,
       "\tif pending and ns.ExpirePendingClick then ns.ExpirePendingClick(pending, L[\"you cured somebody instead\"]) end\n",
       "",
       "curefight: the prompt's waiting press is kept",
       expect="curefight: its press lets the prompt's waiting press go", script=S)

mutate(CF,
       "\tfor _, event in ipairs(FIGHT_EVENTS) do frame:UnregisterEvent(event) end\n",
       "",
       "curefight: still listening after the fight",
       expect="curefight: out of a fight it listens to nothing", script=S)

mutate(CF,
       "\tif slots[1].button == nil and (db.prompt.cureFight ~= true or not ns.ClassHasCures() or ns.CureFightSpells() == nil) then\n\t\treturn false\n\tend\n",
       "",
       "curefight: a scan asks the client with the switch off",
       expect="curefight: switched off, a scan pays nothing for it", script=S)

mutate(CF,
       "or not ns.ClassHasCures() or ns.CureFightSpells() == nil) then\n\t\treturn false",
       ") then\n\t\treturn false",
       "curefight: a class with no cure pays a scan the cure's questions",
       expect="curefight: switched on, a scan costs a warrior nothing", script=S)

mutate(CF,
       "\treturn changed and not InCombatLockdown()\n",
       "\treturn not InCombatLockdown() and changed\n",
       "curefight: a settled scan asks the lockdown first",
       expect="curefight: out of a fight it listens to nothing", script=S)

mutate(CF, "slot.mouseOn = used ~= false and slot.keyLabel == nil",
       "slot.mouseOn = false",
       "curefight: mouse off with no key",
       expect="curefight: with no key the button takes a click, with a key it takes none", script=S)

mutate(CF, "slot.mouseOn = used ~= false and slot.keyLabel == nil",
       "slot.mouseOn = true",
       "curefight: the button takes a click with its key bound",
       expect="curefight: with a key bound the button takes no click", script=S)

mutate(CF,
       "\tfor token in pairs(watched) do dirty[token] = true end\n\tlocal frame = CureFight.frame\n",
       "\tlocal frame = CureFight.frame\n",
       "curefight: nobody is read at the pull",
       expect="curefight: somebody poisoned at the pull shows at once", script=S)

mutate(CF,
       "\t\t\tif unit == \"target\" or plain(UnitIsUnit(unit, \"target\")) == true then rank = 1\n",
       "\t\t\tif false then rank = 1\n",
       "curefight: your target is not named first",
       expect="curefight: your target is named first", script=S)

mutate(CF,
       "\t\t\tseenGuid[key] = true\n",
       "",
       "curefight: one person under two tokens is counted twice",
       expect="curefight: one person under two tokens is counted once", script=S)

mutate(CF,
       "\tlocal ready = left <= 0 and not mana\n",
       "\tlocal ready = not mana\n",
       "curefight: lit bright while the cure cools down",
       expect="curefight: mists: a cure cooling down shows dim", script=S)

# --- 7. where the controls are

mutate("Options/Look.lua",
       "\t\t\t\thidden = function() return not ns.CureFight or not (ns.ClassHasCures() and ns.CureLearned()) end,\n",
       "\t\t\t\thidden = function() return false end,\n",
       "curefight: the switch is shown to a class with no cure",
       expect="curefight: a class with no cure never sees it", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"appearance.cureFight\", short = L[\"My cure, while somebody needs it\"] },\n",
       "",
       "curefight: the switch has no place in the window",
       expect="every control has one place in the options window", script=S)

mutate("Modules/Combat/Options.lua",
       "\"beast.fightMend\", \"prompt.cureFight\",",
       "\"beast.fightMend\",",
       "curefight: the reset leaves the switch on",
       expect="advanced: put these back to default on In a fight", script="runscenarios.py")

# --- 8. where the game hides debuffs and lists the ones you can remove

LIST = "curefight: forever: the game hides debuffs, its list of what you can remove shows the button"

mutate(CF,
       "if not (secret and type(listed) == \"number\" and listed > 0) then\n",
       "if not (secret and type(listed) == \"number\" and false) then\n",
       "curefight: the game's list never shows the button",
       expect=LIST, script=S)

mutate(CF,
       "\tif caps.secretRestrictions == true and not CanList() then\n",
       "\tif caps.secretRestrictions == true then\n",
       "curefight: the group is kept out under secrecy with the game's list there",
       expect=LIST, script=S)

mutate(CU,
       "\t\t\tif listed == 0 then return nil, nil, nil, false, false, 0 end\n",
       "",
       "curefight: an empty list is walked all the same",
       expect="curefight: forever: an empty list asks nothing more", script=S)

# --- 9. a button for each cure

EACH = "curefight: a druid's poison shows the second button alone"

mutate(CF,
       "if needy[unit] == rec and (rec.spell == nil or slot.spells[rec.spell]) and not seenGuid[key]\n",
       "if needy[unit] == rec and not seenGuid[key]\n",
       "curefight: a button shows for a cure that is not its own",
       expect=EACH, script=S)

mutate(CF,
       "\t\tArm(second, \"/cast \" .. Clause(shiftSpell.name, false))\n",
       "\t\tArm(second, \"/cast \" .. Clause(plainSpell.name, false))\n",
       "curefight: the second button casts the first cure",
       expect="curefight: each cure's key casts its own cure", script=S)

mutate(CF,
       "\tlocal macro, shiftOn, ctrlOn = MacroFor(plainSpell, shiftSpell, ctrlSpell)\n",
       "\tlocal macro, shiftOn, ctrlOn = MacroFor(plainSpell, nil, ctrlSpell)\n",
       "curefight: the first button of two loses Shift for the second cure",
       expect="curefight: each cure's key casts its own cure", script=S)

mutate(CF,
       "\t\t\ttwo:Show(true)\n",
       "",
       "curefight: the snippet never shows the second button",
       expect="curefight: the second button stands beside the first", script=S)

mutate(CF,
       "\t\tlocal harmful = Secret(added)\n",
       "\t\tlocal harmful = false\n",
       "curefight: a withheld payload of a landing debuff is passed over",
       expect="curefight: forever: a withheld payload of a debuff landing", script=S)

mutate("Modules/Combat/CureFight.lua",
       "if caps.conditionalTargeting and key then return L[\"point at %s and press %s\"]:format(who, key) end",
       "if caps.conditionalTargeting and not key then return \"point at \" .. who .. \" and click\" end\n\tif caps.conditionalTargeting and key then return L[\"point at %s and press %s\"]:format(who, key) end",
       "follow-up: a click expects the mouse over another frame",
       expect="curefight: the key line names Shift for the second cure", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       ".. \":\" .. tostring(rec.name)\n\tif key ~= slot.paintedKey then",
       "\n\tif key ~= slot.paintedKey then",
       "follow-up: the wrong name stays on a reused slot",
       expect="curefight: the person in a reused party slot", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "if recheck and fighting then",
       "if false then",
       "follow-up: the periodic check forgets disconnections",
       expect="curefight: a disconnected member stops lighting both buttons", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "elseif rec.away then",
       "elseif false then",
       "follow-up: a reconnect never requests a new aura read",
       expect="curefight: a disconnected member stops lighting both buttons", script="runscenarios.py")

mutate("Modules/Combat/Cures.lua",
       "and expires > now and expires - now <= FIGHT_SECONDS then",
       "and false then",
       "follow-up: a short aura is forgotten before a refresh",
       expect="curefight: a short curse refreshed in place", script="runscenarios.py")

mutate(CF,
       'elseif event == "UNIT_CONNECTION" then',
       'elseif false then',
       "follow-up: a returning party member is skipped",
       expect="curefight: returning to the group after an offline pull", script=S)

mutate(CU,
       "and (not allowed or allowed[kind]) and Removable(kind, aura.canActivePlayerDispel)",
       "",
       "follow-up: an unremovable short curse triggers repeated scans",
       expect="curefight: a short curse refreshed in place", script=S)

for _who in ("Gwen in the party", "somebody in the raid"):
    mutate(CF, ' or unit == "target" or plain(UnitIsUnit(unit, "player")) == true\n\t\t\tor plain(UnitIsUnit(unit, "target")) == true or', " or",
           "curefight: your own target is named in place of the ailment (%s)" % _who,
           expect="says the ailment (%s)" % _who, script=S)
mutate(CF, "Layout.Say(slot.look, told and ailment or who, ailment)", "Layout.Say(slot.look, ailment, ailment)",
       "curefight: nothing says whom to target first", expect="says the ailment (somebody in the raid)", script=S)
