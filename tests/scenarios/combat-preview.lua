-- The combat prompt's preview: opening the Combat page shows nothing by
-- itself, and only Move the cards lets the cards be dragged. Trying a look in
-- the gallery shows it on the page's sample, never on the screen.
--
-- Every scenario name starts with "combat-preview:" so the mutations in
-- tests/mutations/combat-preview.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function ready(scenario)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local entry = ns.caps.moments and ns.caps.moments.byKey["combat-interrupt-pummel"]
	if not entry then fail(scenario, "SKIPPED -- Pummel was not learned") return nil end
	ns.db.profile.moments[entry.row.key] = true
	ns.Moments:Refresh()
	return ns, ns.Moments:Slot(entry.row.slot)
end

do
	local scenario = "combat-preview: opening the Combat page shows and moves nothing"
	local ns = ready(scenario)
	if ns then
		for _, layout in ipairs({ "row", "stack" }) do
			ns.db.profile.moments.layout = layout
			ns.OpenOptions("combat")
			if ns.Moments.Previewing() then fail(scenario, "opening the Combat page (" .. layout .. ") shows the preview") end
			if ns.CloseOptions then ns.CloseOptions() end
		end
	end
	Mock.reset()
end

do
	local scenario = "combat-preview: a setting changed shows the cards still, and only the move drags"
	local ns, slot = ready(scenario)
	if ns then
		ns.db.profile.moments.layout = "row"
		-- A setting changed shows the cards, and only shows them: nothing drags here.
		local strata, real = "MEDIUM", slot.button.SetFrameStrata
		slot.button.SetFrameStrata = function(self, to)
			strata = to
			if real then return real(self, to) end
		end
		ns.Moments.Restyle()
		local grid = ns.Mover.Grid()
		if not (grid and grid:IsShown()) then fail(scenario, "a setting changed shows no grid") end
		if strata ~= "MEDIUM" then
			fail(scenario, "a setting's preview is drawn over the options window: " .. tostring(strata))
		end
		if not ns.Moments.Previewing() then fail(scenario, "a setting changed shows nothing") end
		if slot.handle and (slot.handle:IsShown() or slot.handle:IsMouseEnabled()) then
			fail(scenario, "the preview a setting brings up can be dragged")
		end
		if ns.Moments.Anchor():IsMouseEnabled() then fail(scenario, "the preview a setting brings up lets the row be dragged") end
		-- It goes with the options window: shut, or the page left.
		ns.OpenOptions("combat")
		ns.Moments.Restyle()
		ns.CloseOptions()
		if ns.Moments.Previewing() then fail(scenario, "shutting the options window left the preview up") end
		ns.OpenOptions("combat")
		ns.Moments.Restyle()
		ns.WindowUI.ShowPage("who")
		if ns.Moments.Previewing() then fail(scenario, "leaving the page left the preview up") end
		ns.CloseOptions()
		-- Move the cards still lets them be dragged.
		ns.Moments.TogglePreview()
		if not (slot.handle and slot.handle:IsShown() and slot.handle:IsMouseEnabled()) then
			fail(scenario, "Move the cards gives no card a handle")
		end
		-- A look tried while moving keeps the move going.
		ns.Moments.TryLook("frost")
		ns.Moments.TryLook(nil)
		if not ns.Moments.Previewing() then fail(scenario, "the trial's end closed a move in progress") end
		ns.Moments.TogglePreview()
		ns.db.profile.moments.layout = "stack"
		ns.Moments.Restyle()
		if ns.Moments.Anchor():IsMouseEnabled() then fail(scenario, "a setting changed lets the spot be dragged") end
		ns.Moments.EndPreview()
	end
	Mock.reset()
end

-- The owner, 30 December: pointing at a look threw every card over the settings.
do
	local scenario = "combat-preview: a look tried is worn by the page's sample, not by the cards on the screen"
	local ns, slot = ready(scenario)
	if ns then
		local UI, m = ns.WindowUI, ns.db.profile.moments
		m.look = "glass"
		ns.OpenOptions("combat")
		local Sample = ns.Moments.Sample
		local s = Sample.Frame()
		if s and s:IsShown() then fail(scenario, "the sample stands over Actions to offer") end
		UI.ShowSub("combat", "combat.adjust")
		s = Sample.Frame()
		if not (s and s:IsShown() and s.cards[1]) then
			fail(scenario, "no sample over Look")
		else
			local card, height = s.cards[1], s:GetHeight()
			-- The sample is the page's head there, and the looks are a picture and a name.
			if UI.Model("combat").title:IsShown() then fail(scenario, "the page's title stands under the sample") end
			local gallery = UI.RowFor("appearance.combatActionLook")
			if not (gallery and gallery.cards[1]) then
				fail(scenario, "SKIPPED -- no looks under the sample")
			elseif gallery.cards[1].desc:IsShown() then
				fail(scenario, "the looks are described under each")
			end
			if card.row ~= slot.row then fail(scenario, "the sample is not of the action that is on: " .. tostring(card.name)) end
			if card.cardLook ~= "glass" then fail(scenario, "the sample wears " .. tostring(card.cardLook)) end
			if s.eyebrow:GetText() ~= "Wearing" then fail(scenario, "worn, the sample says " .. tostring(s.eyebrow:GetText())) end
			for _, look in ipairs({ "frost", "dragon", "neon" }) do
				ns.Moments.TryLook(look)
				if card.cardLook ~= look then fail(scenario, "pointing at " .. look .. " leaves the sample in " .. tostring(card.cardLook)) end
				if s.eyebrow:GetText() ~= "Trying on" then fail(scenario, "tried, the sample says " .. tostring(s.eyebrow:GetText())) end
				if ns.Moments.Previewing() or slot.button:IsShown() then fail(scenario, "pointing at a look puts the cards on the screen") end
				if s:GetHeight() ~= height then fail(scenario, "the sample changes height with the look") end
				if card.button:GetHeight() * card.button:GetScale() > 63 then fail(scenario, look .. " does not fit the sample") end
			end
			ns.Moments.TryLook(nil)
			if card.cardLook ~= "glass" then fail(scenario, "the look tried stays on the sample") end
			-- The look clicked, its glow and its words are seen there too.
			for option, value in pairs({ combatActionLook = "dragon", combatActionGlow = "green", combatActionAlert = "strong" }) do
				H.findOption(ns.optionsTable, option).set(nil, value)
				if ns.Moments.Previewing() then fail(scenario, option .. " puts the cards on the screen") end
			end
			if card.cardLook ~= "dragon" then fail(scenario, "the look clicked is not on the sample") end
			-- Where they sit is seen where they sit.
			H.findOption(ns.optionsTable, "combatActionGrow").set(nil, "down")
			if not ns.Moments.Previewing() then fail(scenario, "a new place is not shown on the screen") end
			-- A fight dresses nothing.
			ns.Moments.EndPreview()
			local lockdown = InCombatLockdown
			InCombatLockdown = function() return true end
			local ok, err = pcall(Sample.Touch)
			InCombatLockdown = lockdown
			if not ok then fail(scenario, "in a fight the sample threw: " .. tostring(err)) end
			UI.ShowPage("who")
			if s:IsShown() then fail(scenario, "the sample stays over another page") end
		end
		ns.CloseOptions()
	end
	Mock.reset()
end

do
	local scenario = "combat-preview: the sample shows the actions that are on"
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [871] = true, [12975] = true }
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local list = ns.caps.moments and ns.caps.moments.list or {}
		if #list < 2 then
			fail(scenario, "SKIPPED -- " .. #list .. " actions learned")
		else
			-- The last one on alone: not the first the class has.
			local only = list[#list].row
			for _, entry in ipairs(list) do ns.db.profile.moments[entry.row.key] = entry.row == only end
			ns.Moments:Refresh()
			ns.OpenOptions("combat")
			ns.WindowUI.ShowSub("combat", "combat.adjust")
			local s = ns.Moments.Sample.Frame()
			local shown = {}
			for _, card in ipairs(s and s.cards or {}) do
				if card.button:IsShown() then shown[#shown + 1] = card.row.key end
			end
			if #shown ~= 1 or shown[1] ~= only.key then fail(scenario, "it shows " .. table.concat(shown, ", ") .. ", not " .. only.key) end
			ns.CloseOptions()
		end
	end
	Mock.reset()
end
