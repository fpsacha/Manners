-- The Achievements page, its notice and the pinned goals on screen: the faults of
-- the pass of 22 December 2026, one scenario each.
--
-- Every scenario name starts with "third-ach-page:" so the mutations in
-- tests/mutations/third-ach-page.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "third-ach-page: "
local BOARD, SETTINGS = "achievements.board", "achievements.notifications"

-- One session, the window shut; body(ns, A, db). `env.saved` is the saved file it
-- starts with, `env.setup` runs on the reset mock.
local TOUCHED = { "GetCurrentKeyBoardFocus", "LOCALIZED_CLASS_NAMES_MALE", "CreateFrame" }
local function with(scenario, class, body, env)
	env = env or {}
	Mock.reset()
	local was = {}
	for _, name in ipairs(TOUCHED) do was[name] = rawget(_G, name) end
	if env.setup then env.setup() end
	MannersAchievementsDB = env.saved
	Mock.class = class
	local width, height = UIParent.GetWidth, UIParent.GetHeight
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		Mock.runTimers(60)
		body(ns, ns.Achievements, ns.Achievements.Database())
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
	end)
	UIParent.GetWidth, UIParent.GetHeight = width, height
	for _, name in ipairs(TOUCHED) do rawset(_G, name, was[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function press(b)
	b:GetScript("OnClick")(b, "LeftButton", false)
end

-- The page opened, with where you stand and the board as the window drew them.
local function opened(ns)
	ns.OpenOptions("achievements", true)
	local UI = ns.WindowUI
	return UI.RowFor("achievements.achievementStanding"), UI.RowFor("achievements.achievementBoard"), UI
end

---------------------------------------------------------------------------
-- the board
---------------------------------------------------------------------------

do
	local scenario = P .. "a card names another character of no known name by its class in words"
	with(scenario, "PRIEST", function(ns)
		rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", { WARRIOR = "Warrior" })
		local stand, board = opened(ns)
		press(stand.switches[2])
		if stand.characters[2].name:GetText() ~= "Warrior" then fail(scenario, "SKIPPED -- the list has no warrior") return end
		if board.byId.returns.day:GetText() ~= "Goal 2 by Warrior" then
			fail(scenario, "the card says " .. tostring(board.byId.returns.day:GetText()))
		end
	end, { saved = { characters = { ["G2:WARRIOR"] = { version = 2, class = "WARRIOR", metrics = {}, earned = { returns = 2 } } } } })
end

do
	local scenario = P .. "Pinned says nothing is pinned only where nothing is"
	with(scenario, "PRIEST", function(ns, A)
		local _, board = opened(ns)
		local function says() return board.none:IsShown() and board.none:GetText() or "" end
		A.SetView("filter", "pinned")
		ns.RefreshOptionsDisplay()
		if not says():find("^Nothing is pinned") then fail(scenario, "with no pin it says: " .. says()) end
		A.TogglePin(A.BY_ID.daily)
		A.SetView("theme", "gratitude")
		ns.RefreshOptionsDisplay()
		if says() ~= "Nothing matches. Choose another kind or show all." then
			fail(scenario, "with a pin of another kind it says: " .. says())
		end
	end)
end

do
	local scenario = P .. "nothing matches is not said over the cards of others that match"
	with(scenario, "MAGE", function(ns, A)
		local _, board = opened(ns)
		A.SetView("search", "resurrect")
		ns.RefreshOptionsDisplay()
		if board.listed ~= 0 or board.othersCount == 0 then fail(scenario, "SKIPPED -- a mage finds a resurrection") return end
		if not (board.none:IsShown() and board.showAll:IsShown()) then fail(scenario, "nothing found, and no word of it") end
		press(board.othersButton)
		if not board.cards[1]:IsShown() then fail(scenario, "Show them shows none") end
		if board.none:IsShown() or board.showAll:IsShown() then fail(scenario, "over them stands: " .. board.none:GetText()) end
		-- Shown or not, with none of theirs either there is nothing.
		A.SetView("search", "nobody at all")
		ns.RefreshOptionsDisplay()
		if not (board.none:IsShown() and board.showAll:IsShown()) then fail(scenario, "nothing at all found, and no word of it") end
	end)
end

do
	local scenario = P .. "a goal gone to empties the search box with the search, and gives the keyboard back"
	with(scenario, "PRIEST", function(ns, A)
		local stand, board = opened(ns)
		local box = board.search
		local function typed(words)
			box:SetFocus()
			box:SetText(words)
			box:GetScript("OnTextChanged")(box, true)
		end
		typed("nobody at all")
		if board.listed ~= 0 then fail(scenario, "SKIPPED -- the search finds something") return end
		press(stand.next[1])
		if A.session.search ~= "" or board.listed == 0 then fail(scenario, "the card gone to is not on the board") end
		if box:GetText() ~= "" then fail(scenario, "the box still says " .. box:GetText()) end
		if box:HasFocus() then fail(scenario, "the next key goes on searching") end
		-- A card the search does find keeps the words.
		local name = stand.next[1].def.name
		typed(name)
		press(stand.next[1])
		if box:HasFocus() then fail(scenario, "with the card in sight, the next key goes on searching") end
		if box:GetText() ~= name or A.session.search ~= name then fail(scenario, "a search that finds the card is thrown away") end
	end)
end

do
	local scenario = P .. "a fight that starts gives back the keyboard from Search achievements"
	with(scenario, "PRIEST", function(ns)
		GetCurrentKeyBoardFocus = function() return Mock.focus end
		local create = CreateFrame
		CreateFrame = function(kind, name, ...)
			local f = create(kind, name, ...)
			f.GetName = function() return name end
			return f
		end
		local _, board = opened(ns)
		board.search:SetFocus()
		board.search:SetText("night")
		board.search:GetScript("OnTextChanged")(board.search, true)
		if not board.search:HasFocus() then fail(scenario, "SKIPPED -- the box does not have the keyboard") return end
		ns.addon:PLAYER_REGEN_DISABLED()
		if board.search:HasFocus() then fail(scenario, "the box keeps every key of the fight") end
		if board.search:GetText() ~= "night" then fail(scenario, "the words typed are gone") end
	end)
end

do
	local scenario = P .. "a press on the star puts away the words that say what it did"
	with(scenario, "PRIEST", function(ns, A)
		local _, board = opened(ns)
		local star = board.byId.returns.star
		star:GetScript("OnEnter")(star)
		Mock.runTimers(3)
		if not GameTooltip:IsShown() then fail(scenario, "SKIPPED -- the star says nothing") return end
		star:GetScript("OnMouseDown")(star, "LeftButton")
		press(star)
		if not A.IsPinned(A.State(), A.BY_ID.returns) then fail(scenario, "SKIPPED -- the star pins nothing") return end
		if GameTooltip:IsShown() then fail(scenario, "pinned, it still says to pin it") end
	end)
end

---------------------------------------------------------------------------
-- the pins
---------------------------------------------------------------------------

do
	local scenario = P .. "a pin whose module is off is kept while others are pinned, and comes back with it"
	with(scenario, "PRIEST", function(_, A)
		local st, api = A.State(), MannersAPI
		local real, cures = api.CanCure, true
		api.CanCure = function(...)
			if cures then return true, true end
			return false, false
		end
		local function module(on)
			cures = on
			A.Forget()
		end
		local function pins()
			local out = {}
			for i, def in ipairs(A.Pinned(st)) do out[i] = def.id end
			return table.concat(out, " ")
		end
		local function toggle(id) A.TogglePin(A.BY_ID[id]) end
		module(true)
		toggle("cure")
		toggle("returns")
		if pins() ~= "cure returns" then fail(scenario, "SKIPPED -- pinned: " .. pins()) end
		module(false)
		if pins() ~= "returns" then fail(scenario, "SKIPPED -- with no cure, pinned: " .. pins()) end
		toggle("raid")
		module(true)
		if pins() ~= "cure returns raid" then fail(scenario, "back with its module, pinned: " .. pins()) end
		-- Three taken meanwhile: never a fourth line.
		module(false)
		toggle("thanks")
		if pins() ~= "returns raid thanks" then fail(scenario, "a third pin while it is away leaves: " .. pins()) end
		module(true)
		if pins() ~= "returns raid thanks" then fail(scenario, "with its module back there are: " .. pins()) end
		-- The next click leaves what is shown, and no fourth in waiting.
		toggle("thanks")
		if pins() ~= "returns raid" then fail(scenario, "one taken off leaves: " .. pins()) end
		toggle("cure")
		if pins() ~= "returns raid cure" then fail(scenario, "pinned again: " .. pins()) end
		-- One complete has done with its pin for good, its module there or not.
		st.earned.cure = 3
		toggle("thanks")
		st.earned.cure = nil
		if pins() ~= "returns raid thanks" then fail(scenario, "a complete one kept its pin: " .. pins()) end
		api.CanCure = real
	end)
end

do
	local scenario = P .. "the pinned goals grow downward from where they were put"
	with(scenario, "PRIEST", function(ns, A, db)
		A.TogglePin(A.BY_ID.returns)
		A.ShowStrip(true)
		H.findOption(ns.optionsTable, "achievementStripMove").func()
		local strip = A.StripPlace.frame()
		if not (A.StripPlace.Moving() and strip:GetHeight() == 48) then fail(scenario, "SKIPPED -- one line is not up to be moved") return end
		UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
		-- Where its anchor puts its middle: hung from its middle at first, 300 up.
		local function top()
			local at = strip.points[#strip.points]
			return at[5] + (at[1] == "CENTER" and strip:GetHeight() / 2 or 0), at
		end
		strip.GetCenter = function() return 900, 450 + (db.strip.y and top() - strip:GetHeight() / 2 or 300) end
		ns.Mover.Stale()
		ns.Mover.Choose("@achievementStrip")
		ns.Mover.KeyDown(ns.Mover.Keys(), "RIGHT")
		local put, at = top()
		if put ~= 324 or at[4] ~= 101 then fail(scenario, ("moved, its top is at %s, %s"):format(tostring(at[4]), tostring(put))) end
		-- From there again: what was kept reads back as the same place.
		ns.Mover.KeyDown(ns.Mover.Keys(), "UP")
		if top() ~= 325 then fail(scenario, "a nudge up puts its top at " .. top()) end
		ns.PromptMove.Finish()
		A.TogglePin(A.BY_ID.thanks)
		A.TogglePin(A.BY_ID.daily)
		Mock.runTimers(0)
		if strip:GetHeight() ~= 120 then fail(scenario, "SKIPPED -- three lines are not three") return end
		if top() ~= 325 then fail(scenario, "with three goals its top went to " .. top()) end
		A.StripPlace.Put()
		if top() ~= 325 then fail(scenario, "put up again its top is at " .. top()) end
	end)
end

do
	local scenario = P .. "the pinned goals switched on with nothing pinned say so under the switch"
	with(scenario, "PRIEST", function(ns, A)
		local _, _, UI = opened(ns)
		UI.ShowPart("achievements", "achievements.strip")
		local function note()
			ns.RefreshOptionsDisplay()
			return UI.RowShown("achievements.achievementStripNone")
		end
		if note() then fail(scenario, "it is said with the switch off") end
		H.findOption(ns.optionsTable, "achievementStrip").set(nil, true)
		if not note() then fail(scenario, "on, with nothing pinned, nothing says why nothing shows") end
		A.TogglePin(A.BY_ID.returns)
		if note() then fail(scenario, "it is still said with a goal pinned") end
	end)
end

-- The window is never drawn again by hand here: the last pin going has to do it.
do
	local scenario = P .. "the last pin gone while the switch is in view says so under it at once"
	for how, unpin in pairs({
		["taken off on the list"] = function(A)
			local line = A.StripPlace.frame().lines[1]
			line:GetScript("OnClick")(line, "RightButton")
		end,
		["reached"] = function(A)
			local st, def = A.State(), A.BY_ID.returns
			st.metrics.returns = def.goals[#def.goals] - 1
			MannersAPI:Fire("Favour.Settled", "Friend", { at = GetTime(), class = "MAGE" }, { reason = "owed" })
		end,
	}) do
		with(scenario, "PRIEST", function(ns, A)
			local _, _, UI = opened(ns)
			UI.ShowPart("achievements", "achievements.strip")
			A.TogglePin(A.BY_ID.returns)
			H.findOption(ns.optionsTable, "achievementStrip").set(nil, true)
			ns.RefreshOptionsDisplay()
			Mock.runTimers(1)
			local list = A.StripPlace.frame()
			if not list:IsShown() or UI.RowShown("achievements.achievementStripNone") then
				fail(scenario, "SKIPPED -- the pinned goal is not on screen")
				return
			end
			unpin(A)
			Mock.runTimers(5)
			if list:IsShown() then fail(scenario, how .. ", the goal is still on screen") end
			if not UI.RowShown("achievements.achievementStripNone") then
				fail(scenario, how .. ", nothing says why nothing shows")
			end
		end)
	end
end

---------------------------------------------------------------------------
-- the notice
---------------------------------------------------------------------------

do
	local scenario = P .. "a click on a notice of no one goal opens the page at the board under where you stand"
	with(scenario, "PRIEST", function(ns, A, db)
		db.notification = "banner"
		local stand, _, UI = opened(ns)
		UI.ShowPart("achievements", SETTINGS)
		ns.CloseOptions()
		A.AnnounceRank(3)
		Mock.runTimers(0)
		local b = A.BannerPlace.frame()
		if not b:IsShown() then fail(scenario, "SKIPPED -- no banner") return end
		b:GetScript("OnMouseUp")(b, "LeftButton")
		local e, view = UI.Where("achievements.achievementBoard").e, UI.view
		if not UI.Shown() or not stand.rank:IsVisible() or e.y - view.scrollY > 60 or e.y < view.scrollY then
			fail(scenario, ("the click opens %s, the board %s down"):format(tostring(UI.page), tostring(e.y - view.scrollY)))
		end
	end)
end

do
	local scenario = P .. "one cast that reaches several goals tells what all of them are worth"
	with(scenario, "PRIEST", function(_, A, db)
		db.notification = "banner"
		local st, def = A.State(), A.BY_ID.returns
		-- One more favour brings the count there; what the banner says of this one.
		local function told(count)
			st.metrics.returns = count - 1
			MannersAPI:Fire("Favour.Settled", "Friend " .. count, { at = GetTime(), class = "MAGE" }, { reason = "owed" })
			Mock.runTimers(3)
			local b, points = A.BannerPlace.frame(), nil
			for _ = 1, 12 do
				if not b:IsShown() then break end
				if b.title:GetText() == def.name then points = b.detail:GetText():match("%+%d+ points") end
				A.PutAwayBanner()
			end
			return points
		end
		local first = "+" .. A.PointsOf(def, 1) .. " points"
		if told(def.goals[1]) ~= first then fail(scenario, "the first goal alone is not told as " .. first) end
		local rest = "+" .. A.PointsOf(def, 3) - A.PointsOf(def, 1) .. " points"
		local says = told(def.goals[3])
		if says ~= rest then fail(scenario, ("two goals at once are told as %s, not %s"):format(tostring(says), rest)) end
	end)
end

---------------------------------------------------------------------------
-- where you stand
---------------------------------------------------------------------------

do
	local scenario = P .. "a record shared by a class is no character of its own once one has copied it"
	local function shared(points) return { version = 3, class = "PRIEST", points = points, metrics = {}, earned = { returns = 2 } } end
	with(scenario, "PRIEST", function(ns, A)
		local stand = opened(ns)
		if #A.Characters() ~= 1 or stand.switches[1]:IsShown() then
			fail(scenario, "one character is listed as " .. #A.Characters())
		end
		if not A.Database().characters["local:PRIEST"] then fail(scenario, "the shared record was thrown away") end
	end, { saved = { characters = { ["local:PRIEST"] = shared(40) } } })
	-- Nobody of that class has one of their own: it is all there is of them.
	with(scenario .. " (another class)", "PRIEST", function(_, A)
		local list = A.Characters()
		if #list ~= 2 or list[2].class ~= "MAGE" then fail(scenario, "a mage nobody copied is left out") end
	end, { saved = { characters = { ["local:MAGE"] = { version = 3, class = "MAGE", points = 40, metrics = {}, earned = { returns = 2 } } } } })
	-- The client withholds who this is: the shared record is this character's.
	with(scenario .. " (withheld)", "PRIEST", function(_, A)
		local realGUID, realName = UnitGUID, UnitName
		UnitGUID = function(unit) if unit ~= "player" then return realGUID(unit) end end
		UnitName = function(unit) if unit ~= "player" then return realName(unit) end end
		local list = A.Characters()
		UnitGUID, UnitName = realGUID, realName
		if not (list[1] and list[1].mine) then fail(scenario, "this character is not among its own") end
	end, { saved = { characters = { ["local:PRIEST"] = shared(40), ["G9:PRIEST"] = shared(90) } } })
end

do
	local scenario = P .. "the rank bar writes its thousands as the rest of the page does"
	with(scenario, "PRIEST", function(ns, A)
		local stand = opened(ns)
		local real = A.Standing
		local function says(points, rank, at)
			A.Standing = function(st)
				local out = real(st)
				out.points, out.rank = points, rank
				for i, step in ipairs(out.ladder) do step.at = at + i end
				return out
			end
			stand:Refresh()
			A.Standing = real
			return stand.rankText:GetText() or ""
		end
		local bar = says(1190, 10, 2439)
		if not bar:find("^1,190 / 2,450 points to ") then fail(scenario, "on the way it says: " .. bar) end
		bar = says(3500, 12, 2288)
		if bar ~= "3,500 points, 1,200 past the highest rank" then fail(scenario, "past the last it says: " .. bar) end
		bar = says(2300, 12, 2288)
		if bar ~= "2,300 points, the highest rank" then fail(scenario, "at the last it says: " .. bar) end
	end)
end

do
	local scenario = P .. "the season seals go with the weekly goals, straight from the settings"
	with(scenario, "PRIEST", function(ns, A)
		local st = A.State()
		local season = A.Seasons(st)[1]
		for i = 1, A.SEAL_WEEKS do st.weeksKept[season.weeks[i]] = true end
		local stand, _, UI = opened(ns)
		if not (stand.seals[1] and stand.seals[1]:IsShown()) then fail(scenario, "SKIPPED -- no seal on the page") return end
		UI.ShowPart("achievements", SETTINGS)
		H.findOption(ns.optionsTable, "achievementWeekly").set(nil, false)
		Mock.runTimers(0)
		UI.ShowPart("achievements", BOARD)
		if stand.weekTitle:IsShown() then fail(scenario, "SKIPPED -- the weekly goals are still on") end
		if stand.seals[1]:IsShown() then fail(scenario, "a seal floats over Earned lately") end
	end)
end
