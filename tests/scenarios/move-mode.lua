-- The one move mode (Prompt/Move.lua's PromptMove.Begin, Modules/Combat/Placement.lua,
-- Modules/MyBuffs/Supplies.lua): every Move control opens the same mode, where the buff
-- prompt, the row of cards, the break-free and cure buttons and the consumables button
-- are outlined and named and each is moved alone, nothing locks on a mouse release,
-- Done and Escape lock everything and bring the options window back on the page it was
-- opened from, and a fight's start ends it cleanly.
--
-- Every scenario name starts with "move-mode:" so the mutations in
-- tests/mutations/move-mode.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- Two warrior cards, the buff prompt at 1000 + p.x, 400 + p.y once it sits on CENTER.
local function ready(scenario, opts)
	opts = opts or {}
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	if opts.forsaken then
		Mock.playerRace = "Scourge"
		Mock.knownSpells[7744] = true
	end
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	if opts.forsaken then ns.defaults.profile.prompt.breakFree = true end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local m = ns.db.profile.moments
	local pummel, bash
	if not opts.noCards then
		pummel, bash = ns.caps.moments.byKey["combat-interrupt-pummel"], ns.caps.moments.byKey["combat-interrupt-shield-bash"]
		if not (pummel and bash) then fail(scenario, "SKIPPED -- both interrupts were not learned") return nil end
		m[pummel.row.key], m[bash.row.key] = true, true
	end
	m.places = nil
	m.moveSnap, m.moveGrid = false, true
	local prompt, p = ns.Prompt:GetButton(), ns.db.profile.prompt
	prompt.GetCenter = function()
		if p.point == "CENTER" and p.relPoint == "CENTER" then return 1000 + p.x, 400 + p.y end
		return 600 + (opts.frac or 0), 100 + (opts.frac or 0)
	end
	ns.Moments:Refresh()
	if opts.noCards then return ns, nil, nil, p, prompt end
	return ns, ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot), p, prompt
end

local function done()
	rawset(_G, "GetCursorPosition", nil)
	Mock.modifiers = {}
	Mock.inCombat = false
	Mock.reset()
end

-- Where a card sits on the screen: its place is from the middle of it.
local function onScreen(ns, slot)
	return 1000 + slot.placedAt[1], 400 + slot.placedAt[2]
end

do
	local scenario = "move-mode: dragging the buff prompt moves none of the combat cards"
	local ns, a, b, p, prompt = ready(scenario)
	if ns then
		ns.PromptMove.Begin()
		if not ns.PromptMove.Active() then fail(scenario, "Begin opened no move mode") end
		local ax, ay = onScreen(ns, a)
		local bx, by = onScreen(ns, b)
		local h = ns.PromptMove.Handle()
		-- The prompt moved 120 points right, let go: kept, never locked.
		ns.Mover.Nudge(h, 120, 0)
		local ax2, ay2 = onScreen(ns, a)
		local bx2, by2 = onScreen(ns, b)
		if math.abs(ax2 - ax) > 0.01 or math.abs(ay2 - ay) > 0.01 or math.abs(bx2 - bx) > 0.01 or math.abs(by2 - by) > 0.01 then
			fail(scenario, ("a card moved with the prompt: %s, %s -> %s, %s"):format(ax, ay, ax2, ay2))
		end
		if p.x ~= -280 or p.y ~= -300 then fail(scenario, "the prompt was not moved: " .. tostring(p.x) .. ", " .. tostring(p.y)) end
		if p.locked ~= false then fail(scenario, "moving the prompt locked it") end
		local at = ns.Moments.Groups.Frame(1).points[1]
		if not (at and at[2] == UIParent) then fail(scenario, "the row hangs on the prompt, not on the screen") end
		-- During the drag itself the prompt's spot stays put, for the fight buttons on it.
		local spot = ns.PromptMove.Anchor()
		local before = spot.points[#spot.points]
		local cursor = { 1000 - 280, 400 - 300 }
		rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
		h:GetScript("OnDragStart")(h)
		cursor[1], cursor[2] = cursor[1] + 200, cursor[2]
		ns.Mover.Step()
		-- Whatever repaints the prompt's style meanwhile (a timer, a setting) leaves the spot
		-- alone, though the prompt itself is where the drag has put it.
		local centre = prompt.GetCenter
		prompt.GetCenter = function() return 1000 + p.x + 200, 400 + p.y end
		ns.Prompt:ApplyStyle()
		prompt.GetCenter = centre
		local during = spot.points[#spot.points]
		if not (before and during and before[4] == during[4] and before[5] == during[5]) then
			fail(scenario, "the cards' spot followed the prompt during the drag")
		end
		h:GetScript("OnDragStop")(h)
		local ax3, ay3 = onScreen(ns, a)
		if math.abs(ax3 - ax) > 0.01 or math.abs(ay3 - ay) > 0.01 then fail(scenario, "a card moved with the prompt's drop") end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-mode: the one mode is opened by every Move and Done brings the options back on that page"
	local ns, _, _, p = ready(scenario)
	if ns then
		local PM = ns.PromptMove
		-- Opened from the Combat page: the window goes, the mode comes up.
		ns.OpenOptions("combat", true)
		if not ns.OptionsOpen() then fail(scenario, "SKIPPED -- the window did not open") return end
		local move = H.findOption(ns.optionsTable, "combatActionMove")
		move.func()
		if ns.OptionsOpen() then fail(scenario, "the options window stayed over the move") end
		if not (PM.Active() and ns.Moments.Moving() and p.locked == false) then fail(scenario, "the Combat page's Move opened no shared mode") end
		ns.Mover.Bar(true).done:GetScript("OnClick")(ns.Mover.Bar(true).done)
		if not (ns.OptionsOpen() and ns.OptionsTab() == "combat") then
			fail(scenario, "Done did not bring the options back on the Combat page: " .. tostring(ns.OptionsTab()))
		end
		if p.locked ~= true or PM.Active() or ns.Moments.Previewing() then fail(scenario, "Done left something up or unlocked") end
		-- Opened from Look, ended with Escape: back on Look.
		ns.OpenOptions("appearance", true)
		ns.OptionsPage.MoveControl(1).func()
		if not PM.Active() or ns.OptionsOpen() then fail(scenario, "Look's Move did not open the same mode") end
		ns.Mover.KeyDown(ns.Mover.Keys(), "ESCAPE")
		if not (ns.OptionsOpen() and ns.OptionsTab() == "appearance" and p.locked == true) then
			fail(scenario, "Escape did not lock and return to Look: " .. tostring(ns.OptionsTab()))
		end
		ns.CloseOptions()
		-- From a slash command no window was open, so none comes back.
		ns.addon:HandleSlash("move")
		if not PM.Active() then fail(scenario, "/manners move opened no mode") end
		ns.Mover.Bar(true).done:GetScript("OnClick")(ns.Mover.Bar(true).done)
		if ns.OptionsOpen() then fail(scenario, "Done opened a window nobody had open") end
	end
	done()
end

do
	local scenario = "move-mode: a fight's start ends the mode cleanly and nothing opens after it"
	local ns, _, _, p = ready(scenario)
	if ns then
		ns.OpenOptions("combat", true)
		ns.PromptMove.Begin()
		if not ns.PromptMove.Active() then fail(scenario, "SKIPPED -- no mode") return end
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		if ns.PromptMove.Active() or ns.Moments.Previewing() then fail(scenario, "a fight left the mode up") end
		if p.locked ~= true then fail(scenario, "a fight left the prompt unlocked") end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		if ns.PromptMove.Active() or ns.OptionsOpen() then fail(scenario, "the mode or the window came back after the fight") end
	end
	done()
end

do
	local scenario = "move-mode: break free alone in its group is moved alone, on the screen's own places, and stays when the prompt moves"
	local ns, a, _, p = ready(scenario, { forsaken = true })
	if ns then
		ns.BreakFree:Refresh()
		local button = ns.BreakFree:Button()
		if not button then fail(scenario, "SKIPPED -- no break-free button") done() return end
		local Groups = ns.Moments.Groups
		local i = Groups.Pull("@breakfree", 300, 200)
		ns.PromptMove.Begin()
		local handle = Groups.Frame(i)
		if not (handle:IsMouseEnabled() and handle.moverArt:IsShown()) then fail(scenario, "break free wears no outline in the move") end
		local face = ns.Moments.Move.FaceOf("@breakfree")
		if not (face and face:IsShown() and face:GetWidth() == Groups.at["@breakfree"].cell) then fail(scenario, "its picture is not there, as big as its card") end
		if button:IsShown() then fail(scenario, "the button itself is up out of a fight") end
		-- A click moves nothing and is no step of undo.
		local cursor = { 1300, 600 }
		rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
		handle:GetScript("OnDragStart")(handle)
		handle:GetScript("OnDragStop")(handle)
		if Groups.at["@breakfree"].x ~= 300 or ns.Mover.CanUndo() then fail(scenario, "a click moved it") end
		local card = a.placedAt[1]
		handle:GetScript("OnDragStart")(handle)
		cursor[1], cursor[2] = 1500, 500
		handle:GetScript("OnDragStop")(handle)
		local g = ns.db.profile.moments.groups[i]
		if g.x ~= 500 or g.y ~= 100 then fail(scenario, "dropped at 500, 100 it is kept at " .. tostring(g.x) .. ", " .. tostring(g.y)) end
		if a.placedAt[1] ~= card then fail(scenario, "a card went with it") end
		if p.locked ~= false then fail(scenario, "a drop locked the prompt") end
		if button.points[#button.points][2] ~= handle or handle.points[1][4] ~= 500 then fail(scenario, "the button is not where it was dropped") end
		ns.Mover.Nudge(ns.PromptMove.Handle(), 100, 0)
		if Groups.at["@breakfree"].x ~= 500 then fail(scenario, "the buff prompt's move dragged break free along") end
		-- Its frame is the cards'.
		ns.db.profile.moments.row.frame = "neon"
		ns.Moments.Place()
		if not face.look.art.shot:IsShown() or face.look.art.gold:IsShown() then fail(scenario, "it does not wear the cards' frame") end
		ns.PromptMove.Finish()
		if face:IsShown() or handle:IsMouseEnabled() then fail(scenario, "its picture outlives the move") end
		ns.Moments:ResetPosition()
		if Groups.Of("@breakfree") ~= 1 or #ns.db.profile.moments.groups ~= 1 then fail(scenario, "Reset all kept it by itself") end
	end
	done()
end

local function forsaken(scenario, opts)
	opts = opts or {}
	opts.forsaken, opts.noCards = true, true
	local ns, _, _, p, prompt = ready(scenario, opts)
	if not ns then return nil end
	ns.BreakFree:Refresh()
	local button = ns.BreakFree:Button()
	if not button then fail(scenario, "SKIPPED -- no break-free button") return nil end
	return ns, button, p, prompt
end

do
	local scenario = "move-mode: with no combat card armed the fight buttons are in the move, and a prompt drop keeps it up"
	local ns, button, p = forsaken(scenario)
	if ns then
		local PM, Mover = ns.PromptMove, ns.Mover
		PM.Begin()
		local h = ns.Moments.Groups.Frame(1)
		if not (h:IsMouseEnabled() and h.moverArt:IsShown()) then fail(scenario, "break free is not in a move with no card armed") end
		Mover.Nudge(PM.Handle(), 100, 0)
		if not (PM.Active() and Mover.Bar(true):IsShown() and Mover.Keys():IsShown() and Mover.Grid():IsShown()) then
			fail(scenario, "a drop of the prompt closed the move")
		end
		if not (PM.Handle():IsShown() and PM.Handle().moverArt:IsShown()) then fail(scenario, "the prompt lost its outline at its own drop") end
		if not (h:IsMouseEnabled() and h.moverArt:IsShown()) then fail(scenario, "break free lost its outline at the prompt's drop") end
		PM.Finish()
	end
	done()
end

do
	local scenario = "move-mode: Reset all keeps the buff prompt in the move"
	local ns = ready(scenario)
	if ns then
		local PM, Mover = ns.PromptMove, ns.Mover
		PM.Begin()
		local reset = Mover.Bar(true).extras.reset
		reset:GetScript("OnClick")(reset)
		if not (PM.Active() and PM.Handle():IsShown() and PM.Handle().moverArt:IsShown()) then
			fail(scenario, "Reset all took the prompt out of the move")
		end
		if not (Mover.Keys():IsShown() and Mover.Grid():IsShown()) then fail(scenario, "Reset all took the keys or the grid away") end
		PM.Finish()
	end
	done()
end

do
	local scenario = "move-mode: Reset all is one undoable step and Discard restores every place"
	-- No card armed: break free alone is moved, and
	-- Mists and retail have no Shield Bash for a second warrior card.
	local ns = ready(scenario, { forsaken = true, noCards = true })
	if ns then
		local PM, Mover = ns.PromptMove, ns.Mover
		local m = ns.db.profile.moments
		ns.BreakFree:Refresh()
		ns.Moments.Groups.Move(1, 120, 80)
		ns.Moments.Groups.Resize(1, 70)
		PM.Begin()
		local reset = Mover.Bar(true).extras.reset
		reset:GetScript("OnClick")(reset)
		if not Mover.CanUndo() or not Mover.Dirty() then
			fail(scenario, "Reset all did not become one undoable step")
		end
		if m.groups[1].place ~= "under" or m.groups[1].size then fail(scenario, "Reset all left it where it was") end
		PM.Discard()
		local g = m.groups[1]
		if g.place or g.x ~= 120 or g.y ~= 80 or g.size ~= 70 or ns.Moments.Groups.at["@breakfree"].x ~= 120 then
			fail(scenario, "closing without saving did not restore the pre-reset places")
		end
	end
	done()
end

do
	local scenario = "move-mode: a lock by any road but Done leaves no page to come back to"
	local ns = ready(scenario)
	if ns then
		ns.OpenOptions("combat", true)
		ns.PromptMove.Begin()
		ns.addon:HandleSlash("lock")
		if ns.PromptMove.Active() then fail(scenario, "SKIPPED -- the lock left the mode up") end
		ns.addon:HandleSlash("unlock")
		ns.Mover.Bar(true).done:GetScript("OnClick")(ns.Mover.Bar(true).done)
		if ns.OptionsOpen() then fail(scenario, "a later move reopened a page it was not begun from") end
	end
	done()
end

-- [second pass]
-- The prompt restyled under the move (a nudge, its scale in the place panel): the cards
-- stay in the move, their own size.
do
	local scenario = "move-mode: a nudge or a new scale of the buff prompt leaves the cards in the move"
	local ns, a, _, p = ready(scenario)
	if ns then
		local PM, Mover = ns.PromptMove, ns.Mover
		PM.Begin()
		local frame = ns.Moments.Groups.Frame(1)
		if not (frame:IsMouseEnabled() and frame.moverArt:IsShown()) then fail(scenario, "SKIPPED -- the row is not in the move") done() return end
		local before = a.placedSize[2]
		Mover.Nudge(PM.Handle(), 10, 0)
		ns.addon:Tick()
		if not (ns.Moments.Moving() and frame:IsMouseEnabled()) then fail(scenario, "a nudge of the prompt took the cards out of the move") end
		PM.SetScale(2)
		ns.addon:Tick()
		if not (ns.Moments.Moving() and frame:IsMouseEnabled() and PM.Active()) then
			fail(scenario, "a new scale took the cards out of the move")
		end
		if a.placedSize[2] ~= before then
			fail(scenario, ("the prompt at scale 2, the card is %s high"):format(tostring(a.placedSize[2])))
		end
		PM.Finish()
	end
	done()
end

for _, road in ipairs({ "/manners off", "the launcher", "Manners is on" }) do
	local scenario = "move-mode: switched off by " .. road .. ", the whole move goes with the prompt"
	local ns, a, _, p = ready(scenario, { forsaken = true })
	if ns then
		ns.BreakFree:Refresh()
		local PM, Mover = ns.PromptMove, ns.Mover
		PM.Begin()
		local fight = ns.Moments.Move.FaceOf("@breakfree")
		if not (PM.Active() and fight and fight:IsShown()) then fail(scenario, "SKIPPED -- no move to end") done() return end
		if road == "/manners off" then
			ns.addon:HandleSlash("off")
		elseif road == "the launcher" then
			Mock.broker.OnClick({}, "MiddleButton")
		else
			H.findOption(ns.optionsTable, "enabled").set({ "enabled" }, false)
		end
		if ns.db.profile.enabled then fail(scenario, "SKIPPED -- it was not switched off") end
		ns.addon:Tick()
		if PM.Active() then fail(scenario, "the move is still up") end
		if Mover.Bar(true):IsShown() then fail(scenario, "its bar is still up") end
		if Mover.Keys():IsShown() then fail(scenario, "it still takes the keys") end
		if PM.Handle():IsShown() then fail(scenario, "the prompt's outline is still up") end
		if fight:IsShown() then fail(scenario, "break free's box is still up") end
		if ns.Moments.Groups.Frame(1):IsMouseEnabled() then fail(scenario, "the row's box is still up") end
		if p.locked ~= true then fail(scenario, "the prompt was left unlocked, to be dragged at the next switch on") end
	end
	done()
end

-- Move on screen on the Fight page: the row alone, with a short bar.
do
	local scenario = "move-mode: Move on screen on the Fight page has its own short bar: size, Put back and Done"
	local ns, pummel = ready(scenario)
	if ns then
		local Groups = ns.Moments.Groups
		local at, size = Groups.placed[1], Groups.placed[1].size
		ns.Moments.ToggleMove()
		local bar = ns.Mover.Bar(true)
		if not bar or not bar:IsShown() then fail(scenario, "no bar") else
			if ns.Mover.Selected() ~= Groups.Frame(1) then fail(scenario, "the arrow keys do not move the row") end
			for name, on in pairs({ size = true, back = true, done = true, grid = false, undo = false, hide = false, discard = false }) do
				if bar[name]:IsShown() ~= on then fail(scenario, name .. (on and " is not on the bar" or " is on the short bar")) end
			end
			if not bar.back._off then fail(scenario, "Put back is lit with nothing moved") end
			-- A drag, as it is let go: somewhere else, then back.
			ns.Mover.Checkpoint()
			Groups.Move(1, at.x + 300, at.y + 100)
			ns.Mover.PaintBar()
			if Groups.placed[1].x ~= at.x + 300 then fail(scenario, "the row did not move") end
			bar.size:GetScript("OnValueChanged")(bar.size, 70)
			if Groups.placed[1].size ~= 70 or bar.sizeValue:GetText() ~= "70" then fail(scenario, "the size slider made icons of " .. tostring(Groups.placed[1].size)) end
			if bar.back._off then fail(scenario, "Put back is greyed once the row has moved") end
			bar.back:GetScript("OnClick")(bar.back)
			if Groups.placed[1].x ~= at.x or Groups.placed[1].y ~= at.y or Groups.placed[1].size ~= size or ns.db.profile.moments.groups[1].place ~= "under" then
				fail(scenario, ("Put back left it at %s, %s, size %s"):format(tostring(Groups.placed[1].x), tostring(Groups.placed[1].y), tostring(Groups.placed[1].size)))
			end
			ns.Mover.Undo()
			if Groups.placed[1].size ~= 70 then fail(scenario, "Put back cannot be undone") end
			-- H: every tool, and the short bar again.
			ns.Mover.ToggleBar()
			if not (bar.grid:IsShown() and bar.undo:IsShown()) or bar.size:IsShown() then fail(scenario, "H does not show every tool") end
			ns.Mover.ToggleBar()
			if bar.grid:IsShown() or not bar.size:IsShown() then fail(scenario, "H does not bring the short bar back") end
			ns.PromptMove.Finish()
			if ns.Moments.Moving() or Groups.Frame(1).moverArt:IsShown() then fail(scenario, "Done left the move up") end
			if Groups.placed[1].size ~= 70 then fail(scenario, "Done did not keep the new size") end
			-- Any other Move control: every tool from the start.
			ns.addon:HandleSlash("unlock")
			if not bar.grid:IsShown() or bar.size:IsShown() then fail(scenario, "the buff prompt's move has the row's short bar") end
			ns.PromptMove.Finish()
		end
	end
	done()
end
