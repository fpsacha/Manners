-- The Achievements page: its model and choices (Modules/Achievements/
-- Achievements.lua), where you stand over every tab (Standing.lua), the lists of goals (Goals.lua), the board of
-- cards (Board.lua), the journal and the statistics (Records.lua).
--
-- Every scenario name starts with "achievements-page:" so the mutations in
-- tests/mutations/achievements-page.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "achievements-page: "
local DAY = 86400

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

-- One session with the window open on Achievements; body(ns, UI, A, W). The
-- mock's date() answers noon of every day: the page's own days are read off the
-- mock's clock here.
local function with(scenario, body, class, setup)
	Mock.reset()
	if setup then setup() end
	MannersAchievementsDB = nil
	if class then Mock.class = class end
	local realDate = rawget(_G, "date")
	rawset(_G, "date", function(fmt, at)
		if fmt == "%Y-%m-%d" then return os.date("!%Y-%m-%d", math.floor(at or time())) end
		return realDate(fmt, at)
	end)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		Mock.runTimers(0)
		ns.OpenOptions("achievements", true)
		body(ns, ns.WindowUI, ns.Achievements, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
	end)
	rawset(_G, "date", realDate)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A favour returned to each of so many new people, and the moment after in which
-- the server may still refuse the cast.
local people = 0
local function favours(n)
	for _ = 1, n do
		people = people + 1
		MannersAPI:Fire("Favour.Settled", "Friend " .. people, { at = GetTime(), class = "MAGE" }, { reason = "owed" })
	end
	Mock.runTimers(3)
end

-- The page's own rows, as the window drew them.
local function standing(UI) return UI.RowFor("achievements.achievementStanding") end
local function board(UI) return UI.RowFor("achievements.achievementBoard") end
-- A list of goals on the page (Goals.lua): "next", "week" or "lately", its row and its part.
local function list(UI, name)
	for _, sec in ipairs(UI.Model("achievements").sections) do
		if sec.key == "achievements." .. name then return sec.entries[1].row, sec end
	end
end

local function chip(list, value)
	for _, b in ipairs(list) do if b.value == value then return b end end
end

do
	local scenario = P .. "where you stand, then the board, the journal, the statistics and the settings, on one page"
	with(scenario, function(ns, UI)
		-- With a notification, or its sound and its example are not drawn.
		H.findOption(ns.optionsTable, "achievementNotification").set(nil, "banner")
		UI.Refresh()
		local stand = standing(UI)
		if not (UI.RowShown("achievements.achievementStanding") and stand.steps[12]:IsShown() and stand.rankBar:IsShown()) then
			fail(scenario, "no marks or no bar over the page")
		end
		if not stand.facts:IsShown() then fail(scenario, "the figures are missing") end
		for name, title in pairs({ next = ns.L["Next up"], week = ns.L["This week"], lately = ns.L["Lately earned"] }) do
			local row, sec = list(UI, name)
			if not (sec.visible and sec.title:IsShown() and sec.title:GetText() == title and row.frame:IsShown()) then fail(scenario, title .. " is missing") end
		end
		local nextRow, weekRow = list(UI, "next"), list(UI, "week")
		if nextRow.frame:GetHeight() ~= weekRow.frame:GetHeight() then fail(scenario, "the two lists side by side are not as high as each other") end
		local last = -1
		for _, path in ipairs({ "achievementStanding", "achievementBoard", "achievementJournal", "achievementStats", "achievementNotification", "achievementReset" }) do
			local w = UI.Where("achievements." .. path)
			UI.ShowPart("achievements", w.sec.key)
			if not UI.RowShown("achievements." .. path) then fail(scenario, path .. " is not on the page")
			elseif w.e.y <= last then fail(scenario, path .. " is not under what comes before it")
			else last = w.e.y end
		end
		-- Each part has a tab: what is near, the week and the last ones earned share the first.
		H.tabs(ns)
		UI.Refresh()
		local want = { ns.L["Next up"], ns.L["All goals"], ns.L["Journal"], ns.L["Statistics"], ns.L["Settings"] }
		for i, text in ipairs(want) do
			local tab = UI.header.tabs.list[i]
			if not (tab and tab:IsShown() and tab.label:GetText() == text) then fail(scenario, "no tab for " .. text) end
		end
	end)
end

do
	-- At the window's own size, on a tree measured as the renderer draws, with all
	-- there can be over the cards: the weekly goals, a switch of characters, two lines of figures
	-- and six earned lately.
	local scenario = P .. "the link to the board shows a whole row of cards"
	local FT = dofile(dir .. "/tests/frametree.lua")
	with(scenario, function(_, UI, A)
		favours(10)
		MannersAPI:Fire("Thanked", "Giver")
		Mock.runTimers(3)
		local st = A.State()
		for _, season in ipairs(A.Seasons(st)) do
			for i = 1, A.SEAL_WEEKS do st.weeksKept[season.weeks[i]] = true end
		end
		st.weeks = { last = A.WeekNumber(A.Day()), run = 4 }
		A.Database().characters.other = { version = 3, class = "PRIEST", who = "Tamsin", earned = { first = 1 }, metrics = {} }
		UI.Refresh()
		local stand, cards = standing(UI), board(UI)
		if not (stand.many and list(UI, "week").count == 3 and list(UI, "lately").count >= 4) then
			fail(scenario, "SKIPPED -- not all of it is over the cards") return
		end
		-- As the link to the board leaves it.
		UI.ShowPart("achievements", "achievements.board")
		local top = UI.Where("achievements.achievementBoard").e.y - UI.view.scrollY
		local card = cards.cards[1]
		if not (cards.cols >= 2 and card.top) then fail(scenario, "SKIPPED -- the cards are not laid out") return end
		-- The tree's letters are wider than the game's: the chips take a second line
		-- here that they do not take there.
		local second = -select(5, unpack(cards.chips[#cards.chips].points[1]))
		local foot = top + card.top + card:GetHeight() - second
		if foot > UI.view.height then
			fail(scenario, ("the first cards end %d down a page that shows %d"):format(foot, UI.view.height))
		end
	end, nil, FT.install)
	FT.uninstall()
end

do
	local scenario = P .. "the rank, its bar in words, a mark for each rank and the figures"
	with(scenario, function(ns, UI, A)
		local stand = standing(UI)
		local now = A.Standing(A.State())
		local ladder = now.ladder
		if #stand.steps ~= 12 or #ladder ~= 12 then fail(scenario, "there are " .. #stand.steps .. " marks for " .. #ladder .. " ranks") end
		if stand.rank:GetText() ~= ladder[1].name then fail(scenario, "the rank reads " .. tostring(stand.rank:GetText())) end
		local words = stand.rankText:GetText() or ""
		if not words:find("0 of " .. ladder[2].at, 1, true) or not words:find(ladder[2].name, 1, true) then
			fail(scenario, "the bar says: " .. words)
		end
		local facts = stand.facts:GetText() or ""
		for _, figure in ipairs({ ("0 of %d goals reached"):format(now.allGoals), ("0 of %d complete"):format(now.listed),
			("0 of %d hidden found"):format(now.hidden) }) do
			if not facts:find(figure, 1, true) then fail(scenario, "the figures say: " .. facts) end
		end
		if not (stand.over:GetText() or ""):find("Rank 1 of 12", 1, true) then
			fail(scenario, "the step is not told in words: " .. tostring(stand.over:GetText()))
		end
		-- Exactly the points of a rank is that rank, and the candles after it are not lit.
		local st = A.State()
		local real = A.Ladder
		A.Ladder = function(max)
			local steps = real(max)
			steps[3].at, steps[4].at = 55, 110
			return steps
		end
		for _, id in ipairs({ "returns", "swift", "regular", "day10", "daily", "liked" }) do st.earned[id] = 1 end
		stand:Refresh()
		if stand.points ~= 55 or stand.rankAt ~= 3 or stand.rank:GetText() ~= ladder[3].name then
			fail(scenario, tostring(stand.points) .. " points read as " .. tostring(stand.rank:GetText()) .. " at step " .. tostring(stand.rankAt))
		end
		stand:Layout(stand.width)
		if not stand.steps[3].reached or stand.steps[4].reached then fail(scenario, "the third mark is not the last one reached") end
		if stand.steps[3].mark._color[4] <= stand.steps[4].mark._color[4] then fail(scenario, "a rank reached is marked as one to come") end
		-- 55 of the 110 the next asks for: the bar is as full as its words say.
		if math.abs(stand.rankBar.share - 0.5) > 0.001 then fail(scenario, "55 / 110 fills " .. stand.rankBar.share .. " of the bar") end
		A.Ladder = real
		for id in pairs(st.earned) do st.earned[id] = nil end
		st.bestRank = 1
		favours(1)
		if stand.points ~= 10 then fail(scenario, "one favour is worth " .. tostring(stand.points) .. " points, not 10") end
		-- Past the highest rank, how far past.
		A.Ladder = function(max)
			local steps = real(max)
			for i, step in ipairs(steps) do step.at = i - 1 end
			steps[12].at = 5
			return steps
		end
		stand:Refresh()
		if not (stand.rankText:GetText() or ""):find("5 past the highest rank", 1, true) then
			fail(scenario, "past the highest rank the bar says: " .. tostring(stand.rankText:GetText()))
		end
		A.Ladder = real
	end)
end

do
	local scenario = P .. "Next up holds the pins first, three at most, then what is closest"
	with(scenario, function(ns, UI, A)
		local up, cards = list(UI, "next"), board(UI)
		local st = A.State()
		favours(8)
		local function ids()
			local out = {}
			for i = 1, up.count do out[i] = up.lines[i].def.id end
			return table.concat(out, " ")
		end
		-- Eight of the ten favours Returning the Favour asks for: the closest.
		if ids():match("^%S+") ~= "returns" then fail(scenario, "the closest goal does not lead: " .. ids()) end
		if up.lines[1].star:IsShown() then fail(scenario, "one nobody pinned wears a star") end
		press(cards.byId.notes.star)
		press(cards.byId.thanks.star)
		press(cards.byId.seasons.star)
		if ids() ~= "notes thanks seasons" then fail(scenario, "three pins leave Next up at: " .. ids()) end
		if not up.lines[1].star:IsShown() or not cards.byId.notes.star.pinned then fail(scenario, "a pin shows no star") end
		press(cards.byId.please.star)
		if ids() ~= "thanks seasons please" or #st.pinned ~= 3 then
			fail(scenario, "a fourth pin did not take the place of the oldest: " .. ids())
		end
		A.SetView("filter", "pinned")
		if #(A.List()) ~= 3 then fail(scenario, "Pinned lists " .. #(A.List())) end
		A.SetView("filter", "all")
		-- The star on it takes the pin off.
		press(up.lines[1].star)
		if ids() ~= "seasons please returns" then fail(scenario, "unpinned there, Next up holds: " .. ids()) end
		-- A complete one has done with its pin, and no star to pin it with.
		st.earned.seasons = 3
		ns.RefreshOptionsDisplay()
		if ids():find("seasons", 1, true) or cards.byId.seasons.star:IsShown() then fail(scenario, "a complete one is still next: " .. ids()) end
		-- What is hidden is never next, however close.
		st.metrics.strangerDays = 2
		for _, def in ipairs(A.NextUp(st, 100)) do
			if def.hidden then fail(scenario, "Next up gives away " .. def.id) end
		end
	end)
end

do
	local scenario = P .. "a goal of Next up opens the board at its card and lights it once"
	with(scenario, function(ns, UI, A)
		favours(8)
		UI.ShowPart("achievements", "achievements.stats")
		A.SetView("theme", "courtesy")
		A.SetView("search", "nobody at all")
		local scrolled
		local real = UI.ScrollTo
		UI.ScrollTo = function(y) scrolled = y return real(y) end
		press(list(UI, "next").lines[1])
		UI.ScrollTo = real
		if not UI.RowShown("achievements.achievementBoard") then fail(scenario, "the board was not opened") return end
		local card = board(UI).byId.returns
		if not (card and card:IsShown()) then fail(scenario, "the board leaves out the card gone to") return end
		local place = UI.Where("achievements.achievementBoard").e.y + card.top - 30
		if scrolled ~= place then fail(scenario, ("the page was scrolled to %s, its card is at %d"):format(tostring(scrolled), place)) end
		local step = card:GetScript("OnUpdate")
		if not (card.shine and card.shine[1]:IsShown() and step) then fail(scenario, "its edge is not lit") return end
		step(card, 0.3)
		if not card.shine[1]:IsShown() then fail(scenario, "its edge went out at once") end
		step(card, 0.4)
		if card.shine[1]:IsShown() or card:GetScript("OnUpdate") then fail(scenario, "its edge stays lit past 0.6 seconds") end
		-- One already on the board keeps the choices as they are.
		A.SetView("theme", "gratitude")
		press(list(UI, "next").lines[1])
		if A.Database().theme ~= "gratitude" then fail(scenario, "a card in sight threw the chosen kind away") end
	end)
end

do
	local scenario = P .. "Lately earned says how long ago each was, and marks what is new until the page was looked at"
	with(scenario, function(ns, UI, A)
		local lately = list(UI, "lately")
		if lately.count ~= 0 or not lately.nothing.says:IsShown() or lately.nothing.candle.flame:IsShown() then fail(scenario, "nothing earned, and no word of it") end
		Mock.advance(DAY)
		favours(1)
		local first = lately.lines[1]
		if lately.count ~= 1 or first.def.id ~= "first" then fail(scenario, "Lately earned holds " .. tostring(lately.count)) return end
		if first.count:GetText() ~= ns.Ledger.Ago(0) then fail(scenario, "it was earned " .. tostring(first.count:GetText())) end
		if lately.nothing.says:IsShown() then fail(scenario, "the empty candle stays") end
		if not first.fresh then fail(scenario, "what was just earned is not marked new") end
		-- Painted again and again while it is looked at, it stays marked.
		ns.RefreshOptionsDisplay()
		Mock.runTimers(0)
		ns.RefreshOptionsDisplay()
		if not first.fresh then fail(scenario, "a repaint took the mark off") end
		-- Another of the page's tabs looked at and back: the page did not go.
		H.tabs(ns)
		UI.Refresh()
		local tabs = {}
		for i, tab in ipairs(UI.Model("achievements").tabs or {}) do tabs[i] = tab.key end
		if #tabs < 2 then fail(scenario, "SKIPPED -- the page has no tabs") return end
		for i = #tabs, 1, -1 do UI.ShowTab(tabs[i]) end
		ns.RefreshOptionsDisplay()
		if not first.fresh then fail(scenario, "another tab took the mark off") end
		Mock.advance(60)
		UI.ShowPage("general")
		Mock.runTimers(0)
		UI.ShowPage("achievements")
		if first.fresh then fail(scenario, "it is still new after the page was looked at") end
	end)
end

do
	local scenario = P .. "a chip for each kind with how many are complete, and Show all gets out of an empty list"
	with(scenario, function(ns, UI, A)
		local cards = board(UI)
		if #cards.chips ~= #A.THEMES + 1 then fail(scenario, #cards.chips .. " chips for " .. #A.THEMES .. " kinds") end
		local listed = A.Standing(A.State()).listed
		if cards.chips[1].count:GetText() ~= "0 of " .. listed then
			fail(scenario, "the first chip counts " .. tostring(cards.chips[1].count:GetText()))
		end
		favours(1)
		if cards.chips[1].count:GetText() ~= "1 of " .. listed or (chip(cards.chips, "gratitude").count:GetText() or ""):sub(1, 5) ~= "1 of " then
			fail(scenario, "one complete achievement is not counted: " .. tostring(cards.chips[1].count:GetText()))
		end
		-- A kind chip chooses the kind.
		press(chip(cards.chips, "courtesy"))
		if A.Database().theme ~= "courtesy" then fail(scenario, "a kind chip did not choose its kind") end
		-- Earned in a kind with nothing earned: empty, with a way out.
		press(chip(cards.showTabs, "earned"))
		if cards.shown ~= 0 then fail(scenario, "Courtesy shows " .. cards.shown .. " earned") end
		if not cards.showAll:IsShown() then fail(scenario, "an empty board has no Show all") end
		press(cards.showAll)
		if A.Database().filter ~= "all" or A.Database().theme ~= "all" then fail(scenario, "Show all did not show all") end
		if cards.showAll:IsShown() or cards.shown < 30 then fail(scenario, "the board stays empty after Show all") end
	end)
end

do
	local scenario = P .. "a card shows its goals as pips, what the next is worth and the day of the last"
	with(scenario, function(ns, UI, A)
		local cards = board(UI)
		local returns, first = cards.byId.returns, cards.byId.first
		local pips = 0
		for _, pip in ipairs(returns.pips) do if pip:IsShown() then pips = pips + 1 end end
		if pips ~= 3 then fail(scenario, "Returning the Favour has " .. pips .. " pips, not 3") end
		if first.pips[1]:IsShown() then fail(scenario, "a single goal has a pip") end
		if returns.worth:GetText() ~= "+10" then fail(scenario, "its first goal is worth " .. tostring(returns.worth:GetText())) end
		if returns.shield.metal ~= "ShieldNone" or not returns.shield.icon:IsDesaturated() then
			fail(scenario, "one not started wears " .. tostring(returns.shield.metal))
		end
		favours(10)
		if not returns.pips[1].reached or returns.pips[2].reached then
			fail(scenario, "ten favours should light exactly the first goal")
		end
		if returns.worth:GetText() ~= "+20" then fail(scenario, "its second goal is worth " .. tostring(returns.worth:GetText())) end
		if returns.day:GetText() ~= "Goal 1 on " .. date("%Y-%m-%d", time()) then fail(scenario, "its foot says: " .. tostring(returns.day:GetText())) end
		if returns.count:GetText() ~= "10 of 75" or math.abs(returns.bar.share - 10 / 75) > 0.001 then
			fail(scenario, "10 of 75 reads " .. tostring(returns.count:GetText()) .. " and fills " .. returns.bar.share)
		end
		-- The metal by the goals left: one goal is gold at once, three go by bronze.
		if returns.shield.metal ~= "ShieldBronze" or first.shield.metal ~= "ShieldGold" then
			fail(scenario, "the shields are " .. tostring(returns.shield.metal) .. " and " .. tostring(first.shield.metal))
		end
		if first.worth:GetText() ~= "10 points" or not (first.day:GetText() or ""):find("^Completed on ") then
			fail(scenario, "a complete one says " .. tostring(first.worth:GetText()) .. ", " .. tostring(first.day:GetText()))
		end
		-- A goal whose own day was never kept is dated before a day, not on one.
		local st = A.State()
		st.earned.regular, st.migratedAt = 1, time()
		ns.RefreshOptionsDisplay()
		if cards.byId.regular.day:GetText() ~= "Goal 1 before " .. date("%Y-%m-%d", time()) then
			fail(scenario, "a goal of no known day says: " .. tostring(cards.byId.regular.day:GetText()))
		end
	end)
end

do
	local scenario = P .. "a hidden moment is a covered shield with its hint, in every order and choice"
	with(scenario, function(ns, UI, A)
		local cards = board(UI)
		local hidden = cards.byId.threedays
		if hidden.title:GetText() ~= ns.L["A hidden moment"] or hidden.desc:GetText() ~= hidden.def.hint then
			fail(scenario, "it gives itself away: " .. tostring(hidden.title:GetText()) .. ", " .. tostring(hidden.desc:GetText()))
		end
		if hidden.shield.metal ~= "Veiled" or hidden.shield.icon:IsShown() then fail(scenario, "its shield is not covered") end
		if hidden.pips[1]:IsShown() or hidden.bar:IsShown() or hidden.star:IsShown() or (hidden.count:GetText() or "") ~= "" then
			fail(scenario, "it shows its goals, a bar, a count or a star")
		end
		if hidden.worth:GetText() ~= "+50" then fail(scenario, "it is worth " .. tostring(hidden.worth:GetText())) end
		-- Two of its three days: neither In progress nor Closest says so.
		A.State().metrics.strangerDays = 2
		MannersAPI:Fire("Favour.Received", { name = "Giver" })
		A.SetView("filter", "progress")
		for _, def in ipairs((A.List())) do if def.id == "threedays" then fail(scenario, "In progress lists it") end end
		A.SetView("filter", "locked")
		local there = false
		for _, def in ipairs((A.List())) do there = there or def.id == "threedays" end
		if not there then fail(scenario, "Not started leaves it out") end
		A.SetView("filter", "all")
		A.SetView("sort", "closest")
		local seen = false
		for _, def in ipairs((A.List())) do
			if def.hidden then seen = true elseif seen then fail(scenario, "Closest puts a hidden one before " .. def.id) break end
		end
		A.SetView("sort", "theme")
		-- Found, it is a card like any other.
		A.State().earned.threedays = 1
		ns.RefreshOptionsDisplay()
		hidden = cards.byId.threedays
		if hidden.title:GetText() ~= hidden.def.name or hidden.shield.metal ~= "ShieldGold" or not hidden.shield.icon:IsShown() then
			fail(scenario, "found, it still hides: " .. tostring(hidden.title:GetText()))
		end
	end)
end

do
	local scenario = P .. "the search box finds a card by its words, a hidden one by its hint alone"
	with(scenario, function(ns, UI, A)
		local cards = board(UI)
		local box = cards.search
		local function typed(words)
			box:SetFocus()
			box:SetText(words)
			box:GetScript("OnTextChanged")(box, true)
			local out = {}
			for i = 1, cards.listed do out[i] = cards.cards[i].def.id end
			return table.concat(out, " ")
		end
		local got = typed("POLITE reply")
		if got ~= "thanks" then fail(scenario, "POLITE reply finds: " .. got) end
		if not (cards.cards[1]:IsShown() and not cards.cards[2]:IsShown()) then fail(scenario, "the cards left out are still drawn") end
		got = typed("night owl")
		if got ~= "" then fail(scenario, "a hidden one answers to its name: " .. got) end
		if not cards.none:IsShown() or cards.showAll.label:GetText() ~= "Clear search" then
			fail(scenario, "words that find nothing offer: " .. tostring(cards.showAll.label:GetText()))
		end
		press(cards.showAll)
		if A.session.search ~= "" or box:GetText() ~= "" or cards.shown < 30 then fail(scenario, "Clear search kept the words") end
		got = typed("while others sleep")
		if got ~= "late" then fail(scenario, "its hint finds: " .. got) end
		box:GetScript("OnEscapePressed")(box)
		if box:HasFocus() or A.session.search ~= "" then fail(scenario, "Escape did not let the search go") end
		-- The window's own Find a setting knows every achievement's words too.
		UI.search.box:SetText("Old Acquaintance")
		UI.RunSearch()
		local hit = UI.search.found[1]
		if not (hit and hit.ref.path == "achievements.achievementSearch") then fail(scenario, "Find a setting knows nothing of Old Acquaintance") return end
		UI.ShowPage("general")
		UI.Choose(hit.ref)
		if UI.page ~= "achievements" or not UI.RowShown("achievements.achievementBoard") then fail(scenario, "the result does not open the board") end
		UI.search.box:SetText("Night Owl")
		UI.RunSearch()
		for _, f in ipairs(UI.search.found) do
			if f.ref.path == "achievements.achievementSearch" then fail(scenario, "Find a setting gives a hidden one away") end
		end
	end)
end

do
	local scenario = P .. "Sort by is the window's dropdown and the order is kept"
	with(scenario, function(ns, UI, A)
		local row = board(UI)
		if not (row and row.sortPart) then fail(scenario, "the board has no Sort by dropdown") return end
		local sort = H.findOption(ns.optionsTable, "achievementSort")
		sort.set(nil, "name")
		if A.Database().sort ~= "name" then fail(scenario, "the order was not kept") end
		local list = A.List()
		for i = 2, #list do
			local a, b = list[i - 1], list[i]
			local na = a.hidden and "~" or a.name
			local nb = b.hidden and "~" or b.name
			if na > nb then fail(scenario, "by name, " .. na .. " comes before " .. nb) break end
		end
		sort.set(nil, "points")
		list = A.List()
		local st = A.State()
		local function left(def) return A.PointsOf(def, #def.goals) - A.PointsOf(def, A.TierOf(st, def)) end
		for i = 2, #list do
			if not list[i].hidden and left(list[i - 1]) < left(list[i]) then
				fail(scenario, "by points left, " .. list[i - 1].id .. " comes before " .. list[i].id)
				break
			end
		end
		sort.set(nil, "theme")
		if sort.get() ~= "theme" then fail(scenario, "the order did not go back to Kind") end
	end)
end

do
	local scenario = P .. "Not started and In progress do not overlap"
	with(scenario, function(ns, UI, A)
		-- One day of thanks, of the three the first goal of Thank-You Notes asks for.
		MannersAPI:Fire("Thanked", "Giver")
		A.SetView("filter", "locked")
		local locked = {}
		for _, def in ipairs((A.List())) do locked[def.id] = true end
		A.SetView("filter", "progress")
		for _, def in ipairs((A.List())) do
			if locked[def.id] then fail(scenario, def.id .. " is both not started and in progress") end
		end
	end)
end

do
	local scenario = P .. "what this class cannot earn is counted under the board, and shown when asked"
	with(scenario, function(ns, UI, A)
		local cards = board(UI)
		local listed = cards.listed
		local _, others = A.List()
		if #others < 10 or not cards.othersButton:IsShown() or not (cards.others:GetText() or ""):find("^" .. #others .. " more need") then
			fail(scenario, "a rogue's board says: " .. tostring(cards.others:GetText()) .. " of " .. #others)
			return
		end
		if cards.byId.res then fail(scenario, "a rogue is shown a resurrection to earn") end
		press(cards.othersButton)
		local res = cards.byId.res
		if not (res and res:IsShown()) or cards.shown ~= listed + #others or cards.listed ~= listed then fail(scenario, "Show them shows nothing more") return end
		if res.day:GetText() ~= "Needs a resurrection." or res.star:IsShown() or res.bar:IsShown() or not res.shield.icon:IsDesaturated() then
			fail(scenario, "one out of reach says: " .. tostring(res.day:GetText()))
		end
		for _, def in ipairs(others) do
			if def.calling then fail(scenario, "another class's own is listed: " .. def.id) end
			if (cards.byId[def.id].day:GetText() or "") == "" then fail(scenario, def.id .. " does not say what it needs") end
		end
		press(cards.othersButton)
		if cards.shown ~= listed or res:IsShown() then fail(scenario, "Hide them leaves them shown") end
	end, "ROGUE")
end

do
	-- The choice is kept for every character of the account: a mage's kind may be
	-- one a rogue has nothing of.
	local scenario = P .. "a kind this character can earn nothing of has no chip, and the board shows them all instead"
	with(scenario, function(_, UI, A)
		local cards = board(UI)
		A.Database().theme = "gratitude"
		UI.Refresh()
		local shown = 0
		for _, b in ipairs(cards.chips) do
			if b:IsShown() then
				shown = shown + 1
				if (b.count:GetText() or ""):find(" of 0", 1, true) then fail(scenario, b.label:GetText() .. " reads " .. b.count:GetText()) end
			end
		end
		if chip(cards.chips, "gratitude"):IsShown() or chip(cards.chips, "generosity"):IsShown() then fail(scenario, "a rogue has a chip for buffs") end
		if shown ~= 5 then fail(scenario, shown .. " chips for all and four kinds") end
		if cards.listed < 10 or cards.none:IsShown() then fail(scenario, "the board shows " .. cards.listed .. " achievements") end
		if not chip(cards.chips, "all").on then fail(scenario, "nothing says it shows every kind") end
		if A.Database().theme ~= "gratitude" then fail(scenario, "the kind chosen is forgotten for the others") end
		-- Asked for, what he cannot earn has its chips as well.
		press(cards.othersButton)
		if not chip(cards.chips, "gratitude"):IsShown() or not chip(cards.chips, "gratitude").on or cards.shown < 5 then
			fail(scenario, "Show them leaves the kind out")
		end
		press(cards.othersButton)
	end, "ROGUE")
end

do
	local scenario = P .. "what a notification brings is drawn once there is one, and clearing can be undone once"
	with(scenario, function(ns, UI, A)
		UI.ShowPart("achievements", "achievements.notifications")
		local all = { "Hold", "Sound", "Test", "Size", "Move", "MoveBack" }
		for _, case in ipairs({ { "none", 0 }, { "chat", 3 }, { "banner", 6 } }) do
			H.findOption(ns.optionsTable, "achievementNotification").set(nil, case[1])
			ns.RefreshOptionsDisplay()
			for i, key in ipairs(all) do
				if UI.RowShown("achievements.achievement" .. key) ~= (i <= case[2]) then
					fail(scenario, ("with %s, achievement%s is %s"):format(case[1], key, i <= case[2] and "missing" or "drawn"))
				end
			end
		end
		H.findOption(ns.optionsTable, "achievementNotification").set(nil, "none")
		ns.RefreshOptionsDisplay()
		local found = false
		for _, hit in ipairs(UI.SearchEntries()) do
			found = found or hit.ref.via == "achievements.achievementSound"
				and hit.ref.path == "achievements.achievementNotification"
		end
		if not found then fail(scenario, "a search for the sound does not find the choice that brings it") end
		local reset = H.findOption(ns.optionsTable, "achievementReset")
		local undo = H.findOption(ns.optionsTable, "achievementUndo")
		local note = H.findOption(ns.optionsTable, "achievementUndoNote")
		if not undo.hidden() or not note.hidden() then fail(scenario, "Undo is offered before anything was done") end
		favours(1)
		reset.func()
		if undo.hidden() or note.hidden() then fail(scenario, "Undo is not offered after starting over") end
		if (A.State().earned.first or 0) ~= 0 then fail(scenario, "starting over kept the medal") end
		-- Somebody else with Manners says hello, and nothing is counted by it.
		MannersAPI:Fire("Share.Heard", "Somebody Polite")
		if undo.hidden() then fail(scenario, "a hello took Undo away") end
		-- Something counted afterwards: the old record is no longer ours to put back.
		MannersAPI:Fire("Favour.Received", { name = "Giver" })
		if not undo.hidden() then fail(scenario, "Undo is offered over new progress") end
	end)
end

do
	local scenario = P .. "the journal has every goal and rank, newest first, a month at a time"
	with(scenario, function(ns, UI, A)
		UI.ShowPart("achievements", "achievements.journal")
		local row = UI.RowFor("achievements.achievementJournal")
		if row.count ~= 0 or not row.none:IsShown() then fail(scenario, "an empty journal says nothing") end
		favours(10)
		Mock.advance(40 * DAY)
		MannersAPI:Fire("Thanked", "Giver")
		Mock.runTimers(0)
		local st = A.State()
		if row.count ~= #st.log or row.count < 4 then fail(scenario, row.count .. " lines for " .. #st.log .. " entries") return end
		local months, last = 0, nil
		for _, part in ipairs(row.order) do
			if part.month then
				months = months + 1
			else
				local day = part.line.day:GetText()
				if last and day > last then fail(scenario, "an older line stands above a newer one") end
				last = day
			end
		end
		if months ~= 2 then fail(scenario, "forty days apart are under " .. months .. " months") end
		if row.lines[1].name:GetText() ~= A.BY_ID.thanks.name or row.lines[1].worth:GetText() ~= "+5" then
			fail(scenario, "the newest line is " .. tostring(row.lines[1].name:GetText()) .. " " .. tostring(row.lines[1].worth:GetText()))
		end
		local goal
		for i = 1, row.count do
			if row.lines[i].name:GetText() == A.BY_ID.returns.name then goal = row.lines[i] end
		end
		if not goal or goal.goal:GetText() ~= "goal 1 of 3" or goal.worth:GetText() ~= "+10" then fail(scenario, "the first goal of three is not told") return end
		-- The metal it had that day, whatever it has since.
		st.earned.returns = 3
		ns.RefreshOptionsDisplay()
		if goal.shield.metal ~= "ShieldBronze" then fail(scenario, "a first goal of three is told in " .. tostring(goal.shield.metal)) end
		-- A rank reached has its own line, with its crest.
		st.log[#st.log + 1] = { at = time(), rank = 2 }
		ns.RefreshOptionsDisplay()
		if not row.lines[1].crest:IsShown() or row.lines[1].shield:IsShown() or row.lines[1].name:GetText() ~= A.Ladder(0)[2].name then
			fail(scenario, "a new rank reads " .. tostring(row.lines[1].name:GetText()))
		end
		-- A long one is drawn forty lines at a time.
		for i = 1, 60 do st.log[#st.log + 1] = { at = time() + i, id = "returns", tier = 1 } end
		ns.RefreshOptionsDisplay()
		if row.count ~= 40 or not row.older:IsShown() then fail(scenario, "a long journal draws " .. row.count .. " lines at once") end
		press(row.older)
		press(row.older)
		if row.count ~= #st.log or row.older:IsShown() then fail(scenario, "Show older leaves it at " .. row.count) end
	end)
end

do
	local scenario = P .. "the statistics tell all, the last seven days and the best day, by kind"
	with(scenario, function(ns, UI, A)
		UI.ShowPart("achievements", "achievements.stats")
		local row = UI.RowFor("achievements.achievementStats")
		favours(4)
		Mock.advance(10 * DAY)
		favours(3)
		Mock.advance(DAY)
		favours(1)
		local function line(metric)
			for _, block in ipairs(row.blocks) do
				for i = 1, block.count do if block.lines[i].metric == metric then return block.lines[i], block end end
			end
		end
		local returns, block = line("returns")
		if not returns or block.theme.id ~= "gratitude" then fail(scenario, "favours returned are not under Gratitude") return end
		local told = returns.all:GetText() .. " " .. returns.week:GetText() .. " " .. returns.best:GetText()
		if told ~= "8 4 4" then fail(scenario, "eight favours, four of them this week and four in a day, read " .. told) end
		-- A set of names has no day to tell it by.
		local met = line("people")
		if met.all:GetText() ~= "8" or met.week:GetText() ~= "" then fail(scenario, "different people read " .. met.all:GetText() .. " " .. met.week:GetText()) end
		-- A mage raises nobody: no line for it, until somebody was raised.
		if line("res") then fail(scenario, "a mage is told of resurrections") end
		A.State().metrics.res = 2
		ns.RefreshOptionsDisplay()
		if not line("res") then fail(scenario, "two resurrections once done are not told") end
		row:Layout(800)
		if row.cols ~= 2 then fail(scenario, "a page 800 wide keeps one column") end
		row:Layout(500)
		if row.cols ~= 1 then fail(scenario, "a narrow page has two columns") end
		if (row.note:GetText() or "") == "" then fail(scenario, "the ledger has no note") end
	end)
end

do
	local scenario = P .. "Your regulars are the five you return to on the most days, kept on this computer"
	with(scenario, function(ns, UI, A)
		UI.ShowPart("achievements", "achievements.stats")
		local row = UI.RowFor("achievements.achievementStats")
		local st = A.State()
		for i = 1, 7 do st.personDays["Regular " .. i] = { n = i, last = "2023110" .. i } end
		st.personDays["res\0Fallen"] = { n = 30, last = "20231101" }
		ns.RefreshOptionsDisplay()
		local got = {}
		for i, one in ipairs(row.regulars) do got[i] = one.name .. ": " .. row.people[i].all:GetText() end
		local want = "Regular 7: 7, Regular 6: 6, Regular 5: 5, Regular 4: 4, Regular 3: 3"
		if table.concat(got, ", ") ~= want then fail(scenario, "they are " .. table.concat(got, ", ")) end
		if row.people[1] and row.people[1].best:GetText() ~= "2023-11-07" then fail(scenario, "the last time reads " .. tostring(row.people[1].best:GetText())) end
		if not (row.regularsNote:GetText() or ""):find("never shared", 1, true) then fail(scenario, "nothing says they are kept here") end
		-- One day with somebody makes no regular.
		st.personDays = { Once = { n = 1, last = "20231101" } }
		ns.RefreshOptionsDisplay()
		if #row.regulars ~= 0 then fail(scenario, "one day makes a regular") end
	end)
end

do
	local scenario = P .. "a count paints the window only while Achievements is the page it shows"
	with(scenario, function(ns, UI)
		local real, painted = ns.RefreshOptionsDisplay, 0
		ns.RefreshOptionsDisplay = function(...) painted = painted + 1 return real(...) end
		-- Once as it is counted, and once when its goals are settled.
		favours(1)
		if painted ~= 2 then fail(scenario, "on its page a count painted it " .. painted .. " times") end
		UI.ShowPage("general")
		Mock.runTimers(0)
		painted = 0
		favours(1)
		if painted ~= 0 then fail(scenario, "a count painted Home " .. painted .. " times") end
		ns.RefreshOptionsDisplay = real
	end)
end
