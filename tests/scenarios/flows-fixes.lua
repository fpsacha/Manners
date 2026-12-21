-- Fixes from the bug hunt through the flows (round 30), each on the clients it
-- happens on:
--
--   - a favour repaid, or a top-up offered, with a rank weaker than the one the
--     person already wears (Classic Era, Burning Crusade): the game refuses it
--     ("A more powerful spell is already active") on every press, and the
--     thank-you went out over it. UnitHasBuff (Core.lua) now says so (`over`),
--     and PickBuffFor offers nothing on it, a paladin's walk included;
--   - a press made up in the air on a flying mount (Burning Crusade, Mists,
--     retail): the cast fails ("You are mounted", unless Auto Dismount in
--     Flight is on), so the press holds its line (Prompt/Press.lua, HoldLine,
--     ns.FlyingCastFails) and the refusal is yours, not theirs (Queue.lua,
--     CASTER_SIDE);
--   - a shout measured by vanilla's 28-30 yards on Mists and retail, where it
--     reaches the party and raid within 100 (Core.lua, ShoutReach;
--     Buffs.lua, shoutYards): a party member 40 yards off was never offered
--     the shout that repays them, nor settled by one;
--   - one cast on a party member on Mists and retail, which lands on the whole
--     party and raid (Buffs.lua, wideCasts), settling only the one it was
--     aimed at (Prompt/Press.lua, PostClick; Clicks.lua, SettleShout);
--   - the same cast offered, on a party member or on yourself, while it would
--     land on a member flagged for PvP and flag you, which the group casts
--     and the shouts were already held back for (Queue.lua, LandsOnParty).
--
-- Every scenario name starts with "flows-fix:" so the mutations in
-- tests/mutations/flows-fixes.py can name the one that has to catch them.
-- Globals a scenario replaces are put back after it, whether it finished or
-- threw.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton = H.strangers, H.freshPrompt, H.pressButton

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitLevel", "IsMounted", "IsFlying", "GetCVar",
	"SPELL_FAILED_NOT_MOUNTED", "UnitIsVisible", "UnitInParty" }

local function flat(text) return (tostring(text):gsub("\n", " / ")) end

-- One scenario: the mock reset to `flavour` and `class`, `before()` run on it,
-- `units` named, the addon loaded and driven to a fresh prompt, and body(ns)
-- run. Everything is put back and the mock reset, whether it finished or threw.
local function run(scenario, flavour, class, units, body, before)
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.class = class
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local restore
	local ok, err = pcall(function()
		if before then before() end
		restore = strangers(units)
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	if restore then restore() end
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A character that knows exactly these spell ids.
local function knowing(ids)
	local known = {}
	for _, id in ipairs(ids) do known[id] = true end
	local fn = function(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", fn)
	rawset(_G, "IsPlayerSpell", fn)
end

-- Everybody, you included, at this level.
local function atLevel(level)
	rawset(_G, "UnitLevel", function() return level end)
end

local function entryFor(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then return entry end
	end
end

local function owe(ns, name)
	ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = "PRIEST" }
end

-- Petra wears `id`, cast by `source` (a token, or nil for nobody the client
-- names), read afresh: past the aura cache's three seconds.
local function wearing(id, source)
	Mock.held = { [id] = true }
	Mock.heldSource = source and { [id] = source } or nil
	Mock.advance(4)
end

-- ------------------------------------------------------------ a stronger rank
-- You know Arcane Intellect up to rank 4 (learned at 42); Petra, 60, wears
-- rank 5 (56) from another mage. On Burning Crusade, rank 5 against rank 6
-- (70). The game refuses yours over hers, so neither a debt nor a top-up
-- offers it. The rank your cast would land, worn from somebody else, is still
-- the refresh a debt is repaid with, and still topped up.
local RANKED = {
	{ flavour = "vanilla", known = { 10156, 1461, 1460, 1459 }, worn = 10157, level = 60 },
	{ flavour = "tbc", known = { 10157, 10156, 1461, 1460, 1459 }, worn = 27126, level = 70 },
}

for _, case in ipairs(RANKED) do
	local scenario = "flows-fix: " .. case.flavour .. ": a favour is not repaid with a rank weaker than the one they wear"
	run(scenario, case.flavour, "MAGE", { nameplate1 = { "Petra", "" }, nameplate2 = { "Bram", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		local info = ns.caps.buffs and ns.caps.buffs.intellect
		if not (info and info.known and info.topRank == case.known[1]) then
			fail(scenario, "SKIPPED -- Arcane Intellect's top rank is " .. tostring(info and info.topRank))
			return
		end
		ns.db.profile.sources.strangers = false
		ns.db.profile.speech.enabled = true
		-- The refresh of a buff they already wear is a switch since "Refresh a buff
		-- they already have, to return a favour" (tests/scenarios/covered.lua has
		-- the default): on here, where the refresh is what is asked about.
		ns.db.profile.filters.repayCovered = true
		owe(ns, "Petra")

		wearing(case.known[1], "nameplate2")
		local same = entryFor(ns, "Petra")
		if not (same and same.buff and same.buff.key == "intellect") then
			fail(scenario, ("Petra, wearing Arcane Intellect %d from Bram (the rank yours lands), is no longer"
				.. " offered it for her favour"):format(case.known[1]))
		end

		wearing(case.worn, "nameplate2")
		local petra = entryFor(ns, "Petra")
		if petra and petra.buff and petra.buff.key == "intellect" then
			fail(scenario, ("Petra wears Arcane Intellect %d and the best you know is %d, and she is offered"
				.. " Arcane Intellect for her favour, which the game refuses"):format(case.worn, case.known[1]))
		end
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		if ran:find("/target Petra", 1, true) and ran:find("/say", 1, true) then
			fail(scenario, "the press thanks Petra over a cast the game refuses: " .. flat(ran))
		end
	end, function()
		knowing(case.known)
		atLevel(case.level)
	end)
end

for _, case in ipairs(RANKED) do
	local scenario = "flows-fix: " .. case.flavour .. ": no top-up is offered over a rank stronger than yours"
	run(scenario, case.flavour, "MAGE", { nameplate1 = { "Petra", "" }, nameplate2 = { "Bram", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		local f = ns.db.profile.filters
		f.whenBuffed, f.refreshUnder = "refresh", 5
		ns.db.profile.sources.strangers = true
		-- Twenty seconds left on whatever she wears: a stranger is topped up in
		-- the last half minute (Core.lua, ns.LeadFor).
		Mock.heldFor = 20

		wearing(case.known[1], "nameplate2")
		local same = entryFor(ns, "Petra")
		if not (same and same.buff and same.buff.key == "intellect" and same.remaining) then
			fail(scenario, ("SKIPPED -- Petra, wearing Arcane Intellect %d with twenty seconds left, is not offered"
				.. " a top-up (%s)"):format(case.known[1], tostring(same and same.remaining)))
			return
		end

		wearing(case.worn, "nameplate2")
		local petra = entryFor(ns, "Petra")
		if petra and petra.buff and petra.buff.key == "intellect" then
			fail(scenario, ("Petra wears Arcane Intellect %d with twenty seconds left and is offered a top-up with"
				.. " %d, which the game refuses"):format(case.worn, case.known[1]))
		end
	end, function()
		knowing(case.known)
		atLevel(case.level)
	end)
end

-- A paladin's walk, its own branch: Blessing of Might pinned, known up to
-- rank 6 (52); Petra, 60, owed, wears rank 7 (60). From another paladin it is
-- not the blessing a debt falls back on; from nobody the client names it is
-- covered and no more. Rank 6 from either is still the refresh.
local MIGHT = { 19838, 19837, 19836, 19835, 19834, 19740 }
for _, source in ipairs({ { "another paladin's", "nameplate2" }, { "nobody's", nil } }) do
	local scenario = "flows-fix: vanilla: a paladin's debt is not repaid under " .. source[1] .. " stronger blessing"
	run(scenario, "vanilla", "PALADIN", { nameplate1 = { "Petra", "" }, nameplate2 = { "Bram", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		local info = ns.caps.buffs and ns.caps.buffs.might
		if not (info and info.known and info.topRank == MIGHT[1]) then
			fail(scenario, "SKIPPED -- Blessing of Might's top rank is " .. tostring(info and info.topRank))
			return
		end
		ns.db.profile.buff.choice = "might"
		ns.db.profile.sources.strangers = false
		-- Re-aimed by the right-buff audit: these scenarios were written with
		-- Might offered to mages, warlocks and priests, which is a switch that
		-- is on by default now ("Don't offer Might to..."): off here, where the
		-- walk's order, the pin and whose blessing it is are what is held.
		ns.db.profile.buff.skipCasters = false
		-- The refresh of a buff they already wear is a switch since "Refresh a buff
		-- they already have, to return a favour" (tests/scenarios/covered.lua has
		-- the default): on here, where the refresh is what is asked about.
		ns.db.profile.filters.repayCovered = true
		owe(ns, "Petra")

		wearing(MIGHT[1], source[2])
		local same = entryFor(ns, "Petra")
		if not (same and same.buff and same.buff.key == "might") then
			fail(scenario, "SKIPPED -- Petra, wearing Might rank 6 (" .. source[1] .. "), is not offered it for her favour")
			return
		end

		wearing(25291, source[2])
		local petra = entryFor(ns, "Petra")
		if petra and petra.buff and petra.buff.key == "might" then
			fail(scenario, "Petra wears Blessing of Might rank 7 (" .. source[1] .. ") and is offered your rank 6"
				.. " for her favour, which the game refuses")
		end
	end, function()
		knowing(MIGHT)
		atLevel(60)
	end)
end

-- ------------------------------------------------------------ in the air
-- On a flying mount, in the air, a cast fails with "You are mounted" unless
-- Auto Dismount in Flight is on (autoDismountFlying, off by default). The
-- press holds its line there, as for a spell on cooldown; with the setting on,
-- or on the ground, where the cast takes you off the mount, it says it.
local AIR = {
	{ label = "in the air on a flying mount the press says no line", flying = true, dismount = "0", says = false },
	{ label = "in the air with Auto Dismount in Flight on, the press says its line", flying = true, dismount = "1", says = true },
	{ label = "mounted on the ground, the press says its line", flying = false, dismount = "0", says = true },
}

-- You on a mount, flying or not, with Auto Dismount in Flight as `dismount`.
local function mounted(flying, dismount)
	rawset(_G, "IsMounted", function() return true end)
	rawset(_G, "IsFlying", function() return flying end)
	rawset(_G, "GetCVar", function(name)
		if name == "autoDismountFlying" then return dismount end
		if name == "autoDismount" then return "1" end
		return nil
	end)
	rawset(_G, "SPELL_FAILED_NOT_MOUNTED", "You are mounted")
end

local function speaking(ns)
	local speech = ns.db.profile.speech
	speech.enabled, speech.onlyWhenReturning = true, false
	speech.channel, speech.phrases = "SAY", "Thanks, {name}."
	ns.db.profile.verbose = false
end

for _, flavour in ipairs({ "tbc", "mists", "mainline" }) do
	for _, case in ipairs(AIR) do
		local scenario = "flows-fix: " .. flavour .. ": " .. case.label
		run(scenario, flavour, "MAGE", { nameplate1 = { "Petra", "" } }, function(ns)
			Mock.timers = {}
			ns.Prompt:ExitTest()
			speaking(ns)
			mounted(case.flying, case.dismount)
			ns.addon:Tick()
			local ran = tostring(pressButton(ns) or "")
			if not ran:find("/target Petra", 1, true) then
				fail(scenario, "SKIPPED -- the prompt was not armed at Petra: " .. flat(ran))
				return
			end
			local said = ran:find("\n/say ", 1, true) ~= nil
			if said and not case.says then
				fail(scenario, "flying, the press says its line over a cast the game refuses ('You are mounted'): "
					.. flat(ran))
			elseif case.says and not said then
				fail(scenario, "the press left its line out, though the cast lands: " .. flat(ran))
			end
		end)
	end

	-- Three presses, each refused for the mount: your state, not Petra's.
	local scenario = "flows-fix: " .. flavour .. ": refused for being mounted, nobody is backed off"
	run(scenario, flavour, "MAGE", { nameplate1 = { "Petra", "" } }, function(ns)
		Mock.timers = {}
		ns.Prompt:ExitTest()
		speaking(ns)
		mounted(true, "0")
		local entry = { name = "Petra", short = "Petra", targetName = "Petra", unit = "nameplate1",
			buff = ns.FindBuff("MAGE", "intellect"), reason = "nearby", ranged = true }
		Mock.printed = {}
		local button = ns.Prompt:GetButton()
		for i = 1, 3 do
			Mock.advance(3)
			ns.pendingClick = nil
			ns.Prompt:InvalidateMacro()
			ns.Prompt:ApplyTarget(entry)
			pcall(button.scripts.PostClick, button, "LeftButton", true)
			if not ns.pendingClick then
				fail(scenario, "SKIPPED -- press " .. i .. " parked nothing")
				return
			end
			ns.addon:UI_ERROR_MESSAGE(nil, 0, "You are mounted.")
		end
		Mock.runTimers(0.5)
		local r = ns.refusals and ns.refusals["Petra"]
		if r and r.blockUntil - GetTime() > 2.5 then
			fail(scenario, ("refused for your own mount, Petra is backed off for %ds"):format(
				math.floor(r.blockUntil - GetTime())))
		end
		for _, line in ipairs(Mock.printed) do
			if line:find("keeps refusing", 1, true) then
				fail(scenario, "your mount is blamed on Petra: " .. line)
			end
		end
	end)
end

-- ------------------------------------------------------------ a shout's reach
-- On Mists and retail Battle Shout reaches the party and raid within 100
-- yards. Anna, 40 yards off, and Bert, beside you, both buffed you: the shout
-- is offered to repay them, and one press of it returns both favours. The
-- client's sight says she is about; where nothing but the follow prompt
-- answers, its "no" at 28 yards is no answer, and she is still offered.
for _, flavour in ipairs({ "mists", "mainline" }) do
	local scenario = "flows-fix: " .. flavour .. ": a shout repays a party member 40 yards off, inside its 100 yards"
	run(scenario, flavour, "WARRIOR", { party1 = { "Anna", "" }, party2 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		local near = entryFor(ns, "Anna")
		if not (near and near.buff and near.buff.key == "battleshout") then
			fail(scenario, "SKIPPED -- Anna, beside you, was not offered Battle Shout")
			return
		end
		if ns.db.profile.filters.requireInRange ~= true then
			fail(scenario, "SKIPPED -- Only people in range is not on by default")
			return
		end
		Mock.yards = { party1 = 40 }
		rawset(_G, "UnitIsVisible", function() return true end)
		owe(ns, "Anna")
		owe(ns, "Bert")
		Mock.advance(4)
		local far = entryFor(ns, "Anna")
		if not far then
			fail(scenario, "Anna, 40 yards off and owed a favour, is not offered the Battle Shout that reaches"
				.. " the whole party within 100 yards")
			return
		elseif far.ranged ~= true then
			fail(scenario, "Anna, 40 yards off and in sight, is not read as inside the shout's 100 yards: "
				.. tostring(far.ranged))
		end
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		local pending = ns.pendingClick
		if not (pending and (pending.name == "Anna" or pending.name == "Bert")) then
			fail(scenario, "SKIPPED -- the press was not parked on Anna or Bert: " .. flat(ran))
			return
		end
		ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", nil, "Cast-guid-1", 6673)
		for _, name in ipairs({ "Anna", "Bert" }) do
			if ns.owed[name] then
				fail(scenario, ("one shout aimed at %s reached the whole party, and %s's favour is still owed")
					:format(pending.name, name))
			end
		end
	end, function()
		Mock.groupSize = 3
		knowing({ 6673 })
		-- A shout has no target, so the client has no range to answer for it.
		Mock.rangeless = { [6673] = true }
	end)

	scenario = "flows-fix: " .. flavour .. ": a party member 40 yards off is offered a shout where only the follow prompt answers"
	run(scenario, flavour, "WARRIOR", { party1 = { "Anna", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		rawset(_G, "UnitIsVisible", nil)
		Mock.yards = { party1 = 40 }
		owe(ns, "Anna")
		Mock.advance(4)
		local far = entryFor(ns, "Anna")
		if not far then
			fail(scenario, "Anna, 40 yards off and owed, is turned away on the follow prompt's 28 yards")
		elseif far.ranged == false then
			fail(scenario, "Anna, 40 yards off, is read as out of the reach of a shout that reaches 100 yards")
		end
	end, function()
		Mock.groupSize = 2
		knowing({ 6673 })
		Mock.rangeless = { [6673] = true }
	end)
end

-- Unchanged where the shout is vanilla's 20 yards: 40 yards off is out of its
-- reach, whatever the client's sight says.
do
	local scenario = "flows-fix: vanilla: a shout still reaches nobody 40 yards off"
	run(scenario, "vanilla", "WARRIOR", { party1 = { "Anna", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		if not entryFor(ns, "Anna") then
			fail(scenario, "SKIPPED -- Anna, beside you, was not offered Battle Shout")
			return
		end
		rawset(_G, "UnitIsVisible", function() return true end)
		Mock.yards = { party1 = 40 }
		owe(ns, "Anna")
		Mock.advance(4)
		if entryFor(ns, "Anna") then
			fail(scenario, "Anna, 40 yards off, is offered a 20-yard Battle Shout")
		end
	end, function()
		Mock.groupSize = 2
		knowing({ 6673 })
		Mock.rangeless = { [6673] = true }
	end)
end

-- ------------------------------------------------------------ one cast, the whole party
-- On Mists and retail Arcane Intellect cast on somebody in your party lands on
-- the whole party. Bert and Carl, both in it, buffed you, and so did Zora, a
-- passer-by: the press goes to one of the two, and the other's favour is
-- returned with it. Zora's is not: the cast never reached her.
for _, flavour in ipairs({ "mists", "mainline" }) do
	local scenario = "flows-fix: " .. flavour .. ": one cast on a party member returns every favour in the party"
	run(scenario, flavour, "MAGE", { party1 = { "Bert", "" }, party2 = { "Carl", "" }, nameplate1 = { "Zora", "" } },
		function(ns)
			Mock.runTimers(0)
			ns.Prompt:ExitTest()
			owe(ns, "Bert")
			owe(ns, "Carl")
			owe(ns, "Zora")
			ns.addon:Tick()
			local ran = tostring(pressButton(ns) or "")
			local pending = ns.pendingClick
			if not (pending and (pending.name == "Bert" or pending.name == "Carl")) then
				fail(scenario, "SKIPPED -- the press was not parked on Bert or Carl: " .. flat(ran))
				return
			end
			local other = pending.name == "Bert" and "Carl" or "Bert"
			ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", pending.name, "Cast-guid-1", 1459)
			if ns.owed[pending.name] then
				fail(scenario, "SKIPPED -- the settle did not repay " .. pending.name)
				return
			end
			if ns.owed[other] then
				fail(scenario, ("the press went to %s, the cast covered %s too, and %s's favour is still owed")
					:format(pending.name, other, other))
			end
			if not ns.owed["Zora"] then
				fail(scenario, "a cast on a party member does not return a passer-by's favour: Zora's was settled")
			end
		end,
		function()
			Mock.groupSize = 3
			-- The mock puts every token in your party once you have one; Zora is not.
			rawset(_G, "UnitInParty", function(unit) return unit == "party1" or unit == "party2" end)
		end)
end

-- And a press on yourself lands on them all the same: Bert, who buffed you, has
-- your Intellect with it.
for _, flavour in ipairs({ "mists", "mainline" }) do
	local scenario = "flows-fix: " .. flavour .. ": a cast on yourself returns the party's favours too"
	run(scenario, flavour, "MAGE", { party1 = { "Bert", "" }, nameplate1 = { "Zora", "" } },
		function(ns)
			Mock.runTimers(0)
			ns.Prompt:ExitTest()
			ns.db.profile.sources.self = true
			ns.db.profile.priority.self = true
			Mock.playerHeld = {}
			owe(ns, "Bert")
			owe(ns, "Zora")
			-- Past the aura cache's three seconds.
			Mock.advance(4)
			ns.addon:Tick()
			ns.Prompt:Refresh()
			local ran = tostring(pressButton(ns) or "")
			local pending = ns.pendingClick
			if not (pending and pending.onSelf) then
				fail(scenario, "SKIPPED -- the press was not on yourself: " .. flat(ran))
				return
			end
			ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", pending.name, "Cast-guid-self", 1459)
			if ns.owed.Bert then fail(scenario, "Bert has your Intellect with yours, and is still owed one") end
			if not ns.owed.Zora then fail(scenario, "Zora, outside your party, was settled") end
			-- Refused after all: Bert is owed again.
			ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-guid-self", 1459)
			if not ns.owed.Bert then fail(scenario, "the cast was refused, and Bert stays repaid") end
		end,
		function()
			Mock.groupSize = 2
			rawset(_G, "UnitInParty", function(unit) return unit == "party1" end)
		end)
end

-- Unending Breath on Mists lands on its target alone (`alone`), in a group or
-- out: pinned, the press on one party member returns nobody else's favour.
do
	local scenario = "flows-fix: mists: a warlock's Unending Breath on one party member returns nobody else's favour"
	run(scenario, "mists", "WARLOCK", { party1 = { "Bert", "" }, party2 = { "Carl", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.db.profile.buff.choice = "breath"
		owe(ns, "Bert")
		owe(ns, "Carl")
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		local pending = ns.pendingClick
		if not (pending and (pending.name == "Bert" or pending.name == "Carl") and pending.buffKey == "breath") then
			fail(scenario, "SKIPPED -- the press was not Unending Breath on Bert or Carl: " .. flat(ran))
			return
		end
		local other = pending.name == "Bert" and "Carl" or "Bert"
		ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", pending.name, "Cast-guid-1", 5697)
		if ns.owed[pending.name] then
			fail(scenario, "SKIPPED -- the settle did not repay " .. pending.name)
			return
		end
		if not ns.owed[other] then
			fail(scenario, ("Unending Breath on %s returned %s's favour, though it lands on its target alone")
				:format(pending.name, other))
		end
	end, function()
		Mock.groupSize = 3
		knowing({ 109773, 5697 })
	end)
end

-- ------------------------------------------------------------ flagged, the whole party
-- The same cast with "Skip players flagged for PvP" on (the default) and you
-- not flagged: Arcane Intellect on Anna, or on you, lands on Bert too, who is
-- flagged, and flags you. One flagged member holds it back for the whole
-- party, as for a group cast or a shout: Anna, the press on her armed before
-- Bert came, and your own. A passer-by outside the party takes it alone, and
-- so does a buff marked `alone` or one of your class's own: still offered. On
-- Classic Era and WoW Forever the buff reaches Anna alone, and she is offered.

-- Your own entry for `key`, or nil.
local function mine(ns, key)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason == "self" and entry.buff and entry.buff.key == key then return entry end
	end
end

-- You missing Arcane Intellect (or wearing it, with `wearing`), offered your
-- own buffs in town as well, read afresh: past the aura cache's three seconds.
local function myselfOffered(ns, wearing)
	ns.db.profile.sources.self = true
	ns.db.profile.ownBuffs.inCities = true
	Mock.playerHeld = wearing and { [1459] = true } or {}
	Mock.advance(4)
end

for _, flavour in ipairs({ "mists", "mainline" }) do
	local scenario = "flows-fix: " .. flavour .. ": a buff on a party member is held back while it would land on a flagged one"
	run(scenario, flavour, "MAGE", { party1 = { "Anna", "" }, party2 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		if ns.db.profile.filters.skipPvP ~= true then
			fail(scenario, "SKIPPED -- Skip players flagged for PvP is not on by default")
			return
		end
		if not entryFor(ns, "Anna") then
			fail(scenario, "SKIPPED -- Anna was not offered with nobody flagged")
			return
		end
		Mock.pvp = { party2 = true }
		local anna = entryFor(ns, "Anna")
		if anna then
			fail(scenario, ("Anna is offered %s, which on %s lands on the whole party, Bert included, who is"
				.. " flagged for PvP (you are not)"):format(tostring(ns.BuffName(anna.buff)), flavour))
		end
		local lines = table.concat(ns.PvPLines(true), " / ")
		if not (lines:find("your party", 1, true) and lines:find("Bert", 1, true)) then
			fail(scenario, "/manners debug does not say why Anna is held back: " .. lines)
		end
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		if ran:find("/target Anna", 1, true) then
			fail(scenario, "a press casts at Anna with Bert flagged in the party: " .. flat(ran))
		end
		-- Flagged yourself, the rule stands aside.
		Mock.pvp.player = true
		if not entryFor(ns, "Anna") then
			fail(scenario, "flagged yourself, Anna is still held back for Bert")
		end
	end, function()
		Mock.groupSize = 3
	end)

	-- Armed at Anna, then Bert joins, flagged: he takes nobody's place in the
	-- queue, so the press on an empty queue follows the panel, and must not
	-- cast at her.
	scenario = "flows-fix: " .. flavour .. ": a press does not cast at a party member once a flagged one joins"
	local people = { party1 = { "Anna", "" } }
	run(scenario, flavour, "MAGE", people, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.addon:Tick()
		local armed = tostring(ns.Prompt:GetButton():GetAttribute("macrotext1") or "")
		if not armed:find("/target Anna", 1, true) then
			fail(scenario, "SKIPPED -- the prompt was not armed at Anna: " .. flat(armed))
			return
		end
		Mock.groupSize = 3
		people.party2 = { "Bert", "" }
		Mock.pvp = { party2 = true }
		Mock.advance(0.5)
		local painted = ns.Prompt:Showing()
		local ran = tostring(pressButton(ns) or "")
		-- The scan can also reject the whole queue. Check the press guard on
		-- the original entry with the readings made by the press itself.
		if not ns.HeldForPvP(painted) then
			fail(scenario, "the press no longer holds the party buff when Bert is flagged")
		end
		if ran:find("/target Anna", 1, true) then
			fail(scenario, "the press casts at Anna, and lands on Bert, flagged since the paint: " .. flat(ran))
		end
	end, function()
		Mock.groupSize = 2
	end)

	scenario = "flows-fix: " .. flavour .. ": your own buff is held back while it would land on a flagged party member"
	run(scenario, flavour, "MAGE", { party1 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		myselfOffered(ns)
		if not mine(ns, "intellect") then
			fail(scenario, "SKIPPED -- you were not offered your own Arcane Intellect with nobody flagged")
			return
		end
		Mock.pvp = { party1 = true }
		if mine(ns, "intellect") then
			fail(scenario, "you are offered your own Arcane Intellect, which on " .. flavour
				.. " lands on your whole party, Bert included, who is flagged for PvP (you are not)")
		end
	end, function()
		Mock.groupSize = 2
	end)
end

-- Outside the party the cast lands on its target alone: Zora, a passer-by, is
-- offered with Bert flagged in your party.
do
	local scenario = "flows-fix: mists: a passer-by is still offered beside a flagged party member"
	run(scenario, "mists", "MAGE", { party1 = { "Bert", "" }, nameplate1 = { "Zora", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.db.profile.sources.strangers = true
		if not entryFor(ns, "Zora") then
			fail(scenario, "SKIPPED -- Zora was not offered with nobody flagged")
			return
		end
		Mock.pvp = { party1 = true }
		if not entryFor(ns, "Zora") then
			fail(scenario, "Zora, outside your party, is held back for Bert, flagged in it, though a cast on"
				.. " her lands on her alone")
		end
	end, function()
		Mock.groupSize = 2
		-- The mock puts every token in your party once you have one; Zora is not.
		rawset(_G, "UnitInParty", function(unit) return unit == "party1" end)
	end)
end

-- Unending Breath lands on its target alone (`alone`), and Molten Armor on
-- you alone (your class's own): both still offered with Bert flagged.
do
	local scenario = "flows-fix: mists: Unending Breath on a party member is still offered beside a flagged one"
	run(scenario, "mists", "WARLOCK", { party1 = { "Anna", "" }, party2 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.db.profile.buff.choice = "breath"
		local anna = entryFor(ns, "Anna")
		if not (anna and anna.buff and anna.buff.key == "breath") then
			fail(scenario, "SKIPPED -- Anna was not offered Unending Breath with nobody flagged")
			return
		end
		Mock.pvp = { party2 = true }
		anna = entryFor(ns, "Anna")
		if not (anna and anna.buff and anna.buff.key == "breath") then
			fail(scenario, "Anna is not offered Unending Breath, which lands on her alone, for Bert flagged")
		end
	end, function()
		Mock.groupSize = 3
		knowing({ 109773, 5697 })
	end)

	scenario = "flows-fix: mists: your armor is still offered beside a flagged party member"
	run(scenario, "mists", "MAGE", { party1 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		myselfOffered(ns, true)
		if not mine(ns, "moltenarmor") then
			fail(scenario, "SKIPPED -- you were not offered Molten Armor with nobody flagged")
			return
		end
		Mock.pvp = { party1 = true }
		if not mine(ns, "moltenarmor") then
			fail(scenario, "you are not offered Molten Armor, which lands on you alone, for Bert flagged")
		end
		local lines = table.concat(ns.PvPLines(true), " / ")
		if lines:find("Molten Armor", 1, true) then
			fail(scenario, "/manners debug says your Molten Armor is held back for Bert: " .. lines)
		end
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		if not ran:find("Molten Armor", 1, true) then
			fail(scenario, "a press does not cast your Molten Armor with Bert flagged: " .. flat(ran))
		end
	end, function()
		Mock.groupSize = 2
		knowing({ 1459, 30482 })
	end)

	-- Missing both: your Brilliance, held back for Bert, used to keep your
	-- armor waiting behind it for as long as he stayed flagged. The armor comes
	-- in its place, on the prompt, the press and /manners debug alike.
	scenario = "flows-fix: mists: your armor is offered while your own Brilliance is held back for a flagged party member"
	run(scenario, "mists", "MAGE", { party1 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		myselfOffered(ns)
		local first = table.concat(ns.MyselfLines(GetTime()), " / ")
		if not (mine(ns, "intellect") and first:find("comes first", 1, true)) then
			fail(scenario, "SKIPPED -- your own Arcane Brilliance was not offered ahead of your armor with nobody"
				.. " flagged: " .. first)
			return
		end
		Mock.pvp = { party1 = true }
		if not mine(ns, "moltenarmor") then
			fail(scenario, "you are not offered Molten Armor, which lands on you alone, while your Arcane"
				.. " Brilliance is held back for Bert, flagged")
		end
		local lines = table.concat(ns.MyselfLines(GetTime()), " / ")
		if lines:find("comes first", 1, true) then
			fail(scenario, "/manners debug says your armor waits behind your Arcane Brilliance, held back for"
				.. " Bert: " .. lines)
		end
		ns.addon:Tick()
		local ran = tostring(pressButton(ns) or "")
		if not ran:find("Molten Armor", 1, true) then
			fail(scenario, "a press does not cast your Molten Armor: " .. flat(ran))
		end
	end, function()
		Mock.groupSize = 2
		knowing({ 1459, 30482 })
	end)
end

-- Classic Era and WoW Forever: Arcane Intellect lands on its target alone, so
-- Anna and you are offered it with Bert flagged, and only Bert is held back.
for _, flavour in ipairs({ "vanilla", "camelot" }) do
	local scenario = "flows-fix: " .. flavour .. ": a buff on a party member is still offered beside a flagged one"
	run(scenario, flavour, "MAGE", { party1 = { "Anna", "" }, party2 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		if not (entryFor(ns, "Anna") and entryFor(ns, "Bert")) then
			fail(scenario, "SKIPPED -- Anna and Bert were not both offered with nobody flagged")
			return
		end
		Mock.pvp = { party2 = true }
		if not entryFor(ns, "Anna") then
			fail(scenario, "Anna is held back for Bert, flagged, though on " .. flavour
				.. " the buff lands on her alone")
		end
		if entryFor(ns, "Bert") then
			fail(scenario, "Bert, flagged for PvP, is offered")
		end
	end, function()
		Mock.groupSize = 3
	end)

	scenario = "flows-fix: " .. flavour .. ": your own buff is still offered beside a flagged party member"
	run(scenario, flavour, "MAGE", { party1 = { "Bert", "" } }, function(ns)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		myselfOffered(ns)
		if not mine(ns, "intellect") then
			fail(scenario, "SKIPPED -- you were not offered your own Arcane Intellect with nobody flagged")
			return
		end
		Mock.pvp = { party1 = true }
		if not mine(ns, "intellect") then
			fail(scenario, "you are not offered your own Arcane Intellect for Bert flagged, though on "
				.. flavour .. " it lands on you alone")
		end
	end, function()
		Mock.groupSize = 2
	end)
end
