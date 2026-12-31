-- The guided first setup (Options/Window/FirstSetup.lua): opened by itself for somebody
-- with no Manners settings of their own and for nobody else; every pick written down as it
-- is made; a class with no buff to give asked other questions; a key given back what it did.
--
-- Every scenario name starts with "first-setup:" so the mutations in
-- tests/mutations/first-setup.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local P = "first-setup: "

-- A login with the saved variables given (none: a new install), its first two seconds run.
local function login(scenario, class, sv)
	Mock.reset()
	Mock.sv = sv or {}
	if class then Mock.class = class end
	local ns = load(scenario)
	if not ns then return nil end
	ns.addon:OnInitialize()
	ns.addon:OnEnable()
	Mock.printed = {}
	Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
	Mock.runTimers(3)
	return ns
end

local function press(b)
	local click = b and b:GetScript("OnClick")
	if click then click(b, "LeftButton", false) end
end

local function said() return table.concat(Mock.printed or {}, "\n") end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- On through the steps to the one named.
local function to(ns, key)
	local FS = ns.FirstSetup
	for _ = 1, 8 do
		if FS.At() == key then return select(2, FS.At()) end
		press(FS.window.next)
	end
	return nil
end

local function cardOf(page, key)
	for _, card in ipairs(page and page.cards or {}) do if card.key == key then return card end end
end

local function run(name, fn)
	local scenario = P .. name
	local ok, err = pcall(fn, scenario)
	Mock.reset()
	Mock.sv = nil
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

run("a new install opens it, and one with settings of its own never does", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	if not ns.FirstSetup.IsOpen() then fail(scenario, "a new install does not open the guided setup") end
	if ns.OptionsOpen() then fail(scenario, "the options opened behind it") end
	noErrors(scenario, ns)
	-- Another character of the same account: a profile with something set in it.
	Mock.reset()
	Mock.sv = {}
	ns = load(scenario)
	ns.addon:OnInitialize()
	if not ns.FirstSetup.Fresh() then fail(scenario, "SKIPPED -- a new install is not taken for one") end
	ns.db.profiles = { Mine = { prompt = { style = "letter" } } }
	if ns.FirstSetup.Fresh() then fail(scenario, "somebody with a profile of their own is taken for a new player") end
	-- Set up once already.
	ns = login(scenario, nil, { global = { setupSeen = true } })
	if ns and ns.FirstSetup.IsOpen() then fail(scenario, "it opened again for somebody who has seen it") end
end)

run("a pick is kept when the window is closed on it, and /manners goes on there", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local FS = ns.FirstSetup
	local card = cardOf(to(ns, "who"), "favours")
	if not card then return fail(scenario, "SKIPPED -- no card for People who buff me") end
	press(card)
	press(FS.window.close)
	if ns.QuickSetup.Match(ns.QuickSetup.WHO) ~= "favours" then fail(scenario, "the pick was lost with the window") end
	if not said():find("Your choices so far are kept", 1, true) then fail(scenario, "nothing said they are kept: " .. said()) end
	ns.addon:HandleSlash("")
	if FS.At() ~= "who" or not FS.IsOpen() then fail(scenario, "/manners did not go on where it was left") end
	if ns.OptionsOpen() then fail(scenario, "/manners opened the settings over it") end
	noErrors(scenario, ns)
end)

run("the last page shut is the setup done, and it says so nowhere else", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local FS = ns.FirstSetup
	if not to(ns, "ready") then return fail(scenario, "SKIPPED -- no last page") end
	press(FS.window.close)
	if ns.QuickSetup.Pending() or FS.Waiting() then fail(scenario, "still to finish after its last page") end
	if ns.Prompt:InTest() then fail(scenario, "a sample is left on the screen") end
	ns.addon:HandleSlash("")
	if FS.IsOpen() then fail(scenario, "/manners opens the setup, not the settings") end
	noErrors(scenario, ns)
end)

run("the button stands in its place while the place is picked, and goes with the step", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local FS = ns.FirstSetup
	if ns.Prompt:InTest() then fail(scenario, "the greeting put a sample up behind the setup") end
	if not to(ns, "place") then return fail(scenario, "SKIPPED -- no place step") end
	if not ns.Prompt:InTest() then fail(scenario, "no button on the screen to place") end
	Mock.runTimers(60)
	ns.Prompt:Refresh()
	if not ns.Prompt:InTest() then fail(scenario, "the sample timed out under the step") end
	press(FS.window.next)
	if ns.Prompt:InTest() then fail(scenario, "the sample outlived the step") end
	noErrors(scenario, ns)
end)

run("a move interrupted by a pull or a lock leaves the next move independent", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local FS, move = ns.FirstSetup, ns.PromptMove
	if not to(ns, "place") then return fail(scenario, "SKIPPED -- no place step") end
	for _, reason in ipairs({ "pull", "lock" }) do
		FS.Drag()
		if not move.Active() or FS.IsOpen() then return fail(scenario, "SKIPPED -- no move before " .. reason) end
		if reason == "pull" then
			ns.addon:PLAYER_REGEN_DISABLED()
			ns.addon:PLAYER_REGEN_ENABLED()
		else
			ns.addon:HandleSlash("lock")
		end
		if move.Active() or FS.IsOpen() then fail(scenario, reason .. " left the move or setup open") end
		-- After a fight it comes back by itself, the prompt alone.
		if reason == "pull" then
			Mock.advance(1)
			Mock.runTimers(1)
			if not move.Active() or not ns.Mover.BarPart("place") then return fail(scenario, "the setup's move did not come back after the fight") end
			ns.addon:HandleSlash("lock")
		end
		ns.addon:HandleSlash("move")
		if not move.Active() then return fail(scenario, "SKIPPED -- no ordinary move") end
		if not ns.Mover.BarPart("snap") then fail(scenario, reason .. " left the ordinary move without tools") end
		move.Finish()
		if FS.IsOpen() then fail(scenario, reason .. " made an unrelated Done reopen setup") end
		ns.addon:HandleSlash("")
		if not FS.IsOpen() or FS.At() ~= "place" then return fail(scenario, "could not resume placement after " .. reason) end
	end
	noErrors(scenario, ns)
end)

run("Done on a guided move comes back to the place step", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local FS = ns.FirstSetup
	if not to(ns, "place") then return fail(scenario, "SKIPPED -- no place step") end
	FS.Drag()
	if not ns.PromptMove.Active() then return fail(scenario, "SKIPPED -- no move") end
	ns.PromptMove.Finish()
	if not FS.IsOpen() or FS.At() ~= "place" or not ns.Prompt:InTest() then fail(scenario, "Done lost the place preview") end
	noErrors(scenario, ns)
end)

run("replaying setup with a key keeps the chosen look's keycap", function(scenario)
	local ns = login(scenario, nil, { global = { setupSeen = true } })
	if not ns then return end
	ns.db.profile.firstRun = "answered"
	local p = ns.db.profile.prompt
	p.keycap = "look"
	Mock.bindings = { G = ns.Setup.COMMAND }
	ns.addon:HandleSlash("setup")
	if not to(ns, "key") then return fail(scenario, "SKIPPED -- no key step") end
	press(ns.FirstSetup.window.next)
	if p.keycap ~= "look" then fail(scenario, "Next made a pre-existing key show on every look") end
	noErrors(scenario, ns)
end)

run("a new key shows unless the player chose to hide it", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	local p = ns.db.profile.prompt
	local page = to(ns, "key")
	if not page then return fail(scenario, "SKIPPED -- no key step") end
	for _, was in ipairs({ "look", "hide" }) do
		p.keycap = was
		local choice = page.keys[1].key
		press(page.keys[1])
		if not choice or ns.Setup.Key() ~= choice then return fail(scenario, "SKIPPED -- no free key taken") end
		if p.keycap ~= (was == "look" and "show" or "hide") then fail(scenario, was .. " became " .. tostring(p.keycap)) end
	end
	noErrors(scenario, ns)
end)

run("practice checks modifiers and consumes only the exact bindings", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	Mock.bindings = { ["CTRL-G"] = ns.Setup.COMMAND, ["SHIFT--"] = ns.Setup.COMMAND }
	local page, w = to(ns, "ready"), ns.FirstSetup.window
	if not page then return fail(scenario, "SKIPPED -- no practice step") end
	local function key(k, pass, done)
		if not Mock.keyDown(w, k) then return fail(scenario, "keyboard off for " .. k) end
		if w._propagate ~= pass then fail(scenario, "wrong propagation for " .. k) end
		if page.done:IsShown() ~= done then fail(scenario, "wrong practice result for " .. k) end
	end
	key("G", true, false)
	Mock.modifiers.shift = true
	key("G", true, false)
	Mock.modifiers.ctrl = true
	key("G", true, false)
	Mock.modifiers.shift = nil
	key("G", false, true)
	key("G", false, true)
	key("H", true, true)
	Mock.modifiers.ctrl, Mock.modifiers.shift = nil, true
	key("-", false, true)
	Mock.modifiers.shift = nil
	press(w.next)
	if Mock.keyDown(w, "G") then fail(scenario, "a closed setup still takes keys") end
	noErrors(scenario, ns)
end)

run("practice resumes when the UI returns unless a fight began while hidden", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	Mock.bindings = { G = ns.Setup.COMMAND }
	local page, w = to(ns, "ready"), ns.FirstSetup.window
	if not page then return fail(scenario, "SKIPPED -- no practice step") end
	local function toggle(pull)
		-- The mock fires visibility scripts on a frame's own Hide and Show only.
		UIParent:Hide()
		local ok, err = pcall(function()
			w:GetScript("OnHide")(w)
			if w:IsKeyboardEnabled() then fail(scenario, "the hidden UI kept the practice key") end
			if pull then
				Mock.frameEvent("PLAYER_REGEN_DISABLED")
				Mock.inCombat = true
			end
		end)
		UIParent:Show()
		if not ok then error(err) end
		local refused = #Mock.refusedCalls
		local show = w:GetScript("OnShow")
		if show then show(w) end
		if #Mock.refusedCalls ~= refused then fail(scenario, "restoring setup touched a protected control") end
	end
	toggle(false)
	if not w:IsKeyboardEnabled() then fail(scenario, "the hint came back without a practice key") end
	toggle(true)
	if page.hint:GetText() ~= "Click the button." or Mock.keyDown(w, "G") then fail(scenario, "a hidden pull left the practice key armed") end
	Mock.inCombat = false
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	if not Mock.keyDown(w, "G") or w._propagate or not page.done:IsShown() then fail(scenario, "the practice key never came back") end
	noErrors(scenario, ns)
end)

run("practice offers only a click during combat or with a mouse binding", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	Mock.bindings = { G = ns.Setup.COMMAND }
	local page, w = to(ns, "ready"), ns.FirstSetup.window
	if not page then return fail(scenario, "SKIPPED -- no practice step") end
	Mock.keyDown(w, "G")
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.inCombat = true
	if Mock.keyDown(w, "G") then fail(scenario, "practice kept the keyboard at the pull") end
	press(w.back)
	press(w.next)
	if page.hint:GetText() ~= "Click the button." or Mock.keyDown(w, "G") then fail(scenario, "practice asks for a key in a fight") end
	press(page.try)
	if not page.done:IsShown() then fail(scenario, "the practice click stopped working in combat") end
	Mock.inCombat = false
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	if not Mock.keyDown(w, "G") or w._propagate then fail(scenario, "practice did not resume after combat") end
	Mock.bindings = { BUTTON4 = ns.Setup.COMMAND }
	press(w.back)
	press(w.next)
	if page.hint:GetText() ~= "Click the button." or w:IsKeyboardEnabled() then fail(scenario, "practice offers a mouse binding it cannot take") end
	noErrors(scenario, ns)
end)

run("a class with no buff to give is asked what else it wants", function(scenario)
	local ns = login(scenario, "ROGUE")
	if not ns then return end
	local FS = ns.FirstSetup
	local key, page = FS.At()
	if not FS.IsOpen() or key ~= "alone" then return fail(scenario, "a rogue meets " .. tostring(FS.IsOpen() and key)) end
	-- A switch as the menu has, saying what the card is, and none of a pet for a rogue.
	for _, card in ipairs(page.cards) do
		if card:IsShown() and card.switch.isOn ~= card.picked then fail(scenario, card.key .. "'s switch says something else than its card") end
		if card.key == "who.beastAll" and card:IsShown() then fail(scenario, "a rogue is asked about a pet") end
	end
	local own = cardOf(page, "who.self")
	if own:IsShown() and own.picked then
		press(own)
		if own.switch.isOn ~= false then fail(scenario, "the switch stays on with the card off") end
	end
	-- Nothing on: the button offers the first, and turns it on.
	if not (FS.window.next.label:GetText() or ""):find("Say thank you", 1, true) then
		fail(scenario, "with nothing on the button says " .. tostring(FS.window.next.label:GetText()))
	end
	local shown = 0
	for _, card in ipairs(page.cards) do if card:IsShown() then shown = shown + 1 end end
	press(cardOf(page, "general.startAsk"))
	local after = 0
	for _, card in ipairs(page.cards) do if card:IsShown() then after = after + 1 end end
	if after ~= shown then fail(scenario, ("%d cards became %d under the pointer"):format(shown, after)) end
	if ns.db.profile.sources.ask ~= true then fail(scenario, "the card did not turn the asking on") end
	press(cardOf(page, "general.startAsk"))
	press(FS.window.next)
	if ns.db.profile.prompt.thankEmote ~= true then fail(scenario, "Turn on Say thank you turned nothing on") end
	if FS.IsOpen() then fail(scenario, "with no button to set up it goes on asking about one") end
	noErrors(scenario, ns)
end)

run("a key Manners lets go of does again what it did", function(scenario)
	local ns = login(scenario)
	if not ns then return end
	Mock.bindings = { F = "INTERACTTARGET", G = "MANNERS_OTHER" }
	ns.Setup.SetKey("F")
	if Mock.bindings.F ~= ns.Setup.COMMAND then return fail(scenario, "SKIPPED -- F was not taken") end
	ns.Setup.SetKey("H")
	if Mock.bindings.F ~= "INTERACTTARGET" then fail(scenario, "F does " .. tostring(Mock.bindings.F) .. " after Manners left it") end
	if Mock.bindings.H ~= ns.Setup.COMMAND then fail(scenario, "H was not set") end
	ns.Setup.SetKey("")
	if (Mock.bindings.H or "") ~= "" then fail(scenario, "H does " .. tostring(Mock.bindings.H) .. " that did nothing before") end
	noErrors(scenario, ns)
end)

run("Home has the next step that is not done, and leaves out what a class cannot do", function(scenario)
	local ns = login(scenario, "ROGUE", { global = { setupSeen = true, nextSteps = true } })
	if not ns then return end
	ns.db.profile.firstRun = "answered"
	ns.OpenOptions("general")
	local row = ns.WindowUI.RowFor("general.nextSteps")
	if not row then return fail(scenario, "SKIPPED -- no next steps on Home") end
	-- (Achievements off: with them on the rank stands there.)
	local real = ns.ModuleActive
	ns.ModuleActive = function(id) return id ~= "achievements" and real(id) end
	local p, seen = ns.db.profile, {}
	-- One at a time, each gone once it is done: what comes after each is read off the row.
	local function now()
		ns.RefreshOptionsDisplay()
		return ns.WindowHome.Foot() == "step" and row.name:GetText() or nil
	end
	p.speech.enabled = false
	if now() ~= "Pick a look" then fail(scenario, "a rogue is not told where the looks are: " .. tostring(now())) end
	ns.db.global.setupLook = true
	if now() ~= "Say thank you" then fail(scenario, "with a look picked the next step is " .. tostring(now())) end
	p.speech.enabled = true
	if now() ~= "Say thank you" then fail(scenario, "a rogue is done with thanks by another class's buff lines") end
	p.speech.enabled = false
	for _, key in ipairs({ "thankEmote", "thankWhisper" }) do
		p.prompt[key] = true
		if now() == "Say thank you" then fail(scenario, key .. " does not do Say thank you") end
		p.prompt[key] = false
	end
	-- What a rogue cannot do is never the next step, whatever else is done.
	p.prompt.thankEmote, p.sources.self = true, true
	local offers = ns.OffersSelf
	ns.OffersSelf = function() return true end
	for _ = 1, 8 do
		local name = now()
		if not name or seen[name] then break end
		seen[name] = true
		if name == "In a fight" then ns.OptionsPage.CardsOn = function() return 1, 0 end end
	end
	if seen["For people who ask"] or now() == "For people who ask" then fail(scenario, "a rogue is told of services it does not have") end
	ns.OffersSelf = offers
	-- Put away, it is for good, by somebody who never went through the setup too.
	ns.db.global.setupSeen, ns.db.global.nextSteps = nil, nil
	p.prompt.thankEmote = false
	if not now() then fail(scenario, "SKIPPED -- nothing to put away") end
	row.away:GetScript("OnClick")(row.away)
	if ns.WindowHome.Foot() ~= nil or ns.WindowUI.RowShown("general.nextSteps") then fail(scenario, "Hide this did not put it away") end
	ns.ModuleActive = real
	ns.CloseOptions()
	noErrors(scenario, ns)
end)

run("A mage's self buff and only services that answer requests are steps done", function(scenario)
	local ns = login(scenario, "MAGE", { global = { setupSeen = true, nextSteps = true } })
	if not ns then return end
	local p = ns.db.profile
	p.firstRun, p.sources.self = "answered", true
	for _, family in ipairs(ns.KnownOwnFamilies()) do p.ownBuffs.pick[family.key] = "off" end
	if not ns.OffersSelf() or ns.OwnBuffsLive() then return fail(scenario, "SKIPPED -- expected only a group buff for the mage") end
	p.sources.asked, p.sources.courtesyTarget = true, true
	p.sources.courtesyRefresh, p.sources.courtesyPortals = false, false
	ns.OpenOptions("general")
	local row = ns.WindowUI.RowFor("general.nextSteps")
	local real, cards = ns.ModuleActive, ns.OptionsPage.CardsOn
	ns.ModuleActive = function(id) return id ~= "achievements" and real(id) end
	ns.OptionsPage.CardsOn = function() return 1, 0 end
	ns.db.global.setupLook, p.prompt.thankEmote = true, true
	-- Everything before it done, a step not done is the one that stands there.
	local function ticked(name)
		ns.RefreshOptionsDisplay()
		return ns.WindowHome.Foot() ~= "step" or row.name:GetText() ~= name
	end
	if not ticked("Your own buffs") then fail(scenario, "the mage's own group buff does not count") end
	if ticked("For people who ask") then fail(scenario, "listening and offering to my target counted as a service on request") end
	p.services = { water = { enabled = true } }
	if not ticked("For people who ask") then fail(scenario, "offering water on request did not count") end
	p.sources.asked = false
	if ticked("For people who ask") then fail(scenario, "water still counts with requests off") end
	ns.ModuleActive, ns.OptionsPage.CardsOn = real, cards
	ns.CloseOptions()
	noErrors(scenario, ns)
end)
