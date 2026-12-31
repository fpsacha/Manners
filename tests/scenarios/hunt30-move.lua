-- Moving the prompt (hunt 30). The switch for it was a small checkbox, second
-- on the Look page, and people did not find it. Now Move the prompt is a button
-- on Home, beside Show a sample (general.moveToggle, Options/Shared.lua's
-- MoveControl, Options/Window/Layout.lua's general.press section), and the
-- first thing on Look, with the ready-made places beside it
-- (appearance.move); Lock position is no longer drawn, the button reads the
-- same lock. Pressed while locked it unlocks exactly as /manners unlock does,
-- ends a preview that would hide "Drag to move", and takes the window out of
-- the way of the prompt; while unlocked it reads Lock it and locks. /manners
-- move is another word for unlock. The unlocked prompt's second line says what
-- happens next instead of warning in red, and its tooltip keeps the warning.
--
-- Every scenario name starts with "hunt30-move:" so the mutations in
-- tests/mutations/hunt30-move.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load

local function said()
	return table.concat(Mock.printed, "\n")
end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

-- Home's buttons: the row of a control of the page, which is open.
local function homeButton(ns, UI, path)
	ns.OpenOptions("general", true)
	local row = UI.RowFor(path)
	return row and row.button or nil
end

local function label(button)
	return button and button.label and button.label:GetText() or nil
end

-- One session as `class` (a mage), the lifecycle driven and the slate clean,
-- with body(ns, UI) run and the fight and the snooze put away however it
-- ends.
local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	local ns = load(scenario)
	if not ns then return end
	local ok, err = pcall(function()
		H.freshPrompt(ns, scenario)
		ns.Guard("probe", ns.ProbeCapabilities)
		Mock.printed = {}
		body(ns, ns.WindowUI)
		noErrors(scenario, ns)
	end)
	Mock.inCombat = false
	ns.StopSnooze(true)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ Home
-- Beside Show a sample, on Home: Move the prompt unlocks the prompt. While
-- it is unlocked the button is not there, and Lock it takes its place (the
-- status strip's, and the card's when nothing is on the prompt).
-- The window steps out of the prompt's way when there is a prompt to drag.
do
	local scenario = "hunt30-move: Home's Move the prompt button unlocks, and is replaced by Lock it while unlocked"
	with(scenario, "MAGE", function(ns, UI)
		local p = ns.db.profile.prompt
		if not H.placedOn(ns, "general.moveToggle") then
			fail(scenario, "Home does not place general.moveToggle")
		end
		if (ns.WindowLayout.header or {}).move then
			fail(scenario, "the window's header still places Move")
		end
		local move = homeButton(ns, UI, "general.moveToggle")
		if not (move and move:IsShown()) then
			fail(scenario, "there is no Move the prompt button on Home")
		end
		if not move then return end
		if label(move) ~= "Move" then
			fail(scenario, "locked, Home's button reads " .. tostring(label(move)))
		end
		if not (move:IsEnabled()) then fail(scenario, "Move is greyed out while no fight is on") end

		press(move)
		if p.locked ~= false then fail(scenario, "pressing Move the prompt left the prompt locked") end
		-- Its bar says how it ends; chat would name another way.
		if said() ~= "" then fail(scenario, "Move the prompt wrote in chat: " .. said()) end
		if ns.OptionsOpen() then
			fail(scenario, "the options window stayed up over the prompt it was asked to move")
		end

		-- Done ends the move: locked, and the window back on the page it was opened from.
		if not ns.PromptMove.Active() then fail(scenario, "pressing Move opened no move mode") end
		ns.Mover.BarPart("done"):GetScript("OnClick")()
		if p.locked ~= true then fail(scenario, "Done left the prompt unlocked") end
		if not (ns.OptionsOpen() and UI.page == "general") then
			fail(scenario, "Done did not bring the options back on the page the move was opened from: " .. tostring(UI.page))
		end
		if label(homeButton(ns, UI, "general.moveToggle")) ~= "Move" then
			fail(scenario, "after Done, Home's button reads " .. tostring(label(homeButton(ns, UI, "general.moveToggle"))))
		end

		-- Look's old Lock position switch is a Move button now.
		local locked = ns.optionsTable.args.appearance.args.locked
		if not (locked and locked.type == "execute" and locked.name == "Move") then
			fail(scenario, "Look's Unlock switch is not a Move button")
		end
	end)
end

-- Show a sample and Move stand together at the right of their line on Home,
-- the note about what waits at the left, each button wide enough for its words.
do
	local scenario = "hunt30-move: Home's buttons sit in a row at the right, Show a sample left of Move"
	with(scenario, "MAGE", function(ns, UI)
		local preview = homeButton(ns, UI, "general.previewStart")
		local move = homeButton(ns, UI, "general.moveToggle")
		local function span(path)
			local w = UI.Where(path)
			local e = w and w.e
			if not (e and e.row and e.x) then return nil end
			return e.x, e.x + e.row.frame:GetWidth(), e.y
		end
		local a0, a1, ay = span("general.previewStart")
		local b0, b1, by = span("general.moveToggle")
		if not (a0 and b0) then
			fail(scenario, "SKIPPED -- a button has no place")
		elseif not (a1 <= b0) then
			fail(scenario, ("Home's buttons overlap or are out of order: Show a sample %d-%d, Move %d-%d"):format(a0, a1, b0, b1))
		elseif ay ~= by then
			fail(scenario, ("Home's buttons are not on one line: %s and %s"):format(tostring(ay), tostring(by)))
		elseif a0 < 300 then
			fail(scenario, "the buttons are not at the right of the page: the first starts at " .. a0)
		end
		if UI.Measure(ns.L["Move"]) + 12 > move:GetWidth() then
			fail(scenario, ("the button is %d wide, too narrow for %q"):format(move:GetWidth(), ns.L["Move"]))
		end
	end)
end

-- ------------------------------------------------------------------ on screen
-- Unlocking has to leave a prompt on screen to drag, not a mock-up of one: a
-- preview running (the window starts one on Look) would stand where "Drag to
-- move" goes, so unlocking ends it, without a line of its own, and opening Look
-- does not start another over an unlocked prompt.
do
	local scenario = "hunt30-move: unlocking leaves the prompt on screen to drag, a preview out of its way"
	with(scenario, "MAGE", function(ns, UI)
		local R = ns.Prompt.regions
		-- Opening onto Look starts a preview, which ends without a line whoever
		-- ends it; one started by hand says when it ends, so that is the one here.
		ns.OpenOptions("appearance", true)
		if ns.Prompt:InTest() then ns.Prompt:ExitTest(nil, true) end
		ns.Prompt:ToggleTest()
		local move = homeButton(ns, UI, "general.moveToggle")
		if not ns.Prompt:InTest() then
			fail(scenario, "SKIPPED -- the preview did not start")
			return
		end
		Mock.printed = {}
		press(move)
		if ns.Prompt:InTest() then
			fail(scenario, "the preview stayed over the prompt Move the prompt unlocked")
		end
		if said():find("preview off", 1, true) then
			fail(scenario, "ending the preview for a move said so as well: " .. said())
		end
		ns.addon:Tick()
		if not ns.Prompt:GetButton():IsShown() then
			fail(scenario, "the unlocked prompt is not on screen to be dragged")
		end
		if not tostring(R.nameText:GetText()):find("Arthas", 1, true) then
			fail(scenario, "the unlocked prompt's first line reads " .. tostring(R.nameText:GetText()))
		end
		-- Look opened again, over an unlocked prompt: no preview started on it.
		ns.OpenOptions("appearance", true)
		ns.OpenOptions("who", true)
		ns.OpenOptions("appearance")
		if ns.Prompt:InTest() then
			fail(scenario, "opening Look started a preview over the unlocked prompt")
		end
		-- Show a sample still asks for one, which is its job.
		ns.addon:HandleSlash("lock")
		ns.OpenOptions("appearance", true)
		ns.OpenOptions("who", true)
		ns.OpenOptions("appearance")
		if not ns.Prompt:InTest() then
			fail(scenario, "SKIPPED -- opening Look no longer starts a preview over a locked prompt")
		end
		ns.Prompt:ExitTest()
	end)
end

-- ------------------------------------------------------------------ a fight
-- The client will not move the secure prompt in a fight: the button is greyed
-- out in the minimap menu's words, a press that gets through anyway does
-- nothing, and Lock it is not refused (a locked prompt is the one that casts).
do
	local scenario = "hunt30-move: Move the prompt is refused in a fight, and says why"
	with(scenario, "MAGE", function(ns, UI)
		local B = ns.WindowBind
		local p = ns.db.profile.prompt
		ns.OpenOptions("general", true)
		local move = homeButton(ns, UI, "general.moveToggle")
		if not move then
			fail(scenario, "SKIPPED -- no Move the prompt button")
			return
		end
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		local item = B.Item("general.moveToggle", nil, UI.ctx)
		if not B.Disabled(item) or move:IsEnabled() then
			fail(scenario, "Move the prompt can be pressed in a fight")
		end
		press(move)
		local def = ns.optionsTable.args.general.args.moveToggle
		def.func({ "moveToggle" })
		if p.locked ~= true then fail(scenario, "a press in a fight unlocked the prompt") end
		if said():find("unlocked", 1, true) then
			fail(scenario, "a press in a fight said the prompt was unlocked: " .. said())
		end
		-- The tooltip says why, in the words the minimap menu already uses.
		Mock.tooltip = {}
		local enter = move:GetScript("OnEnter")
		if enter then enter(move) end
		-- ...a second into the hover.
		Mock.runTimers(2)
		local tip = table.concat(Mock.tooltip or {}, "\n")
		if not tip:find("cannot be moved or changed during a fight", 1, true) then
			fail(scenario, "the button's tooltip does not say why in a fight: " .. tip)
		end
		for _, option in ipairs({ def, ns.optionsTable.args.appearance.args.move }) do
			if not option.disabled({}) then fail(scenario, "the model's button is live in a fight") end
		end

		Mock.inCombat = false
		ns.RefreshOptionsDisplay()
		if not move:IsEnabled() then fail(scenario, "Move the prompt stayed greyed out after the fight") end
	end)
end

-- ------------------------------------------------------------------ the words
-- Every way into unlocking says the same thing: the line /manners unlock prints
-- is the line the button prints, with the addon on, off and snoozed. Off, there
-- is no prompt to drag and the window stays, with the switch in its header.
for _, case in ipairs({ "on", "off", "snoozed" }) do
	local scenario = "hunt30-move: Move the prompt says what /manners unlock says (" .. case .. ")"
	with(scenario, "MAGE", function(ns, UI)
		local p = ns.db.profile.prompt
		if case == "off" then
			ns.addon:HandleSlash("off")
		elseif case == "snoozed" then
			ns.addon:HandleSlash("snooze 5")
		end
		Mock.printed = {}
		ns.addon:HandleSlash("unlock")
		local viaSlash = said()
		ns.addon:HandleSlash("lock")
		ns.OpenOptions("general", true)
		Mock.printed = {}
		press(homeButton(ns, UI, "general.moveToggle"))
		local viaButton = said()
		if p.locked ~= false then fail(scenario, "the button left the prompt locked") end
		if viaSlash == "" then
			fail(scenario, "SKIPPED -- /manners unlock said nothing")
		elseif case ~= "off" then
			if viaButton ~= "" or not ns.PromptMove.Active() then fail(scenario, "with the move screen there, the button said " .. viaButton) end
		elseif viaButton ~= viaSlash then
			fail(scenario, ("the button said %q where /manners unlock says %q"):format(viaButton, viaSlash))
		end
		if case == "off" then
			if not viaButton:find("no prompt to drag", 1, true) then
				fail(scenario, "switched off, the button did not say there is nothing to drag: " .. viaButton)
			end
			if not ns.OptionsOpen() then
				fail(scenario, "switched off, the window shut, with its switch in the header")
			end
		elseif ns.OptionsOpen() then
			fail(scenario, "the window stayed up over the prompt it was asked to move (" .. case .. ")")
		end
		ns.addon:HandleSlash("on")
	end)
end

-- ------------------------------------------------------------------ Look
-- The control is on the stage pinned over the page's tabs, in view whatever tab is
-- open, and the page draws it nowhere else: neither it nor Lock position, which is
-- the same lock. The places lead Size and place, the map of them after the list.
do
	local scenario = "hunt30-move: Move stands over Look's tabs, once, and the places lead Size and place"
	with(scenario, "MAGE", function(ns, UI)
		local list, sections = H.pagePaths(ns, "appearance")
		list = list or {}
		while list[1] and sections[list[1]].key ~= "appearance.where" do table.remove(list, 1) end
		if list[1] ~= "appearance.posPreset" or list[2] ~= "appearance.screenMap" then
			fail(scenario, ("Look's place section begins %s, %s"):format(tostring(list[1]), tostring(list[2])))
		end
		for _, path in ipairs({ "appearance.move", "appearance.locked" }) do
			if H.placedOn(ns, path) then
				fail(scenario, path .. " is drawn on a page, under a button that is the same switch")
			end
			if not (ns.WindowLayout.unplaced or {})[path] then
				fail(scenario, path .. " is drawn on no page and is not said to be")
			end
		end
		ns.OpenOptions("appearance", true)
		local stage = ns.WindowStage.Frame()
		for _, sub in ipairs(UI.SubsShown("appearance")) do
			UI.ShowSub("appearance", sub.key)
			if not (stage:IsShown() and stage.move:IsShown() and stage.move:IsEnabled()) then
				fail(scenario, "no Move over the tab " .. sub.key)
			end
		end
		if label(stage.move) ~= "Move" then fail(scenario, "the button reads " .. tostring(label(stage.move))) end

		-- It is the same control as Home's: pressed, it opens the one move mode and
		-- the window steps aside; Done locks and brings the window back on Look.
		press(stage.move)
		if ns.db.profile.prompt.locked ~= false then fail(scenario, "pressing the button did not unlock") end
		if not ns.PromptMove.Active() then fail(scenario, "pressing the button opened no move mode") return end
		ns.Mover.BarPart("done"):GetScript("OnClick")()
		if ns.db.profile.prompt.locked ~= true then fail(scenario, "Done did not lock") end
		if not (ns.OptionsOpen() and UI.page == "appearance") then fail(scenario, "Done did not come back to Look") end
		ns.Prompt:ExitTest()

		-- The combat cards' own Move leads their page, a button as high as any other.
		ns.OpenOptions("combat", true)
		UI.Reveal("appearance.combatActionMove")
		local w = UI.Where("appearance.combatActionMove")
		local big = w and w.e.row and w.e.row.move
		if not (big and big:GetHeight() == 32 and big:GetWidth() == w.e.row.try:GetWidth()) then
			fail(scenario, "the combat card's Move is not as high as the others: " .. tostring(big and big:GetHeight()))
		end
	end)
end

-- ------------------------------------------------------------------ the model
-- In the fallback dialog the control is an ordinary button, there for a class
-- with a prompt only, and both of them are one definition.
do
	local scenario = "hunt30-move: the model has the control as an ordinary button, for a class with a prompt"
	with(scenario, "MAGE", function(ns)
		local p = ns.db.profile.prompt
		local general, look = ns.optionsTable.args.general.args.moveToggle, ns.optionsTable.args.appearance.args.move
		for _, option in ipairs({ general, look }) do
			if not (option and option.type == "execute") then
				fail(scenario, "the control is not an execute button")
				return
			end
			p.locked = true
			if option.name ~= "Move" then fail(scenario, "it reads " .. tostring(option.name)) end
			option.func({})
			if p.locked ~= false then fail(scenario, "the button did not open the move") end
			if not option.desc({}):find("The white outline is what will move", 1, true) then
				fail(scenario, "its tooltip reads " .. option.desc({}))
			end
			ns.addon:HandleSlash("lock")
			if option.hidden({}) then fail(scenario, "the control is hidden for a class with a prompt") end
		end
	end)
	scenario = "hunt30-move: a class with no prompt yet has the Move button too"
	with(scenario, "ROGUE", function(ns, UI)
		if ns.caps.hasClassBuffs then
			fail(scenario, "SKIPPED -- a rogue has class buffs here")
			return
		end
		local B = ns.WindowBind
		local item = B.Item("general.moveToggle", nil, UI.ctx)
		if not item or B.Hidden(item) then fail(scenario, "a rogue is not offered Move") end
		ns.OpenOptions("general", true)
		local gone = UI.RowFor("general.moveToggle")
		if not (gone and gone.frame:IsShown()) then
			fail(scenario, "Home has no Move for a rogue")
		end
	end)
end

-- ------------------------------------------------------------------ /manners move
-- Another word for unlock, in the help, with the same lines, and the open
-- window's button follows it.
do
	local scenario = "hunt30-move: /manners move unlocks the prompt as /manners unlock does"
	with(scenario, "MAGE", function(ns, UI)
		local p = ns.db.profile.prompt
		local listed
		for _, command in ipairs(ns.COMMANDS or {}) do
			if command.word == "move" then listed = command end
		end
		if not (listed and listed.group == "setup") then
			fail(scenario, "/manners move is not among the commands in Setting it up")
		end
		Mock.printed = {}
		ns.addon:HandleSlash("help")
		if not said():find("/manners move|r", 1, true) then
			fail(scenario, "the help does not list /manners move")
		end
		Mock.printed = {}
		ns.addon:HandleSlash("unlock")
		local viaUnlock = said()
		ns.addon:HandleSlash("lock")
		ns.OpenOptions("general", true)
		Mock.printed = {}
		ns.addon:HandleSlash("move")
		if p.locked ~= false then fail(scenario, "/manners move left the prompt locked") end
		if said() ~= "" or viaUnlock == "" then
			fail(scenario, ("/manners move said %q over the move screen, /manners unlock %q"):format(said(), viaUnlock))
		end
		local open = UI.RowFor("general.moveToggle")
		if label(open and open.button) ~= "Move" then
			fail(scenario, "the open window's button reads " .. tostring(label(open and open.button)))
		end
		-- In a fight too: the same line, the setting written, nothing moved.
		ns.addon:HandleSlash("lock")
		Mock.inCombat = true
		Mock.printed = {}
		ns.addon:HandleSlash("unlock")
		local fightUnlock = said()
		ns.addon:HandleSlash("lock")
		Mock.printed = {}
		ns.addon:HandleSlash("move")
		if said() ~= fightUnlock or not fightUnlock:find("once this fight ends", 1, true) then
			fail(scenario, ("in a fight /manners move said %q where /manners unlock says %q"):format(said(), fightUnlock))
		end
		Mock.inCombat = false
		ns.addon:HandleSlash("lock")
		-- A preview over the prompt is ended for it, as for the button.
		ns.Prompt:ToggleTest()
		Mock.printed = {}
		ns.addon:HandleSlash("move")
		if ns.Prompt:InTest() or said():find("preview off", 1, true) then
			fail(scenario, "/manners move left the preview up or announced ending it: " .. said())
		end
	end)
end

-- ------------------------------------------------------------------ the prompt
-- Unlocked for the game's Edit Mode (in the move screen a sample stands on it), the prompt's second line says what happens next, in the look's own
-- colour rather than a red warning, in the built-in looks and the three that
-- draw their lines themselves; the warning is its tooltip's, which stays up
-- while there is something to drag.
-- Edit Mode opened or closed, as the game says it.
local function editMode(ns, event)
	local registry, edit = rawget(_G, "EventRegistry"), rawget(_G, "C_EditMode")
	if not ns.heardEdit then
		ns.heardEdit = {}
		rawset(_G, "EventRegistry", { RegisterCallback = function(_, name, fn) ns.heardEdit[name] = fn end })
		rawset(_G, "C_EditMode", {})
		ns.WatchEditMode()
	end
	ns.heardEdit[event]()
	rawset(_G, "EventRegistry", registry)
	rawset(_G, "C_EditMode", edit)
end

local LOOKS = { "glass", "framed", "minimal", "luxe", "toast", "arcane", "ribbon", "letter", "leather", "forge" }

for _, look in ipairs(LOOKS) do
	local scenario = "hunt30-move: the unlocked prompt says what happens next (" .. look .. ")"
	with(scenario, "MAGE", function(ns)
		local p, R = ns.db.profile.prompt, ns.Prompt.regions
		p.style = look
		editMode(ns, "EditMode.Enter")
		ns.addon:Tick()
		local name, sub = tostring(R.nameText:GetText()), tostring(R.subText:GetText())
		if not name:find("Drag to move", 1, true) then fail(scenario, "the first line reads " .. name) end
		-- Read as the eye does: a look that sets its second line in capitals,
		-- letter-spaced or not, still says it.
		if not sub:lower():gsub("%s+", ""):find("itlockswheneditmodecloses", 1, true) then
			fail(scenario, "the second line reads " .. sub)
		end
		if sub:find("not buffing", 1, true) or sub:lower():find("|cffff8080", 1, true) then
			fail(scenario, "the second line is still the red warning: " .. sub)
		end
		-- Locked again, the person comes back and the line goes.
		editMode(ns, "EditMode.Exit")
		ns.addon:Tick()
		if tostring(R.subText:GetText()):find("It locks when", 1, true) then
			fail(scenario, "the second line stayed after locking")
		end
	end)
end

do
	local scenario = "hunt30-move: the unlocked prompt's tooltip keeps the warning while there is something to drag"
	with(scenario, "MAGE", function(ns)
		local button = ns.Prompt:GetButton()
		local owner
		local realSetOwner, realIsOwned, realHide = GameTooltip.SetOwner, GameTooltip.IsOwned, GameTooltip.Hide
		GameTooltip.SetOwner = function(_, frame) owner = frame Mock.tooltip = {} end
		GameTooltip.IsOwned = function(_, frame) return owner ~= nil and owner == frame end
		GameTooltip.Hide = function() owner = nil end
		local ok, err = pcall(function()
			local function tip() return table.concat(Mock.tooltip or {}, "\n") end
			local function tick() button.scripts.OnUpdate(button, 0.3) end
			-- Locked with nobody on it: nothing to say.
			Mock.tooltip = {}
			button.scripts.OnEnter(button)
			if GameTooltip:IsOwned(button) then
				fail(scenario, "a locked prompt with nobody on it has a tooltip: " .. tip())
			end
			editMode(ns, "EditMode.Enter")
			ns.addon:Tick()
			button.scripts.OnEnter(button)
			for _, want in ipairs({ "Drag to move", "It locks when Edit Mode closes", "not buffing while unlocked" }) do
				if not tip():find(want, 1, true) then
					fail(scenario, ("the tooltip does not say %q: %s"):format(want, (tip():gsub("\n", " / "))))
				end
			end
			tick()
			if not GameTooltip:IsOwned(button) then
				fail(scenario, "the tooltip went at the next check, with the prompt still up to be dragged")
			end
			-- Locked, it goes: what the button describes now is whoever it is armed
			-- at (a mage's own buff), not a drag.
			editMode(ns, "EditMode.Exit")
			ns.addon:Tick()
			tick()
			if tip():find("Drag to move", 1, true) or tip():find("not buffing while unlocked", 1, true) then
				fail(scenario, "the drag tooltip stayed up over a locked prompt: " .. (tip():gsub("\n", " / ")))
			end
			-- Switched off or in a preview the panel is not up to be dragged.
			editMode(ns, "EditMode.Enter")
			ns.addon:HandleSlash("off")
			button.scripts.OnEnter(button)
			if GameTooltip:IsOwned(button) then
				fail(scenario, "the drag tooltip is up while the addon is off")
			end
			-- Switching off locks it as well (Prompt/Move.lua), so the same for a
			-- profile that comes in off and unlocked, from before it did.
			ns.db.profile.enabled, ns.db.profile.prompt.locked = false, false
			button.scripts.OnEnter(button)
			if GameTooltip:IsOwned(button) then
				fail(scenario, "the drag tooltip is up on a profile that is off and unlocked")
			end
		end)
		GameTooltip.SetOwner, GameTooltip.IsOwned, GameTooltip.Hide = realSetOwner, realIsOwned, realHide
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end)
end
