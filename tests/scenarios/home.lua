-- Home, "Your prompt" (Options/Window/Layout.lua's general page,
-- Options/Window/WidgetsHome.lua, Options/Shared.lua's PromptNow, NextLine and
-- PressLine): the card of who the prompt is on with the spell's icon and why,
-- what waits behind it, Show a sample and Move beside that line, and the
-- folds under it. With nobody on the prompt the card says why and carries the
-- one button that helps. The header keeps the switch and Snooze only. What it
-- says of a first run, a fight, a city and a group shared with somebody is in
-- tests/scenarios/third-page-home.lua.
--
-- Every scenario name starts with "home:" so the mutations in
-- tests/mutations/home.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load = H.fail, H.load

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

local function text(fs) return fs and fs.GetText and fs:GetText() or nil end

-- One session as `class` with the window opened on Home and no preview up;
-- body(ns, UI); the fight and the snooze put away however it ends.
local function with(scenario, class, body, asking)
	Mock.reset()
	Mock.class = class or "MAGE"
	local ns = load(scenario)
	if not ns then return end
	local ok, err = pcall(function()
		H.freshPrompt(ns, scenario)
		ns.Guard("probe", ns.ProbeCapabilities)
		-- Set up already, but for the scenario about the questions themselves.
		if not asking then ns.db.profile.firstRun = "answered" end
		ns.OpenOptions("general", true)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	ns.StopSnooze(true)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function card(UI) return UI.RowFor("general.promptNow") end

-- ------------------------------------------------------------------ the page
do
	local scenario = "home: the page is titled Your prompt, with the folds under the card and nothing in the header but the switch and Snooze"
	with(scenario, "MAGE", function(ns, UI)
		local layout = ns.WindowLayout
		local page = layout.pages.general
		local function head()
			local m = UI.Model("general")
			return tostring(text(m.title))
		end
		if ns.QuickSetup.Asking() and head() ~= ns.L["Welcome to Manners"] then
			fail(scenario, "asking, Home is headed " .. head())
		end
		if page.subpages then fail(scenario, "Home still has tabs over it") end
		local keys = {}
		for _, sec in ipairs(page.sections) do keys[#keys + 1] = sec.key end
		if table.concat(keys, " ") ~= "general.firstRun general.now general.press general.next general.lead general.moduleChooser general.key general.ledger general.minimap general.support" then
			fail(scenario, "Home's sections are " .. table.concat(keys, " "))
		end
		for _, sec in ipairs(page.sections) do
			-- The modules' chooser stands open: it is there only while it waits.
			if sec.key == "general.moduleChooser" then
				if sec.fold then fail(scenario, "the modules' chooser is shut in a fold") end
			elseif sec.key ~= "general.now" and sec.key ~= "general.press" and sec.key ~= "general.next" and sec.key ~= "general.lead" then
				if not sec.fold then fail(scenario, sec.key .. " is not a fold") end
			end
		end
		if layout.header.preview or layout.header.move then fail(scenario, "the header still places Show a sample or Move") end
		if UI.header.preview or UI.header.move then fail(scenario, "the header still draws Show a sample or Move") end
		for _, path in ipairs({ "general.previewStart", "general.moveToggle", "general.promptNow" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn on Home") end
		end
		-- The new profile's questions open their fold once, then it is the player's.
		if ns.QuickSetup.Asking() then
			if not UI.State().open["general.firstRun"] then fail(scenario, "Quick setup did not open by itself the first time") end
			UI.State().open["general.firstRun"] = nil
			ns.RefreshOptionsDisplay()
			if UI.State().open["general.firstRun"] then fail(scenario, "Quick setup opened again after it was shut") end
		else
			fail(scenario, "SKIPPED -- a new profile is not asked")
		end
		-- Each fold's summary.
		local summaries = {
			["general.firstRun"] = ns.L["Who I buff and what I say"], ["general.key"] = ns.L["No key set"],
			-- Today's favours, not the title again in other words, and whether Manners
			-- writes in the chat.
			["general.ledger"] = ns.Ledger.Headline(), ["general.minimap"] = ns.L["Messages on"],
			["general.support"] = ns.L["Version %s"]:format(tostring(ns.BUILD)),
		}
		for key, want in pairs(summaries) do
			local sec = UI.Model("general").sections
			for _, s in ipairs(sec) do
				if s.key == key and s.visible and s.button and text(s.button.summary) ~= want then
					fail(scenario, key .. " says " .. tostring(text(s.button.summary)) .. " at its right, not " .. want)
				end
			end
		end
		ns.db.profile.silentChat = true
		ns.RefreshOptionsDisplay()
		for _, s in ipairs(UI.Model("general").sections) do
			if s.key == "general.minimap" and text(s.button.summary) ~= ns.L["Messages hidden"] then
				fail(scenario, "silenced, the chat's fold says " .. tostring(text(s.button.summary)))
			end
		end
		ns.db.profile.silentChat = false
		-- Answered: the page is titled by what it shows.
		ns.QuickSetup.FinishFirstRun(false)
		if head() ~= ns.L["Your prompt"] then fail(scenario, "set up, Home is headed " .. head()) end
	end, true)
end

-- ------------------------------------------------------------------ the card
do
	local scenario = "home: pet care and thank you keep their names on the prompt and in the waiting line"
	with(scenario, "MAGE", function(ns)
		H.owe(ns, "Zora Zeal")
		ns.addon:Tick()
		local showing = ns.Prompt:Showing()
		if not showing then return fail(scenario, "SKIPPED -- nobody is on the prompt") end
		for _, reason in ipairs({ "care", "bond", "thank" }) do
			local label = reason == "thank" and ns.L["Thank you"] or ns.L["Pet care"]
			showing.reason = reason
			ns.Prompt.state.pickedFrom = { showing, { name = "Other", reason = reason } }
			local now = ns.OptionsPage.RightNow()
			if not now:find(label, 1, true) or now:find("passer-by", 1, true) then fail(scenario, reason .. " says " .. now) end
			local nextLine = ns.OptionsPage.NextLine()
			if nextLine ~= ns.L["Next: %s"]:format(label .. " (1)") then fail(scenario, reason .. " next says " .. tostring(nextLine)) end
		end
	end)
end

do
	local scenario = "home: the card names who the prompt is on, their spell and why, and what waits behind"
	with(scenario, "MAGE", function(ns, UI)
		H.owe(ns, "Zora Zeal")
		H.owe(ns, "Yuri Yew")
		ns.addon:Tick()
		local showing = ns.Prompt:Showing()
		if not showing then
			fail(scenario, "SKIPPED -- nobody is on the prompt")
			return
		end
		local row = card(UI)
		if not (row and row.box) then
			fail(scenario, "Home has no card")
			return
		end
		local who = tostring(showing.display or showing.short or showing.name)
		-- The prompt itself, drawn as it is worn: the person, and why, in its own words.
		local lines = row.box.lines
		local function plain(fs) return (tostring(text(fs)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
		if plain(lines.name) ~= who then fail(scenario, "the card names " .. plain(lines.name) .. ", the prompt is on " .. who) end
		if plain(lines.reason) ~= ns.Prompt:ReasonText(showing) then
			fail(scenario, "the card's reason reads " .. plain(lines.reason) .. " for " .. tostring(showing.reason))
		end
		if text(row.why) ~= ns.L["This is on your screen now."] then fail(scenario, "the card says beside it " .. tostring(text(row.why))) end
		if row.reason:IsShown() or row.action:IsShown() then fail(scenario, "the empty card's reason and button show over a person") end
		local next = text(UI.RowFor("general.nextNote").text)
		if not (next and next:find(ns.L["Next: %s"]:format(""), 1, true)) then
			fail(scenario, "the line under the card reads " .. tostring(next))
		else
			-- The people behind the one on the prompt, counted by the kind of each.
			local waiting = 0
			for _, entry in ipairs(ns.Prompt.state.pickedFrom or {}) do
				if entry.name ~= showing.name then waiting = waiting + 1 end
			end
			local said = 0
			for n in next:gmatch("%((%d+)%)") do said = said + tonumber(n) end
			if said ~= waiting or waiting == 0 then
				fail(scenario, ("the line counts %d waiting where %d are: %s"):format(said, waiting, next))
			end
		end
		-- The blurb under the title says what the next press does.
		local press = ns.OptionsPage.PressLine()
		if press ~= ns.L["Your next press returns a buff."] and press ~= ns.L["Your next press goes to the person on the card."] then
			fail(scenario, "the press line reads " .. press)
		end
		-- A sample is a sample: its own words, no person.
		ns.Prompt:ToggleTest()
		ns.RefreshOptionsDisplay()
		if text(row.why) ~= ns.L["This is a sample; nothing is cast."] then fail(scenario, "a preview reads " .. tostring(text(row.why))) end
		if text(UI.RowFor("general.previewStart").button.label) ~= ns.L["Hide the sample"] then
			fail(scenario, "with a preview up, the button reads " .. tostring(text(UI.RowFor("general.previewStart").button.label)))
		end
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		if text(UI.RowFor("general.previewStart").button.label) ~= ns.L["Show a sample"] then
			fail(scenario, "with no preview, the button reads " .. tostring(text(UI.RowFor("general.previewStart").button.label)))
		end
	end)
end

-- ------------------------------------------------------------------ nobody on it
do
	local scenario = "home: with nobody on the prompt the card says why and has the one button that helps"
	with(scenario, "MAGE", function(ns, UI)
		local L = ns.L
		local row = card(UI)
		-- Snoozed: Stop snoozing, which ends it.
		ns.addon:HandleSlash("snooze 15")
		ns.RefreshOptionsDisplay()
		local _, line = ns.LauncherState()
		if text(row.reason) ~= line then fail(scenario, "snoozed, the card says " .. tostring(text(row.reason)) .. ", not " .. tostring(line)) end
		if not row.action:IsShown() or text(row.action.label) ~= L["Stop snoozing"] then
			fail(scenario, "snoozed, the card's button reads " .. tostring(text(row.action.label)))
		end
		press(row.action)
		if ns.SnoozeLeft() then fail(scenario, "the card's button did not end the snooze") end
		-- Off: Turn Manners on, which turns it on.
		ns.db.profile.enabled = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		if text(row.action.label) ~= L["Turn Manners on"] then
			fail(scenario, "off, the card's button reads " .. tostring(text(row.action.label)) .. " (" .. tostring(select(8, ns.LauncherState())) .. ", " .. tostring(ns.OptionsPage.PromptNow().action) .. ")")
		end
		press(row.action)
		if ns.db.profile.enabled ~= true then fail(scenario, "the card's button did not switch Manners on") end
		-- Nothing about: Why is it empty?, which goes to Diagnostics.
		ns.Prompt:ApplyTarget(nil)
		ns.Prompt:GetButton():Hide()
		ns.RefreshOptionsDisplay()
		if ns.Prompt:Showing() then
			fail(scenario, "SKIPPED -- the prompt would not empty")
			return
		end
		if text(row.action.label) ~= L["Why is it empty?"] then fail(scenario, "with nobody about the card's button reads " .. tostring(text(row.action.label))) end
		press(row.action)
		if UI.page ~= "diagnostics" then fail(scenario, "Why is it empty? went to " .. tostring(UI.page)) end
		-- Unlocked: Lock it, which locks.
		ns.OpenOptions("general", true)
		ns.db.profile.prompt.locked = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		if text(row.action.label) ~= L["Lock it"] then fail(scenario, "unlocked, the card's button reads " .. tostring(text(row.action.label))) end
		if UI.RowShown("general.moveToggle") then fail(scenario, "Move is drawn beside Lock it") end
		press(row.action)
		if ns.db.profile.prompt.locked ~= true then fail(scenario, "the card's Lock it did not lock") end
	end)
end

-- ------------------------------------------------------------------ the strip
do
	local scenario = "home: the strip leaves the reason to the card on Home and says it on other pages"
	with(scenario, "MAGE", function(ns, UI)
		ns.addon:HandleSlash("snooze 15")
		ns.RefreshOptionsDisplay()
		if UI.strip.line then fail(scenario, "Home's strip repeats the card: " .. tostring(UI.strip.line)) end
		ns.OpenOptions("who", true)
		if not UI.strip.line then fail(scenario, "People's strip does not say the snooze") end
	end)
end

-- ------------------------------------------------------------------ a fight
do
	local scenario = "home: in a fight the strip says why Move is greyed, and the combat pages say why theirs is"
	with(scenario, "MAGE", function(ns, UI)
		H.owe(ns, "Zora Zeal")
		ns.addon:Tick()
		if not ns.Prompt:Showing() then
			fail(scenario, "SKIPPED -- nobody is on the prompt")
			return
		end
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		local move = UI.RowFor("general.moveToggle")
		if not (move and move.button and not move.button:IsEnabled()) then fail(scenario, "Move can be pressed in a fight") end
		local why = ns.L["In a fight: what is greyed here comes back when it ends."]
		if not tostring(UI.strip.combat):find(why, 1, true) then
			fail(scenario, "nothing says why: " .. tostring(UI.strip.combat))
		end
		Mock.inCombat = false
		ns.RefreshOptionsDisplay()
		if UI.strip.combat then fail(scenario, "the reason stayed after the fight") end
		-- Look's Move, greyed in a fight, has its reason under it.
		local offNotes = ns.WindowLayout.offNotes
		for _, path in ipairs({ "appearance.move", "appearance.combatActionMove" }) do
			local note = offNotes[path]
			if type(note) == "function" then note = note() end
			if type(note) ~= "string" or note == "" then fail(scenario, path .. " has no reason when it is greyed") end
		end
		Mock.inCombat = true
		local note = offNotes["appearance.combatActionMove"]()
		if note ~= ns.L["Available after the fight."] then fail(scenario, "the combat cards' Move says " .. tostring(note) .. " in a fight") end
		Mock.inCombat = false
	end)
end
