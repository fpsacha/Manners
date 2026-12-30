-- Where the reactive wards are put, swept over the places of the buttons beside them: the
-- promise that holds wherever a player puts things. The row of cards has onerow.lua.
--
-- Every scenario name starts with "card-places: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A warrior, for the class with the most cards on every client.
local function ready(scenario, sw, sh)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = sw, sh
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	return ns
end

-- The two wards hang in a column at the right of the cure's button, of break free, or of the
-- prompt (Layout.WardsBeside), wherever the player put those: a ward under another button's
-- cover takes no click for the whole fight.
do
	local scenario = "card-places: the wards cover neither the cure, nor break free, nor the prompt, wherever those are"
	local ns = ready(scenario, 2000, 1125)
	if ns then
		local prompt = ns.Prompt:GetButton()
		prompt.GetCenter = function() return 1000, 500 end
		local Layout, m = ns.CombatLayout, ns.db.profile.moments
		local savedCure, savedFree, savedApplies = ns.CureFight.Button, ns.BreakFree.Button, ns.BreakFree.Applies
		local function button(on)
			return { GetAttribute = function(_, name) return on and name == "macrotext1" and "/cast X" or nil end }
		end
		local cure, free = button(true), button(true)
		local two
		ns.CureFight.Button = function(_, n) if n == 2 then return two and cure or nil end return cure end
		ns.BreakFree.Button = function() return free end
		ns.BreakFree.Applies = function() return true end
		local p = ns.db.profile.prompt
		local size, gap = Layout.Size(p), Layout.GAP
		local step = size + gap
		local hw, hh = ns.CombatLayout.Around()
		local spots = { false }
		for _, x in ipairs({ -hw - step, -step / 2, hw + step / 2, hw + 2 * step }) do
			for _, y in ipairs({ 0, hh + step, -hh - step }) do spots[#spots + 1] = { x = math.floor(x), y = math.floor(y) } end
		end
		local went = { cure = 0, free = 0, prompt = 0 }
		local function clash(a, b) return math.abs(a[1] - b[1]) < size - 0.5 and math.abs(a[2] - b[2]) < size - 0.5 end
		local ok, err = pcall(function()
			for _, c in ipairs(spots) do
				for _, b in ipairs(spots) do
					for _, pair in ipairs({ false, true }) do
						two = pair
						m.places = { ["@cure"] = c or nil, ["@breakfree"] = b or nil }
						-- Where the two really are (Layout.PlaceRight, BesideBreakFree).
						local bx, by = hw + gap + size / 2, 0
						if b then bx, by = b.x, b.y end
						local cx, cy
						if c then
							cx, cy = c.x, c.y
						elseif Layout.BesideBreakFree(p, pair and 2 or 1) then
							cx, cy = bx + step, by
						else
							cx, cy = hw + gap + size / 2, 0
						end
						local others = { { bx, by, "break free" }, { cx, cy, "the cure" } }
						if pair then others[3] = { cx, cy - step, "the second cure" } end
						-- Two of those on one another is the player's own doing.
						local own = clash(others[1], others[2]) or pair and clash(others[1], others[3])
						local right = Layout.WardsBeside(p)
						local x, y
						if right == cure then x, y = cx + step, cy went.cure = went.cure + 1
						elseif right == free then x, y = bx + step, by went.free = went.free + 1
						else went.prompt = went.prompt + 1 end
						if x and not own then
							for n = 0, 1 do
								local ward = { x, y - n * step }
								for _, o in ipairs(others) do
									if clash(ward, o) then
										fail(scenario, ("ward %d is on %s: the cure at %s %s, break free at %s %s%s"):format(n + 1, o[3],
											tostring(cx), tostring(cy), tostring(bx), tostring(by), pair and ", two cures" or ""))
										return
									end
								end
								if not Layout.Clear(ward[1], ward[2], size, size) then
									fail(scenario, ("ward %d is on the buff prompt: the cure at %s %s, break free at %s %s"):format(n + 1,
										tostring(cx), tostring(cy), tostring(bx), tostring(by)))
									return
								end
							end
						end
					end
				end
			end
		end)
		ns.CureFight.Button, ns.BreakFree.Button, ns.BreakFree.Applies = savedCure, savedFree, savedApplies
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
		if went.cure == 0 or went.free == 0 or went.prompt == 0 then
			fail(scenario, ("SKIPPED -- the wards went to the cure %d times, break free %d, the prompt %d"):format(went.cure, went.free, went.prompt))
		end
	end
	Mock.reset()
end

-- A prompt with a scale of its own answers in its own units; the fight buttons and the row
-- of cards are placed in the screen's.
do
	local scenario = "card-places: a scaled buff prompt is measured in the screen's own units"
	local ns = ready(scenario, 2000, 1125)
	if ns then
		local prompt = ns.Prompt:GetButton()
		prompt:SetSize(220, 44)
		prompt:SetScale(2)
		prompt.GetCenter = function() return 300, 200 end
		local x, y = ns.CombatLayout.PromptCentre()
		local hw, hh, screen = ns.CombatLayout.Around()
		if x ~= 600 or y ~= 400 or hw ~= 220 or hh ~= 44 or screen[1] ~= -600 or screen[4] ~= 725 then
			fail(scenario, ("its middle is at %s, %s, half of it %s by %s"):format(tostring(x), tostring(y), tostring(hw), tostring(hh)))
		end
		local around = ns.Moments.Row.Around()[1]
		if not (around and around[1] == -400 and around[3] == 220) then fail(scenario, "the row keeps clear of a box that is not the prompt's") end
	end
	Mock.reset()
end
