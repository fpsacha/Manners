-- The sweep of 26 December 2026: what three players' reports of a missing
-- prompt led to, and what a reading of the options found.
--
-- Every scenario name starts with "sweep42:".

local dir, H = ...
local fail = H.fail

do
	local scenario = "sweep42: a plate that stood through a loading screen is still known"
	local saved, plates = rawget(_G, "UnitExists"), rawget(_G, "C_NamePlate")
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		rawset(_G, "UnitExists", function(u) return u == "player" or u == "nameplate3" or u == "nameplate9" end)
		-- nameplate9 answers as a unit and holds no plate: not one of them.
		rawset(_G, "C_NamePlate", setmetatable({ GetNamePlateForUnit = function(u)
			if u == "nameplate3" then return {} end
		end }, { __index = plates }))
		ns.nameplateUnits.nameplate7 = true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, true)
		if ns.nameplateUnits.nameplate3 ~= true then fail(scenario, "nameplate3 stands and is not on the list") end
		if ns.nameplateUnits.nameplate7 then fail(scenario, "a plate that is gone was kept") end
		if ns.nameplateUnits.nameplate4 or ns.nameplateUnits.nameplate9 then fail(scenario, "a plate nobody holds was listed") end
	end)
	rawset(_G, "UnitExists", saved)
	rawset(_G, "C_NamePlate", plates)
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- /manners debug target: the line that says which rule stands in a target's way.
do
	local NAMES = { "UnitName", "UnitIsUnit", "UnitInParty", "UnitInRaid", "UnitIsPVP", "UnitIsPVPFreeForAll",
		"IsResting", "UnitExists" }
	local function held(scenario, set, body)
		local saved = {}
		for _, name in ipairs(NAMES) do saved[name] = rawget(_G, name) end
		local ok, err = pcall(function()
			local ns = H.load(scenario)
			if not ns then return end
			H.freshPrompt(ns, scenario)
			local w = { pvp = false, resting = false, party = false, ns = ns }
			rawset(_G, "UnitExists", function(u) return u == "player" or u == "target" end)
			rawset(_G, "UnitName", function(u) if u == "target" then return "Anna" end return "Mort" end)
			rawset(_G, "UnitIsUnit", function(a, b) return a == b end)
			rawset(_G, "UnitInParty", function(u) return u == "target" and w.party or nil end)
			rawset(_G, "UnitInRaid", function() return nil end)
			rawset(_G, "UnitIsPVP", function(u) return u == "target" and w.pvp end)
			rawset(_G, "UnitIsPVPFreeForAll", function() return false end)
			rawset(_G, "IsResting", function() return w.resting end)
			local db = ns.db.profile
			db.sources.strangers, db.sources.group = true, true
			db.filters.skipPvP, db.filters.quietInTowns, db.filters.passersPicked = false, false, false
			local near = ns.NearEnough
			set(db, w)
			Mock.printed = {}
			ns.SayHeldBack("target")
			local text = table.concat(Mock.printed, "\n")
			ns.NearEnough = near
			ns.owed["Anna"] = nil
			body(text)
		end)
		for _, name in ipairs(NAMES) do rawset(_G, name, saved[name]) end
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	local scenario = "sweep42: debug names passers-by switched off as what holds a target back"
	held(scenario, function(db) db.sources.strangers = false end, function(text)
		if not text:find("passers-by are not offered, a target included", 1, true) then
			fail(scenario, "not said: " .. text)
		end
	end)

	local flagged = "sweep42: debug names the PvP rule only for somebody flagged"
	held(flagged, function(db, w) db.filters.skipPvP, w.pvp = true, true end, function(text)
		if not text:find("flagged for PvP", 1, true) then fail(flagged, "not said: " .. text) end
	end)
	held(flagged, function(db) db.filters.skipPvP = true end, function(text)
		if text:find("flagged for PvP", 1, true) then fail(flagged, "said of somebody unflagged: " .. text) end
	end)

	local town = "sweep42: debug says a target is exempt from the city rule unless it is held too"
	held(town, function(db, w) db.filters.quietInTowns, db.filters.quietTargets, w.resting = true, false, true end,
		function(text)
			if text:find("nothing offered in cities and inns", 1, true) then fail(town, "a target was called held: " .. text) end
		end)
	held(town, function(db, w) db.filters.quietInTowns, db.filters.quietTargets, w.resting = true, true, true end,
		function(text)
			if not text:find("nothing offered in cities and inns", 1, true) then fail(town, "not said: " .. text) end
		end)

	local owedCase = "sweep42: debug does not blame the passers-by switch for somebody owed a favour"
	held(owedCase, function(db, w)
		db.sources.strangers, db.sources.owed = false, true
		w.ns.owed["Anna"] = { expires = GetTime() + 200, at = GetTime(), class = "MAGE", said = true }
	end, function(text)
		if text:find("passers-by are not offered", 1, true) then fail(owedCase, "said of a favour: " .. text) end
		if not text:find("a favour is owed them", 1, true) then fail(owedCase, "the favour is not named: " .. text) end
	end)

	local far = "sweep42: debug never calls a target too far for a passer-by"
	held(far, function(db, w) w.ns.NearEnough = function() return false end end, function(text)
		if text:find("too far for a passer-by", 1, true) then fail(far, "said of a target: " .. text) end
	end)

	local grouped = "sweep42: debug does not call a group member a passer-by"
	held(grouped, function(db, w) db.sources.strangers, w.party = false, true end, function(text)
		if text:find("passers-by are not offered", 1, true) then fail(grouped, "said of the group: " .. text) end
		if not text:find("held back by: ", 1, true) then fail(grouped, "no verdict line: " .. text) end
	end)
end
