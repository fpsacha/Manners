-- Who buffed you, where the aura names nobody: the one player who could have cast it,
-- the walk a fight's last moments left due, the memory of your target, and a caster's
-- Manners message (Favours.lua). Every scenario starts with "hunt41-notice: ".
--
-- Each runs its state and a near miss that differs in one thing and works today; where
-- the near miss does not work the scenario says SKIPPED, since the setup proves nothing.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, primeAuras = H.strangers, H.freshPrompt, H.primeAuras

local TOUCHED = { "IsInInstance", "DoEmote", "GetCVar", "UnitClass", "UnitLevel", "UnitIsVisible",
	"C_UnitAuras", "C_Secrets", "UnitGUID", "UnitIsUnit", "UnitIsDeadOrGhost", "UnitIsConnected" }
local FORTITUDE = 10938

-- One session on WoW Forever, you a priest. opts: names (unit -> name), class (unit ->
-- class token; PRIEST), level (unit -> level), group (GetNumGroupMembers), hidden (unit ->
-- true: UnitIsVisible says false), plates (friendly nameplates CVar, "1").
local function with(scenario, opts, body)
	local original = {}
	for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "PRIEST"
	Mock.unitClass = "PRIEST"
	Mock.knownSpells = { [10938] = true, [10937] = true, [2791] = true, [1245] = true, [1244] = true, [1243] = true }
	Mock.groupSize = opts.group or 0
	Mock.nameplates = {}
	for unit in pairs(opts.names) do
		if unit:find("^nameplate%d+$") then Mock.nameplates[#Mock.nameplates + 1] = unit end
	end
	table.sort(Mock.nameplates)
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "DoEmote", function() end)
	rawset(_G, "GetCVar", function(name)
		if name == "nameplateShowFriendlyPlayers" or name == "nameplateShowFriends" then return opts.plates or "1" end
		return original.GetCVar and original.GetCVar(name) or nil
	end)
	rawset(_G, "UnitClass", function(unit)
		local class = opts.class and opts.class[unit]
		if class then return class, class end
		return original.UnitClass(unit)
	end)
	rawset(_G, "UnitLevel", function(unit)
		return opts.level and opts.level[unit] or original.UnitLevel(unit)
	end)
	-- A plain bool on every client (UnitDocumentation.lua, UnitIsVisible: "result", bool, no
	-- SecretWhen), false for a group member the client does not have in sight (Queue.lua,
	-- BuildQueue, reads it so).
	rawset(_G, "UnitIsVisible", function(unit)
		return UnitExists(unit) == true and not (opts.hidden and opts.hidden[unit])
	end)
	local undo = strangers(opts.names)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.sources.owed = true
		primeAuras(ns)
		if not ns.auraScan.primed or not ns.castWatch.armed then
			fail(scenario, "SKIPPED -- the baseline never settled, or the cast watch was not armed")
			return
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

local nextId = 9900
local function land(ns, source, spell)
	nextId = nextId + 1
	Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = nextId, spell or FORTITUDE, source
	ns.addon:UNIT_AURA(nil, "player")
end
local function ticks(ns, seconds)
	for _ = 1, math.floor(seconds / 0.4 + 0.5) do
		Mock.runTimers(0.4)
		ns.addon:Tick()
	end
end
local function owed(ns)
	local out = {}
	for name in pairs(ns.owed) do out[#out + 1] = name end
	table.sort(out)
	return #out > 0 and table.concat(out, ", ") or "nobody"
end
local function outcome(ns)
	local last = ns.lastFavour or {}
	return ("owed: %s; the landing was filed as %s (%s); said: %s"):format(owed(ns), tostring(last.fate),
		tostring(last.why), (table.concat(Mock.printed, " / ")))
end

-- ------------------------------------------------ a group member out of sight
-- Runs one landing nobody is named for, and hands back who is owed and the whole outcome.
local function landing(scenario, opts)
	local who, text
	with(scenario, opts, function(ns)
		land(ns, nil)
		Mock.runTimers(2)
		who, text = owed(ns), outcome(ns)
	end)
	return who, text
end

do
	local scenario = "hunt41-notice: a group member the game says is out of sight is not named for a stranger's buff"
	local names = { party1 = { "Pia", "Party" } }
	local near = landing(scenario, { names = names, group = 2, plates = "0" })
	local far, text = landing(scenario, { names = names, group = 2, plates = "0", hidden = { party1 = true } })
	if near ~= nil and near ~= "Pia Party" then
		fail(scenario, "SKIPPED -- the group's priest in sight was not named: " .. near)
	elseif far ~= nil and far ~= "nobody" then
		fail(scenario, "a priest in another zone was named for it: " .. text)
	end
end

do
	local scenario = "hunt41-notice: a group member out of sight does not hide the one player beside you who could have cast it"
	local names = { party1 = { "Pia", "Party" }, nameplate1 = { "Anna", "Aim" } }
	local control = landing(scenario, { names = names, group = 2, hidden = { party1 = true }, class = { party1 = "WARRIOR" } })
	local who, text = landing(scenario, { names = names, group = 2, hidden = { party1 = true } })
	if control ~= nil and control ~= "Anna Aim" then
		fail(scenario, "SKIPPED -- with a warrior far away Anna was not named: " .. control)
	elseif who ~= nil and who ~= "Anna Aim" then
		fail(scenario, "with a priest far away Anna, alone beside you, was not named: " .. text)
	end
end

-- --------------------------------------------------- the fight's last moments
-- Auras stay withheld a moment past the end of the fight, answered as the mock answers in
-- one: reading a slot throws and ShouldAurasBeSecret says true (SecretPredicateAPI
-- Documentation.lua). The addon allows for it already (Favours.lua, FlushOwnScan).
do
	local scenario = "hunt41-notice: a favour from the fight's last moment is looked for again once the client lets go of your auras"
	local function run(beforeTick)
		local who, text
		with(scenario, { names = { nameplate1 = { "Anna", "Aim" } } }, function(ns)
			local hidden = false
			local auras, secrets = C_UnitAuras, C_Secrets
			rawset(_G, "C_UnitAuras", setmetatable({ GetAuraDataByIndex = function(...)
				if hidden then error("Auras cannot be accessed when secret while tainted", 2) end
				return auras.GetAuraDataByIndex(...)
			end }, { __index = auras }))
			rawset(_G, "C_Secrets", setmetatable({ ShouldAurasBeSecret = function()
				return hidden or secrets.ShouldAurasBeSecret()
			end }, { __index = secrets }))
			Mock.inCombat, hidden = true, true
			ns.addon:PLAYER_REGEN_DISABLED()
			ticks(ns, 2)
			land(ns, "nameplate1")
			if beforeTick then ticks(ns, 0.4) end
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
			if next(ns.owed) then fail(scenario, "SKIPPED -- the auras were read while withheld") end
			ticks(ns, 0.8)
			hidden = false
			ticks(ns, 16)
			who, text = owed(ns), outcome(ns)
		end)
		return who, text
	end
	local control = run(true)
	local who, text = run(false)
	if control ~= nil and control ~= "Anna Aim" then
		fail(scenario, "SKIPPED -- landing before the last tick, it was not found either: " .. control)
	elseif who ~= nil and who ~= "Anna Aim" then
		fail(scenario, "landing after the last tick it was not found 16 s after the auras could be read: " .. text)
	end
end

-- ------------------------------------------------------- a target held a while
do
	local scenario = "hunt41-notice: somebody you had targeted for a while still counts as seen just after you let go"
	local function run(held)
		local who, text
		local names = {}
		with(scenario, { names = names, plates = "0" }, function(ns)
			names.target = { "Tara", "Target" }
			ns.addon:PLAYER_TARGET_CHANGED()
			ticks(ns, held)
			names.target = nil
			ns.addon:PLAYER_TARGET_CHANGED()
			Mock.runTimers(1)
			Mock.printed = {}
			land(ns, nil)
			Mock.runTimers(2)
			who, text = owed(ns), outcome(ns)
		end)
		return who, text
	end
	local control = run(12)
	local who, text = run(18)
	if control ~= nil and control ~= "Tara Target" then
		fail(scenario, "SKIPPED -- held for 12 s she was not named either: " .. control)
	elseif who ~= nil and who ~= "Tara Target" then
		fail(scenario, "held for 18 s and let go of a second before it landed, she was not named: " .. text)
	end
end

-- ---------------------------------------------- one message names one landing
do
	local scenario = "hunt41-notice: a caster's Manners message is spent on the landing their own aura already named"
	-- Cara, a second priest in sight, makes the later landing ambiguous on its own.
	local function run(told, reversed)
		local who, text
		with(scenario, { names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Cara", "Calm" } } }, function(ns)
			local function message()
				if told then ns.addon:CHAT_MSG_ADDON(nil, "Manners", "B1:" .. FORTITUDE, "WHISPER", "Anna Aim") end
			end
			if not reversed then message() end
			Mock.extraAuraUntil = Mock.now + 3600
			land(ns, "nameplate1")
			if reversed then message() end
			if owed(ns) ~= "Anna Aim" then fail(scenario, "SKIPPED -- the first landing was not Anna's: " .. outcome(ns)) return end
			wipe(ns.owed)
			Mock.runTimers(3)
			Mock.printed = {}
			-- The same buff again, its end moved: a new cast, the aura naming nobody.
			nextId = nextId - 1
			Mock.extraAuraUntil = Mock.now + 3600
			land(ns, nil)
			Mock.runTimers(2)
			who, text = owed(ns), outcome(ns)
		end)
		return who, text
	end
	local control = run(false)
	if control ~= nil and control ~= "nobody" then
		fail(scenario, "SKIPPED -- without a message the second landing names somebody: " .. control)
	else
		for _, reversed in ipairs({ false, true }) do
			local who, text = run(true, reversed)
			if who ~= nil and who ~= "nobody" then
				fail(scenario, ("a message that came %s the first landing named the second too: %s"):format(
					reversed and "after" or "before", text))
			end
		end
	end
end

local function claim(ns, sender, spell)
	ns.addon:CHAT_MSG_ADDON(nil, "Manners", "B1:" .. (spell or FORTITUDE), "WHISPER", sender)
end

do
	local scenario = "hunt41-notice: another buff from the same priest leaves the first message spent"
	for _, timing in ipairs({ "early", "late", "new giver", "expired" }) do
		local names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Cara", "Calm" } }
		with(scenario, { names = names }, function(ns)
			if timing == "early" then claim(ns, "Anna Aim", 1243) end
			land(ns, "nameplate1")
			if owed(ns) ~= "Anna Aim" then fail(scenario, "the named landing was lost") return end
			Mock.runTimers(1.6)
			land(ns, "nameplate1", ns.FindBuff("PRIEST", "spirit").ranks[1])
			Mock.runTimers(timing == "expired" and 3 or 0.5)
			wipe(ns.owed)
			if timing ~= "early" then claim(ns, "Anna Aim", 1243) end
			if timing == "new giver" then claim(ns, "Cara Calm") end
			land(ns, nil)
			Mock.runTimers(2)
			local want = timing == "new giver" and "Cara Calm" or timing == "expired" and "Anna Aim" or "nobody"
			if owed(ns) ~= want then fail(scenario, timing .. " wanted " .. want .. ", " .. outcome(ns)) end
		end)
	end
end

do
	local scenario = "hunt41-notice: a discarded message stays spent after the original landing ages out"
	local names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Cara", "Calm" } }
	with(scenario, { names = names }, function(ns)
		land(ns, "nameplate1")
		Mock.runTimers(2)
		claim(ns, "Anna Aim")
		Mock.runTimers(2.5)
		land(ns, "nameplate2", ns.FindBuff("PRIEST", "spirit").ranks[1])
		wipe(ns.owed)
		land(ns, nil)
		Mock.runTimers(2)
		if owed(ns) ~= "nobody" then fail(scenario, "reused a discarded message, " .. outcome(ns)) end
	end)
end

do
	local scenario = "hunt41-notice: a repeat message cannot break a tie between two casters"
	with(scenario, { names = {} }, function(ns)
		claim(ns, "Anna Aim")
		claim(ns, "Cara Calm")
		land(ns, nil)
		claim(ns, "Anna Aim")
		Mock.runTimers(2)
		if owed(ns) ~= "nobody" or not ns.lastFavour or ns.lastFavour.why ~= "several" then
			fail(scenario, "credited one of two conflicting messages, " .. outcome(ns))
		end
	end)
end

do
	local scenario = "hunt41-notice: old messages cannot name a second buff as they expire"
	for _, timing in ipairs({ "while waiting", "before", "duplicate", "new giver" }) do
		with(scenario, { names = {} }, function(ns)
			claim(ns, "Anna Aim")
			if timing == "while waiting" then
				claim(ns, "Cara Calm")
				land(ns, nil)
				Mock.runTimers(0.5)
				claim(ns, "Anna Aim")
			else
				Mock.runTimers(0.5)
				claim(ns, timing == "duplicate" and "Anna Aim" or "Cara Calm")
				land(ns, nil)
			end
			-- For a tie, let just the first message expire. For a repeat
			-- from one sender, both copies are still within the window.
			Mock.runTimers(timing == "duplicate" and 2.5 or 3.7)
			local first = timing == "duplicate" and "Anna Aim" or "nobody"
			if owed(ns) ~= first then fail(scenario, timing .. " first landing, " .. outcome(ns)) end
			wipe(ns.owed)
			if timing == "new giver" then claim(ns, "Bea Bold") end
			land(ns, nil)
			Mock.runTimers(2)
			local want = timing == "new giver" and "Bea Bold" or "nobody"
			if owed(ns) ~= want then fail(scenario, timing .. " second landing, " .. outcome(ns)) end
		end)
	end
end

do
	local scenario = "hunt41-notice: a target and plate known to be one person count once with a partial GUID"
	for _, hidden in ipairs({ "target", "nameplate1", "neither" }) do
		local names = { target = { "Anna", "Aim" }, nameplate1 = { "Anna", "Aim" } }
		with(scenario, { names = names }, function(ns)
			local guid, same = UnitGUID, UnitIsUnit
			rawset(_G, "UnitGUID", function(unit)
				if unit == hidden then return Mock.SECRET end
				return guid(unit)
			end)
			rawset(_G, "UnitIsUnit", function(a, b)
				if hidden ~= "neither" and ((a == "target" and b == "nameplate1")
					or (a == "nameplate1" and b == "target")) then return true end
				return same(a, b)
			end)
			land(ns, nil)
			Mock.runTimers(2)
			local want = hidden == "neither" and "nobody" or "Anna Aim"
			if owed(ns) ~= want then fail(scenario, hidden .. " withheld, " .. outcome(ns)) end
		end)
	end
end

do
	local scenario = "hunt41-notice: a remembered player ruled out in person cannot claim the next buff"
	for _, reason in ipairs({ "dead", "offline", "hostile", "alive" }) do
		local names = { target = { "Anna", "Aim" } }
		with(scenario, { names = names }, function(ns)
			local guid = UnitGUID
			rawset(_G, "UnitGUID", function(unit)
				if unit == "target" then return Mock.SECRET end
				return guid(unit)
			end)
			ns.addon:PLAYER_TARGET_CHANGED()
			if reason == "dead" then rawset(_G, "UnitIsDeadOrGhost", function(unit) return unit == "target" end) end
			if reason == "offline" then rawset(_G, "UnitIsConnected", function(unit) return unit ~= "target" end) end
			if reason == "hostile" then Mock.enemies = { target = true } end
			land(ns, nil)
			Mock.runTimers(2)
			local want = reason == "alive" and "Anna Aim" or "nobody"
			if owed(ns) ~= want then fail(scenario, reason .. ", " .. outcome(ns)) end
		end)
	end
end

do
	local scenario = "hunt41-notice: a second sighting rules out an old caster even after the target is gone"
	for _, reason in ipairs({ "dead", "offline", "hostile", "far", "alive" }) do
		local names, hidden = { target = { "Anna", "Aim" } }, {}
		with(scenario, { names = names, hidden = hidden }, function(ns)
			ns.addon:PLAYER_TARGET_CHANGED()
			if reason == "dead" then rawset(_G, "UnitIsDeadOrGhost", function(unit) return unit == "target" end) end
			if reason == "offline" then rawset(_G, "UnitIsConnected", function(unit) return unit ~= "target" end) end
			if reason == "hostile" then Mock.enemies = { target = true } end
			if reason == "far" then hidden.target = true end
			ns.addon:PLAYER_TARGET_CHANGED()
			names.target, Mock.enemies = nil, nil
			ns.addon:PLAYER_TARGET_CHANGED()
			land(ns, nil)
			Mock.runTimers(2)
			local want = reason == "alive" and "Anna Aim" or "nobody"
			if owed(ns) ~= want then fail(scenario, reason .. " after loss of target, " .. outcome(ns)) end
		end)
	end
end

do
	local scenario = "hunt41-notice: an unreadable class on a dead player cannot hide the only living caster"
	for _, dead in ipairs({ true, false }) do
		local names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Cara", "Calm" } }
		with(scenario, { names = names, class = { nameplate2 = Mock.SECRET } }, function(ns)
			rawset(_G, "UnitIsDeadOrGhost", function(unit) return dead and unit == "nameplate2" end)
			land(ns, nil)
			Mock.runTimers(2)
			local want = dead and "Anna Aim" or "nobody"
			if owed(ns) ~= want then fail(scenario, "dead=" .. tostring(dead) .. ", " .. outcome(ns)) end
		end)
	end
end
