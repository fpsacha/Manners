-- The one move screen's coming and going (Prompt/Move.lua's PromptMove, Modules/Combat/
-- Placement.lua): every Move control opens the same one, with everything Manners shows in it;
-- nothing locks on a mouse release; Done and Escape lock everything and bring the options
-- window back on the page it was opened from; a fight's start closes it with everything
-- kept, and it comes back after the fight. What the hand does in it is move-editor.lua's.
--
-- Every scenario name starts with "move-mode:" so the mutations in
-- tests/mutations/move-mode.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local Hand = dofile(dir .. "/tests/hand.lua")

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
		-- Where a client has no Shield Bash, any two actions of a warrior.
		if not (pummel and bash) then
			Mock.knownSpells = setmetatable({}, { __index = function() return true end })
			local named = ns.SpellNameFor
			ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			ns.SpellNameFor = named
			pummel, bash = ns.caps.moments.list[1], ns.caps.moments.list[2]
		end
		if not (pummel and bash) then fail(scenario, "SKIPPED -- no two actions were learned") return nil end
		m[pummel.row.key], m[bash.row.key] = true, true
	end
	m.places = nil
	m.moveSnap = false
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
		local w = Hand(ns)
		if not ns.PromptMove.Active() then fail(scenario, "Begin opened no move screen") end
		local ax, ay = onScreen(ns, a)
		local bx, by = onScreen(ns, b)
		w.hold(-400, -300, -280, -300)
		-- Held, the prompt is where the hand has it, whatever repaints its style meanwhile.
		ns.Prompt:ApplyStyle()
		local at = prompt.points[#prompt.points]
		if at[2] ~= UIParent or at[4] ~= -280 or at[5] ~= -300 then fail(scenario, "the prompt does not follow the hand: " .. tostring(at[4]) .. ", " .. tostring(at[5])) end
		w.up()
		ns.addon:Tick()
		local ax2, ay2 = onScreen(ns, a)
		local bx2, by2 = onScreen(ns, b)
		if math.abs(ax2 - ax) > 0.01 or math.abs(ay2 - ay) > 0.01 or math.abs(bx2 - bx) > 0.01 or math.abs(by2 - by) > 0.01 then
			fail(scenario, ("a card moved with the prompt: %s, %s -> %s, %s"):format(ax, ay, ax2, ay2))
		end
		if p.point ~= "CENTER" or p.x ~= -280 or p.y ~= -300 then fail(scenario, "the prompt was not moved: " .. tostring(p.x) .. ", " .. tostring(p.y)) end
		if p.locked ~= false then fail(scenario, "moving the prompt locked it") end
		at = ns.Moments.Groups.Frame(1).points[1]
		if not (at and at[2] == UIParent) then fail(scenario, "the row hangs on the prompt, not on the screen") end
		ns.addon:HandleSlash("lock")
	end
	done()
end

do
	local scenario = "move-mode: everything Manners shows is in it at once, as in the game, with nothing armed"
	local ns, a, _, p, prompt = ready(scenario, { forsaken = true })
	if ns then
		ns.BreakFree:Refresh()
		ns.addon:HandleSlash("unlock")
		local M, G = ns.Mover, ns.Moments.Groups
		if not (ns.PromptMove.Active() and M.Glass():IsShown() and M.Dim():IsShown() and M.Bar():IsShown()) then fail(scenario, "unlocking the prompt opened no screen") end
		if not (M.Glass():IsMouseEnabled() and M.Keys():IsShown() and M.Keys():IsKeyboardEnabled()) then fail(scenario, "it takes no mouse or no keys") end
		local ids = {}
		for _, piece in ipairs(M.Pieces()) do ids[#ids + 1] = piece.id end
		if #ids ~= 2 or ids[1] ~= "prompt" then fail(scenario, "its pieces are " .. table.concat(ids, " ")) end
		if G.Of("@breakfree") ~= 1 or #G.placed[1].keys ~= 3 then fail(scenario, "break free is not one of the cards") end
		-- Lit, gold and with a word; no name, no PREVIEW, no Drag to move.
		if a.face:GetAlpha() ~= 1 or not a.word:IsShown() or not a.button:IsShown() then fail(scenario, "a card is not lit") end
		local name = tostring(ns.Prompt.regions.nameText:GetText())
		if name:find("PREVIEW", 1, true) or name:find("Drag", 1, true) or not name:find("Arthas", 1, true) then fail(scenario, "the prompt reads " .. name) end
		if prompt:GetAttribute("macrotext1") or a.button:GetAttribute("macrotext1") then fail(scenario, "a macro is on a button") end
		-- Break free's own button stays away: its picture stands there.
		local face = ns.Moments.Move.FaceOf("@breakfree")
		if ns.BreakFree:Button():IsShown() then fail(scenario, "the secure button itself is up out of a fight") end
		if not (face and face:IsShown() and face:GetWidth() == G.at["@breakfree"].cell) then fail(scenario, "its picture is not there, as big as its card") end
		ns.db.profile.moments.row.frame = "neon"
		ns.Moments.Place()
		if not face.look.art.shot:IsShown() or face.look.art.gold:IsShown() then fail(scenario, "it does not wear the cards' frame") end
		ns.addon:HandleSlash("lock")
		if ns.PromptMove.Active() or M.Glass():IsShown() or M.Bar():IsShown() or M.Keys():IsShown() or M.Keys():IsKeyboardEnabled() or face:IsShown() then
			fail(scenario, "locking the prompt left some of it up")
		end
		for _ = 1, 4 do M.Dim():GetScript("OnUpdate")(M.Dim(), 0.1) if not M.Dim():GetScript("OnUpdate") then break end end
		if M.Dim():IsShown() then fail(scenario, "the game stays dimmed") end
	end
	done()
end

do
	local scenario = "move-mode: the one mode is opened by every Move and Done brings the options back on that page"
	local ns, _, _, p = ready(scenario)
	if ns then
		local PM, M = ns.PromptMove, ns.Mover
		local w
		ns.OpenOptions("combat", true)
		if not ns.OptionsOpen() then fail(scenario, "SKIPPED -- the window did not open") return end
		H.findOption(ns.optionsTable, "combatActionMove").func()
		w = Hand(ns)
		if ns.OptionsOpen() then fail(scenario, "the options window stayed over the move") end
		if not (PM.Active() and ns.Moments.Moving() and p.locked == false) then fail(scenario, "the Fight page's Move opened no move screen") end
		-- Nothing chosen: the bar is about all cards.
		if M.Chosen() or not w.bar():find("all ", 1, true) then fail(scenario, "from the Fight page the bar is not about the cards") end
		w.press("done")
		if not (ns.OptionsOpen() and ns.OptionsTab() == "combat") then
			fail(scenario, "Done did not bring the options back on the Fight page: " .. tostring(ns.OptionsTab()))
		end
		if p.locked ~= true or PM.Active() or ns.Moments.Previewing() then fail(scenario, "Done left something up or unlocked") end
		-- From Look the prompt is chosen; ended with Escape (nothing chosen first): back on Look.
		ns.OpenOptions("appearance", true)
		ns.OptionsPage.MoveControl(1).func()
		if not PM.Active() or ns.OptionsOpen() then fail(scenario, "Look's Move did not open the same mode") end
		if (M.Chosen() or {}).id ~= "prompt" then fail(scenario, "from Look the prompt is not chosen") end
		w.key("ESCAPE")
		w.key("ESCAPE")
		if not (ns.OptionsOpen() and ns.OptionsTab() == "appearance" and p.locked == true) then
			fail(scenario, "Escape did not lock and return to Look: " .. tostring(ns.OptionsTab()))
		end
		ns.CloseOptions()
		-- From a slash command no window was open, so none comes back.
		ns.addon:HandleSlash("move")
		if not PM.Active() then fail(scenario, "/manners move opened no mode") end
		w.press("done")
		if ns.OptionsOpen() then fail(scenario, "Done opened a window nobody had open") end
		-- The cards' own button is its end too.
		ns.Moments.ToggleMove()
		if not PM.Active() then fail(scenario, "the cards' Move opened nothing") end
		ns.Moments.ToggleMove()
		if PM.Active() or p.locked ~= true then fail(scenario, "the cards' Move did not end it") end
	end
	done()
end

do
	local scenario = "move-mode: a fight in the middle of a drag keeps what the hand has, closes, and it comes back with its undo"
	local ns, a, _, p, prompt = ready(scenario)
	if ns then
		local M, G = ns.Mover, ns.Moments.Groups
		ns.OpenOptions("combat", true)
		ns.PromptMove.Begin()
		local w = Hand(ns)
		local key = a.row.key
		local x, y = w.card(key)
		w.drag(x, y, x, y + 300)
		w.hold(x, y + 300, x + 150, y + 350)
		Mock.printed = {}
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		if ns.PromptMove.Active() or M.Held() or ns.Moments.Previewing() then fail(scenario, "a fight left the screen or the drag up") end
		if p.locked ~= true then fail(scenario, "a fight left the prompt unlocked") end
		if math.abs(w.card(key) - x - 150) > 0.2 then fail(scenario, "what was held is not where the hand had it") end
		local _, told = table.concat(Mock.printed, "\n"):gsub("A fight began. Everything you placed is kept.", "")
		if told ~= 1 then fail(scenario, "the fight ended it and it was said " .. told .. " times") end
		-- The pull's own repaint, still before the lockdown, does not open it again.
		ns.Prompt:ApplyStyle()
		if M.IsOpen() then fail(scenario, "the pull's repaint opened it again") end
		local keys = M.Keys()
		if keys:IsShown() or keys:IsKeyboardEnabled() or M.Glass():IsShown() or M.Bar():IsShown() then fail(scenario, "the keys, the glass or the bar stay into the fight") end
		-- The lockdown: nothing is written, no key is taken, nothing opens.
		Mock.inCombat = true
		local writes = 0
		for _, f in ipairs({ prompt, a.button, G.Frame(1) }) do
			for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetFrameStrata" }) do
				local was = f[name]
				f[name] = function(...) if Mock.inCombat then writes = writes + 1 end return was(...) end
			end
		end
		local taken = 0
		keys.SetPropagateKeyboardInput = function() taken = taken + 1 end
		M.KeyDown(keys, "RIGHT")
		M.KeyDown(keys, "ESCAPE")
		w.down(0, 0)
		M.Undo()
		ns.Prompt:ApplyStyle()
		ns.PromptMove.Begin()
		Mock.advance(1)
		Mock.runTimers(1)
		if writes > 0 or taken > 0 or M.IsOpen() then fail(scenario, ("in the fight: %d writes, %d keys, open %s"):format(writes, taken, tostring(M.IsOpen()))) end
		-- Over: up again by itself, the thing where it was, its steps with it.
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		if M.IsOpen() then fail(scenario, "it is back before everything heard that the fight is over") end
		Mock.advance(1)
		Mock.runTimers(1)
		if not (ns.PromptMove.Active() and ns.Moments.Moving()) then
			fail(scenario, "it did not come back after the fight")
		else
			if (M.Chosen() or {}).group ~= G.Of(key) then fail(scenario, "what was chosen is not chosen any more") end
			M.Undo()
			M.Undo()
			if math.abs(w.card(key) - x) > 0.2 or math.abs(select(2, w.card(key)) - y) > 0.2 or M.CanUndo() then fail(scenario, "its steps of undo did not come with it") end
			w.press("done")
			if not (ns.OptionsOpen() and ns.OptionsTab() == "combat") then fail(scenario, "Done after the fight does not go back to the page it was begun from") end
		end
	end
	done()
end

do
	local scenario = "move-mode: a fight does not bring it back where the player went another way, nor speaks of it unasked"
	local ns, _, _, p = ready(scenario)
	if ns then
		local M = ns.Mover
		local function fight(meanwhile)
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
			if meanwhile then meanwhile() end
			Mock.advance(1)
			Mock.runTimers(1)
		end
		Mock.printed = {}
		fight()
		if M.IsOpen() then fail(scenario, "an ordinary fight opened it") end
		if table.concat(Mock.printed, "\n"):find("Everything you placed", 1, true) then fail(scenario, "an ordinary pull spoke of moving") end
		ns.PromptMove.Begin()
		fight(function() ns.OpenOptions("general", true) end)
		if M.IsOpen() then fail(scenario, "it came back over the options window") end
		ns.CloseOptions()
		fight()
		if M.IsOpen() then fail(scenario, "it came back after a later fight") end
		ns.PromptMove.Begin()
		fight(function() ns.db.profile.enabled = false end)
		if M.IsOpen() or p.locked ~= true then fail(scenario, "it came back with Manners off") end
	end
	done()
end

do
	local scenario = "move-mode: with no combat card on, break free is in it, and a drop of the prompt keeps it up"
	local ns, _, _, p = ready(scenario, { forsaken = true, noCards = true })
	if ns then
		ns.BreakFree:Refresh()
		ns.PromptMove.Begin()
		local w, M = Hand(ns), ns.Mover
		if not M.Find("g:@breakfree") then fail(scenario, "break free is not in it with no card on") end
		w.drag(-400, -300, -300, -300)
		if not (ns.PromptMove.Active() and M.Find("g:@breakfree") and M.Find("prompt")) then fail(scenario, "a drop of the prompt closed it") end
		if p.x ~= -300 then fail(scenario, "the prompt is at " .. tostring(p.x)) end
		w.press("done")
	end
	done()
end

do
	local scenario = "move-mode: with Manners: Combat off the prompt still moves"
	Mock.reset()
	Mock.class = "MAGE"
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario, true)
	if ns then
		drive(scenario, ns)
		if ns.Moments then fail(scenario, "SKIPPED -- the combat module loaded") end
		local p = ns.db.profile.prompt
		ns.Prompt:GetButton().GetCenter = function() return p.point == "CENTER" and 1000 + p.x or 600, p.point == "CENTER" and 400 + p.y or 100 end
		ns.addon:HandleSlash("unlock")
		local w = Hand(ns)
		if w.bar() ~= "snap done" then fail(scenario, "the bar has " .. w.bar()) end
		w.drag(-400, -300, -399, -250)
		if p.y ~= -250 then fail(scenario, "the prompt was not moved: " .. tostring(p.y)) end
		w.key("RIGHT")
		if p.x ~= -398 then fail(scenario, "an arrow did not nudge it: " .. tostring(p.x)) end
		w.press("done")
		if p.locked ~= true or ns.Mover.IsOpen() then fail(scenario, "Done did not lock without the combat module") end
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
		ns.Mover.Finish()
		if ns.OptionsOpen() then fail(scenario, "a later move reopened a page it was not begun from") end
	end
	done()
end

-- [second pass]
-- The prompt restyled under it (a nudge, its size): the cards stay in it, their own size.
do
	local scenario = "move-mode: a nudge or a new size of the buff prompt leaves the cards in it"
	local ns, a = ready(scenario)
	if ns then
		local PM, M = ns.PromptMove, ns.Mover
		PM.Begin()
		local before = a.placedSize[2]
		M.Nudge("prompt", 10, 0)
		ns.addon:Tick()
		if not (ns.Moments.Moving() and M.Find("g:" .. a.row.key)) then fail(scenario, "a nudge of the prompt took the cards out of it") end
		M.Grow("prompt", 10)
		ns.addon:Tick()
		if ns.db.profile.prompt.scale ~= 1.5 then fail(scenario, "SKIPPED -- the prompt's size is " .. tostring(ns.db.profile.prompt.scale)) end
		if not (ns.Moments.Moving() and PM.Active()) then fail(scenario, "a new size took the cards out of it") end
		if a.placedSize[2] ~= before then fail(scenario, ("the prompt half as big again, the card is %s high"):format(tostring(a.placedSize[2]))) end
		PM.Finish()
	end
	done()
end

for _, road in ipairs({ "/manners off", "the launcher", "Manners is on" }) do
	local scenario = "move-mode: switched off by " .. road .. ", the whole move goes with the prompt"
	local ns, _, _, p = ready(scenario, { forsaken = true })
	if ns then
		ns.BreakFree:Refresh()
		local PM, M = ns.PromptMove, ns.Mover
		PM.Begin()
		local face = ns.Moments.Move.FaceOf("@breakfree")
		if not (PM.Active() and face and face:IsShown()) then fail(scenario, "SKIPPED -- no move to end") done() return end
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
		if M.Bar():IsShown() or M.Glass():IsShown() then fail(scenario, "its bar or its glass is still up") end
		if M.Keys():IsShown() then fail(scenario, "it still takes the keys") end
		if face:IsShown() then fail(scenario, "break free's picture is still up") end
		if p.locked ~= true then fail(scenario, "the prompt was left unlocked, to be dragged at the next switch on") end
	end
	done()
end

do
	local scenario = "move-mode: a logout and the game's Edit Mode close it with everything kept"
	local realRegistry, realEdit = rawget(_G, "EventRegistry"), rawget(_G, "C_EditMode")
	local heard = {}
	rawset(_G, "EventRegistry", { RegisterCallback = function(_, event, fn) heard[event] = fn end })
	rawset(_G, "C_EditMode", {})
	local ns, _, _, p = ready(scenario)
	if ns then
		ns.PromptMove.Begin()
		ns.Mover.Nudge("prompt", 5, 0)
		if heard["EditMode.Enter"] then
			heard["EditMode.Enter"]()
			if ns.Mover.IsOpen() then fail(scenario, "it lies over the game's Edit Mode") end
			if ns.Moments.Previewing() then fail(scenario, "the cards stay up in the game's Edit Mode") end
			if p.locked ~= false or p.x ~= -395 then fail(scenario, "Edit Mode has not the prompt to move, or it went back") end
			heard["EditMode.Exit"]()
		else
			fail(scenario, "SKIPPED -- nothing listens for Edit Mode")
		end
		ns.PromptMove.Begin()
		ns.Mover.Nudge("prompt", 5, 0)
		ns.addon:SaveAtLogout()
		if p.locked ~= true or p.x ~= -390 then fail(scenario, "a logout leaves the prompt unlocked, or loses its place") end
	end
	rawset(_G, "EventRegistry", realRegistry)
	rawset(_G, "C_EditMode", realEdit)
	done()
end

do
	local scenario = "move-mode: from the first setup there is the prompt alone, one sentence and Done"
	local ns = ready(scenario)
	if ns then
		ns.FirstSetup.dragging = true
		ns.PromptMove.Begin(false, "prompt")
		local w = Hand(ns)
		if w.bar() ~= "place done" then fail(scenario, "the bar has " .. w.bar()) end
		if #ns.Mover.Pieces() ~= 1 or ns.Moments.Moving() then fail(scenario, "more than the prompt is up") end
		if not tostring(ns.Prompt.regions.nameText:GetText()):find("Anna", 1, true) then fail(scenario, "another person than the setup's stands on it") end
		ns.addon:HandleSlash("lock")
	end
	done()
end
