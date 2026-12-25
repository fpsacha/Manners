-- Hunt 41, the options window: a box with the cursor in it that writes its old
-- text back over a change made beside it, a look only tried under the pointer
-- that becomes the saved one, and three states the window does not let go of
-- (the grip, the colour picker, a mouse button past the fifth).

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function with(scenario, page, body)
	Mock.reset()
	Mock.class = "MAGE"
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		ns.SetMenuView("full")
		ns.OpenOptions(page, true)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function rowOf(scenario, UI, path)
	UI.Reveal(path)
	local row = UI.RowFor(path)
	if not (row and UI.RowShown(path)) then
		fail(scenario, "SKIPPED -- " .. path .. " is not on its page")
		return nil
	end
	return row
end

-- What a hand on the keyboard leaves in a box, told as the client tells it.
local function typed(box, text)
	Mock.type(box, text)
end

-- ------------------------------------------------------------------ the lines
do
	local scenario = "hunt41-win: a line set picked with the cursor in the box of lines is the one kept"
	with(scenario, "general", function(ns, UI, W)
		local SP = ns.db.profile.speech
		SP.enabled, SP.presetChoice, SP.phrases = true, "polite", ns.PhraseSetText("polite")
		UI.Refresh()
		local lines = rowOf(scenario, UI, "click.phrases")
		local set = lines and rowOf(scenario, UI, "click.preset")
		if not set then return end
		-- Clicked into, nothing typed.
		lines.box:SetFocus()
		W.Apply(set, "cheeky")
		if not W.Asking() then fail(scenario, "SKIPPED -- picking a set asks nothing") return end
		W.Asking().yes:Click()
		if SP.phrases ~= ns.PhraseSetText("cheeky") then fail(scenario, "SKIPPED -- the set was not loaded") end
		lines.box:ClearFocus()
		if SP.phrases ~= ns.PhraseSetText("cheeky") then
			fail(scenario, "leaving the box, where nothing was typed, put the old lines back over the set just picked")
		end
		-- Lines that were typed are still kept as the box is left.
		lines.box:SetFocus()
		typed(lines.box, "My own, {name}.")
		lines.box:ClearFocus()
		if SP.phrases ~= "My own, {name}." then fail(scenario, "lines typed in the box were not kept: " .. tostring(SP.phrases)) end
	end)
end

-- ------------------------------------------------------------------ a number
do
	local scenario = "hunt41-win: a number put back to its default stays there when its box lets go"
	with(scenario, "general", function(ns, UI, W)
		local P = ns.db.profile.prompt
		local row = rowOf(scenario, UI, "appearance.alpha")
		if not row then return end
		local want = ns.defaults.profile.prompt.alpha
		W.Apply(row, 0.5)
		UI.Refresh()
		if not (row.mark and row.mark:IsShown()) then fail(scenario, "SKIPPED -- a changed slider has no gold mark") return end
		row.box:SetFocus()
		row.mark:Click()
		if P.alpha ~= want then fail(scenario, "SKIPPED -- the mark did not put the default back") end
		row.box:ClearFocus()
		if P.alpha ~= want then
			fail(scenario, "the gold mark put back " .. tostring(want) .. ", and leaving the box set " .. tostring(P.alpha) .. " again")
		end
		-- The page's reset, the same way.
		W.Apply(row, 0.5)
		row.box:SetFocus()
		ns.OptionsPage.ResetPage("appearance")
		row.box:ClearFocus()
		if P.alpha ~= want then fail(scenario, "Reset this page was undone by leaving the box: " .. tostring(P.alpha)) end
		-- A number typed is still the setting as the box is left.
		row.box:SetFocus()
		typed(row.box, "70%")
		row.box:ClearFocus()
		if math.abs(P.alpha - 0.7) > 0.001 then fail(scenario, "a number typed was not kept: " .. tostring(P.alpha)) end
	end)
end

-- ------------------------------------------------------------------ a look tried
local function cardOf(row, key)
	for _, card in ipairs(row.cards or {}) do
		if card.key == key and card:IsShown() then return card end
	end
end

local function pointAt(scenario, ns, UI, key)
	local row = rowOf(scenario, UI, "appearance.style")
	local card = row and cardOf(row, key)
	if not card then
		fail(scenario, "SKIPPED -- no card for " .. key)
		return nil
	end
	card:GetScript("OnEnter")(card)
	if ns.db.profile.prompt.style ~= key then
		fail(scenario, "SKIPPED -- the pointer on " .. key .. " does not try it")
		return nil
	end
	return card
end

do
	local scenario = "hunt41-win: logging out with the pointer on the default look's card keeps the chosen look"
	with(scenario, "appearance", function(ns, UI)
		local P = ns.db.profile.prompt
		-- Another look than the default under the pointer: put back today.
		P.style = "frost"
		if not pointAt(scenario, ns, UI, "archmage") then return end
		Mock.logout()
		if ns.db.profile.prompt.style ~= "frost" then
			fail(scenario, "with the pointer on Archmage the look saved is " .. tostring(ns.db.profile.prompt.style))
		end
	end)
	with(scenario, "appearance", function(ns, UI)
		ns.db.profile.prompt.style = "frost"
		if not pointAt(scenario, ns, UI, ns.defaults.profile.prompt.style) then return end
		Mock.logout()
		if ns.db.profile.prompt.style ~= "frost" then
			fail(scenario, "Frost Mage was chosen, and the look saved is " .. tostring(ns.db.profile.prompt.style))
		end
	end)
end

do
	local scenario = "hunt41-win: a profile switched with the pointer on the default look's card keeps its chosen look"
	with(scenario, "appearance", function(ns, UI)
		ns.db.profile.prompt.style = "frost"
		local card = pointAt(scenario, ns, UI, ns.defaults.profile.prompt.style)
		if not card then return end
		-- What an automatic switch does on arriving somewhere.
		ns.db:SetProfile("Raid")
		card:GetScript("OnLeave")(card)
		ns.db:SetProfile("Default")
		if ns.db.profile.prompt.style ~= "frost" then
			fail(scenario, "back on the profile its look is " .. tostring(ns.db.profile.prompt.style) .. ", not the Frost Mage chosen")
		end
	end)
end

-- ------------------------------------------------------------------ the picker
do
	local scenario = "hunt41-win: Cancel in a colour picker left up over a profile switch leaves the new profile alone"
	with(scenario, "appearance", function(ns, UI, W)
		ns.db.profile.prompt.fontColor = { 1, 0, 0, 1 }
		local row = rowOf(scenario, UI, "appearance.fontColor")
		if not row then return end
		row.hit:Click()
		if not W.PickerUp() then fail(scenario, "SKIPPED -- the picker did not open") return end
		-- On its own profile Cancel puts back the colour it opened on.
		Mock.pickColour(0, 1, 0, 1)
		Mock.closeColour(false)
		if ns.db.profile.prompt.fontColor[1] ~= 1 then fail(scenario, "Cancel did not put the colour back") end
		row.hit:Click()
		ns.db:SetProfile("Raid")
		ns.db.profile.prompt.fontColor = { 0.2, 0.4, 0.6, 1 }
		if ColorPickerFrame:IsShown() then Mock.closeColour(false) end
		local c = ns.db.profile.prompt.fontColor
		if math.abs(c[1] - 0.2) > 0.001 then
			fail(scenario, ("Cancel wrote the other profile's colour here: %s, %s, %s"):format(tostring(c[1]), tostring(c[2]), tostring(c[3])))
		end
	end)
end

-- ------------------------------------------------------------------ the grip
do
	local scenario = "hunt41-win: a window shut while its grip is held fits the screen when it opens again"
	with(scenario, "general", function(ns, UI)
		local f, grip = UI.frame, UI.grip
		f.StartSizing = f.StartSizing or function() end
		local width = UIParent.GetWidth
		local function reopened(small)
			UIParent.GetWidth = function() return small and 800 or 1365 end
			ns.OpenOptions("general", true)
			local scale = UI.scale
			UIParent.GetWidth = width
			return scale
		end
		-- Let go before it is shut: refitted.
		grip:GetScript("OnMouseDown")(grip, "LeftButton")
		grip:GetScript("OnMouseUp")(grip, "LeftButton")
		UI.Close()
		if reopened(true) >= 0.99 then fail(scenario, "SKIPPED -- a narrower screen does not draw the window smaller") end
		UI.Close()
		reopened(false)
		-- Escape with the button still down: the grip never hears it come up.
		grip:GetScript("OnMouseDown")(grip, "LeftButton")
		UI.Close()
		local scale = reopened(true)
		if scale >= 0.99 then
			fail(scenario, "opened again on a screen 800 wide it is still drawn at " .. tostring(scale) .. ", past the edges")
		end
	end)
end

-- ------------------------------------------------------------------ the mouse
do
	local scenario = "hunt41-win: a mouse button past the fifth is taken as the key, as the game's own bindings take it"
	with(scenario, "general", function(ns, UI, W)
		local row = rowOf(scenario, UI, "general.bindKey")
		if not row then return end
		local click = row.button:GetScript("OnClick")
		click(row.button, "LeftButton")
		if W.Capturing() ~= row then fail(scenario, "SKIPPED -- the box does not wait for a key") return end
		click(row.button, "Button5")
		if ns.Setup.Key() ~= "BUTTON5" then fail(scenario, "Button5 gave " .. tostring(ns.Setup.Key())) end
		click(row.button, "LeftButton")
		click(row.button, "Button7")
		if ns.Setup.Key() ~= "BUTTON7" then
			fail(scenario, "Button7 pressed while it waits left the key at " .. tostring(ns.Setup.Key()))
		end
	end)
end
