-- The third bug pass of 21 December 2026, the prompt itself: what it shows as a
-- fight starts and through it, what its two lines and its tooltip say, how long
-- they stay, and the list under it.
--
-- Every name starts with "third-prompt:" so a mutation in
-- tests/mutations/third-prompt.py can name exactly one.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

local BINDING = "CLICK MannersPrompt:LeftButton"
local PEOPLE = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bob", "Bright" }, nameplate3 = { "Cara", "Cole" } }
local ONE = { nameplate1 = { "Anna", "Aim" } }
local ANNA = "Anna Aim"

-- People on nameplates, all owed (`opts.owed` names others), the prompt up on one
-- of them; Forever unless `opts.flavour` says otherwise. `opts.setup(ns, p)` runs
-- once the prompt is up and before the first scan, `opts.before()` before the load.
-- Every global a scenario replaces is named in `opts.globals` and put back.
local function with(scenario, body, opts)
	opts = opts or {}
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	if opts.class then Mock.class = opts.class end
	local people = opts.people or PEOPLE
	local restore = strangers(people)
	local saved = {}
	for _, name in ipairs(opts.globals or {}) do saved[name] = { rawget(_G, name) } end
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
			local owed = opts.owed
			if not owed then
				owed = {}
				for _, who in pairs(people) do owed[#owed + 1] = who[1] .. " " .. who[2] end
				table.sort(owed)
			end
			for _, name in ipairs(owed) do owe(ns, name) end
			ns.addon:Tick()
			Mock.runTimers(0)
			body(ns, scenario, p)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	Mock.inCombat = false
	Mock.optionsOpen = false
	restore()
	for name, value in pairs(saved) do rawset(_G, name, value[1]) end
	Mock.geometry = nil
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
local function line(fs) return (tostring(fs:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function lines(ns)
	local R = ns.Prompt:Regions()
	return line(R.name) .. " / " .. line(R.sub)
end
local function shown(ns) return ns.Prompt:GetButton():IsShown() and true or false end

-- The only person on the prompt buffed: retired for the retry cooldown, so the
-- queue behind the verdict is empty.
local function emptied(ns)
	ns.BlockPerson(ANNA)
	wipe(ns.owed)
end

-- The tooltip of the prompt, line by line, a double line's halves apart by a tab.
local function hover(ns)
	local button = ns.Prompt:GetButton()
	Mock.tooltip = {}
	button.scripts.OnEnter(button)
	local out = table.concat(Mock.tooltip, " / ")
	button.scripts.OnLeave(button)
	return out
end

-- ------------------------------------------------------------ as a fight starts
-- The pull's own repaint is the last that can take the panel down. With the last
-- buff's verdict still on, over a queue it had emptied, the panel was shown again
-- instead, and stood there with "nothing to buff" until the fight ended.
with("third-prompt: a fight that starts under the last buff's verdict takes the prompt down", function(ns, scenario)
	emptied(ns)
	ns.Prompt:ShowOutcome("cast", ANNA, "favour returned")
	if not shown(ns) then fail(scenario, "SKIPPED -- the verdict is not on the panel") return end
	Mock.advance(0.1)
	pull(ns)
	Mock.advance(5)
	ns.addon:Tick()
	if shown(ns) then fail(scenario, "five seconds into the fight the panel stands there saying " .. lines(ns)) end
	release(ns)
end, { people = ONE })

-- A preview held up by the options window took no notice of the pull either: the
-- fight kept the mock-up, with nothing on the button, over three people waiting.
with("third-prompt: a preview gives way to the people waiting as a fight starts", function(ns, scenario)
	Mock.optionsOpen = true
	ns.Prompt:ToggleTest(true)
	ns.addon:Tick()
	if not ns.Prompt:InTest() or aimed(ns) then fail(scenario, "SKIPPED -- the options window holds no preview up") return end
	Mock.printed = {}
	pull(ns)
	Mock.advance(5)
	ns.addon:Tick()
	if ns.Prompt:InTest() then fail(scenario, "the preview goes on in the fight: " .. lines(ns)) end
	if not aimed(ns) then fail(scenario, "nobody is on the button for the fight, with three people owed") end
	if (ns.Prompt:FightHeader():GetAttribute("manners-rota-n") or 0) ~= 3 then
		fail(scenario, "the fight's round is of " .. tostring(ns.Prompt:FightHeader():GetAttribute("manners-rota-n")) .. ", not three")
	end
	if #Mock.printed > 0 then fail(scenario, "the pull said: " .. table.concat(Mock.printed, " / ")) end
	release(ns)
end)

with("third-prompt: a preview with nobody waiting is not left up for a fight", function(ns, scenario)
	ns.Prompt:ToggleTest(true)
	if not (ns.Prompt:InTest() and shown(ns)) then fail(scenario, "SKIPPED -- no preview is up") return end
	pull(ns)
	Mock.advance(30)
	ns.addon:Tick()
	if shown(ns) then fail(scenario, "the fight keeps the panel up, saying " .. lines(ns)) end
	release(ns)
end, { people = {} })

-- ------------------------------------------------------------ the fight's own lines
-- What a press does, in a line short enough to be read whole.
with("third-prompt: in a fight with one person left the prompt says one press is left", function(ns, scenario)
	pull(ns)
	ns.addon:Tick()
	if not lines(ns):find("in a fight -- one press left", 1, true) then fail(scenario, "the panel says " .. lines(ns)) end
	release(ns)
end, { people = ONE })

with("third-prompt: with no round to go, the prompt says every press casts it", function(ns, scenario)
	pull(ns)
	ns.addon:Tick()
	if not lines(ns):find("in a fight -- every press casts it", 1, true) then fail(scenario, "the panel says " .. lines(ns)) end
	release(ns)
end, { setup = function(_, p) p.fightRota = false end })

for _, case in ipairs({
	{ "switched off", "switched off: it goes after this fight", function(ns) ns.db.profile.enabled = false end },
	{ "unlocked", "drag it after this fight", function(ns) ns.db.profile.prompt.locked = false end },
	{ "with nothing to cast", "it goes after this fight", function(ns) ns.CanCastAnything = function() return false end end },
}) do
	with("third-prompt: " .. case[1] .. " in a fight, the prompt says in one breath that a press still casts", function(ns, scenario)
		pull(ns)
		case[3](ns)
		ns.Prompt:Refresh()
		if lines(ns) ~= "a press still casts / " .. case[2] then fail(scenario, "the panel says " .. lines(ns)) end
		release(ns)
	end)
end

-- ------------------------------------------------------------ what locks it again
-- The move has no Done button, and in the game's Edit Mode no bar of ours at all.
do
	local scenario = "third-prompt: an unlocked prompt names what locks it, in Edit Mode too"
	local calls = {}
	with(scenario, function(ns)
		ns.WatchEditMode()
		ns.addon:HandleSlash("unlock")
		ns.addon:Tick()
		if not lines(ns):find("Save and close locks it", 1, true) then fail(scenario, "unlocked, the panel says " .. lines(ns)) end
		if not hover(ns):find("Save and close locks it", 1, true) then fail(scenario, "unlocked, the tooltip says " .. hover(ns)) end
		ns.addon:HandleSlash("lock")
		if not calls["EditMode.Enter"] then fail(scenario, "SKIPPED -- Edit Mode is not watched") return end
		calls["EditMode.Enter"]()
		ns.addon:Tick()
		if not lines(ns):find("It locks when Edit Mode closes", 1, true) then fail(scenario, "in Edit Mode the panel says " .. lines(ns)) end
		if not hover(ns):find("It locks when Edit Mode closes", 1, true) then fail(scenario, "in Edit Mode the tooltip says " .. hover(ns)) end
		calls["EditMode.Exit"]()
	end, { globals = { "EventRegistry", "C_EditMode" }, before = function()
		_G.C_EditMode = {}
		_G.EventRegistry = { RegisterCallback = function(_, event, fn) calls[event] = fn end }
	end })
end

-- ------------------------------------------------------------ the tooltip
-- What a click does, on the short tooltip too: the prompt reads like a notice.
for _, case in ipairs({
	{ "a buff", "Click to cast.", function() end },
	{ "a trade they asked for", "Click to open the trade.", function(entry)
		entry.courtesy = { stage = "trade", key = "courtesy:water" }
	end },
}) do
	for _, mode in ipairs({ "short", "full" }) do
		with("third-prompt: the " .. mode .. " tooltip says what a click does, over " .. case[1], function(ns, scenario, p)
			local top, entry = ns.Prompt.state.current, {}
			if not top then fail(scenario, "SKIPPED -- the prompt is on nobody") return end
			for k, v in pairs(top) do entry[k] = v end
			case[3](entry)
			ns.Prompt.state.current = entry
			p.tooltip = mode
			local said = hover(ns)
			if not said:find(case[2], 1, true) then fail(scenario, "the tooltip says " .. said) end
			if case[2] ~= "Click to cast." and said:find("Click to cast", 1, true) then
				fail(scenario, "over " .. case[1] .. " it says a click casts: " .. said)
			end
			if (mode == "short") ~= (said:find("Hold Shift for more", 1, true) ~= nil) then
				fail(scenario, "the " .. mode .. " tooltip's hint: " .. said)
			end
		end)
	end
end

-- Somebody to ask for a buff: "Casts nothing", and two lines down "Click to cast".
for _, mode in ipairs({ "short", "full" }) do
	with("third-prompt: the " .. mode .. " tooltip of somebody to ask says a click asks", function(ns, scenario, p)
		p.tooltip = mode
		if not (ns.Prompt.state.current and ns.Prompt.state.current.ask) then
			fail(scenario, "SKIPPED -- nobody is asked for a buff: " .. lines(ns))
			return
		end
		local said = hover(ns)
		if not said:find("Click to ask them.", 1, true) then fail(scenario, "the tooltip says " .. said) end
		if said:find("Click to cast", 1, true) then fail(scenario, "a click asks, and the tooltip says it casts: " .. said) end
	end, { people = ONE, owed = {}, class = "WARRIOR",
		globals = { "IsResting", "UnitAffectingCombat", "UnitInRange", "UnitIsVisible" },
		before = function()
			Mock.unitClass = "PRIEST"
			Mock.playerHeld = {}
			_G.IsResting = function() return false end
			_G.UnitAffectingCombat = function() return false end
			_G.UnitInRange = function() return true, true end
			_G.UnitIsVisible = function() return true end
		end,
		setup = function(ns)
			ns.db.profile.sources.ask = true
			ns.Ask.ARRIVE_SECONDS = 0
		end })
end

-- ------------------------------------------------------------ what a press came to
-- The one second the addon is for: the client named who got it, and the small line
-- said "the game confirmed it", which answers a question no player asked.
for _, case in ipairs({ { "a favour", nil, "favour returned" }, { "a passer-by", {}, "Arcane Intellect" } }) do
	with("third-prompt: a buff the game confirms says what it was, for " .. case[1], function(ns, scenario)
		local top = ns.Prompt.state.current
		if not top then fail(scenario, "SKIPPED -- the prompt is on nobody") return end
		local id = top.buff.ranks[1]
		H.pressButton(ns)
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", ANNA, "cast-1", id)
		if not lines(ns):find("buffed " .. ANNA, 1, true) and not lines(ns):find("buffed Anna", 1, true) then
			fail(scenario, "SKIPPED -- the press did not land: " .. lines(ns))
		elseif not lines(ns):find(" / " .. case[3], 1, true) then
			fail(scenario, "under the verdict stands " .. lines(ns))
		end
	end, { people = ONE, owed = case[2] })
end

-- ------------------------------------------------------------ what went wrong
-- A refusal says why in a sentence, and with nobody else waiting it was gone in
-- six tenths of a second, half of them fading.
local function after(ns, seconds)
	local done = 0
	while done < seconds - 0.001 do
		local step = math.min(0.4, seconds - done)
		Mock.advance(step)
		Mock.runTimers(0)
		ns.addon:Tick()
		done = done + step
	end
end

for _, effects in ipairs({ "full", "calm" }) do
	with("third-prompt: a refusal with nobody left is up long enough to be read (" .. effects .. ")", function(ns, scenario)
		emptied(ns)
		local fade, wait = ns.Prompt:Regions().outro.fade, nil
		fade.SetStartDelay = function(_, seconds) wait = seconds end
		ns.Prompt:ShowOutcome("failed", ANNA, "A more powerful spell is already active")
		after(ns, 1.5)
		if not (shown(ns) and lines(ns):find("already active", 1, true)) then
			fail(scenario, "a second and a half on, the refusal cannot be read: " .. (shown(ns) and lines(ns) or "no prompt"))
		end
		if aimed(ns) then fail(scenario, "the prompt held to be read is armed at " .. aimed(ns)) end
		if effects == "full" and math.abs((wait or 0) - 1.7) > 0.01 then
			fail(scenario, "it fades after " .. tostring(wait) .. " s, not over its last three tenths")
		end
		-- Its own clock takes it down, not the next scan.
		Mock.runTimers(0.6)
		if shown(ns) then fail(scenario, "2.1 seconds on, the prompt is still up: " .. lines(ns)) end
	end, { people = ONE, setup = function(_, p) p.effects = effects end })
end

with("third-prompt: a refusal gives way to the next person as soon as ever", function(ns, scenario)
	ns.BlockPerson(ANNA)
	ns.owed[ANNA] = nil
	ns.Prompt:ShowOutcome("failed", ANNA, "Out of range.")
	Mock.runTimers(0.7)
	if not lines(ns):find("Bob Bright", 1, true) then fail(scenario, "seven tenths of a second on, the prompt says " .. lines(ns)) end
end, { people = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bob", "Bright" } } })

do
	local people = { nameplate1 = { "Anna", "Aim" } }
	with("third-prompt: somebody turning up ends a refusal held to be read", function(ns, scenario)
		emptied(ns)
		ns.Prompt:ShowOutcome("failed", ANNA, "Out of range.")
		after(ns, 1)
		if not lines(ns):find("could not buff", 1, true) then fail(scenario, "SKIPPED -- the refusal is not up: " .. lines(ns)) return end
		people.nameplate2 = { "Bob", "Bright" }
		ns.nameplateUnits["nameplate2"] = true
		owe(ns, "Bob Bright")
		Mock.advance(0.4)
		ns.addon:Tick()
		if aimed(ns) ~= "Bob Bright" then fail(scenario, "SKIPPED -- the button is on " .. tostring(aimed(ns))) return end
		if not lines(ns):find("Bob Bright", 1, true) then fail(scenario, "the button is on Bob Bright and the prompt says " .. lines(ns)) end
	end, { people = people })
end

with("third-prompt: a buff that landed is off the screen as soon as ever", function(ns, scenario)
	emptied(ns)
	ns.Prompt:ShowOutcome("cast", ANNA, "favour returned")
	Mock.runTimers(0.7)
	if shown(ns) then fail(scenario, "seven tenths of a second on, the prompt says " .. lines(ns)) end
end, { people = ONE })
