-- The queue's part of the December pass over everything (21 to 23 December
-- 2026): who comes back that should not, who is left out that should not be, and
-- what a report says of it. Read off players' own trails (GitHub issues 100, 116,
-- 128 and 145), the client's documentation and the game's tables.
--
-- Every scenario name starts with "third-queue:" so the mutations in
-- tests/mutations/third-queue.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton, owe = H.strangers, H.freshPrompt, H.pressButton, H.owe

-- As the client of the session files them: with a surname on Forever alone.
local ANNA, BERT, CARA, YARA
local function filed(first, last) return Mock.surnames and (first .. " " .. last) or first end

local function flat(text) return (tostring(text):gsub("\n", " / ")) end
local function said() return table.concat(Mock.printed, "\n") end

-- One session. opts.units: who exists, by token; opts.globals: globals replaced
-- for its length; opts.known: the only spells learned; opts.wearing: your own
-- buffs by id (everything, when it says nothing); flavour, class and group as the
-- mock names them. body(ns, units) runs with the prompt fresh and no timer of the
-- login's left, and everything is put back whether it finished or threw.
local function with(scenario, opts, body)
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	ANNA, BERT, CARA, YARA = filed("Anna", "Aim"), filed("Bert", "Beside"), filed("Cara", "Close"), filed("Yara", "Yew")
	if opts.class then Mock.class = opts.class end
	if opts.group then Mock.groupSize = opts.group end
	if opts.known then
		Mock.knownSpells = {}
		for _, id in ipairs(opts.known) do Mock.knownSpells[id] = true end
	end
	local saved = {}
	for name in pairs(opts.globals or {}) do saved[name] = rawget(_G, name) end
	local units = opts.units or {}
	local undo = strangers(units)
	local ok, err = pcall(function()
		for name, value in pairs(opts.globals or {}) do rawset(_G, name, value) end
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		Mock.timers = {}
		ns.Prompt:ExitTest()
		ns.db.profile.verbose = false
		if opts.wearing then
			Mock.playerHeld = opts.wearing
			ns.ForgetUnitAuras(ns.plain(UnitGUID("player")))
		end
		Mock.printed = {}
		body(ns, units)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for name in pairs(opts.globals or {}) do rawset(_G, name, saved[name]) end
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The queue as it stands, and one person's entry in it.
local function entryOf(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then return entry end
	end
	return nil
end

local function mine(ns)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason == "self" then return entry end
	end
	return nil
end

local function plate(ns, units, token, first, last)
	units[token] = { first, last }
	ns.addon:NAME_PLATE_UNIT_ADDED("NAME_PLATE_UNIT_ADDED", token)
end

local function unplate(ns, units, token)
	units[token] = nil
	ns.addon:NAME_PLATE_UNIT_REMOVED("NAME_PLATE_UNIT_REMOVED", token)
end

local function trail(ns, text)
	for _, row in ipairs(ns.db.char.trail or {}) do
		if row.text:find(text, 1, true) then return row.text end
	end
	return nil
end

-- ------------------------------------------------------------------ presses that come to nothing
-- GitHub issue 128: a buff the game refused on somebody was held off them for
-- ten minutes, and offered again half a minute later because an aura on them
-- changed, forty times in twenty-five minutes. The third press of one buff on
-- one person to come to nothing holds it whatever changes on them.
local INVALID, RANGE = "Invalid target", "Out of range"
local guids = 0

local function press(ns, buff)
	Mock.advance(1)
	ns.pendingClick = nil
	ns.Prompt:InvalidateMacro()
	ns.Prompt:ApplyTarget({ name = ANNA, short = ANNA, targetName = ANNA, unit = "party1", inGroup = true,
		buff = buff or ns.FindBuff("MAGE", "intellect"), reason = "group", ranged = true })
	local post = ns.Prompt:GetButton().scripts.PostClick
	if post then post(ns.Prompt:GetButton(), "LeftButton", true) end
	return ns.pendingClick ~= nil
end

-- A press the client sends and the server refuses; `err` is the game's reason,
-- arriving just after it when `late` is true, just before it otherwise.
local function refused(ns, err, late)
	guids = guids + 1
	local guid = "Cast-T" .. guids
	if not press(ns) then return false end
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", ANNA, guid, 1459)
	Mock.advance(0.1)
	if err and not late then ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", guid, 1459)
	if err and late then ns.addon:UI_ERROR_MESSAGE(nil, 0, err) end
	Mock.runTimers(0.5)
	return true
end

-- A press the game never answers, let go by the tick as its window runs out.
local function unanswered(ns)
	if not press(ns) then return false end
	Mock.advance(2.5)
	ns.addon:Tick()
	Mock.runTimers(0.5)
	return true
end

local function aura(ns)
	ns.addon:UNIT_AURA(nil, "party1", { isFullUpdate = false, addedAuras = { { spellId = 1 } } })
end

local function held(ns) return ns.IsBlocked(ANNA, "intellect", GetTime() + 400) end

local function threeTimes()
	local n = 0
	for _, line in ipairs(Mock.printed) do
		if line:find("three times in a row", 1, true) then n = n + 1 end
	end
	return n
end

local PARTY = { group = 2, units = { party1 = { "Anna", "Aim" } },
	globals = { SPELL_FAILED_BAD_TARGETS = INVALID, ERR_OUT_OF_RANGE = RANGE } }
local function party() -- a table of its own each time, since the scenario writes in it
	return { group = PARTY.group, units = { party1 = { "Anna", "Aim" } }, globals = PARTY.globals }
end

for _, case in ipairs({ { "with no reason" }, { "for a reason about them", INVALID .. "." },
	{ "for a reason said just after", INVALID .. ".", true } }) do
	local scenario = "third-queue: a buff refused three times " .. case[1] .. " stays off them whatever changes on them"
	with(scenario, party(), function(ns)
		for i = 1, 2 do
			if not refused(ns, case[2], case[3]) then fail(scenario, "SKIPPED -- press " .. i .. " parked nothing") return end
			aura(ns)
			if held(ns) then fail(scenario, "refusal " .. i .. " already held it for good") end
		end
		refused(ns, case[2], case[3])
		if not held(ns) then
			fail(scenario, "refused a third time, a buff on them changed between each, and it is offered again within minutes")
		end
		aura(ns)
		if not held(ns) then fail(scenario, "another buff on them lifted the hold again") end
		if threeTimes() ~= 1 then fail(scenario, "chat said it " .. threeTimes() .. " times, not once: " .. flat(said())) end
		if not (said():find(ANNA, 1, true) and said():find("Offer held-back buffs again", 1, true)) then
			fail(scenario, "the line does not say who, or how to try again: " .. flat(said()))
		end
		if said():find("keeps refusing", 1, true) then fail(scenario, "chat said the same twice over: " .. flat(said())) end
		-- Home's button brings them back at once, the person's own back-off too.
		ns.OfferHeldAgain()
		if ns.IsBlocked(ANNA, "intellect", GetTime() + 2) then
			fail(scenario, "Offer held-back buffs again left them off the prompt")
		end
	end)
end

do
	local scenario = "third-queue: a third refusal that was about the place holds nothing"
	with(scenario, party(), function(ns)
		refused(ns)
		aura(ns)
		refused(ns)
		aura(ns)
		if not refused(ns, RANGE .. ".", true) then fail(scenario, "SKIPPED -- the third press parked nothing") return end
		if held(ns) then fail(scenario, "out of range, said just after the refusal, held the buff off them") end
		if threeTimes() > 0 then fail(scenario, "and chat said so: " .. flat(said())) end
	end)
end

-- The third with no reason holds the buff, and the reason comes a moment later
-- and is about something else: the hold is lifted and the person stays backed
-- off, so chat says that instead. It said nothing, and they were just gone.
local FORM = "You are in shapeshift form"
local function refusingLines()
	local n = 0
	for _, line in ipairs(Mock.printed) do
		if line:find("keeps refusing", 1, true) then n = n + 1 end
	end
	return n
end

do
	local scenario = "third-queue: a third refusal explained late by something else still says they are backed off"
	with(scenario, party(), function(ns)
		refused(ns)
		aura(ns)
		refused(ns)
		aura(ns)
		if not refused(ns, FORM .. ".", true) then fail(scenario, "SKIPPED -- the third press parked nothing") return end
		if held(ns) then fail(scenario, "SKIPPED -- a reason about something else left the buff held") return end
		if not ns.IsBlocked(ANNA, nil, GetTime() + 200) then
			fail(scenario, "SKIPPED -- three refusals in a row did not back her off")
			return
		end
		if threeTimes() > 0 then fail(scenario, "chat says the buff is held, which was taken back: " .. flat(said())) end
		if refusingLines() ~= 1 then
			fail(scenario, "off the prompt for five minutes, and chat said so " .. refusingLines() .. " times, not once: " .. flat(said()))
		end
		if not said():find(FORM, 1, true) then fail(scenario, "the game's reason is not in the line: " .. flat(said())) end
	end)
end

do
	local scenario = "third-queue: a third refusal explained late, on your own target, is told once they are backed off"
	with(scenario, party(), function(ns, units)
		units.target = { "Anna", "Aim" }
		Mock.advance(5)
		ns.addon:PLAYER_TARGET_CHANGED()
		refused(ns)
		aura(ns)
		refused(ns)
		aura(ns)
		if not refused(ns, FORM .. ".", true) then fail(scenario, "SKIPPED -- the third press parked nothing") return end
		if ns.IsBlocked(ANNA, nil, GetTime() + 2) then fail(scenario, "SKIPPED -- your own target was backed off") return end
		if refusingLines() + threeTimes() > 0 then
			fail(scenario, "she is still offered, and chat says she is not: " .. flat(said()))
		end
		-- No longer your target: the next one does back her off, and says so.
		units.target = nil
		Mock.advance(5)
		ns.addon:PLAYER_TARGET_CHANGED()
		refused(ns, FORM .. ".")
		if not ns.IsBlocked(ANNA, nil, GetTime() + 200) then fail(scenario, "SKIPPED -- the fourth did not back her off") return end
		if refusingLines() ~= 1 then
			fail(scenario, "off the prompt for five minutes, and chat said so " .. refusingLines() .. " times, not once: " .. flat(said()))
		end
	end)
end

-- A cooldown or a cast in progress is what a second press inside the moment
-- raises too: said just after the refusal it explains nothing, and the hold stands.
do
	local scenario = "third-queue: a cooldown said just after the third refusal does not lift the hold"
	local opts = party()
	opts.globals = { SPELL_FAILED_BAD_TARGETS = INVALID, SPELL_FAILED_NOT_READY = "Not yet recovered" }
	with(scenario, opts, function(ns)
		refused(ns)
		aura(ns)
		refused(ns)
		aura(ns)
		if not refused(ns, "Not yet recovered.", true) then fail(scenario, "SKIPPED -- the third press parked nothing") return end
		if not held(ns) then fail(scenario, "a second press's own cooldown lifted the hold the third refusal made") end
		if threeTimes() ~= 1 then fail(scenario, "chat said it " .. threeTimes() .. " times, not once: " .. flat(said())) end
	end)
end

-- Your own buff goes by the rule for two in a row, which a change of buffs on
-- you lifts: never held off you for ten minutes whatever changes.
do
	local scenario = "third-queue: your own buff refused three times is not held off you whatever changes"
	with(scenario, { units = {}, wearing = {}, globals = { SPELL_FAILED_BAD_TARGETS = INVALID } }, function(ns)
		local me = ns.UnitFullName("player")
		for _ = 1, 3 do
			Mock.advance(3)
			ns.NoteRefusal(me, nil, nil, nil, "intellect")
			Mock.runTimers(0.5)
			ns.addon:UNIT_AURA(nil, "player", { isFullUpdate = false, addedAuras = { { spellId = 1 } } })
		end
		if #Mock.printed == 0 then fail(scenario, "SKIPPED -- three refusals in a row said nothing at all") return end
		if ns.IsBlocked(me, "intellect", GetTime() + 400) then
			fail(scenario, "your own Intellect is held off you for ten minutes though your buffs changed between")
		end
		if threeTimes() > 0 then fail(scenario, "chat speaks of you as of somebody else: " .. flat(said())) end
	end)
end

do
	local scenario = "third-queue: a buff the game never answers three times is held off them"
	with(scenario, party(), function(ns)
		for i = 1, 2 do
			if not unanswered(ns) then fail(scenario, "SKIPPED -- press " .. i .. " parked nothing") return end
			if held(ns) then fail(scenario, i .. " presses with no answer held it") end
		end
		unanswered(ns)
		if not held(ns) then fail(scenario, "three presses in a row with no answer, and it is offered again two seconds later") end
		if threeTimes() ~= 1 then fail(scenario, "chat said it " .. threeTimes() .. " times, not once") end
	end)
end

do
	local scenario = "third-queue: a press another button cut short is no press that came to nothing"
	with(scenario, party(), function(ns)
		for i = 1, 3 do
			if not press(ns) then fail(scenario, "SKIPPED -- press " .. i .. " parked nothing") return end
			Mock.advance(0.2)
			ns.ExpirePendingClick(ns.pendingClick, "you broke free instead")
		end
		Mock.runTimers(0.5)
		if held(ns) then fail(scenario, "three presses let go by break free held the buff off them") end
	end)
end

do
	local scenario = "third-queue: a cast that lands starts the count of three again"
	with(scenario, party(), function(ns)
		refused(ns)
		aura(ns)
		refused(ns)
		aura(ns)
		if not press(ns) then fail(scenario, "SKIPPED -- the landing press parked nothing") return end
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", ANNA, "Cast-T-landed", 1459)
		Mock.advance(2.5)
		ns.addon:Tick()
		refused(ns)
		if held(ns) then fail(scenario, "two refusals, a cast that landed and one refusal held the buff") end
	end)
end

-- ------------------------------------------------------------------ the page the button is on
do
	local scenario = "third-queue: the twice-refused line names the page its button is on"
	with(scenario, party(), function(ns)
		refused(ns)
		if not refused(ns) then fail(scenario, "SKIPPED -- the second press parked nothing") return end
		local page = ns.TabName("who.heldRetry")
		if page == "" then fail(scenario, "SKIPPED -- the window places the button nowhere") return end
		if not said():find("twice running", 1, true) then fail(scenario, "nothing was said: " .. flat(said())) return end
		if not said():find("(" .. page .. ")", 1, true) then
			fail(scenario, "the button is on " .. page .. ", and the line says: " .. flat(said()))
		end
	end)
end

-- ------------------------------------------------------------------ a stronger one, spread to the team
-- GitHub issue 116 again: a team-mate who had died before the refusal was not
-- counted as covered, the cover's stamp lying twenty minutes back.
do
	local INTELLECT, STRONGER = 1459, "A more powerful spell is already active"
	local scenario = "third-queue: a team-mate who died before a stronger one was told of is covered too"
	local dead = {}
	with(scenario, { flavour = "camelot", group = 4, known = { INTELLECT }, wearing = {},
		units = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" }, party3 = { "Cara", "Close" } },
		globals = { SPELL_FAILED_AURA_BOUNCED = STRONGER,
			UnitIsDeadOrGhost = function(unit) return dead[unit] == true end } }, function(ns)
		ns.db.profile.sources.strangers = false
		Mock.secretAuraIds = { [INTELLECT] = true }
		Mock.advance(1)
		if not (entryOf(ns, BERT) and entryOf(ns, CARA)) then
			fail(scenario, "SKIPPED -- the hidden team is not offered the buff")
			return
		end
		-- Bert dies and is raised, a minute before the game says it.
		dead.party2 = true
		ns.BuildQueue()
		dead.party2 = nil
		Mock.advance(60)
		ns.addon:Tick()
		if not entryOf(ns, BERT) then fail(scenario, "SKIPPED -- Bert is not offered once he is up") return end
		ns.NoteRefusal(ANNA, STRONGER .. ".", nil, nil, "intellect")
		Mock.advance(1)
		if entryOf(ns, CARA) then fail(scenario, "SKIPPED -- Cara, who never died, is still offered") return end
		if entryOf(ns, BERT) then fail(scenario, "Bert, who died a minute earlier, is still offered") end
		-- A death after it ends his cover, as before.
		dead.party2 = true
		ns.BuildQueue()
		dead.party2 = nil
		Mock.advance(1)
		if not entryOf(ns, BERT) then fail(scenario, "Bert died after it, and is still taken to wear it") end
		-- Home's button offers the rest again too, not only the one refused.
		ns.OfferHeldAgain()
		if not (entryOf(ns, CARA) and entryOf(ns, ANNA)) then
			fail(scenario, "Offer held-back buffs again brought back only the one refused")
		end
	end)
end

-- One of them had a cast of yours, and died since: it went with him, and the
-- stronger one covers him as it does the rest.
do
	local INTELLECT, STRONGER = 1459, "A more powerful spell is already active"
	local scenario = "third-queue: a team-mate who died since your own cast is covered by a stronger one too"
	local dead = {}
	with(scenario, { flavour = "camelot", group = 4, known = { INTELLECT }, wearing = {},
		units = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" }, party3 = { "Cara", "Close" } },
		globals = { SPELL_FAILED_AURA_BOUNCED = STRONGER,
			UnitIsDeadOrGhost = function(unit) return dead[unit] == true end } }, function(ns)
		ns.db.profile.sources.strangers = false
		Mock.secretAuraIds = { [INTELLECT] = true }
		Mock.advance(1)
		if not entryOf(ns, BERT) then fail(scenario, "SKIPPED -- the hidden team is not offered the buff") return end
		ns.NoteCover(BERT, "intellect", GetTime())
		Mock.advance(1)
		if entryOf(ns, BERT) then fail(scenario, "SKIPPED -- your cast on Bert covers nothing") return end
		dead.party2 = true
		ns.BuildQueue()
		dead.party2 = nil
		Mock.advance(1)
		if not entryOf(ns, BERT) then fail(scenario, "SKIPPED -- Bert died and is still taken to wear your cast") return end
		ns.NoteRefusal(ANNA, STRONGER .. ".", nil, nil, "intellect")
		Mock.advance(1)
		if entryOf(ns, CARA) then fail(scenario, "SKIPPED -- Cara, who had no cast of yours, is still offered") return end
		if entryOf(ns, BERT) then fail(scenario, "a cast that went with his death keeps Bert out of the cover, and he is offered") end
	end)
end

-- ------------------------------------------------------------------ a favour whose giver has gone
-- A verdict on a favour's giver lasted one scan: once their nameplate went they
-- were offered again by name, with the chime, further off than before.
for _, case in ipairs({ { "out of range", false }, { "dead", true }, { "in a fight they are left out of", "fight" } }) do
	local scenario = "third-queue: somebody who buffed you and was last seen " .. case[1] .. " is not offered by name"
	local state = {}
	with(scenario, { units = {}, globals = {
		UnitIsDeadOrGhost = function(unit) return state.dead == true and unit == "nameplate1" end,
		UnitAffectingCombat = function(unit) return state.fight == true and unit == "nameplate1" end,
	} }, function(ns, units)
		ns.db.profile.filters.skipFighting = case[2] == "fight"
		owe(ns, ANNA)
		if not entryOf(ns, ANNA) then fail(scenario, "SKIPPED -- a fresh favour is not offered by name at all") return end
		plate(ns, units, "nameplate1", "Anna", "Aim")
		if not entryOf(ns, ANNA) then fail(scenario, "SKIPPED -- she is not offered with her nameplate up") return end
		local function wrong(on)
			state.dead, state.fight = on and case[2] == true, on and case[2] == "fight"
			Mock.rangeByUnit = on and case[2] == false and { nameplate1 = false } or nil
		end
		wrong(true)
		if entryOf(ns, ANNA) then fail(scenario, "SKIPPED -- she is offered all the same with her nameplate up") return end
		unplate(ns, units, "nameplate1")
		wrong(false)
		Mock.advance(1)
		if entryOf(ns, ANNA) then fail(scenario, "her nameplate went a second later, and she is back on the prompt by name") end
		if not ns.owed[ANNA] then fail(scenario, "her favour was let go with her") end
		-- A token that finds her within reach takes it back, and she may be
		-- offered by name again once it goes.
		plate(ns, units, "nameplate1", "Anna", "Aim")
		if not entryOf(ns, ANNA) then fail(scenario, "found within reach again, she is not offered") end
		unplate(ns, units, "nameplate1")
		Mock.advance(1)
		if not entryOf(ns, ANNA) then fail(scenario, "found within reach and gone again, she is not offered by name") end
	end)
end

do
	local scenario = "third-queue: a favour whose giver no press can target waits until a token finds them"
	with(scenario, { units = {} }, function(ns, units)
		owe(ns, ANNA)
		ns.addon:Tick()
		if ns.Prompt:PanelName() ~= ANNA then fail(scenario, "SKIPPED -- the prompt is not on her") return end
		ns.pendingClick = nil
		local ran = pressButton(ns)
		if not (ns.pendingClick and ns.pendingClick.guarded) then
			fail(scenario, "SKIPPED -- the press asked for no friendly target: " .. flat(ran))
			return
		end
		Mock.advance(2.5)
		ns.addon:Tick()
		Mock.advance(3)
		if entryOf(ns, ANNA) then fail(scenario, "the press found nobody, and three seconds later she is offered by name again") end
		plate(ns, units, "nameplate1", "Anna", "Aim")
		if not entryOf(ns, ANNA) then fail(scenario, "her nameplate up, she is not offered") end
	end)
end

-- With "Let them go sooner if they have probably left" switched off nobody is
-- let go for looking gone, by a loading screen or by any of these: one press
-- that found nobody, or one look out of range, took them off for the whole favour.
do
	local scenario = "third-queue: nobody is let go for looking gone with that switched off"
	with(scenario, { units = {} }, function(ns, units)
		ns.db.profile.filters.reachableOnly = false
		owe(ns, ANNA)
		ns.owed[ANNA].expires = GetTime() + 600
		ns.addon:Tick()
		if ns.Prompt:PanelName() ~= ANNA then fail(scenario, "SKIPPED -- the prompt is not on her") return end
		ns.pendingClick = nil
		local ran = pressButton(ns)
		if not (ns.pendingClick and ns.pendingClick.guarded) then
			fail(scenario, "SKIPPED -- the press asked for no friendly target: " .. flat(ran))
			return
		end
		Mock.advance(2.5)
		ns.addon:Tick()
		Mock.advance(3)
		if not entryOf(ns, ANNA) then fail(scenario, "one press that found nobody took her off the prompt") end
		-- One look at her out of range, and gone again: a favour of its own,
		-- which no press has touched.
		wipe(ns.tried)
		wipe(ns.refusals)
		owe(ns, ANNA)
		plate(ns, units, "nameplate1", "Anna", "Aim")
		Mock.rangeByUnit = { nameplate1 = false }
		if entryOf(ns, ANNA) then fail(scenario, "SKIPPED -- she is offered out of range") return end
		unplate(ns, units, "nameplate1")
		Mock.rangeByUnit = nil
		Mock.advance(1)
		if not entryOf(ns, ANNA) then fail(scenario, "seen once out of range, she is not offered again") end
	end)
end

-- ------------------------------------------------------------------ your own buffs after a loading screen
-- GitHub issues 100 and 145, and the owner's own trail: the client's list of your
-- buffs is empty for up to seven seconds after a loading screen or a login, and
-- the prompt offered you the Intellect you were wearing.
local INTELLECT_RANKS = { 10157, 10156, 1461, 1460, 1459 }
for _, login in ipairs({ false, true }) do
	local scenario = "third-queue: your own buffs are not offered while the client has yet to hand them over ("
		.. (login and "a login" or "a loading screen") .. ")"
	with(scenario, { units = {}, wearing = { [1459] = true } }, function(ns)
		if mine(ns) then fail(scenario, "SKIPPED -- wearing it, you are offered it before the loading screen") return end
		Mock.playerHeld, Mock.noAuras = {}, true
		ns.addon:PLAYER_ENTERING_WORLD(nil, login, false)
		for _ = 1, 17 do
			Mock.runTimers(0.4)
			if mine(ns) then
				fail(scenario, "with the client's list still empty you are offered " .. mine(ns).buff.key)
				break
			end
		end
		-- The list comes, and nothing was ever missing.
		Mock.playerHeld, Mock.noAuras = { [1459] = true }, false
		ns.addon:UNIT_AURA(nil, "player")
		Mock.advance(1)
		if mine(ns) then fail(scenario, "the list handed over, you are offered " .. mine(ns).buff.key) end
	end)
end

do
	local scenario = "third-queue: somebody who really wears nothing is reminded after the loading screen"
	with(scenario, { units = {}, wearing = {} }, function(ns)
		if not mine(ns) then fail(scenario, "SKIPPED -- wearing nothing, you are offered nothing") return end
		-- Something else is on you: the list was handed over, and what is not
		-- in it is missing.
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, false)
		ns.addon:UNIT_AURA(nil, "player")
		Mock.advance(0.5)
		if mine(ns) then fail(scenario, "half a second in, the reading is believed already") end
		Mock.advance(2)
		if not mine(ns) then fail(scenario, "the list handed over, and still nothing two and a half seconds in") end
		-- Nothing at all on you: after ten seconds it is what it says.
		Mock.noAuras = true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, false)
		Mock.advance(5)
		if mine(ns) then fail(scenario, "an empty list was believed after five seconds") end
		Mock.advance(6)
		if not mine(ns) then fail(scenario, "eleven seconds in and wearing nothing, you are never reminded") end
		-- A /reload keeps the list.
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, true)
		if not mine(ns) then fail(scenario, "a /reload took your own reminder off the prompt") end
	end)
end

-- ------------------------------------------------------------------ the consumables button
-- "Put consumables on a button of their own" kept the button up, armed, while you
-- were dead, on a flight, in a vehicle, or with the prompt hidden for crafting.
do
	local scenario = "third-queue: the consumables button goes with the prompt when you can use nothing"
	local state = {}
	local bags = {}
	with(scenario, { flavour = "camelot", class = "WARRIOR", units = {}, wearing = {}, known = {}, globals = {
		C_Item = {
			GetItemCount = function(id) return bags[id] or 0 end,
			GetItemNameByID = function(id) return "Food " .. id end,
			RequestLoadItemDataByID = function() end,
			GetItemIconByID = function(id) return 7100000 + id end,
			GetItemInfoInstant = function(id) return id, "Consumable", "", "", 7100000 + id, 0, 5 end,
		},
		UnitLevel = function() return 60 end,
		IsResting = function() return false end,
		IsMounted = function() return state.mounted == true end,
		UnitIsDeadOrGhost = function(unit) return unit == "player" and state.dead == true end,
		UnitOnTaxi = function() return state.taxi == true end,
		UnitInVehicle = function() return state.vehicle == true end,
		UnitIsCharmed = function() return state.charmed == true end,
	} }, function(ns)
		-- Well Fed is read by its name, which the mock has for no food's aura.
		local spells, auras = C_Spell, C_UnitAuras
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return id == ns.FOODS.camelot.fed and "Well Fed" or spells.GetSpellName(id) end,
		}, { __index = spells }))
		rawset(_G, "C_UnitAuras", setmetatable({ GetAuraDataBySpellName = function() return nil end }, { __index = auras }))
		local db = ns.db.profile
		db.ownBuffs.pick.food, db.ownBuffs.apart = "auto", true
		bags[ns.FOODS.camelot[1][1]] = 3
		ns.addon:BAG_UPDATE_DELAYED()
		ns.ForgetScrolls()
		local function due() return ns.SupplyEntry(db, GetTime()) ~= nil end
		if not due() then fail(scenario, "SKIPPED -- food due and in the bags, and the button has nothing") return end
		for _, what in ipairs({ "dead", "taxi", "vehicle", "charmed" }) do
			state[what] = true
			if due() then fail(scenario, what .. ": the button still offers food") end
			state[what] = nil
		end
		ns.craftWindowOpen = true
		if not due() then fail(scenario, "a profession window open takes it away with the switch off") end
		db.filters.hideCrafting = true
		if due() then fail(scenario, "a profession window open with Hide the prompt while I'm crafting on: still offered") end
		ns.craftWindowOpen, db.filters.hideCrafting = false, false
		-- Food waits for you to dismount by itself; a stone for the weapon does not,
		-- so the verdict is said here as it would be of one.
		local verdict, spell = ns.OwnVerdict, ns.FindOwnSpell("food" .. ns.FOODS.camelot[1][1])
		ns.OwnVerdict = function() return spell, false end
		state.mounted = true
		if not due() then fail(scenario, "SKIPPED -- mounted, with the switch off, the button has nothing") end
		db.filters.hideMounted = true
		if due() then fail(scenario, "mounted with Hide the prompt while I'm mounted on: still offered") end
		db.filters.hideMounted, state.mounted = false, nil
		ns.OwnVerdict = verdict
		-- Nor on your word that you wear no Well Fed right after a loading screen.
		Mock.noAuras = true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, false)
		if due() then fail(scenario, "right after a loading screen the button offers food") end
		rawset(_G, "C_Spell", spells)
		rawset(_G, "C_UnitAuras", auras)
	end)
end

-- ------------------------------------------------------------------ after everybody else
do
	local scenario = "third-queue: a stone running low waits for passers-by with my own after everybody else"
	with(scenario, { units = {}, wearing = {} }, function(ns)
		local db = ns.db.profile
		db.ownBuffs.itemsLast = true
		-- The verdict itself, as Core gives it for food or a scroll still on you.
		local spell
		for _, family in ipairs(ns.GetOwnFamilies()) do
			if ns.OwnItemsHeldToDungeons(family) and family.spells[1] then spell = spell or family.spells[1] end
		end
		if not spell then fail(scenario, "SKIPPED -- no family of the bags held to dungeons") return end
		local realKnown, realVerdict, realSelf = ns.KnownOwnFamilies, ns.OwnVerdict, ns.SelfBuffs
		ns.KnownOwnFamilies = function() return { spell.family } end
		ns.SelfBuffs = function() return {} end
		for _, up in ipairs({ false, true }) do
			ns.OwnVerdict = function() return spell, up, up and 120 or nil end
			local entry = mine(ns)
			if not entry then
				fail(scenario, "SKIPPED -- nothing of your own is offered, up " .. tostring(up))
			elseif not (entry.priority > ns.PRIORITY.nearby) then
				fail(scenario, (up and "running low" or "missing") .. ", it stands at " .. tostring(entry.priority)
					.. ", ahead of passers-by")
			end
		end
		db.ownBuffs.itemsLast = false
		local entry = mine(ns)
		if entry and entry.priority ~= ns.PRIORITY.group then
			fail(scenario, "with the switch off a top-up of yours no longer ranks with your group: " .. tostring(entry.priority))
		end
		ns.KnownOwnFamilies, ns.OwnVerdict, ns.SelfBuffs = realKnown, realVerdict, realSelf
	end)
end

-- ------------------------------------------------------------------ my target first
do
	local scenario = "third-queue: my target first takes the prompt off somebody else who buffed me"
	with(scenario, { units = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bert", "Beside" } } }, function(ns, units)
		owe(ns, ANNA)
		owe(ns, BERT)
		ns.addon:Tick()
		if ns.Prompt:PanelName() ~= ANNA then fail(scenario, "SKIPPED -- the prompt is not on Anna: " .. tostring(ns.Prompt:PanelName())) return end
		units.target = { "Bert", "Beside" }
		ns.addon:PLAYER_TARGET_CHANGED()
		Mock.advance(0.4)
		ns.addon:Tick()
		if ns.Prompt:PanelName() ~= BERT then
			fail(scenario, "both buffed you, you targeted Bert, and the prompt stays on " .. tostring(ns.Prompt:PanelName()))
		end
		local entry = entryOf(ns, BERT)
		if entry and entry.reason ~= "owed" then fail(scenario, "his favour is no longer said: " .. tostring(entry.reason)) end
		ns.db.profile.priority.target = false
		entry = entryOf(ns, BERT)
		if entry and entry.priority ~= ns.PRIORITY.owed then fail(scenario, "with the switch off he stands at " .. tostring(entry.priority)) end
	end)
end

-- ------------------------------------------------------------------ a pet met by two tokens
for _, other in ipairs({ "focus", "mouseover" }) do
	local scenario = "third-queue: a passer-by's pet with a nameplate is offered as your " .. other .. " too"
	local units = { nameplate1 = { "Fang" } }
	units[other] = { "Fang" }
	local compared = function(a, b)
		if a ~= "player" and b ~= "player" and a ~= "target" and b ~= "target" then return nil end
		return a == b
	end
	with(scenario, { units = units, globals = {
		UnitIsPlayer = function(token) return token == "player" end,
		UnitPlayerControlled = function() return true end,
		UnitCreatureFamily = function(token) return token ~= "player" and "Wolf" or nil end,
		-- WoW Forever and retail answer nothing for such a pair.
		UnitIsUnit = compared,
		UnitGUID = function(token) return token == "player" and "Player-1-1" or "Pet-0-Fang" end,
	} }, function(ns)
		ns.db.profile.sources.strangerPets = true
		local pets = 0
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.pet then pets = pets + 1 end
		end
		if pets ~= 1 then fail(scenario, pets .. " pets offered, not the one") end
		-- A wild beast of the same name beside it still leaves it out.
		rawset(_G, "UnitGUID", function(token) return token == "player" and "Player-1-1" or "Creature-" .. token end)
		Mock.advance(4)
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.pet then fail(scenario, "two units called Fang, and one is offered by that name") end
		end
	end)
end

-- ------------------------------------------------------------------ a ready check that runs its time
do
	local scenario = "third-queue: a ready check somebody never answers still puts the group first after it"
	with(scenario, { group = 2, units = { party1 = { "Anna", "Aim" }, nameplate1 = { "Bert", "Beside" } },
		globals = { UnitInParty = function(unit) return unit == "party1" end } }, function(ns)
		owe(ns, BERT)
		ns.db.profile.priority.readyCheck = true
		local function first()
			owe(ns, BERT)
			local queue = ns.BuildQueue()
			return queue[1] and queue[1].name
		end
		if first() ~= BERT then fail(scenario, "SKIPPED -- the favour is not first before the check") return end
		ns.addon:READY_CHECK("READY_CHECK", ANNA, 35)
		if first() ~= ANNA then fail(scenario, "SKIPPED -- the check does not put the group first") return end
		Mock.advance(35.2)
		ns.addon:READY_CHECK_FINISHED("READY_CHECK_FINISHED")
		if first() ~= ANNA then fail(scenario, "the check ran its whole time, and the group lost its place as it ended") end
		Mock.advance(61)
		if first() ~= BERT then fail(scenario, "a minute after it the group still comes first") end
	end)
end

-- ------------------------------------------------------------------ the lowest rank, and your target
do
	local scenario = "third-queue: your target gets your best rank with passers-by on the lowest"
	local worn = nil
	local ranks = { [1243] = 1, [1244] = 2, [1245] = 3 }
	with(scenario, { flavour = "camelot", class = "PRIEST", known = { 1243, 1244, 1245 }, units = { target = { "Anna", "Aim" } } }, function(ns, units)
		local base = C_Spell
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return ranks[id] and "Power Word: Fortitude" or base.GetSpellName(id) end,
			GetSpellSubtext = function(id) return ranks[id] and ("Rank " .. ranks[id]) or "" end,
			RequestLoadSpellData = function() end,
		}, { __index = base }))
		ns.Guard("probe", ns.ProbeCapabilities)
		local filters = ns.db.profile.filters
		filters.lowRankPassers = true
		local function line()
			Mock.advance(5)
			ns.Prompt:Refresh()
			return (flat(ns.Prompt:GetButton():GetAttribute("macrotext1") or "nothing"))
		end
		for _, first in ipairs({ true, false }) do
			ns.db.profile.priority.target = first
			local got = line()
			if got:find("(Rank", 1, true) or not got:find("Fortitude", 1, true) then
				fail(scenario, ("My target first %s: your target is cast %s"):format(first and "on" or "off", got))
			end
		end
		-- Wearing the rank a passer-by gets, your target is still offered yours.
		Mock.held = { [1243] = true }
		ns.ForgetUnitAuras(ns.plain(UnitGUID("target")))
		Mock.advance(5)
		if not entryOf(ns, ANNA) then fail(scenario, "your target wears rank 1, and is not offered your best") end
		-- As a passer-by they are covered by it.
		units.target, units.mouseover = nil, { "Anna", "Aim" }
		Mock.advance(5)
		if entryOf(ns, ANNA) then fail(scenario, "a passer-by who wears the lowest rank is offered it again") end
		rawset(_G, "C_Spell", base)
	end)
end

-- ------------------------------------------------------------------ what a report says
do
	local SIGHT = "Target not in line of sight"
	local scenario = "third-queue: /manners debug counts the refusals about where they stand"
	with(scenario, { units = { nameplate1 = { "Anna", "Aim" } }, globals = { SPELL_FAILED_LINE_OF_SIGHT = SIGHT } }, function(ns)
		for _ = 1, 2 do
			ns.NoteRefusal(ANNA, SIGHT .. ".", nil, false, "intellect", nil, true)
			Mock.advance(1)
		end
		local lines = table.concat(ns.RefusalLines(GetTime()), "\n")
		if not lines:find("refused 2 times in a row", 1, true) then
			fail(scenario, "refused twice for sight, and the line says: " .. lines)
		end
	end)
end

do
	local scenario = "third-queue: the last rejections are of people, not of a town's NPCs"
	local npc, dead = true, false
	with(scenario, { units = { nameplate1 = { "Guard" } }, globals = {
		UnitIsPlayer = function(unit) return unit == "player" or not npc end,
		UnitIsDeadOrGhost = function(unit) return dead and unit ~= "player" end,
	} }, function(ns)
		local function count()
			local n = 0
			for _, line in ipairs(ns.ContextRejectionLines()) do
				if line:find("target=nameplate1", 1, true) or line:find("reason=self", 1, true) then n = n + 1 end
			end
			return n
		end
		local before = count()
		ns.BuildQueue()
		ns.ContextTarget("buff", "player")
		if count() ~= before then
			fail(scenario, "a scan past an NPC and you filled the list: " .. table.concat(ns.ContextRejectionLines(), " | "))
		end
		npc, dead = false, true
		ns.BuildQueue()
		if count() ~= before + 1 then fail(scenario, "a dead player is not in the list") end
	end)
end

do
	local scenario = "third-queue: a report says how the own reminders were switched off"
	with(scenario, { units = {}, wearing = {} }, function(ns)
		local entry = mine(ns)
		if not entry then fail(scenario, "SKIPPED -- nothing of your own is offered") return end
		ns.StopOfferingSelf(entry)
		if ns.db.profile.sources.self ~= false then fail(scenario, "SKIPPED -- Never left the switch on") return end
		if not trail(ns, "Never on your own intellect") then fail(scenario, "Never on the prompt left no line in the trail") end
		local control = ns.optionsTable.args.who.args.self
		control.set({ "self" }, true)
		if ns.db.profile.sources.self ~= true then fail(scenario, "the page's switch wrote nothing") end
		if not trail(ns, "switched on on its page") then fail(scenario, "the page's switch left no line in the trail") end
	end)
end

-- ------------------------------------------------------------------ a name with your own realm on it
do
	local scenario = "third-queue: a pasted name with your own realm on it matches"
	with(scenario, { flavour = "vanilla", units = {}, globals = { GetNormalizedRealmName = function() return "TwinPeaks" end } }, function(ns)
		ns.NeverOfferList("Bert-Twin Peaks, cara-twinpeaks\nDora-Gehennas")
		if not ns.IsNeverOffered("Bert") then fail(scenario, "Bert-Twin Peaks was added, and Bert of your own realm is still offered") end
		if not ns.IsNeverOffered("Cara") then fail(scenario, "cara-twinpeaks was added, and Cara is still offered") end
		-- The realm written out means that one person.
		if ns.IsNeverOffered("Bert-Gehennas") then fail(scenario, "Bert of another realm was left out with him") end
		if not ns.IsNeverOffered("Dora-Gehennas") or ns.IsNeverOffered("Dora") then
			fail(scenario, "a name of another realm no longer means that person alone")
		end
		if ns.AllowAgain("Bert-TwinPeaks") ~= "Bert" then fail(scenario, "/manners allow with the same spelling finds nobody") end
		-- One kept from before it was filed so can still be taken off.
		ns.db.profile.never["Egon-TwinPeaks"] = true
		if ns.AllowAgain("Egon-TwinPeaks") ~= "Egon-TwinPeaks" then fail(scenario, "an entry kept with the realm cannot be taken off") end
	end)
end

-- ------------------------------------------------------------------ after a wipe
do
	local scenario = "third-queue: of the dead, those who can raise others with you come first"
	local classes = { party1 = "WARRIOR", party2 = "MAGE", party3 = "PRIEST" }
	with(scenario, { class = "PRIEST", group = 4, known = { 2006 },
		units = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" }, party3 = { "Yara", "Yew" } },
		globals = {
			UnitClass = function(unit)
				local class = unit == "player" and "PRIEST" or classes[unit]
				return class, class
			end,
			UnitIsDeadOrGhost = function(unit) return classes[unit] ~= nil end,
			UnitIsGhost = function() return false end,
			UnitHasIncomingResurrection = function() return false end,
			UnitIsFeignDeath = function() return false end,
			UnitAffectingCombat = function() return false end,
			UnitIsVisible = function() return true end,
		} }, function(ns)
		local function order()
			local out = {}
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.res then out[#out + 1] = entry.name end
			end
			return table.concat(out, ", ")
		end
		local got = order()
		if got ~= YARA .. ", " .. ANNA .. ", " .. BERT then fail(scenario, "the dead are offered in this order: " .. got) end
		-- Out of reach she waits like anybody.
		Mock.rangeByUnit = { party3 = false }
		Mock.advance(1)
		got = order()
		if got:find("^Yara") then fail(scenario, "a priest out of reach still comes first: " .. got) end
	end)
end

-- ------------------------------------------------------------------ the companion pet's list
do
	local LANTERN, LANTERN_SPELL, EGG_SPELL = 269615, 1282626, 23428
	local scenario = "third-queue: a quest's lantern is no companion pet"
	with(scenario, { flavour = "camelot", units = {}, wearing = {} }, function(ns)
		for client, rows in pairs(ns.PETS) do
			for _, row in ipairs(rows) do
				-- Forever's three lanterns, the Moro'gai gems, and Burning Crusade's
				-- whistle, crystal, cage and embers.
				for _, item in ipairs({ 268515, 268517, LANTERN, 18153, 18155, 18156, 18157, 18158, 18159, 30803, 31815, 32834, 34253 }) do
					if row[1] == item then fail(scenario, client .. " lists item " .. item) end
				end
			end
		end
		ns.db.profile.ownBuffs.pick.pet = "auto"
		ns.db.char.pet = nil
		ns.Pet:Cast(LANTERN_SPELL)
		if ns.db.char.pet ~= nil then fail(scenario, "lighting the lantern was noted as your pet") end
		ns.Pet:Cast(EGG_SPELL)
		if not (ns.db.char.pet and ns.db.char.pet.out) then fail(scenario, "SKIPPED -- a turtle egg's use is not noted either") end
		-- One noted as put away before this list: nothing of yours was.
		ns.db.char.pet = { dismissed = true, last = "pet" .. LANTERN }
		Mock.advance(20)
		if ns.PetHold(GetTime()) == "dismissed" then fail(scenario, "a lantern put out by hand still keeps every pet away") end
		ns.db.char.pet = { dismissed = true, last = "pet18963" }
		if ns.PetHold(GetTime()) ~= "dismissed" then fail(scenario, "an egg put away by hand no longer keeps it away") end
	end)
end

for _, flavour in ipairs({ "vanilla", "tbc" }) do
	local scenario = "third-queue: Winter Veil's snowman counts as your pet and asks for a Snowball (" .. flavour .. ")"
	local KIT, KIT_SPELL, SNOWBALL = 21309, 26469, 17202
	local bags = {}
	with(scenario, { flavour = flavour, class = "WARRIOR", units = {}, wearing = {}, known = {}, globals = {
		C_Item = {
			GetItemCount = function(id) return bags[id] or 0 end,
			GetItemNameByID = function(id) return "Item " .. id end,
			RequestLoadItemDataByID = function() end,
			GetItemIconByID = function(id) return 7100000 + id end,
			GetItemInfoInstant = function(id) return id, "Miscellaneous", "", "", 7100000 + id, 15, 0 end,
		},
		UnitLevel = function() return 30 end,
		IsResting = function() return false end,
		IsMounted = function() return false end,
		IsInInstance = function() return false, "none" end,
	} }, function(ns)
		ns.db.profile.ownBuffs.pick.pet = "auto"
		bags[KIT] = 1
		ns.addon:BAG_UPDATE_DELAYED()
		ns.ForgetScrolls()
		Mock.advance(20)
		if mine(ns) then fail(scenario, "with no Snowball in the bags you are offered " .. mine(ns).buff.key) end
		bags[SNOWBALL] = 5
		ns.addon:BAG_UPDATE_DELAYED()
		Mock.advance(4)
		local entry = mine(ns)
		if not (entry and entry.buff.item == KIT) then
			fail(scenario, "with a Snowball the snowman is not offered: " .. tostring(entry and entry.buff.key))
		end
		-- Brought out by hand: it is out, and nothing else is offered over it.
		bags[8485] = 1
		ns.addon:BAG_UPDATE_DELAYED()
		ns.Pet:Cast(KIT_SPELL)
		Mock.advance(4)
		if mine(ns) then fail(scenario, "the snowman is out, and you are offered " .. mine(ns).buff.key) end
	end)
end
