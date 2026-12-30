-- Care, meals and gestures belong to the pet that prompted them.
local dir, H = ...
local fail, event = H.fail, Mock.frameEvent

local function entries(ns)
	local list = {}
	for _, e in ipairs(ns.BuildQueue()) do
		if e.care then list[e.care] = e end
		if e.bond then list.bond = e end
	end
	return list
end

local function with(scenario, hunter, test)
	Mock.reset()
	Mock.setFlavour(hunter and "vanilla" or "camelot")
	Mock.class = hunter and "HUNTER" or "ROGUE"
	local p = { name = "Rex", family = 1, health = 100, level = 60, happy = 3, diet = "Meat",
		bags = { 4599, 8957 }, guid = "BattlePet-0-0001" }
	local saved, keys = {}, {}
	local function replace(key, value)
		saved[key] = rawget(_G, key)
		keys[#keys + 1] = key
		rawset(_G, key, value)
	end
	local function pet(key, get)
		local old = _G[key]
		replace(key, function(u, ...)
			if u == "pet" then return get() end
			if old then return old(u, ...) end
		end)
	end
	if hunter then
		Mock.knownSpells = { [982] = true, [136] = true, [6991] = true }
		p.guid = "Pet-0-0001"
		pet("UnitExists", function() return not p.away end)
		pet("UnitGUID", function() return p.guid end)
		pet("UnitName", function() return p.name end)
		pet("UnitIsDead", function() return false end)
		pet("UnitCreatureFamily", function() return p.family == 1 and "Wolf" or "Cat", p.family end)
		pet("UnitLevel", function() return p.level end)
		replace("UnitHealth", function(u) if u == "pet" then return p.health end return p.playerHealth end)
		replace("UnitHealthMax", function() return 100 end)
		replace("GetPetHappiness", function() return p.happy end)
		replace("GetPetFoodTypes", function() return p.diet end)
		replace("GetGameMessageInfo", function(id)
			if id == 53 then return "SPELL_FAILED_WRONG_PET_FOOD" end
			if id == 54 then return "SPELL_FAILED_FOOD_LOWLEVEL" end
		end)
		replace("C_Container", {
			GetContainerNumSlots = function(bag) return bag == 0 and #p.bags or 0 end,
			GetContainerItemID = function(bag, i) return p.bags[i] end,
		})
		local spell = C_Spell
		local names = { [982] = "Revive Pet", [136] = "Mend Pet", [6991] = "Feed Pet" }
		replace("C_Spell", setmetatable({
			GetSpellName = function(id) return names[id] or spell.GetSpellName(id) end,
		}, { __index = spell }))
	else
		replace("C_PetJournal", {
			GetSummonedPetGUID = function() return p.guid end,
			GetPetInfoByPetID = function() return 1, nil, 1, 0, 0, 0, false, "Panda Cub", 132599 end,
			GetNumPets = function() return 2, 2 end,
		})
	end
	replace("IsResting", function() return p.resting == true end)
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		if not hunter then H.findOption(ns.optionsTable, "beastCompanion").set(nil, true) end
		Mock.timers = {}
		test(ns, p, scenario, replace)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.err)) end
	end)
	for _, key in ipairs(keys) do rawset(_G, key, saved[key]) end
	Mock.reset()
	if not ok then fail(scenario, tostring(err)) end
end

local function swap(p)
	p.name, p.family, p.diet = "Claws", 2, "Fish"
	event("UNIT_PET", "player")
end

with("petcycle: feed checks the new pet's diet", true, function(ns, p, scenario)
	p.happy = 2
	event("UNIT_HAPPINESS", "pet")
	if entries(ns).feed.item ~= 4599 then return fail(scenario, "no meat for the wolf") end
	swap(p)
	local feed = entries(ns).feed
	if not feed or feed.item ~= 8957 then fail(scenario, "kept the previous pet's food") end
end)

with("petcycle: a level changes the food without a bag event", true, function(ns, p, scenario)
	p.happy, p.bags, p.level = 2, { 117, 4599 }, 20
	event("BAG_UPDATE_DELAYED")
	event("UNIT_HAPPINESS", "pet")
	if entries(ns).feed.item ~= 117 then return fail(scenario, "no low level food") end
	p.level = 21
	event("UNIT_LEVEL", "pet")
	if entries(ns).feed.item ~= 4599 then fail(scenario, "kept food after the pet outgrew it") end
end)

with("petcycle: a refusal cannot teach the replacement pet", true, function(ns, p, scenario)
	p.happy = 2
	event("UNIT_HAPPINESS", "pet")
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	if H.pressButton(ns, "LeftButton") ~= "/cast Feed Pet\n/use item:4599" then return fail(scenario, "no press on the wolf") end
	swap(p)
	event("UI_ERROR_MESSAGE", 53, "Wrong food")
	local learned = ns.db.global.beastFood["2"]
	if learned and learned[4599] ~= nil then fail(scenario, "the cat inherited the wolf's refusal") end
	local wolf = ns.db.global.beastFood["1"]
	if not wolf or wolf[4599] ~= false then fail(scenario, "forgot the wolf's refusal") end
end)

with("petcycle: a late low-level refusal belongs to the original level", true, function(ns, p, scenario)
	p.happy = 2
	event("UNIT_HAPPINESS", "pet")
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	if H.pressButton(ns, "LeftButton") ~= "/cast Feed Pet\n/use item:4599" then return fail(scenario, "no feed") end
	p.level = 20
	event("UNIT_PET", "player")
	event("UI_ERROR_MESSAGE", 54, "Food too low")
	local feed = entries(ns).feed
	if not feed or feed.item ~= 4599 then fail(scenario, "refused food at the new level") end
end)

with("petcycle: a pet at zero health waits for revive", true, function(ns, p, scenario)
	p.health = 0
	event("UNIT_HEALTH", "pet")
	local list = entries(ns)
	if list.mend or not list.revive then fail(scenario, "the pet at zero health was offered a mend") end
	p.health = 20
	event("UNIT_HEALTH", "pet")
	if not entries(ns).mend then fail(scenario, "mend did not return when the pet was alive") end
end)

with("petcycle: a pet cannot inherit praise for the last fight", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	event("PLAYER_REGEN_ENABLED")
	swap(p)
	Mock.advance(4)
	if entries(ns).bond then fail(scenario, "praised the replacement pet for somebody else's fight") end
end)

with("petcycle: a hidden health retry remembers the pet at the pull", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(5)
	event("PLAYER_REGEN_ENABLED")
	swap(p)
	p.playerHealth = 10
	Mock.runTimers(4)
	if entries(ns).bond then fail(scenario, "thanked a pet that missed the fight") end
end)

with("petcycle: an old gesture never blocks the new pet's welcome", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(5)
	p.playerHealth = 10
	event("PLAYER_REGEN_ENABLED")
	swap(p)
	event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 982)
	Mock.advance(4)
	local bond = entries(ns).bond
	if not bond or bond.bond ~= "welcome" then fail(scenario, "an old gesture blocked a welcome") end
end)

with("petcycle: a namesake at the end of a fight earns no credit", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	p.guid = "Pet-0-0002"
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
	if entries(ns).bond or ns.db.char.beasts.Rex.fights ~= 0 then fail(scenario, "shared the fight with a namesake") end
end)

with("petcycle: a waiting gesture knows which Rex fought", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
	if not entries(ns).bond then return fail(scenario, "no praise to start with") end
	p.guid = "Pet-0-0002"
	event("UNIT_PET", "player")
	if entries(ns).bond then fail(scenario, "a namesake kept the waiting praise") end
end)

with("petcycle: a health retry can tell two hunters' pets of one name apart", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(5)
	event("PLAYER_REGEN_ENABLED")
	p.guid, p.playerHealth = "Pet-0-0002", 10
	event("UNIT_PET", "player")
	Mock.runTimers(4)
	if entries(ns).bond then fail(scenario, "thanked the namesake on a retry") end
end)

with("petcycle: the family distinguishes namesakes when the id is hidden", true, function(ns, p, scenario)
	p.guid = Mock.SECRET
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	p.family = 2
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
	if entries(ns).bond then fail(scenario, "the cat got a wolf's praise") end
end)

with("petcycle: a hidden id or a brief absence keeps the same pet's praise", true, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	p.guid = Mock.SECRET
	event("PLAYER_REGEN_ENABLED")
	p.away = true
	event("UNIT_PET", "player")
	p.away, p.guid = false, "Pet-0-0001"
	event("UNIT_PET", "player")
	Mock.advance(4)
	local bond = entries(ns).bond
	if not bond or bond.bond ~= "praise" then fail(scenario, "lost praise for the same pet") end
end)

with("petcycle: a journal pet cannot inherit a namesake's treat", false, function(ns, p, scenario)
	event("QUEST_TURNED_IN")
	if not entries(ns).bond then return fail(scenario, "no treat for a quest") end
	p.guid = "BattlePet-0-0002"
	if entries(ns).bond then fail(scenario, "the other Panda Cub got the treat") end
end)

with("petcycle: a journal pet cannot inherit a namesake's praise", false, function(ns, p, scenario)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(50)
	p.guid = "BattlePet-0-0002"
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
	if entries(ns).bond then fail(scenario, "praised a different companion of the same name") end
end)

with("petcycle: a waiting emote checks the journal pet on the key press", false, function(ns, p, scenario, replace)
	ns.db.profile.beast.companionMode = "auto"
	local create, keys, sent = CreateFrame
	replace("CreateFrame", function(...)
		local frame = create(...)
		keys = frame
		return frame
	end)
	replace("C_ChatInfo", setmetatable({ SendChatMessage = function() sent = true end }, { __index = C_ChatInfo }))
	event("QUEST_TURNED_IN")
	entries(ns)
	if not keys or not keys:GetScript("OnKeyDown") then return fail(scenario, "no key frame") end
	p.guid = "BattlePet-0-0002"
	Mock.fire(keys, "OnKeyDown", "A")
	if sent then fail(scenario, "a key sent the old companion's emote") end
end)

with("petcycle: leaving the inn cancels the delayed homecoming", false, function(ns, p, scenario)
	event("PLAYER_UPDATE_RESTING")
	Mock.advance(700)
	p.resting = true
	event("PLAYER_UPDATE_RESTING")
	p.resting = false
	event("PLAYER_UPDATE_RESTING")
	Mock.runTimers(4)
	if entries(ns).bond then fail(scenario, "a cuddle for an inn already left") end
end)
