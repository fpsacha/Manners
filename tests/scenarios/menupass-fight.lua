-- Everything about a fight is on one page, In a fight: the prompt's fight
-- switches and the buttons made for one (Will of the Forsaken, Mend Pet, the
-- cure). Look keeps what the prompt looks like. The page has
-- its own reset and its own combat line, and the sidebar, which does not
-- scroll, is laid out smaller when its pages do not fit.
--
-- Every scenario name starts with "menupass-fight:".
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local HAWK, MONKEY = 13165, 13163
local WOTF = 7744

-- The ten controls, by path.
local FIGHT = {
	"appearance.hideInFight", "appearance.fightRota",
	"appearance.breakFree", "appearance.breakFreeKey", "appearance.mendInFight", "appearance.mendInFightKey",
	"appearance.fightButtons", "appearance.cureFight", "appearance.cureFightKey",
}

-- Whether a row is drawn, on the tab of the Combat page that holds it.
local function Shown(UI, path)
	UI.Reveal(path)
	return UI.RowShown(path)
end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- opts.class (default PRIEST), opts.race (default Scourge), opts.locale.
local function with(scenario, opts, body)
	opts = opts or {}
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	Mock.class = opts.class or "PRIEST"
	Mock.playerRace = opts.race or "Scourge"
	Mock.locale = opts.locale
	local ns = load(scenario)
	if not ns then return end
	local savedKnown, savedPlayer = rawget(_G, "IsSpellKnown"), rawget(_G, "IsPlayerSpell")
	local ok, err = pcall(function()
		if opts.known then
			local set = opts.known
			IsSpellKnown = function(id) return set[id] == true end
			IsPlayerSpell = IsSpellKnown
		elseif opts.class == "HUNTER" then
			local set = { [HAWK] = true, [MONKEY] = true, [WOTF] = true }
			IsSpellKnown = function(id) return set[id] == true end
			IsPlayerSpell = IsSpellKnown
		else
			Mock.knownSpells = { [WOTF] = true }
		end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
	end)
	Mock.inCombat = false
	IsSpellKnown, IsPlayerSpell = savedKnown, savedPlayer
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function shown(frame) return frame ~= nil and frame:IsShown() == true end

-- ------------------------------------------------------------------ the page
do
	local scenario = "menupass-fight: everything about a fight is on Combat"
	with(scenario, nil, function(ns, UI)
		-- With Manners: Combat on, every choice about a fight is on its page.
		for _, path in ipairs(FIGHT) do
			local want = "combat"
			if UI.PageOf(path) ~= want then
				fail(scenario, path .. " is on " .. tostring(UI.PageOf(path)) .. ", not " .. want)
			end
		end
		local look = ns.WindowLayout.pages.appearance
		local onLook = {}
		for _, sec in ipairs(look.sections) do
			for _, raw in ipairs(sec.items) do
				onLook[type(raw) == "table" and raw[1] or raw] = true
			end
		end
		for _, path in ipairs(FIGHT) do
			if onLook[path] then fail(scenario, "Look still holds " .. path) end
		end
		if ns.OptionsPage.TAB.combat ~= ns.L["In a fight"] then
			fail(scenario, "the page's name is " .. tostring(ns.OptionsPage.TAB.combat))
		end
		ns.OpenOptions("combat")
		if (UI.visiblePages or {}).fight then fail(scenario, "In a fight stays in the sidebar with nothing on it") end
	end)
end

-- ------------------------------------------------------------------ a Forsaken
do
	local scenario = "menupass-fight: a Forsaken finds Will of the Forsaken there and turns it off"
	with(scenario, nil, function(ns, UI)
		-- Off by default since 1.12: switched on first, then off.
		ns.db.profile.prompt.breakFree = true
		ns.OpenOptions("combat")
		ns.RefreshOptionsDisplay()
		if not Shown(UI, "appearance.breakFree") then
			fail(scenario, "a Scourge priest's Combat page has no Will of the Forsaken row")
			return
		end
		if not Shown(UI, "appearance.breakFreeKey") then fail(scenario, "its key row is not drawn while it is on") end
		ns.db.profile.prompt.breakFree = false
		ns.RefreshOptionsDisplay()
		if Shown(UI, "appearance.breakFreeKey") then fail(scenario, "its key row is drawn with the switch off") end
		if not Shown(UI, "appearance.breakFree") then fail(scenario, "the switch went with itself") end
		local button = _G.MannersBreakFree
		if button and shown(button) and button:GetAlpha() ~= 0 then
			fail(scenario, "the button stayed up with the switch off")
		end
	end)
end

-- ------------------------------------------------------------------ the reset
do
	local scenario = "menupass-fight: In a fight's reset puts every fight switch back, Look's leaves them"
	with(scenario, nil, function(ns, UI)
		local p, d = ns.db.profile.prompt, ns.defaults.profile.prompt
		local fields = { "hideInFight", "fightRota", "breakFree", "cureFight", "cureFightEach" }
		local function unsettle()
			for _, name in ipairs(fields) do p[name] = not d[name] end
		end
		unsettle()
		if ns.OptionsPage.ResetPage("appearance") ~= true then fail(scenario, "Look's reset did not run") end
		for _, name in ipairs(fields) do
			if p[name] ~= (not d[name]) then fail(scenario, "Look's reset put back " .. name) end
		end
		if ns.OptionsPage.ResetPage("fight") ~= true then fail(scenario, "In a fight's reset did not run") end
		for _, name in ipairs(fields) do
			if p[name] ~= d[name] then fail(scenario, "In a fight's reset left " .. name .. " at " .. tostring(p[name])) end
		end
		local list = ns.OptionsPage.RESET.combat
		local listed = {}
		for _, path in ipairs(list or {}) do listed[path] = true end
		for _, path in ipairs({ "prompt.hideInFight", "prompt.breakFree", "beast.fightMend", "prompt.cureFight", "prompt.fightButtons" }) do
			if not listed[path] then fail(scenario, "the list leaves out " .. path) end
		end
		for _, path in ipairs(ns.OptionsPage.RESET.appearance) do
			if listed[path] then fail(scenario, "Look's list also holds " .. path) end
		end
	end)
end

-- ------------------------------------------------------------------ the combat line
do
	local scenario = "menupass-fight: in combat the page says changes come after the fight"
	with(scenario, nil, function(ns, UI)
		ns.OpenOptions("combat")
		local item = UI.Item(ns.WindowLayout.strip.combat.combat)
		if not item then fail(scenario, "In a fight has no combat line in the layout") return end
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		local text = UI.strip.combat
		if not (type(text) == "string" and text:find(ns.L["In a fight: what you change here counts once it ends."], 1, true)) then
			fail(scenario, "in a fight the page shows no line (" .. tostring(text) .. ")")
		end
		Mock.inCombat = false
		ns.RefreshOptionsDisplay()
		if UI.strip.combat then fail(scenario, "the line stays after the fight") end
	end)
end

-- The fallback dialog has the line on Look already: the copy the strip reads
-- for In a fight must stay out of it, or a fight shows the same line twice.
do
	local scenario = "menupass-fight: the dialog shows the combat line once"
	with(scenario, nil, function(ns, UI)
		ns.OpenOptions("fight")
		Mock.inCombat = true
		for _, page in ipairs({ "combat", "quiet" }) do
			local copy = UI.Item(ns.WindowLayout.strip.combat[page])
			if not copy then
				fail(scenario, page .. " has no combat line in the layout")
			elseif UI.Hidden(copy) then
				fail(scenario, "the window's own strip does not read the copy on " .. page)
			end
		end
		ns.CloseOptions()
		for _, page in ipairs({ "combat", "quiet" }) do
			local copy = UI.Item(ns.WindowLayout.strip.combat[page])
			if copy and not UI.Hidden(copy) then fail(scenario, "with the window shut the dialog would show the line twice on " .. page) end
		end
		Mock.inCombat = false
	end)
end

-- ------------------------------------------------------------------ no prompt
-- A Forsaken rogue with nothing to offer still gets the Will of the Forsaken
-- button (the spell is racial), so its switch must be on In a fight even
-- though Look, for a character with no prompt, shows nothing else. The
-- button's tooltip points at a page only while the control is shown.
do
	local scenario = "menupass-fight: a Forsaken rogue with no prompt can reach the Will of the Forsaken switch"
	with(scenario, { class = "ROGUE", race = "Scourge" }, function(ns, UI)
		ns.OpenOptions("combat")
		if not (UI.visiblePages or {}).combat then fail(scenario, "Combat is not in the sidebar") end
		if not (UI.visiblePages or {}).appearance and not ns.WindowUI.PageListed("appearance") then fail(scenario, "Look is not in the sidebar") end
		if not Shown(UI, "appearance.breakFree") then fail(scenario, "the Will of the Forsaken switch is not shown") end
		for _, path in ipairs({ "appearance.hideInFight", "appearance.fightButtons" }) do
			if not Shown(UI, path) then fail(scenario, path .. " is not shown") end
		end
		local lines = {}
		local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
		ns.AddSettingsLine(tip, "appearance.breakFree")
		if #lines ~= 1 then fail(scenario, "the button's tooltip has " .. #lines .. " settings lines") end
	end)
	-- The same for a hunter who knows Mend Pet and has no aspect to offer.
	scenario = "menupass-fight: a hunter with no prompt can reach the Mend Pet switch"
	-- (The mock has no pet calls: a dead pet keeps the button from reading its health.)
	local realDead = rawget(_G, "UnitIsDead")
	rawset(_G, "UnitIsDead", function() return true end)
	with(scenario, { class = "HUNTER", race = "Human", known = { [883] = true, [982] = true, [136] = true } }, function(ns, UI)
		ns.OpenOptions("combat")
		if not Shown(UI, "appearance.mendInFight") then fail(scenario, "the Mend Pet switch is not shown") end
		ns.OpenOptions("fight")
		-- Call, Revive and Mend Pet are on the prompt (Options/Shared.lua's HasPrompt
		-- counts pet care since the retail hunter's window was found cut down), so
		-- hiding the prompt in a fight and the rota are real choices for this hunter.
		if not Shown(UI, "appearance.hideInFight") then fail(scenario, "Hide the prompt is not shown for a hunter whose prompt is pet care") end
		if not Shown(UI, "appearance.fightRota") then fail(scenario, "the rota's switch is not shown for a hunter whose prompt is pet care") end
		local lines = {}
		local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
		ns.AddSettingsLine(tip, "appearance.mendInFight")
		if #lines ~= 1 then fail(scenario, "the Mend Pet tooltip has " .. #lines .. " settings lines") end
	end)
	rawset(_G, "UnitIsDead", realDead)
	scenario = "menupass-fight: a tooltip points only at a control that is shown"
	with(scenario, { class = "ROGUE", race = "Human" }, function(ns, UI)
		local lines = {}
		local tip = { AddLine = function(_, text) lines[#lines + 1] = text end }
		ns.AddSettingsLine(tip, "appearance.breakFree")
		if #lines ~= 0 then fail(scenario, "a human's tooltip points at " .. tostring(lines[1])) end
	end)
end

-- ------------------------------------------------------------------ the rail
-- Every row of the rail inside it, over the foot's own, and no word of it cut.
local function fits(scenario, UI, label)
	local rail = UI.rail
	if (rail.range or 0) > 0 then fail(scenario, ("%s: the rail scrolls by %d"):format(label, rail.range)) end
	local room = rail.inner:GetHeight()
	for _, list in ipairs({ rail.buttons, rail.kids }) do
		for _, b in pairs(list) do
			if b:IsShown() and b:GetParent() == rail.inner then
				local _, _, _, _, y = b:GetPoint()
				local bottom = -(y or 0) + b:GetHeight()
				if bottom > room + 0.5 then fail(scenario, ("%s: %s ends at %s, the room at %s"):format(label, tostring(b.name:GetText()), tostring(bottom), tostring(room))) end
			end
			if b:IsShown() and b.sub ~= b.name and b.sub:IsShown() and UI.TextWidth(b.sub) > b.sub:GetWidth() then
				fail(scenario, ("%s: the live word %s is cut"):format(label, b.sub:GetText()))
			end
		end
	end
end

do
	local scenario = "menupass-fight: the rail fits the smallest window, with its live words"
	for _, case in ipairs({
		{ "enUS PRIEST", { locale = "enUS" } },
		{ "deDE PRIEST", { locale = "deDE" } },
		{ "enUS HUNTER", { class = "HUNTER", race = "Orc", locale = "enUS" } },
		{ "deDE HUNTER", { class = "HUNTER", race = "Orc", locale = "deDE" } },
	}) do
		with(scenario, case[2], function(ns, UI)
			UI.SetWindowSize(UI.MIN_W, UI.MIN_H)
			for _, page in ipairs({ "fight", "people", "extras" }) do
				ns.OpenOptions(page)
				-- The foot at its deepest: a snooze running, and a fight.
				ns.StartSnooze(30)
				Mock.inCombat = true
				ns.RefreshOptionsDisplay()
				fits(scenario, UI, case[1] .. " " .. page)
				Mock.inCombat = false
				ns.StopSnooze(true)
				ns.RefreshOptionsDisplay()
				fits(scenario, UI, case[1] .. " " .. page .. " after")
				if ns.caps.hasClassBuffs and not UI.rail.buttons.buffing.sub:IsShown() then fail(scenario, case[1] .. ": no live word under Buffing") end
			end
		end)
	end
end

-- Too low for its rows: the live words go first, then it scrolls, and all is back with the room.
do
	local scenario = "menupass-fight: a rail with too little room gives up its live words, then scrolls"
	with(scenario, nil, function(ns, UI)
		ns.OpenOptions("who")
		local b, was = UI.rail.buttons.buffing, UI.HEIGHT
		local pitch = UI.rail.pitch
		UI.HEIGHT = was - 210
		ns.RefreshOptionsDisplay()
		if b.sub:IsShown() then fail(scenario, "210 lower, the live words are still there") end
		if (UI.rail.range or 0) <= 0 then fail(scenario, "210 lower, it does not scroll") end
		if UI.rail.pitch < 42 then fail(scenario, "its rows stand " .. UI.rail.pitch .. " apart") end
		UI.HEIGHT = was
		ns.RefreshOptionsDisplay()
		if not b.sub:IsShown() or UI.rail.pitch ~= pitch then fail(scenario, "with the room back it is not as it was") end
	end)
end

-- [second pass, 2]
-- The combat prompt is every class's, a prompt for buffs or not: its actions, its look and
-- its status are on In a fight for a human rogue who knows Kick, and Look still is not.
do
	local scenario = "menupass-fight: a rogue with no prompt can turn on Kick and set the combat prompt"
	with(scenario, { class = "ROGUE", race = "Human", known = { [1766] = true } }, function(ns, UI)
		if ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- the rogue has a prompt") end
		ns.OpenOptions("combat")
		for _, path in ipairs({ "appearance.momentCombat_interrupt_kick", "appearance.combatActionStatus",
			"appearance.combatActionFrame" }) do
			if not Shown(UI, path) then fail(scenario, path .. " is not shown") end
		end
		for _, path in ipairs({ "appearance.hideInFight" }) do
			if not Shown(UI, path) then fail(scenario, path .. " is not shown") end
		end
		if not (UI.visiblePages or {}).appearance and not ns.WindowUI.PageListed("appearance") then fail(scenario, "Look is not in the sidebar") end
		-- (Nobody is ever in line behind a rogue's press.)
		if Shown(UI, "appearance.fightRota") then fail(scenario, "a rogue is asked about the next person in line") end
		ns.OpenOptions("self")
		if not Shown(UI, "who.ownSpellAdd") then fail(scenario, "Add a spell of my own is not reachable") end
	end)
	-- With nothing learned the page is there all the same (every-page.lua).
	scenario = "menupass-fight: a rogue who knows no action has the cards' place and look"
	with(scenario, { class = "ROGUE", race = "Human", known = {} }, function(ns, UI)
		ns.OpenOptions("combat")
		if not Shown(UI, "appearance.combatActionFrame") then fail(scenario, "the look of the cards is hidden until one is learned") end
	end)
end
