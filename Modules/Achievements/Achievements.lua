-- Manners: Achievements -- quiet rewards for good manners, shown in full on the
-- module's own options page (no separate window, no ledger tab).
--
-- What there is to earn is in Defs.lua, what is counted and kept in Rules.lua.
-- Here: what is listed and in which order, the pins and what comes next, the
-- hints of the hidden ones, and the options page's model. What it draws is
-- Art.lua (the painted pieces), Standing.lua (where you stand, over every
-- tab), Board.lua (the cards) and Records.lua (the journal, the statistics);
-- on screen, Banner.lua (the notice of a goal reached) and Strip.lua (the
-- pinned goals).

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = assert(ns.Achievements, "Defs.lua comes first")
local DEFS, THEME, SETTINGS = A.DEFS, A.THEME, A.SETTINGS
local Active, Database, State, Value, Bump = A.Active, A.Database, A.State, A.Value, A.Bump
local TierOf, CharacterKey = A.TierOf, A.CharacterKey

api:RegisterModuleLifecycle("achievements", function()
	if A.SilenceBanner then A.SilenceBanner() end
	if A.PutAwayStrip then A.PutAwayStrip() end
end, function()
	if A.PaintStrip then A.PaintStrip() end
end)

-- "goal 2 of 3" for an achievement of several goals; nil for one of a single goal.
local function GoalOf(def, tier)
	if tier < 1 or #def.goals < 2 then return nil end
	return L["goal %d of %d"]:format(math.min(tier, #def.goals), #def.goals)
end

-- Clear this character's achievements keeps the old record until something is counted
-- again, so Undo can put it back. A count left at nothing is none, nor is the
-- sum of the goals reached, which is written down at every look (Rules.lua).
local resetUndo
local function CanUndo()
	local fresh = resetUndo and resetUndo.fresh
	if not fresh or Database().characters[CharacterKey()] ~= fresh or next(fresh.earned) ~= nil then return false end
	for metric, value in pairs(fresh.metrics) do
		if metric ~= "medals" and value ~= 0 then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- reading it: the sorted list and the counts
---------------------------------------------------------------------------

-- How far toward the next goal, 0 to 1 (1 when every goal is met): the share its
-- count says, 24 of 30, so a bar is as full as the words under it.
local function Closeness(st, def)
	local goal = def.goals[TierOf(st, def) + 1]
	if not goal then return 1 end
	return math.max(0, math.min(1, Value(st, def) / math.max(1, goal)))
end

-- A hidden one not earned yet, which keeps its name, its count and its place.
local function Secret(st, def)
	return def.hidden == true and TierOf(st, def) == 0
end

-- A hidden one's hint: a vague one, and after a fortnight of days of good manners
-- since its card was first drawn (SawHint) a clearer one. Keep hidden moments
-- secret leaves it at the first.
local CLEARER_DAYS = 14
local function HintOf(st, def)
	local since = tonumber(st.hintSeen[def.id])
	if not def.clearer or not since or Database().keepSecret then return def.hint end
	return (st.metrics.activeDays or 0) - since >= CLEARER_DAYS and def.clearer or def.hint
end

local function SawHint(st, def)
	if not st.hintSeen[def.id] then st.hintSeen[def.id] = st.metrics.activeDays or 0 end
end

-- How warm a hidden one is: 0, 1 (warm) or 2 (nearly there), by the count its
-- rule stands on. One that is a single moment stays at 0.
local function Warmth(st, def)
	local near = def.near
	if not near or Database().keepSecret then return 0 end
	local n = st.metrics[near[1]] or 0
	return n >= near[3] and 2 or n >= near[2] and 1 or 0
end

-- What the page shows for now, forgotten with the session: the words searched
-- for, whether the ones this character cannot earn are shown as well, and
-- whether it tells of every character (put back when the page is left).
local session = { search = "", others = false, account = false }

-- Everything a search may find an achievement by: what its card says. A hidden
-- one answers to its hint, never to the name it keeps.
local function SearchText(st, def)
	local kind = THEME[def.theme].name
	if Secret(st, def) then return L["A hidden moment"] .. "\n" .. HintOf(st, def) .. "\n" .. kind end
	return def.name .. "\n" .. def.desc .. "\n" .. kind
end

local function Found(st, def)
	if session.search == "" then return true end
	local Plain = ns.WindowSearch.Normalise
	return Plain(SearchText(st, def)):find(Plain(session.search), 1, true) ~= nil
end

---------------------------------------------------------------------------
-- the pins and what comes next
---------------------------------------------------------------------------

local PINS = 3

-- Whether a goal of it can still be worked toward, and says so.
local function Open(st, def)
	return A.Listed(st, def) and not Secret(st, def) and TierOf(st, def) < #def.goals
end

-- The pinned ones still to do, the oldest pin first, the newest three at most: one
-- whose module comes back never makes a fourth. One that is complete has done with
-- its pin.
local function Pinned(st)
	local out = {}
	for _, id in ipairs(st.pinned) do
		local def = A.BY_ID[id]
		if def and Open(st, def) then out[#out + 1] = def end
	end
	while #out > PINS do table.remove(out, 1) end
	return out
end

local function IsPinned(st, def)
	for _, pinned in ipairs(Pinned(st)) do
		if pinned == def then return true end
	end
	return false
end

-- Pins one, or takes its pin off. A fourth takes the place of the oldest. A pin out
-- of reach for now, its module off, is on no page to be let go from: it is kept.
local function TogglePin(def)
	local st, keep = State(), {}
	local pins = Pinned(st)
	local pin = not IsPinned(st, def) and Open(st, def)
	local oldest = pin and #pins >= PINS and pins[1] or nil
	for _, id in ipairs(st.pinned) do
		local one = A.BY_ID[id]
		if one and one ~= def and one ~= oldest and TierOf(st, one) < #one.goals
			and (IsPinned(st, one) or not Open(st, one)) then
			keep[#keep + 1] = id
		end
	end
	if pin then keep[#keep + 1] = def.id end
	st.pinned = keep
	Bump()
end

-- What to work toward: the pinned ones, then the closest to their next goal,
-- and of those just as close the one with the fewest left to do.
local function NextUp(st, most)
	local out = Pinned(st)
	local near, share, left = {}, {}, {}
	for _, def in ipairs(DEFS) do
		if Open(st, def) and not IsPinned(st, def) then
			near[#near + 1] = def
			share[def], left[def] = Closeness(st, def), def.goals[TierOf(st, def) + 1] - Value(st, def)
		end
	end
	table.sort(near, function(a, b)
		if share[a] ~= share[b] then return share[a] > share[b] end
		if left[a] ~= left[b] then return left[a] < left[b] end
		return a.order < b.order
	end)
	for _, def in ipairs(near) do out[#out + 1] = def end
	for i = #out, most + 1, -1 do out[i] = nil end
	return out
end

---------------------------------------------------------------------------
-- the sorted list
---------------------------------------------------------------------------

local listCache = {}

local function PointsLeft(st, def)
	return A.PointsOf(def, #def.goals) - A.PointsOf(def, TierOf(st, def))
end

local FILTERS = {
	earned = function(st, def) return TierOf(st, def) > 0 end,
	progress = function(st, def)
		return not Secret(st, def) and TierOf(st, def) < #def.goals and Value(st, def) > 0
	end,
	-- A hidden one is not started until it is found, however close it is.
	locked = function(st, def) return TierOf(st, def) == 0 and (Value(st, def) == 0 or Secret(st, def)) end,
	pinned = IsPinned,
}

-- By the order of the kinds, the order Defs.lua has them in, for any two the
-- chosen order does not tell apart.
local function ByKind(a, b)
	local ta, tb = THEME[a.theme].order, THEME[b.theme].order
	if ta ~= tb then return ta < tb end
	return a.order < b.order
end

local SORTS = {
	theme = function() return ByKind end,
	closest = function(st)
		return function(a, b)
			local ca, cb = Closeness(st, a), Closeness(st, b)
			-- Done ones last.
			if (ca >= 1) ~= (cb >= 1) then return cb >= 1 end
			if ca ~= cb then return ca > cb end
			return ByKind(a, b)
		end
	end,
	recent = function(st)
		return function(a, b)
			local wa, wb = st.when[a.id] or 0, st.when[b.id] or 0
			if wa ~= wb then return wa > wb end
			return ByKind(a, b)
		end
	end,
	name = function()
		return function(a, b)
			if a.name ~= b.name then return a.name < b.name end
			return ByKind(a, b)
		end
	end,
	points = function(st)
		return function(a, b)
			local pa, pb = PointsLeft(st, a), PointsLeft(st, b)
			if pa ~= pb then return pa > pb end
			return ByKind(a, b)
		end
	end,
}

-- Sorted by the order chosen. In any but Kind, a hidden one comes last, in the
-- order of the kinds: anywhere else its place would say what it is, or how far.
local function Sorted(st, rows, sort)
	local by = SORTS[sort](st)
	table.sort(rows, function(a, b)
		local ha, hb = Secret(st, a), Secret(st, b)
		if sort ~= "theme" then
			if ha ~= hb then return hb end
			if ha then return ByKind(a, b) end
		end
		return by(a, b)
	end)
	return rows
end

-- The kind the board shows: the one chosen, or every kind where this character can
-- earn nothing of it (a rogue gives no buffs) and what it cannot earn is not asked
-- for. The choice is kept for the characters that can.
local function KindShown(st)
	local kind = Database().theme
	if kind == "all" or session.others then return kind end
	for _, def in ipairs(DEFS) do
		if def.theme == kind and A.Listed(st, def) then return kind end
	end
	return "all"
end

-- What the board shows, and (second) what this character cannot earn that
-- would be there besides: another class's own two are no loss and left out.
local function List()
	local db, st = Database(), State()
	A.Arrange()
	local kind = KindShown(st)
	local key = table.concat({ A.Version(), db.filter, db.sort, kind, session.search }, ":")
	if listCache.key == key then return listCache.rows, listCache.others end
	local rows, others = {}, {}
	local shown = FILTERS[db.filter]
	for _, def in ipairs(DEFS) do
		if (kind == "all" or def.theme == kind) and Found(st, def) then
			if A.Listed(st, def) then
				if not shown or shown(st, def) then rows[#rows + 1] = def end
			elseif not def.calling and db.filter == "all" then
				others[#others + 1] = def
			end
		end
	end
	listCache = { key = key, rows = Sorted(st, rows, db.sort), others = Sorted(st, others, "theme") }
	return listCache.rows, listCache.others
end

-- The statistics: a count, its words, the kind it is told under, and the
-- achievement whose gate says whether this character can do it at all.
local STATS = {
	{ "returns", L["Favours you returned"], "gratitude", "returns" },
	{ "quick", L["Returned within ten seconds"], "gratitude", "swift" },
	{ "differentDaily", L["Most people returned to in a day"], "gratitude", "day10" },
	{ "classes", L["Classes you returned a buff to"], "gratitude", "classes" },
	{ "twoway", L["Buffed back by people you buffed first"], "gratitude", "twoway" },
	{ "given", L["Buffs you gave to other players"], "generosity", "given" },
	{ "people", L["Different people you gave something to"], "generosity", "people" },
	{ "strangers", L["Passers-by you buffed unasked"], "generosity", "strangers" },
	{ "groups", L["Party and raid members you buffed"], "fellowship", "raid" },
	{ "widest", L["Most people reached by one cast"], "fellowship", "banner" },
	{ "res", L["People you brought back to life"], "fellowship", "res" },
	{ "cures", L["People you cured"], "fellowship", "cure" },
	{ "received", L["Buffs other players gave you"], "fellowship" },
	{ "givers", L["Different people who buffed you"], "fellowship" },
	{ "asked", L["Requests you answered"], "courtesy", "asked" },
	{ "services", L["Services you gave"], "courtesy", "courtesy" },
	{ "serviceKinds", L["Kinds of service you gave"], "courtesy", "trades" },
	{ "thanks", L["People you thanked"], "courtesy" },
	{ "echoes", L["People who thanked you back"], "courtesy" },
	{ "activeDays", L["Days you buffed or thanked somebody"], "devotion" },
	{ "bestStreak", L["Longest run of days"], "devotion" },
	{ "bestWeeks", L["Longest run of weeks"], "devotion" },
	{ "zones", L["Zones you were kind in"], "devotion", "roads" },
}

---------------------------------------------------------------------------
-- the page
---------------------------------------------------------------------------

-- What the board shows (Board.lua): one kind or every kind, what of it, and
-- in which order; a value it does not know is the default.
local VIEW_DEFAULT = { theme = "all", filter = "all", sort = "theme" }
local function SetView(field, value)
	local db = Database()
	-- The words searched for, and the ones out of reach: for this session only.
	if field == "search" then
		session.search = type(value) == "string" and value:gsub("^ +", "") or ""
		return
	elseif field == "others" then
		session.others = value == true
		return
	elseif field == "account" then
		session.account = value == true
		return
	end
	if field == "theme" then
		db.theme = (value == "all" or THEME[value]) and value or "all"
	elseif field == "filter" or field == "sort" then
		db[field] = SETTINGS[field][value] and value or VIEW_DEFAULT[field]
	else
		return
	end
	Bump()
end

-- Every word the board has, for the window's own Find a setting: a name typed
-- there finds the board's search box. Hidden ones keep their names here too.
local function SearchWords()
	local st, words = State(), {}
	for _, def in ipairs(DEFS) do
		if A.Listed(st, def) then words[#words + 1] = SearchText(st, def) end
	end
	return table.concat(words, "\n")
end

-- The sounds offered, each under the same number on all five clients, with the same
-- name in Blizzard's own list (SoundKitEntry, wago.tools; SoundKitConstants.lua,
-- 2026-12-18); the level-up sound, 888, is in no list and is the one Clicks.lua plays.
local SOUNDS = { [0] = L["None"], [888] = L["Level up"], [878] = L["Quest complete"], [880] = L["Invitation"],
	[3081] = L["Whisper"], [120] = L["Coins"] }
local SOUND_ORDER = { 0, 888, 878, 880, 3081, 120 }

local function Quiet() return Database().notification == "none" end
local function NoBanner() return Database().notification ~= "banner" end

local function Options()
	local args = {}
	-- The board, the journal and the statistics are drawn by widgets of their
	-- own; the text here is what the fallback dialog reads.
	args.achievementBoard = { type = "description", order = 1, fontSize = "medium",
		name = function() return L["Achievements"] end }
	args.achievementStats = { type = "description", order = 100,
		name = function() return L["Statistics"] end }
	args.achievementJournal = { type = "description", order = 99,
		name = function() return L["Journal"] end }
	args.achievementSearch = {
		type = "input", name = L["Search achievements"], order = 100.4, width = "full",
		desc = L["Finds an achievement by its name, by what it asks for, or by a hidden one's hint."],
		get = function() return session.search end,
		set = function(_, value) SetView("search", value) end,
	}
	args.achievementSort = {
		type = "select", name = L["Sort by"], order = 100.5, width = "full",
		values = { theme = L["Kind"], closest = L["Closest to the next goal"],
			recent = L["Most recently earned"], name = L["Name"], points = L["Most points left"] },
		sorting = { "theme", "closest", "recent", "name", "points" },
		get = function() return Database().sort end,
		set = function(_, value) SetView("sort", value) end,
	}
	args.achievementStanding = { type = "description", order = 0, fontSize = "medium",
		name = function() return L["Your standing"] end }
	args.achievementNotification = {
		type = "select", name = L["Achievement notification"], order = 101, width = "full",
		values = { none = L["None"], banner = L["Banner"], chat = L["One line in chat"] },
		sorting = { "none", "banner", "chat" },
		get = function() return Database().notification end,
		set = function(_, value)
			Database().notification = (value == "banner" or value == "chat") and value or "none"
			if Database().notification ~= "banner" and A.SilenceBanner then A.SilenceBanner() end
		end,
	}
	args.achievementHold = {
		type = "toggle", name = L["Wait until a fight ends"], order = 101.2, width = "full",
		desc = L["A goal you reach in a fight is told once the fight is over."],
		hidden = Quiet,
		get = function() return Database().banner.holdCombat end,
		set = function(_, value) Database().banner.holdCombat = value == true end,
	}
	args.achievementSound = {
		type = "select", name = L["Sound for an achievement"], order = 101.4, width = "full",
		desc = L["Plays with the notification. Pick one to hear it."],
		values = function()
			local out = {}
			for kit, name in pairs(SOUNDS) do out[kit] = name end
			-- One chosen some other way keeps its place in the list.
			local now = Database().banner.sound
			if not out[now] then out[now] = tostring(now) end
			return out
		end,
		sorting = SOUND_ORDER,
		hidden = Quiet,
		get = function() return Database().banner.sound end,
		set = function(_, value)
			Database().banner.sound = SOUNDS[value] and value or 0
			if A.PlayChosen then A.PlayChosen() end
		end,
	}
	args.achievementSize = {
		type = "select", name = L["Banner size"], order = 102, width = "full",
		values = { small = L["Small"], large = L["Large"] },
		sorting = { "small", "large" },
		hidden = NoBanner,
		get = function() return Database().banner.size end,
		set = function(_, value)
			Database().banner.size = value == "large" and "large" or "small"
			if A.ResizeBanner then A.ResizeBanner() end
		end,
	}
	args.achievementTest = {
		type = "execute", name = L["Show an example"], order = 103,
		desc = L["Shows three examples, one of them a new rank."],
		hidden = Quiet,
		func = function() A.ShowExample() end,
	}
	args.achievementMove = {
		type = "execute", name = L["Move"], order = 103.1,
		desc = L["Closes the window and puts the banner up to be dragged where you want it."],
		hidden = NoBanner,
		disabled = function() return InCombatLockdown() end,
		func = function() A.BeginMove() end,
	}
	args.achievementMoveBack = {
		type = "execute", name = L["Reset position"], order = 103.2,
		desc = L["Puts the banner back at the top of the screen."],
		hidden = NoBanner,
		func = function() A.BannerPlace.Reset() end,
	}
	args.achievementStrip = {
		type = "toggle", name = L["Show pinned goals on screen"], order = 103.31, width = "full",
		desc = L["A small list of the goals you pinned, with how far each is. Gone in a fight. The spyglass on a card pins it and turns this on."],
		get = function() return Database().strip.shown end,
		set = function(_, value) A.ShowStrip(value) end,
	}
	args.achievementStripNone = {
		type = "description", order = 103.315, fontSize = "medium",
		name = L["Nothing is pinned. The star on a card pins it to Next up, three at most."],
		hidden = function() return not Database().strip.shown or #Pinned(State()) > 0 end,
	}
	args.achievementStripMove = {
		type = "execute", name = L["Move"], order = 103.32,
		desc = L["Closes the window and puts the pinned goals up to be dragged where you want them."],
		hidden = function() return not Database().strip.shown end,
		disabled = function() return InCombatLockdown() end,
		func = function() A.BeginMove() end,
	}
	args.achievementStripMoveBack = {
		type = "execute", name = L["Reset position"], order = 103.33,
		desc = L["Puts the pinned goals back at the left of the screen."],
		hidden = function() return not Database().strip.shown end,
		func = function() A.StripPlace.Reset() end,
	}
	args.achievementWeekly = {
		type = "toggle", name = L["Weekly goals"], order = 103.41, width = "full",
		desc = L["Three small goals each week. Eight weeks of a season with all three done earn its seal; a week missed costs nothing."],
		get = function() return Database().weekly end,
		set = function(_, value)
			Database().weekly = value == true
			Bump()
		end,
	}
	args.achievementSecret = {
		type = "toggle", name = L["Keep hidden moments secret"], order = 103.42, width = "full",
		desc = L["Their hints never get clearer, and their shields never warm as you come closer."],
		get = function() return Database().keepSecret end,
		set = function(_, value)
			Database().keepSecret = value == true
			Bump()
		end,
	}
	args.achievementResetHelp = {
		type = "description", order = 103.5, fontSize = "medium",
		name = L["Forget this character's achievements and counts. Other characters keep theirs."],
	}
	args.achievementReset = {
		type = "execute", name = L["Clear this character's achievements"], order = 104,
		desc = L["Forget this character's achievements and counts. Other characters keep theirs."],
		confirm = true,
		confirmText = L["Forget every achievement and count for this character? You can undo this until something new is counted."],
		func = function()
			local db = Database()
			local key = CharacterKey()
			local undoable = CanUndo()
			local old = undoable and resetUndo.old or db.characters[key]
			local raised = undoable and resetUndo.raised or A.SwapRaised({})
			local fresh = A.Fresh()
			fresh.seeded = true
			-- What there is to earn is the character's, not the record's.
			if old and type(old.most) == "table" then fresh.most = A.Copy(old.most) end
			db.characters[key] = fresh
			resetUndo = { old = old, fresh = fresh, raised = raised }
			Bump()
		end,
	}
	args.achievementUndoNote = {
		type = "description", order = 105, fontSize = "medium",
		hidden = function() return not CanUndo() end,
		name = L["This character's achievements are cleared. Other characters keep theirs."],
	}
	args.achievementUndo = {
		type = "execute", name = L["Undo"], order = 106,
		desc = L["Brings this character's achievements back. Works until something new is counted, or you reload or log out."],
		hidden = function() return not CanUndo() end,
		func = function()
			if not CanUndo() then return end
			Database().characters[CharacterKey()] = resetUndo.old
			A.SwapRaised(resetUndo.raised)
			resetUndo = nil
			Bump()
		end,
	}
	return args
end

-- The titled sections' icons, as the core's (Options/Window/Layout.lua, SECTION_ICONS).
local SECTION_ICONS = {
	["achievements.notifications"] = "Interface\\Icons\\INV_Letter_15",
	["achievements.character"] = "Interface\\Icons\\Spell_Holy_Restoration",
	["achievements.strip"] = "Interface\\Icons\\INV_Misc_Note_01",
	["achievements.extras"] = "Interface\\Icons\\INV_Misc_PocketWatch_01",
}

api:RegisterOptionsPage("achievements", function()
	local args = Options()
	for _, item in pairs(args) do
		local own = item.hidden
		item.hidden = function(...)
			if not Active() then return true end
			return own and own(...) or false
		end
	end
	return { type = "group", name = L["Achievements"], args = args }
end, {
	title = L["Achievements"],
	caption = L["Settings"],
	blurb = L["Quiet rewards for good manners: returning favours, helping passers-by, answering and thanking."],
	-- In the interface files of all five clients, which the rest are not.
	icon = "Interface\\Icons\\INV_Misc_Ribbon_01",
	left = function() A.Left() end,
	-- Where you stand (Standing.lua), then the board, the journal, the statistics and the settings.
	sections = {
		{ key = "achievements.standing", items = {
			{ "achievements.achievementStanding", widget = "achievementStanding" },
		} },
		-- What is near, and what the week asks, side by side; then the last ones earned (Goals.lua).
		{ key = "achievements.next", title = L["Next up"], shows = function() return not session.account end, items = {
			{ "achievements.achievementStanding", again = true, widget = "achievementNext" },
		} },
		{ key = "achievements.week", with = true, title = L["This week"], shows = function() return not session.account and Database().weekly end,
			aside = function() return A.WeekDone() end, items = {
			{ "achievements.achievementStanding", again = true, widget = "achievementWeek" },
		} },
		{ key = "achievements.lately", with = true, title = L["Lately earned"], shows = function() return not session.account end, items = {
			{ "achievements.achievementStanding", again = true, widget = "achievementLately", wide = true },
		} },
		{ key = "achievements.board", title = L["All goals"], items = {
			{ composite = "achievementBoard", ids = { "achievements.achievementBoard", "achievements.achievementSort",
				"achievements.achievementSearch" } },
		} },
		{ key = "achievements.journal", title = L["Journal"], items = {
			{ "achievements.achievementJournal", widget = "achievementJournal" },
		} },
		{ key = "achievements.stats", title = L["Statistics"], items = {
			{ "achievements.achievementStats", widget = "achievementStats" },
		} },
		{ key = "achievements.notifications", title = L["When you reach a goal"], fold = true,
			icon = SECTION_ICONS["achievements.notifications"], items = {
			"achievements.achievementNotification",
			"achievements.achievementHold",
			"achievements.achievementSound",
			"achievements.achievementSize",
			{ "achievements.achievementTest", buttons = true },
			{ "achievements.achievementMove", buttons = true },
			{ "achievements.achievementMoveBack", buttons = true },
		} },
		{ key = "achievements.strip", title = L["Pinned goals"], fold = true,
			icon = SECTION_ICONS["achievements.strip"], items = {
			"achievements.achievementStrip",
			"achievements.achievementStripNone",
			{ "achievements.achievementStripMove", buttons = true },
			{ "achievements.achievementStripMoveBack", buttons = true },
		} },
		{ key = "achievements.extras", title = L["On this page"], fold = true,
			icon = SECTION_ICONS["achievements.extras"], items = {
			"achievements.achievementWeekly",
			"achievements.achievementSecret",
		} },
		{ key = "achievements.character", title = L["This character"], fold = true,
			icon = SECTION_ICONS["achievements.character"], items = {
			"achievements.achievementResetHelp",
			{ "achievements.achievementReset", buttons = true },
			{ "achievements.achievementUndoNote", buttons = true },
			{ "achievements.achievementUndo", buttons = true },
		} },
	},
}, "modules")
do
	local layout = ns.WindowLayout
	-- The simple view keeps the board: where you stand and what you earned.
	if layout and layout.simple and type(layout.simple.items) == "table" then
		layout.simple.items["achievements.achievementStanding"] = true
		layout.simple.items["achievements.achievementBoard"] = true
	end
	-- What is drawn runs the page's whole width.
	if layout and type(layout.spans) == "table" then
		for _, key in ipairs({ "standing", "lately", "board", "journal", "stats" }) do
			layout.spans["achievements." .. key] = true
		end
	end
	if layout and type(layout.keywords) == "table" then
		layout.keywords["achievements.achievementSearch"] = SearchWords
	end
	-- What belongs to a notification is not drawn while there is none, and a search
	-- for it finds the choice that brings it.
	if layout and type(layout.parents) == "table" then
		for _, key in ipairs({ "Hold", "Sound", "Size", "Test" }) do
			layout.parents["achievements.achievement" .. key] = "achievements.achievementNotification"
		end
	end
end

do
	local layout = ns.WindowLayout
	if layout then
		layout.offNotes = layout.offNotes or {}
		layout.offNotes["achievements.achievementMove"] = L["Available after the fight."]
		layout.offNotes["achievements.achievementStripMove"] = L["Available after the fight."]
	end
end

-- What the page draws with (Standing.lua, Board.lua, Records.lua), and the
-- tests read.
A.List, A.STATS, A.GoalOf, A.Closeness, A.SetView = List, STATS, GoalOf, Closeness, SetView
A.Secret, A.NextUp, A.TogglePin, A.IsPinned, A.KindShown = Secret, NextUp, TogglePin, IsPinned, KindShown
A.Pinned, A.HintOf, A.SawHint, A.Warmth = Pinned, HintOf, SawHint, Warmth
A.session = session

-- The window opened on the page, at a card when one is named, else where you stand
-- over the board: from the banner and from the pinned goals on screen.
function A.Open(def)
	ns.OpenOptions("achievements", true)
	local UI = ns.WindowUI
	if def and A.GoTo then
		A.GoTo(def)
	elseif UI and UI.Shown() then
		UI.ShowPart("achievements", "achievements.board")
	end
end
