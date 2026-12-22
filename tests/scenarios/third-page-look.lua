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
