# "Thank them with an emote": each load-bearing part put back wrong and
# required to be caught by its scenario in tests/scenarios/thank.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ the setting
# Re-anchored: NoteFavour asks the switch now, ThankFavour no longer does.
mutate("Favours.lua",
       "\t\tif db.prompt.thankEmote or whisper then\n\t\t\tns.Guard(\"thank emote\", ThankFavour, seen, db.prompt.thankEmote == true, whisper)\n",
       "\t\tif true then\n\t\t\tns.Guard(\"thank emote\", ThankFavour, seen, true, whisper)\n",
       "thank: the setting is not read",
       expect="an emote was made with the setting off", script=S)
mutate("Core.lua",
       "\t\t\tthankEmote = false,\n",
       "\t\t\tthankEmote = true,\n",
       "thank: on by default",
       expect="the emote is not off in a new profile", script=S)
mutate("Core.lua",
       "\t\t\t\t\tleaves[#leaves + 1] = { key, k, kind, v }\n",
       "\t\t\t\t\tif k ~= \"thankEmote\" then leaves[#leaves + 1] = { key, k, kind, v } end\n",
       "thank: a garbage setting is not repaired",
       expect="a setting that is not a yes or no was kept", script=S)
mutate("Options/Say.lua",
       "\t\t\t\tset = function(_, v) P().thankEmote = v end,\n",
       "\t\t\t\tset = function(_, v) end,\n",
       "thank: the toggle writes nothing",
       expect="the toggle does not switch the setting on", script=S)
mutate("Options/Say.lua",
       "\t\t\t\twidth = \"full\",\n"
       "\t\t\t\tget = function() return P().thankEmote end,\n",
       "\t\t\t\twidth = \"full\",\n"
       "\t\t\t\tdisabled = function() return not ns.db.profile.sources.owed end,\n"
       "\t\t\t\tget = function() return P().thankEmote end,\n",
       "thank: the toggle greyed out with nobody owed",
       expect="the toggle is greyed out with People who buffed me off", script=S)

# ------------------------------------------------ which favours
# The /thank answers being buffed, not the debt: each rule the debt has, put
# on the thank as it used to be, is caught.
mutate("Favours.lua",
       "\t\tif db.prompt.thankEmote or whisper then\n",
       "\t\tif (db.prompt.thankEmote or whisper) and ns.CouldOffer(seen.hasMana, seen.sameParty) then\n",
       "thank: only a favour the prompt can return is thanked",
       expect="a favour the shout cannot return was not thanked at their nameplate", script=S)
mutate("Favours.lua",
       "\t\tif db.prompt.thankEmote or whisper then\n",
       "\t\tif (db.prompt.thankEmote or whisper) and ns.CouldOffer(seen.hasMana, true) then\n",
       "thank: a useless favour is not thanked",
       expect="a favour nothing you cast could return was not thanked", script=S)

# ------------------------------------------------ the emote and its target
mutate("Favours.lua",
       "\t\tseen.unit = source\n",
       "\t\tseen.unit = \"target\"\n\t\tseen.guid = \"Player-9-nobody\"\n",
       "thank: the token is not the one the buff came from",
       expect="thank: a favour is thanked at the token it came from", script=S)
mutate("Favours.lua",
       "\t\t\tlocal target = unit\n",
       "\t\t\tlocal target = name\n",
       "thank: the legacy emote goes to a name",
       expect="the token the buff came from", script=S)
mutate("Favours.lua",
       "\t\t\t\ttarget = unit and ns.WhisperName({ name = name, unit = unit })\n",
       "\t\t\t\ttarget = unit\n",
       "thank: Forever passes the nameplate instead of the full name",
       expect="expected one curtsey to the full name", script=S)
mutate("Favours.lua",
       "\t\t\t\ttarget = unit and ns.WhisperName({ name = name, unit = unit })\n",
       "\t\t\t\ttarget = name\n",
       "thank: Forever drops a withheld surname",
       expect="a secret surname did not hold back the emote", script=S)
mutate("Favours.lua",
       "\t\t\tif target then ok, answer = pcall(call, token, target) end\n",
       "\t\t\tif target then ok, answer = pcall(call, \"CHEER\", target) end\n",
       "thank: the wrong emote",
       expect="the emote made was", script=S)
mutate("Favours.lua",
       "\t\t\tif target then ok, answer = pcall(call, token, target) end\n",
       "\t\t\tif target then ok, answer = true, call(token, target) end\n",
       "thank: an emote call that throws is not caught",
       expect="thank: DoEmote throws is skipped silently", script=S)
mutate("Favours.lua",
       "\t\tns.thankLog.thanked = { name = name, at = now, answer = tostring(answer) }\n",
       "",
       "thank: the thank is not written down",
       expect="the thank was not written down for /manners debug", script=S)

# ------------------------------------------------ which call, and its answer
mutate("Favours.lua",
       "\t\tif chat and type(chat.PerformEmote) == \"function\" then return chat.PerformEmote, ns.caps.unitNameIsSurname end\n",
       "",
       "thank: PerformEmote is never called",
       expect="thank: PerformEmote is the call made (without DoEmote)", script=S)
mutate("Favours.lua",
       "\t\tif chat and type(chat.PerformEmote) == \"function\" then return chat.PerformEmote, ns.caps.unitNameIsSurname end\n",
       "\t\tif chat and type(chat.PerformEmote) == \"function\" and not _G.DoEmote then return chat.PerformEmote, ns.caps.unitNameIsSurname end\n",
       "thank: the DoEmote shim is taken over PerformEmote",
       expect="DoEmote was called with PerformEmote there", script=S)
mutate("Favours.lua",
       "\t\treturn _G.DoEmote\n",
       "\t\treturn nil\n",
       "thank: no DoEmote on a client without PerformEmote",
       expect="thank: a favour is thanked at the token it came from", script=S)
mutate("Favours.lua",
       "\t\tif answer == true then\n",
       "\t\tif false then\n",
       "thank: the game's answer is not read",
       expect="an emote the game said was restricted was recorded as made", script=S)
mutate("Favours.lua",
       "\t\tanswer = plain(answer)\n",
       "",
       "thank: a secret answer is read unguarded",
       expect="thank: a secret answer is read safely", script=S)
mutate("Favours.lua",
       "\t\tif not ok and not whispered then\n",
       "\t\tif (not ok and not whispered) or plain(answer) == true then\n"
       "\t\t\tif ok then return Skip(name, now, L[\"the game said it was restricted\"]) end\n",
       "thank: a restricted answer does not hold the limits",
       expect="a restricted answer did not hold the gap", script=S)
mutate("Commands.lua",
       "\t\t\tthanks.thanked.name, math.floor(now - thanks.thanked.at), thanks.thanked.answer))\n",
       "\t\t\tthanks.thanked.name, math.floor(now - thanks.thanked.at), \"?\"))\n",
       "thank: debug does not show the game's answer",
       expect="/manners debug does not show what the game answered", script=S)
mutate("Favours.lua",
       "\t\tns.thankLog.skipped = { name = name, at = now, why = why }\n",
       "\t\tns.thankLog.skipped = { name = name, at = now }\n",
       "thank: a skip is written down without why",
       expect="the skip was not written down with its reason", script=S)

# ------------------------------------------------ when not
mutate("Favours.lua",
       "\t\tif InCombatLockdown() then return L[\"in a fight\"] end\n",
       "",
       "thank: thanked in a fight",
       expect="an emote was made in a fight", script=S)
mutate("Favours.lua",
       "\t\tif inside ~= false then return L[\"in an instance\"] end\n",
       "",
       "thank: thanked in an instance",
       expect="thank: not in an instance (a dungeon)", script=S)
mutate("Favours.lua",
       "\t\tif inside ~= false then return L[\"in an instance\"] end\n",
       "\t\tif inside == true then return L[\"in an instance\"] end\n",
       "thank: a client that will not say is taken for outdoors",
       expect="thank: not in an instance (no IsInInstance)", script=S)
mutate("Favours.lua",
       "\t\tif Answer(encounter and encounter.IsEncounterInProgress) == true\n\t\t\tor ",
       "\t\tif ",
       "thank: an encounter is not asked about",
       expect="thank: not while chat is held back (an encounter)", script=S)
mutate("Favours.lua",
       "\n\t\t\tor Answer(_G.IsEncounterInProgress) == true then\n",
       " then\n",
       "thank: the old encounter call is not asked",
       expect="thank: not while chat is held back (an encounter, old API)", script=S)
mutate("Favours.lua",
       "\t\t\tand Answer(chat.InChatMessagingLockdown) ~= false then\n",
       "\t\t\tand false then\n",
       "thank: the messaging lockdown is not asked",
       expect="thank: not while chat is held back (messaging lockdown)", script=S)
mutate("Favours.lua",
       "\t\t\tand Answer(chat.InChatMessagingLockdown) ~= false then\n",
       "\t\t\tand Answer(chat.InChatMessagingLockdown) == true then\n",
       "thank: an unreadable lockdown is taken for none",
       expect="thank: not while chat is held back (lockdown unreadable)", script=S)
mutate("Favours.lua",
       "\t\tif chat and chat.InChatMessagingLockdown\n\t\t\tand Answer",
       "\t\tif chat\n\t\t\tand Answer",
       "thank: a chat API without the lockdown holds every emote",
       expect="thank: not while chat is held back (a chat API without the lockdown)", script=S)
mutate("Favours.lua",
       "\t\t\tand Answer(actions.GetAddOnRestrictionState, kind) ~= idle then\n",
       "\t\t\tand false then\n",
       "thank: the chat restriction is not asked",
       expect="thank: not while chat is held back (chat restriction active)", script=S)
mutate("Favours.lua",
       "\t\t\tand Answer(actions.GetAddOnRestrictionState, kind) ~= idle then\n",
       "\t\t\tand Answer(actions.GetAddOnRestrictionState, kind) == 1 then\n",
       "thank: only Active counts as restricted",
       expect="thank: not while chat is held back (chat restriction activating)", script=S)
mutate("Favours.lua",
       "\t\tif kind ~= nil and idle ~= nil and actions and actions.GetAddOnRestrictionState\n",
       "\t\tif idle ~= nil and actions and actions.GetAddOnRestrictionState\n",
       "thank: another restriction is taken for chat's",
       expect="thank: not while chat is held back (no Chat restriction kind)", script=S)
mutate("Favours.lua",
       "\t\tif kind ~= nil and idle ~= nil and actions and actions.GetAddOnRestrictionState\n",
       "\t\tif kind ~= nil and idle ~= nil and actions\n",
       "thank: no way to ask the restriction holds every emote",
       expect="thank: not while chat is held back (no restriction state call)", script=S)

# ------------------------------------------------ the token
mutate("Favours.lua",
       "\t\tif Answer(UnitExists, unit) ~= true then return false end\n",
       "",
       "thank: a token that may not exist",
       expect="thank: only at a token that still holds them (existence a secret)", script=S)
mutate("Favours.lua",
       "\t\tif Answer(ns.UnitFullName, unit) ~= seen.name then return false end\n",
       "",
       "thank: a token handed to somebody else",
       expect="thank: only at a token that still holds them (handed to somebody else)", script=S)
mutate("Favours.lua",
       "\t\tif seen.guid ~= nil and Answer(UnitGUID, unit) ~= seen.guid then return false end\n",
       "",
       "thank: a token holding somebody by the same name",
       expect="thank: only at a token that still holds them (somebody else by the same name)",
       script=S)

# ------------------------------------------------ throttles
mutate("Favours.lua",
       "\t\tif last and now - last < (seen.inGroup and PER_MEMBER or PER_PERSON) then\n",
       "\t\tif false then\n",
       "thank: no per-person limit",
       expect="the same person was thanked twice in a minute", script=S)
mutate("Favours.lua",
       "\tlocal PER_PERSON = 300\n",
       "\tlocal PER_PERSON = 30\n",
       "thank: the per-person limit is thirty seconds",
       expect="the same person was thanked twice in a minute", script=S)
mutate("Favours.lua",
       "\tlocal PER_PERSON = 300\n",
       "\tlocal PER_PERSON = 3000\n",
       "thank: the per-person limit never ends",
       expect="the same person was not thanked again after five minutes", script=S)
mutate("Favours.lua",
       "\t\tthankedAt[name] = now\n",
       "",
       "thank: the person thanked is not remembered",
       expect="the same person was thanked twice in a minute", script=S)
mutate("Favours.lua",
       "\t\t\tif now - at >= PER_MEMBER then thankedAt[who] = nil end\n",
       "\t\t\tif now - at >= 0 then thankedAt[who] = nil end\n",
       "thank: the sweep forgets everybody",
       expect="the same person was thanked twice in a minute", script=S)
mutate("Favours.lua",
       "\t\tif lastAt and now - lastAt < GAP then\n",
       "\t\tif false then\n",
       "thank: no gap between emotes",
       expect="two people were thanked three seconds apart", script=S)
mutate("Favours.lua",
       "\t\tlastAt = now\n",
       "",
       "thank: the last emote is not remembered",
       expect="two people were thanked three seconds apart", script=S)
mutate("Favours.lua",
       "\tlocal GAP = 10\n",
       "\tlocal GAP = 60\n",
       "thank: the gap is a minute",
       expect="a favour eleven seconds after the last thank was not thanked", script=S)
mutate("Favours.lua",
       "\t\t\tif target then ok, answer = pcall(call, token, target) end\n",
       "\t\t\tlastAt = now\n"
       "\t\t\tthankedAt[name] = now\n"
       "\t\t\tif target then ok, answer = pcall(call, token, target) end\n",
       "thank: an emote that never went holds the next back",
       expect="an emote that never went held the next one back", script=S)

# ------------------------------------------------ /manners debug
mutate("Commands.lua",
       "\tself:Print(\"  \" .. (db.prompt.thankEmote and L[\"thank with an emote: |cff00ff00on|r\"]\n",
       "\tself:Print(\"  \" .. (true and L[\"thank with an emote: |cff00ff00on|r\"]\n",
       "thank: debug always says on",
       expect="/manners debug does not say the emote is off", script=S)
mutate("Commands.lua",
       "\t\t\tthanks.thanked.name, math.floor(now - thanks.thanked.at), thanks.thanked.answer))\n",
       "\t\t\tthanks.thanked.name, math.floor(thanks.thanked.at), thanks.thanked.answer))\n",
       "thank: debug gives the wrong age",
       expect="/manners debug does not name the last thank", script=S)
mutate("Commands.lua",
       "\t\t\tthanks.skipped.name, math.floor(now - thanks.skipped.at), thanks.skipped.why))\n",
       "\t\t\tthanks.skipped.name, math.floor(now - thanks.skipped.at), \"?\"))\n",
       "thank: debug does not say why",
       expect="/manners debug does not name the last skip", script=S)

# --- the emote the player chose (1.11.3) ---
mutate("Favours.lua",
       "\t\t\tif target then ok, answer = pcall(call, token, target) end\n",
       "\t\t\tif target then ok, answer = pcall(call, \"THANK\", target) end\n",
       "thank: the chosen emote never used",
       expect="thank: the emote is the one the player chose", script=S)
mutate("Favours.lua",
       "\t\tlocal first = prompt and ns.THANK_EMOTE_SET[prompt.thankEmoteToken] and prompt.thankEmoteToken or \"THANK\"\n",
       "\t\tlocal first = prompt and prompt.thankEmoteToken or \"THANK\"\n",
       "thank: any token is made",
       expect="thank: an emote the list does not hold is the thanks", script=S)
mutate("Core.lua",
       "\toneOf(p, \"thankEmoteToken\", ns.THANK_EMOTE_SET, \"THANK\")\n",
       "",
       "thank: the emote never repaired",
       expect="thank: an emote the list does not hold is the thanks", script=S)
mutate("Core.lua",
       "\t\t\tthankEmoteToken = \"THANK\",\n",
       "\t\t\tthankEmoteToken = \"CHEER\",\n",
       "thank: another emote by default",
       expect="thank: What I say offers the emotes and writes the choice", script=S)
mutate("Options/Say.lua",
       "\t\t\t\tset = function(_, v) P().thankEmoteToken = v end,\n",
       "\t\t\t\tset = function(_, v) end,\n",
       "thank: the emote choice writes nothing",
       expect="thank: What I say offers the emotes and writes the choice", script=S)
mutate("Options/Say.lua",
       "\t\t\t\tdisabled = function() return not P().thankEmote end,\n\t\t\t\tget = function() return P().thankEmoteToken end,\n",
       "\t\t\t\tget = function() return P().thankEmoteToken end,\n",
       "thank: the emote choice live with the switch off",
       expect="thank: What I say offers the emotes and writes the choice", script=S)
mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"click.thankEmoteToken\", indent = true },\n",
       "",
       "thank: the emote choice not placed",
       expect="thankEmoteToken", script=S)

# --- a shout is never thanked (1.11.9) ---
mutate("Favours.lua",
       "\t\tif buff and buff.selfCast and buff.partyOnly then return end\n",
       "",
       "thank: a Battle Shout is thanked",
       expect="thank: a warrior's Battle Shout is never thanked", script=S)
mutate("Favours.lua",
       "\t\tif buff and buff.selfCast and buff.partyOnly then return end\n",
       "\t\tif buff then return end\n",
       "thank: no class buff is ever thanked",
       expect="thank: a warrior's Battle Shout is never thanked", script=S)

# ------------------------------------------------ the echo (GitHub issue 112)
mutate("Favours.lua",
       "\t\tns.WatchThankEcho(name, token)\n",
       "",
       "thank: the echo of a thank is not watched",
       expect="two echoes of your own, one stranger's", script=S)
mutate("Favours.lua",
       "\t\tns.WatchThankEcho(name, token)\n",
       "\t\tns.WatchThankEcho(name, \"THANK\")\n",
       "thank: the trail forgets the chosen emote",
       expect="the trail did not identify the emote tried", script=S)
mutate("Favours.lua",
       "\t\tif type(me) ~= \"string\" or not mine then return end\n",
       "\t\tif false then return end\n",
       "thank: a stranger's emote is counted as an echo of yours",
       expect="two echoes of your own, one stranger's", script=S)
mutate("Favours.lua",
       "\t\tmine.echoes = mine.echoes + 1\n",
       "",
       "thank: echoes are not counted",
       expect="two echoes of your own, one stranger's", script=S)

# Issue 112: a thank you sent yourself a moment ago.
mutate("Favours.lua",
       "\t\tif ns.ThankedOutside(name, now) then return L[\"you sent them an emote yourself a moment ago\"] end\n",
       "",
       "thank: thanked again right after your own thank",
       expect="thank: somebody you thanked yourself a moment ago is not thanked again", script=S)

mutate("Favours.lua",
       "\t\t\tif now - one.at < HEARD_SECONDS and Names(one.text, name) then return true end\n",
       "\t\t\tif Names(one.text, name) then return true end\n",
       "thank: your own emote counts for ever",
       expect="thank: somebody you thanked yourself a moment ago is not thanked again", script=S)

mutate("Favours.lua",
       "\t\t\t\tif mine.named >= 2 and not warned then\n",
       "\t\t\t\tif false then\n",
       "thank: a double thank never said",
       expect="thank: a second thank right after Manners' own is said once a session", script=S)

mutate("Favours.lua",
       "\t\t\t\t\twarned = true\n",
       "",
       "thank: a double thank said every time",
       expect="thank: a second thank right after Manners' own is said once a session", script=S)
