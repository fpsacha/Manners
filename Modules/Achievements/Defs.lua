-- Manners: Achievements -- what there is to earn: the kinds, every achievement
-- with its goals, what it is worth, which of them this character can earn, and
-- the ranks the points lead to. What is counted, and when, is Rules.lua's.
--
-- An achievement reads one count ("metric") of the character's record and has
-- one to three goals. Its `gate` says what a character needs for it (a buff
-- for others, a resurrection, Manners: Services, ...); one this character
-- cannot earn is left out of the list, of the points there are to earn and of
-- the goals Well Mannered asks for, unless a goal of it was reached already.
-- Goals that depend on the class or the client are worked out in Arrange. All
-- of it is read from the core's own tables (GiftFamilies, ServiceKinds,
-- CanRevive, CanCure), never written here from memory.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = {}
ns.Achievements = A

A.ICONS = "Interface\\Icons\\"

-- Each kind's `emblem` is its painted shield (Art.lua), and its colour that
-- shield's field, light enough for words and a bar on the page's dark ground.
local THEMES = {
	{ id = "gratitude", name = L["Gratitude"], emblem = "Gratitude", colour = "ec8fa3" },
	{ id = "generosity", name = L["Generosity"], emblem = "Generosity", colour = "7fcb8c" },
	{ id = "fellowship", name = L["Fellowship"], emblem = "Fellowship", colour = "82b4f2" },
	{ id = "courtesy", name = L["Courtesy"], emblem = "Courtesy", colour = "c49cf0" },
	{ id = "devotion", name = L["Devotion"], emblem = "Devotion", colour = "f0a850" },
	-- Two of your own class's; the colour is the class's where the client has it,
	-- and tints the emblem's field, which is painted grey.
	{ id = "calling", name = L["Your Calling"], emblem = "Calling", colour = "d9cfb8", tint = true },
}
local THEME = {}
for i, theme in ipairs(THEMES) do theme.order = i THEME[theme.id] = theme end

-- What each goal is worth, by how hard the achievement is: three goals (one of
-- two goals takes the last two), and a single one.
local POINTS = {
	easy = { 5, 10, 20, single = 10 },
	medium = { 10, 20, 40, single = 25 },
	hard = { 15, 35, 75, single = 50 },
}
local HIDDEN_POINTS = 50

-- The ranks the points earn, low to high: `share` of all the points this
-- character can earn, so a warrior is not measured against a priest's.
local RANKS = {
	{ share = 0, name = L["Newcomer"] },
	{ share = 0.02, name = L["Polite Stranger"] },
	{ share = 0.04, name = L["Friendly Face"] },
	{ share = 0.08, name = L["Good Neighbour"] },
	{ share = 0.12, name = L["Courteous Adventurer"] },
	{ share = 0.18, name = L["Trusted Companion"] },
	{ share = 0.26, name = L["Gracious Companion"] },
	{ share = 0.36, name = L["Raid's Favourite"] },
	{ share = 0.47, name = L["Keeper of Manners"] },
	{ share = 0.59, name = L["Pillar of Good Manners"] },
	{ share = 0.74, name = L["Paragon of Courtesy"] },
	{ share = 0.90, name = L["Soul of Courtesy"] },
}
-- The least the second rank asks for, and the step every threshold is rounded to.
local FIRST_RANK, RANK_STEP = 50, 5

---------------------------------------------------------------------------
-- what this character can do
---------------------------------------------------------------------------

-- How many classes somebody of one faction can be buffed by and buff back: the
-- last goal of All Walks of Life. The classes with a buff for anybody or for
-- the group in Buffs.lua, with the shaman where his Water Breathing is read as
-- a warlock's Unending Breath, less the one class only the other faction has
-- (Classic Era's paladin or shaman: CharBaseInfo and ChrRaces, wago.tools,
-- 1.15.9.71313; on Forever 1.60.1.71427 both factions have all nine).
-- tests/scenarios/achievements-defs.lua counts them again.
local GIVING_CLASSES = { camelot = 6, vanilla = 6, tbc = 7, mists = 8, mainline = 6 }
-- The same for a class whose buffs for others only give mana, a mage's, where the
-- warrior was counted: they do nothing for him, so he is never owed one.
local GIVING_MANA = { vanilla = 5, tbc = 6, mainline = 5 }

-- Each class's own pair (the theme "calling") and the buffs the two are about.
-- A class without every one of them on this client has the guests' pair; a
-- paladin has his with any two blessings.
local CALLINGS = {
	PRIEST = { "fortitude", "fearward" },
	MAGE = { "intellect" },
	DRUID = { "motw", "thorns" },
	WARLOCK = { "breath", "detectgroup" },
	WARRIOR = { "battleshout" },
}
local BLESSINGS = { wisdom = true, might = true, kings = true, salvation = true, light = true, sanctuary = true }

local function ClassToken()
	local class = api:Plain(select(2, UnitClass("player")))
	return type(class) == "string" and class or "?"
end

-- The pair of this class: its own token in lower case, or "guest".
local function CallingOf(class, about, blessings)
	if class == "PALADIN" then return blessings > 1 and "paladin" or "guest" end
	local keys = CALLINGS[class]
	if not keys then return "guest" end
	for _, key in ipairs(keys) do
		if not about[key] then return "guest" end
	end
	return class:lower()
end

-- Everything the gates and the goals below ask, read once by Arrange.
local function Means()
	local class = ClassToken()
	local keys, _, about = api:GiftFamilies()
	local has = { class = class, client = api:GetFlavour(), families = 0, blessings = 0, about = about, manaOnly = true }
	for _, key in ipairs(keys) do
		local one = about[key]
		-- A talent's is left out of what a collection asks for: not everybody has it,
		-- and not every race has every spell.
		if not (one.talent or one.otherRace) then
			has.families = has.families + 1
			if class == "PALADIN" and BLESSINGS[key] then has.blessings = has.blessings + 1 end
		end
		if one.reach ~= "one" then has.gift = true end
		if one.reach ~= "one" and not one.mana then has.manaOnly = false end
		if one.reach == "anyone" then has.open = true end
		if one.pets then has.pets = true end
		if one.group then has.wide = has.wide == "raid" and "raid" or one.group end
		if one.group and one.group ~= "class" and not one.shout then has.party = true end
	end
	local kinds = api:ServiceKinds() or {}
	has.kinds = #kinds
	for _, kind in ipairs(kinds) do
		if kind == "portal" or kind == "summon" then has.journey = true end
	end
	has.res, has.cure = api:CanRevive(), api:CanCure()
	has.calling = CallingOf(class, about, has.blessings)
	return has
end

local GATES = {
	gift = function(has) return has.gift end,
	open = function(has) return has.open end,
	pets = function(has) return has.pets end,
	-- A paladin's own card counts the same blessings.
	gifts = function(has) return has.families > 1 and has.calling ~= "paladin" end,
	wide = function(has) return has.wide ~= nil end,
	party = function(has) return has.party end,
	res = function(has) return has.res end,
	cure = function(has) return has.cure end,
	service = function(has) return has.kinds > 0 end,
	kinds = function(has) return has.kinds > 1 end,
	journey = function(has) return has.journey end,
	people = function(has) return has.gift or has.kinds > 0 end,
}

-- Which of those gates this character passes today, by what it has learned: read
-- when it is asked, since a level or a talent changes it.
local function Learned()
	local _, learned, about = api:GiftFamilies()
	local now = {}
	for key in pairs(learned) do
		local one = about[key]
		if one.reach ~= "one" then now.gift = true end
		if one.reach == "anyone" then now.open = true end
		if one.group and one.group ~= "class" and not one.shout and one.groupKnown then now.party = true end
	end
	now.res, now.cure = select(2, api:CanRevive()), select(2, api:CanCure())
	now.service = select(2, api:ServiceKinds())
	return now
end

---------------------------------------------------------------------------
-- what stands on a switch of the player's
---------------------------------------------------------------------------

-- The switches a goal may wait for: the control to turn on (Options/), then what in
-- the profile moves the goal, any one of them.
local SWITCHES = {
	owed = { "who.owed", { "sources", "owed" } },
	group = { "who.group", { "sources", "group" } },
	strangers = { "who.strangers", { "sources", "strangers" } },
	wide = { "who.groupBuffsUse", { "groupBuffs", "use" } },
	res = { "who.res", { "sources", "res" } },
	cure = { "who.cures", { "sources", "cures" }, { "sources", "curesStrangers" }, { "prompt", "cureFight" } },
	ask = { "who.ask", { "sources", "ask" } },
	asked = { "who.asked", { "sources", "asked" } },
	-- The same setting as `asked`, on Services: each service's own switch is there, and
	-- a class with no buff for others is not shown the one on People.
	serve = { "who.servicesAsked", { "sources", "asked" }, { "sources", "courtesyTarget" } },
	thank = { "click.thankEmote", { "prompt", "thankEmote" }, { "prompt", "thankWhisper" } },
	answer = { "who.owed", { "sources", "owed" }, { "prompt", "thankEmote" }, { "prompt", "thankWhisper" } },
}

-- What an achievement or a goal of the week waits for (its `switch`), where that
-- depends on having a buff to give: an answer is a buff back or a thank-you, and
-- good manners are any buff given, or a thank-you.
local function Answering(gift) return { gift and "answer" or "thank" } end
local function Manners(gift) return { not gift and "thank" or nil } end

-- The first switch `one` waits for that is off, by its control's path; nil when all
-- are on. One this character is not shown is nothing to wait for.
local function SwitchOff(one, gift)
	local names, profile, Bind = one.switch, api:GetProfile(), ns.WindowBind
	if type(names) == "function" then names = names(gift) end
	for _, name in ipairs(names or {}) do
		local switch, on = SWITCHES[name], false
		for i = 2, #switch do
			local section = profile and profile[switch[i][1]]
			on = on or type(section) == "table" and section[switch[i][2]] == true
		end
		local item = not on and Bind and Bind.Item(switch[1])
		if not on and not (item and Bind.Hidden(item)) then return switch[1] end
	end
end

-- Whether this character can do `one` as it is now: learned, and switched on.
local function Able(one, learned)
	return (one.gate == nil or learned[one.gate] == true) and SwitchOff(one, learned.gift) == nil
end

-- 2, half and all of `n`, each once: the goals of a collection of that many.
local function Collection(n)
	local goals = {}
	for _, goal in ipairs({ 2, math.ceil(n / 2), n }) do
		if goal > (goals[#goals] or 1) then goals[#goals + 1] = goal end
	end
	return goals
end

---------------------------------------------------------------------------
-- the achievements
--
-- `goals` is a list, or a function of what the character can do (Means) that
-- answers one. `needs` is the family one of a class's own two is about, where not
-- every race of the class has it. `worth` is a row of POINTS; a hidden one is always worth
-- HIDDEN_POINTS, and shows its `hint` until it is earned, or after a while
-- unfound the `clearer` one (A.HintOf). `near` is the count its cloth warms by:
-- warm from the first number, nearly there from the second; one that is a
-- single moment has none, and gives nothing away. Every icon is in the
-- interface files of all five clients (ManifestInterfaceData, wago.tools, at
-- the builds .claude/docs/data-sources.md cites).
---------------------------------------------------------------------------

local DEFS = {
	-- Gratitude: returning what others gave you.
	{ id = "first", theme = "gratitude", metric = "returns", gate = "gift", goals = { 1 }, worth = "easy",
		icon = "Spell_Holy_HolyBolt", name = L["Much Obliged"],
		desc = L["Return the buff somebody just gave you."] },
	{ id = "returns", theme = "gratitude", metric = "returns", gate = "gift", goals = { 10, 75, 300 }, worth = "medium",
		icon = "Spell_Holy_Renew", name = L["Returning the Favour"],
		desc = L["Return buffs to people who buffed you."] },
	{ id = "swift", theme = "gratitude", metric = "quick", gate = "gift", goals = { 1, 10, 50 }, worth = "medium",
		icon = "Spell_Holy_SealOfWisdom", name = L["Without a Moment's Pause"],
		desc = L["Return a buff within ten seconds of being buffed."] },
	{ id = "day10", theme = "gratitude", metric = "differentDaily", gate = "gift", goals = { 5, 10, 20 }, worth = "hard",
		icon = "Spell_Holy_PrayerOfHealing02", name = L["A Day of Good Turns"],
		desc = L["Return buffs to different people in one day."] },
	{ id = "regular", theme = "gratitude", metric = "returnDays", gate = "gift", goals = { 3, 10, 30 }, worth = "medium",
		icon = "Spell_Holy_MagicalSentry", name = L["Old Acquaintance"],
		desc = L["Return buffs to the same person on many days."] },
	{ id = "classes", theme = "gratitude", metric = "classes", gate = "gift", worth = "medium",
		goals = function(has)
			local all = has.manaOnly and GIVING_MANA[has.client] or GIVING_CLASSES[has.client] or 6
			return all > 5 and { 3, 5, all } or { 2, 4, all }
		end,
		icon = "Spell_Holy_WordFortitude", name = L["All Walks of Life"],
		desc = L["Return buffs to players of many classes."] },
	{ id = "week", theme = "gratitude", metric = "cleanDays", gate = "gift", goals = { 1, 7, 30 }, worth = "medium",
		icon = "INV_Misc_Note_01", name = L["A Clean Ledger"],
		desc = L["Return three or more favours in a day and let none run out."] },
	{ id = "twoway", theme = "gratitude", metric = "twoway", gate = "gift", goals = { 1, 10, 50 }, worth = "medium",
		icon = "INV_Misc_GroupLooking", name = L["Two-Way Street"],
		desc = L["Be buffed back by people you buffed first."] },
	{ id = "oldfriends", theme = "gratitude", metric = "oldfriends", gate = "gift", goals = { 3, 10, 25 }, worth = "hard",
		icon = "INV_Misc_Book_09", name = L["Old Friends"],
		desc = L["Return buffs to several people, each on at least three different days."] },
	{ id = "tomorrow", theme = "gratitude", metric = "tomorrow", gate = "gift", goals = { 1 }, hidden = true,
		icon = "INV_Misc_PocketWatch_02", name = L["Same Time Tomorrow"],
		desc = L["Return buffs to the same person two days in a row."],
		hint = L["Somebody you met yesterday may come by again."],
		clearer = L["Whose buff you returned yesterday? Do it again today."] },
	{ id = "welcomeback", theme = "gratitude", metric = "welcomeback", gate = "gift", goals = { 1 }, hidden = true,
		icon = "INV_Misc_Rune_01", name = L["Long Time No See"],
		desc = L["Return a buff to somebody two weeks or more after you last did."],
		hint = L["Somebody you have not seen in a long while."],
		clearer = L["Somebody you returned a buff to two weeks ago or longer."] },

	-- Generosity: giving without being asked.
	{ id = "kind", theme = "generosity", metric = "strangers", gate = "open", goals = { 1 }, worth = "easy",
		icon = "Spell_Holy_Heal", name = L["A Kind Stranger"],
		desc = L["Buff a passer-by who is missing your buff."] },
	{ id = "strangers", theme = "generosity", metric = "strangers", gate = "open", goals = { 25, 100, 300 }, worth = "hard",
		icon = "Spell_Holy_GreaterHeal", name = L["The Kindness of Strangers"],
		desc = L["Buff passers-by who are missing your buff."] },
	{ id = "given", theme = "generosity", metric = "given", gate = "gift", goals = { 50, 250, 1000 }, worth = "medium",
		icon = "Spell_Holy_PowerWordShield", name = L["Open Hand"],
		desc = L["Give buffs to other players."] },
	{ id = "people", theme = "generosity", metric = "people", gate = "people", goals = { 25, 100, 500 }, worth = "medium",
		icon = "Spell_Holy_HolySmite", name = L["Friend to All"],
		desc = L["Give a buff or a service to many different players."] },
	{ id = "gifts", theme = "generosity", metric = "gifts", gate = "gifts", worth = "medium",
		goals = function(has) return Collection(math.max(2, has.families)) end,
		icon = "INV_Misc_Gift_01", name = L["Varied Gifts"],
		desc = L["Give other players each kind of buff you have."] },
	{ id = "threedays", theme = "generosity", metric = "strangerDays", gate = "open", goals = { 3 }, hidden = true,
		icon = "Spell_Holy_Restoration", name = L["A Familiar Kindness"],
		desc = L["Buff the same passer-by on three different days."],
		hint = L["The same passer-by, more than once."],
		clearer = L["A passer-by you buffed before, on yet another day."], near = { "strangerDays", 1, 2 } },
	{ id = "firstlight", theme = "generosity", metric = "firstlight", gate = "open", goals = { 3, 15, 50 }, worth = "easy",
		icon = "Spell_Holy_HolyNova", name = L["First Light"],
		desc = L["Give your first buff of the day to a passer-by, unasked."] },
	{ id = "forward", theme = "generosity", metric = "forward", gate = "open", goals = { 1 }, hidden = true,
		icon = "Ability_Hunter_Pathfinding", name = L["Pass It On"],
		desc = L["Buff another passer-by within a minute of one buffing you."],
		hint = L["A stranger's kindness can travel on."],
		clearer = L["When a passer-by buffs you, buff the next one you meet."] },
	{ id = "goodboy", theme = "generosity", metric = "goodboy", gate = "pets", goals = { 1 }, hidden = true,
		icon = "INV_Misc_PetBiscuit_01", name = L["Who's a Good Boy?"],
		desc = L["Buff a group member's pet."],
		hint = L["Not every friend walks on two legs."],
		clearer = L["A hunter or a warlock in your group has somebody to buff too."] },

	-- Fellowship: looking after the people beside you.
	{ id = "raid", theme = "fellowship", metric = "groups", gate = "gift", goals = { 10, 100, 500 }, worth = "medium",
		icon = "Spell_Holy_PrayerOfFortitude", name = L["Nobody Left Out"],
		desc = L["Buff the members of your party or raid."] },
	{ id = "banner", theme = "fellowship", metric = "widest", gate = "wide", worth = "medium",
		-- A party's cast reaches four others at most, a raid's many more.
		goals = function(has) return has.wide == "raid" and { 3, 5, 10 } or { 2, 4 } end,
		icon = "INV_Banner_02", name = L["Under One Banner"],
		desc = L["Give several people a buff with one cast."] },
	{ id = "fullhouse", theme = "fellowship", metric = "fullHouses", gate = "party", goals = { 1, 10, 40 }, worth = "medium",
		icon = "INV_Misc_GroupNeedMore", name = L["Full House"],
		desc = L["Buff your whole group of three or more with one cast, on different days."] },
	{ id = "res", theme = "fellowship", metric = "res", gate = "res", goals = { 1, 25, 100 }, worth = "medium",
		icon = "Spell_Holy_Resurrection", name = L["Back on Your Feet"],
		desc = L["Resurrect people with the prompt."] },
	{ id = "guardian", theme = "fellowship", metric = "rescues", gate = "res", goals = { 3 }, hidden = true,
		icon = "Spell_Holy_LayOnHands", name = L["Steady Hands"],
		desc = L["Resurrect the same person on three different days."],
		hint = L["Some friends keep falling over."],
		clearer = L["Somebody you resurrected, on yet another day."], near = { "rescues", 1, 2 } },
	{ id = "wipe", theme = "fellowship", metric = "wipes", gate = "res", goals = { 1, 5, 20 }, worth = "hard",
		icon = "Spell_Holy_PrayerOfSpirit", name = L["After the Wipe"],
		desc = L["Resurrect three people within five minutes, on different days."] },
	{ id = "secondwind", theme = "fellowship", metric = "secondwind", gate = "res", goals = { 1 }, hidden = true,
		icon = "Ability_Warrior_SecondWind", name = L["Second Wind"],
		desc = L["Be buffed by somebody within ten minutes of resurrecting them."],
		hint = L["They stand up, and remember who helped."],
		clearer = L["Resurrect somebody who has a buff to give."] },
	{ id = "cure", theme = "fellowship", metric = "cures", gate = "cure", goals = { 1, 25, 100 }, worth = "medium", switch = { "cure" },
		icon = "Spell_Holy_DispelMagic", name = L["A Clean Bill of Health"],
		desc = L["Cure people with Manners' prompt or cure button."] },
	{ id = "healround", theme = "fellowship", metric = "cureDays", gate = "cure", goals = { 3 }, hidden = true, switch = { "cure" },
		icon = "INV_Misc_Bandage_15", name = L["Healer's Round"],
		desc = L["Cure the same person on three different days."],
		hint = L["The same patient, again and again."],
		clearer = L["Somebody you cured, on yet another day."], near = { "cureDays", 1, 2 } },
	{ id = "readycheck", theme = "fellowship", metric = "readyDays", gate = "gift", goals = { 1, 10, 40 }, worth = "medium",
		icon = "INV_Misc_Horn_02", name = L["Before the Pull"],
		desc = L["Buff your group during a ready check, on different days."] },
	{ id = "liked", theme = "fellowship", metric = "liked", goals = { 10, 40, 150 }, worth = "easy", switch = Answering,
		icon = "Spell_Nature_Regeneration", name = L["Well Liked"],
		desc = L["Thank or buff back different players who buffed you."] },
	{ id = "company", theme = "fellowship", metric = "answered", goals = { 25, 150, 500 }, worth = "easy", switch = Answering,
		icon = "Spell_Nature_Rejuvenation", name = L["Good Company"],
		desc = L["Answer the buffs you receive with a thank-you or a buff."] },

	-- Courtesy: answering, serving and saying thank you.
	{ id = "asked", theme = "courtesy", metric = "asked", gate = "gift", goals = { 1, 25, 100 }, worth = "medium", switch = { "asked" },
		icon = "INV_Misc_Note_02", name = L["You Only Had to Ask"],
		desc = L["Give a buff somebody asked for in chat."] },
	{ id = "promptly", theme = "courtesy", metric = "promptly", gate = "gift", goals = { 1, 10, 50 }, worth = "medium", switch = { "asked" },
		icon = "Ability_Rogue_Sprint", name = L["Without Being Asked Twice"],
		desc = L["Give a buff within thirty seconds of it being asked for."] },
	{ id = "courtesy", theme = "courtesy", metric = "services", gate = "service", goals = { 1, 25, 100 }, worth = "medium", switch = { "serve" },
		icon = "Spell_Arcane_PortalStormWind", name = L["At Your Service"],
		desc = L["Give a service, such as conjured water, a portal or a healthstone."] },
	{ id = "trades", theme = "courtesy", metric = "serviceKinds", gate = "kinds", worth = "medium",
		goals = function(has) return has.kinds > 1 and Collection(has.kinds) or { 2, 4 } end, switch = { "serve" },
		icon = "INV_Misc_Bag_10", name = L["A Helping Hand"],
		desc = L["Give each kind of service you have."] },
	{ id = "host", theme = "courtesy", metric = "servicePeople", gate = "service", goals = { 5, 25, 100 }, worth = "medium", switch = { "serve" },
		icon = "INV_Drink_04", name = L["Gracious Host"],
		desc = L["Give a service to different players."] },
	{ id = "wayhome", theme = "courtesy", metric = "homePeople", gate = "journey", goals = { 3, 15, 50 }, worth = "medium", switch = { "serve" },
		icon = "INV_Misc_Rune_06", name = L["A Way Home"],
		desc = L["Open a portal for different players who asked, or summon them."] },
	{ id = "thanks", theme = "courtesy", metric = "thanks", goals = { 1, 50, 250 }, worth = "easy", switch = { "thank" },
		icon = "Spell_Holy_SealOfSalvation", name = L["The Polite Reply"],
		desc = L["Thank people who buffed you."] },
	{ id = "notes", theme = "courtesy", metric = "thankDays", goals = { 3, 14, 60 }, worth = "easy", switch = { "thank" },
		icon = "INV_Misc_Note_03", name = L["Thank-You Notes"],
		desc = L["Thank somebody for a buff on many days."] },
	{ id = "echo", theme = "courtesy", metric = "echoes", goals = { 1, 10, 40 }, worth = "medium", switch = { "thank" },
		icon = "INV_Misc_Bell_01", name = L["A Kind Word Back"],
		desc = L["Be thanked back by people you thanked."] },
	{ id = "please", theme = "courtesy", metric = "please", goals = { 1, 10, 30 }, worth = "medium", switch = { "ask", "thank" },
		icon = "INV_Letter_02", name = L["Please and Thank You"],
		desc = L["Ask for a buff with Manners, get it within ten minutes and thank whoever gave it."] },
	{ id = "grace", theme = "courtesy", metric = "grace", gate = "open", goals = { 1 }, hidden = true,
		icon = "Spell_Holy_SealOfSacrifice", name = L["No Hard Feelings"],
		desc = L["Buff a passer-by again on another day, though they never buffed you back."],
		hint = L["Kindness asks for nothing back."],
		clearer = L["Buff a passer-by again, though they gave you nothing."] },
	{ id = "kindred", theme = "courtesy", metric = "kindred", goals = { 1 }, hidden = true,
		icon = "Spell_Holy_SealOfFury", name = L["Kindred Spirit"],
		desc = L["Share a buff with somebody else who uses Manners."],
		hint = L["Somebody else minds their manners too."],
		clearer = L["Trade buffs with a player who runs this addon."] },

	-- Devotion: good manners kept up day after day.
	{ id = "daily", theme = "devotion", metric = "activeDays", goals = { 5, 30, 100 }, worth = "easy", switch = Manners,
		icon = "INV_Misc_PocketWatch_01", name = L["Daily Courtesy"],
		desc = L["Buff or thank somebody on different days."] },
	{ id = "streak", theme = "devotion", metric = "bestWeeks", goals = { 2, 6, 16 }, worth = "medium", switch = Manners,
		icon = "Spell_Holy_Excorcism", name = L["Unbroken Courtesy"],
		desc = L["Buff or thank somebody every week, without a gap."] },
	{ id = "sevendays", theme = "devotion", metric = "bestStreak", goals = { 7 }, hidden = true,
		icon = "Spell_Holy_BlessingOfProtection", name = L["Seven Days of Grace"],
		desc = L["Buff or thank somebody seven days in a row."],
		hint = L["Good manners, a whole week long."],
		clearer = L["Every day of a week, without a gap."], near = { "bestStreak", 3, 5 } },
	{ id = "early", theme = "devotion", metric = "early", goals = { 1 }, hidden = true,
		icon = "Spell_Holy_SurgeOfLight", name = L["Early Riser"],
		desc = L["Buff or thank somebody between 5 and 8 a.m."],
		hint = L["Good manners before breakfast."],
		clearer = L["Early in the morning, by your own clock."] },
	{ id = "late", theme = "devotion", metric = "late", goals = { 1 }, hidden = true,
		icon = "Spell_Nature_Sleep", name = L["Night Owl"],
		desc = L["Buff or thank somebody between midnight and 4 a.m."],
		hint = L["Good manners while others sleep."],
		clearer = L["After midnight, by your own clock."] },
	{ id = "roads", theme = "devotion", metric = "zones", gate = "gift", goals = { 5, 15, 30 }, worth = "medium",
		icon = "INV_Misc_Map_01", name = L["Many Roads"],
		desc = L["Give or return buffs in different zones."] },
	{ id = "seasons", theme = "devotion", metric = "months", goals = { 3, 6, 12 }, worth = "hard", switch = Manners,
		icon = "Spell_Nature_ResistNature", name = L["All Year Round"],
		desc = L["Buff or thank somebody in different months."] },
	{ id = "anniversary", theme = "devotion", metric = "anniversary", goals = { 1 }, hidden = true,
		icon = "INV_Misc_CelebrationCake_01", name = L["Many Happy Returns"],
		desc = L["Buff or thank somebody a year or more after your first time."],
		hint = L["Good manners never grow old."],
		clearer = L["Still polite a year later."] },
	{ id = "medals", theme = "devotion", metric = "medals", worth = "easy",
		goals = function(has) return has.medals end,
		icon = "INV_Misc_Coin_01", name = L["Well Mannered"],
		desc = L["Reach goals in other Manners achievements."] },

	-- Your Calling: two for your own class, or the guests' two.
	{ id = "call_priest", theme = "calling", calling = "priest", metric = "calling", goals = { 10, 50, 200 }, worth = "medium",
		icon = "Spell_Holy_InnerFire", name = L["Steadfast"],
		desc = L["Give Fortitude to different people."] },
	{ id = "call_priest_h", theme = "calling", calling = "priest", metric = "callingHidden", goals = { 1 }, hidden = true,
		needs = "fearward", icon = "Spell_Holy_PowerInfusion", name = L["Fearless Friend"],
		desc = L["Give Fear Ward to somebody."],
		hint = L["Help somebody be brave."],
		clearer = L["One of your spells keeps fear away."] },
	{ id = "call_mage", theme = "calling", calling = "mage", metric = "calling", goals = { 10, 50, 200 }, worth = "medium",
		icon = "Spell_Holy_MindVision", name = L["Bright Minds"],
		desc = L["Give your Intellect buff to different people."] },
	{ id = "call_mage_h", theme = "calling", calling = "mage", metric = "callingHidden", goals = { 1 }, hidden = true,
		icon = "Spell_Holy_ArcaneIntellect", name = L["Brilliance for All"],
		desc = L["Give a party of five your Intellect buff with one cast."],
		hint = L["One cast, five sharper minds."],
		clearer = L["A full party, and the group version of your buff."] },
	{ id = "call_druid", theme = "calling", calling = "druid", metric = "calling", goals = { 10, 50, 200 }, worth = "medium",
		icon = "Spell_Nature_ProtectionformNature", name = L["Wild at Heart"],
		desc = L["Give Mark of the Wild to different people."] },
	{ id = "call_druid_h", theme = "calling", calling = "druid", metric = "callingHidden", goals = { 1 }, hidden = true,
		icon = "Spell_Nature_Thorns", name = L["A Prickly Welcome"],
		desc = L["Give Thorns to somebody."],
		hint = L["A friend with a few sharp edges."],
		clearer = L["One of your buffs hurts whoever strikes."] },
	{ id = "call_paladin", theme = "calling", calling = "paladin", metric = "blessings", worth = "medium",
		goals = function(has) return Collection(math.max(2, has.blessings)) end,
		icon = "Spell_Holy_SealOfProtection", name = L["Every Blessing"],
		desc = L["Give other players each kind of blessing you have."] },
	{ id = "call_paladin_h", theme = "calling", calling = "paladin", metric = "callingHidden", goals = { 1 }, hidden = true,
		icon = "Spell_Holy_PrayerOfHealing", name = L["Greater Still"],
		desc = L["Bless three people or more with one cast."],
		hint = L["One blessing, many heads bowed."],
		clearer = L["Some blessings land on several people at once."] },
	{ id = "call_warlock", theme = "calling", calling = "warlock", metric = "calling", goals = { 5, 25, 75 }, worth = "medium",
		icon = "Spell_Shadow_DemonBreath", name = L["Deep Breath"],
		desc = L["Give Unending Breath to different people."] },
	{ id = "call_warlock_h", theme = "calling", calling = "warlock", metric = "callingHidden", goals = { 1 }, hidden = true,
		icon = "Spell_Shadow_DetectLesserInvisibility", name = L["Second Sight"],
		desc = L["Give Detect Invisibility to a group member."],
		hint = L["Help somebody see what hides."],
		clearer = L["One of your spells is for seeing, and works on your group."] },
	{ id = "call_warrior", theme = "calling", calling = "warrior", metric = "calling", goals = { 3, 15, 50 }, worth = "medium",
		icon = "Ability_Warrior_BattleShout", name = L["Rallying Voice"],
		desc = L["Reach your party with Battle Shout on different days."] },
	{ id = "call_warrior_h", theme = "calling", calling = "warrior", metric = "callingHidden", goals = { 1 }, hidden = true,
		icon = "Ability_Warrior_RallyingCry", name = L["The Whole Line"],
		desc = L["Reach four party members with one shout."],
		hint = L["Everybody in the line heard it."],
		clearer = L["Shout with the whole party close by."] },
	{ id = "call_guest", theme = "calling", calling = "guest", metric = "calling", goals = { 5, 25, 100 }, worth = "medium",
		switch = { "ask", "thank" }, icon = "INV_Letter_06", name = L["Gracious Guest"],
		desc = L["Ask different people for a buff with Manners, and thank them for it."] },
	{ id = "call_guest_h", theme = "calling", calling = "guest", metric = "callingHidden", goals = { 1 }, hidden = true,
		switch = { "thank" }, icon = "INV_Misc_Candle_01", name = L["Quiet Thanks"],
		desc = L["Thank the same person on three different days."],
		hint = L["A familiar helper, thanked again."],
		clearer = L["Somebody you thanked, on yet another day."], near = { "guestDays", 1, 2 } },
}
local BY_ID = {}
for i, def in ipairs(DEFS) do
	def.order = i
	BY_ID[def.id] = def
	-- Worked out by Arrange, which puts the list in `goals`.
	if type(def.goals) == "function" then def.arrange, def.goals = def.goals, nil end
end

---------------------------------------------------------------------------
-- arranging them for this character
---------------------------------------------------------------------------

-- The share of all the other goals each goal of Well Mannered asks for.
local MEDAL_SHARES = { 0.20, 0.45, 0.75 }

local arranged
-- The most other goals this character ever had to reach (Rules.lua, st.most): a
-- module switched off makes no goal of Well Mannered nearer, as long as all the
-- goals left would still reach the last.
local held = 0
local function MedalGoals(tiers)
	local most, goals = math.max(tiers, math.min(held, math.floor(tiers / MEDAL_SHARES[#MEDAL_SHARES]))), {}
	for i, share in ipairs(MEDAL_SHARES) do goals[i] = math.min(tiers, math.floor(most * share + 0.5)) end
	return goals
end
-- Which achievements this character can earn (`applies`) and the goals that
-- depend on it. Read once, and again after Forget: the class, the client and
-- the modules loaded are all it stands on.
local function Arrange()
	if arranged then return arranged end
	local has, tiers = Means(), 0
	has.medals = {}
	for _, def in ipairs(DEFS) do
		-- Well Mannered's stand on the rest: last, below.
		if def.arrange then def.goals = def.arrange(has) end
		if def.calling then
			local needs = def.needs and has.about[def.needs]
			def.applies = def.calling == has.calling and not (needs and needs.otherRace)
		else
			def.applies = def.gate == nil or GATES[def.gate](has) == true
		end
		if def.applies and def.metric ~= "medals" then tiers = tiers + #def.goals end
	end
	has.tiers, has.medals = tiers, MedalGoals(tiers)
	BY_ID.medals.goals = has.medals
	local colours = _G.RAID_CLASS_COLORS
	local colour = type(colours) == "table" and type(colours[has.class]) == "table" and colours[has.class].colorStr
	if type(colour) == "string" and #colour == 8 then THEME.calling.colour = colour:sub(3) end
	arranged = has
	return has
end

local function Hold(goals)
	if goals == held then return end
	held = goals
	if not arranged then return end
	arranged.medals = MedalGoals(arranged.tiers)
	BY_ID.medals.goals = arranged.medals
end

-- Whether this character can do what a gate stands for; nil is for everybody.
local function CanDo(gate)
	return gate == nil or GATES[gate](Arrange()) == true
end

-- Where to turn on the switch `one` waits for, in the window's own words, or nil.
function A.SwitchWords(one)
	local path = SwitchOff(one, CanDo("gift"))
	local item = path and ns.WindowBind and ns.WindowBind.Item(path)
	local name, page = item and ns.WindowBind.Text(item, "name"), path and ns.TabName(path)
	return name and page ~= "" and L["Turn on %s, in %s."]:format(name, page) or nil
end

-- What an answer above stands on has changed: a module came or went.
local function Forget()
	arranged = nil
end

-- The goals reached: never past the last there is now, whatever is kept.
local function TierOf(st, def)
	Arrange()
	return math.max(0, math.min(tonumber(st.earned[def.id]) or 0, #def.goals))
end

-- What the goals up to `tier` are worth.
local function PointsOf(def, tier)
	Arrange()
	local goals = #def.goals
	tier = math.min(tier, goals)
	if tier < 1 then return 0 end
	if def.hidden then return HIDDEN_POINTS end
	local row = POINTS[def.worth]
	if goals == 1 then return row.single end
	local points = 0
	for i = 1, tier do points = points + row[i + 3 - goals] end
	return points
end

-- Whether it belongs on this character's board: one it can earn, or has.
local function Listed(st, def)
	return TierOf(st, def) > 0 or def.applies == true
end

-- Every point there is to earn for this character, hidden ones included.
local function Reachable(st)
	local points = 0
	for _, def in ipairs(DEFS) do
		if Listed(st, def) then points = points + PointsOf(def, #def.goals) end
	end
	return points
end

-- What each rank asks for, of `max` points in all.
local function Ladder(max)
	local out = { { at = 0, name = RANKS[1].name } }
	for i = 2, #RANKS do
		local at = math.floor(RANKS[i].share * max / RANK_STEP + 0.5) * RANK_STEP
		out[i] = { at = math.max(at, FIRST_RANK, out[i - 1].at + RANK_STEP), name = RANKS[i].name }
	end
	return out
end

-- The most points a ladder may stand on for its last rank to be in reach of
-- `max` points.
local function HighestLadder(max)
	return (max - RANK_STEP) / RANKS[#RANKS].share
end

A.DEFS, A.BY_ID, A.THEMES, A.THEME = DEFS, BY_ID, THEMES, THEME
A.BLESSINGS, A.GIVING_CLASSES = BLESSINGS, GIVING_CLASSES
A.Class, A.Arrange, A.Forget, A.CanDo, A.Hold = ClassToken, Arrange, Forget, CanDo, Hold
A.Learned, A.CanDoNow, A.Answering, A.Manners = Learned, Able, Answering, Manners
A.TierOf, A.PointsOf, A.Listed, A.Reachable = TierOf, PointsOf, Listed, Reachable
A.Ladder, A.HighestLadder = Ladder, HighestLadder
