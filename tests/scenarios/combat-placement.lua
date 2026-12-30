-- Moving the row of fight cards (Modules/Combat/Placement.lua, Groups.lua): one box with
-- every card in it, snapping with guide lines, the grid, arrow-key nudges, a typed place,
-- left where it is put, Escape and a fight's start ending the move.
--
-- Every scenario name starts with "combat-placement:" so the mutations in
-- tests/mutations/combat-placement.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local PUMMEL, BASH = "combat-interrupt-pummel", "combat-interrupt-shield-bash"

-- Two warrior cards, the buff prompt's centre at 600, 100 on a screen of 2000 x 800.
local function ready(scenario)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local pummel, bash = ns.caps.moments.byKey[PUMMEL], ns.caps.moments.byKey[BASH]
	if not (pummel and bash) then fail(scenario, "SKIPPED -- both interrupts were not learned") return nil end
	ns.db.profile.moments[PUMMEL], ns.db.profile.moments[BASH] = true, true
	local prompt = ns.Prompt:GetButton()
	prompt:SetSize(220, 44)
	prompt.GetCenter = function() return 600, 100 end
	ns.Moments:Refresh()
	-- The first group as it is now: undo puts another table there.
	local row = setmetatable({}, { __index = function(_, field) return ns.db.profile.moments.groups[1][field] end })
	return ns, ns.Moments.Groups.Frame(1), row, ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot)
end

local function done()
	rawset(_G, "GetCursorPosition", nil)
	Mock.modifiers = {}
	Mock.reset()
end

do
	local scenario = "combat-placement: snapping lines a card up with the others, the buff prompt, the middle and the grid"
	local ns = ready(scenario)
	if ns then
		local Move = ns.Mover
		local W, Hh = 330, 66
		local prompt = { { 0, 0, 110, 22 } }
		local x, y, gx = Move.Snap(3, 300, W, Hh, prompt, nil, false)
		if x ~= 0 or gx ~= 0 then fail(scenario, "a centre 3 points off the buff prompt's did not line up with it: " .. tostring(x)) end
		x, y, gx = Move.Snap(110 + Move.GAP + W / 2 + 5, 300, W, Hh, prompt, nil, false)
		if x ~= 110 + Move.GAP + W / 2 or gx ~= 110 + Move.GAP then
			fail(scenario, "a card 5 points from a gap beside the buff prompt did not snap beside it: " .. tostring(x))
		end
		x = Move.Snap(3, 300, W, Hh, { { 10, 1000, 110, 22 }, { 0, 0, 110, 22 } }, nil, false)
		if x ~= 0 then fail(scenario, "a farther line took the card over the nearest one: " .. tostring(x)) end
		x = Move.Snap(400 + 4, 300, W, Hh, {}, { 400, 0 }, false)
		if x ~= 400 then fail(scenario, "a card near the middle of the screen did not snap to it: " .. tostring(x)) end
		x, y, gx = Move.Snap(100 + 3 * Move.GRID + 3, 300, 32, Hh, {}, { 100, 1000 }, true)
		if x ~= 100 + 3 * Move.GRID or gx ~= nil then
			fail(scenario, "a card near a grid line did not snap to it (or drew a guide for the grid): " .. tostring(x))
		end
		x = Move.Snap(100 + 3 * Move.GRID + 3, 300, 32, Hh, {}, { 100, 1000 }, false)
		if x ~= 100 + 3 * Move.GRID + 3 then fail(scenario, "the grid snapped while it is off") end
		x, y = Move.Snap(250, 300, W, Hh, prompt, nil, true)
		if x ~= 250 then fail(scenario, "a card far from everything was moved: " .. tostring(x)) end
		if y ~= 300 then fail(scenario, "y moved with nothing near it") end
	end
	done()
end

do
	local scenario = "combat-placement: the grid and snap switches are in the options and on the bar"
	local ns = ready(scenario)
	if ns then
		local Move = ns.Mover
		local gridOption = H.findOption(ns.optionsTable, "combatActionMoveGrid")
		local snapOption = H.findOption(ns.optionsTable, "combatActionMoveSnap")
		if not (gridOption and snapOption) or gridOption.hidden() or snapOption.hidden() then
			fail(scenario, "the Combat page has no Grid or Snap switch for the move")
		else
			if gridOption.get() ~= true or snapOption.get() ~= true then fail(scenario, "Grid and Snap are not on for the move") end
			ns.Moments.ToggleMove()
			local grid = Move.Grid()
			if not (grid and grid:IsShown() and (grid.used or 0) > 0) then fail(scenario, "the move draws no grid") end
			gridOption.set(nil, false)
			if ns.db.profile.moments.moveGrid ~= false or (grid and grid:IsShown()) then
				fail(scenario, "Grid off in the options left the grid up")
			end
			local bar = ns.Mover.Bar(true)
			bar.grid:GetScript("OnClick")(bar.grid)
			if ns.db.profile.moments.moveGrid ~= true or not grid:IsShown() then fail(scenario, "the bar's Grid did not bring the grid back") end
			bar.snap:GetScript("OnClick")(bar.snap)
			if ns.db.profile.moments.moveSnap ~= false then fail(scenario, "the bar's Snap did not turn snapping off") end
			local start
			for _, section in ipairs(ns.WindowLayout.pages.combat.sections) do
				if section.key == "combat.start" then start = section end
			end
			local found = 0
			for _, item in ipairs(start and start.items or {}) do
				local path = type(item) == "table" and item[1] or item
				if path == "appearance.combatActionMoveGrid" or path == "appearance.combatActionMoveSnap" then found = found + 1 end
			end
			-- Short page: Grid and Snap are off it (unplaced), on the move bar.
			if found ~= 0 then fail(scenario, "Grid and Snap are still on the Combat page") end
			local unplaced = ns.WindowLayout.unplaced or {}
			if not (unplaced["appearance.combatActionMoveGrid"] and unplaced["appearance.combatActionMoveSnap"]) then
				fail(scenario, "Grid and Snap are placed nowhere and not listed as unplaced")
			end
			if not (bar.grid and bar.snap) then fail(scenario, "Grid and Snap are not on the move bar") end
			ns.PromptMove.Finish()
		end
	end
	done()
end

do
	local scenario = "combat-placement: the row is dragged as one box, snaps with a guide line, and is kept where it lands"
	local ns, h, row, a, b = ready(scenario)
	if ns then
		local Mover = ns.Mover
		ns.Moments.ToggleMove()
		if not (Mover.IsOpen() and h:IsMouseEnabled() and h.moverArt:IsShown()) then
			fail(scenario, "Move gave the row no outlined box")
		elseif not Mover.Bar(true):IsShown() then
			fail(scenario, "no bar of tools while the row is moved")
		else
			if not (a.button:IsShown() and a.face:GetAlpha() == 1 and b.button:IsShown()) then fail(scenario, "the cards are not seen in the move") end
			if a.button:GetAttribute("type1") then fail(scenario, "a card casts while it is moved") end
			local apart = b.placedAt[1] - a.placedAt[1]
			local at = { ns.Moments.Groups.placed[1].x, ns.Moments.Groups.placed[1].y }
			local cursor = { 1000 + at[1], 400 + at[2] }
			rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
			h:GetScript("OnDragStart")(h)
			if not Mover.Dragging() then fail(scenario, "the drag did not start") end
			cursor[1], cursor[2] = 1000 + 5, 400 + 200
			Mover.Step()
			local gx = Mover.Guides()
			if gx ~= 0 or Mover.GuideWords() ~= ns.L["Middle of the screen"] then fail(scenario, "no guide line in the middle of the screen: " .. tostring(gx)) end
			h:GetScript("OnDragStop")(h)
			if row.place or row.x ~= 0 then fail(scenario, ("kept %s at %s, %s"):format(tostring(row.place), tostring(row.x), tostring(row.y))) end
			if b.placedAt[1] - a.placedAt[1] ~= apart or b.placedAt[1] + a.placedAt[1] ~= 0 then fail(scenario, "the cards did not go together") end
			-- Alt held: freely. Snap off: the same.
			Mock.modifiers.alt = true
			h:GetScript("OnDragStart")(h)
			cursor[1] = cursor[1] + 3
			h:GetScript("OnDragStop")(h)
			Mock.modifiers.alt = nil
			if row.x ~= 3 then fail(scenario, "Alt did not place it freely: " .. tostring(row.x)) end
			ns.db.profile.moments.moveSnap = false
			h:GetScript("OnDragStart")(h)
			cursor[1] = cursor[1] - 1
			h:GetScript("OnDragStop")(h)
			h:GetScript("OnDragStart")(h)
			cursor[1] = cursor[1] + 200
			Mover.Step()
			Mover.Cancel()
			if h.points[1][2] ~= UIParent or h.points[1][3] ~= "CENTER" then fail(scenario, "a drag given up left it where it was held") end
			if row.x ~= 2 then fail(scenario, "with Snap off it did not land where it was dropped: " .. tostring(row.x)) end
		end
		ns.PromptMove.Finish()
		if h:IsMouseEnabled() or h._wheel or h.moverArt:IsShown() then fail(scenario, "the box takes the mouse after the move") end
	end
	done()
end

do
	local scenario = "combat-placement: the arrow keys nudge the row, Shift ten, over the buff prompt too, and never in a fight"
	local ns, h, row = ready(scenario)
	if ns then
		local Mover, Groups = ns.Mover, ns.Moments.Groups
		ns.Moments.ToggleMove()
		Groups.Move(1, 200, 100)
		Mover.Select(nil)
		h:GetScript("OnMouseDown")(h, "LeftButton")
		if Mover.Selected() ~= h then fail(scenario, "a click did not pick the row") end
		local keys = Mover.Keys()
		Mover.KeyDown(keys, "RIGHT")
		if row.x ~= 201 or keys._propagate ~= false then fail(scenario, "Right did not nudge it a point: " .. tostring(row.x)) end
		Mock.modifiers.shift = true
		Mover.KeyDown(keys, "UP")
		Mock.modifiers.shift = nil
		if row.y ~= 110 then fail(scenario, "Shift+Up did not nudge it ten: " .. tostring(row.y)) end
		Mover.KeyDown(keys, "W")
		if keys._propagate ~= true then fail(scenario, "a key the move does not use was kept from the game") end
		-- Just over the prompt (its centre 400 left of the middle and 300 down).
		Groups.Move(1, -400, -300 + 22 + Groups.placed[1].h / 2)
		local y = row.y
		Mover.KeyDown(keys, "DOWN")
		if row.y ~= y - 1 or Groups.placed[1].y ~= y - 1 then fail(scenario, "a nudge onto the buff prompt was refused: " .. tostring(row.y)) end
		Mock.inCombat = true
		local was = row.x
		Mover.KeyDown(keys, "RIGHT")
		Mock.inCombat = false
		if row.x ~= was then fail(scenario, "a key moved it in a fight") end
		ns.PromptMove.Finish()
	end
	done()
end

do
	local scenario = "combat-placement: a typed place lands there, on the buff prompt too, and the row can be put back and sized"
	local ns, h, row = ready(scenario)
	if ns then
		local Mover, Groups = ns.Mover, ns.Moments.Groups
		ns.Moments.ToggleMove()
		h:GetScript("OnMouseUp")(h, "RightButton")
		local panel = Mover.Panel()
		if not (panel and panel:IsShown()) then
			fail(scenario, "a right-click opens no place to type")
		else
			panel.x:SetText("-420")
			panel.y:SetText("250")
			Mover.ApplyPanel()
			if row.x ~= -420 or row.y ~= 250 then fail(scenario, ("typed -420, 250: %s, %s"):format(tostring(row.x), tostring(row.y))) end
			panel.x:SetText("-400")
			panel.y:SetText("-300")
			Mover.ApplyPanel()
			if row.x ~= -400 or row.y ~= -300 then fail(scenario, "typed onto the buff prompt it was put elsewhere") end
			h:GetScript("OnMouseWheel")(h, 1)
			if row.size ~= 59 then fail(scenario, "the wheel did not size the cards: " .. tostring(row.size)) end
			Mover.Undo()
			if row.size ~= nil then fail(scenario, "Undo did not take the size back") end
			panel.back:GetScript("OnClick")(panel.back)
			if row.place ~= "under" or row.x then fail(scenario, "Reset position did not put it back") end
		end
		ns.PromptMove.Finish()
	end
	done()
end

do
	local scenario = "combat-placement: Escape or a fight's start ends the move, lets the keys go and keeps the place"
	local ns, h, row, a = ready(scenario)
	if ns then
		local Mover = ns.Mover
		ns.Moments.ToggleMove()
		local keys = Mover.Keys()
		Mover.KeyDown(keys, "ESCAPE")
		if ns.Moments.Previewing() or Mover.IsOpen() then fail(scenario, "Escape did not end the move") end
		if keys:IsShown() or keys:IsKeyboardEnabled() then fail(scenario, "the keys stay taken after the move") end
		ns.Moments.Groups.Move(1, -300, 200)
		ns.Moments.ToggleMove()
		Mock.runTimers(300)
		if not ns.Moments.Moving() then fail(scenario, "the move ended by itself") end
		local cursor = { 700, 600 }
		rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
		h:GetScript("OnDragStart")(h)
		cursor[1] = 900
		Mover.Step()
		-- The pull, before the lockdown.
		ns.addon:PLAYER_REGEN_DISABLED()
		if ns.Moments.Previewing() or Mover.IsOpen() or Mover.Dragging() then fail(scenario, "a fight's start did not end the move") end
		if keys:IsShown() or Mover.Bar(true):IsShown() or Mover.Grid():IsShown() then fail(scenario, "a tool of the move stays up into the fight") end
		if row.x ~= -300 or row.y ~= 200 then fail(scenario, "a drag never let go of changed the place: " .. tostring(row.x)) end
		local at = h.points[1]
		if not (at and at[2] == UIParent and at[4] == -300) then fail(scenario, "the row was left where the drag had it: " .. tostring(at and at[4])) end
		if not a.button:GetAttribute("type1") or h:IsMouseEnabled() then fail(scenario, "the fight begins with the cards as the move left them") end
	end
	done()
end
