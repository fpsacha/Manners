-- What the move screen puts over the fight buttons (Prompt/MoveArt.lua's glass, the
-- pictures of Modules/Combat/Placement.lua) goes when the move ends, however it ends. Left behind they are invisible,
-- take the mouse and eat every click where break free and the cure stand,
-- out of a fight too.
--
-- Every scenario name starts with "ghostbox-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- An undead warrior with break free on and one combat card armed.
local function with(scenario, body)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.playerRace = "Scourge"
	Mock.knownSpells = { [7744] = true, [6552] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if ns then
		ns.defaults.profile.prompt.breakFree = true
		drive(scenario, ns)
		local ok, err = pcall(function()
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local pummel = ns.caps.moments.byKey["combat-interrupt-pummel"]
			ns.db.profile.moments[pummel.row.key] = true
			ns.Moments:Refresh()
			ns.BreakFree:Refresh()
			if not (ns.BreakFree:Button() and ns.Moments.AnyArmed()) then
				fail(scenario, "SKIPPED -- no break-free button or no armed card")
				return
			end
			ns.PromptMove.Begin()
			local box = ns.Moments.Groups.Frame(ns.Moments.Groups.Of("@breakfree"))
			local face = ns.Moments.Move.FaceOf("@breakfree")
			if not (box and ns.Mover.Glass():IsShown() and face and face:IsShown()) then
				fail(scenario, "SKIPPED -- the move put no box over break free")
				return
			end
			body(ns, box)
		end)
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end
	Mock.reset()
end

local function gone(ns, scenario, box, when)
	if box:IsMouseEnabled() or ns.Mover.Glass():IsMouseEnabled() then
		fail(scenario, "a box over break free still takes the mouse " .. when)
	end
	if ns.Moments.Move.FaceOf("@breakfree"):IsShown() then fail(scenario, "break free's picture stands there " .. when) end
end

do
	local scenario = "ghostbox-fix: Done leaves nothing over the fight buttons"
	with(scenario, function(ns, box)
		ns.PromptMove.Finish()
		gone(ns, scenario, box, "after Done")
		ns.Moments:Refresh()
		gone(ns, scenario, box, "after the next refresh")
	end)
end

do
	-- A refresh in the middle of a move (a setting changed, a spell learned) ends
	-- the cards' preview; Done then has to take the boxes down all the same.
	local scenario = "ghostbox-fix: Done after the cards' preview ended by itself leaves nothing either"
	with(scenario, function(ns, box)
		ns.Moments:Refresh()
		ns.PromptMove.Finish()
		gone(ns, scenario, box, "after Done")
		ns.Moments:Refresh()
		gone(ns, scenario, box, "after the next refresh")
	end)
end

do
	local scenario = "ghostbox-fix: /manners lock leaves nothing over the fight buttons"
	with(scenario, function(ns, box)
		ns.addon:HandleSlash("lock")
		gone(ns, scenario, box, "after /manners lock")
		ns.Moments:Refresh()
		gone(ns, scenario, box, "after the next refresh")
	end)
end
