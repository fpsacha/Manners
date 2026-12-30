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

-- One session. opts: flavour (WoW Forever), class (a mage), names (unit -> name; the units that
-- exist besides you, Anna on nameplate1), unitClass (PRIEST), thank, unseen,
-- whisper, delay, ask (the thank switches, all off), before (ahead of the first
-- readings of your own buffs), unprimed (body runs with no baseline asked for).
local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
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
	-- That one alone, the list itself open.
	{ "its spell withheld", function(on) Mock.fightHides = false Mock.extraAuraSpell = on and Mock.SECRET or 10938 end },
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
	-- A withheld list can come as an empty one: right after the fight, with the client
	-- still saying that your buffs are hidden, it does not mean that you wear none.
	local scenario = "third-favours: an empty list is not believed while the client says your buffs are withheld"
	with(scenario, { thank = true }, function(ns)
		local secret = true
		rawset(_G, "C_Secrets", setmetatable({ ShouldAurasBeSecret = function() return secret end },
			{ __index = original.C_Secrets or C_Secrets }))
		Mock.inCombat = true
		Mock.auraBlackout = true
		Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = 15904, 10938, "nameplate1"
		ns.addon:UNIT_AURA(nil, "player")
		run(ns, 1)
		-- One more change to them as the fight ends, which has the walk made at once.
		ns.addon:UNIT_AURA(nil, "player")
		Mock.inCombat = false
		Mock.auraBlackout, Mock.noAuras, Mock.extraAura = false, true, nil
		ns.addon:PLAYER_REGEN_ENABLED()
		if ns.auraScan.doubt ~= "empty" then fail(scenario, "SKIPPED -- the list did not read as empty: " .. tostring(ns.auraScan.doubt)) end
		secret, Mock.noAuras, Mock.extraAura = false, false, 15904
		run(ns, 1)
		if not ns.owed["Anna Aim"] then fail(scenario, "nobody was owed once the client let go") end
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

-- -------------------------------------------------------- one landing, seen twice
-- Classic Era: the combat log names Petra from her GUID, and the aura scan reads the
-- same landing with nobody in it. Mock's default log line is hers, Fortitude 21562.
local function classic(scenario, opts, body)
	opts.flavour = opts.flavour or "vanilla"
	opts.names = opts.names or {}
	with(scenario, opts, function(ns)
		if not ns.combatLogArmed then fail(scenario, "SKIPPED -- the log is not armed") return end
		body(ns)
	end)
end
local function fromTheLog(ns) ns.addon:COMBAT_LOG_EVENT_UNFILTERED() end

do
	local scenario = "third-favours: classic: a buff the combat log named is not said to have nobody behind it"
	classic(scenario, { plates = "0" }, function(ns)
		local givers = {}
		local note = ns.AskNoteGiver
		ns.AskNoteGiver = function(name, key) givers[#givers + 1] = tostring(name) return note(name, key) end
		fromTheLog(ns)
		if not ns.owed.Petra then fail(scenario, "SKIPPED -- the log filed no debt") ns.AskNoteGiver = note return end
		local text = said()
		text = text .. "\n" .. land(ns, nil, 21562)
		run(ns, 2)
		ns.AskNoteGiver = note
		text = text .. "\n" .. said()
		if not text:find("on the prompt", 1, true) then fail(scenario, "SKIPPED -- no line promised the prompt: " .. text) end
		if text:find("would not say who", 1, true) or text:find("could not tell who", 1, true) then
			fail(scenario, "one buff was named and then said to have nobody behind it: " .. text)
		end
		if givers[#givers] ~= "Petra" then fail(scenario, "who gave it was forgotten again: " .. table.concat(givers, ", ")) end
	end)
end

-- The log is a reason to say nothing only where it reads the line and says so itself: with
-- People who buff me off it does not, and a rogue's favour is read and passed over in silence.
for _, case in ipairs({
	{ "a rogue on Classic Era", "vanilla", "ROGUE", true },
	{ "a rogue on Burning Crusade", "tbc", "ROGUE", true },
	{ "a rogue on Mists", "mists", "ROGUE", true },
	{ "a rogue who returns nothing", "vanilla", "ROGUE", false },
	{ "a mage who returns nothing", "vanilla", "MAGE", false },
}) do
	local scenario = "third-favours: classic: a stranger's buff that nobody is thanked for says the nameplates are why (" .. case[1] .. ")"
	classic(scenario, { flavour = case[2], class = case[3], thank = true, plates = "0" }, function(ns)
		ns.db.profile.sources.owed = case[4]
		fromTheLog(ns)
		local text = said()
		text = text .. "\n" .. land(ns, nil, 21562)
		run(ns, 2)
		text = text .. "\n" .. said()
		if #emotes > 0 then fail(scenario, "SKIPPED -- somebody was thanked: " .. went()) end
		if not text:find("so nobody was thanked: friendly nameplates are off", 1, true) then
			fail(scenario, "no line says the nameplates are why: " .. text)
		end
	end)
end

do
	-- Whispered by name, they were told who it was, and thanked.
	local scenario = "third-favours: classic: a rogue whose thank-you went by name is not told that nobody was named"
	classic(scenario, { class = "ROGUE", thank = true, unseen = true, whisper = true, plates = "0" }, function(ns)
		fromTheLog(ns)
		if #whispers ~= 1 then fail(scenario, "SKIPPED -- " .. #whispers .. " whispers by name") end
		local text = said()
		text = text .. "\n" .. land(ns, nil, 21562)
		run(ns, 2)
		text = text .. "\n" .. said()
		if text:find("nameplates", 1, true) then fail(scenario, "a line says nobody was named: " .. text) end
	end)
end

-- Bert's Wisdom, read off his nameplate, and then somebody else's over it with nobody named:
-- kept as his, the ask for a second blessing goes to the one who has just given it.
for _, case in ipairs({
	{ "the log does not read it", false, "Player-1-PETRA" },
	{ "the client cannot name them", true, "Player-1-NOBODY" },
}) do
	local scenario = "third-favours: classic: a blessing that named nobody forgets who gave the last one (" .. case[1] .. ")"
	classic(scenario, { class = "DRUID", unitClass = "PALADIN", thank = true,
		names = { nameplate1 = { "Bert" } } }, function(ns)
		ns.db.profile.sources.owed = case[2]
		local wisdom = ns.FindBuff("PALADIN", "wisdom").ranks[1]
		local function giver()
			local rec = ns.Ask.givers["PALADIN\0wisdom"]
			return rec and rec.name
		end
		land(ns, "nameplate1", wisdom)
		if giver() ~= "Bert" then fail(scenario, "SKIPPED -- Bert was not read off his nameplate: " .. tostring(giver())) return end
		Mock.unitNames.nameplate1 = nil
		Mock.advance(60)
		Mock.cleu = { subevent = "SPELL_AURA_APPLIED", auraType = "BUFF", sourceGUID = case[3], spellId = wisdom }
		fromTheLog(ns)
		land(ns, nil, wisdom)
		run(ns, 2)
		Mock.cleu = nil
		if giver() ~= nil then fail(scenario, "the giver is still " .. tostring(giver())) end
	end)
end

do
	-- The log's record has no token to read, but a nameplate may hold them: flagged for
	-- PvP they are held back by the default rule, and the line says so.
	local scenario = "third-favours: classic: a flagged player the combat log names is not promised a buff back"
	classic(scenario, { names = { nameplate1 = { "Petra" } } }, function(ns)
		if ns.db.profile.filters.skipPvP ~= true then fail(scenario, "SKIPPED -- the PvP rule is not on by default") end
		Mock.pvp = { nameplate1 = true, player = false }
		fromTheLog(ns)
		if not ns.owed.Petra then fail(scenario, "SKIPPED -- the log filed no debt") return end
		if times("flagged for PvP") ~= 1 then fail(scenario, "the line does not say she is flagged: " .. said()) end
		if times("on the prompt") > 0 then fail(scenario, "a prompt the PvP rule holds back was promised: " .. said()) end
	end)
end

do
	-- And their level, for a player who skips people below one.
	local scenario = "third-favours: classic: a low level the combat log names is not promised a buff back"
	classic(scenario, { names = { nameplate1 = { "Petra" } } }, function(ns)
		ns.db.profile.filters.minLevel = 40
		levels.nameplate1 = 12
		fromTheLog(ns)
		if not ns.owed.Petra then fail(scenario, "SKIPPED -- the log filed no debt") return end
		if times("on the prompt") > 0 then fail(scenario, "a prompt the level rule holds back was promised: " .. said()) end
	end)
end

-- -------------------------------------------------- your own rules hold offers back
-- The line said "on the prompt" where the queue offers nobody, and the whispered
-- thank-you, for "people I can't buff back", stayed unsaid.
local HELD = {
	{ "in a city", function(f) f.quietInTowns = true resting = true end },
	{ "in a dungeon", function(f) f.quietInInstances = true place = "party" end, true },
	{ "below the level", function(f) f.minLevel = 40 levels.nameplate1 = 12 end },
	{ "keeping your mana", function(f)
		f.manaFloor, f.manaFloorKeeps = 50, "self"
		rawset(_G, "UnitPowerMax", function() return 1000 end)
		rawset(_G, "UnitPower", function() return 100 end)
	end },
}
for _, case in ipairs(HELD) do
	local scenario = "third-favours: a favour your own rules hold back is not promised on the prompt (" .. case[1] .. ")"
	with(scenario, { whisper = true }, function(ns)
		case[2](ns.db.profile.filters)
		land(ns, "nameplate1")
		if not ns.owed["Anna Aim"] then fail(scenario, "SKIPPED -- the favour was not owed") return end
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.name == "Anna Aim" then fail(scenario, "SKIPPED -- the queue offers her all the same") end
		end
		if times("on the prompt") > 0 then fail(scenario, "a prompt that never comes was promised: " .. said()) end
		if times("your own settings hold offers back") ~= 1 then fail(scenario, "the line does not say why: " .. said()) end
		-- Chat stays shut in a dungeon, the whisper with it (Held).
		if not case[3] and #whispers ~= 1 then fail(scenario, #whispers .. " whispered thank-yous for somebody nothing goes back to") end
	end)
end

do
	-- Somebody you target is offered in town as ever, so the prompt is theirs.
	local scenario = "third-favours: your target is still promised the prompt in a city that is held back"
	with(scenario, { whisper = true, names = { nameplate1 = { "Anna", "Aim" }, target = { "Anna", "Aim" } } }, function(ns)
		ns.db.profile.filters.quietInTowns, resting = true, true
		land(ns, "nameplate1")
		if times("returning the favour is on the prompt") ~= 1 then fail(scenario, "the line does not promise the prompt: " .. said()) end
		if #whispers > 0 then fail(scenario, "somebody you can buff back was whispered") end
		ns.db.profile.filters.quietTargets = true
		wipe(ns.owed)
		Mock.advance(60)
		land(ns, "nameplate1")
		if times("your own settings hold offers back") ~= 1 then
			fail(scenario, "with targets held back too, the line promises the prompt: " .. said())
		end
	end)
end

do
	-- Only in cities and inns holds back passers-by alone: a favour is offered out there.
	local scenario = "third-favours: a rule for passers-by alone does not stop a favour's promise"
	with(scenario, {}, function(ns)
		ns.db.profile.filters.restingOnly = true
		land(ns, "nameplate1")
		if times("returning the favour is on the prompt") ~= 1 then fail(scenario, "the line does not promise the prompt: " .. said()) end
	end)
end

-- ------------------------------------------------------------ one line for two buffs
do
	local scenario = "third-favours: two buffs from one passer-by are one line in chat"
	with(scenario, {}, function(ns)
		land(ns, "nameplate1", 10938)
		local text = said()
		Mock.advance(1.5)
		text = text .. "\n" .. land(ns, "nameplate1", 27841)
		local _, lines = text:gsub("buffed you", "")
		if lines ~= 1 then fail(scenario, lines .. " lines for a Fortitude and a Divine Spirit: " .. text) end
		if not (ns.owed["Anna Aim"] and ns.owed["Anna Aim"].said) then
			fail(scenario, "the debt does not know a line promised the prompt")
		end
		Mock.advance(20)
		land(ns, "nameplate1", 10938)
		if times("buffed you") ~= 1 then fail(scenario, "a buff twenty seconds later said nothing: " .. said()) end
	end)
end

-- -------------------------------------------------- the nameplates line, by who reads it
-- A rogue has nothing to buff back with, a warrior nothing for a stranger, and a mage
-- with People who buff me off asked for none of it.
for _, case in ipairs({
	{ "a rogue who thanks with an emote", { class = "ROGUE", thank = true } },
	{ "a rogue who thanks whoever it was", { class = "ROGUE", thank = true, unseen = true } },
	{ "a rogue who whispers", { class = "ROGUE", whisper = true } },
	{ "a warrior", { class = "WARRIOR", thank = true, unseen = true, before = function(ns)
		Mock.knownSpells = {}
		for _, id in ipairs(ns.FindBuff("WARRIOR", "battleshout").ranks) do Mock.knownSpells[id] = true end
		ns.ProbeCapabilities()
	end } },
	{ "a mage who returns nothing", { class = "MAGE", thank = true, before = function(ns) ns.db.profile.sources.owed = false end } },
}) do
	local scenario = "third-favours: the nameplates line talks of buffing back only to who does (" .. case[1] .. ")"
	case[2].plates = "0"
	case[2].names = {}
	with(scenario, case[2], function(ns)
		if case[2].class == "WARRIOR" and #ns.CastableBuffs() == 0 then fail(scenario, "SKIPPED -- no shout learned") end
		local text = land(ns, nil)
		run(ns, 2)
		text = text .. "\n" .. said()
		if not text:find("friendly nameplates are off", 1, true) then fail(scenario, "no line says the nameplates are why: " .. text) end
		if text:find("buff them back", 1, true) then fail(scenario, "the line speaks of buffing back: " .. text) end
		local offered = text:find("Thank them even when I can't see who it was", 1, true) ~= nil
		if offered ~= (case[2].thank == true and case[2].unseen ~= true) then
			fail(scenario, "the switch that thanks them all the same is " .. (offered and "" or "not ") .. "named: " .. text)
		end
	end)
end

-- ------------------------------------------------------------------ player housing
do
	-- "neighborhood" and "interior", as Blizzard's own InstanceDifficulty.lua names the
	-- kinds of place (live branch): somewhere to meet people, not a dungeon.
	for _, kind in ipairs({ "neighborhood", "interior" }) do
		local scenario = "third-favours: mainline: a buff in a housing " .. kind .. " is thanked and offered back"
		with(scenario, { flavour = "mainline", thank = true }, function(ns)
			place = kind
			ns.db.profile.filters.quietInInstances = true
			land(ns, "nameplate1")
			if thanked("nameplate1") ~= 1 then
				local log = ns.thankLog.skipped
				fail(scenario, "nobody was thanked: " .. tostring(log and log.why))
			end
			if ns.PlaceHold(Mock.now) ~= nil then fail(scenario, "the dungeon switch holds offers back: " .. tostring(ns.PlaceHold(Mock.now))) end
			place = "party"
			if ns.PlaceHold(Mock.now) ~= "instances" then fail(scenario, "SKIPPED -- the dungeon switch holds nothing in a dungeon") end
		end)
	end
end

-- --------------------------------------------- an emote of your own, in Korean and Chinese
-- Those languages put no space beside a name, so the emote you had just sent somebody
-- was never seen to name them, and Manners thanked them again.
for _, case in ipairs({
	{ "Korean", "당신은 %s에게 감사해 합니다.", { "Anna", "Aim" } },
	{ "simplified Chinese", "你对%s表示感谢。", { "Anna", "Aim" } },
	{ "traditional Chinese", "你對%s表示感謝。", { "Anna", "Aim" } },
	-- Any emote of yours at somebody counts, not a thank alone: one with words before the
	-- name, and one with a word after it past a space (EmotesTextData, koKR).
	{ "Korean, words before the name", "당신은 화난 얼굴로 %s에게 주먹을 치켜세웁니다.", { "Anna", "Aim" } },
	{ "Korean, a space after the name", "당신은 %s 앞에서 폴짝폴짝 뜁니다.", { "Anna", "Aim" } },
	{ "Korean, a Korean name", "당신은 %s에게 감사해 합니다.", { "안나" } },
	{ "simplified Chinese, a Chinese name", "你对%s表示感谢。", { "安娜" } },
}) do
	local scenario = "third-favours: somebody you thanked yourself is not thanked again (" .. case[1] .. ")"
	with(scenario, { thank = true, names = { nameplate1 = case[3] } }, function(ns)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", case[2]:format(case[3][1]), UnitName("player"))
		Mock.advance(2)
		land(ns, "nameplate1")
		if #emotes > 0 then fail(scenario, "thanked a second time: " .. went()) end
		-- Somebody whose name only starts the same way is somebody else.
		if case[3][2] then
			Mock.advance(400)
			Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", case[2]:format("Annabelle"), UnitName("player"))
			Mock.advance(2)
			land(ns, "nameplate1")
			if #emotes ~= 1 then fail(scenario, "Annabelle was taken for Anna: " .. went()) end
		end
	end)
end

-- ------------------------------------------------ a thank held for the name
-- Thank them even when I can't see who it was: the emote went at nobody as the buff
-- landed, and a second later Manners named the one priest in sight and could not thank her.
local UNSEEN = { thank = true, unseen = true }
do
	local scenario = "third-favours: the only possible caster is thanked by name, not everybody around"
	with(scenario, UNSEEN, function(ns)
		land(ns, nil)
		if #emotes > 0 then fail(scenario, "thanked before the name had its second: " .. went()) end
		run(ns, 2)
		if #emotes ~= 1 or thanked("nameplate1") ~= 1 then fail(scenario, "the thanks made: " .. went()) end
		if not ns.owed["Anna Aim"] then fail(scenario, "SKIPPED -- Anna was not named") end
	end)
end

do
	local scenario = "third-favours: the prompt asks to thank the only possible caster by name"
	with(scenario, { thank = true, unseen = true, ask = true, class = "ROGUE" }, function(ns)
		land(ns, nil)
		run(ns, 2)
		local offered = {}
		for _, entry in ipairs(ns.BuildQueue()) do offered[#offered + 1] = entry.name end
		if #offered ~= 1 or offered[1] ~= "Anna Aim" then
			fail(scenario, "the prompt offers to thank: " .. (table.concat(offered, ", ")))
		end
	end)
end

do
	local scenario = "third-favours: nobody is thanked when the only possible caster is on your ignore list"
	with(scenario, UNSEEN, function(ns)
		rawset(_G, "C_FriendList", setmetatable({
			IsIgnored = function(unit) return unit == "nameplate1" or unit == "Anna Aim" end,
			IsIgnoredByGuid = function() return false end,
			GetNumIgnores = function() return 1 end,
		}, { __index = original.C_FriendList or {} }))
		land(ns, nil)
		run(ns, 4)
		if #emotes > 0 then fail(scenario, "somebody on your ignore list was thanked: " .. went()) end
	end)
end

do
	local scenario = "third-favours: clearing a target thanks a caster who went out of sight"
	with(scenario, UNSEEN, function(ns)
		land(ns, nil)
		Mock.unitNames.nameplate1 = nil
		Mock.unitNames.target = { "Bo", "Brisk" }
		classes.target = "WARRIOR"
		run(ns, 3)
		if #emotes ~= 0 then return fail(scenario, "thanked the unrelated target") end
		Mock.unitNames.target = nil
		ns.addon:PLAYER_TARGET_CHANGED()
		run(ns, 2)
		if #emotes ~= 1 or emotes[1][2] ~= nil then fail(scenario, "expected one untargeted thank, got " .. went()) end
	end)
end

for _, case in ipairs({
	{ "out of sight a moment later", function(ns)
		land(ns, nil)
		Mock.unitNames.nameplate1 = nil
	end },
	{ "a cast that was not a player's", function(ns)
		Mock.unitNames.nameplate2 = { "Mira", "Mob" }
		ns.nameplateUnits.nameplate2 = true
		classes.nameplate2 = "WARRIOR"
		local real = UnitIsPlayer
		rawset(_G, "UnitIsPlayer", function(unit) if unit == "nameplate2" then return false end return real(unit) end)
		Mock.frameEvent("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "Cast-third-1", 10938)
		rawset(_G, "UnitIsPlayer", real)
		land(ns, nil)
	end },
	{ "named by their own Manners, out of sight", function(ns)
		land(ns, nil)
		ns.addon:CHAT_MSG_ADDON(nil, "Manners", "B1:10938", "WHISPER", "Zoe Zest")
		if not ns.owed["Zoe Zest"] then fail("third-favours: held", "SKIPPED -- the message named nobody") end
	end },
}) do
	local scenario = "third-favours: a thank held for a name that cannot be used still goes out (" .. case[1] .. ")"
	with(scenario, UNSEEN, function(ns)
		case[2](ns)
		run(ns, 3)
		if #emotes ~= 1 or emotes[1][2] ~= nil then fail(scenario, "the thanks made: " .. went()) end
	end)
end

do
	-- Held over the end of a fight, it is still the fight's.
	local scenario = "third-favours: a thank held for the name is not made for a buff from the fight"
	with(scenario, UNSEEN, function(ns)
		Mock.inCombat = true
		Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = 15903, 10938, nil
		ns.addon:UNIT_AURA(nil, "player")
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.unitNames.nameplate1 = nil
		run(ns, 3)
		if #emotes > 0 then fail(scenario, "a buff from the fight was thanked: " .. went()) end
	end)
end

-- ----------------------------------------------------- two givers and the pause
do
	-- Without the pause the second is thanked once the ten seconds between two thanks are
	-- over (issue 124); with it, never.
	local scenario = "third-favours: with the pause before thanking, the second of two givers is thanked too"
	with(scenario, { thank = true, delay = true,
		names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bo", "Brisk" } } }, function(ns)
		land(ns, "nameplate1")
		Mock.advance(0.6)
		land(ns, "nameplate2")
		run(ns, 8)
		if #emotes ~= 1 or thanked("nameplate1") ~= 1 then fail(scenario, "in the first eight seconds: " .. went()) end
		run(ns, 12)
		if #emotes ~= 2 or thanked("nameplate2") ~= 1 then fail(scenario, "twenty seconds on: " .. went()) end
	end)
end
