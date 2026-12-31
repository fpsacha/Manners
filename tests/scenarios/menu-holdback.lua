-- When I hold back, Words and emotes and My own buffs as their place rules were
-- shared out: three short cards, the target and
-- focus switch under them only while it has something to widen, a fight's
-- own switch drawn here too, the thanks while grouped as one choice over the two old
-- settings, asking open to every class, and the reminders' places with the
-- reminders.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "menu-holdback:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class`, every spell known (but a rogue's none), `page` open in
-- the full view, everything put back.
local function with(scenario, class, page, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	if Mock.class ~= "ROGUE" then
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	end
	local resting = rawget(_G, "IsResting")
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.OpenOptions(page)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		body(ns, ns.WindowUI)
		Mock.inCombat = false
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	rawset(_G, "IsResting", resting)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function nameOf(ns, path)
	return ns.WindowBind.Text(ns.WindowBind.Item(path), "name") or ""
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "menu-holdback: When I hold back is four cards read in one go, the battleground switch beside the dungeon one"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		local order = {}
		for _, sec in ipairs(UI.Model("quiet").sections) do order[#order + 1] = sec.key end
		local want = "quiet.now quiet.towns quiet.busy quiet.mana"
		if table.concat(order, " ") ~= want then fail(scenario, "the sections are " .. table.concat(order, " ")) end
		for _, path in ipairs({ "when.rightNowPlaces", "who.quietInTowns", "who.quietInInstances", "when.battleTeam",
			"when.hideMounted", "when.hideInFight", "when.manaFloor" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn") end
		end
		-- It decides in a battleground alone: never under the dungeon switch, which
		-- is off here and would take it away.
		local team, dungeon = UI.Where("when.battleTeam"), UI.Where("who.quietInInstances")
		if team.sec ~= dungeon.sec or team.e.x ~= dungeon.e.x then
			fail(scenario, "the battleground switch does not stand level with the dungeon one")
		end
		-- And the target and focus switch, for all the places, ends their card.
		if UI.Where("who.quietTargets").sec ~= dungeon.sec then fail(scenario, "the target and focus switch is not with the places") end
		-- What holds everybody back is the strip's to say, once.
		rawset(_G, "IsResting", function() return true end)
		ns.db.profile.filters.quietInTowns = true
		ns.RefreshOptionsDisplay()
		if ns.WindowUI.StripSays() and UI.RowShown("when.rightNowPlaces") then
			fail(scenario, "the page says again what the strip over it says")
		end
	end)
end

-- ------------------------------------------------------------------ 2
do
	local scenario = "menu-holdback: the target and focus switch is there while a rule it widens holds back"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		local path = "who.quietTargets"
		local f, battle = ns.db.profile.filters, ns.db.profile.battle
		local function check(what, want)
			ns.RefreshOptionsDisplay()
			if UI.RowShown(path) ~= want then
				fail(scenario, ("with %s it is %s"):format(what, want and "not drawn" or "drawn"))
			end
		end
		check("nothing held back", false)
		f.quietInTowns = true
		check("cities and inns held back", true)
		f.quietInTowns, f.quietInInstances = false, true
		check("dungeons held back", true)
		f.quietInInstances, battle.team = false, false
		check("the team not offered in a battleground", true)
		-- The short buffs' rule never holds back a target or a focus (Queue.lua).
		battle.team, f.quietShortInTowns = true, true
		check("the short buffs alone held back", false)
		-- Searched all the same, by the switch to turn on first.
		local hit
		for _, entry in ipairs(UI.SearchEntries()) do
			if entry.ref.via == path then hit = entry end
		end
		if not hit then
			fail(scenario, "search does not find it while it is away")
		elseif hit.ref.path ~= "who.quietInTowns" then
			fail(scenario, "search opens " .. tostring(hit.ref.path) .. " for it")
		end
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "menu-holdback: the fight's switch stands with the other hides, the one of In a fight"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		local p, B = ns.db.profile.prompt, ns.WindowBind
		local here, there = B.Item("when.hideInFight"), B.Item("appearance.hideInFight")
		if nameOf(ns, "when.hideInFight") ~= nameOf(ns, "appearance.hideInFight") then
			fail(scenario, "the two are not called the same: " .. nameOf(ns, "when.hideInFight"))
		end
		if UI.Where("when.hideInFight").e.kind ~= "toggle" then fail(scenario, "it is no switch") end
		B.Commit(here, true)
		if p.hideInFight ~= true or B.Value(there) ~= true then fail(scenario, "switched on here, it is off on In a fight") end
		if not UI.IsChanged("when.hideInFight", here) then fail(scenario, "switched on, it is not marked as changed") end
		if UI.page ~= "quiet" then fail(scenario, "it opened " .. tostring(UI.page)) end
		if ns.OptionsPage.ResetPage("quiet") ~= true or p.hideInFight ~= false then
			fail(scenario, "the page's reset leaves it on")
		end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "menu-holdback: Thank people while grouped reads and writes the two old switches"
	with(scenario, "MAGE", "click", function(ns, UI)
		local p = ns.db.profile.prompt
		p.thankEmote = true
		ns.RefreshOptionsDisplay()
		local item = ns.WindowBind.Item("click.thankGrouped")
		-- What a saved profile, or a pasted string, can hold.
		for _, case in ipairs({ { false, false, "always" }, { false, true, "raid" }, { true, false, "group" }, { true, true, "group" } }) do
			p.thankNotInGroup, p.thankNotInRaid = case[1], case[2]
			local reads = ns.WindowBind.Value(item)
			if reads ~= case[3] then
				fail(scenario, ("group %s and raid %s read %s"):format(tostring(case[1]), tostring(case[2]), tostring(reads)))
			end
		end
		for _, case in ipairs({ { "raid", false, true }, { "group", true, nil }, { "always", false, false } }) do
			ns.WindowBind.Commit(item, case[1])
			if p.thankNotInGroup ~= case[2] or (case[3] ~= nil and p.thankNotInRaid ~= case[3]) then
				fail(scenario, ("%s wrote group %s and raid %s"):format(case[1], tostring(p.thankNotInGroup), tostring(p.thankNotInRaid)))
			end
		end
		-- A change of it is marked, and the two old switches are not drawn beside it.
		ns.WindowBind.Commit(item, "raid")
		if not UI.IsChanged("click.thankGrouped", UI.Item("click.thankGrouped")) then
			fail(scenario, "a raid left out is not marked as a change")
		end
		for _, path in ipairs({ "click.thankNotInGroup", "click.thankNotInRaid" }) do
			if UI.PageOf(path) ~= nil then fail(scenario, path .. " is drawn too, on " .. tostring(UI.PageOf(path))) end
		end
		-- The old switch's words still find it.
		local hits = ns.WindowSearch.Find("don't thank anybody", UI.SearchEntries(), 8)
		if not (hits[1] and hits[1].ref.path == "click.thankGrouped") then
			fail(scenario, "a search for Don't thank anybody finds " .. tostring(hits[1] and hits[1].label))
		end
		-- With no thanks at all it greys.
		p.thankEmote, p.thankWhisper = false, false
		ns.RefreshOptionsDisplay()
		if not ns.WindowBind.Disabled(ns.WindowBind.Item("click.battleThank")) then
			fail(scenario, "the battleground's thanks stay live with both thanks off")
		end
	end)
end

-- ------------------------------------------------------------------ 5
do
	local scenario = "menu-holdback: a rogue has asking and the thanks, and nothing of Buffs I give"
	with(scenario, "ROGUE", "click", function(ns, UI)
		if ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- this rogue has a prompt") return end
		for _, id in ipairs({ "who", "people" }) do
			if UI.PageVisible(id) then fail(scenario, id .. " is in a rogue's sidebar") end
		end
		for _, id in ipairs({ "self", "quiet" }) do
			if not UI.PageVisible(id) then fail(scenario, id .. " is not in a rogue's sidebar") end
		end
		-- What those pages had for him is on My own buffs.
		for path, key in pairs({ ["when.whenBuffed"] = "self.when", ["when.refreshUnder"] = "self.when", ["when.refreshRaid"] = "self.when",
			["when.alwaysNote"] = "self.when", ["advanced.skipSeconds"] = "self.when",
			["advanced.retryCooldown"] = "self.timing", ["advanced.scanInterval"] = "self.timing" }) do
			local at = UI.Where(path)
			if not (at and at.sec.key == key) then fail(scenario, path .. " is in " .. tostring(at and at.sec.key) .. ", not " .. key) end
		end
		ns.db.profile.prompt.thankEmote = true
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "who.ask", "who.askNow", "click.battleThank", "click.thankGrouped" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn") end
		end
		-- Nothing about what is given to others.
		local B = ns.WindowBind
		for _, path in ipairs({ "who.choice", "who.group", "who.strangers", "who.priority" }) do
			local item = B.Item(path)
			if item and not B.Hidden(item) then fail(scenario, path .. " is shown to a rogue") end
		end
		-- The one-minute ask works with the switch off: a button of its own.
		if UI.Where("who.askNow").e.y < UI.Where("who.ask").e.y + UI.Where("who.ask").e.h then
			fail(scenario, "Ask for my missing buffs now is not under the card")
		end
		if UI.Where("who.askNow").e.level ~= 0 then fail(scenario, "Ask for my missing buffs now is indented under a switch it does not need") end
		-- Asking on: how it is asked opens under it, the city with it.
		B.Commit(B.Item("who.ask"), true)
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "who.askChannel", "who.askInTowns" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn with asking on") end
		end
	end)
end

-- ------------------------------------------------------------------ 6
do
	local scenario = "menu-holdback: where my own reminders appear is on My own buffs, what widens consumables under their switch"
	with(scenario, "MAGE", "self", function(ns, UI)
		local own = ns.db.profile.ownBuffs
		for _, path in ipairs({ "who.ownCities", "who.ownDungeons" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn") end
		end
		for _, on in ipairs({ false, true }) do
			own.itemsInDungeons = on
			ns.RefreshOptionsDisplay()
			for _, path in ipairs({ "who.ownFoodOutside", "when.battleItems" }) do
				if UI.RowShown(path) ~= on then
					fail(scenario, ("%s is %s with Consumables only %s"):format(path, on and "away" or "drawn", on and "on" or "off"))
				end
			end
		end
		local at = UI.Where("when.battleItems")
		if at.sec.key ~= "self.use" then fail(scenario, "the battleground's consumables are in " .. tostring(at.sec.key)) end
		-- What holds the reminders back in a city calls the cities' switch what it is called.
		local cities = ns.WindowBind.Text(ns.WindowBind.Item("who.ownCities"), "name")
		local real = IsResting
		IsResting = function() return true end
		own.inCities = false
		local said = table.concat(ns.MyselfLines(GetTime()), "\n")
		IsResting = real
		if not said:find(cities, 1, true) then
			fail(scenario, "in a city the page does not name " .. cities .. ": " .. said)
		end
	end)
end

-- ------------------------------------------------------------------ 7
do
	local scenario = "menu-holdback: search finds the battleground switches by a player's own words"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		ns.db.profile.speech.enabled = true
		ns.RefreshOptionsDisplay()
		for _, case in ipairs({ { "pvp", "when.battleTeam" }, { "pvp", "who.quietInInstances" }, { "yell", "when.battleSpeak" } }) do
			local hit = false
			for _, entry in ipairs(ns.WindowSearch.Find(case[1], UI.SearchEntries(), 50)) do
				hit = hit or entry.ref.path == case[2]
			end
			if not hit then fail(scenario, ("%q does not find %s"):format(case[1], case[2])) end
		end
	end)
end
