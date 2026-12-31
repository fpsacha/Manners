-- The prompt look studio (Options/Window/WidgetsStage.lua, Layout.lua's
-- appearance page): the cloth over The prompt, with a sample of the
-- prompt, the look worn or tried on in the line under the name, the four moments, the alert tried
-- on the sample; a small map of the screen, the colours as they are, and the Font
-- list in each font's own face.
--
-- Every scenario name starts with "look-studio:".
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "look-studio: "

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session with the options window open on Look, as `class`.
local function with(scenario, spec, body)
	if type(spec) == "string" then spec = { class = spec } end
	Mock.reset()
	Mock.class = spec.class or "MAGE"
	FT.install()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		if spec.before then spec.before(ns) end
		ns.OpenOptions("appearance", true)
		local UI = ns.WindowUI
		local stage = ns.WindowStage and ns.WindowStage.Frame()
		if not stage then
			fail(scenario, "no sample over The prompt")
			return
		end
		body(ns, UI, stage)
		noErrors(scenario, ns)
	end)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function click(b)
	local fn = b:GetScript("OnClick")
	if fn then fn(b, "LeftButton") end
end

local function text(fs) return fs:GetText() or "" end

-- What the line under the page's name says of a look.
local function says(ns, key, trying)
	local title = ns.Looks.Card(key)
	return ns.L[trying and "Trying on" or "Wearing"] .. " |cfffff5e4" .. ns.WindowWidgets.Trim(title) .. "|r: "
end
local function named(UI, words) return text(UI.header.line):sub(1, #words) == words end

-- Whether a frame is secure, as the mock records it.
local function secure(f)
	return f._secureTemplate == true or f._secureHeader == true or f._protected == true
		or tostring(f._template or ""):find("Secure", 1, true) ~= nil
end

-- The words of a reason line, as the prompt says them: the template's first word.
local function lead(template) return tostring(template):match("^(%S+)") or "" end

-- The tab each control of the mock-up's studio is on (its LOOK_TAB_KEYS), by
-- the tab's key: the key of its first section.
local TABS = {
	{ "appearance.themes", "Look", { "appearance.classLook", "appearance.classicArt", "appearance.gryphons",
		"appearance.peekOnChange", "appearance.classicArtNote", "appearance.style" } },
	{ "appearance.colour", "Colour", { "appearance.accentByReason", "appearance.reasonPalette", "appearance.accentMode",
		"appearance.accentColor", "appearance.accentDead", "appearance.bgColor", "appearance.legend" } },
	{ "appearance.text", "Text on the prompt", { "appearance.font", "appearance.fontSize", "appearance.fontColor",
		"appearance.classColor", "appearance.textShadow", "appearance.showSub", "appearance.showGuild",
		"advanced.formatHelp", "advanced.format", "advanced.reasonOwed", "advanced.reasonTarget",
		"advanced.reasonGroup", "advanced.reasonNearby", "advanced.reasonAsked", "advanced.reasonSelf",
		"advanced.reasonRefresh", "advanced.reasonUnknown" } },
	{ "appearance.icon", "Icon and key", { "appearance.showIcon", "appearance.iconSize", "appearance.iconSizeCapped",
		"appearance.roundIcon", "appearance.iconFrame", "appearance.showCooldown", "appearance.keycap",
		"appearance.suppliesSize" } },
	{ "appearance.where", "Size and place", { "appearance.posPreset", "appearance.moveInEditMode",
		"appearance.scale", "appearance.alpha", "advanced.x", "advanced.y", "appearance.width",
		"appearance.height", "appearance.screenMap" } },
	{ "appearance.attention", "Alerts", { "appearance.flashStyle", "appearance.effects", "appearance.soundEnabled",
		"appearance.soundFile", "appearance.soundOwedOnly", "appearance.noSound", "appearance.tryAlert" } },
	{ "appearance.queue", "Waiting list", { "appearance.showCount", "appearance.showQueue", "appearance.queueRows",
		"appearance.clickRows" } },
	{ "appearance.hover", "Tooltip", { "appearance.tooltip", "appearance.tooltipPosition" } },
}

-- ------------------------------------------------------------------ the tabs
do
	local scenario = P .. "every part of The prompt holds its own controls, one under another in one order"
	with(scenario, "MAGE", function(ns, UI)
		local last = -1
		for _, tab in ipairs(TABS) do
			local first
			for _, sec in ipairs(UI.Model("appearance").sections) do if sec.key == tab[1] then first = sec end end
			if not first then fail(scenario, "no part " .. tab[1])
			elseif not (first.top and (first.y > last or first.y == last and first.column == 2)) then fail(scenario, tab[1] .. " is not under the part before it")
			else last = first.y end
		end
		for _, tab in ipairs(TABS) do
			for _, path in ipairs(tab[3]) do
				local w = UI.Where(path)
				if not w or w.page ~= "appearance" then fail(scenario, path .. " is not on The prompt") end
			end
		end
	end)
end

-- ------------------------------------------------------------------ the stage
do
	local scenario = P .. "the sample stands on the cloth over the page's rows and does not scroll, on The prompt alone"
	with(scenario, "MAGE", function(ns, UI, stage)
		if not stage:IsShown() then fail(scenario, "the sample is not shown on The prompt") end
		if stage:GetParent() ~= UI.hall.cloth then fail(scenario, "the sample does not stand on the cloth") end
		-- As deep a head for any look tried under the pointer: a change of head moves the page.
		local deep, row = UI.HEADER, UI.RowFor("appearance.style")
		for _, c in ipairs(row.cards) do
			if c:IsShown() then
				c:GetScript("OnEnter")(c)
				ns.RefreshOptionsDisplay()
				if UI.HEADER ~= deep then fail(scenario, c.key .. " tried on makes the head " .. UI.HEADER .. " deep, not " .. deep) end
				local s = UI.Measures().studio
				if stage.pic:GetHeight() > s.band + 1 then fail(scenario, c.key .. " is " .. stage.pic:GetHeight() .. " high in a band of " .. s.band) end
				c:GetScript("OnLeave")(c)
			end
		end
		ns.OpenOptions("who", true)
		if UI.HEADER >= deep then fail(scenario, "Buffs I give keeps the deep head") end
		if stage:IsShown() then fail(scenario, "the sample stays over Buffs I give") end
		ns.OpenOptions("appearance", true)
		if not stage:IsShown() then fail(scenario, "the sample does not come back with The prompt") end
	end)
end

do
	local scenario = P .. "the sample wears the look and says what the prompt says"
	with(scenario, { class = "MAGE", before = function(ns) ns.db.profile.prompt.style = "frost" end }, function(ns, UI, stage)
		local p = ns.db.profile.prompt
		local pic = stage.pic
		-- The look's own pieces, laid as the prompt lays them; Earlier art, its card's picture.
		local d = ns.PaintedData.frost
		for i, part in ipairs({ "left", "middle", "right" }) do
			if not pic.bar.pieces[i]:IsShown() or pic.bar.pieces[i]:GetTexture() ~= d[part].file then
				fail(scenario, "the sample's " .. part .. " piece is " .. tostring(pic.bar.pieces[i]:GetTexture()))
			end
		end
		if pic.shot:IsShown() then fail(scenario, "the card's picture is drawn under the painting") end
		if not text(pic.lines.name):find("Anna Aim", 1, true) then fail(scenario, "the name line reads " .. text(pic.lines.name)) end
		if text(pic.lines.reason) ~= ns.L["buffed you"] then fail(scenario, "the reason line reads " .. text(pic.lines.reason)) end
		if not named(UI, says(ns, "frost")) then fail(scenario, "the head reads " .. text(UI.header.line)) end
		if not stage.pic:IsShown() or secure(stage) or secure(stage.pic) then
			fail(scenario, "the sample is secure or hidden")
		end
		-- The settings, live.
		p.showSub = false
		ns.RefreshOptionsDisplay()
		if pic.lines.reason:IsShown() then fail(scenario, "with the second line off, the reason is drawn") end
		p.showSub = true
		p.showIcon = false
		ns.RefreshOptionsDisplay()
		if pic.icon:IsShown() or pic.cover:IsShown() then fail(scenario, "with the icon off, it is still drawn") end
		p.classicArt = true
		ns.RefreshOptionsDisplay()
		if pic.file ~= ns.Looks.PreviewFile("frost") or not pic.shot:IsShown() or pic.bar.pieces[1]:IsShown() then
			fail(scenario, "under Earlier art the sample is not its card's picture: " .. tostring(pic.file))
		end
		if pic:GetWidth() ~= 300 or pic:GetHeight() ~= 75 then
			fail(scenario, ("the picture is %sx%s, not 300x75"):format(tostring(pic:GetWidth()), tostring(pic:GetHeight())))
		end
		if pic.icon:IsShown() or not pic.cover:IsShown() then fail(scenario, "with the icon off, the picture's is not covered") end
		p.showIcon, p.classicArt = true, false
		p.accentMode = "stripe"
		ns.RefreshOptionsDisplay()
		if not pic.stripe:IsShown() or pic.ring:IsShown() or pic.ringRound:IsShown() then fail(scenario, "Put the colour on a stripe draws a ring") end
		p.accentMode = "icon"
		ns.RefreshOptionsDisplay()
		if pic.stripe:IsShown() or not pic.ringRound:IsShown() then fail(scenario, "Put the colour on the icon draws a stripe") end
		p.alpha = 0.5
		ns.RefreshOptionsDisplay()
		if math.abs(pic:GetAlpha() - 0.5) > 0.01 then fail(scenario, "Opacity is not on the sample: " .. tostring(pic:GetAlpha())) end
		p.alpha = 1
		local wide = pic:GetWidth()
		p.scale = 0.6
		ns.RefreshOptionsDisplay()
		if not (pic:GetWidth() < wide) then fail(scenario, "Scale does not size the sample") end
		p.scale = 1
		local small = pic.lineSize.name
		p.fontSize = 20
		ns.RefreshOptionsDisplay()
		if not (pic.lineSize.name and small and pic.lineSize.name > small) then fail(scenario, "Font size is not on the sample") end
	end)
end

do
	-- Was "the arrows step through the looks": the stage has no arrows since the
	-- gallery shows every look at once, and a click there is the one way to wear one.
	local scenario = P .. "no arrows on the stage; a gallery click commits"
	with(scenario, "MAGE", function(ns, UI, stage)
		local p = ns.db.profile.prompt
		if stage.prev or stage.next then fail(scenario, "the stage still has its arrows") end
		local row = UI.RowFor("appearance.style")
		local was = p.style
		local card
		for _, c in ipairs(row and row.cards or {}) do
			if c:IsShown() and c.key ~= was then card = c break end
		end
		if not card then fail(scenario, "SKIPPED -- no other card") return end
		click(card)
		ns.RefreshOptionsDisplay()
		if p.style ~= card.key then fail(scenario, ("a click on %s left the style %s"):format(card.key, tostring(p.style))) end
		if not named(UI, says(ns, card.key)) then fail(scenario, "after the click the head reads " .. text(UI.header.line)) end
	end)
end

do
	local scenario = P .. "a look tried on is named as Trying on, and goes back"
	with(scenario, "MAGE", function(ns, UI, stage)
		local p = ns.db.profile.prompt
		local row = UI.RowFor("appearance.style")
		local own = p.style
		local card
		for _, c in ipairs(row.cards) do
			if c:IsShown() and c.key ~= own then card = c break end
		end
		if not card then fail(scenario, "SKIPPED -- no other card") return end
		local enter, leave = card:GetScript("OnEnter"), card:GetScript("OnLeave")
		enter(card)
		if not named(UI, says(ns, card.key, true)) then fail(scenario, "tried on, the head reads " .. text(UI.header.line)) end
		if text(stage.note) ~= ns.L["Trying on. Click the look to wear it."] then fail(scenario, "the note reads " .. text(stage.note)) end
		if stage.pic.bar.data ~= ns.PaintedData[card.key] then fail(scenario, "the sample does not wear the look tried") end
		leave(card)
		if p.style ~= own then fail(scenario, "the look tried stays on the prompt") end
		if not named(UI, says(ns, own)) then fail(scenario, "back, the head reads " .. text(UI.header.line)) end
	end)
end

do
	local scenario = P .. "the four moments change the sample's words and its waiting list"
	with(scenario, "MAGE", function(ns, UI, stage)
		local p = ns.db.profile.prompt
		p.showQueue = true
		p.queueRows = 4
		ns.RefreshOptionsDisplay()
		local chosen = {}
		for _, b in ipairs(stage.moments) do chosen[b.id] = b end
		for _, id in ipairs({ "owed", "group", "stranger", "queue" }) do
			if not chosen[id] then fail(scenario, "no button for " .. id) return end
		end
		click(chosen.group)
		if not text(stage.pic.lines.name):find("Gwen Hollow", 1, true) then fail(scenario, "My group shows " .. text(stage.pic.lines.name)) end
		if not text(stage.pic.lines.reason):find(lead(p.reasonGroup), 1, true) then fail(scenario, "My group says " .. text(stage.pic.lines.reason)) end
		if stage.list:IsShown() then fail(scenario, "the waiting list is drawn for one person") end
		click(chosen.stranger)
		if not text(stage.pic.lines.reason):find(lead(p.reasonNearby), 1, true) then fail(scenario, "A passer-by says " .. text(stage.pic.lines.reason)) end
		click(chosen.queue)
		if not stage.list:IsShown() then fail(scenario, "Others waiting draws no list") end
		local n = 0
		for _, r in ipairs(stage.list.rows) do
			if r:IsShown() then n = n + 1 end
		end
		if n ~= 4 then fail(scenario, ("the list has %d rows, not the 4 asked for"):format(n)) end
		-- Beside the sample, clear of it and of the page's end.
		local _, picRight = FT.span(stage.pic, "x")
		local listLeft, listRight = FT.span(stage.list, "x")
		if not (picRight and listLeft and listLeft > picRight + 16) then fail(scenario, "the list stands on the sample") end
		if listRight - (FT.span(stage, "x")) > stage.left + stage.room + 1 then fail(scenario, "the list runs past the page") end
		p.showQueue = false
		ns.RefreshOptionsDisplay()
		if stage.list:IsShown() then fail(scenario, "the list is drawn with List the next few below off") end
		click(chosen.owed)
		if text(stage.pic.lines.reason) ~= ns.L["buffed you"] then fail(scenario, "Buffed me says " .. text(stage.pic.lines.reason)) end
	end)
end

do
	local scenario = P .. "Show a sample and Move are the window's own buttons, by Home's own names"
	with(scenario, "MAGE", function(ns, UI, stage)
		local began = 0
		local move = ns.PromptMove
		local was = move.Begin
		move.Begin = function() began = began + 1 end
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		if text(stage.show.label) ~= ns.L["Show a sample"] or text(stage.move.label) ~= ns.L["Move"] then fail(scenario, "the button reads " .. text(stage.show.label)) end
		-- Both at the page's left edge under the sample, Move the page's gold button.
		if stage.move.primary ~= true or stage.show.primary then fail(scenario, "Move is not the gold button") end
		local showLeft, showRight = FT.span(stage.show, "x")
		local moveLeft, moveRight = FT.span(stage.move, "x")
		if not (showLeft and math.abs(showLeft - (FT.span(stage, "x")) - stage.left) < 1 and moveRight) then
			fail(scenario, ("Show a sample starts at %s"):format(tostring(showLeft)))
		end
		if not (showRight and moveLeft and showRight < moveLeft and showLeft) then fail(scenario, "Show a sample is not left of Move") end
		click(stage.show)
		if not ns.Prompt:InTest() then fail(scenario, "Show a sample did not show the prompt") end
		if text(stage.show.label) ~= ns.L["Hide the sample"] then fail(scenario, "the button then reads " .. text(stage.show.label)) end
		click(stage.show)
		if ns.Prompt:InTest() then fail(scenario, "Hide the sample left the prompt up") end
		click(stage.move)
		if began ~= 1 then fail(scenario, "Move began the move mode " .. began .. " times") end
		-- In a fight: nothing to show or move, and a click does nothing.
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		if stage.move:IsEnabled() then fail(scenario, "Move is live in a fight") end
		if stage.show:IsEnabled() then fail(scenario, "Show a sample is live in a fight") end
		Mock.inCombat = false
		move.Begin = was
	end)
end

do
	local scenario = P .. "the sample is never the secure prompt and holds no keyboard"
	with(scenario, "MAGE", function(ns, UI, stage)
		local button = ns.Prompt:GetButton()
		local before = button and button:GetAttribute("macrotext")
		local function walk(f, depth)
			if secure(f) then fail(scenario, "a frame of the stage is protected") end
			if f.IsKeyboardEnabled and f:IsKeyboardEnabled() then fail(scenario, "a frame of the stage holds the keyboard") end
			for _, kid in ipairs({ f:GetChildren() }) do walk(kid, depth + 1) end
		end
		walk(stage, 0)
		-- A look tried under the pointer and put back, as the stage follows it.
		local row = UI.RowFor("appearance.style")
		for _, c in ipairs(row and row.cards or {}) do
			if c:IsShown() and c.key ~= ns.db.profile.prompt.style then
				c:GetScript("OnEnter")(c)
				c:GetScript("OnLeave")(c)
				break
			end
		end
		if button and button:GetAttribute("macrotext") ~= before then fail(scenario, "trying a look on the stage wrote the secure button's macro") end
		-- Hovering the sample shows a tooltip, which is the game's plain one.
		local enter = stage.pic:GetScript("OnEnter")
		if enter then enter(stage.pic) end
		if button and button:GetAttribute("macrotext") ~= before then fail(scenario, "the sample's tooltip touched the secure button") end
		for _, line in ipairs(ns.WindowStage.TipLines() or {}) do
			if tostring(line[1]):find("%%s") then fail(scenario, "a tooltip line keeps its %s: " .. tostring(line[1])) end
		end
	end)
end

-- ------------------------------------------------------------------ the alert
do
	local scenario = P .. "Try it on the preview flashes the sample and plays the sound the settings give"
	with(scenario, "MAGE", function(ns, UI, stage)
		local p = ns.db.profile.prompt
		local snd = ns.db.profile.sound
		UI.ShowPart("appearance", "appearance.attention")
		local try = UI.RowFor("appearance.tryAlert")
		if not (try and UI.RowShown("appearance.tryAlert") and try.button) then
			fail(scenario, "no Try it on the preview button on Alerts")
			return
		end
		p.flashStyle = "pulse"
		snd.enabled = true
		snd.owedOnly = false
		Mock.sounds = {}
		click(try.button)
		if not stage.pic.flash:IsShown() or not stage.pic:GetScript("OnUpdate") then fail(scenario, "no flash on the sample") end
		if #Mock.sounds ~= 1 then fail(scenario, ("the sound played %d times"):format(#Mock.sounds)) end
		if text(stage.note) == "" then fail(scenario, "the stage says nothing of what played") end
		-- The flash ends by itself and takes its OnUpdate away.
		local step = stage.pic:GetScript("OnUpdate")
		if step then
			step(stage.pic, 0.5)
			step(stage.pic, 2)
		end
		if stage.pic:GetScript("OnUpdate") or stage.pic.flash:IsShown() then fail(scenario, "the flash runs on after its time") end
		-- Off: no flash, and says so.
		p.flashStyle = "off"
		snd.enabled = false
		Mock.sounds = {}
		click(try.button)
		if stage.pic:GetScript("OnUpdate") then fail(scenario, "Flash off still flashes") end
		if #Mock.sounds ~= 0 then fail(scenario, "Play a sound off still played") end
		if not text(stage.note):find(ns.L["No flash."], 1, true) then fail(scenario, "the note does not say there was no flash: " .. text(stage.note)) end
		-- Only for people who buff me: a group member makes none.
		snd.enabled = true
		snd.owedOnly = true
		for _, b in ipairs(stage.moments) do
			if b.id == "group" then click(b) end
		end
		Mock.sounds = {}
		click(try.button)
		if #Mock.sounds ~= 0 then fail(scenario, "a sound for a group member with Only for people who buff me on") end
	end)
end

-- ------------------------------------------------------------------ the map
do
	local scenario = P .. "the map of the screen puts the prompt where it sits and a click picks a place"
	with(scenario, "MAGE", function(ns, UI, stage)
		UI.ShowPart("appearance", "appearance.where")
		local row = UI.RowFor("appearance.screenMap")
		if not (row and UI.RowShown("appearance.screenMap") and row.spots) then
			fail(scenario, "no map on Size and place")
			return
		end
		if #row.spots ~= #ns.POSITION_PRESETS then fail(scenario, #row.spots .. " places on the map") end
		local bars, minimap
		for _, b in ipairs(row.spots) do
			if b.key == "bars" then bars = b elseif b.key == "minimap" then minimap = b end
		end
		if not (bars and minimap) then fail(scenario, "no spot for the bars or the minimap") return end
		-- The prompt stands on the spot of the preset it is on.
		local function topLeft(f) local pt = f.points and f.points[1] return pt and pt[4], pt and pt[5] end
		local px, py = topLeft(row.prompt)
		local bx, by = topLeft(bars)
		if not (px and bx and math.abs(px - bx) < 2 and math.abs(py - by) < 2) then
			fail(scenario, "the prompt is not on the bars' spot")
		end
		click(minimap)
		if ns.CurrentPositionPreset() ~= "minimap" then fail(scenario, "a click on the minimap's spot picked " .. tostring(ns.CurrentPositionPreset())) end
		ns.RefreshOptionsDisplay()
		px, py = topLeft(row.prompt)
		local mx, my = topLeft(minimap)
		if not (px and mx and math.abs(px - mx) < 2 and math.abs(py - my) < 2) then
			fail(scenario, "the prompt did not move to the minimap's spot")
		end
	end)
end

-- ------------------------------------------------------------------ the colours
do
	local scenario = P .. "the colours list the five reasons as the palette has them"
	with(scenario, "MAGE", function(ns, UI, stage)
		UI.ShowPart("appearance", "appearance.colour")
		local row = UI.RowFor("appearance.legend")
		if not (row and UI.RowShown("appearance.legend") and row.rows) then
			fail(scenario, "no list of colours on Colour")
			return
		end
		if #row.rows ~= 5 then fail(scenario, #row.rows .. " colours") end
		-- As they are offered: tests/scenarios/options-appearance.lua holds the switch's own words to it.
		local order = { "target", "owed", "asked", "group", "nearby" }
		for i, reason in ipairs(order) do
			local r, g, b = ns.Prompt:AccentColor(reason)
			local c = row.rows[i].swatch._color or {}
			local sr, sg, sb = c[1], c[2], c[3]
			if not (sr and math.abs(sr - r) < 0.01 and math.abs(sg - g) < 0.01 and math.abs(sb - b) < 0.01) then
				fail(scenario, reason .. "'s swatch is not its colour")
			end
		end
		ns.db.profile.prompt.reasonPalette = "colourblind"
		ns.RefreshOptionsDisplay()
		local r = ns.Prompt:AccentColor("target")
		local sr = (row.rows[1].swatch._color or {})[1]
		if not (sr and math.abs(sr - r) < 0.01) then fail(scenario, "the colour-blind set is not on the swatches") end
	end)
end

-- ------------------------------------------------------------------ the fonts
do
	local scenario = P .. "the Font list shows each font in its own face"
	with(scenario, "MAGE", function(ns, UI, stage)
		UI.ShowPart("appearance", "appearance.text")
		local row = UI.RowFor("appearance.font")
		if not (row and row.field) then fail(scenario, "no Font list on Text on the prompt") return end
		local saved = rawget(_G, "MenuUtil")
		MenuUtil = nil
		local fn = row.field:GetScript("OnClick")
		if fn then fn(row.field) end
		MenuUtil = saved
		local list = ns.WindowWidgets.choiceList
		if not (list and list.screen:IsShown()) then fail(scenario, "the list did not open") return end
		local LSM = LibStub("LibSharedMedia-3.0")
		local checked = 0
		for _, button in ipairs(list.buttons) do
			if button:IsShown() and button.key then
				local want = LSM:Fetch("font", button.key, true)
				local got = button.text:GetFont()
				if want and got ~= want then fail(scenario, ("%s is drawn in %s, not its own %s"):format(button.key, tostring(got), tostring(want))) end
				checked = checked + 1
			end
		end
		if checked == 0 then fail(scenario, "no font in the list") end
		list.screen:Hide()
	end)
end
