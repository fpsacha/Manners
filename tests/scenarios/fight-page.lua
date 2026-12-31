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
	Mock.setFlavour(opts.flavour or "camelot")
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
		if opts.before then opts.before(ns) end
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
		local go = row(UI, "Prompt"):PartOf("appearance.combatActionPrompt")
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
	local scenario = P .. "the switch at the top turns off the cards and nothing else, and on again brings them back as they were"
	with(scenario, { class = "PRIEST", on = 5, before = function(ns) ns.db.profile.prompt.cureFight = true end }, function(ns, UI, m)
		ns.CureFight:Refresh()
		local before, groups = order(ns), #m.groups[1].keys
		local pill = row(UI, "On").pill
		pill:Click()
		if m.cardsOff ~= true then fail(scenario, "the switch set " .. tostring(m.cardsOff)) end
		for n = 1, 64 do
			local slot = ns.Moments:Slot(n)
			if slot and slot.armed then fail(scenario, slot.row.key .. " is still ready to light") break end
		end
		if not ns.CureFight.Applies(ns.db.profile) then fail(scenario, "the cure went with the cards") end
		if not ns.Moments.Groups.at["@cure"] then fail(scenario, "the cure has lost its place") end
		if _G.MannersAPI:ModulePending("combat") == true then fail(scenario, "it asks for a reload") end
		if not UI.RowShown("appearance.combatActionPlace") then fail(scenario, "the page went with the cards") end
		if row(UI, "On").line:GetText() ~= ns.L["Off. Your picks are kept."] then fail(scenario, "the head does not say it") end
		if row(UI, "Place").try:IsEnabled() then fail(scenario, "Try it has cards to show") end
		if row(UI, "Status").shown[1].lit then fail(scenario, "the tiles look as if they were at work") end
		-- A scan finds nothing to do, or it would arm them again.
		if ns.Moments:Wanted() then fail(scenario, "every scan reads the cards again") end
		pill:Click()
		if order(ns) ~= before or #m.groups[1].keys ~= groups then fail(scenario, "on again the row is " .. order(ns)) end
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[ns.Moments.Groups.Keys()[1]].row.slot)
		if not slot.armed then fail(scenario, "on again nothing is ready") end
		Mock.inCombat = true
		UI.Refresh()
		if pill:IsEnabled() then fail(scenario, "it can be pressed in a fight") end
	end)
end

do
	local scenario = P .. "the module turned off, its own switch and reload take the place of the cards"
	with(scenario, {}, function(ns, UI)
		_G.MannersAPI:SetModuleEnabled("combat", false)
		UI.Refresh()
		if not UI.RowShown("general.modulesCombatReload") then fail(scenario, "nothing says a reload finishes it") end
		if UI.RowShown("appearance.combatActionPlace") then fail(scenario, "the cards' settings stay on the page") end
		if not UI.side.frame:IsShown() then fail(scenario, "the list with the module's switch is not there") end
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
			if shown[i].box:IsShown() or (shown[i].word:GetText() or "") == "" then fail(scenario, "tile " .. i .. " does not say when it lights") end
		end
		local head = row(UI, "Status").laterHead
		if not head:IsShown() or head:GetText() ~= ns.L["Not learned yet"] then fail(scenario, "nothing says they are to be learned") end
		shown[2]:Click()
		if m[shown[2].entry.key] ~= true then fail(scenario, "it is not switched on ahead") end
		if order(ns) ~= "" then fail(scenario, "a card it cannot cast stands in the row") end
		-- On the page alone it stands there, faint, and can be put in its order.
		local r, key = row(UI, "Place"), shown[2].entry.key
		local b = r.byKey[key]
		if not (b and b:IsShown() and b:GetAlpha() < 0.9 and b.word:GetText() == ns.L["When learned"]) then fail(scenario, "the page's row does not show what is on ahead") end
		if r.empty:GetText() ~= ns.L["Ready the day you learn it."] then fail(scenario, "nothing says it is ready the day it is learned") end
		shown[1]:Click()
		ns.Moments.Groups.Reorder({ key, "counterspell" })
		UI.Refresh()
		if table.concat(r.keys, " ") ~= key .. " counterspell" then fail(scenario, "put in an order, the row is " .. table.concat(r.keys, " ")) end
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

do
	local scenario = P .. "every tile says when its card lights, and what this client hides stands last, grey and uncounted"
	with(scenario, { on = 40 }, function(ns, UI)
		local r, seen = row(UI, "Status"), {}
		for i, tile in ipairs(r.shown) do seen[tile.entry.key] = { tile, i } end
		local L = ns.L
		for key, words in pairs({ counterspell = L["Target is casting"], blink = L["Stunned"], slowfall = L["You are falling"],
			fireward = L["Fire hits you"], iceblock = L["Health below"], evocation = L["Mana below"] }) do
			local tile = seen[key] and seen[key][1]
			if not tile or tile.word:GetText() ~= words then fail(scenario, key .. " says " .. tostring(tile and tile.word:GetText())) end
		end
		if not seen.fireward[1].lit then fail(scenario, "Fire Ward is grey, and a hit's school is no secret") end
		run(seen.fireward[1], "OnEnter")
		if not GameTooltip:IsShown() then fail(scenario, "a tile's tip waits") end
	end)
	with(scenario, { on = 40, class = "PRIEST" }, function(ns, UI)
		local r, at = row(UI, "Status")
		for i, tile in ipairs(r.shown) do if tile.entry.key == "dispel" then at = i end end
		if not at or at ~= #r.shown or r.shown[at].lit then fail(scenario, "Dispel Magic, with no box from the game, does not stand last, grey") end
		if not r.neverHead:IsShown() then fail(scenario, "nothing says this client hides it") end
		local n = #r.shown - 1
		if r.count:GetText() ~= ns.L["%d of %d on"]:format(n, n) then fail(scenario, "the count reads " .. tostring(r.count:GetText())) end
	end)
	with(scenario, { on = 40, flavour = "vanilla" }, function(ns, UI)
		local r = row(UI, "Status")
		if r.neverHead:IsShown() then fail(scenario, "Classic Era hides nothing, and a tile says it does") end
		for _, tile in ipairs(r.shown) do
			if tile.entry.key == "blink" and tile.word:GetText() ~= ns.L["Stunned or rooted"] then fail(scenario, "Blink there says " .. tostring(tile.word:GetText())) end
		end
	end)
	with(scenario, { on = 40, flavour = "vanilla", class = "PRIEST" }, function(_, UI)
		local tile = tileOf(UI, "dispel")
		if not tile or not tile.lit then fail(scenario, "Dispel Magic is grey on Classic Era") end
	end)
end

do
	local scenario = P .. "the pictures follow the size at every step: the row at its real size while it fits, the small screen always"
	with(scenario, { on = 6 }, function(ns, UI, m)
		local r, last, lastStrip = row(UI, "Place"), 0, 0
		local function strip() return r.spotsAt.under:GetWidth() end
		for _, size in ipairs({ 40, 48, 56, 80, 112 }) do
			Mock.drag(r.size.slider, size)
			local wide = r.byKey[r.keys[1]].art.icon:GetWidth()
			if size <= 56 and wide <= last then fail(scenario, "at " .. size .. " the cards are drawn no bigger") end
			if strip() <= lastStrip then fail(scenario, "at " .. size .. " the small screen shows no difference") end
			last, lastStrip = wide, strip()
		end
		if r.small:GetText() ~= ns.L["Shown smaller"] then fail(scenario, "nothing says the row is drawn smaller than it is") end
		for i, spot in ipairs(r.spots) do
			if spot[1] - spot.icon / 2 < -1 or spot[1] + spot.icon / 2 > r.leftW + 1 then fail(scenario, "card " .. i .. " is drawn out of the panel") end
		end
		row(UI, "Frame").pills[1]:Click()
		UI.Refresh()
		if r.byKey[r.keys[1]].word:IsShown() then fail(scenario, "words off, and the row has words") end
	end)
	with(scenario, { on = 8 }, function(ns, UI)
		local r = row(UI, "Place")
		if not r.byKey[r.keys[8]].word:IsShown() then fail(scenario, "from seven cards on the words are gone") end
	end)
end

do
	local scenario = P .. "somebody with no card on is offered a few: one click on, one click back, and nothing before it"
	with(scenario, { class = "PRIEST", on = 0 }, function(ns, UI, m)
		local r, want = row(UI, "Place"), table.concat(ns.Moments.Starters(), " ")
		local function on()
			local out = {}
			for _, entry in ipairs(ns.Moments.Rows()) do if m[entry.row.key] then out[#out + 1] = entry.row.key end end
			return #out
		end
		if not r.start:IsShown() or r.offered < 2 then fail(scenario, "no offer") return end
		if on() ~= 0 then fail(scenario, "a card is on before the click") end
		r.start:Click()
		if order(ns) ~= want or on() ~= #ns.Moments.Groups.Keys() then fail(scenario, "the row is " .. order(ns) .. ", not " .. want) end
		UI.Refresh()
		if not r.back:IsShown() then fail(scenario, "no way back") return end
		r.back:Click()
		UI.Refresh()
		if on() ~= 0 or #m.groups[1].keys > 0 then fail(scenario, "taken back, " .. on() .. " stay on") end
		if not r.start:IsShown() then fail(scenario, "the offer does not come back") end
		r.start:Click()
		ns.OpenOptions("general")
		ns.OpenOptions("combat")
		if r.back:IsShown() then fail(scenario, "the page left, the way back stays") end
	end)
	with(scenario, { none = true, on = 0 }, function(_, UI)
		if row(UI, "Place").start:IsShown() then fail(scenario, "with nothing learned there is an offer") end
	end)
end

do
	local scenario = P .. "the most urgent card stands first until the player has put them in an order"
	with(scenario, { class = "WARRIOR", on = 0 }, function(ns, UI, m)
		local wall, pummel, block = "combat-self_defense-shield-wall", "combat-interrupt-pummel", "combat-self_defense-shield-block"
		tileOf(UI, wall):Click()
		tileOf(UI, pummel):Click()
		if order(ns) ~= pummel .. " " .. wall then fail(scenario, "clicked one after the other, the row is " .. order(ns)) end
		ns.Moments.Groups.Reorder({ wall, pummel })
		tileOf(UI, block):Click()
		if order(ns) ~= table.concat({ wall, pummel, block }, " ") then fail(scenario, "after a drag the row is " .. order(ns)) end
		if m.row.ordered ~= true then fail(scenario, "the order is not kept as the player's") end
	end)
end

do
	local scenario = P .. "a tile says how often its card was lit, or the most telling reason it was not"
	local shield = "combat-self_defense-shield-wall"
	with(scenario, { flavour = "vanilla", class = "WARRIOR", on = 0 }, function(ns, UI)
		local Told = ns.Moments.Told
		tileOf(UI, shield):Click()
		if Told(shield) then fail(scenario, "before any fight it says " .. Told(shield)) end
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[shield].row.slot)
		local real, answer = ns.Sense.Evaluate, { "dark", "no target" }
		ns.Sense.Evaluate = function(s, now)
			if s == slot then
				if answer[1] == "game" then s.game = { "num", 1 } end
				return answer[1], answer[2]
			end
			return real(s, now)
		end
		Mock.inCombat = false
		ns.Moments:Take()
		ns.Moments.OnEvent("PLAYER_REGEN_DISABLED")
		local function look() ns.Moments.OnEvent("PLAYER_ALIVE") end
		look()
		if Told(shield) ~= ns.L["Not lit since you logged in: it was not needed."] then fail(scenario, "with no need it says " .. tostring(Told(shield))) end
		answer = { "dark", "out of range" }
		look()
		answer = { "dark", "it cannot be interrupted" }
		look()
		answer = { "dark", "no target" }
		look()
		if Told(shield) ~= ns.L["Not lit since you logged in: %s."]:format(ns.L["your target's cast could not be interrupted"]) then fail(scenario, "it says " .. tostring(Told(shield))) end
		for _ = 1, 2 do
			answer = { "lit" }
			look()
			answer = { "dark", "no target" }
			look()
		end
		answer = { "lit" }
		look()
		slot.button:GetScript("PreClick")(slot.button, "LeftButton")
		ns.Moments:Release()
		if Told(shield) ~= ns.L["Since you logged in: lit %d, pressed %d."]:format(3, 1) then fail(scenario, "lit three times and pressed once, it says " .. tostring(Told(shield))) end
		run(tileOf(UI, shield), "OnEnter")
		local text = {}
		for _, line in ipairs(GameTooltip.lines or {}) do text[#text + 1] = tostring(type(line) == "table" and line[1] or line) end
		if GameTooltip.lines and not table.concat(text, " "):find(Told(shield), 1, true) then fail(scenario, "the tile's tip does not say it") end
		answer = { "game", "your health is hidden" }
		ns.Moments:Take()
		ns.Moments.OnEvent("PLAYER_REGEN_DISABLED")
		ns.Sense.Evaluate = real
		if Told(shield) ~= ns.L["The game decides this one, so Manners cannot count it."] then fail(scenario, "left to the game, it gives a number") end
		ns.Moments:Release()
	end)
end

do
	local scenario = P .. "the player's own place is kept while a usual one is chosen, and one press brings it back"
	with(scenario, {}, function(ns, UI, m)
		local r = row(UI, "Place")
		if r.mine:IsShown() then fail(scenario, "a row never moved has a place of its own") end
		ns.Moments.Groups.Move(1, -260, 90)
		UI.Refresh()
		r.spotsAt.over:Click()
		r.spotsAt.left:Click()
		UI.Refresh()
		if not r.mine:IsShown() then fail(scenario, "no way back to it") return end
		r.mine:Click()
		local g = m.groups[1]
		if g.x ~= -260 or g.y ~= 90 or g.place or g.upright then fail(scenario, ("back at %s, %s, %s"):format(tostring(g.x), tostring(g.y), tostring(g.place))) end
		UI.Refresh()
		if r.mine:IsShown() then fail(scenario, "back there, it still offers the way back") end
	end)
end

do
	local scenario = P .. "one press gives a limit to every card that waits for the same thing"
	with(scenario, { flavour = "vanilla", class = "PRIEST", on = 3 }, function(ns, UI, m)
		local first, others = nil, {}
		for _, tile in ipairs(row(UI, "Status").shown) do
			local limit = tile.entry.limits[1]
			if limit and limit.same == "friendlowhealth" then
				if first then others[#others + 1] = tile else first = tile end
			end
		end
		if #others < 2 then fail(scenario, "SKIPPED -- " .. #others .. " heals for a friend") return end
		first.box:Click()
		local limits = ns.Moments.Page.Limits()
		if not limits.all:IsShown() or limits.all:IsEnabled() then fail(scenario, "all alike, there is something to press") end
		Mock.drag(limits.rows[1].slider, 50)
		limits:Hide()
		first.box:Click()
		local reads, real = 0, ns.Moments.Refresh
		ns.Moments.Refresh = function(...) reads = reads + 1 return real(...) end
		limits.all:Click()
		ns.Moments.Refresh = real
		for _, tile in ipairs(others) do
			if m.healthBy[tile.entry.key] ~= 50 then fail(scenario, tile.entry.key .. " stands at " .. tostring(m.healthBy[tile.entry.key])) end
		end
		if reads ~= 1 then fail(scenario, "the cards were read again " .. reads .. " times") end
		for _, tile in ipairs(row(UI, "Status").shown) do
			local limit = tile.entry.limits[1]
			if limit and limit.same ~= "friendlowhealth" and m.healthBy[tile.entry.key] == 50 then fail(scenario, tile.entry.key .. " was changed too") end
		end
	end)
end

do
	local scenario = P .. "the fight buttons are one press away for who has any, and there is no way to them for who has none"
	with(scenario, { class = "PRIEST" }, function(_, UI)
		local b = row(UI, "Prompt"):PartOf("appearance.combatActionButtons")
		if not (b and b.label and b:IsShown()) then fail(scenario, "a priest has no way to them") return end
		b:Click()
		if not UI.RowShown("appearance.cureFight") then fail(scenario, "it does not lead to the cure") end
	end)
	with(scenario, { class = "WARRIOR" }, function(ns, UI)
		local any = false
		for _, name in ipairs({ "breakFree", "cureFight", "mendInFight", "reactiveWards" }) do
			local item = UI.Item("appearance." .. name)
			any = any or item and not ns.WindowBind.Hidden(item)
		end
		if any ~= row(UI, "Prompt").ways[2]:IsShown() then fail(scenario, "a warrior with " .. (any and "some has no way" or "none has a way") .. " to them") end
	end)
end

do
	local scenario = P .. "groups are drawn where they stand: one clicked is set by itself, and none clicked sets them all"
	with(scenario, { on = 6 }, function(ns, UI, m)
		local G, r = ns.Moments.Groups, row(UI, "Place")
		local keys = G.Keys()
		G.Pull(keys[5], -400, 100)
		G.Pull(keys[6], 400, -100)
		UI.Refresh()
		local shown = {}
		for _, b in ipairs(r.groupsAt) do if b:IsShown() then shown[#shown + 1] = b end end
		if #shown ~= 3 or r.spotsAt.under:IsShown() then fail(scenario, #shown .. " groups are drawn") return end
		local function at(key)
			for _, b in ipairs(shown) do if G.placed[b.group].keys[1] == key then return b end end
		end
		local left, right = FT.span(at(keys[5]), "x"), FT.span(at(keys[6]), "x")
		local middle = FT.span(at(keys[1]), "x")
		if not (left < middle and middle < right) then fail(scenario, "they are not drawn where they stand") end
		Mock.drag(r.size.slider, 60)
		for i, g in ipairs(m.groups) do if g.size ~= 60 then fail(scenario, "none chosen, group " .. i .. " stands at " .. tostring(g.size)) end end
		at(keys[5]):Click()
		if table.concat(r.keys, " ") ~= keys[5] then fail(scenario, "one chosen, the cards shown are " .. table.concat(r.keys, " ")) end
		Mock.drag(r.size.slider, 80)
		if m.groups[G.Of(keys[5])].size ~= 80 or m.groups[1].size ~= 60 then fail(scenario, "the size went to more than the chosen group") end
		r.more:Click()
		local more = ns.Moments.Page.More()
		if not (more and more:IsShown()) then fail(scenario, "More opens nothing") return end
		at(keys[1]):Click()
		more:Hide()
		r.more:Click()
		Mock.drag(more.rows[1].slider, 20)
		Mock.drag(more.rows[2].slider, 2)
		if m.groups[1].gap ~= 20 or m.groups[1].perLine ~= 2 then fail(scenario, ("the gap is %s, the lines hold %s"):format(tostring(m.groups[1].gap), tostring(m.groups[1].perLine))) end
		if m.groups[G.Of(keys[5])].gap then fail(scenario, "the other group's gap changed too") end
		more.places.over:Click()
		if m.groups[1].place ~= "over" then fail(scenario, "a usual place set " .. tostring(m.groups[1].place)) end
		more.OneRow:Click()
		if G.Count() ~= 1 then fail(scenario, "One row leaves " .. G.Count() .. " groups") end
		UI.Refresh()
		if more.OneRow:IsShown() or not r.spotsAt.under:IsShown() then fail(scenario, "one row, and the page still speaks of groups") end
		if table.concat(r.keys, " ") ~= order(ns) or #r.keys ~= 6 then fail(scenario, "the row shows " .. table.concat(r.keys, " ")) end
	end)
end

do
	local scenario = P .. "the cure and the others that are no action stand in the page's row and are dragged like any card"
	with(scenario, { class = "PRIEST", on = 2, before = function(ns) ns.db.profile.prompt.cureFight = true end }, function(ns, UI)
		ns.CureFight:Refresh()
		UI.Refresh()
		local r, last = row(UI, "Place"), nil
		for i, key in ipairs(r.keys) do if key == "@cure" then last = i end end
		if not last then fail(scenario, "the cure is not in the row: " .. table.concat(r.keys, " ")) return end
		r.byKey["@cure"]:Click()
		if not r.toLeft:IsShown() then fail(scenario, "it cannot be chosen") return end
		if last > 1 then r.toLeft:Click() else r.toRight:Click() end
		local now = 0
		for i, key in ipairs(r.keys) do if key == "@cure" then now = i end end
		if math.abs(now - last) ~= 1 then fail(scenario, "a step moved it from " .. last .. " to " .. now) end
	end)
end

-- Two groups of the first four cards: one of 50 with a card of 90, one of 40.
local function two(ns, m)
	local k = ns.Moments.Groups.Keys()
	m.groups = { { x = 0, y = 100, size = 50, sizes = { [k[2]] = 90 }, gap = 20, keys = { k[1], k[2] } }, { x = -400, y = 0, size = 40, keys = { k[3], k[4] } } }
	ns.Moments.Place()
	ns.WindowUI.Refresh()
	return k
end

do
	local scenario = P .. "with none of the groups chosen their sizes go up and down together, and what differs is not evened out"
	with(scenario, { on = 4 }, function(ns, UI, m)
		local k = two(ns, m)
		local r, at = row(UI, "Place"), ns.Moments.Groups.at
		local function sizes() return at[k[1]].size .. " " .. at[k[2]].size .. " " .. at[k[3]].size end
		if r.size.box:GetText() ~= "40-90" then fail(scenario, "the size reads " .. tostring(r.size.box:GetText())) end
		local size = UI.Item("appearance.combatActionSize").def
		size.set({}, 42)
		if sizes() ~= "53 95 42" then fail(scenario, "two more made them " .. sizes()) end
		-- Pulled out to the end and back in one go: as they were.
		for _, value in ipairs({ 60, 100, 112, 70, 33, 41, 43, 47, 53, 51, 45, 40 }) do size.set({}, value) end
		if sizes() ~= "50 90 40" then fail(scenario, "out and back they are " .. sizes()) end
		for _, name in ipairs({ "Gap", "PerLine" }) do
			local item = UI.Item("appearance.combatAction" .. name)
			if name == "Gap" and not item.def.disabled() then fail(scenario, name .. " would even out groups that differ") end
			if name == "Gap" and not item.def.desc():find(ns.L["Your groups differ here. Click a group to set it by itself."], 1, true) then fail(scenario, "nothing says why it is grey") end
			ns.Moments.Groups.Choose(1)
			if item.def.disabled() then fail(scenario, name .. " is grey for a group chosen") end
			ns.Moments.Groups.Choose(nil)
		end
		m.groups[2].gap = 20
		if UI.Item("appearance.combatActionGap").def.disabled() then fail(scenario, "two gaps alike are grey") end
		UI.Item("appearance.combatActionGap").def.set({}, 12)
		if m.groups[1].gap ~= 12 or m.groups[2].gap ~= 12 then fail(scenario, "a gap for all of them went to one") end
	end)
	with(scenario, { on = 0 }, function(ns, UI)
		local per = UI.Item("appearance.combatActionPerLine").def.get()
		if per ~= 6 then fail(scenario, "with no card on yet a line is said to hold " .. tostring(per)) end
	end)
end

do
	local scenario = P .. "One row and Tidy up can be taken back until the page is left"
	with(scenario, { on = 4 }, function(ns, UI, m)
		local r, k, L = row(UI, "Place"), two(ns, m), ns.L
		if r.back:IsShown() then fail(scenario, "there is something to take back before anything was done") end
		for _, name in ipairs({ "OneRow", "Tidy" }) do
			UI.Item("appearance.combatAction" .. name).def.func()
			UI.Refresh()
			local now = ns.Moments.Groups.at[k[2]]
			if now.size == 90 and m.groups[1].gap == 20 then fail(scenario, "SKIPPED -- " .. name .. " did nothing") return end
			if not r.back:IsShown() or r.back.label:GetText() ~= L["Put it back"] then fail(scenario, name .. " has no way back") return end
			r.back:Click()
			UI.Refresh()
			local at = ns.Moments.Groups.at
			if #m.groups ~= 2 or at[k[2]].size ~= 90 or m.groups[2].x ~= -400 or m.groups[1].gap ~= 20 or m.row.ordered then fail(scenario, name .. " taken back left something else") end
			if r.back:IsShown() then fail(scenario, "it can be taken back twice") end
		end
		UI.Item("appearance.combatActionOneRow").def.func()
		ns.OpenOptions("general")
		ns.OpenOptions("combat")
		if row(UI, "Place").back:IsShown() then fail(scenario, "it is offered still after the page was left") end
	end)
end
