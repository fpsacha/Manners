-- The third bug pass of 21 December 2026, the press: what a press, a
-- right-click, the bar macro and the prompt's key do, in a fight and out.
--
-- Every name starts with "third-press:" so a mutation in
-- tests/mutations/third-press.py can name exactly one.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

local BINDING = "CLICK MannersPrompt:LeftButton"
local PEOPLE = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bob", "Bright" }, nameplate3 = { "Cara", "Cole" } }
local NAMES = { "Anna Aim", "Bob Bright", "Cara Cole" }

local function flat(text) return (tostring(text):gsub("\n", " / ")) end
local function said() return table.concat(Mock.printed, "\n") end

local function castsSince(n)
	local out = {}
	for i = n + 1, #Mock.castLog do
		local e = Mock.castLog[i]
		if e.spell and not e.refused then out[#out + 1] = e end
	end
	return out
end

-- Three people on nameplates, all owed, the prompt up on one of them; Forever
-- unless `opts.flavour` says otherwise. `opts.setup(ns, p)` runs once the
-- prompt is up and before the first scan, `opts.before()` before the load.
local function with(scenario, body, opts)
	opts = opts or {}
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	if opts.class then Mock.class = opts.class end
	local restore = strangers(opts.people or PEOPLE)
	local saved = {}
	for _, name in ipairs({ "RegisterStateDriver", "IsShiftKeyDown", "C_Spell", "GetSpellInfo" }) do saved[name] = rawget(_G, name) end
	local ok, err = true, nil
	if opts.before then opts.before() end
	local ns = load(scenario)
	if ns then
		ok, err = pcall(function()
			freshPrompt(ns, scenario)
			Mock.timers = {}
			Mock.secureActions = true
			Mock.eventSink = ns.addon
			local p = ns.db.profile.prompt
			if opts.setup then opts.setup(ns, p) end
			ns.Prompt:ApplyStyle()
			for _, name in ipairs(opts.owed or NAMES) do owe(ns, name) end
			ns.addon:Tick()
			Mock.runTimers(0)
			body(ns, scenario, p)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	Mock.inCombat = false
	restore()
	for name, value in pairs(saved) do rawset(_G, name, value) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The pull and the end of a fight as the client orders them (fight-rota.lua).
local function pull(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_DISABLED()
	Mock.inCombat = true
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.runTimers(0)
end
local function release(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_ENABLED()
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	Mock.runTimers(0)
end

local function aimed(ns)
	local text = ns.Prompt:GetButton():GetAttribute("macrotext1") or ""
	return text:match("/target ([^\n]+)")
end
local function rightClick(ns)
	Mock.printed = {}
	ns.Prompt:GetButton():Click("RightButton", true)
end
-- The verdict of the last press off the panel, the press answered or given up on.
local function settle(ns)
	for _ = 1, 8 do
		Mock.advance(1)
		Mock.runTimers(0)
		ns.addon:Tick()
	end
end

-- ------------------------------------------------ a right-click in a fight
-- The fight's round moves the prompt on after each press; a right-click asked
-- who the panel named at the pull, so it skipped, or put on the never-offer
-- list with their favour gone, the person who had just been buffed.
with("third-press: in a fight a right-click is about the person the panel names now", function(ns, scenario)
	pull(ns)
	local first = aimed(ns)
	Mock.advance(2)
	Mock.pressBinding(BINDING)
	settle(ns)
	local second = aimed(ns)
	if not (first and second and first ~= second) then fail(scenario, "SKIPPED -- the press did not move on") return end
	-- The press itself has the first of them resting: what a skip would add is
	-- seen on the second.
	rightClick(ns)
	if not ns.IsBlocked(second) then fail(scenario, "the panel names " .. second .. " and the right-click left them be: " .. said()) end
	if said():find((first:gsub(" .*", "")), 1, true) then fail(scenario, "the right-click spoke of " .. first .. ": " .. said()) end
	local shifted = true
	IsShiftKeyDown = function() return shifted end
	Mock.advance(1)
	rightClick(ns)
	shifted = false
	if ns.IsNeverOffered(first) then fail(scenario, "with Shift, the person just buffed went on the never-offer list") end
	if not ns.IsNeverOffered(second) then fail(scenario, "with Shift, " .. second .. " did not go on the never-offer list") end
	release(ns)
end)

with("third-press: with the fight's round over a right-click is about nobody", function(ns, scenario)
	pull(ns)
	for _ = 1, 3 do
		Mock.advance(2)
		Mock.pressBinding(BINDING)
	end
	if not ns.Prompt:FightRotaDone() then fail(scenario, "SKIPPED -- the round is not over") return end
	settle(ns)
	rightClick(ns)
	if said():find("skipping", 1, true) then fail(scenario, "with nobody on the panel a right-click skipped somebody: " .. said()) end
	release(ns)
end)

-- ------------------------------------------------ quick presses in a fight
-- Every press stepped the round, the ones the global cooldown turned away too:
-- four quick presses buffed one person and the key was dead for the fight.
for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
	with("third-press: quick presses in a fight spend nobody else's turn (" .. flavour .. ")", function(ns, scenario)
		Mock.gcdOnCast = 1.5
		pull(ns)
		local order = {}
		for i = 1, ns.Prompt:FightHeader():GetAttribute("manners-rota-n") do
			order[i] = ns.Prompt:FightHeader():GetAttribute("manners-rota-" .. i):match("/target ([^\n]+)")
		end
		if #order ~= 3 then fail(scenario, "SKIPPED -- a round of " .. #order) return end
		local before = #Mock.castLog
		for i = 0, 3 do
			if i > 0 then Mock.advance(0.25) end
			Mock.pressBinding(BINDING)
		end
		if #castsSince(before) ~= 1 then fail(scenario, #castsSince(before) .. " casts for four quick presses") end
		if aimed(ns) ~= order[2] then
			fail(scenario, "after four quick presses the button is on " .. tostring(aimed(ns)) .. ", not on the second, " .. tostring(order[2]))
		end
		local panel = ns.Prompt.state.current
		if not (panel and aimed(ns) and tostring(panel.targetName or panel.name):find(aimed(ns), 1, true)) then
			fail(scenario, "the panel is about " .. tostring(panel and panel.name))
		end
		-- The cooldown over, and pressed at its own pace: everybody else.
		for _ = 1, 2 do
			Mock.advance(1.5)
			Mock.pressBinding(BINDING)
		end
		if #castsSince(before) ~= 3 then fail(scenario, #castsSince(before) .. " casts once the cooldown was let run") end
		release(ns)
	end, { flavour = flavour, owed = flavour ~= "camelot" and {} or nil })
end

-- The clock is the client's own driver, and every press or release of Shift,
-- Ctrl or Alt wakes a look of it early: with the prompt on SHIFT-F each tap took
-- three beats off the rest, and the next person's turn went to the cooldown.
local function frames(seconds)
	for _ = 1, math.floor(seconds * 50 + 0.5) do
		Mock.advance(0.02)
		Mock.runTimers(0)
	end
end
local function hold(mod, down)
	Mock.modifiers[mod] = down
	Mock.frameEvent("MODIFIER_STATE_CHANGED", "L" .. mod:upper(), down and 1 or 0)
end
for _, mod in ipairs({ "shift", "ctrl", "alt" }) do
	with("third-press: a prompt key with " .. mod .. " in it spends nobody else's turn", function(ns, scenario)
		Mock.gcdOnCast = 1.5
		pull(ns)
		local second = ns.Prompt:FightHeader():GetAttribute("manners-rota-2"):match("/target ([^\n]+)")
		local before = #Mock.castLog
		local function tap()
			hold(mod, true)
			frames(0.04)
			Mock.pressBinding(BINDING)
			frames(0.04)
			hold(mod, false)
			frames(0.16)
		end
		for _ = 1, 5 do tap() end
		if #castsSince(before) ~= 1 then fail(scenario, #castsSince(before) .. " casts for five taps in a second") end
		if aimed(ns) ~= second then
			fail(scenario, "after five taps in a second the button is on " .. tostring(aimed(ns)) .. ", not on " .. tostring(second))
		end
		-- And the rest is over with the cooldown: the next tap is the next person's.
		frames(0.34)
		tap()
		if #castsSince(before) ~= 2 then fail(scenario, #castsSince(before) .. " casts, the cooldown over and the key tapped again") end
		release(ns)
	end)
end

-- The key box takes the mouse wheel, which turns twenty notches a second: the
-- count that frees a key whose clock stands still ran out while the clock ran.
with("third-press: the prompt on the mouse wheel spends nobody else's turn", function(ns, scenario)
	Mock.gcdOnCast = 1.5
	pull(ns)
	local second = ns.Prompt:FightHeader():GetAttribute("manners-rota-2"):match("/target ([^\n]+)")
	local before = #Mock.castLog
	for i = 0, 20 do
		if i > 0 then Mock.advance(0.05) end
		Mock.pressBinding(BINDING)
	end
	if #castsSince(before) ~= 1 then fail(scenario, #castsSince(before) .. " casts for a second of the wheel") end
	if aimed(ns) ~= second then
		fail(scenario, "after a second of the wheel the button is on " .. tostring(aimed(ns)) .. ", not on " .. tostring(second))
	end
	release(ns)
end)

-- Held back is not for ever: a driver that never looks again gives the key back.
with("third-press: a round whose clock never runs still gives the key back", function(ns, scenario)
	pull(ns)
	local driver = Mock.stateDriverFrame
	local catchUp = Mock.stateDriverCatchUp
	Mock.stateDriverFrame, Mock.stateDriverCatchUp = function() end, function() end
	local before = #Mock.castLog
	for _ = 1, 12 do
		Mock.advance(2)
		Mock.pressBinding(BINDING)
	end
	Mock.stateDriverFrame, Mock.stateDriverCatchUp = driver, catchUp
	if #castsSince(before) < 2 then fail(scenario, "the key is dead: " .. #castsSince(before) .. " cast for twelve presses") end
	release(ns)
end)

-- A press the step before it held back ran nothing, so nothing is filed.
with("third-press: a press held back in a fight files nothing", function(ns, scenario)
	pull(ns)
	Mock.advance(2)
	Mock.pressBinding(BINDING)
	local pending = ns.pendingClick
	if not pending then fail(scenario, "SKIPPED -- the first press filed nothing") return end
	Mock.advance(0.4)
	Mock.pressBinding(BINDING)
	if ns.pendingClick ~= pending then
		fail(scenario, "a press that ran nothing was filed on " .. tostring(ns.pendingClick and ns.pendingClick.name))
	end
	release(ns)
end)

-- With no state driver there is no clock, so nothing is held back: a press the
-- moment after the first is one of its own and is filed on whom it cast at.
with("third-press: a quick second press in a fight is filed on the person it cast at", function(ns, scenario)
	pull(ns)
	Mock.advance(2)
	Mock.pressBinding(BINDING)
	local second = aimed(ns)
	Mock.advance(0.2)
	Mock.pressBinding(BINDING)
	local filed = ns.pendingClick and ns.pendingClick.name
	if filed ~= second then fail(scenario, "the press cast at " .. tostring(second) .. " and was filed on " .. tostring(filed)) end
	release(ns)
end, { before = function() RegisterStateDriver = nil end })

-- ------------------------------------------------ a raid
-- The round stopped at twelve, taken by the alphabet.
do
	local people = {}
	for i = 2, 25 do people["raid" .. i] = { "Raider" .. string.char(64 + i), "Stone" } end
	people.raid25 = { "Zorn", "Wall" }
	people.raid24 = { "Yara", "Wall" }
	with("third-press: in a raid the fight's round holds everybody, the tanks first", function(ns, scenario)
		pull(ns)
		local rota = ns.Prompt.state.rota
		if not rota then fail(scenario, "SKIPPED -- no round") return end
		if #rota.entries ~= 24 then fail(scenario, "the round holds " .. #rota.entries .. " of the 24") end
		if rota.entries[2].name ~= "Zorn Wall" then fail(scenario, "second in the round is " .. tostring(rota.entries[2].name) .. ", not the tank") end
		-- The other tank is measured out of reach: his one press would be spent.
		local last = rota.entries[#rota.entries]
		if last.name ~= "Yara Wall" then fail(scenario, "the tank out of reach is not left for last: " .. tostring(last.name)) end
		release(ns)
	end, { people = people, owed = {}, before = function()
		Mock.raid = { size = 25, player = 1 }
		Mock.roles = { raid25 = "TANK", raid24 = "TANK" }
		Mock.rangeByUnit = { raid24 = false }
	end, setup = function(ns) ns.db.profile.filters.requireInRange = false end })
end

-- ------------------------------------------------ the round over
with("third-press: with the round over the prompt steps back and lets clicks through", function(ns, scenario)
	local button = ns.Prompt:GetButton()
	local art = ns.Prompt:Regions().art
	pull(ns)
	-- The cursor resting on it all the while: no leave comes when the mouse goes.
	button:GetScript("OnEnter")(button)
	for i = 1, 3 do
		if button._mouse == false then fail(scenario, "the prompt let the mouse go before press " .. i) end
		Mock.advance(2)
		Mock.pressBinding(BINDING)
	end
	if not ns.Prompt:FightRotaDone() then fail(scenario, "SKIPPED -- the round is not over") return end
	-- The second click of a double-click is the prompt's, not the world's behind it.
	Mock.advance(0.3)
	Mock.runTimers(0)
	if button._mouse == false then fail(scenario, "a second click right after the last press falls through the prompt") end
	if ns.Prompt.state.hovering then fail(scenario, "the prompt is done and still holds for the cursor") end
	button:GetScript("OnLeave")(button)
	button:GetScript("OnEnter")(button)
	-- The last press's verdict is read at full strength first.
	ns.Prompt:ShowOutcome("cast", "Cara Cole", "x")
	if art:GetAlpha() < 0.9 then fail(scenario, "the last verdict is drawn at " .. tostring(art:GetAlpha())) end
	settle(ns)
	if button._mouse ~= false then fail(scenario, "with nothing left to press the prompt still takes the mouse") end
	if ns.Prompt.state.hovering then fail(scenario, "the prompt let the mouse go and holds for a cursor that came back to it") end
	if art:GetAlpha() > 0.5 then fail(scenario, "with nothing left on it the prompt stays at full strength, " .. tostring(art:GetAlpha())) end
	release(ns)
	ns.addon:Tick()
	if button._mouse == false then fail(scenario, "after the fight the prompt takes no mouse") end
	if art:GetAlpha() < 0.9 then fail(scenario, "after the fight the prompt is still drawn at " .. tostring(art:GetAlpha())) end
end)

with("third-press: with no clock a spent prompt lets the mouse go at once", function(ns, scenario)
	pull(ns)
	for _ = 1, 3 do
		Mock.advance(2)
		Mock.pressBinding(BINDING)
	end
	if not ns.Prompt:FightRotaDone() then fail(scenario, "SKIPPED -- the round is not over") return end
	if ns.Prompt:GetButton()._mouse ~= false then fail(scenario, "with nothing left to press the prompt still takes the mouse") end
	release(ns)
end, { before = function() RegisterStateDriver = nil end })

-- ------------------------------------------------ hidden after a /reload
-- A header made inside a fight has read [combat] already, and the snippet that
-- hides the prompt runs only on a change.
with("third-press: hidden for the fight though the driver already read it", function(ns, scenario)
	local button = ns.Prompt:GetButton()
	ns.Prompt:FightHeader():SetAttribute("state-mannersfight", "fight")
	if not button:IsShown() then fail(scenario, "SKIPPED -- the prompt is not up before the pull") return end
	pull(ns)
	if button:IsShown() then fail(scenario, "the prompt stays up for the fight") end
	if button:GetAttribute("macrotext1") then fail(scenario, "the prompt still holds " .. flat(button:GetAttribute("macrotext1"))) end
	release(ns)
end, { setup = function(_, p) p.hideInFight = true end })

-- ------------------------------------------------ the bar macro
local BAR_LINE = "/click MannersBar"
local function bodyNow()
	local macro = Mock.macroList[GetMacroIndexByName("Manners")]
	return macro and macro.body or nil
end
local function onBar(ns)
	ns.CreateClickMacro()
	return Mock.dropOnBar(2)
end
local function spellIds(ns)
	return function()
		local entry = ns.Prompt.bar.current or ns.Prompt.state.current
		local info = entry and entry.buff and ns.BuffInfo(entry.buff)
		return info and info.topRank or 0
	end
end

-- The game refuses a /cast inside the cooldown and says the line under it all
-- the same, so a bar button pressed a few times thanked the next person for a
-- buff they had not had.
with("third-press: the bar macro says its line once for each buff it gives", function(ns, scenario)
	if not onBar(ns) then fail(scenario, "SKIPPED -- no macro on the bar") return end
	if not (bodyNow() or ""):find("\n/say ", 1, true) then fail(scenario, "SKIPPED -- the bar macro says no line: " .. flat(bodyNow())) return end
	Mock.gcdOnCast = 1.5
	Mock.castEvents = "sync"
	Mock.spellIdFor = spellIds(ns)
	local before = #Mock.castLog
	for i = 0, 6 do
		if i > 0 then Mock.advance(0.25) end
		Mock.runTimers(0)
		Mock.pressBar(2, { via = "mouse" })
		Mock.runTimers(0)
		ns.addon:Tick()
		Mock.runTimers(0)
	end
	local casts, lines = #castsSince(before), #Mock.saidLog
	if casts ~= 2 then fail(scenario, "SKIPPED -- " .. casts .. " casts in a second and a half, not two") end
	if lines ~= casts then
		fail(scenario, ("%d lines said for %d buffs"):format(lines, casts))
	end
end, { setup = function(ns) ns.db.profile.speech.enabled = true end })

-- A Soulstone somebody asked for is a /target and a /use item: lines of
-- Manners' own that no shape of the bar macro's fits, so the next look at the
-- macro took them for the player's and left them there for good.
with("third-press: a Soulstone on the bar macro stays Manners' own", function(ns, scenario)
	if not onBar(ns) then fail(scenario, "SKIPPED -- no macro on the bar") return end
	local top = ns.Prompt.state.current
	local stone = {}
	for field, value in pairs(top) do stone[field] = value end
	stone.reason = "asked"
	stone.courtesy = { key = "courtesy:soulstone", stage = "item", item = 16896 }
	ns.Prompt:InvalidateMacro()
	ns.Prompt:ApplyTarget(stone)
	Mock.runTimers(0)
	Mock.printed = {}
	ns.addon:UPDATE_MACROS()
	Mock.runTimers(0)
	if ns.BarMacroState() ~= "ours" then
		fail(scenario, "the macro is " .. ns.BarMacroState() .. " with " .. flat(bodyNow()) .. ": " .. said())
	end
	ns.Prompt:InvalidateMacro()
	ns.Prompt:ApplyTarget(nil)
	Mock.runTimers(0)
	if (bodyNow() or ""):find("/use item", 1, true) then fail(scenario, "the request over, the macro still holds " .. flat(bodyNow())) end
end)

-- The player's own "#" lines on top of the macro are left off a body with no
-- room for them; read back, that body took them off every later one.
with("third-press: a tooltip line on the bar macro outlives one long spoken line", function(ns, scenario)
	local TOP = "#showtooltip Arcane Intellect"
	if not onBar(ns) then fail(scenario, "SKIPPED -- no macro on the bar") return end
	EditMacro(GetMacroIndexByName("Manners"), nil, nil, TOP .. "\n" .. bodyNow())
	Mock.runTimers(0)
	local long = true
	ns.PickPhrase = function() return long and ("/say " .. ("x"):rep(150)) or "/say Thanks." end
	local function again()
		ns.Prompt:InvalidateMacro()
		Mock.advance(2)
		ns.addon:Tick()
		Mock.runTimers(0)
	end
	again()
	if (bodyNow() or ""):find(TOP, 1, true) or not (bodyNow() or ""):find("xxx", 1, true) then
		fail(scenario, "SKIPPED -- the long line left the tooltip its room: " .. flat(bodyNow()))
		return
	end
	ns.addon:UPDATE_MACROS()
	Mock.runTimers(0)
	long = false
	again()
	if (bodyNow() or ""):sub(1, #TOP) ~= TOP then fail(scenario, "with room again the macro holds " .. flat(bodyNow())) end
	-- Taken off by hand, it is off.
	EditMacro(GetMacroIndexByName("Manners"), nil, nil, (bodyNow():gsub("^[^\n]*\n", "")))
	ns.addon:UPDATE_MACROS()
	Mock.runTimers(0)
	again()
	if (bodyNow() or ""):find("#showtooltip", 1, true) then fail(scenario, "taken off by hand, the tooltip line came back") end
end, { setup = function(ns) ns.db.profile.speech.enabled = true end })

-- ------------------------------------------------ whose cast failed
with("third-press: after a press only its own spell is said to have failed", function(ns, scenario)
	local entry = ns.Prompt.state.current
	local spell = entry and ns.BuffInfo(entry.buff).topRank
	Mock.advance(2)
	Mock.pressBinding(BINDING)
	if not (spell and ns.pendingClick) then fail(scenario, "SKIPPED -- no press was filed") return end
	Mock.advance(0.5)
	Mock.printed = {}
	-- The mock's every spell has the one name; this one has its own, and no
	-- spell has none.
	local spells = C_Spell
	C_Spell = setmetatable({ GetSpellName = function(id)
		if id == nil then return nil end
		return id == 133 and "Fireball" or spells.GetSpellName(id)
	end }, { __index = spells })
	GetSpellInfo = nil
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-other", 133)
	if said():find("could not cast", 1, true) then fail(scenario, "somebody's Fireball is a failure of ours: " .. said()) end
	Mock.printed = {}
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-ours", spell)
	if not said():find("could not cast", 1, true) then fail(scenario, "the press's own spell failed and nothing was said") end
	Mock.printed = {}
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-hidden", Mock.SECRET)
	if not said():find("could not cast", 1, true) then fail(scenario, "a withheld spell failed and nothing was said") end
end)

with("third-press: a press of an empty prompt has no spell to fail", function(ns, scenario)
	if ns.Prompt.state.current then fail(scenario, "SKIPPED -- somebody is on the prompt") return end
	Mock.advance(2)
	Mock.pressBinding(BINDING)
	Mock.advance(0.2)
	Mock.printed = {}
	ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-other", Mock.SECRET)
	if said():find("could not cast", 1, true) then fail(scenario, "with nothing pressed for: " .. said()) end
end, { people = {}, owed = {} })

-- ------------------------------------------------ your whole name
-- /target takes the nearest name that starts so, and on Forever first names
-- repeat: a card cast on yourself by first name lands on whoever shares it.
with("third-press: yourself is targeted by your whole name", function(ns, scenario)
	local first, second = UnitName("player")
	local want = "/target " .. first .. " " .. second
	if ns.Prompt.SelfTargetLine() ~= want then
		fail(scenario, "a card on yourself runs " .. tostring(ns.Prompt.SelfTargetLine()) .. ", not " .. want)
	end
end)
