-- The hall round the options window's pages (WindowHall.lua, WindowRail.lua, WindowChrome.lua,
-- the results of WindowSearch.lua): the two sets of measures, the one left edge, the rail with
-- the open section's pages in it, the links down a long page, the foot's count of what was
-- changed with the ribbon and the Reset of each row, and what is new.
--
-- Every scenario name starts with "window-hall:" so the mutations in
-- tests/mutations/window-hall.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "window-hall: "

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.6) end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		Mock.class = opts.class or "PRIEST"
		Mock.screenWidth = 2100
		local ns = load(scenario)
		if not ns then return end
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		-- (Every page there is: the mock has no pet journal.)
		ns.WindowLayout.useless = {}
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions(opts.page or "general")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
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

-- The ribbons drawn on the page.
local function ribbons(UI)
	local n = 0
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		for _, e in ipairs(sec.entries) do
			local row = e.row
			if row and row.frame:IsShown() then
				if row.mark and row.mark:IsShown() then n = n + 1 end
				for _, part in ipairs(row.marks or {}) do if part.mark:IsShown() then n = n + 1 end end
			end
		end
	end
	return n
end

-- ------------------------------------------------------------ the measures
do
	local scenario = P .. "two sets of measures and none between, and the page stops at 1160"
	with(scenario, { page = "who" }, function(_, UI)
		for _, case in ipairs({ { 1100, 720, 208 }, { 1199, 1000, 208 }, { 1700, 859, 208 }, { 1200, 860, 214 }, { 1291, 1161, 214 } }) do
			UI.WIDTH, UI.HEIGHT = case[1], case[2]
			if UI.Measures().rail ~= case[3] then
				fail(scenario, ("%d by %d the rail is %d wide, not %d"):format(case[1], case[2], UI.Measures().rail, case[3]))
			end
			local m = UI.Measures()
			local want = math.min(1160, case[1] - m.rail - m.x - m.right)
			if UI.PageWidth() ~= want then fail(scenario, ("%d wide the page is %d, not %d"):format(case[1], UI.PageWidth(), want)) end
		end
	end)
end

-- ------------------------------------------------------------ one edge
do
	local scenario = P .. "the name, its line, the headings, the folds and the rows of a page start at one edge"
	for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 } }) do
		with(scenario, {}, function(ns, UI)
			UI.SetWindowSize(size[1], size[2])
			pages(ns, UI, function(id)
				local edge = FT.span(UI.header.title, "x")
				local line = FT.span(UI.header.line, "x")
				if not near(line, edge, 1.6) then fail(scenario, ("%s: its line starts %s from its name"):format(id, tostring(line - edge))) end
				for _, sec in ipairs(UI.Model(id).sections) do
					if sec.visible and sec.column == 1 then
						local head = sec.button and sec.button:IsShown() and sec.button or sec.title and sec.title:IsShown() and sec.title
						if head and not near((FT.span(head, "x")), edge) then
							fail(scenario, ("%s: %s starts %s from the name"):format(id, sec.key, tostring(FT.span(head, "x") - edge)))
						end
						for _, e in ipairs(sec.entries) do
							if e.visible and e.row and e.row.frame:IsShown() and e.x and UI.SectionOpen(sec)
								and not e.layout.indent and not e.layout.pair and e.x < UI.Measures().x - 0.5 then
								fail(scenario, ("%s: %s starts left of the page"):format(id, e.path))
							end
						end
					end
				end
			end)
		end)
	end
end

-- ------------------------------------------------------------ the rail
do
	local scenario = P .. "the pages of the open section stand under it, the one in view in gold, and nothing moves but them"
	with(scenario, {}, function(ns, UI)
		local C, rail = UI.C, UI.rail
		local pitch
		pages(ns, UI, function(id)
			if pitch and rail.pitch ~= pitch then fail(scenario, ("on %s the rows stand %d apart, %d before"):format(id, rail.pitch, pitch)) end
			pitch = rail.pitch
			local sec = UI.SectionOf(id)
			local listed = UI.SectionListed(sec)
			local open = rail.buttons[sec.key]
			local shown, gold = 0, nil
			for _, b in ipairs(rail.kids) do
				if b:IsShown() then
					shown = shown + 1
					if b.id ~= listed[shown] then fail(scenario, ("on %s the row %d under %s is %s"):format(id, shown, sec.key, b.id)) end
					local c = b.name._textColor
					if near(c[1], C.gold[1], 0.01) and near(c[3], C.gold[3], 0.01) then gold = b.id end
					-- Under its section and over the next.
					local _, top = FT.span(b, "y")
					local foot = FT.span(open, "y")
					if top > foot + 0.5 then fail(scenario, b.id .. " is not under " .. sec.key) end
				end
			end
			if sec.foot or #listed < 2 then
				if shown > 0 then fail(scenario, id .. " has rows of its own under its section") end
			elseif shown ~= #listed or gold ~= id then
				fail(scenario, ("on %s there are %d rows of %d, and %s is gold"):format(id, shown, #listed, tostring(gold)))
			end
		end)
		-- A press on one opens it.
		ns.OpenOptions("who")
		for _, b in ipairs(rail.kids) do
			if b:IsShown() and b.id == "quiet" then b:GetScript("OnClick")(b) break end
		end
		if UI.page ~= "quiet" then fail(scenario, "a press on When I hold back opened " .. UI.page) end
	end)
end

do
	local scenario = P .. "a live word that has no room gives way to a shorter one, and is never cut"
	with(scenario, { page = "who" }, function(ns, UI)
		local states = ns.WindowLayout.states
		local b = UI.rail.buttons.buffing
		local long, short = ("Everybody who walks past "):rep(3), "Everybody"
		states.people = function() return long, short end
		UI.Refresh()
		if not b.sub:IsShown() or b.sub:GetText() ~= short then fail(scenario, "it says " .. tostring(b.sub:GetText())) end
		states.people = function() return long end
		UI.Refresh()
		if b.sub:IsShown() then fail(scenario, "with no shorter one it is cut: " .. tostring(b.sub:GetText())) end
		if b.live ~= UI.Plain(long) then fail(scenario, "the tip has lost the word") end
	end)
end

do
	local scenario = P .. "a page's name too long for the rail has two lines, and what is under it moves down"
	with(scenario, { page = "who" }, function(ns, UI)
		local function kid(id)
			for _, b in ipairs(UI.rail.kids) do if b:IsShown() and b.id == id then return b end end
		end
		local page = ns.WindowLayout.pages.who
		local was, high = page.title, kid("who"):GetHeight()
		page.title = "The buffs I give to everybody"
		UI.Refresh()
		local b = kid("who")
		if UI.TextHeight(b.name) > b:GetHeight() + 0.5 or b:GetHeight() <= high then
			fail(scenario, ("its name is %s high in a row of %s"):format(tostring(UI.TextHeight(b.name)), tostring(b:GetHeight())))
		end
		local foot = FT.span(b, "y")
		local _, top = FT.span(kid("quiet"), "y")
		if top > foot + 0.5 then fail(scenario, "the page after it lies on it") end
		page.title = was
	end)
end

-- ------------------------------------------------------------ the links down a page
do
	local scenario = P .. "a page that scrolls has a link to each of its headings, Home and a page that fits have none"
	local seen = {}
	for _, size in ipairs({ { 1100, 720 }, { 1291, 1161 } }) do
		with(scenario, {}, function(ns, UI)
			UI.SetWindowSize(size[1], size[2])
			pages(ns, UI, function(id)
				local jumps, m = UI.header.jumps, UI.Measures()
				-- Folds under one heading are led to by that one.
				local headings, finer = 0, UI.Model(id).finer
				for _, sec in ipairs(UI.Model(id).sections) do
					if sec.visible and (sec.def.title or sec.headerItem) and not (finer.visible and UI.AsFold(sec)) then headings = headings + 1 end
				end
				if finer.visible then headings = headings + 1 end
				local want = id ~= "general" and headings > 1 and UI.view.content > UI.HEIGHT - UI.header.base - UI.FOOTER
				seen[want and "long" or "fits"] = true
				if jumps:IsShown() ~= want then
					fail(scenario, ("%s, %d of %d high, %s links"):format(id, UI.view.content, UI.HEIGHT - UI.header.base - UI.FOOTER, want and "has no" or "has"))
				end
				if UI.HEADER ~= UI.header.base + (want and m.jumps or 0) then fail(scenario, id .. "'s head is " .. UI.HEADER .. " high") end
				if not want then return end
				if jumps.count ~= headings then fail(scenario, ("%s has %d links for %d headings"):format(id, jumps.count, headings)) end
				-- None cut: every one drawn ends before the caret, and the caret says there are more.
				local _, last = FT.span(jumps, "x")
				local drawn = 0
				for i = 1, jumps.count do
					local link = jumps.links[i]
					if link:IsShown() then
						drawn = drawn + 1
						local _, to = FT.span(link, "x")
						if to > last - 23 then fail(scenario, ("%s: %s runs into the caret"):format(id, tostring(link.label:GetText()))) end
						if link:GetWidth() < UI.TextWidth(link.label) then fail(scenario, id .. ": a link is cut") end
					end
				end
				if jumps.more:IsShown() ~= (drawn < jumps.count) then fail(scenario, id .. ": the caret does not say whether there are more") end
			end)
		end)
	end
	if not (seen.long and seen.fits) then fail(scenario, "SKIPPED -- not both kinds of page") end
end

do
	local scenario = P .. "a link scrolls to its heading, opens its fold and washes it, and hides nothing"
	with(scenario, { page = "appearance" }, function(ns, UI)
		local jumps, plain, fold = UI.header.jumps, nil, nil
		-- Every link in turn, wherever the row stands.
		for i = 1, jumps.count do
			local sec = jumps.links[i].section
			if sec.fold and not UI.SectionOpen(sec) then fold = fold or jumps.links[i] elseif i > 1 then plain = plain or jumps.links[i] end
		end
		if not (plain and fold) then fail(scenario, "SKIPPED -- no link to both kinds") return end
		local function visible()
			local n = 0
			for _, sec in ipairs(UI.Model("appearance").sections) do if sec.visible then n = n + 1 end end
			return n
		end
		local before = visible()
		plain:GetScript("OnClick")(plain)
		local sec = plain.section
		if UI.view.scrollY <= 0 then fail(scenario, "the page did not scroll") end
		if not near(sec.y - UI.view.scrollY, 6, 1) and UI.view.scrollY < UI.view.range then fail(scenario, "the heading stands " .. (sec.y - UI.view.scrollY) .. " down") end
		if not sec.wash:IsShown() then fail(scenario, "the heading is not washed") end
		Mock.runTimers(1)
		if sec.wash:IsShown() then fail(scenario, "the wash stays") end
		fold:GetScript("OnClick")(fold)
		if not UI.SectionOpen(fold.section) then fail(scenario, "the fold did not open") end
		if visible() ~= before then fail(scenario, "a part of the page went") end
	end)
end

-- ------------------------------------------------------------ what was changed
do
	local scenario = P .. "the foot counts the ribbons, shows those settings alone, and gives the page back"
	local asked = 0
	for _, class in ipairs({ "PRIEST", "HUNTER" }) do
		with(scenario, { class = class }, function(ns, UI)
			local B = ns.WindowBind
			pages(ns, UI, function(id)
				local foot = UI.footer
				if foot.changed:IsShown() then return end -- a change on a page before, drawn on both
				local n = 0
				for _, sec in ipairs(UI.Model(id).sections) do
					for _, e in ipairs(sec.entries) do
						if n < 3 and e.kind == "toggle" and UI.EntryShown(e) and not sec.def.lead and not UI.Disabled(e.item)
							and UI.DefaultOf(e.path, e.item) ~= nil then
							B.Commit(e.item, not UI.DefaultOf(e.path, e.item))
							n = n + 1
						end
					end
				end
				UI.Refresh()
				if n == 0 or not foot.changed:IsShown() then return end
				asked = asked + 1
				local count = UI.PageChanges()
				local want = count == 1 and ns.L["Show the changed one"] or ns.L["Show the %d changed"]:format(count)
				if foot.changed.label:GetText() ~= want then fail(scenario, ("%s: the foot says %s for %d"):format(id, tostring(foot.changed.label:GetText()), count)) end
				foot.changed:Click()
				if UI.changedOnly ~= id then fail(scenario, id .. ": the button shows nothing") return end
				if ribbons(UI) ~= count then fail(scenario, ("%s: %d ribbons for a count of %d"):format(id, ribbons(UI), count)) end
				for _, sec in ipairs(UI.Model(id).sections) do
					for _, e in ipairs(sec.entries) do
						if e.isControl and e.row and e.row.frame:IsShown() and not UI.EntryChanged(e) then
							fail(scenario, id .. ": " .. e.path .. " is among the changed ones")
						end
					end
				end
				foot.changed:Click()
				if UI.changedOnly then fail(scenario, id .. ": a second press does not give the page back") end
			end)
		end)
	end
	if asked < 5 then fail(scenario, "SKIPPED -- only " .. asked .. " pages with a change") end
end

do
	local scenario = P .. "a changed row offers Reset under the pointer, says what it was, and puts back that setting alone"
	with(scenario, { page = "people" }, function(ns, UI)
		local filters, defaults = ns.db.profile.filters, ns.defaults.profile.filters
		UI.State().open["people.skip"] = true
		filters.skipPvP, filters.skipSameClass = not defaults.skipPvP, not defaults.skipSameClass
		UI.Refresh()
		local row, other = UI.RowFor("who.skipPvP"), UI.RowFor("who.asked")
		if not (row.mark and row.mark:IsShown()) then fail(scenario, "no ribbon before it") return end
		if other.mark and other.mark:IsShown() then fail(scenario, "a ribbon before a setting nobody changed") end
		local W = ns.WindowWidgets
		if row.reset and row.reset:IsShown() then fail(scenario, "Reset stands there at rest") end
		row.hit:GetScript("OnEnter")(row.hit)
		if not (row.reset and row.reset:IsShown()) then fail(scenario, "the pointer on it brings no Reset") return end
		local _, to = FT.span(row.reset, "x")
		local from = FT.span(row.box, "x")
		if to > from then fail(scenario, "Reset lies on the switch") end
		local said = W.ChangedLine(row)
		local want = ns.L["You changed this. It was %s."]:format(defaults.skipPvP and ns.L["on"] or ns.L["off"])
		if said ~= want then fail(scenario, "its tooltip says " .. tostring(said)) end
		row.reset:GetScript("OnClick")(row.reset)
		if filters.skipPvP ~= defaults.skipPvP then fail(scenario, "Reset did not put it back") end
		if filters.skipSameClass == defaults.skipSameClass then fail(scenario, "Reset put another setting back too") end
		if row.mark:IsShown() or row.reset:IsShown() then fail(scenario, "put back, it keeps its ribbon or its Reset") end
	end)
end

do
	local scenario = P .. "What I changed lists what every page counts, and a new profile's own answers are not in it"
	with(scenario, { page = "people" }, function(ns, UI)
		if #UI.AllChanged() > 0 then fail(scenario, "a profile nobody changed has " .. #UI.AllChanged()) end
		local voice = UI.Item("general.quickVoice")
		local now = ns.WindowBind.Value(voice)
		for _, choice in ipairs(ns.WindowBind.Values(voice)) do
			if choice[1] ~= now and choice[1] ~= "" then ns.WindowBind.Commit(voice, choice[1]) break end
		end
		for _, hit in ipairs(UI.AllChanged()) do
			if (hit.ref.via or hit.ref.path) == "general.quickVoice" then fail(scenario, "the choice that sets others is counted beside what it set") end
		end
		if not UI.Differs("general.quickVoice", voice) and not UI.IsChanged("general.quickVoice", voice) then
			fail(scenario, "SKIPPED -- another choice changes nothing")
		end
		ns.db.profile.filters.skipPvP = not ns.defaults.profile.filters.skipPvP
		ns.db.profile.filters.quietInTowns = not ns.defaults.profile.filters.quietInTowns
		UI.Refresh()
		local list = UI.ShowChanged()
		local here = {}
		for _, hit in ipairs(list) do here[hit.ref.via or hit.ref.path] = true end
		if not (here["who.skipPvP"] and here["who.quietInTowns"]) then fail(scenario, "one of two pages' changes is not in it") end
	end)
end

-- ------------------------------------------------------------ the foot's other words
do
	local scenario = P .. "what is new is gold on Home until it was opened once, and leads to it"
	with(scenario, { page = "general" }, function(ns, UI)
		local news, gold = UI.footer.news, ns.WindowWidgets.Theme.gold
		local function isGold() return near(news.label._textColor[1], gold[1], 0.01) and near(news.label._textColor[3], gold[3], 0.01) end
		if not (news:IsShown() and news.label:GetText():find(ns.WhatsNew[1].version, 1, true)) then fail(scenario, "it says " .. tostring(news.label:GetText())) end
		if not isGold() then fail(scenario, "on Home, not opened yet, it is not gold") end
		ns.OpenOptions("people")
		if isGold() then fail(scenario, "it is gold on People") end
		ns.OpenOptions("general")
		news:GetScript("OnClick")(news, "LeftButton")
		if not UI.RowShown("general.newsHead1") then fail(scenario, "it leads nowhere") end
		ns.OpenOptions("general")
		if isGold() then fail(scenario, "opened once, it is gold still") end
	end)
end

do
	local scenario = P .. "what holds the prompt back is said at the foot, with its button, and the page ends over it"
	with(scenario, { page = "who" }, function(ns, UI)
		local foot = UI.FOOTER
		ns.db.profile.prompt.locked = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		if not (UI.strip.frame:IsShown() and UI.strip.lock:IsShown()) then fail(scenario, "unlocked, the foot does not say so") return end
		if UI.FOOTER <= foot then fail(scenario, "the foot has no room for it") end
		local low, high = FT.span(UI.strip.frame, "y")
		local _, words = FT.span(UI.footer.reset, "y")
		if low < words - 0.5 then fail(scenario, "it lies on the page's own words") end
		local page = FT.span(UI.view.scroll, "y")
		if page < high - 0.5 then fail(scenario, "the page runs under it") end
		ns.db.profile.prompt.locked = true
	end)
end

-- ------------------------------------------------------------ names in class colour
do
	local scenario = P .. "a class's colour is lifted until its people's names can be read, on the timber and on the cloth"
	with(scenario, {}, function(ns)
		local W = ns.WindowWidgets
		local cloth = { 0.494, 0.212, 0.286 }
		-- The game's own, of which a death knight's and a shaman's are too dark (the mock has none).
		local had = RAID_CLASS_COLORS
		RAID_CLASS_COLORS = {
			DEATHKNIGHT = { r = 0.77, g = 0.12, b = 0.23 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 },
			WARLOCK = { r = 0.53, g = 0.53, b = 0.93 }, PRIEST = { r = 1, g = 1, b = 1 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
		}
		local colours = RAID_CLASS_COLORS
		for class, c in pairs(colours) do
			for name, ground in pairs({ timber = W.Theme.panel, cloth = cloth }) do
				local r, g, b = W.ClassInk(class, ground)
				local got = W.Contrast({ r, g, b }, ground)
				if got < 4.5 then fail(scenario, ("%s on the %s has %.1f to 1"):format(class, name, got)) end
				if W.Contrast({ c.r, c.g, c.b }, ground) >= 4.5 and not near(r, c.r, 0.001) then
					fail(scenario, class .. " could be read as it was, and was changed")
				end
			end
		end
		RAID_CLASS_COLORS = had
	end)
end

-- ------------------------------------------------------------ nothing out of reach
do
	local scenario = P .. "every setting drawn can be led to, in either view, and is in view then"
	for _, view in ipairs({ "full", "simple" }) do
		for _, class in ipairs({ "PRIEST", "WARLOCK", "ROGUE" }) do
			with(scenario, { class = class, view = view }, function(ns, UI)
				local seen = 0
				pages(ns, UI, function(id)
					for _, sec in ipairs(UI.Model(id).sections) do
						for _, e in ipairs(sec.entries) do
							if e.isControl and UI.EntryShown(e) then
								seen = seen + 1
								local at = UI.Reveal(e.path)
								if not at then
									fail(scenario, ("%s, %s: nothing leads to %s"):format(class, view, e.path))
								elseif at.y < UI.view.scrollY - 0.5 or at.y > UI.view.scrollY + UI.view.height then
									fail(scenario, ("%s, %s: %s is out of view"):format(class, view, e.path))
								end
							end
						end
					end
				end)
				if seen < 20 then fail(scenario, "SKIPPED -- only " .. seen .. " settings") end
			end)
		end
	end
end
