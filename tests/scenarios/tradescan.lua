local dir, H = ...
local fail, P = H.fail, "tradescan: "

-- The same name may be visible in two realms. A chat sender can be named
-- even when the client withholds their GUID.
local function scene(scenario, client, body, stone)
	Mock.reset()
	Mock.setFlavour(client)
	Mock.crossRealm = true
	Mock.class = stone and "WARLOCK" or "MAGE"
	local names = { nameplate1 = { "Anna", "Aim" } }
	local restore = H.strangers(names)
	local trade, items = {}, { 8079, 22895 }
	local spells = { [1459] = "Arcane Intellect", [10140] = "Conjure Water", [28612] = "Conjure Food" }
	if stone then
		items = { 9421 }
		spells = { [687] = "Demon Skin", [11730] = "Create Healthstone (Major)" }
	end
	local function known(id) return spells[id] ~= nil end
	local function count(id) return (id == items[1] or id == items[2]) and 20 or 0 end
	local cursor
	local guid = UnitGUID
	local replace = {
		-- The same targeted player keeps their GUID on the far side of the trade.
		UnitGUID = function(unit)
			if unit == "NPC" and names.target and names.NPC == names.target then return guid("target") end
			return guid(unit)
		end,
		IsPlayerSpell = known, IsSpellKnown = known,
		C_Spell = setmetatable({ GetSpellName = function(id) return spells[id] end }, { __index = C_Spell }),
		C_Item = setmetatable({ GetItemCount = count }, { __index = C_Item }), GetItemCount = count,
		C_Container = {
			GetContainerNumSlots = function(bag) return bag == 0 and #items or 0 end,
			GetContainerItemID = function(_, slot) return items[slot] end,
			PickupContainerItem = function(_, slot) cursor = items[slot] end,
		},
		UnitLevel = function() return 60 end,
		CheckInteractDistance = function() return true end,
		GetCursorInfo = function() if cursor then return "item", cursor end end,
		CursorHasItem = function() return cursor ~= nil end,
		ClearCursor = function() cursor = nil end,
		ClickTradeButton = function(index) trade[index], cursor = cursor, nil end,
		GetTradePlayerItemLink = function(index) return trade[index] and "link" or nil end,
		MAX_TRADABLE_ITEMS = 6,
	}
	local saved = {}
	for key, value in pairs(replace) do saved[key] = _G[key]; _G[key] = value end
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.strangers, sources.group, sources.self = false, false, false
		sources.asked, sources.courtesyRefresh = true, true
		if stone then sources.courtesyHealthstones = true end
		local who = ns.UnitFullName("nameplate1")
		local function ask(text, name)
			ns.NoteRequest("WHISPER", text, name or who)
		end
		local function offer()
			for _, e in ipairs(ns.BuildQueue()) do
				if e.courtesy and e.courtesy.stage == "trade" then return e end
			end
		end
		ask(stone and "healthstone pls" or "water pls")
		local e = offer()
		if not e then fail(scenario, "no initial trade for " .. who) return end
		names.NPC = names.nameplate1
		body(ns, names, trade, e, ask, offer)
	end)
	for key in pairs(replace) do _G[key] = saved[key] end
	restore()
	Mock.reset()
	if not ok then fail(scenario, tostring(err)) end
end

do
	local scenario = P .. "only the realm or surname that asked receives the offer"
	for _, client in ipairs({ "vanilla", "camelot" }) do
		scene(scenario, client, function(ns, names, trade, e, ask, offer)
			names.nameplate1 = { "Anna", "Other" }
			if offer() then fail(scenario, client .. " offered the wrong Anna a trade") end
			names.nameplate1 = names.NPC
			e = offer()
			if not e then fail(scenario, "lost the real asker") return end
			ns.Courtesy.Pressed(e, {}, GetTime())
			names.NPC = { "Anna", "Other" }
			Mock.frameEvent("TRADE_SHOW")
			if trade[1] then fail(scenario, client .. " gave water to the wrong Anna") end
			names.NPC = names.nameplate1
			Mock.frameEvent("TRADE_SHOW")
			if trade[1] ~= 8079 then fail(scenario, "the right Anna received no water") end
		end)
	end
end

do
	local scenario = P .. "a cancelled trade returns the request alongside another realm's namesake"
	scene(scenario, "vanilla", function(ns, names, trade, e, ask)
		Mock.frameEvent("TRADE_SHOW")
		if trade[1] ~= 8079 then fail(scenario, "water missing") return end
		ask("food pls", "Anna-Other")
		Mock.frameEvent("TRADE_CLOSED")
		Mock.runTimers(2)
		if #ns.standingRequests ~= 2 then fail(scenario, "a namesake erased the cancelled request") end
	end)
end

do
	local scenario = P .. "food requested while a water trade opens supersedes the old request"
	scene(scenario, "camelot", function(ns, names, trade, e, ask, offer)
		ns.Courtesy.Pressed(e, {}, GetTime())
		ask("food pls")
		if not offer() then fail(scenario, "no replacement offer") return end
		Mock.frameEvent("TRADE_SHOW")
		if trade[1] ~= 22895 or trade[2] then fail(scenario, "the window did not contain food alone") end
		if #ns.standingRequests ~= 0 then fail(scenario, "the replacement was never answered") end
	end)
end

do
	local scenario = P .. "a delayed trade cannot pick up a stack after snoozing"
	scene(scenario, "camelot", function(ns, names, trade, e)
		ns.Courtesy.Pressed(e, {}, GetTime())
		ns.addon:HandleSlash("snooze 5")
		Mock.frameEvent("TRADE_SHOW")
		if trade[1] or #ns.standingRequests ~= 1 then fail(scenario, "water was traded during snooze") end
	end)
end

do
	local scenario = P .. "a healthstone stays in the bag when switched off after the press"
	scene(scenario, "camelot", function(ns, names, trade, e)
		ns.Courtesy.Pressed(e, {}, GetTime())
		ns.db.profile.sources.courtesyHealthstones = false
		ns.Courtesy.OnEvent(nil, "TRADE_SHOW")
		if trade[1] or #ns.standingRequests ~= 1 then fail(scenario, "the disabled stone went in") end
	end, true)
end

do
	local scenario = P .. "a target offer cancelled while waiting is not a chat request"
	for _, keep in ipairs({ true, false }) do
		scene(scenario, "camelot", function(ns, names, trade, e, ask, offer)
			wipe(ns.standingRequests)
			local sources = ns.db.profile.sources
			names.target = names.nameplate1
			sources.courtesyTarget = true
			Mock.advance(1)
			e = offer()
			if not e or not e.courtesy.request.targeted then fail(scenario, "no target offer") return end
			ns.Courtesy.Pressed(e, {}, GetTime())
			sources.courtesyTarget = keep
			Mock.frameEvent("TRADE_SHOW")
			if keep and not trade[1] then fail(scenario, "the valid target trade did not fill") end
			if not keep and trade[1] then fail(scenario, "a chat service supplied the cancelled target trade") end
		end)
	end
end

do
	local scenario = P .. "a newly skipped or ignored player cannot receive a delayed trade"
	for _, reason in ipairs({ "skip", "never", "ignored", "muted", "other" }) do
		for _, pressed in ipairs({ true, false }) do
			local friends = rawget(_G, "C_FriendList")
			scene(scenario, "camelot", function(ns, names, trade, e)
				if pressed then ns.Courtesy.Pressed(e, {}, GetTime()) end
				if reason == "skip" then
					ns.BlockPerson(e.name, 30)
				elseif reason == "never" then
					ns.NeverOffer(e.name)
				elseif reason == "ignored" then
					rawset(_G, "C_FriendList", { IsIgnored = function(unit) return unit == "NPC" end })
				elseif reason == "muted" then
					ns.MuteListed = function(name) return name == e.name end
				else
					ns.BlockPerson("Anna Else", 30)
				end
				Mock.frameEvent("TRADE_SHOW")
				local expect = reason == "other"
				if (trade[1] == 8079) ~= expect or #ns.standingRequests ~= (expect and 0 or 1) then
					fail(scenario, reason .. " failed with press=" .. tostring(pressed))
				end
			end)
			rawset(_G, "C_FriendList", friends)
		end
	end
end

do
	local scenario = P .. "a full window leaves water standing for the next trade"
	scene(scenario, "camelot", function(ns, names, trade, e)
		for i = 1, 6 do trade[i] = 4306 end
		ns.Courtesy.Pressed(e, {}, GetTime())
		Mock.frameEvent("TRADE_SHOW")
		if #ns.standingRequests ~= 1 then fail(scenario, "no water went in but the request was lost") end
		trade[2] = nil
		Mock.frameEvent("TRADE_SHOW")
		if trade[2] ~= 8079 or #ns.standingRequests ~= 0 then fail(scenario, "no water on the second try") end
	end)
end
