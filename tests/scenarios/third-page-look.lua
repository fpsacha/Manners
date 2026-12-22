-- The third pass over Prompt look: the page (Options/Look.lua, its layout and the stage
-- over its tabs) and what its settings do to the prompt. What each scenario holds is in
-- its name; the mutations are tests/mutations/third-page-look.py.
--
-- Every name starts with "third-page-look:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "third-page-look: "

-- One session with frames that know where they are: `body(ns, p, scenario)`, p being
-- the prompt's settings.
local function with(name, env, body)
	local scenario = P .. name
	Mock.reset()
	if env.flavour then Mock.setFlavour(env.flavour) end
	Mock.class = env.class or "MAGE"
	FT.install()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		-- The drive's last press is over, its words off the prompt.
		Mock.advance(20)
		ns.addon:Tick()
		body(ns, ns.db.profile.prompt, scenario)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The prompt drawn for somebody owed, with `settings` over the shipped ones.
local function draw(ns, p, settings)
	for k, v in pairs({ width = 220, height = 44, fontSize = 13, iconSize = 30, showIcon = true, classicArt = false,
		showSub = true, keycap = "look", accentMode = "icon" }) do
		p[k] = v
	end
	for k, v in pairs(settings) do p[k] = v end
	ns.ClampSettings()
	ns.Prompt:ApplyStyle()
	H.owe(ns, "Anna Aim")
	ns.addon:Tick()
	return ns.Prompt:Regions()
end

local function spanY(f)
	local lo, hi = FT.span(f, "y")
	return lo, hi
end

-- ------------------------------------------------------------ the prompt itself
with("a taller prompt keeps its two lines together in its middle", {}, function(ns, p, scenario)
	for _, style in ipairs({ "glass", "framed", "minimal" }) do
		for _, height in ipairs({ 44, 60, 80, 120 }) do
			local r = draw(ns, p, { style = style, height = height, width = 400 })
			local nameLo, nameHi = spanY(r.name)
			local subLo, subHi = spanY(r.sub)
			local lo, hi = spanY(r.art)
			local at = ("%s at %d high"):format(style, height)
			if not (nameLo and subLo and lo) then fail(scenario, at .. ": the lines are not placed") return end
			-- The lines' own boxes (their fonts, 13 and 10) say how far apart they stand.
			local gap = (nameHi - p.fontSize) - (subLo + p.fontSize - 3)
			if gap > 9 then fail(scenario, ("%s: %.1f between the lines"):format(at, gap)) end
			local over, under = hi - nameHi, subLo - lo
			if math.abs(over - under) > 2 then
				fail(scenario, ("%s: %.1f over the lines and %.1f under them"):format(at, over, under))
			end
		end
	end
end)

with("Icon size sizes the icon on Framed and Minimal, and a small prompt still fills its socket", {}, function(ns, p, scenario)
	for _, style in ipairs({ "framed", "minimal", "frost" }) do
		local function across(settings)
			settings.style = style
			local r = draw(ns, p, settings)
			local lo, hi = FT.span(r.icon, "x")
			return lo and hi - lo or 0, ns.Looks.Painted.Layout(ns.PaintedData[style], p.width, p.height, p.fontSize).socketR
		end
		local usual, socket = across({})
		if not (usual > socket) then fail(scenario, ("%s: the icon is %.1f across"):format(style, usual)) end
		local small = across({ iconSize = 18 })
		if math.abs(small - usual * 0.6) > 0.6 then
			fail(scenario, ("%s: at 18 the icon is %.1f across, at 30 it is %.1f"):format(style, small, usual))
		end
		local large = across({ iconSize = 36 })
		if not (large > usual) then fail(scenario, ("%s: at 36 the icon is no larger than at 30 (%.1f)"):format(style, large)) end
		-- 32 high holds the icon to 24, by the prompt's own rule: that is no choice of the player's.
		local tight, room = across({ height = 32, width = 160, fontSize = 10 })
		if math.abs(tight / room - usual / socket) > 0.02 then
			fail(scenario, ("%s: on a prompt 32 high the icon is %.1f across in a socket %.1f wide"):format(style, tight, 2 * room))
		end
	end
end)

-- Everything drawn on the prompt now, in words: each texture and line on the screen,
-- its colour and its alpha. `textures` leaves the lines out.
local function drawn(ns, textures)
	local out = {}
	local function walk(f)
		for _, r in ipairs({ f:GetRegions() }) do
			local text = r._kind == "FontString"
			if FT.visible(r) and not (textures and text) then
				local words = { tostring(text and r:GetText() or r._file or "") }
				for _, c in ipairs({ text and r._textColor or r._color or {}, r._colorTexture or {} }) do
					for i = 1, 4 do words[#words + 1] = c[i] and ("%.3f"):format(c[i]) or "-" end
				end
				local g = r._gradient
				if g then
					for i = 2, 3 do
						for _, v in ipairs({ "r", "g", "b", "a" }) do words[#words + 1] = ("%.3f"):format(g[i][v] or 1) end
					end
				end
				words[#words + 1] = ("%.3f"):format(r:GetAlpha() or 1)
				out[#out + 1] = table.concat(words, " ")
			end
		end
		for _, kid in ipairs({ f:GetChildren() }) do walk(kid) end
	end
	walk(ns.Prompt:GetButton())
	return table.concat(out, "\n")
end

with("the looks said to take the panel colour are the ones that draw it", {}, function(ns, p, scenario)
	local Looks = ns.Looks
	-- Dark both times, so no ink turns over: what differs is the panel's own colour.
	local BROWN, NIGHT = { 0.30, 0.10, 0.04, 0.9 }, { 0.04, 0.10, 0.30, 0.9 }
	local takes = 0
	for key in pairs(Looks.list) do
		for _, list in ipairs({ false, true }) do
			for _, earlier in ipairs({ false, true }) do
				draw(ns, p, { style = key, classicArt = earlier, showQueue = list, bgColor = BROWN })
				H.owe(ns, "Bea Bell")
				ns.addon:Tick()
				local one = drawn(ns, true)
				local said = Looks.TakesPanelColour(key, p)
				p.bgColor = NIGHT
				ns.Prompt:ApplyStyle()
				ns.addon:Tick()
				local differs = drawn(ns, true) ~= one
				if said then takes = takes + 1 end
				-- Minimal's list is asked nothing: it has no panel, painted or not.
				if said ~= differs and not (list and key ~= "ribbon") then
					fail(scenario, ("%s%s%s: the panel colour %s, the options say it %s"):format(key,
						earlier and ", earlier art" or "", list and ", with the list" or "",
						differs and "shows" or "shows nowhere", said and "does" or "does not"))
				end
			end
		end
	end
	if takes < 20 then fail(scenario, "SKIPPED -- only " .. takes .. " looks take the panel colour") end
end)

with("a look with one place for the reason's colour is said to have one", {}, function(ns, p, scenario)
	local Looks = ns.Looks
	-- Calm, so that nothing on the prompt still moves when it is read.
	p.effects, p.flashStyle = "calm", "off"
	local function measure(style, earlier)
		local key, seen = style .. (earlier and ", earlier art" or ""), {}
		for _, mode in ipairs({ "icon", "stripe", "both", "off" }) do
			draw(ns, p, { style = style, classicArt = earlier, accentMode = mode })
			-- Every light at rest: a look may bring its colour in over a second or two.
			Mock.advance(3)
			FT.settle()
			ns.addon:Tick()
			seen[mode] = drawn(ns)
		end
		local kind = Looks.AccentKind(style)
		local one = seen.icon == seen.stripe and seen.icon == seen.both
		if (kind ~= nil) ~= one then
			fail(scenario, ("%s: ring, stripe and both are %s, and it is said to have %s"):format(key,
				one and "the same" or "not the same", kind and "one place, " .. kind or "all four"))
		end
		if seen.icon == seen.off then fail(scenario, key .. ": None draws what the ring does") end
	end
	for key in pairs(Looks.list) do
		measure(key, false)
		if Looks.HasEarlierArt(key) then measure(key, true) end
	end
end)

with("New marks only looks the newest notes name", {}, function(ns, p, scenario)
	local f = io.open(dir .. "/CHANGELOG.md", "r")
	if not f then fail(scenario, "SKIPPED -- no CHANGELOG.md") return end
	local text = f:read("*a")
	f:close()
	local newest = text:match("\n## .-\n(.-)\n## ") or ""
	if newest == "" then fail(scenario, "SKIPPED -- the newest notes cannot be read") end
	for key in pairs(ns.Looks.NEW) do
		local title = ns.Looks.Card(key)
		if not newest:find(title, 1, true) then
			fail(scenario, ("%s is marked New, and the newest notes do not name it"):format(title))
		end
	end
end)
