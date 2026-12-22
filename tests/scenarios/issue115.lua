-- GitHub issue 115, from a druid on WoW Forever: "I was in Alterac Valley and I
-- never got a prompt to buff my team", with Buff my team there on. The full
-- check-up shows filters.verifiedOnly ticked ("Don't offer when the game hides
-- their buffs"). A battleground match on Forever keeps every team-mate's auras
-- secret even out of a fight (.claude/docs/clients.md, GitHub issue 29), so
-- every reading is a refusal, and that switch turns away everybody refused
-- (Queue.lua, the "unread" verdict): the team is never offered, and nothing
-- the player can read says why.
--
--   issue115 1: the cause, as the code stands -- with the switch on, a
--               team-mate whose buffs the match hides is not offered; with it
--               off the same team-mate is (unverified). Green on master.
--   issue115 2: the battleground's own lines (Battle.Lines: /manners debug and
--               the full check-up, inside a match) name the switch while it
--               holds the team back. Red on master.
--   issue115 3: and the window and the minimap button name it, with a press
--               that goes to it: issues 123 and 154 are the same case, from
--               players nobody had told to type /manners debug.
--
-- Every scenario name starts with "issue115:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local TOUCHED = { "IsInInstance", "IsSpellKnown", "IsPlayerSpell" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

local ANNA = "Anna Aim"
-- Mark of the Wild, every rank (Buffs.lua, DRUID motw); the player's best is
-- 9884, as in the report.
local MOTW = { 9884, 8907, 5234, 6756, 5232, 1126 }

local function partyNames()
	return { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" },
		party3 = { "Cara", "Close" }, party4 = { "Dora", "Deep" } }
end

-- A druid in a party of five inside a battleground, gates open, out of
-- combat, knowing Mark of the Wild, with the match hiding every rank of it.
local function with(scenario, verifiedOnly, body)
	Mock.reset()
	Mock.class = "DRUID"
	Mock.groupSize = 5
	Mock.playerHeld = {}
	rawset(_G, "IsInInstance", function() return true, "pvp" end)
	local known = {}
	for _, id in ipairs(MOTW) do known[id] = true end
	rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
	rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
	local undo = strangers(partyNames())
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.strangers = false
		db.sources.group = true
		db.battle.team = true
		db.filters.verifiedOnly = verifiedOnly
		local hidden = {}
		local motw = ns.FindBuff("DRUID", "motw")
		for _, id in ipairs(motw and motw.auraIds or MOTW) do hidden[id] = true end
		local thorns = ns.FindBuff("DRUID", "thorns")
		for _, id in ipairs(thorns and thorns.auraIds or {}) do hidden[id] = true end
		Mock.secretAuraIds = hidden
		Mock.advance(1)
		-- The report is Forever's: a battleground that hides the team's buffs, and
		-- team-mates named with their surnames (Anna Aim). Elsewhere the names
		-- read otherwise and the case is not this one.
		if not (ns.caps and ns.caps.hasSecrets and ns.caps.unitNameIsSurname) then
			fail(scenario, "SKIPPED -- not Forever's case: no secrets or no surnames on this client")
		else
			body(ns)
		end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function entryFor(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then return entry end
	end
	return nil
end

local function names(ns)
	local out = {}
	for _, entry in ipairs(ns.BuildQueue()) do out[#out + 1] = tostring(entry.name) .. ":" .. tostring(entry.reason) end
	return table.concat(out, ", ")
end

-- ------------------------------------------------------------- issue115 1
do
	local scenario = "issue115: a hidden team-mate is offered unless Don't offer when the game hides their buffs is on"
	with(scenario, false, function(ns)
		if ns.Battle.State() ~= "open" then
			fail(scenario, "SKIPPED -- the battleground reads as " .. tostring(ns.Battle.State()) .. ", not open")
			return
		end
		local anna = entryFor(ns, ANNA)
		if not anna then
			fail(scenario, "with the switch off Anna is not offered in the battleground: " .. names(ns))
		elseif anna.known ~= nil then
			fail(scenario, "SKIPPED -- Anna is read as known == " .. tostring(anna.known) .. ", the match hides nothing")
		end
	end)
	with(scenario, true, function(ns)
		local anna = entryFor(ns, ANNA)
		if anna then
			fail(scenario, "with the switch on Anna is offered (" .. tostring(anna.buff and anna.buff.key)
				.. ") on a reading the match hides")
		end
	end)
end

-- ------------------------------------------------------------- issue115 2
do
	local scenario = "issue115: the battleground's lines name the switch that holds the team back"
	with(scenario, true, function(ns)
		local L = ns.L
		local setting = L["Don't offer when the game hides their buffs"]
		local lines = ns.Battle.Lines(GetTime())
		local named = false
		for _, line in ipairs(lines) do
			if type(line) == "string" and line:find(setting, 1, true) then named = true end
		end
		if not named then
			fail(scenario, "nothing in the battleground's lines says the team is held back by \""
				.. setting .. "\": " .. table.concat(lines, " / "))
		end
	end)
	-- Off, the line is not said: nothing is held back by it.
	with(scenario, false, function(ns)
		local setting = ns.L["Don't offer when the game hides their buffs"]
		for _, line in ipairs(ns.Battle.Lines(GetTime())) do
			if type(line) == "string" and line:find(setting, 1, true) then
				fail(scenario, "the line names the switch while it is off: " .. line)
			end
		end
	end)
end

-- ------------------------------------------------------------- issue115 3
do
	local scenario = "issue115: the launcher and Home's card name the switch that holds the team back"
	with(scenario, true, function(ns)
		local L, setting = ns.L, ns.L["Don't offer when the game hides their buffs"]
		local watching, line, _, _, _, _, _, kind = ns.LauncherState()
		if kind ~= "teamhidden" or watching ~= true or not tostring(line):find(setting, 1, true) then
			fail(scenario, "the launcher says " .. tostring(kind) .. ": " .. tostring(line))
			return
		end
		ns.Prompt:ApplyTarget(nil)
		ns.Prompt:GetButton():Hide()
		local card = ns.OptionsPage.PromptNow()
		if card.reason ~= line or card.action ~= "fix" or card.held ~= true then
			fail(scenario, "Home's card says " .. tostring(card.reason) .. ", its button " .. tostring(card.action))
		end
		local label, run = ns.OptionsPage.FixOf(card.stop)
		if not (label and run) then fail(scenario, "nothing to press for it") return end
		ns.OpenOptions("general", true)
		run()
		if not ns.WindowUI.RowShown("when.verifiedOnly") then fail(scenario, "the press went to " .. tostring(ns.WindowUI.page)) end
		ns.CloseOptions()
		-- The switch's own tooltip says so where the match hides them.
		local desc = ns.WindowBind.Text(ns.WindowBind.Item("when.verifiedOnly"), "desc")
		if not tostring(desc):find(L["In a battleground or an arena that is the whole match: nobody on your team is offered there."], 1, true) then
			fail(scenario, "the switch's tooltip says nothing of a match")
		end
		-- Mana being saved at the same time is said as well: with the switch off
		-- less would still be offered.
		local saving, Page = ns.SavingMana, ns.OptionsPage
		if #Page.HoldLines() ~= 1 then fail(scenario, "SKIPPED -- " .. #Page.HoldLines() .. " lines hold the prompt back, not one") end
		ns.SavingMana = function() return true, 40 end
		local holds = Page.HoldLines()
		ns.SavingMana = saving
		if #holds ~= 2 or not holds[1]:find(setting, 1, true) or not holds[2]:find("40", 1, true) then
			fail(scenario, "with mana saved too, Diagnostics lists " .. table.concat(holds, " / "))
		end
		-- My party and raid off: nobody of the team is offered for that, not for this.
		ns.db.profile.sources.group = false
		if select(8, ns.LauncherState()) == "teamhidden" then fail(scenario, "with the group off this switch is still named") end
	end)
	with(scenario, false, function(ns)
		if select(8, ns.LauncherState()) == "teamhidden" then fail(scenario, "with the switch off the launcher names it") end
	end)
end
