# The third pass over noticing favours and thanking for them (Favours.lua, Hints.lua,
# Queue.lua; December 2026): every fault put back has to be caught by the scenario that
# names it (tests/scenarios/third-favours.lua, unless the scenario is an older one).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "third-favours: "

# ------------------------------------------------ already on you after a loading screen
CARRIED = N + "a buff already on you after a loading screen is no favour"
mutate("Favours.lua",
       "\t\t\t\t\t\tlocal judged = watching and spellId and not Carried(aura, expires)\n",
       "\t\t\t\t\t\tlocal judged = watching and spellId\n",
       "third-favours: a buff from before the loading screen is a favour",
       expect=CARRIED, script=S)
mutate("Favours.lua",
       "\t\t\tand ends > 0 and length > 0 and ends - length < cw.since - 1\n",
       "\t\t\tand ends > 0 and length > 0\n",
       "third-favours: every buff with a timer reads as carried over",
       expect=N + "a buff that lands just after a loading screen still counts", script=S)

# ------------------------------------------------------ a buff that landed in a fight
FIGHT = N + "a buff given to you in a fight is noticed as the fight ends"
mutate("Favours.lua",
       "\t\t\tif doubt or blind then missedInFight = MISSED_TRIES end\n",
       "",
       "third-favours: a fight that hid your buffs is never looked at again",
       expect=FIGHT, script=S)
mutate("Favours.lua",
       "\t\t\tif doubt or blind then missedInFight = MISSED_TRIES end\n",
       "\t\t\tif doubt then missedInFight = MISSED_TRIES end\n",
       "third-favours: a buff read with its spell withheld counts as read",
       expect=FIGHT + " (its spell withheld)", script=S)
mutate("Favours.lua",
       "\t\tif fighting or AurasHidden() then return end\n",
       "\t\tif fighting then return end\n",
       "third-favours: your buffs walked every tick while the client withholds them",
       expect=N + "your buffs still withheld after the fight are read once the client lets go", script=S)
mutate("Favours.lua",
       "\t\telseif missedInFight > 0 then\n",
       "\t\telseif false then\n",
       "third-favours: a favour from a hidden fight is thanked after it",
       expect=N + "a change to your buffs right after a hidden fight thanks nobody for the fight's", script=S)
mutate("Favours.lua",
       "\t\telseif primed and (not doubt or doubt == \"empty\")",
       "\t\telseif (not doubt or doubt == \"empty\")",
       "third-favours: one reading after a long fight is taken for a settled baseline",
       expect=N + "the first buff after a /reload in a long fight is noticed", script=S)
mutate("Favours.lua",
       "\t\tmissedInFight = missedInFight - 1\n",
       "",
       "third-favours: a refused list walked every tick for good",
       expect=N + "a list refused after a fight is asked for a while and then left alone", script=S)

mutate("Favours.lua",
       "\t\telseif primed and (doubt or blind) and AurasHidden() then\n",
       "\t\telseif primed and blind and AurasHidden() then\n",
       "third-favours: an empty list is believed while the client hides your buffs",
       expect=N + "an empty list is not believed while the client says your buffs are withheld", script=S)

# -------------------------------------------------------- one landing, seen twice
mutate("Favours.lua",
       "\t\t\tif not (ns.combatLogArmed and LogReads(db)) then\n",
       "\t\t\tif true then\n",
       "third-favours: classic: a buff the log named is said to have nobody behind it",
       expect=N + "classic: a buff the combat log named is not said to have nobody behind it", script=S)
UNSAID = N + "classic: a stranger's buff that nobody is thanked for says the nameplates are why"
mutate("Favours.lua",
       "\t\t\tif not (ns.combatLogArmed and LogReads(db)) then\n",
       "\t\t\tif not ns.combatLogArmed then\n",
       "third-favours: classic: a log nobody reads keeps the nameplates line back",
       expect=UNSAID + " (a mage who returns nothing)", script=S)
mutate("Favours.lua",
       "\t\t\tif not (ns.combatLogArmed and LogReads(db)) then\n",
       "\t\t\tif not ns.combatLogArmed then\n",
       "third-favours: classic: a log nobody reads leaves the last giver standing",
       expect=N + "classic: a blessing that named nobody forgets who gave the last one (the log does not read it)", script=S)
mutate("Favours.lua",
       "\t\t\telseif #ns.CastableBuffs() == 0 and not ByName(db) and ns.UnnamedBuffHint then\n",
       "\t\t\telseif false then\n",
       "third-favours: classic: a rogue is not told that the nameplates are why",
       expect=UNSAID + " (a rogue on Classic Era)", script=S)
mutate("Favours.lua",
       "\t\t\telseif #ns.CastableBuffs() == 0 and not ByName(db) and ns.UnnamedBuffHint then\n",
       "\t\t\telseif #ns.CastableBuffs() == 0 and ns.UnnamedBuffHint then\n",
       "third-favours: classic: a rogue who whispered by name is told nobody was named",
       expect=N + "classic: a rogue whose thank-you went by name is not told that nobody was named", script=S)
mutate("Favours.lua",
       "\t\tif not full then return ns.AskNoteGiver and ns.AskNoteGiver(nil, spellId) end\n",
       "\t\tif not full then return end\n",
       "third-favours: classic: a caster the client cannot name leaves the last giver standing",
       expect=N + "classic: a blessing that named nobody forgets who gave the last one (the client cannot name them)", script=S)
mutate("Favours.lua",
       "\t\t\tseen.pvp = ns.PvPFlag(unit)\n\t\tend\n\t\tNoteFavour(seen, true)\n",
       "\t\tend\n\t\tNoteFavour(seen, true)\n",
       "third-favours: classic: the log's record knows no PvP flag",
       expect=N + "classic: a flagged player the combat log names is not promised a buff back", script=S)
mutate("Favours.lua",
       "\t\t\tseen.level = type(level) == \"number\" and level >= 1 and level or nil\n\t\t\tseen.pvp",
       "\t\t\tseen.pvp",
       "third-favours: classic: the log's record knows no level",
       expect=N + "classic: a low level the combat log names is not promised a buff back", script=S)

# -------------------------------------------------- your own rules hold offers back
HELD = N + "a favour your own rules hold back is not promised on the prompt"
mutate("Favours.lua",
       "\t\t\telseif reachable and HeldHere(db, seen) then\n",
       "\t\t\telseif false then\n",
       "third-favours: a prompt your own rules hold back is promised",
       expect=HELD, script=S)
mutate("Favours.lua",
       "\t\tif owed[seen.name] == nil or HeldHere(db, seen) then return false end\n",
       "\t\tif owed[seen.name] == nil then return false end\n",
       "third-favours: nobody your rules hold back is whispered a thank-you",
       expect=HELD, script=S)
mutate("Favours.lua",
       "\t\tif ns.SavingMana() and ns.ManaFloorKeeps(db) ~= \"asked\" then return true end\n",
       "",
       "third-favours: the mana you keep is left out of the line",
       expect=HELD + " (keeping your mana)", script=S)
mutate("Favours.lua",
       "\t\treturn type(seen.level) == \"number\" and seen.level < (tonumber(f.minLevel) or 1)\n",
       "\t\treturn false\n",
       "third-favours: the level rule is left out of the line",
       expect=HELD + " (below the level)", script=S)
mutate("Favours.lua",
       "\t\t\tor (ns.UnitFullName(\"target\") ~= seen.name and ns.UnitFullName(\"focus\") ~= seen.name)) then\n",
       "\t\t\tor true) then\n",
       "third-favours: your target is said to be held back too",
       expect=N + "your target is still promised the prompt in a city that is held back", script=S)
mutate("Favours.lua",
       "\t\tif place and place ~= \"world\" and (f.quietTargets",
       "\t\tif place and (f.quietTargets",
       "third-favours: a rule for passers-by alone holds a favour's line back",
       expect=N + "a rule for passers-by alone does not stop a favour's promise", script=S)

# ------------------------------------------------------------ one line for two buffs
BURST = N + "two buffs from one passer-by are one line in chat"
mutate("Favours.lua",
       "(seen.inGroup and LINE_AGAIN or LINE_BURST) then\n",
       "(seen.inGroup and LINE_AGAIN or 0) then\n",
       "third-favours: a line for each of a priest's two buffs",
       expect=BURST, script=S)
mutate("Favours.lua",
       "\t\tif speak or burst then owed[seen.name].said = true end\n",
       "\t\tif speak then owed[seen.name].said = true end\n",
       "third-favours: the second buff forgets the line said for the first",
       expect=BURST, script=S)

# -------------------------------------------------- the nameplates line, by who reads it
PLATES = N + "the nameplates line talks of buffing back only to who does"
mutate("Hints.lua",
       "\tif NothingGoesBack(db) then\n",
       "\tif false then\n",
       "third-favours: a rogue is told of buffing back",
       expect=PLATES, script=S)
mutate("Hints.lua",
       "\treturn #ns.CastableBuffs() == 0 or ns.OnlyReachesGroup() or db.profile.sources.owed ~= true\n",
       "\treturn #ns.CastableBuffs() == 0 or ns.OnlyReachesGroup()\n",
       "third-favours: somebody who returns nothing is told of buffing back",
       expect=PLATES + " (a mage who returns nothing)", script=S)
mutate("Hints.lua",
       "\treturn #ns.CastableBuffs() == 0 or ns.OnlyReachesGroup() or db.profile.sources.owed ~= true\n",
       "\treturn #ns.CastableBuffs() == 0 or db.profile.sources.owed ~= true\n",
       "third-favours: a warrior is told of buffing strangers back",
       expect=PLATES + " (a warrior)", script=S)
mutate("Hints.lua",
       "\t\tif prompt.thankEmote == true and prompt.thankUnseen ~= true then\n\t\t\tns.addon:Print(L[\"Manners could not",
       "\t\tif false then\n\t\t\tns.addon:Print(L[\"Manners could not",
       "third-favours: a rogue is not told of the switch that thanks them all the same",
       expect=PLATES + " (a rogue who thanks with an emote)", script=S)

# ------------------------------------------------------------------ player housing
HOUSE = N + "mainline: a buff in a housing neighborhood is thanked and offered back"
mutate("Favours.lua",
       "\t\tif ns.HousingKind(kind) then inside = false end\n",
       "",
       "third-favours: a neighbourhood is a dungeon to the thank",
       expect=HOUSE, script=S)
mutate("Queue.lua",
       "\t\tand not HOUSING[kind]\n",
       "",
       "third-favours: a neighbourhood is a dungeon to the place rule",
       expect=HOUSE, script=S)

# ------------------------------------------------------------------ the emote echo
OWN = N + "somebody you thanked yourself is not thanked again"
mutate("Favours.lua",
       "\t\treturn Letter(text:byte(at + 1)) and not Wide(text:byte(at + 1))\n",
       "\t\treturn Letter(text:byte(at + 1))\n",
       "third-favours: the word after a name in Korean is part of the name",
       expect=OWN + " (Korean)", script=S)
mutate("Favours.lua",
       "\t\treturn Letter(text:byte(at - 1)) and not (at > 3 and Wide(text:byte(at - 3)))\n",
       "\t\treturn Letter(text:byte(at - 1))\n",
       "third-favours: the word before a name in Chinese is part of the name",
       expect=OWN + " (simplified Chinese)", script=S)
mutate("Favours.lua",
       "((b >= 128 and not Wide(b)) or",
       "(b >= 128 or",
       "third-favours: a Korean word before a name reads as a first name",
       expect=OWN + " (Korean, words before the name)", script=S)
mutate("Favours.lua",
       "text:find(\"^ [A-Z\\128-\\225]\", e + 1))",
       "text:find(\"^ [A-Z\\128-\\255]\", e + 1))",
       "third-favours: a Korean word after a name reads as a surname",
       expect=OWN + " (Korean, a space after the name)", script=S)
mutate("Favours.lua",
       "Switch one of them off: in Manners it is %s on %s.\"]\n"
       "\t\t\t\t\t\t:format(mine.name, \"|cffffd100\" .. L[\"/thank people who buff me\"] .. \"|r\",\n"
       "\t\t\t\t\t\t\t\"|cffffd100\" .. ns.TabName(\"click.thankEmote\") .. \"|r\"))\n",
       "Switch one of them off: in Manners it is %s on %s.\"]\n"
       "\t\t\t\t\t\t:format(mine.name, \"|cffffd100\" .. L[\"/thank people who buff me\"] .. \"|r\",\n"
       "\t\t\t\t\t\t\t\"|cffffd100What I say|r\"))\n",
       "third-favours: the second thank names a page that is gone",
       expect="thank: a second thank right after Manners' own is said once a session", script=S)

# ------------------------------------------------ a thank held for the name
LATER = "\t\tif seen.awaitCast and not seen.decided and seen.candidateCount == 1 and not seen.candidateAmbiguous then\n"
mutate("Favours.lua",
       LATER,
       "\t\tif false then\n",
       "third-favours: the thank goes at nobody a second before the name",
       expect=N + "the only possible caster is thanked by name, not everybody around", script=S)
mutate("Favours.lua",
       LATER,
       "\t\tif false then\n",
       "third-favours: somebody on your ignore list is thanked at nobody",
       expect=N + "nobody is thanked when the only possible caster is on your ignore list", script=S)
mutate("Favours.lua",
       LATER,
       "\t\tif false then\n",
       "third-favours: the prompt offers to thank whoever it was",
       expect=N + "the prompt asks to thank the only possible caster by name", script=S)
STILL = N + "a thank held for a name that cannot be used still goes out"
mutate("Favours.lua",
       "\t\t\tif ns.UnmatchedBuffHint then ns.UnmatchedBuffHint(why, seen) end\n\t\t\tThankLate(seen)\n",
       "\t\t\tif ns.UnmatchedBuffHint then ns.UnmatchedBuffHint(why, seen) end\n",
       "third-favours: a held thank is lost when nobody is named",
       expect=STILL + " (a cast that was not a player's)", script=S)
mutate("Favours.lua",
       "\t\t\t\tif not ns.UnitFor(caster.name, caster.unit) then ThankLate(seen) end\n",
       "",
       "third-favours: a held thank is lost when the caster has gone",
       expect=STILL + " (out of sight a moment later)", script=S)
mutate("Favours.lua",
       "\t\tif seen.fromMessage and seen.unseen and not seen.unit and not seen.byName and not seen.thankedNobody then\n",
       "\t\tif false then\n",
       "third-favours: a held thank is lost when their Manners names somebody out of sight",
       expect=STILL + " (named by their own Manners, out of sight)", script=S)
mutate("Favours.lua",
       "\t\twalkAfterFight = seen.afterFight or was\n\t\tThankNobody(seen)\n",
       "\t\tThankNobody(seen)\n",
       "third-favours: a held thank forgets the buff was the fight's",
       expect=N + "a thank held for the name is not made for a buff from the fight", script=S)

# ----------------------------------------------------- two givers and the pause
mutate("Favours.lua",
       "\t\t\tns.Guard(\"thank after the gap\", ThankFavour, behind.seen, behind.emote, behind.whisper)\n",
       "",
       "third-favours: with the pause on the second giver is dropped",
       expect=N + "with the pause before thanking, the second of two givers is thanked too", script=S)
