-- The third pass over noticing favours and thanking for them (December 2026):
-- a buff already on you after a loading screen, a buff that landed in a fight,
-- one landing seen by two sources, the line said while your own rules hold offers
-- back, and who a thank goes to when the name comes a second late.
--
-- Every scenario name starts with "third-favours:" so the mutations in
-- tests/mutations/third-favours.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, primeAuras, favourFrom =
	H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

local TOUCHED = { "IsInInstance", "IsResting", "DoEmote", "SendChatMessage", "C_ChatInfo", "C_Secrets",
	"C_FriendList", "GetCVar", "UnitLevel", "UnitExists", "UnitClass", "UnitPower", "UnitPowerMax",
	"UnitIsUnit" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

local emotes, whispers = {}, {}
local place, resting, plateValue = false, false, "1"
local levels, classes = {}, {}

-- One session. opts: flavour, class (a mage), names (unit -> name; the units that
-- exist besides you, Anna on nameplate1), unitClass (PRIEST), thank, unseen,
-- whisper, delay, ask (the thank switches, all off), before (ahead of the first
-- readings of your own buffs), unprimed (body runs with no baseline asked for).
local function with(scenario, opts, body)
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	local names = opts.names or { nameplate1 = { "Anna", "Aim" } }
	local plates = {}
	for unit in pairs(names) do
		if unit:find("^nameplate%d+$") then plates[#plates + 1] = unit end
	end
	table.sort(plates)
	Mock.nameplates = plates
	Mock.class = opts.class or "MAGE"
	Mock.unitClass = opts.unitClass or "PRIEST"
	emotes, whispers = {}, {}
	place, resting, plateValue, levels, classes = false, false, opts.plates or "1", {}, {}
	rawset(_G, "IsInInstance", function() return place ~= false, place or "none" end)
	rawset(_G, "IsResting", function() return resting end)
	rawset(_G, "DoEmote", function(emote, target) emotes[#emotes + 1] = { emote, target } end)
	rawset(_G, "C_ChatInfo", nil)
	rawset(_G, "SendChatMessage", function(text, channel, _, target)
		whispers[#whispers + 1] = { text = text, channel = channel, target = target }
	end)
	rawset(_G, "GetCVar", function(name)
		if name == "nameplateShowFriendlyPlayers" or name == "nameplateShowFriends" then return plateValue end
		return original.GetCVar and original.GetCVar(name) or nil
	end)
	rawset(_G, "UnitLevel", function(unit)
		if levels[unit] ~= nil then return levels[unit] end
		return original.UnitLevel(unit)
	end)
	rawset(_G, "UnitClass", function(unit)
		if classes[unit] then return classes[unit], classes[unit] end
		return original.UnitClass(unit)
	end)
	local undo = strangers(names)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.owed = true
		db.prompt.thankEmote = opts.thank == true
		db.prompt.thankUnseen = opts.unseen == true
		db.prompt.thankWhisper = opts.whisper == true
		db.prompt.thankDelay = opts.delay == true
		db.prompt.thankAsk = opts.ask == true
		if opts.before then opts.before(ns) end
		if not opts.unprimed then
			primeAuras(ns)
			if not ns.auraScan.primed then
				fail(scenario, "SKIPPED -- the baseline never settled")
				return
			end
		end
		Mock.printed = {}
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Power Word: Fortitude and Divine Spirit as this client numbers them.
local function fortitude(ns) return ns.BUFF_BY_ID[10938] and 10938 or 21562 end

local nextId = 15000
-- A buff landing with `source` as its caster (nil: the game names nobody).
local function land(ns, source, spell)
	nextId = nextId + 1
	return favourFrom(ns, source, spell or fortitude(ns), nextId)
end

local function said() return table.concat(Mock.printed, "\n") end
local function times(needle)
	local n = 0
	for _, line in ipairs(Mock.printed) do
		if line:find(needle, 1, true) then n = n + 1 end
	end
	return n
end
local function thanked(target)
	local n = 0
	for _, e in ipairs(emotes) do if e[2] == target then n = n + 1 end end
	return n
end
local function went()
	local out = {}
	for _, e in ipairs(emotes) do out[#out + 1] = tostring(e[1]) .. "->" .. tostring(e[2] or "nobody") end
	return #out > 0 and table.concat(out, ", ") or "none"
end
local function owedNames(ns)
	local out = {}
	for name in pairs(ns.owed) do out[#out + 1] = name end
	return #out > 0 and table.concat(out, ", ") or "nobody"
end
-- The clock run on in ticks of the scan, as the client runs it.
local function run(ns, seconds)
	for _ = 1, math.floor(seconds / 0.4 + 0.5) do
		Mock.runTimers(0.4)
		ns.addon:Tick()
	end
end

-- ------------------------------------------------ already on you after a loading screen
-- The client can hand your own buffs over seconds after the loading screen, and
-- two empty readings that agree settled the baseline on nothing: every buff in
-- the late list then read as a favour just done.
for _, case in ipairs({
	{ "named by the game", "nameplate1" },
	{ "with nobody named", nil },
}) do
	local scenario = "third-favours: a buff already on you after a loading screen is no favour (" .. case[1] .. ")"
	with(scenario, { thank = true, unseen = true, unprimed = true }, function(ns)
		Mock.auraCount, Mock.noAuras = 0, true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, false)
		run(ns, 2)
		if not ns.auraScan.primed then fail(scenario, "SKIPPED -- the empty list did not settle a baseline") return end
		Mock.noAuras = false
		-- Half an hour long, cast ten minutes ago: long before the loading screen.
		Mock.extraAuraDuration, Mock.extraAuraUntil = 1800, Mock.now + 1200
		land(ns, case[2])
		run(ns, 3)
		if next(ns.owed) then fail(scenario, "a buff from ten minutes ago left a debt to " .. owedNames(ns)) end
		if #emotes > 0 then fail(scenario, "a buff from ten minutes ago was thanked: " .. went()) end
		if times("buffed you") > 0 then fail(scenario, "chat said: " .. said()) end
	end)
end

do
	-- The other side: one that lands while the list is still coming is a favour.
	local scenario = "third-favours: a buff that lands just after a loading screen still counts"
	with(scenario, { thank = true, unprimed = true }, function(ns)
		Mock.auraCount, Mock.noAuras = 0, true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, false)
		run(ns, 2)
		Mock.noAuras = false
		Mock.extraAuraDuration, Mock.extraAuraUntil = 1800, Mock.now + 1800
		land(ns, "nameplate1")
		if not ns.owed["Anna Aim"] then fail(scenario, "a buff cast two seconds after the loading screen was not noticed") end
		if thanked("nameplate1") ~= 1 then fail(scenario, "it was not thanked: " .. went()) end
	end)
end

-- ------------------------------------------------------ a buff that landed in a fight
-- WoW Forever and retail withhold your own buffs while a fight lasts, so the
-- walk a fight's event asks for reads nothing; nothing asked again as it ended.
for _, case in ipairs({
	{ "the whole list withheld", function(on) Mock.auraBlackout = on end },
	{ "its spell withheld", function(on) Mock.extraAuraSpell = on and Mock.SECRET or 10938 end },
}) do
	local scenario = "third-favours: a buff given to you in a fight is noticed as the fight ends (" .. case[1] .. ")"
	with(scenario, { thank = true }, function(ns)
		Mock.inCombat = true
		ns.addon:PLAYER_REGEN_DISABLED()
		case[2](true)
		Mock.extraAura, Mock.extraAuraSource = 15900, "nameplate1"
		if Mock.extraAuraSpell == nil then Mock.extraAuraSpell = 10938 end
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 2)
		if next(ns.owed) then fail(scenario, "SKIPPED -- the fight withheld nothing: " .. owedNames(ns)) end
		case[2](false)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		run(ns, 1)
		if not ns.owed["Anna Aim"] then
			fail(scenario, "a second after the fight nobody is owed: the favour waits for your own buffs to change again")
		end
		-- As quiet about thanks as it would have been in the fight.
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 4)
		if #emotes > 0 then fail(scenario, "a buff from the fight was thanked after it: " .. went()) end
	end)
end

do
	-- The client still withholds them a moment after the fight (a keystone, a slow
	-- release): asked again until it answers, and not once a tick while it says no.
	local scenario = "third-favours: your buffs still withheld after the fight are read once the client lets go"
	with(scenario, { thank = true }, function(ns)
		local secret = true
		rawset(_G, "C_Secrets", setmetatable({ ShouldAurasBeSecret = function() return secret end },
			{ __index = original.C_Secrets or C_Secrets }))
		Mock.inCombat = true
		Mock.auraBlackout = true
		Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = 15901, 10938, "nameplate1"
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 1)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		local walks = 0
		local scan = ns.ScanOwnBuffs
		ns.ScanOwnBuffs = function(...) walks = walks + 1 return scan(...) end
		run(ns, 20)
		if walks > 1 then fail(scenario, walks .. " walks of your buffs while the client said they are withheld") end
		secret, Mock.auraBlackout = false, false
		run(ns, 1)
		ns.ScanOwnBuffs = scan
		if not ns.owed["Anna Aim"] then fail(scenario, "nobody was owed once the client let go") end
		if #emotes > 0 then fail(scenario, "a buff from the fight was thanked after it: " .. went()) end
	end)
end

do
	-- The client lets go between two ticks, and says so with a change to your own
	-- buffs: what that walk finds is the fight's all the same, owed and not thanked.
	local scenario = "third-favours: a change to your buffs right after a hidden fight thanks nobody for the fight's"
	with(scenario, { thank = true }, function(ns)
		Mock.inCombat = true
		Mock.auraBlackout = true
		Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = 15902, 10938, "nameplate1"
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 1)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.auraBlackout = false
		ns.addon:UNIT_AURA(nil, "player")
		if not ns.owed["Anna Aim"] then fail(scenario, "nobody was owed once the client let go") end
		if #emotes > 0 then fail(scenario, "a buff from the fight was thanked after it: " .. went()) end
		-- And one that lands once that is settled is thanked as ever.
		run(ns, 1)
		wipe(ns.owed)
		land(ns, "nameplate1", 27841)
		if thanked("nameplate1") ~= 1 then fail(scenario, "a buff after the fight was not thanked: " .. went()) end
	end)
end

do
	-- A client that goes on refusing without saying why is not asked for ever.
	local scenario = "third-favours: a list refused after a fight is asked for a while and then left alone"
	with(scenario, {}, function(ns)
		Mock.inCombat = true
		Mock.auraBlackout = true
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 1)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		local walks = 0
		local scan = ns.ScanOwnBuffs
		ns.ScanOwnBuffs = function(...) walks = walks + 1 return scan(...) end
		run(ns, 60)
		ns.ScanOwnBuffs = scan
		if walks < 2 then fail(scenario, "asked " .. walks .. " times in the minute after the fight") end
		if walks > 40 then fail(scenario, walks .. " walks of your buffs in a minute, each of them refused") end
	end)
end

do
	-- A /reload into a long fight: every try to settle is spent inside it, and the
	-- first favour after it was filed as a buff you already had.
	local scenario = "third-favours: the first buff after a /reload in a long fight is noticed"
	with(scenario, { unprimed = true }, function(ns)
		Mock.inCombat = true
		Mock.auraBlackout = true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, true)
		run(ns, 60)
		if ns.auraScan.primed then fail(scenario, "SKIPPED -- the baseline settled in the fight") return end
		Mock.auraBlackout = false
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		run(ns, 2)
		land(ns, "nameplate1")
		if not ns.owed["Anna Aim"] then fail(scenario, "the first buff after the fight was taken for one you already had") end
	end)
end
