-- The move editor (Prompt/Move.lua, Prompt/MoveBar.lua, Modules/Combat/Placement.lua,
-- Modules/MyBuffs/Supplies.lua): Save and close and Close without saving, Escape asking
-- "Keep the new places?" once something moved, Undo and Redo (Ctrl Z, Ctrl Y), Grid dim,
-- bright and off with the lines lit round the pointer, Shift dragging one way only, the
-- screen's edges and middle snapped to in words, a frame dropped in the slot beside the
-- buff prompt attached to it (the prompt glows, the frame moves with it), the place
-- panel's presets, scale, Moves with the buff prompt and Centre across the screen, a name
-- only on the frame picked or under the pointer, H putting the bar away, and the keys
-- taken only while the move is up.
--
-- Every scenario name starts with "move-editor:" so the mutations in
-- tests/mutations/move-editor.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- The buff prompt at 1000 + p.x, 400 + p.y once it sits on CENTER (600, 100 before);
-- two warrior cards in a row above it when `cards`.
local function ready(scenario, cards)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local m = ns.db.profile.moments
	local a, b
	if cards then
		local pummel, bash = ns.caps.moments.byKey["combat-interrupt-pummel"], ns.caps.moments.byKey["combat-interrupt-shield-bash"]
		if not (pummel and bash) then fail(scenario, "SKIPPED -- both interrupts were not learned") return nil end
		m[pummel.row.key], m[bash.row.key] = true, true
	end
	m.layout, m.places, m.promptX, m.promptY, m.attach = "row", nil, nil, nil, nil
	m.moveSnap, m.moveGrid, m.moveGridBright = true, true, nil
	local prompt, p = ns.Prompt:GetButton(), ns.db.profile.prompt
	prompt:SetSize(220, 44)
	prompt.GetCenter = function()
		if p.point == "CENTER" and p.relPoint == "CENTER" then return 1000 + p.x, 400 + p.y end
		return 600, 100
	end
	if cards then
		ns.Moments:Refresh()
		local pummel, bash = ns.caps.moments.byKey["combat-interrupt-pummel"], ns.caps.moments.byKey["combat-interrupt-shield-bash"]
		a, b = ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot)
	end
	return ns, p, a, b
end

local function done()
	rawset(_G, "GetCursorPosition", nil)
	Mock.modifiers = {}
	Mock.inCombat = false
	Mock.reset()
end

local function click(b) b:GetScript("OnClick")(b) end

-- Where the prompt is on the screen: 600, 100 until it is kept on CENTER.
local function where(p)
	if p.point == "CENTER" and p.relPoint == "CENTER" then return { 1000 + p.x, 400 + p.y } end
	return { 600, 100 }
end

-- A drag from where the frame is to a place: the cursor holds it, then goes there.
local function drag(h, from, to)
	local cursor = { from[1], from[2] }
	rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
	h:GetScript("OnDragStart")(h)
	cursor[1], cursor[2] = to[1], to[2]
	return function() h:GetScript("OnDragStop")(h) end, cursor
end

do
	local scenario = "move-editor: Close without saving puts everything back, Save and close keeps it, and Escape asks once something moved"
	local ns, p = ready(scenario)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local keys = Mover.Keys()
		local bar = Mover.Bar(true)
		local x0, y0 = p.x, p.y
		-- Nothing moved yet: Escape just ends the move, no question, and Done is the one way out.
		if not bar.done:IsEnabled() or bar.discard:IsShown() then fail(scenario, "with nothing moved Done is not the one way out") end
		Mover.KeyDown(keys, "ESCAPE")
		if Mover.AskShown() or Mover.IsOpen() then fail(scenario, "Escape with nothing moved asked, or left the move up") end
		-- Moved: Escape asks, Keep moving goes on, Close without saving puts it back.
		ns.addon:HandleSlash("unlock")
		local h = PM.Handle()
		h:GetScript("OnMouseDown")(h, "LeftButton")
		Mover.KeyDown(keys, "RIGHT")
		Mover.KeyDown(keys, "UP")
		if p.x ~= -399 or p.y ~= -299 then fail(scenario, "the nudge was not made: " .. tostring(p.x)) end
		if not bar.done:IsEnabled() then fail(scenario, "Done is greyed once something moved") end
		if not bar.discard:IsShown() or (bar.discard.label:GetText() or "") ~= ns.L["Close without saving"] then fail(scenario, "Close does not say it closes without saving") end
		Mover.KeyDown(keys, "ESCAPE")
		if not Mover.AskShown() then fail(scenario, "Escape did not ask Keep the new places?") end
		if not (Mover.IsOpen(PM.host) and p.locked == false) then fail(scenario, "asking ended the move") end
		local ask = Mover.AskFrame()
		click(ask.keep)
		if Mover.AskShown() or not Mover.IsOpen(PM.host) then fail(scenario, "Keep moving did not go back to the move") end
		Mover.KeyDown(keys, "ESCAPE")
		click(ask.discard)
		if p.x ~= x0 or p.y ~= y0 then fail(scenario, "Close without saving left the prompt at " .. tostring(p.x) .. ", " .. tostring(p.y)) end
		if p.locked ~= true or Mover.IsOpen() or keys:IsShown() or keys:IsKeyboardEnabled() then
			fail(scenario, "Close without saving left the move up or the keys taken")
		end
		-- Save and close keeps it.
		ns.addon:HandleSlash("unlock")
		h = PM.Handle()
		h:GetScript("OnMouseDown")(h, "LeftButton")
		Mover.KeyDown(keys, "LEFT")
		click(Mover.Bar(true).done)
		if p.x ~= -401 or p.locked ~= true or Mover.IsOpen() then fail(scenario, "Save and close lost the nudge or left the move up: " .. tostring(p.x)) end
	end
	done()
end

do
	local scenario = "move-editor: Undo and Redo step back and forward through every change, by button and by Ctrl Z and Ctrl Y"
	local ns, p, a = ready(scenario, true)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local keys, bar = Mover.Keys(), Mover.Bar(true)
		local x0 = p.x
		if bar.undo:IsEnabled() or bar.redo:IsEnabled() then fail(scenario, "Undo or Redo is lit with nothing done") end
		local h = PM.Handle()
		h:GetScript("OnMouseDown")(h, "LeftButton")
		Mover.KeyDown(keys, "RIGHT")
		-- A second step: a card typed to a place of its own.
		Mock.advance(5)
		a.handle:GetScript("OnMouseUp")(a.handle, "RightButton")
		local panel = Mover.Panel()
		panel.x:SetText("-250")
		panel.y:SetText("120")
		Mover.ApplyPanel()
		local m = ns.db.profile.moments
		if not (m.places and m.places[a.row.key] and m.places[a.row.key].x == -250) then fail(scenario, "the typed place was not kept") end
		if not bar.undo:IsEnabled() then fail(scenario, "Undo is greyed after two changes") end
		Mock.modifiers.ctrl = true
		Mover.KeyDown(keys, "Z")
		if keys._propagate ~= false then fail(scenario, "Ctrl Z still went on to the game") end
		if m.places and m.places[a.row.key] then fail(scenario, "Ctrl Z did not take the card's place back") end
		if p.x ~= -399 then fail(scenario, "Ctrl Z undid more than one step: " .. tostring(p.x)) end
		click(bar.undo)
		if p.x ~= x0 then fail(scenario, "Undo did not take the nudge back: " .. tostring(p.x)) end
		if bar.undo:IsEnabled() or not bar.redo:IsEnabled() then fail(scenario, "Undo and Redo are not lit as a history says") end
		Mover.KeyDown(keys, "Y")
		if p.x ~= -399 then fail(scenario, "Ctrl Y did not do the nudge again: " .. tostring(p.x)) end
		click(bar.redo)
		if not (m.places and m.places[a.row.key] and m.places[a.row.key].x == -250) then fail(scenario, "Redo did not do the typed place again") end
		-- A new change forgets what was undone.
		click(bar.undo)
		Mock.modifiers.ctrl = nil
		Mover.Nudge(h, 0, 1)
		if bar.redo:IsEnabled() then fail(scenario, "a new change left Redo lit") end
		-- Not in a fight.
		Mock.inCombat = true
		local was = p.x
		if Mover.Undo() or p.x ~= was then fail(scenario, "Undo did something in a fight") end
		Mock.inCombat = false
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: Grid goes dim, bright, off and the lines round the pointer light up"
	local ns, p = ready(scenario)
	if ns then
		local Mover = ns.Mover
		ns.addon:HandleSlash("unlock")
		local bar, m = Mover.Bar(true), ns.db.profile.moments
		if Mover.GridMode() ~= "dim" then fail(scenario, "the grid does not start dim: " .. tostring(Mover.GridMode())) end
		local grid = Mover.Grid()
		-- What each line is last painted with.
		local function watch()
			for _, t in ipairs(grid.lines) do
				if not t.watched then
					t.watched = true
					local real = t.SetColorTexture
					t.SetColorTexture = function(self, r, g, b, a) self.alpha = a return real(self, r, g, b, a) end
				end
			end
		end
		watch()
		click(bar.grid)
		if Mover.GridMode() ~= "bright" or not grid:IsShown() then fail(scenario, "Grid did not go bright: " .. tostring(Mover.GridMode())) end
		local bright = grid.lines[2].alpha
		-- The pointer lights the lines round it.
		rawset(_G, "GetCursorPosition", function() return 1000, 400 end)
		local update = grid:GetScript("OnUpdate")
		update(grid, 0.02)
		local lit, up, across = 0, 0, 0
		for _, t in ipairs(grid.lit) do
			if t:IsShown() then
				lit = lit + 1
				if t:GetWidth() == 1 then up = up + 1 else across = across + 1 end
			end
		end
		if lit < 4 or up < 2 or across < 2 then
			fail(scenario, ("the lines round the pointer are not lit: %d up, %d across"):format(up, across))
		end
		click(bar.grid)
		if Mover.GridMode() ~= "off" or m.moveGrid ~= false or grid:IsShown() then fail(scenario, "Grid did not go off") end
		grid.lx = nil
		update(grid, 0.02)
		for _, t in ipairs(grid.lit) do
			if t:IsShown() then fail(scenario, "a lit line is left with the grid off") break end
		end
		click(bar.grid)
		if Mover.GridMode() ~= "dim" or m.moveGrid ~= true or not grid:IsShown() then fail(scenario, "Grid did not come back dim") end
		local dim = grid.lines[2].alpha
		if not (dim and bright and bright > dim) then fail(scenario, "the bright grid is not brighter than the dim one: " .. tostring(dim) .. " / " .. tostring(bright)) end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: Shift drags one way only, and the screen's edges and middle are snapped to in words"
	local ns, p = ready(scenario)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local h = PM.Handle()
		-- 600, 100 is where it sits: pull it 300 right and 80 up with Shift held: it goes right only.
		local stop, cursor = drag(h, { 600, 100 }, { 900, 180 })
		Mock.modifiers.shift = true
		Mover.Step()
		local x, y = p.x, p.y
		Mock.modifiers.shift = nil
		local at = ns.Prompt:GetButton().points[#ns.Prompt:GetButton().points]
		-- The drag moves the button itself: its y stays where the drag began (100).
		if not (at and at[5] == 100 and at[4] > 600) then
			fail(scenario, "Shift did not hold it to one way: " .. tostring(at and at[4]) .. ", " .. tostring(at and at[5]))
		end
		stop()
		ns.addon:HandleSlash("lock")
		-- The left edge: dragged to within a few points of it, it snaps a margin in, saying so.
		ns.addon:HandleSlash("unlock")
		h = PM.Handle()
		local w = ns.Prompt:GetButton():GetWidth() or 220
		stop = drag(h, where(p), { w / 2 + Mover.EDGE + 3, where(p)[2] })
		Mover.Step()
		local gx = Mover.Guides()
		local words = Mover.GuideWords()
		if gx ~= -1000 + Mover.EDGE then fail(scenario, "no guide on the left edge: " .. tostring(gx)) end
		if words ~= ns.L["Near the left edge"] then fail(scenario, "the left edge is not said in words: " .. tostring(words)) end
		stop()
		-- The middle of the screen is named too.
		h = PM.Handle()
		stop = drag(h, where(p), { 1000 + 2, where(p)[2] })
		Mover.Step()
		if Mover.Guides() ~= 0 or Mover.GuideWords() ~= ns.L["Middle of the screen"] then
			fail(scenario, "the middle of the screen is not said in words: " .. tostring(Mover.GuideWords()))
		end
		stop()
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: a card dropped in the slot beside the buff prompt attaches to it, glows the prompt, and moves with it"
	local ns, p, a, b = ready(scenario, true)
	if ns then
		local Mover, PM, Layout = ns.Mover, ns.PromptMove, ns.CombatLayout
		local m = ns.db.profile.moments
		ns.addon:HandleSlash("unlock")
		local hw, hh = ns.Moments.Around()
		local W = a.placedSize[1]
		-- A second card with a place of its own, to see it kept where it stands.
		ns.Moments.SaveCardAt(b, -400, 200)
		local h = a.handle
		local cx, cy = 600 + a.placedAt[1], 100 + a.placedAt[2]
		local stop = drag(h, { cx, cy }, { 600 + hw + Mover.GAP + W / 2 + 2, 100 + 1 })
		Mover.Step()
		if not PM.Handle().glow then fail(scenario, "the buff prompt does not glow over the slot") end
		local gx = Mover.GuideWords()
		if gx ~= ns.L["Let go to attach it to the right of the buff prompt"] then
			fail(scenario, "no hint to let go to attach: " .. tostring(gx))
		end
		stop()
		if Layout.AttachGet(a.row.key) ~= "right" then fail(scenario, "the card was not attached: " .. tostring(Layout.AttachGet(a.row.key))) end
		if m.places and m.places[a.row.key] then fail(scenario, "an attached card keeps a place of its own") end
		if PM.Handle().glow then fail(scenario, "the prompt still glows after the drop") end
		local rx = a.placedAt[1]
		if math.abs(rx - (hw + Mover.GAP + W / 2)) > 1 or math.abs(a.placedAt[2]) > 1 then
			fail(scenario, "the card is not in the slot: " .. tostring(a.placedAt[1]) .. ", " .. tostring(a.placedAt[2]))
		end
		-- The prompt moves 10 points: the attached card goes with it (its place from the prompt
		-- is the same), the other keeps its place on the screen.
		local ph = PM.Handle()
		ph:GetScript("OnMouseDown")(ph, "LeftButton")
		local bx = m.places[b.row.key].x
		Mock.modifiers.shift = true
		Mover.KeyDown(Mover.Keys(), "RIGHT")
		Mock.modifiers.shift = nil
		if a.placedAt[1] ~= rx then fail(scenario, "the attached card did not move with the prompt") end
		if Layout.AttachGet(a.row.key) ~= "right" then fail(scenario, "the prompt's move let the card go") end
		if m.places[b.row.key].x ~= bx - 10 then fail(scenario, "the other card moved with the prompt: " .. tostring(m.places[b.row.key].x)) end
		-- Its place panel: Moves with the buff prompt.
		h:GetScript("OnMouseUp")(h, "RightButton")
		local panel = Mover.Panel()
		if not (panel and panel:IsShown() and panel.attach.above:IsShown()) then fail(scenario, "no Moves with the buff prompt in the card's panel") end
		click(panel.attach.above)
		if Layout.AttachGet(a.row.key) ~= "above" then fail(scenario, "the panel's Above did not attach it above") end
		if math.abs(a.placedAt[1]) > 1 or a.placedAt[2] < hh then fail(scenario, "the card is not above the prompt: " .. tostring(a.placedAt[1]) .. ", " .. tostring(a.placedAt[2])) end
		-- One card to a side: the other cannot take Above.
		if PM.AttachTaken("above", b.row.key) ~= a.row.key then fail(scenario, "Above is not said to be taken") end
		-- No: it lets go where it sits.
		local ay = a.placedAt[2]
		click(panel.attach.none)
		if Layout.AttachGet(a.row.key) ~= nil then fail(scenario, "No did not let the card go") end
		if not (m.places and m.places[a.row.key] and math.abs(m.places[a.row.key].y - ay) <= 1) then
			fail(scenario, "the card did not keep where it sat when it let go")
		end
		-- Picked up from beside the prompt, it lets go on its own.
		click(panel.attach.left)
		local gone = drag(h, { 600 + a.placedAt[1], 100 + a.placedAt[2] }, { 600 + a.placedAt[1], 100 + a.placedAt[2] + 90 })
		Mover.Step()
		gone()
		if Layout.AttachGet(a.row.key) ~= nil then fail(scenario, "a dragged card stays attached") end
		-- Undo brings the attachment back.
		Mover.Undo()
		if Layout.AttachGet(a.row.key) ~= "left" then fail(scenario, "Undo did not bring the attachment back") end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: the place panel sets where the prompt sits, its scale, and centres it across the screen"
	local ns, p = ready(scenario)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local h = PM.Handle()
		h:GetScript("OnMouseUp")(h, "RightButton")
		local panel = Mover.Panel()
		if not (panel and panel:IsShown()) then fail(scenario, "no panel on the prompt") end
		local made = 0
		for _, b in ipairs(panel.presets) do if b:IsShown() then made = made + 1 end end
		if made ~= #ns.POSITION_PRESETS then fail(scenario, "Where it sits shows " .. made .. " places") end
		for _, b in ipairs(panel.presets) do
			if b.key == "minimap" then click(b) end
		end
		if ns.CurrentPositionPreset() ~= "minimap" then fail(scenario, "the preset was not applied: " .. tostring(ns.CurrentPositionPreset())) end
		panel.scale:SetValue(1.5)
		if ns.db.profile.prompt.scale ~= 1.5 then fail(scenario, "the scale slider did not set the scale: " .. tostring(ns.db.profile.prompt.scale)) end
		p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", 300, -120
		ns.Prompt:ApplyStyle()
		Mover.FillPanel()
		click(panel.centre)
		if p.x ~= 0 then fail(scenario, "Centre across the screen gave " .. tostring(p.x) .. ", " .. tostring(p.y)) end
		-- Everything above is steps: undone, the scale is back.
		for _ = 1, 8 do Mover.Undo() end
		if ns.db.profile.prompt.scale ~= 1 or ns.CurrentPositionPreset() ~= "bars" then
			fail(scenario, "Undo did not bring the place and the scale back: " .. tostring(ns.db.profile.prompt.scale))
		end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: a frame's name shows only while it is picked or under the pointer, and H puts the bar away"
	local ns, p = ready(scenario)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local h = PM.Handle()
		local art = h.moverArt
		if art.name:IsShown() then fail(scenario, "a frame wears its name when nothing picked it") end
		h:GetScript("OnEnter")(h)
		if not art.name:IsShown() then fail(scenario, "the name is not shown under the pointer") end
		h:GetScript("OnLeave")(h)
		if art.name:IsShown() then fail(scenario, "the name stays after the pointer left") end
		h:GetScript("OnMouseDown")(h, "LeftButton")
		if not art.name:IsShown() then fail(scenario, "the name is not shown on the picked frame") end
		local bar, keys = Mover.Bar(true), Mover.Keys()
		if bar.legend:IsShown() then fail(scenario, "the keys are out before anybody asked") end
		click(bar.help)
		if not bar.legend:IsShown() then fail(scenario, "? did not bring the keys") end
		click(bar.help)
		if bar.legend:IsShown() then fail(scenario, "? did not put the keys away") end
		Mover.KeyDown(keys, "H")
		if not Mover.IsMini() or bar.grid:IsShown() or not bar.done:IsShown() then fail(scenario, "H did not put the tools away and leave Save and close") end
		if keys._propagate ~= false then fail(scenario, "H still went on to the game") end
		click(bar.show)
		if Mover.IsMini() or not bar.grid:IsShown() then fail(scenario, "Show the tools did not bring the bar back") end
		-- The keys are the move's alone, and only while it is up.
		ns.addon:HandleSlash("lock")
		if keys:IsShown() or keys:IsKeyboardEnabled() then fail(scenario, "the keys stay taken after the move") end
	end
	done()
end

do
	local scenario = "move-editor: every frame of the move is listed, a frame that is off saying why"
	local ns, p = ready(scenario, true)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local list = PM.Frames()
		local by = {}
		for _, e in ipairs(list) do by[e.name] = e end
		for _, name in ipairs({ ns.L["Buff prompt"], ns.L["Combat cards"], ns.L["Fight buttons"], ns.L["Consumables button"] }) do
			if not by[name] then fail(scenario, "no chip for " .. name) end
		end
		if not (by[ns.L["Buff prompt"]] and by[ns.L["Buff prompt"]].on) then fail(scenario, "the buff prompt is not on") end
		if not (by[ns.L["Combat cards"]] and by[ns.L["Combat cards"]].on) then fail(scenario, "the combat prompt is off with cards armed") end
		local off = by[ns.L["Consumables button"]]
		if not (off and not off.on and (off.why or "") ~= "") then fail(scenario, "a frame that is off gives no reason") end
		-- A chip picks its frame.
		by[ns.L["Combat cards"]].pick()
		if not Mover.Selected() then fail(scenario, "a chip did not pick its frame") end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: nothing is written and no key is taken in a fight"
	local ns, p = ready(scenario)
	if ns then
		local Mover, PM = ns.Mover, ns.PromptMove
		ns.addon:HandleSlash("unlock")
		local h = PM.Handle()
		h:GetScript("OnMouseDown")(h, "LeftButton")
		Mover.KeyDown(Mover.Keys(), "RIGHT")
		local x = p.x
		ns.addon:PLAYER_REGEN_DISABLED()
		if Mover.IsOpen() or Mover.AskShown() then fail(scenario, "a fight's start left the move or the question up") end
		Mock.inCombat = true
		Mover.Ask(true)
		if Mover.AskShown() then fail(scenario, "the question was put in a fight") end
		Mover.Undo()
		Mover.Checkpoint()
		if p.x ~= x then fail(scenario, "something was written in a fight") end
		-- What was moved before the pull is kept.
		if p.x ~= x then fail(scenario, "a fight's start lost the nudge") end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end
	done()
end

do
	local scenario = "move-editor: a fight button attached beside the buff prompt keeps its side when the prompt moves"
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.playerRace = "Scourge"
	Mock.knownSpells = { [7744] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if ns then
		ns.defaults.profile.prompt.breakFree = true
		drive(scenario, ns)
		local p = ns.db.profile.prompt
		local prompt = ns.Prompt:GetButton()
		prompt:SetSize(220, 44)
		prompt.GetCenter = function()
			if p.point == "CENTER" and p.relPoint == "CENTER" then return 1000 + p.x, 400 + p.y end
			return 600, 100
		end
		ns.BreakFree:Refresh()
		local button = ns.BreakFree:Button()
		if not button then
			fail(scenario, "SKIPPED -- no break-free button")
		else
			local Layout, m = ns.CombatLayout, ns.db.profile.moments
			ns.PromptMove.Begin()
			local fh = ns.Moments.Move.FightHandle("@breakfree")
			local spec = fh and fh.mover
			if not (spec and spec.attachSet) then fail(scenario, "break free has no way to attach") else
				ns.Mover.Checkpoint()
				spec.attachSet("above")
				if Layout.AttachGet("@breakfree") ~= "above" then fail(scenario, "break free was not attached above") end
				local x, y = Layout.Spot("@breakfree")
				if not (x == 0 and y and y > 22) then fail(scenario, "its place is not above the prompt: " .. tostring(x) .. ", " .. tostring(y)) end
				if m.places and m.places["@breakfree"] then fail(scenario, "an attached button keeps a place of its own") end
				local c = button.points[#button.points]
				if not (c and c[2] == ns.PromptMove.Anchor() and c[4] == x and c[5] == y) then
					fail(scenario, "the button hangs elsewhere than the prompt's spot, above it")
				end
				-- The prompt moves: it does not become a place of its own, it goes with the prompt.
				ns.Mover.Nudge(ns.PromptMove.Handle(), 100, 0)
				if m.places and m.places["@breakfree"] then fail(scenario, "moving the prompt pinned an attached button") end
				if Layout.AttachGet("@breakfree") ~= "above" then fail(scenario, "moving the prompt let the button go") end
				-- Let go: where it sits is its own (the mock keeps no layout: say where it is).
				button.GetCenter = function()
					local px, py = ns.Moments.PromptCentre()
					return px + x, py + y
				end
				ns.Mover.Checkpoint()
				spec.attachSet(nil)
				local own = m.places and m.places["@breakfree"]
				if not (own and own.x == 0 and own.y == y) or Layout.AttachGet("@breakfree") ~= nil then
					fail(scenario, "letting go lost where it sat")
				end
				-- Reset position forgets both.
				spec.attachSet("left")
				spec.back()
				if Layout.AttachGet("@breakfree") ~= nil or (m.places and m.places["@breakfree"]) then fail(scenario, "Reset position kept the attachment") end
			end
			ns.addon:HandleSlash("lock")
		end
	end
	done()
end

do
	local scenario = "move-editor: in one spot the spot's box attaches beside the buff prompt and the row starts there"
	local ns, p = ready(scenario, true)
	if ns then
		local Mover, Layout = ns.Mover, ns.CombatLayout
		local m = ns.db.profile.moments
		m.layout = "stack"
		ns.Moments:Refresh()
		ns.addon:HandleSlash("unlock")
		local spot = ns.Moments.Anchor()
		local spec = spot and spot.mover
		if not (spec and spec.attachSet) then
			fail(scenario, "the spot's box has no way to attach")
		else
			local hw = ns.Moments.Around()
			spec.attachSet("left")
			if Layout.AttachGet("@row") ~= "left" then fail(scenario, "the spot was not attached") end
			local row = ns.Moments.rowAt
			if not (row and row[1] < -hw and math.abs(row[2]) <= 1) then
				fail(scenario, "the row does not start left of the prompt: " .. tostring(row and row[1]) .. ", " .. tostring(row and row[2]))
			end
			-- The prompt moves: a spot that is attached is not pinned.
			local x = m.promptX
			local h = ns.PromptMove.Handle()
			h:GetScript("OnMouseDown")(h, "LeftButton")
			Mover.KeyDown(Mover.Keys(), "RIGHT")
			if m.promptX ~= x or Layout.AttachGet("@row") ~= "left" then fail(scenario, "moving the prompt pinned an attached spot") end
			-- Reset all lets go of it.
			ns.Moments:ResetPosition()
			if Layout.AttachGet("@row") ~= nil then fail(scenario, "Reset all kept the spot attached") end
			ns.addon:HandleSlash("lock")
		end
	end
	done()
end

-- [second pass]
-- An undead with break free, the cure and the wards: what hangs at break free's right.
local function undead(scenario)
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.playerRace = "Scourge"
	Mock.knownSpells = { [7744] = true, [10225] = true, [28609] = true, [475] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	local p = ns.db.profile.prompt
	p.breakFree, p.cureFight, p.reactiveWards = true, true, true
	local prompt = ns.Prompt:GetButton()
	prompt:SetSize(220, 44)
	prompt.GetCenter = function() return 600, 100 end
	ns.Guard("probe", ns.ProbeCapabilities)
	ns.BreakFree:Refresh()
	ns.CureFight:Refresh()
	ns.ReactiveWards:Refresh()
	local bf, cure, ward = ns.BreakFree:Button(), ns.CureFight:Button(), ns.ReactiveWards:Button("fire")
	if not (bf and cure and ward) then fail(scenario, "SKIPPED -- not every button was made") return nil end
	return ns, bf, cure, ward, prompt
end

local function hangsOn(button) return button.points[#button.points][2] end

do
	local scenario = "move-editor: break free attached at the prompt's left leaves the other fight buttons clear of the prompt"
	local ns, bf, cure, ward, prompt = undead(scenario)
	if ns then
		local m = ns.db.profile.moments
		if hangsOn(cure) ~= bf then fail(scenario, "SKIPPED -- the cure does not hang on break free to begin with") end
		-- A profile that already has it there, the cure never moved.
		m.attach = { ["@breakfree"] = "left" }
		ns.BreakFree.Replace()
		ns.addon:Tick()
		if hangsOn(cure) == bf then fail(scenario, "the cure's button lies on the prompt, at break free's right") end
		local right = hangsOn(ward)
		if right == bf then fail(scenario, "Fire Ward's button lies on the prompt, at break free's right") end
		if right ~= cure then fail(scenario, "Fire Ward does not keep its place after the cure") end
		-- The cure itself at the left: the ward is not put after it either.
		m.attach = { ["@cure"] = "left" }
		ns.BreakFree.Replace()
		ns.CureFight.Replace()
		ns.addon:Tick()
		if hangsOn(ward) == cure then fail(scenario, "Fire Ward's button lies on the prompt, at the cure's right") end
		if hangsOn(ward) ~= bf then fail(scenario, "Fire Ward does not go after break free instead") end
		-- Break free just left of a cure at the prompt's left: its right is the cure's place.
		m.attach, m.places = { ["@cure"] = "left" }, { ["@breakfree"] = { x = -171, y = 0 } }
		ns.BreakFree.Replace()
		ns.CureFight.Replace()
		ns.addon:Tick()
		if hangsOn(ward) == bf then fail(scenario, "Fire Ward's button lies on the cure's, at break free's right") end
		-- And the cure never moved, at break free's right out there: the same.
		m.attach, m.places = nil, { ["@breakfree"] = { x = -211, y = 0 } }
		ns.BreakFree.Replace()
		ns.CureFight.Replace()
		ns.addon:Tick()
		if hangsOn(cure) == bf and hangsOn(ward) == bf then fail(scenario, "the cure and Fire Ward are both at break free's right") end
		m.places = nil
		-- Above the prompt there is room at its right.
		m.attach = { ["@breakfree"] = "above" }
		ns.BreakFree.Replace()
		ns.CureFight.Replace()
		ns.addon:Tick()
		if hangsOn(cure) ~= bf then fail(scenario, "above the prompt the cure no longer hangs on break free") end
		if ns.CureFight:Wanted() or ns.ReactiveWards:Wanted() then fail(scenario, "an idle scan has them placed again") end
	end
	done()
end

do
	local scenario = "move-editor: attaching break free leaves the cure where it stands"
	local ns, bf, cure = undead(scenario)
	if ns then
		local m = ns.db.profile.moments
		ns.PromptMove.Begin()
		local handle = ns.Moments.Move.FightHandle("@breakfree")
		local spec = handle.mover
		-- The place panel's side, a drop in the slot beside the prompt and a drop anywhere:
		-- in a drag the cure, hung on break free, goes along until it is let go.
		for _, how in ipairs({ "panel", "slot", "drop" }) do
			spec.back()
			m.places = nil
			ns.CureFight.Replace()
			local x = 775
			cure.GetCenter = function() return x, 100 end
			if how ~= "panel" then
				spec.follow(handle)
				x = 509
			end
			if how == "drop" then spec.save(-131, 0) else spec.attachSet("left") end
			local at = m.places and m.places["@cure"]
			if not (at and at.x == 175 and at.y == 0) then
				fail(scenario, ("%s: the cure is kept at %s, not where it stood"):format(how, tostring(at and at.x)))
			end
		end
		-- A drag given up leaves nothing kept.
		spec.back()
		m.places = nil
		spec.follow(handle)
		spec.restore()
		if m.places then fail(scenario, "a drag given up gave the cure a place") end
		-- Nor does a click, a drag that went nowhere: what stood then is not used later.
		local was = 775
		cure.GetCenter = function() return was, 100 end
		m.moveSnap = false
		bf.GetCenter = function() return 731, 100 end
		handle.GetCenter = function() return 731, 100 end
		handle:GetScript("OnDragStart")(handle)
		handle:GetScript("OnDragStop")(handle)
		if m.places then fail(scenario, "a click gave a place") end
		was = 700
		spec.save(300, 0)
		local kept = m.places and m.places["@cure"]
		if not (kept and kept.x == 100) then fail(scenario, "after a click the cure is kept at " .. tostring(kept and kept.x)) end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-editor: an attached fight button keeps to the prompt's side when the prompt is made wider"
	local ns, bf = undead(scenario)
	if ns then
		local p = ns.db.profile.prompt
		ns.PromptMove.Begin()
		ns.Moments.Move.FightHandle("@breakfree").mover.attachSet("right")
		ns.addon:HandleSlash("lock")
		local at = bf.points[#bf.points]
		if not (at[1] == "CENTER" and at[4] - bf:GetWidth() / 2 >= p.width / 2) then
			fail(scenario, "SKIPPED -- it is not at the prompt's right to begin with: " .. tostring(at[4]))
		end
		local before = at[4]
		p.width = p.width + 100
		ns.Prompt:ApplyStyle()
		at = bf.points[#bf.points]
		if at[4] ~= before + 50 then
			fail(scenario, ("the prompt 50 wider on each side, break free went from %s to %s"):format(tostring(before), tostring(at[4])))
		end
	end
	done()
end
