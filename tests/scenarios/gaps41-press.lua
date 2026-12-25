-- Audit 41, behaviour no test watched, found by faults made on purpose: a
-- hunter's pet and the companion, the services and the resurrection, the bar
-- macro, what a press says and files, thanks and asks.
--
-- Every scenario name starts with "gaps41-press: " so a mutation in
-- tests/mutations/gaps41-press.py can name exactly one.

local dir, H = ...
local fail, load, full = H.fail, H.load, H.full
local strangers, freshPrompt, pressButton, owe, clearClicks =
	H.strangers, H.freshPrompt, H.pressButton, H.owe, H.clearClicks

local function said() return table.concat(Mock.printed or {}, "\n") end
local function flat(text) return (tostring(text):gsub("\n", " / ")) end
local function has(text, needle) return type(text) == "string" and text:find(needle, 1, true) ~= nil end

-- One session. opts: flavour, class, known (a list of spell ids), people (by
-- token), globals (name -> function of what stood there). Everything replaced
-- is put back whatever happens.
local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	if opts.class then Mock.class = opts.class end
	local restore = strangers(opts.people or {})
	local globals, saved = opts.globals or {}, {}
	if opts.known then
		local known = {}
		for _, id in ipairs(opts.known) do known[id] = true end
		Mock.knownSpells = known
		globals.IsSpellKnown = function() return function(id) return known[id] == true end end
		globals.IsPlayerSpell = globals.IsSpellKnown
	end
	for name in pairs(globals) do saved[name] = rawget(_G, name) or false end
	local ok, err = pcall(function()
		for name, make in pairs(globals) do rawset(_G, name, make(_G[name])) end
		local ns = load(scenario)
		if not ns then return end
		ns.KeyNudge = nil
		freshPrompt(ns, scenario)
		Mock.timers, Mock.printed, Mock.cursor = {}, {}, nil
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for name, was in pairs(saved) do rawset(_G, name, was or nil) end
	restore()
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function entryFor(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then return entry end
	end
	return nil
end

-- ------------------------------------------------------------------ a hunter's pet
local P
local MESSAGES = { [51] = "ERR_PET_SPELL_DEAD", [55] = "PETTAME_NOTDEAD" }
local PET_SPELLS = { [883] = "Call Pet", [982] = "Revive Pet", [136] = "Mend Pet", [6991] = "Feed Pet",
	[1584] = "Feed Pet" }

local function hunter(scenario, set, body)
	P = { exists = true, dead = false, name = "Humar", health = 100, family = { "Wolf", 1 }, happy = 3,
		resting = false, bags = {} }
	for key, value in pairs(set or {}) do P[key] = value end
	local function ofPet(make)
		return function(was)
			return function(unit, ...)
				if unit == "pet" then return make() end
				return was(unit, ...)
			end
		end
	end
	local function always(value) return function() return function() return value end end end
	local globals = {
		UnitExists = ofPet(function() return P.exists end),
		UnitIsDead = ofPet(function() return P.exists and P.dead end),
		UnitName = ofPet(function() return P.exists and P.name or nil end),
		UnitHealth = function() return function(unit) return unit == "pet" and (P.dead and 0 or P.health) or 100 end end,
		UnitHealthMax = always(100),
		UnitCreatureFamily = function() return function(unit)
			if unit == "pet" and P.exists then return P.family[1], P.family[2] end
		end end,
		GetPetHappiness = function() return function() return P.happy end end,
		UnitAffectingCombat = always(false), IsMounted = always(false), UnitIsFeignDeath = always(false),
		UnitChannelInfo = always(nil), GetUnitSpeed = always(0), UnitIsAFK = always(false),
		IsResting = function() return function() return P.resting end end,
		IsInInstance = function() return function() return false, "none" end end,
		IsEncounterInProgress = always(false), UnitOnTaxi = always(false),
		GetGameMessageInfo = function() return function(id) return MESSAGES[id] end end,
		GetPetFoodTypes = always("Meat"),
		GetItemInfoInstant = function() return function(id) return id, nil, nil, nil, nil, 0 end end,
		GetItemSpell = always(nil),
		C_Container = function() return {
			GetContainerNumSlots = function(bag) return bag == 0 and #P.bags or 0 end,
			GetContainerItemID = function(bag, slot) return bag == 0 and P.bags[slot] or nil end,
		} end,
		C_Spell = function(was) return setmetatable({
			GetSpellName = function(id) return PET_SPELLS[id] or was.GetSpellName(id) end,
			IsSpellUsable = function() return true, false end,
		}, { __index = was }) end,
		C_UnitAuras = function(was) return setmetatable({
			GetAuraDataByIndex = function(unit, ...)
				if unit == "pet" then return nil end
				return was.GetAuraDataByIndex(unit, ...)
			end,
		}, { __index = was }) end,
	}
	with(scenario, { flavour = "vanilla", class = "HUNTER", known = { 883, 982, 136, 6991 }, globals = globals }, body)
end

local function pets(ns)
	local out = {}
	for _, e in ipairs(ns.BuildQueue()) do
		if e.care then out[e.care] = e end
		if e.bond then out.bond = e end
	end
	return out
end
local event = Mock.frameEvent
local function press(ns, button)
	ns.Prompt:InvalidateMacro()
	ns.Prompt:Refresh()
	return pressButton(ns, button)
end
local function fight(seconds)
	event("PLAYER_REGEN_DISABLED")
	Mock.advance(seconds)
	event("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
end

do
	local scenario = "gaps41-press: Mend Pet goes by its switch, the city and the moment after a ride"
	hunter(scenario, { health = 40 }, function(ns)
		local db = ns.db.profile
		db.ownBuffs.inCities = false
		if not pets(ns).mend then fail(scenario, "no Mend for a pet at 40% out in the world with Offer in cities off") return end
		db.beast.mend = false
		if pets(ns).mend then fail(scenario, "Mend is offered with its switch off") end
		db.beast.mend = true
		P.resting = true
		if pets(ns).mend then fail(scenario, "Mend is offered in a city with Offer in cities off") end
		db.ownBuffs.inCities = true
		if not pets(ns).mend then fail(scenario, "Mend is held in a city with Offer in cities on") end
		P.resting = false
		for _, name in ipairs({ "PLAYER_MOUNT_DISPLAY_CHANGED", "PLAYER_CONTROL_GAINED", "UNIT_EXITED_VEHICLE" }) do
			event(name, "player")
			if pets(ns).mend then fail(scenario, "care is offered at once after " .. name) end
			Mock.advance(5)
			if not pets(ns).mend then fail(scenario, "care is not back five seconds after " .. name) end
		end
		-- A loading screen takes the pet away for a moment: no Call for it.
		P.exists = false
		event("PLAYER_ENTERING_WORLD", false, false)
		if pets(ns).call then fail(scenario, "Call Pet is offered on the far side of a loading screen, the pet on its way") end
		Mock.advance(5)
		if not pets(ns).call then fail(scenario, "Call Pet is not offered once the pet has plainly not come") end
	end)
end

do
	local scenario = "gaps41-press: what the game answers about a pet is believed"
	-- "Your pet is not dead": Revive gives way to Call.
	hunter(scenario, {}, function(ns)
		ns.BuildQueue()
		P.dead = true
		event("UNIT_HEALTH", "pet")
		ns.BuildQueue()
		P.exists = false
		event("UNIT_PET", "player")
		Mock.advance(5)
		if not pets(ns).revive then fail(scenario, "SKIPPED -- no Revive for a dead pet") return end
		if press(ns) ~= "/cast Revive Pet" then fail(scenario, "SKIPPED -- the press was no Revive") return end
		event("UI_ERROR_MESSAGE", 55, "Your pet is not dead")
		local now = pets(ns)
		if now.revive or not now.call then fail(scenario, "told the pet is alive, Call is not offered in Revive's place") end
	end)
	-- Moved while casting: offered again at once, not after its fifteen seconds.
	hunter(scenario, { dead = true }, function(ns)
		if press(ns) ~= "/cast Revive Pet" then fail(scenario, "SKIPPED -- the press was no Revive") return end
		if pets(ns).revive then fail(scenario, "SKIPPED -- a press holds nothing") return end
		event("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 982)
		if not pets(ns).revive then fail(scenario, "a Revive cut off is not offered again at once") end
	end)
	-- Feed Pet reported by its effect's id is a meal too.
	hunter(scenario, { happy = 2, bags = { 4599 } }, function(ns)
		if not pets(ns).feed then fail(scenario, "SKIPPED -- no Feed") return end
		local text = ns.Prompt:ClickSummary(pets(ns).feed)[1]
		if not has(text, "from your bags") then fail(scenario, "Feed's tooltip names no food: " .. tostring(text)) end
		event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1584)
		if not has(table.concat(ns.Beast.MemoryLines(), "\n"), "1 meals") then
			fail(scenario, "a meal reported as spell 1584 is not counted")
		end
	end)
end

do
	local scenario = "gaps41-press: letting a moment with the pet go leaves its feeding alone"
	hunter(scenario, {}, function(ns)
		fight(50)
		if not pets(ns).bond then fail(scenario, "SKIPPED -- no moment after a long fight") return end
		press(ns, "RightButton")
		if pets(ns).bond then fail(scenario, "SKIPPED -- the moment stands") return end
		P.happy, P.bags = 2, { 4599 }
		event("BAG_UPDATE_DELAYED")
		Mock.advance(6)
		if not pets(ns).feed then fail(scenario, "a not now to a praise held Feed Pet back") end
	end)
end

do
	local scenario = "gaps41-press: a rename is not another pet's"
	hunter(scenario, {}, function(ns)
		fight(10)
		event("LOCALPLAYER_PET_RENAMED")
		P.name, P.family = "Claws", { "Cat", 2 }
		event("UNIT_PET", "player")
		ns.BuildQueue()
		local text = table.concat(ns.Beast.MemoryLines(), "\n")
		if not has(text, "Humar: since") then fail(scenario, "the wolf's memory went to the cat that came out: " .. text) end
	end)
end

do
	local scenario = "gaps41-press: a moment with the pet says what it is for"
	hunter(scenario, {}, function(ns)
		ns.BuildQueue()
		ns.db.char.beasts.Humar.first = time() - 8 * 86400
		P.exists = false
		event("UNIT_PET", "player")
		Mock.advance(5)
		ns.BuildQueue()
		P.exists = true
		event("UNIT_PET", "player")
		Mock.advance(5)
		local bond = pets(ns).bond
		if not (bond and bond.bond == "anniversary") then
			fail(scenario, "SKIPPED -- no anniversary: " .. tostring(bond and bond.bond)) return
		end
		local text = ns.Prompt:ReasonText(bond)
		if text ~= "7 days with Humar" then fail(scenario, "the anniversary reads " .. tostring(text)) end
	end)
	-- Tamed: a pet with a name of its own is asked for none.
	for name, wants in pairs({ Wolf = true, Humar = false }) do
		hunter(scenario, { exists = false }, function(ns)
			ns.BuildQueue()
			event("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1515)
			P.exists, P.name = true, name
			event("UNIT_PET", "player")
			Mock.advance(5)
			local bond = pets(ns).bond
			if not (bond and bond.bond == "family") then fail(scenario, "SKIPPED -- no welcome for " .. name) return end
			local text = ns.Prompt:ReasonText(bond)
			if has(text, "choose a name") ~= wants then fail(scenario, name .. ", just tamed, reads " .. tostring(text)) end
		end)
	end
end

-- ------------------------------------------------------------------ the services
local SPELLS = { [1459] = "Arcane Intellect", [5504] = "Conjure Water", [10140] = "Conjure Water",
	[587] = "Conjure Food", [28612] = "Conjure Food", [11417] = "Portal: Orgrimmar",
	[687] = "Demon Skin", [5697] = "Unending Breath", [6201] = "Create Healthstone (Minor)",
	[11730] = "Create Healthstone (Major)", [698] = "Ritual of Summoning", [130] = "Slow Fall",
	[133] = "Fireball" }
local MAGE = { 1459, 5504, 10140, 587, 28612, 11417 }
local ANNA, BERT = { "Anna", "Aim" }, { "Bert", "Beside" }
local W

-- A class whose services are asked for: `W.bags` item -> count, `W.level` what
-- UnitLevel says of others, `W.usable` the client's word on a spell, `W.sight`.
local function service(scenario, opts, body)
	W = { bags = opts.bags or {}, level = 60, usable = nil, sight = true, trade = {}, people = opts.people }
	local function slotItems()
		local list = {}
		for item, count in pairs(W.bags) do if count > 0 then list[#list + 1] = item end end
		table.sort(list)
		return list
	end
	opts.globals = {
		C_Spell = function(was) return setmetatable({
			GetSpellName = function(id) return SPELLS[id] or was.GetSpellName(id) end,
			IsSpellUsable = function() return W.usable end,
			IsSpellInRange = function() return true end,
		}, { __index = was }) end,
		GetItemCount = function() return function(item) return W.bags[item] or 0 end end,
		C_Item = function() return {} end,
		C_Container = function() return {
			GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
			GetContainerItemID = function(bag, slot) return bag == 0 and slotItems()[slot] or nil end,
			GetContainerItemInfo = function() return { isLocked = false } end,
			PickupContainerItem = function(_, slot) W.cursor = slotItems()[slot] end,
		} end,
		CursorHasItem = function() return function() return W.cursor ~= nil end end,
		ClearCursor = function() return function() W.cursor = nil end end,
		ClickTradeButton = function() return function(i) W.trade[i], W.cursor = W.cursor, nil end end,
		GetTradePlayerItemLink = function() return function(i) return W.trade[i] and "link" or nil end end,
		UnitGUID = function() return function(unit)
			return "Player-1-" .. (unit == "NPC" and opts.partner or tostring(unit))
		end end,
		UnitLevel = function() return function(unit) return unit == "player" and 60 or W.level end end,
		UnitIsVisible = function() return function() return W.sight end end,
		UnitInParty = function() return function(unit) return tostring(unit):find("^party") ~= nil end end,
		C_UnitAuras = function(was) return setmetatable({
			GetUnitAuraBySpellID = function() return nil end,
		}, { __index = was }) end,
		C_FriendList = function(was) return setmetatable({
			IsIgnored = function(unit) return W.ignored ~= nil and unit == W.ignored end,
			IsIgnoredByGuid = function() return false end,
		}, { __index = was }) end,
	}
	with(scenario, opts, function(ns)
		local db = ns.db.profile
		for key in pairs({ strangers = 1, group = 1, self = 1 }) do db.sources[key] = false end
		db.sources.asked = true
		for _, name in ipairs(opts.on) do ns.Courtesy.SetServiceOn(name, true) end
		body(ns)
	end)
end
local function hear(ns, how, text, sender, token)
	ns.addon[how](ns.addon, how, text, full(sender), "Common", "", "", "", 0, 0, "", 0, 1, "Player-1-" .. token)
end
local function lines(ns)
	local out = {}
	ns.Courtesy.Lines(out)
	return table.concat(out, "\n")
end
local function tooltip(ns, entry) return table.concat(ns.Prompt:ClickSummary(entry, ns.Prompt.state), "\n") end

do
	local scenario = "gaps41-press: water for somebody whose level the game hides"
	-- UnitLevel answers -1 for anybody far above you.
	service(scenario, { class = "MAGE", known = MAGE, on = { "water" }, partner = "party1", people = { party1 = ANNA } },
		function(ns)
			Mock.groupSize = 2
			W.level, W.bags[8079] = -1, 20
			hear(ns, "CHAT_MSG_PARTY", "water pls", "Anna Aim", "party1")
			local anna = entryFor(ns, full("Anna Aim"))
			if not (anna and anna.courtesy and anna.courtesy.stage == "trade") then
				fail(scenario, "she is not offered the water in the bags: " .. lines(ns)) return
			end
			press(ns)
			Mock.unitNames.NPC = ANNA
			ns.Courtesy.OnEvent(nil, "TRADE_SHOW")
			if W.trade[1] ~= 8079 then fail(scenario, "the water did not go into the trade") end
			if not has(said(), "is in the trade with") then fail(scenario, "one stack is said as " .. said()) end
		end)
end

do
	local scenario = "gaps41-press: water given leaves the food asked for with it"
	service(scenario, { class = "MAGE", known = MAGE, on = { "water", "food" }, partner = "party1",
		people = { party1 = ANNA } }, function(ns)
		Mock.groupSize = 2
		W.bags[8079] = 20
		hear(ns, "CHAT_MSG_PARTY", "water and food pls", "Anna Aim", "party1")
		local request = ns.standingRequests[1]
		if not (request and request.keys["courtesy:food"] and request.keys["courtesy:water"]) then
			fail(scenario, "SKIPPED -- the two were not both asked for") return
		end
		if not entryFor(ns, full("Anna Aim")) then fail(scenario, "SKIPPED -- nothing offered") return end
		Mock.unitNames.NPC = ANNA
		ns.Courtesy.OnEvent(nil, "TRADE_SHOW")
		if W.trade[1] ~= 8079 then fail(scenario, "SKIPPED -- no water in the trade") return end
		Mock.advance(10)
		local anna = entryFor(ns, full("Anna Aim"))
		if not (anna and anna.courtesy.key == "courtesy:food") then
			fail(scenario, "the food is no longer offered: " .. lines(ns)) return
		end
		if ns.Prompt:ReasonText(anna) ~= "asked for food -- conjure it first" then
			fail(scenario, "the second line reads " .. tostring(ns.Prompt:ReasonText(anna)))
		end
	end)
end

do
	local scenario = "gaps41-press: a service's tooltip and its name are its own"
	service(scenario, { class = "WARLOCK", known = { 687, 5697, 6201, 11730, 698 }, on = { "healthstone", "summon" },
		bags = { [6265] = 3 }, people = { party1 = ANNA } }, function(ns)
		Mock.groupSize = 2
		hear(ns, "CHAT_MSG_PARTY", "summon pls", "Anna Aim", "party1")
		local anna = entryFor(ns, full("Anna Aim"))
		if not (anna and anna.courtesy and anna.courtesy.stage == "summon") then fail(scenario, "SKIPPED -- no summon") return end
		local text = tooltip(ns, anna)
		if not has(text, "leaves them targeted for the summoning") then fail(scenario, "a summon's tooltip: " .. flat(text)) end
		if not has(lines(ns), "a healthstone, a summon") then fail(scenario, "the services on are given as " .. lines(ns)) end
	end)
	service(scenario, { flavour = "mists", class = "MAGE", known = { 1459, 130, 42955 }, on = { "slowfall" },
		people = { party1 = ANNA } }, function(ns)
		Mock.groupSize = 2
		hear(ns, "CHAT_MSG_PARTY", "slow fall pls", "Anna Aim", "party1")
		local anna = entryFor(ns, full("Anna Aim"))
		if not (anna and anna.courtesy and anna.courtesy.stage == "targetcast") then
			fail(scenario, "SKIPPED -- no Slow Fall: " .. lines(ns)) return
		end
		if ns.Prompt:ReasonText(anna) ~= "asked for Slow Fall" then
			fail(scenario, "Slow Fall's second line: " .. tostring(ns.Prompt:ReasonText(anna)))
		end
		local text = tooltip(ns, anna)
		if not has(text, "on them.") then fail(scenario, "Slow Fall's tooltip: " .. flat(text)) end
	end)
end

do
	local scenario = "gaps41-press: a portal waits for its rune, and for the game's word"
	-- Forever's Reagent Economy: usable with no rune in the bags, and offered.
	for _, case in ipairs({ { "camelot", true, true }, { "vanilla", true, false }, { "camelot", false, false, 1 } }) do
		service(scenario, { flavour = case[1], class = "MAGE", known = MAGE, on = { "portal" },
			bags = { [17032] = case[4] or 0 }, people = { party1 = ANNA } }, function(ns)
			Mock.groupSize = 2
			W.usable = case[2]
			hear(ns, "CHAT_MSG_PARTY", "portal to orgrimmar pls", "Anna Aim", "party1")
			if #ns.standingRequests ~= 1 then fail(scenario, "SKIPPED -- no portal asked for") return end
			local offered = entryFor(ns, full("Anna Aim")) ~= nil
			if offered ~= case[3] then
				fail(scenario, ("%s, %d runes, the spell %s: %s (%s)"):format(case[1], case[4] or 0,
					case[2] and "usable" or "not usable", offered and "offered" or "not offered", lines(ns)))
			end
		end)
	end
end

do
	local scenario = "gaps41-press: /manners debug says what holds a service back"
	service(scenario, { class = "MAGE", known = MAGE, on = { "water" }, people = { party1 = ANNA } }, function(ns)
		Mock.groupSize = 2
		W.bags[8079] = 20
		hear(ns, "CHAT_MSG_PARTY", "water pls", "Anna Aim", "party1")
		local function expect(text, when)
			ns.BuildQueue()
			if not has(lines(ns), text) then fail(scenario, when .. " reads " .. lines(ns)) end
		end
		expect("on the prompt", "water in the bags")
		W.sight = false
		expect("they are out of sight", "somebody out of sight")
		W.sight = true
		ns.Courtesy.SetScope("water", "group", false)
		expect("that request source is switched off", "a request from the group, with the group switched off")
		ns.Courtesy.SetScope("water", "group", true)
		if not entryFor(ns, full("Anna Aim")) then fail(scenario, "the group switched on again brings no offer") return end
		-- On your ignore list, but in your group: served as before.
		W.ignored = "party1"
		if not entryFor(ns, full("Anna Aim")) then fail(scenario, "a member on the ignore list is not served") end
		W.ignored = nil
		press(ns)
		expect("pressed or skipped a moment ago", "a press just made")
	end)
end

-- ------------------------------------------------------------------ the dead
do
	local scenario = "gaps41-press: a member who is offline, or met twice, is not raised twice"
	local dead, offline = { party1 = true, target = true }, false
	local function same(unit) return unit == "target" and "party1" or unit end
	with(scenario, { class = "PRIEST", known = { 2006, 2010, 1243 }, people = { party1 = ANNA, target = ANNA },
		globals = {
			UnitIsDeadOrGhost = function(was) return function(unit)
				if unit == "player" then return was(unit) end
				return dead[unit] == true
			end end,
			UnitIsGhost = function() return function() return false end end,
			UnitIsConnected = function() return function(unit) return unit == "player" or not offline end end,
			UnitIsUnit = function() return function(a, b) return same(a) == same(b) end end,
			UnitInParty = function() return function(unit) return same(unit) == "party1" end end,
			UnitAffectingCombat = function() return function() return false end end,
			C_Spell = function(was) return setmetatable({
				GetSpellName = function(id) return (id == 2006 or id == 2010) and "Resurrection" or was.GetSpellName(id) end,
				IsSpellUsable = function() return true, false end,
			}, { __index = was }) end,
		} }, function(ns)
		Mock.groupSize = 2
		ns.db.profile.sources.strangers, ns.db.profile.sources.self = false, false
		ns.db.profile.sources.resStrangers = true
		Mock.advance(4)
		local function raised()
			local n = 0
			for _, e in ipairs(ns.BuildQueue()) do if e.res then n = n + 1 end end
			return n
		end
		if raised() ~= 1 then fail(scenario, "Anna, your target and in your party, is offered " .. raised() .. " times") end
		if not has(table.concat(ns.ResurrectLines(true), "\n"), "for 1 dead") then
			fail(scenario, "debug counts " .. table.concat(ns.ResurrectLines(true), "\n"))
		end
		if has(table.concat(ns.ResurrectLines(true), "\n"), "resting after your press") then
			fail(scenario, "debug speaks of nobody resting")
		end
		offline = true
		Mock.advance(4)
		if raised() ~= 0 then fail(scenario, "a member who is offline is offered a resurrection") end
	end)
end

-- ------------------------------------------------------------------ a press and its answers
local FIREBALL = 133
local function subline(ns) return ns.Prompt.regions.subText:GetText() or "" end
local function named(was)
	return setmetatable({ GetSpellName = function(id) return SPELLS[id] or was.GetSpellName(id) end }, { __index = was })
end

do
	local scenario = "gaps41-press: another spell going out is said on the prompt, and a refusal keeps the favour on file"
	with(scenario, { people = { nameplate1 = ANNA }, globals = { C_Spell = named } }, function(ns)
		local anna = ns.UnitFullName("nameplate1")
		local spell = ns.FindBuff("MAGE", "intellect").ranks[1]
		local function pressed()
			clearClicks(ns)
			ns.PruneSettled()
			owe(ns, anna)
			ns.addon:Tick()
			pressButton(ns)
			return ns.pendingClick ~= nil
		end
		-- Another button's Fireball beat the macro's cast.
		if not pressed() then fail(scenario, "SKIPPED -- nothing parked") return end
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", anna, "Cast-1", FIREBALL)
		ns.Prompt:Refresh()
		if not has(subline(ns), "Fireball went out instead") then
			fail(scenario, "with a Fireball out instead the panel reads " .. subline(ns))
		end
		-- Settled, then refused: owed again, in the saved file as well.
		if not pressed() then fail(scenario, "SKIPPED -- nothing parked the second time") return end
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", anna, "Cast-2", spell)
		if ns.owed[anna] or (ns.db.char.debts or {})[anna] then fail(scenario, "SKIPPED -- the cast settled nothing") return end
		ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-2", spell)
		if not ns.owed[anna] then fail(scenario, "SKIPPED -- the refusal gave nothing back") return end
		if not (ns.db.char.debts or {})[anna] then fail(scenario, "a refused return is owed again, but not in the saved file") end
		-- With Tell me in chat off, a cast that fails is no chat line.
		for _, verbose in ipairs({ true, false }) do
			if not pressed() then fail(scenario, "SKIPPED -- nothing parked the third time") return end
			ns.db.profile.verbose = verbose
			Mock.printed = {}
			ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-3", spell)
			if has(said(), "could not cast") ~= verbose then
				fail(scenario, ("Tell me in chat %s: %s"):format(verbose and "on" or "off", flat(said())))
			end
		end
	end)
end

do
	local scenario = "gaps41-press: another spell going out over a buff on yourself is said"
	with(scenario, { globals = { C_Spell = named } }, function(ns)
		Mock.playerHeld = {}
		ns.db.profile.sources.self = true
		ns.Prompt:InvalidateMacro()
		ns.addon:Tick()
		pressButton(ns)
		if not (ns.pendingClick and ns.pendingClick.onSelf) then fail(scenario, "SKIPPED -- no press on yourself parked") return end
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", nil, "Cast-1", FIREBALL)
		ns.Prompt:Refresh()
		if not has(subline(ns), "went out instead") then fail(scenario, "the panel reads " .. subline(ns)) end
	end)
end

do
	local scenario = "gaps41-press: a favour done while a press went unanswered is offered by name"
	-- Anna's nameplate is gone; the press at her name is answered by nothing.
	-- What she did before it waits for her to be seen; what she does after it is new.
	for _, again in ipairs({ false, true }) do
		with(scenario, { people = { nameplate1 = ANNA } }, function(ns)
			local anna = ns.UnitFullName("nameplate1")
			ns.db.profile.sources.strangers, ns.db.profile.sources.self = false, false
			owe(ns, anna)
			Mock.unitNames.nameplate1 = nil
			ns.nameplateUnits.nameplate1 = nil
			Mock.advance(1)
			ns.addon:Tick()
			pressButton(ns)
			if not (ns.pendingClick and ns.pendingClick.guarded) then fail(scenario, "SKIPPED -- no press by name") return end
			Mock.advance(0.2)
			if again then owe(ns, anna) end
			Mock.advance(3)
			ns.addon:Tick()
			if ns.pendingClick then fail(scenario, "SKIPPED -- the press still waits") return end
			Mock.advance(8)
			if not ns.owed[anna] then fail(scenario, "the favour is gone") end
			local offered = entryFor(ns, anna) ~= nil
			if offered ~= again then
				fail(scenario, (again and "buffed by her again since, she is " or "with nothing new she is ")
					.. (offered and "offered" or "not offered"))
			end
		end)
	end
end

-- ------------------------------------------------------------------ whose the bar macro is
do
	local scenario = "gaps41-press: a bar macro the player is still writing is left alone"
	local BAR = "/click MannersBar"
	local cases = {
		-- { body, whether it is Manners' to write }
		{ "/target\n/cast Arcane Intellect", false },
		{ "/cast", false },
		{ "/cast [help]", false },
		{ "/cast Arcane Intellect\n/say", false },
		{ "/equip [@player] item:211527", false },
		{ "/target Twink-Realm\n/equip item:5760", false },
		{ "/target Twinkle\n/use item:5760", false },
		-- A scroll an alt left behind, by the alt's name with a realm on it.
		{ "/target Twink-Realm\n/use item:5760", true },
		{ "/cast Arcane Intellect\n/say Thanks.", true },
	}
	with(scenario, { flavour = "vanilla" }, function(ns)
		local sv = ns.addon.db.sv
		sv.profileKeys = sv.profileKeys or {}
		sv.profileKeys["Twink - Realm"] = "Default"
		local index = GetMacroIndexByName("Manners")
		if index == 0 then
			ns.CreateClickMacro()
			index = GetMacroIndexByName("Manners")
		end
		if not Mock.macroList[index] then fail(scenario, "SKIPPED -- no Manners macro") return end
		for _, case in ipairs(cases) do
			local body = BAR .. "\n" .. case[1]
			Mock.macroList[index].body = body
			ns.RepairOldMacro()
			local state, now = ns.BarMacroState(), Mock.macroList[index].body
			if (state == "ours") ~= case[2] or (now == body) == case[2] then
				fail(scenario, ("%s is counted %s and now holds %s"):format(flat(body), state, flat(now)))
			end
		end
	end)
end

-- ------------------------------------------------------------------ thanks, lines and asks
do
	local scenario = "gaps41-press: a thank-you waits out a flight and a fight the lockdown has not caught"
	local fighting, flying = false, false
	with(scenario, { class = "ROGUE", people = { nameplate1 = ANNA }, globals = {
		UnitAffectingCombat = function() return function(unit) return unit == "player" and fighting end end,
		UnitOnTaxi = function() return function() return flying end end,
		IsResting = function() return function() return false end end,
		IsInInstance = function() return function() return false, "none" end end,
		DoEmote = function() return function() end end,
	} }, function(ns)
		local p = ns.db.profile.prompt
		p.thankEmote, p.thankAsk, p.thankDelay = true, true, false
		H.primeAuras(ns)
		H.favourFrom(ns, "nameplate1", 21562, 9950)
		local function waiting()
			for _, e in ipairs(ns.BuildQueue()) do if e.thank then return true end end
			return false
		end
		if not waiting() then fail(scenario, "SKIPPED -- no thank-you on the prompt") return end
		fighting = true
		if waiting() then fail(scenario, "offered while the game has you in a fight") end
		fighting, flying = false, true
		if waiting() then fail(scenario, "offered on a flight") end
		flying = false
		if not waiting() then fail(scenario, "not back after the flight") end
	end)
end

do
	local scenario = "gaps41-press: a favour's line is said however lately they were spoken to"
	with(scenario, { people = { nameplate1 = ANNA } }, function(ns)
		local anna = ns.UnitFullName("nameplate1")
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel, speech.phrases = true, false, "SAY", "Hail, {name}."
		local function speaks()
			ns.Prompt:InvalidateMacro()
			ns.addon:Tick()
			return has(ns.Prompt:GetButton():GetAttribute("macrotext1"), "\n/say Hail")
		end
		if not speaks() then fail(scenario, "SKIPPED -- no line to a passer-by") return end
		ns.NoteLineSaid(anna, GetTime())
		if speaks() then fail(scenario, "a passer-by is spoken to twice in a minute") end
		owe(ns, anna)
		if not speaks() then fail(scenario, "she buffed you, and the return says nothing to her") end
	end)
end

do
	local scenario = "gaps41-press: a party's silence and a raid's go by their own switch alone"
	local raid = false
	with(scenario, { people = {}, globals = {
		IsInRaid = function() return function() return raid end end,
		IsInGroup = function() return function() return true end end,
		IsInInstance = function() return function() return false, "none" end end,
	} }, function(ns)
		Mock.groupSize = 3
		local speech = ns.db.profile.speech
		speech.enabled = true
		for _, case in ipairs({ { true, false, false, true }, { true, false, true, false },
			{ false, true, false, false }, { false, true, true, true }, { false, false, false, false } }) do
			speech.quietInParty, speech.quietInRaid, raid = case[1], case[2], case[3]
			if ns.ChannelOpen({}) == case[4] then
				fail(scenario, ("in a %s with the party's %s and the raid's %s a line is %s"):format(raid and "raid" or "party",
					case[1] and "on" or "off", case[2] and "on" or "off", case[4] and "said" or "not said"))
			end
		end
	end)
end

do
	local scenario = "gaps41-press: an ask stays with whoever was asked, and says how it goes out"
	-- A priest on a nameplate, then another who joins your party: the party is
	-- walked first, and the ask does not swap for it.
	local function always(...)
		local answers = { ... }
		return function() return function() return unpack(answers) end end
	end
	with(scenario, { class = "WARRIOR", people = { nameplate1 = ANNA }, globals = { IsResting = always(false),
		UnitAffectingCombat = always(false), UnitInRange = always(true, true), UnitIsVisible = always(true),
		UnitInParty = function() return function(unit) return unit == "party1" end end,
		IsInInstance = always(false, "none") } }, function(ns)
		Mock.unitClass, Mock.playerHeld = "PRIEST", {}
		ns.db.profile.sources.ask = true
		ns.Ask.ARRIVE_SECONDS = 0
		local function asked()
			for _, e in ipairs(ns.BuildQueue()) do if e.ask then return e end end
			return nil
		end
		local function name() local e = asked() return e and e.name end
		if name() ~= full("Anna Aim") then fail(scenario, "SKIPPED -- Anna is not asked") return end
		for channel, words in pairs({ SAY = "Says: ", EMOTE = "Emote: ", WHISPER = "Whispers " }) do
			ns.db.profile.ask.channel = channel
			local text = tooltip(ns, asked())
			if not has(text, words) then fail(scenario, channel .. "'s tooltip reads " .. flat(text)) end
		end
		Mock.unitNames.party1, Mock.groupSize = BERT, 2
		Mock.advance(1)
		if name() ~= full("Anna Aim") then fail(scenario, "Anna gave way to " .. tostring(name())) end
		Mock.unitNames.nameplate1 = nil
		Mock.advance(1)
		if name() ~= full("Bert Beside") then fail(scenario, "SKIPPED -- Bert could not be asked at all") end
	end)
end

-- ------------------------------------------------------------------ a companion
do
	local scenario = "gaps41-press: a companion's moment comes after somebody who buffed you"
	with(scenario, { people = { nameplate1 = ANNA }, globals = {
		UnitAffectingCombat = function() return function() return false end end,
		C_PetJournal = function() return {
			GetSummonedPetGUID = function() return "BattlePet-0-0001" end,
			GetPetInfoByPetID = function() return 1, nil, 1, 0, 0, 0, false, "Panda Cub", 132599 end,
			GetNumPets = function() return 1, 1 end,
		} end,
	} }, function(ns)
		H.findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(50)
		owe(ns, ns.UnitFullName("nameplate1"))
		local queue = ns.BuildQueue()
		local at
		for i, e in ipairs(queue) do if e.name == "?pet:companion" then at = i end end
		if not at or #queue < 2 then fail(scenario, "SKIPPED -- no moment beside a favour") return end
		if queue[1].name == "?pet:companion" then fail(scenario, "the companion comes ahead of somebody who buffed you") end
	end)
end

-- ------------------------------------------------------------------ who buffed you
do
	local scenario = "gaps41-press: your own nameplate is nobody who could have buffed you"
	-- With the personal nameplate on, one of the nameplates is you, a priest
	-- too: Anna is still the only one who could have cast it.
	with(scenario, { class = "PRIEST", known = { 10938, 10937, 2791, 1245, 1244, 1243 },
		people = { nameplate1 = ANNA, nameplate2 = { "Me", "Myself" } }, globals = {
			UnitIsUnit = function(was) return function(a, b)
				if a == "nameplate2" and b == "player" then return true end
				return was(a, b)
			end end,
			IsInInstance = function() return function() return false, "none" end end,
			GetCVar = function(was) return function(name)
				if name == "nameplateShowFriendlyPlayers" or name == "nameplateShowFriends" then return "1" end
				return was and was(name) or nil
			end end,
		} }, function(ns)
		Mock.unitClass = "PRIEST"
		H.primeAuras(ns)
		if not ns.castWatch.armed then fail(scenario, "SKIPPED -- the cast watch is not armed") return end
		H.favourFrom(ns, nil, 10938, 9960)
		Mock.advance(1.2)
		Mock.runTimers(2)
		if not ns.owed[full("Anna Aim")] then
			fail(scenario, "Anna is not named: " .. tostring(ns.lastFavour and ns.lastFavour.why))
		end
	end)
end
