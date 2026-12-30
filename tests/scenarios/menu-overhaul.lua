-- The options menu's task-based hierarchy: Home, Buffing, Myself, The prompt, Words,
-- Fight and Extras, and Profiles and Help fixed at the foot. Each module has its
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
		local want = "general who people quiet click appearance extras self combat services pet achievements profiles diagnostics"
		if got ~= want then fail(scenario, "the sidebar reads " .. got) end
		-- The rail: seven sections, Profiles and Help at the foot, every page in one of them.
		local rail, foot = {}, {}
		for _, sec in ipairs(ns.WindowLayout.rail) do
			rail[#rail + 1] = sec.title .. ": " .. table.concat(ns.WindowUI.SectionPages(sec), " ")
			if sec.foot then foot[#foot + 1] = sec.key end
		end
		local expected = "Home: general / Buffing: people who quiet / Myself: self pet / The prompt: appearance / Words: click / Fight: combat"
			.. " / Extras: extras services achievements / Profiles: profiles / Help: diagnostics"
		if table.concat(rail, " / ") ~= expected then fail(scenario, "the rail reads " .. table.concat(rail, " / ")) end
		if table.concat(foot, " ") ~= "profiles help" then fail(scenario, "at the foot are " .. table.concat(foot, " ")) end
	end
	-- Only a hunter's pet is under Myself; anybody else's companion is an extra.
	ns = session(scenario, "MAGE")
	if ns and ns.WindowUI.SectionOf("pet").key ~= "extras" then
		fail(scenario, "a mage's companion is under " .. tostring(ns.WindowUI.SectionOf("pet").key))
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
			-- On, it stands in the short list alone; the search brings it out on the page.
			local row = UI.side.buttons[page]
			if not (row and row:IsShown() and row.moduleSwitch and row.moduleSwitch:IsShown()) then
				fail(scenario, switch .. " is not in the short list on " .. page)
			end
			-- Alone there, it says what the page is for a class the module has nothing for.
			local more = false
			for _, sec in ipairs(UI.Model(page).sections) do more = more or (sec.visible and not sec.def.lead) end
			if more and UI.RowShown(switch) then fail(scenario, switch .. " stands on " .. page .. " as well, with nothing to say") end
			if not UI.Reveal(switch) then fail(scenario, switch .. " is not visible on " .. page .. " when it is asked for") end
			ns.OpenOptions("general")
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
			-- Fight has its own head over them (FightPage.lua).
			local lead = sections[page == "combat" and 2 or 1]
			if not (lead and lead.key == page .. ".switch") then
				fail(scenario, page .. " does not lead with its module's own controls")
			end
		end
		local combat = ns.WindowLayout.pages.combat.sections[2].items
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
		if not UI.RowFor("appearance.combatActionOn").pill:IsVisible() then
			fail(scenario, "the Combat module's switch is hidden in Simple view")
		end
		ns.OpenOptions("services")
		if not UI.side.buttons.services.moduleSwitch:IsVisible() then
			fail(scenario, "Services is hidden in Simple view")
		end
	end
end

do
	local scenario = "menu-overhaul: the short list is headed by its section, and shut on Home"
	local ns = session(scenario, "MAGE")
	if ns then
		local UI = ns.WindowUI
		ns.SetMenuView("full")
		for page, title in pairs({ who = "Buffing", self = "Myself", appearance = "The prompt", click = "Words", pet = "Extras",
			profiles = "Profiles", diagnostics = "Help" }) do
			ns.OpenOptions(page)
			if not (UI.side.frame:IsShown() and UI.side.title:GetText() == title) then
				fail(scenario, ("on %s the list is headed %s, not %s"):format(page, tostring(UI.side.title:GetText()), title))
			end
		end
		-- Fight's cards take the list's room; its other parts have it.
		ns.OpenOptions("combat")
		if UI.side.frame:IsShown() then fail(scenario, "a list stands beside the fight cards") end
		UI.ShowSub("combat", "combat.rota")
		if not (UI.side.frame:IsShown() and UI.side.title:GetText() == "Fight") then fail(scenario, "Fight's other parts have no list") end
		local wide = UI.view.child:GetWidth()
		ns.OpenOptions("general")
		if UI.side.frame:IsShown() then fail(scenario, "Home has an empty list beside it") end
		if UI.view.child:GetWidth() ~= wide + UI.LIST then fail(scenario, "Home is not given the list's room") end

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
