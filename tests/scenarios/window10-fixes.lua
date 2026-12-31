-- Bug hunt round 10, the options window: the wash under the pointer.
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
