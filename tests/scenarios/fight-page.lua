-- The Fight page (Modules/Combat/FightPage.lua): one part over the whole width, and every
-- setting on it reached the way a player reaches it, by the thing drawn on the page.
--
-- Every scenario name starts with "fight-page: " so the mutations in
-- tests/mutations/fight-page.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local P = "fight-page: "

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- A mage or another class who knows every spell, each under a name of its own; `on` cards
-- on before the window opens on the page; opts.none: nothing learned; opts.view.
local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	FT.install()
	Mock.class = opts.class or "MAGE"
	local cursor, saved, addons, states = { 0, 0 }, rawget(_G, "GetCursorPosition"), rawget(_G, "C_AddOns"), {}
	rawset(_G, "C_AddOns", {
		GetAddOnEnableState = function(folder) return states[folder] or 2 end,
		EnableAddOn = function(folder) states[folder] = 2 end,
		DisableAddOn = function(folder) states[folder] = 0 end,
	})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local none = opts.none == true
		Mock.knownSpells = setmetatable({}, { __index = function(_, id) return not none and (not opts.known or opts.known[id] == true) end })
		drive(scenario, ns)
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		local db = ns.db.profile
		db.menuView = opts.view or "full"
		ns.Moments.Groups.Migrate(db.moments)
		for i, entry in ipairs(ns.Moments.Rows()) do db.moments[entry.row.key] = i <= (opts.on or 5) end
		ns.Moments:Refresh()
		_G.GetCursorPosition = function() return cursor[1], cursor[2] end
		ns.OpenOptions("combat")
		body(ns, ns.WindowUI, db.moments, cursor)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "GetCursorPosition", saved)
	rawset(_G, "C_AddOns", addons)
	FT.uninstall()
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function row(UI, name) return UI.RowFor("appearance.combatAction" .. name) end
local function run(frame, script, ...) return frame:GetScript(script)(frame, ...) end
local function order(ns) return table.concat(ns.Moments.Groups.Keys(), " ") end
local function tileOf(UI, key)
	for _, tile in ipairs(row(UI, "Status").shown) do
		if tile.entry.key == key then return tile end
	end
end

do
	local scenario = P .. "the cards take the whole width under a head of their own, and the two other parts are a button away and back"
	with(scenario, {}, function(ns, UI)
		if UI.side.frame:IsShown() or UI.SIDEBAR ~= UI.RAIL then fail(scenario, "the short list stands beside the cards") end
		local m = UI.Model("combat")
		if m.title:IsShown() then fail(scenario, "the page's own title is drawn over the cards' head") end
		if row(UI, "On").title:GetText() ~= ns.L["Fight"] then fail(scenario, "the head reads " .. tostring(row(UI, "On").title:GetText())) end
		local go = row(UI, "Prompt").go
		go:Click()
		if not UI.RowShown("appearance.hideInFight") then fail(scenario, "the button does not lead to the buff prompt in a fight") end
		if not UI.side.frame:IsShown() or not m.title:IsShown() then fail(scenario, "that part has no short list or no title") end
		if UI.RowShown("appearance.combatActionPlace") then fail(scenario, "the cards are drawn there too") end
		local back = UI.side.subs[1]
		if not (back and back:IsShown() and back.name:GetText() == ns.L["Fight cards"]) then fail(scenario, "the list has no way back") return end
		back:Click()
		if not UI.RowShown("appearance.combatActionPlace") or UI.side.frame:IsShown() then fail(scenario, "the way back does not lead back") end
	end)
end

do
	local scenario = P .. "the switch at the top turns it all off, and the module's own switch and reload take its place"
	with(scenario, {}, function(ns, UI)
		row(UI, "On").pill:Click()
		if _G.MannersAPI:ModulePending("combat") ~= true then fail(scenario, "it asked for nothing") end
		if not UI.RowShown("general.modulesCombatReload") then fail(scenario, "nothing says a reload finishes it") end
		if UI.RowShown("appearance.combatActionPlace") then fail(scenario, "the cards' settings stay on the page") end
		if not UI.side.frame:IsShown() then fail(scenario, "off, the list with the module's switch is not there") end
		ns.WindowBind.Run(UI.Item("general.modulesCombatCancel"))
		if not UI.RowShown("appearance.combatActionPlace") then fail(scenario, "taken back, the cards do not come back") end
	end)
end

do
	local scenario = P .. "a tile is its action's switch, its box the health it waits for, and neither moves a tile"
	with(scenario, { on = 0 }, function(ns, UI, m)
		local function places()
			local out = {}
			for i, tile in ipairs(row(UI, "Status").shown) do out[i] = tile.entry.key end
			return table.concat(out, " ")
		end
		local before, tile = places(), tileOf(UI, "iceblock") or tileOf(UI, "coldsnap")
		if not tile then fail(scenario, "SKIPPED -- no tile that waits for health") return end
		local key = tile.entry.key
		tile:Click()
		if m[key] ~= true or not tile.lit then fail(scenario, "a click on the tile did not turn it on") end
		if order(ns) ~= key then fail(scenario, "its card is not in the row: " .. order(ns)) end
		if places() ~= before then fail(scenario, "the tiles moved as one was switched") end
		if tile.box.text:GetText() ~= "20%" then fail(scenario, "its box reads " .. tostring(tile.box.text:GetText())) end
		tile.box:Click()
		local limits = ns.Moments.Page.Limits()
		if not (limits and limits:IsShown() and #limits.rows == 1) then fail(scenario, "the box opens no slider") return end
		if m[key] ~= true then fail(scenario, "the box switched the action") end
		Mock.drag(limits.rows[1].slider, 45)
		if m.healthBy[key] ~= 45 then fail(scenario, "the slider set " .. tostring(m.healthBy[key])) end
		if tile.box.text:GetText() ~= "45%" then fail(scenario, "the box still reads " .. tostring(tile.box.text:GetText())) end
		for _, other in ipairs(row(UI, "Status").shown) do
			if other ~= tile and other.box:IsShown() and other.box.text:GetText() ~= "20%" then fail(scenario, "another action's limit moved too") end
		end
		limits:Click()
		if limits:IsShown() then fail(scenario, "a press beside the panel does not close it") end
		tile:Click()
		if m[key] ~= false then fail(scenario, "a second click did not turn it off") end
	end)
end

do
	local scenario = P .. "the row's cards are dragged into another order, and a card this character does not know keeps its place"
	with(scenario, { on = 4 }, function(ns, UI, m, cursor)
		table.insert(m.groups[1].keys, 2, "combat-interrupt-pummel")
		local keys, r = ns.Moments.Groups.Keys(), row(UI, "Place")
		local first = r.byKey[keys[1]]
		-- The pointer over the third card's place, then let go.
		run(first, "OnDragStart")
		local scale = r.left:GetEffectiveScale()
		cursor[1], cursor[2] = (r.left:GetLeft() + r.spots[3][1] + 4) * scale, (r.left:GetTop() - r.spots[3][2] + 6) * scale
		run(first, "OnUpdate", 0.02)
		if order(ns) ~= table.concat(keys, " ") then fail(scenario, "the order was saved with the card still in the hand") end
		run(first, "OnDragStop")
		local want = table.concat({ keys[2], keys[3], keys[1], keys[4] }, " ")
		if order(ns) ~= want then fail(scenario, "dropped on the third place, the row is " .. order(ns)) end
		if m.groups[1].keys[2] ~= "combat-interrupt-pummel" then fail(scenario, "the warrior's card lost its place") end
		if first:GetScript("OnUpdate") then fail(scenario, "the card still follows the pointer") end
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[keys[2]].row.slot)
		for _, key in ipairs({ keys[3], keys[1], keys[4] }) do
			local other = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
			if slot.placedAt[1] >= other.placedAt[1] then fail(scenario, "the cards on the screen do not follow") end
		end
		-- A fight that begins with a card in the hand: refused, and shown as it is.
		run(first, "OnDragStart")
		cursor[1] = (r.left:GetLeft() + r.spots[1][1]) * scale
		run(first, "OnUpdate", 0.02)
		Mock.inCombat = true
		run(first, "OnDragStop")
		if order(ns) ~= want or table.concat(r.keys, " ") ~= want then fail(scenario, "the order changed in a fight") end
		run(first, "OnDragStart")
		if r.held then fail(scenario, "a card is picked up in a fight") end
	end)
end

do
	local scenario = P .. "without a drag, a card clicked is moved by the two arrows"
	with(scenario, { on = 3 }, function(ns, UI)
		local keys, r = ns.Moments.Groups.Keys(), row(UI, "Place")
		if r.toLeft:IsShown() then fail(scenario, "the arrows are there with no card chosen") end
		-- As the old dialog has them: two buttons, and the first card until one is chosen.
		local right = UI.Item("appearance.combatActionOrderRight").def
		right.func()
		right.func()
		if order(ns) ~= table.concat({ keys[2], keys[3], keys[1] }, " ") then fail(scenario, "two steps of the first card give " .. order(ns)) end
		ns.Moments.Groups.Reorder(keys)
		UI.Refresh()
		r.byKey[keys[1]]:Click()
		if not (r.toLeft:IsShown() and r.toRight:IsShown()) then fail(scenario, "no arrows for a chosen card") return end
		if r.toLeft:IsEnabled() then fail(scenario, "the first card can go further left") end
		r.toRight:Click()
		if order(ns) ~= table.concat({ keys[2], keys[1], keys[3] }, " ") then fail(scenario, "a step right gives " .. order(ns)) end
		r.toRight:Click()
		if r.toRight:IsEnabled() then fail(scenario, "the last card can go further right") end
		r.toLeft:Click()
		r.toLeft:Click()
		if order(ns) ~= table.concat(keys, " ") then fail(scenario, "two steps back give " .. order(ns)) end
		r.byKey[keys[1]]:Click()
		if r.toLeft:IsShown() then fail(scenario, "a second click does not let go of it") end
		r.byKey[keys[3]]:Click()
		r.toLeft:Click()
		if order(ns) ~= table.concat({ keys[1], keys[3], keys[2] }, " ") then fail(scenario, "the last card a step left gives " .. order(ns)) end
	end)
end

do
	local scenario = P .. "the small screen, the size, and Move and Try it do what they say"
	with(scenario, {}, function(ns, UI, m)
		local r = row(UI, "Place")
		for _, place in ipairs({ "left", "over", "right", "under" }) do
			r.spotsAt[place]:Click()
			if m.groups[1].place ~= place then fail(scenario, place .. " set " .. tostring(m.groups[1].place)) end
			for key, spot in pairs(r.spotsAt) do
				if spot.wash:IsShown() ~= (key == place) then fail(scenario, "with " .. place .. " chosen, " .. key .. " is marked wrong") end
			end
		end
		if r.own:IsShown() then fail(scenario, "a place of its own is drawn for a row that has none") end
		ns.Moments.Groups.Move(1, -300, 100)
		UI.Refresh()
		if not r.own:IsShown() then fail(scenario, "a row that was moved is nowhere on the small screen") end
		Mock.drag(r.size.slider, 64)
		if m.groups[1].size ~= 64 or r.size.box:GetText() ~= "64" then fail(scenario, "the slider set " .. tostring(m.groups[1].size)) end
		r.move:Click()
		if not ns.Moments.Moving() or ns.OptionsOpen() then fail(scenario, "Move on screen opens no move, or leaves the window up") end
		ns.PromptMove.Finish()
		if not ns.OptionsOpen() then fail(scenario, "the move does not come back to the window") end
	end)
end

do
	local scenario = P .. "Try it shows the cards calm, one, three and pressed, casts nothing, and brings the window back"
	with(scenario, {}, function(ns, UI)
		local Try, slots = ns.Moments.Try, {}
		for i, key in ipairs(ns.Moments.Groups.Keys()) do slots[i] = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot) end
		local function seen()
			local out = {}
			for i, slot in ipairs(slots) do if slot.button:IsShown() then out[#out + 1] = i end end
			return table.concat(out, " ")
		end
		row(UI, "Try").try:Click()
		if ns.OptionsOpen() or not Try.Running() then fail(scenario, "the window stands over the cards") return end
		for _, slot in ipairs(slots) do
			if slot.button:GetAttribute("macrotext1") and slot.button:GetAttribute("macrotext1") ~= "" then fail(scenario, "a card shown can cast") end
		end
		local want = { "1 2 3 4 5", "1", "1 3 5", "1 3 5", "3 5" }
		for i, step in ipairs(Try.STEPS) do
			if seen() ~= want[i] then fail(scenario, ("step %d shows %s"):format(i, seen())) end
			if (i == 4) ~= slots[1].wash:IsShown() then fail(scenario, "step " .. i .. ": the press is shown wrong") end
			Mock.advance(step[1])
			Mock.runTimers()
		end
		if Try.Running() or ns.Moments.Previewing() then fail(scenario, "it does not end") end
		if not ns.OptionsOpen() or UI.page ~= "combat" then fail(scenario, "the window does not come back to the page") end
		if not tostring(slots[1].button:GetAttribute("macrotext1")):find("/cast", 1, true) then fail(scenario, "the cards are not armed again") end
		-- Escape: the game hides the frame it was named for.
		row(UI, "Try").try:Click()
		local named = false
		for _, name in ipairs(UISpecialFrames) do named = named or name == "MannersTryCards" end
		if not named then fail(scenario, "Escape does not reach it") end
		_G.MannersTryCards:Hide()
		if ns.Moments.Previewing() or not ns.OptionsOpen() then fail(scenario, "Escape does not end it") end
		-- A fight ends it, and leaves the window put away.
		row(UI, "Try").try:Click()
		run(_G.MannersTryCards, "OnEvent", "PLAYER_REGEN_DISABLED")
		if Try.Running() or ns.Moments.Previewing() then fail(scenario, "a fight does not end it") end
		if ns.OptionsOpen() then fail(scenario, "the window opens as a fight begins") end
	end)
end

do
	local scenario = P .. "the frames are chosen by their pictures, and the last line's switches set what they name"
	with(scenario, {}, function(ns, UI, m)
		local r = row(UI, "Frame")
		r.field:Click()
		local frames = ns.Moments.Page.Frames()
		if not (frames and frames:IsShown() and #frames.cells == 19) then fail(scenario, "the frames on offer are " .. tostring(frames and #frames.cells)) return end
		for _, cell in ipairs(frames.cells) do
			if cell.key == "dragon" then cell:Click() break end
		end
		if m.row.frame ~= "dragon" or frames:IsShown() then fail(scenario, "a click chose " .. tostring(m.row.frame)) end
		if r.field.value:GetText() ~= ns.Looks.COMBAT_ONLY.dragon then fail(scenario, "the field reads " .. tostring(r.field.value:GetText())) end
		r.pills[1]:Click()
		if m.row.words ~= false then fail(scenario, "Word under card changed nothing") end
		r.pills[2]:Click()
		if m.clickThrough ~= true then fail(scenario, "Click casts changed nothing") end
		r.pills[3]:Click()
		if m.alertSound ~= true then fail(scenario, "Sound changed nothing") end
	end)
end

do
	local scenario = P .. "what is still to be learned stands after the others, grey, and is switched on ahead"
	with(scenario, { known = { [2139] = true }, on = 0 }, function(ns, UI, m)
		local shown = row(UI, "Status").shown
		if #shown < 4 or shown[1].entry.key ~= "counterspell" or shown[1].later then fail(scenario, "Counterspell does not come first") return end
		for i = 2, #shown do
			if not shown[i].later then fail(scenario, shown[i].entry.key .. " stands among what is to be learned") end
			if shown[i].box:IsShown() or shown[i].word:GetText() ~= ns.L["Not learned yet"] then fail(scenario, "tile " .. i .. " does not say it waits") end
		end
		shown[2]:Click()
		if m[shown[2].entry.key] ~= true then fail(scenario, "it is not switched on ahead") end
		if order(ns) ~= "" then fail(scenario, "a card it cannot cast stands in the row") end
	end)
	with(scenario, { none = true, on = 0 }, function(ns, UI)
		local r = row(UI, "Place")
		if (r.empty:GetText() or "") == "" then fail(scenario, "with nothing learned the row's room says nothing") end
		if r.move:IsEnabled() or r.try:IsEnabled() then fail(scenario, "with no card there is a row to move") end
	end)
end

do
	local scenario = P .. "sixteen tiles stand on the page without scrolling, and the last line at its foot"
	with(scenario, { on = 40 }, function(ns, UI)
		local n = #row(UI, "Status").shown
		if n < 9 then fail(scenario, "SKIPPED -- " .. n .. " tiles") return end
		if (UI.view.range or 0) > 0 then fail(scenario, n .. " tiles scroll by " .. UI.view.range) end
		local e = UI.Where("appearance.combatActionFrame").e
		if math.abs(e.y + e.h - (UI.view.height - 12)) > 1 then fail(scenario, "the last line ends at " .. (e.y + e.h) .. " of " .. UI.view.height) end
		-- More of them than the page has lines for: lower, so sixteen still fit.
		local r = row(UI, "Status")
		while #r.shown < 16 do r.shown[#r.shown + 1] = r.shown[1] end
		local high = r:Layout(945)
		if high > 4 * 64 + 3 * 8 + 30 then fail(scenario, "sixteen take " .. high) end
	end)
end

do
	local scenario = P .. "the search lands on the tile it found, and the simple view keeps the whole part"
	with(scenario, { view = "simple" }, function(ns, UI)
		if not UI.WholePart("combat") then fail(scenario, "the simple view draws it beside a list") end
		local tile = row(UI, "Status").shown[3]
		local path = tile.entry.item.path
		ns.OpenOptions("general")
		UI.Choose({ path = path })
		if UI.page ~= "combat" or ns.MenuView() ~= "simple" then fail(scenario, "the search does not lead to it, or turns the simple view off") end
		local r = row(UI, "Status")
		local left, right = FT.span(r.flash, "x")
		local tileLeft, tileRight = FT.span(tile, "x")
		if not (left and tileLeft) or math.abs(left - tileLeft) > 1 or math.abs(right - tileRight) > 1 then fail(scenario, "the whole page lights up, not the tile") end
	end)
end

do
	local scenario = P .. "the news of the one row is said on the first visit alone"
	with(scenario, {}, function(ns, UI, m)
		if m.row.news then fail(scenario, "a new profile is told its cards are now one row") end
		ns.OpenOptions("general")
		m.row.news = true
		ns.OpenOptions("combat")
		local head = row(UI, "On")
		if head.line:GetText() ~= ns.L["Your cards are now one row. Move it as a whole with Move on screen."] then fail(scenario, "nothing says it") end
		ns.OpenOptions("general")
		if m.row.news then fail(scenario, "it would be said again") end
		ns.OpenOptions("combat")
		if head.line:GetText() ~= ns.L["A card lights up when you need it. Click it to cast."] then fail(scenario, "the usual line does not come back") end
	end)
end

do
	local scenario = P .. "seven cards are not a changed size, and the reset puts back the order with the switches"
	with(scenario, { on = 8 }, function(ns, UI, m)
		local path = "appearance.combatActionSize"
		if UI.Item(path).def.get() ~= 48 then fail(scenario, "SKIPPED -- eight cards are not at 48") return end
		if UI.Differs(path, UI.Item(path)) then fail(scenario, "What I changed lists a size nobody chose") end
		m.groups[1].size = 60
		if not UI.Differs(path, UI.Item(path)) then fail(scenario, "a chosen size is not listed") end
		m.groups[1].place = "left"
		m.row.frame = "steel"
		ns.OptionsPage.ResetPage("combat")
		if #m.groups[1].keys > 0 or m.groups[1].size ~= nil or m.counterspell == true then fail(scenario, ("the reset left %d in the order, size %s, Counterspell %s"):format(#m.groups[1].keys, tostring(m.groups[1].size), tostring(m.counterspell))) end
		if m.row.frame ~= "plain" then fail(scenario, "the reset left the frame at " .. tostring(m.row.frame)) end
		if m.groups[1].place ~= "left" then fail(scenario, "the reset moved the row") end
	end)
end
