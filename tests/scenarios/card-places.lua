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

-- Each card may have a size of its own (the move's wheel: half to twice the others'). The
-- row's cell is the biggest card's, so a line that has no room is asked for again with the
-- card's own size, anywhere on the screen: no mix of sizes puts a card off it, and none
-- puts one on another or on the buff prompt while the screen has a clear place left (two
-- cards of twice the size beside a small one can leave none on 1366 x 768: `full`).
do
	local scenario = "card-places: cards of mixed sizes cover nothing and stay on the screen, wherever the prompt is"
	local tried = 0
	local function overlap2(a, b)
		return math.abs(a.placedAt[1] - b.placedAt[1]) < (a.placedSize[1] + b.placedSize[1]) / 2 - 0.01
			and math.abs(a.placedAt[2] - b.placedAt[2]) < (a.placedSize[2] + b.placedSize[2]) / 2 - 0.01
	end
	for _, screen in ipairs({ { 2000, 1125 }, { 1366, 768 } }) do
		local sw, sh = screen[1], screen[2]
		local ns = ready(scenario, sw, sh)
		if ns then
			local m = ns.db.profile.moments
			m.layout, m.places, m.promptX, m.promptY, m.cardSize = "row", nil, nil, nil, 150
			local prompt = ns.Prompt:GetButton()
			local px, py
			prompt.GetCenter = function() return px, py end
			local slots = arm(ns, 4)
			if #slots < 4 then fail(scenario, "SKIPPED -- fewer than four cards") Mock.reset() return end
			for _, look in ipairs({ "frost", "steel", "dragon" }) do
				for _, words in ipairs({ false, true }) do
					for _, mult in ipairs({ { 1, 2, 1, 1 }, { 0.5, 2, 1, 1.5 }, { 1.5, 1, 1, 2 }, { 2, 0.5, 2, 1, full = true } }) do
						for _, at in ipairs({ { 0.5, 0.2 }, { 0.12, 0.5 }, { 0.88, 0.5 }, { 0.5, 0.92 }, { 0.12, 0.06 } }) do
							px, py = math.floor(sw * at[1]), math.floor(sh * at[2])
							for _, grow in ipairs({ "right", "left", "up", "down" }) do
								for _, cap in ipairs({ 0, 2 }) do
									m.grow, m.perLine, m.look, m.neonText = grow, cap, look, words
									m.sizes = {}
									for i, slot in ipairs(slots) do m.sizes[slot.row.key] = mult[i] ~= 1 and mult[i] or nil end
									ns.Moments:Refresh()
									tried = tried + 1
									local where = ("%dx%d, the prompt at %d %d, %s, words %s, sizes %s, %s, %d a line"):format(sw, sh, px, py,
										look, tostring(words), table.concat(mult, "/"), grow, cap)
									local hw, hh, box = ns.Moments.Around()
									for i, slot in ipairs(slots) do
										local p, sz = slot.placedAt, slot.placedSize
										if p[1] - sz[1] / 2 < box[1] - 0.01 or p[1] + sz[1] / 2 > box[2] + 0.01
											or p[2] - sz[2] / 2 < box[3] - 0.01 or p[2] + sz[2] / 2 > box[4] + 0.01 then
											fail(scenario, ("%s (%d x %d) is off the screen at %d, %d: %s"):format(slot.row.key, sz[1], sz[2], p[1], p[2], where))
											Mock.reset()
											return
										end
										if not mult.full and math.abs(p[1]) < hw + sz[1] / 2 - 0.01 and math.abs(p[2]) < hh + sz[2] / 2 - 0.01 then
											fail(scenario, ("%s covers the buff prompt: %s"):format(slot.row.key, where))
											Mock.reset()
											return
										end
										for j = 1, i - 1 do
											if not mult.full and overlap2(slot, slots[j]) then
												fail(scenario, ("%s sits on %s: %s"):format(slot.row.key, slots[j].row.key, where))
												Mock.reset()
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
		end
		Mock.reset()
	end
	if tried > 0 and tried < 1000 then fail(scenario, "SKIPPED -- only " .. tried .. " places tried") end
end

-- A screen with no clear place left at all (four big cards on 640 x 400): a card is put on
-- another, the player's own doing, but never off the screen where nobody can click it.
do
	local scenario = "card-places: with no clear place left a card is still on the screen"
	local ns = ready(scenario, 640, 400)
	if ns then
		local m = ns.db.profile.moments
		m.layout, m.places, m.promptX, m.promptY, m.cardSize, m.look = "row", nil, nil, nil, 200, "frost"
		local prompt = ns.Prompt:GetButton()
		local px, py
		prompt.GetCenter = function() return px, py end
		local slots = arm(ns, 4)
		if #slots < 4 then
			fail(scenario, "SKIPPED -- fewer than four cards")
		else
			local crowded = 0
			for _, at in ipairs({ { 320, 60 }, { 320, 340 }, { 120, 200 }, { 520, 200 } }) do
				px, py = at[1], at[2]
				for _, grow in ipairs({ "right", "left", "up", "down" }) do
					m.grow = grow
					m.sizes = {}
					for _, slot in ipairs(slots) do m.sizes[slot.row.key] = 1.5 end
					ns.Moments:Refresh()
					local _, _, box = ns.Moments.Around()
					local shared = false
					for i, slot in ipairs(slots) do
						local p, sz = slot.placedAt, slot.placedSize
						-- Each way on its own: a card wider than the screen can still be off its top.
						if sz[1] <= 640 and (p[1] - sz[1] / 2 < box[1] - 0.01 or p[1] + sz[1] / 2 > box[2] + 0.01)
							or sz[2] <= 400 and (p[2] - sz[2] / 2 < box[3] - 0.01 or p[2] + sz[2] / 2 > box[4] + 0.01) then
							fail(scenario, ("%s (%d x %d) is off the screen at %d, %d: the prompt at %d %d, %s"):format(slot.row.key,
								sz[1], sz[2], p[1], p[2], px, py, grow))
						end
						for j = 1, i - 1 do
							local o = slots[j]
							if math.abs(p[1] - o.placedAt[1]) < (sz[1] + o.placedSize[1]) / 2 - 0.01
								and math.abs(p[2] - o.placedAt[2]) < (sz[2] + o.placedSize[2]) / 2 - 0.01 then shared = true end
						end
					end
					if shared then crowded = crowded + 1 end
				end
			end
			if crowded == 0 then fail(scenario, "SKIPPED -- every card found a clear place, so the last resort was never asked") end
		end
	end
	Mock.reset()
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

-- Two small cards leave gaps above the prompt that a third of twice the size misses by
-- two points, where the same three fit with the big one placed first.
do
	local scenario = "card-places: a card of twice the size after small ones finds a clear place"
	local ns = ready(scenario, 1366, 768)
	if ns then
		local m = ns.db.profile.moments
		m.layout, m.places, m.promptX, m.promptY, m.cardSize = "row", nil, nil, nil, 150
		m.grow, m.perLine, m.look, m.neonText = "right", 0, "dragon", true
		ns.Prompt:GetButton().GetCenter = function() return 683, 153 end
		local slots = arm(ns, 3)
		if #slots < 3 then
			fail(scenario, "SKIPPED -- fewer than three cards")
		else
			for big = 1, 3 do
				m.sizes = { [slots[big].row.key] = 2 }
				ns.Moments:Refresh()
				local hw, hh = ns.Moments.Around()
				for i, slot in ipairs(slots) do
					local p, sz = slot.placedAt, slot.placedSize
					if math.abs(p[1]) < hw + sz[1] / 2 - 0.01 and math.abs(p[2]) < hh + sz[2] / 2 - 0.01 then
						fail(scenario, ("card %d covers the buff prompt with card %d the big one"):format(i, big))
					end
					for j = 1, i - 1 do
						local o = slots[j]
						if math.abs(p[1] - o.placedAt[1]) < (sz[1] + o.placedSize[1]) / 2 - 0.01
							and math.abs(p[2] - o.placedAt[2]) < (sz[2] + o.placedSize[2]) / 2 - 0.01 then
							fail(scenario, ("card %d sits on card %d with card %d the big one"):format(i, j, big))
						end
					end
				end
			end
		end
	end
	Mock.reset()
end
