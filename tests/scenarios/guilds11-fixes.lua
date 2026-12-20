-- Skip these guilds (filters.skipGuilds), bug hunt round 11: the list reaches
-- the resurrection offer (Resurrect.lua, Consider), a passer-by remembered is
-- let go once their guild is listed (Queue.lua, OfferPassersBy), and case is
-- folded beyond A to Z, for the accented and Cyrillic capitals string.lower
-- leaves alone (Queue.lua, FoldGuild), in the walk, the * patterns and the
-- box's tidying alike.
--
-- Every scenario name starts with "guilds11-fix:" so the mutations in
-- tests/mutations/guilds11-fixes.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local function named(first, last)
	return Mock.surnames and (first .. " " .. last) or first
end

---------------------------------------------------------------------------
-- the walk and the memory: a mage with a passer-by and a party member
---------------------------------------------------------------------------

local ANNA, GWEN = named("Anna", "Aim"), named("Gwen", "Hale")

-- One session as a mage with a passer-by (Anna, nameplate1) and a party
-- member (Gwen, party1), in the guilds `guilds` gives by token.
local function with(scenario, guilds, body)
	Mock.reset()
	Mock.class = "MAGE"
	Mock.groupSize = 2
	local savedInfo, savedParty = rawget(_G, "GetGuildInfo"), rawget(_G, "UnitInParty")
	local restore = strangers({ nameplate1 = { "Anna", "Aim" }, party1 = { "Gwen", "Hale" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		rawset(_G, "GetGuildInfo", function(unit) return guilds[unit] end)
		rawset(_G, "UnitInParty", function(unit)
			return type(unit) == "string" and unit:find("^party%d") ~= nil
		end)
		freshPrompt(ns, scenario)
		ns.db.profile.sources.strangers = true
		ns.db.profile.sources.group = true
		body(ns)
	end)
	restore()
	rawset(_G, "GetGuildInfo", savedInfo)
	rawset(_G, "UnitInParty", savedParty)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function queue(ns, seconds)
	Mock.advance(seconds or 4)
	local out = {}
	for _, entry in ipairs(ns.BuildQueue()) do out[entry.name] = entry end
	return out
end

-- A passer-by remembered from a nameplate that has gone, then their guild
-- typed into the box: let go at once, as an unticked class is.
for _, list in ipairs({ "Knights", "Kni*" }) do
	local scenario = "guilds11-fix: a passer-by remembered is let go once the guild is listed"
	with(scenario, { nameplate1 = "Knights", party1 = "Raiders" }, function(ns)
		ns.db.profile.prompt.showGuild = true
		local out = queue(ns)
		if not out[ANNA] then fail(scenario, "Anna was not offered to begin with") return end
		Mock.unitNames.nameplate1 = nil
		ns.nameplateUnits.nameplate1 = nil
		out = queue(ns, 0.5)
		if not (out[ANNA] and out[ANNA].remembered) then
			fail(scenario, "Anna was not remembered once her nameplate went") return
		end
		ns.db.profile.filters.skipGuilds = list
		out = queue(ns, 0.5)
		if out[ANNA] then
			fail(scenario, "with " .. list .. " listed, the remembered Anna of Knights was still offered")
		end
	end)
end

-- Capitals outside A to Z: the game's spelling, typed in small letters, as an
-- exact name, a * pattern and the game's <Name>. On both kinds of C library the
-- game may stand on: string.lower folds A to Z alone on one, and every Latin-1
-- capital byte as well on the other, where a UTF-8 lead byte (0xC3) turns into
-- another (0xE3). Both are given here, or which one is tried would be the
-- machine's the tests run on (Windows the second, Linux the first).
local CASES = {
	{ guild = "Élite", lists = { "élite", "élite*", "<élite>" } },
	{ guild = "Орден Света", lists = { "орден света", "*орден*", "<орден света>" } },
	{ guild = "Âmes Sœurs", lists = { "âmes sœurs", "*sœurs" } },
	{ guild = "Żelazna Łapa", lists = { "żelazna łapa", "*łapa" } },
	{ guild = "Śnieżna Ćma", lists = { "śnieżna ćma", "*ćma" } },
}
local LOWER = {
	{ "A to Z alone", "[A-Z]" },
	{ "Latin-1's as well", "[A-Z\192-\214\216-\222]" },
}
local realLower = string.lower
local function smaller(c) return string.char(c:byte() + 32) end
for _, kind in ipairs(LOWER) do
	local how, capitals = kind[1], kind[2]
	for _, case in ipairs(CASES) do
		for _, list in ipairs(case.lists) do
			local scenario = "guilds11-fix: a guild typed in small letters is left out, whatever its script"
			rawset(string, "lower", function(s) return (tostring(s):gsub(capitals, smaller)) end)
			with(scenario, { nameplate1 = case.guild, party1 = case.guild }, function(ns)
				ns.db.profile.filters.skipGuilds = list
				local out = queue(ns)
				if out[ANNA] then
					fail(scenario, ("%s: Anna of %s was offered as a passer-by (the game's lower folds %s)"):format(list, case.guild, how))
				end
				if out[GWEN] then
					fail(scenario, ("%s: Gwen of %s was offered in the group (the game's lower folds %s)"):format(list, case.guild, how))
				end
			end)
			rawset(string, "lower", realLower)
		end
	end
end

-- A control: another guild in the same script is not swept in.
do
	local scenario = "guilds11-fix: a guild typed in small letters is left out, whatever its script"
	with(scenario, { nameplate1 = "Орден Тьмы", party1 = "Élan" }, function(ns)
		ns.db.profile.filters.skipGuilds = "орден света\nélite"
		local out = queue(ns)
		if not out[ANNA] then fail(scenario, "Anna of Орден Тьмы was left out by орден света") end
		if not out[GWEN] then fail(scenario, "Gwen of Élan was left out by élite") end
	end)
end

do
	local scenario = "guilds11-fix: the box drops repeats in any script's case"
	with(scenario, {}, function(ns)
		local got = ns.TidyGuildList("Орден\nорден\nÂmes\nâmes\nŻelazna\nżelazna\nKnights\nknights")
		local want = "Орден\nÂmes\nŻelazna\nKnights"
		if got ~= want then
			fail(scenario, "kept " .. got:gsub("\n", " | ") .. ", wanted " .. want:gsub("\n", " | "))
		end
	end)
end

---------------------------------------------------------------------------
-- the resurrection: a priest in a party of four (tests/scenarios/res.lua)
---------------------------------------------------------------------------

local PARTY = {
	party1 = { "Anna", "Aim" },
	party2 = { "Bert", "Beside" },
	party3 = { "Cara", "Close" },
}

local NAMES = { [2006] = "Resurrection", [2010] = "Resurrection" }

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitIsDeadOrGhost", "UnitIsGhost",
	"UnitHasIncomingResurrection", "UnitIsFeignDeath", "UnitAffectingCombat", "UnitIsVisible",
	"UnitInParty", "C_Spell", "GetGuildInfo" }

-- body(ns, world): world.dead by token, world.guild by token.
local function withRes(scenario, body)
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.groupSize = 4
	local restore = strangers(PARTY)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local world = { dead = {}, guild = {} }
	local ok, err = pcall(function()
		local realDead, realSpell = UnitIsDeadOrGhost, C_Spell
		rawset(_G, "UnitIsDeadOrGhost", function(unit)
			if unit == "player" then return realDead(unit) end
			return world.dead[unit] == true
		end)
		rawset(_G, "GetGuildInfo", function(unit) return world.guild[unit] end)
		rawset(_G, "UnitIsGhost", function() return false end)
		rawset(_G, "UnitHasIncomingResurrection", function() return false end)
		rawset(_G, "UnitIsFeignDeath", function() return false end)
		rawset(_G, "UnitAffectingCombat", function() return false end)
		rawset(_G, "UnitIsVisible", function() return true end)
		rawset(_G, "UnitInParty", function(unit)
			return type(unit) == "string" and unit:find("^party%d") ~= nil
		end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return NAMES[id] or realSpell.GetSpellName(id) end,
			IsSpellUsable = function() return true, false end,
		}, { __index = realSpell }))
		local ns = load(scenario)
		if not ns then return end
		local known = { [2006] = true, [2010] = true }
		for _, id in ipairs(ns.FindBuff("PRIEST", "fortitude").ranks) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
		freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.strangers, sources.self = false, false
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns, world)
	end)
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function resFor(list, name)
	for _, entry in ipairs(list) do
		if entry.res and not entry.resNames and entry.name == name then return entry end
	end
end

do
	local scenario = "guilds11-fix: a dead member of a listed guild is offered no resurrection"
	withRes(scenario, function(ns, world)
		local anna = named("Anna", "Aim")
		world.guild = { party1 = "The Gankers", party2 = "Nice Folk", party3 = "Nice Folk" }
		world.dead.party1 = true
		Mock.advance(4)
		if not resFor(ns.BuildQueue(), anna) then
			fail(scenario, "with the list empty Anna was offered no resurrection to begin with") return
		end
		for _, list in ipairs({ "*Gankers*", "the gankers" }) do
			ns.db.profile.filters.skipGuilds = list
			Mock.advance(4)
			if resFor(ns.BuildQueue(), anna) then
				fail(scenario, list .. ": Anna of The Gankers was offered a resurrection")
			end
		end
		-- Your target is still offered, as with every other skip.
		Mock.unitNames.target = Mock.unitNames.party1
		ns.db.profile.filters.skipGuilds = "The Gankers"
		local savedIsUnit = UnitIsUnit
		rawset(_G, "UnitIsUnit", function(a, b)
			if (a == "party1" and b == "target") or (a == "target" and b == "party1") then return true end
			return savedIsUnit(a, b)
		end)
		Mock.advance(4)
		local list = ns.BuildQueue()
		rawset(_G, "UnitIsUnit", savedIsUnit)
		if not resFor(list, anna) then fail(scenario, "Anna, your target, was offered no resurrection") end
	end)
end
