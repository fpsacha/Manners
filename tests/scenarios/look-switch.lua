-- A look put on after any other is drawn as it always is: nothing of the one before it
-- stays, and nothing it needs is missing. And whatever it shows for a moment (an
-- outcome, the list, a fight, the cursor) is gone again when that is over.
--
-- What is drawn is taken from the recording tree (tests/frametree.lua): every texture
-- and text that shows, with its file, place, size, colour, alpha and layer.
--
-- Every scenario name starts with "look-switch: ".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local CROWD = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } }

local function num(v) return type(v) == "number" and ("%.2f"):format(v + 0) or tostring(v) end

local ids
local function id(region)
	if region == nil then return "-" end
	if type(region) ~= "table" then return tostring(region) end
	return ids[region] or "?"
end

-- How much of its file a texture shows. Not where: a mist, a vapour or a lava drifts.
local function coords(t)
	if #t ~= 4 then return "crop " .. #t end
	return ("crop %.2f %.2f"):format(t[2] - t[1], t[4] - t[3])
end

-- The alpha a region is seen at, or nil when it or a frame over it is hidden.
local function seen(r)
	local alpha = 1
	while type(r) == "table" and r ~= UIParent do
		if r._shown == false then return nil end
		alpha = alpha * (r._alpha or 1)
		r = r._parent
	end
	if alpha < 0.004 then return nil end
	return alpha
end

-- What is drawn under the prompt now: { [region's number] = its words }.
local function picture()
	ids = {}
	for i, r in ipairs(FT.all) do ids[r] = i end
	local out = {}
	for i, r in ipairs(FT.all) do
		if r._kind == "Texture" or r._kind == "FontString" then
			local alpha = seen(r)
			local text = r._kind == "FontString" and r:GetText() or nil
			if alpha and (r._kind == "Texture" or (text and text ~= "")) then
				local points = {}
				for _, p in ipairs(r.points or {}) do
					local bits = {}
					for k = 1, 5 do bits[k] = type(p[k]) == "table" and id(p[k]) or num(p[k]) end
					points[#points + 1] = table.concat(bits, " ")
				end
				table.sort(points)
				local colour = {}
				-- Never coloured is white; and a size counts for nothing where both sides are pinned.
				for k = 1, 4 do colour[k] = num(r._color and r._color[k] or 1) end
				local sides = {}
				for _, p in ipairs(r.points or {}) do
					local at = tostring(p[1])
					for _, side in ipairs({ "LEFT", "RIGHT", "TOP", "BOTTOM" }) do if at:find(side, 1, true) then sides[side] = true end end
				end
				local width = not (sides.LEFT and sides.RIGHT) and num(r._width) or "-"
				local height = not (sides.TOP and sides.BOTTOM) and num(r._height) or "-"
				out[i] = table.concat({ r._kind, tostring(r._file or r._atlas or text), num(alpha), table.concat(colour, ","),
					width, height, tostring(r._layer), tostring(r._sublevel), table.concat(points, "; "),
					r._mask and "mask " .. id(r._mask) or "", r._desaturated and "grey" or "", type(r._texCoord) == "table" and coords(r._texCoord) or "" }, " | ")
			end
		end
	end
	return out
end

-- The first few differences, in words.
local function differ(a, b)
	local out, n = {}, 0
	for i = 1, #FT.all do
		if a[i] ~= b[i] then
			n = n + 1
			if n <= 3 then out[n] = ("#%d %s -> %s"):format(i, a[i] or "(not drawn)", b[i] or "(not drawn)") end
		end
	end
	return n, table.concat(out, "  //  ")
end

local STATES = { "at rest", "the list shown", "an outcome", "after the outcome", "the cursor on it", "after the cursor", "at rest again" }

-- Every state of the look that is on now, as pictures by state.
local function states(ns)
	local P, p = ns.Prompt, ns.db.profile.prompt
	local out = {}
	local function settle()
		for _ = 1, 3 do
			Mock.advance(1.5)
			-- The favour's clock stands still, or its bar would be another length each time.
			local debt = ns.owed["Anna Aim"]
			debt.at, debt.expires = GetTime() - 100, GetTime() + 100
			FT.settle()
			ns.addon:Tick()
			FT.settle()
		end
	end
	p.showQueue = false
	P:ApplyStyle()
	settle()
	out["at rest"] = picture()
	p.showQueue, p.queueRows = true, 3
	P:ApplyStyle()
	settle()
	out["the list shown"] = picture()
	p.showQueue = false
	P:ApplyStyle()
	settle()
	P:ShowOutcome("cast", "Anna Aim", "x")
	Mock.advance(0.7)
	FT.settle()
	out["an outcome"] = picture()
	settle()
	out["after the outcome"] = picture()
	local b = P:GetButton()
	b.scripts.OnEnter(b)
	FT.settle()
	out["the cursor on it"] = picture()
	b.scripts.OnLeave(b)
	settle()
	out["after the cursor"] = picture()
	settle()
	out["at rest again"] = picture()
	return out
end

for _, case in ipairs({ { "calm" }, { "full" }, { "calm", true } }) do
	local effects, earlier = case[1], case[2] == true
	local scenario = "look-switch: every look draws the same after any other, and as it did before each moment ("
		.. effects .. (earlier and ", earlier art" or "") .. ")"
	Mock.reset()
	FT.install()
	local restore = strangers(CROWD)
	local ns = load(scenario)
	local ok, err = pcall(function()
		if not ns then return end
		freshPrompt(ns, scenario)
		local p = ns.db.profile.prompt
		p.effects, p.showIcon, p.showQueue, p.classicArt = effects, true, false, earlier
		owe(ns, "Anna Aim")
		ns.db.profile.timing.reciprocateWindow = 3600
		if ns.owed["Anna Aim"] then ns.owed["Anna Aim"].expires = GetTime() + 100000 end
		ns.addon:Tick()
		-- The same people whatever the clock says.
		local queue = ns.BuildQueue()
		ns.BuildQueue = function()
			local out = {}
			for i, entry in ipairs(queue) do out[i] = entry end
			return out, {}
		end
		local styles = H.looks()
		-- Each look is met first going up the list, before the ones after it were ever worn,
		-- then again coming down it: another neighbour, and whatever those left lying.
		local first = {}
		for _, style in ipairs(styles) do
			p.style = style
			first[style] = states(ns)
			if next(first[style]["at rest"]) == nil then fail(scenario, "SKIPPED -- " .. style .. " draws nothing") return end
			for _, after in ipairs({ "after the outcome", "after the cursor", "at rest again" }) do
				local n, words = differ(first[style]["at rest"], first[style][after])
				if n > 0 then fail(scenario, ("%s: %s %d region(s) are not as they were: %s"):format(style, after, n, words)) end
			end
		end
		for i = #styles, 1, -1 do
			local style = styles[i]
			p.style = style
			local again = states(ns)
			for _, state in ipairs(STATES) do
				local n, words = differ(first[style][state], again[state])
				if n > 0 then
					fail(scenario, ("%s after %s, %s: %d region(s) drawn differently than after %s: %s"):format(style,
						styles[i + 1] or "itself", state, n, styles[i - 1] or "the last one", words))
					break
				end
			end
		end
	end)
	restore()
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
