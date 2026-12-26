-- Where the combat cards and the fight buttons are put, swept over screens, prompt places,
-- sizes, directions and grids: the promises that hold wherever a player puts things.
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

-- The first `n` cards of the class switched on; the slots that are armed.
local function arm(ns, n)
	local m = ns.db.profile.moments
	for i, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = i <= n end
	ns.Moments:Refresh()
	local out = {}
	for _, entry in ipairs(ns.caps.moments.list) do
		local slot = ns.Moments:Slot(entry.row.slot)
		if slot and slot.armed then out[#out + 1] = slot end
	end
	return out
end

local function overlap(a, b, w, h) return math.abs(a[1] - b[1]) < w - 0.01 and math.abs(a[2] - b[2]) < h - 0.01 end

do
	local scenario = "card-places: no card covers another, the buff prompt or the screen's edge, wherever the prompt is"
	local tried, crowded = 0, 0
	for _, screen in ipairs({ { 2000, 1125 }, { 1024, 768 } }) do
		local sw, sh = screen[1], screen[2]
		local ns = ready(scenario, sw, sh)
		if ns then
			local m = ns.db.profile.moments
			m.layout, m.places, m.promptX, m.promptY = "row", nil, nil, nil
			local prompt = ns.Prompt:GetButton()
			local px, py
			prompt.GetCenter = function() return px, py end
			for _, at in ipairs({ { 0.5, 0.2 }, { 0.12, 0.5 }, { 0.88, 0.5 }, { 0.5, 0.92 }, { 0.12, 0.06 } }) do
				px, py = math.floor(sw * at[1]), math.floor(sh * at[2])
				for _, size in ipairs({ 75, 200 }) do
					for _, grow in ipairs({ "right", "left", "up", "down" }) do
						for _, cap in ipairs({ 0, 2 }) do
							m.cardSize, m.grow, m.perLine = size, grow, cap
							local slots = arm(ns, 4)
							local where = ("%dx%d, the prompt at %d %d, size %d, %s, %d a line"):format(sw, sh, px, py, size, grow, cap)
							if #slots < 2 then fail(scenario, "SKIPPED -- fewer than two cards: " .. where) return end
							tried = tried + 1
							local hw, hh, box = ns.Moments.Around()
							local W, Hh = slots[1].placedSize[1], slots[1].placedSize[2]
							-- As many cards as the screen has clear room for in the worst case.
							local roomy = W * 2 + 20 < sw / 2 and (Hh + 20) * 5 < sh
							if not roomy then crowded = crowded + 1 end
							for i, slot in ipairs(slots) do
								local p = slot.placedAt
								if not p then fail(scenario, "a card has no place: " .. where) return end
								if roomy then
									if math.abs(p[1]) < hw + W / 2 - 0.01 and math.abs(p[2]) < hh + Hh / 2 - 0.01 then
										fail(scenario, ("%s covers the buff prompt: %s"):format(slot.row.key, where))
										return
									end
									if p[1] - W / 2 < box[1] - 0.01 or p[1] + W / 2 > box[2] + 0.01
										or p[2] - Hh / 2 < box[3] - 0.01 or p[2] + Hh / 2 > box[4] + 0.01 then
										fail(scenario, ("%s is off the screen at %d, %d: %s"):format(slot.row.key, p[1], p[2], where))
										return
									end
									for j = 1, i - 1 do
										if overlap(p, slots[j].placedAt, W, Hh) then
											fail(scenario, ("%s sits on %s: %s"):format(slot.row.key, slots[j].row.key, where))
											return
										end
									end
								end
							end
						end
					end
				end
			end
		end
		Mock.reset()
	end
	if tried - crowded < 40 then fail(scenario, "SKIPPED -- only " .. (tried - crowded) .. " of " .. tried .. " places had room to judge") end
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
		local hw, hh = ns.Moments.Around()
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
