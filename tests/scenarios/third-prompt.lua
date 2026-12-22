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
-- `opts.tree`: with every frame recorded, for where things are drawn.
dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree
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
	if opts.tree then FT.install() end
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
	if opts.tree then FT.uninstall() end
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

-- ------------------------------------------------------------ the list
-- Everybody owed but Anna, who is on the prompt; `people` is the scenario's own, to
-- be taken off or added to as it goes.
local function listed(ns)
	local out = {}
	for i, fs in ipairs(ns.Prompt.regions.queueRows) do out[i] = line(fs) end
	return out
end
local function four()
	return { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" },
		nameplate4 = { "Dain", "Wood" } }
end
local function listOn(ns, p)
	p.showQueue, p.queueRows, p.clickRows = true, 3, true
end

-- The line under the cursor stays, blank, when its person leaves; it took one of the
-- two lines left, and the last name fell off the list.
do
	local people = four()
	with("third-prompt: the list keeps everybody waiting while the cursor holds a line whose person left", function(ns, scenario)
		local rows, first = listed(ns), ns.Prompt:Regions().rowButtons[1]
		local gone, unit = rows[1]:match("^(%S+ %S+)"), nil
		for token, who in pairs(people) do if who[1] .. " " .. who[2] == gone then unit = token end end
		if not (unit and rows[2] ~= "" and rows[3] ~= "") then fail(scenario, "SKIPPED -- the list is " .. table.concat(rows, " | ")) return end
		first.scripts.OnEnter(first)
		people[unit] = nil
		ns.nameplateUnits[unit] = nil
		ns.owed[gone] = nil
		wipe(ns.passersBy)
		ns.Prompt:Refresh()
		local now = listed(ns)
		if now[1] ~= "" then fail(scenario, "SKIPPED -- the line under the cursor is not blank: " .. table.concat(now, " | ")) return end
		if now[2] == "" or now[3] == "" then fail(scenario, "two are waiting and the list is " .. table.concat(now, " | ")) end
		first.scripts.OnLeave(first)
	end, { people = people, setup = listOn })
end

-- ------------------------------------------------------------ one press for them all
-- A shout, and on Mists and retail every buff on a group member, lands on the whole
-- group: the prompt named one of them, listed the rest as waiting and counted three
-- presses more that never came.
local PARTY = { party1 = { "Brannoc", "" }, party2 = { "Corwin", "" }, party3 = { "Gwen", "" }, party4 = { "Lysa", "" } }
local KNOWN = { WARRIOR = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }, MAGE = { 1459, 1460, 1461, 10156, 10157, 79058 } }

-- `opts.class` and `opts.flavour`; `opts.more` other people on nameplates.
local function party(scenario, body, opts)
	local people = {}
	for unit, who in pairs(PARTY) do people[unit] = who end
	for unit, who in pairs(opts.more or {}) do people[unit] = who end
	local known = {}
	for _, id in ipairs(KNOWN[opts.class]) do known[id] = true end
	with(scenario, body, { people = people, owed = opts.owed or {}, class = opts.class, flavour = opts.flavour,
		globals = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "UnitClass", "UnitAffectingCombat", "IsInRaid", "MenuUtil" },
		before = function()
			Mock.groupSize = 5
			Mock.playerHeld = {}
			_G.IsSpellKnown = function(id) return known[id] == true end
			_G.IsPlayerSpell = _G.IsSpellKnown
			_G.UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party") ~= nil end
			_G.UnitClass = function(unit)
				if unit == "player" then return opts.class, opts.class end
				return "PRIEST", "PRIEST"
			end
			_G.UnitAffectingCombat = function() return false end
			if opts.before then opts.before() end
		end,
		setup = function(ns, p)
			listOn(ns, p)
			p.showCount = true
			ns.db.profile.sources.self = false
			ns.db.profile.sources.group = true
			Mock.advance(4)
		end })
end
local function count(ns) return (line(ns.Prompt:Regions().count):gsub("^%+", "")) end

for _, case in ipairs({
	{ "Battle Shout", { class = "WARRIOR", flavour = "vanilla" }, "Your party / Battle Shout -- 4 missing" },
	{ "a buff on Mists", { class = "MAGE", flavour = "mists" }, "Your party / Arcane Intellect -- 4 missing" },
	{ "Battle Shout in a raid", { class = "WARRIOR", flavour = "vanilla" }, "Your group / Battle Shout -- 4 missing", true },
	{ "a buff in a raid on Mists", { class = "MAGE", flavour = "mists" }, "Your raid / Arcane Intellect -- 4 missing", true },
}) do
	party("third-prompt: one press for the whole group is one offer, for " .. case[1], function(ns, scenario)
		-- The same four people, in a raid: the walk of a raid's own tokens is not the matter here.
		if case[4] then
			local queue = ns.BuildQueue()
			ns.BuildQueue = function() return queue end
			_G.IsInRaid = function() return true end
			ns.Prompt:Refresh()
		end
		if lines(ns) ~= case[3] then fail(scenario, "the prompt says " .. lines(ns)) end
		if count(ns) ~= "" then fail(scenario, count(ns) .. " more are counted behind one press for them all") end
		if listed(ns)[1] ~= "" then fail(scenario, "the list under it holds " .. table.concat(listed(ns), " | ")) end
		-- The press still settles everybody it lands on.
		if #(ns.Prompt.state.pickedFrom or {}) ~= 4 then fail(scenario, "the press is judged against " .. #(ns.Prompt.state.pickedFrom or {})) end
		local tip = hover(ns)
		if not tip:find("4 in your ", 1, true) then fail(scenario, "the tooltip says " .. tip) end
	end, case[2])
end

party("third-prompt: who buffed you keeps their name over a shout for everybody", function(ns, scenario)
	if not lines(ns):find("Gwen / ", 1, true) then fail(scenario, "Gwen buffed you, and the prompt says " .. lines(ns)) end
	if count(ns) ~= "" then fail(scenario, count(ns) .. " more are counted, whom the same shout reaches") end
end, { class = "WARRIOR", flavour = "vanilla", owed = { "Gwen" } })

party("third-prompt: somebody the press does not reach is still counted and listed", function(ns, scenario)
	ns.db.profile.sources.strangers = true
	ns.Prompt:Refresh()
	if not lines(ns):find("Your party", 1, true) then fail(scenario, "SKIPPED -- the prompt says " .. lines(ns)) return end
	if count(ns) ~= "1" or not listed(ns)[1]:find("Zed", 1, true) then
		fail(scenario, "a passer-by waits as well, and the prompt counts " .. count(ns) .. ": " .. table.concat(listed(ns), " | "))
	end
end, { class = "MAGE", flavour = "mists", more = { nameplate1 = { "Zed", "Wood" } } })

party("third-prompt: a right-click on the whole party's shout skips it for all of them", function(ns, scenario)
	Mock.printed = {}
	ns.db.profile.verbose = true
	H.pressButton(ns, "RightButton")
	ns.addon:Tick()
	if shown(ns) then fail(scenario, "skipped, and the prompt is back with " .. lines(ns)) end
	if not table.concat(Mock.printed, "\n"):find("your party", 1, true) then
		fail(scenario, "chat says " .. table.concat(Mock.printed, " / "))
	end
end, { class = "WARRIOR", flavour = "vanilla" })

party("third-prompt: a press on your party goes out though the one it was aimed at has the buff now", function(ns, scenario)
	local first = ns.Prompt.state.current and ns.Prompt.state.current.name
	if not lines(ns):find("Your party", 1, true) then fail(scenario, "SKIPPED -- the prompt says " .. lines(ns)) return end
	ns.db.profile.verbose = true
	ns.BlockPerson(first)
	Mock.printed = {}
	local ran = H.pressButton(ns)
	if not (ran and ran:find("/cast", 1, true)) or ran:find(first, 1, true) then
		fail(scenario, "the press ran " .. tostring(ran) .. ", and chat says " .. table.concat(Mock.printed, " / "))
	end
end, { class = "MAGE", flavour = "mists" })

-- Home, the line on When to offer and the launcher count whom the prompt counts: nobody
-- the same press lands on, whatever the one on the prompt is there for.
local function tooltip()
	local said = {}
	Mock.broker.OnTooltipShow({ AddLine = function(_, text) said[#said + 1] = tostring(text) end })
	return table.concat(said, "\n")
end
for _, case in ipairs({
	{ "your party on Mists", "Your party / ", { class = "MAGE", flavour = "mists" } },
	{ "who buffed you on Mists", "Gwen / ", { class = "MAGE", flavour = "mists", owed = { "Gwen" } } },
	{ "who buffed you and a shout", "Gwen / ", { class = "WARRIOR", flavour = "vanilla", owed = { "Gwen" } } },
	{ "your own buff on Mists", "You / ", { class = "MAGE", flavour = "mists" }, true },
}) do
	party("third-prompt: Home and the launcher count nobody the same press reaches, for " .. case[1], function(ns, scenario)
		if case[4] then
			ns.db.profile.sources.self = true
			ns.addon:Tick()
		end
		if not lines(ns):find(case[2], 1, true) then fail(scenario, "SKIPPED -- the prompt says " .. lines(ns)) return end
		local others = 0
		for _, entry in ipairs(ns.Prompt.state.pickedFrom or {}) do
			if entry.name ~= ns.Prompt.state.current.name then others = others + 1 end
		end
		if others < 3 then fail(scenario, "SKIPPED -- only " .. others .. " others in the queue") return end
		if count(ns) ~= "" then fail(scenario, "the prompt counts " .. count(ns)) end
		local next = ns.OptionsPage.NextLine()
		if next ~= nil then fail(scenario, "Home says " .. tostring(next)) end
		local now = ns.OptionsPage.RightNow()
		if now:find("waiting", 1, true) then fail(scenario, "When to offer says " .. now) end
		local tip = tooltip()
		for _, who in pairs(PARTY) do
			local name = who[1]
			if name ~= "Gwen" and tip:find(name, 1, true) then fail(scenario, name .. " waits in the launcher's tooltip: " .. tip) break end
		end
	end, case[3])
end

party("third-prompt: Home and the launcher still count a passer-by the press does not reach", function(ns, scenario)
	ns.db.profile.sources.strangers = true
	ns.Prompt:Refresh()
	if not lines(ns):find("Gwen / ", 1, true) then fail(scenario, "SKIPPED -- the prompt says " .. lines(ns)) return end
	local next = ns.OptionsPage.NextLine()
	if next ~= ns.L["Next: %s"]:format("passers-by (1)") then fail(scenario, "Home says " .. tostring(next)) end
	if not ns.OptionsPage.RightNow():find("1 more is waiting", 1, true) then fail(scenario, "When to offer says " .. ns.OptionsPage.RightNow()) end
	if not tooltip():find("Zed", 1, true) then fail(scenario, "the launcher's tooltip says " .. tooltip()) end
end, { class = "MAGE", flavour = "mists", owed = { "Gwen" }, more = { nameplate1 = { "Zed", "Wood" } } })

party("third-prompt: Home says that a press for your party buffs the whole group", function(ns, scenario)
	if not lines(ns):find("Your party", 1, true) then fail(scenario, "SKIPPED -- the prompt says " .. lines(ns)) return end
	-- Quick setup answered: while it asks, the line says what the addon does.
	ns.QuickSetup.Asking = function() return false end
	local said = ns.OptionsPage.PressLine()
	if said ~= ns.L["Your next press buffs your whole group."] then fail(scenario, "the card is your party's, and Home says " .. said) end
end, { class = "MAGE", flavour = "mists" })

party("third-prompt: Skip for now in the launcher's menu says your party inside its sentence", function(ns, scenario)
	local function menu(text, fn)
		local d = { text = text, fn = fn, items = {} }
		local function add(_, t, f) local item = menu(t, f) d.items[#d.items + 1] = item return item end
		d.CreateTitle, d.CreateButton, d.CreateCheckbox, d.CreateRadio, d.CreateDivider = add, add, add, add, add
		d.SetEnabled, d.SetTooltip = function() end, function() end
		return d
	end
	local function child(root, words)
		for _, item in ipairs(root and root.items or {}) do
			if tostring(item.text):find(words, 1, true) == 1 then return item end
		end
	end
	local opened
	_G.MenuUtil = { CreateContextMenu = function(owner, generator)
		opened = menu()
		generator(owner, opened)
		return opened
	end }
	Mock.broker.OnClick({}, "RightButton")
	local skip = child(child(child(opened, "Who's next"), "Your party -- Arcane Intellect"), "Skip for now")
	if not skip then fail(scenario, "SKIPPED -- Who's next has no Skip for now on your party") return end
	Mock.printed = {}
	skip.fn()
	local said = table.concat(Mock.printed, "\n")
	if not said:find("skipping |cffffffffyour party|r for now.", 1, true) then fail(scenario, "chat says " .. said) end
end, { class = "MAGE", flavour = "mists" })

-- ------------------------------------------------------------ how the list is drawn
local function box(t)
	local x0, x1 = FT.span(t, "x")
	local y0, y1 = FT.span(t, "y")
	if not (x0 and x1 and y0 and y1) then return nil end
	return { x0 = x0, x1 = x1, y0 = math.min(y0, y1), y1 = math.max(y0, y1) }
end
local function rowSizes(ns, n)
	local out = {}
	for i = 1, n do
		local fs = ns.Prompt.regions.queueRows[i]
		out[i] = fs._font and fs._font.size or 0
	end
	return out
end

-- The sheet begins beside its marks, not under the prompt's icon with nothing on it.
for _, style in ipairs({ "glass", "framed", "slate", "demonhunter" }) do
	for _, above in ipairs({ false, true }) do
		with(("third-prompt: the list's sheet starts at its marks (%s, %s)"):format(style, above and "above" or "below"), function(ns, scenario)
			local r = ns.Prompt:Regions()
			if (ns.Prompt.state.queueAbove == true) ~= above then fail(scenario, "SKIPPED -- the list hangs on the other side") return end
			local sheet = box(r.look and r.look.sheet or r.queueBack)
			local mark = box(r.look and r.look.marks[1] or r.bars[1])
			if not (sheet and mark and listed(ns)[3] ~= "") then fail(scenario, "SKIPPED -- no list is drawn") return end
			local left = mark.x0 - sheet.x0
			if left < 0 or left > 12 then fail(scenario, ("%.1f units of nothing before the marks"):format(left)) end
			-- As far from the sheet's one edge as from the other.
			local first, last = box(r.rows[1]), box(r.rows[3])
			local over, under = sheet.y1 - first.y1, last.y0 - sheet.y0
			if math.abs(over - under) > 1 then
				fail(scenario, ("the first line is %.1f from the sheet's top, the last %.1f from its foot"):format(over, under))
			end
		end, { tree = true, people = four(), owed = { ANNA }, before = function() if above then Mock.promptCentreY = 40 end end,
			setup = function(ns, p)
				p.style = style
				listOn(ns, p)
				ns.db.profile.sources.strangers = true
			end })
	end
end

-- Each line fitted alone, one long name had the others standing over it.
with("third-prompt: the names in the list are written at one size", function(ns, scenario, p)
	local people = ns.db.profile.sources
	people.strangers = true
	ns.addon:Tick()
	local sizes = rowSizes(ns, 3)
	if listed(ns)[3] == "" then fail(scenario, "SKIPPED -- the list is " .. table.concat(listed(ns), " | ")) return end
	if not (sizes[1] == sizes[2] and sizes[2] == sizes[3]) then fail(scenario, "the names stand at " .. table.concat(sizes, ", ")) end
	if sizes[1] >= p.fontSize - 3 then fail(scenario, "SKIPPED -- none of them had to be drawn smaller") end
	-- An unchanged list sets no font.
	local set = 0
	for i = 1, 3 do
		local fs = ns.Prompt.regions.queueRows[i]
		local real = fs.SetFont
		fs.SetFont = function(...) set = set + 1 return real(...) end
	end
	ns.addon:Tick()
	if set > 0 then fail(scenario, "an unchanged list set a font " .. set .. " times") end
	-- The long one gone, the rest are their own size again, though nothing else of them changed.
	if not listed(ns)[3]:find("Zebulonia", 1, true) then fail(scenario, "SKIPPED -- she is not the last of them") return end
	ns.nameplateUnits["nameplate3"] = nil
	ns.owed["Zebuloniaseraphina Winterbottomleigh"] = nil
	ns.BlockPerson("Zebuloniaseraphina Winterbottomleigh")
	ns.addon:Tick()
	local after = rowSizes(ns, 2)
	if table.concat(listed(ns), " "):find("Zebulonia", 1, true) then fail(scenario, "SKIPPED -- she is listed still") return end
	if after[1] <= sizes[1] or after[2] ~= after[1] then fail(scenario, "with the long name gone they stay at " .. table.concat(after, ", ")) end
end, { tree = true, owed = { ANNA }, setup = listOn, people = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bo", "Ash" },
	nameplate3 = { "Zebuloniaseraphina", "Winterbottomleigh" }, nameplate4 = { "Cai", "Oak" } } })

-- The key and the number of people waiting stand beside the words, not on them: the
-- lines were fitted to their room and hung to the prompt's own edge.
for _, style in ipairs({ "framed", "minimal" }) do
	for _, counted in ipairs({ false, true }) do
		with(("third-prompt: a long second line stops before the key%s (%s)"):format(counted and " and the count" or "", style), function(ns, scenario, p)
			p.reasonOwed = "in your group  <Keepers of the Silver Dawn and of the Golden Dusk>"
			p.keycap, p.showCount = "show", counted
			ns.Prompt:ApplyStyle()
			ns.addon:Tick()
			local r = ns.Prompt:Regions()
			local keycap = r.dress and r.dress.paintedArt and r.dress.paintedArt.keycap
			if not (keycap and keycap._shown ~= false) then fail(scenario, "SKIPPED -- no keycap is up") return end
			local sub, stop = box(r.sub), box(counted and r.chip or keycap)
			if counted and r.count:GetText() ~= "+2" then fail(scenario, "two are waiting and the count reads " .. tostring(r.count:GetText())) end
			if sub.x1 > stop.x0 + 0.5 then
				fail(scenario, ("the line may be drawn to %.1f, and the %s starts at %.1f"):format(sub.x1, counted and "count" or "key", stop.x0))
			end
		end, { tree = true, before = function() Mock.bindings = { F = BINDING } end, setup = function(_, p) p.style = style end })
	end
end

-- What hangs past the prompt's edges is part of the button.
with("third-prompt: the ends of a painted bar take the click", function(ns, scenario, p)
	local got
	ns.Prompt:GetButton().SetHitRectInsets = function(_, left, right, top, bottom) got = { left, right, top, bottom } end
	for _, case in ipairs({ { "stormcaller", true }, { "ribbon", true }, { "slate", false }, { "glass" }, { "stormcaller", false, true } }) do
		got = nil
		p.style, p.classicArt = case[1], case[3] == true
		ns.Prompt:ApplyStyle()
		local r = ns.Prompt:Regions()
		local art = (r.look or r.dress or {}).paintedArt
		local g = art and art.on and art.g or { hangL = 0, hangR = 0 }
		if not got then
			fail(scenario, case[1] .. ": the button's click area is never set")
		elseif math.abs(got[1] + g.hangL) > 0.01 or math.abs(got[2] + g.hangR) > 0.01 or got[3] ~= 0 or got[4] ~= 0 then
			fail(scenario, ("%s: the art hangs %.1f and %.1f past the button, and its click area is let out %.1f and %.1f")
				:format(case[1], g.hangL, g.hangR, -got[1], -got[2]))
		elseif case[2] ~= nil and (got[2] < -1) ~= case[2] then
			fail(scenario, ("%s: the right end's insets are %.1f"):format(case[1], got[2]))
		end
	end
end)

-- Minimal has no box, and every press drew one over its brush stroke and its icon.
for _, effects in ipairs({ "full", "calm" }) do
	with("third-prompt: a verdict on Minimal leaves the icon alone and has no hard end (" .. effects .. ")", function(ns, scenario)
		local r, ends = ns.Prompt:Regions(), nil
		r.fill.SetGradient = function(_, _, from, to) ends = { from, to } end
		ns.Prompt:ShowOutcome("cast", ANNA, "favour returned")
		if box(r.fill).x0 < box(r.icon).x1 then fail(scenario, "the colour lies over the icon") end
		if not ends or ends[2].a ~= 0 or not (ends[1].a > 0) then fail(scenario, "the colour does not run out at its far end") end
	end, { tree = true, setup = function(_, p) p.style, p.effects = "minimal", effects end })
end

-- A class colour is kept exactly on a dark ground: too near it, it gets an outline.
for _, case in ipairs({ { "ribbon", "DEATHKNIGHT", "c41e3a", "OUTLINE" }, { "ribbon", "SHAMAN", "0070dd", "OUTLINE" },
	{ "glass", "DEATHKNIGHT", "c41e3a", "OUTLINE" }, { "glass", "MAGE", "3fc7eb", "" } }) do
	with(("third-prompt: a class colour too near its ground is outlined (%s, %s)"):format(case[2], case[1]), function(ns, scenario, p)
		_G.RAID_CLASS_COLORS = { [case[2]] = { colorStr = "ff" .. case[3] } }
		p.classColor = true
		ns.Prompt:ApplyStyle()
		ns.Prompt.state.current.class = case[2]
		ns.Prompt:Paint(ns.Prompt.state.current, 0)
		local fs = ns.Prompt.regions.nameText
		if not tostring(fs:GetText()):find("|cff" .. case[3], 1, true) then fail(scenario, "the name is written " .. tostring(fs:GetText())) end
		local flags = fs._font and fs._font.flags or ""
		if flags ~= case[4] then fail(scenario, ("the name's outline is %q, not %q"):format(flags, case[4])) end
		-- The verdict over it is no class's, and stands as it always did.
		ns.Prompt:ShowOutcome("cast", ANNA, "favour returned")
		if (fs._font and fs._font.flags or "") ~= "" then fail(scenario, "the verdict is outlined too") end
		-- Shadow and outline on the text off means off.
		Mock.advance(3)
		p.textShadow = false
		ns.Prompt:ApplyStyle()
		ns.Prompt.state.current.class = case[2]
		ns.Prompt:Paint(ns.Prompt.state.current, 0)
		if (fs._font and fs._font.flags or "") ~= "" then fail(scenario, "outlined with Shadow and outline on the text off") end
	end, { tree = true, people = ONE, globals = { "RAID_CLASS_COLORS" }, setup = function(_, p) p.style = case[1] end })
end

-- A long name is cut at its end, so the word that says yes or no comes before it.
do
	local scenario = "third-prompt: in every language the verdict stands before the name"
	for _, code in ipairs({ "deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "zhCN", "zhTW" }) do
		local file = io.open(dir .. "/Locales/" .. code .. ".lua", "rb")
		local text = file and file:read("*a") or ""
		if file then file:close() end
		for _, key in ipairs({ "|cffff8080could not buff|r |cffffffff%s|r", "|cff8ce88cbuffed|r |cffffffff%s|r",
			"|cffff8080could not cure|r |cffffffff%s|r", "|cff8ce88ccured|r |cffffffff%s|r", "|cffe8e0a0sent to|r |cffffffff%s|r" }) do
			local at = select(2, text:find("L[\"" .. key .. "\"] = \"", 1, true))
			local value = at and text:match("^[^\n]*", at + 1) or ""
			local verdict, name = value:find(key:sub(1, 10), 1, true), value:find("%s", 1, true)
			if not (verdict and name and verdict < name) then fail(scenario, code .. " writes " .. value) end
		end
	end
end

-- The words the line above says already are left out: four lines read "in your group".
with("third-prompt: the list says a reason once, not on every line", function(ns, scenario, p)
	ns.db.profile.sources.strangers = true
	ns.Prompt:Refresh()
	local rows = listed(ns)
	if not (rows[1]:find("needs Arcane Intellect", 1, true) and rows[2] ~= "" and rows[3] ~= "") then
		fail(scenario, "SKIPPED -- the list is " .. table.concat(rows, " | "))
		return
	end
	if rows[2]:find("needs", 1, true) or rows[3]:find("needs", 1, true) then fail(scenario, "the list reads " .. table.concat(rows, " | ")) end
	-- With the second line off the prompt says none of it, so the first line does.
	ns.owed[ANNA] = nil
	ns.Prompt:Refresh()
	if listed(ns)[1]:find("needs", 1, true) then fail(scenario, "under a prompt that says it, the first line says it again: " .. listed(ns)[1]) end
	p.showSub = false
	ns.Prompt:ApplyStyle()
	if not listed(ns)[1]:find("needs Arcane Intellect", 1, true) then
		fail(scenario, "with the second line off nothing says why they are listed: " .. table.concat(listed(ns), " | "))
	end
end, { people = four(), owed = { ANNA }, setup = listOn })
