-- Report a bug, the full check-up, the launch checks' answer in chat and the
-- Profiles page: the third pass of December 2026.
--
-- Every scenario name starts with "third-tools-pages:" so the mutations in
-- tests/mutations/third-tools-pages.py can name the one that has to catch them.
-- Globals a scenario replaces are put back after it, whether it finished or
-- threw.

local dir, H = ...
local fail, load = H.fail, H.load

local REALM, GUILD = "Stormbind", "Silver Hand"
local TOUCHED = { "GetRealmName", "GetNormalizedRealmName", "GetGuildInfo" }

local function said() return table.concat(Mock.printed, "\n") end
local function has(text, what) return tostring(text or ""):find(what, 1, true) ~= nil end

-- A session with one passer-by, Anna Aim, a realm and a guild; body(ns).
local function with(scenario, body, before)
	Mock.reset()
	Mock.crossRealm = true
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	rawset(_G, "GetRealmName", function() return REALM end)
	rawset(_G, "GetNormalizedRealmName", function() return REALM end)
	rawset(_G, "GetGuildInfo", function() return GUILD, "Rank", 1 end)
	if before then before() end
	local restore = H.strangers({ nameplate1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		Mock.printed = {}
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			if not e.where:find("^boom") then
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end
	end)
	Mock.inCombat, Mock.modifiers = false, {}
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Report a bug open, a reason picked, the words typed and the report asked for.
local function make(ns, index, words)
	local BR = ns.BugReport
	BR.Show()
	local window = BR.Window()
	window.radios[index]:Click()
	window.words:SetText(words or "")
	window.make:Click()
	return window
end

---------------------------------------------------------------------------
-- names
---------------------------------------------------------------------------

do
	local scenario = "third-tools-pages: your own name, realm and guild are in no full check-up"
	with(scenario, function(ns)
		local first, second = UnitName("player")
		local function check(where, text)
			for _, own in ipairs({ first, second, REALM, GUILD }) do
				if has(text, own) then
					fail(scenario, ("%s: %s is in it: %s"):format(where, own,
						text:match("[^\n]*" .. own:gsub("%p", "%%%0") .. "[^\n]*")))
				end
			end
			if not has(text, "(me)") then fail(scenario, where .. ": nothing says (me)") end
		end
		ns.Trail("test", "in " .. REALM .. " with " .. GUILD, first .. " " .. second)
		local alone = ns.FullReport()
		check("alone", alone)
		if not has(alone, "test [(me)] in (realm) with (guild)") then
			fail(scenario, "alone: the trail's line about you reads " .. tostring(alone:match("[^\n]*with %(guild%)")))
		end
		-- In a raid you are one of its units, and somebody else in it has your
		-- first name: only that one is a Person.
		Mock.raid = { size = 2 }
		Mock.unitNames = { raid1 = { first, second }, raid2 = { first, "Oakheart" } }
		ns.Trail("test", first .. " Oakheart buffed " .. first .. " " .. second)
		local text, alias = ns.FullReport()
		check("in a raid", text)
		if has(text, "Oakheart") then fail(scenario, "in a raid: another player's surname is in it") end
		if not has(text, " buffed (me)") or has(text, "(me) buffed (me)") then
			fail(scenario, "in a raid: the two are not told apart: " .. tostring(text:match("[^\n]* buffed %(me%)[^\n]*")))
		end
		if alias[first .. " " .. second] then fail(scenario, "in a raid: you are one of the Persons") end
		-- The same two in the short summary of a fight.
		Mock.inCombat = true
		local window = make(ns, 1, first .. " Oakheart buffed " .. first)
		window.shortBtn:Click()
		Mock.inCombat = false
		if not window.boxB:GetText():find("In their words: Person %d+ buffed %(me%)") then
			fail(scenario, "in a fight: " .. tostring(window.boxB:GetText():match("In their words: [^\n]*")))
		end
		-- And in the full report, made out of one.
		window:Hide()
		text = make(ns, 1, first .. " Oakheart buffed " .. first).boxB:GetText()
		if not has(text, "== Self-test ==") then fail(scenario, "SKIPPED -- no full report was made") end
		if not text:find("In their words: Person %d+ buffed %(me%)") then
			fail(scenario, "in the words: " .. tostring(text:match("In their words: [^\n]*")))
		end
	end)
end

for _, locale in ipairs({ "zhCN", "zhTW" }) do
	local scenario = "third-tools-pages: " .. locale .. ": a report after a favour names nobody"
	with(scenario, function(ns)
		H.primeAuras(ns)
		H.favourFrom(ns, "nameplate1", 10938, 9101)
		ns.addon:Tick()
		local text = make(ns, 1, "Anna Aim\239\188\140\230\178\161\230\156\137").boxB:GetText()
		if has(text, "Anna") then
			fail(scenario, "a name is left: " .. tostring(text:match("[^\n]*Anna[^\n]*")))
		end
		if has(ns.BugReport.Window().boxA:GetText(), "Anna") then fail(scenario, "a name is left in the link") end
	end, function() Mock.locale = locale end)
end

do
	local scenario = "third-tools-pages: a name ends at a Chinese mark, not at an accented letter"
	with(scenario, function(ns)
		for _, case in ipairs({
			{ "Anna\239\188\140", true, "a full-width comma after" },
			{ "\239\188\154Anna", true, "a full-width colon before" },
			{ "\194\171Anna\194\187", true, "French quotes round" },
			{ "\236\157\180Anna\236\157\180", true, "Korean letters round" },
			{ "Anna\195\169", false, "an accented letter after" },
			{ "\208\182Anna", false, "a Cyrillic letter before" },
			{ "Annabel", false, "a letter after" },
		}) do
			local out = ns.SwapName(case[1], "Anna", "X")
			if has(out, "Anna") == case[2] then fail(scenario, case[3] .. " it: " .. out) end
		end
	end)
end

---------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------

do
	local scenario = "third-tools-pages: a report asked for in a fight comes when it ends"
	with(scenario, function(ns)
		Mock.inCombat = true
		local window = make(ns, 1, "nothing came")
		if not window.waitNote:IsShown() then fail(scenario, "SKIPPED -- no word that the report waits") return end
		Mock.inCombat = false
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		Mock.runTimers(1)
		if window.waitNote:IsShown() or not window.part:IsShown() then
			fail(scenario, "the fight is over and the window still waits")
		end
		if not has(window.boxB:GetText(), "== Self-test ==") then fail(scenario, "the full report did not come") end

		-- The short summary taken instead is the answer: the end of the fight leaves it.
		window:Hide()
		Mock.inCombat = true
		make(ns, 1, "again")
		window.shortBtn:Click()
		local short = window.boxB:GetText()
		Mock.inCombat = false
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		Mock.runTimers(1)
		if window.boxB:GetText() ~= short then fail(scenario, "the short summary was swapped under the player") end

		-- Closed while it waited, and opened again after the fight.
		window:Hide()
		Mock.inCombat = true
		make(ns, 1, "closed")
		window:Hide()
		Mock.inCombat = false
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		Mock.runTimers(1)
		ns.BugReport.Show()
		if window.waitNote:IsShown() and window.res:IsShown() then
			fail(scenario, "opened after the fight, the window still waits for its end")
		end
	end)
end

do
	local scenario = "third-tools-pages: a report goes away once its reason or its words are changed"
	with(scenario, function(ns)
		local window = make(ns, 1, "first")
		if not window.res:IsShown() then fail(scenario, "SKIPPED -- no report was made") return end
		local tall = window:GetHeight()
		window.radios[1]:Click()
		if not window.res:IsShown() then fail(scenario, "the same reason picked again took the report away") end
		window.radios[5]:Click()
		if window.res:IsShown() then fail(scenario, "another reason leaves the old report and its link up") end
		if not (window:GetHeight() < tall) then fail(scenario, "the window stays as tall with nothing in it") end
		window.make:Click()
		if not has(window.boxA:GetText(), "category=An%20error%20message") then
			fail(scenario, "the link has the old category: " .. window.boxA:GetText())
		end
		window.words:SetText("second")
		if window.res:IsShown() then fail(scenario, "other words leave the old report up") end
	end)
end

do
	local scenario = "third-tools-pages: Report a bug opens clean after a report, and keeps one not made yet"
	with(scenario, function(ns)
		local window = make(ns, 1, "first bug")
		window:Hide()
		ns.Guard("boom", function() error("a new fault") end)
		ns.BugReport.Show()
		if window.res:IsShown() then fail(scenario, "the last bug's report is still up") end
		if window.words:GetText() ~= "" then fail(scenario, "the last bug's words are still there") end
		if window.make:IsEnabled() or window.radios[1].dot:IsShown() then fail(scenario, "the last bug's reason is still picked") end
		-- Half filled in and closed by a stray Escape.
		window.radios[2]:Click()
		window.words:SetText("half")
		window:Hide()
		ns.BugReport.Show()
		if window.words:GetText() ~= "half" or not window.make:IsEnabled() then
			fail(scenario, "what was filled in and not sent is lost")
		end
		-- Opened over itself (a second press of the button), a report stays.
		window.make:Click()
		ns.BugReport.Show()
		if not window.res:IsShown() then fail(scenario, "a press of the button took the report on screen away") end
		-- From a button that knows what went wrong.
		window:Hide()
		ns.BugReport.Show("error")
		if window.chosen ~= "error" or not window.make:IsEnabled() then fail(scenario, "the reason handed in is not picked") end
	end)
end

do
	local scenario = "third-tools-pages: Copied takes the place of the hint it stands on"
	with(scenario, function(ns)
		ns.Links.Show()
		for where, box in pairs({ report = make(ns, 1, "x").boxB, links = ns.Links.Window().boxes.discord }) do
			box.select:Click()
			if not box.hint:IsShown() then fail(scenario, where .. ": no hint after Select all") end
			Mock.modifiers = { ctrl = true }
			Mock.fire(box, "OnKeyDown", "C")
			Mock.modifiers = {}
			if not box.copied:IsShown() or box.hint:IsShown() then fail(scenario, where .. ": Copied is not alone on its line") end
			box.select:Click()
			if box.copied:IsShown() then fail(scenario, where .. ": the hint is not alone on its line") end
		end
	end)
end

do
	local scenario = "third-tools-pages: the Discord link in the game is the one on the project's page"
	with(scenario, function(ns)
		local f = io.open(dir .. "/README.md", "r")
		local readme = f and f:read("*a") or ""
		if f then f:close() end
		local invite = readme:match("https://discord%.gg/%w+")
		if not invite then fail(scenario, "SKIPPED -- README.md has no invite") return end
		ns.Links.Show()
		local got = ns.Links.Window().boxes.discord:GetText()
		if got ~= invite then fail(scenario, "the game says " .. got .. ", the page " .. invite) end
	end)
end

---------------------------------------------------------------------------
-- what happened lately
---------------------------------------------------------------------------

do
	local scenario = "third-tools-pages: a report cut to fit keeps the moments the player marked"
	with(scenario, function(ns)
		ns.db.char.trail = {}
		ns.MarkMoment()
		local marked = #ns.db.char.trail
		for i = 1, 300 - marked do
			ns.Trail("test", ("entry-%03d "):format(i) .. ("x"):rep(290))
		end
		local window = make(ns, 1, "")
		local text = window.boxB:GetText()
		if has(text, "entry-001") then fail(scenario, "SKIPPED -- nothing was cut") return end
		if #text > ns.BugReport.CAP then fail(scenario, "the report is " .. #text .. " long") end
		if not has(text, "Marks in the trail: 1") then fail(scenario, "the mark is not counted") end
		if not has(text, "marked: in a fight no") or not has(text, "MARK buttons:") then
			fail(scenario, "the marked moment is cut out of the report")
		end
		-- The count is of what is really gone.
		local out, left = tonumber(text:match("the oldest (%d+) lines")), 0
		for _ in text:gmatch("entry%-%d+") do left = left + 1 end
		if out ~= 300 - marked - left then
			fail(scenario, ("%s lines said to be left out, %d are"):format(tostring(out), 300 - marked - left))
		end
	end)
end

do
	local scenario = "third-tools-pages: what happened lately says which day"
	with(scenario, function(ns)
		local now, DAY = time(), 86400
		ns.db.char.trail = {
			{ at = now - 38 * DAY, kind = "test", text = "long ago" },
			{ at = now - 38 * DAY, kind = "test", text = "and again" },
			{ at = now, kind = "test", text = "today" },
		}
		local function lately(opts)
			return (ns.FullReport(opts)):match("== What happened lately ==\n(.-)\n\n==") or ""
		end
		local old, new = "-- " .. date("%Y-%m-%d", now - 38 * DAY) .. " --", "-- " .. date("%Y-%m-%d", now) .. " --"
		local want = table.concat({ old, "12:00:00 test long ago", "12:00:00 test and again", new, "12:00:00 test today" }, "\n")
		if lately() ~= want then fail(scenario, "it reads:\n" .. lately()) end
		-- Cut, the first line left still has its day.
		if not has(lately({ trailSkip = 1 }), old .. "\n12:00:00 test and again") then
			fail(scenario, "cut, it starts with no day:\n" .. lately({ trailSkip = 1 }))
		end
		ns.db.char.trail = {}
		if lately() ~= "(nothing yet)" then fail(scenario, "an empty one reads: " .. lately()) end
	end)
end

---------------------------------------------------------------------------
-- the self-test in chat
---------------------------------------------------------------------------

do
	local scenario = "third-tools-pages: the launch checks answer in chat with every message hidden"
	with(scenario, function(ns)
		ns.db.profile.silentChat = true
		ns.addon:HandleSlash("selftest launch")
		Mock.runTimers(1)
		if not (has(said(), "launch checks: ") and has(said(), "self-test: ")) then
			fail(scenario, "nothing in chat after the half second: " .. said())
		end
		-- The box named by the page and the tab it is under.
		local tabs = ns.WindowLayout.pages.diagnostics.subpages
		local under
		for _, tab in ipairs(tabs or {}) do
			for _, key in ipairs(tab) do
				for _, sec in ipairs(ns.WindowLayout.pages.diagnostics.sections) do
					for _, item in ipairs(sec.key == key and sec.items or {}) do
						if item == "diagnostics.selftest" or type(item) == "table" and item[1] == "diagnostics.selftest" then under = tab.title end
					end
				end
			end
		end
		if not has(said(), "Diagnostics > " .. tostring(under) .. ",") then
			fail(scenario, "the box is on the tab " .. tostring(under) .. ", chat says: " .. said())
		end
		-- No window to show it in: the report itself.
		local real = ns.ShowSelftestBox
		ns.ShowSelftestBox = function() return false end
		Mock.printed = {}
		ns.addon:HandleSlash("selftest launch")
		Mock.runTimers(1)
		ns.ShowSelftestBox = real
		if not has(said(), "[Launch checks]") then fail(scenario, "with no box, the report is lost") end
	end)
end

---------------------------------------------------------------------------
-- the page's reset
---------------------------------------------------------------------------

do
	local scenario = "third-tools-pages: a page whose module is off offers no reset"
	with(scenario, function(ns)
		local reset = H.findOption(ns.optionsTable, "resetAdvanced")
		local real, active = ns.OptionsTab, MannersAPI.ModuleActive
		local off
		MannersAPI.ModuleActive = function(self, id) return id ~= off and active(self, id) end
		local ok, err = pcall(function()
			for page, module in pairs({ services = "services", self = "mybuffs", pet = "pets" }) do
				ns.OptionsTab = function() return page end
				off = nil
				if not active(MannersAPI, module) then fail(scenario, "SKIPPED -- " .. module .. " is not running") end
				if reset.hidden() then fail(scenario, page .. ": no reset with its module on") end
				off = module
				if not reset.hidden() then fail(scenario, page .. ": a reset that puts nothing back is offered") end
			end
		end)
		ns.OptionsTab, MannersAPI.ModuleActive = real, active
		if not ok then error(err, 0) end
	end)
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------

-- The two calls of the library's the mock's database has not, and the saved
-- file it keeps.
local function database(ns)
	local function current() return Mock.sv.profileName or "Default" end
	Mock.sv.profiles = Mock.sv.profiles or {}
	ns.db.sv = Mock.sv
	ns.db.GetCurrentProfile = current
	ns.db.GetProfiles = function(_, out)
		out = out or {}
		out[1] = current()
		for name in pairs(Mock.sv.profiles or {}) do
			if name ~= out[1] then out[#out + 1] = name end
		end
		return out, #out
	end
end

do
	local scenario = "third-tools-pages: a new profile's name typed lights the button that makes it"
	with(scenario, function(ns)
		local c, UI = ns.optionsTable.args.profiles.args, ns.WindowUI
		database(ns)
		ns.OpenOptions("profiles")
		local row, button = UI.RowFor("profiles.new"), UI.RowFor("profiles.create")
		if not (row and row.box and button) then fail(scenario, "SKIPPED -- no New profile box with its button") return end
		if c.create.disabled() ~= true then fail(scenario, "the button is lit with no name") end
		Mock.type(row.box, "Raid")
		if c.create.disabled() then fail(scenario, "a name typed with no Enter leaves the button dead") end
		if (ns.db:GetCurrentProfile()) == "Raid" then fail(scenario, "typing alone made the profile") end
		-- Clicked away and painted again, the name stays.
		row.box:ClearFocus()
		ns.RepaintOptions()
		if row.box:GetText() ~= "Raid" then fail(scenario, "clicking away threw the name away: " .. tostring(row.box:GetText())) end
		Mock.type(row.box, ("x"):rep(51))
		if c.create.disabled() ~= true then fail(scenario, "the button is lit for a name that will not do") end
		Mock.type(row.box, "Raid")
		-- A click on a button leaves the box holding the focus, and the new
		-- profile takes it away: the keyboard is the game's again.
		if not row.box:HasFocus() then fail(scenario, "SKIPPED -- the box has no focus to give up") end
		c.create.func()
		if ns.db:GetCurrentProfile() ~= "Raid" then fail(scenario, "the button did not make the profile") end
		ns.RepaintOptions()
		if row.box:HasFocus() then fail(scenario, "the box keeps the keyboard once the profile is made") end
		if row.box:GetText() ~= "" or c.create.disabled() ~= true then fail(scenario, "the name stays in the box once it is made") end
		row.box:SetFocus()
		Mock.press(row.box, "ENTER")
		if row.error then fail(scenario, "Enter after the button is refused: " .. tostring(row.error)) end
		-- And Enter still does.
		Mock.type(row.box, "Solo")
		Mock.press(row.box, "ENTER")
		if ns.db:GetCurrentProfile() ~= "Solo" then fail(scenario, "Enter no longer makes the profile") end
		UI.Close()
	end)
end

do
	local scenario = "third-tools-pages: a name used by Duplicate leaves its box"
	with(scenario, function(ns)
		local c, UI = ns.optionsTable.args.profiles.args, ns.WindowUI
		database(ns)
		ns.OpenOptions("profiles")
		local row = UI.RowFor("profiles.name")
		if not (row and row.box) then fail(scenario, "SKIPPED -- no New name box") return end
		Mock.type(row.box, "Copy")
		ns.RepaintOptions()
		if row.box:GetText() ~= "Copy" then fail(scenario, "a repaint threw away what is being typed") end
		c.duplicate.func()
		if not Mock.sv.profiles.Copy then fail(scenario, "SKIPPED -- no copy was made") end
		ns.RepaintOptions()
		if row.box:GetText() ~= "" then fail(scenario, "the name stays in the box once the copy is made") end
		row.box:ClearFocus()
		if c.name.get() ~= "" then fail(scenario, "leaving the box brings the used name back") end
		UI.Close()
	end)
end

do
	local scenario = "third-tools-pages: the profile in use says where it is used once"
	with(scenario, function(ns)
		local c, P = ns.optionsTable.args.profiles.args, ns.Profiles
		database(ns)
		c.autoEnabled.set(nil, true)
		local st, name = ns.db.char.autoProfile, P.Current()
		st.rules.world, st.chose = name, { profile = name, at = "world" }
		local text = tostring(c.current.name())
		if not has(text, "Used in the open world.") then fail(scenario, "where it is used is not said: " .. text) end
		if has(text, "Chosen automatically") then fail(scenario, "it is said twice: " .. text) end
		-- The choice changed since: why this one is in use is news again.
		st.rules.world = nil
		text = tostring(c.current.name())
		if not has(text, "Chosen automatically: in the open world.") then fail(scenario, "why it is in use is not said: " .. text) end
	end)
end
