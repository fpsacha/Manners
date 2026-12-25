-- Hunt 41, debts and refusals (Queue.lua, Clicks.lua, Favours.lua, Ledger.lua): the
-- game's reason and the refusal it belongs to, a landing against a newer refusal, the
-- never-offer list's namesakes, held group versions and what a favour's row says.
-- Every scenario name starts with "hunt41-debts:". Each runs its near miss first, the
-- same states with one thing changed, and says SKIPPED when that does not work.

local dir, H = ...
local fail, load = H.fail, H.load
local full = H.full

-- The client's own strings, which the mock leaves out.
local STRINGS = {
	SPELL_FAILED_AURA_BOUNCED = "A more powerful spell is already active",
	SPELL_FAILED_LINE_OF_SIGHT = "Target not in line of sight",
	ERR_OUT_OF_RANGE = "Out of range.",
	ERR_OUT_OF_MANA = "Not enough mana",
	ERR_SPELL_COOLDOWN = "Spell is not ready yet.",
}
local BOUNCED, SIGHT = STRINGS.SPELL_FAILED_AURA_BOUNCED, STRINGS.SPELL_FAILED_LINE_OF_SIGHT
local RANGE, MANA = STRINGS.ERR_OUT_OF_RANGE, STRINGS.ERR_OUT_OF_MANA

local function flat(text) return (tostring(text):gsub("\n", " / ")) end

-- One session: opts.class, group, flavour, units; body(ns, units).
local function with(scenario, opts, body)
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	Mock.class = opts.class or "MAGE"
	if opts.group then Mock.groupSize = opts.group end
	-- Every spell learned, where the mock knows a mage's alone.
	if opts.known then Mock.knownSpells = setmetatable({}, { __index = function() return true end }) end
	local saved = {}
	for key in pairs(STRINGS) do saved[key] = rawget(_G, key) end
	local undo = H.strangers(opts.units or {})
	local ok, err = pcall(function()
		for key, text in pairs(STRINGS) do rawset(_G, key, text) end
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		Mock.timers = {}
		ns.db.profile.verbose = false
		ns.db.profile.sources.self = false
		-- The client saying no global cooldown runs, as it does once a refused cast
		-- has given it back (Clicks.lua, UNIT_SPELLCAST_FAILED).
		Mock.spellCooldowns = { [61304] = { startTime = 0, duration = 0, isActive = false } }
		Mock.printed = {}
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for key in pairs(STRINGS) do rawset(_G, key, saved[key]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- One buff at a time and a group version of its own: Mists and retail have one cast for
-- the whole group and Fortitude alone for a priest, so Classic Era stands in for them.
local function perPerson()
	return (Mock.flavour == "mists" or Mock.flavour == "mainline") and "vanilla" or nil
end

local guids = 0
-- A press through the real prompt, sent. Returns whom the macro was aimed at of `names`,
-- the cast's guid and the macro.
local function send(ns, names, spell)
	ns.addon:Tick()
	local ran = H.pressButton(ns)
	local who
	for _, name in ipairs(names) do
		if ran and ran:find("/target " .. name, 1, true) and ran:find("/cast ", 1, true) then who = name end
	end
	if not who or not ns.pendingClick then return nil, nil, ran end
	guids = guids + 1
	local guid = "Cast-H41-" .. guids
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", who, guid, spell or 1459)
	return who, guid, ran
end

-- The server refusing it, its reason before or after.
local function refuse(ns, guid, err, order, spell)
	if err and order == "before" then ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", guid, spell or 1459)
	if err and order ~= "before" then Mock.advance(0.01) ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
end

local function heldFor(ns, name, key)
	local now = GetTime()
	for s = 0, 700 do
		if not ns.IsBlocked(name, key, now + s) then return s end
	end
	return 701
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "hunt41-debts: one person's refusal is not explained by the error line of the last"
	local ANNA, BERT = full("Anna Aim"), full("Bert Beside")
	local function run(gap)
		local first, second, seconds, ran
		with(scenario, { units = { nameplate1 = { "Bert", "Beside" }, nameplate2 = { "Anna", "Aim" } } }, function(ns)
			local guid
			first, guid, ran = send(ns, { ANNA, BERT })
			if not first then return end
			Mock.advance(0.1)
			refuse(ns, guid, BOUNCED)
			Mock.advance(gap)
			second, guid, ran = send(ns, { ANNA, BERT })
			if not second then return end
			Mock.advance(0.1)
			refuse(ns, guid, SIGHT)
			seconds = heldFor(ns, second, "intellect")
		end)
		return first, second, seconds, ran
	end
	local a, b, far, ran = run(1.2)
	if not (a and b) or a == b or far > 30 then
		fail(scenario, ("SKIPPED -- 1.2s apart: %s then %s held %s: %s"):format(tostring(a), tostring(b), tostring(far), flat(ran)))
	else
		local c, d, near, ran2 = run(0.7)
		if c ~= a or d ~= b then
			fail(scenario, ("SKIPPED -- 0.7s apart: %s then %s: %s"):format(tostring(c), tostring(d), flat(ran2)))
		elseif near ~= far then
			fail(scenario, ("%s, out of sight, is held %ds for the stronger buff on %s (%ds when pressed later)"):format(d, near, c, far))
		end
	end
end

-- The same leftover from a rotation key, raised before the press: the refusal is taken as
-- your own cooldown's, and the game's true reason, arriving after it, is dropped.
do
	local scenario = "hunt41-debts: a refusal is not explained by an error raised before its press"
	local ANNA = full("Anna Aim")
	local function run(err)
		local who, seconds, ran
		with(scenario, { units = { nameplate1 = { "Anna", "Aim" } } }, function(ns)
			local guid
			if err then ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
			Mock.advance(0.3)
			who, guid, ran = send(ns, { ANNA })
			if not who then return end
			Mock.advance(0.1)
			refuse(ns, guid, BOUNCED)
			seconds = heldFor(ns, ANNA, "intellect")
		end)
		return who, seconds, ran
	end
	local who, seconds, ran = run(nil)
	if not who or seconds < 500 then
		fail(scenario, ("SKIPPED -- with no error before it: %s held %s: %s"):format(tostring(who), tostring(seconds), flat(ran)))
	else
		who, seconds, ran = run(STRINGS.ERR_SPELL_COOLDOWN)
		if not who then
			fail(scenario, "SKIPPED -- after the error nothing was pressed: " .. flat(ran))
		elseif seconds < 500 then
			fail(scenario, ("the game said a stronger buff is on %s, and she is held %ds, for a cooldown 0.3s before the press"):format(who, seconds))
		end
	end
end

-- ------------------------------------------------------------------ 2
for _, case in ipairs({ { "range", RANGE }, { "mana", MANA } }) do
	local scenario = "hunt41-debts: a silent press refused for " .. case[1] .. " leaves the next its line, reason first or last"
	local WEIR = full("Weirbeard Jenkins")
	local function run(order)
		local first, second
		with(scenario, { units = { nameplate1 = { "Weirbeard", "Jenkins" } } }, function(ns)
			local speech = ns.db.profile.speech
			speech.enabled, speech.onlyWhenReturning, speech.channel, speech.phrases = true, false, "SAY", "Thanks, {name}."
			ns.db.profile.filters.requireInRange = false
			H.owe(ns, WEIR)
			Mock.rangeByUnit = { nameplate1 = false }
			ns.Prompt:InvalidateMacro()
			local who, guid, ran = send(ns, { WEIR })
			first = ran
			if not who then return end
			Mock.advance(0.1)
			refuse(ns, guid, case[2], order)
			Mock.rangeByUnit = nil
			Mock.advance(12)
			who, guid, ran = send(ns, { WEIR })
			second = who and ran
		end)
		return first, second
	end
	local function speaks(text) return text and text:find("\n/say ", 1, true) ~= nil end
	local one, two = run("before")
	if not one or speaks(one) or not speaks(two) then
		fail(scenario, "SKIPPED -- the reason first: " .. flat(one) .. "  then  " .. flat(two))
	else
		one, two = run("after")
		if speaks(one) or not two then
			fail(scenario, "SKIPPED -- the reason last: " .. flat(one) .. "  then  " .. flat(two))
		elseif not speaks(two) then
			fail(scenario, "the reason came after the refusal, and the press that lands is silent: " .. flat(two))
		end
	end
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "hunt41-debts: an earlier cast landing does not wipe a refusal newer than it"
	local ANNA = full("Anna Aim")
	local function run(gap)
		local keys, before, after, ran = {}, nil, nil, nil
		with(scenario, { flavour = perPerson(), class = "PRIEST", known = true, units = { nameplate1 = { "Anna", "Aim" } } }, function(ns)
			local function one()
				ns.addon:Tick()
				local shown = ns.Prompt:Showing()
				local buff = shown and shown.buff
				local spell = buff and buff.ranks[1]
				local who, guid
				who, guid, ran = send(ns, { ANNA }, spell)
				if who then keys[#keys + 1] = buff.key end
				return guid, spell
			end
			local guid, spell = one()
			if not guid then return end
			ns.addon:UNIT_SPELLCAST_SUCCEEDED(nil, "player", guid, spell)
			Mock.advance(gap)
			guid, spell = one()
			if not guid then return end
			Mock.advance(0.1)
			refuse(ns, guid, SIGHT, "before", spell)
			before = heldFor(ns, ANNA, keys[2])
			Mock.advance(1)
			ns.addon:Tick()
			after = heldFor(ns, ANNA, keys[2])
		end)
		return keys, before, after, ran
	end
	local keys, before, after, ran = run(2.5)
	if #keys ~= 2 or keys[1] == keys[2] or not after or after < 5 then
		fail(scenario, ("SKIPPED -- 2.5s apart: pressed %s, held %s then %s: %s"):format(table.concat(keys, ","), tostring(before), tostring(after), flat(ran)))
	else
		local want = after
		keys, before, after, ran = run(1.5)
		if #keys ~= 2 or not after then
			fail(scenario, "SKIPPED -- 1.5s apart: pressed " .. table.concat(keys, ",") .. ": " .. flat(ran))
		elseif after ~= want then
			fail(scenario, ("%s refused for sight 1.6s after %s went out was held %ds, and a second later %ds (not %ds): the older cast wiped it")
				:format(keys[2], keys[1], before, after, want))
		end
	end
end

-- ------------------------------------------------------------------ 4
for _, flavour in ipairs({ "vanilla", "mainline" }) do
	local scenario = "hunt41-debts: never on Anna-Aim lets go her favour, not the other Anna's (" .. flavour .. ")"
	local function run(typed)
		local anna, aim, listed
		with(scenario, { flavour = flavour }, function(ns)
			Mock.crossRealm = true
			ns.ClearNeverList()
			if typed then ns.PutOnNeverList("Anna", true) end
			wipe(ns.owed)
			H.owe(ns, "Anna")
			H.owe(ns, "Anna-Aim")
			-- What a shift-right-click passes (Prompt/Press.lua): the name the game gave.
			ns.PutOnNeverList("Anna-Aim")
			anna, aim, listed = ns.owed["Anna"] ~= nil, ns.owed["Anna-Aim"] ~= nil, table.concat(Mock.printed, " / ")
		end)
		return anna, aim, listed
	end
	local anna, aim, said = run(false)
	if anna ~= true or aim ~= false then
		fail(scenario, ("SKIPPED -- with nobody listed: Anna owed %s, Anna-Aim owed %s"):format(tostring(anna), tostring(aim)))
	else
		anna, aim, said = run(true)
		if not anna or aim then
			fail(scenario, ("Anna typed earlier, then never on Anna-Aim: Anna owed %s, Anna-Aim owed %s: %s"):format(tostring(anna), tostring(aim), said))
		end
	end
end

-- ------------------------------------------------------------------ 5
do
	local scenario = "hunt41-debts: a typed name covers the namesake though the prompt filed that spelling"
	local function run(filed)
		local covered, said
		with(scenario, { flavour = "vanilla" }, function(ns)
			Mock.crossRealm = true
			ns.ClearNeverList()
			if filed then ns.PutOnNeverList("Anna") end
			Mock.printed = {}
			ns.addon:HandleSlash("never Anna")
			covered, said = ns.IsNeverOffered("Anna-Bel"), table.concat(Mock.printed, " / ")
		end)
		return covered, said
	end
	if run(false) ~= true then
		fail(scenario, "SKIPPED -- typed on an empty list, Anna does not cover Anna-Bel")
	else
		local covered, said = run(true)
		if not covered then fail(scenario, "/manners never Anna leaves Anna-Bel offered: " .. said) end
	end
end

-- ------------------------------------------------------------------ 6
do
	local scenario = "hunt41-debts: a group version the game refused can be offered again from Home"
	local ANNA, BERT = full("Anna Aim"), full("Bert Beside")
	local function run(group)
		local any, before, after, hidden
		with(scenario, { flavour = perPerson(), group = 3, units = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" } } }, function(ns)
			local entry = { name = ANNA, short = ANNA, targetName = ANNA, unit = "party1", inGroup = true,
				buff = ns.FindBuff("MAGE", "intellect"), reason = "group", ranged = true }
			local spell = 1459
			if group then
				spell = 23028
				entry.groupCast = { spell = spell, spellName = "Arcane Brilliance", label = "your party", members = { BERT } }
			end
			Mock.advance(1)
			ns.pendingClick = nil
			ns.Prompt:InvalidateMacro()
			ns.Prompt:ApplyTarget(entry)
			local button = ns.Prompt:GetButton()
			button.scripts.PostClick(button, "LeftButton", true)
			if not ns.pendingClick then return end
			ns.addon:UNIT_SPELLCAST_SENT(nil, "player", ANNA, "Cast-H41-group", spell)
			Mock.advance(0.1)
			refuse(ns, "Cast-H41-group", BOUNCED, "after", spell)
			local key = group and ("intellect" .. ns.GROUP_HOLD) or "intellect"
			any, before = ns.AnyHeldOff(), heldFor(ns, ANNA, key)
			local option = H.findOption(ns.optionsTable, "heldRetry")
			hidden = option and option.hidden()
			ns.OfferHeldAgain()
			after = heldFor(ns, ANNA, key)
		end)
		return any, before, after, hidden
	end
	local any, before, after, hidden = run(false)
	if not any or before < 500 or after > 2 or hidden ~= false then
		fail(scenario, ("SKIPPED -- the single buff: any %s, held %s then %s, hidden %s"):format(tostring(any), tostring(before), tostring(after), tostring(hidden)))
	else
		any, before, after, hidden = run(true)
		if not before or before < 500 then
			fail(scenario, "SKIPPED -- the group version was not held: " .. tostring(before))
		elseif hidden or after > 2 then
			fail(scenario, ("Arcane Brilliance held off Anna %ds: the button is hidden %s, and pressed it leaves her held %ds"):format(before, tostring(hidden), after))
		end
	end
end

-- ------------------------------------------------------------------ 7
do
	local scenario = "hunt41-debts: a cooldown said after the second refusal does not lift the hold"
	local ANNA = full("Anna Aim")
	local function run(err)
		local before, after, told = nil, nil, false
		with(scenario, { group = 2, units = { party1 = { "Anna", "Aim" } } }, function(ns)
			for _ = 1, 2 do
				local who, guid = send(ns, { ANNA })
				if not who then return end
				Mock.advance(0.1)
				refuse(ns, guid)
				before = heldFor(ns, ANNA, "intellect")
				if before < 500 then Mock.advance(before + 1) end
			end
			Mock.advance(0.4)
			if err then ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
			after = heldFor(ns, ANNA, "intellect")
			told = table.concat(Mock.printed, "\n"):find("twice running", 1, true) ~= nil
		end)
		return before, after, told
	end
	local before, after, told = run(nil)
	if not after or after < 500 or not told then
		fail(scenario, ("SKIPPED -- with no error line: held %s then %s, told %s"):format(tostring(before), tostring(after), tostring(told)))
	else
		before, after, told = run(STRINGS.ERR_SPELL_COOLDOWN)
		if not after or after < 500 then
			fail(scenario, ("chat said ten minutes (%s), held %s; a mashed key's 'not ready yet' leaves %ss"):format(tostring(told), tostring(before), tostring(after)))
		end
	end
end

-- ------------------------------------------------------------------ 8 and 9
local PETRA = full("Petra Stonewell")
local function owedByPetra(ns, scenario)
	ns.db.char.ledger = nil
	ns.Ledger.Load()
	H.primeAuras(ns)
	H.favourFrom(ns, "nameplate1", 1459, 4101)
	if ns.owed[PETRA] then return ns.db.char.ledger end
	fail(scenario, "SKIPPED -- no favour was filed")
end

local function park(ns, entry)
	Mock.advance(1)
	ns.pendingClick = nil
	ns.Prompt:InvalidateMacro()
	ns.Prompt:ApplyTarget(entry)
	local button = ns.Prompt:GetButton()
	button.scripts.PostClick(button, "LeftButton", true)
	return ns.pendingClick ~= nil
end

do
	local scenario = "hunt41-debts: a return the game refused is not reported as returned"
	with(scenario, {}, function(ns)
		if not owedByPetra(ns, scenario) then return end
		local entry = H.inQueue(ns)[PETRA]
		if not (entry and park(ns, entry)) then fail(scenario, "SKIPPED -- the return was not pressed") return end
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", PETRA, "Cast-H41-8", 1459)
		if ns.owed[PETRA] or ns.lastFavour.fate ~= "returned" then fail(scenario, "SKIPPED -- the press did not settle it") return end
		Mock.advance(0.1)
		refuse(ns, "Cast-H41-8", SIGHT)
		if not ns.owed[PETRA] then fail(scenario, "SKIPPED -- the refusal did not put the debt back") return end
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		local owes, returned
		for _, line in ipairs(Mock.printed) do
			if line:find("owes returning", 1, true) and line:find(PETRA, 1, true) then owes = line end
			if line:find("last favour", 1, true) and line:find("you returned it", 1, true) then returned = line end
		end
		if not owes then fail(scenario, "SKIPPED -- the report does not name the debt") return end
		if returned then fail(scenario, "one report says both: " .. owes .. "  and  " .. returned) end
	end)
end
