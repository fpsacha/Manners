-- Hunt 41, the second review: what the later fixes left out or undid. A request
-- by name against a paladin's other blessing, a favour owed with no token, a
-- number typed after an arrow key, and a share of short buffs held back.
--
-- Every scenario name starts with "hunt41-review2: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local strangers, freshPrompt = H.strangers, H.freshPrompt

local PARTY = {
	party1 = { "Gwen", "Hale" },
	party2 = { "Bram", "Oake" },
	party3 = { "Cora", "Vell" },
	nameplate1 = { "Anna", "Aim" },
}

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitInParty", "C_UnitAuras" }

local function filed(token)
	local name = PARTY[token]
	return Mock.surnames and (name[1] .. " " .. name[2]) or name[1]
end

-- One session on env.client as env.class knowing env.known (spell ids), with
-- the party above (party2 the tank unless env.roles says otherwise) and a
-- passer-by on nameplate1. env.wears is token -> { [id] = { left, source } }:
-- what each one carries, the player under "player", and the token the aura
-- names as its caster (nil for nobody). env.classes is token -> class.
local function session(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.client)
	Mock.class = env.class
	Mock.groupSize = 4
	Mock.roles = env.roles or { party2 = "TANK" }
	env.wears = env.wears or {}
	local restoreUnits = H.strangers(PARTY)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local known = {}
	for _, id in ipairs(env.known) do known[id] = true end
	local function isKnown(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", isKnown)
	rawset(_G, "IsPlayerSpell", isKnown)
	rawset(_G, "UnitClass", function(unit)
		local class = env.classes and env.classes[unit]
		if class then return class, class end
		return saved.UnitClass(unit)
	end)
	rawset(_G, "UnitInParty", function(unit)
		return type(unit) == "string" and unit:find("^party%d") ~= nil
	end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			local worn = env.wears[unit] and env.wears[unit][spellId]
			if not worn then return nil end
			return { spellId = spellId, expirationTime = Mock.now + (worn.left or 3000), duration = worn.length,
				sourceUnit = worn.source }
		end,
	}, { __index = base }))

	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		if ns.Flavour.flavour ~= env.client then
			fail(scenario, "SKIPPED -- the mock is " .. tostring(ns.Flavour.flavour) .. ", not " .. env.client)
			return
		end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.self = false
		db.sources.strangers = true
		db.sources.group = true
		db.sources.asked = true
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

-- ------------------------------------------------- requests, a paladin's
local function say(ns, token, text)
	ns.addon.CHAT_MSG_PARTY(ns.addon, "CHAT_MSG_PARTY", text, filed(token), "Common", "", "", "", 0, 0, "", 0, 1,
		"Player-1-" .. token)
end

local function offered(ns, token)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == filed(token) then return entry end
	end
	return nil
end

local function rankOf(client, class, key)
	Mock.reset()
	Mock.setFlavour(client)
	local ns = load("hunt41-review2: reading ids")
	local buff = ns and ns.FindBuff(class, key)
	return buff and buff.ranks[1]
end

-- Gwen, a warrior in the party, is offered `entry`, presses it, and wears it.
local function give(ns, scenario, wears, entry, id)
	if not H.pressAndSend(ns, entry, id) then
		fail(scenario, "SKIPPED -- the press of " .. entry.buff.key .. " cast nothing")
		return false
	end
	wears.party1 = wears.party1 or {}
	wears.party1[id] = { source = "player", left = 290, length = 300 }
	ns.ForgetAuraCache()
	Mock.advance(13)
	ns.addon:Tick()
	return true
end


local CLASSES = { party1 = "WARRIOR", party2 = "WARRIOR", party3 = "ROGUE", nameplate1 = "PRIEST" }

local function named(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then return entry end
	end
	return nil
end

for _, client in ipairs({ "camelot", "vanilla", "tbc", "mists" }) do
	local MIGHT, KINGS = rankOf(client, "PALADIN", "might"), rankOf(client, "PALADIN", "kings")
	local function paladin(scenario, body)
		local wears = {}
		session(scenario, { client = client, class = "PALADIN", known = { MIGHT, KINGS }, wears = wears, classes = CLASSES,
			setup = function(ns) ns.db.profile.buff.kingsFirst = true end }, function(ns) body(ns, wears) end)
	end

	-- The prompt stands on Kings (a fight holds it, or the scan is still to
	-- come) as Gwen asks for Might by name: Kings answers nothing she asked for.
	for _, text in ipairs({ "might pls", "kings or might pls" }) do
		local kept = text == "might pls"
		local scenario = ("hunt41-review2: %s: Kings pressed over \"%s\" %s"):format(client, text,
			kept and "leaves the request standing" or "answers it")
		paladin(scenario, function(ns, wears)
			local entry = offered(ns, "party1")
			if not entry or entry.buff.key ~= "kings" then fail(scenario, "SKIPPED -- Kings is not on the prompt") return end
			say(ns, "party1", text)
			if not ns.StillAsked(filed("party1"), "might", GetTime()) then fail(scenario, "SKIPPED -- nothing was asked") return end
			if not give(ns, scenario, wears, entry, KINGS) then return end
			local after = offered(ns, "party1")
			if ((after and after.buff.key) == "might") ~= kept then
				fail(scenario, "she is offered " .. tostring(after and after.buff.key))
			end
		end)
	end

	-- Somebody who buffed you and shows no token: the ordinary passer-by.
	do
		local scenario = "hunt41-review2: " .. client .. ": a favour owed to somebody out of sight goes back with the blessing they whisper for"
		paladin(scenario, function(ns)
			local name = Mock.surnames and "Zed Far" or "Zed"
			H.owe(ns, name)
			ns.owed[name].class = "WARRIOR"
			local before = named(ns, name)
			if not before or before.buff.key ~= "kings" then fail(scenario, "SKIPPED -- unasked they are not offered Kings") return end
			ns.addon.CHAT_MSG_WHISPER(ns.addon, "CHAT_MSG_WHISPER", "might pls", name, "Common", "", "", "", 0, 0, "", 0, 1,
				"Player-1-zed")
			if not ns.StillAsked(name, "might", GetTime()) then fail(scenario, "SKIPPED -- nothing was asked") return end
			local entry = named(ns, name)
			if not entry or entry.buff.key ~= "might" then
				fail(scenario, "they whispered for might and are offered " .. tostring(entry and entry.buff.key))
			end
		end)
	end

	-- Might is not offered to a priest unasked, so it must not be all that is
	-- remembered to give one back.
	for _, asks in ipairs({ false, true }) do
		local scenario = ("hunt41-review2: %s: a priest you owe%s stays on the prompt once the nameplate goes"):format(client,
			asks and ", who asked for Might," or "")
		paladin(scenario, function(ns)
			local name = filed("nameplate1")
			H.owe(ns, name)
			ns.owed[name].class = "PRIEST"
			if asks then say(ns, "nameplate1", "might pls") end
			local entry = named(ns, name)
			if not entry then fail(scenario, "SKIPPED -- the priest is not offered with the nameplate up") return end
			local plate = ns.nameplateUnits.nameplate1
			ns.nameplateUnits.nameplate1 = nil
			local after = named(ns, name)
			if not after then fail(scenario, "offered " .. entry.buff.key .. " a scan ago, and nothing now; still owed") end
			ns.nameplateUnits.nameplate1 = plate
		end)
	end
end

-- ------------------------------------------------ the options window's number
do
	local function with(scenario, page, body)
		Mock.reset()
		Mock.class = "MAGE"
		local ok, err = pcall(function()
			local ns = load(scenario)
			if not ns then return end
			drive(scenario, ns)
			ns.Prompt:ExitTest()
			ns.SetMenuView("full")
			ns.OpenOptions(page, true)
			ns.Prompt:ExitTest()
			body(ns, ns.WindowUI, ns.WindowWidgets)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	local function rowOf(scenario, UI, path)
		UI.Reveal(path)
		local row = UI.RowFor(path)
		if not (row and UI.RowShown(path)) then
			fail(scenario, "SKIPPED -- " .. path .. " is not on its page")
			return nil
		end
		return row
	end

	-- What a hand on the keyboard leaves in a box, told as the client tells it.
	local function typed(box, text)
		Mock.type(box, text)
	end
	local scenario = "hunt41-review2: a number typed after the arrow key is kept, the one the box began with too"
	with(scenario, "position", function(ns, UI)
		local P = ns.db.profile.prompt
		P.x = 5
		UI.Refresh()
		local row = rowOf(scenario, UI, "advanced.x")
		if not row then return end
		for _, text in ipairs({ "9", "5" }) do
			P.x = 5
			UI.Refresh()
			row.box:SetFocus()
			row.box:GetScript("OnArrowPressed")(row.box, "UP")
			if P.x ~= 6 then fail(scenario, "SKIPPED -- the arrow key does not nudge") return end
			typed(row.box, text)
			row.box:GetScript("OnEnterPressed")(row.box)
			if P.x ~= tonumber(text) then fail(scenario, text .. " typed, Enter pressed, and X stays " .. tostring(P.x)) end
		end
	end)
end

-- ------------------------------------------------ a share of a short buff
-- Bert holds short buffs back in cities and inns, his Intellect among them.
do
	-- One party of five: two mages with Manners, three others. The GUIDs are what
	-- every side sorts by, so Anna is first of the users everywhere.
	local function party()
		return {
			{ name = { "Anna", "Aim" }, guid = "Player-1-0000000A", class = "MAGE" },
			{ name = { "Bert", "Beside" }, guid = "Player-1-0000000B", class = "MAGE" },
			{ name = { "Cora", "Vell" }, guid = "Player-1-0000000C", class = "PRIEST" },
			{ name = { "Dain", "Moor" }, guid = "Player-1-0000000D", class = "WARLOCK" },
			{ name = { "Edda", "Pike" }, guid = "Player-1-0000000E", class = "DRUID" },
		}
	end

	-- The name somebody is filed under: with a surname on Forever.
	local function filed(char)
		local pair = char.name
		return Mock.surnames and pair[2] and (pair[1] .. " " .. pair[2]) or pair[1]
	end

	local TOUCHED = { "UnitGUID", "UnitClass", "UnitIsDeadOrGhost", "UnitIsConnected", "UnitInParty",
		"IsSpellKnown", "IsPlayerSpell", "GetItemCount", "GetItemInfo", "C_ChatInfo", "C_UnitAuras" }

	-- One session: `env.chars` as `env.chars[env.viewer]` sees them.
	--   env.raid      the subgroup of each, by index: a raid in place of the party
	--   env.flavour   the client (Forever when nil)
	--   env.known     spell ids known (the mock's own when nil)
	--   env.bags      item counts by id
	--   env.chat      false for a client with no C_ChatInfo at all
	-- body(ns, ctx): ctx.sent is every addon message the client was handed,
	-- ctx.send what it answers (0, Success), ctx.lockdown the chat lockdown,
	-- ctx.held[unit] = { [spell id] = true } what a unit wears, ctx.names the
	-- units that exist, by token.
	local function with(scenario, env, body)
		Mock.reset()
		if env.flavour then Mock.setFlavour(env.flavour) end
		local chars = env.chars
		local viewer = chars[env.viewer or 1]
		Mock.class = viewer.class
		Mock.playerName = viewer.name
		local names = {}
		if env.raid then
			Mock.raid = { size = #chars, player = env.viewer or 1, subgroups = env.raid }
			for i, char in ipairs(chars) do names["raid" .. i] = char.name end
		else
			Mock.groupSize = #chars
			local n = 0
			for i, char in ipairs(chars) do
				if i ~= (env.viewer or 1) then
					n = n + 1
					names["party" .. n] = char.name
				end
			end
		end
		local restore = H.strangers(names)
		local saved = {}
		for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
		local ctx = { sent = {}, registered = {}, send = 0, lockdown = false, held = {}, names = names, viewer = viewer }

		-- Whoever a token names, by the name the mock gives it.
		local function who(unit)
			if unit == "player" then return viewer end
			local pair = Mock.unitNames and Mock.unitNames[unit]
			if not pair then return nil end
			for _, char in ipairs(chars) do
				if char.name[1] == pair[1] then return char end
			end
			return nil
		end
		ctx.who = who
		rawset(_G, "UnitGUID", function(unit)
			local char = who(unit)
			-- ctx.withheld: the client keeps everybody else's GUID to itself.
			if char and ctx.withheld and unit ~= "player" then return Mock.SECRET end
			if char then return char.guid end
			return saved.UnitGUID(unit)
		end)
		rawset(_G, "UnitClass", function(unit)
			local char = unit ~= "player" and who(unit)
			if char then return char.class, char.class end
			return saved.UnitClass(unit)
		end)
		rawset(_G, "UnitIsDeadOrGhost", function(unit)
			local char = unit ~= "player" and who(unit)
			if char and char.dead then return true end
			return saved.UnitIsDeadOrGhost(unit)
		end)
		rawset(_G, "UnitIsConnected", function(unit)
			local char = unit ~= "player" and who(unit)
			if char and char.offline then return false end
			return true
		end)
		if not env.raid then
			-- Only the party's tokens, and whoever you point at who is one of it.
			rawset(_G, "UnitInParty", function(unit)
				return type(unit) == "string" and (unit:find("^party%d") ~= nil or (unit ~= "player" and who(unit) ~= nil))
			end)
		end
		if env.known then
			local known = {}
			for _, id in ipairs(env.known) do known[id] = true end
			rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
			rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
		end
		if env.bags then
			rawset(_G, "GetItemCount", function(id) return env.bags[id] or 0 end)
			rawset(_G, "GetItemInfo", function(id) return env.bags[id] and "Arcane Powder" or nil end)
		end
		local base = C_UnitAuras
		rawset(_G, "C_UnitAuras", setmetatable({
			GetUnitAuraBySpellID = function(unit, spellId)
				if unit == "player" then return base.GetUnitAuraBySpellID(unit, spellId) end
				local wears = ctx.held[unit]
				if not (wears and wears[spellId]) then return nil end
				return { spellId = spellId, expirationTime = Mock.now + 3600, duration = 3600, sourceUnit = "player" }
			end,
		}, { __index = base }))
		if env.chat ~= false then
			rawset(_G, "C_ChatInfo", {
				SendAddonMessage = function(...)
					ctx.sent[#ctx.sent + 1] = { n = select("#", ...), ... }
					return ctx.send
				end,
				RegisterAddonMessagePrefix = function(prefix)
					ctx.registered[#ctx.registered + 1] = prefix
					return 0
				end,
				InChatMessagingLockdown = function() return ctx.lockdown end,
			})
		end

		local ok, err = pcall(function()
			local ns = load(scenario)
			if not ns then return end
			H.freshPrompt(ns, scenario)
			local sources = ns.db.profile.sources
			sources.group, sources.strangers, sources.self = true, false, false
			ns.Guard("probe", ns.ProbeCapabilities)
			body(ns, ctx)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
		restore()
		for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	-- A hello from `char`, as their Manners would word it (Share.Text), heard on
	-- the group's channel. `said` changes what it says: keys, on, groups, guid,
	-- ask, and `channel`, `sender` and `text` for one that is not what it seems.
	local function hello(ns, char, said)
		said = said or {}
		local text = said.text or ns.Share.Text({
			class = said.class or char.class, on = said.on ~= false, groups = said.groups or 255,
			guid = said.guid or char.guid, keys = said.keys or { intellect = "single" },
		}, said.ask)
		ns.addon:CHAT_MSG_ADDON("CHAT_MSG_ADDON", "Manners", text, said.channel or (Mock.raid and "RAID" or "PARTY"),
			said.sender or filed(char), "", 0, 0, "", 0)
	end
	-- A raid of `size` in subgroups of `per`: the first of each subgroup of the
	-- first `users` subgroups a mage, the rest priests.
	local function raid(size, per, users)
		local chars, subgroups = {}, {}
		for i = 1, size do
			local sub = math.ceil(i / per)
			local first = (i - 1) % per == 0
			chars[i] = {
				name = { ("R%s"):format(string.char(64 + i)), "Stone" },
				guid = ("Player-1-%08X"):format(i),
				class = (first and sub <= users) and "MAGE" or "PRIEST",
				sub = sub,
			}
			subgroups[i] = sub
		end
		return chars, subgroups
	end

	for _, short in ipairs({ false, true }) do
		local scenario = "hunt41-review2: an inn shared with a user who "
			.. (short and "holds short buffs back there" or "offers there")
		local chars, text = party(), nil
		local resting = rawget(_G, "IsResting")
		rawset(_G, "IsResting", function() return true end)
		with(scenario, { chars = chars, viewer = 2 }, function(ns, ctx)
			ns.db.profile.filters.quietShortInTowns, ns.db.profile.filters.quietShortMinutes = short, 60
			Mock.frameEvent("PLAYER_ENTERING_WORLD")
			for _ = 1, 5 do Mock.advance(1) ns.addon:Tick() end
			Mock.advance(2)
			if (#ns.BuildQueue() == 0) ~= short then fail(scenario, "SKIPPED -- Bert's own prompt offers " .. #ns.BuildQueue()) end
			for _, s in ipairs(ctx.sent) do if tostring(s[2]):sub(1, 3) == "H1;" then text = s[2] end end
		end)
		with(scenario, { chars = chars, viewer = 1 }, function(ns)
			if text then hello(ns, chars[2], { text = text }) end
			Mock.advance(2)
			local dain = false
			for _, entry in ipairs(ns.BuildQueue()) do dain = dain or entry.name == filed(chars[4]) end
			-- On Mists and retail a cast lands on the whole party, and nobody is split.
			if ns.WIDE_CASTS then return end
			if dain ~= short then
				fail(scenario, short and "Dain is left to Bert, whose Manners offers nobody Intellect here"
					or "Dain, in Bert's share, is offered to both")
			end
		end)
		rawset(_G, "IsResting", resting)
	end

	-- Where a buff lands on the whole raid, your own is the other user's to cast
	-- too, and yours again once it has waited Share.GRACE: that question has no unit.
	for _, client in ipairs({ "mists", "mainline" }) do
		for _, how in ipairs({ "party", "raid" }) do
			local scenario = ("hunt41-review2: %s: your own buff left to another user in a %s comes back to you"):format(client, how)
			local chars, subs = party(), nil
			if how == "raid" then chars, subs = raid(10, 5, 2) end
			local viewer = how == "raid" and 6 or 2
			with(scenario, { flavour = client, chars = chars, raid = subs, viewer = viewer }, function(ns)
				if not ns.WIDE_CASTS then fail(scenario, "SKIPPED -- no wide casts") return end
				rawset(_G, "C_UnitAuras", setmetatable({ GetAuraDataByIndex = function() return nil end,
					GetPlayerAuraBySpellID = function() return nil end, GetUnitAuraBySpellID = function() return nil end },
					{ __index = C_UnitAuras }))
				ns.db.profile.sources.self = true
				ns.db.profile.sources.group = true
				hello(ns, chars[1])
				local me, held, back = ns.UnitFullName("player"), false, false
				for second = 1, ns.Share.GRACE + 10 do
					Mock.advance(1)
					ns.ForgetAuraCache()
					hello(ns, chars[1])
					local ok, queue = pcall(ns.BuildQueue)
					if not ok then
						fail(scenario, ("the scan threw after %d seconds: %s"):format(second, tostring(queue)))
						return
					end
					local mine = false
					for _, entry in ipairs(queue) do mine = mine or entry.name == me end
					if not mine and second < 10 then held = true end
					back = mine
				end
				if not held then fail(scenario, "SKIPPED -- your own was never left to the other user") return end
				if not back then fail(scenario, "nobody cast it, and it never came back") end
			end)
		end
	end
end

-- ------------------------------------------------ why the prompt is empty
-- Short buffs held back in an inn hold no cure back, and the launcher said that
-- nothing is offered there.
do
	local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "UnitInRaid", "C_UnitAuras", "IsResting", "IsInInstance",
		"UnitPower", "UnitPowerMax", "UnitIsDeadOrGhost", "GetCVar", "C_Spell", "GetItemCount", "UnitClass", "UnitGUID",
		"MenuUtil" }

	local function filed(first, last) return Mock.surnames and (first .. " " .. last) or first end

	-- One session: Gwen and Hugo in your party, Otto a passer-by. `w` is where the
	-- game says you are and what stands: resting, kind (of instance), mana (of
	-- 1000), poisoned and dead by unit token.
	local function with(scenario, class, known, body, opts)
		opts = opts or {}
		Mock.reset()
		if opts.flavour then Mock.setFlavour(opts.flavour) end
		Mock.class, Mock.groupSize = class, 3
		local restore = strangers(opts.names or { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" },
			nameplate1 = { "Otto", "Oak" } })
		local saved = {}
		for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
		local w = { mana = 1000, poisoned = {}, dead = {}, known = {} }
		for _, id in ipairs(known) do w.known[id] = true end
		local ok, err = pcall(function()
			local function set(name, fn) rawset(_G, name, fn) end
			set("IsSpellKnown", function(id) return w.known[id] == true end)
			set("IsPlayerSpell", function(id) return w.known[id] == true end)
			set("UnitInParty", function(u) return type(u) == "string" and u:find("^party%d+$") ~= nil end)
			set("IsResting", function() return w.resting == true end)
			set("IsInInstance", function() return w.kind ~= nil, w.kind or "none" end)
			set("UnitPower", function(u) return u == "player" and w.mana or 1000 end)
			set("UnitPowerMax", function() return 1000 end)
			set("UnitIsDeadOrGhost", function(u) return w.dead[u] == true end)
			set("GetCVar", function() return "1" end)
			local base = C_UnitAuras
			set("C_UnitAuras", setmetatable({
				GetAuraDataByIndex = function(unit, index, filter)
					if filter ~= "HARMFUL" then return base.GetAuraDataByIndex(unit, index, filter) end
					if index ~= 1 or not w.poisoned[unit] then return nil end
					return { name = "Poison thing", spellId = 90000, dispelName = "Poison", expirationTime = Mock.now + 600,
						duration = 600, isHarmful = true, auraInstanceID = 9001 }
				end,
			}, { __index = base }))
			local ns = load(scenario)
			if not ns then return end
			freshPrompt(ns, scenario)
			ns.Guard("probe", ns.ProbeCapabilities)
			body(ns, w)
			pcall(ns.CloseOptions)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
		restore()
		for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	local function offered(ns)
		Mock.advance(4)
		local out = {}
		for _, entry in ipairs(ns.BuildQueue()) do out[entry.name] = entry end
		return out
	end

	local function names(out)
		local list = {}
		for name in pairs(out) do list[#list + 1] = name end
		table.sort(list)
		return #list > 0 and table.concat(list, ", ") or "nobody"
	end

	local function shown(ns, key)
		local option = H.findOption(ns.optionsTable, key)
		if not option then return false end
		local hidden, disabled = option.hidden, option.disabled
		if type(hidden) == "function" then hidden = hidden({ key }) end
		if type(disabled) == "function" then disabled = disabled({ key }) end
		return not hidden and not disabled
	end

	local scenario = "hunt41-review2: with short buffs held back in an inn, nobody is told that nothing is offered over a cure that is"
	with(scenario, "DRUID", { 1126, 8946, 467 }, function(ns, w)
		local p = ns.db.profile
		p.sources.cures, w.poisoned.party1 = true, true
		-- The spell ids are the classic clients' and Forever's.
		if ns.Flavour.flavour == "mists" or ns.Flavour.flavour == "mainline" then return end
		rawset(_G, "IsResting", function() return true end)
		p.filters.quietShortInTowns, p.filters.quietShortMinutes = true, 60
		Mock.advance(3)
		local gwen = filed("Gwen", "Hale")
		if not offered(ns)[gwen] then fail(scenario, "SKIPPED -- the poisoned member is offered no cure") return end
		local _, line = ns.LauncherState()
		local nothing = ns.L["Nothing is offered %s but to your target or focus: %s (%s)."]:match("^(.-)%%s")
		if line:find(nothing, 1, true) then fail(scenario, "Gwen is on the prompt, and the launcher says " .. line) end
	end)
end
