-- The options window read at a glance: a page of several parts has a tab for each and shows one at
-- a time (WindowPage.lua, FindTabs; WindowChrome.lua), every setting is reached through them, and a
-- section is a panel with its name in a bar, what belongs to a setting hung on a line under it
-- (WindowFlow.lua). The pages are drawn here as they ship (H.tabs); the other files draw them whole.
--
-- Every scenario name starts with "window-tabs:" so the mutations in
-- tests/mutations/window-tabs.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "window-tabs: "

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		Mock.class, Mock.locale = opts.class or "PRIEST", opts.locale
		Mock.screenWidth = 2100
		local ns = load(scenario)
		if not ns then return end
		H.tabs(ns)
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		ns.WindowLayout.useless = {}
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions(opts.page or "general")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- body(id) with each page open that this character has.
local function pages(ns, UI, body)
	for _, group in ipairs(ns.WindowLayout.groups) do
		for _, id in ipairs(group) do
			ns.OpenOptions(id)
			if UI.page == id then body(id) end
		end
	end
end

-- body(tab) with each tab of the open page chosen, or once with none.
local function eachTab(UI, body)
	local keys = {}
	for i, tab in ipairs(UI.Model(UI.page).tabs or {}) do keys[i] = tab.key end
	if #keys == 0 then return body(nil) end
	for _, key in ipairs(keys) do
		UI.ShowTab(key)
		body(key)
	end
end

local function chosen(UI)
	local on
	for i = 1, UI.header.tabs.count or 0 do
		local b = UI.header.tabs.list[i]
		if b.on then
			if on then return nil end
			on = b
		end
	end
	return on
end

do
	local scenario = P .. "a page of several parts has a tab for each and shows one at a time, a page of one has none"
	with(scenario, {}, function(ns, UI)
		local tabbed, plain = 0, 0
		pages(ns, UI, function(id)
			local m, tabs = UI.Model(id), UI.header.tabs
			if not m.tabs then
				plain = plain + 1
				if tabs:IsShown() then fail(scenario, id .. " has tabs for one part") end
				return
			end
			tabbed = tabbed + 1
			if #m.tabs < 2 then fail(scenario, id .. " has a tab for its one part") end
			if not tabs:IsShown() or tabs.count ~= #m.tabs then fail(scenario, id .. " shows " .. tostring(tabs.count) .. " tabs for " .. #m.tabs .. " parts") return end
			eachTab(UI, function(key)
				local b = chosen(UI)
				if not b or b.part.key ~= key or not (b.line:IsShown() and b:GetHeight() > 35) then fail(scenario, id .. ": " .. key .. " is not the one tab that looks chosen") end
				local n = 0
				for _, sec in ipairs(m.sections) do
					local drawn = sec.title and sec.title:IsShown() or sec.button and sec.button:IsShown()
					for _, e in ipairs(sec.entries) do drawn = drawn or e.row and e.row.frame:IsShown() end
					if drawn then
						n = n + 1
						if sec.tab.key ~= key then fail(scenario, id .. ": " .. sec.key .. " is drawn under " .. key) end
					end
				end
				if n == 0 then fail(scenario, id .. ": nothing under " .. key) end
			end)
		end)
		-- With its other parts gone a page has no tab for the one that is left.
		ns.OpenOptions("quiet")
		if not UI.header.tabs:IsShown() then fail(scenario, "SKIPPED -- When I hold back has no tabs") end
		for _, sec in ipairs(UI.Model("quiet").sections) do sec.def.with = true end
		UI.Refresh()
		if UI.header.tabs:IsShown() or UI.HEADER ~= UI.header.base then fail(scenario, "the one part left has a tab") end
		if tabbed < 6 or plain < 3 then fail(scenario, "SKIPPED -- " .. tabbed .. " pages with tabs, " .. plain .. " without") end
	end)
end

do
	local scenario = P .. "the tab chosen is remembered for the session, and a press on another shows that part from its top"
	with(scenario, { page = "people" }, function(ns, UI)
		local tabs = UI.header.tabs
		UI.view.scrollY = 40
		tabs.list[2]:Click()
		local key = tabs.list[2].part.key
		if not (tabs.list[2].on and UI.view.scrollY == 0) then fail(scenario, "a press does not choose it, or keeps the scroll") end
		if UI.RowShown("who.asked") or not UI.RowShown("who.share") then fail(scenario, "the first part stays, or the second does not come") end
		ns.OpenOptions("click")
		ns.OpenOptions("people")
		if UI.Model("people").tab.key ~= key then fail(scenario, "back on the page it is " .. UI.Model("people").tab.key) end
		ns.OpenOptions("appearance")
		for _, sec in ipairs(UI.Model("appearance").sections) do if sec.fold then UI.State().open[sec.key] = true end end
		UI.ShowTab("appearance.finer")
		UI.ScrollTo(120)
		if UI.view.scrollY ~= 120 then fail(scenario, "SKIPPED -- the folds do not scroll") end
		UI.ShowTab("appearance.themes")
		if UI.view.scrollY ~= 0 then fail(scenario, "another tab is opened " .. UI.view.scrollY .. " down") end
		ns.CloseOptions()
		ns.OpenOptions("people")
		if UI.Model("people").tab.key ~= key then fail(scenario, "opened again it is " .. UI.Model("people").tab.key) end
	end)
end

do
	local scenario = P .. "what leads to a setting or a part opens its tab, and the changed settings alone have none"
	with(scenario, { page = "people" }, function(ns, UI)
		if UI.RowShown("who.proximity") then fail(scenario, "SKIPPED -- passers-by stand under the first tab") return end
		UI.Reveal("who.proximity")
		if not UI.RowShown("who.proximity") then fail(scenario, "found, a setting of another tab is not shown") end
		UI.Reveal("who.skipPvP")
		if not UI.RowShown("who.skipPvP") or UI.Model("people").tab.key ~= "people.finer" then fail(scenario, "found, a setting of a fold is not shown") end
		UI.ShowPart("click", "click.asking")
		if UI.page ~= "click" or UI.Model("click").tab.key ~= "click.asking" then fail(scenario, "a link to a part leaves " .. tostring(UI.Model("click").tab.key)) end
		-- One changed under each of two tabs: both are there at once.
		ns.OpenOptions("people")
		ns.db.profile.sources.asked = not ns.defaults.profile.sources.asked
		ns.db.profile.filters.skipPvP = not ns.defaults.profile.filters.skipPvP
		UI.Refresh()
		UI.ShowChangedHere(true)
		if UI.header.tabs:IsShown() or not (UI.RowShown("who.asked") and UI.RowShown("who.skipPvP")) then fail(scenario, "the changed settings alone are not all there") end
		UI.ShowChangedHere(false)
		if not UI.header.tabs:IsShown() then fail(scenario, "whole again, the page has no tabs") end
	end)
end

do
	local scenario = P .. "words that lead to a part choose its tab, open its fold and wash its heading, which is itself again in a moment"
	with(scenario, { page = "self", class = "MAGE" }, function(ns, UI)
		local part
		for _, sec in ipairs(UI.Model("self").sections) do if sec.key == "self.use" then part = sec end end
		UI.ShowPart("self", "self.use")
		if part.away or not part.title:IsShown() then fail(scenario, "the part is not shown") return end
		if part.wash:IsShown() ~= true then fail(scenario, "its heading is not washed") end
		Mock.runTimers(1)
		if part.wash:IsShown() then fail(scenario, "the wash stays") end
		UI.ShowPart("people", "people.never")
		if not UI.SectionOpen(UI.Where("who.neverPaste").sec) or not UI.RowShown("who.neverPaste") then fail(scenario, "its fold is not open") end
	end)
end

do
	local scenario = P .. "every setting a page has is shown under one of its tabs, for every class, in the full view and the simple"
	for _, class in ipairs({ "PRIEST", "MAGE", "PALADIN", "WARRIOR", "HUNTER", "ROGUE", "WARLOCK", "SHAMAN", "DRUID" }) do
		for _, view in ipairs({ "full", "simple" }) do
			with(scenario, { class = class, view = view }, function(ns, UI)
				local seen = 0
				pages(ns, UI, function(id)
					local want, open = {}, UI.State().open
					for _, sec in ipairs(UI.Model(id).sections) do
						if sec.visible then
							if sec.fold then open[sec.key] = true end
							for _, e in ipairs(sec.entries) do if e.isControl and e.visible and not UI.Hidden(e.item) then want[e.path] = true end end
						end
					end
					UI.Refresh()
					eachTab(UI, function()
						for path in pairs(want) do
							if UI.Where(path).page ~= id or UI.RowShown(path) then want[path] = nil seen = seen + 1 end
						end
					end)
					for path in pairs(want) do fail(scenario, ("%s, %s: %s is under no tab of %s"):format(class, view, path, id)) end
				end)
				if seen < (view == "full" and 90 or 10) then fail(scenario, ("SKIPPED -- %s, %s: only %d settings"):format(class, view, seen)) end
			end)
		end
	end
end

do
	local scenario = P .. "too many tabs for the width go sideways, none is cut, and the chosen one is in view"
	with(scenario, { page = "achievements" }, function(ns, UI)
		local sections, turned = UI.Model("achievements").sections, 0
		for _, sec in ipairs(sections) do if sec.def.title then sec.def.title = "A long name for a part of it: " .. sec.key end end
		UI.Refresh()
		local tabs = UI.header.tabs
		eachTab(UI, function(key)
			local b = chosen(UI)
			if not (b and b:IsShown()) then fail(scenario, key .. " is chosen and out of view") end
			local _, right = FT.span(tabs, "x")
			for i = 1, tabs.count do
				local one = tabs.list[i]
				if one:IsShown() and select(2, FT.span(one, "x")) > right + 0.5 then fail(scenario, one.part.key .. " runs off the page") end
			end
			if tabs.back:IsShown() then turned = turned + 1 end
		end)
		if turned == 0 then fail(scenario, "SKIPPED -- they all fit") end
	end)
end

do
	local scenario = P .. "a section is a panel round its rows with its name in a bar, and what belongs to a setting hangs on a line"
	for _, class in ipairs({ "PRIEST", "MAGE" }) do
		with(scenario, { class = class }, function(ns, UI)
			local panels, threads = 0, 0
			pages(ns, UI, function(id)
				eachTab(UI, function()
					for _, sec in ipairs(UI.Model(id).sections) do
						if sec.visible and not sec.away and sec.title and sec.title:IsShown() and not sec.def.drawn then
							panels = panels + 1
							local box = sec.box
							if not (box and box:IsShown() and box.bar:IsShown() and box.line:IsShown()) then fail(scenario, sec.key .. " has no panel, or no bar") return end
							local left, right = FT.span(box, "x")
							local top, foot = FT.span(box, "y")
							for _, e in ipairs(sec.entries) do
								if e.visible and e.row and e.row.frame:IsShown() then
									local l, r = FT.span(e.row.frame, "x")
									local t, f = FT.span(e.row.frame, "y")
									if l < left or r > right + 0.5 or math.min(t, f) < math.min(top, foot) - 0.5 or math.max(t, f) > math.max(top, foot) + 0.5 then
										fail(scenario, e.path .. " stands out of its panel")
									end
									local hangs = e.thread ~= nil and e.thread:IsShown()
									if (e.layout.indent ~= nil) ~= hangs and not e.layout.buttons then fail(scenario, e.path .. (hangs and " hangs on a line" or " hangs on no line")) end
									if hangs then threads = threads + 1 end
								end
							end
						elseif sec.away and sec.box and sec.box:IsShown() then
							fail(scenario, sec.key .. "'s panel stays under another tab")
						end
					end
				end)
			end)
			if panels < 15 or threads < 5 then fail(scenario, "SKIPPED -- " .. panels .. " panels, " .. threads .. " lines") end
		end)
	end
end

do
	local scenario = P .. "icons are small, and a choice stands at the right end of its label on the same line"
	for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 } }) do
		with(scenario, { class = "MAGE" }, function(ns, UI)
			UI.SetWindowSize(size[1], size[2])
			for _, b in pairs(UI.rail.buttons) do if b.icon:GetWidth() > 30 then fail(scenario, "an icon of the rail is " .. b.icon:GetWidth()) end end
			local fields = 0
			pages(ns, UI, function(id)
				eachTab(UI, function()
					for _, sec in ipairs(UI.Model(id).sections) do
						for _, e in ipairs(sec.entries) do
							local row = e.row
							if e.visible and row and row.frame:IsShown() then
								if (e.kind == "toggle" or e.kind == "select") and row.icon and row.icon:IsShown() and row.icon:GetWidth() > 26 then
									fail(scenario, e.path .. "'s icon is " .. row.icon:GetWidth())
								end
								if e.kind == "select" or e.kind == "range" then
									fields = fields + 1
									if row.under then fail(scenario, e.path .. " stands under its label") end
								end
							end
						end
					end
				end)
			end)
			if fields < 15 then fail(scenario, "SKIPPED -- only " .. fields .. " fields") end
		end)
	end
end

do
	local scenario = P .. "Right now is a block of its own, a line for each thing with its name in one column"
	with(scenario, { class = "MAGE", page = "self" }, function(ns, UI)
		ns.MyselfLines = function() return { "Armor: Mage Armor is up.", "Dampen Magic: none up -- Dampen Magic is the one to cast.", "Nothing holds them back." } end
		UI.Refresh()
		local row = UI.RowFor("diagnostics.ownDiag")
		if not (row and row.frame:IsShown() and row.count == 3) then fail(scenario, "it has " .. tostring(row and row.count) .. " lines") return end
		if row.head:GetText() ~= ns.L["Right now"] then fail(scenario, "it is headed " .. tostring(row.head:GetText())) end
		local a, b, c = row.lines[1], row.lines[2], row.lines[3]
		if a.name:GetText() ~= "Armor" or a.says:GetText() ~= "Mage Armor is up." then fail(scenario, "the first reads " .. tostring(a.name:GetText()) .. ", " .. tostring(a.says:GetText())) end
		if FT.span(a.says, "x") ~= FT.span(b.says, "x") then fail(scenario, "what they say does not line up") end
		if c.name:IsShown() or FT.span(c.says, "x") ~= FT.span(a.name, "x") then fail(scenario, "a sentence with no name does not take the whole line") end
	end)
end
