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
	Mock.locale = env.locale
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

-- How wide a region lies, by its points or its size.
local function across(f)
	local lo, hi = FT.span(f, "x")
	return lo and hi - lo or 0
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

-- The shapes Framed and Minimal put their painting away on: narrow for their height.
local AWAY = { { 80, 60 }, { 80, 120 }, { 130, 100 }, { 220, 120 } }

with("Framed takes the panel colour and draws no key where its painting does not fit", {}, function(ns, p, scenario)
	local Looks = ns.Looks
	local away = 0
	for _, shape in ipairs({ { 220, 44 }, { 200, 100 }, { 80, 60 }, { 80, 120 }, { 130, 100 } }) do
		local settings = { style = "framed", width = shape[1], height = shape[2], keycap = "show", bgColor = { 0.30, 0.10, 0.04, 0.9 } }
		draw(ns, p, settings)
		local up = Looks.Painted.On(Looks.Dress("framed")) == true
		local one = drawn(ns, true)
		p.bgColor = { 0.04, 0.10, 0.30, 0.9 }
		ns.Prompt:ApplyStyle()
		ns.addon:Tick()
		local differs = drawn(ns, true) ~= one
		local at = ("%d x %d"):format(shape[1], shape[2])
		if not up then away = away + 1 end
		if Looks.TakesPanelColour("framed", p) ~= differs then
			fail(scenario, ("%s: the panel colour %s, the options say otherwise"):format(at, differs and "shows" or "shows nowhere"))
		end
		if Looks.DrawsKey("framed") ~= up then
			fail(scenario, ("%s: the painting is %s, and a key is said to be %s"):format(at, up and "up" or "put away", up and "missing" or "drawn"))
		end
	end
	if away ~= 3 then fail(scenario, "SKIPPED -- the painting is put away at " .. away .. " of the shapes, not 3") end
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

-- ------------------------------------------------------------ the page
-- The options window open on Prompt look: `body(ns, p, scenario, UI, stage)`.
local function page(name, env, body)
	with(name, env, function(ns, p, scenario)
		ns.Prompt:ExitTest()
		if env.before then env.before(ns, p) end
		ns.OpenOptions("appearance", true)
		local stage = ns.WindowStage and ns.WindowStage.Frame()
		if not stage then fail(scenario, "no stage over Prompt look's tabs") return end
		body(ns, p, scenario, ns.WindowUI, stage)
	end)
end

local function option(ns, key) return ns.optionsTable.args.appearance.args[key] end
local function ask(v, ...) if type(v) == "function" then return v(...) end return v end

page("a colour the look does not take is greyed, with why, and never lost", {}, function(ns, p, scenario, UI)
	local L = ns.L
	UI.ShowSub("appearance", "appearance.colour")
	local mine = { 0.8, 0.1, 0.1, 1 }
	p.bgColor = { mine[1], mine[2], mine[3], mine[4] }
	local function note(style, earlier)
		p.style, p.classicArt = style, earlier or false
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("appearance.bgColor")
		return row.off, row.offNote and row.offNote:IsShown() and row.offNote:GetText() or nil
	end
	local off, why = note("glass")
	if not (off and why and why:find(L["This look keeps the colours it is painted in."], 1, true)
		and why:find(L["Earlier art"], 1, true)) then
		fail(scenario, ("on the painted Glass: greyed %s, %s"):format(tostring(off), tostring(why)))
	end
	off, why = note("priest")
	if not (off and why == L["This look keeps the colours it is painted in."]) then
		fail(scenario, ("on Priest, which has no earlier art: greyed %s, %s"):format(tostring(off), tostring(why)))
	end
	if note("glass", true) then fail(scenario, "greyed under Earlier art, whose panel takes it") end
	if note("frost") then fail(scenario, "greyed on Frost Mage, which takes it") end
	for i = 1, 4 do
		if p.bgColor[i] ~= mine[i] then fail(scenario, "going through the looks changed the colour") end
	end
end)

page("Put the colour on offers a look's one place and None, and keeps what was picked", {}, function(ns, p, scenario, UI, stage)
	local L = ns.L
	UI.ShowSub("appearance", "appearance.colour")
	local def = option(ns, "accentMode")
	local function choices() return table.concat(ask(def.sorting), " ") end
	p.style, p.accentMode = "priest", "stripe"
	ns.RefreshOptionsDisplay()
	if choices() ~= "icon off" or ask(def.values).icon ~= L["The words that say why"] then
		fail(scenario, "Priest is offered " .. choices() .. ", the first called " .. tostring(ask(def.values).icon))
	end
	if def.get({ "accentMode" }) ~= "icon" then fail(scenario, "a stripe picked elsewhere reads " .. tostring(def.get({ "accentMode" }))) end
	if stage.pic.stripe:IsShown() or stage.pic.ring:IsShown() or stage.pic.ringRound:IsShown() then
		fail(scenario, "the preview draws a mark Priest does not")
	end
	local said = UI.RowFor("appearance.legend").line:GetText() or ""
	if not said:find(L["Shown on the words that say why."], 1, true) then fail(scenario, "the page says " .. said) end
	def.set({ "accentMode" }, "icon")
	if p.accentMode ~= "stripe" then fail(scenario, "the one place picked again wrote " .. tostring(p.accentMode) .. " over the stripe") end
	def.set({ "accentMode" }, "off")
	if p.accentMode ~= "off" then fail(scenario, "None is not kept") end
	def.set({ "accentMode" }, "icon")
	if p.accentMode ~= "icon" then fail(scenario, "back from None, the place is " .. tostring(p.accentMode)) end
	-- The words in the reason's own colour on the preview.
	local function words(id)
		for _, b in ipairs(stage.moments) do
			if b.id == id then b:GetScript("OnClick")(b, "LeftButton") end
		end
		local c = stage.pic.lines.reason._textColor
		return c[1], c[2], c[3]
	end
	local _, _, owed = words("owed")
	local _, _, group = words("group")
	if not (group > owed + 0.2) then fail(scenario, ("My group's words are as blue as Buffed me's (%.2f, %.2f)"):format(group, owed)) end
	p.style = "toast"
	if choices() ~= "icon off" or ask(def.values).icon ~= L["Ring around the icon"] then fail(scenario, "Toast is offered " .. choices()) end
	p.style = "glass"
	if choices() ~= "icon stripe both off" then fail(scenario, "Glass is offered " .. choices()) end
end)

page("the preview draws a round ring round a round icon, and four lines round a square one", {}, function(ns, p, scenario, _, stage)
	local pic = stage.pic
	for _, case in ipairs({ { "toast", true }, { "frost", true }, { "glass", false }, { "framed", false } }) do
		p.style = case[1]
		ns.RefreshOptionsDisplay()
		if pic.ringRound:IsShown() ~= case[2] or pic.ring:IsShown() == case[2] then
			fail(scenario, ("%s: round ring %s, square %s"):format(case[1], tostring(pic.ringRound:IsShown()), tostring(pic.ring:IsShown())))
		end
	end
	p.style, p.roundIcon = "glass", true
	ns.RefreshOptionsDisplay()
	if not pic.ringRound:IsShown() or pic.ring:IsShown() then fail(scenario, "Round the icon off leaves the square on Glass") end
	-- On the icon's rim, not outside it.
	local ring, icon = across(pic.ringRound), across(pic.icon)
	if math.abs(ring * 0.765 - icon) > 1 then fail(scenario, ("the ring's line is %.1f across on an icon %.1f wide"):format(ring * 0.765, icon)) end
	p.accentMode = "off"
	ns.RefreshOptionsDisplay()
	if pic.ringRound:IsShown() or pic.ring:IsShown() then fail(scenario, "None still draws a ring") end
end)

page("the preview follows Width, Height, Icon size and the key, as the prompt does", {}, function(ns, p, scenario, _, stage)
	local pic = stage.pic
	local function size(settings)
		p.width, p.height, p.iconSize, p.scale, p.style = 220, 44, 30, 1, "frost"
		for k, v in pairs(settings) do p[k] = v end
		ns.ClampSettings()
		ns.Prompt:ApplyStyle()
		ns.RefreshOptionsDisplay()
		return pic.ground:GetWidth(), pic.ground:GetHeight(), across(pic.icon)
	end
	local w, h, icon = size({})
	local wide = size({ width = 330 })
	if math.abs(wide / w - 1.5) > 0.02 then fail(scenario, ("half as wide again, the preview is %.1f wide, not %.1f"):format(wide, w * 1.5)) end
	local _, tall, big = size({ height = 60 })
	if math.abs(tall / h - 60 / 44) > 0.02 or big <= icon then
		fail(scenario, ("at 60 high the preview is %.1f high and its icon %.1f, from %.1f and %.1f"):format(tall, big, h, icon))
	end
	local _, _, small = size({ iconSize = 18 })
	if math.abs(small / icon - 0.6) > 0.02 then fail(scenario, ("Icon size 18 is drawn %.1f from %.1f"):format(small, icon)) end
	-- The same shape as the prompt itself, as the look lays it.
	local _, _, on = size({ width = 300, height = 52 })
	local real = across(ns.Prompt:Regions().icon) / 300
	if math.abs(on / pic.ground:GetWidth() - real) > 0.002 then
		fail(scenario, ("the icon is %.3f of the preview's width and %.3f of the prompt's"):format(on / pic.ground:GetWidth(), real))
	end
	-- Never more than the well has room for, however large, and the page keeps its place.
	size({ width = 500, height = 120, scale = 3 })
	if pic:GetWidth() > stage.maxSample or pic:GetHeight() > 131 or stage.well:GetHeight() > 170 then
		fail(scenario, ("at its largest the preview is %.0f x %.0f in a well %.0f high"):format(pic:GetWidth(), pic:GetHeight(), stage.well:GetHeight()))
	end
	-- The note says drawn smaller only where the sample is smaller than the prompt.
	for _, case in ipairs({ { 1, 44, false }, { 1, 80, false }, { 1, 100, true }, { 1.6, 44, false }, { 2, 80, true } }) do
		size({ scale = case[1], height = case[2] })
		local at = ("Scale %s at %d high"):format(tostring(case[1]), case[2])
		if ((stage.note:GetText() or "") ~= "") ~= case[3] then
			fail(scenario, ("%s, drawn %.2f times the prompt's size, the note reads '%s'"):format(at,
				pic.ground:GetWidth() / 220, tostring(stage.note:GetText())))
		end
	end
	-- The key, on the look's own keycap.
	size({})
	if pic.bar.keycap:IsShown() then fail(scenario, "a keycap with no key bound") end
	Mock.bindings = { F = "CLICK MannersPrompt:LeftButton" }
	size({})
	if not (pic.bar.keycap:IsShown() and pic.bar.letter:IsShown() and pic.bar.letter:GetText() == "F") or pic.key:IsShown() then
		fail(scenario, "the key bound is not on Frost Mage's keycap")
	end
	p.keycap = "hide"
	ns.RefreshOptionsDisplay()
	if pic.bar.keycap:IsShown() or pic.bar.letter:IsShown() then fail(scenario, "Never still draws the key") end
	Mock.bindings = {}
end)

page("the preview shows the earlier art where the prompt puts the painting away", {}, function(ns, p, scenario, _, stage)
	local Looks, pic = ns.Looks, stage.pic
	Mock.bindings = { F = "CLICK MannersPrompt:LeftButton" }
	local away, rooms = 0, {}
	for _, style in ipairs({ "framed", "minimal", "glass" }) do
		for _, shape in ipairs({ { 220, 44 }, { 80, 36, 1.5 }, unpack(AWAY) }) do
			draw(ns, p, { style = style, width = shape[1], height = shape[2], scale = shape[3] or 1, keycap = "show" })
			ns.RefreshOptionsDisplay()
			local up = Looks.Painted.On(Looks.Dress(style)) == true
			local at = ("%s at %d x %d"):format(style, shape[1], shape[2])
			if pic.bar.pieces[1]:IsShown() ~= up then
				fail(scenario, ("%s: the prompt's painting is %s, the preview's is not"):format(at, up and "up" or "put away"))
			end
			if not up then
				away = away + 1
				if not (pic.shot:IsShown() and type(pic.file) == "string" and pic.file:find("_earlier$")) then
					fail(scenario, at .. ": the preview wears " .. tostring(pic.file))
				end
				-- The icon and the words where that picture has them.
				local want = Looks.previewIconEarlier[style]
				local lo, hi = FT.span(pic.icon, "x")
				local left = FT.span(pic.ground, "x")
				if math.abs(((lo + hi) / 2 - left) / pic.ground:GetWidth() - (want.l + want.r) / 2) > 0.002 then
					fail(scenario, at .. ": the icon is not where the earlier picture has it")
				end
				if math.abs(pic.textAt.name.l - Looks.previewTextEarlier[style].name.l) > 0.001 then
					fail(scenario, at .. ": the name is not where the earlier picture has it")
				end
				if pic.key:IsShown() then fail(scenario, at .. ": a key the prompt does not draw") end
			end
			if pic:GetHeight() > stage.band then
				fail(scenario, ("%s: the sample is %.0f high in room for %.0f"):format(at, pic:GetHeight(), stage.band))
			end
			-- The same room whatever is worn: a card under the pointer moves nothing.
			local shaped = shape[1] .. " x " .. shape[2]
			rooms[shaped] = rooms[shaped] or stage.band
			if rooms[shaped] ~= stage.band then
				fail(scenario, ("%s: the room is %d high, on another look %d"):format(at, stage.band, rooms[shaped]))
			end
		end
	end
	Mock.bindings = {}
	if away < 6 then fail(scenario, "SKIPPED -- the painting is put away in only " .. away .. " cases") end
end)

for _, locale in ipairs({ "enUS", "deDE" }) do
	page("the tooltip tab's sample stays in its box and its well (" .. locale .. ")", { locale = locale }, function(ns, p, scenario, UI, stage)
		UI.ShowSub("appearance", "appearance.hover")
		for _, mode in ipairs({ "full", "short", "shift", "off" }) do
			for _, place in ipairs({ "beside", "game" }) do
				for _, scale in ipairs({ 1, 3 }) do
					p.tooltip, p.tooltipPosition, p.scale = mode, place, scale
					ns.RefreshOptionsDisplay()
					local at = ("%s, %s, scale %d"):format(mode, place, scale)
					local tip, well = stage.tip, stage.well
					local x0, x1 = FT.span(tip, "x")
					local y0, y1 = FT.span(tip, "y")
					local wx0, wx1 = FT.span(well, "x")
					local wy0, wy1 = FT.span(well, "y")
					local _, sample = FT.span(stage.pic, "x")
					if not (tip:IsShown() and x0 and y0 and wx0 and wy0) then fail(scenario, at .. ": no tooltip drawn") return end
					if x1 > wx1 or x0 < sample or y0 < wy0 or y1 > wy1 then
						fail(scenario, ("%s: the box (%.0f-%.0f, %.0f-%.0f) is over the sample or out of the well (%.0f-%.0f, %.0f-%.0f)"):format(
							at, x0, x1, y0, y1, wx0, wx1, wy0, wy1))
					end
					for i, fs in ipairs(tip.lines) do
						if fs:IsShown() then
							local lx0, lx1 = FT.span(fs, "x")
							local ly0 = FT.span(fs, "y")
							if lx0 < x0 or lx1 > x1 or ly0 < y0 then fail(scenario, ("%s: line %d leaves the box"):format(at, i)) end
							if not fs._wordWrap then fail(scenario, ("%s: line %d is cut, not wrapped"):format(at, i)) end
						end
					end
				end
			end
		end
	end)
end

page("the Waiting list tab opens with others waiting, in the order they are offered", {}, function(ns, p, scenario, UI, stage)
	local state = ns.WindowStage.state
	p.showQueue, p.queueRows = true, 5
	local function pick(id)
		for _, b in ipairs(stage.moments) do
			if b.id == id then b:GetScript("OnClick")(b, "LeftButton") end
		end
	end
	pick("group")
	UI.ShowSub("appearance", "appearance.queue")
	if state.situation ~= "queue" or not stage.list:IsShown() then fail(scenario, "the tab opens on " .. tostring(state.situation)) end
	local rank = { asked = 1, group = 2, nearby = 3 }
	local last = 0
	for i = 1, 5 do
		local why = stage.list.rows[i].why:GetText() or ""
		local reason = why:find("asked", 1, true) and "asked" or why:find("group", 1, true) and "group" or "nearby"
		if rank[reason] < last then fail(scenario, ("row %d, %s, comes after somebody offered later"):format(i, why)) end
		last = rank[reason]
	end
	UI.ShowSub("appearance", "appearance.colour")
	if state.situation ~= "group" then fail(scenario, "left, the tab leaves the preview on " .. tostring(state.situation)) end
	-- One picked on the tab stays.
	UI.ShowSub("appearance", "appearance.queue")
	pick("stranger")
	UI.ShowSub("appearance", "appearance.colour")
	if state.situation ~= "stranger" then fail(scenario, "a moment picked on the tab went back to " .. tostring(state.situation)) end
	pick("owed")
end)

page("a tab of one card does not say its name twice", {}, function(ns, _, scenario, UI)
	for _, case in ipairs({ { "appearance.queue", true }, { "appearance.hover", true }, { "appearance.attention", true },
		{ "appearance.colour", false }, { "appearance.where", false } }) do
		UI.ShowSub("appearance", case[1])
		local sec
		for _, s in ipairs(UI.Model("appearance").sections) do
			if s.key == case[1] then sec = s end
		end
		if not (sec and sec.title and sec.card and sec.card:IsShown()) then fail(scenario, "SKIPPED -- no card on " .. case[1]) return end
		if sec.title:IsShown() == case[2] or sec.card.head:IsShown() == case[2] then
			fail(scenario, ("%s: its card's title is %s"):format(case[1], sec.title:IsShown() and "drawn" or "not drawn"))
		end
	end
end)

page("Frame round the icon is greyed on Minimal's painting, and live where it draws one", {}, function(ns, p, scenario, UI)
	local def = option(ns, "iconFrame")
	p.style = "minimal"
	ns.RefreshOptionsDisplay()
	if not def.disabled() then fail(scenario, "live on the painted Minimal, which has no bezel") end
	UI.ShowSub("appearance", "appearance.icon")
	local row = UI.RowFor("appearance.iconFrame")
	if not (row.offNote and row.offNote:GetText() == ns.L["Only Glass and Framed draw this."]) then
		fail(scenario, "it is greyed, saying " .. tostring(row.offNote and row.offNote:GetText()))
	end
	p.classicArt = true
	if def.disabled() then fail(scenario, "greyed on Minimal's earlier art, which draws a bezel") end
	p.classicArt, p.style = false, "framed"
	if def.disabled() then fail(scenario, "greyed on Framed") end
end)

page("search says to switch Earlier art on for the gryphons, on Glass alone", {}, function(ns, p, scenario)
	local wants = ns.WindowLayout.parentsIf["appearance.gryphons"]
	if ns.WindowLayout.parents["appearance.gryphons"] ~= "appearance.classicArt" or not wants then
		fail(scenario, "nothing leads from the gryphons to Earlier art")
		return
	end
	p.style = "glass"
	if not wants() then fail(scenario, "not on Glass") end
	p.style = "frost"
	if wants() then fail(scenario, "on Frost Mage as well") end
end)

-- ------------------------------------------------------------ the cure's two buttons
local CLEANSE, PURIFY, KINGS = 4987, 1152, 20217
local REMOVE_CURSE, CURE_POISON = 2782, 8946

local CURE_NAMES = { [CLEANSE] = "Cleanse", [PURIFY] = "Purify", [REMOVE_CURSE] = "Remove Curse",
	[CURE_POISON] = "Cure Poison" }

local function cures(name, env, body)
	local scenario = P .. name
	Mock.reset()
	Mock.setFlavour(env.flavour or "vanilla")
	Mock.class = env.class
	Mock.knownSpells = env.known
	local base = C_Spell
	C_Spell = setmetatable({ GetSpellName = function(id) return CURE_NAMES[id] or base.GetSpellName(id) end }, { __index = base })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		local p = ns.db.profile.prompt
		p.cureFight, p.cureFightEach = true, true
		ns.CureFight:Refresh()
		local names = {}
		for i, spell in ipairs({ ns.CureFight.Chosen() }) do names[i] = spell.name end
		body(ns, p, scenario, names)
	end)
	C_Spell = base
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

cures("a paladin's second cure button has its switch and its key on the page",
	{ class = "PALADIN", known = { [KINGS] = true, [CLEANSE] = true, [PURIFY] = true } }, function(ns, p, scenario, names)
	if #names < 2 then fail(scenario, "SKIPPED -- the cures picked are " .. table.concat(names, ", ")) return end
	if not ns.CureFight:Button(2) then fail(scenario, "SKIPPED -- no second button") return end
	if option(ns, "cureFightEach").hidden() then fail(scenario, "A button for each cure is hidden") end
	if option(ns, "cureFightKey2").hidden() then fail(scenario, "its key is hidden") end
	p.cureFightEach = false
	if not option(ns, "cureFightKey2").hidden() then fail(scenario, "with one button, a key for a second") end
end)

cures("the cure's key names the spell it casts, and there is no second key with Shift set to Nothing",
	{ class = "DRUID", known = { [1126] = true, [REMOVE_CURSE] = true, [CURE_POISON] = true } }, function(ns, p, scenario, names)
	if #names < 2 then fail(scenario, "SKIPPED -- the cures picked are " .. table.concat(names, ", ")) return end
	local plain, other = ns.CureFight.Chosen()
	if plain.name == other.name then fail(scenario, "SKIPPED -- the two cures are named alike") return end
	option(ns, "cureFightPlain").set({}, tostring(other.cure.ranks[1]))
	option(ns, "cureFightShift").set({}, tostring(plain.cure.ranks[1]))
	Mock.bindings = { G = "JUMP" }
	Mock.printed = {}
	option(ns, "cureFightKey").set({}, "G")
	local said = table.concat(Mock.printed, "\n")
	if not said:find("it now casts " .. other.name, 1, true) then fail(scenario, "the plain press is " .. other.name .. ", chat says: " .. said) end
	Mock.bindings = { H = "JUMP" }
	Mock.printed = {}
	option(ns, "cureFightKey2").set({}, "H")
	said = table.concat(Mock.printed, "\n")
	if not said:find("it now casts " .. plain.name, 1, true) then fail(scenario, "Shift's is " .. plain.name .. ", chat says: " .. said) end
	if select(2, ns.CureFight.Face()) ~= other.name then fail(scenario, "the move mode's face is " .. tostring(select(2, ns.CureFight.Face()))) end
	option(ns, "cureFightShift").set({}, "none")
	if not option(ns, "cureFightKey2").hidden() then fail(scenario, "a key is offered for a button that is not there") end
	Mock.bindings = {}
end)
