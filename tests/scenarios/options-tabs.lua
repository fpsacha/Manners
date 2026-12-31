-- The prompt and Fight are long pages of several parts, one under another (Layout.lua and
-- Modules/Combat/Options.lua), and every toggle in the window is a small switch
-- (Widgets.lua, W.Switch and W.SwitchLook).
--
-- Every scenario name starts with "options-tabs:" so the mutations in
-- tests/mutations/options-tabs.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- The Combat page needs a character with an action learned, as
-- menupass-fight.lua sets it up; the spell is Will of the Forsaken.
local WOTF = 7744

local function with(scenario, body)
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.playerRace = "Scourge"
	local ns = load(scenario)
	if not ns then return end
	local ok, err = pcall(function()
		Mock.knownSpells = { [WOTF] = true }
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local PAGES = { "appearance", "combat" }

-- ------------------------------------------------------------------ one place each
do
	local scenario = "options-tabs: every setting of The prompt and Fight is drawn once on its page, or stands on the move bar"
	with(scenario, function(ns, UI)
		for _, id in ipairs(PAGES) do
			ns.OpenOptions(id)
			for _, sec in ipairs(UI.Model(id).sections) do
				if sec.fold then UI.State().open[sec.key] = true end
			end
			UI.Refresh()
			local seen, at = 0, {}
			for _, path in ipairs(H.pagePaths(ns, id) or {}) do
				if UI.RowShown(path) then
					if at[path] then fail(scenario, path .. " is drawn twice on " .. id) end
					at[path], seen = true, seen + 1
				end
			end
			if seen < 8 then fail(scenario, id .. " draws only " .. seen .. " rows") end
		end
		-- The three controls the move bar holds (Reset all, Grid, Snap) are on no page.
		for _, path in ipairs({ "appearance.combatActionReset",
			"appearance.combatActionMoveSnap" }) do
			if H.placedOn(ns, path) then fail(scenario, path .. " is still drawn on a page") end
			if not ns.WindowLayout.unplaced[path] then fail(scenario, path .. " is not listed as unplaced") end
		end
		if not H.placedOn(ns, "appearance.combatActionMove") then fail(scenario, "the Combat page has lost Move") end
	end)
end

-- ------------------------------------------------------------------ search
do
	local scenario = "options-tabs: search opens the part that holds a control, and brings it into view"
	with(scenario, function(ns, UI)
		for _, case in ipairs({ { "appearance.fontSize", "appearance.text" }, { "appearance.showQueue", "appearance.queue" },
			{ "appearance.scale", "appearance.size" }, { "appearance.style", "appearance.themes" }, { "appearance.classLook", "appearance.themes" },
			{ "appearance.combatActionFrame", "combat.line" }, { "appearance.combatActionSize", "combat.row" }, { "appearance.hideInFight", "combat.rota" } }) do
			local path, want = case[1], case[2]
			ns.OpenOptions("who")
			local w = UI.Where(path)
			local entry = UI.Reveal(path)
			if not (w and entry) then
				fail(scenario, "SKIPPED -- " .. path .. " is not found")
			else
				if w.sec.key ~= want or not UI.SectionOpen(w.sec) then
					fail(scenario, ("%s is in %s, %s"):format(path, w.sec.key, UI.SectionOpen(w.sec) and "open" or "shut"))
				end
				local down = entry.y - UI.view.scrollY
				if down < 0 or down > UI.view.height then fail(scenario, path .. " is out of view, " .. down .. " down") end
				if not UI.RowShown(path) then fail(scenario, path .. " is not drawn after the search opened it") end
			end
		end
	end)
end

-- ------------------------------------------------------------------ the switch
do
	local scenario = "options-tabs: a toggle draws as a switch whose knob side follows its value"
	with(scenario, function(ns, UI)
		ns.OpenOptions("skip")
		UI.Reveal("who.skipPvP")
		local row = UI.RowFor("who.skipPvP")
		if not (row and row.box and UI.RowShown("who.skipPvP")) then
			fail(scenario, "SKIPPED -- no Skip players flagged for PvP row")
			return
		end
		local box = row.box
		if not (box.knob and box.track and box.onFace and box.offFace) then
			fail(scenario, "the toggle is not drawn as a labelled switch (no knob or track)")
			return
		end
		local profile = ns.db.profile.filters
		local function side()
			local p = box.knob.points and box.knob.points[1]
			return p and p[1]
		end
		for _, want in ipairs({ false, true, false }) do
			if (profile.skipPvP == true) ~= want then row.hit:Click() end
			local on = profile.skipPvP == true
			if on ~= want then fail(scenario, "the click did not set the switch") end
			local expect = on and "RIGHT" or "LEFT"
			if side() ~= expect then
				fail(scenario, ("with the setting %s the knob sits at %s, not %s"):format(tostring(on), tostring(side()), expect))
			end
			-- The amber face over the dark one while it is on, and no word beside it.
			if (box.onFace:GetAlpha() == 1) ~= on then fail(scenario, ("the amber is at %s with the setting %s"):format(tostring(box.onFace:GetAlpha()), tostring(on))) end
			if box.word then fail(scenario, "a word stands beside the track") end
		end
		-- The words are at the left, the track at the right, and the row is 40 high at least.
		if row.textX ~= 0 or row.frame:GetHeight() < 34 or box:GetHeight() ~= 18 or box:GetWidth() ~= 32 then
			fail(scenario, ("the switch is %sx%s in a row %s high with the words at %s"):format(tostring(box:GetWidth()),
				tostring(box:GetHeight()), tostring(row.frame:GetHeight()), tostring(row.textX)))
		end
	end)
end
