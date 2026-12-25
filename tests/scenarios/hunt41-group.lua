-- Hunt 41, the group and the panel: who casts a group version when two Manners
-- users share, a Greater Blessing held back by somebody it cannot reach, a
-- share taken by a user who offers nothing there, a hello never said, a typed
-- place past the screen's edge, and a move left open by a profile change.
--
-- Every scenario name starts with "hunt41-group: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A mage's Arcane Intellect in every rank, Arcane Brilliance and its reagent.
local MAGE_SINGLE = { 10157, 10156, 1461, 1460, 1459 }
local BRILLIANCE, ARCANE_POWDER = 23028, 17020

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

-- The queue two seconds on, by the name each entry is filed under, and as a
-- sorted list of those names.
local function queue(ns, seconds)
	Mock.advance(seconds or 2)
	local byName, list = {}, {}
	for _, entry in ipairs(ns.BuildQueue()) do
		byName[entry.name] = entry
		list[#list + 1] = entry.name
	end
	table.sort(list)
	return byName, list
end

-- Two warrior cards, the buff prompt at 1000 + p.x, 400 + p.y once it sits on CENTER.
local function ready(scenario, opts)
	opts = opts or {}
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	if opts.forsaken then
		Mock.playerRace = "Scourge"
		Mock.knownSpells[7744] = true
	end
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	if opts.forsaken then ns.defaults.profile.prompt.breakFree = true end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local m = ns.db.profile.moments
	local pummel, bash
	if not opts.noCards then
		pummel, bash = ns.caps.moments.byKey["combat-interrupt-pummel"], ns.caps.moments.byKey["combat-interrupt-shield-bash"]
		if not (pummel and bash) then fail(scenario, "SKIPPED -- both interrupts were not learned") return nil end
		m[pummel.row.key], m[bash.row.key] = true, true
	end
	m.layout, m.places, m.promptX, m.promptY = "row", nil, nil, nil
	m.moveSnap, m.moveGrid = false, true
	local prompt, p = ns.Prompt:GetButton(), ns.db.profile.prompt
	prompt.GetCenter = function()
		if p.point == "CENTER" and p.relPoint == "CENTER" then return 1000 + p.x, 400 + p.y end
		return 600 + (opts.frac or 0), 100 + (opts.frac or 0)
	end
	ns.Moments:Refresh()
	if opts.noCards then return ns, nil, nil, p, prompt end
	return ns, ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot), p, prompt
end

local function done()
	rawset(_G, "GetCursorPosition", nil)
	Mock.modifiers = {}
	Mock.inCombat = false
	Mock.reset()
end

-- Where a card sits on the screen: the buff prompt's centre and the card's place from it.
local function onScreen(ns, slot)
	local cx, cy = ns.Moments.PromptCentre()
	return cx + slot.placedAt[1], cy + slot.placedAt[2]
end


-- ------------------------------------------------ who casts the group version
local function hasCast(q)
	for _, e in ipairs(q) do if e.groupCast then return e end end
	return nil
end
local function scan(ns, seconds) Mock.advance(seconds or 2) return ns.BuildQueue() end

-- Classic Era, a raid of ten with two paladins; Paul is the second of the order.
-- Somebody of Anna's half has waited a minute for Kings; then the warriors lose it.
for _, case in ipairs({
	{ label = "nobody waited", want = false },
	{ label = "a mage waited, whom a warriors' cast never covers", wait = 4, want = false },
	{ label = "a warrior waited", wait = 2, want = true },
}) do
	local scenario = "hunt41-group: the warriors' Greater Blessing left to another paladin (" .. case.label .. ")"
	local classes = { "PALADIN", "WARRIOR", "WARRIOR", "MAGE", "WARRIOR", "PALADIN", "WARRIOR", "WARRIOR", "WARRIOR", "PRIEST" }
	local chars, subs = {}, {}
	for i = 1, 10 do
		subs[i] = i <= 5 and 1 or 2
		chars[i] = { name = { "P" .. string.char(64 + i), "Stone" }, guid = ("Player-1-%08X"):format(i), class = classes[i], sub = subs[i] }
	end
	with(scenario, { chars = chars, raid = subs, viewer = 6, flavour = "vanilla", known = { 20217, 25898 },
		bags = { [21177] = 40 } }, function(ns, ctx)
		ns.db.profile.groupBuffs.use = true
		ns.Guard("probe", ns.ProbeCapabilities)
		hello(ns, chars[1], { keys = { kings = "group" } })
		for i = 1, 10 do ctx.held["raid" .. i] = { [25898] = true } end
		Mock.playerHeld = { [25898] = true }
		scan(ns)
		if case.wait then ctx.held["raid" .. case.wait] = nil end
		local q
		for _ = 1, 30 do q = scan(ns) end
		if case.wait and #q == 0 then fail(scenario, "SKIPPED -- the one who waited a minute is not offered") return end
		for _, i in ipairs({ 2, 3, 5, 7, 8, 9 }) do ctx.held["raid" .. i] = nil end
		Mock.advance(4)
		local cast = hasCast(scan(ns))
		if (cast ~= nil) ~= case.want then
			fail(scenario, cast and "the group cast is offered here too, beside the paladin whose it is"
				or "a warrior waited a minute and the group cast is still left to the other paladin")
		end
	end)
end

-- WoW Forever, two mages, the group version reaching the whole raid. One raider
-- has stood out of Bert's reach for a minute; then everybody loses the buff.
for _, case in ipairs({ { label = "nobody far off" }, { label = "one raider out of reach", far = 3 } }) do
	local scenario = "hunt41-group: one mage casts for the raid (" .. case.label .. ")"
	local chars, subs = raid(20, 5, 2)
	local known = {}
	for _, id in ipairs(MAGE_SINGLE) do known[#known + 1] = id end
	known[#known + 1] = BRILLIANCE
	local got = {}
	for _, viewer in ipairs({ 1, 6 }) do
		with(scenario, { chars = chars, raid = subs, viewer = viewer, known = known, bags = { [ARCANE_POWDER] = 20 } }, function(ns, ctx)
			hello(ns, chars[viewer == 1 and 6 or 1], { keys = { intellect = "group" } })
			for i = 1, 20 do ctx.held["raid" .. i] = { [10157] = true } end
			if case.far then
				ctx.held["raid" .. case.far] = nil
				Mock.rangeByUnit = { ["raid" .. case.far] = false }
			end
			for _ = 1, 30 do scan(ns) end
			for i = 1, 20 do ctx.held["raid" .. i] = nil end
			Mock.advance(4)
			got[viewer] = hasCast(scan(ns)) ~= nil
		end)
	end
	if not got[1] then fail(scenario, "the mage whose it is to cast is offered no group cast") end
	if got[6] then fail(scenario, "both mages are offered the group cast for the raid at once") end
end

-- Classic Era, a paladin: a fifth warrior wears the Kings you gave. In sight the
-- Greater Might would replace it and is kept back; out of sight nothing lands on him.
for _, case in ipairs({ { label = "in sight", want = false }, { label = "out of sight", gone = true, want = true } }) do
	local scenario = "hunt41-group: Greater Might with a warrior " .. case.label .. " wearing your Kings"
	local chars, subs = {}, {}
	for i = 1, 6 do
		subs[i] = i == 6 and 2 or 1
		chars[i] = { name = { "P" .. string.char(64 + i), "Stone" }, guid = ("Player-1-%08X"):format(i),
			class = i == 1 and "PALADIN" or "WARRIOR", sub = subs[i] }
	end
	local visible = rawget(_G, "UnitIsVisible")
	with(scenario, { chars = chars, raid = subs, flavour = "vanilla", known = { 25291, 25916, 20217 },
		bags = { [21177] = 40 } }, function(ns, ctx)
		ns.db.profile.groupBuffs.use = true
		ns.db.profile.buff.kingsFirst = false
		ns.Guard("probe", ns.ProbeCapabilities)
		ctx.held.raid6 = { [20217] = true }
		if case.gone then rawset(_G, "UnitIsVisible", function(unit) return unit ~= "raid6" end) end
		local cast = hasCast(scan(ns))
		if (cast ~= nil) ~= case.want then
			fail(scenario, cast and "a Greater Might is offered over your Kings"
				or "no Greater Might for four warriors, for one it cannot reach")
		end
	end)
	rawset(_G, "UnitIsVisible", visible)
end

-- ------------------------------------------------ a share nobody buffs
-- Bert has Offer nothing in dungeons and raids on. In a dungeon his Manners
-- offers him nobody, so nobody is left to him.
for _, quiet in ipairs({ false, true }) do
	local scenario = "hunt41-group: a dungeon shared with a user who offers there ("
		.. (quiet and "no: Offer nothing in dungeons and raids" or "yes") .. ")"
	local chars, text = party(), nil
	local inside = rawget(_G, "IsInInstance")
	rawset(_G, "IsInInstance", function() return true, "party" end)
	with(scenario, { chars = chars, viewer = 2 }, function(ns, ctx)
		ns.db.profile.filters.quietInInstances = quiet
		Mock.frameEvent("PLAYER_ENTERING_WORLD")
		for _ = 1, 5 do Mock.advance(1) ns.addon:Tick() end
		local _, list = queue(ns)
		if (#list == 0) ~= quiet then fail(scenario, "SKIPPED -- Bert's own prompt offers " .. #list) end
		for _, s in ipairs(ctx.sent) do if tostring(s[2]):sub(1, 3) == "H1;" then text = s[2] end end
	end)
	with(scenario, { chars = chars, viewer = 1 }, function(ns)
		if text then hello(ns, chars[2], { text = text }) end
		local byName = queue(ns)
		if (byName[filed(chars[4])] ~= nil) ~= quiet then
			fail(scenario, quiet and "Dain is left to Bert, whose Manners offers nobody here"
				or "Dain, in Bert's share, is offered to both")
		end
	end)
	rawset(_G, "IsInInstance", inside)
end

-- ------------------------------------------------ a hello never said
for _, how in ipairs({ "nothing", "sources.share", "sources.group", "enabled" }) do
	local scenario = "hunt41-group: hello is said once it is switched on in a standing group (" .. how .. " was off)"
	with(scenario, { chars = party() }, function(ns, ctx)
		local db = ns.db.profile
		local function set(on)
			if how == "enabled" then db.enabled = on
			elseif how ~= "nothing" then db.sources[how:match("%.(.+)")] = on end
		end
		local function said()
			local n = 0
			for _, s in ipairs(ctx.sent) do if tostring(s[2]):sub(1, 3) == "H1;" then n = n + 1 end end
			return n
		end
		set(false)
		Mock.frameEvent("PLAYER_ENTERING_WORLD")
		for _ = 1, 5 do Mock.advance(1) ns.addon:Tick() end
		if how ~= "nothing" and said() > 0 then fail(scenario, "a hello was said while it was off") end
		set(true)
		for _ = 1, 60 do Mock.advance(1) ns.addon:Tick() end
		if said() ~= 1 then fail(scenario, said() .. " hellos a minute after it was on") end
	end)
end

-- ------------------------------------------------ the move
-- The client keeps a clamped frame on the screen, whatever its point says.
local function clamped(prompt, p)
	prompt.GetCenter = function()
		if not (p.point == "CENTER" and p.relPoint == "CENTER") then return 600, 100 end
		local w, h = prompt:GetWidth() * p.scale, prompt:GetHeight() * p.scale
		return math.max(w / 2, math.min(2000 - w / 2, 1000 + p.x)), math.max(h / 2, math.min(800 - h / 2, 400 + p.y))
	end
end
for _, x in ipairs({ 300, 5000 }) do
	local scenario = "hunt41-group: X " .. x .. " typed for the buff prompt moves no combat card"
	local ns, a, _, p, prompt = ready(scenario)
	if ns then
		clamped(prompt, p)
		ns.PromptMove.Begin()
		local ax, ay = onScreen(ns, a)
		ns.Mover.OpenPanel(ns.PromptMove.Handle())
		local panel = ns.Mover.Panel()
		panel.x:SetText(tostring(x))
		panel.y:SetText("100")
		ns.Mover.ApplyPanel()
		local ax2, ay2 = onScreen(ns, a)
		if math.abs(ax2 - ax) > 1 or math.abs(ay2 - ay) > 1 then
			fail(scenario, ("the card went from %d, %d to %d, %d"):format(ax, ay, ax2, ay2))
		end
	end
	done()
end

for _, saved in ipairs({ true, false }) do
	local scenario = "hunt41-group: a profile changed " .. (saved and "after" or "during") .. " a move comes back locked"
	local ns = ready(scenario)
	if ns then
		local PM = ns.PromptMove
		PM.Begin()
		ns.Mover.Nudge(PM.Handle(), 10, 0)
		if saved then PM.Finish() end
		ns.db:SetProfile("Other")
		ns.addon:Tick()
		if PM.Active() then fail(scenario, "the move is still up on the other profile") end
		ns.db:SetProfile("Default")
		ns.addon:Tick()
		if ns.db.profile.prompt.locked ~= true or PM.Active() then
			fail(scenario, "back on the first profile the prompt is unlocked and casts nothing")
		end
	end
	done()
end
