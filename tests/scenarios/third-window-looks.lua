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
		ns.db.profile.firstRun = "answered"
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
	local scenario = P .. "every control ends at the right edge of its row, in the middle of it, and is as wide as its kind"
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
			if case[3] then UI.ShowPart(case[2], case[3]) end
			rows(UI, function(e)
				local first, last = control(e)
				if not first then return end
				seen[e.kind] = true
				local _, edge = FT.span(last, "x")
				local rowLeft, rowRight = FT.span(e.row.frame, "x")
				-- (A caret after a switch that has choices of its own, and room for one in its list.)
				if not near(edge, rowRight - (e.row.right or 0)) then
					fail(scenario, ("%s ends %s short of its row's edge"):format(e.path, tostring(rowRight - edge)))
				end
				local bottom, top = FT.span(last, "y")
				local rb, rt = FT.span(e.row.frame, "y")
				-- (Under its words, where they are too long for two lines beside it.)
				if e.kind ~= "number" and not e.row.under and not e.layout.head and not near((bottom + top) / 2, (rb + rt) / 2, 1.1) then
					fail(scenario, e.path .. "'s control is off the middle of its row")
				end
				if e.kind == "range" and not near(e.row.slider:GetWidth(), 107) then
					fail(scenario, ("%s's rail is %s long"):format(e.path, tostring(e.row.slider:GetWidth())))
				end
				if e.kind == "select" and e.row.field:GetWidth() < 177.5 and rowRight - rowLeft >= 178 then
					fail(scenario, ("%s's field is %s wide"):format(e.path, tostring(e.row.field:GetWidth())))
				end
			end)
		end)
	end
	for _, kind in ipairs({ "select", "range", "input", "toggle", "color", "keybinding", "number" }) do
		if not seen[kind] then fail(scenario, "SKIPPED -- no " .. kind .. " was drawn") end
	end
end

do
	local scenario = P .. "words too long for one line take two beside their control, and longer ones have it under them"
	with(scenario, { page = "people" }, function(_, UI, W)
		local row = UI.RowShown("advanced.skipSeconds") and UI.RowFor("advanced.skipSeconds")
		if not row then fail(scenario, "SKIPPED -- no slider on the page") return end
		local function one()
			row:Layout(3000)
			return W.TextHeight(row.label)
		end
		local line = one()
		local wide = W.Measure(row.label)
		-- Room for the half of them.
		local h = row:Layout(math.ceil(wide * 0.7) + 20 + row.controlW)
		if row.under or not near(W.TextHeight(row.label), 2 * line + 2, 2) then fail(scenario, "with room for two lines the words do not take them") end
		if h < 2 * line + 10 then fail(scenario, "two lines of words stand in a row " .. h .. " high") end
		row:Layout(200)
		if not row.under then fail(scenario, "with no room for them the words stay beside the slider") end
		local foot = FT.span(row.label, "y")
		local _, top = FT.span(row.box, "y")
		if not (foot and top and top <= foot + 1) then fail(scenario, "the box runs into the words") end
		local _, edge = FT.span(row.box, "x")
		local _, right = FT.span(row.frame, "x")
		if not near(edge, right) then fail(scenario, "under its words the box has left the row's edge") end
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
	local scenario = P .. "rows stand against each other, a hairline at the foot of each and none under a note"
	with(scenario, { page = "when", class = "MAGE" }, function(_, UI)
		local lined = {}
		rows(UI, function(e)
			if e.row.lined then lined[#lined + 1] = e
			elseif e.row.rule and e.kind ~= "submenu" and e.row.rule:IsShown() then fail(scenario, e.path .. " is no row and has a hairline") end
		end)
		for _, e in ipairs(lined) do
			if not e.row.rule:IsShown() then fail(scenario, e.path .. " has no hairline") end
			for _, other in ipairs(lined) do
				if other.x == e.x and other.y > e.y + e.h + 0.6 and other.y < e.y + e.h + 7.9 then
					fail(scenario, ("%s stands %s under %s"):format(other.path, tostring(other.y - e.y - e.h), e.path))
				end
			end
		end
		if #lined < 3 then fail(scenario, "SKIPPED -- no rows") end
	end)
	-- A note under a row keeps clear of it: why the round icon is greyed is one, and Earlier art's line.
	local checked = 0
	for _, page in ipairs({ "appearance", "people", "who", "quiet", "self", "services", "profiles" }) do with(scenario, { page = page }, function(_, UI)
		local before
		rows(UI, function(e)
			if before and e.sec == before.sec and e.x == before.x and e.kind == "description" and before.row.lined and e.y > before.y then
				checked = checked + 1
				if e.y - before.y - before.h < 5.5 then
					fail(scenario, ("the note %s is %s under %s"):format(e.path, tostring(e.y - before.y - before.h), before.path))
				end
			end
			before = e
		end)
	end) end
	if checked == 0 then fail(scenario, "SKIPPED -- no note under a row on any page") end
end

-- ------------------------------------------------------------------ heads
do
	local scenario = P .. "a fold is a row as wide as its column, how it stands under its name and its caret at the right"
	with(scenario, { page = "who", class = "PRIEST" }, function(_, UI)
		local fold, open
		for _, sec in ipairs(UI.Model("who").sections) do
			if sec.visible and sec.button and sec.button:IsShown() and sec.iconTex then fold = fold or sec end
			if sec.visible and not sec.fold and sec.title and sec.title:IsShown() then open = open or sec end
		end
		if not (fold and open) then fail(scenario, "SKIPPED -- not both kinds of head on the page") return end
		local b = fold.button
		if not near((FT.span(b.label, "x")) - (b.textX or 0), (FT.span(open.title, "x"))) then fail(scenario, "a fold does not start where a heading does") end
		local _, size = b.label:GetFont()
		if size ~= 14 then fail(scenario, "a fold's name is " .. tostring(size)) end
		-- What is said of it under its name, the caret after both at the right edge.
		local from, arrow = FT.span(b.chevron, "x")
		local _, edge = FT.span(b, "x")
		if not near(arrow, edge - 16) then fail(scenario, "the caret is not at the fold's right edge") end
		local x, nameEnd = FT.span(b.label, "x")
		local sx, saysEnd = FT.span(b.summary, "x")
		if not (near(x, sx) and nameEnd <= from and saysEnd <= from) then fail(scenario, "a fold's words run into its caret") end
		local foot = FT.span(b.label, "y")
		local _, top = FT.span(b.summary, "y")
		if not (top <= foot + 0.5) then fail(scenario, "how a fold stands is not under its name") end
	end)
end

do
	local scenario = P .. "the name and its line stand at one height on every page"
	with(scenario, { class = "PRIEST" }, function(_, UI)
		local name, line, from
		for _, group in ipairs(UI.Layout().groups) do
			for _, id in ipairs(group) do
				UI.ShowPage(id)
				if UI.page == id then
					local lo, hi = FT.span(UI.header.title, "y")
					local _, top = FT.span(UI.header.line, "y")
					local middle = (lo + hi) / 2
					if name and not (near(middle, name) and near(top, line)) then
						fail(scenario, ("%s's name is at %s and its line at %s, %s's at %s and %s"):format(id, middle, top, from, name, line))
					end
					name, line, from = middle, top, id
				end
			end
		end
		if not name then fail(scenario, "SKIPPED -- no page has a name") end
	end)
end

-- ------------------------------------------------------------------ round the page
do
	local scenario = P .. "the rail has one left edge for its words and one for its icons, and room for its live words at the usual size"
	with(scenario, { class = "PRIEST" }, function(ns, UI)
		-- (Every page there is: the mock has no pet journal.)
		ns.WindowLayout.useless = {}
		local listed = 0
		for _, page in ipairs({ "people", "extras" }) do
			UI.ShowPage(page)
			local words = FT.span(UI.rail.buttons.home.name, "x")
			local icons = FT.span(UI.rail.buttons.home.icon, "x")
			for key, b in pairs(UI.rail.buttons) do
				if b:IsShown() then
					listed = listed + 1
					if not near(FT.span(b.name, "x"), words) then fail(scenario, key .. "'s name does not start where Home's does") end
					local lo, hi = FT.span(b.icon, "x")
					local first, last = FT.span(UI.rail.buttons.home.icon, "x")
					if not near((lo + hi) / 2, (first + last) / 2) then fail(scenario, key .. "'s icon is not under Home's") end
				end
			end
			for _, b in ipairs(UI.rail.kids) do
				if b:IsShown() then
					listed = listed + 1
					if not near(FT.span(b.name, "x"), words) then fail(scenario, b.id .. "'s name does not start where the sections' do") end
				end
			end
			if not UI.rail.buttons.buffing.sub:IsShown() then fail(scenario, "no live word under Buffing on " .. page) end
			if icons < 14 then fail(scenario, "the icons stand " .. icons .. " in") end
		end
		if listed < 14 then fail(scenario, "SKIPPED -- only " .. listed .. " rows") end
	end)
end

do
	local scenario = P .. "the foot's words begin at the page's left edge, one after another, and none lies on another"
	with(scenario, { page = "who" }, function(ns, UI)
		local foot = UI.footer
		local edge = FT.span(UI.header.title, "x")
		if foot.changed:IsShown() then fail(scenario, "nothing is changed, and the button is there") end
		if not near(FT.span(foot.reset, "x"), edge) then fail(scenario, "alone, the reset does not start at the page's edge") end
		ns.WindowBind.Commit(UI.Item("when.whenBuffed"), "refresh")
		ns.RefreshOptionsDisplay()
		local x, last = FT.span(foot.changed, "x")
		if not (foot.changed:IsShown() and near(x, edge)) then fail(scenario, "the button of what was changed is not at the page's edge") return end
		local from, to = FT.span(foot.reset, "x")
		local news = FT.span(foot.news, "x")
		if from <= last then fail(scenario, "the reset lies on the button") end
		if foot.news:IsShown() and news <= to then fail(scenario, "what is new lies on the reset") end
	end)
end

do
	local scenario = P .. "the hem reaches the window's edge, and the scroll bar lights up and is easy to catch"
	with(scenario, { page = "people", class = "PRIEST" }, function(_, UI, W)
		local _, bar = FT.span(UI.hall.cloth.hem, "x")
		local _, edge = FT.span(UI.frame, "x")
		if edge - bar > 4.5 then fail(scenario, "the hem stops " .. tostring(edge - bar) .. " short of the edge") end
		local view, T = UI.view, W.Theme
		local insets = view.bar._ft.hitInsets or {}
		if (insets[1] or 0) > -6 or (insets[2] or 0) > -6 then fail(scenario, "the bar takes the mouse on its 5 px alone") end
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
	local scenario = P .. "a button is 32 high, on a page and in the head, whatever the page"
	with(scenario, { class = "HUNTER", page = "general" }, function(_, UI)
		local h = UI.header
		for what, b in pairs({ X = { h.close, 30 }, Snooze = { h.snooze, 32 }, ["Find a setting"] = { UI.search.box, 30 } }) do
			if b[1]:GetHeight() ~= b[2] then fail(scenario, what .. " is " .. tostring(b[1]:GetHeight()) .. " high") end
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
							if type(b) == "table" and b.plate and b:IsShown() then
								seen = seen + 1
								if b:GetHeight() ~= 32 then fail(scenario, ("%s's %s is %s high"):format(e.path, key, tostring(b:GetHeight()))) end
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
	local scenario = P .. "the half of the report in view is amber, not the gold of the button to press"
	with(scenario, { page = "diagnostics" }, function(_, UI, W)
		UI.ShowPart("diagnostics", "diagnostics.report")
		local seg = UI.RowFor("diagnostics.copyReport")
		if not (seg and seg.full and seg.short) then fail(scenario, "SKIPPED -- no report to pick") return end
		local function solid(b) return b.plate.file == "Gold" end
		if solid(seg.full) then fail(scenario, "Full check-up is solid gold") end
		if seg.full.wash:IsShown() or seg.short.wash:IsShown() then fail(scenario, "one is marked with no report in view") end
		if not solid(UI.RowFor("diagnostics.reportBug").bug) then fail(scenario, "Report a bug is not the gold one") end
		seg.full:Click()
		if not seg.full.wash:IsShown() or seg.short.wash:IsShown() then fail(scenario, "the full check-up in view is not marked") end
		seg.short:Click()
		if seg.full.wash:IsShown() or not seg.short.wash:IsShown() then fail(scenario, "after a press on Short summary it is not marked") end
	end)
end
