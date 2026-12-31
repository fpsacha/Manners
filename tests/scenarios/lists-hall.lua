-- Lists with icons in the options window, and the pages made of them: Extras, Services, Myself,
-- Buffs I give and When I hold back (Options/Window/Widgets.lua, Modules/Services/Options.lua,
-- Modules/MyBuffs/Layout.lua, Modules/Achievements/Goals.lua).
--
-- Every scenario name starts with "lists-hall: " so the mutations in
-- tests/mutations/lists-hall.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "lists-hall: "

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.6) end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	MannersAchievementsDB = nil
	-- The client's own list of addons, which a module's switch writes.
	local addons, states = rawget(_G, "C_AddOns"), {}
	rawset(_G, "C_AddOns", setmetatable({
		GetAddOnEnableState = function(folder) return states[folder] or 2 end,
		EnableAddOn = function(folder) states[folder] = 2 end,
		DisableAddOn = function(folder) states[folder] = 0 end,
	}, { __index = addons }))
	local ok, err = pcall(function()
		Mock.class = opts.class or "MAGE"
		Mock.screenWidth, Mock.screenHeight = 2100, 1400
		if opts.loads ~= nil then Mock.modelLoads = opts.loads end
		local ns = load(scenario)
		if not ns then return end
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		ns.db.profile.firstRun = "answered"
		if opts.before then opts.before(ns) end
		ns.OpenOptions(opts.page)
		ns.Prompt:ExitTest()
		ns.WindowUI.SetWindowSize(1291, 1161)
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "C_AddOns", addons)
	Mock.inCombat = false
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function section(UI, key)
	for _, sec in ipairs(UI.Model(UI.page).sections) do if sec.key == key then return sec end end
end
-- The row of a section that draws this control, on whichever page.
local function rowIn(sec, path)
	for _, e in ipairs(sec.entries) do if e.path == path then return e.row, e end end
end

do
	local scenario = P .. "Extras shows what is alive in the modules that are on, and nothing of one that is off"
	with(scenario, { page = "extras" }, function(ns, UI)
		local week, lately, offer = section(UI, "extras.week"), section(UI, "extras.lately"), section(UI, "extras.offer")
		if not (week and lately and offer) then fail(scenario, "a part is not there at all") return end
		if not (week.visible and lately.visible and offer.visible) then fail(scenario, "a part of a module that is on is not shown") return end
		if week.column ~= 1 or lately.column ~= 2 or week.top ~= lately.top then fail(scenario, "this week and the last goals earned do not stand side by side") end
		if week.entries[1].row.count ~= 3 or week.beside.label:GetText() ~= ns.L["%d of %d kept"]:format(0, 3) then
			fail(scenario, ("the week has %s goals, its heading says %s"):format(tostring(week.entries[1].row.count), tostring(week.beside.label:GetText())))
		end
		-- The links in the headings lead to the pages.
		offer.beside:Click()
		if UI.page ~= "services" then fail(scenario, "Open Services leads to " .. tostring(UI.page)) end
		UI.ShowPage("extras")
		lately.beside:Click()
		if UI.page ~= "achievements" then fail(scenario, "All goals leads to " .. tostring(UI.page)) end
		UI.ShowPage("extras")
		H.findOption(ns.optionsTable, "achievementWeekly").set(nil, false)
		UI.Refresh()
		if week.visible or not lately.visible then fail(scenario, "without weekly goals this week stays, or the rest goes") end
		_G.MannersAPI:SetModuleEnabled("services", false)
		UI.Refresh()
		if offer.visible then fail(scenario, "what you offer stays with Services off") end
	end)
end

do
	local scenario = P .. "a service on Extras is the one on Services: the same switch, and its sign leads to its fold there"
	with(scenario, { page = "extras" }, function(ns, UI)
		local row = rowIn(section(UI, "extras.offer"), "who.courtesyWater")
		if not (row and row.big and row.icon:IsShown()) then fail(scenario, "Conjured water is no row with an icon") return end
		if row.label:GetText() ~= ns.L["Conjured water"] or row.offNote:GetText() ~= ns.L["For anybody who asks"] then
			fail(scenario, ("it says %s, %s"):format(tostring(row.label:GetText()), tostring(row.offNote:GetText())))
		end
		if row.box.isOn or not row.icon:IsDesaturated() then fail(scenario, "off, it does not look it") end
		row.hit:Click()
		if not ns.Courtesy.ServiceOn("water") or not row.box.isOn or row.icon:IsDesaturated() then fail(scenario, "its switch does nothing") end
		if not rowIn(section(UI, "extras.offer"), "who.servicesAsked").box.isOn then fail(scenario, "the switch they wait for did not follow") end
		row.caret:Click()
		if UI.page ~= "services" or not UI.SectionOpen(section(UI, "services.water")) then fail(scenario, "its sign does not lead to its fold") end
		if not section(UI, "services.water").head.row.box.isOn then fail(scenario, "the same switch says something else on Services") end
	end)
end

do
	local scenario = P .. "a fold with a switch on it: the switch before the caret, turned without opening it, greyed with the reason in the line"
	with(scenario, { page = "services" }, function(ns, UI)
		local sec = section(UI, "services.food")
		local b, head = sec.button, sec.head.row
		-- (Opened by the page itself where it has the room.)
		if UI.SectionOpen(sec) then b:Click() end
		if not (b:IsShown() and head.frame:IsShown()) then fail(scenario, "SKIPPED -- no fold with a switch") return end
		local left, right = FT.span(head.box, "x")
		if right > (FT.span(b.chevron, "x")) then fail(scenario, "the switch runs over the caret") end
		if select(2, FT.span(b.label, "x")) > left then fail(scenario, "the name runs under the switch") end
		local low, high = FT.span(head.box, "y")
		local bl, bh = FT.span(b, "y")
		if not near((low + high) / 2, (bl + bh) / 2, 1.1) then fail(scenario, "the switch is off the middle of its fold") end
		head.hit:Click()
		if not ns.Courtesy.ServiceOn("food") or UI.SectionOpen(sec) then fail(scenario, "the switch does nothing, or opens the fold") end
		b:Click()
		if not UI.RowShown("who.courtesyFoodScope") then fail(scenario, "opened, it does not show what it holds") end
		-- Off and open it says what it would do.
		ns.Courtesy.SetServiceOn("food", false)
		UI.Refresh()
		if not (sec.offPart and sec.offPart:IsShown() and (sec.offPart.says:GetText() or "") ~= "") then fail(scenario, "off and open it says nothing") end
		b:Click()
		Mock.inCombat = true
		UI.Refresh()
		if head.hit:IsEnabled() or b.summary:GetText() ~= ns.L["Available after the fight."] then fail(scenario, "in a fight it says " .. tostring(b.summary:GetText())) end
	end)
end

do
	local scenario = P .. "a buff's own choices are folded into its row, which says how they stand and counts what was changed in them"
	-- (A paladin's Wisdom; Mists' has Might, and retail's gives no blessing, but an evoker has two.)
	local class = Mock.flavour == "mainline" and "EVOKER" or "PALADIN"
	local key = ({ mists = "might", mainline = "bronze" })[Mock.flavour] or "wisdom"
	with(scenario, { page = "who", class = class }, function(ns, UI)
		local path, under = "who.offer_" .. key, "who.me_" .. key
		local row = UI.RowFor(path)
		if not (row and row.caret and row.caret:IsShown()) then fail(scenario, "no caret on a buff with choices of its own") return end
		if UI.RowShown(under) then fail(scenario, "they are drawn before it is opened") end
		if row.offNote:GetText() ~= ns.L["Everyone"] then fail(scenario, "its second line says " .. tostring(row.offNote:GetText())) end
		-- The switches of the list stand under each other, caret or none.
		local edge
		for _, e in ipairs(section(UI, "who.cast").entries) do
			if e.visible and e.row.big then
				local at = select(2, FT.span(e.row.box, "x"))
				edge = edge or at
				if not near(at, edge) then fail(scenario, e.path .. "'s switch stands apart from the others") end
			end
		end
		row.caret:Click()
		if not UI.RowShown(under) then fail(scenario, "opened, they are not there") return end
		ns.WindowBind.Commit(UI.Item(under), "group")
		UI.Refresh()
		if row.mark and row.mark:IsShown() then fail(scenario, "open, the row has the ribbon of what is under it") end
		row.caret:Click()
		if not (row.mark and row.mark:IsShown()) or row.inside ~= 1 then fail(scenario, "shut, nothing says one was changed in it") end
		if ns.WindowWidgets.InsideLine(row) ~= ns.L["%d changed in here."]:format(1) then fail(scenario, "its ribbon does not say how many") end
		if UI.PageChanges() ~= 1 then fail(scenario, "the page counts " .. UI.PageChanges()) end
		-- The changed ones alone: what is folded away among them.
		UI.ShowChangedHere(true)
		if not UI.RowShown(under) then fail(scenario, "among the changed settings it is missing") end
		UI.ShowChangedHere(false)
		-- The search opens it.
		UI.ShowPage("general")
		UI.State().open = {}
		if not UI.Reveal(under) or not UI.RowShown(under) then fail(scenario, "the search leads to a row that is not drawn") end
	end)
end

do
	local scenario = P .. "Myself has the reminders that are on first, put in order as the page opens and not while it is"
	-- (On Mists and retail a warlock is the one with three reminders, one of them off.)
	local class = (Mock.flavour == "mists" or Mock.flavour == "mainline") and "WARLOCK" or "MAGE"
	with(scenario, { page = "self", class = class, before = function(ns)
		ns.db.profile.sources.self = true
		ns.db.profile.ownBuffs.pick.armor, ns.db.profile.ownBuffs.pick.manashield = "off", "auto"
		if class == "WARLOCK" then ns.db.profile.ownBuffs.pick.grimoireofsacrifice = "off" end
	end }, function(ns, UI)
		local function order()
			local out = {}
			for _, e in ipairs(section(UI, "self.myself").entries) do
				if e.visible and e.row and e.row.big then out[#out + 1] = { e.path, e.y, ns.WindowBind.Value(e.item) } end
			end
			table.sort(out, function(a, b) return a[2] < b[2] end)
			return out
		end
		local list, off = order(), false
		if #list < 3 then fail(scenario, "SKIPPED -- only " .. #list .. " reminders") return end
		for _, one in ipairs(list) do
			local on = one[3] ~= false and one[3] ~= "off"
			if on and off then fail(scenario, one[1] .. " is on, under one that is off") end
			off = off or not on
		end
		if not off then fail(scenario, "SKIPPED -- none is off") return end
		-- One switched while it is looked at stays where it is.
		local last = list[#list]
		ns.WindowBind.Commit(UI.Item(last[1]), type(last[3]) == "boolean" and true or "auto")
		UI.Refresh()
		local now = order()
		if now[#now][1] ~= last[1] then fail(scenario, "the row jumped as it was switched") end
		UI.ShowPage("general")
		UI.ShowPage("self")
		now = order()
		if now[#now][1] == last[1] then fail(scenario, "opened again it still stands last") end
		-- Its switch in the heading, with how many beside it; off, a sentence stands there.
		local sec = section(UI, "self.myself")
		if not sec.beside:IsShown() or select(2, FT.span(sec.beside, "x")) > (FT.span(sec.head.row.box, "x")) then fail(scenario, "the count runs under the switch") end
		sec.head.row.hit:Click()
		UI.Refresh()
		if #order() > 0 or not (sec.offPart and sec.offPart:IsShown()) then fail(scenario, "off, the list stays, or nothing says what it is for") end
	end)
end

do
	local scenario = P .. "one card over the page's width has its picture at the left, its words and its switch at the right, and is cloth while it is on"
	with(scenario, { page = "services" }, function(ns, UI)
		local card = UI.RowFor("who.servicesAsked").shown[1]
		if not near(card:GetWidth(), UI.PageWidth(), 1) then fail(scenario, "it is " .. card:GetWidth() .. " wide") end
		local _, art = FT.span(card.art, "x")
		local words = FT.span(card.name, "x")
		local _, ends = FT.span(card.line, "x")
		if art > words or ends > (FT.span(card.box, "x")) then fail(scenario, "its parts run over each other") end
		if card.cloth:IsShown() then fail(scenario, "off, it is on cloth") end
		card:Click()
		if ns.db.profile.sources.asked ~= true or not card.cloth:IsShown() then fail(scenario, "a press does not turn it on") end
	end)
end

do
	local scenario = P .. "the card of Achievements shows goals by their icons, one of them still to come, and no candles"
	with(scenario, { page = "extras" }, function(ns, UI)
		local card
		for _, one in ipairs(section(UI, "extras.cards").entries[1].row.shown) do if one.picture == "achievements" then card = one end end
		local pool = card.art.kit.pool
		if #pool.candles > 0 then fail(scenario, #pool.candles .. " candles") end
		local n, grey = 0, 0
		for _, icon in ipairs(pool.icons) do
			if icon:IsShown() then n = n + 1 if icon:IsDesaturated() then grey = grey + 1 end end
		end
		if n ~= 4 or grey ~= 1 then fail(scenario, n .. " goals, " .. grey .. " of them to come") end
	end)
end

do
	local scenario = P .. "the places to hold back are cards: the picture shows your buff kept back while the switch is on, and what belongs to it goes with it"
	with(scenario, { page = "quiet" }, function(ns, UI)
		local card = UI.RowFor("who.quietInTowns").shown[1]
		local function crossed() local n = 0 for _, t in ipairs(card.art.kit.pool.OVERLAY) do if t:IsShown() then n = n + 1 end end return n end
		if UI.RowShown("who.quietInTownsWhere") or crossed() > 0 then fail(scenario, "off, it has a cross or a choice of where") end
		card:Click()
		if ns.db.profile.filters.quietInTowns ~= true then fail(scenario, "the card's switch does nothing") end
		UI.Refresh()
		if crossed() ~= 1 then fail(scenario, "on, the picture crosses out " .. crossed()) end
		if not UI.RowShown("who.quietInTownsWhere") then fail(scenario, "on, there is no choice of where") end
	end)
end

do
	local scenario = P .. "the character on Fight stands with its back to you, and a dark figure in its place until the client has drawn it"
	local function figure(UI) return UI.RowFor("appearance.combatActionPlace").stage.figure end
	with(scenario, { page = "combat" }, function(_, UI)
		local f = figure(UI)
		local turned
		for _, call in ipairs(f.model.told) do if call[1] == "SetRotation" then turned = call[2] end end
		if not near(turned, math.pi, 0.01) then fail(scenario, "it is turned " .. tostring(turned)) end
		if f.shade:IsShown() then fail(scenario, "the dark figure stands over the character") end
		UI.ShowPage("general")
		if f.standing or f.model._unit then fail(scenario, "off the page it is still there") end
	end)
	with(scenario, { page = "combat", loads = false }, function(_, UI)
		local f = figure(UI)
		if not f.shade:IsShown() then fail(scenario, "nothing stands there until it is drawn") end
		Mock.runTimers(2)
		if not f.shade:IsShown() or f.portrait:IsShown() then fail(scenario, "a portrait stands on the small screen") end
	end)
end

do
	local scenario = P .. "a fight card that is on is a pick and no change; the limit it waits for is one"
	with(scenario, { page = "combat" }, function(ns, UI)
		local tile
		for _, one in ipairs(UI.RowFor("appearance.combatActionStatus").shown) do if one.box:IsShown() and not one.later then tile = tile or one end end
		if not tile then fail(scenario, "SKIPPED -- no card with a limit") return end
		tile:Click()
		UI.Refresh()
		if UI.PageChanges() ~= 0 then fail(scenario, "a card on counts as " .. UI.PageChanges() .. " changed") end
		ns.WindowBind.Commit(tile.entry.limitItem, 45)
		UI.Refresh()
		if UI.PageChanges() ~= 1 then fail(scenario, "with a limit set " .. UI.PageChanges() .. " are counted") end
		local mark
		for _, part in ipairs(UI.RowFor("appearance.combatActionStatus").marks) do if part.mark:IsShown() then mark = part.mark end end
		if not mark then fail(scenario, "it has no ribbon") return end
		local _, right = FT.span(mark, "x")
		if right > (FT.span(tile.box, "x")) or right < select(2, FT.span(tile.icon, "x")) then fail(scenario, "its ribbon is not before its box") end
	end)
end

do
	local scenario = P .. "the heading beside the small screen is a tab of the page, as any other"
	with(scenario, { page = "combat" }, function(ns, UI)
		UI.SetWindowSize(1100, 720)
		H.tabs(ns)
		UI.Refresh()
		local tabs = UI.header.tabs
		if not (tabs:IsShown() and tabs.list[1].label:GetText() == ns.L["Cards"]) then fail(scenario, "the first tab is " .. tostring(tabs.list[1] and tabs.list[1].label:GetText())) return end
		tabs.list[2]:Click()
		if UI.RowFor("appearance.combatActionStatus").frame:IsShown() then fail(scenario, "the cards stay with another tab chosen") end
		tabs.list[1]:Click()
		if not UI.RowFor("appearance.combatActionStatus").frame:IsShown() then fail(scenario, "its tab does not bring them back") end
		if section(UI, "combat.row").title:IsShown() then fail(scenario, "its heading is drawn twice") end
	end)
end
