-- The options menu's task-based hierarchy: Home, Buffing, The prompt, Optional
-- modules, and Profiles and Diagnostics fixed at the foot. Each module has its
-- page in the sidebar, loaded or not, leading with its own switch, and the
-- short view still exposes the switches with their explanations.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function session(scenario, class)
	Mock.reset()
	Mock.class = class or "HUNTER"
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Prompt:ExitTest()
	return ns
end

do
	local scenario = "menu-overhaul: sidebar categories group pages by task"
	local ns = session(scenario)
	if ns then
		local ids = {}
		for _, group in ipairs(ns.WindowLayout.groups) do
			for _, id in ipairs(group) do ids[#ids + 1] = id end
		end
		local got = table.concat(ids, " ")
		local want = "general who people when quiet click appearance self combat services pet achievements profiles diagnostics"
		if got ~= want then fail(scenario, "the sidebar reads " .. got) end
		local labels = ns.WindowLayout.groupLabels or {}
		local expected = {
			[2] = "Buffing", [3] = "The prompt", [4] = "Optional modules",
		}
		for group, text in pairs(expected) do
			if labels[group] ~= text then
				fail(scenario, ("group %d reads %s, not %s"):format(group, tostring(labels[group]), text))
			end
		end
		local modules = ns.WindowLayout.groups[4] or {}
		if table.concat(modules, " ") ~= "self combat services pet achievements" then
			fail(scenario, "module pages are outside the Optional modules group: " .. table.concat(modules, " "))
		end
		local fixed = ns.WindowLayout.groups[ns.WindowLayout.fixedGroup or 0] or {}
		if table.concat(fixed, " ") ~= "profiles diagnostics" then
			fail(scenario, "Profiles and Diagnostics are not the fixed group at the foot: " .. table.concat(fixed, " "))
		end
	end
end

local MODULE_PAGES = { combat = "Combat", self = "MyBuffs", services = "Services", pet = "Pets", achievements = "Achievements" }

do
	local scenario = "menu-overhaul: module switches live on their own page"
	local ns = session(scenario)
	if ns then
		local UI = ns.WindowUI
		for page, name in pairs(MODULE_PAGES) do
			local switch = "general.modules" .. name
			ns.OpenOptions(page)
			if UI.PageOf(switch) ~= page then
				fail(scenario, switch .. " is not mapped to the " .. page .. " page")
			end
			if not UI.RowShown(switch) then fail(scenario, switch .. " is not visible on " .. page) end
			local module = ns.WindowLayout.modules and ns.WindowLayout.modules[page]
			if not (module and module.switch == switch) then
				fail(scenario, page .. "'s sidebar row has no switch for " .. switch)
			end
		end
		ns.OpenOptions("general")
		if UI.RowShown("general.modulesCombat") or UI.RowShown("general.modulesServices") then
			fail(scenario, "Home still holds module switches")
		end
	end
end

do
	local scenario = "menu-overhaul: a module's state, Cancel change and Reload now lead its own page"
	local ns = session(scenario)
	if ns then
		for page in pairs(MODULE_PAGES) do
			local sections = ns.WindowLayout.pages[page].sections
			if not (sections[1] and sections[1].key == page .. ".switch") then
				fail(scenario, page .. " does not lead with its module's own controls")
			end
		end
		local combat = ns.WindowLayout.pages.combat.sections[1].items
		local joined = {}
		for _, item in ipairs(combat) do joined[#joined + 1] = type(item) == "table" and item[1] or item end
		if table.concat(joined, " ") ~= "general.modulesCombat general.modulesCombatHelp general.modulesCombatState general.modulesCombatCancel general.modulesCombatReload" then
			fail(scenario, "the Combat page leads with " .. table.concat(joined, " "))
		end
	end
end

do
	local scenario = "menu-overhaul: the module pages stay available in Simple view"
	local ns = session(scenario)
	if ns then
		local UI = ns.WindowUI
		ns.db.profile.menuView = "simple"
		ns.OpenOptions("combat")
		UI.Refresh()
		for page in pairs(MODULE_PAGES) do
			if not (UI.visiblePages or {})[page] then
				fail(scenario, page .. " leaves the sidebar in Simple view")
			end
		end
		if not UI.RowShown("general.modulesCombat") then
			fail(scenario, "the Combat module's switch is hidden in Simple view")
		end
		ns.OpenOptions("services")
		if not UI.RowShown("general.modulesServices") then
			fail(scenario, "Services is hidden in Simple view")
		end
	end
end

do
	local scenario = "menu-overhaul: sidebar category labels paint above their groups"
	local ns = session(scenario, "MAGE")
	if ns then
		local UI = ns.WindowUI
		ns.SetMenuView("full")
		ns.OpenOptions("general")
		local labels = UI.side and UI.side.labels or {}
		for _, group in ipairs({ 2, 3, 4 }) do
			local label = labels[group]
			if not (label and label:IsShown() and (label:GetText() or "") ~= "") then
				local visible = {}
				for _, id in ipairs(ns.WindowLayout.groups[group] or {}) do
					visible[#visible + 1] = id .. "=" .. tostring((UI.visiblePages or {})[id])
				end
				fail(scenario, ("category label %d is not painted (exists=%s, shown=%s, text=%s, pages=%s)")
					:format(group, tostring(label ~= nil), tostring(label and label:IsShown()),
						tostring(label and label:GetText()),
						table.concat(visible, ",")))
			end
		end

		do
			local scenario = "menu-overhaul: disabled modules keep their descriptions visible"
			Mock.reset()
			Mock.class = "MAGE"
			local ns = load(scenario, true)
			if ns then
				drive(scenario, ns)
				ns.Prompt:ExitTest()
				local UI = ns.WindowUI
				for page, name in pairs(MODULE_PAGES) do
					ns.OpenOptions(page)
					local path = "general.modules" .. name .. "Help"
					-- My own buffs and Achievements say it under their titles, once.
					local said = page == "self" or page == "achievements"
					if UI.RowShown(path) == said then
						fail(scenario, path .. (said and " says the page's own line again" or " disappears when its module is off"))
					end
					local blurb = UI.Model(page).blurb
					if said and not (blurb and blurb:IsShown() and (blurb:GetText() or "") ~= "") then
						fail(scenario, page .. " says nothing of what the module does")
					end
				end
			end
		end
	end
end
