-- The options window's look (.agents/context/DESIGN.md): the colours, the
-- frame, the head, the rail, the page's insets and type sizes, the
-- switch, the folds with their summary, Ctrl F and what a reset names. The hall itself
-- is window-hall.lua's.
--
-- Every scenario name starts with "window-style:" so the mutations in
-- tests/mutations/window-style.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.002) end

local function same(c, want)
	return type(c) == "table" and near(c[1], want[1]) and near(c[2], want[2]) and near(c[3], want[3])
end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		if opts.class then Mock.class = opts.class end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		if opts.before then opts.before(ns) end
		ns.OpenOptions(opts.page or "who")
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

local function fontSize(fs)
	local _, size = fs:GetFont()
	return size
end

-- ------------------------------------------------------------ colours
do
	local scenario = "window-style: the window wears the design's colours: warm timber, one gold, a dull amber for on"
	with(scenario, {}, function(ns, UI)
		local C, T = UI.C, ns.WindowWidgets.Theme
		local want = {
			ink = { 0.984, 0.953, 0.898 }, hint = { 0.745, 0.680, 0.620 }, gold = { 0.925, 0.741, 0.471 }, field = { 0.075, 0.047, 0.055 },
		}
		for key, colour in pairs(want) do
			if not same(C[key], colour) then fail(scenario, "the window's " .. key .. " is not the design's") end
			if not same(T[key], colour) then fail(scenario, "the widgets' " .. key .. " is not the design's") end
		end
		if not same(C.nav, { 0.894, 0.847, 0.792 }) then fail(scenario, "the window's softer ink is not the design's") end
		-- No navy and no steel: every ground is warmer than it is blue.
		for _, key in ipairs({ "panel", "field", "head1", "modal", "btnTop", "fieldEdge", "edge", "barThumb" }) do
			if T[key][1] <= T[key][3] then fail(scenario, key .. " is a cold colour") end
		end
	end)
end

-- ------------------------------------------------------------ the frame
do
	local scenario = "window-style: the frame is 1100 x 720 with a rail of 208, a head of 100 and its tabs, a foot of 42 and insets of 24 and 26"
	-- (People: more than the least window holds on every client, so it has its tabs.)
	with(scenario, { page = "people" }, function(ns, UI)
		if UI.WIDTH ~= 1100 or UI.HEIGHT ~= 720 then fail(scenario, ("the frame is %s x %s"):format(UI.WIDTH, UI.HEIGHT)) end
		if UI.header.tabs:IsShown() or UI.HEADER ~= 100 then fail(scenario, "the head is " .. tostring(UI.HEADER) .. " high") end
		H.tabs(ns)
		UI.Refresh()
		if not UI.header.tabs:IsShown() or UI.HEADER ~= 124 then fail(scenario, "with its tabs the head is " .. tostring(UI.HEADER) .. " high") end
		if UI.SIDEBAR ~= 208 or UI.FOOTER ~= 42 then fail(scenario, ("the rail is %s wide, the foot %s high"):format(UI.SIDEBAR, UI.FOOTER)) end
		local m = UI.Model(UI.page)
		local p = UI.header.title.points[#UI.header.title.points]
		if not (p and p[4] == 24) then fail(scenario, "the page's name is not 24 in from the rail: " .. tostring(p and p[4])) end
		local e
		for _, sec in ipairs(m.sections) do
			for _, entry in ipairs(sec.entries) do
				if not e and entry.visible and entry.row and (entry.layout.indent or 0) == 0 and sec.visible and sec.title and not sec.away then e = entry end
			end
		end
		if not e then fail(scenario, "SKIPPED -- no row to measure") return end
		if not near(e.x, 24 + 16, 0.5) then fail(scenario, "a row starts " .. tostring(e.x) .. " in, not 24 and the panel's 16") end
		local right = 1100 - 208 - (e.x + e.row.frame:GetWidth())
		if not near(right, 26 + 16, 0.6) then fail(scenario, "a row ends " .. tostring(right) .. " from the right edge") end
	end)
end

-- ------------------------------------------------------------ type
do
	local scenario = "window-style: a page is named in 36, a heading 16, a label 14 and an explanation 12"
	with(scenario, { page = "people" }, function(ns, UI)
		local m = UI.Model(UI.page)
		if fontSize(UI.header.title) ~= 36 then fail(scenario, "the page's name is " .. tostring(fontSize(UI.header.title))) end
		-- After the untitled Right now line and the cards.
		local sec = m.sections[3]
		if not (sec and sec.title and fontSize(sec.title) == 16) then
			fail(scenario, "a section title is " .. tostring(sec and sec.title and fontSize(sec.title)))
		end
		local row = UI.RowFor("who.emptyWarning")
		local toggle = UI.RowFor("who.asked")
		if not (toggle and toggle.label) then fail(scenario, "SKIPPED -- no switch to measure") return end
		if fontSize(toggle.label) ~= 14 then fail(scenario, "a switch's label is " .. tostring(fontSize(toggle.label))) end
		if row and row.kind == "description" and fontSize(row.text) ~= 12 then
			fail(scenario, "an explanation is " .. tostring(fontSize(row.text)))
		end
		if fontSize(UI.header.line) ~= 14 then fail(scenario, "the line under the name is " .. tostring(fontSize(UI.header.line))) end
	end)
end

-- ------------------------------------------------------------ the switch
do
	local scenario = "window-style: a switch row is 36 high at least, its words left and its track right"
	with(scenario, { page = "people" }, function(ns, UI)
		local seen = 0
		for _, sec in ipairs(UI.Model("people").sections) do
			for _, e in ipairs(sec.entries) do
				if e.visible and e.row and e.kind == "toggle" and sec.visible and e.row.frame:IsShown() then
					seen = seen + 1
					local row = e.row
					if row.frame:GetHeight() < 36 then fail(scenario, e.path .. " is " .. tostring(row.frame:GetHeight()) .. " high") end
					local p = row.box.points and row.box.points[1]
					if not (p and p[1] == "RIGHT") then fail(scenario, e.path .. "'s track is not at the right of its row") end
				end
			end
		end
		if seen == 0 then fail(scenario, "SKIPPED -- no switch drawn on People") end
	end)
end

-- ------------------------------------------------------------ the header
do
	local scenario = "window-style: the head has Snooze, the master switch and the cross at its right, and they lie on nothing"
	with(scenario, {}, function(ns, UI)
		local h = UI.header
		if not (h.snooze and h.snooze:IsShown()) then fail(scenario, "no Snooze in the head") end
		if not (h.enabled and h.enabled.frame:IsShown()) then fail(scenario, "no master switch in the head") end
		if not (h.close and h.close:IsShown()) then fail(scenario, "no cross in the head") end
		for _, page in ipairs({ "who", "quiet", "achievements", "pet" }) do
			ns.OpenOptions(page)
			local _, name = FT.span(h.title, "x")
			local last = name
			if h.module:IsShown() then _, last = FT.span(h.module, "x") end
			for _, part in ipairs({ h.snooze, h.enabled.frame, h.close }) do
				local from, to = FT.span(part, "x")
				if from <= last then fail(scenario, ("on %s a part starts at %d, the one before ends at %d"):format(page, from, last)) end
				last = to
			end
		end
	end)
end

-- ------------------------------------------------------------ the rail
do
	local scenario = "window-style: every row of the rail is a target 24 high at least, and says Off where its module is"
	with(scenario, { page = "extras" }, function(ns, UI)
		-- (Every page there is: the mock has no pet journal.)
		ns.WindowLayout.useless = {}
		UI.Refresh()
		local seen = 0
		for _, list in ipairs({ UI.rail.buttons, UI.rail.kids }) do
			for _, b in pairs(list) do
				if b:IsShown() then
					seen = seen + 1
					if b:GetHeight() < 24 then fail(scenario, tostring(b.name:GetText()) .. " is " .. tostring(b:GetHeight()) .. " high in the rail") end
				end
			end
		end
		if seen < 12 then fail(scenario, "SKIPPED -- only " .. seen .. " rows in the rail") end
		UI.ModuleOff = function(id) return id == "services" or id == "self" end
		UI.Refresh()
		for _, b in ipairs(UI.rail.kids) do
			if b:IsShown() and b.off:IsShown() ~= (b.id == "services") then fail(scenario, b.id .. (b.off:IsShown() and " says" or " does not say") .. " Off") end
		end
		local mine = UI.rail.buttons.myself
		if mine.sub:GetText() ~= ns.L["Off"] or not mine.icon:IsDesaturated() then fail(scenario, "Myself, off, says " .. tostring(mine.sub:GetText())) end
	end)
end

-- ------------------------------------------------------------ folds
do
	local scenario = "window-style: a fold has a caret, its title in ink and a summary at the right"
	-- (Not opened by the page itself where it has the room.)
	local function before(ns) for _, sec in ipairs(ns.WindowLayout.pages.who.sections) do sec.roomy = nil end end
	with(scenario, { page = "who", before = before }, function(ns, UI)
		local fold
		for _, sec in ipairs(UI.Model("who").sections) do
			if sec.fold and sec.button and sec.visible then fold = sec break end
		end
		if not fold then fail(scenario, "SKIPPED -- no fold on Buffs I give") return end
		local b = fold.button
		if b:GetHeight() < 36 then fail(scenario, "a fold is " .. tostring(b:GetHeight()) .. " high") end
		if not b.chevron:IsShown() then fail(scenario, "a fold has no caret") end
		if not same(b.label._textColor, ns.WindowUI.C.ink) then fail(scenario, "a fold's title is not in ink") end
		local summary = b.summary:GetText() or ""
		if summary == "" then fail(scenario, "a fold says nothing at its right") end
	end)
end

-- ------------------------------------------------------------ Ctrl F
do
	local scenario = "window-style: Ctrl F puts the cursor in Find a setting and no other key is taken"
	with(scenario, {}, function(ns, UI)
		local f = UI.frame
		local down = f:GetScript("OnKeyDown")
		if not down then fail(scenario, "the window listens for no key") return end
		if not f._keyboard then fail(scenario, "the window shown takes no keys, so Ctrl F cannot be heard") end
		Mock.modifiers.ctrl = true
		down(f, "G")
		if f._propagate ~= true then fail(scenario, "Ctrl G was held back from the game") end
		if UI.search.box:HasFocus() then fail(scenario, "Ctrl G took the search box") end
		down(f, "F")
		if f._propagate ~= false then fail(scenario, "Ctrl F went on to the game too") end
		if not UI.search.box:HasFocus() then fail(scenario, "Ctrl F did not put the cursor in Find a setting") end
		UI.search.box:ClearFocus()
		Mock.modifiers.ctrl = false
		down(f, "F")
		if UI.search.box:HasFocus() or f._propagate ~= true then fail(scenario, "F alone took the search box") end
		f:Hide()
		if f._keyboard then fail(scenario, "the window holds the keyboard while shut") end
	end)
end

do
	local scenario = "window-style: opening options in a fight never changes keyboard propagation"
	with(scenario, {}, function(ns, UI)
		local f = UI.frame
		local down, old, blocked = f:GetScript("OnKeyDown"), f.SetPropagateKeyboardInput, 0
		f.SetPropagateKeyboardInput = function(self, value)
			if InCombatLockdown() then blocked = blocked + 1 return end
			return old(self, value)
		end
		Mock.modifiers.ctrl = true
		down(f, "F")
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		Mock.inCombat = true
		if f._keyboard or UI.search.box:HasFocus() then fail(scenario, "the shortcut kept the keyboard at the pull") end
		f:Hide()
		ns.addon:HandleSlash("")
		if not f:IsShown() then fail(scenario, "the options did not open") end
		down(f, "F")
		down(f, "G")
		if blocked > 0 or f._keyboard or UI.search.box:HasFocus() then fail(scenario, "a protected key change in a fight") end
		Mock.inCombat = false
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		if not f._keyboard or not f._propagate then fail(scenario, "the window failed to resume after the fight") end
		down(f, "F")
		if not UI.search.box:HasFocus() then fail(scenario, "search never came back") end
		f:Hide()
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		if f._keyboard then fail(scenario, "a closed window started listening") end
		Mock.modifiers.ctrl = false
	end)
end

-- ------------------------------------------------------------ what a reset names
do
	local scenario = "window-style: a page's reset names what it puts back"
	with(scenario, { page = "who" }, function(ns, UI)
		local W = ns.WindowWidgets
		local real, asked = W.Modal, nil
		W.Modal = function(_, text) asked = text end
		UI.footer.reset:Click()
		W.Modal = real
		if not asked then fail(scenario, "the reset did not ask") return end
		local pages = ns.WindowLayout.pages
		if not asked:find(pages.who.title, 1, true) then
			fail(scenario, "Buffs I give's reset does not name its page: " .. asked)
		end
		-- People's settings stay as they are, so the question must not name it.
		if asked:find(pages.people.title, 1, true) then
			fail(scenario, "Buffs I give's reset says it puts People back: " .. asked)
		end
		ns.OpenOptions("quiet")
		W.Modal = function(_, text) asked = text end
		asked = nil
		UI.footer.reset:Click()
		W.Modal = real
		if not (asked and asked:find(ns.WindowLayout.pages.quiet.title, 1, true)) then
			fail(scenario, "When I hold back's reset does not name it: " .. tostring(asked))
		end
	end)
end

-- ------------------------------------------------------------ search results
do
	local scenario = "window-style: a search result naming a spell of yours wears its icon"
	with(scenario, { class = "MAGE", page = "who" }, function(ns, UI)
		local box = UI.search.box
		box:SetText("Arcane Intellect")
		local change = box:GetScript("OnTextChanged")
		if change then change(box) end
		UI.RunSearch()
		local first = UI.search.buttons[1]
		if not (first and first:IsShown()) then fail(scenario, "SKIPPED -- no result for Arcane Intellect") return end
		local want = ns.WindowWidgets.SpellIcon(first.label:GetText() or "")
		if not want then fail(scenario, "SKIPPED -- the first result names no spell: " .. tostring(first.label:GetText())) return end
		if not first.icon:IsShown() then fail(scenario, "the result naming a spell has no icon") end
	end)
end

-- ------------------------------------------------------------ the window's greys
do
	local scenario = "window-style: the model's quiet grey and yellow are the window's lighter grey and ink"
	with(scenario, {}, function(ns, UI)
		local item = { def = { name = "a |cff808080b|r |cffffd100c|r" } }
		local text = ns.WindowBind.Text(item, "name") or ""
		if text:find("808080", 1, true) then fail(scenario, "a label keeps the #808080 grey, 4.2:1 on the old ground: " .. text) end
		if text:find("ffd100", 1, true) then fail(scenario, "a label keeps Blizzard's yellow: " .. text) end
		if not text:find("|cffd5c7b9b|r", 1, true) then fail(scenario, "the grey is not the window's hint colour: " .. text) end
		if not text:find("|cfff4eadbc|r", 1, true) then fail(scenario, "the yellow is not the window's ink: " .. text) end
		-- The other greys the pages write are the same one grey, white is the ink, and
		-- red keeps its meaning; in a choice's label too.
		local function choice(colour)
			local label = "|cff" .. colour .. "x|r"
			return ns.WindowBind.Values({ def = { type = "select", values = { a = label } } })[1][2]
		end
		for _, pair in ipairs({ { "888888", "d5c7b9" }, { "999999", "d5c7b9" }, { "9D9D9D", "d5c7b9" }, { "a0a0a0", "d5c7b9" },
			{ "ffffff", "f4eadb" }, { "e6c45e", "f4eadb" }, { "ff8080", "ff8080" } }) do
			local want = "|cff" .. pair[2] .. "x|r"
			local got = ns.WindowBind.Text({ def = { name = "|cff" .. pair[1] .. "x|r" } }, "name")
			if got ~= want then fail(scenario, "#" .. pair[1] .. " in a line is drawn as " .. tostring(got)) end
			got = choice(pair[1])
			if got ~= want then fail(scenario, "#" .. pair[1] .. " in a choice is drawn as " .. tostring(got)) end
		end
	end)
end

-- ------------------------------------------------------------ class icons
do
	local scenario = "window-style: a choice that is a class wears that class's icon"
	with(scenario, { page = "people" }, function(ns, UI)
		local had = rawget(_G, "CLASS_ICON_TCOORDS")
		_G.CLASS_ICON_TCOORDS = { DRUID = { 0.75, 1, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 } }
		local row = UI.RowFor("who.skipNearbyClasses")
		if not (row and row.boxes) then
			_G.CLASS_ICON_TCOORDS = had
			fail(scenario, "SKIPPED -- no classes box on People")
			return
		end
		row:Refresh()
		local found = false
		for _, hit in ipairs(row.boxes) do
			if hit.key == "DRUID" then
				found = true
				local c = hit.icon._texCoord or {}
				if not hit.icon:IsShown() then fail(scenario, "Druid has no icon") end
				if not (near(c[1], 0.75) and near(c[2], 1) and near(c[3], 0) and near(c[4], 0.25)) then
					fail(scenario, "Druid wears the wrong part of the class sheet")
				end
			end
		end
		_G.CLASS_ICON_TCOORDS = had
		if not found then fail(scenario, "SKIPPED -- no Druid among the classes") end
	end)
end

do
	local scenario = "window-style: the dropdowns of one section share a width, so their left edges line up"
	local pairsSeen = 0
	for _, page in ipairs({ "who", "people", "quiet", "click", "appearance", "self", "combat", "services", "pet" }) do
		with(scenario, { page = page }, function(ns, UI)
			local m = UI.Model(page)
			if not m then return end
			for _, sec in ipairs(m.sections) do
				if sec.fold then UI.State().open[sec.key] = true end
			end
			UI.Refresh()
			for _, sec in ipairs(m.sections) do
				-- Every dropdown of the section is given the widest one's need, its one-line boxes
				-- counted; one that needs more than 240 has its own.
				local need, rows = 0, {}
				for _, e in ipairs(sec.entries) do
					if (e.kind == "select" or e.kind == "input") and e.visible and e.row and sec.visible and e.row.frame:IsShown() and not e.layout.match then
						if (e.row.fieldNeed or 0) <= 240 then need = math.max(need, e.row.fieldNeed or 0) end
						if e.kind == "select" then rows[#rows + 1] = e end
					end
				end
				if #rows > 1 then
					pairsSeen = pairsSeen + 1
					for _, e in ipairs(rows) do
						if (e.row.matchField or 0) ~= need then
							fail(scenario, ("%s is laid out for %s, not the %s its section's widest field needs")
								:format(e.path, tostring(e.row.matchField), tostring(need)))
						end
					end
				end
			end
		end)
	end
	if pairsSeen == 0 then fail(scenario, "SKIPPED -- no section with two dropdowns to compare") end
end

-- ------------------------------------------------------------ motion
do
	local scenario = "window-style: a clicked switch slides to its new side and rests there"
	with(scenario, { page = "people" }, function(ns, UI)
		local row
		for _, sec in ipairs(UI.Model("people").sections) do
			for _, e in ipairs(sec.entries) do
				if not row and e.kind == "toggle" and e.visible and e.row and sec.visible and e.row.frame:IsShown() and not e.row.off then
					row = e.row
				end
			end
		end
		if not row then fail(scenario, "SKIPPED -- no switch to click on People") return end
		local box = row.box
		local function x()
			local p = box.knob.points and box.knob.points[1]
			return p and p[1], p and p[4]
		end
		row.hit:Click()
		local slide = box.track:GetScript("OnUpdate")
		if not slide then fail(scenario, "a click starts no slide") return end
		slide(box.track, 0.03)
		local side, at = x()
		if not (type(at) == "number" and math.abs(at) > 3.5 and math.abs(at) < 18.5) then
			fail(scenario, "part of the way through, the knob is at " .. tostring(at) .. " from its " .. tostring(side))
		end
		slide(box.track, 1)
		side, at = x()
		if box.track:GetScript("OnUpdate") then fail(scenario, "the slide goes on after its time") end
		local want = box.isOn and "RIGHT" or "LEFT"
		if side ~= want or math.abs(at) ~= 3 then
			fail(scenario, ("at rest the knob is %s from its %s, not 3 from its %s"):format(tostring(at), tostring(side), want))
		end
	end)
end

do
	local scenario = "window-style: the wheel takes the page there at once and what is drawn glides after it"
	with(scenario, { page = "people" }, function(ns, UI)
		local view = UI.view
		if (view.range or 0) < 100 then fail(scenario, "SKIPPED -- People does not scroll") return end
		view.scroll:GetScript("OnMouseWheel")(view.scroll, -1)
		if view.scrollY ~= 48 then fail(scenario, "one notch put the page at " .. tostring(view.scrollY)) end
		local glide = view.scroll:GetScript("OnUpdate")
		if not (glide and view.shown == 0) then fail(scenario, "nothing glides: drawn from " .. tostring(view.shown)) return end
		glide(view.scroll, 0.02)
		if not (view.shown and view.shown > 0 and view.shown < 48) then
			fail(scenario, "part of the way, the page is drawn at " .. tostring(view.shown))
		end
		glide(view.scroll, 1)
		if view.shown ~= nil or view.scroll:GetScript("OnUpdate") then fail(scenario, "the glide never comes to rest") end
		if view.scrollY ~= 48 then fail(scenario, "the glide moved the page to " .. tostring(view.scrollY)) end
	end)
end
