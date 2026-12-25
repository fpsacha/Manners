-- Which buff for which person (Core.lua, PickBuffFor), the states of audit 41:
-- a favour whose giver's token goes, "Skip players another paladin has blessed"
-- against what is no paladin's blessing and against a lower rank, "Give
-- passers-by the lowest rank" beside another paladin's blessing, a buff with no
-- timer, and a paladin's buff for one target at a time under "Always offer".
--
-- Every scenario checks the state next to it that works first, and says SKIPPED
-- when that one does not answer as it should.
--
-- Every scenario name starts with "hunt41-decide:".

local dir, H = ...
local fail, load = H.fail, H.load

-- Whose aura it is: ours, or another player's, as a unit token the client gives
-- for a caster it can name (AuraData.sourceUnit).
local OURS, THEIRS = "player", "nameplate9"

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitPowerMax", "UnitInParty", "UnitLevel",
	"C_UnitAuras", "C_TooltipInfo", "C_Spell" }

local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true }

-- One session on env.client as env.class at env.level, everybody else in
-- env.units (token -> { first, surname, class =, role = }), wearing
-- env.wears[token][spell id] = { src =, left =, dur = } (left 0 for no timer:
-- AuraData.expirationTime and duration are 0 then). env.keys: the buffs known.
local function session(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.client)
	Mock.class = env.class
	env.level = env.level or 60
	env.wears = {}
	local names, party = {}, 0
	Mock.roles = {}
	for token, unit in pairs(env.units) do
		names[token] = { unit[1], unit[2] }
		Mock.roles[token] = unit.role
		if token:find("^party") then party = party + 1 end
	end
	Mock.groupSize = party > 0 and party + 1 or 0
	local restoreUnits = H.strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local known = {}
	local function isKnown(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", isKnown)
	rawset(_G, "IsPlayerSpell", isKnown)
	rawset(_G, "UnitClass", function(unit)
		local who = env.units[unit]
		if who then return who.class, who.class end
		return saved.UnitClass(unit)
	end)
	rawset(_G, "UnitPowerMax", function(unit, power)
		local who = env.units[unit]
		if who then return NO_MANA[who.class] and 0 or 1000 end
		return saved.UnitPowerMax(unit, power)
	end)
	rawset(_G, "UnitLevel", function() return env.level end)
	rawset(_G, "UnitInParty", function(unit)
		if unit == "player" then return party > 0 end
		return type(unit) == "string" and unit:find("^party%d") ~= nil
	end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			local worn = env.wears[unit] and env.wears[unit][spellId]
			if not worn then
				-- You wear nothing either, whatever the mock would say of you.
				if env.units[unit] or unit == "player" then return nil end
				return base.GetUnitAuraBySpellID(unit, spellId)
			end
			local left = worn.left or 1500
			return { spellId = spellId, auraInstanceID = 77, sourceUnit = worn.src,
				expirationTime = left > 0 and Mock.now + left or 0,
				duration = left > 0 and (worn.dur or 1800) or 0 }
		end,
	}, { __index = base }))
	if env.globals then env.globals(saved) end

	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		for _, key in ipairs(env.keys) do
			local buff = ns.FindBuff(env.class, key)
			if not buff then fail(scenario, "SKIPPED -- no " .. key .. " for a " .. env.class) return end
			for _, id in ipairs(buff.ranks) do
				if (ns.RankLevel(id) or 1) <= env.level then known[id] = true end
			end
		end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.self = false
		db.sources.group = true
		db.sources.strangers = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.addon:Tick()
		body(ns, db)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	restoreUnits()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function filed(env, token)
	local unit = env.units[token]
	return Mock.surnames and (unit[1] .. " " .. unit[2]) or unit[1]
end

-- What a scan offers the person behind a token: the buff's key, or "nothing".
local function offered(ns, env, token)
	Mock.advance(4)
	for _, entry in ipairs((ns.BuildQueue())) do
		if entry.name == filed(env, token) then return entry.buff and entry.buff.key or "?", entry.reason end
	end
	return "nothing"
end

-- The best and the next best rank this character knows of a buff.
local function topRanks(ns, env, key)
	local at = {}
	for _, id in ipairs(ns.FindBuff(env.class, key).ranks) do
		local level = ns.RankLevel(id) or 1
		if level <= env.level then at[#at + 1] = { id = id, level = level } end
	end
	table.sort(at, function(a, b) return a.level > b.level end)
	return at[1].id, at[2] and at[2].id
end

local function wear(ns, env, token, worn)
	env.wears[token] = worn
	ns.ForgetAuraCache()
end

-- A person on a nameplate, wearing `worn`, seen by one scan and then gone from
-- sight for the next, a second later: what each scan offers. `owes` files a
-- favour of theirs first, as NoteFavour does; without it they only pass by.
local function seenThenGone(ns, env, worn, owes)
	local token = "nameplate1"
	local name = filed(env, token)
	wipe(ns.owed) wipe(ns.passersBy) wipe(ns.tried)
	ns.nameplateUnits[token] = true
	wear(ns, env, token, worn)
	if owes then
		ns.owed[name] = { expires = GetTime() + 200, at = GetTime(), class = env.units[token].class,
			guid = UnitGUID(token), level = env.level }
	end
	local seen, seenAs = offered(ns, env, token)
	local names = Mock.unitNames[token]
	Mock.unitNames[token] = nil
	ns.nameplateUnits[token] = nil
	Mock.advance(1)
	local gone, goneAs = "nothing", nil
	for _, entry in ipairs((ns.BuildQueue())) do
		if entry.name == name then gone, goneAs = entry.buff.key, entry.reason end
	end
	Mock.unitNames[token] = names
	return seen, gone, seenAs, goneAs
end

local ERAS = { { "vanilla", 60 }, { "tbc", 70 }, { "camelot", 60 } }

-- ------------------------------------------------------------------------- 1
-- Somebody owed who wears another priest's Fortitude, or another paladin's
-- Kings, is offered what they lack; a second later, their nameplate gone, they
-- are offered what they were just read as wearing.
for _, client in ipairs(ERAS) do
	for _, case in ipairs({
		{ class = "PRIEST", keys = { "fortitude", "spirit" }, worn = "fortitude", lacks = "spirit", them = "MAGE" },
		{ class = "PALADIN", keys = { "kings", "might" }, worn = "kings", lacks = "might", them = "WARRIOR" },
	}) do
		local scenario = "hunt41-decide: " .. client[1] .. ": a favour's giver read as wearing " .. case.worn
			.. " is not offered it once their token is gone"
		local env = { client = client[1], class = case.class, level = client[2], keys = case.keys,
			units = { nameplate1 = { "Esme", "Pike", class = case.them } } }
		session(scenario, env, function(ns)
			local top = topRanks(ns, env, case.worn)
			local theirs = { [top] = { src = THEIRS } }
			-- The passer-by in the same clothes, remembered with what was offered.
			local seen, gone = seenThenGone(ns, env, theirs, false)
			if seen ~= case.lacks or gone ~= case.lacks then
				fail(scenario, ("SKIPPED -- a passer-by is offered %s in sight and %s after"):format(seen, gone))
				return
			end
			local as, goneAs
			seen, gone, as, goneAs = seenThenGone(ns, env, theirs, true)
			if seen ~= case.lacks or as ~= "owed" then
				fail(scenario, ("SKIPPED -- in sight they are offered %s (%s)"):format(seen, tostring(as)))
				return
			end
			if gone ~= case.lacks then
				fail(scenario, ("wearing another's %s they are offered %s in sight, and %s (%s) a second after the token"
					.. " went; expected %s still"):format(case.worn, seen, gone, tostring(goneAs), case.lacks))
			end
		end)
	end
end

-- ------------------------------------------------------------------------- 2
-- "Skip players another paladin has blessed": a campsite's Mana Well or
-- Lodestone, and a druid's Mark of the Wild, are no paladin's blessing.
do
	local CAMP_BENEFITS, LODESTONE, MANA_WELL = 1229741, 1307254, 1307259
	local scenario = "hunt41-decide: camelot: a campsite's buff is no blessing from another paladin"
	local env = { client = "camelot", class = "PALADIN", keys = { "kings", "might", "wisdom" },
		units = { party1 = { "Gwen", "Hale", class = "WARRIOR" }, party2 = { "Bram", "Oake", class = "MAGE" },
			party3 = { "Cora", "Vell", class = "WARRIOR" } } }
	-- The tooltip of Camp Benefits, as tests/scenarios/campbenefits.lua has it:
	-- one line for each feature on.
	env.globals = function(saved)
		local lines = { party1 = "Lodestone: x", party2 = "Mana Well: x" }
		rawset(_G, "C_TooltipInfo", { GetUnitBuffByAuraInstanceID = function(unit)
			return { lines = { { leftText = "Camp Benefits" }, { leftText = lines[unit] } } }
		end })
		local spell = saved.C_Spell or {}
		local names = { [LODESTONE] = "Lodestone", [MANA_WELL] = "Mana Well" }
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return names[id] or (spell.GetSpellName and spell.GetSpellName(id)) end,
		}, { __index = spell }))
	end
	session(scenario, env, function(ns, db)
		wear(ns, env, "party1", { [CAMP_BENEFITS] = {} })
		wear(ns, env, "party2", { [CAMP_BENEFITS] = {} })
		wear(ns, env, "party3", { [topRanks(ns, env, "might")] = { src = THEIRS } })
		if db.buff.spareCamp ~= true or offered(ns, env, "party1") ~= "kings" or offered(ns, env, "party2") ~= "kings" then
			fail(scenario, "SKIPPED -- with the switch off the two at the campsite are not offered Kings")
			return
		end
		db.buff.leaveBlessed = true
		if offered(ns, env, "party3") ~= "nothing" then
			fail(scenario, "SKIPPED -- the switch does not leave another paladin's Might alone")
			return
		end
		local one, two = offered(ns, env, "party1"), offered(ns, env, "party2")
		if one ~= "kings" or two ~= "kings" then
			fail(scenario, ("nobody blessed them: by the Lodestone Gwen is offered %s, by the Mana Well Bram %s;"
				.. " expected kings for both"):format(one, two))
		end
	end)
end

do
	local MARK_OF_THE_WILD = 1126
	local scenario = "hunt41-decide: mists: a druid's Mark of the Wild is no blessing from another paladin"
	local env = { client = "mists", class = "PALADIN", level = 90, keys = { "kings", "might" },
		units = { party1 = { "Gwen", "Hale", class = "WARRIOR" }, party2 = { "Bram", "Oake", class = "DRUID" } } }
	session(scenario, env, function(ns, db)
		wear(ns, env, "party1", { [MARK_OF_THE_WILD] = { src = "party2" } })
		wear(ns, env, "party2", { [topRanks(ns, env, "kings")] = { src = THEIRS } })
		if offered(ns, env, "party1") ~= "might" then
			fail(scenario, "SKIPPED -- with the switch off Gwen is not offered Might")
			return
		end
		db.buff.leaveBlessed = true
		if offered(ns, env, "party2") ~= "nothing" then
			fail(scenario, "SKIPPED -- the switch does not leave another paladin's Kings alone")
			return
		end
		local got = offered(ns, env, "party1")
		if got ~= "might" then
			fail(scenario, "Gwen wears a druid's Mark of the Wild and no blessing, and is offered " .. got
				.. "; expected might")
		end
	end)
end

-- ----------------------------------------------------------------- 3, 4 and 8
-- A blessing at the rank below your own is still somebody's: another paladin's
-- for the switch and for the walk past it, yours for "left alone".
for _, client in ipairs(ERAS) do
	local function env()
		return { client = client[1], class = "PALADIN", level = client[2], keys = { "kings", "might" },
			units = { party1 = { "Gwen", "Hale", class = "WARRIOR" }, nameplate1 = { "Esme", "Pike", class = "WARRIOR" } } }
	end

	do
		local scenario = "hunt41-decide: " .. client[1]
			.. ": another paladin's lower rank is a blessing from another paladin"
		local env = env()
		session(scenario, env, function(ns, db)
			local top, below = topRanks(ns, env, "might")
			db.buff.leaveBlessed = true
			wear(ns, env, "party1", { [top] = { src = THEIRS } })
			if offered(ns, env, "party1") ~= "nothing" then
				fail(scenario, "SKIPPED -- the switch does not leave another paladin's best Might alone")
				return
			end
			wear(ns, env, "party1", { [below] = { src = THEIRS } })
			local got = offered(ns, env, "party1")
			if got ~= "nothing" then
				fail(scenario, "Gwen wears another paladin's Might, a rank below yours, and is offered " .. got
					.. "; expected nothing, as with their best rank")
			end
		end)
	end

	do
		local scenario = "hunt41-decide: " .. client[1]
			.. ": a passer-by in another paladin's lower rank still gets the blessing they lack"
		local env = env()
		session(scenario, env, function(ns, db)
			local top, below = topRanks(ns, env, "might")
			local function passing(id)
				wipe(ns.passersBy)
				ns.nameplateUnits.nameplate1 = true
				wear(ns, env, "nameplate1", { [id] = { src = THEIRS } })
				return offered(ns, env, "nameplate1")
			end
			local plain = passing(below)
			db.filters.lowRankPassers = true
			local best = passing(top)
			if plain ~= "kings" or best ~= "kings" then
				fail(scenario, ("SKIPPED -- without the lowest rank %s, with it over their best rank %s"):format(plain, best))
				return
			end
			local got = passing(below)
			if got ~= "kings" then
				fail(scenario, "with Give passers-by the lowest rank on, Esme in another paladin's lower Might is offered "
					.. got .. "; expected kings, as in their best Might")
			end
		end)
	end

	do
		local scenario = "hunt41-decide: " .. client[1] .. ": Kings first leaves your own lower rank of Might alone"
		local env = env()
		session(scenario, env, function(ns, db)
			local top, below = topRanks(ns, env, "might")
			wear(ns, env, "party1", { [top] = { src = OURS } })
			local best = offered(ns, env, "party1")
			wear(ns, env, "party1", { [below] = { src = OURS } })
			db.buff.kingsFirst = false
			local off = offered(ns, env, "party1")
			db.buff.kingsFirst = true
			if best ~= "nothing" or off ~= "might" then
				fail(scenario, ("SKIPPED -- your best Might gets %s, and the lower one with Kings first off %s"):format(best, off))
				return
			end
			-- The same blessing at the better rank replaces nothing of yours; Kings does.
			local got = offered(ns, env, "party1")
			if got ~= "might" and got ~= "nothing" then
				fail(scenario, "Gwen wears your own Might, a rank below your best, and is offered " .. got
					.. ", which takes it off; expected might or nothing")
			end
		end)
	end
end

-- ------------------------------------------------------------------------- 5
-- Your own Kings on somebody owed, with Kings switched off since: left alone in
-- sight, and Might pressed over it once their token is gone.
for _, client in ipairs(ERAS) do
	for _, how in ipairs({ "unticked", "held to My group" }) do
		local scenario = "hunt41-decide: " .. client[1] .. ": your own Kings, " .. how
			.. ", is not replaced once their token is gone"
		local env = { client = client[1], class = "PALADIN", level = client[2], keys = { "kings", "might" },
			units = { nameplate1 = { "Esme", "Pike", class = "WARRIOR" } } }
		session(scenario, env, function(ns, db)
			if how == "unticked" then db.buff.skip.kings = true else db.buff.groupHeld.kings = true end
			local seen, gone = seenThenGone(ns, env, {}, true)
			if seen ~= "might" or gone ~= "might" then
				fail(scenario, ("SKIPPED -- wearing nothing they are offered %s, then %s"):format(seen, gone))
				return
			end
			seen, gone = seenThenGone(ns, env, { [topRanks(ns, env, "kings")] = { src = OURS } }, true)
			if seen ~= "nothing" then
				fail(scenario, "SKIPPED -- in sight, wearing your Kings, they are offered " .. seen)
				return
			end
			if gone ~= "nothing" then
				fail(scenario, "Esme wears your own Kings and is left alone in sight; a second after her token went she is offered "
					.. gone .. ", which takes the Kings off; expected nothing")
			end
		end)
	end
end

-- ------------------------------------------------------------------------- 6
-- Retail's Beacon of Light has no timer (Buffs.lua: { 0, 53563 }; SpellDuration
-- -1), so the tank wearing it has everything you could give, with time to spare.
do
	local BEACON = 53563
	local scenario = "hunt41-decide: mainline: a tank wearing your Beacon of Light is not offered it for a favour"
	local env = { client = "mainline", class = "PALADIN", level = 90, keys = { "beacon" },
		units = { party1 = { "Gwen", "Hale", class = "WARRIOR", role = "TANK" } } }
	session(scenario, env, function(ns)
		local name = filed(env, "party1")
		local function owed(worn)
			wear(ns, env, "party1", worn)
			ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = "WARRIOR", guid = UnitGUID("party1") }
			return offered(ns, env, "party1")
		end
		if owed({}) ~= "beacon" then fail(scenario, "SKIPPED -- the tank without it is not offered Beacon") return end
		-- The same aura, were it one that runs out.
		local timed = owed({ [BEACON] = { src = OURS, left = 3000, dur = 3600 } })
		if timed ~= "nothing" or ns.owed[name] then
			fail(scenario, "SKIPPED -- with fifty minutes on it the favour is not let go: " .. timed)
			return
		end
		local got = owed({ [BEACON] = { src = OURS, left = 0 } })
		if got ~= "nothing" or ns.owed[name] then
			fail(scenario, ("Gwen wears your Beacon of Light, which has no timer: she is offered %s and the favour is %s;"
				.. " expected nothing, and let go"):format(got, ns.owed[name] and "still owed" or "let go"))
		end
	end)
end

-- ------------------------------------------------------------------------- 7
-- "Always offer" and a paladin's buff for one target at a time.
for _, case in ipairs({ { "vanilla", "beacon", 60 }, { "camelot", "oathoflight", 60 }, { "mists", "beacon", 90 } }) do
	local client, key, level = case[1], case[2], case[3]
	local scenario = "hunt41-decide: " .. client .. ": Always offer still gives the tank " .. key
	local env = { client = client, class = "PALADIN", level = level, keys = { "kings", "might", key },
		units = { party1 = { "Gwen", "Hale", class = "WARRIOR", role = "TANK" } } }
	session(scenario, env, function(ns, db)
		local skip = offered(ns, env, "party1")
		db.buff.choice = "kings"
		db.filters.whenBuffed = "always"
		local kings = offered(ns, env, "party1")
		if skip ~= key or kings ~= "kings" then
			fail(scenario, ("SKIPPED -- Skip them gives %s, and a pinned Kings under Always offer %s"):format(skip, kings))
			return
		end
		db.buff.choice = key
		local pinned = offered(ns, env, "party1")
		db.buff.choice = "auto"
		local auto = offered(ns, env, "party1")
		if auto ~= key or pinned ~= key then
			fail(scenario, ("the tank wears nothing and nobody has your %s: Skip them offers it, Always offer %s, and with it"
				.. " pinned %s"):format(key, auto, pinned))
		end
	end)
end
