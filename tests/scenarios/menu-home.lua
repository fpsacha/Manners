-- Home, People and Top-ups and favours as they were put together again: the
-- modules' chooser open on Home while it waits, Offer held-back buffs again
-- under the card while there is one, a Reset on Chat and minimap's head while
-- something in it is changed; People as one list, the raid groups under My
-- party and raid and everything about passers-by under their own switch; and a
-- place rule or the mana floor said by the card and the Right now line, where
-- they said nobody was about.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "menu-home:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class`, every spell known, Home open in the full view,
-- everything put back.
local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local resting = rawget(_G, "IsResting")
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions("general")
		ns.Prompt:ExitTest()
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

local function section(UI, key)
	for _, sec in ipairs(UI.Model(key:match("^(%a+)%.")).sections) do
		if sec.key == key then return sec end
	end
	return nil
end

local function rowText(UI, path)
	local row = UI.RowFor(path)
	return row and row.text and row.text:GetText() or ""
end

local function plain(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- How many times `sentence` is on screen: in the strip, and in the open page's
-- rows.
local function timesSaid(UI, page, sentence)
	local n, want = 0, plain(sentence)
	if want == "" then return 0 end
	if UI.strip.line1:IsShown() and plain(UI.strip.line1:GetText()):find(want, 1, true) then n = n + 1 end
	for _, sec in ipairs(UI.Model(page).sections) do
		for _, e in ipairs(sec.entries) do
			if sec.visible and e.visible and UI.SectionOpen(sec) and e.row and e.row.text
				and plain(e.row.text:GetText()):find(want, 1, true) then
				n = n + 1
			end
		end
	end
	return n
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "menu-home: the modules' chooser stands open on Home while it waits, and only then"
	with(scenario, "MAGE", function(ns, UI)
		local api = _G.MannersAPI
		local real, open = api.ModuleWelcomeOpen, true
		api.ModuleWelcomeOpen = function() return open end
		local ok, err = pcall(function()
			for _, view in ipairs({ "full", "simple" }) do
				ns.SetMenuView(view)
				UI.State().open = {}
				open = true
				UI.Refresh()
				for _, path in ipairs({ "general.modulesWelcome", "general.modulesWelcomeDone" }) do
					if not UI.RowShown(path) then
						fail(scenario, path .. " is not drawn with the chooser waiting (" .. view .. " view)")
					end
				end
				local sec = section(UI, "general.moduleChooser")
				local lead = section(UI, "general.lead")
				if sec and sec.visible and lead.visible and not (sec.top < lead.top) then
					fail(scenario, "the chooser is not at the top of Home")
				end
				open = false
				UI.Refresh()
				if sec and sec.visible then fail(scenario, "the chooser stays once it is answered (" .. view .. " view)") end
			end
			ns.SetMenuView("full")
			-- It says what is on, while that is so, and where each is switched, and names no version.
			local states, realState = { combat = true, pets = true, mybuffs = true, services = true }, api.IsModuleEnabled
			api.IsModuleEnabled = function(_, id) return states[id] == true end
			local function says() return ns.WindowBind.Text(ns.WindowBind.Item("general.modulesWelcome"), "name") or "" end
			local ON = ns.L["Optional modules are on, all but Achievements. Choose which to use."]
			local text = says()
			if not text:find(ON, 1, true) or text:find("%d%.%d") then fail(scenario, "the chooser says " .. text) end
			for _, change in ipairs({ { "pets", false }, { "achievements", true } }) do
				local was = states[change[1]]
				states[change[1]] = change[2]
				if says():find(ON, 1, true) then fail(scenario, "with " .. change[1] .. " " .. tostring(change[2]) .. " it still says all are on but one") end
				if says() == "" then fail(scenario, "it says nothing") end
				states[change[1]] = was
			end
			api.IsModuleEnabled = realState
		end)
		api.ModuleWelcomeOpen = real
		if not ok then error(err, 0) end
	end)
end

-- ------------------------------------------------------------------ 2
do
	local scenario = "menu-home: a place rule that holds everybody back is what the card and the Right now line say"
	with(scenario, "MAGE", function(ns, UI)
		ns.Prompt:ApplyTarget(nil)
		ns.RefreshOptionsDisplay()
		if not (ns.OptionsPage.RightNow() or ""):find(ns.L["Right now: nobody to offer."], 1, true) then
			fail(scenario, "SKIPPED -- nobody about, and the line says " .. tostring(ns.OptionsPage.RightNow()))
			return
		end
		rawset(_G, "IsResting", function() return true end)
		ns.db.profile.filters.quietInTowns = true
		local rule = ns.L["Offer nothing in cities and inns"]
		local card = ns.OptionsPage.PromptNow()
		if not (card.kind == "empty" and card.held and card.reason:find(rule, 1, true)) then
			fail(scenario, "Home's card says " .. tostring(card.reason))
		end
		local line = ns.OptionsPage.RightNow() or ""
		if not line:find(rule, 1, true) then fail(scenario, "the Right now line says " .. line) end
		-- The rule's name is in gold, and the grey comes back after it.
		if line:find("|r[^|]") then fail(scenario, "the line loses its grey after the gold: " .. line) end
		-- In the window the strip says it, so the pages' own line does not.
		for page, path in pairs({ who = "who.rightNow", quiet = "when.rightNowPlaces" }) do
			ns.db.profile.filters.quietInTowns = false
			ns.OpenOptions(page)
			ns.Prompt:ExitTest()
			ns.RefreshOptionsDisplay()
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn on " .. page) end
			local sec = UI.Where(path).sec
			if UI.Model(page).sections[1] ~= sec then fail(scenario, path .. " does not open the page") end
			ns.db.profile.filters.quietInTowns = true
			ns.RefreshOptionsDisplay()
			local n = timesSaid(UI, page, ns.OptionsPage.PromptNow().reason)
			if n ~= 1 then fail(scenario, page .. " says the rule " .. n .. " times") end
		end
	end)
end

do
	local scenario = "menu-home: snoozed, Buffs I give says it once, and the line is back with the snooze over"
	with(scenario, "MAGE", function(ns, UI)
		ns.Prompt:ApplyTarget(nil)
		ns.OpenOptions("who")
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		local nobody = ns.L["Right now: nobody to offer."]
		if timesSaid(UI, "who", nobody) ~= 1 then
			fail(scenario, "SKIPPED -- nobody about, and Buffs I give says " .. timesSaid(UI, "who", nobody) .. " times "
				.. rowText(UI, "who.rightNow"))
			return
		end
		ns.StartSnooze(30)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		local card = ns.OptionsPage.PromptNow()
		if not card.held then fail(scenario, "snoozed, and nothing holds offers back: " .. card.reason) end
		local n = timesSaid(UI, "who", card.reason)
		if n ~= 1 then fail(scenario, "the snooze is said " .. n .. " times: " .. card.reason) end
		if not UI.strip.line then fail(scenario, "the strip says nothing of the snooze") end
		if UI.RowShown("who.rightNow") then fail(scenario, "Buffs I give keeps a line of its own: " .. rowText(UI, "who.rightNow")) end
		ns.StopSnooze(true)
		ns.Prompt:Refresh()
		if timesSaid(UI, "who", nobody) ~= 1 then fail(scenario, "the snooze over, and the line is not back") end
		-- The nameplates' line in the strip holds nobody back: both are said.
		local real = ns.LauncherState
		ns.LauncherState = function() return true, "plates off", 1, 0.82, 0, nil, nil, "plates" end
		ns.OpenOptions("who")
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		local kind, shown, says = UI.strip.kind, UI.RowShown("who.rightNow"), UI.StripSays()
		ns.LauncherState = real
		if kind ~= "plates" then fail(scenario, "SKIPPED -- the strip says " .. tostring(kind)) end
		if says or not shown then fail(scenario, "the nameplates' line took the Right now line with it") end
	end)
end

do
	local scenario = "menu-home: the skip length for my own buffs names the page of the one it follows"
	with(scenario, "MAGE", function(ns)
		local tip = ns.WindowBind.Text(ns.WindowBind.Item("advanced.ownSkipMinutes"), "desc") or ""
		local page = ns.OptionsPage.TabOf("advanced.skipSeconds")
		if page ~= ns.L["People"] then fail(scenario, "SKIPPED -- the other length is on " .. tostring(page)) end
		if not plain(tip):find(plain(ns.OptionsPage.RefTo(ns.L["A right-click skips someone for"], "advanced.skipSeconds")), 1, true) then
			fail(scenario, "the tooltip says " .. tip)
		end
	end)
end

do
	local scenario = "menu-home: the Right now line on Buffs I give follows the prompt"
	with(scenario, "MAGE", function(ns, UI)
		H.freshPrompt(ns, scenario)
		ns.Prompt:ExitTest()
		ns.addon:Tick()
		ns.OpenOptions("who")
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		local before = rowText(UI, "who.rightNow")
		H.owe(ns, "Zora Zeal")
		H.owe(ns, "Yuri Yew")
		ns.addon:Tick()
		local want = ns.OptionsPage.RightNow() or ""
		if want == before then
			fail(scenario, "SKIPPED -- two favours did not change the line: " .. want)
		elseif rowText(UI, "who.rightNow") ~= ns.WindowBind.Text({ def = { name = want } }, "name") then
			fail(scenario, "after the scan Buffs I give still reads " .. rowText(UI, "who.rightNow") .. ", not " .. want)
		end
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "menu-home: passers-by and the raid groups stand under their own switches and go with them"
	with(scenario, "PRIEST", function(ns, UI)
		local s = ns.db.profile.sources
		s.group, s.strangers = true, true
		ns.OpenOptions("people")
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		local under = {
			["who.strangers"] = { "who.passersPicked", "who.proximity", "who.strangerPets", "who.lowRankPassers", "who.skipNearbyClasses",
				"who.skipHigherPassers", "who.restingOnly" },
			["who.group"] = { "who.pets", "who.skipRaidGroups", "who.share" },
		}
		-- Two of them are among the players to skip.
		local FOLDED = { ["who.skipHigherPassers"] = true, ["who.restingOnly"] = true }
		UI.State().open["people.skip"] = true
		ns.RefreshOptionsDisplay()
		-- Mists and retail have one spell to a buff: no lowest rank to give.
		local ranked = #ns.FindBuff("PRIEST", "fortitude").ranks > 1
		for switch, rows in pairs(under) do
			local at = UI.Where(switch)
			for _, path in ipairs(rows) do
				local w = UI.Where(path)
				if not (w and w.page == at.page and (FOLDED[path] and w.e.layout.needs[1] == switch or w.e.parent and w.e.parent.path == switch)) then
					fail(scenario, path .. " does not stand under " .. switch)
				elseif path == "who.lowRankPassers" and not ranked then
					if UI.RowShown(path) then fail(scenario, path .. " is drawn where a buff has no ranks") end
				elseif not UI.RowShown(path) then
					fail(scenario, path .. " is not drawn with " .. switch .. " on")
				end
			end
		end
		s.group, s.strangers = false, false
		ns.RefreshOptionsDisplay()
		for switch, rows in pairs(under) do
			if not UI.RowShown(switch) then fail(scenario, switch .. " went with its own rows") end
			for _, path in ipairs(rows) do
				if UI.RowShown(path) then fail(scenario, path .. " stays with " .. switch .. " off") end
			end
		end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "menu-home: Reset on Chat and minimap's head shows with its ribbon under the pointer and puts back that fold alone"
	with(scenario, "MAGE", function(ns, UI)
		local p, d = ns.db.profile, ns.defaults.profile
		local sec = section(UI, "general.minimap")
		local link = sec and sec.button and sec.button.reset
		if not link then fail(scenario, "Chat and minimap's head has no Reset") return end
		-- (A tall window, where the fold stands at the end of What is on: laid the same in both.)
		ns.RefreshOptionsDisplay()
		local b = sec.button
		b:GetScript("OnEnter")(b)
		if link:IsShown() or b.dot:IsShown() then fail(scenario, "Reset is offered on a fresh profile") end
		b:GetScript("OnLeave")(b)
		p.silentChat, p.loginLine, p.givenBox, p.minimap.hide = true, false, true, true
		p.filters.restoreTarget = not d.filters.restoreTarget
		p.prompt.thankEmote = not d.prompt.thankEmote
		ns.RefreshOptionsDisplay()
		if link:IsShown() then fail(scenario, "Reset stands on the fold with no pointer on it") end
		b:GetScript("OnEnter")(b)
		if not (link:IsShown() and b.dot:IsShown()) then
			fail(scenario, "Reset or the dot is not there with four settings changed")
			return
		end
		if b.textX + b.label:GetStringWidth() + link:GetWidth() > b:GetWidth() then
			fail(scenario, "the title leaves Reset no room")
		end
		local open = UI.State().open["general.minimap"]
		local refresh, said = ns.RefreshMinimapButton, 0
		ns.RefreshMinimapButton = function(...) said = said + 1 return refresh(...) end
		link:GetScript("OnClick")(link, "LeftButton")
		ns.RefreshMinimapButton = refresh
		for _, key in ipairs({ "silentChat", "verbose", "loginLine", "givenBox" }) do
			if p[key] ~= d[key] then fail(scenario, "Reset left " .. key .. " at " .. tostring(p[key])) end
		end
		if p.minimap.hide ~= d.minimap.hide then fail(scenario, "Reset left the minimap button hidden") end
		if said == 0 then fail(scenario, "the minimap button did not follow its setting") end
		if p.filters.restoreTarget == d.filters.restoreTarget then
			fail(scenario, "Reset put back Hand my target back, which is on another page")
		end
		if p.prompt.thankEmote == d.prompt.thankEmote then fail(scenario, "Reset put back the thanks, which stand over it") end
		if UI.State().open["general.minimap"] ~= open then fail(scenario, "Reset opened or shut the fold") end
		if link:IsShown() then fail(scenario, "Reset stays with nothing left to put back") end
	end)
end

-- ------------------------------------------------------------------ 5
do
	local scenario = "menu-home: every chat line greys under Hide all Manners messages and says why"
	with(scenario, "MAGE", function(ns, UI)
		UI.State().open["general.minimap"], UI.State().open["appearance.key"] = true, true
		ns.db.profile.silentChat = true
		ns.RefreshOptionsDisplay()
		-- The lines it hides stand over it, each on its own (sweep 42: under
		-- it, indented, they read as parts of a switch that is off).
		local silent = UI.Where("general.silentChat")
		local name = ns.WindowBind.Text(silent.e.item, "name")
		for _, path in ipairs({ "general.verbose", "general.loginLine", "general.keyReminder" }) do
			local w = UI.Where(path)
			if UI.page ~= w.page then ns.OpenOptions(w.page) end
			local row = w.e.row
			local note = row and row.offNote and row.offNote:IsShown() and row.offNote:GetText() or ""
			if not (UI.RowShown(path) and row.off and note:find(name, 1, true)) then
				fail(scenario, path .. " is not greyed with the reason under it: " .. note)
			end
		end
		ns.db.profile.silentChat = false
		ns.RefreshOptionsDisplay()
		if UI.RowFor("general.keyReminder").off then fail(scenario, "the reminder's switch stays grey with the lines back on") end
	end)
end

-- ------------------------------------------------------------------ 6
do
	local scenario = "menu-home: Offer held-back buffs again comes up on Home as a buff is held"
	with(scenario, "MAGE", function(ns, UI)
		local real, held = ns.AnyHeldOff, false
		ns.AnyHeldOff = function() return held end
		ns.RefreshOptionsDisplay()
		if UI.RowShown("who.heldRetry") then fail(scenario, "the button is there with nothing held") end
		held = true
		-- Nothing but the prompt's own repaint after the scan.
		ns.Prompt:Refresh()
		if not UI.RowShown("who.heldRetry") then fail(scenario, "a buff held, and the button is not on Home") end
		held = false
		ns.Prompt:Refresh()
		if UI.RowShown("who.heldRetry") then fail(scenario, "nothing held any more, and the button stays") end
		ns.AnyHeldOff = real
	end)
end

-- ------------------------------------------------------------------ 7
do
	local scenario = "menu-home: a fold of When to offer left open is open where its switch went"
	with(scenario, "MAGE", function(ns, UI)
		local open = UI.State().open
		open["appearance.key"], open["when.targeting"] = nil, true
		ns.OpenOptions("appearance")
		if not UI.RowShown("advanced.restoreTarget") then fail(scenario, "Hand my target back's fold is shut on The prompt") end
		if UI.State().open["when.targeting"] ~= nil then fail(scenario, "the old fold's key is kept") end
	end)
end

-- ------------------------------------------------------------------ 8
do
	local scenario = "menu-home: a rogue's note is grey, and the box of buffs given is there only to put away"
	with(scenario, "ROGUE", function(ns, UI)
		local note = ns.WindowBind.Text(ns.WindowBind.Item("general.noBuffs"), "name") or ""
		if note:find("ffff8080", 1, true) then fail(scenario, "the note is red: " .. note) end
		local item = ns.WindowBind.Item("general.givenBox")
		if not UI.Hidden(item) then fail(scenario, "a rogue is offered a count of buffs given") end
		-- On already, from another character of a shared profile.
		ns.db.profile.givenBox = true
		if UI.Hidden(item) then fail(scenario, "the box is up, and the switch that puts it away is hidden") end
		ns.db.profile.givenBox = false
	end)
end

-- ------------------------------------------------------------------ 9
do
	local scenario = "menu-home: People's reset puts your own buffs' skip back only while its page draws it"
	with(scenario, "MAGE", function(ns, UI)
		local timing, api = ns.db.profile.timing, _G.MannersAPI
		timing.ownSkipMinutes, timing.ownSkipChoices = 45, true
		ns.OptionsPage.ResetPage("people")
		if timing.ownSkipMinutes ~= 45 or timing.ownSkipChoices ~= true then
			fail(scenario, "with My Buffs on, People's reset reached My own buffs")
		end
		local real = api.ModuleActive
		api.ModuleActive = function(self, id)
			if id == "mybuffs" then return false end
			return real(self, id)
		end
		local ok, err = pcall(ns.OptionsPage.ResetPage, "people")
		api.ModuleActive = real
		if not ok then error(err, 0) end
		if timing.ownSkipMinutes ~= ns.defaults.profile.timing.ownSkipMinutes or timing.ownSkipChoices ~= false then
			fail(scenario, "with My Buffs off, People's reset left the length it draws")
		end
	end)
end
