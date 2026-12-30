-- Offer to under every buff (issue 148, asked for on Discord): a buff with no
-- rule of its own for who it goes to (Buffs.lua, meChoice, set by
-- ns.BuildBuffLookups) may be held to your group (My group: buff.groupHeld) or
-- to yourself (Only me: buff.meOnly). By default everybody is offered it.
--
-- Every scenario name starts with "offergroup:" so a mutation can name the one
-- that has to catch it.

local dir, H = ...
local fail, load = H.fail, H.load

local PARTY = { party1 = { "Gwen", "Hale" }, party2 = { "Bram", "Oake" } }
local STRANGER = { "Anna", "Aim" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "UnitClass" }

local function filed(pair)
	return Mock.surnames and (pair[1] .. " " .. pair[2]) or pair[1]
end

local function session(scenario, setup, body)
	Mock.reset()
	Mock.class = "DRUID"
	Mock.groupSize = 3
	local names = { nameplate1 = STRANGER }
	for token, pair in pairs(PARTY) do names[token] = pair end
	local restore = H.strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local motw = ns.FindBuff("DRUID", "motw")
		if not motw then return end
		local known = {}
		for _, id in ipairs(motw.ranks) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
		rawset(_G, "UnitClass", function(unit)
			if unit == "player" then return saved.UnitClass(unit) end
			return "Mage", "MAGE", 8
		end)
		rawset(_G, "UnitInParty", function(unit)
			return type(unit) == "string" and unit:find("^party%d") ~= nil
		end)
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.strangers, db.sources.group, db.sources.asked, db.sources.self = true, true, true, false
		if setup then setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function offers(ns)
	Mock.advance(4)
	local out = {}
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason ~= "self" then out[entry.name] = entry.buff and entry.buff.key end
	end
	return out
end

do
	local scenario = "offergroup: with nothing chosen, the party and a passer-by are offered Mark of the Wild"
	session(scenario, nil, function(ns)
		local out = offers(ns)
		for _, pair in ipairs({ PARTY.party1, PARTY.party2, STRANGER }) do
			if out[filed(pair)] ~= "motw" then
				fail(scenario, "SKIPPED -- " .. filed(pair) .. " was offered " .. tostring(out[filed(pair)]))
			end
		end
	end)
end

do
	local scenario = "offergroup: held to my group, the party is offered it and a passer-by is not"
	session(scenario, function(ns) ns.db.profile.buff.groupHeld = { motw = true } end, function(ns)
		local out = offers(ns)
		for _, pair in ipairs({ PARTY.party1, PARTY.party2 }) do
			if out[filed(pair)] ~= "motw" then
				fail(scenario, filed(pair) .. " of the party was offered " .. tostring(out[filed(pair)]))
			end
		end
		if out[filed(STRANGER)] then
			fail(scenario, "the passer-by was offered " .. tostring(out[filed(STRANGER)]))
		end
	end)
end

do
	local scenario = "offergroup: held to my group, a passer-by who asks for it by name is offered it"
	session(scenario, function(ns) ns.db.profile.buff.groupHeld = { motw = true } end, function(ns)
		local name = filed(STRANGER)
		ns.addon.CHAT_MSG_SAY(ns.addon, "CHAT_MSG_SAY", "motw pls", name, "Common", "", "", "", 0, 0, "", 0, 1,
			"Player-1-nameplate1")
		local out = offers(ns)
		if out[name] ~= "motw" then
			fail(scenario, "a passer-by who asked for Mark of the Wild was offered " .. tostring(out[name]))
		end
	end)
end

do
	local scenario = "offergroup: a favour must not hide an explicit request for a group buff"
	session(scenario, function(ns)
		ns.db.profile.buff.groupHeld.motw = true
		ns.db.profile.sources.owed = true
	end, function(ns)
		local name = filed(STRANGER)
		local function ask(text)
			ns.addon.CHAT_MSG_SAY(ns.addon, "CHAT_MSG_SAY", text, name, "Common", "", "", "", 0, 0, "", 0, 1,
				"Player-1-nameplate1")
		end
		ask("motw pls")
		if offers(ns)[name] ~= "motw" then return fail(scenario, "the named request never appeared") end
		H.owe(ns, name)
		if offers(ns)[name] ~= "motw" then fail(scenario, "giving a buff hid the named request") end
		ask("buff pls")
		if offers(ns)[name] then fail(scenario, "a general request bypassed My group") end
		ask("motw pls")
		ns.db.profile.sources.asked = false
		if offers(ns)[name] then fail(scenario, "a disabled request bypassed My group") end
	end)
end

do
	local scenario = "offergroup: held to me, nobody else is offered Mark of the Wild"
	session(scenario, function(ns) ns.db.profile.buff.meOnly = { motw = true } end, function(ns)
		local out = offers(ns)
		for _, pair in ipairs({ PARTY.party1, PARTY.party2, STRANGER }) do
			if out[filed(pair)] then
				fail(scenario, filed(pair) .. " was offered " .. tostring(out[filed(pair)]))
			end
		end
	end)
end

do
	local scenario = "offergroup: the choice is under a buff for anybody, and not under one with a rule of its own"
	session(scenario, nil, function(ns)
		local motw, thorns = ns.FindBuff("DRUID", "motw"), ns.FindBuff("DRUID", "thorns")
		if not motw.meChoice then fail(scenario, "Mark of the Wild has no Offer to") end
		if thorns and thorns.meChoice then fail(scenario, "Thorns, held to tanks by its own choice, has the plain one too") end
		for class, buffs in pairs(ns.BUFFS) do
			for _, buff in ipairs(buffs) do
				if buff.meChoice and (buff.tankChoice or buff.oneTarget or buff.partyOnly or buff.groupOnly
					or buff.membersOnly or buff.returnOnly) then
					fail(scenario, class .. "'s " .. tostring(buff.key) .. " goes to somebody by its own rule and has the choice")
				end
			end
		end
		if not H.findOption(ns.optionsTable, "me_motw") then fail(scenario, "no Offer to on Who to buff for Mark of the Wild") end
	end)
end

do
	local scenario = "offergroup: My group on Who to buff writes the group's set, and one of the three is kept"
	session(scenario, nil, function(ns)
		local option = H.findOption(ns.optionsTable, "me_motw")
		if not option then fail(scenario, "no Offer to for Mark of the Wild") return end
		local info = { "me_motw" }
		option.set(info, "group")
		local held = ns.db.profile.buff
		if not held.groupHeld.motw then fail(scenario, "My group wrote nothing") end
		if option.get(info) ~= "group" then fail(scenario, "it reads " .. tostring(option.get(info))) end
		option.set(info, "me")
		if held.groupHeld.motw ~= nil or not held.meOnly.motw then fail(scenario, "Only me left My group behind") end
		if option.get(info) ~= "me" then fail(scenario, "after Only me it reads " .. tostring(option.get(info))) end
		option.set(info, "all")
		if held.groupHeld.motw ~= nil or held.meOnly.motw ~= nil then fail(scenario, "Everyone left a key behind") end
		local values = option.values()
		if not (values.all and values.group and values.me) then fail(scenario, "one of the three choices is missing") end
	end)
end

do
	local scenario = "offergroup: the choice is drawn only under a buff that is learned and ticked"
	session(scenario, nil, function(ns)
		local option = H.findOption(ns.optionsTable, "me_motw")
		if not option then fail(scenario, "no Offer to for Mark of the Wild") return end
		if option.hidden() then fail(scenario, "hidden under a buff learned and ticked") end
		ns.db.profile.buff.skip.motw = true
		if not option.hidden() then fail(scenario, "drawn under a buff switched off") end
	end)
end

-- The two paths the walk does not take (Queue.lua): a passer-by remembered
-- after their token went, and a favour owed to somebody no token reaches.
-- Neither is of the group, so My group holds both.
do
	local scenario = "offergroup: My group holds a passer-by remembered before it was set"
	session(scenario, nil, function(ns)
		local name = filed(STRANGER)
		if offers(ns)[name] ~= "motw" then
			fail(scenario, "SKIPPED -- the passer-by is not offered Mark of the Wild to begin with")
			return
		end
		Mock.unitNames.nameplate1 = nil
		ns.nameplateUnits.nameplate1 = nil
		ns.db.profile.buff.groupHeld = { motw = true }
		local out = {}
		for _, entry in ipairs(ns.BuildQueue()) do out[entry.name] = entry.buff and entry.buff.key end
		if out[name] then fail(scenario, "a remembered passer-by was offered " .. tostring(out[name]) .. " with My group on") end
	end)
end

do
	local scenario = "offergroup: My group holds a favour owed to somebody out of sight"
	session(scenario, nil, function(ns)
		H.owe(ns, "Zed Gone")
		if offers(ns)["Zed Gone"] ~= "motw" then
			fail(scenario, "SKIPPED -- a favour owed out of sight is not offered Mark of the Wild")
			return
		end
		ns.db.profile.buff.groupHeld = { motw = true }
		if offers(ns)["Zed Gone"] then fail(scenario, "a favour owed out of sight was offered it with My group on") end
	end)
end

do
	local scenario = "offergroup: a choice other than Everyone lights the fold's dot"
	session(scenario, nil, function(ns)
		local UI = ns.WindowUI
		if not (UI and UI.Differs) then fail(scenario, "SKIPPED -- no options window to ask") return end
		if UI.Differs("who.me_motw") then fail(scenario, "lit with nothing chosen") end
		ns.db.profile.buff.groupHeld.motw = true
		if not UI.Differs("who.me_motw") then fail(scenario, "My group does not light it") end
		ns.db.profile.buff.groupHeld.motw = nil
		ns.db.profile.buff.meOnly.motw = true
		if not UI.Differs("who.me_motw") then fail(scenario, "Only me does not light it") end
	end)
end

-- A favour is promised only where the queue could return it: Offer to holds that too.
do
	local function said() return table.concat(Mock.printed, "\n") end
	local id = 7700
	for _, case in ipairs({
		{ "My group", function(b) b.groupHeld.motw = true end, false },
		{ "Only me", function(b) b.meOnly.motw = true end, nil },
		{ "Everyone", function() end, true },
	}) do
		local scenario = "offergroup: a passer-by's favour with the buff offered to " .. case[1]
		session(scenario, function(ns)
			local db = ns.db.profile
			db.verbose = true
			db.sources.strangers, db.sources.owed = false, true
			case[2](db.buff)
		end, function(ns)
			H.primeAuras(ns)
			id = id + 1
			H.favourFrom(ns, "nameplate1", 1459, id)
			local anna = filed(STRANGER)
			local text, on = said(), offers(ns)[anna]
			local promised = text:find("is on the prompt", 1, true) ~= nil
			if not text:find(STRANGER[1], 1, true) then fail(scenario, "SKIPPED -- no line about it: " .. text) return end
			if promised ~= (on ~= nil) then
				fail(scenario, ("the line says |%s|, the prompt offers %s"):format(text, tostring(on)))
			end
			if case[3] == true and not on then fail(scenario, "SKIPPED -- nothing goes back with no hold at all") end
			-- Kept for if they join, or never owed at all.
			if case[3] == false and ns.owed[anna] == nil then fail(scenario, "a favour they could have back in your group is not kept") end
			if case[3] == nil then
				if ns.owed[anna] ~= nil then fail(scenario, "a favour nothing may return is kept as owed") end
				if not text:find("\"Offer it to\"", 1, true) then fail(scenario, "it does not say what holds the buff: " .. text) end
				local rows = ns.db.char.ledger and ns.db.char.ledger.entries or {}
				local row = rows[#rows]
				if not (row and row.why == "held") then fail(scenario, "the ledger says it was " .. tostring(row and row.why)) end
			end
		end)
	end
	-- "Also offer it to my target" frees the buff from Offer to for your target: the
	-- favour they did you is returned as before.
	local scenario = "offergroup: your target's favour, with the buff also offered to your target"
	for _, targeted in ipairs({ true, false }) do
		session(scenario, function(ns)
			local db, motw = ns.db.profile, ns.FindBuff("DRUID", "motw")
			motw.tankChoice = true
			db.buff.tanksOnly.motw, db.buff.toTarget.motw = true, true
			db.verbose, db.sources.strangers, db.sources.owed = true, false, true
		end, function(ns)
			if targeted then Mock.unitNames.target = STRANGER end
			H.primeAuras(ns)
			id = id + 1
			H.favourFrom(ns, "nameplate1", 1459, id)
			local owed = ns.owed[filed(STRANGER)] ~= nil
			if owed ~= targeted then
				fail(scenario, (targeted and "your target's favour is let go: " or "somebody you do not target is owed: ") .. said())
			end
		end)
	end
end
