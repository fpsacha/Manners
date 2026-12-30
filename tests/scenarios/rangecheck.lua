-- A cursor leaving a player must not leave their old offer above a new
-- filter. A map whose parent is unreadable can recover in the same place.
local _, H = ...
local name = "Anna Aim"

local function check(title, body)
	local scenario = "rangecheck: " .. title
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class, Mock.unitClass = "MAGE", "MAGE"
	Mock.knownSpells = { [1459] = true, [1460] = true }
	local names = { mouseover = { "Anna", "Aim" } }
	local restore = H.strangers(names)
	local maps, rest, guild, level = C_Map, IsResting, GetGuildInfo, UnitLevel
	local world = { level = 30 }
	local ok, err = pcall(function()
		UnitLevel = function(unit) return unit == "player" and 60 or world.level end
		GetGuildInfo = function(unit)
			if unit == nil then world.missingUnit = true end
			if unit == "mouseover" and names.mouseover then return "Knights" end
		end
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		ns.Prompt:ExitTest()
		local db = ns.db.profile
		db.sources.strangers, db.filters.proximity = true, "cast"
		local function offer()
			Mock.advance(0.2)
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.name == name then return entry end
			end
		end
		body(ns, db, names, offer, world)
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, tostring(e.err)) end
	end)
	restore()
	C_Map, IsResting, GetGuildInfo, UnitLevel = maps, rest, guild, level
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

local function leave(names, offer)
	local entry = offer()
	assert(entry and entry.unit == "mouseover", "no offer under the cursor")
	names.mouseover = nil
	local memory = offer()
	assert(memory and memory.remembered, "the cursor left nobody in memory")
	return entry
end

check("only my target drops the passer-by the cursor just left", function(ns, db, names, offer, world)
	leave(names, offer)
	assert(not world.missingUnit, "a cache miss asked for the guild of nobody")
	db.filters.passersPicked = true
	assert(not offer(), "a passer-by with no token survived the switch")
	names.target = { "Anna", "Aim" }
	assert(offer(), "the same player targeted was skipped")
end)

check("the minimum level applies to a remembered level", function(ns, db, names, offer)
	leave(names, offer)
	db.filters.minLevel = 30
	assert(offer(), "the minimum itself was skipped")
	db.filters.minLevel = 31
	assert(not offer(), "the known level was ignored")
end)

check("a favour remembered at a known level obeys the minimum", function(ns, db, names, offer)
	H.owe(ns, name)
	ns.owed[name].level = 30
	names.mouseover = nil
	db.filters.minLevel = 30
	assert(offer(), "the minimum itself was skipped")
	db.filters.minLevel = 31
	assert(not offer(), "the known level was ignored")
	local _, rejected = ns.BuildQueue()
	assert(rejected[name] == true, "the old offer can stay under the cursor")
	assert(ns.owed[name], "the favour was written off")
	ns.owed[name].level = nil
	assert(offer(), "someone known only by name was held back")
end)

for _, level in ipairs({ 10, 30 }) do
	check("a remembered class uses the rank they can give themselves", function(ns, db, names, offer, world)
		world.level = level
		leave(names, offer)
		db.filters.skipSameClass = true
		if level == 10 then assert(offer(), "a lower-level mage lost the better rank")
		else assert(not offer(), "the mage who knows the rank is still offered") end
	end)
end

check("a guild read for filtering still counts with its label hidden", function(ns, db, names, offer)
	db.prompt.showGuild, db.filters.skipGuilds = false, "Raiders"
	leave(names, offer)
	assert(offer().guild == nil, "the hidden guild leaked onto the entry")
	db.filters.skipGuilds = "Raiders, Kni*"
	assert(not offer(), "the guild line controlled who was skipped")
end)

check("an unreadable parent map is retried in the same place", function(ns, db, names, offer)
	IsResting = function() return true end
	local parent, calls = nil, 0
	C_Map = {
		GetBestMapForUnit = function() return 99901 end,
		GetMapInfo = function()
			calls = calls + 1
			if parent then return { parentMapID = parent } end
		end,
	}
	db.filters.quietInTowns, db.filters.quietInTownsWhere = true, "cities"
	local lookup = C_Map.GetMapInfo
	C_Map.GetMapInfo = nil
	assert(not offer() and ns.PlaceHold() == "both", "the map service was unavailable")
	C_Map.GetMapInfo = lookup
	assert(not offer() and ns.PlaceHold() == "both", "an unreadable map was treated as an inn")
	parent = Mock.SECRET
	assert(not offer() and ns.PlaceHold() == "both", "a hidden parent was treated as an inn")
	parent = 1453
	assert(not offer() and ns.PlaceHold() == "cities", "the recovered capital was missed")
	db.filters.quietInTownsWhere = "inns"
	local before = calls
	assert(offer(), "an inn rule held back a capital")
	assert(calls == before, "the successful parent walk was repeated")
end)
