-- A warlock who can return a buff, including when only a message names the caster.
local _, H = ...

local function check(label, body)
	local scenario = "thank159: " .. label
	local emote, chat, send, place, party = DoEmote, C_ChatInfo, SendChatMessage, IsInInstance, UnitInParty
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class, Mock.unitClass, Mock.knownSpells = "WARLOCK", "WARRIOR", { [5697] = true }
	local names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bo", "Brisk" } }
	Mock.nameplates = { "nameplate1", "nameplate2" }
	local restore = H.strangers(names)
	local log = { emotes = {}, whispers = {}, team = {} }
	rawset(_G, "C_ChatInfo", nil)
	rawset(_G, "IsInInstance", function() return log.battle == true, log.battle and "pvp" or "none" end)
	rawset(_G, "UnitInParty", function(unit) return log.team[unit] or false end)
	rawset(_G, "DoEmote", function(token, to)
		log.emotes[#log.emotes + 1] = to or "unseen"
	end)
	rawset(_G, "SendChatMessage", function(_, channel, _, who)
		if channel == "WHISPER" then log.whispers[#log.whispers + 1] = who end
	end)
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.owed, db.sources.strangers, db.sources.group = true, false, false
		db.prompt.thankEmote, db.prompt.thankUnseen, db.prompt.thankWhisper = true, true, true
		db.prompt.thankDelay, db.prompt.thankAsk = false, false
		assert(ns.IsBuffKnown(ns.FindBuff("WARLOCK", "breath")), "Unending Breath not known")
		H.primeAuras(ns)
		local seq = 8800
		local function give(unit)
			seq = seq + 1
			H.favourFrom(ns, unit, 10938, seq)
		end
		body(ns, db, names, log, give, function(reason) H.fail(scenario, reason) end)
		for _, e in ipairs(ns.errors) do H.fail(scenario, tostring(e.where) .. ": " .. tostring(e.err)) end
	end)
	restore()
	rawset(_G, "DoEmote", emote)
	rawset(_G, "C_ChatInfo", chat)
	rawset(_G, "SendChatMessage", send)
	rawset(_G, "IsInInstance", place)
	rawset(_G, "UnitInParty", party)
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

check("a debt from before returns were switched off cannot silence whispers", function(ns, db, _, log, give, fail)
	db.prompt.thankEmote = false
	give("nameplate1")
	assert(ns.owed["Anna Aim"] and #log.whispers == 0, "a returnable favour should not be whispered")
	Mock.advance(12)
	db.sources.owed = false
	give("nameplate1")
	if #log.whispers ~= 1 or log.whispers[1] ~= "Anna Aim" then fail("the old debt suppressed the thank-you") end
end)

local function claim(ns, who)
	ns.addon:CHAT_MSG_ADDON(nil, "Manners", "B1:10938", "WHISPER", who or "Zoe Zest")
end

for _, timing in ipairs({ "before the aura", "during the delay", "with a target" }) do
	check("a caster named out of sight " .. timing .. " still gets one emote", function(ns, db, names, log, give, fail)
		if timing == "before the aura" then claim(ns) end
		if timing == "during the delay" then db.prompt.thankDelay = true end
		if timing == "with a target" then names.target = { "Tam", "Tree" } end
		give(nil)
		if timing ~= "before the aura" then
			Mock.advance(0.2)
			claim(ns)
		end
		assert(ns.owed["Zoe Zest"], "the caster's message never arrived")
		Mock.runTimers(4)
		if names.target then
			assert(#log.emotes == 0, "the emote went to the target")
			names.target = nil
			ns.addon:PLAYER_TARGET_CHANGED()
			Mock.runTimers(2)
		end
		if #log.emotes ~= 1 or log.emotes[1] ~= "unseen" or #log.whispers ~= 0 then
			fail(#log.emotes .. " emotes and " .. #log.whispers .. " whispers")
		end
	end)
end

check("a message cannot shorten the wait for a clear target", function(ns, db, names, log, give, fail)
	names.target = { "Tam", "Tree" }
	give(nil)
	names.target = nil
	ns.addon:PLAYER_TARGET_CHANGED()
	Mock.advance(0.1)
	claim(ns)
	if #log.emotes > 0 then fail("the message interrupted the half-second wait") end
	names.target = { "Tam", "Tree" }
	Mock.runTimers(3)
	if #log.emotes > 0 then fail("the target was replaced") end
	names.target = nil
	ns.addon:PLAYER_TARGET_CHANGED()
	Mock.runTimers(1)
	if #log.emotes ~= 1 then fail("the real clear did not thank once") end
end)

check("a message cannot extend the deadline for clearing a target", function(ns, db, names, log, give, fail)
	names.target = { "Tam", "Tree" }
	give(nil)
	Mock.advance(0.8)
	claim(ns)
	Mock.runTimers(29)
	names.target = nil
	ns.addon:PLAYER_TARGET_CHANGED()
	Mock.runTimers(0.55)
	if #log.emotes ~= 0 then fail("the message restarted the 30 seconds") end
end)

check("a visible giver still receives a directed thank", function(ns, db, names, log, give, fail)
	db.prompt.thankDelay = true
	give(nil)
	Mock.advance(0.2)
	claim(ns, "Anna Aim")
	Mock.runTimers(6)
	if #log.emotes ~= 1 or log.emotes[1] ~= "nameplate1" or #log.whispers ~= 0 then
		fail("the real nameplate was ignored or thanked twice")
	end
end)

check("a whisper by name counts as the only thank", function(ns, db, names, log, give, fail)
	db.sources.owed, db.prompt.thankAsk = false, true
	claim(ns)
	give(nil)
	local n = 0
	for _, e in ipairs(ns.BuildQueue()) do
		if e.thank then
			n = n + 1
			ns.ThankPress.Pressed({ current = e, isRow = true })
		end
	end
	if n ~= 1 or #log.whispers ~= 1 or log.whispers[1] ~= "Zoe Zest" or #log.emotes ~= 0 then
		fail(n .. " cards, " .. #log.whispers .. " whispers, " .. #log.emotes .. " emotes")
	end
end)

check("a pending emote gives way to a whisper by name", function(ns, db, names, log, give, fail)
	db.sources.owed, db.prompt.thankDelay = false, true
	give(nil)
	Mock.advance(0.2)
	claim(ns)
	Mock.runTimers(10)
	if #log.whispers ~= 1 or log.whispers[1] ~= "Zoe Zest" or #log.emotes ~= 0 then
		fail(#log.whispers .. " whispers, " .. #log.emotes .. " emotes")
	end
end)

check("a caster message alone does not enable an unseen emote", function(ns, db, names, log, give, fail)
	db.prompt.thankUnseen = false
	claim(ns)
	give(nil)
	Mock.runTimers(5)
	if #log.emotes ~= 0 or #log.whispers ~= 0 then fail("the unseen switch was ignored") end
end)

check("a former teammate cannot block the next thank or keep a card", function(ns, db, _, log, give, fail)
	db.sources.owed, db.battle.thank, db.prompt.thankAsk = false, true, true
	db.prompt.thankWhisper = false
	log.battle, log.team.nameplate1, log.team.nameplate2 = true, true, true
	Mock.advance(3)
	give("nameplate1")
	give("nameplate2")
	local function offered()
		local list = {}
		for _, e in ipairs(ns.BuildQueue()) do
			if e.thank then list[#list + 1] = e.name end
		end
		return table.concat(list, " ")
	end
	assert(offered() == "Anna Aim Bo Brisk", "two thanks expected, got " .. offered())
	log.team.nameplate1 = false
	if offered() ~= "Bo Brisk" then fail("losing the first player blocked the second") end
	log.team.nameplate1, log.team.nameplate2 = true, false
	if offered() ~= "Anna Aim" then fail("a former teammate stayed on the queue") end
end)
