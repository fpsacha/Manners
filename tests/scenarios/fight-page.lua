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
local function stage(UI) return row(UI, "Place").stage end
local function pill(UI) return UI.RowFor("appearance.combatActionOn").hit end
-- The groups drawn on the small screen, by the number they have.
local function drawn(UI)
	local out, n = {}, 0
	for _, g in ipairs(stage(UI).groups) do if g:IsShown() then out[g.i], n = g, n + 1 end end
	return out, n
end
-- The hand on the small screen: the pointer over something of it, by its middle, or this far on
-- from where it is, in the real screen's units.
local function onto(UI, cursor, piece)
	local l, r = FT.span(piece, "x")
	local b, t = FT.span(piece, "y")
	local scale = stage(UI).frame:GetEffectiveScale()
	-- From the picture's own corner, which the mock says is at 0, 0.
	local f = stage(UI).frame
	local left, _, _, top = FT.span(f, "x"), nil, FT.span(f, "y")
	cursor[1], cursor[2] = ((l + r) / 2 - left + f:GetLeft()) * scale, ((b + t) / 2 - top + f:GetTop()) * scale
end
local function by(UI, cursor, x, y)
	local st = stage(UI)
	local k = st.share * st.frame:GetEffectiveScale()
	cursor[1], cursor[2] = cursor[1] + x * k, cursor[2] + y * k
	run(st.hand, "OnUpdate", 0.02)
end
local function take(UI, cursor, piece)
	onto(UI, cursor, piece)
	run(piece, "OnEnter")
	run(piece, "OnDragStart")
end
-- Two pieces that share some of the screen, each `less` smaller all round.
local function crossed(a, b, less)
	less = 0.5 + 2 * (less or 0)
	local al, ar = FT.span(a, "x")
	local bl, br = FT.span(b, "x")
	local ab, at = FT.span(a, "y")
	local bb, bt = FT.span(b, "y")
	return al < br - less and bl < ar - less and ab < bt - less and bb < at - less
end
local function tileOf(UI, key)
	for _, tile in ipairs(row(UI, "Status").shown) do
		if tile.entry.key == key then return tile end
	end
end

do
	local scenario = P .. "the small screen leads the page, the cards to pick under it, and what else a fight has under them, all on one page"
	with(scenario, { class = "PRIEST" }, function(ns, UI)
		if UI.header.title:GetText() ~= ns.L["Fight"] then fail(scenario, "the head reads " .. tostring(UI.header.title:GetText())) end
		if UI.header.line:GetText() ~= ns.L["A card lights up when you need it. Click it to cast."] then fail(scenario, "the line reads " .. tostring(UI.header.line:GetText())) end
		local last = -1
		for _, path in ipairs({ "appearance.combatActionFrame", "appearance.combatActionStatus", "appearance.cureFight" }) do
			local e = UI.Where(path).e
			if not UI.RowShown(path) then fail(scenario, path .. " is not on the page") return end
			if e.y <= last then fail(scenario, path .. " stands over what comes before it") end
			last = e.y
		end
		if not UI.RowShown("appearance.hideInFight") then fail(scenario, "the buff prompt in a fight is not on the page") end
		-- One switch for the cards, in their heading; the module's own is not behind the name.
		if UI.header.module:IsShown() then fail(scenario, "two switches lead the page") end
		local sec = UI.Where("appearance.combatActionOn").sec
		if not sec.title:IsShown() or sec.title:GetText() ~= ns.L["Pick your cards"] then fail(scenario, "the cards to pick have no heading") end
		if sec.beside.label:GetText() ~= ns.WindowBind.Text(UI.Item("appearance.combatActionStatus"), "name") then fail(scenario, "the heading counts " .. tostring(sec.beside.label:GetText())) end
	end)
end

do
	local scenario = P .. "the switch at the top turns off the cards and nothing else, and on again brings them back as they were"
	with(scenario, { class = "PRIEST", on = 5, before = function(ns) ns.db.profile.prompt.cureFight = true end }, function(ns, UI, m)
		ns.CureFight:Refresh()
		local before, groups = order(ns), #m.groups[1].keys
		local pill = pill(UI)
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
		if UI.Where("appearance.combatActionOn").sec.beside.label:GetText() ~= ns.L["Off. Your picks are kept."] then fail(scenario, "the heading does not say it") end
		if row(UI, "Place").try:IsEnabled() then fail(scenario, "Try it has cards to show") end
		if row(UI, "Status").shown[1].lit then fail(scenario, "the tiles look as if they were at work") end
		for _, b in pairs(stage(UI).cards) do if b:IsShown() and b:GetAlpha() > 0.9 then fail(scenario, b.key .. " looks at work on the small screen") break end end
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
		if not UI.RowShown("general.modulesCombat") then fail(scenario, "its own switch is not on the page") end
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
	local scenario = P .. "the cards of a group are dragged into another order, and a card this character does not know keeps its place"
	with(scenario, { on = 4 }, function(ns, UI, m, cursor)
		table.insert(m.groups[1].keys, 2, "combat-interrupt-pummel")
		local keys, st = ns.Moments.Groups.Keys(), stage(UI)
		local first = st.cards[keys[1]]
		first:Click()
		-- The pointer past the third card's middle, then let go.
		take(UI, cursor, first)
		local function over(n)
			onto(UI, cursor, st.cards[n])
			by(UI, cursor, 6, 0)
		end
		over(keys[3])
		if order(ns) ~= table.concat(keys, " ") then fail(scenario, "the order was saved with the card still in the hand") end
		if not (st.lands[1] and st.lands[1]:IsShown()) then fail(scenario, "nothing shows where it lands") end
		run(first, "OnDragStop")
		local want = table.concat({ keys[2], keys[3], keys[1], keys[4] }, " ")
		if order(ns) ~= want then fail(scenario, "dropped on the third place, the row is " .. order(ns)) end
		if m.groups[1].keys[1] ~= "combat-interrupt-pummel" or m.groups[1].keys[2] ~= keys[2] then fail(scenario, "the warrior's card lost its place") end
		if st.held or st.hand:IsShown() or st.lands[1]:IsShown() then fail(scenario, "the card still follows the pointer") end
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[keys[2]].row.slot)
		for _, key in ipairs({ keys[3], keys[1], keys[4] }) do
			local other = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
			if slot.placedAt[1] >= other.placedAt[1] then fail(scenario, "the cards on the screen do not follow") end
			if FT.span(st.cards[keys[2]], "x") >= FT.span(st.cards[key], "x") then fail(scenario, "the small screen does not follow") end
		end
		-- A fight that begins with a card in the hand: refused, and shown as it is.
		run(first, "OnDragStart")
		over(keys[2])
		Mock.inCombat = true
		run(first, "OnDragStop")
		if order(ns) ~= want then fail(scenario, "the order changed in a fight") end
		run(first, "OnDragStart")
		if st.held then fail(scenario, "a card is picked up in a fight") end
		Mock.inCombat = false
		ns.Moments.Groups.Reorder(keys)
		if m.groups[1].keys[1] ~= "combat-interrupt-pummel" then fail(scenario, "put in an order, the warrior's card lost its place") end
	end)
end

do
	local scenario = P .. "without a drag, a card clicked is moved by the two arrows"
	with(scenario, { on = 3 }, function(ns, UI)
		local keys, st = ns.Moments.Groups.Keys(), stage(UI)
		local left, right = st.arrows.left, st.arrows.right
		if st.arrows:IsShown() then fail(scenario, "the arrows are there with no card chosen") end
		-- As the old dialog has them: two buttons, and the first card until one is chosen.
		local step = UI.Item("appearance.combatActionOrderRight").def
		step.func()
		step.func()
		if order(ns) ~= table.concat({ keys[2], keys[3], keys[1] }, " ") then fail(scenario, "two steps of the first card give " .. order(ns)) end
		ns.Moments.Groups.Reorder(keys)
		UI.Refresh()
		st.cards[keys[1]]:Click()
		if not st.arrows:IsShown() then fail(scenario, "no arrows for a chosen card") return end
		if left:IsEnabled() then fail(scenario, "the first card can go further left") end
		right:Click()
		if order(ns) ~= table.concat({ keys[2], keys[1], keys[3] }, " ") then fail(scenario, "a step right gives " .. order(ns)) end
		right:Click()
		if right:IsEnabled() then fail(scenario, "the last card can go further right") end
		left:Click()
		left:Click()
		if order(ns) ~= table.concat(keys, " ") then fail(scenario, "two steps back give " .. order(ns)) end
		st.cards[keys[1]]:Click()
		if st.arrows:IsShown() then fail(scenario, "a second click does not let go of it") end
		st.cards[keys[3]]:Click()
		left:Click()
		if order(ns) ~= table.concat({ keys[1], keys[3], keys[2] }, " ") then fail(scenario, "the last card a step left gives " .. order(ns)) end
	end)
end

do
	local scenario = P .. "the small screen follows the places, the size and the move, and Move and Try it do what they say"
	with(scenario, {}, function(ns, UI, m)
		local r, st = row(UI, "Place"), stage(UI)
		r.more:Click()
		local more = ns.Moments.Page.More()
		if not (more and more:IsShown()) then fail(scenario, "More opens nothing") return end
		if more.places.free:IsShown() then fail(scenario, "a place of its own is offered to a row that has none") end
		-- Where its middle stands, from the middle of the picture.
		local function at()
			local g = drawn(UI)[1]
			local l, rr = FT.span(g, "x")
			local b, t = FT.span(g, "y")
			local fl, fr = FT.span(st.frame, "x")
			local fb, ft = FT.span(st.frame, "y")
			return (l + rr - fl - fr) / 2, (b + t - fb - ft) / 2
		end
		for _, place in ipairs({ "left", "over", "right", "under" }) do
			more.places[place]:Click()
			if m.groups[1].place ~= place then fail(scenario, place .. " set " .. tostring(m.groups[1].place)) end
			for key, b in pairs(more.places) do if (b.chosen == true) ~= (key == place) then fail(scenario, "with " .. place .. " chosen, " .. key .. " is marked wrong") end end
			local x, y = at()
			local right = place == "left" and x < -40 or place == "right" and x > 40 or place == "over" and y > 20 or place == "under" and y < 0
			if not right then fail(scenario, ("%s is drawn at %d, %d"):format(place, x, y)) end
		end
		more:Hide()
		ns.Moments.Groups.Move(1, -300, 100)
		UI.Refresh()
		local x, y = at()
		if x > -60 or y < 5 then fail(scenario, ("a row that was moved is drawn at %d, %d"):format(x, y)) end
		Mock.drag(r.size.slider, 64)
		if m.groups[1].size ~= 64 or r.size.box:GetText() ~= "64" then fail(scenario, "the slider set " .. tostring(m.groups[1].size)) end
		r.move:Click()
		if not ns.Moments.Moving() or ns.OptionsOpen() then fail(scenario, "Move on screen opens no move, or leaves the window up") end
		ns.PromptMove.Finish()
		if not ns.OptionsOpen() then fail(scenario, "the move does not come back to the window") end
		-- The page's one gold thing, and the light of all its cards while the pointer is on Try it.
		if not r.move.primary or r.move.plate.file ~= "Gold" then fail(scenario, "Move on screen is not the gold one") end
		local function lit() local n = 0 for _, b in pairs(st.cards) do if b.glow:IsShown() then n = n + 1 end end return n end
		if lit() ~= 1 then fail(scenario, lit() .. " cards are lit at rest") end
		run(r.try, "OnEnter")
		if lit() ~= 5 then fail(scenario, "over Try it, " .. lit() .. " cards are lit") end
		run(r.try, "OnLeave")
		if lit() ~= 1 then fail(scenario, "off it, " .. lit() .. " cards stay lit") end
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
	local scenario = P .. "the frames are chosen by their pictures, and the switches beside the small screen set what they name"
	with(scenario, {}, function(ns, UI, m)
		local r = row(UI, "Place")
		r.Frame.field:Click()
		local frames = ns.Moments.Page.Frames()
		if not (frames and frames:IsShown() and #frames.cells == 19) then fail(scenario, "the frames on offer are " .. tostring(frames and #frames.cells)) return end
		for _, cell in ipairs(frames.cells) do
			if cell.key == "dragon" then cell:Click() break end
		end
		if m.row.frame ~= "dragon" or frames:IsShown() then fail(scenario, "a click chose " .. tostring(m.row.frame)) end
		if r.Frame.field.value:GetText() ~= ns.Looks.COMBAT_ONLY.dragon then fail(scenario, "the field reads " .. tostring(r.Frame.field.value:GetText())) end
		if not r.Frame.mark or not r.Frame.mark:IsShown() then fail(scenario, "the frame was changed, and has no ribbon before it") end
		-- Its own Reset, as any row's: that setting back and no other.
		r.Words.hit:Click()
		if m.row.words ~= false then fail(scenario, "Show the word changed nothing") end
		ns.WindowWidgets.PutBack(r.Frame)
		if m.row.frame ~= "plain" or m.row.words ~= false then fail(scenario, "Reset left the frame at " .. tostring(m.row.frame)) end
		r.ClickCasts.hit:Click()
		if m.clickThrough ~= true then fail(scenario, "Click casts changed nothing") end
		r.Sound.hit:Click()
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
			if shown[i].word:GetText() ~= ns.L["Not learned yet"] then fail(scenario, "tile " .. i .. " does not say it is to be learned") end
			if shown[i].box:IsShown() and shown[i].box:IsEnabled() then fail(scenario, "a limit can be set before it is learned") end
		end
		shown[2]:Click()
		if m[shown[2].entry.key] ~= true then fail(scenario, "it is not switched on ahead") end
		if order(ns) ~= "" then fail(scenario, "a card it cannot cast stands in the row") end
		-- Not on the small screen, which is the real one's picture; there it is said.
		local r, key = row(UI, "Place"), shown[2].entry.key
		if stage(UI).cards[key] then fail(scenario, "a card it cannot cast is drawn on the small screen") end
		if r.says:GetText() ~= ns.L["Ready the day you learn it."] then fail(scenario, "nothing says it is ready the day it is learned") end
		shown[1]:Click()
		if (r.says:GetText() or "") ~= "" then fail(scenario, "with a card on the picture still says " .. r.says:GetText()) end
		ns.Moments.Groups.Reorder({ key, "counterspell" })
		if table.concat((ns.Moments.Groups.PageKeys()), " ") ~= key .. " counterspell" then fail(scenario, "its place in the order is lost") end
	end)
	with(scenario, { none = true, on = 0 }, function(ns, UI)
		local r = row(UI, "Place")
		if (r.says:GetText() or "") == "" then fail(scenario, "with nothing learned the picture says nothing") end
		if r.move:IsEnabled() or r.try:IsEnabled() then fail(scenario, "with no card there is a row to move") end
	end)
end

do
	local scenario = P .. "the cards to pick stand in columns, level with each other, and what comes next right under them"
	with(scenario, { on = 40 }, function(ns, UI)
		local r = row(UI, "Status")
		local n = #r.shown
		if n < 9 then fail(scenario, "SKIPPED -- " .. n .. " tiles") return end
		-- Down the first column, then the next: at most as many lines as three columns need.
		local lines = math.ceil(n / 3)
		for i, tile in ipairs(r.shown) do
			local other = r.shown[i + lines]
			if other and math.abs(select(2, FT.span(tile, "y")) - select(2, FT.span(other, "y"))) > 0.5 then fail(scenario, "tile " .. i .. " and the one beside it are not level") return end
			if i % lines ~= 0 and r.shown[i + 1] and FT.span(tile, "x") ~= FT.span(r.shown[i + 1], "x") then fail(scenario, "tile " .. (i + 1) .. " is not under the one before it") return end
			if tile.icon:GetWidth() < 26 or tile.icon:GetWidth() > 30 then fail(scenario, "its icon is " .. tile.icon:GetWidth() .. " wide") end
			for _, fs in ipairs({ tile.name, tile.word }) do
				if tile.box:IsShown() and crossed(fs, tile.box) or crossed(fs, tile.switch) then fail(scenario, tostring(fs:GetText()) .. " runs under what stands beside it") end
			end
		end
	end)
end

do
	local scenario = P .. "the search lands on the tile it found, and the simple view keeps the cards"
	with(scenario, { view = "simple" }, function(ns, UI)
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
		local head = { line = row(UI, "Place").says }
		if head.line:GetText() ~= ns.L["Your cards are now one row. Move it as a whole with Move on screen."] then fail(scenario, "nothing says it") end
		ns.OpenOptions("general")
		if m.row.news then fail(scenario, "it would be said again") end
		ns.OpenOptions("combat")
		if (head.line:GetText() or "") ~= "" then fail(scenario, "it is still there: " .. head.line:GetText()) end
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
		if r.shown[at] and r.shown[at].word:GetText() ~= ns.L["The game hides this in a fight."] then fail(scenario, "nothing says this client hides it") end
		local n = #r.shown - 1
		local count = UI.Where("appearance.combatActionOn").sec.beside.label:GetText()
		if count ~= ns.L["%d of %d on, %d hidden by the game"]:format(n, n, 1) then fail(scenario, "the count reads " .. tostring(count)) end
	end)
	with(scenario, { on = 40, flavour = "vanilla" }, function(ns, UI)
		local r = row(UI, "Status")
		for _, tile in ipairs(r.shown) do if tile.word:GetText() == ns.L["The game hides this in a fight."] then fail(scenario, "Classic Era hides nothing, and a tile says it does") end end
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
	local scenario = P .. "the picture follows the size at every step, and shows the words as the switch beside it says, at every size of the window"
	with(scenario, { on = 6 }, function(ns, UI, m)
		local r, st, last = row(UI, "Place"), stage(UI), 0
		local keys = ns.Moments.Groups.Keys()
		local function words()
			local n = 0
			for _, b in pairs(st.cards) do
				if b:IsShown() and b.word:IsShown() and (b.word:GetText() or "") ~= "" then
					n = n + 1
					if select(2, b.word:GetFont()) < 13 then fail(scenario, b.word:GetText() .. " is " .. select(2, b.word:GetFont()) .. " high") end
				end
			end
			return n
		end
		-- One column, whose words stand beside it: every one has room.
		local g = m.groups[1]
		g.place, g.x, g.y, g.upright, g.gap = nil, -300, 0, true, 8
		ns.Moments.Place()
		UI.Refresh()
		local fl, fr = FT.span(st.frame, "x")
		for _, size in ipairs({ 40, 48, 56, 80, 112 }) do
			Mock.drag(r.size.slider, size)
			local wide = st.cards[keys[1]]:GetWidth()
			if wide < 21.9 or wide < last or size == 80 and wide <= last then fail(scenario, "at " .. size .. " the cards are drawn " .. wide .. " wide") end
			last = wide
			if words() ~= 6 then fail(scenario, "at " .. size .. " " .. words() .. " words are read") end
			for _, b in pairs(st.cards) do
				for _, part in ipairs({ b, b.word }) do
					local left, right = FT.span(part, "x")
					if left < fl or right > fr then fail(scenario, "at " .. size .. " " .. b.key .. " is drawn out of the picture") return end
				end
			end
		end
		for _, wide in ipairs({ { 1291, 1161 }, { 1100, 720 } }) do
			UI.SetWindowSize(wide[1], wide[2])
			if words() ~= 6 then fail(scenario, wide[1] .. " wide, " .. words() .. " words are read") end
		end
		r.Words.hit:Click()
		if words() ~= 0 then fail(scenario, "words off, and the picture has " .. words()) end
	end)
	-- A line wider than the picture at that share: all of it smaller.
	with(scenario, { on = 8 }, function(ns, UI, m)
		local st = stage(UI)
		local g = m.groups[1]
		g.place, g.x, g.y, g.gap, g.size, g.perLine = nil, 0, 0, 40, 112, 8
		ns.Moments.Place()
		UI.Refresh()
		local fl, fr = FT.span(st.frame, "x")
		for _, b in pairs(st.cards) do
			local left, right = FT.span(b, "x")
			if b:IsShown() and (left < fl or right > fr) then fail(scenario, "a line of large cards runs out of the picture") break end
		end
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
		if not r.offer:IsShown() or r.offered < 2 then fail(scenario, "no offer") return end
		-- One that waits for a share says which.
		local shares = 0
		for i = 1, r.offered do
			local says = r.offer[i].word:GetText() or ""
			if says:find(ns.L["Health below"], 1, true) then
				shares = shares + 1
				if not says:find("%d+%%") then fail(scenario, "a card of the offer waits for " .. says) end
			end
		end
		if shares == 0 then fail(scenario, "SKIPPED -- none of the offer waits for a share") end
		if on() ~= 0 then fail(scenario, "a card is on before the click") end
		r.start:Click()
		if order(ns) ~= want or on() ~= #ns.Moments.Groups.Keys() then fail(scenario, "the row is " .. order(ns) .. ", not " .. want) end
		UI.Refresh()
		if not r.back:IsShown() then fail(scenario, "no way back") return end
		r.back:Click()
		UI.Refresh()
		if on() ~= 0 or #m.groups[1].keys > 0 then fail(scenario, "taken back, " .. on() .. " stay on") end
		if not r.offer:IsShown() then fail(scenario, "the offer does not come back") end
		r.start:Click()
		ns.OpenOptions("general")
		ns.OpenOptions("combat")
		if r.back:IsShown() then fail(scenario, "the page left, the way back stays") end
	end)
	with(scenario, { none = true, on = 0 }, function(_, UI)
		if row(UI, "Place").offer:IsShown() then fail(scenario, "with nothing learned there is an offer") end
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
		ns.Moments.Groups.Move(1, -260, 90)
		UI.Refresh()
		r.more:Click()
		local places = ns.Moments.Page.More().places
		places.over:Click()
		places.left:Click()
		if not places.free:IsShown() then fail(scenario, "no way back to it") return end
		places.free:Click()
		local g = m.groups[1]
		if g.x ~= -260 or g.y ~= 90 or g.place or g.upright then fail(scenario, ("back at %s, %s, %s"):format(tostring(g.x), tostring(g.y), tostring(g.place))) end
		if places.free.chosen ~= true then fail(scenario, "back there, it is not the place marked") end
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
	local scenario = P .. "the fight buttons have a part of the page for who has any, and none for who has none"
	with(scenario, { class = "PRIEST" }, function(_, UI)
		if not UI.RowShown("appearance.cureFight") then fail(scenario, "a priest's cure is not on the page") end
	end)
	with(scenario, { class = "WARRIOR" }, function(ns, UI)
		local any = false
		for _, name in ipairs({ "breakFree", "cureFight", "mendInFight", "reactiveWards" }) do
			local item = UI.Item("appearance." .. name)
			any = any or item and not ns.WindowBind.Hidden(item)
		end
		for _, sec in ipairs(UI.Model("combat").sections) do
			if sec.key == "combat.buttons" and (sec.visible == true) ~= (any == true) then fail(scenario, "a warrior with " .. (any and "some has no part" or "none has a part") .. " for them") end
		end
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
		local shown, many = drawn(UI)
		if many ~= 3 then fail(scenario, many .. " groups are drawn") return end
		local function at(key)
			for i, b in pairs(drawn(UI)) do if G.placed[i].keys[1] == key then return b end end
		end
		for i, a in pairs(shown) do for j, b in pairs(shown) do if i < j and crossed(a, b, 8) then fail(scenario, "two groups are drawn over each other") end end end
		if r.head:GetText() ~= ns.L["All cards"] then fail(scenario, "with none chosen the panel is headed " .. tostring(r.head:GetText())) end
		local left, right = FT.span(at(keys[5]), "x"), FT.span(at(keys[6]), "x")
		local middle = FT.span(at(keys[1]), "x")
		if not (left < middle and middle < right) then fail(scenario, "they are not drawn where they stand") end
		Mock.drag(r.size.slider, 60)
		for i, g in ipairs(m.groups) do if g.size ~= 60 then fail(scenario, "none chosen, group " .. i .. " stands at " .. tostring(g.size)) end end
		at(keys[5]):Click()
		if r.head:GetText() ~= ns.L["This group"] or r.count:GetText() ~= ns.L["1 card"] then fail(scenario, ("one chosen, the panel says %s, %s"):format(tostring(r.head:GetText()), tostring(r.count:GetText()))) end
		for i, b in pairs(drawn(UI)) do if b.line:IsShown() ~= (G.placed[i].keys[1] == keys[5]) then fail(scenario, "the line is not round the chosen group alone") end end
		Mock.drag(r.size.slider, 80)
		if m.groups[G.Of(keys[5])].size ~= 80 or m.groups[1].size ~= 60 then fail(scenario, "the size went to more than the chosen group") end
		r.more:Click()
		local more = ns.Moments.Page.More()
		if not (more and more:IsShown()) then fail(scenario, "More opens nothing") return end
		-- A card of another group chooses that group, and nothing is picked by it.
		stage(UI).cards[keys[1]]:Click()
		if G.Chosen() ~= 1 or stage(UI).picked then fail(scenario, "a click on a card chose group " .. tostring(G.Chosen())) end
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
		if more.OneRow:IsShown() or r.head:GetText() ~= ns.L["Your cards"] then fail(scenario, "one row, and the page still speaks of groups") end
		if select(2, drawn(UI)) ~= 1 or r.count:GetText() ~= ns.L["%d cards"]:format(6) then fail(scenario, "the panel counts " .. tostring(r.count:GetText())) end
		-- A press beside the groups lets go of one.
		G.Pull(keys[5], -400, 100)
		G.Choose(1)
		UI.Refresh()
		stage(UI).frame:Click()
		if G.Chosen() then fail(scenario, "a press beside the groups does not let go") end
	end)
end

do
	local scenario = P .. "the cure and the others that are no action stand on the small screen and are moved like any card"
	with(scenario, { class = "PRIEST", on = 2, before = function(ns) ns.db.profile.prompt.cureFight = true end }, function(ns, UI, m)
		ns.CureFight:Refresh()
		UI.Refresh()
		local st = stage(UI)
		local function at() for i, key in ipairs(m.groups[1].keys) do if key == "@cure" then return i end end end
		local last = at()
		if not (last and st.cards["@cure"] and st.cards["@cure"]:IsShown()) then fail(scenario, "the cure is not on the small screen") return end
		st.cards["@cure"]:Click()
		if not st.arrows:IsShown() then fail(scenario, "it cannot be chosen") return end
		if last > 1 then st.arrows.left:Click() else st.arrows.right:Click() end
		if math.abs((at() or 0) - last) ~= 1 then fail(scenario, "a step moved it from " .. last .. " to " .. tostring(at())) end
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

do
	local scenario = P .. "a group at the edge is seen whole, and its words stand on the side that has room"
	with(scenario, { on = 6 }, function(ns, UI)
		local G, st = ns.Moments.Groups, stage(UI)
		local keys = G.Keys()
		local w, h = G.Screen()
		G.Pull(keys[5], -w / 2 + 20, h / 2 - 2)
		G.Pull(keys[6], w / 2 - 20, -h / 2 + 2)
		UI.Refresh()
		local fl, fr = FT.span(st.frame, "x")
		local fb, ft = FT.span(st.frame, "y")
		for _, key in ipairs({ keys[5], keys[6] }) do
			local b = st.cards[key]
			run(b, "OnEnter")
			if not b.word:IsShown() then fail(scenario, key .. " says nothing under the pointer") return end
			for _, part in ipairs({ b, b.word }) do
				local l, r = FT.span(part, "x")
				local low, top = FT.span(part, "y")
				if l < fl or r > fr or low < fb or top > ft then fail(scenario, key .. " is cut by the edge") break end
			end
		end
		-- One under the other, with room for the word between them on the screen and none here.
		G.Pull(keys[5], 200, 100)
		G.Pull(keys[6], 200, 0)
		UI.Refresh()
		local b = st.cards[keys[5]]
		run(b, "OnEnter")
		if not b.word:IsShown() or crossed(b.word, st.cards[keys[6]]) then fail(scenario, "the word does not go to a side with room") end
	end)
end

-- What the hand does on the small screen --------------------------------------------------------

-- Three groups with room round them: two cards, two cards, one.
local function three(ns, m)
	local k = ns.Moments.Groups.Keys()
	m.groups = { { x = -400, y = 100, size = 56, keys = { k[1], k[2] } }, { x = 300, y = 150, size = 56, keys = { k[3], k[4] } }, { x = 250, y = -250, size = 56, keys = { k[5] } } }
	ns.Moments.Place()
	ns.WindowUI.Refresh()
	return k
end
local function near(a, b) return math.abs(a - b) <= 1 end

do
	local scenario = P .. "a group is dragged on the small screen, saved where the move screen saves it, and Put it back undoes one drag at a time"
	for _, flavour in ipairs({ "camelot", "vanilla" }) do with(scenario, { flavour = flavour }, function(ns, UI, m, cursor)
		local G, st = ns.Moments.Groups, stage(UI)
		local k = three(ns, m)
		local r, b = row(UI, "Place"), st.cards[k[1]]
		if not r.hint:IsShown() or r.hint:GetText() ~= ns.L["Drag your cards. Scroll to resize."] then fail(scenario, "nothing says that they can be dragged") end
		-- Where the picture has a group is where it stands, by one factor.
		for key, at in pairs(G.at) do
			local p, l, rr = G.placed[at.group], FT.span(st.cards[key], "x")
			local fl, fr = FT.span(st.frame, "x")
			if p.n == 1 and math.abs((l + rr - fl - fr) / 2 - p.x * st.share) > 0.5 then fail(scenario, key .. " is not drawn where it stands") end
		end
		onto(UI, cursor, b)
		run(b, "OnEnter")
		local g = drawn(UI)[1]
		if not g.line:IsShown() then fail(scenario, "what is pointed at has no outline") end
		run(b, "OnDragStart")
		by(UI, cursor, 100, -183)
		if m.groups[1].x ~= -400 then fail(scenario, "it is written while it is held") end
		run(b, "OnDragStop")
		if not near(m.groups[1].x, -300) or not near(m.groups[1].y, -83) then fail(scenario, ("100 right and 183 down it stands at %s, %s"):format(m.groups[1].x, m.groups[1].y)) end
		if #m.groups ~= 3 or G.placed[1].n ~= 2 then fail(scenario, "the group came apart") end
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[k[1]].row.slot)
		if not near(slot.placedAt[1], G.at[k[1]].x) or slot.placedAt[1] < -340 then fail(scenario, "the real cards did not follow") end
		if G.Chosen() then fail(scenario, "a drag chose the group, and the next would take one card") end
		-- The same place as the move screen's own functions keep.
		local one = { m.groups[1].x, m.groups[1].y }
		G.Move(1, -400, 100)
		local H = ns.Moments.Move.Hands
		H.Put(H.Find(k[1]), one[1], one[2])
		if m.groups[1].x ~= one[1] or m.groups[1].y ~= one[2] then fail(scenario, "the move screen puts it elsewhere") end
		UI.Refresh()
		-- To the middle of the screen: it is lined up there.
		take(UI, cursor, b)
		by(UI, cursor, 304, 0)
		if not st.guideX:IsShown() then fail(scenario, "no line shows that it stands in the middle") end
		run(b, "OnDragStop")
		if m.groups[1].x ~= 0 then fail(scenario, "near the middle it stands at " .. m.groups[1].x) end
		if st.guideX:IsShown() then fail(scenario, "the line stays") end
		if not r.back:IsShown() then fail(scenario, "no way back") return end
		r.back:Click()
		if m.groups[1].x ~= one[1] then fail(scenario, "put back once it stands at " .. m.groups[1].x) end
		if not r.back:IsShown() then fail(scenario, "the first drag cannot be put back") return end
		r.back:Click()
		if m.groups[1].x ~= -400 or m.groups[1].y ~= 100 or r.back:IsShown() then fail(scenario, "put back twice it stands at " .. m.groups[1].x) end
	end) end
end

do
	local scenario = P .. "in the group that is chosen a drag takes one card, and beside another group it joins where that is shown"
	with(scenario, {}, function(ns, UI, m, cursor)
		local G, st = ns.Moments.Groups, stage(UI)
		local k = three(ns, m)
		local b = st.cards[k[1]]
		b:Click()
		if G.Chosen() ~= 1 then fail(scenario, "a click does not choose") return end
		run(b, "OnEnter")
		if not b.ring:IsShown() then fail(scenario, "the one card has no outline") end
		take(UI, cursor, b)
		by(UI, cursor, 60, -250)
		run(b, "OnDragStop")
		if #m.groups ~= 4 or G.placed[G.at[k[1]].group].n ~= 1 or G.at[k[2]].group == G.at[k[1]].group then fail(scenario, "it did not come out alone") return end
		if G.at[k[1]].y > -100 then fail(scenario, "it stands at " .. G.at[k[1]].y) end
		-- Onto the far side of the second group's last card.
		take(UI, cursor, b)
		onto(UI, cursor, st.cards[k[4]])
		by(UI, cursor, 10, 0)
		if not (st.lands[1] and st.lands[1]:IsShown()) then fail(scenario, "the place it would take is not shown") end
		if #m.groups ~= 4 then fail(scenario, "it joined while it was held") end
		run(b, "OnDragStop")
		local at = G.at[k[1]]
		if #m.groups ~= 3 or table.concat(G.placed[at.group].keys, " ") ~= table.concat({ k[3], k[4], k[1] }, " ") then fail(scenario, "it did not join after the last card") end
		-- A whole group onto another.
		G.Choose(nil)
		UI.Refresh()
		local single = st.cards[k[5]]
		take(UI, cursor, single)
		onto(UI, cursor, st.cards[k[2]])
		by(UI, cursor, 10, 0)
		run(single, "OnDragStop")
		if G.at[k[5]].group ~= G.at[k[2]].group or #m.groups ~= 2 then fail(scenario, "a group did not join a card") end
	end)
end

do
	local scenario = P .. "the wheel over a group changes its size, a turn of it is one step back, and Escape puts back what is held"
	with(scenario, {}, function(ns, UI, m, cursor)
		local st, r = stage(UI), row(UI, "Place")
		local k = three(ns, m)
		local b = st.cards[k[1]]
		run(b, "OnEnter")
		run(b, "OnMouseWheel", 1)
		run(b, "OnMouseWheel", 1)
		if m.groups[1].size ~= 60 or m.groups[2].size ~= 56 then fail(scenario, "two notches made it " .. tostring(m.groups[1].size)) end
		run(drawn(UI)[1], "OnMouseWheel", -1)
		if m.groups[1].size ~= 58 then fail(scenario, "a notch down between the cards made it " .. tostring(m.groups[1].size)) end
		r.back:Click()
		if m.groups[1].size ~= 56 or r.back:IsShown() then fail(scenario, "put back it is " .. tostring(m.groups[1].size)) end
		-- Escape.
		local left = FT.span(b, "x")
		take(UI, cursor, b)
		by(UI, cursor, 120, -160)
		if near(FT.span(b, "x"), left) then fail(scenario, "it does not follow the hand") end
		run(st.hand, "OnKeyDown", "ESCAPE")
		if st.held or m.groups[1].x ~= -400 or not near(FT.span(b, "x"), left) then fail(scenario, "Escape does not put it back") end
		run(b, "OnDragStop")
		if m.groups[1].x ~= -400 or r.back:IsShown() then fail(scenario, "after Escape the drop was kept") end
		if not ns.OptionsOpen() then fail(scenario, "Escape closed the window") end
	end)
end

do
	local scenario = P .. "in a fight the small screen only shows: nothing is taken, sized or dropped"
	with(scenario, {}, function(ns, UI, m, cursor)
		local st = stage(UI)
		local k = three(ns, m)
		local b = st.cards[k[1]]
		local left = FT.span(b, "x")
		-- It begins with a group in the hand.
		take(UI, cursor, b)
		by(UI, cursor, 120, -160)
		Mock.inCombat = true
		run(st.hand, "OnUpdate", 0.02)
		if st.held or not near(FT.span(b, "x"), left) then fail(scenario, "a fight does not put back what is held") end
		run(b, "OnDragStop")
		run(b, "OnDragStart")
		if st.held then fail(scenario, "a group is taken in a fight") end
		run(b, "OnMouseWheel", 1)
		UI.Refresh()
		if row(UI, "Place").hint:IsShown() then fail(scenario, "it says that they can be dragged") end
		if m.groups[1].x ~= -400 or m.groups[1].size ~= 56 then fail(scenario, "something changed in a fight") end
		Mock.inCombat = false
		UI.Refresh()
		if row(UI, "Place").back:IsShown() then fail(scenario, "there is something to put back") end
	end)
end

do
	local scenario = P .. "icons on the small screen can be known, and no word lies on one: with no room for all, the group pointed at has them"
	with(scenario, { on = 8 }, function(ns, UI, m)
		local st = stage(UI)
		local k = ns.Moments.Groups.Keys()
		m.groups = { { x = 200, y = 60, size = 32, upright = true, gap = 6, keys = { k[1], k[2], k[3] } },
			{ x = 250, y = 62, size = 32, upright = true, gap = 6, keys = { k[4], k[5], k[6] } }, { x = -300, y = 0, size = 32, keys = { k[7], k[8] } } }
		ns.Moments.Place()
		UI.Refresh()
		local function check(what)
			local n = 0
			for _, b in pairs(st.cards) do
				if b:IsShown() then
					if b:GetWidth() < 21.9 then fail(scenario, b.key .. " is " .. b:GetWidth() .. " wide") end
					if b.word:IsShown() then
						n = n + 1
						for _, other in pairs(st.cards) do if other:IsShown() and crossed(b.word, other) then fail(scenario, what .. ", " .. b.word:GetText() .. " lies on " .. other.key) end end
					end
				end
			end
			return n
		end
		if check("at rest") ~= 0 then fail(scenario, "with no room for all of them some words are read") end
		run(st.cards[k[5]], "OnEnter")
		if check("pointed at") < 1 or not st.cards[k[5]].word:IsShown() then fail(scenario, "the group pointed at has no words") end
		if st.cards[k[1]].word:IsShown() then fail(scenario, "another group has words too") end
		run(st.cards[k[5]], "OnLeave")
		if check("left") ~= 0 then fail(scenario, "the words stay") end
		st.cards[k[2]]:Click()
		if check("chosen") < 1 then fail(scenario, "the chosen group has no words") end
		-- Icons on both sides of it: no words rather than one on an icon.
		ns.Moments.Groups.Choose(nil)
		m.groups[3].x, m.groups[3].y, m.groups[3].upright = 150, 60, true
		ns.Moments.Place()
		UI.Refresh()
		for n = 1, 3 do
			run(st.cards[k[n]], "OnEnter")
			check("between two others")
		end
	end)
end
