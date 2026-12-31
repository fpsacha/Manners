-- How a page of the options window lies (Options/Window/WindowFlow.lua): halves that share
-- their rows, a section alone dealt over both, what the window has over given to the rows, the
-- cards and the headings, folds two by two under one heading, a part that is off, a warning
-- with its button, and the pointer on a row.
--
-- Every scenario name starts with "window-rows:" so the mutations in
-- tests/mutations/window-rows.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "window-rows: "

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.6) end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		Mock.class = opts.class or "MAGE"
		Mock.screenWidth, Mock.screenHeight = 2100, 1400
		local ns = load(scenario)
		if not ns then return end
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.WindowLayout.useless = {}
		if opts.before then opts.before(ns) end
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions(opts.page or "people")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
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

-- Every row drawn on the open page: fn(entry, section).
local function rows(UI, fn)
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		for _, e in ipairs(sec.entries) do
			if e.visible and e.row and sec.visible and UI.SectionOpen(sec) and e.row.frame:IsShown() then fn(e, sec) end
		end
	end
end

local function section(UI, key)
	for _, sec in ipairs(UI.Model(key:match("^(%a+)%.")).sections) do if sec.key == key then return sec end end
end

-- ------------------------------------------------------------ shared rows
do
	local scenario = P .. "a row at the left and the one beside it are equally high and stand at one height"
	local beside = 0
	for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 }, { 1700, 1000 } }) do
		for _, class in ipairs({ "MAGE", "PALADIN", "HUNTER" }) do
			with(scenario, { class = class }, function(ns, UI)
				UI.SetWindowSize(size[1], size[2])
				local open = UI.State().open
				for _, page in pairs(ns.WindowLayout.pages) do
					for i, sec in ipairs(page.sections) do if sec.fold and i % 2 == 0 then open[sec.key] = true end end
				end
				pages(ns, UI, function(id)
					local middle = UI.Measures().x + UI.PageWidth() / 2
					local left, right = {}, {}
					rows(UI, function(e)
						if e.row.lined and e.x + e.row.frame:GetWidth() < middle + 1 then left[#left + 1] = e
						elseif e.row.lined and e.x > middle - 1 then right[#right + 1] = e end
					end)
					for _, a in ipairs(left) do
						for _, b in ipairs(right) do
							-- One that reaches into the other's height is its neighbour.
							if a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5 then
								beside = beside + 1
								if not (near(a.y, b.y) and near(a.h, b.h)) then
									fail(scenario, ("%s, %d wide, %s: %s is %s high at %s, %s beside it %s at %s"):format(class, size[1], id,
										a.path, tostring(a.h), tostring(a.y), b.path, tostring(b.h), tostring(b.y)))
								end
							end
						end
					end
				end)
			end)
		end
	end
	if beside < 20 then fail(scenario, "SKIPPED -- only " .. beside .. " rows stand beside another") end
end

do
	local scenario = P .. "no part of a page lies on another, nor leaves the page's width"
	for _, class in ipairs({ "MAGE", "HUNTER" }) do
		with(scenario, { class = class }, function(ns, UI)
			for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 } }) do
				UI.SetWindowSize(size[1], size[2])
				pages(ns, UI, function(id)
					local m, wide, list = UI.Measures(), UI.PageWidth(), {}
					local function Add(name, x, y, w, h) if h > 0 then list[#list + 1] = { name, x, y, w, h } end end
					for _, sec in ipairs(UI.Model(id).sections) do
						local b = sec.button
						if b and b:IsShown() then Add(sec.key, sec.left + m.x - UI.PANEL_PAD, sec.y, b:GetWidth(), b:GetHeight()) end
					end
					-- (What stands on the cloth is over the page, the switch or link of a heading in it.)
					rows(UI, function(e) if not (e.layout.head or e.sec.def.cloth) then Add(e.path, e.x, e.y, e.row.frame:GetWidth(), e.h) end end)
					for i, a in ipairs(list) do
						if a[2] < m.x - 0.6 or a[2] + a[4] > m.x + wide + 0.6 then fail(scenario, ("%s: %s leaves the page"):format(id, a[1])) end
						for k = i + 1, #list do
							local b = list[k]
							if a[2] < b[2] + b[4] - 1 and b[2] < a[2] + a[4] - 1 and a[3] < b[3] + b[5] - 1 and b[3] < a[3] + a[5] - 1 then
								fail(scenario, ("%s at %d: %s lies on %s"):format(id, size[1], a[1], b[1]))
							end
						end
					end
				end)
			end
		end)
	end
end

do
	local scenario = P .. "a tall thing stands beside several rows, which keep their own height"
	with(scenario, { page = "click", before = function(ns)
		ns.db.profile.prompt.thankWhisper, ns.db.profile.speech.enabled = true, true
	end }, function(_, UI)
		local e = UI.Where("click.thankOwn").e
		local least, beside = UI.Measures().row, 0
		if e.h < 2 * least then fail(scenario, "SKIPPED -- the box of lines is no taller than two rows") return end
		rows(UI, function(other)
			if other ~= e and other.row.lined and other.x > e.x and other.y + other.h > e.y and other.y < e.y + e.h then
				beside = beside + 1
				if other.h > 1.5 * least then fail(scenario, ("%s is %s high beside the box"):format(other.path, tostring(other.h))) end
			end
		end)
		if beside == 0 then fail(scenario, "SKIPPED -- nothing stands beside the box of lines") end
	end)
end

-- ------------------------------------------------------------ a section alone
do
	local scenario = P .. "a section alone deals its rows over both halves, and no choice is parted from its switch"
	with(scenario, { page = "click", before = function(ns)
		ns.db.profile.sources.ask = true
	end }, function(ns, UI)
		local sec = section(UI, "click.asking")
		local left, right, switch = 0, 0, nil
		for _, e in ipairs(sec.entries) do
			if e.visible and e.row.frame:IsShown() and e ~= sec.head then
				if e.x < UI.PageWidth() / 2 then left = left + 1 else right = right + 1 end
			end
		end
		if left == 0 or right == 0 then fail(scenario, ("asking has %d rows at the left and %d at the right"):format(left, right)) end
		-- Two switches, the second with two choices under it.
		ns.db.profile.prompt.showQueue = true
		ns.OpenOptions("appearance")
		UI.State().open = { ["appearance.queue"] = true }
		ns.RefreshOptionsDisplay()
		local fold = section(UI, "appearance.queue")
		if not (UI.RowShown("appearance.queueRows") and UI.RowShown("appearance.clickRows")) then fail(scenario, "SKIPPED -- the list has no choices under it") end
		if not near(fold.button:GetWidth(), UI.PageWidth()) then fail(scenario, "an open fold is " .. fold.button:GetWidth() .. " wide") end
		for _, e in ipairs(fold.entries) do
			if e.level == 0 then switch = e
			elseif e.visible and switch and math.abs(e.x - switch.x) > 40 then fail(scenario, e.path .. " is parted from " .. switch.path) end
		end
	end)
end

-- ------------------------------------------------------------ the page fills
do
	local scenario = P .. "what the window has over goes to the rows, then the room over the headings, and the rest stays at the foot"
	with(scenario, { page = "quiet" }, function(_, UI, W)
		local function look()
			local least, most = math.huge, 0
			rows(UI, function(e) if e.row.lined and not e.row.big then least, most = math.min(least, e.h), math.max(most, e.h) end end)
			return least, most, UI.view.content
		end
		-- Room and to spare: every row at its most, and no more.
		UI.SetWindowSize(1291, 1161)
		local m = UI.Measures()
		local least, most, content = look()
		if least ~= m.rowMost or most ~= m.rowMost then fail(scenario, ("with room to spare the rows are %s to %s high"):format(least, most)) end
		if content > UI.view.height then fail(scenario, "the page was made to scroll") end
		-- Those with an icon to theirs.
		rows(UI, function(e) if e.row.big and not near(e.h, m.foldMost) then fail(scenario, e.path .. " is " .. e.h .. " high with room to spare") end end)
		local busy, mana = section(UI, "quiet.busy"), section(UI, "quiet.mana")
		local last = 0
		for _, e in ipairs(busy.entries) do if e.visible then last = math.max(last, e.y + e.h) end end
		if mana.column == busy.column and mana.y - last < 21 then fail(scenario, "a heading has " .. (mana.y - last) .. " over it") end
		-- A page longer than the window keeps the least of everything.
		UI.State().open = {}
		UI.SetWindowSize(1291, 870)
		UI.ShowPage("people")
		least = look()
		if least ~= m.row then fail(scenario, "on a page that scrolls the least row is " .. tostring(least)) end
		if UI.view.range <= 0 then fail(scenario, "SKIPPED -- People fits") end
	end)
	-- Between the two: the page ends where the window does.
	with(scenario, {}, function(ns, UI)
		H.tabs(ns)
		local seen = false
		for _, id in ipairs({ "self", "profiles", "general", "click", "people" }) do
			ns.OpenOptions(id)
			for h = 860, 1160, 25 do
				UI.SetWindowSize(1291, h)
				local m, middle, high = UI.Measures(), false, {}
				rows(UI, function(e) if e.row.lined then high[e.h] = true end end)
				for each in pairs(high) do if each > m.row and each < m.rowMost then middle = true end end
				if middle and UI.view.range == 0 then
					seen = true
					if UI.view.content < UI.view.height - 24 then
						fail(scenario, ("%s, %d high: %d are left empty and the rows are not at their most"):format(id, h, UI.view.height - UI.view.content))
					end
					-- Come to from a page with tabs, whose head is higher.
					local content = UI.view.content
					ns.OpenOptions("appearance")
					ns.OpenOptions(id)
					if not near(UI.view.content, content) then
						fail(scenario, ("%s, %d high: %s tall, and %s after a page with tabs"):format(id, h, tostring(content), tostring(UI.view.content)))
					end
				end
			end
		end
		if not seen then fail(scenario, "SKIPPED -- no size between the least and the most") end
	end)
end

do
	local scenario = P .. "picture cards grow after the rows, to their most"
	with(scenario, { page = "extras" }, function(_, UI)
		UI.SetWindowSize(1291, 1161)
		local row
		rows(UI, function(e) if e.kind == "cards" then row = e.row end end)
		if not row then fail(scenario, "SKIPPED -- no cards on Extras") return end
		local h = row.shown[1]:GetHeight()
		if not near(h, 227) then fail(scenario, "with all the room there is a card is " .. tostring(h) .. " high") end
		UI.SetWindowSize(1291, 860)
		UI.SetWindowSize(1100, 720)
		if row.shown[1]:GetHeight() > 227.5 then fail(scenario, "a card is " .. tostring(row.shown[1]:GetHeight())) end
	end)
end

-- ------------------------------------------------------------ folds
do
	local scenario = P .. "folds stand two by two under one heading, and one that is opened takes the page's width"
	with(scenario, { page = "people" }, function(ns, UI)
		UI.State().open = {}
		ns.RefreshOptionsDisplay()
		local folds, m = {}, UI.Model("people")
		for _, sec in ipairs(m.sections) do if sec.visible and sec.fold then folds[#folds + 1] = sec end end
		if #folds < 3 then fail(scenario, "SKIPPED -- " .. #folds .. " folds on People") return end
		if not (m.finer.title:IsShown() and m.finer.title:GetText() == ns.L["The finer points"] and m.finer.y < folds[1].y) then
			fail(scenario, "no heading stands over them")
		end
		if not (near(folds[1].y, folds[2].y) and folds[2].left > folds[1].left and folds[3].y > folds[1].y) then
			fail(scenario, "they do not stand two by two")
		end
		-- How each stands, whole.
		for _, sec in ipairs(folds) do
			local b = sec.button
			if (b.summary:GetText() or "") == "" then fail(scenario, sec.key .. " says nothing of how it stands") end
			if UI.TextHeight(b.label) + UI.TextHeight(b.summary) > b:GetHeight() then fail(scenario, sec.key .. "'s words are higher than it") end
		end
		folds[2].button:GetScript("OnClick")(folds[2].button)
		if not near(folds[2].button:GetWidth(), UI.PageWidth()) or folds[2].y <= folds[1].y then fail(scenario, "opened, a fold does not take the width of the page") end
		if folds[3].y < folds[2].y + folds[2].button:GetHeight() then fail(scenario, "the next fold lies on the settings of the open one") end
		local n = 0
		for _, e in ipairs(folds[2].entries) do
			if e.visible and e.row.frame:IsShown() then
				n = n + 1
				if e.y < folds[2].y + folds[2].button:GetHeight() - 0.5 or e.y + e.h > folds[3].y + 0.5 then fail(scenario, e.path .. " is not under its fold") end
			end
		end
		if n == 0 then fail(scenario, "the open fold shows nothing") end
	end)
end

do
	local scenario = P .. "a shut fold with changes has one ribbon that counts them, and none once it is open"
	with(scenario, { page = "people" }, function(ns, UI)
		UI.State().open = {}
		local f = ns.db.profile.filters
		f.skipSameClass, f.skipGuilds = not ns.defaults.profile.filters.skipSameClass, "all"
		ns.RefreshOptionsDisplay()
		local sec = section(UI, "people.skip")
		local b, want = sec.button, UI.SectionChanges(sec)
		if want < 1 then fail(scenario, "SKIPPED -- nothing in it is changed") return end
		if not b.dot:IsShown() or b.count ~= want then fail(scenario, ("its ribbon counts %s, not %d"):format(tostring(b.count), want)) end
		b:GetScript("OnClick")(b)
		if b.dot:IsShown() then fail(scenario, "open, the fold has a ribbon beside those of its rows") end
	end)
end

-- ------------------------------------------------------------ an off part
do
	local scenario = P .. "a part that is off shows what it would do, with its switch in its heading"
	for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 } }) do
		with(scenario, { page = "profiles" }, function(ns, UI, W)
			UI.SetWindowSize(size[1], size[2])
			local sec = section(UI, "profiles.auto")
			local head = sec and sec.head
			if not (head and head.path == "profiles.autoEnabled" and head.row.frame:IsShown()) then fail(scenario, "Switch automatically has no switch in its heading") return end
			-- In the bar: level with its words, a step in from the panel's right edge.
			local lo, hi = FT.span(sec.title, "y")
			local slo, shi = FT.span(head.row.box, "y")
			if not near((lo + hi) / 2, (slo + shi) / 2, 1.5) then fail(scenario, "the switch is not level with the heading") end
			local _, edge = FT.span(head.row.box, "x")
			local _, wall = FT.span(sec.box, "x")
			if not near(wall - edge, UI.PANEL_PAD, 1.1) then fail(scenario, "the switch is " .. (wall - edge) .. " in from its panel's edge") end
			if sec.rule:IsShown() then fail(scenario, "a hairline runs through the bar") end
			if head.row.label:IsShown() then fail(scenario, "the switch says again what the heading says") end
			local art = sec.offPart
			if not (art and art:IsShown() and art.art.name == "places" and (art.says:GetText() or "") ~= "") then
				fail(scenario, "off, nothing shows what it would do")
				return
			end
			local low, high = FT.span(art, "y")
			local bl, bh = FT.span(sec.box, "y")
			if math.min(low, high) < math.min(bl, bh) + 4 or math.max(low, high) > math.max(bl, bh) then fail(scenario, "what it would do stands out of its panel") end
			W.Apply(head.row, true)
			ns.RefreshOptionsDisplay()
			if art:IsShown() then fail(scenario, "on, it still shows what it would do") end
			-- The search leads to a switch that stands in a heading.
			if UI.Reveal("profiles.autoEnabled") ~= head then fail(scenario, "the switch is not found") end
			-- A name too long for the bar takes a second line before the switch.
			sec.def.title = ("A long name of a part "):rep(size[1] == 1100 and 5 or 6)
			sec.headerItem = nil
			UI.Refresh()
			if select(2, FT.span(sec.title, "x")) > (FT.span(head.row.box, "x")) then fail(scenario, "a long name runs through the switch") end
			-- Changed, the ribbon stands before the heading.
			ns.OpenOptions("click")
			local line = section(UI, "click.line")
			W.Apply(line.head.row, true)
			ns.RefreshOptionsDisplay()
			local sign = line.head.row.mark
			if not (sign and sign:IsShown()) then fail(scenario, "the heading has no ribbon with its switch changed") return end
			if select(2, FT.span(sign, "x")) > (FT.span(line.title, "x")) then fail(scenario, "the ribbon is not before the heading") end
		end)
	end
end

-- ------------------------------------------------------------ a warning
do
	local scenario = P .. "a warning has the game's sign, and the button that mends it at the end of its words"
	with(scenario, { page = "people", before = function()
		local real = rawget(_G, "GetCVar")
		rawset(_G, "GetCVar", function(name)
			if tostring(name):find("nameplateShowFriend") then return "0" end
			return real and real(name)
		end)
	end }, function(_, UI)
		UI.SetWindowSize(1291, 1161)
		local note, press = UI.Where("who.strangersPlatesNote").e, UI.Where("who.strangersShowPlates").e
		if not (UI.RowShown("who.strangersPlatesNote") and UI.RowShown("who.strangersShowPlates")) then
			fail(scenario, "SKIPPED -- no warning about the nameplates")
			return
		end
		if not (note.row.sign and note.row.sign:IsShown()) then fail(scenario, "the warning has no sign") end
		local _, words = FT.span(note.row.frame, "x")
		local from = FT.span(press.row.frame, "x")
		if from < words then fail(scenario, "its button stands on the words") end
		if press.y > note.y + note.h or press.y + press.h < note.y then fail(scenario, "its button is not beside it") end
	end)
end

-- ------------------------------------------------------------ the pointer
do
	local scenario = P .. "the pointer anywhere on a row washes it, and a changed one offers its Reset before the control"
	with(scenario, { page = "who" }, function(ns, UI, W)
		UI.SetWindowSize(1291, 1161)
		local path = "when.whenBuffed"
		local row = UI.RowFor(path)
		local f = row.frame
		f:GetScript("OnEnter")(f)
		if not row.wash:IsShown() then fail(scenario, "the row is not washed with the pointer on its words") end
		if row.reset and row.reset:IsShown() then fail(scenario, "Reset is offered where nothing was changed") end
		f:GetScript("OnLeave")(f)
		if row.wash:IsShown() then fail(scenario, "the wash stays") end
		ns.WindowBind.Commit(UI.Item(path), "refresh")
		ns.RefreshOptionsDisplay()
		row.field:GetScript("OnEnter")(row.field)
		if not row.wash:IsShown() then fail(scenario, "the row is not washed with the pointer on its field") end
		if not (row.reset and row.reset:IsShown()) then fail(scenario, "a changed row offers no Reset") return end
		local _, to = FT.span(row.reset, "x")
		local from = FT.span(row.field, "x")
		local low = FT.span(row.reset, "y")
		local _, top = FT.span(row.field, "y")
		if to > from and top > low then fail(scenario, "Reset lies on the control") end
		row.reset:Click()
		if ns.WindowBind.Value(UI.Item(path)) == "refresh" then fail(scenario, "Reset puts nothing back") end
		-- Greyed, the row takes no wash.
		row.off = true
		f:GetScript("OnEnter")(f)
		if row.wash:IsShown() then fail(scenario, "a greyed row is washed") end
	end)
end

do
	local scenario = P .. "Escape puts an open list of ticks away and leaves the window"
	with(scenario, { page = "people" }, function(ns, UI, W)
		local row = UI.RowFor("who.skipNearbyClasses")
		if not (row and row.field) then fail(scenario, "SKIPPED -- no list of classes") return end
		row.field:Click()
		local down, went = UI.frame:GetScript("OnKeyDown"), nil
		UI.frame.SetPropagateKeyboardInput = function(_, on) went = on end
		down(UI.frame, "ESCAPE")
		if W.ListOpen() or went ~= false or not UI.frame:IsShown() then fail(scenario, "Escape goes past the open list") end
		down(UI.frame, "ESCAPE")
		if went ~= true then fail(scenario, "with no list open Escape is kept from the game") end
	end)
end

do
	local scenario = P .. "a switch another setting holds off is drawn off whatever is saved, with the reason under its words; a fight changes nothing of how it looks"
	with(scenario, { page = "general" }, function(ns, UI)
		UI.State().open = { ["general.minimap"] = true }
		ns.db.profile.verbose, ns.db.profile.silentChat = true, false
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("general.verbose")
		if not (UI.RowShown("general.verbose") and row.box.isOn) then fail(scenario, "SKIPPED -- the switch is not on to begin with") return end
		local plain = row.height
		ns.db.profile.silentChat = true
		ns.RefreshOptionsDisplay()
		if row.box.isOn then fail(scenario, "held off, it is drawn on") end
		if ns.db.profile.verbose ~= true then fail(scenario, "what was saved is gone") end
		if not (row.offNote and row.offNote:IsShown()) then fail(scenario, "it does not say why") return end
		-- Under the words, over the hairline, clear of the switch.
		local foot = FT.span(row.label, "y")
		local low, top = FT.span(row.offNote, "y")
		local _, right = FT.span(row.offNote, "x")
		if top > foot + 0.5 or low < (FT.span(row.frame, "y")) + 2 then fail(scenario, "the reason is not between the words and the hairline") end
		if right > (FT.span(row.box, "x")) then fail(scenario, "the reason runs under the switch") end
		if row.height < plain then fail(scenario, "with the reason the row is lower") end
		ns.db.profile.silentChat = false
		ns.RefreshOptionsDisplay()
		if not row.box.isOn or row.offNote:IsShown() then fail(scenario, "the reason gone, the switch is not as it was saved") end
		-- One that waits for the end of a fight.
		ns.OpenOptions("combat")
		local waits
		rows(UI, function(e) if e.kind == "toggle" and not e.layout.head and e.row.box.isOn then waits = waits or e.row end end)
		if not waits then fail(scenario, "SKIPPED -- no switch is on under Fight") return end
		local def, was = waits.item.def, waits.item.def.disabled
		def.disabled = function() return true end
		Mock.inCombat = true
		local note = ns.WindowLayout.offNotes[waits.item.path]
		ns.WindowLayout.offNotes[waits.item.path] = ns.L["Available after the fight."]
		waits:Refresh()
		waits:Layout(waits.width)
		if not (waits.off and waits.offNote and waits.offNote:GetText()) then fail(scenario, "SKIPPED -- the switch is not greyed with a reason") end
		if not waits.box.isOn then fail(scenario, "in a fight a switch that is on is drawn off") end
		def.disabled = was
		ns.WindowLayout.offNotes[waits.item.path] = note
		Mock.inCombat = false
	end)
end
