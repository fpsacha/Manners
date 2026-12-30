-- The options window's rail of icons, the short list beside it, and the picture cards
-- (WindowRail.lua, WindowChrome.lua, WidgetsCards.lua). The pictures: menu-pictures.lua.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local realC, states = rawget(_G, "C_AddOns"), {}
	rawset(_G, "C_AddOns", {
		GetAddOnEnableState = function(folder) return states[folder] or 2 end,
		EnableAddOn = function(folder) states[folder] = 2 end,
		DisableAddOn = function(folder) states[folder] = 0 end,
	})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "C_AddOns", realC)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function listed(UI)
	local out = {}
	for _, b in ipairs(UI.side.subs) do
		if b:IsShown() then out[#out + 1] = b.name:GetText() end
	end
	return out
end

do
	local scenario = "menu-rail: a press opens the section, on the page it was left on"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("general")
		local function press(key)
			local b = UI.rail.buttons[key]
			b:GetScript("OnClick")(b)
		end
		press("buffing")
		if UI.page ~= "people" then fail(scenario, "Buffing opened " .. tostring(UI.page)) end
		ns.OpenOptions("quiet")
		press("fight")
		if UI.page ~= "combat" then fail(scenario, "Fight opened " .. tostring(UI.page)) end
		if not (UI.rail.buttons.fight.bar:IsShown() and not UI.rail.buttons.buffing.bar:IsShown()) then
			fail(scenario, "the section in view is not the one marked")
		end
		press("buffing")
		if UI.page ~= "quiet" then fail(scenario, "back on Buffing, it opened " .. tostring(UI.page)) end
	end)
end

do
	local scenario = "menu-rail: a page's own divisions are in the list the first time it opens"
	with(scenario, "PRIEST", function(ns, UI)
		-- The window's first opening starts the preview, which paints it twice.
		ns.OpenOptions("general")
		ns.Prompt:ExitTest()
		ns.OpenOptions("self")
		if #listed(UI) < 2 then fail(scenario, "My own buffs opened with " .. #listed(UI) .. " rows under its switch") end
		ns.OpenOptions("people")
		if #listed(UI) > 0 then fail(scenario, "People kept them") end
	end)
end

do
	local scenario = "menu-rail: a module that is off is grey in the rail and says so on its page"
	with(scenario, "PRIEST", function(ns, UI)
		ns.OpenOptions("combat")
		local b = UI.rail.buttons.fight
		if UI.RowShown("general.modulesCombat") then fail(scenario, "on, its page repeats the switch") end
		if b.name:GetText() ~= "Fight" then fail(scenario, "on, the rail says " .. tostring(b.name:GetText())) end
		_G.MannersAPI:SetModuleEnabled("combat", false)
		UI.Refresh()
		if b.name:GetText() ~= "Fight: off" or not b.icon:IsDesaturated() then
			fail(scenario, "off, the rail says " .. tostring(b.name:GetText()))
		end
		if not (UI.RowShown("general.modulesCombat") and UI.RowShown("general.modulesCombatReload")) then
			fail(scenario, "off, its page has no switch or no Reload now")
		end
		if not UI.view.scene.grey then fail(scenario, "off, its scene keeps its colours") end
		if UI.side.buttons.combat.name:GetText() ~= "Turned off" then
			fail(scenario, "off, the list says " .. tostring(UI.side.buttons.combat.name:GetText()))
		end
	end)
end

do
	local scenario = "menu-rail: the list says how each page is set, and follows a change"
	with(scenario, "MAGE", function(ns, UI)
		local p = ns.db.profile
		p.sources.owed, p.sources.group, p.sources.strangers = true, true, true
		ns.OpenOptions("who")
		local function says(id) return UI.side.buttons[id].sub:IsShown() and UI.side.buttons[id].sub:GetText() or nil end
		local function want(id, text)
			if says(id) ~= text then fail(scenario, ("%s says %s, not %s"):format(id, tostring(says(id)), text)) end
		end
		want("people", "Everyone near me")
		want("quiet", "Never")
		p.sources.strangers, p.filters.quietInTowns, p.filters.quietInInstances = false, true, true
		UI.Refresh()
		want("people", "Buffed me, My group")
		want("quiet", "Rules on: 2")
		p.sources.owed, p.sources.group = false, false
		UI.Refresh()
		want("people", "Nobody")
		-- A dropdown's page says what is picked, in its own words.
		local first = UI.PageState("who")
		local pick
		for _, choice in ipairs(ns.WindowBind.Values(UI.Item("who.choice"))) do
			if choice[1] ~= ns.WindowBind.Value(UI.Item("who.choice")) then pick = choice[1] end
		end
		if first == nil or pick == nil then fail(scenario, "SKIPPED -- Buffs I give says nothing, or has one choice") return end
		want("who", first)
		p.buff.choice = pick
		UI.Refresh()
		if says("who") == first or says("who") == nil then fail(scenario, "another buff picked, Buffs I give still says " .. tostring(says("who"))) end
		-- A choice's words in brackets are for its own page.
		for _, text in ipairs({ first, says("who") }) do
			if text:find("(", 1, true) then fail(scenario, "Buffs I give says " .. text) end
		end
	end)
end

do
	local scenario = "menu-rail: a card is its switch, and one that means nothing for the class is not drawn"
	with(scenario, "MAGE", function(ns, UI)
		ns.db.profile.sources.group = true
		ns.OpenOptions("people")
		local row = UI.RowFor("who.group")
		if #row.shown ~= 3 then fail(scenario, "a mage has " .. #row.shown .. " cards") return end
		local card = row.cards[2]
		card:GetScript("OnClick")(card)
		if ns.db.profile.sources.group ~= false then fail(scenario, "a press on My party and raid did not turn it off") end
		card:GetScript("OnClick")(card)
		if ns.db.profile.sources.group ~= true then fail(scenario, "a second press did not turn it on again") end
	end)
	with(scenario, "WARRIOR", function(ns, UI)
		ns.OpenOptions("people")
		local row = UI.RowFor("who.group")
		if not UI.Hidden(UI.Item("who.strangers")) then return end -- a shout that reaches them, on another client
		if #row.shown ~= 2 or row.cards[3]:IsShown() then fail(scenario, "a warrior is drawn the Passers-by card") end
	end)
end

do
	local scenario = "menu-rail: Services counts independent offers even with chat off and remembers what is waiting"
	with(scenario, "MAGE", function(ns, UI)
		local p = ns.db.profile
		p.sources.asked, p.sources.courtesyTarget = false, true
		p.sources.courtesyRefresh, p.sources.courtesyPortals = false, false
		p.services = { water = { enabled = true }, healthstone = { enabled = true } }
		ns.OpenOptions("extras")
		local row = UI.Model("extras").sections[1].entries[1].row
		local card
		for _, c in ipairs(row.cards) do if c.page == "services" then card = c end end
		if not card then return fail(scenario, "Services has no card for a mage") end
		local function check(want)
			row:Refresh()
			if card.line:GetText() ~= want then fail(scenario, "expected " .. want .. ", saw " .. tostring(card.line:GetText())) end
		end
		check("On: 1")
		p.sources.courtesyTarget = false
		check("Waiting for the switch at the top")
		p.sources.asked = true
		check("On: 1")
		p.sources.courtesyTarget = true
		check("On: 2")
	end)
	with(scenario, "WARLOCK", function(ns, UI)
		if not ns.Courtesy.SetFireShield then return end
		ns.db.profile.sources.asked = false
		ns.Courtesy.SetFireShield(true)
		ns.OpenOptions("extras")
		if UI.PageState("services") ~= "On: 1" then fail(scenario, "Fire Shield alone did not count") end
	end)
end

do
	local scenario = "menu-rail: a module's card says when a reload waits"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("extras")
		local row = UI.Model("extras").sections[1].entries[1].row
		local card, plain
		for _, c in ipairs(row.cards) do
			if c.page == "pet" then card = c elseif c.page == "achievements" then plain = c end
		end
		if not (card and plain) then fail(scenario, "Extras has no card for the companion or the achievements") return end
		-- On, how it is set; without a setting to name, what it is.
		if card.line:GetText() ~= "Nothing picked yet" then fail(scenario, "Pets says " .. tostring(card.line:GetText())) end
		if plain.line:GetText() ~= "Small goals for good manners." then fail(scenario, "Achievements says " .. tostring(plain.line:GetText())) end
		card:GetScript("OnClick")(card)
		UI.Refresh()
		if not _G.MannersAPI:ModulePending("pets") then fail(scenario, "the card asked for no change") return end
		if not (card.line:GetText() or ""):find("reload", 1, true) then
			fail(scenario, "a change waits and Pets says " .. tostring(card.line:GetText()))
		end
	end)
end

do
	local scenario = "menu-rail: a module with nothing for the class still says what it is"
	with(scenario, "ROGUE", function(ns, UI)
		ns.OpenOptions("combat")
		local others
		for _, sec in ipairs(UI.Model("combat").sections) do others = others or (sec.visible and not sec.def.lead) end
		if others then return end -- an action of its own, on another client
		if not UI.RowShown("general.modulesCombat") then fail(scenario, "In a fight is an empty page for a rogue") end
	end)
	with(scenario, "ROGUE", function(ns, UI)
		-- Every other section taken away, so the rule is held on every client.
		for _, sec in ipairs(ns.WindowLayout.pages.combat.sections) do
			if not sec.lead then sec.items = {} end
		end
		ns.OpenOptions("combat")
		if not UI.RowShown("general.modulesCombat") then fail(scenario, "with nothing on it, In a fight is an empty page") end
	end)
end
