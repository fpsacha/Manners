-- What there is to earn (Modules/Achievements/Defs.lua): which achievements
-- each class can earn on each client, the goals that depend on it, all the
-- points there are, and the twelve ranks at shares of them.
--
-- Every scenario name starts with "achievements-defs:" so the mutations in
-- tests/mutations/achievements-defs.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "achievements-defs: "

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID",
	"MONK", "DEATHKNIGHT", "DEMONHUNTER", "EVOKER" }
local CLIENTS = { "camelot", "vanilla", "tbc", "mists", "mainline" }

-- One session of a class on a client with Achievements and the folders named;
-- body(A, ns). A dwarf, who can learn all a class has (Classic Era's Fear Ward).
local function as(scenario, client, class, modules, body)
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.setFlavour(client)
	Mock.class, Mock.playerRace = class, "Dwarf"
	local ns = load(scenario, true)
	if ns then
		drive(scenario, ns)
		local ok, err = pcall(function()
			for _, folder in ipairs(modules) do
				if not H.loadModule(scenario, ("Modules/%s/Manners_%s.toc"):format(folder, folder)) then return end
			end
			if not H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc") then return end
			Mock.runTimers(0)
			body(ns.Achievements, ns)
		end)
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end
local ALL = { "Combat", "Services" }

local function listed(A)
	local st, out = A.State(), {}
	for _, def in ipairs(A.DEFS) do
		if A.Listed(st, def) then out[def.id] = def end
	end
	return out
end

---------------------------------------------------------------------------
-- every definition
---------------------------------------------------------------------------

do
	local scenario = P .. "each achievement is whole, and no id an older save holds is gone"
	as(scenario, "camelot", "PRIEST", ALL, function(A)
		local seen, shared, hidden = {}, 0, 0
		for _, def in ipairs(A.DEFS) do
			if seen[def.id] then fail(scenario, def.id .. " is there twice") end
			seen[def.id] = true
			if not A.THEME[def.theme] then fail(scenario, def.id .. " is of no kind") end
			if (def.name or "") == "" or (def.desc or "") == "" then fail(scenario, def.id .. " has no words") end
			if def.hidden and (def.hint or "") == "" then fail(scenario, def.id .. " is hidden with no hint") end
			if def.hidden and #def.goals ~= 1 then fail(scenario, def.id .. " is hidden and has " .. #def.goals .. " goals") end
			if #def.goals < 1 or #def.goals > 3 then fail(scenario, def.id .. " has " .. #def.goals .. " goals") end
			for i = 2, #def.goals do
				if def.goals[i] <= def.goals[i - 1] then fail(scenario, def.id .. "'s goals do not go up") end
			end
			if not def.calling then
				shared = shared + 1
				if def.hidden then hidden = hidden + 1 end
			end
		end
		if shared ~= 53 or hidden ~= 14 then
			fail(scenario, ("%d shared achievements, %d of them hidden, not 53 and 14"):format(shared, hidden))
		end
		for _, id in ipairs({ "first", "returns", "swift", "day10", "regular", "classes", "week", "kind", "strangers",
			"given", "people", "gifts", "threedays", "raid", "res", "guardian", "cure", "liked", "company", "asked",
			"courtesy", "trades", "thanks", "notes", "host", "grace", "daily", "streak", "early", "late", "medals" }) do
			if not seen[id] then fail(scenario, id .. ", which version 2 kept, is gone") end
		end
		for _, pair in ipairs({ "priest", "mage", "druid", "paladin", "warlock", "warrior", "guest" }) do
			if not (seen["call_" .. pair] and seen["call_" .. pair .. "_h"]) then
				fail(scenario, "the " .. pair .. " pair is not two")
			end
		end
	end)
end

---------------------------------------------------------------------------
-- who can earn what
---------------------------------------------------------------------------

-- Every point there is for each class on Forever with Combat and Services on:
-- any change to an achievement, a gate or what a class has for others shows
-- here. A rogue and a hunter have nothing for others, so only what answers,
-- thanks and asks is theirs.
local REACHABLE = {
	camelot = { WARRIOR = 2255, PALADIN = 3020, HUNTER = 915, ROGUE = 915, PRIEST = 3170,
		SHAMAN = 1540, MAGE = 3085, WARLOCK = 2850, DRUID = 3135 },
}

-- What a class cannot do without, asked of the core as the module asks it, and
-- one achievement of each kind that needs it.
local NEEDS = {
	{ "returns", function(has) return has.gift end }, { "raid", function(has) return has.gift end },
	{ "strangers", function(has) return has.open end }, { "forward", function(has) return has.open end },
	{ "res", function(has) return has.res end }, { "wipe", function(has) return has.res end },
	{ "cure", function(has) return has.cure end }, { "healround", function(has) return has.cure end },
	{ "host", function(has) return has.kinds > 0 end }, { "trades", function(has) return has.kinds > 1 end },
	{ "wayhome", function(has) return has.journey end }, { "banner", function(has) return has.wide end },
	{ "thanks", function() return true end }, { "liked", function() return true end },
	{ "please", function() return true end },
}

for _, client in ipairs(CLIENTS) do
	local scenario = P .. "every class has its own list, its pair and a ladder it can climb (" .. client .. ")"
	local giving = 0
	for _, class in ipairs(CLASSES) do
		as(scenario, client, class, ALL, function(A, ns)
			local mine = listed(A)
			local who = class .. ": "
			-- What the core's tables say of the class, read here once more.
			local has = { res = ns.Resurrect.Has(), cure = ns.ClassHasCures(), kinds = 0 }
			local far = false
			for _, buff in ipairs(ns.GetClassBuffs(class) or {}) do
				if not buff.oneTarget then
					has.gift = true
					if not (buff.partyOnly or buff.groupOnly or buff.membersOnly) then has.open = true end
					if buff.selfCast or buff.groupCast or ns.WIDE_CASTS and not buff.alone then has.wide = true end
					far = far or not buff.membersOnly
				end
			end
			if has.gift and far then giving = giving + 1 end
			for _, kind in ipairs(ns.Courtesy.Kinds()) do
				has.kinds = has.kinds + 1
				if kind == "portal" or kind == "summon" then has.journey = true end
			end
			for _, need in ipairs(NEEDS) do
				local can = need[2](has) and true or false
				if (mine[need[1]] ~= nil) ~= can then
					fail(scenario, who .. need[1] .. (can and " is not offered" or " is offered, and cannot be earned"))
				end
			end
			-- One pair of its own, or the guests'.
			local pair, count = nil, 0
			for id, def in pairs(mine) do
				if def.calling then pair, count = def.calling, count + 1 end
			end
			if count ~= 2 then fail(scenario, who .. count .. " of Your Calling, not two") end
			if pair ~= "guest" and pair ~= class:lower() then fail(scenario, who .. "has the " .. tostring(pair) .. " pair") end
			-- The sum, counted again, and the ladder.
			local worth = { easy = { 5, 10, 20, s = 10 }, medium = { 10, 20, 40, s = 25 }, hard = { 15, 35, 75, s = 50 } }
			local sum, tiers = 0, 0
			for _, def in pairs(mine) do
				local n, row = #def.goals, worth[def.worth]
				if def.hidden then sum = sum + 50
				elseif n == 1 then sum = sum + row.s
				else for i = 1, n do sum = sum + row[3 - n + i] end end
				if def.id ~= "medals" then tiers = tiers + n end
			end
			local stand = A.Standing(A.State())
			if stand.max ~= sum then fail(scenario, ("%sthe most there is reads %d, not %d"):format(who, stand.max, sum)) end
			local want = (REACHABLE[client] or {})[class]
			if want and want ~= sum then fail(scenario, ("%s%d points to earn, not %d"):format(who, sum, want)) end
			if mine.medals.goals[3] >= tiers then
				fail(scenario, ("%sWell Mannered asks for %d of %d goals"):format(who, mine.medals.goals[3], tiers))
			end
			if stand.ladder[1].at ~= 0 or stand.ladder[2].at < 50 then fail(scenario, who .. "the second rank is too near") end
			for i = 2, 12 do
				if stand.ladder[i].at <= stand.ladder[i - 1].at or stand.ladder[i].at % 5 ~= 0 then
					fail(scenario, who .. "rank " .. i .. " is at " .. stand.ladder[i].at)
				end
			end
			if math.abs(stand.ladder[12].at - sum * 0.9) > 2.5 then
				fail(scenario, ("%sthe last rank asks for %d of %d points"):format(who, stand.ladder[12].at, sum))
			end
		end)
	end
	-- All Walks of Life: a shaman's Water Breathing is a favour where a
	-- warlock's Unending Breath is the same one, and on Classic Era each
	-- faction has the paladin or the shaman, never both. A priest's goals: a mage's
	-- buff is no use to every class that gives (third-ach-rules.lua).
	as(scenario, client, "PRIEST", {}, function(A, ns)
		local breath = ns.FindBuff("WARLOCK", "breath")
		for _, id in ipairs(breath and breath.group or {}) do
			if id == 131 then giving = giving + 1 end
		end
		if client == "vanilla" then giving = giving - 1 end
		local goals = A.BY_ID.classes.goals
		if goals[3] ~= A.GIVING_CLASSES[client] or goals[3] > giving then
			fail(scenario, ("All Walks of Life asks for %s classes, and %d can buff you"):format(tostring(goals[3]), giving))
		end
	end)
end

---------------------------------------------------------------------------
-- goals that depend on the class
---------------------------------------------------------------------------

for _, case in ipairs({
	-- Every family that is not a talent: wisdom, might, salvation and light.
	{ "vanilla", "PALADIN", "call_paladin", "2 4" }, { "camelot", "PALADIN", "call_paladin", "2 3" },
	{ "mists", "PALADIN", "call_paladin", "2" }, { "camelot", "PALADIN", "gifts", nil },
	{ "camelot", "PRIEST", "gifts", "2 4" }, { "vanilla", "PRIEST", "gifts", "2 3" },
	{ "camelot", "DRUID", "gifts", "2" }, { "camelot", "MAGE", "gifts", nil },
	{ "camelot", "MAGE", "trades", "2 3" }, { "camelot", "WARLOCK", "trades", "2 3" },
	-- A priest's one service, Levitate, reaches somebody else on Mists and retail alone.
	{ "camelot", "PRIEST", "trades", nil }, { "camelot", "PRIEST", "host", nil },
	{ "mainline", "PRIEST", "host", "5 25 100" },
	-- One cast of a raid's reaches more than a party's.
	{ "camelot", "PRIEST", "banner", "3 5 10" }, { "vanilla", "PRIEST", "banner", "2 4" },
	-- A pair only where the client has every buff it is about.
	{ "camelot", "PRIEST", "call_priest", "10 50 200" }, { "mainline", "PRIEST", "call_priest", nil },
	{ "mainline", "PRIEST", "call_guest", "5 25 100" }, { "camelot", "SHAMAN", "call_guest", "5 25 100" },
	{ "mists", "DRUID", "call_guest", "5 25 100" }, { "camelot", "ROGUE", "returns", nil },
	{ "camelot", "WARRIOR", "kind", nil },
}) do
	local client, class, id, want = case[1], case[2], case[3], case[4]
	local scenario = P .. "the goals go by what the class has (" .. client .. " " .. class .. " " .. id .. ")"
	as(scenario, client, class, ALL, function(A)
		local def = listed(A)[id]
		local goals = def and table.concat(def.goals, " ") or nil
		if goals ~= want then fail(scenario, "they are " .. tostring(goals) .. ", not " .. tostring(want)) end
	end)
end

do
	local scenario = P .. "a module that comes adds its achievements, and the rank never drops for it"
	as(scenario, "camelot", "MAGE", {}, function(A, ns)
		local before = A.Standing(A.State())
		if listed(A).courtesy or listed(A).cure then fail(scenario, "offered without Services or Combat") end
		-- Points enough for the next to last rank as things stand.
		local st = A.State()
		for _, def in ipairs(A.DEFS) do
			if A.Listed(st, def) and A.Standing(st).points < before.ladder[8].at then st.earned[def.id] = #def.goals end
		end
		MannersAPI:Fire("Thanked", "Anna Aim")
		local rank = A.Standing(st).rank
		if rank < 8 or st.bestRank ~= rank then fail(scenario, "SKIPPED -- the points reach step " .. rank) return end
		for _, folder in ipairs(ALL) do H.loadModule(scenario, ("Modules/%s/Manners_%s.toc"):format(folder, folder)) end
		local now = A.Standing(A.State())
		local mine = listed(A)
		if not (mine.courtesy and mine.trades and mine.wayhome and mine.cure) then
			fail(scenario, "the new modules' achievements are not offered")
		end
		if now.max <= before.max then fail(scenario, "there is no more to earn: " .. now.max) end
		if now.points >= now.ladder[rank].at then fail(scenario, "SKIPPED -- the points still reach step " .. rank) end
		if now.rank ~= rank then fail(scenario, "the rank went from " .. rank .. " to " .. now.rank) end
	end)
end

do
	local scenario = P .. "what was earned stays on the board when its module is gone"
	as(scenario, "camelot", "MAGE", {}, function(A)
		local st = A.State()
		local before = A.Standing(st)
		st.earned.courtesy = 2
		local now = A.Standing(st)
		if not listed(A).courtesy or listed(A).host then fail(scenario, "At Your Service alone should be kept") end
		if now.points ~= before.points + 30 or now.max ~= before.max + 70 then
			fail(scenario, ("%d points of %d"):format(now.points, now.max))
		end
		-- An older save may hold a goal past the last.
		st.earned.first = 3
		if A.TierOf(st, A.BY_ID.first) ~= 1 or A.PointsOf(A.BY_ID.first, 3) ~= 10 then
			fail(scenario, "Much Obliged has more than its one goal")
		end
	end)
end
