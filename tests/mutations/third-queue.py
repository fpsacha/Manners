# The queue's part of the December pass over everything (21 to 23 December 2026):
# every fault put back has to be caught by the scenario in
# tests/scenarios/third-queue.lua that it names.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
T = "third-queue: "

# ------------------------------------------------ presses that come to nothing
THREE = T + "a buff refused three times with no reason stays off them whatever changes on them"
mutate("Queue.lua",
       "\t\tif buffKey and not members and not ((why == nil or OneOf(why, AGAIN)) and CameToNothing(name, r, buffKey, now))\n",
       "\t\tif buffKey and not members\n",
       "third-queue: refusals are only ever counted while nothing changes on them",
       expect=THREE, script=S)
mutate("Queue.lua",
       "\t\tif buffKey and not members and not ((why == nil or OneOf(why, AGAIN)) and CameToNothing(name, r, buffKey, now))\n",
       "\t\tif buffKey and not members and not (why == nil and CameToNothing(name, r, buffKey, now))\n",
       "third-queue: a reason about them is not one of the three",
       expect=T + "a buff refused three times for a reason about them stays off them", script=S)
mutate("Queue.lua",
       "\t\tif r.nothing[buffKey] < NOTHING_AT then return false end\n\t\t-- No hold",
       "\t\tif r.nothing[buffKey] < NOTHING_AT - 1 then return false end\n\t\t-- No hold",
       "third-queue: two that come to nothing hold it for good",
       expect=THREE, script=S)
mutate("Queue.lua",
       "\t\tlocal told = r.said\n\t\tr.said = true\n",
       "\t\tlocal told = r.said\n",
       "third-queue: chat says the same of them twice over",
       expect=THREE, script=S)
mutate("Queue.lua",
       "\t\t\tif r then r.nothing, r.blockUntil = nil, 0 end\n",
       "",
       "third-queue: the button leaves the person backed off",
       expect=THREE, script=S)
mutate("Queue.lua",
       "\t\t\t\t\tif not late.members then TakeBack(newest, r, late.key) end\n",
       "",
       "third-queue: out of range said late stays one of the three",
       expect=T + "a third refusal that was about the place holds nothing", script=S)
mutate("Queue.lua",
       "\t\t\tTakeBack(name, r, late.key)\n",
       "",
       "third-queue: a stronger buff said late stays one of the three",
       expect="refusal-backoff: a stronger buff said after the third refusal is no person refused", script=S)
mutate("Queue.lua",
       "\t\t\tif quietOnly and buffKey and not members then CameToNothing(name, r, buffKey, now) end\n",
       "",
       "third-queue: a press never answered counts for nothing",
       expect=T + "a buff the game never answers three times is held off them", script=S)
mutate("Clicks.lua",
       "\t\tunanswered and not pending.onSelf and pending.buffKey or nil, pending.group and pending.group.members)\n",
       "\t\tnot pending.onSelf and pending.buffKey or nil, pending.group and pending.group.members)\n",
       "third-queue: a press another button cut short counts as unanswered",
       expect=T + "a press another button cut short is no press that came to nothing", script=S)
mutate("Queue.lua",
       "\t\tr.nothing = r.nothing or {}\n\t\tr.nothing[buffKey] = (r.nothing[buffKey] or 0) + 1\n",
       "\t\tns.nothing = ns.nothing or {}\n\t\tr.nothing = ns.nothing\n\t\tr.nothing[buffKey] = (r.nothing[buffKey] or 0) + 1\n",
       "third-queue: a cast that lands leaves the count",
       expect=T + "a cast that lands starts the count of three again", script=S)
LATE = T + "a third refusal explained late"
mutate("Queue.lua",
       "\t\t\tif r.said then Tell(name, r.why) end\n\t\t\treturn\n",
       "\t\t\treturn\n",
       "third-queue: backed off for a reason said late, and chat says nothing",
       expect=LATE + " by something else still says they are backed off", script=S)
mutate("Queue.lua",
       "\t\t\tr.said = r.count >= TELL_AT and r.blockUntil > GetTime() or nil\n",
       "\t\t\tr.said = r.count >= TELL_AT or nil\n",
       "third-queue: your own target, still offered, is said to be off the prompt",
       expect=LATE + ", on your own target, is told once they are backed off", script=S)
mutate("Queue.lua",
       "\t\tif ns.IsPlayerName(name) or not ns.FindBuff(caps.class, buffKey) then return false end\n",
       "\t\tif not ns.FindBuff(caps.class, buffKey) then return false end\n",
       "third-queue: your own buff is one of the three",
       expect=T + "your own buff refused three times is not held off you whatever changes", script=S)
mutate("Queue.lua",
       "\t\t\tand (OneOf(message, OWN_STATE) or not AboutTheCaster(message)) then\n",
       "\t\t\tthen\n",
       "third-queue: a cooldown said late lifts the hold",
       expect=T + "a cooldown said just after the third refusal does not lift the hold", script=S)
mutate("Queue.lua",
       "\t\tlocal button, page = \"|cffffd100\" .. L[\"Offer held-back buffs again\"] .. \"|r\", ns.TabName(\"who.heldRetry\")\n",
       "\t\tlocal button, page = \"|cffffd100\" .. L[\"Offer held-back buffs again\"] .. \"|r\", \"People\"\n",
       "third-queue: the twice-refused line sends you to another page",
       expect=T + "the twice-refused line names the page its button is on", script=S)

# ------------------------------------------------ a stronger one, spread to the team
SPREAD = T + "a team-mate who died before a stronger one was told of is covered too"
mutate("Queue.lua",
       "\t\t\t\tns.NoteCover(who, buffKey, now, ends)\n",
       "\t\t\t\tns.NoteCover(who, buffKey, now - 1200, ends)\n",
       "third-queue: a death before the refusal ends the cover it spreads",
       expect=SPREAD, script=S)
mutate("Queue.lua",
       "\t\tif ends then return type(now) == \"number\" and now < ends end\n",
       "\t\tif ends then return true end\n",
       "third-queue: a cover a refusal spread never ends",
       expect="bg-hidden: a stronger one on a hidden team-mate counts the group version as on the rest", script=S)
mutate("Queue.lua",
       "\t\t\t\tand not ns.CoveredByCast(who, buff, now, plain(UnitGUID(unit))) then\n",
       "\t\t\t\tand not ns.CoveredByCast(who, buff, now) then\n",
       "third-queue: a cast that went with a death still keeps the cover off",
       expect=T + "a team-mate who died since your own cast is covered by a stronger one too", script=S)
mutate("Queue.lua",
       "\t\tns.DropSpread()\n",
       "",
       "third-queue: the button leaves the team covered",
       expect=SPREAD, script=S)

# ------------------------------------------------ a favour whose giver has gone
GONE = T + "somebody who buffed you and was last seen "
mutate("Queue.lua",
       "\t\tif f.requireInRange and ranged == false then\n\t\t\tif isOwed then owed[full].gone = true end\n",
       "\t\tif f.requireInRange and ranged == false then\n",
       "third-queue: out of range is forgotten with the nameplate",
       expect=GONE + "out of range", script=S)
mutate("Queue.lua",
       "\t\t\t\tif bad and not owner and owed[bad] then owed[bad].gone = true end\n",
       "",
       "third-queue: dead is forgotten with the nameplate",
       expect=GONE + "dead", script=S)
mutate("Queue.lua",
       "\t\t\tand plain(_G.UnitAffectingCombat(owner or unit)) == true then\n\t\t\tif isOwed then owed[full].gone = true end\n",
       "\t\t\tand plain(_G.UnitAffectingCombat(owner or unit)) == true then\n",
       "third-queue: in a fight is forgotten with the nameplate",
       expect=GONE + "in a fight", script=S)
mutate("Queue.lua",
       "\t\t\tif seen[full] then entry.gone = nil end\n",
       "",
       "third-queue: once gone, never offered by name again",
       expect=GONE + "out of range", script=S)
mutate("Clicks.lua",
       "\t\tif unanswered and debt and debt.at <= pending.at then debt.gone = true end\n",
       "",
       "third-queue: a favour nobody can target comes back every two seconds",
       expect=T + "a favour whose giver no press can target waits until a token finds them", script=S)

mutate("Queue.lua",
       "\t\t\tlocal fresh = not db.filters.reachableOnly or (not entry.gone and (near\n",
       "\t\t\tlocal fresh = not entry.gone and (not db.filters.reachableOnly or (near\n",
       "third-queue: looking gone lets them go with that switched off",
       expect=T + "nobody is let go for looking gone with that switched off", script=S)

# ------------------------------------------------ your own buffs after a loading screen
ARRIVED = T + "your own buffs are not offered while the client has yet to hand them over (a loading screen)"
mutate("Queue.lua",
       "\tif OwnBuffsUnread(now) then return nil end\n",
       "",
       "third-queue: an empty list after a loading screen is believed",
       expect=ARRIVED, script=S)
mutate("Queue.lua",
       "\treturn since < 2 or ns.auraScan.read == 0\n",
       "\treturn since < 2\n",
       "third-queue: an empty list is believed after two seconds",
       expect=ARRIVED, script=S)
mutate("Queue.lua",
       "\tif not since or since >= 10 then return false end\n",
       "\tif not since then return false end\n",
       "third-queue: an empty list is never believed",
       expect=T + "somebody who really wears nothing is reminded after the loading screen", script=S)
mutate("Favours.lua",
       "\tns.enteredAt = plain(isReloadingUi) ~= true and GetTime() or nil\n",
       "\tns.enteredAt = GetTime()\n",
       "third-queue: a reload waits for the list too",
       expect=T + "somebody who really wears nothing is reminded after the loading screen", script=S)

# ------------------------------------------------ the consumables button
APART = T + "the consumables button goes with the prompt when you can use nothing"
SUPPLY = "\tif ns.CannotAct() or OwnBuffsUnread(now) or ns.HiddenWhileMounted() or ns.HiddenWhileCrafting() then return nil end\n"
mutate("Queue.lua", SUPPLY,
       SUPPLY.replace("ns.CannotAct() or ", ""),
       "third-queue: the consumables button stays up while you are dead",
       expect=APART + ": dead", script=S)
mutate("Queue.lua", SUPPLY,
       SUPPLY.replace("OwnBuffsUnread(now) or ", ""),
       "third-queue: the consumables button believes an empty list",
       expect=APART + ": right after a loading screen", script=S)
mutate("Queue.lua", SUPPLY,
       SUPPLY.replace("ns.HiddenWhileMounted() or ", ""),
       "third-queue: the consumables button stays up on a mount",
       expect=APART + ": mounted", script=S)
mutate("Queue.lua", SUPPLY,
       SUPPLY.replace(" or ns.HiddenWhileCrafting()", ""),
       "third-queue: the consumables button stays up while you craft",
       expect=APART + ": a profession window open", script=S)

# ------------------------------------------------ who comes first
mutate("Queue.lua",
       "\tif has == true and entry.priority ~= PRIORITY.selfLast then entry.priority = PRIORITY.group end\n",
       "\tif has == true then entry.priority = PRIORITY.group end\n",
       "third-queue: what waits for everybody jumps passers-by at a top-up",
       expect=T + "a stone running low waits for passers-by with my own after everybody else", script=S)
mutate("Queue.lua",
       "\t\t\tand checked and has == false then\n\t\t\tif not asked and not isOwed then reason",
       "\t\t\tand not isOwed and checked and has == false then\n\t\t\tif not asked and not isOwed then reason",
       "third-queue: a target who buffed you waits behind the others who did",
       expect=T + "my target first takes the prompt off somebody else who buffed me", script=S)
mutate("Queue.lua",
       "\t\t\tif not asked and not isOwed then reason = \"target\" end\n",
       "\t\t\tif not asked then reason = \"target\" end\n",
       "third-queue: a target who buffed you loses the word of it",
       expect=T + "my target first takes the prompt off somebody else who buffed me", script=S)
mutate("Queue.lua",
       "\t\tlocal guid = plain(UnitGUID(a))\n\t\treturn guid ~= nil and guid == plain(UnitGUID(b))\n",
       "\t\treturn false\n",
       "third-queue: one pet under two tokens is taken for two",
       expect=T + "a passer-by's pet with a nameplate is offered as your focus too", script=S)
mutate("Queue.lua",
       "local READY_CHECK_LATE = 5\n",
       "local READY_CHECK_LATE = 0\n",
       "third-queue: a ready check that runs its time ends the sweep",
       expect=T + "a ready check somebody never answers still puts the group first after it", script=S)
LOW = T + "your target gets your best rank with passers-by on the lowest"
mutate("Prompt/Macro.lua",
       "ns.db.profile.filters.lowRankPassers == true and not StillTargeted(entry) then\n",
       "ns.db.profile.filters.lowRankPassers == true then\n",
       "third-queue: a targeted passer-by is cast the lowest rank",
       expect=LOW, script=S)
mutate("Queue.lua",
       "\t\topts.lowRank = reason == \"nearby\" and unit ~= \"target\" and f.lowRankPassers == true\n",
       "\t\topts.lowRank = reason == \"nearby\" and f.lowRankPassers == true\n",
       "third-queue: a target who wears the lowest rank is offered nothing",
       expect=LOW, script=S)
mutate("Resurrect.lua",
       "\tif a.raises ~= b.raises then return a.raises end\n",
       "",
       "third-queue: the dead are raised by the alphabet",
       expect=T + "of the dead, those who can raise others with you come first", script=S)

# ------------------------------------------------ what a report says
mutate("Queue.lua",
       "math.max(r.count, r.away or 0))\n",
       "r.count)\n",
       "third-queue: a refusal for sight is counted as none",
       expect=T + "/manners debug counts the refusals about where they stand", script=S)
mutate("Context.lua",
       "\tif person then ns.ContextReject(kind, \"target\", unit, nil, reason, nil) end\n",
       "\tif reason ~= \"unseen\" and reason ~= \"read\" then ns.ContextReject(kind, \"target\", unit, nil, reason, nil) end\n",
       "third-queue: NPCs fill the last rejections",
       expect=T + "the last rejections are of people, not of a town's NPCs", script=S)
SWITCHED = T + "a report says how the own reminders were switched off"
mutate("Queue.lua",
       "\tns.Trail(\"switch\", (\"Never on your own %s switched off: %s\"):format(\n",
       "\ttostring((\"Never on your own %s switched off: %s\"):format(\n",
       "third-queue: Never on the prompt leaves no trace",
       expect=SWITCHED, script=S)
mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tns.Trail(\"switch\", (\"Remind me when my own buff is missing switched %s on its page\"):format(value and \"on\" or \"off\"))\n",
       "",
       "third-queue: the page's switch leaves no trace",
       expect=SWITCHED, script=S)

# ------------------------------------------------ a name with your own realm on it
REALM = T + "a pasted name with your own realm on it matches"
mutate("Queue.lua",
       "\tif bare then name, typed = bare, nil end\n",
       "",
       "third-queue: a name with your own realm matches nobody",
       expect=REALM, script=S)
mutate("Queue.lua",
       "\tif bare then name, typed = bare, nil end\n",
       "\tif bare then name = bare end\n",
       "third-queue: a name with your own realm leaves out his namesakes",
       expect=REALM, script=S)
mutate("Queue.lua",
       "\tlocal listed = ListedAs(name) or name and ListedAs(OwnRealmOff(name))\n",
       "\tlocal listed = name and ListedAs(OwnRealmOff(name) or name)\n",
       "third-queue: an old entry with the realm on it stays for good",
       expect=REALM, script=S)

# ------------------------------------------------ the companion pet's list
PET = T + "a quest's lantern is no companion pet"
mutate("Pets.lua",
       "\t\t{ 253378, 0, 1256151 },\n",
       "\t\t{ 253378, 0, 1256151 },\n\t\t{ 269615, 0, 1282626 },\n",
       "third-queue: the quest's lantern is back on the list",
       expect=PET, script=S)
mutate("Modules/MyBuffs/Companion.lua",
       "\t\tmine.dismissed, mine.last = nil, nil\n",
       "",
       "third-queue: a lantern put out keeps every pet away",
       expect=PET, script=S)
SNOW = T + "Winter Veil's snowman counts as your pet and asks for a Snowball (vanilla)"
mutate("Pets.lua",
       "\t\t{ 21309, 0, 26469, 17202 },\n",
       "",
       "third-queue: Classic Era's snowman is unknown",
       expect=SNOW, script=S)
mutate("Core.lua",
       "\t\tif spell.reagent and ns.ReagentCount(spell.reagent) == 0 then return false, \"unusable\" end\n",
       "",
       "third-queue: the snowman is offered with no Snowball",
       expect=SNOW, script=S)
