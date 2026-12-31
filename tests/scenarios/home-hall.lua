-- Home as the hall has it (Options/Window/WindowHome.lua, WidgetsHomeHead.lua, WidgetsHome.lua,
-- WidgetsFigure.lua): the character before the cloth and every way it can fail to load, faces and
-- what they are drawn from, the key at the prompt's end, Kindness, lately off the ledger and read
-- only once it changed, What is on in step with the pages it is taken from, the candles or the
-- next step, and what steps aside for a setting that was looked for.
--
-- Every scenario name starts with "home-hall:" so the mutations in
-- tests/mutations/home-hall.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "home-hall: "

local function text(fs) return fs and fs.GetText and fs:GetText() or nil end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- One session with Home open. opts: class, tall (the window at 1291 x 1161), ledger (its
-- entries), totals, asking, before(ns).
local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		Mock.class = opts.class or "MAGE"
		Mock.screenWidth, Mock.screenHeight = 2100, 1400
		if opts.early then opts.early() end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		-- (What a module does at a login.)
		Mock.runTimers(0)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.db.profile.firstRun = opts.asking and "pending" or "answered"
		if opts.ledger then
			ns.db.char.ledger = { entries = opts.ledger, totals = opts.totals }
			ns.owed = {}
			for _, e in ipairs(opts.ledger) do if e.state == "owed" then ns.owed[e.name] = { at = GetTime() } end end
		end
		if opts.before then opts.before(ns) end
		ns.OpenOptions("general", true)
		ns.Prompt:ExitTest()
		if opts.tall then ns.WindowUI.SetWindowSize(1291, 1161) end
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
		ns.CloseOptions()
	end)
	Mock.inCombat = false
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function section(UI, key)
	for _, sec in ipairs(UI.Model("general").sections) do if sec.key == "general." .. key then return sec end end
end

-- Favours, the newest last, each `ago` seconds old.
local function entry(name, kind, state, ago, extra)
	local e = { kind = kind, name = name, class = "PRIEST", at = time() - ago, times = 1 }
	if kind == "given" then e.spell, e.to = 1459, "stranger" else e.spells, e.state = { 1243 }, state end
	if state == "returned" then e.gave = 1459 end
	for k, v in pairs(extra or {}) do e[k] = v end
	return e
end

-- ------------------------------------------------------------ the character
local function count(model, name, arg)
	local n = 0
	for _, call in ipairs(model.told) do if call[1] == name and (arg == nil or call[2] == arg) then n = n + 1 end end
	return n
end

do
	local scenario = P .. "the character stands before the cloth, bows once a session, follows a new shape and is let go with the window"
	with(scenario, {}, function(ns, UI)
		local figure = UI.hero.figure
		local model = figure.model
		if not (model and figure:IsShown()) then fail(scenario, "no character on Home") return end
		if model._unit ~= "player" or not figure.loaded or figure.portrait:IsShown() then fail(scenario, "it is not the player that stands there") end
		if count(model, "SetPortraitZoom") == 0 or count(model, "SetRotation") == 0 then fail(scenario, "the camera is left as it was") end
		if count(model, "SetAnimation", 66) ~= 1 then fail(scenario, "it bows " .. count(model, "SetAnimation", 66) .. " times as Home opens") end
		model.scripts.OnAnimFinished(model)
		if count(model, "SetAnimation", 0) ~= 1 then fail(scenario, "after the bow it does not stand again") end
		-- A shape or a mount: looked at again, and no other event is heard.
		if not (figure.unitEvents and figure.unitEvents.UNIT_MODEL_CHANGED and figure.unitEvents.UNIT_MODEL_CHANGED[1] == "player") then
			fail(scenario, "a new shape is not heard of")
		end
		local asked = count(model, "SetUnit")
		figure.scripts.OnEvent(figure, "UNIT_MODEL_CHANGED", "player")
		if count(model, "SetUnit") ~= asked + 1 then fail(scenario, "in a new shape the old one stands there") end
		-- Another page: put away, nothing heard, nothing running; and back.
		ns.OpenOptions("people")
		if figure:IsShown() or next(figure.unitEvents or {}) or count(model, "ClearModel") == 0 then fail(scenario, "it is kept on another page") end
		if UI.hero.frame:IsShown() then fail(scenario, "Home's cloth stays on another page") end
		ns.OpenOptions("general")
		if model._unit ~= "player" or not figure:IsShown() then fail(scenario, "it does not come back with Home") end
		if count(model, "SetAnimation", 66) ~= 1 then fail(scenario, "it bows at every opening") end
		local cleared = count(model, "ClearModel")
		ns.CloseOptions()
		if count(model, "ClearModel") == cleared or next(figure.unitEvents or {}) then fail(scenario, "with the window shut it is kept") end
		if figure:GetScript("OnUpdate") or model:GetScript("OnUpdate") then fail(scenario, "something of it runs every frame") end
		ns.OpenOptions("general", true)
	end)
end

do
	local scenario = P .. "where the character cannot be drawn its portrait stands there, and nothing asks for a bow it has not got"
	-- Never loaded: the portrait, but only once it has had its second.
	with(scenario, { early = function() Mock.modelLoads = false end }, function(_, UI)
		local figure = UI.hero.figure
		if figure.portrait:IsShown() then fail(scenario, "the portrait does not wait for the client") end
		Mock.runTimers(1.1)
		if not figure.portrait:IsShown() then fail(scenario, "after a second nothing stands there") end
		-- Late, but there.
		figure.model.scripts.OnModelLoaded(figure.model)
		if figure.portrait:IsShown() or figure.model:GetAlpha() ~= 1 then fail(scenario, "loaded late, the portrait stays over it") end
	end)
	-- A client with no such frame.
	with(scenario, { early = function()
		local make = CreateFrame
		CreateFrame = function(kind, ...)
			if kind == "PlayerModel" then error("Unknown frame type") end
			return make(kind, ...)
		end
	end }, function(_, UI)
		local figure = UI.hero.figure
		if figure.model or not figure.portrait:IsShown() then fail(scenario, "with no 3D frame there is no portrait") end
	end)
	-- One that cannot bow.
	with(scenario, { early = function() Mock.modelMoves = {} end }, function(_, UI)
		if count(UI.hero.figure.model, "SetAnimation") > 0 then fail(scenario, "a character with no bow is told to") end
	end)
end

do
	local scenario = P .. "a favour returned while Home is open has the character bow"
	with(scenario, { ledger = { entry("Anna Aim", "received", "owed", 20) } }, function(ns, UI)
		local model = UI.hero.figure.model
		local before = count(model, "SetAnimation", 66)
		ns.RefreshOptionsDisplay()
		if count(model, "SetAnimation", 66) ~= before then fail(scenario, "it bows at a repaint") end
		ns.Ledger.Settled("Anna Aim", { at = GetTime() }, { name = "Anna Aim" }, 1459)
		if count(model, "SetAnimation", 66) ~= before + 1 then fail(scenario, "it does not bow") end
		local r = UI.RowFor("general.ledgerSummary").lines[1]
		if text(r.state) ~= ns.L["Returned"] or r.warm:IsShown() then fail(scenario, "the row still says " .. tostring(text(r.state))) end
	end)
end

-- ------------------------------------------------------------ faces
do
	local scenario = P .. "a face is somebody's own while a unit is them, then their race's, then their class's"
	with(scenario, { early = function() Mock.portraits = {} end }, function(ns, _, W)
		local real, coords, unitFor = rawget(_G, "SetPortraitTexture"), rawget(_G, "CLASS_ICON_TCOORDS"), ns.UnitFor
		local drawn
		rawset(_G, "SetPortraitTexture", function(_, unit) drawn = unit end)
		rawset(_G, "CLASS_ICON_TCOORDS", { PRIEST = { 0.5, 0.75, 0.25, 0.5 } })
		ns.UnitFor = function(name) return name == "Anna Aim" and "party1" or nil end
		local f = W.Face(ns.OptionsWindow)
		local function from(who) drawn = nil return f:Show_(who) end
		if from({ name = "Anna Aim", race = "Orc", sex = 3, class = "PRIEST" }) ~= "unit" or drawn ~= "party1" then fail(scenario, "somebody in sight is not drawn as they are") end
		if from("player") ~= "unit" or drawn ~= "player" then fail(scenario, "your own face is not yours") end
		if from({ name = "Bo", race = "Scourge", sex = 3, class = "PRIEST" }) ~= "race"
			or not tostring(f.pic:GetTexture()):find("TemporaryPortrait-Female-Scourge", 1, true) then
			fail(scenario, "out of sight an undead woman is drawn from " .. tostring(f.pic:GetTexture()))
		end
		-- A race whose portrait not every client has, or an entry from before races were kept.
		for _, who in ipairs({ { name = "Bo", race = "Dracthyr", sex = 2, class = "PRIEST" }, { name = "Bo", class = "PRIEST" } }) do
			if from(who) ~= "class" then fail(scenario, "with " .. tostring(who.race) .. " it is drawn from " .. tostring(f.from)) end
		end
		if from({ name = "Bo" }) ~= "none" then fail(scenario, "nobody known is drawn from " .. tostring(f.from)) end
		rawset(_G, "SetPortraitTexture", real)
		rawset(_G, "CLASS_ICON_TCOORDS", coords)
		ns.UnitFor = unitFor
	end)
end

do
	local scenario = P .. "the ledger keeps the race and the sex of whoever it can see, and nothing else in their place"
	with(scenario, { ledger = {} }, function(ns)
		local race, sex, unitFor = rawget(_G, "UnitRace"), rawget(_G, "UnitSex"), ns.UnitFor
		ns.UnitFor = function(name) return name ~= "Far Away" and "nameplate1" or nil end
		rawset(_G, "UnitRace", function() return "Undead", "Scourge" end)
		rawset(_G, "UnitSex", function() return 3 end)
		ns.Ledger.Received({ name = "Anna Aim", class = "PRIEST", key = 1243 })
		ns.Ledger.Received({ name = "Far Away", class = "PRIEST", key = 1243 })
		local rows = ns.Ledger.RecentForModules(2)
		if rows[2].race ~= "Scourge" or rows[2].sex ~= 3 then fail(scenario, "Anna is kept as " .. tostring(rows[2].race) .. ", " .. tostring(rows[2].sex)) end
		if rows[1].race ~= nil or rows[1].sex ~= nil then fail(scenario, "somebody out of sight has a race") end
		-- Read back from the file: only what can be true.
		ns.db.char.ledger = { entries = { entry("Good One", "given", nil, 30, { race = "NightElf", sex = 2 }),
			entry("Odd One", "given", nil, 20, { race = "Night Elf|r", sex = 7 }) } }
		rows = ns.Ledger.RecentForModules(2)
		if rows[2].race ~= "NightElf" or rows[2].sex ~= 2 then fail(scenario, "a reload forgets what they look like") end
		if rows[1].race ~= nil or rows[1].sex ~= nil then fail(scenario, "a damaged file gives a race of " .. tostring(rows[1].race)) end
		rawset(_G, "UnitRace", race)
		rawset(_G, "UnitSex", sex)
		ns.UnitFor = unitFor
	end)
end

-- ------------------------------------------------------------ the prompt and its key
do
	local scenario = P .. "Set a key waits for one and says so under it, with the two other ways; Escape and another page end the wait"
	with(scenario, {}, function(ns, UI, W)
		local row = UI.RowFor("general.promptNow")
		local key = row.key
		if text(key.button.text) ~= ns.L["Set a key"] or not row.goldPlate:IsShown() then fail(scenario, "with no key it reads " .. tostring(text(key.button.text))) end
		if row.pop and row.pop:IsShown() then fail(scenario, "the ways to a key stand there before they are asked for") end
		key.button:Click("LeftButton")
		if W.Capturing() ~= key then fail(scenario, "a press on it waits for no key") return end
		if not (row.pop and row.pop:IsShown()) then fail(scenario, "nothing says that a key is waited for") return end
		for i, path in ipairs({ "general.makeMacro", "general.openBindings" }) do
			local b, item = row.pop.buttons[i], UI.Item(path)
			if b:IsShown() == ns.WindowBind.Hidden(item) then fail(scenario, path .. " is not offered as it is on The prompt") end
		end
		Mock.keyDown(key.button, "ESCAPE")
		if row.pop:IsShown() or ns.Setup.Key() then fail(scenario, "Escape does not leave it as it was") end
		key.button:Click("LeftButton")
		Mock.keyDown(key.button, "F")
		if ns.Setup.Key() ~= "F" then fail(scenario, "F is not set") end
		if row.pop:IsShown() then fail(scenario, "with the key set the words stay") end
		if text(key.button.text) ~= "F" or row.goldPlate:IsShown() then fail(scenario, "with a key it reads " .. tostring(text(key.button.text)) .. ", or is gold still") end
		if not ns.OptionsPage.PromptNowKey():find("F", 1, true) then fail(scenario, "a key set elsewhere would not be seen here") end
		key.button:Click("LeftButton")
		ns.OpenOptions("people")
		if W.Capturing() or row.pop:IsShown() then fail(scenario, "on another page a key is still waited for") end
		ns.OpenOptions("general")
		ns.Setup.SetKey("")
	end)
end

do
	local scenario = P .. "a press on the drawing lights the real prompt, and casts nothing"
	with(scenario, {}, function(ns, UI)
		H.freshPrompt(ns, scenario)
		ns.Prompt:ExitTest()
		H.owe(ns, "Zora Zeal")
		ns.addon:Tick()
		ns.RefreshOptionsDisplay()
		if not ns.Prompt:Showing() then fail(scenario, "SKIPPED -- nobody is on the prompt") return end
		local row, lit, real = UI.RowFor("general.promptNow"), 0, ns.Prompt.PlayShine
		ns.Prompt.PlayShine = function(...) lit = lit + 1 return real(...) end
		row.hit:Click()
		if lit ~= 1 then fail(scenario, "the real one does not answer") end
		if ns.pendingClick then fail(scenario, "the drawing presses it") end
		Mock.inCombat = true
		row.hit:Click()
		Mock.inCombat = false
		if lit ~= 1 then fail(scenario, "in a fight the real one is touched") end
		ns.Prompt.PlayShine = real
	end)
end

do
	local scenario = P .. "nobody on the prompt, the drawing names nobody and is dim; a new player's press is practice, and is thanked for"
	with(scenario, {}, function(ns, UI)
		ns.Prompt:ApplyTarget(nil)
		ns.Prompt:GetButton():Hide()
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("general.promptNow")
		if ns.Prompt:Showing() then fail(scenario, "SKIPPED -- the prompt would not empty") return end
		if row.box.lines.name:IsShown() or row.box.lines.reason:IsShown() then fail(scenario, "it says " .. tostring(text(row.box.lines.name))) end
		if row.box:GetAlpha() ~= 0.45 or row.glow:IsShown() then fail(scenario, "with nobody on it it is as bright as ever") end
	end)
	with(scenario, { asking = true }, function(ns, UI)
		local row, model = UI.RowFor("general.promptNow"), UI.hero.figure.model
		if not row.press:IsShown() or plain(text(row.box.lines.name)) ~= "Anna" then fail(scenario, "there is nothing to practise on") return end
		if row.key.button:IsShown() then fail(scenario, "two things are asked for at once") end
		local bows, pressed = count(model, "SetAnimation", 66), ns.pendingClick
		row.press:Click()
		local mort = ns.plain(UnitName("player"))
		if not plain(text(row.says)):find(ns.L["Thank you, %s!"]:format(mort), 1, true) then fail(scenario, "Anna says " .. tostring(text(row.says))) end
		if count(model, "SetAnimation", 66) ~= bows + 1 then fail(scenario, "the character does not bow to her") end
		if ns.pendingClick ~= pressed or not ns.QuickSetup.Asking() then fail(scenario, "practice is more than practice") end
	end)
end

-- ------------------------------------------------------------ kindness, lately
do
	local scenario = P .. "each kindness says who, what, how long ago and how it stands, with what came and what went back"
	local list = { entry("Ed East", "received", "letgo", 90000), entry("Di Dunn", "received", "back", 3700), entry("Cy Cole", "given", nil, 1300),
		entry("Bo Bell", "received", "returned", 600), entry("Anna Aim", "received", "owed", 10) }
	with(scenario, { tall = true, ledger = list, totals = { received = 260, returned = 1, group = 0, strangers = 97 } }, function(ns, UI)
		local L, row = ns.L, UI.RowFor("general.ledgerSummary")
		local want = {
			{ "Anna Aim", L["Waiting"], got = true, back = true, arrow = true, warm = true },
			{ "Bo Bell", L["Returned"], got = true, back = true, arrow = true },
			{ "Cy Cole", L["Your gift"], back = true },
			{ "Di Dunn", L["Buffed you back"], got = true },
			{ "Ed East", L["Let go"], got = true },
		}
		for i, w in ipairs(want) do
			local r = row.lines[i]
			if not (r and r:IsShown()) then fail(scenario, w[1] .. " is not there") return end
			if text(r.name) ~= w[1] or text(r.state) ~= w[2] then fail(scenario, ("row %d: %s, %s"):format(i, tostring(text(r.name)), tostring(text(r.state)))) end
			for part, region in pairs({ got = r.icons[1], back = r.icons[2], arrow = r.arrow, warm = r.warm }) do
				if region:IsShown() ~= (w[part] == true) then fail(scenario, w[1] .. (w[part] and " has no " or " has a ") .. part) end
			end
			if r.icons[2]._desaturated ~= (w.warm == true) and w.back then fail(scenario, w[1] .. ": what went back is as if it had not, or the other way round") end
			local ago = ns.Ledger.Ago(time() - list[6 - i].at)
			if not (text(r.line) == r.what or text(r.line) == r.what .. ", " .. ago) or r.ago ~= ago then fail(scenario, w[1] .. " says " .. tostring(text(r.line))) end
		end
		-- The counts under it, with none of nothing.
		if text(row.totals) ~= L["In all: %s."]:format(L["%d received"]:format(260) .. ", " .. L["%d returned"]:format(1) .. ", " .. L["%d to passers-by"]:format(97)) then
			fail(scenario, "in all it says " .. tostring(text(row.totals)))
		end
		if ns.WindowHome.Totals({ received = 0, returned = 0, group = 0, strangers = 0 }) ~= nil then fail(scenario, "a new ledger is summed up") end
	end)
	-- Nothing yet: a sentence says what will come.
	with(scenario, { tall = true, ledger = {} }, function(ns, UI)
		local row = UI.RowFor("general.ledgerSummary")
		if not (row.nothing.says:IsShown() and text(row.nothing.says) == ns.L["The next person who buffs you is written here."]) then fail(scenario, "an empty ledger says nothing") end
		if row.nothing.candle.flame:IsShown() then fail(scenario, "its candle is lit") end
		if row.totals:IsShown() then fail(scenario, "an empty ledger is summed up: " .. tostring(text(row.totals))) end
		ns.Ledger.Received({ name = "Anna Aim", class = "PRIEST", key = 1243 })
		if row.nothing.says:IsShown() or not row.lines[1]:IsShown() then fail(scenario, "the first kindness is not written down") end
	end)
end

do
	local scenario = P .. "ten thousand entries are read once, and again only when one is added"
	local list = {}
	for i = 1, 10100 do list[i] = entry("Name" .. i, "given", nil, 20000 - i) end
	with(scenario, { ledger = list }, function(ns, UI)
		local ledger, read = ns.Ledger, 0
		local sum, recent = ledger.Summary, ledger.RecentForModules
		ledger.Summary = function(...) read = read + 1 return sum(...) end
		ledger.RecentForModules = function(...) read = read + 1 return recent(...) end
		for _ = 1, 3 do UI.Refresh() end
		UI.Reflow()
		if read > 0 then fail(scenario, "with nothing new it is read " .. read .. " times") end
		if #UI.RowFor("general.ledgerSummary").list > 8 then fail(scenario, "more of it is read than the page shows") end
		ledger.Settled("Zed Zorn", nil, { name = "Zed Zorn" }, 1459)
		if read == 0 or text(UI.RowFor("general.ledgerSummary").lines[1].name) ~= "Zed Zorn" then fail(scenario, "a new gift is not shown") end
		ledger.Summary, ledger.RecentForModules = sum, recent
	end)
end

-- ------------------------------------------------------------ how the page lies
do
	local scenario = P .. "the list and the switches share their rows, and the fold ends the right half, or the page in a low window"
	local list = {}
	for i = 1, 6 do list[i] = entry("Name" .. i, "received", "returned", 100 - i) end
	with(scenario, { ledger = list }, function(ns, UI)
		for _, tall in ipairs({ true, false }) do
			if tall then UI.SetWindowSize(1291, 1161) else UI.SetWindowSize(1100, 720) end
			local size = tall and "tall" or "short"
			local e, row = UI.Where("general.ledgerSummary").e, UI.RowFor("general.ledgerSummary")
			local on, right = section(UI, "on"), {}
			for _, one in ipairs(on.entries) do if one.visible then right[#right + 1] = one end end
			local fold = section(UI, "minimap")
			if #right ~= 4 then fail(scenario, size .. ": " .. #right .. " switches") return end
			if tall then
				if row.count ~= 5 then fail(scenario, "a tall window shows " .. row.count .. " kindnesses") end
				for i = 1, 5 do
					local at = -row.lines[i].points[1][5] + e.y
					local other = i < 5 and right[i].y or fold.y
					if math.abs(at - other) > 1.5 then fail(scenario, ("row %d at the left is at %s, at the right at %s"):format(i, tostring(at), tostring(other))) end
				end
				if fold.column ~= 2 then fail(scenario, "the fold does not end the right half") end
			else
				if row.count ~= 3 then fail(scenario, "a short window shows " .. row.count .. " kindnesses") end
				local foot = right[4].y + right[4].h
				if right[1].y ~= e.y or math.abs(e.y + e.h - foot) > 1 then fail(scenario, ("three rows end at %s, four at %s"):format(tostring(e.y + e.h), tostring(foot))) end
				local last = section(UI, "next")
				if not last.visible or fold.y < last.y then fail(scenario, "in a low window the fold comes before the candles") end
			end
			-- 60 to 40, controls of the right half at the page's edge.
			local wide = UI.PageWidth()
			if math.abs(e.row.frame:GetWidth() / wide - 0.59) > 0.03 then fail(scenario, size .. ": the list has " .. e.row.frame:GetWidth() .. " of " .. wide) end
			local m = UI.Measures()
			if math.abs(right[1].x + right[1].row.frame:GetWidth() - m.x - wide) > 1 then fail(scenario, size .. ": the switches do not end at the page's edge") end
		end
		-- Opened, its settings have the page's width.
		UI.SetWindowSize(1291, 1161)
		UI.State().open["general.minimap"] = true
		UI.Refresh()
		local fold, chat = section(UI, "minimap"), UI.Where("general.silentChat").e
		if not chat.row.frame:IsShown() or chat.y < fold.y + 40 then fail(scenario, "opened, its settings are not under it") end
		if chat.x ~= UI.Measures().x then fail(scenario, "its settings start in the right half") end
	end)
end

do
	local scenario = P .. "the cloth gives way to the search and to the changed settings alone, and comes back"
	with(scenario, { ledger = {}, before = function(ns) ns.db.profile.silentChat = true end }, function(ns, UI)
		local deep = UI.HEADER
		if deep ~= UI.Measures().hero.head then fail(scenario, "Home's cloth is " .. deep .. " deep") end
		UI.ShowChangedHere(true)
		if UI.hero.frame:IsShown() or UI.HEADER >= deep then fail(scenario, "with the changed settings alone the scene stays") end
		if not UI.RowShown("general.silentChat") then fail(scenario, "the changed setting is not there") end
		UI.ShowChangedHere(false)
		if not UI.hero.frame:IsShown() or UI.HEADER ~= deep then fail(scenario, "the scene does not come back") end
		-- A greeting's line longer than two has the cloth as much deeper.
		local line = ns.OptionsPage.PressLine
		ns.OptionsPage.PressLine = function() return ("a very long reason for an empty prompt "):rep(9) end
		UI.Refresh()
		local bar = UI.RowFor("general.promptNow").frame
		local foot = UI.header.line:GetStringHeight() + UI.Measures().titleY + UI.Measures().title + 7
		if UI.HEADER <= deep then fail(scenario, "for a long line the cloth is no deeper") end
		if -bar.points[1][5] < foot then fail(scenario, "a long line runs into the prompt") end
		ns.OptionsPage.PressLine = line
	end)
end

-- ------------------------------------------------------------ what is on
do
	local scenario = P .. "a switch on Home is its own page's: it says the same, writes the same, waits and greys with it"
	with(scenario, { ledger = {} }, function(ns, UI)
		local L, api = ns.L, _G.MannersAPI
		local on = {}
		for _, e in ipairs(section(UI, "on").entries) do on[e.path] = e end
		local thanks, combat = on["click.thankEmote"], on["general.modulesCombat"]
		if not (thanks and thanks.visible and combat and combat.visible) then fail(scenario, "the switches are not there") return end
		-- The thanks: the very field of the page of words, which stays its place.
		if UI.PageOf("click.thankEmote") ~= "click" then fail(scenario, "the thanks have moved to " .. tostring(UI.PageOf("click.thankEmote"))) end
		ns.db.profile.prompt.thankEmote = false
		UI.Refresh()
		if thanks.row.box.isOn or text(thanks.row.sub) ~= L["A /thank for whoever buffs you."] then fail(scenario, "off, it says " .. tostring(text(thanks.row.sub))) end
		thanks.row.hit:Click()
		if ns.db.profile.prompt.thankEmote ~= true or not thanks.row.box.isOn then fail(scenario, "a press does not turn the thanks on") end
		ns.db.profile.prompt.thankEmoteToken = "BLUSH"
		UI.Refresh()
		if text(thanks.row.sub) ~= "/blush" then fail(scenario, "on, it says " .. tostring(text(thanks.row.sub))) end
		-- Changed, it has its ribbon and is counted here, and this page's reset puts it back.
		if not (thanks.row.mark and thanks.row.mark:IsShown()) or UI.PageChanges() ~= 1 then fail(scenario, "changed, it has no ribbon, or " .. UI.PageChanges() .. " are counted") end
		ns.OptionsPage.ResetPage("general")
		if ns.db.profile.prompt.thankEmote ~= ns.defaults.profile.prompt.thankEmote then fail(scenario, "Reset this page leaves it") end
		-- A module: as its page's live word has it, never a change, waiting for its reload.
		if text(combat.row.sub) ~= UI.PageState("combat") then fail(scenario, "the fight cards say " .. tostring(text(combat.row.sub)) .. ", their page " .. tostring(UI.PageState("combat"))) end
		local disable, enable = rawget(_G, "DisableAddOn"), rawget(_G, "EnableAddOn")
		rawset(_G, "DisableAddOn", function() end)
		rawset(_G, "EnableAddOn", function() end)
		combat.row.hit:Click()
		if api:IsModuleEnabled("combat") then fail(scenario, "a press does not turn the module off") end
		if text(combat.row.sub) ~= L["Reload UI to finish."] then fail(scenario, "waiting for a reload it says " .. tostring(text(combat.row.sub))) end
		if UI.PageChanges() ~= 0 then fail(scenario, "a module off is counted as a change") end
		combat.row.hit:Click()
		if not api:IsModuleEnabled("combat") or api:ModulePending("combat") then fail(scenario, "a second press does not take it back") end
		rawset(_G, "DisableAddOn", disable)
		rawset(_G, "EnableAddOn", enable)
		-- A fight: greyed, saying why, and drawn as it is set.
		Mock.inCombat = true
		UI.Refresh()
		if not combat.row.off or combat.row.hit:IsEnabled() then fail(scenario, "SKIPPED -- a module can be switched in a fight") end
		if text(combat.row.sub) ~= L["Available after the fight."] or not combat.row.box.isOn then fail(scenario, "in a fight it says " .. tostring(text(combat.row.sub))) end
		Mock.inCombat = false
	end)
end

do
	local scenario = P .. "a module this client has no folder for leaves its place to the next"
	with(scenario, { ledger = {} }, function(ns, UI)
		local function shown()
			local out = {}
			UI.Refresh()
			for _, e in ipairs(section(UI, "on").entries) do if e.visible then out[#out + 1] = e.path end end
			return table.concat(out, " ")
		end
		if shown() ~= "general.modulesMyBuffs click.thankEmote general.modulesCombat general.modulesServices" then fail(scenario, "a mage has " .. shown()) end
		local missing = ns.ModuleMissing
		ns.ModuleMissing = function(id) if id == "combat" then return "not installed" end return missing(id) end
		if shown() ~= "general.modulesMyBuffs click.thankEmote general.modulesServices general.modulesAchievements" then fail(scenario, "without Combat " .. shown()) end
		ns.ModuleMissing = missing
	end)
end

-- ------------------------------------------------------------ the candles
do
	local scenario = P .. "as many candles are lit as the rank has steps, with the two nearest goals; without the module the next step is there"
	with(scenario, { ledger = {}, tall = true }, function(ns, UI)
		local L, A = ns.L, ns.Achievements
		if not (ns.ModuleActive("achievements") and A.Ready()) then fail(scenario, "SKIPPED -- no achievements") return end
		local row, sec = UI.RowFor("general.nextSteps"), section(UI, "next")
		local real = A.Standing
		A.Standing = function(st)
			local s = real(st)
			s.rank = 5
			return s
		end
		UI.Refresh()
		local lit = 0
		for i, c in ipairs(row.candles) do
			if c.flame:IsShown() then lit = i end
			if c.flame:IsShown() == c.wick:IsShown() then fail(scenario, "candle " .. i .. " is neither lit nor out") end
		end
		if lit ~= 5 or #row.candles ~= #A.Ladder(0) then fail(scenario, ("%d of %d candles are lit"):format(lit, #row.candles)) end
		if text(sec.title) ~= A.Ladder(0)[5].name or text(sec.beside.label) ~= L["%d of %d candles"]:format(5, 12) then
			fail(scenario, "the heading reads " .. tostring(text(sec.title)) .. ", " .. tostring(text(sec.beside.label)))
		end
		-- The newest is the largest flame.
		if row.candles[5].flame:GetHeight() <= row.candles[4].flame:GetHeight() then fail(scenario, "the newest does not stand out") end
		local near = A.NextUp(A.State(), 2)
		for i, g in ipairs(row.goals) do
			if g.def ~= near[i] or text(g.name) ~= near[i].name then fail(scenario, "goal " .. i .. " is " .. tostring(text(g.name))) end
		end
		local opened
		local open = A.Open
		A.Open = function(def) opened = def end
		row.goals[1]:Click()
		A.Open = open
		if opened ~= near[1] then fail(scenario, "a press on a goal does not lead to it") end
		A.Standing = real
		-- Off: the next thing worth a look, while there is one.
		local active = ns.ModuleActive
		ns.ModuleActive = function(id) return id ~= "achievements" and active(id) end
		ns.db.global.setupSeen, ns.db.global.nextSteps = nil, nil
		UI.Refresh()
		if text(sec.title) ~= L["Next steps"] or sec.beside:IsShown() or row.candles[1].flame:IsShown() then fail(scenario, "without achievements the candles stay") end
		if not (row.go:IsShown() and row.go.label:GetText() ~= "") then fail(scenario, "without achievements there is no next step") end
		-- Somebody who put the old list of them away sees no new one.
		ns.db.global.setupSeen = true
		UI.Refresh()
		if sec.visible then fail(scenario, "what was put away is back") end
		ns.ModuleActive = active
	end)
end

-- ------------------------------------------------------------ what steps aside
do
	local scenario = P .. "a setting of Home that is looked for is shown while the first questions wait, which come back after"
	with(scenario, { asking = true, ledger = {} }, function(ns, UI)
		if section(UI, "minimap").visible then fail(scenario, "SKIPPED -- the questions share the page") end
		local e = UI.Reveal("general.silentChat")
		if not (e and UI.RowShown("general.silentChat")) then fail(scenario, "the search leads nowhere") end
		if section(UI, "firstRun").visible then fail(scenario, "the questions stay beside it") end
		if not UI.footer.frame:IsShown() or not UI.header.snooze:IsShown() then fail(scenario, "Home is half a first one") end
		UI.Refresh()
		if not UI.RowShown("general.silentChat") then fail(scenario, "a repaint takes it away again") end
		ns.OpenOptions("people")
		ns.OpenOptions("general")
		if not section(UI, "firstRun").visible or UI.RowShown("general.silentChat") then fail(scenario, "the questions do not come back") end
		-- The head's own controls and the foot's reset too, which wait as well.
		for key, frame in pairs({ snooze = UI.header.snooze, enabled = UI.header.enabled.frame, reset = UI.footer.reset }) do
			ns.OpenOptions("people")
			ns.OpenOptions("general")
			if frame:IsVisible() then fail(scenario, "SKIPPED -- " .. key .. " does not wait") end
			UI.Choose({ header = key })
			if not frame:IsVisible() then fail(scenario, "found, " .. key .. " is not there") end
		end
		if not UI.Reveal("general.firstVoice") then fail(scenario, "a question itself is not found") end
	end)
end
