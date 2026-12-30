-- The options window's looks, third pass (22 December 2026): a window that fits the
-- screen, the game's own menu under its field, one line for every control, one head
-- for every section, one inset in the sidebar and one place for the footer's buttons.
--
-- Every scenario name starts with "third-window-looks:" so the mutations in
-- tests/mutations/third-window-looks.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree
local P = "third-window-looks: "

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.6) end

-- opts: screen = { w, h }, cvars, class, page, before(ns).
local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local hadCVar, hadScreen = rawget(_G, "GetCVar"), FT.screen
	local ok, err = pcall(function()
		if opts.class then
			Mock.class = opts.class
			Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		end
		if opts.screen then
			Mock.geometry = { width = opts.screen[1], height = opts.screen[2] }
			FT.screen = Mock.geometry
		end
		if opts.text then
			_G.GetCVar = function(name, ...)
				if name == "userFontScale" then return opts.text end
				if hadCVar then return hadCVar(name, ...) end
			end
		end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		if opts.class then ns.Guard("probe", ns.ProbeCapabilities) end
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		if opts.before then opts.before(ns) end
		ns.OpenOptions(opts.page or "when")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	_G.GetCVar, FT.screen = hadCVar, hadScreen
	FT.uninstall()
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function onScreen(scenario, f, what)
	local l, r = FT.span(f, "x")
	local b, t = FT.span(f, "y")
	local w, h = FT.screen.width, FT.screen.height
	if not (l and b) then fail(scenario, "SKIPPED -- " .. what .. " cannot be placed") return end
	if l < 0 or b < 0 or r > w or t > h then
		fail(scenario, ("%s is from %d to %d across and %d to %d up a screen of %d x %d"):format(what, l, r, b, t, w, h))
	end
end

-- Every row drawn on the open page: fn(entry, section).
local function rows(UI, fn)
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		for _, e in ipairs(sec.entries) do
			if e.visible and e.row and sec.visible and e.row.frame:IsShown() then fn(e, sec) end
		end
	end
end

-- ------------------------------------------------------------------ the screen
do
	local scenario = P .. "the window is whole on a screen smaller than itself, and as it was on any other"
	for _, screen in ipairs({ { 1187, 668 }, { 1069, 668 }, { 1024, 768 } }) do
		with(scenario, { screen = screen }, function(_, UI)
			onScreen(scenario, UI.frame, "the window")
			UI.SetWindowSize(99999, 99999)
			onScreen(scenario, UI.frame, "the window at its largest")
		end)
	end
	with(scenario, { screen = { 1365, 768 } }, function(_, UI)
		if UI.frame:GetScale() ~= 1 then fail(scenario, "where it fits it is drawn at " .. tostring(UI.frame:GetScale())) end
	end)
end

do
	local scenario = P .. "the window follows the game's Text Size as far as the screen has room"
	with(scenario, { screen = { 2100, 1180 }, text = "1.25" }, function(_, UI)
		if not near(UI.frame:GetScale(), 1.25, 0.001) then fail(scenario, "at 1.25 it is drawn at " .. tostring(UI.frame:GetScale())) end
		UI.SetWindowSize(99999, 99999)
		onScreen(scenario, UI.frame, "the larger window at its largest")
	end)
	with(scenario, { screen = { 1365, 768 }, text = "2" }, function(_, UI)
		onScreen(scenario, UI.frame, "with the largest text the window")
	end)
	-- Smaller text is no wish for a smaller window.
	with(scenario, { screen = { 1365, 768 }, text = "0.86" }, function(_, UI)
		if UI.frame:GetScale() ~= 1 then fail(scenario, "with small text it is drawn at " .. tostring(UI.frame:GetScale())) end
	end)
end

do
	local scenario = P .. "a new UI scale fits the open window and Report a bug to the screen, and the window keeps its place"
	with(scenario, { screen = { 1365, 768 }, before = function(ns)
		local s = ns.WindowUI.State()
		s.point, s.relPoint, s.x, s.y = "TOPLEFT", "TOPLEFT", 100, -8
	end }, function(ns, UI)
		ns.BugReport.Show()
		Mock.geometry.width, Mock.geometry.height = 1187, 668
		ns.addon:UI_SCALE_CHANGED()
		onScreen(scenario, UI.frame, "the window")
		local bug = ns.BugReport.Window()
		if bug:GetScale() * 750 > 668 then fail(scenario, "Report a bug is still drawn at " .. tostring(bug:GetScale())) end
		-- The same point of the screen, whatever the window's own units are now.
		local p = UI.frame.points[#UI.frame.points]
		local k = UI.frame:GetScale()
		if not (near(p[4] * k, 100) and near(p[5] * k, -8)) then
			fail(scenario, ("the window went from 100, -8 to %s, %s"):format(tostring(p[4] * k), tostring(p[5] * k)))
		end
	end)
	-- Kept at one scale, opened at another.
	with(scenario, { screen = { 1365, 768 }, before = function(ns)
		local s = ns.WindowUI.State()
		s.point, s.relPoint, s.x, s.y, s.scale = "TOPLEFT", "TOPLEFT", 100, -20, 0.5
	end }, function(_, UI)
		local p = UI.frame.points[#UI.frame.points]
		if not (near(p[4], 50) and near(p[5], -10)) then
			fail(scenario, ("kept at half the scale, the place reads %s, %s"):format(tostring(p[4]), tostring(p[5])))
		end
	end)
end

do
	local scenario = P .. "the first pull at the grip after opening paints the window in full"
	with(scenario, { page = "when" }, function(_, UI)
		local full, was = 0, UI.Refresh
		UI.Refresh = function(...)
			full = full + 1
			return was(...)
		end
		-- The mock's clock stands still: all of it falls in one tenth of a second.
		UI.frame:SetSize(900, 600)
		UI.Resized(false)
		local first = full
		UI.frame:SetSize(900, 640)
		UI.Resized(false)
		UI.Refresh = was
		if first ~= 1 then fail(scenario, "the size it took while hidden counted as a paint") end
		if full ~= first then fail(scenario, "a second paint in full came at once") end
	end)
end

-- ------------------------------------------------------------------ the menu
do
	local scenario = P .. "a dropdown's list and Snooze's open under their button and as wide as it"
	with(scenario, { page = "when", screen = { 1187, 668 } }, function(ns, UI)
		local had = { MenuUtil = rawget(_G, "MenuUtil"), Menu = rawget(_G, "Menu"),
			MenuVariants = rawget(_G, "MenuVariants"), AnchorUtil = rawget(_G, "AnchorUtil") }
		local opened, atCursor, entries
		local ok, err = pcall(function()
			local function Root()
				entries = 0
				local root = {}
				local function Add() entries = entries + 1 return {} end
				root.CreateRadio, root.CreateButton, root.CreateTitle, root.CreateDivider = Add, Add, Add, Add
				function root:SetMinimumWidth(w) self.least = w end
				function root:SetScrollMode() end
				return root
			end
			MenuUtil = { CreateContextMenu = function() atCursor = true end, CreateRootMenuDescription = Root }
			MenuVariants = { GetDefaultContextMenuMixin = function() return {} end }
			AnchorUtil = { CreateAnchor = function(...) return { ... } end }
			local manager = { OpenMenu = function(_, owner, root, anchor) opened = { owner, root, anchor } return {} end }
			Menu = { GetManager = function() return manager end,
				PopulateDescription = function(fill, owner, root) fill(owner, root) end }
			local function check(button, what)
				opened, atCursor = nil, nil
				-- The mock's frames know their own scale only.
				button.GetEffectiveScale = FT.scaleOf
				button:GetScript("OnClick")(button, "LeftButton")
				if atCursor or not opened then fail(scenario, what .. " opens at the pointer") return end
				local a = opened[3]
				if opened[1] ~= button or a[1] ~= "TOPLEFT" or a[2] ~= button or a[3] ~= "BOTTOMLEFT" then
					fail(scenario, what .. " does not hang under its button")
				end
				-- In the screen's units, the window being drawn smaller here.
				local want = button:GetWidth() * FT.scaleOf(button)
				if not near(opened[2].least, want) then
					fail(scenario, ("%s is %s wide under a button of %d"):format(what, tostring(opened[2].least), want))
				end
				if entries == 0 then fail(scenario, what .. " is empty") end
			end
			local row = UI.RowFor("when.whenBuffed")
			if not (row and row.field) then fail(scenario, "SKIPPED -- no dropdown on the page") return end
			check(row.field, "the list")
			check(UI.header.snooze, "Snooze's list")
			-- A client without one of the pieces still gets its menu.
			AnchorUtil = nil
			opened, atCursor = nil, nil
			row.field:GetScript("OnClick")(row.field, "LeftButton")
			if not atCursor then fail(scenario, "without the pieces no menu opens at all") end
		end)
		for name, value in pairs({ MenuUtil = 1, Menu = 1, MenuVariants = 1, AnchorUtil = 1 }) do
			_G[name] = had[name]
		end
		if not ok then error(err, 0) end
	end)
end

-- ------------------------------------------------------------------ one line
-- What a row's control is, for the kinds that stand on one line.
local function control(e)
	local row = e.row
	if e.kind == "select" then return row.field, row.field end
	if e.kind == "range" then return row.slider, row.box end
	if e.kind == "input" then return row.box, row.box end
	if e.kind == "toggle" then return row.box, row.box end
	if e.kind == "color" then return row.swatch, row.swatch end
	if e.kind == "keybinding" then return row.button, row.button end
	if e.kind == "number" then return row.box, row.up end
end

do
	local scenario = P .. "every control ends at the right edge of its row, one line high, and the fields of a column start together"
	local seen = {}
	for _, case in ipairs({ { "PALADIN", "who" }, { "MAGE", "who" }, { "MAGE", "people" }, { "MAGE", "general" }, { "HUNTER", "pet" },
		{ "HUNTER", "combat", "combat.start" }, { "PALADIN", "profiles" }, { "MAGE", "appearance", "appearance.colour" },
		{ "MAGE", "appearance", "appearance.where" } }) do
		with(scenario, { class = case[1], page = case[2], before = function(ns)
			local open = ns.WindowUI.State().open
			for _, page in pairs(ns.WindowLayout.pages) do
				for _, sec in ipairs(page.sections or {}) do if sec.key then open[sec.key] = true end end
			end
		end }, function(_, UI)
			if case[3] then UI.ShowSub(case[2], case[3]) end
			local left, from
			rows(UI, function(e)
				local first, last = control(e)
				if not first then return end
				seen[e.kind] = true
				local _, edge = FT.span(last, "x")
				local rowLeft, rowRight = FT.span(e.row.frame, "x")
				if not near(edge, rowRight) then
					fail(scenario, ("%s ends %s short of its row's edge"):format(e.path, tostring(rowRight - edge)))
				end
				local bottom, top = FT.span(last, "y")
				local rb, rt = FT.span(e.row.frame, "y")
				if e.kind ~= "number" and not (e.row.offNote and e.row.offNote:IsShown())
					and not near((bottom + top) / 2, (rb + rt) / 2, 1.1) then
					fail(scenario, e.path .. "'s control is off the middle of its row")
				end
				if e.kind ~= "toggle" and rt - rb > 40.5 and not (e.row.offNote and e.row.offNote:IsShown()) then
					fail(scenario, ("%s is %d high"):format(e.path, rt - rb))
				end
				-- Not two to a row, where each has half of it.
				if (e.kind == "select" or e.kind == "range" or e.kind == "input") and not e.layout.pair and rowRight - rowLeft > 600 then
					local x = FT.span(first, "x")
					if left and not near(x, left) then
						fail(scenario, ("%s starts at %d, %s at %d"):format(e.path, x, from, left))
					end
					left, from = x, e.path
				end
			end)
		end)
	end
	for _, kind in ipairs({ "select", "range", "input", "toggle", "color", "keybinding", "number" }) do
		if not seen[kind] then fail(scenario, "SKIPPED -- no " .. kind .. " was drawn") end
	end
end

do
	local scenario = P .. "in a narrow column a slider and a dropdown start at one place"
	-- No part of a page has two such sections side by side now: the cards' two are put
	-- in one, in columns, none of their rows paired.
	with(scenario, { page = "combat", class = "HUNTER", screen = { 2100, 1180 }, before = function(ns)
		local layout = ns.WindowLayout
		layout.spans["combat.adjust"] = nil
		for _, sec in ipairs(layout.pages.combat.sections) do
			if sec.key == "combat.adjust" then
				for i, item in ipairs(sec.items) do
					if type(item) == "table" and item.pair then sec.items[i] = item[1] end
				end
			end
		end
		layout.pages.combat.subpages[2] = { "combat.start", "combat.adjust", title = "Both" }
		layout.pages.combat.subpages[3] = { "combat.look", title = "Looks" }
	end }, function(_, UI)
		UI.SetWindowSize(1320, 800)
		UI.ShowSub("combat", "combat.start")
		local first, kinds, compared = {}, {}, 0
		rows(UI, function(e, sec)
			if not (e.kind == "select" or e.kind == "range") or not e.row.lined or e.layout.pair then return end
			local l, r = FT.span(e.row.frame, "x")
			if r - l > 600 then fail(scenario, "SKIPPED -- the page has one column") end
			local x = FT.span(e.kind == "range" and e.row.slider or e.row.field, "x")
			local was = first[sec]
			first[sec] = was or { x = x, path = e.path }
			kinds[sec] = kinds[sec] or e.kind
			if was and not near(x, was.x) then
				fail(scenario, ("%s starts at %d, %s at %d"):format(e.path, x, was.path, was.x))
			end
			if kinds[sec] ~= e.kind then compared = compared + 1 end
		end)
		if compared < 2 then fail(scenario, "SKIPPED -- " .. compared .. " sections with a slider beside a dropdown") end
	end)
end

do
	local scenario = P .. "words too long for one line stand over their control, whole"
	with(scenario, { page = "people" }, function(_, UI, W)
		local row = UI.RowShown("advanced.skipSeconds") and UI.RowFor("advanced.skipSeconds")
		if not row then fail(scenario, "SKIPPED -- no slider on the page") return end
		if row.low:IsShown() then fail(scenario, "on one line the words for the rail's ends are drawn") end
		row:Layout(220)
		local _, labelEnd = FT.span(row.label, "y")
		local labelFoot = FT.span(row.label, "y")
		local _, boxTop = FT.span(row.box, "y")
		if not (labelFoot and boxTop and boxTop <= labelFoot + 1) then fail(scenario, "the box runs into the words") end
		if not row.low:IsShown() then fail(scenario, "stacked, the rail's ends have no words") end
		if labelEnd == nil or row.label:GetWidth() < 200 then fail(scenario, "the words have no room") end
		row:Layout(row.width)
	end)
end

do
	local scenario = P .. "a refused name says why under its box, clear of the row's foot"
	with(scenario, { page = "profiles" }, function(_, UI, W)
		local row = UI.RowFor("profiles.new")
		if not row then fail(scenario, "SKIPPED -- no box for a new profile") return end
		local plain = row:Layout(row.width)
		row.error = "No."
		row.err:SetText("No.")
		row.err:Show()
		local h = row:Layout(row.width)
		local top = -row.err.points[#row.err.points][5]
		if top < 34 then fail(scenario, "the reason starts " .. tostring(top) .. " down, over the box") end
		if h < plain + W.TextHeight(row.err) + 7 then fail(scenario, "the reason has no room over the hairline") end
		row.error = nil
		row.err:Hide()
	end)
end

do
	local scenario = P .. "rows stand against each other with one hairline between, none over a note or along an edge"
	with(scenario, { page = "when", class = "MAGE" }, function(_, UI)
		local lined, dividing = {}, 0
		rows(UI, function(e, sec)
			if e.row.lined then lined[#lined + 1] = { e = e, sec = sec } end
		end)
		for _, one in ipairs(lined) do
			local e, under = one.e, false
			for _, other in ipairs(lined) do
				if other.sec == one.sec and near(other.e.y, e.y + e.h) then under = true end
				if other.sec == one.sec and other.e.y > e.y + e.h + 0.6 and other.e.y < e.y + e.h + 7.9 then
					fail(scenario, ("%s stands %s under %s"):format(other.e.path, tostring(other.e.y - e.y - e.h), e.path))
				end
			end
			if e.row.rule:IsShown() ~= under then
				fail(scenario, e.path .. (under and " has no hairline over the next row" or " has a hairline with no row under it"))
			end
			if under then dividing = dividing + 1 end
		end
		if dividing == 0 then fail(scenario, "SKIPPED -- no two rows stand together") end
	end)
	-- A note under a row keeps clear of it: Quick setup's lines under their dropdowns.
	with(scenario, { page = "general" }, function(_, UI)
		local before
		local checked = 0
		rows(UI, function(e)
			if before and e.kind == "description" and before.row.lined and e.y > before.y then
				checked = checked + 1
				if e.y - before.y - before.h < 7.5 then
					fail(scenario, ("the note %s is %s under %s"):format(e.path, tostring(e.y - before.y - before.h), before.path))
				end
			end
			before = e
		end)
		if checked == 0 then fail(scenario, "SKIPPED -- no note under a row on Home") end
	end)
end

do
	local scenario = P .. "two rows side by side share one height, however many lines the words of one take"
	with(scenario, { page = "appearance" }, function(_, UI)
		UI.ShowSub("appearance", "appearance.colour")
		local pair = {}
		rows(UI, function(e) if e.layout.pair or (pair[1] and not pair[2]) then pair[#pair + 1] = e end end)
		local a, b = pair[1], pair[2]
		if not (a and b and near(a.y, b.y)) then fail(scenario, "SKIPPED -- no pair on Colour") return end
		if not near(a.h, b.h) then fail(scenario, ("one is %s high and the other %s"):format(tostring(a.h), tostring(b.h))) end
	end)
end

-- ------------------------------------------------------------------ heads
do
	local scenario = P .. "a fold's head is the head of any other section, with its arrow at the right"
	with(scenario, { page = "who", class = "PRIEST" }, function(_, UI)
		local fold, open
		for _, sec in ipairs(UI.Model("who").sections) do
			if sec.visible and sec.button and sec.button:IsShown() and sec.iconTex then fold = fold or sec end
			if sec.visible and not sec.fold and sec.title and sec.title:IsShown() and sec.iconTex then open = open or sec end
		end
		if not (fold and open) then fail(scenario, "SKIPPED -- not both kinds of head on the page") return end
		local b = fold.button
		for _, pair in ipairs({ { b.icon, open.icon, "icon" }, { b.label, open.title, "title" } }) do
			local x, want = FT.span(pair[1], "x"), FT.span(pair[2], "x")
			if not near(x, want) then fail(scenario, ("a fold's %s is at %s, another's at %s"):format(pair[3], tostring(x), tostring(want))) end
		end
		local _, size = b.label:GetFont()
		local _, want = open.title:GetFont()
		if size ~= want then fail(scenario, "a fold's title is " .. tostring(size) .. ", another's " .. tostring(want)) end
		local arrow = FT.span(b.chevron, "x")
		local _, summary = FT.span(b.summary, "x")
		if not (arrow and summary and arrow > summary) then fail(scenario, "the arrow is not after the words at the right") end
		local _, titleEnd = FT.span(b.label, "x")
		local words = FT.span(b.summary, "x")
		if titleEnd > words then fail(scenario, "a fold's title runs into what is said at its right") end
	end)
end

do
	local scenario = P .. "the title stands at one height on every page with a scene, and at one on the rest"
	with(scenario, { class = "PRIEST" }, function(_, UI)
		local seen = {}
		for _, group in ipairs(UI.Layout().groups) do
			for _, id in ipairs(group) do
				UI.ShowPage(id)
				local m = UI.Model(id)
				if UI.page == id and m.title:IsShown() then
					local y = m.title.points[#m.title.points][5]
					local scene = UI.Layout().scenes[id] ~= nil
					local at, from = (seen[scene] or {})[1], (seen[scene] or {})[2]
					if at and y ~= at then fail(scenario, ("%s's title is %s down, %s's %s"):format(id, -y, from, -at)) end
					seen[scene] = { y, id }
				end
			end
		end
		if not (seen[true] and seen[false]) then fail(scenario, "SKIPPED -- no page has a title") end
	end)
end

-- ------------------------------------------------------------------ round the page
do
	local scenario = P .. "the sidebar has one inset and one right edge, and is not squeezed at the usual size"
	with(scenario, { class = "PRIEST" }, function(ns, UI)
		local side = UI.side
		local rail, railEnd = FT.span(side.frame, "x")
		local function inset(region, what)
			local x = FT.span(region, "x")
			if not near(x - rail, 16) then fail(scenario, ("%s starts %s in"):format(what, tostring(x - rail))) end
		end
		local function ends(region, what)
			local _, x = FT.span(region, "x")
			if not near(railEnd - x, 16) then fail(scenario, ("%s ends %s from the edge"):format(what, tostring(railEnd - x))) end
		end
		local listed = 0
		-- (Every page there is: the mock has no pet journal.)
		ns.WindowLayout.useless = {}
		for _, page in ipairs({ "people", "extras" }) do
		UI.ShowPage(page)
		inset(side.title, "the section's name")
		for id, b in pairs(side.buttons) do
			if b:IsShown() then
				listed = listed + 1
				inset(b.icon, id .. "'s icon")
				if b.icon:GetWidth() ~= 20 then fail(scenario, id .. "'s icon is " .. tostring(b.icon:GetWidth())) end
				if b.compact then fail(scenario, id .. " is drawn squeezed") end
				if b.moduleSwitch then ends(b.moduleSwitch.track, id .. "'s switch") end
			end
		end
		end
		if listed < 7 then fail(scenario, "SKIPPED -- only " .. listed .. " pages listed") end
	end)
end

do
	local scenario = P .. "the footer's line stands after the reset, and stays there from page to page"
	with(scenario, { page = "who" }, function(_, UI)
		local before = FT.span(UI.footer.about, "x")
		local room = UI.FooterRoom()
		UI.ShowPage("profiles")
		if UI.footer.reset:IsShown() then fail(scenario, "SKIPPED -- Profiles has a reset") return end
		if not near(FT.span(UI.footer.about, "x"), before) then fail(scenario, "the line moves when the page has no reset") end
		local l, r = FT.span(UI.footer.mid, "x")
		local _, reset = FT.span(UI.footer.reset, "x")
		if l < reset then fail(scenario, "the line's room begins under Reset this page") end
		if room > r - l then fail(scenario, ("the line is given %s in a room of %s"):format(tostring(room), tostring(r - l))) end
	end)
end

do
	local scenario = P .. "the tabs' bar reaches the window's edge, and the scroll bar lights up and is easy to catch"
	with(scenario, { page = "people", class = "PRIEST" }, function(_, UI, W)
		local _, bar = FT.span(UI.subbar.frame, "x")
		local _, edge = FT.span(UI.frame, "x")
		if not UI.subbar.frame:IsShown() then fail(scenario, "SKIPPED -- no tabs on People") return end
		if edge - bar > 1.5 then fail(scenario, "the bar stops " .. tostring(edge - bar) .. " short of the edge") end
		local view, T = UI.view, W.Theme
		local insets = view.bar._ft.hitInsets or {}
		if (insets[1] or 0) > -6 or (insets[2] or 0) > -4 then fail(scenario, "the bar takes the mouse on its 6 px alone") end
		local function colour(want)
			local c = view.thumb._vertexColor or view.thumb._color or {}
			return near(c[1], want[1], 0.01)
		end
		if not colour(T.barThumb) then fail(scenario, "at rest the thumb is not in its own colour") end
		view.bar:GetScript("OnEnter")(view.bar)
		if not colour(T.inkSoft) then fail(scenario, "the thumb does not light up under the pointer") end
		view.bar._grab = {}
		view.bar:GetScript("OnLeave")(view.bar)
		if not colour(T.inkSoft) then fail(scenario, "held, the thumb goes dark when the pointer slips off it") end
		view.bar:GetScript("OnMouseUp")(view.bar)
		if not colour(T.barThumb) then fail(scenario, "let go, the thumb stays lit") end
	end)
end

-- ------------------------------------------------------------------ buttons
do
	local scenario = P .. "a button is 28 high on a page and 32 in the title bar, whatever the page"
	with(scenario, { class = "HUNTER", page = "general" }, function(_, UI)
		local h = UI.header
		for what, b in pairs({ X = h.close, Snooze = h.snooze, ["Find a setting"] = UI.search.box }) do
			if b:GetHeight() ~= 32 then fail(scenario, what .. " is " .. tostring(b:GetHeight()) .. " high") end
		end
		local seen = 0
		for _, group in ipairs(UI.Layout().groups) do
			for _, id in ipairs(group) do
				UI.ShowPage(id)
				if UI.page == id then
					rows(UI, function(e)
						local row = e.row
						for _, key in ipairs({ "button", "allOn", "allOff", "run", "select", "full", "short", "bug", "setKey" }) do
							local b = row[key]
							if type(b) == "table" and b.edges and b:IsShown() then
								seen = seen + 1
								if b:GetHeight() ~= 28 then fail(scenario, ("%s's %s is %s high"):format(e.path, key, tostring(b:GetHeight()))) end
							end
						end
					end)
				end
			end
		end
		if seen < 5 then fail(scenario, "SKIPPED -- only " .. seen .. " buttons seen") end
	end)
end

do
	local scenario = P .. "the half of the report in view is outlined, not the solid gold of the button to press"
	with(scenario, { page = "diagnostics" }, function(_, UI, W)
		UI.ShowSub("diagnostics", "diagnostics.report")
		local seg = UI.RowFor("diagnostics.copyReport")
		if not (seg and seg.full) then fail(scenario, "SKIPPED -- no report to pick") return end
		local gold = W.Theme.gold
		local function solid(b) return near((b.face._vertexColor or b.face._color or {})[1], gold[1], 0.01) end
		if solid(seg.full) then fail(scenario, "Full check-up is solid gold") end
		if not seg.full.wash:IsShown() or seg.short.wash:IsShown() then fail(scenario, "the half in view is not marked") end
		if not solid(seg.run) then fail(scenario, "Run a full check-up is not the gold one") end
		seg.short:Click()
		if seg.full.wash:IsShown() or not seg.short.wash:IsShown() then fail(scenario, "after a press on Short summary it is not marked") end
	end)
end
