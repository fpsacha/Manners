-- Manners: Pets -- options owned by the optional module.

local api = assert(MannersAPI, 'Manners is required')
local ns = assert(api:ModuleContext('pets'), 'Manners module API is missing')
local L = ns.L
local function S() return api:GetProfile().sources end

-- Each section's icon, as the core's (Options/Window/Layout.lua, SECTION_ICONS);
-- the companion's is the page's own.
local SECTION_ICONS = {
	["pet.care"] = "Interface\\Icons\\Ability_Hunter_MendPet",
	["pet.moments"] = "Interface\\Icons\\Spell_Nature_Regeneration",
	["pet.companion"] = "Interface\\Icons\\INV_Box_PetCarrier_01",
}

ns.WindowLayout.spans["pet.companion"] = true

local function AddBeastControls(args)
	local function NotHunter() return not (ns.Beast and ns.Beast.IsHunter()) end
	local function SelfOff() return S().self ~= true end
	local function AllOff() return ns.db.profile.beast.all == false end
	local function BondOff() return AllOff() or ns.db.profile.beast.bond ~= true end
	-- What goes by your pet's health, or yours, where the game keeps both from addons.
	local BY_HEALTH = { beastMend = true, beastComfort = true, beastSaved = true }
	local function Toggle(key, field, name, desc, order, hidden, disabled)
		if BY_HEALTH[key] then
			local text = desc
			desc = function()
				if not ns.Beast.HealthHidden() then return text end
				local why = L["In this version of the game your health and your pet's are hidden from addons, so this stays quiet."]
				return text and (text .. " " .. why) or why
			end
		end
		args[key] = {
			type = "toggle",
			name = name,
			desc = desc,
			order = order,
			width = "full",
			hidden = hidden or NotHunter,
			disabled = function() return AllOff() or (disabled ~= nil and disabled()) end,
			get = function() return ns.db.profile.beast[field] == true end,
			set = function(_, value)
				ns.db.profile.beast[field] = value == true
				ns.Guard("pet repaint", ns.Prompt.Refresh, ns.Prompt)
			end,
		}
	end

	-- The rows that fold the long runs of switches (Options/Window/Widgets.lua,
	-- KIND.submenu): the layout gives each its members and its master.
	local function Menu(key, title, order)
		args[key] = { type = "description", name = title, order = order, hidden = NotHunter }
	end
	Menu("beastCareMenu", L["Looking after it"], 15.9801)
	Menu("beastHintsMenu", L["Reminders in chat"], 15.9802)
	Menu("beastMomentsMenu", L["Which moments"], 15.9803)
	-- The master, built by hand: Toggle greys a row while it is off.
	args.beastAll = { type = "toggle", name = L["Everything for my pet"],
		desc = L["Off, Manners leaves your pet to you: no care, no moments, no hints and no Mend Pet button in a fight. Each switch below keeps its own setting for when this is on again."],
		order = 15.980, width = "full", hidden = NotHunter,
		get = function() return ns.db.profile.beast.all ~= false end,
		set = function(_, value)
			ns.db.profile.beast.all = value == true
			ns.Guard("pet repaint", ns.Prompt.Refresh, ns.Prompt)
			if ns.MendPet then ns.Guard("mend pet", ns.MendPet.Refresh, ns.MendPet) end
		end }
	Toggle("beastCall", "call", L["Call my pet when none is out"],
		L["Offers Call Pet when no pet is with you. Not in a fight, not while mounted, not in a city unless your own buffs are offered there, and not after you dismissed it yourself."],
		15.981, nil, SelfOff)
	Toggle("beastRevive", "revive", L["Revive my pet when it is dead"],
		L["Offers Revive Pet when your pet has died."], 15.982, nil, SelfOff)
	Toggle("beastFeed", "feed", L["Feed my pet when it is not happy"],
		L["Offers Feed Pet with a food it eats from your bags while it is not happy, and nothing once it is. Food that makes you Well Fed is kept for you."],
		15.983, function() return NotHunter() or not ns.Beast.Feeds() end, SelfOff)
	Toggle("beastMend", "mend", L["Mend my pet when it is hurt after a fight"],
		L["Offers Mend Pet when your pet is badly hurt and the fight is over."], 15.984, nil, SelfOff)
	-- The fight's own Mend Pet button (Modules/Combat/MendPet.lua) has its switch on
	-- Look, In a fight; the same switch sits here too, under the other Mend
	-- Pet one, where a hunter turning Mend Pet off looks for it.
	args.beastMendFight = { type = "toggle", name = L["Show a Mend Pet button in a fight when my pet is badly hurt"],
		desc = L["One of your fight cards, with its own key. It shows while your pet is under half health, in reach, and Mend Pet is ready. Where the game hides your pet's health, set Show the fight buttons to All fight."],
		order = 15.9841, width = "full",
		hidden = function() return not ns.MendPet or NotHunter() or not ns.Beast.KnowsMend() end,
		disabled = AllOff,
		get = function() return ns.db.profile.beast.fightMend ~= false end,
		set = function(_, value)
			ns.db.profile.beast.fightMend = value == true
			if ns.MendPet then ns.Guard("mend pet", ns.MendPet.Refresh, ns.MendPet) end
		end }
	-- The three hints are chat lines and nothing else (HunterPetHints.lua): no say
	-- while every Manners line is hidden.
	local function ChatHidden() return ns.db.profile.silentChat == true end
	Toggle("beastLeaveFood", "leaveFood", L["Tell me at a vendor when my pet is low on food"],
		L["At a vendor who sells a food your pet eats, a line in chat when your bags hold fewer than five meals for it. Each vendor is mentioned once a session. Manners never buys anything."],
		15.9844, function() return NotHunter() or not ns.Beast.Feeds() end, ChatHidden)
	Toggle("beastGrowl", "growl", L["Remind me about Growl in groups and alone"],
		L["A line in chat when Growl is on autocast in a dungeon or raid with a tank in your group (once a zone), or off while you are alone in the open world (once a session). Manners never changes it for you. Off by default: the game does not always say who the tank is."],
		15.9845, nil, ChatHidden)
	Toggle("beastTraining", "training", L["Tell me when my pet has training points to spend"],
		L["A line in chat when your pet has training points left unspent: once a session, and again when there are more, at most once in fifteen minutes."],
		15.9846, function() return NotHunter() or not ns.Beast.Trains() end, ChatHidden)
	Toggle("beastBond", "bond", L["Bond with my pet"],
		L["Now and then offers a moment with your pet: after a hard fight or a revive, at login, or on a quiet road. A press does an emote for it, and your target stays as it is. Never in a fight; letting it pass costs nothing."],
		15.985)
	args.beastPace = { type = "select", name = L["How often moments come with my pet"],
		desc = L["The least time between two moments with your pet: an hour, twenty minutes or ten. Before one on a quiet road: half an hour, a quarter of an hour or ten minutes."],
		order = 15.9851, hidden = function() return NotHunter() or BondOff() end, disabled = BondOff,
		values = { rarely = L["Rarely"], sometimes = L["Sometimes"], often = L["Often"] },
		sorting = { "rarely", "sometimes", "often" },
		get = function() return ns.db.profile.beast.pace end,
		set = function(_, value) ns.db.profile.beast.pace = value ns.Guard("pet repaint", ns.Prompt.Refresh, ns.Prompt) end }
	local function Moment(extra) return function() return NotHunter() or BondOff() or (extra ~= nil and extra()) end end
	local feeds = function() return not ns.Beast.Feeds() end
	local MOMENTS = {
		{ "beastPraise", "praise", L["After a hard fight or a boss: well done"] },
		{ "beastComfort", "comfort", L["After a fight your pet barely lived through: comfort"] },
		{ "beastWelcome", "welcome", L["After a revive: welcome back"] },
		{ "beastSorry", "sorry", L["After a revive, when your pet fell in a fight: say sorry"], L["Takes turns with welcome back when both are on; never both at once."] },
		{ "beastHello", "hello", L["At login: hello"] },
		{ "beastMorning", "morning", L["After a night at an inn: good morning"], L["With a line in chat at login that your pet slept by the fire."] },
		{ "beastRoad", "road", L["On a quiet road: a pat"] },
		{ "beastPlay", "play", L["On a quiet road: a game of fetch"], L["Takes turns with the pat when both are on."] },
		{ "beastShare", "share", L["When you sit down to eat: share your meal"], L["While your pet is not happy and a food your pet eats is in your bags: offered once your meal is over, so a press never stands you up."], feeds },
		{ "beastFamily", "family", L["A newly tamed pet: welcome to the family"], L["Right after Tame Beast. If the name is still the kind's (Wolf, Cat), the prompt suggests choosing one."] },
		{ "beastMissed", "missed", L["Back after three days or more apart"] },
		{ "beastSaved", "saved", L["When your pet saved you: thanks"], L["After a fight you ended alive below a fifth of your health, with your pet out from start to end."] },
		{ "beastGrown", "grown", function() return ns.Beast.Loyal() and L["When your pet grows: a level, or more loyalty"] or L["When your pet gains a level"] end },
		{ "beastAnniversary", "anniversary", L["Your days together: 7, 30, 100 and 365"] },
		{ "beastAnswer", "answer", L["My pet answers"], L["After the gesture, how your pet answers, by kind: a wolf wags, an owl hoots."] },
		{ "beastWords", "words", L["Say a line to my pet"], L["With In character on and lines going in /say, you also say a few words to your pet, the way your race would."] },
		{ "beastMilestones", "memory", L["Remember fights, pats and meals, with a line at milestones"], L["What Manners counts of each pet by name, and a line in chat at a milestone. Off, nothing is counted and nothing is said."] },
	}
	for i, row in ipairs(MOMENTS) do Toggle(row[1], row[2], row[3], row[4], 15.987 + i / 10000, Moment(row[5])) end
	args.beastMemory = {
		type = "description",
		order = 15.9899,
		hidden = function() return NotHunter() or BondOff() or ns.db.profile.beast.memory == false end,
		name = function()
			local lines = ns.Beast.MemoryLines()
			if #lines == 0 then return "|cff888888" .. L["No pet remembered yet."] .. "|r" end
			return "|cff888888" .. table.concat(lines, "\n") .. "|r"
		end,
	}
end



-- Moments with a companion pet, for every class (Companion.lua): only where the
-- client has a pet journal that says which one is out.
local function NoJournal()
	local journal = _G.C_PetJournal
	return not (ns.Beast.Companion.HasJournal and type(journal) == "table"
		and type(journal.GetSummonedPetGUID) == "function")
end

local function AddCompanionControls(args)
	local function Off() return ns.db.profile.beast.companion ~= true end
	local function Switch(key, field, name, desc, order)
		args[key] = { type = "toggle", name = name, desc = desc, order = order, width = "full",
			hidden = NoJournal, disabled = Off,
			get = function() return ns.db.profile.beast[field] ~= false end,
			set = function(_, value)
				ns.db.profile.beast[field] = value == true
				ns.Guard("companion repaint", ns.Prompt.Refresh, ns.Prompt)
			end }
	end
	args.beastCompanionPace = { type = "select", name = L["How often moments come with my companion"],
		desc = L["The least time between two moments with your companion: an hour, twenty minutes or ten. Before one on a quiet road: half an hour, a quarter of an hour or ten minutes."],
		order = 15.98981, hidden = NoJournal, disabled = Off,
		values = { rarely = L["Rarely"], sometimes = L["Sometimes"], often = L["Often"] },
		sorting = { "rarely", "sometimes", "often" },
		get = function() return ns.db.profile.beast.companionPace end,
		set = function(_, value) ns.db.profile.beast.companionPace = value end }
	args.beastCompanionMode = { type = "select", name = L["How a moment comes"],
		desc = L["On the prompt: the moment waits on your prompt and a press does it. By itself: Manners writes the gesture and its answer in /emote as the moment comes, with no press; the game lets only a press target your companion or speak in /say, so those are left out."],
		order = 15.989805, hidden = NoJournal, disabled = Off,
		values = { prompt = L["On the prompt"], auto = L["By itself"] },
		sorting = { "prompt", "auto" },
		get = function() return ns.db.profile.beast.companionMode == "auto" and "auto" or "prompt" end,
		set = function(_, value)
			ns.db.profile.beast.companionMode = value == "auto" and "auto" or nil
			ns.Guard("companion repaint", ns.Prompt.Refresh, ns.Prompt)
		end }
	Switch("beastCompanionHello", "companionHello", L["At login or when I call it: hello"], nil, 15.98982)
	Switch("beastCompanionPraise", "companionPraise", L["After a long fight: well done"],
		L["After a fight of 45 seconds or more, with your companion out from start to end."], 15.98983)
	Switch("beastCompanionRoad", "companionRoad", L["On a quiet road: a pat"], nil, 15.98984)
	Switch("beastCompanionPlay", "companionPlay", L["Standing still a while: we play"],
		L["After a minute or so standing still, not away, out of a fight."], 15.989841)
	Switch("beastCompanionLevel", "companionLevel", L["When I level up: we celebrate"], nil, 15.989842)
	Switch("beastCompanionHome", "companionHome", L["At an inn or a city: a cuddle"], nil, 15.989843)
	Switch("beastCompanionBack", "companionBack", L["Back from the dead: it waited for me"], nil, 15.989844)
	Switch("beastCompanionQuest", "companionQuest", L["A quest handed in: a treat"], nil, 15.989845)
	Switch("beastCompanionAnswer", "companionAnswer", L["My companion answers"],
		L["After the gesture, how your companion answers: it nuzzles closer, chirps, spins with joy."], 15.98985)
	Switch("beastCompanionWords", "companionWords", L["Say a line to my companion"],
		L["With In character on and lines going in /say, something sweet said to your companion with each moment."], 15.98986)
	args.beastCompanionMenu = { type = "description", name = L["Which moments"], order = 15.98979, hidden = NoJournal }
	args.beastCompanion = { type = "toggle", name = L["Moments with my companion"],
		desc = L["Now and then offers a moment with the companion pet that follows you: a pat on the road, a cuddle at the inn, a treat for a quest. A press does an emote for it, and your target stays as it is. Never in a fight; letting it pass costs nothing."],
		order = 15.9898, width = "full", hidden = NoJournal,
		get = function() return ns.db.profile.beast.companion == true end,
		set = function(_, value)
			ns.db.profile.beast.companion = value == true
			local companion = ns.Beast and ns.Beast.Companion
			if companion then ns.Guard("companion switch", value and companion.Resume or companion.Suspend) end
			ns.Guard("companion repaint", ns.Prompt.Refresh, ns.Prompt)
		end }
end

local COMPANION_MOMENTS = { "Hello", "Praise", "Road", "Play", "Level", "Home", "Back", "Quest" }
local function CompanionSection(hunter)
	local members = {}
	for _, key in ipairs(COMPANION_MOMENTS) do members[#members + 1] = "who.beastCompanion" .. key end
	local items = {
		{ composite = "cards", across = true, ids = { "who.beastCompanion" }, pictures = { "companion" }, most = 279,
			names = { L["Moments with my companion"] }, says = { L["Your character plays with it, praises it or greets it, out of a fight and now and then."] } },
		{ "who.beastCompanionMode", indent = true },
		{ "who.beastCompanionPace", indent = true },
		{ "who.beastCompanionMenu", indent = true, widget = "submenu", master = "who.beastCompanion", members = members },
	}
	for _, path in ipairs(members) do
		items[#items + 1] = { path, indent = 2, submenu = "who.beastCompanionMenu" }
	end
	items[#items + 1] = { "who.beastCompanionAnswer", indent = true }
	items[#items + 1] = { "who.beastCompanionWords", indent = true }
	return { key = "pet.companion", title = hunter and L["My companion"] or nil, icon = SECTION_ICONS["pet.companion"], items = items,
		under = "who.beastCompanion" }
end
-- What the moments are, to read while they are off (WidgetsCards.lua, KIND.glance).
local GLANCE = { Hello = "INV_Box_PetCarrier_01", Praise = "INV_Misc_PetBiscuit_01", Road = "Ability_Mount_RidingHorse",
	Play = "Ability_Hunter_BeastCall", Level = "Spell_Holy_SurgeOfLight", Home = "INV_Drink_04", Back = "Spell_Holy_Resurrection",
	Quest = "INV_Misc_Note_01" }
local function GlanceSection()
	local ids, icons = {}, {}
	for i, key in ipairs(COMPANION_MOMENTS) do ids[i], icons[i] = "who.beastCompanion" .. key, "Interface\\Icons\\" .. GLANCE[key] end
	return { key = "pet.glance", title = L["The moments"],
		shows = function() return ns.db.profile.beast.companion ~= true end,
		items = { { composite = "glance", again = true, ids = ids, icons = icons } } }
end
local COMPANION_SECTION = CompanionSection(ns.Beast ~= nil and ns.Beast.IsHunter())
-- The pieces under the switch, folded into it in the window (Layout.lua, parents).
local function CompanionParents(layout)
	for _, key in ipairs({ "Mode", "Pace", "Hello", "Praise", "Road", "Play", "Level", "Home", "Back", "Quest", "Answer", "Words" }) do
		layout.parents["who.beastCompanion" .. key] = "who.beastCompanion"
	end
	-- For most classes the one switch of the page: the simple view has it too.
	layout.simple.items["who.beastCompanion"] = true
end

-- What each moment's tooltip adds to its label: when it comes, what it does
-- (Options/Window/Widgets.lua, TipParagraphs).
local function AddCompanionTips(layout)
	layout.tips = layout.tips or {}
	for path, tip in pairs({
		["who.beastCompanionHello"] = { when = L["Ten seconds after you log in with it out, or as soon as you summon it."],
			what = L["You crouch beside it, or greet it with a soft whistle."] },
		["who.beastCompanionPraise"] = { when = L["A fight of 45 seconds or more ends with your companion out from start to end."],
			what = L["You tell it well done."] },
		["who.beastCompanionRoad"] = { when = L["Time on the move without a fight, out of towns and dungeons, not away: half an hour, a quarter of an hour or ten minutes, as How often moments come with my companion says."],
			what = L["A scratch behind the ears or a pat on the head."] },
		["who.beastCompanionPlay"] = { when = L["About a minute and a quarter standing still, not away, out of a fight."],
			what = L["A little game together."] },
		["who.beastCompanionLevel"] = { when = L["A few seconds after the level-up fanfare."],
			what = L["You celebrate together."] },
		["who.beastCompanionHome"] = { when = L["You reach an inn or a city after ten minutes or more away from one; walking in and out at its edge brings nothing."],
			what = L["You settle down by the fire with it."] },
		["who.beastCompanionBack"] = { when = L["A few seconds after you are alive again, however you came back."],
			what = L["A hug for the companion that waited the whole time."] },
		["who.beastCompanionQuest"] = { when = L["You hand in a quest."],
			what = L["You slip it a little treat from the reward."] },
	}) do layout.tips[path] = tip end
end

local function AddBeastTips(layout)
	layout.tips = layout.tips or {}
	for path, tip in pairs({
		["who.beastPraise"] = { when = L["A fight of 45 seconds or more, or a boss, ends with your pet alive."],
			what = L["/praise at your pet."] },
		["who.beastComfort"] = { when = L["A fight ends with your pet under a quarter of its health."],
			what = L["You kneel and comfort it."] },
		["who.beastWelcome"] = { when = L["Revive Pet brings your pet back."],
			what = L["You welcome it home."] },
		["who.beastHello"] = { when = L["A few seconds after you log in with your pet out."],
			what = L["/greet at your pet."] },
		["who.beastRoad"] = { when = L["Time on the move without a fight, out of towns and dungeons: half an hour, a quarter of an hour or ten minutes, as How often moments come with my pet says."],
			what = L["/pet, a scratch behind the ears."] },
		["who.beastMissed"] = { when = L["Your pet comes out after three days or more without it."],
			what = L["/hug; you hold it close after the days apart."] },
		["who.beastGrown"] = { when = L["Your pet gains a level or its loyalty rises."],
			what = L["You mark it together."] },
		["who.beastAnniversary"] = { when = L["7, 30, 100 and 365 days after Manners first met this pet, on the calendar."],
			what = L["/cuddle and a quiet moment together."] },
	}) do layout.tips[path] = tip end
end

-- Rows inside a submenu: indented, and named for the row that opens it.
local function Under(items, menu, paths, indent)
	for _, path in ipairs(paths) do items[#items + 1] = { path, indent = indent or true, submenu = menu } end
end

local CARE = { "who.beastCall", "who.beastRevive", "who.beastFeed", "who.beastMend", "who.beastMendFight" }
local HINTS = { "who.beastLeaveFood", "who.beastGrowl", "who.beastTraining" }
local MOMENTS = { "who.beastPraise", "who.beastComfort", "who.beastWelcome", "who.beastSorry", "who.beastHello",
	"who.beastMorning", "who.beastRoad", "who.beastPlay", "who.beastShare", "who.beastFamily", "who.beastMissed",
	"who.beastSaved", "who.beastGrown", "who.beastAnniversary" }

-- My pet: the switch for everything, and the two folded runs under it.
local function CareItems()
	local items = { "who.beastAll",
		{ "who.beastCareMenu", widget = "submenu", master = "who.beastAll", members = CARE } }
	Under(items, "who.beastCareMenu", CARE)
	items[#items + 1] = { "who.beastHintsMenu", widget = "submenu", master = "who.beastAll", members = HINTS }
	Under(items, "who.beastHintsMenu", HINTS)
	return items
end

-- Moments with my pet, arranged as My companion's are: the switch, how often,
-- which, then what goes with each. The switch stays, greyed, while everything
-- for the pet is off (Layout.lua, offNotes, names the one to turn on).
local function MomentItems()
	local items = { "who.beastBond", { "who.beastPace", indent = true },
		{ "who.beastMomentsMenu", indent = true, widget = "submenu", master = "who.beastBond", members = MOMENTS } }
	Under(items, "who.beastMomentsMenu", MOMENTS, 2)
	for _, path in ipairs({ "who.beastAnswer", "who.beastWords", "who.beastMilestones" }) do
		items[#items + 1] = { path, indent = true }
	end
	items[#items + 1] = { "who.beastMemory", indent = 2 }
	return items
end

	if ns.Beast and not ns.Beast.IsHunter() and not NoJournal() then
		api:RegisterOptionsExtension("who", function(_, args) AddCompanionControls(args) end)
		api:RegisterOptionsPage("pet", function()
			return { type = "group", name = L["My companion"], args = {} }
		end, {
			title = L["My companion"],
			blurb = L["Now and then, a moment with the companion pet that follows you."],
			icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
			sections = { COMPANION_SECTION, GlanceSection() },
		}, "modules")
		-- One switch on the page, the moments'; the module's is on All extras.
		ns.WindowLayout.modules.pet.part = true
		ns.WindowLayout.keywords["who.beastCompanion"] = L["companion pet critter emote moment"]
		CompanionParents(ns.WindowLayout)
		AddCompanionTips(ns.WindowLayout)
	elseif ns.Beast and not ns.Beast.IsHunter() then
		-- The core's own page, with the module's switch and nothing under it: it says why.
		ns.WindowLayout.pages.pet.blurb = L["For hunters: it looks after their pet. Your class has nothing to set here."]
	end

	if ns.Beast and ns.Beast.IsHunter() then
		api:RegisterOptionsExtension("who", function(_, args)
			AddBeastControls(args)
			AddCompanionControls(args)
		end)
		local layout = {
			title = L["Pets"],
			blurb = L["Looking after your pet, and the moments you share with it."],
			icon = "Interface\\Icons\\INV_Box_PetCarrier_01",
			sections = {
				{ key = "pet.care", title = L["My pet"], icon = SECTION_ICONS["pet.care"], items = CareItems() },
				{ key = "pet.moments", title = L["Moments with my pet"], icon = SECTION_ICONS["pet.moments"], items = MomentItems() },
				COMPANION_SECTION,
			},
		}
		api:RegisterOptionsPage("pet", function()
			return { type = "group", name = L["My pet"], args = {} }
		end, layout, "modules")
		local coreLayout = ns.WindowLayout
		-- The simple view has a hunter's two switches, care and the bond with your pet.
		coreLayout.simple.items["who.beastAll"] = true
		coreLayout.simple.items["who.beastBond"] = true
		local parents = coreLayout.parents
		for _, key in ipairs({ "Call", "Revive", "Feed", "Mend", "MendFight", "LeaveFood", "Growl", "Training", "Bond" }) do
			parents["who.beast" .. key] = "who.beastAll"
		end
		parents["who.beastPace"] = "who.beastBond"
		for _, key in ipairs({ "Praise", "Comfort", "Welcome", "Sorry", "Hello", "Morning", "Road", "Play",
			"Share", "Family", "Missed", "Saved", "Grown", "Anniversary", "Answer", "Words", "Milestones" }) do
			parents["who.beast" .. key] = "who.beastBond"
		end
		parents["who.beastMemory"] = "who.beastMilestones"
		coreLayout.parentsIf["who.beastShare"] = function() return ns.Beast.Feeds() end
		coreLayout.parentsIf["who.beastMendFight"] = function() return ns.Beast.KnowsMend() end
		coreLayout.parentsIf["who.beastLeaveFood"] = function() return ns.Beast.Feeds() end
		coreLayout.parentsIf["who.beastTraining"] = function() return ns.Beast.Trains() end
		coreLayout.keywords["who.beastAll"] = L["hunter pet everything all off"]
		coreLayout.keywords["who.beastCall"] = L["hunter pet call summon"]
		coreLayout.keywords["who.beastRevive"] = L["hunter pet revive dead"]
		coreLayout.keywords["who.beastFeed"] = L["hunter pet feed food happy"]
		coreLayout.keywords["who.beastMend"] = L["hunter pet mend heal"]
		coreLayout.keywords["who.beastMendFight"] = L["hunter pet mend fight button key"]
		coreLayout.keywords["who.beastBond"] = L["hunter pet bond emote memory"]
		coreLayout.keywords["who.beastPace"] = L["hunter pet moments often rarely"]
		-- Why a hint is greyed, while it is the hidden chat that greys it; with
		-- everything for the pet off, the sub-menu speaks for them.
		for _, path in ipairs(HINTS) do
			coreLayout.offNotes[path] = function()
				local db = ns.db.profile
				if db.silentChat ~= true or db.beast.all == false then return nil end
				return L["Off while %s is on."]:format("|cffffd100" .. L["Hide all Manners messages in my chat window"] .. "|r")
			end
		end
		coreLayout.keywords["who.beastLeaveFood"] = L["hunter pet vendor food buy"]
		coreLayout.keywords["who.beastGrowl"] = L["hunter pet growl autocast tank"]
		coreLayout.keywords["who.beastTraining"] = L["hunter pet training points"]
		coreLayout.keywords["appearance.mendInFight"] = L["hunter pet mend fight button key"]
		coreLayout.keywords["who.beastCompanion"] = L["companion pet critter emote moment"]
		CompanionParents(coreLayout)
		AddCompanionTips(coreLayout)
		AddBeastTips(coreLayout)
	end
