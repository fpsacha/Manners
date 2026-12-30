-- The third pass over Pets (Modules/Pets/): what the pet is fed, what the game's
-- refusals teach, the moments that stand only in the list, the names that come
-- late or change, the night at the inn, and the page the module draws.
--
-- Every scenario name starts with "third-pets:" so the mutations in
-- tests/mutations/third-pets.py can name the one that has to catch them.

local dir, H = ...
local fail, load, freshPrompt, pressButton, findOption = H.fail, H.load, H.freshPrompt, H.pressButton, H.findOption

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local TOUCHED = { "UnitExists", "UnitIsDead", "UnitName", "UnitHealth", "UnitHealthMax", "UnitCreatureFamily",
	"GetPetHappiness", "C_PetInfo", "UnitAffectingCombat", "GetUnitSpeed", "UnitIsAFK", "IsResting", "C_Container",
	"GetPetFoodTypes", "IsInInstance", "GetGameMessageInfo", "C_Spell", "UnitLevel", "UNKNOWNOBJECT", "C_Item",
	"GetItemInfoInstant", "GetItemSpell", "IsEncounterInProgress", "C_InstanceEncounter", "C_PetJournal",
	"GetMerchantNumItems", "GetMerchantItemID", "GetMerchantItemLink" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

-- What the mock's own metatable answers for a name it builds on demand.
local function base(key)
	local meta = getmetatable(_G)
	local index = meta and meta.__index
	if type(index) == "function" then return index(_G, key) end
	return nil
end

local NAMES = { [883] = "Call Pet", [982] = "Revive Pet", [136] = "Mend Pet", [6991] = "Feed Pet", [433] = "Food" }
local HUNTER = { [883] = true, [982] = true, [136] = true, [6991] = true }

-- The hunter's pet, the companion (`critter`) and the player, which every
-- client call below answers from.
local P
local function world()
	P = { exists = true, dead = false, name = "Humar", health = 100, level = 60, happy = 3, diets = { "Meat", "Fish" },
		bags = {}, counts = {}, class = {}, edible = {}, merchant = {}, eatsAll = nil,
		speed = 0, afk = false, resting = false, encounter = false,
		journal = true, critter = "BattlePet-0-0001", custom = nil, species = "Panda Cub" }
end

local function install()
	local exists, named, level = original.UnitExists, original.UnitName, original.UnitLevel
	rawset(_G, "UnitExists", function(u) if u == "pet" then return P.exists end return exists(u) end)
	rawset(_G, "UnitIsDead", function(u) return u == "pet" and P.exists and P.dead end)
	rawset(_G, "UnitName", function(u) if u == "pet" then return P.exists and P.name or nil end return named(u) end)
	rawset(_G, "UnitHealth", function(u) if u == "pet" then return P.exists and not P.dead and P.health or 0 end return 100 end)
	rawset(_G, "UnitHealthMax", function() return 100 end)
	rawset(_G, "UnitCreatureFamily", function(u) if u == "pet" and P.exists then return "Wolf", 1 end return nil end)
	rawset(_G, "UnitLevel", function(u) if u == "pet" then return P.level end return level(u) end)
	rawset(_G, "GetPetHappiness", function() return P.happy end)
	rawset(_G, "UnitAffectingCombat", function() return false end)
	rawset(_G, "GetUnitSpeed", function() return P.speed end)
	rawset(_G, "UnitIsAFK", function() return P.afk end)
	rawset(_G, "IsResting", function() return P.resting end)
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "GetPetFoodTypes", function() return unpack(P.diets) end)
	rawset(_G, "UNKNOWNOBJECT", "Unknown")
	-- The clients name no message type for most refusals: the words are read.
	rawset(_G, "GetGameMessageInfo", function() return nil end)
	-- The two old globals are shims behind loadDeprecationFallbacks: with the
	-- setting off, only the namespaced calls are there.
	rawset(_G, "IsEncounterInProgress", nil)
	rawset(_G, "C_InstanceEncounter", { IsEncounterInProgress = function() return P.encounter end })
	rawset(_G, "GetItemInfoInstant", nil)
	rawset(_G, "GetItemSpell", nil)
	rawset(_G, "C_Item", setmetatable({
		GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, P.class[id] or 0, 0 end,
		GetItemSpell = function(id) return P.edible[id] and "Food" or nil end,
	}, { __index = base("C_Item") }))
	rawset(_G, "C_Container", {
		GetContainerNumSlots = function(bag) return bag == 0 and #P.bags or 0 end,
		GetContainerItemID = function(bag, slot) return bag == 0 and P.bags[slot] or nil end,
		GetContainerItemInfo = function(bag, slot)
			local id = bag == 0 and P.bags[slot]
			return id and { itemID = id, stackCount = P.counts[slot] or 1 } or nil
		end,
	})
	if P.eatsAll then
		rawset(_G, "C_PetInfo", setmetatable({ CanPetEatItem = function() return true end },
			{ __index = original.C_PetInfo or base("C_PetInfo") }))
	end
	rawset(_G, "GetMerchantNumItems", function() return #P.merchant end)
	rawset(_G, "GetMerchantItemID", function(i) return P.merchant[i] end)
	rawset(_G, "GetMerchantItemLink", function(i) return "[Item " .. tostring(P.merchant[i]) .. "]" end)
	local spell = base("C_Spell")
	rawset(_G, "C_Spell", setmetatable({
		GetSpellName = function(id) return NAMES[id] or (spell and spell.GetSpellName(id)) end,
	}, { __index = spell }))
	rawset(_G, "C_PetJournal", P.journal and {
		GetSummonedPetGUID = function() return P.critter end,
		GetPetInfoByPetID = function(guid)
			if guid ~= P.critter then return nil end
			return 1, P.custom, 1, 0, 0, 0, false, P.species, 132599
		end,
		GetNumPets = function() return 1, 1 end,
	} or nil)
end

local function restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
end

-- A client named, or the one the run is for. Another class than the hunter is
-- here for its companion, which only a client with a pet journal has: Forever.
local function setup(opts)
	local client = opts.flavour or (opts.class and "camelot")
	if client then Mock.setFlavour(client) end
	Mock.class = opts.class or "HUNTER"
	if Mock.class == "HUNTER" then Mock.knownSpells = HUNTER end
end

local random = math.random

-- One session. opts: flavour, class, world(P), people (the nameplates about).
local function with(scenario, opts, body)
	Mock.reset()
	setup(opts)
	world()
	if opts.world then opts.world(P) end
	local undo = opts.people and H.strangers(opts.people)
	if undo then original.UnitExists, original.UnitName = UnitExists, UnitName end
	install()
	-- The gestures and the lines are picked at random: the first of each here.
	math.random = function(n) if n then return 1 end return 0.5 end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		ns.KeyNudge = nil
		freshPrompt(ns, scenario)
		Mock.timers = {}
		Mock.printed = {}
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	math.random = random
	restore()
	if undo then
		undo()
		original.UnitExists, original.UnitName = rawget(_G, "UnitExists"), rawget(_G, "UnitName")
	end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The next session on the same saved file, `seconds` later.
local function relog(scenario, opts, seconds)
	local sv, now, epoch = Mock.sv, Mock.now, Mock.epoch
	Mock.reset()
	Mock.sv, Mock.now, Mock.epoch = sv, now + seconds, epoch + seconds
	setup(opts)
	install()
	local ns = load(scenario)
	if not ns then return nil end
	ns.KeyNudge = nil
	freshPrompt(ns, scenario)
	Mock.timers = {}
	Mock.printed = {}
	return ns
end

local function said() return table.concat(Mock.printed, "\n") end
local function event(name, ...) return Mock.frameEvent(name, ...) end

-- The pet's entries in a queue built now, by kind ("call", "bond", ...).
local function pets(ns)
	local out = {}
	for _, e in ipairs(ns.BuildQueue() or {}) do
		if type(e) == "table" and e.care then out[e.care] = e end
		if type(e) == "table" and e.bond then out[e.companion and "companion" or "bond"] = e end
	end
	return out
end

local function dump(ns)
	local out = {}
	for _, e in ipairs(ns.BuildQueue() or {}) do
		out[#out + 1] = ("%s/%s"):format(tostring(e.name), tostring(e.care or e.bond or e.reason))
	end
	return "[" .. table.concat(out, ", ") .. "]"
end

local function armed(ns)
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	return tostring(ns.Prompt:GetButton():GetAttribute("macrotext1"))
end

local function press(ns, button)
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	return pressButton(ns, button)
end

local function petGone(ns)
	ns.BuildQueue()
	P.exists = false
	event("UNIT_PET", "player")
	Mock.advance(5)
end

local function fight(seconds)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(seconds)
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
end

-- How many trail lines hold `text`.
local function trailed(ns, text)
	local n = 0
	for _, row in ipairs(ns.db.char.trail or {}) do
		if tostring(row.text):find(text, 1, true) then n = n + 1 end
	end
	return n
end

-- ------------------------------------------------------------------ the food
-- Classes by the client's own Item table (1.15.9.71313, wago.tools): Chillwind
-- Meat and the Speckled Tastyfish are quest items, Stonescale Eel a reagent.
local CHILLWIND, TASTYFISH, EEL, QUAIL, JERKY = 12623, 19807, 13422, 8952, 117

do
	local scenario = "third-pets: a quest item is never the pet's food"
	for _, client in ipairs({ "vanilla", "camelot" }) do
		with(scenario, { flavour = client, world = function(p)
			p.happy, p.bags, p.eatsAll = 2, { CHILLWIND, TASTYFISH }, client == "camelot"
			p.class = { [CHILLWIND] = 12, [TASTYFISH] = 12 }
		end }, function(ns)
			local feed = pets(ns).feed
			if feed then fail(scenario, client .. ": the pet is fed " .. tostring(feed.item)) end
			-- Nor by a press that once worked.
			ns.db.global.beastFood = { ["1"] = { [CHILLWIND] = true } }
			Mock.advance(6)
			feed = pets(ns).feed
			if feed then fail(scenario, client .. ": learned, the pet is fed " .. tostring(feed.item)) end
			P.bags = { CHILLWIND, QUAIL }
			Mock.advance(6)
			feed = pets(ns).feed
			if not (feed and feed.item == QUAIL) then
				fail(scenario, client .. ": with quail in the bags the pet is fed " .. tostring(feed and feed.item))
			end
			-- Ten of them are no meals: the vendor's line still comes.
			P.bags, P.counts, P.merchant = { CHILLWIND }, { 10 }, { JERKY }
			event("MERCHANT_SHOW")
			Mock.runTimers(0.4)
			if not said():find(ns.L["%s has nothing to eat: this vendor sells %s."]:format("Humar", "[Item 117]"), 1, true) then
				fail(scenario, client .. ": quest meat counts as meals: " .. said())
			end
		end)
	end
	-- An item the table does not know, whose use is Food: by its class too.
	with(scenario, { flavour = "vanilla", world = function(p)
		p.happy, p.bags, p.edible, p.class = 2, { 999001 }, { [999001] = true }, { [999001] = 12 }
	end }, function(ns)
		local feed = pets(ns).feed
		if feed then fail(scenario, "a quest food the table does not know is tried on the pet: " .. tostring(feed.item)) end
	end)
end

do
	local scenario = "third-pets: a reagent waits for the food that is only food"
	for _, client in ipairs({ "vanilla", "camelot" }) do
		with(scenario, { flavour = client, world = function(p)
			p.happy, p.bags, p.eatsAll = 2, { QUAIL, EEL }, client == "camelot"
			p.class = { [EEL] = client == "camelot" and 7 or 5 }
		end }, function(ns)
			local feed = pets(ns).feed
			if not (feed and feed.item == QUAIL) then
				fail(scenario, client .. ": the pet is fed " .. tostring(feed and feed.item) .. ", with quail in the bags")
			end
			-- Food far under the pet's level is refused by the game: the eel then.
			P.bags = { JERKY, EEL }
			Mock.advance(6)
			feed = pets(ns).feed
			if not (feed and feed.item == EEL) then
				fail(scenario, client .. ": with only food too low for it, the pet is fed " .. tostring(feed and feed.item))
			end
		end)
	end
end

-- ------------------------------------------------------------------ refusals
do
	local scenario = "third-pets: no pet to summon ends the asking"
	local NONE = "You do not have a pet to summon"
	with(scenario, {}, function(ns)
		petGone(ns)
		if not pets(ns).call then fail(scenario, "SKIPPED -- no Call: " .. dump(ns)) return end
		press(ns)
		rawset(_G, "PETTAME_NOPETAVAILABLE", NONE)
		event("UNIT_SPELLCAST_FAILED", "player", "Cast-1", 883)
		event("UI_ERROR_MESSAGE", 1, NONE)
		rawset(_G, "PETTAME_NOPETAVAILABLE", nil)
		Mock.advance(30)
		if pets(ns).call then fail(scenario, "Call is offered again after the game said there is no pet to summon") end
		P.exists = true
		event("UNIT_PET", "player")
		petGone(ns)
		if not pets(ns).call then fail(scenario, "Call never comes back once a pet was out again") end
	end)
end

do
	local scenario = "third-pets: a revive refused for want of a pet is not asked again"
	with(scenario, {}, function(ns)
		ns.BuildQueue()
		P.dead = true
		event("UNIT_PET", "player")
		petGone(ns)
		if not pets(ns).revive then fail(scenario, "SKIPPED -- no Revive: " .. dump(ns)) return end
		press(ns)
		rawset(_G, "ERR_NO_PET", "You don't have a pet!")
		event("UNIT_SPELLCAST_FAILED", "player", "Cast-1", 982)
		event("UI_ERROR_MESSAGE", 1, "You don't have a pet!")
		Mock.advance(4)
		local list = pets(ns)
		if list.revive then fail(scenario, "Revive is offered again after the game said there is no pet") end
		-- Call settles which it is: the game names a pet that is dead after all.
		if not list.call then fail(scenario, "nothing asks the game whether there is a pet at all: " .. dump(ns)) return end
		press(ns)
		event("UNIT_SPELLCAST_FAILED", "player", "Cast-2", 883)
		event("UI_ERROR_MESSAGE", 1, "You don't have a pet!")
		rawset(_G, "ERR_NO_PET", nil)
		Mock.advance(30)
		list = pets(ns)
		if list.call or list.revive then fail(scenario, "with no pet left the asking goes on: " .. dump(ns)) end
	end)
end

-- ------------------------------------------------------------------ the list
-- The list under the prompt, three names, each a button; the first row's moment.
local function listed(ns)
	local p = ns.db.profile.prompt
	p.showQueue, p.queueRows, p.clickRows = true, 3, true
	ns.Prompt:ApplyStyle()
	ns.addon:Tick()
end

-- A click on the row that names the moment: PreClick arms it, the client runs
-- its macro, PostClick files the press. Answers the macro, nil with no such row.
local function clickRow(ns, name, which)
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	for _, row in ipairs(ns.Prompt:Regions().rowButtons or {}) do
		local on = row.mannersRow
		if on and on.name == name and row:IsVisible() then
			which = which or "LeftButton"
			row.scripts.PreClick(row, which, true)
			local ran = which == "LeftButton" and row:GetAttribute("macrotext1") or nil
			row.scripts.PostClick(row, which, true)
			return ran or which
		end
	end
	return nil
end

do
	local scenario = "third-pets: a dropped Mend cannot use the hold ahead of Feed"
	with(scenario, { flavour = "vanilla", world = function(p)
		p.health, p.happy, p.bags = 30, 2, { QUAIL }
	end }, function(ns)
		ns.Prompt:Refresh()
		local shown = ns.Prompt:Showing()
		if not (shown and shown.care == "mend") then fail(scenario, "Mend was not shown: " .. dump(ns)) return end
		ns.db.profile.beast.mend = false
		local list = pets(ns)
		if list.mend or not list.feed then fail(scenario, "Feed did not replace Mend: " .. dump(ns)) return end
		local ran = pressButton(ns)
		if ran then fail(scenario, "the held Mend ran " .. ran) end
	end)
end

for _, case in ipairs({
	{ "third-pets: the prompt does not substitute another food", false },
	{ "third-pets: a list row does not substitute another food", true },
}) do
	local scenario, row = case[1], case[2]
	with(scenario, { flavour = "vanilla", world = function(p)
		p.health, p.happy, p.bags = row and 30 or 100, 2, { QUAIL }
	end }, function(ns)
		-- A held Mend leaves Feed on the first row.
		if row then
			listed(ns)
			ns.Prompt:Refresh()
			ns.db.profile.beast.mend = false
		end
		ns.Prompt:Refresh()
		local button = row and ns.Prompt:Regions().rowButtons[1] or ns.Prompt:GetButton()
		local shown = row and button.mannersRow and button.mannersRow.entry or ns.Prompt:Showing()
		if not (shown and shown.item == QUAIL and button:IsVisible()) then
			fail(scenario, "no quail on the button: " .. dump(ns))
			return
		end
		P.bags = { EEL }
		Mock.advance(6)
		local feed = pets(ns).feed
		if not (feed and feed.item == EEL) then fail(scenario, "no replacement food: " .. dump(ns)) return end
		button.scripts.PreClick(button, "LeftButton", true)
		local ran = button:GetAttribute("macrotext1")
		button.scripts.PostClick(button, "LeftButton", true)
		if ran then fail(scenario, "a press for quail ran " .. ran) end
		Mock.advance(2)
		ns.Prompt:Refresh()
		if pressButton(ns) ~= "/cast Feed Pet\n/use item:" .. EEL then fail(scenario, "the new offer did not feed the pet") end
	end)
end

do
	local scenario = "third-pets: a moment pressed or let go in the list is gone for its gap"
	for _, which in ipairs({ "LeftButton", "RightButton" }) do
		with(scenario, { world = function(p) p.health = 30 end }, function(ns)
			listed(ns)
			fight(5)
			Mock.advance(901)
			P.speed = 7
			local list = pets(ns)
			if not (list.mend and list.bond and list.bond.bond == "road") then
				fail(scenario, "SKIPPED -- not Mend and a pat: " .. dump(ns))
				return
			end
			if not clickRow(ns, "?pet:bond", which) then fail(scenario, "SKIPPED -- no row for the pat") return end
			Mock.advance(1)
			if pets(ns).bond then fail(scenario, which .. ": the moment is back at the next scan: " .. dump(ns)) end
			Mock.advance(905)
			if pets(ns).bond then fail(scenario, which .. ": a moment inside twenty minutes: " .. dump(ns)) end
			Mock.advance(400)
			if not pets(ns).bond then fail(scenario, which .. ": no moment twenty minutes on: " .. dump(ns)) end
		end)
	end
end

do
	local scenario = "third-pets: a pat that lapsed unseen waits for a quiet stretch of its own"
	with(scenario, { world = function(p) p.health = 30 end }, function(ns)
		fight(5)
		Mock.advance(901)
		P.speed = 7
		if not pets(ns).bond then fail(scenario, "SKIPPED -- no pat: " .. dump(ns)) return end
		for _ = 1, 20 do Mock.advance(15) ns.BuildQueue() end
		local told = trailed(ns, "a moment with the pet: ")
		if told ~= 1 then fail(scenario, told .. " moments in five minutes, none of them seen") end
		if ns.db.char.beastBondAt ~= nil then fail(scenario, "a pat nobody saw spent the gap") end
		Mock.advance(901)
		if not pets(ns).bond then fail(scenario, "no pat after another quiet stretch: " .. dump(ns)) end
	end)
end

local PEOPLE = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bert", "Beside" } }

do
	local scenario = "third-pets: a companion's moment pressed or let go in the list is gone for its gap"
	for _, which in ipairs({ "LeftButton", "RightButton" }) do
		with(scenario, { class = "MAGE", people = PEOPLE }, function(ns)
			findOption(ns.optionsTable, "beastCompanion").set(nil, true)
			listed(ns)
			fight(5)
			Mock.advance(901)
			P.speed = 7
			local moment = pets(ns).companion
			if not (moment and moment.bond == "road") then fail(scenario, "SKIPPED -- no pat: " .. dump(ns)) return end
			local ran = clickRow(ns, "?pet:companion", which)
			if not ran then fail(scenario, "SKIPPED -- no row for the pat: " .. dump(ns)) return end
			Mock.advance(1)
			if pets(ns).companion then fail(scenario, which .. ": the moment is back at the next scan: " .. dump(ns)) end
			Mock.advance(905)
			if pets(ns).companion then fail(scenario, which .. ": a moment inside twenty minutes: " .. dump(ns)) end
			Mock.advance(400)
			if not pets(ns).companion then fail(scenario, which .. ": no moment twenty minutes on: " .. dump(ns)) end
		end)
	end
end

do
	local scenario = "third-pets: a companion's pat or game that lapsed unseen is not asked again at once"
	-- By itself, standing still, and no key pressed for ten minutes.
	with(scenario, { class = "ROGUE" }, function(ns)
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		ns.db.profile.beast.companionMode = "auto"
		for _ = 1, 60 do Mock.advance(10) ns.BuildQueue() end
		local told = trailed(ns, "a moment with the companion: play")
		if told ~= 1 then fail(scenario, told .. " games in ten minutes, no key pressed") end
		-- What happens is still told: a quest handed in.
		event("QUEST_TURNED_IN")
		if ns.Beast.Companion.State().moment ~= "quest" then fail(scenario, "a quest brings no treat after a game that lapsed") end
	end)
	-- On the prompt, behind somebody else, on the road.
	with(scenario, { class = "MAGE", people = PEOPLE }, function(ns)
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(5)
		Mock.advance(901)
		P.speed = 7
		for _ = 1, 40 do Mock.advance(15) ns.BuildQueue() end
		local told = trailed(ns, "a moment with the companion: ")
		if told ~= 1 then fail(scenario, told .. " moments in ten minutes on the road, none of them seen") end
		if ns.db.char.companionBondAt ~= nil then fail(scenario, "a pat nobody saw spent the gap") end
		Mock.advance(700)
		if not pets(ns).companion then fail(scenario, "no pat twenty minutes after the one that lapsed: " .. dump(ns)) end
	end)
end

-- ------------------------------------------------------------------ the voice
do
	local scenario = "third-pets: a companion's line goes by its own switch, not by a hunter's"
	with(scenario, { class = "ROGUE" }, function(ns)
		local beast, speech = ns.db.profile.beast, ns.db.profile.speech
		speech.enabled, speech.channel, speech.presetChoice = true, "SAY", "incharacter"
		speech.phrases = ns.InCharacter.Examples(nil, "Alliance", "ROGUE")
		if not ns.InCharacter.Active(speech) then fail(scenario, "SKIPPED -- In character is not on") return end
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		beast.all, beast.words = false, false
		fight(50)
		local entry = pets(ns).companion
		if not entry then fail(scenario, "SKIPPED -- no moment: " .. dump(ns)) return end
		local macro = armed(ns)
		if not macro:find("\n/say ", 1, true) then
			fail(scenario, "with the hunter's switches off the companion says nothing: |" .. macro .. "|")
		end
		local summary = table.concat(ns.Prompt:ClickSummary(entry), "\n")
		if not summary:find(ns.L["Says: |cffffffff%s|r"]:match("^[^|]+"), 1, true) then
			fail(scenario, "the tooltip leaves the line out: " .. summary)
		end
		beast.all, beast.words, beast.companionWords = true, true, false
		macro = armed(ns)
		if macro:find("/say", 1, true) then fail(scenario, "a line with its own switch off: |" .. macro .. "|") end
	end)
end

-- ------------------------------------------------------------------ names
do
	local scenario = "third-pets: a pet whose name comes a moment late is met all the same"
	with(scenario, { world = function(p) p.exists = false end }, function(ns)
		ns.BuildQueue()
		event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1515)
		P.exists, P.name = true, "Unknown"
		event("UNIT_PET", "player")
		Mock.advance(3)
		P.name = "Wolf"
		local bond = pets(ns).bond
		if not (bond and bond.bond == "family") then fail(scenario, "no welcome to the family: " .. dump(ns)) end
	end)
	-- Read again while it is out, or renamed, it is no new pet.
	with(scenario, {}, function(ns)
		ns.BuildQueue()
		ns.db.char.beasts.Humar.seen = time() - 4 * 86400
		Mock.advance(3)
		if pets(ns).bond then fail(scenario, "a pet that never left was missed: " .. dump(ns)) end
	end)
	-- At a login: the greeting waits for the name, and is not spent without it.
	with(scenario, {}, function(ns)
		ns.BuildQueue()
		ns.db.char.beastNight = { name = "Humar", at = time() }
		local again = relog(scenario, {}, 5 * 3600)
		if not again then return end
		event("PLAYER_ENTERING_WORLD", true, false)
		P.name = "Unknown"
		event("UNIT_PET", "player")
		P.name = "Humar"
		Mock.runTimers(11)
		local bond = pets(again).bond
		if not (bond and bond.bond == "morning") then fail(scenario, "no good morning for a name that came late: " .. dump(again)) end
	end)
end

do
	local scenario = "third-pets: a pet called after the login is greeted once its name is known"
	-- Seconds from the login to the call (0: it is out already) and to the name,
	-- whether a night at the inn was kept, and what the pet is greeted with.
	for _, case in ipairs({
		{ 31, 32, false, "hello" }, { 11, 12, true, "morning" }, { 0, 14, true, "morning" },
		{ 31, 31, false, "hello" }, { 130, 131, false, nil },
	}) do
		local call, name, night, want = case[1], case[2], case[3], case[4]
		with(scenario, {}, function(ns)
			ns.BuildQueue()
			if night then ns.db.char.beastNight = { name = "Humar", at = time() } end
			P.exists, P.name = call == 0, "Unknown"
			local again = relog(scenario, {}, 5 * 3600)
			if not again then return end
			event("PLAYER_ENTERING_WORLD", true, false)
			again.BuildQueue()
			-- The client's own look ten seconds in finds no pet, or no name.
			Mock.runTimers(11)
			if pets(again).bond then fail(scenario, "SKIPPED -- greeted before it was called: " .. dump(again)) return end
			Mock.advance(math.max(0, call - 11))
			P.exists = true
			if name == call then P.name = "Humar" end
			event("UNIT_PET", "player")
			again.BuildQueue()
			Mock.advance(name - math.max(call, 11))
			P.name = "Humar"
			Mock.advance(2)
			local bond = pets(again).bond
			if (bond and bond.bond) ~= want then
				fail(scenario, ("called %d s after the login, named at %d s: %s, not %s"):format(call, name,
					tostring(bond and bond.bond), tostring(want)))
			end
		end)
	end
	-- Out and named as the world comes up, it is greeted once that has settled.
	with(scenario, { world = function(p) p.exists = false end }, function(ns)
		event("PLAYER_ENTERING_WORLD", true, false)
		P.exists = true
		event("UNIT_PET", "player")
		Mock.advance(3)
		if pets(ns).bond then fail(scenario, "a greeting while the world still comes up: " .. dump(ns)) end
		Mock.runTimers(8)
		local bond = pets(ns).bond
		if not (bond and bond.bond == "hello") then fail(scenario, "no hello with the pet out at login: " .. dump(ns)) end
	end)
end

do
	local scenario = "third-pets: a companion renamed while it is out goes by its new name"
	with(scenario, { class = "ROGUE" }, function(ns)
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(50)
		if not armed(ns):find("^/targetexact Panda Cub\n") then fail(scenario, "SKIPPED -- the first press is |" .. armed(ns) .. "|") return end
		press(ns)
		P.custom = "Biscuit"
		Mock.advance(1201)
		fight(50)
		local macro = armed(ns)
		if not macro:find("^/targetexact Biscuit\n") then fail(scenario, "renamed Biscuit, the press is |" .. macro .. "|") end
	end)
	-- A journal that has no name yet is asked again.
	with(scenario, { class = "ROGUE", world = function(p) p.species = nil end }, function(ns)
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(50)
		if pets(ns).companion then fail(scenario, "SKIPPED -- a moment with no name: " .. dump(ns)) return end
		P.species = "Panda Cub"
		fight(50)
		local moment = pets(ns).companion
		if not (moment and moment.bond == "praise") then fail(scenario, "a name the journal gave late is never read: " .. dump(ns)) end
	end)
end

-- ------------------------------------------------------------------ loading screens
do
	local scenario = "third-pets: a quiet road counts from a reload too"
	with(scenario, {}, function(ns)
		event("PLAYER_ENTERING_WORLD", false, true)
		P.speed = 7
		Mock.advance(5)
		if pets(ns).bond then fail(scenario, "a pat straight after a reload: " .. dump(ns)) end
		Mock.advance(500)
		-- A portal on the way is no new stretch.
		event("PLAYER_ENTERING_WORLD", false, false)
		Mock.advance(401)
		local bond = pets(ns).bond
		if not (bond and bond.bond == "road") then fail(scenario, "no pat a quarter of an hour after a reload: " .. dump(ns)) end
	end)
end

do
	local scenario = "third-pets: home by a loading screen brings the cuddle"
	-- Resting is known as the world comes up, or only at its own event after it.
	for _, late in ipairs({ false, true }) do
		with(scenario, { class = "ROGUE" }, function(ns)
			findOption(ns.optionsTable, "beastCompanion").set(nil, true)
			event("PLAYER_ENTERING_WORLD", false, true)
			P.speed = 7
			Mock.advance(800)
			P.resting = not late
			event("PLAYER_ENTERING_WORLD", false, false)
			P.resting = true
			event("PLAYER_UPDATE_RESTING")
			Mock.runTimers(4)
			local moment = pets(ns).companion
			if not (moment and moment.bond == "home") then
				fail(scenario, (late and "known late" or "known at once") .. ": no cuddle: " .. dump(ns))
			end
		end)
	end
	-- A login or a reload at an inn is no homecoming, nor a portal after a minute away.
	for _, how in ipairs({ { true, false, 800 }, { false, true, 800 }, { false, false, 60 } }) do
		with(scenario, { class = "ROGUE" }, function(ns)
			findOption(ns.optionsTable, "beastCompanion").set(nil, true)
			P.critter = nil
			event("PLAYER_ENTERING_WORLD", false, true)
			P.speed = 7
			Mock.advance(how[3])
			P.resting = true
			event("PLAYER_ENTERING_WORLD", how[1], how[2])
			event("PLAYER_UPDATE_RESTING")
			P.critter = "BattlePet-0-0001"
			Mock.runTimers(4)
			if ns.Beast.Companion.State().moment == "home" then
				fail(scenario, ("a cuddle with login %s, reload %s, %d seconds away"):format(tostring(how[1]), tostring(how[2]), how[3]))
			end
		end)
	end
end

do
	-- The game puts the companion back a moment after the world is up.
	local scenario = "third-pets: a companion back late from a loading screen still gets its cuddle"
	for _, late in ipairs({ 2, 5 }) do
		with(scenario, { class = "ROGUE" }, function(ns)
			findOption(ns.optionsTable, "beastCompanion").set(nil, true)
			event("PLAYER_ENTERING_WORLD", false, true)
			P.speed = 7
			Mock.runTimers(1)
			ns.BuildQueue()
			Mock.advance(800)
			local critter = P.critter
			P.resting, P.critter = true, nil
			event("PLAYER_ENTERING_WORLD", false, false)
			for second = 1, 14 do
				if second > late then P.critter = critter end
				ns.BuildQueue()
				Mock.runTimers(1)
			end
			local moment = ns.Beast.Companion.State().moment
			if moment ~= "home" then fail(scenario, ("back after %d seconds: %s"):format(late, tostring(moment))) end
		end)
	end
end

-- ------------------------------------------------------------------ the night
do
	local scenario = "third-pets: a night at the inn, with the switches as they ship"
	-- hours away, and whether it was a night.
	for _, case in ipairs({ { 5, true }, { 0.2, false } }) do
		with(scenario, {}, function(ns)
			ns.BuildQueue()
			ns.InCity = function() return false end
			P.resting = true
			-- The library strips the defaults before any frame hears the logout.
			Mock.logout()
			local again = relog(scenario, {}, case[1] * 3600)
			if not again then return end
			again.InCity = function() return false end
			event("PLAYER_ENTERING_WORLD", true, false)
			local line = again.L["%s slept by the fire at the inn."]:format("Humar")
			local told = said():find(line, 1, true) ~= nil
			if told ~= case[2] then
				fail(scenario, ("%s hours at the inn: the line is %s"):format(case[1], told and "said" or "not said"))
			end
			Mock.runTimers(11)
			local bond = pets(again).bond
			local want = case[2] and "morning" or "hello"
			if not (bond and bond.bond == want) then
				fail(scenario, ("%s hours at the inn: no %s: %s"):format(case[1], want, dump(again)))
			end
		end)
	end
	-- The module off at the logout keeps nothing.
	with(scenario, {}, function(ns)
		ns.BuildQueue()
		ns.InCity = function() return false end
		P.resting = true
		local real = ns.ModuleActive
		ns.ModuleActive = function(id) if id == "pets" then return false end return real(id) end
		Mock.logout()
		ns.ModuleActive = real
		if ns.db.char.beastNight ~= nil then fail(scenario, "a night was kept with Pets off") end
	end)
end

do
	local scenario = "third-pets: a setting that keeps or forgets the favours is no logout"
	with(scenario, {}, function(ns)
		ns.BuildQueue()
		ns.InCity = function() return false end
		P.resting = true
		findOption(ns.optionsTable, "keepDebts").set({ "keepDebts" }, false)
		if ns.db.char.beastNight ~= nil then fail(scenario, "Keep favours through a /reload, switched off at an inn, was a night there") end
		ns.db.char.beastNight = nil
		local tab = ns.OptionsTab
		ns.OptionsTab = function() return "people" end
		findOption(ns.optionsTable, "resetAdvanced").func({ "resetAdvanced" })
		ns.OptionsTab = tab
		if ns.db.profile.timing.keepDebts ~= true then fail(scenario, "SKIPPED -- the page was not reset") end
		if ns.db.char.beastNight ~= nil then fail(scenario, "Reset this page, pressed at an inn, was a night there") end
		-- The logout is one, and keeps the favours too.
		ns.owed["Yorick Vane"] = { expires = GetTime() + 120, at = GetTime() }
		Mock.logout()
		if not (ns.db.char.debts and ns.db.char.debts["Yorick Vane"]) then fail(scenario, "a favour owed was not kept at the logout") end
		if ns.db.char.beastNight == nil then fail(scenario, "SKIPPED -- no night from a logout at the inn") end
	end)
end

-- ------------------------------------------------------------------ an encounter
do
	local scenario = "third-pets: no moment in an encounter, by the call the client has"
	with(scenario, {}, function(ns)
		fight(50)
		P.encounter = true
		if pets(ns).bond then fail(scenario, "the pet's moment comes in an encounter") end
		P.encounter = false
		if not pets(ns).bond then fail(scenario, "SKIPPED -- no moment out of one: " .. dump(ns)) end
	end)
	with(scenario, { class = "ROGUE" }, function(ns)
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(50)
		P.encounter = true
		if pets(ns).companion then fail(scenario, "the companion's moment comes in an encounter") end
		P.encounter = false
		if not pets(ns).companion then fail(scenario, "SKIPPED -- no moment out of one: " .. dump(ns)) end
	end)
end

-- ------------------------------------------------------------------ the page
-- One session with the options window open on Pets.
local function window(scenario, opts, body)
	FT.install()
	with(scenario, opts, function(ns)
		ns.Prompt:ExitTest()
		ns.OpenOptions("pet", true)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
	end)
	FT.uninstall()
end

do
	local scenario = "third-pets: no companion page on a client with no journal, whatever calls it has"
	for client, there in pairs({ vanilla = false, tbc = false, camelot = true, mists = true, mainline = true }) do
		window(scenario, { flavour = client, class = "ROGUE" }, function(ns, UI)
			local option = findOption(ns.optionsTable, "beastCompanion")
			local hidden = option == nil or option.hidden()
			if hidden == there then fail(scenario, client .. ": Moments with my companion is " .. (hidden and "hidden" or "there")) end
			if UI.RowShown("who.beastCompanion") ~= there then
				fail(scenario, client .. ": the switch is " .. (there and "not drawn" or "drawn"))
			end
			-- Left on by an older version, it does nothing there either.
			ns.db.profile.beast.companion = true
			if ns.Beast.Companion.Wanted() ~= there then fail(scenario, client .. ": moments are watched for: " .. tostring(not there)) end
			local blurb = ns.WindowLayout.pages.pet.blurb
			local hunters = blurb == ns.L["For hunters: it looks after their pet. Your class has nothing to set here."]
			if hunters == there then fail(scenario, client .. ": the page says |" .. tostring(blurb) .. "|") end
			-- What the module's own switch promises, for somebody who has it off.
			local every = ns.L["Care for a hunter's pet, and small moments with it or, for every class, with a companion pet."]
			for where, text in pairs({ switch = findOption(ns.optionsTable, "modulesPets").desc,
				page = findOption(ns.optionsTable, "modulesPetsHelp").name }) do
				if type(text) == "function" then text = text() end
				if (text == every) ~= there then fail(scenario, client .. ": the module's " .. where .. " promises |" .. tostring(text) .. "|") end
			end
		end)
	end
	-- A hunter there keeps the page for the beast, without the companion's card.
	window(scenario, { flavour = "vanilla" }, function(ns, UI)
		if not UI.RowShown("who.beastAll") then fail(scenario, "a hunter's own switches are gone") end
		if UI.RowShown("who.beastCompanion") then fail(scenario, "a hunter on Classic Era is offered a companion's moments") end
	end)
end

do
	local scenario = "third-pets: the companion's choices are drawn once its switch is on"
	window(scenario, { class = "ROGUE" }, function(ns, UI)
		local rows = { "Mode", "Pace", "Menu", "Answer", "Words" }
		if not UI.RowShown("who.beastCompanion") then fail(scenario, "SKIPPED -- no switch") return end
		for _, key in ipairs(rows) do
			if UI.RowShown("who.beastCompanion" .. key) then fail(scenario, key .. " is drawn with the switch off") end
		end
		findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		ns.RefreshOptionsDisplay()
		for _, key in ipairs(rows) do
			if not UI.RowShown("who.beastCompanion" .. key) then fail(scenario, key .. " is not drawn with the switch on") end
		end
	end)
end

do
	local scenario = "third-pets: a hunter's moments are one card, open, under their switch"
	window(scenario, {}, function(ns, UI)
		local card = UI.Where("who.beastBond").sec
		for _, key in ipairs({ "Pace", "MomentsMenu", "Praise", "Answer", "Words", "Milestones", "Memory" }) do
			if UI.Where("who.beast" .. key).sec ~= card then fail(scenario, key .. " is in another card than Bond with my pet") end
		end
		if card.fold then fail(scenario, "the moments are in a fold") end
		for _, key in ipairs({ "Bond", "Pace", "MomentsMenu", "Answer", "Words", "Milestones", "Memory" }) do
			if not UI.RowShown("who.beast" .. key) then fail(scenario, key .. " is not on the page as it opens") end
		end
		ns.db.profile.beast.bond = false
		ns.RefreshOptionsDisplay()
		for _, key in ipairs({ "Pace", "MomentsMenu", "Answer", "Words", "Milestones", "Memory" }) do
			if UI.RowShown("who.beast" .. key) then fail(scenario, key .. " is drawn with Bond with my pet off") end
		end
		if not UI.RowShown("who.beastBond") then fail(scenario, "the switch that turns them back on is gone") end
		-- Everything for my pet off: that switch alone, greyed.
		ns.db.profile.beast.bond, ns.db.profile.beast.all = true, false
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("who.beastBond") then fail(scenario, "Bond with my pet is gone with everything off") end
		if UI.RowShown("who.beastPace") then fail(scenario, "Pace is drawn greyed with everything off, and no reason") end
	end)
end

do
	local scenario = "third-pets: pet care greyed by my own reminders names their switch"
	window(scenario, { flavour = "vanilla" }, function(ns, UI)
		UI.State().open[ns.WindowWidgets.SubKey("who.beastCareMenu")] = true
		-- The first of the four says it, for all of them.
		local function notes(want, why)
			ns.RefreshOptionsDisplay()
			for i, key in ipairs({ "Call", "Revive", "Feed", "Mend" }) do
				local row = UI.RowFor("who.beast" .. key)
				if not (row and UI.RowShown("who.beast" .. key)) then fail(scenario, "SKIPPED -- no row " .. key) return end
				local note = row.offNote and row.offNote:IsShown() and tostring(row.offNote:GetText()) or ""
				local expected = i == 1 and want or nil
				if expected and not note:find(expected, 1, true) or not expected and note ~= "" then
					fail(scenario, ("%s: %s says |%s|"):format(why, key, note))
				end
			end
		end
		notes(nil, "everything on")
		ns.db.profile.sources.self = false
		notes(ns.L["Remind me when my own buff is missing"], "my own reminders off")
		notes("(" .. ns.L["My own buffs"] .. ")", "the page it is on")
		-- With everything for the pet off the sub-menu says so, once.
		ns.db.profile.beast.all = false
		notes(nil, "everything for my pet off")
		-- The module that holds the switch is off: that is what to turn on.
		ns.db.profile.beast.all = true
		local tabOf = ns.OptionsPage.TabOf
		ns.OptionsPage.TabOf = function(path) if path == "who.self" then return nil end return tabOf(path) end
		notes(ns.L["My own buffs"], "My own buffs off")
		ns.OptionsPage.TabOf = tabOf
	end)
end
