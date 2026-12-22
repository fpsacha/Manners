-- The third pass of 22 December, the art of the looks in the game: what is painted
-- where the painting is up and drawn as before with Earlier art, the light round
-- the icon, the colour under the words, and Your Calling's shield.
--
-- Run on the recording CreateFrame in tests/frametree.lua. Every name starts
-- with "third-art-game:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "third-art-game: "
local ANNA = { nameplate1 = { "Anna", "Aim" } }
local TEXTURES = "Interface\\AddOns\\Manners\\Textures\\"

local function withTree(scenario, body)
	Mock.reset()
	FT.install()
	local restore = strangers(ANNA)
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then ok, err = pcall(body, ns) end
	restore()
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function tick(ns)
	ns.addon:Tick()
	FT.settle()
end

-- The prompt in `style` with Anna owed: its look, its settings and its regions.
local function owed(ns, scenario, style, edit)
	freshPrompt(ns, scenario)
	local p = ns.db.profile.prompt
	p.style, p.effects, p.showIcon, p.showSub, p.classicArt = style, "full", true, true, false
	if edit then edit(p) end
	ns.Prompt:ApplyStyle()
	owe(ns, "Anna Aim")
	tick(ns)
	tick(ns)
	local r = ns.Prompt:Regions()
	if ns.Prompt:PanelName() ~= "Anna Aim" then fail(scenario, "SKIPPED -- Anna is not on the prompt") return nil end
	return r.look, p, r
end

local function earlier(ns, p, on)
	p.classicArt = on
	ns.Prompt:ApplyStyle()
	tick(ns)
	tick(ns)
end

local function near(a, b, by) return a and b and math.abs(a - b) <= (by or 0.01) end

-- ------------------------------------------------------------------ painted or drawn
do
	local scenario = P .. "the Death Knight's fire is the painted one, open where the skull stands, and the drawn one in Earlier art"
	withTree(scenario, function(ns)
		local look, p = owed(ns, scenario, "ebon")
		if not look then return end
		local art = TEXTURES .. "Ebon\\Ebon_"
		if look.flame._file ~= art .. "PaintFlame" or look.heart._file ~= art .. "PaintHeart" then
			fail(scenario, "on the painting the fire is " .. tostring(look.flame._file) .. " and " .. tostring(look.heart._file))
		end
		if not near(look.flame:GetWidth(), look.heart:GetWidth()) then fail(scenario, "the painted heart is not as large as its fire") end
		earlier(ns, p, true)
		if look.flame._file ~= art .. "Flame" or look.heart._file ~= art .. "Flame" then
			fail(scenario, "in Earlier art the fire is " .. tostring(look.flame._file) .. " and " .. tostring(look.heart._file))
		end
		if look.heart:GetWidth() >= look.flame:GetWidth() then fail(scenario, "in Earlier art the heart is as large as the fire") end
	end)
end

do
	local scenario = P .. "the Frost Mage's painting has two crystals of ice, not one alike, and Earlier art its three"
	withTree(scenario, function(ns)
		local look, p = owed(ns, scenario, "frost")
		if not look then return end
		local art = TEXTURES .. "Frost\\Frost_"
		local up = 0
		for _, t in ipairs(look.flakes) do
			if t:IsShown() then up = up + 1 end
			if t._file ~= art .. "PaintFlake" then fail(scenario, "on the painting a crystal is " .. tostring(t._file)) end
		end
		if up ~= 2 then fail(scenario, up .. " crystals stand on the painting") end
		if near(look.flakes[1]:GetWidth(), look.flakes[2]:GetWidth()) then fail(scenario, "both crystals are one size") end
		earlier(ns, p, true)
		up = 0
		for _, t in ipairs(look.flakes) do
			if t:IsShown() then up = up + 1 end
			if t._file ~= art .. "Flake" then fail(scenario, "in Earlier art a flake is " .. tostring(t._file)) end
		end
		if up ~= 3 then fail(scenario, up .. " flakes stand in Earlier art") end
	end)
end

do
	local scenario = P .. "the Druid's painted vine starts past the painted flower, its blossoms not alike, and Earlier art keeps the drawn ones"
	withTree(scenario, function(ns)
		local look, p = owed(ns, scenario, "wild")
		if not look then return end
		local art = TEXTURES .. "Wild\\Wild_"
		if look.vines[1]._file ~= art .. "PaintVineA" or look.vines[2]._file ~= art .. "PaintVineB" then
			fail(scenario, "on the painting the vine is " .. tostring(look.vines[1]._file))
		end
		local seen = {}
		for _, t in ipairs(look.blossoms) do
			if not tostring(t._file):find("PaintBlossom", 1, true) then fail(scenario, "on the painting a blossom is " .. tostring(t._file)) end
			if seen[t._file] then fail(scenario, "two blossoms are the same flower") end
			seen[t._file] = true
		end
		local g = look.paintedArt.g
		if look.growX0 < g.socketX + g.socketR + g.unit * 0.2 then
			fail(scenario, ("the vine starts at %.1f, on the flower beside the socket's edge at %.1f"):format(look.growX0, g.socketX + g.socketR))
		end
		earlier(ns, p, true)
		if look.vines[1]._file ~= art .. "VineA" or look.vines[2]._file ~= art .. "VineB" or look.blossoms[1]._file ~= art .. "Blossom" then
			fail(scenario, "in Earlier art the vine is " .. tostring(look.vines[1]._file))
		end
	end)
end

-- ------------------------------------------------------------------ colour
do
	local scenario = P .. "on the painting the Druid's water and the Gearworks' dial are the reason's colour held dark, in Earlier art its own"
	for _, one in ipairs({ { "wild", function(look) return look.water[1] end }, { "gearworks", function(look) return look.dial end } }) do
		withTree(scenario, function(ns)
			local look, p = owed(ns, scenario, one[1])
			if not look then return end
			local painted = one[2](look)._color
			local pr, pg = painted[1], painted[2]
			earlier(ns, p, true)
			local c = one[2](look)._color
			if pr > c[1] * 0.85 or pg > c[2] * 0.75 then
				fail(scenario, ("%s: %.2f, %.2f on the painting and %.2f, %.2f in Earlier art"):format(one[1], pr, pg, c[1], c[2]))
			end
		end)
	end
end

do
	local scenario = P .. "the Warchief's words lie on the painted well's own colour, greyed with it in a fight, and on soot in Earlier art"
	withTree(scenario, function(ns)
		local look, p = owed(ns, scenario, "warchief", function(q) q.panelColor = nil end)
		if not look then return end
		local t = look.soot[1].slice[1]
		local art = TEXTURES .. "Warchief\\Warchief_"
		local well = ns.PaintedData.warchief.wellColour
		local c = t._color
		if t._file ~= art .. "PaintSoot" then fail(scenario, "on the painting the patch is " .. tostring(t._file)) end
		if not (near(c[1], well[1], 0.03) and near(c[2], well[2], 0.03) and near(c[3], well[3], 0.03)) then
			fail(scenario, ("the patch is %.2f, %.2f, %.2f on a well of %.2f, %.2f, %.2f"):format(c[1], c[2], c[3], well[1], well[2], well[3]))
		end
		look:Dull(true)
		c = t._color
		if not (near(c[1], c[2], 0.001) and near(c[2], c[3], 0.001)) or c[1] >= well[3] then
			fail(scenario, ("in a fight the patch is %.3f, %.3f, %.3f on a grey well"):format(c[1], c[2], c[3]))
		end
		look:Dull(false)
		earlier(ns, p, true)
		c = t._color
		if t._file ~= art .. "Soot" or c[1] ~= 1 or c[3] ~= 1 then
			fail(scenario, "in Earlier art the patch is " .. tostring(t._file) .. " at " .. tostring(c[1]))
		end
	end)
end

-- ------------------------------------------------------------------ the icon
do
	local scenario = P .. "at the largest Icon size the Druid's water and the Gearworks' dial still show round it"
	for _, style in ipairs({ "wild", "gearworks" }) do
		withTree(scenario, function(ns)
			local look, _, r = owed(ns, scenario, style, function(p) p.width, p.height, p.iconSize = 320, 58, 40 end)
			if not look then return end
			local glass = 2 * look.paintedArt.g.socketR
			if r.icon:GetWidth() > glass * 0.95 then
				fail(scenario, ("%s: the icon is %.1f wide in a glass of %.1f"):format(style, r.icon:GetWidth(), glass))
			end
		end)
	end
end

do
	local scenario = P .. "the Hunter's icon is round in its painted porthole whatever the switch says, and the switch is greyed only there"
	withTree(scenario, function(ns)
		local look, p, r = owed(ns, scenario, "leather", function(q) q.roundIcon = false end)
		if not look then return end
		local art = TEXTURES .. "Leather\\Leather_"
		local switch = H.findOption(ns.optionsTable, "roundIcon")
		if not look.round or look.fx.rings[1].tex._file ~= art .. "FxRing" then fail(scenario, "a square icon stands in the round porthole") end
		if near(r.icon:GetWidth(), 0, 1) or r.icon:GetWidth() < look.paintedArt.g.socketR * 1.7 then
			fail(scenario, ("the icon is %.1f wide in a glass of %.1f"):format(r.icon:GetWidth(), 2 * look.paintedArt.g.socketR))
		end
		if not switch.disabled() then fail(scenario, "Round the icon off is live, and changes nothing") end
		earlier(ns, p, true)
		if look.round or look.mask._file ~= art .. "IconMask" then fail(scenario, "Earlier art does not follow the switch") end
		if switch.disabled() then fail(scenario, "Round the icon off is greyed in Earlier art, which reads it") end
		if p.roundIcon ~= false then fail(scenario, "the saved choice was changed") end
	end)
end

for _, style in ipairs({ "framed", "minimal" }) do
	local scenario = P .. "the light round the icon reaches as far on every side: " .. style
	for _, size in ipairs({ { 160, 36, 24 }, { 220, 44, 30 }, { 320, 58, 40 } }) do
		withTree(scenario, function(ns)
			local _, _, r = owed(ns, scenario, style, function(p) p.width, p.height, p.iconSize = size[1], size[2], size[3] end)
			if not r then return end
			local s = r.glowStrips
			local up, aside = s[1]:GetHeight(), s[3]:GetWidth()
			if not near(up, aside) or up < 2 then
				fail(scenario, ("%d x %d: %.1f over the icon and %.1f beside it"):format(size[1], size[2], up, aside))
			end
		end)
	end
end

-- ------------------------------------------------------------------ the cards
do
	local scenario = P .. "the combat prompt's cards hold any words: Hairline's backing to the end of their room, no crest behind the Warchief's"
	Mock.reset()
	local base = os.getenv("TEMP") or os.getenv("TMPDIR") or "/tmp"
	local log = (base:gsub("\\", "/")) .. "/manners-cards-" .. tostring(dir):gsub("[^%w]", ""):sub(-40) .. "-"
		.. tostring(rawget(_G, "MANNERS_RUN_ID") or 0) .. ".log"
	os.execute((os.getenv("MANNERS_PYTHON") or "python") .. ' "' .. dir .. '/tools/make_card_cutouts.py" --check hairline warchief > "' .. log .. '" 2>&1')
	local file = io.open(log, "rb")
	local said = file and file:read("*a") or ""
	if file then file:close() end
	os.remove(log)
	-- (CI's test job draws nothing: it has no Pillow.)
	if not said:find("the cards are current", 1, true) and not said:find("No module named", 1, true) then
		fail(scenario, "make_card_cutouts.py --check says: " .. said:sub(-300))
	end
end

-- ------------------------------------------------------------------ Your Calling
for _, one in ipairs({ { "MAGE", 0.25, 0.78 }, { "PRIEST" } }) do
	local scenario = P .. "Your Calling's shield keeps its silver and its book, and its field alone has the class's colour: " .. one[1]
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.class = one[1]
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		Mock.runTimers(60)
		ns.OpenOptions("achievements", true)
		local board = ns.WindowUI.RowFor("achievements.achievementBoard")
		local seen
		for _, chip in ipairs(board.chips) do
			local field = chip.emblem.field
			if chip.value == "calling" then
				seen = true
				local e, c = chip.emblem._color, field and field._color
				if not (e and e[1] == 1 and e[2] == 1 and e[3] == 1) then fail(scenario, "the whole shield is coloured") end
				if not (c and field:IsShown()) then
					fail(scenario, "the shield has no field")
				elseif one[2] and not (near(c[1], one[2], 0.02) and near(c[2], one[3], 0.02)) then
					fail(scenario, ("the field is %.2f, %.2f, %.2f"):format(c[1], c[2], c[3]))
				elseif not one[2] and math.min(c[1], c[2], c[3]) > 0.7 then
					fail(scenario, "a priest's field is white under a white book")
				end
			elseif field and field:IsShown() then
				fail(scenario, tostring(chip.value) .. " wears the calling's field")
			end
		end
		if not seen then fail(scenario, "SKIPPED -- the board has no chip for Your Calling") end
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
