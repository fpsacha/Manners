-- The options menu's structure: Home; Buffing (Buffs I give, People, When I hold
-- back); Words and emotes, Prompt look; the optional modules, each with its own
-- switch at the right of its row; Profiles and Diagnostics fixed at the foot. The
-- page ids of pages that went (skip, modules, fight, when) open the page that has their controls now, and the
-- old names stay search words. A module's switch, Reload pending, Cancel change
-- and Reload now are on its own page and in the sidebar; nothing reloads by
-- itself, and a loaded module waits for a fight's end.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class`, everything put back.
local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local realReload, realC = ReloadUI, rawget(_G, "C_AddOns")
	local reloads = 0
	-- Every module folder is enabled and loaded; the game's switch is a table.
	local states = {}
	rawset(_G, "C_AddOns", {
		GetAddOnEnableState = function(folder) return states[folder] or 2 end,
		EnableAddOn = function(folder) states[folder] = 2 end,
		DisableAddOn = function(folder) states[folder] = 0 end,
	})
	ReloadUI = function() reloads = reloads + 1 end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.OpenOptions("general")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, function() return reloads end)
		Mock.inCombat = false
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	ReloadUI = realReload
	rawset(_G, "C_AddOns", realC)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "menu-structure: the sidebar's groups and the pages' names"
	with(scenario, "MAGE", function(ns)
		local layout = ns.WindowLayout
		local want = { "general", "who people quiet", "click appearance", "extras self combat services pet achievements", "profiles diagnostics" }
		for g, group in ipairs(layout.groups) do
			if table.concat(group, " ") ~= want[g] then
				fail(scenario, ("group %d is %s, not %s"):format(g, table.concat(group, " "), tostring(want[g])))
			end
		end
		local titles = {}
		for _, id in ipairs({ "general", "who", "people", "quiet", "click", "appearance", "self", "combat", "services", "pet", "achievements" }) do
			titles[#titles + 1] = layout.pages[id].title
		end
		local expected = "Home, Buffs I give, People, When I hold back, Words and emotes, Prompt look, My own buffs, In a fight, Services, My companion, Achievements"
		if table.concat(titles, ", ") ~= expected then fail(scenario, "the titles read " .. table.concat(titles, ", ")) end
	end)
end

do
	local scenario = "menu-structure: a page that went opens the page that has its controls"
	with(scenario, "MAGE", function(ns)
		for old, new in pairs({ skip = "people", modules = "general", fight = "combat", when = "who" }) do
			ns.OpenOptions(old)
			if ns.OptionsTab() ~= new then
				fail(scenario, ("OpenOptions(%q) opened %s, not %s"):format(old, tostring(ns.OptionsTab()), new))
			end
		end
	end)
end

do
	local scenario = "menu-structure: the old page names are search words for the new pages"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("people")
		local entries = UI.SearchEntries()
		for query, page in pairs({ ["who to skip"] = "people", ["quiet times"] = "quiet", ["places"] = "quiet", ["what i say"] = "click", ["when to offer"] = "who",
			["favours and top-ups"] = "who", ["top-ups and favours"] = "people", ["never offer"] = "people" }) do
			local found = ns.WindowSearch.Find(query, entries, 50)
			local any = false
			for _, hit in ipairs(found) do
				if hit.ref and hit.ref.page == page then any = true end
			end
			if not any then fail(scenario, ("%q finds nothing on %s"):format(query, page)) end
		end
	end)
end

do
	local scenario = "menu-structure: a module's switch asks for a change, Reload pending shows, Cancel puts it back, nothing reloads"
	with(scenario, "MAGE", function(ns, UI, reloads)
		local api = _G.MannersAPI
		ns.OpenOptions("combat")
		local button = UI.side.buttons.combat
		if not (button and button.moduleSwitch) then fail(scenario, "In a fight's sidebar row has no switch") return end
		if api:ModulePending("combat") then fail(scenario, "a fresh session has a change pending") end
		-- A press on the row's switch asks for the change and marks it pending.
		button.moduleSwitch:GetScript("OnClick")(button.moduleSwitch)
		if not api:ModulePending("combat") then fail(scenario, "the switch did not ask for the change") end
		UI.Refresh()
		if not button.moduleSwitch.pending then fail(scenario, "Reload pending is not shown on the row") end
		if not UI.RowShown("general.modulesCombatCancel") or not UI.RowShown("general.modulesCombatReload") then
			fail(scenario, "Cancel change and Reload now are not on the module's page while a change waits")
		end
		if not UI.RowShown("general.modulesCombatState") then fail(scenario, "the state line is not on the module's page") end
		if reloads() ~= 0 then fail(scenario, "asking for the change reloaded the UI") end
		-- A second press takes it back.
		button.moduleSwitch:GetScript("OnClick")(button.moduleSwitch)
		if api:ModulePending("combat") then fail(scenario, "a second press did not cancel the change") end
		if reloads() ~= 0 then fail(scenario, "cancelling reloaded the UI") end
		-- Cancel change on the page does the same.
		api:SetModuleEnabled("combat", false)
		if not api:ModulePending("combat") then fail(scenario, "SetModuleEnabled left nothing pending") end
		if not api:CancelModuleChange("combat") or api:ModulePending("combat") then
			fail(scenario, "CancelModuleChange did not put the module back")
		end
	end)
end

do
	local scenario = "menu-structure: a loaded module's switch and Cancel change wait for the fight's end"
	with(scenario, "MAGE", function(ns, UI)
		local api = _G.MannersAPI
		api:SetModuleEnabled("combat", false)
		Mock.inCombat = true
		if api:CancelModuleChange("combat") then fail(scenario, "Cancel change ran in a fight") end
		if not api:ModulePending("combat") then fail(scenario, "the change was undone in a fight") end
		ns.OpenOptions("combat")
		UI.Refresh()
		local button = UI.side.buttons.combat
		if button.moduleSwitch:IsEnabled() then fail(scenario, "the row's switch is live in a fight") end
		Mock.inCombat = false
		if not api:CancelModuleChange("combat") then fail(scenario, "Cancel change did not run after the fight") end
	end)
end

do
	local scenario = "menu-structure: Help stands at the foot of the rail, the rest from the top"
	with(scenario, "MAGE", function(ns, UI)
		UI.Refresh()
		local function at(key)
			local points = UI.rail.buttons[key].points or {}
			return points[#points]
		end
		if at("help")[1] ~= "BOTTOM" then fail(scenario, "Help hangs from " .. tostring(at("help")[1])) end
		-- Profiles is at the foot too, over Help.
		if at("profiles")[1] ~= "BOTTOM" or at("profiles")[5] <= at("help")[5] then
			fail(scenario, "Profiles is not at the foot, over Help")
		end
		local last
		for _, key in ipairs({ "home", "buffing", "myself", "prompt", "words", "fight", "extras" }) do
			local p = at(key)
			if p[1] ~= "TOP" or last and p[5] >= last then fail(scenario, key .. " is not under the section before it") end
			last = p[5]
		end
	end)
end
