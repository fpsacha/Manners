-- The Diagnostics page (Options/Window/WidgetsDiag.lua, Options/Diagnostics.lua's
-- Page.DiagState, Layout.lua's diagnostics page). The head says whether Manners is working, in
-- the line under the page's name and with a candle that is lit while it is; the page has the five
-- things a prompt needs (the one that stops it with its fix), the two steps to a bug report,
-- Errors, The report (Full check-up or Short summary over one box), and folded: What Manners
-- sees (the client, a table of every buff, how far a passer-by can be), the news and Tools.
--
-- Every scenario name starts with "diagnostics-page:" so the mutations in
-- tests/mutations/diagnostics-page.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load = H.fail, H.load

local P = "diagnostics-page: "

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

local function text(fs) return fs and fs.GetText and fs:GetText() or nil end

-- The line under the page's name, and what the page's fold is opened with.
local function verdict(UI) return text(UI.header.line) or "" end
local function open(UI, key)
	UI.State().open[key] = true
	UI.Refresh()
end

-- One session as `class` with the window open on Diagnostics; body(ns, UI,
-- the five things' row); the fight, the snooze, the mount and the failing scan put away.
local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	local ns = load(scenario)
	if not ns then return end
	local mounted, broken = _G.IsMounted, ns.Broken
	local ok, err = pcall(function()
		H.freshPrompt(ns, scenario)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.OpenOptions("diagnostics", true)
		ns.Prompt:ExitTest()
		local UI = ns.WindowUI
		body(ns, UI, UI.RowFor("diagnostics.holdDiag"))
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
	end)
	Mock.inCombat = false
	_G.IsMounted, ns.Broken = mounted, broken
	ns.StopSnooze(true)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function repaint(ns)
	ns.Prompt:Refresh()
	ns.RefreshOptionsDisplay()
end

-- ------------------------------------------------------------------ the tabs
do
	local scenario = P .. "the five things and the errors first, then the steps and the report, the rest folded, on one page"
	with(scenario, "MAGE", function(ns, UI)
		if not (UI.RowShown("diagnostics.holdDiag") and UI.RowShown("diagnostics.reportBug")) then
			fail(scenario, "no verdict or no bug button over the page")
		end
		local order = { "diagnostics.now", "diagnostics.errors", "diagnostics.help", "diagnostics.report", "diagnostics.see", "diagnostics.support", "diagnostics.tools" }
		local at = {}
		for i, key in ipairs(order) do at[key] = i end
		local last = 0
		for _, sec in ipairs(UI.Model("diagnostics").sections) do
			if not sec.visible then fail(scenario, sec.key .. " is not on the page")
			elseif (at[sec.key] or 0) <= last then fail(scenario, sec.key .. " is out of its place")
			else last = at[sec.key] end
		end
		-- Named as the bug window and the notes name it.
		for _, sec in ipairs(UI.Model("diagnostics").sections) do
			if sec.key == "diagnostics.report" and UI.SectionText(sec) ~= ns.L["The report"] then fail(scenario, "the report is headed " .. UI.SectionText(sec)) end
		end
		-- Where each old control went.
		local partOf = {
			["diagnostics.holdDiag"] = "now", ["diagnostics.reportBug"] = "help", ["diagnostics.markNow"] = "help", ["diagnostics.markKey"] = "help",
			["diagnostics.facts"] = "see", ["diagnostics.diag"] = "see", ["diagnostics.leadDiag"] = "see", ["diagnostics.proximityDiag"] = "see",
			["diagnostics.errorList"] = "errors", ["diagnostics.noErrors"] = "errors", ["diagnostics.allErrors"] = "errors",
			["diagnostics.fullReport"] = "report", ["diagnostics.copyReport"] = "report", ["diagnostics.report"] = "report", ["diagnostics.reportHint"] = "report",
			["general.setupAgain"] = "support", ["general.welcomeAgain"] = "support", ["diagnostics.launchCheck"] = "tools", ["diagnostics.selftest"] = "tools", ["diagnostics.debugClicks"] = "tools",
		}
		for path, part in pairs(partOf) do
			local w = UI.Where(path)
			if not (w and w.sec.key == "diagnostics." .. part) then fail(scenario, path .. " is not among the " .. part) end
		end
	end)
end

do
	local scenario = P .. "the errors' heading says how many have happened"
	with(scenario, "MAGE", function(ns, UI)
		local function label()
			for _, sec in ipairs(UI.Model("diagnostics").sections) do
				if sec.key == "diagnostics.errors" then return sec.title:GetText() end
			end
		end
		if label() ~= ns.L["Errors"] then fail(scenario, "no errors and it reads " .. label()) end
		for _ = 1, 3 do ns.Guard("diag test", error, "the same thing", 0) end
		ns.Guard("diag test two", error, "another thing", 0)
		for _, e in ipairs(ns.errors) do e.expected = true end
		ns.RefreshOptionsDisplay()
		if label() ~= ns.L["Errors"] .. " 4" then fail(scenario, "four errors and it reads " .. label()) end
	end)
end

-- ------------------------------------------------------------------ the hero
do
	local scenario = P .. "working: a lit candle, all five steps passed, no fix"
	with(scenario, "MAGE", function(ns, UI, hero)
		if not hero then
			fail(scenario, "no hero row")
			return
		end
		local S = hero.S
		if S.tone ~= "ok" or S.stop ~= 0 then fail(scenario, "tone " .. tostring(S.tone) .. ", stop " .. tostring(S.stop)) end
		if not verdict(UI):find(ns.L["Watching for people to buff"], 1, true) then fail(scenario, "the head reads " .. verdict(UI)) end
		if not (UI.header.candle and UI.header.candle.lit) then fail(scenario, "the candle is not lit") end
		if hero.fix:IsShown() then fail(scenario, "a fix with nothing to fix") end
		for i = 1, 5 do
			if text(hero.nodes[i].name) ~= S.steps[i] then fail(scenario, "step " .. i .. " reads " .. tostring(text(hero.nodes[i].name))) end
			-- Nobody needs a buff in the mock: the last one waits, which is no fault.
			if i < 5 and hero.nodes[i].sign.glyph ~= "tick" then fail(scenario, "step " .. i .. " is not ticked") end
		end
		local nobody = ns.OptionsPage.PromptNow().kind == "empty"
		local want = nobody and ns.L["Nobody needs one now"] or ns.L["Someone is waiting"]
		if text(hero.nodes[5].word) ~= want then
			fail(scenario, "step 5 says " .. tostring(text(hero.nodes[5].word)) .. ", not " .. want)
		end
	end)
end

do
	local scenario = P .. "switched off: step 1 stops it, in red, and Turn Manners on turns it on"
	with(scenario, "MAGE", function(ns, UI, hero)
		ns.db.profile.enabled = false
		repaint(ns)
		local S = hero.S
		if S.stop ~= 1 or S.tone ~= "bad" then fail(scenario, "stop " .. tostring(S.stop) .. ", tone " .. tostring(S.tone)) end
		if not verdict(UI):find(ns.L["Switched off"], 1, true) then fail(scenario, "the head reads " .. verdict(UI)) end
		if UI.header.candle.lit then fail(scenario, "the candle burns over a Manners that is off") end
		if text(hero.nodes[1].word) ~= ns.L["Off"] then fail(scenario, "step 1 says " .. tostring(text(hero.nodes[1].word))) end
		for i = 2, 5 do
			if text(hero.nodes[i].word) ~= ns.L["Not reached"] then fail(scenario, "step " .. i .. " is reached") end
			if hero.nodes[i].sign:IsShown() then fail(scenario, "step " .. i .. " is ticked") end
		end
		if not hero.fix:IsShown() or text(hero.fix.label) ~= ns.L["Turn Manners on"] then
			fail(scenario, "the fix reads " .. tostring(text(hero.fix.label)))
		end
		press(hero.fix)
		if ns.db.profile.enabled ~= true then fail(scenario, "the fix did not turn Manners on") end
		repaint(ns)
		if hero.S.stop ~= 0 then fail(scenario, "still stopped after the fix") end
	end)
end

do
	local scenario = P .. "snoozed and unlocked hold the prompt in amber, each with its own fix"
	with(scenario, "MAGE", function(ns, UI, hero)
		ns.addon:HandleSlash("snooze 15")
		repaint(ns)
		if hero.S.stop ~= 1 or hero.S.tone ~= "warn" then fail(scenario, "snoozed: stop " .. tostring(hero.S.stop) .. " " .. tostring(hero.S.tone)) end
		if not hero.fix:IsShown() then fail(scenario, "snoozed with no fix") end
		press(hero.fix)
		if ns.SnoozeLeft() then fail(scenario, "the fix did not end the snooze") end
		ns.db.profile.prompt.locked = false
		repaint(ns)
		if hero.S.tone ~= "warn" then fail(scenario, "unlocked is " .. tostring(hero.S.tone)) end
		if hero.S.stop ~= 1 or text(hero.fix.label) ~= ns.L["Lock it"] then
			fail(scenario, "unlocked: stop " .. tostring(hero.S.stop) .. ", fix " .. tostring(text(hero.fix.label)))
		end
		press(hero.fix)
		if ns.db.profile.prompt.locked ~= true then fail(scenario, "the fix did not lock it") end
	end)
end

do
	local scenario = P .. "mounted stops step 3, and Open the setting goes to the switch that does it"
	with(scenario, "MAGE", function(ns, UI, hero)
		ns.db.profile.filters.hideMounted = true
		_G.IsMounted = function() return true end
		repaint(ns)
		local S = hero.S
		if S.stop ~= 3 or S.tone ~= "warn" then fail(scenario, "stop " .. tostring(S.stop) .. ", tone " .. tostring(S.tone)) end
		if text(hero.nodes[3].word) ~= ns.L["Mounted"] then fail(scenario, "step 3 says " .. tostring(text(hero.nodes[3].word))) end
		if hero.nodes[2].sign.glyph ~= "tick" or hero.nodes[3].sign.glyph ~= "cross" then fail(scenario, "the ticks are wrong") end
		if text(hero.fix.label) ~= ns.L["Open the setting"] then fail(scenario, "the fix reads " .. tostring(text(hero.fix.label))) end
		local asked
		local reveal = UI.Reveal
		UI.Reveal = function(path, ...)
			asked = path
			return reveal(path, ...)
		end
		press(hero.fix)
		UI.Reveal = reveal
		if asked ~= "when.hideMounted" then fail(scenario, "the fix showed " .. tostring(asked)) end
		if UI.page ~= "quiet" or not UI.RowShown("when.hideMounted") then
			fail(scenario, "the fix went to " .. tostring(UI.page))
		end
	end)
end

do
	local scenario = P .. "nameplates off stops step 4 and Show friendly nameplates is the fix"
	with(scenario, "MAGE", function(ns, UI, hero)
		local plates = ns.FriendlyPlatesOff
		ns.FriendlyPlatesOff = function() return true end
		local want = ns.OptionsPage.PlatesWanted
		ns.OptionsPage.PlatesWanted = function() return true end
		repaint(ns)
		ns.FriendlyPlatesOff, ns.OptionsPage.PlatesWanted = plates, want
		local S = hero.S
		if S.stop ~= 4 then fail(scenario, "stop " .. tostring(S.stop) .. " (" .. tostring(S.kind) .. ")") end
		if text(hero.fix.label) ~= ns.L["Show friendly nameplates"] then fail(scenario, "the fix reads " .. tostring(text(hero.fix.label))) end
	end)
end

do
	local scenario = P .. "a fight holds step 3; a failing scan is red and its fix is Report a bug, with An error message picked"
	with(scenario, "MAGE", function(ns, UI, hero)
		Mock.inCombat = true
		repaint(ns)
		if hero.S.stop ~= 3 or not verdict(UI):find(ns.L["Held for this fight"], 1, true) then
			fail(scenario, "in a fight: stop " .. tostring(hero.S.stop) .. ", head " .. verdict(UI))
		end
		Mock.inCombat = false
		ns.Broken = function() return "the scan" end
		repaint(ns)
		if hero.S.stop ~= 1 or hero.S.tone ~= "bad" then fail(scenario, "failing: stop " .. tostring(hero.S.stop) .. " " .. tostring(hero.S.tone)) end
		if text(hero.fix.label) ~= ns.L["Report a bug"] then fail(scenario, "the fix reads " .. tostring(text(hero.fix.label))) end
		-- The page the launcher's line sends to is this one.
		if verdict(UI):find(ns.L["Run a full check-up"], 1, true) then
			fail(scenario, "Diagnostics sends the player to Diagnostics: " .. verdict(UI))
		end
		press(hero.fix)
		local bug = ns.BugReport.Window()
		if not (bug and bug:IsShown() and bug.chosen == "error") then
			fail(scenario, "the fix opened no bug window with An error message picked")
		end
		if bug then bug:Hide() end
	end)
end

do
	local scenario = P .. "the hero is painted again when the state changes under it"
	with(scenario, "MAGE", function(ns, UI, hero)
		local was = ns.OptionsPage.DiagKey()
		ns.db.profile.enabled = false
		if ns.OptionsPage.DiagKey() == was then fail(scenario, "switching off did not change the key the repaint goes by") end
		ns.db.profile.enabled = true
		local clean = ns.OptionsPage.DiagKey()
		ns.Guard("diag key", error, "something", 0)
		for _, e in ipairs(ns.errors) do e.expected = true end
		if ns.OptionsPage.DiagKey() == clean then fail(scenario, "an error did not change the key the repaint goes by") end
		wipe(ns.errors)
		ns.errorCount = 0
		ns.db.profile.enabled = false
		ns.Prompt:Refresh()
		if not verdict(UI):find(ns.L["Switched off"], 1, true) then
			fail(scenario, "a scan's repaint left the page reading " .. verdict(UI))
		end
	end)
end

do
	local scenario = P .. "two steps to a report: the key and Report a bug, and the key waits for nothing"
	with(scenario, "MAGE", function(ns, UI)
		local hero = UI.RowFor("diagnostics.reportBug")
		if not (hero.key and hero.key.button) then
			fail(scenario, "SKIPPED -- no key row on this client")
			return
		end
		-- Idle: the keycap holds no keyboard (GitHub issue 106).
		if hero.key.button:IsKeyboardEnabled() then fail(scenario, "the idle keycap holds the keyboard") end
		-- No keycap while there is no key to show on it.
		if hero.key.frame:IsShown() then fail(scenario, "a keycap reading " .. tostring(text(hero.key.button.text)) .. " with no key set") end
		press(hero.setKey)
		if not hero.key.button:IsKeyboardEnabled() then fail(scenario, "Set key waits for no key") end
		if not (hero.key.frame:IsShown() and text(hero.key.button.text) == ns.L["Press a key..."]) then
			fail(scenario, "nothing says a key is waited for: " .. tostring(text(hero.key.button.text)))
		end
		ns.WindowWidgets.StopCapture()
		if hero.key.button:IsKeyboardEnabled() then fail(scenario, "the keycap kept the keyboard after the wait") end
		if hero.key.frame:IsShown() then fail(scenario, "the keycap stayed after a wait that set no key") end
		-- The bug window runs the old control.
		local shown
		local real = ns.BugReport.Show
		ns.BugReport.Show = function() shown = true end
		press(hero.bug)
		ns.BugReport.Show = real
		if not shown then fail(scenario, "Report a bug did not open the window") end
	end)
end

-- ------------------------------------------------------------------ What Manners sees
do
	local scenario = P .. "the client in one line and a table of every buff"
	with(scenario, "MAGE", function(ns, UI)
		open(UI, "diagnostics.see")
		local facts = UI.RowFor("diagnostics.facts")
		local said = facts and text(facts.text) or ""
		for _, want in ipairs({ ns.L["Client"], ns.L["Interface"], ns.L["The game hides some buffs"], ns.L["Friendly nameplates"], tostring(ns.BUILD) }) do
			if not said:find(want, 1, true) then fail(scenario, "the facts line lacks " .. want .. ": " .. said) end
		end
		local grid = UI.RowFor("diagnostics.diag")
		if not (grid and grid.list) then
			fail(scenario, "no table")
			return
		end
		local intellect
		for _, d in ipairs(grid.list) do
			if d.name == ns.BuffName(ns.FindBuff("MAGE", "intellect")) then intellect = d end
		end
		if not intellect then
			fail(scenario, "Arcane Intellect is not in the table")
			return
		end
		if not (intellect.lasts and intellect.at and intellect.raid and intellect.out) then
			fail(scenario, "Arcane Intellect's row lacks how long it lasts and when a top-up is due")
		end
		if intellect.own then fail(scenario, "a buff for others is listed as your own") end
		-- The two groups, as the mock-up has them.
		local captions = {}
		for _, d in ipairs(grid.list) do if d.caption then captions[#captions + 1] = d.caption end end
		if captions[1] ~= ns.L["Buffs you give"] then fail(scenario, "the first group is " .. tostring(captions[1])) end
		local rows = ns.LeadRows()
		local own = 0
		for _, d in ipairs(rows) do if d.own then own = own + 1 end end
		if own > 0 and captions[2] ~= ns.L["Your own buffs"] then fail(scenario, "your own buffs have no group") end
	end)
end

do
	local scenario = P .. "a class with nothing to give still has its part, with the reason"
	with(scenario, "ROGUE", function(ns, UI)
		open(UI, "diagnostics.see")
		if not UI.RowShown("diagnostics.noDiag") then fail(scenario, "the reason is not drawn") end
		if UI.RowShown("diagnostics.diag") then fail(scenario, "a table for nothing") end
		if UI.RowShown("diagnostics.proximityDiag") then fail(scenario, "a rogue is shown how passers-by are measured") end
	end)
end

do
	local scenario = P .. "how far a passer-by can be, as a ruler with the setting and what really measures"
	with(scenario, "MAGE", function(ns, UI)
		open(UI, "diagnostics.see")
		local row = UI.RowFor("diagnostics.proximityDiag")
		local d = ns.ProximityRuler()
		if not (row and d) then
			fail(scenario, "SKIPPED -- nothing measures here")
			return
		end
		if row.d == nil or row.d.set ~= d.set or row.d.real ~= d.real then fail(scenario, "the ruler is not read from the measure") end
		if d.set <= 0 or d.real <= 0 then fail(scenario, "the ruler has no yards") end
		if not text(row.setText):find(tostring(d.set), 1, true) then fail(scenario, "the setting reads " .. tostring(text(row.setText))) end
		if not text(row.readText):find(tostring(d.real), 1, true) then fail(scenario, "the reach reads " .. tostring(text(row.readText))) end
		local legend = text(row.legend) or ""
		if legend:find("CheckInteractDistance", 1, true) or legend:find("LibRangeCheck", 1, true) then
			fail(scenario, "the ruler names the client call: " .. legend)
		end
		-- Nobody measured in a fight: the ruler goes, the line says why.
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		if row.d ~= nil then fail(scenario, "a ruler in a fight") end
		Mock.inCombat = false
	end)
end

-- ------------------------------------------------------------------ Errors
do
	local scenario = P .. "errors are listed with their count, the oldest first, or the page says there are none"
	with(scenario, "MAGE", function(ns, UI)
		UI.ShowPart("diagnostics", "diagnostics.errors")
		if not UI.RowShown("diagnostics.noErrors") or UI.RowShown("diagnostics.errorList") then
			fail(scenario, "with no errors the page does not say so")
		end
		if UI.RowShown("diagnostics.allErrors") then fail(scenario, "Show every error with no errors") end
		for _ = 1, 3 do ns.Guard("diag first", error, "the same thing", 0) end
		ns.Guard("diag second", error, "another", 0)
		for _, e in ipairs(ns.errors) do e.expected = true end
		ns.RefreshOptionsDisplay()
		if UI.RowShown("diagnostics.noErrors") or not UI.RowShown("diagnostics.errorList") then fail(scenario, "with errors the list is not drawn") end
		if not UI.RowShown("diagnostics.allErrors") then fail(scenario, "no Show every error with errors") end
		local row = UI.RowFor("diagnostics.errorList")
		if #row.groups ~= 2 or row.groups[1].where ~= "diag first" or row.groups[1].n ~= 3 or row.groups[2].n ~= 1 then
			fail(scenario, "the groups are wrong: " .. #row.groups)
		end
		if text(row.lines[1].times) ~= "x3" then fail(scenario, "the first reads " .. tostring(text(row.lines[1].times))) end
		if not (text(row.head) or ""):find("2", 1, true) or not (text(row.head) or ""):find("4", 1, true) then
			fail(scenario, "the head reads " .. tostring(text(row.head)))
		end
	end)
end

-- ------------------------------------------------------------------ The report
do
	local scenario = P .. "the report: two buttons that run at once, the one shown marked, and Select all"
	with(scenario, "MAGE", function(ns, UI)
		UI.ShowPart("diagnostics", "diagnostics.report")
		local seg = UI.RowFor("diagnostics.copyReport")
		if UI.RowShown("diagnostics.report") then fail(scenario, "a box before any report was asked for") end
		if not (text(UI.RowFor("diagnostics.reportHint").text) or ""):find(ns.L["Run a full check-up"], 1, true) then
			fail(scenario, "the hint does not name Run a full check-up")
		end
		if seg.full.chosen or seg.short.chosen then fail(scenario, "one is marked before either was pressed") end
		if seg.select:IsShown() then fail(scenario, "Select all with nothing to select") end
		press(seg.full)
		if not seg.full.chosen or seg.short.chosen then fail(scenario, "the full check-up is not the one marked") end
		if type(ns.OptionsPage.fullText) ~= "string" or not ns.OptionsPage.fullText:find("== Self-test ==", 1, true) then
			fail(scenario, "Run a full check-up ran no check-up")
		end
		if not UI.RowShown("diagnostics.report") then fail(scenario, "the report is not in its box") end
		local box = UI.RowFor("diagnostics.report")
		if box.box:GetText() ~= ns.OptionsPage.fullText then fail(scenario, "the box does not hold the check-up") end
		if not (text(seg.tag) or ""):find("%d+") then fail(scenario, "no count of lines and characters: " .. tostring(text(seg.tag))) end
		-- Select all puts the cursor in the box with everything selected.
		local selected
		box.box.HighlightText = function() selected = true end
		press(seg.select)
		if not selected then fail(scenario, "Select all selected nothing") end
		if not box.box:HasFocus() then fail(scenario, "Select all left the cursor out of the box") end
		box.box:ClearFocus()
		if not (text(UI.RowFor("diagnostics.reportHint").text) or ""):find("Ctrl C", 1, true) then
			fail(scenario, "under a report the hint does not say how to take it out of the game")
		end
		-- Short summary.
		press(seg.short)
		if ns.OptionsPage.reportOpen ~= true then fail(scenario, "Short summary did not choose the summary") end
		if UI.RowFor("diagnostics.report").box:GetText():find("== Self-test ==", 1, true) then
			fail(scenario, "the short summary holds the whole check-up")
		end
		if seg.full.chosen or not seg.short.chosen then fail(scenario, "the short summary is not the one marked") end
		-- And back to the check-up, run again.
		ns.OptionsPage.fullText = "old"
		press(seg.full)
		if ns.OptionsPage.reportOpen or ns.OptionsPage.fullText == "old" then fail(scenario, "a second press does not run it again") end
		-- The window shut forgets both.
		UI.Close()
		if ns.OptionsPage.fullText ~= nil or ns.OptionsPage.reportOpen then fail(scenario, "the window shut kept the report") end
	end)
end
