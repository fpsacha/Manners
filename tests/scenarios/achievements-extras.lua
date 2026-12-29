-- What Manners: Achievements adds round its board: the notice's banner
-- (Modules/Achievements/Banner.lua), the pinned goals on screen (Strip.lua), the
-- two moved in the one move mode (Place.lua), all the characters of the account,
-- and the hints that warm. This week's three are achievements-weekly.lua's.
--
-- Every scenario name starts with "achievements-extras:" so the mutations in
-- tests/mutations/achievements-extras.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "achievements-extras: "

-- One session, the window shut; body(ns, A, db, printed, played). What it prints
-- or plays goes to those two lists and nowhere else. `setup` runs on the reset mock.
local function with(scenario, body, saved, setup)
	Mock.reset()
	if setup then setup() end
	MannersAchievementsDB = saved
	Mock.class = "PRIEST"
	local printed, played = {}, {}
	local realSound = rawget(_G, "PlaySound")
	rawset(_G, "PlaySound", function(kit) played[#played + 1] = kit end)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		-- The first frame, and what the addon says of itself in its first minute.
		Mock.runTimers(60)
		local real = ns.addon.Print
		ns.addon.Print = function(_, line) printed[#printed + 1] = line end
		body(ns, ns.Achievements, ns.Achievements.Database(), printed, played)
		ns.addon.Print = real
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
	end)
	rawset(_G, "PlaySound", realSound)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A favour returned, told as the core tells it, and the moment after it in which
-- the server may still refuse the cast.
local function favour(name)
	MannersAPI:Fire("Favour.Settled", name, { at = GetTime(), class = "MAGE" }, { reason = "owed", buffKey = "fortitude" })
	Mock.runTimers(3)
end

-- A fight starts and ends as the client says it: the event first, then the lockdown.
local function fight(on)
	if on then Mock.frameEvent("PLAYER_REGEN_DISABLED") end
	Mock.inCombat = on
	if not on then Mock.frameEvent("PLAYER_REGEN_ENABLED") end
end

-- What the banner says now, or nil while it is away, and the banner.
local function banner(A)
	local b = A.BannerPlace.frame()
	return b:IsShown() and b.title:GetText() or nil, b
end
-- Its clock run on, so many tenths of a second; PAST is past the whole of it.
local PAST = 45
local function tenths(b, n)
	for _ = 1, n do
		local step = b:GetScript("OnUpdate")
		if not step then return end
		step(b, 0.1)
	end
end
-- Everything it has to say, one after another.
local function told(A)
	local seen = {}
	for _ = 1, 12 do
		local says, b = banner(A)
		if not says then break end
		seen[#seen + 1] = says
		tenths(b, PAST)
	end
	return seen
end
local function announce(A, ...)
	for _, id in ipairs({ ... }) do A.Announce(A.BY_ID[id], 1) end
	Mock.runTimers(0)
end

-- The client's list of addons, with every folder on and a switch that works.
local function addons(run)
	local real, off = rawget(_G, "C_AddOns"), {}
	rawset(_G, "C_AddOns", setmetatable({
		GetAddOnEnableState = function(folder) return off[folder] and 0 or 2 end,
		DisableAddOn = function(folder) off[folder] = true end,
		EnableAddOn = function(folder) off[folder] = nil end,
	}, { __index = real }))
	run()
	rawset(_G, "C_AddOns", real)
end

local function press(b, button)
	b:GetScript("OnClick")(b, button or "LeftButton", false)
end

---------------------------------------------------------------------------
-- the notice
---------------------------------------------------------------------------

do
	local scenario = P .. "nothing is told by default, and a banner chosen comes, stands and goes"
	with(scenario, function(ns, A, _, printed, played)
		favour("Kind Soul")
		if banner(A) or #printed > 0 or #played > 0 then fail(scenario, "with None chosen something was told") end
		H.findOption(ns.optionsTable, "achievementNotification").set(nil, "banner")
		A.Announce(A.BY_ID.returns, 2)
		Mock.runTimers(0)
		local says, b = banner(A)
		if says ~= A.BY_ID.returns.name then fail(scenario, "the banner says " .. tostring(says)) return end
		if b.detail:GetText() ~= "Goal 2 of 3  \194\183  +20 points" then fail(scenario, "under it: " .. tostring(b.detail:GetText())) end
		if not (b.icon:IsShown() and not b.crest:IsShown()) then fail(scenario, "its shield holds no icon") end
		if #played > 0 then fail(scenario, "a sound played with None picked") end
		if b.art:GetAlpha() > 0.01 then fail(scenario, "it is there at once") end
		tenths(b, 4)
		if b.art:GetAlpha() < 0.99 then fail(scenario, "half a second in it is at " .. b.art:GetAlpha()) end
		if not b.glint:IsShown() then fail(scenario, "no light crosses its shield") end
		tenths(b, 4)
		if b.glint:IsShown() or b.glow:IsShown() then fail(scenario, "its light stays on") end
		tenths(b, 31)
		if b.art:GetAlpha() > 0.9 then fail(scenario, "past its time it does not fade") end
		-- The mouse over it brings it back and keeps it there.
		b:GetScript("OnEnter")(b)
		tenths(b, 60)
		if not b:IsShown() or b.art:GetAlpha() < 0.99 then fail(scenario, "it goes from under the mouse") end
		b:GetScript("OnLeave")(b)
		tenths(b, 20)
		if b:IsShown() or b:GetScript("OnUpdate") then fail(scenario, "it stays up, or its clock runs on") end
		-- A single goal says no "goal 1 of 1".
		announce(A, "first")
		if b.detail:GetText() ~= "+10 points" then fail(scenario, "a single goal reads " .. tostring(b.detail:GetText())) end
	end)
end

do
	local scenario = P .. "one banner at a time, in order, and past the third the rest are one line"
	with(scenario, function(_, A, db)
		db.notification = "banner"
		announce(A, "returns")
		announce(A, "thanks", "raid", "asked", "echo", "res")
		local seen = table.concat(told(A), "; ")
		local want = table.concat({ A.BY_ID.returns.name, A.BY_ID.thanks.name, A.BY_ID.raid.name, "and 3 more" }, "; ")
		if seen ~= want then fail(scenario, "six goals were told as: " .. seen) end
		-- Four are told one by one: a line for the last alone would hide it for nothing.
		announce(A, "returns", "thanks", "raid", "asked")
		local four = told(A)
		if #four ~= 4 or four[4] ~= A.BY_ID.asked.name then fail(scenario, "four goals were told as: " .. table.concat(four, "; ")) end
	end)
	with(scenario .. " (chat)", function(_, A, db, printed, played)
		db.notification, db.banner.sound = "chat", 878
		announce(A, "returns", "thanks", "raid", "asked", "echo")
		if #printed ~= 4 or not printed[4]:find("and 2 more", 1, true) then
			fail(scenario, "in chat five goals are " .. #printed .. " lines, the last: " .. tostring(printed[#printed]))
		end
		if printed[1] ~= "Returning the Favour, goal 1 of 3 reached: Return buffs to people who buffed you." then
			fail(scenario, "a line in chat reads: " .. tostring(printed[1]))
		end
		if #played ~= 1 or played[1] ~= 878 then fail(scenario, "the sound picked played " .. #played .. " times") end
	end)
end

do
	local scenario = P .. "a fight holds the notice back until it ends, unless told not to"
	with(scenario, function(ns, A, db, printed)
		db.notification = "banner"
		fight(true)
		announce(A, "returns")
		if banner(A) then fail(scenario, "a banner came up in a fight") end
		fight(false)
		local says, b = banner(A)
		if says ~= A.BY_ID.returns.name then fail(scenario, "after the fight the banner says " .. tostring(says)) end
		-- One on screen as a fight starts goes, and comes back after it.
		tenths(b, 5)
		fight(true)
		if b:IsShown() then fail(scenario, "the banner stays up as a fight starts") end
		fight(false)
		if banner(A) ~= A.BY_ID.returns.name then fail(scenario, "it does not come back after the fight") end
		tenths(b, PAST)
		if b:IsShown() then fail(scenario, "it stays") end
		-- Chat waits as well; with Wait until a fight ends off, nothing does.
		db.notification = "chat"
		fight(true)
		announce(A, "returns")
		if #printed > 0 then fail(scenario, "a line was written in a fight") end
		H.findOption(ns.optionsTable, "achievementHold").set(nil, false)
		announce(A, "thanks")
		if #printed ~= 2 then fail(scenario, "with the wait off, " .. #printed .. " lines were written in the fight") end
		fight(false)
	end)
end

do
	local scenario = P .. "Show an example is three with a new rank among them, a click opens the card, a right-click the next"
	with(scenario, function(ns, A, db)
		local test = H.findOption(ns.optionsTable, "achievementTest")
		if not test.hidden() then fail(scenario, "Show an example is offered with None chosen") end
		db.notification = "banner"
		fight(true)
		test.func()
		local says, b = banner(A)
		if says ~= A.BY_ID.returns.name then fail(scenario, "asked for in a fight, the example says " .. tostring(says)) return end
		b:GetScript("OnMouseUp")(b, "RightButton")
		says = banner(A)
		if says ~= A.Ladder(0)[2].name or not b.crest:IsShown() or b.icon:IsShown() then
			fail(scenario, "the second is no new rank: " .. tostring(says))
		end
		if b.detail:GetText() ~= "New rank  \194\183  Rank 2 of 12" then fail(scenario, "a new rank reads " .. tostring(b.detail:GetText())) end
		fight(false)
		b:GetScript("OnMouseUp")(b, "RightButton")
		if banner(A) ~= A.BY_ID.thanks.name then fail(scenario, "the third is " .. tostring((banner(A)))) end
		b:GetScript("OnMouseUp")(b, "LeftButton")
		if b:IsShown() then fail(scenario, "clicked, the banner stays") end
		local UI = ns.WindowUI
		if not (UI.Shown() and UI.page == "achievements" and UI.RowShown("achievements.achievementBoard")) then
			fail(scenario, "a click does not open the page") return
		end
		local card = UI.RowFor("achievements.achievementBoard").byId.thanks
		if not (card and card.shineLeft) then fail(scenario, "the page is not at the card clicked") end
		if A.TierOf(A.State(), A.BY_ID.returns) ~= 0 then fail(scenario, "the example earned something") end
	end)
end

do
	local scenario = P .. "a rank reached is told after the goal that reached it, and a size or a sound is a choice"
	with(scenario, function(ns, A, db, printed, played)
		db.notification = "chat"
		local real = A.Ladder
		A.Ladder = function(max)
			local steps = real(max)
			steps[2].at = 5
			return steps
		end
		favour("Kind Soul")
		A.Ladder = real
		local last = printed[#printed] or ""
		if last ~= "New rank: " .. real(0)[2].name then fail(scenario, "the last line is: " .. last) end
		if not (printed[1] or ""):find("Much Obliged earned", 1, true) then fail(scenario, "the first line is: " .. tostring(printed[1])) end
		local sound = H.findOption(ns.optionsTable, "achievementSound")
		sound.set(nil, 3081)
		if db.banner.sound ~= 3081 or played[#played] ~= 3081 then fail(scenario, "a sound picked is not kept, or not played") end
		sound.set(nil, 12345)
		if db.banner.sound ~= 0 then fail(scenario, "an unknown sound is kept") end
		local size = H.findOption(ns.optionsTable, "achievementSize")
		if not size.hidden() then fail(scenario, "Banner size is offered with a line in chat chosen") end
		db.notification = "banner"
		announce(A, "returns")
		local _, b = banner(A)
		local w = b:GetWidth()
		size.set(nil, "large")
		if b:GetWidth() <= w or math.abs(b:GetHeight() * 4 - b:GetWidth()) > 0.01 then
			fail(scenario, "large is " .. b:GetWidth() .. " by " .. b:GetHeight() .. ", small " .. w)
		end
	end)
end

do
	local scenario = P .. "switched off, the module leaves nothing waiting and nothing on screen"
	addons(function() with(scenario, function(_, A, db)
		db.notification = "banner"
		announce(A, "returns", "thanks")
		A.TogglePin(A.BY_ID.returns)
		A.ShowStrip(true)
		local _, b = banner(A)
		local strip = A.StripPlace.frame()
		if not (b:IsShown() and strip:IsShown()) then fail(scenario, "SKIPPED -- nothing is up") return end
		MannersAPI:SetModuleEnabled("achievements", false)
		if b:IsShown() or strip:IsShown() then fail(scenario, "switched off, it leaves a frame on screen") end
		tenths(b, PAST)
		Mock.runTimers(0)
		if b:IsShown() then fail(scenario, "the next banner comes up all the same") end
		MannersAPI:SetModuleEnabled("achievements", true)
		if not strip:IsShown() then fail(scenario, "switched back on, the pinned goals stay away") end
		if b:IsShown() then fail(scenario, "switched back on, it tells what is past") end
	end) end)
end

---------------------------------------------------------------------------
-- the pinned goals on screen
---------------------------------------------------------------------------

-- The lines on screen, as they read.
local function lines(strip)
	local out = {}
	for _, b in ipairs(strip.lines) do
		if b:IsShown() then out[#out + 1] = b.name:GetText() .. " " .. b.count:GetText() end
	end
	return table.concat(out, "; ")
end

do
	local scenario = P .. "the pinned goals are off by default, and the spyglass on a card pins it and shows them"
	with(scenario, function(ns, A, db)
		A.TogglePin(A.BY_ID.returns)
		Mock.runTimers(0)
		if db.strip.shown or A.StripPlace.frame():IsShown() then fail(scenario, "a pin alone puts something on screen") end
		ns.OpenOptions("achievements", true)
		local card = ns.WindowUI.RowFor("achievements.achievementBoard").byId.thanks
		if card.track.tracked then fail(scenario, "the spyglass is lit with nothing on screen") end
		press(card.track)
		Mock.runTimers(0)
		local strip = A.StripPlace.frame()
		if not (db.strip.shown and strip:IsShown() and A.IsPinned(A.State(), A.BY_ID.thanks)) then
			fail(scenario, "the spyglass does not pin and show") return
		end
		if not card.track.tracked then fail(scenario, "the spyglass stays dark") end
		if lines(strip) ~= "Returning the Favour 0 / 10; The Polite Reply 0 / 1" then fail(scenario, "on screen: " .. lines(strip)) end
		-- It goes up as it is counted, with the window shut.
		ns.CloseOptions()
		for i = 1, 4 do favour("Friend " .. i) end
		if lines(strip) ~= "Returning the Favour 4 / 10; The Polite Reply 0 / 1" then fail(scenario, "after four favours: " .. lines(strip)) end
		if math.abs(strip.lines[1].bar.share - 0.4) > 0.001 then fail(scenario, "its bar is at " .. strip.lines[1].bar.share) end
		local tall = strip:GetHeight()
		-- A right-click takes the pin off; a click opens the card.
		press(strip.lines[2], "RightButton")
		Mock.runTimers(0)
		if A.IsPinned(A.State(), A.BY_ID.thanks) or lines(strip) ~= "Returning the Favour 4 / 10" then
			fail(scenario, "a right-click leaves: " .. lines(strip))
		end
		if strip:GetHeight() >= tall then fail(scenario, "one line is as tall as two") end
		press(strip.lines[1])
		local board = ns.WindowUI.RowFor("achievements.achievementBoard")
		if not (ns.WindowUI.Shown() and board.byId.returns.shineLeft) then fail(scenario, "a click does not open its card") end
		-- The spyglass again takes it off, and with nothing pinned nothing stays.
		press(board.byId.returns.track)
		Mock.runTimers(0)
		if strip:IsShown() or A.IsPinned(A.State(), A.BY_ID.returns) then fail(scenario, "the spyglass does not take it off") end
	end)
end

do
	local scenario = P .. "the pinned goals are gone in a fight, and listen for one only while they are there"
	with(scenario, function(ns, A)
		local heard = 0
		local real = CreateFrame
		rawset(_G, "CreateFrame", function(...)
			local f = real(...)
			local on, off = f.RegisterEvent, f.UnregisterEvent
			f.RegisterEvent = function(self, event)
				if event == "PLAYER_REGEN_DISABLED" then heard = heard + 1 end
				return on(self, event)
			end
			f.UnregisterEvent = function(self, event)
				if event == "PLAYER_REGEN_DISABLED" then heard = heard - 1 end
				return off(self, event)
			end
			return f
		end)
		A.ShowStrip(true)
		if heard ~= 0 then fail(scenario, "nothing pinned, and it listens for fights") end
		A.TogglePin(A.BY_ID.returns)
		Mock.runTimers(0)
		rawset(_G, "CreateFrame", real)
		local strip = A.StripPlace.frame()
		if not strip:IsShown() or heard ~= 1 then fail(scenario, "SKIPPED -- the line is not there") return end
		fight(true)
		if strip:IsShown() then fail(scenario, "it stays on screen in a fight") end
		favour("Friend")
		if strip:IsShown() then fail(scenario, "a count brings it back in a fight") end
		fight(false)
		if lines(strip) ~= "Returning the Favour 1 / 10" or not strip:IsShown() then fail(scenario, "it is not back after the fight") end
		H.findOption(ns.optionsTable, "achievementStrip").set(nil, false)
		if strip:IsShown() or heard ~= 0 then fail(scenario, "switched off it stays, or goes on listening") end
	end)
end

do
	local scenario = P .. "the banner and the pinned goals are moved in the one move mode, undone and put back"
	with(scenario, function(ns, A, db)
		local PM, Mover = ns.PromptMove, ns.Mover
		local function chips()
			local out = {}
			for _, e in ipairs(PM.Frames()) do out[e.name] = e.on end
			return out
		end
		-- With neither in use a move lists them greyed, saying what to turn on.
		PM.Begin()
		if chips()["Achievement banner"] ~= false or chips()["Pinned goals"] ~= false or A.BannerPlace.Moving() then
			fail(scenario, "a move puts up what is not in use, or does not name it")
		end
		PM.Finish()
		db.notification = "banner"
		A.ShowStrip(true)
		H.findOption(ns.optionsTable, "achievementMove").func()
		if not (PM.Active() and chips()["Achievement banner"] and chips()["Pinned goals"]) then fail(scenario, "Move does not put both up") return end
		local b, strip = A.BannerPlace.frame(), A.StripPlace.frame()
		if not (b:IsShown() and b.art:GetAlpha() == 1 and strip:IsShown() and strip.lines[1]:IsShown()) then
			fail(scenario, "there is nothing to see while it is moved")
		end
		-- What is reached meanwhile waits.
		announce(A, "thanks")
		if b.title:GetText() ~= A.BY_ID.returns.name then fail(scenario, "a goal takes the example's place while it is moved") end
		-- A nudge, as the arrow keys make it, from where it is.
		local w, h = UIParent.GetWidth, UIParent.GetHeight
		UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
		b.GetCenter = function() return 800 + (db.banner.x or 0), 450 + (db.banner.y or 300) end
		local handle = A.BannerPlace.Handle()
		handle:GetScript("OnMouseDown")(handle, "LeftButton")
		Mover.KeyDown(Mover.Keys(), "RIGHT")
		if db.banner.point ~= "CENTER" or db.banner.x ~= 1 or db.banner.y ~= 300 then
			fail(scenario, ("a nudge keeps %s %s %s"):format(tostring(db.banner.point), tostring(db.banner.x), tostring(db.banner.y)))
		end
		local at = b.points[#b.points]
		if at[1] ~= "CENTER" or at[4] ~= 1 then fail(scenario, "the banner is not put where it is kept") end
		Mover.Undo()
		at = b.points[#b.points]
		if db.banner.point ~= nil or at[1] ~= "TOP" then fail(scenario, "Undo leaves it moved") end
		Mover.Redo()
		PM.Finish()
		Mock.runTimers(0)
		UIParent.GetWidth, UIParent.GetHeight = w, h
		if handle:IsShown() or A.BannerPlace.Moving() then fail(scenario, "Done leaves its handle up") end
		if b.title:GetText() ~= A.BY_ID.thanks.name or not b:IsShown() then fail(scenario, "what waited is not told once the move is done") end
		if strip:IsShown() then fail(scenario, "the move done, the pinned goals stay with nothing pinned") end
		H.findOption(ns.optionsTable, "achievementMoveBack").func()
		at = b.points[#b.points]
		if db.banner.point ~= nil or at[1] ~= "TOP" or at[5] ~= -80 then fail(scenario, "Reset position leaves it at " .. tostring(at[1])) end
		-- A fight ends the move before its lockdown: what waited goes on waiting.
		PM.Begin()
		announce(A, "thanks")
		PM.FightStarted()
		if b:IsShown() then fail(scenario, "the fight that ended the move starts with a banner") end
		fight(true)
		Mock.runTimers(0)
		if b:IsShown() then fail(scenario, "a banner comes up in the fight that ended the move") end
		fight(false)
		PM.FightEnded()
		if banner(A) ~= A.BY_ID.thanks.name then fail(scenario, "what waited through the move and the fight is lost") end
	end)
end

do
	-- The natural order of clicks: the examples asked for, then Move.
	local scenario = P .. "a banner on screen as a move starts stands still for it"
	with(scenario, function(ns, A, db)
		db.notification = "banner"
		H.findOption(ns.optionsTable, "achievementTest").func()
		local _, b = banner(A)
		tenths(b, 6)
		if not b:GetScript("OnUpdate") then fail(scenario, "SKIPPED -- no example is up") return end
		H.findOption(ns.optionsTable, "achievementMove").func()
		if not A.BannerPlace.Moving() then fail(scenario, "SKIPPED -- nothing is moved") return end
		tenths(b, 60)
		if b:GetScript("OnUpdate") then fail(scenario, "its clock runs on while it is moved") end
		if b.art:GetAlpha() ~= 1 or not b:IsShown() then fail(scenario, "it fades away in the move, to " .. tostring(b.art:GetAlpha())) end
		ns.PromptMove.Finish()
	end)
end

do
	-- On a screen modelled whole (tests/frametree.lua), as the bar is painted.
	local scenario = P .. "the move's bar names the banner and the pinned goals, and does not lie over them"
	local FT = dofile(dir .. "/tests/frametree.lua")
	-- Every frame answers for its edges as the tree has them.
	local function modelled()
		FT.install()
		local make = CreateFrame
		rawset(_G, "CreateFrame", function(...)
			local f = make(...)
			local function edge(axis, high)
				return function(self)
					local lo, hi = FT.span(self, axis)
					return lo and (high and hi or lo) / FT.scaleOf(self) or nil
				end
			end
			f.GetLeft, f.GetRight = edge("x", false), edge("x", true)
			f.GetBottom, f.GetTop = edge("y", false), edge("y", true)
			return f
		end)
	end
	with(scenario, function(ns, A, db)
		local bar, PM, Mover = nil, ns.PromptMove, ns.Mover
		-- What its chips say, as painted: the name, then the reason of one that is off.
		local function chip(name)
			for _, p in ipairs(bar.pills) do
				if p:IsShown() and p.label:GetText() == name then return p._off == true, p.why:GetText() or "", p end
			end
		end
		local function under(f)
			return f:GetLeft() < bar:GetRight() and f:GetRight() > bar:GetLeft() and f:GetBottom() < bar:GetTop() and f:GetTop() > bar:GetBottom()
		end
		PM.Begin()
		bar = Mover.Bar(true)
		-- What is off waits behind one chip that counts it.
		if chip("Achievement banner") ~= nil then fail(scenario, "what is off is listed before anybody asked") end
		for _, p in ipairs(bar.pills) do
			if p:IsShown() and (p.label:GetText() or ""):find("not turned on", 1, true) then p:GetScript("OnClick")(p, "LeftButton") break end
		end
		local off, why = chip("Achievement banner")
		if off ~= true or why ~= "Choose Banner first." then fail(scenario, "with None chosen the banner's chip says: " .. tostring(why)) end
		off, why = chip("Pinned goals")
		if off ~= true or why ~= "Turn on Show pinned goals on screen, in Achievements." then fail(scenario, "with them off the pinned goals' chip says: " .. tostring(why)) end
		if math.abs(bar:GetTop() - (UIParent:GetHeight() - 14)) > 0.5 then fail(scenario, "with nothing under it the bar is not at the top") end
		PM.Finish()
		db.notification = "banner"
		A.ShowStrip(true)
		A.BeginMove()
		local b = A.BannerPlace.frame()
		if not (A.BannerPlace.Moving() and b:GetTop() and b:GetTop() > UIParent:GetHeight() - 200) then
			fail(scenario, "SKIPPED -- the banner is not at the top: " .. tostring(b:GetTop())) return
		end
		local pill
		off, why, pill = chip("Achievement banner")
		if off ~= false or why ~= "" then fail(scenario, "the banner up, its chip is off: " .. tostring(why)) return end
		if chip("Pinned goals") ~= false then fail(scenario, "the pinned goals up, their chip is off") end
		-- The host's own buttons stand at the end of the first row of chips.
		ns.PromptMove.host.extras[#ns.PromptMove.host.extras + 1] = { key = "test", text = "Put every one of them back", func = function() end }
		Mover.PaintBar()
		local extra = bar.extras.test
		for _, p in ipairs(bar.pills) do
			if p:IsShown() and p:GetRight() > extra:GetLeft() and p:GetTop() > extra:GetBottom() + 1 then
				fail(scenario, p.label:GetText() .. " lies under the buttons of the row")
			end
		end
		ns.PromptMove.host.extras[#ns.PromptMove.host.extras] = nil
		if under(b) or under(A.BannerPlace.Handle()) then fail(scenario, "the bar lies over the banner") end
		if bar.toast:GetBottom() < bar:GetTop() then fail(scenario, "what is said last lies over the bar") end
		press(pill)
		if Mover.Selected() ~= A.BannerPlace.Handle() then fail(scenario, "its chip does not pick it") end
		PM.Finish()
		-- Moved out of the way, the bar is back at the top.
		db.banner.point, db.banner.relPoint, db.banner.x, db.banner.y = "CENTER", "CENTER", 0, 0
		A.BeginMove()
		if math.abs(bar:GetTop() - (UIParent:GetHeight() - 14)) > 0.5 then fail(scenario, "the bar stays at the foot for good") end
		PM.Finish()
	end, nil, modelled)
	FT.uninstall()
end

---------------------------------------------------------------------------
-- all my characters
---------------------------------------------------------------------------

do
	local scenario = P .. "All characters tells of every record, adds the people up once, and writes to none"
	local saved = { characters = {
		-- One of this version, and one nobody has logged into since version 2.
		["G1:PRIEST"] = { version = 3, class = "PRIEST", who = "Tamsin-Realm", points = 500, bestRank = 6, lastDay = "20231010",
			metrics = {}, earned = { returns = 3, daily = 1, late = 1 }, people = { Ann = true, Bob = true } },
		["G2:WARRIOR"] = { version = 2, class = "WARRIOR", who = "Orrin-Realm", metrics = {},
			earned = { returns = 2, thanks = 1 }, people = { Bob = true, Cid = true } },
	} }
	with(scenario, function(ns, A)
		local warrior, fields = saved.characters["G2:WARRIOR"], {}
		for key in pairs(warrior) do fields[key] = true end
		favour("Ann")
		ns.OpenOptions("achievements", true)
		local UI = ns.WindowUI
		local stand, board = UI.RowFor("achievements.achievementStanding"), UI.RowFor("achievements.achievementBoard")
		if not stand.switches[2]:IsShown() then fail(scenario, "three characters and no switch") return end
		if stand.account or not stand.rank:IsShown() then fail(scenario, "the page does not open on this character") end
		press(stand.switches[2])
		if stand.characterCount ~= 3 or stand.rank:IsShown() or stand.next[1]:IsShown() then
			fail(scenario, "All characters lists " .. stand.characterCount) return
		end
		local function reads(i)
			local b = stand.characters[i]
			return table.concat({ b.name:GetText(), b.rank:GetText(), b.worth:GetText(), b.last:GetText() }, ", ")
		end
		local ladder = A.Ladder(0)
		if reads(2) ~= "Tamsin-Realm, " .. ladder[6].name .. ", 500 points, Last on 2023-10-10" then fail(scenario, "the priest reads " .. reads(2)) end
		-- Version 2's goals at what they are worth now, its rank as it was then.
		if reads(3) ~= "Orrin-Realm, " .. ladder[1].name .. ", 35 points, " then fail(scenario, "the warrior reads " .. reads(3)) end
		local facts = stand.facts:GetText() or ""
		if not facts:find("3 different people helped", 1, true) then fail(scenario, "Ann, Bob and Cid are told as: " .. facts) end
		-- The cards say who got further, a hidden one without its name.
		if board.byId.returns.day:GetText() ~= "Goal 3 by Tamsin-Realm" then
			fail(scenario, "Returning the Favour says " .. tostring(board.byId.returns.day:GetText()))
		end
		if board.byId.late.day:GetText() ~= "Earned by Tamsin-Realm" or not board.byId.late.secret then
			fail(scenario, "Night Owl says " .. tostring(board.byId.late.day:GetText()))
		end
		if (board.byId.first.day:GetText() or ""):find("by ", 1, true) then fail(scenario, "what this one earned is told as another's") end
		for key in pairs(warrior) do
			if not fields[key] then fail(scenario, "reading wrote " .. key .. " to another character") end
		end
		if warrior.version ~= 2 then fail(scenario, "reading brought another character's record up to date") end
		-- The journal tells of this character alone: so does what stands over it.
		local tabs = UI.SubsShown("achievements")
		UI.ShowSub("achievements", tabs[2].key)
		if stand.switches[2]:IsShown() or stand.characters[1]:IsShown() or not stand.rank:IsShown() then
			fail(scenario, "over the journal stand all the characters")
		end
		UI.ShowSub("achievements", tabs[1].key)
		if not stand.account then fail(scenario, "the board forgot All characters") end
		-- Left and come back to, the page is this character's again.
		UI.ShowPage("general")
		Mock.runTimers(0)
		UI.ShowPage("achievements")
		if stand.account or not stand.rank:IsShown() then fail(scenario, "the page opens on all characters") end
		if (board.byId.returns.day:GetText() or ""):find("Tamsin", 1, true) then fail(scenario, "the cards still name another character") end
	end, saved)
	with(scenario .. " (alone)", function(ns)
		ns.OpenOptions("achievements", true)
		local stand = ns.WindowUI.RowFor("achievements.achievementStanding")
		if stand.switches[1]:IsShown() then fail(scenario, "one character alone has a switch to nothing") end
	end)
end

---------------------------------------------------------------------------
-- the hints that warm
---------------------------------------------------------------------------

do
	local scenario = P .. "a hidden one's hint clears after fourteen days played, its cloth warms, and a secret stays one"
	with(scenario, function(ns, A)
		local st = A.State()
		st.metrics.activeDays = 3
		ns.OpenOptions("achievements", true)
		local board = ns.WindowUI.RowFor("achievements.achievementBoard")
		local kind, owl = A.BY_ID.threedays, A.BY_ID.late
		-- What its card says: the hint, how warm its cloth is, and the line at its foot.
		local function says(id)
			local card = board.byId[id]
			return card.desc:GetText(), card.shield.warmth, card.day:GetText()
		end
		local hint, warm, foot = says("threedays")
		if st.hintSeen.threedays ~= 3 or hint ~= kind.hint then fail(scenario, "the first hint is not shown and noted") return end
		if warm ~= 0 or foot ~= "" then fail(scenario, "an untouched one is not cold") end
		st.metrics.activeDays, st.metrics.strangerDays = 16, 1
		ns.RefreshOptionsDisplay()
		hint, warm, foot = says("threedays")
		if hint ~= kind.hint then fail(scenario, "thirteen days later the hint is clearer") end
		if warm ~= 1 or foot ~= "Getting warm" then fail(scenario, "one day of three is told as " .. tostring(foot)) end
		st.metrics.activeDays, st.metrics.strangerDays = 17, 2
		ns.RefreshOptionsDisplay()
		hint, warm, foot = says("threedays")
		if hint ~= kind.clearer or (says("late")) ~= owl.clearer then fail(scenario, "fourteen days later the hint is the same") end
		if warm ~= 2 or foot ~= "Nearly there" then fail(scenario, "two days of three are told as " .. tostring(foot)) end
		-- A single moment gives nothing away.
		if board.byId.late.shield.warmth ~= 0 then fail(scenario, "a single moment warms") end
		A.SetView("search", kind.clearer)
		if #(A.List()) ~= 1 then fail(scenario, "the hint on the card is not found by its words") end
		A.SetView("search", "")
		H.findOption(ns.optionsTable, "achievementSecret").set(nil, true)
		Mock.runTimers(0)
		hint, warm, foot = says("threedays")
		if hint ~= kind.hint or warm ~= 0 or foot ~= "" then fail(scenario, "kept secret, it still warms or clears") end
		-- Found, with the day.
		st.earned.late, st.when.late, st.whenTier.late = 1, time(), { time() }
		ns.RefreshOptionsDisplay()
		hint, warm, foot = says("late")
		if not (foot or ""):find("^Found on ") or warm then fail(scenario, "found, it says " .. tostring(foot)) end
		-- Every hidden one has both hints, and the clearer one is not the whole rule.
		for _, def in ipairs(A.DEFS) do
			if def.hidden and not (def.clearer and def.clearer ~= def.hint and def.clearer ~= def.desc) then
				fail(scenario, def.id .. " has no clearer hint")
			end
		end
	end)
end
