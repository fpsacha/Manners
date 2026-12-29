-- The prompt look studio (Options/Window/WidgetsStage.lua, Layout.lua's
-- appearance page): eight tabs under a stage that holds a sample of the
-- prompt, the look worn or tried on, the four moments, the alert tried on the
-- sample, a small map of the screen, the colours as they are, and the Font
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
			fail(scenario, "no stage over the Look tabs")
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
	local scenario = P .. "eight tabs, each with its own controls, in the mock-up's order"
	with(scenario, "MAGE", function(ns, UI)
		local shown = UI.SubsShown("appearance")
		if #shown ~= #TABS then
			fail(scenario, ("%d tabs, not %d"):format(#shown, #TABS))
			return
		end
		for i, tab in ipairs(TABS) do
			local sub = shown[i]
			if sub.key ~= tab[1] then fail(scenario, ("tab %d is %s, not %s"):format(i, tostring(sub.key), tab[1])) end
			if UI.Plain(UI.SubLabel(sub)) ~= ns.L[tab[2]] then
				fail(scenario, ("tab %d is called %s, not %s"):format(i, UI.Plain(UI.SubLabel(sub)), tab[2]))
			end
			for _, path in ipairs(tab[3]) do
				local w = UI.Where(path)
				if w and not (w.sec.sub and w.sec.sub.key == tab[1]) then
					fail(scenario, path .. " is not on the " .. tab[2] .. " tab")
				end
			end
		end
		if UI.NoAll("appearance") ~= true then fail(scenario, "Look has an All tab") end
	end)
end

-- ------------------------------------------------------------------ the stage
do
	local scenario = P .. "the stage is pinned over the page and its parts are in the short list, on Prompt look alone"
	with(scenario, "MAGE", function(ns, UI, stage)
		if not stage:IsShown() then fail(scenario, "the stage is not shown on Look") end
		-- The page is its section's only one: the list names its parts, and the bar holds
		-- the stage alone.
		local rows = 0
		for _, b in ipairs(UI.side.subs) do if b:IsShown() and b.page == "appearance" then rows = rows + 1 end end
		if rows ~= #TABS then fail(scenario, ("%d parts in the short list, not %d"):format(rows, #TABS)) end
		for _, c in ipairs(UI.subbar.chips) do
			if c:IsShown() then fail(scenario, "a tab over the page as well: " .. text(c.label)) end
		end
		if UI.subbar.height ~= stage:GetHeight() then fail(scenario, "the bar is not the stage's own height") end
		if UI.subbar.split:IsShown() then fail(scenario, "a hairline with no tabs") end
		if UI.view.top < UI.HEADER + UI.subbar.height then fail(scenario, "the page starts over the stage") end
		-- Beside another page in the section the parts would be tabs, under the stage.
		local real = UI.SubsInList
		UI.SubsInList = function(id) return id ~= "appearance" and real(id) end
		ns.RefreshOptionsDisplay()
		local first = UI.subbar.chips[1]
		local at = first and first.points and first.points[1]
		if not (at and -at[5] >= stage:GetHeight()) then fail(scenario, "the first tab is not under the stage") end
		if UI.subbar.height <= stage:GetHeight() then fail(scenario, "the bar does not hold the stage and the tabs") end
		-- A hairline between the first tab and the second, which is no tab.
		local second = UI.subbar.chips[2]
		local split = UI.subbar.split
		local sp = split and split.points and split.points[1]
		local bt = second and second.points and second.points[1]
		if not (split and split:IsShown() and sp and at and bt) then
			fail(scenario, "no hairline after the first tab")
		elseif not (sp[4] > at[4] + first:GetWidth() and sp[4] + split:GetWidth() < bt[4]) then
			fail(scenario, ("the hairline (%s) is not between the first tab (%s, %s wide) and the second (%s)"):format(
				tostring(sp[4]), tostring(at[4]), tostring(first:GetWidth()), tostring(bt[4])))
		end
		for _, c in ipairs(UI.subbar.chips) do
			if c == split then fail(scenario, "the hairline is one of the tabs") end
		end
		UI.SubsInList = real
		ns.RefreshOptionsDisplay()
		-- Pinned: the page scrolls inside the room under the bar.
		if UI.view.top < UI.HEADER + UI.subbar.height then fail(scenario, "the page starts over the stage") end
		ns.OpenOptions("who", true)
		if stage:IsShown() then fail(scenario, "the stage stays over Buffs I give") end
		if split and split:IsShown() then fail(scenario, "the hairline stays over Buffs I give") end
		ns.OpenOptions("appearance", true)
		if not stage:IsShown() then fail(scenario, "the stage does not come back with Look") end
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
		if text(stage.name) ~= (ns.Looks.Card("frost")) then fail(scenario, "the name reads " .. text(stage.name)) end
		if text(stage.eyebrow):lower() ~= ns.L["Wearing"]:lower() then fail(scenario, "the label reads " .. text(stage.eyebrow)) end
		-- Wearing on the name's line, the name after it.
		local np = stage.name.points and stage.name.points[1]
		if not (np and np[2] == stage.eyebrow and np[1] == "BOTTOMLEFT" and np[3] == "BOTTOMRIGHT") then
			fail(scenario, "the name is not on Wearing's line")
		end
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
		if text(stage.name) ~= (ns.Looks.Card(card.key)) then fail(scenario, "the stage still names the old look: " .. text(stage.name)) end
		if text(stage.eyebrow):lower() ~= ns.L["Wearing"]:lower() then fail(scenario, "after the click the label reads " .. text(stage.eyebrow)) end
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
		if text(stage.eyebrow):lower() ~= ns.L["Trying on"]:lower() then fail(scenario, "the label reads " .. text(stage.eyebrow)) end
		if text(stage.name) ~= (ns.Looks.Card(card.key)) then fail(scenario, "the stage names " .. text(stage.name)) end
		if stage.pic.bar.data ~= ns.PaintedData[card.key] then fail(scenario, "the sample does not wear the look tried") end
		leave(card)
		if p.style ~= own then fail(scenario, "the look tried stays on the prompt") end
		if text(stage.eyebrow):lower() ~= ns.L["Wearing"]:lower() then fail(scenario, "back, the label reads " .. text(stage.eyebrow)) end
		if text(stage.name) ~= (ns.Looks.Card(own)) then fail(scenario, "back, the stage names " .. text(stage.name)) end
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
		-- The well holds the room any look's sample may take, and the list under it.
		local pic = stage.band
		if not (pic >= stage.pic:GetHeight()) or stage.well:GetHeight() ~= pic + 4 * 17 + 6 + 16 then
			fail(scenario, ("with the list the well is %s high"):format(tostring(stage.well:GetHeight())))
		end
		p.showQueue = false
		ns.RefreshOptionsDisplay()
		if stage.list:IsShown() then fail(scenario, "the list is drawn with List the next few below off") end
		if stage.well:GetHeight() ~= pic + 16 then
			fail(scenario, ("without the list the well is %s high, not %s"):format(tostring(stage.well:GetHeight()), tostring(pic + 16)))
		end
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
		-- Both at the right, under the well: Move ends where the well does.
		local _, wellRight = FT.span(stage.well, "x")
		local showLeft, showRight = FT.span(stage.show, "x")
		local moveLeft, moveRight = FT.span(stage.move, "x")
		if not (wellRight and moveRight and math.abs(moveRight - wellRight) < 1) then
			fail(scenario, ("Move ends at %s, the well at %s"):format(tostring(moveRight), tostring(wellRight)))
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
		UI.ShowSub("appearance", "appearance.attention")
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
		UI.ShowSub("appearance", "appearance.where")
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
		UI.ShowSub("appearance", "appearance.colour")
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
		UI.ShowSub("appearance", "appearance.text")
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
