-- What a click's answers do to one another when two of them overlap: a landing
-- noted after a newer refusal, a cast of the player's own after a refused
-- press, a refusal that comes while the next press waits; and the two places
-- that speak of a macro, or a favour, that is no longer what they say.
--
-- Every scenario name starts with "hunt41-clicks: ".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe, clearClicks = H.strangers, H.freshPrompt, H.owe, H.clearClicks

local LOS = "Target not in line of sight"
local RANGE = "Out of range."
-- The client's own names for the words (Blizzard's GlobalStrings), which the
-- refusal memory reads them by; the mock has none of its own.
local TOUCHED = { "SPELL_FAILED_LINE_OF_SIGHT" }

local function said() return table.concat(Mock.printed, "\n") end
local function flat(text) return (tostring(text):gsub("\n", " / ")) end

local function with(scenario, body, opts)
	opts = opts or {}
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	if opts.class then
		Mock.class = opts.class
		Mock.knownSpells = opts.known
	end
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	rawset(_G, "SPELL_FAILED_LINE_OF_SIGHT", LOS)
	local restore = strangers(opts.people or { nameplate1 = { "Anna", "Aim" } })
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then
		ok, err = pcall(function()
			freshPrompt(ns, scenario)
			Mock.timers = {}
			body(ns, scenario)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ 1
-- A landing forgets what the game refused before that cast, never what it
-- refused since. Two presses on a priest's passer-by, the first landing and the
-- second refused for sight, `gap` seconds apart. Forever's priest, whatever the
-- run is as: on Mists and retail a priest has one buff to give, not two.
with("hunt41-clicks: a cast that landed does not wipe a refusal that came after it", function(ns, scenario)
	local anna = ns.UnitFullName("nameplate1")
	local function blockedAfter(gap)
		clearClicks(ns)
		ns.PruneSettled()
		ns.db.profile.verbose = false
		ns.addon:Tick()
		if not H.pressButton(ns) or not ns.pendingClick then return nil, "the first press parked nothing" end
		if ns.pendingClick.reason ~= "nearby" then return nil, "Anna is not a passer-by" end
		local first = ns.pendingClick.buffKey
		local buff = ns.FindBuff("PRIEST", first)
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", anna, "Cast-first" .. gap, buff.ranks[1])
		if ns.pendingClick then return nil, "the first cast never settled" end
		Mock.advance(gap)
		-- Past two seconds the tick itself notes the landing first.
		ns.addon:Tick()
		if not H.pressButton(ns) or not ns.pendingClick then return nil, "the second press parked nothing" end
		if ns.pendingClick.buffKey == first then return nil, "the second press was for the same buff" end
		ns.addon:UI_ERROR_MESSAGE(nil, 0, LOS)
		local at = GetTime()
		if not ns.IsBlocked(anna, nil, at + 28) then return nil, "the refusal held nobody" end
		-- The scan ticks on for six seconds, well inside the half minute.
		while GetTime() - at < 6 do
			Mock.advance(0.4)
			ns.addon:Tick()
			if not ns.IsBlocked(anna, nil, GetTime()) then return GetTime() - at end
		end
		return false
	end
	-- The near miss: the second press 2.5 s after the first.
	local back, why = blockedAfter(2.5)
	if back ~= false then
		fail(scenario, "SKIPPED -- 2.5s apart: " .. tostring(why or ("back after " .. tostring(back)))) return
	end
	back, why = blockedAfter(1.6)
	if back == nil then fail(scenario, "SKIPPED -- 1.6s apart: " .. tostring(why)) return end
	if back then
		fail(scenario, ("refused for sight 1.6s after a cast that landed, Anna is off the prompt %.1fs, not the 30 the refusal wrote")
			:format(back))
	end
end, { flavour = "camelot", class = "PRIEST", known = { [1243] = true, [14752] = true } })

-- ------------------------------------------------------------------ 2
-- A macro named Manners that is the player's own keeps its own look on the bar.
for _, case in ipairs({
	{ "one of their own", function() return "/cast Frostbolt" end },
	{ "one they changed", function(body) return body .. "\n/say mine" end },
}) do
	with("hunt41-clicks: the slot of a macro that is the player's is left alone: " .. case[1], function(ns, scenario)
		Mock.eventSink = ns.addon
		ns.CreateClickMacro()
		local index = GetMacroIndexByName("Manners")
		if index == 0 then fail(scenario, "SKIPPED -- no macro") return end
		-- The near miss: Manners' own macro does show what a press casts.
		owe(ns, "Anna Aim")
		ns.addon:Tick()
		Mock.runTimers(0)
		if not Mock.macroList[index].spell then fail(scenario, "SKIPPED -- Manners' own macro shows no spell") return end
		local own = case[2](GetMacroBody(index))
		-- Made afresh by the player, so nothing Manners set is on it.
		DeleteMacro(index)
		Mock.macrosChanged()
		index = CreateMacro("Manners", "INV_MISC_NOTE_03", own, false)
		Mock.macrosChanged()
		ns.addon:Tick()
		if ns.BarMacroState() ~= "foreign" then
			fail(scenario, "SKIPPED -- the macro reads as " .. tostring(ns.BarMacroState())) return
		end
		if GetMacroBody(index) ~= own then fail(scenario, "SKIPPED -- the body was written over") return end
		if Mock.macroList[index].spell then
			fail(scenario, ("a macro Manners judges the player's (%s) was told to show %s"):format(
				flat(own), tostring(Mock.macroList[index].spell)))
		end
	end)
end

-- ------------------------------------------------------------------ 3
-- The game answered the press; a cast of the player's own a moment later is
-- not a second answer.
with("hunt41-clicks: a refused press keeps the game's reason when you cast something else", function(ns, scenario)
	owe(ns, "Anna Aim")
	ns.addon:Tick()
	if not H.pressButton(ns) or not ns.pendingClick then fail(scenario, "SKIPPED -- nothing parked") return end
	Mock.printed = {}
	local shown = {}
	local real = ns.Prompt.ShowOutcome
	if type(real) ~= "function" then fail(scenario, "SKIPPED -- no ShowOutcome to listen to") return end
	ns.Prompt.ShowOutcome = function(self, kind, name, sub, ...)
		shown[#shown + 1] = tostring(kind) .. ": " .. tostring(sub)
		return real(self, kind, name, sub, ...)
	end
	ns.addon:UI_ERROR_MESSAGE(nil, 0, RANGE)
	if #shown ~= 1 or not shown[1]:find(RANGE, 1, true) or not said():find("Out of range", 1, true) then
		fail(scenario, "SKIPPED -- the refusal showed " .. table.concat(shown, " | ") .. " and said " .. flat(said())) return
	end
	Mock.advance(0.2)
	Mock.printed = {}
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", "Kobold Worker", "Cast-hand", 116)
	if #shown > 1 then fail(scenario, "the panel's reason was replaced by " .. shown[#shown]) end
	if said():find("Anna", 1, true) then fail(scenario, "a second line was said: " .. flat(said())) end
	-- The near miss: with no refusal before it, the cast is the press's answer.
	clearClicks(ns)
	owe(ns, "Anna Aim")
	ns.addon:Tick()
	if not H.pressButton(ns) or not ns.pendingClick then fail(scenario, "SKIPPED -- the second press parked nothing") return end
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", "Kobold Worker", "Cast-hand2", 116)
	if not shown[#shown]:find("Kobold Worker", 1, true) then
		fail(scenario, "an unanswered press whose cast went elsewhere does not say so: " .. shown[#shown])
	end
end)

-- ------------------------------------------------------------------ 4
-- The refusal names Anna's cast by its guid, whoever is parked meanwhile.
with("hunt41-clicks: a late refusal is heard while the next press waits", function(ns, scenario)
	local function run(parkBob)
		clearClicks(ns)
		ns.PruneSettled()
		owe(ns, "Anna Aim")
		owe(ns, "Bob Bright")
		ns.owed["Bob Bright"].expires = GetTime() + 200
		ns.addon:Tick()
		if not H.pressButton(ns) or not ns.pendingClick then return "the first press parked nothing" end
		local first = ns.pendingClick.name
		local guid = "Cast-late" .. tostring(parkBob)
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", first, guid, 1459)
		if ns.pendingClick or ns.owed[first] then return "the first cast never settled" end
		Mock.advance(1.6)
		if parkBob then
			ns.addon:Tick()
			if not H.pressButton(ns) or not ns.pendingClick then return "the second press parked nothing" end
			if ns.pendingClick.name == first then return "the second press was at the same person" end
		end
		local parked = ns.pendingClick
		ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", guid, 1459)
		if ns.pendingClick ~= parked then return "the parked press was dropped" end
		return nil, ns.owed[first] ~= nil, first
	end
	local why, owedAgain = run(false)
	if why or not owedAgain then
		fail(scenario, "SKIPPED -- with nothing parked: " .. tostring(why or "the refusal put no favour back")) return
	end
	local first
	why, owedAgain, first = run(true)
	if why then fail(scenario, "SKIPPED -- " .. why) return end
	if not owedAgain then
		fail(scenario, ("the server refused the cast on %s, but with the next press waiting their favour stays repaid"):format(first))
	end
end, { people = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bob", "Bright" } } })

-- ------------------------------------------------------------------ 5
-- /manners debug says one thing of a favour whose cast was refused.
with("hunt41-clicks: a refused cast puts the last favour back to owed", function(ns, scenario)
	owe(ns, "Anna Aim")
	ns.lastFavour = { name = "Anna Aim", at = GetTime(), fate = "owed" }
	ns.addon:Tick()
	if not H.pressButton(ns) or not ns.pendingClick then fail(scenario, "SKIPPED -- nothing parked") return end
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", "Anna Aim", "Cast-fate", 1459)
	-- The near miss: settled and not refused, it was returned.
	if ns.lastFavour.fate ~= "returned" or ns.owed["Anna Aim"] then
		fail(scenario, "SKIPPED -- after the settle the fate is " .. tostring(ns.lastFavour.fate)) return
	end
	Mock.advance(0.3)
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-fate", 1459)
	if not ns.owed["Anna Aim"] then fail(scenario, "SKIPPED -- the refusal put no favour back") return end
	Mock.printed = {}
	ns.addon:HandleSlash("debug")
	if said():find("you returned it", 1, true) then
		local line = said():match("[^\n]*you returned it[^\n]*")
		fail(scenario, ("Anna is owed again, but the last favour's fate is %s and the debug says: %s"):format(
			tostring(ns.lastFavour.fate), line))
	end
end)

-- ------------------------------------------------------------------ 6
-- In a fight with the rota off, a second press inside the global cooldown is
-- held back: nothing is filed, and the refusal of the /cast that still goes
-- out is about nothing filed, as a bar press's is (barpress.lua, 4, whose model
-- of the client this is: the error line, then the failed cast).
with("hunt41-clicks: a prompt press the cooldown held back in a fight is quiet", function(ns, scenario)
	ns.db.profile.prompt.fightRota = false
	owe(ns, "Anna Aim")
	ns.addon:Tick()
	Mock.inCombat = true
	ns.addon:PLAYER_REGEN_DISABLED()
	local GCD = 61304
	if not H.pressButton(ns) or not ns.pendingClick then fail(scenario, "SKIPPED -- nothing parked") return end
	Mock.spellCooldowns = { [GCD] = { startTime = GetTime(), duration = 1.5, isActive = true } }
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", "Anna Aim", "Cast-one", 1459)
	if ns.pendingClick or ns.owed["Anna Aim"] then fail(scenario, "SKIPPED -- the first cast never settled") return end
	Mock.advance(0.5)
	Mock.printed = {}
	local ran = H.pressButton(ns)
	if not ran then fail(scenario, "SKIPPED -- the frozen button ran nothing") return end
	if ns.pendingClick then fail(scenario, "SKIPPED -- the held press was filed") return end
	ns.addon:UI_ERROR_MESSAGE(nil, 0, "Spell is not ready yet.")
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-two", 1459)
	if said():find("could not cast", 1, true) then
		fail(scenario, "a press the cooldown held back, after one that landed, said: " .. flat(said()))
	end
	-- The near miss: a press past the cooldown is filed, and its failure is said.
	Mock.spellCooldowns = nil
	Mock.advance(3)
	Mock.printed = {}
	H.pressButton(ns)
	if not ns.pendingClick then fail(scenario, "SKIPPED -- the press past the cooldown was not filed") return end
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-three", 1459)
	if not said():find("could not cast", 1, true) then fail(scenario, "a filed press that failed is not said") end
end)
