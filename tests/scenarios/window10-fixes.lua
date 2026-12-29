-- Bug hunt round 10, the options window: a panel's last switch and its
-- hairline after a click and after its off-note has come and gone, the On or
-- Off word beside a switch in a language where it is long.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every name
-- starts with "window10-fix:" so a mutation can name exactly one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- One session, the window open on the page of `path`, its fold open.
-- `before(ns)` runs before the window opens. `body(ns, UI)`. Everything put back.
local function session(scenario, path, body, before)
	Mock.reset()
	Mock.class = "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	FT.install()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		if before then before(ns) end
		local UI = ns.WindowUI
		ns.OpenOptions(UI.PageOf(path), true)
		ns.Prompt:ExitTest()
		local at = UI.Where(path)
		if at and at.sec.fold then UI.State().open[at.sec.key] = true end
		ns.RefreshOptionsDisplay()
		if not UI.RowShown(path) then
			fail(scenario, "SKIPPED -- " .. path .. " is not drawn on " .. tostring(UI.PageOf(path)))
			return
		end
		body(ns, UI)
		wipe(ns.errors)
	end)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function shown(r) return r ~= nil and r:IsShown() == true end

-- The target and focus switch is there while a place holds back.
local function held(ns) ns.db.profile.filters.quietInTowns = true end

-- ------------------------------------------------------------------ W1
-- The last switch of a panel has the panel's edge under it, not a hairline:
-- the page's paint hides it, and a click on the switch must not bring it back.
do
	local scenario = "window10-fix: the last switch of a panel keeps no hairline after a click"
	-- The last row of Places, there while a place holds back.
	local path = "who.quietTargets"
	session(scenario, path, function(ns, UI)
		local row = UI.RowFor(path)
		local at = UI.Where(path)
		if not (row and row.rule and row.hit and at.sec.card and at.sec.card:IsShown()) then
			fail(scenario, "SKIPPED -- " .. path .. " is not a switch in a panel")
			return
		end
		if shown(row.rule) then
			fail(scenario, "SKIPPED -- the page's paint already draws the hairline over the panel's edge")
			return
		end
		row.hit:Click()
		if shown(row.rule) then
			fail(scenario, "after a click the last switch of the dungeons card draws its hairline over the panel's edge")
		end
		row.hit:Click()
		if shown(row.rule) then
			fail(scenario, "after a second click the hairline is drawn over the panel's edge")
		end
	end, held)
end

-- ------------------------------------------------------------------ W2
-- A row that was greyed once (its off-note made) and is not greyed now is the
-- panel's last row like any other: no hairline over the panel's edge.
do
	local scenario = "window10-fix: a last switch once greyed keeps no hairline when its note is gone"
	-- The last row of How my consumables are offered: what widens it is drawn under
	-- it only while it is on.
	local path = "who.ownDungeons"
	session(scenario, path, function(ns, UI)
		local sources = ns.db.profile.sources
		local row = UI.RowFor(path)
		local at = UI.Where(path)
		if not (row and row.rule and row.kind == "toggle" and at.sec.card and at.sec.card:IsShown()) then
			fail(scenario, "SKIPPED -- " .. path .. " is not a switch in a panel")
			return
		end
		if row.off or shown(row.rule) then
			fail(scenario, "SKIPPED -- never greyed, the last switch of How my consumables are offered is "
				.. (row.off and "greyed" or "drawn with its hairline"))
			return
		end
		-- The reminders off: the row is greyed, its note made and shown.
		sources.self = false
		ns.RefreshOptionsDisplay()
		if not (row.off and row.offNote and shown(row.offNote)) then
			fail(scenario, "SKIPPED -- with the reminders off the row shows no note")
			return
		end
		-- On again: no note, the same row as before it was greyed.
		sources.self = true
		ns.RefreshOptionsDisplay()
		if row.off or shown(row.offNote) then
			fail(scenario, "SKIPPED -- the row is still greyed with the reminders on")
			return
		end
		if shown(row.rule) then
			fail(scenario, "with no note under it the panel's last switch now draws its hairline over the panel's edge")
		end
	end, function(ns)
		-- On from the start: the row is never greyed before the first paint.
		ns.db.profile.sources.self, ns.db.profile.ownBuffs.itemsInDungeons = true, false
	end)
end

-- ------------------------------------------------------------------ W3
-- The On or Off word beside a switch does not run over the switch's label,
-- in a language whose word is long (esES "Desactivado").
do
	local scenario = "window10-fix: a long On or Off word does not cover the switch's label"
	local path = "who.quietTargets"
	session(scenario, path, function(ns, UI)
		local L = ns.L
		local saved = rawget(L, "Off")
		rawset(L, "Off", "Desactivado")
		local okBody, err = pcall(function()
			ns.RefreshOptionsDisplay()
			row = UI.RowFor(path)
			if not (row and row.box and row.box.word and row.label) then
				fail(scenario, "SKIPPED -- " .. path .. " has no switch word")
				return
			end
			if row.box.word:GetText() ~= "Desactivado" then
				fail(scenario, "SKIPPED -- the switch reads " .. tostring(row.box.word:GetText()) .. ", not Off")
				return
			end
			-- A narrow column (one column at the window's least width, or a
			-- second column): the label wraps and its lines fill its box.
			local width = 300
			row:Layout(width)
			local textW = ns.WindowWidgets and ns.WindowWidgets.Measure and ns.WindowWidgets.Measure(row.label)
				or row.label:GetStringWidth()
			local boxW = row.label:GetWidth()
			if textW <= boxW then
				fail(scenario, ("SKIPPED -- the label (%d px) does not wrap in its %d px box"):format(textW, boxW))
				return
			end
			-- The label from the row's left (textX) to the end of its box; the word
			-- grows leftward from 8 px left of the track, which ends at the row's right.
			local labelRight = (row.textX or 0) + boxW
			local wordLeft = width - row.box.track:GetWidth() - 8 - row.box.word:GetStringWidth()
			if wordLeft < labelRight then
				fail(scenario, ("in a %d px column the word Desactivado starts at %d, %d px inside the label's lines (which reach %d)")
					:format(width, wordLeft, labelRight - wordLeft, labelRight))
			end
		end)
		rawset(L, "Off", saved)
		if not okBody then error(err, 0) end
	end, held)
end

-- ------------------------------------------------------------------ W4
-- The whole row of a switch is the target: a wash under the pointer says so.
-- The tooltip's own scripts must not put that away, and a row greyed while the
-- pointer rests on it lets go of the wash.
do
	local scenario = "window10-fix: a switch's row lights under the pointer, and not when greyed"
	-- Greyed while the thanks wait for a press, and drawn all the same.
	local path = "click.thankDelay"
	session(scenario, path, function(ns, UI)
		local P = ns.db.profile.prompt
		local row = UI.RowFor(path)
		if not (row and row.wash and row.hit and row.kind == "toggle") or row.off then
			fail(scenario, "SKIPPED -- " .. path .. " is not a live switch with a wash")
			return
		end
		local enter, leave = row.hit:GetScript("OnEnter"), row.hit:GetScript("OnLeave")
		enter(row.hit)
		if not shown(row.wash) then fail(scenario, "the pointer on a switch's row lights no wash") end
		leave(row.hit)
		if shown(row.wash) then fail(scenario, "the pointer gone, the wash stays") end
		enter(row.hit)
		P.thankAsk = true
		ns.RefreshOptionsDisplay()
		if not row.off then
			fail(scenario, "SKIPPED -- with Ask me before thanking on the row is not greyed")
		elseif shown(row.wash) then
			fail(scenario, "greyed under the pointer, the row keeps its wash")
		end
		leave(row.hit)
		P.thankAsk = false
		ns.RefreshOptionsDisplay()
	end, function(ns) ns.db.profile.prompt.thankEmote = true end)
end
