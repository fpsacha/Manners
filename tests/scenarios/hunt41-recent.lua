-- Findings on the changes since 1.17.0: Say names of (speech.nameWho) for a
-- class with no buff to give and in your own thank-you lines, Skip players
-- another paladin has blessed beside a Wisdom that names nobody, and the wait
-- after a press for a mana gem when a probe runs.
--
-- Every scenario name starts with "hunt41-recent: ".

local dir, H = ...
local fail, load, findOption = H.fail, H.load, H.findOption
local strangers, freshPrompt = H.strangers, H.freshPrompt

-- ------------------------------------------------------- Say names of
-- `body` with `class` on `client`, whispered thank-yous on, and what is whispered
-- kept in `sent`.
local function thanker(scenario, client, class, body)
	Mock.reset()
	Mock.setFlavour(client)
	Mock.class = class
	local undo = strangers({ nameplate1 = { "Anna", "Bell" } })
	local real, chat = rawget(_G, "SendChatMessage"), rawget(_G, "C_ChatInfo")
	local sent = {}
	local function send(text, _, _, to) sent[#sent + 1] = { text = text, to = to } end
	rawset(_G, "SendChatMessage", send)
	if type(chat) == "table" then
		rawset(_G, "C_ChatInfo", setmetatable({ SendChatMessage = send }, { __index = chat }))
	end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.prompt.thankWhisper = true
		body(ns, sent, ns.UnitFullName("nameplate1"))
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "SendChatMessage", real)
	rawset(_G, "C_ChatInfo", chat)
	undo()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The control for speech.nameWho this character is shown, whatever its key: a
-- list of all, known and none that is not hidden and reads the field.
local function nameControl(ns)
	local found
	local function walk(args)
		for key, control in pairs(args) do
			if type(control) == "table" then
				if type(control.args) == "table" then walk(control.args) end
				local values = control.type == "select" and control.values
				if type(values) == "table" and values.all and values.known and values.none then
					local hidden = control.hidden
					if type(hidden) == "function" then hidden = hidden({ key }) end
					if not hidden and control.get({ key }) == ns.db.profile.speech.nameWho then found = key end
				end
			end
		end
	end
	walk(ns.optionsTable.args)
	return found
end

for _, case in ipairs({ { "camelot", "ROGUE" }, { "camelot", "SHAMAN" }, { "vanilla", "HUNTER" }, { "tbc", "ROGUE" },
	{ "mists", "HUNTER" }, { "mainline", "ROGUE" } }) do
	local client, class = case[1], case[2]
	local scenario = "hunt41-recent: " .. client .. ": a " .. class:lower() .. " can see and reset Say names of, which their thank-yous obey"
	thanker(scenario, client, class, function(ns, sent, name)
		local speech = ns.db.profile.speech
		if ns.caps.hasClassBuffs then fail(scenario, "SKIPPED -- the class has a buff to give") return end
		local own = findOption(ns.optionsTable, "thankOwn")
		local twin = findOption(ns.optionsTable, "thankFirstName")
		if not own or (own.hidden and own.hidden()) or not twin or twin.hidden() then
			fail(scenario, "SKIPPED -- the thank-you's own lines or First name only are not shown") return
		end
		-- It matters to them: the whisper leaves the name out.
		speech.thankOwn, speech.nameWho = "Thank you, {name}!", "none"
		ns.ThankWhisper({ name = name, inGroup = false }, "nameplate1")
		if not sent[1] or sent[1].text ~= "Thank you!" then
			fail(scenario, "SKIPPED -- the whisper was " .. tostring(sent[1] and sent[1].text)) return
		end
		if not nameControl(ns) then fail(scenario, "Nobody leaves the name out of the whisper, and no control for it is shown") end
		-- The near miss: First name only, put back by the same reset.
		speech.firstNameOnly = true
		ns.OptionsPage.ResetPage("click")
		if speech.firstNameOnly ~= false then fail(scenario, "SKIPPED -- the reset left First name only on") return end
		if speech.nameWho ~= "all" then fail(scenario, "after Reset this page Say names of is still " .. tostring(speech.nameWho)) end
	end)
end

do
	-- The near miss for the one above: the same look finds it for a mage.
	local scenario = "hunt41-recent: a mage is shown Say names of"
	thanker(scenario, "camelot", "MAGE", function(ns)
		ns.db.profile.speech.nameWho = "none"
		if not nameControl(ns) then fail(scenario, "no control for it is shown") end
	end)
end

do
	local scenario = "hunt41-recent: your own thank-you line that needs the name is not swapped for an In character one"
	for _, class in ipairs({ "ROGUE", "MAGE" }) do
		thanker(scenario, "camelot", class, function(ns, sent, name)
			local speech = ns.db.profile.speech
			local function whisper(line, who)
				speech.thankOwn, speech.nameWho = line, who
				local before = #sent
				ns.ThankWhisper({ name = name, inGroup = false }, "nameplate1")
				return sent[before + 1] and sent[before + 1].text
			end
			-- The near misses: the name said, a line that can do without it, and
			-- an empty box, which does ask for an In character line.
			local said = whisper("Thank you {name}!", "all")
			if said ~= "Thank you Anna Bell!" then fail(scenario, "SKIPPED -- Everyone said " .. tostring(said)) return end
			said = whisper("Thank you, {name}!", "none")
			if said ~= "Thank you!" then fail(scenario, "SKIPPED -- with a comma it said " .. tostring(said)) return end
			if not whisper("", "none") then fail(scenario, "SKIPPED -- the empty box whispered nothing") return end
			said = whisper("Thank you {name}!", "none")
			if said then fail(scenario, class .. ", Nobody: whispered a line the player never wrote: " .. said) end
			said = whisper("Thank you {name}!", "known")
			if said then fail(scenario, class .. ", a stranger: whispered a line the player never wrote: " .. said) end
		end)
	end
end

-- ------------------------------------------------------- blessings
-- The session of leaveblessed.lua. A caster the client does not name (NOBODY,
-- no sourceUnit) is what WoW Forever gives for a third party's blessing
-- (.claude/docs/status-history.md, "nobody for a third party's").
do
local CLIENTS = { "vanilla", "tbc", "camelot" }

local PARTY = {
	party1 = { "Gwen", "Hale" },
	party2 = { "Bram", "Oake" },
	party3 = { "Cora", "Vell" },
}

local OURS, THEIRS, NOBODY = "player", "nameplate2", true

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitPowerMax", "UnitInParty", "C_UnitAuras" }

local function filed(token)
	local name = PARTY[token]
	return Mock.surnames and (name[1] .. " " .. name[2]) or name[1]
end

local function ids(ns, key)
	local buff = ns.FindBuff("PALADIN", key)
	return buff and buff.ranks or {}
end

-- A paladin on `env.client` with a party of `env.classes` (token -> class),
-- carrying `env.wears` (token -> { [spell id] = source }).
local function session(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.client)
	Mock.class = "PALADIN"
	Mock.groupSize = 4
	env.wears = env.wears or {}
	local names = {}
	for token in pairs(env.classes) do names[token] = PARTY[token] end
	local restoreUnits = H.strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local known = {}
	local function isKnown(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", isKnown)
	rawset(_G, "IsPlayerSpell", isKnown)
	rawset(_G, "UnitClass", function(unit)
		local class = env.classes[unit]
		if class then return class, class end
		return saved.UnitClass(unit)
	end)
	rawset(_G, "UnitPowerMax", function(unit, power)
		local class = env.classes[unit]
		if class == "WARRIOR" or class == "ROGUE" then return 0 end
		return saved.UnitPowerMax(unit, power)
	end)
	rawset(_G, "UnitInParty", function(unit)
		return type(unit) == "string" and unit:find("^party%d") ~= nil
	end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			local carrying = env.wears[unit]
			if unit == "player" and carrying == nil then return base.GetUnitAuraBySpellID(unit, spellId) end
			local source = carrying and carrying[spellId]
			if not source then return nil end
			return { spellId = spellId, expirationTime = Mock.now + 3600, duration = 3600,
				sourceUnit = type(source) == "string" and source or nil }
		end,
	}, { __index = base }))

	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		for _, key in ipairs({ "wisdom", "might", "kings" }) do
			for _, id in ipairs(ids(ns, key)) do known[id] = true end
		end
		H.freshPrompt(ns, scenario)
		ns.db.profile.sources.self = false
		ns.db.profile.sources.strangers = false
		ns.db.profile.sources.group = true
		if env.setup then env.setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.addon:Tick()
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	restoreUnits()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function offers(ns, env)
	Mock.advance(4)
	local byName = {}
	for _, entry in ipairs(ns.BuildQueue()) do byName[entry.name] = entry end
	local out = {}
	for token in pairs(env.classes) do
		local entry = byName[filed(token)]
		out[token] = entry and entry.buff and entry.buff.key or false
	end
	return out
end

for _, client in ipairs(CLIENTS) do
	local scenario = "hunt41-recent: " .. client .. ": Skip players another paladin has blessed holds for a Wisdom naming nobody"
	local env = { client = client, classes = { party1 = "WARRIOR", party2 = "WARRIOR", party3 = "WARRIOR" },
		setup = function(ns) ns.db.profile.buff.leaveBlessed = true end }
	session(scenario, env, function(ns)
		env.wears.party1 = { [ids(ns, "wisdom")[1]] = NOBODY }
		env.wears.party2 = { [ids(ns, "might")[1]] = NOBODY }
		local out = offers(ns, env)
		if ns.namesYourCasts then fail(scenario, "SKIPPED -- the client has named you already") return end
		if out.party3 ~= "kings" or out.party2 ~= false then
			fail(scenario, ("SKIPPED -- no blessing: %s, an unnamed Might: %s"):format(tostring(out.party3), tostring(out.party2)))
			return
		end
		if out.party1 ~= false then
			fail(scenario, "a warrior in a Wisdom naming nobody is offered " .. tostring(out.party1) .. " with the switch on")
		end
		-- The near misses: the same Wisdom once the client has named you, and with
		-- the switch off, where he is to be offered one (GitHub issue 157).
		ns.namesYourCasts = true
		out = offers(ns, env)
		if out.party1 ~= false then fail(scenario, "SKIPPED -- named, still offered " .. tostring(out.party1)) end
		ns.namesYourCasts = nil
		ns.db.profile.buff.leaveBlessed = false
		out = offers(ns, env)
		if out.party1 ~= "kings" then fail(scenario, "SKIPPED -- the switch off, offered " .. tostring(out.party1)) end
	end)
end
end

-- ------------------------------------------------------- mana gems
-- The session of conjuregem.lua.
do
local RUBY, CITRINE, JADE, AGATE, EMERALD = 10054, 10053, 3552, 759, 27101
local NAMES = {
	[10054] = "Conjure Mana Ruby", [10053] = "Conjure Mana Citrine", [3552] = "Conjure Mana Jade",
	[759] = "Conjure Mana Agate", [27101] = "Conjure Mana Emerald",
}
local GEM_RUBY, GEM_CITRINE, GEM_JADE, GEM_AGATE, GEM_EMERALD, GEM_MISTS = 8008, 8007, 5513, 5514, 22044, 36799
local ITEM_NAMES = {
	[8008] = "Mana Ruby", [8007] = "Mana Citrine", [5513] = "Mana Jade", [5514] = "Mana Agate",
	[22044] = "Mana Emerald", [36799] = "Mana Gem",
}

local function key(entry) return tostring(entry and entry.buff and entry.buff.key) end
local function macro(ns) return tostring(ns.Prompt:GetButton():GetAttribute("macrotext1")) end

local function mine(ns)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason == "self" then return entry end
	end
	return nil
end

local world
local TOUCHED = { "C_Spell", "C_Item", "IsSpellKnown", "IsPlayerSpell", "IsUsableSpell", "IsResting", "UnitLevel",
	"StaticPopup_Hide", "GetUnitSpeed", "IsFalling", "GetInventoryItemID" }

-- The bags changed: the count is read again.
local function restock(ns, bags)
	world.bags = bags
	ns.addon:BAG_UPDATE_DELAYED()
end

-- A mage on opts.flavour (Forever) who knows opts.known, with opts.bags,
-- standing still, level 60, in no city. opts.tick = false leaves the pick alone.
local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	Mock.class = "MAGE"
	world = { known = {}, bags = opts.bags or {}, speed = 0 }
	for _, id in ipairs(opts.known or { RUBY, CITRINE, JADE, AGATE }) do world.known[id] = true end
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local undo = strangers({})
	local ok, err = pcall(function()
		local function knows(id) return world.known[id] == true end
		rawset(_G, "IsSpellKnown", knows)
		rawset(_G, "IsPlayerSpell", knows)
		rawset(_G, "IsResting", function() return false end)
		local function usable() return true, false end
		rawset(_G, "IsUsableSpell", usable)
		rawset(_G, "C_Spell", nil)
		local spells = C_Spell
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return NAMES[id] or spells.GetSpellName(id) end,
			IsSpellUsable = usable,
		}, { __index = spells }))
		rawset(_G, "C_Item", nil)
		rawset(_G, "C_Item", {
			GetItemCount = function(id) return world.bags[id] or 0 end,
			GetItemNameByID = function(id) return ITEM_NAMES[id] end,
			RequestLoadItemDataByID = function() end,
			GetItemIconByID = function(id) return 7100000 + id end,
			GetItemInfoInstant = function(id) return id, "Miscellaneous", "", "", 7100000 + id, 15, 0 end,
		})
		rawset(_G, "GetInventoryItemID", function() return nil end)
		rawset(_G, "GetUnitSpeed", function() return world.speed end)
		rawset(_G, "IsFalling", function() return false end)
		rawset(_G, "UnitLevel", function() return 60 end)
		rawset(_G, "StaticPopup_Hide", function() end)
		local ns = load(scenario)
		if not ns then return end
		-- Ticked at login, as a player who wants it has (off by default).
		if opts.tick ~= false then ns.defaults.profile.ownBuffs.pick.makemanagem = "auto" end
		freshPrompt(ns, scenario)
		ns.db.profile.sources.self = true
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Press for the gem missing from `bags`, then let the spellbook change
-- (SPELLS_CHANGED, the event that runs the probe) before the gem is made.
local function pressed(scenario, client, bags, every, want)
	with(scenario, { flavour = client, bags = bags }, function(ns)
		local where = client .. ", " .. want .. " missing, every kind " .. (every and "on" or "off")
		ns.db.profile.ownBuffs.everyGem = every
		restock(ns, bags)
		local entry = mine(ns)
		if key(entry) ~= "conjuremanagem" then fail(scenario, "SKIPPED -- " .. where .. ", offered " .. key(entry)) return end
		ns.Prompt:ApplyTarget(entry)
		if not macro(ns):find("/cast Conjure Mana " .. want, 1, true) then
			fail(scenario, "SKIPPED -- " .. where .. ", the press is " .. macro(ns)) return
		end
		ns.MarkAttempted(ns.UnitFullName("player"), "conjuremanagem")
		if mine(ns) then fail(scenario, "SKIPPED -- " .. where .. ", no wait after the press") return end
		local before = ns.caps.own.conjuremanagem
		Mock.advance(1)
		ns.addon:SPELLS_CHANGED()
		-- One within five seconds of the last probe is put off to the fifth.
		if ns.caps.own.conjuremanagem == before then Mock.advance(5) end
		if ns.caps.own.conjuremanagem == before then fail(scenario, "SKIPPED -- " .. where .. ", no probe ran") return end
		entry = mine(ns)
		if entry then
			ns.Prompt:ApplyTarget(entry)
			fail(scenario, where .. ": after the probe, the wait still on, offered again: " .. macro(ns):gsub("\n", " / "))
		end
	end)
end

for _, client in ipairs({ "camelot", "vanilla", "tbc" }) do
	local scenario = "hunt41-recent: " .. client .. ": a probe does not end the wait after a press for a lesser mana gem"
	-- The near misses: the best gem missing, and the switch off.
	pressed(scenario, client, {}, true, "Ruby")
	pressed(scenario, client, {}, false, "Ruby")
	pressed(scenario, client, { [GEM_RUBY] = 1 }, true, "Citrine")
end
end
