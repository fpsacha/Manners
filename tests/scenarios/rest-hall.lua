-- The last pages of the hall and what goes through all of them: Profiles as cards
-- (Options/Window/WidgetsProfiles.lua), the results of the search and What I changed
-- (WindowSearch.lua), the first setup's own window (FirstSetup.lua), the motion
-- (WidgetsPlates.lua) and a gamepad's way through the window (WindowPad.lua). The prompt's cloth is
-- in look-studio.lua and lookpage.lua, Help in diagnostics-page.lua.
--
-- Every scenario name starts with "rest-hall: " so the mutations in
-- tests/mutations/rest-hall.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "rest-hall: "

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.6) end
local function click(b) b:GetScript("OnClick")(b, "LeftButton") end

-- Where a frame is, by the anchors as the client lays them (the mock's own answer knows no parent).
local function edges(f)
	local l, r = FT.span(f, "x")
	local b, t = FT.span(f, "y")
	if not (l and b) then return nil end
	return l, r, t, b
end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local pad = rawget(_G, "C_GamePad")
	local ok, err = pcall(function()
		Mock.class = opts.class or "MAGE"
		Mock.screenWidth, Mock.screenHeight = 2100, 1400
		if opts.locale then Mock.locale = opts.locale end
		if opts.pad then rawset(_G, "C_GamePad", { IsEnabled = function() return true end }) end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.db.profile.firstRun = opts.new and "ask" or "answered"
		if opts.ledger then
			ns.db.char.ledger = { entries = opts.ledger }
			ns.owed = {}
			for _, e in ipairs(opts.ledger) do if e.state == "owed" then ns.owed[e.name] = { at = GetTime() } end end
		end
		ns.WindowUI.Pad.Edges = edges
		if opts.before then opts.before(ns) end
		if opts.page then
			ns.OpenOptions(opts.page)
			ns.Prompt:ExitTest()
			ns.WindowUI.SetWindowSize(opts.w or 1291, opts.h or 1161)
		end
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "C_GamePad", pad)
	Mock.inCombat = false
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ profiles
do
	local scenario = P .. "every profile is a card, the one in use with your face, the picked one on cloth, and a click picks"
	with(scenario, { page = "profiles", before = function(ns)
		-- Two of them, as the library lists them.
		ns.db.sv = Mock.sv
		ns.db.sv.profiles, ns.db.sv.profileKeys = { Default = ns.db.profile, Raid = {} }, { ["Somebody - Here"] = "Raid" }
		ns.db.GetCurrentProfile = function() return "Default" end
		ns.db.GetProfiles = function(_, out)
			out = out or {}
			out[1], out[2] = "Default", "Raid"
			return out, 2
		end
	end }, function(ns, UI)
		local row = UI.RowFor("profiles.choose")
		if row.kind ~= "profiles" or row.count ~= 2 then fail(scenario, "the profiles are " .. tostring(row.kind) .. ", " .. tostring(row.count)) return end
		local mine, raid = row.cards[1], row.cards[2]
		if mine.key ~= "Default" or raid.key ~= "Raid" then fail(scenario, "the one in use does not come first") end
		if not (mine.face:IsShown() and mine.used:IsShown() and not mine.icon:IsShown()) then fail(scenario, "the one in use has not your face, or does not say so") end
		if raid.face:IsShown() or raid.used:IsShown() or not raid.icon:IsShown() then fail(scenario, "another one has your face, or no book") end
		if not mine.on or raid.on then fail(scenario, "the picked one is not the one on cloth") end
		if UI.RowShown("profiles.use") then fail(scenario, "Use is there for the profile in use") end
		-- The head says which one that is.
		if not (UI.header.line:GetText() or ""):find("Default", 1, true) then fail(scenario, "the head says " .. tostring(UI.header.line:GetText())) end
		click(raid)
		UI.Refresh()
		if ns.Profiles.Picked() ~= "Raid" or not raid.on or mine.on then fail(scenario, "a click did not pick the card") end
		if ns.Profiles.Current() ~= "Default" then fail(scenario, "picking a card changed the profile") end
		if not UI.RowShown("profiles.use") then fail(scenario, "no Use for the one picked") end
		-- Side by side under the page's halves, one height.
		if not near(raid:GetWidth(), mine:GetWidth()) or not near(raid:GetHeight(), mine:GetHeight()) or raid.points[1][4] <= mine:GetWidth() then
			fail(scenario, "the two cards are not side by side and alike")
		end
		if row.frame:GetHeight() < 79 then fail(scenario, "the cards take nothing of the room the window has over: " .. row.frame:GetHeight()) end
	end)
end

do
	local scenario = P .. "switching by place is off until its switch is on, and shows what it would do"
	with(scenario, { page = "profiles" }, function(ns, UI)
		local sec = UI.Where("profiles.autoEnabled").sec
		if not (sec.isOff and sec.offPart and sec.offPart:IsShown() and sec.offPart.art.name == "places") then fail(scenario, "it shows no picture of it") end
		if UI.RowShown("profiles.auto_raid") then fail(scenario, "a rule is asked for while it is off") end
		if sec.head ~= UI.Where("profiles.autoEnabled").e then fail(scenario, "its switch does not stand in its heading") end
	end)
	-- However many lines the sentence takes, it stands under the picture.
	with(scenario, { page = "profiles", before = function(ns)
		local off = ns.WindowLayout.pages.profiles.sections
		for _, sec in ipairs(off) do if sec.key == "profiles.auto" then sec.off.says = string.rep("Un profil que vous choisissez reste. ", 9) end end
	end }, function(ns, UI)
		local part = UI.Where("profiles.autoEnabled").sec.offPart
		local foot = FT.span(part.art, "y")
		local _, top = FT.span(part.says, "y")
		if not (foot and top and top <= foot + 1) then fail(scenario, ("a long sentence stands %s into the picture"):format(tostring(top and foot and top - foot))) end
	end)
end

-- ------------------------------------------------------------------ search, what I changed
do
	local scenario = P .. "what was found fills the page, each with its page's sign, and the head says how much it is"
	with(scenario, { page = "general" }, function(ns, UI)
		local s, L = UI.search, ns.L
		s.box:SetText("buff")
		UI.RunSearch()
		local tall = s.rows
		if tall <= 8 then fail(scenario, "the tall window shows no more than " .. tall) end
		for i = 1, tall do
			local b = s.buttons[i]
			if not b:IsShown() then fail(scenario, "row " .. i .. " is empty") break end
			if not b.icon:IsShown() then fail(scenario, tostring(b.label:GetText()) .. " has no sign") end
			if b.ribbon:IsShown() then fail(scenario, "what was found has the ribbon of a changed setting") end
		end
		local _, _, _, foot = FT.span(s.buttons[tall], "y")
		local want = L["%s: %s"]:format("|cfffff5e4buff|r", L["%d settings"]:format(#s.found))
		if UI.header.line:GetText() ~= want then fail(scenario, "the head says " .. tostring(UI.header.line:GetText())) end
		-- The page by the word it has in the rail.
		s.box:SetText("whisper a thank-you")
		UI.RunSearch()
		if not (s.buttons[1].where:GetText() or ""):find("^" .. L["Words"] .. " > ") then fail(scenario, "the way there reads " .. tostring(s.buttons[1].where:GetText())) end
		-- Fewer in a low window, none of them under its foot.
		UI.SetWindowSize(1100, 720)
		s.box:SetText("buff")
		UI.RunSearch()
		if s.rows >= tall then fail(scenario, "a low window has as many as a tall one") end
		if s.buttons[s.rows + 1] and s.buttons[s.rows + 1]:IsShown() then fail(scenario, "a row of the tall window is left") end
		if s.y0 + s.rows * 54 + 44 > UI.HEIGHT - UI.HEADER - UI.FOOTER then fail(scenario, "the last row or the buttons are under the foot") end
	end)
end

do
	local scenario = P .. "nothing found has the unlit candle; what was changed has its ribbon, and nothing changed says so"
	with(scenario, { page = "general" }, function(ns, UI)
		local s = UI.search
		s.box:SetText("zzqq")
		UI.RunSearch()
		if not (s.empty.says:IsShown() and s.empty.candle.foot:IsShown()) or s.empty.candle.lit then fail(scenario, "no unlit candle over nothing found") end
		ns.db.profile.filters.skipFighting = not ns.db.profile.filters.skipFighting
		local list = UI.ShowChanged()
		if #list ~= 1 then fail(scenario, #list .. " changed, not 1") return end
		if s.empty.says:IsShown() then fail(scenario, "the candle stays over a list") end
		if not (s.buttons[1]:IsShown() and s.buttons[1].ribbon:IsShown()) then fail(scenario, "a changed setting has no ribbon in the list") end
		if UI.header.line:GetText() ~= ns.L["1 setting"] then fail(scenario, "the head says " .. tostring(UI.header.line:GetText())) end
		ns.db.profile.filters.skipFighting = not ns.db.profile.filters.skipFighting
		UI.ShowChanged()
		if s.empty.says:GetText() ~= ns.L["Nothing changed from the defaults."] or not s.empty.says:IsShown() then fail(scenario, "nothing changed is not said") end
	end)
end

-- ------------------------------------------------------------------ one gold thing
do
	local scenario = P .. "no page has two gold buttons, whatever holds the prompt back"
	local function gold(f, out)
		for _, kid in ipairs({ f:GetChildren() }) do
			if kid:IsShown() then
				if kid.primary == true and kid.plate and kid.plate.file == "Gold" then out[#out + 1] = kid.label:GetText() or "?" end
				gold(kid, out)
			end
		end
		return out
	end
	for _, state in ipairs({ "on", "off", "snoozed" }) do
		with(scenario, { page = "appearance", before = function(ns)
			if state == "off" then ns.db.profile.enabled = false elseif state == "snoozed" then ns.addon:HandleSlash("snooze 15") end
		end }, function(ns, UI)
			for _, id in ipairs({ "appearance", "profiles", "diagnostics" }) do
				ns.OpenOptions(id)
				ns.Prompt:ExitTest()
				UI.Refresh()
				local found = gold(UI.frame, {})
				if #found > 1 then fail(scenario, ("%s, %s: %s"):format(id, state, table.concat(found, ", "))) end
				if id == "appearance" and state == "on" and found[1] ~= ns.L["Move"] then fail(scenario, "Move is not gold on The prompt") end
			end
			ns.StopSnooze(true)
		end)
	end
end

-- ------------------------------------------------------------------ the first setup
do
	local scenario = P .. "the first setup stands in the hall: its question on cloth, the picked card on cloth, and nothing of a step cut off"
	for _, locale in ipairs({ "enUS", "frFR", "deDE" }) do with(scenario, { new = true, locale = locale }, function(ns, UI, W)
		local FS = ns.FirstSetup
		FS.Open(true)
		-- (As long a line as a translation may have.)
		if locale == "frFR" then
			click(FS.window.next)
			local _, page = FS.At()
			page.line:SetText(string.rep("Choisissez-en autant que vous voulez. ", 7))
			FS.Paint()
		end
		local w = FS.window
		if not (w.cloth and w.cloth:IsShown() and w.cloth.ground:GetTexture() == W.ART .. "Cloth") then fail(scenario, "no cloth") return end
		local seen, deep = {}, {}
		for _ = 1, 12 do
			local key, page = FS.At()
			if seen[key] then break end
			seen[key], deep[key] = true, w.cloth:GetHeight()
			local _, right = FT.span(w, "x")
			local left = FT.span(w, "x")
			local low, high = FT.span(w, "y")
			if page.title then
				local c = page.title._textColor or {}
				if not (near(c[1], W.Theme.onCloth[1], 0.01) and near(c[3], W.Theme.onCloth[3], 0.01)) then fail(scenario, key .. ": the question is not written for the cloth") end
			end
			local lowest = FT.span(page.line, "y")
			local hem = FT.span(w.cloth, "y")
			if lowest and hem and lowest < hem + 11 then fail(scenario, key .. ": its question runs over the hem") end
			for _, card in ipairs(page.cards or {}) do
				if card:IsShown() then
					if card.on ~= (card.picked == true) or card.cloth:IsShown() ~= (card.picked == true) then fail(scenario, key .. ": a card's cloth does not say whether it is picked") end
				end
			end
			-- Every button of the step stands inside the window, over its foot.
			local footTop = select(2, FT.span(w.foot, "y"))
			local function walk(f)
				for _, kid in ipairs({ f:GetChildren() }) do
					if kid:IsShown() and kid:GetScript("OnClick") then
						local a, b = FT.span(kid, "x")
						local lo, hi = FT.span(kid, "y")
						if a and lo and (a < left - 1 or b > right + 1 or lo < footTop - 1 and hi > footTop + 1 or hi > high + 1 or lo < low) then
							fail(scenario, ("%s: %s stands outside or under the foot"):format(key, tostring(kid.label and kid.label:GetText() or kid.key)))
						end
					end
					if kid:IsShown() then walk(kid) end
				end
			end
			walk(page)
			click(w.next)
			if not w:IsShown() then break end
		end
		if locale == "frFR" then return end
		if not (seen.welcome and seen.who and seen.place and seen.ready) then fail(scenario, "SKIPPED -- not every step was met") return end
		if not (deep.welcome > deep.who and deep.ready > deep.who) then fail(scenario, "the first and the last step have no deeper cloth") end
	end) end
end

-- ------------------------------------------------------------------ motion
do
	local scenario = P .. "a new page comes from clear, the newest candle breathes while it is shown, and calm animations stop the breath and the slide"
	with(scenario, { page = "general" }, function(ns, UI, W)
		local child = UI.view.child
		child.fadeIn = nil
		ns.OpenOptions("people")
		if not (child.fadeIn and FT.playing) then fail(scenario, "People stands there at once") end
		local group = child.fadeIn
		child.fadeIn = nil
		UI.Refresh()
		if child.fadeIn then fail(scenario, "a repaint of the same page fades it again") end
		child.fadeIn = group
		ns.OpenOptions("general")
		local row = UI.RowFor("achievements.homeRank") or nil
		for _, sec in ipairs(UI.Model("general").sections) do
			for _, e in ipairs(sec.entries) do if e.row and e.row.kind == "rank" then row = e.row end end
		end
		if not row then fail(scenario, "SKIPPED -- no candles on Home") return end
		local c = row.candles[1]
		c:Lay(20, 90, 16, 40, true, true)
		c:Breathe(true)
		if not (c.glow.breath and c.glow.breath.on) then fail(scenario, "the newest candle does not breathe") end
		c:SetShown(false)
		if c.glow.breath.on then fail(scenario, "a candle put away goes on breathing") end
		ns.db.profile.prompt.effects = "calm"
		c:Lay(20, 90, 16, 40, true, true)
		c:Breathe(true)
		if c.glow.breath.on then fail(scenario, "it breathes with calm animations") end
		local box = W.Switch(UI.frame)
		box:SetPoint("CENTER")
		W.SwitchLook(box, false)
		W.SwitchLook(box, true)
		if box.sliding then fail(scenario, "a switch slides with calm animations") end
		ns.db.profile.prompt.effects = "full"
		W.SwitchLook(box, false)
		if not box.sliding then fail(scenario, "SKIPPED -- the switch does not slide at all") end
	end)
end

do
	local scenario = P .. "a favour returned while Home is open has its icon take its colour, once"
	with(scenario, { page = "general", ledger = { { kind = "received", name = "Anna Aim", class = "PRIEST", at = time() - 20, times = 1, spells = { 1243 }, state = "owed" } } }, function(ns, UI)
		local row
		for _, sec in ipairs(UI.Model("general").sections) do
			for _, e in ipairs(sec.entries) do if e.row and e.row.kind == "kindness" then row = e.row end end
		end
		local line = row and row.lines[1]
		if not (line and line.owed) then fail(scenario, "SKIPPED -- no favour owed on Home") return end
		if line.icons[2].fadeIn then fail(scenario, "a favour still owed takes its colour") end
		ns.Ledger.Settled("Anna Aim", { at = GetTime() }, { name = "Anna Aim" }, 1459)
		if line.owed then fail(scenario, "SKIPPED -- it is not returned") return end
		if not line.icons[2].fadeIn then fail(scenario, "its icon is there at once") return end
		line.icons[2].fadeIn = nil
		UI.Refresh()
		if line.icons[2].fadeIn then fail(scenario, "every repaint fades it again") end
	end)
end

do
	local scenario = P .. "the first setup opens from its first step to its last with no more masks on a texture than the client takes, and one that failed is no open window"
	with(scenario, { page = "general", new = true }, function(ns, UI)
		local FS = ns.FirstSetup
		-- The client's refusal is the mock's too.
		local probe = CreateFrame("Frame"):CreateTexture()
		for i = 1, 4 do
			local ok = pcall(probe.AddMaskTexture, probe, CreateFrame("Frame"):CreateMaskTexture())
			if ok ~= (i < 4) then fail(scenario, "the mock takes " .. i .. " masks on a texture") end
		end
		-- Built halfway, it is not there: the next try builds it again.
		local real = UI.WindowFoot
		UI.WindowFoot = function() error("as the client would") end
		pcall(FS.Open, true)
		if FS.IsOpen() then fail(scenario, "a window whose build failed counts as open") end
		UI.WindowFoot = real
		if not FS.Open(true) or not FS.IsOpen() then fail(scenario, "it does not open") return end
		local steps = {}
		for _ = 1, 12 do
			local key = FS.At()
			if key == nil or steps[key] then break end
			steps[key], steps.n = true, (steps.n or 0) + 1
			if key == "ready" then break end
			click(FS.window.next)
		end
		if not steps.ready then fail(scenario, "the last step is not reached: " .. tostring(FS.At())) end
	end)
end

-- ------------------------------------------------------------------ a gamepad
local BUTTONS = { "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT", "PAD1", "PAD2", "PAD4", "PADLSHOULDER", "PADRSHOULDER" }
local function lent()
	local n = 0
	for _, key in ipairs(BUTTONS) do if (Mock.overrides or {})[key] then n = n + 1 end end
	return n
end

do
	local scenario = P .. "the pad's buttons are lent while the window is open and no fight is on, and to nobody without a gamepad"
	with(scenario, { page = "people" }, function() if lent() ~= 0 then fail(scenario, "buttons are taken with no gamepad on") end end)
	with(scenario, { page = "people", pad = true }, function(ns, UI)
		if lent() ~= #BUTTONS then fail(scenario, lent() .. " buttons are lent, not " .. #BUTTONS) end
		for key in pairs(Mock.overrides or {}) do
			local known = false
			for _, k in ipairs(BUTTONS) do known = known or k == key end
			if not known then fail(scenario, key .. " is taken too") end
		end
		-- Given back before the lockdown, and lent again after the fight.
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		if lent() ~= 0 then fail(scenario, "a fight begins with " .. lent() .. " buttons lent") end
		Mock.inCombat = true
		UI.Close()
		ns.OpenOptions("people")
		if lent() ~= 0 then fail(scenario, "buttons lent in a fight") end
		Mock.inCombat = false
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		if lent() ~= #BUTTONS then fail(scenario, "after the fight " .. lent() .. " are lent") end
		UI.Close()
		if lent() ~= 0 then fail(scenario, "the window is shut and " .. lent() .. " buttons are kept") end
	end)
end

do
	local scenario = P .. "a gamepad switched on while the window is open gets its way through it, and one switched off gives its buttons back"
	with(scenario, { page = "people" }, function()
		local on = true
		rawset(_G, "C_GamePad", { IsEnabled = function() return on end })
		Mock.frameEvent("GAME_PAD_ACTIVE_CHANGED", true)
		if lent() ~= #BUTTONS then fail(scenario, "switched on, " .. lent() .. " buttons are lent") end
		-- The mouse moved: the pad is still on.
		Mock.frameEvent("GAME_PAD_ACTIVE_CHANGED", false)
		if lent() ~= #BUTTONS then fail(scenario, "the pad put down for a moment lost its buttons") end
		on = false
		Mock.frameEvent("GAME_PAD_DISCONNECTED")
		if lent() ~= 0 then fail(scenario, "switched off, " .. lent() .. " buttons are kept") end
	end)
end

do
	local scenario = P .. "every control of every page can be walked to with the pad"
	with(scenario, { page = "general", pad = true }, function(ns, UI)
		for _, id in ipairs({ "general", "people", "who", "quiet", "self", "appearance", "click", "combat", "extras", "services", "profiles", "diagnostics" }) do
			ns.OpenOptions(id)
			ns.Prompt:ExitTest()
			local Pad = UI.Pad
			local stops, seen, queue = Pad.Stops(), {}, { Pad.First() }
			seen[queue[1]] = true
			while #queue > 0 do
				local f = table.remove(queue)
				for _, way in ipairs({ "up", "down", "left", "right" }) do
					local to = Pad.Next(f, way)
					if to and not seen[to] then
						seen[to] = true
						queue[#queue + 1] = to
					end
				end
			end
			local lost = {}
			for _, f in ipairs(stops) do
				if not seen[f] then
					local l, r, t, b = edges(f)
					lost[#lost + 1] = ("%s %s (%s to %s, %s to %s)"):format(f:GetObjectType(), tostring(f.row and f.row.item and f.row.item.path or f.label and f.label:GetText()),
						tostring(l), tostring(r), tostring(b), tostring(t))
				end
			end
			if #lost > 0 then fail(scenario, ("%s: %d of %d cannot be reached: %s"):format(id, #lost, #stops, table.concat(lost, "; "))) end
			if #stops < 12 then fail(scenario, id .. " has only " .. #stops .. " to stand on") end
		end
	end)
end

do
	local scenario = P .. "the pad stands on a control with an ivory line, presses it, moves a slider, puts back what was changed and goes back"
	with(scenario, { page = "people", pad = true }, function(ns, UI, W)
		local Pad, p = UI.Pad, ns.db.profile
		Pad.Does("down")
		local first = Pad.At()
		if not first or not (Pad.line and Pad.line:IsShown() and Pad.line:GetParent() == first) then fail(scenario, "the first press stands on nothing") return end
		-- A switch: washed as under the pointer, and pressed.
		local row = UI.RowFor("who.skipFighting") or UI.RowFor("who.spareCamp")
		UI.Reveal(row.item.path)
		Pad.StandOn(row.hit)
		local was = ns.WindowBind.Value(row.item)
		Pad.Does("press")
		if ns.WindowBind.Value(row.item) == was then fail(scenario, "a press turned nothing") end
		if Pad.At() ~= row.hit then fail(scenario, "the line left the switch it pressed") end
		if not (row.mark and row.mark:IsShown()) then fail(scenario, "SKIPPED -- no ribbon to put back by") return end
		Pad.Does("reset")
		if ns.WindowBind.Value(row.item) ~= was then fail(scenario, "the top button did not put it back") end
		-- A slider.
		ns.OpenOptions("appearance")
		UI.ShowPart("appearance", "appearance.size")
		local slide = UI.RowFor("appearance.scale")
		Pad.StandOn(slide.slider)
		local scale = p.prompt.scale
		Pad.Does("right")
		if not (p.prompt.scale > scale) then fail(scenario, "right did not move the slider") end
		if Pad.At() ~= slide.slider then fail(scenario, "right left the slider") end
		Pad.Does("left")
		if not near(p.prompt.scale, scale, 0.001) then fail(scenario, "left did not bring it back: " .. p.prompt.scale) end
		-- What it stands on is brought into view.
		local last = UI.RowFor("appearance.tooltip")
		UI.ShowPart("appearance", "appearance.hover")
		UI.ScrollTo(0)
		Pad.StandOn(last.field)
		if UI.view.scrollY <= 0 then fail(scenario, "the page did not follow") end
		-- The shoulders turn the page, and the right face button ends in the window shut.
		Pad.Does("after")
		if UI.page ~= "click" then fail(scenario, "the page after The prompt is " .. tostring(UI.page)) end
		Pad.Does("before")
		if UI.page ~= "appearance" then fail(scenario, "the page before Words is " .. tostring(UI.page)) end
		UI.search.box:SetText("buff")
		UI.RunSearch()
		Pad.Does("back")
		if UI.Searching() or not UI.Shown() then fail(scenario, "back did not put the results away alone") end
		Pad.Does("back")
		if UI.Shown() then fail(scenario, "back did not shut the window") end
	end)
end

do
	local scenario = P .. "an open list has the pad to itself, and back closes it alone"
	with(scenario, { page = "appearance", pad = true }, function(ns, UI, W)
		local Pad = UI.Pad
		UI.ShowPart("appearance", "appearance.hover")
		local row = UI.RowFor("appearance.tooltip")
		Pad.StandOn(row.field)
		Pad.Does("press")
		if not W.ListOpen() then fail(scenario, "a press opened no list") return end
		local panel = W.ListPanel()
		local f = Pad.At()
		while f and f ~= panel do f = f:GetParent() end
		if not f then fail(scenario, "it stands under the list, on " .. tostring(Pad.At() and (Pad.At().key or Pad.At():GetObjectType()))) end
		for _, stop in ipairs(Pad.Stops()) do
			local up = stop
			while up and up ~= panel do up = up:GetParent() end
			if not up then fail(scenario, "it can walk out of the list") break end
		end
		Pad.Does("back")
		if W.ListOpen() or not UI.Shown() then fail(scenario, "back did not close the list alone") end
	end)
end
