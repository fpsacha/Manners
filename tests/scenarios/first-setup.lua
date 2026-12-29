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

run("Home's next steps tick what is on, and leave out what a class cannot do", function(scenario)
	local ns = login(scenario, "ROGUE", { global = { setupSeen = true, nextSteps = true } })
	if not ns then return end
	ns.db.profile.firstRun = "answered"
	ns.OpenOptions("general")
	local row = ns.WindowUI.RowFor("general.nextSteps")
	if not row then return fail(scenario, "SKIPPED -- no next steps on Home") end
	local function find(name)
		for _, r in ipairs(row.lines) do if r.name:GetText() == name then return r end end
	end
	if find("For people who ask").button:IsShown() then fail(scenario, "a rogue is told of services it does not have") end
	if not find("Pick a look").button:IsShown() then fail(scenario, "a rogue is not told where the looks are") end
	local thanks = find("Say thank you")
	if thanks.tick:IsShown() then fail(scenario, "Say thank you is ticked with nothing on") end
	for _, key in ipairs({ "thankEmote", "thankWhisper" }) do
		ns.db.profile.prompt[key] = true
		row:Refresh()
		if not thanks.tick:IsShown() then fail(scenario, key .. " does not tick Say thank you") end
		ns.db.profile.prompt[key] = false
	end
	ns.CloseOptions()
	noErrors(scenario, ns)
end)
