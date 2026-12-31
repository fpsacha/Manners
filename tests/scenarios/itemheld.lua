-- A consumable the game will not take (GitHub issue 166): one refused on you is
-- held off you, from the consumables button as from the prompt (Queue.lua,
-- ns.NoteItemRefusal; Modules/MyBuffs/Supplies.lua), and a weaker elixir under a
-- stronger one of its kind is not offered at all (Core.lua, ns.CoveredBy; the
-- strengths are Consumables.lua's `gives`).
--
-- Every scenario name starts with "itemheld:" so the mutations in
-- tests/mutations/itemheld.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load

local BOUNCED = "A more powerful spell is already active"
local MOVING = "Can't do that while moving"
-- Items and the spell each use casts, the same on Forever and Classic Era.
local MINOR_TROLL, LESSER_TROLL = 3382, 3388
local TROLL_AURA = { [3382] = 3219, [3388] = 3222 }
local FORT, STRENGTH = 2458, 2454
local AGILITY, MONGOOSE = 9187, 13452
local AGILITY_AURA, MONGOOSE_AURA = 11334, 17538
local SPIRIT_SCROLL_AURA, SPIRIT, SPIRIT_AURA = 12177, 250345, 1250976
local DIVINE_SPIRIT = 14752
local USE = { [3382] = 3219, [3388] = 3222, [2458] = 2378, [2454] = 2367 }

local world
local TOUCHED = { "C_Item", "C_UnitAuras", "UnitLevel", "IsMounted", "IsResting", "IsInInstance", "CreateFrame",
	"SPELL_FAILED_AURA_BOUNCED", "SPELL_FAILED_MOVING" }

local function aura(id)
	local expires = world.auras[id]
	if world.hidden or world.hide[id] then return Mock.secretOf("table") end
	if expires == nil or expires <= GetTime() then return nil end
	return { spellId = id, name = "Aura " .. id, expirationTime = expires, duration = world.length[id] or 3600,
		sourceUnit = "player" }
end

local function install()
	rawset(_G, "C_Item", {
		GetItemCount = function(id) return world.bags[id] or 0 end,
		GetItemNameByID = function(id) return "Item " .. id end,
		RequestLoadItemDataByID = function() end,
		GetItemIconByID = function(id) return 7100000 + id end,
		GetItemInfoInstant = function(id) return id, "Consumable", "", "", 7100000 + id, 0, 2 end,
	})
	rawset(_G, "UnitLevel", function() return 60 end)
	rawset(_G, "IsMounted", function() return false end)
	rawset(_G, "IsResting", function() return false end)
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "SPELL_FAILED_AURA_BOUNCED", BOUNCED)
	rawset(_G, "SPELL_FAILED_MOVING", MOVING)
	rawset(_G, "C_UnitAuras", nil)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, id)
			if unit ~= "player" then return nil end
			return aura(id)
		end,
		GetAuraDataByIndex = function(unit, index)
			if unit ~= "player" then return nil end
			if world.hidden then return Mock.secretOf("table") end
			local ids = {}
			for id, expires in pairs(world.auras) do if expires > GetTime() then ids[#ids + 1] = id end end
			table.sort(ids)
			return ids[index] and aura(ids[index]) or nil
		end,
		GetAuraDataBySpellName = function() return nil end,
	}, { __index = base }))
end

-- A session with `bags` (item ids), `ticks` kept up and, with `apart`, the
-- consumables button. `cast(event, guid, spell)` is what the game sends it.
local function with(name, client, opts, body)
	local scenario = "itemheld: " .. client .. ": " .. name
	Mock.reset()
	Mock.setFlavour(client)
	Mock.class = "PALADIN"
	world = { bags = {}, auras = {}, length = {}, hide = {} }
	for _, item in ipairs(opts.bags) do world.bags[item] = 5 end
	local saved = {}
	for _, key in ipairs(TOUCHED) do saved[key] = rawget(_G, key) end
	local undo = H.strangers({})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		install()
		Mock.playerHeld = {}
		H.freshPrompt(ns, scenario)
		Mock.playerHeld = {}
		local own = ns.db.profile.ownBuffs
		ns.db.profile.sources.self = true
		own.inCities = true
		own.pick[opts.family or "elixir"] = opts.pick or "auto"
		for _, item in ipairs(opts.ticks or {}) do own.elixirKeep["elixir" .. item] = true end
		ns.ForgetScrolls()
		ns.addon:BAG_UPDATE_DELAYED()
		Mock.advance(20)
		local made, make = {}, CreateFrame
		if opts.apart then
			own.apart = true
			rawset(_G, "CreateFrame", function(...)
				local frame = make(...)
				made[#made + 1] = frame
				return frame
			end)
			ns.Supplies:Refresh()
			rawset(_G, "CreateFrame", make)
		end
		local t = {}
		function t.no(reason) fail(scenario, reason) end
		function t.offers()
			local spell = ns.OwnVerdict(ns.FindOwnFamily(opts.family or "elixir"),
				{ name = ns.UnitFullName("player"), now = GetTime(), whenBuffed = "skip", refreshUnder = 300 })
			return spell and spell.item or "none"
		end
		-- Your auras, as the game announces a change of them.
		function t.wear(auras)
			for id, left in pairs(auras) do world.auras[id] = left and GetTime() + left or nil end
			ns.addon:UNIT_AURA("UNIT_AURA", "player", nil)
			Mock.advance(0.5)
		end
		function t.cast(event, guid, spell)
			for _, frame in ipairs(made) do Mock.deliver(frame, "UNIT_SPELLCAST_" .. event, "player", guid, spell) end
		end
		function t.shown()
			ns.Supplies:Refresh()
			local now = ns.Supplies:Current()
			return now and now.buff.item or "none"
		end
		-- A press on the button; `ends` is FAILED, SUCCEEDED or nil for no word.
		local n = 0
		function t.press(ends, before, after)
			local item = t.shown()
			ns.Supplies:Button().scripts.PreClick(ns.Supplies:Button(), "LeftButton", true)
			n = n + 1
			if before then ns.addon:UI_ERROR_MESSAGE("UI_ERROR_MESSAGE", 57, before) end
			if ends then t.cast(ends, "Cast-" .. n, USE[item]) end
			if after then ns.addon:UI_ERROR_MESSAGE("UI_ERROR_MESSAGE", 57, after) end
			Mock.advance(13)
			ns.Supplies:Refresh()
			return item
		end
		function t.says(text)
			for _, line in ipairs(ns.MyselfLines(GetTime(), true)) do
				if line:find(text, 1, true) then return true end
			end
			return false
		end
		function t.trail(text)
			for _, row in ipairs(ns.addon.db.char.trail or {}) do
				if tostring(row.text):find(text, 1, true) then return true end
			end
			return false
		end
		body(ns, t)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, key in ipairs(TOUCHED) do rawset(_G, key, saved[key]) end
	Mock.playerHeld = nil
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local BOTH = { bags = { FORT, STRENGTH }, ticks = { FORT, STRENGTH }, apart = true }

for _, client in ipairs({ "camelot", "vanilla" }) do
	-- ------------------------------------------------------------- refused

	for _, when in ipairs({ "before", "after" }) do
		with("the button hears a stronger one is on, the reason " .. when .. " the failure", client, BOTH, function(ns, t)
			t.wear({ [900001] = 7200 })
			if t.shown() ~= FORT then return t.no("SKIPPED -- the first ticked is not offered: " .. t.shown()) end
			t.press("FAILED", when == "before" and BOUNCED or nil, when == "after" and BOUNCED or nil)
			if t.shown() ~= STRENGTH then t.no("refused once by name, and the button offers " .. t.shown()) end
			if not t.says("the game refused Item " .. FORT) then t.no("Right now does not say the game refused it") end
			if not t.trail("elixir" .. FORT .. " held off you") then t.no("the trail says nothing of the hold") end
			if not ns.AnyHeldOff() then t.no("Offer held-back buffs again has nothing to offer") end
			-- Past the ten minutes, what was on you still there.
			Mock.advance(1500)
			ns.SweepRefusals(GetTime())
			if t.shown() ~= STRENGTH then t.no("asked again under the same buffs after 25 minutes: " .. t.shown()) end
			-- A buff that came since goes: it was not in the way.
			t.wear({ [900002] = 600 })
			t.wear({ [900002] = false })
			if t.shown() ~= STRENGTH then t.no("a buff that came since went, and it is offered: " .. t.shown()) end
			t.wear({ [900001] = false })
			if t.shown() ~= FORT then t.no("the buff in the way went, and it is not offered again: " .. t.shown()) end
		end)
	end

	with("two uses that come to nothing hold it, others between them", client, BOTH, function(ns, t)
		t.wear({ [900001] = 7200 })
		local first = t.press("FAILED")
		if t.shown() ~= FORT then t.no("held off after one silent refusal: " .. t.shown()) end
		ns.SkipOwn(ns.UnitFullName("player"), "elixir" .. FORT, 5)
		local other = t.press("FAILED")
		if first ~= FORT or other ~= STRENGTH then return t.no("SKIPPED -- pressed " .. first .. " and " .. other) end
		t.press("FAILED")
		if t.shown() ~= STRENGTH then t.no("refused twice, another between, and offered " .. t.shown()) end
	end)

	with("a use the game took that left no aura counts, one that came on does not", client, BOTH, function(ns, t)
		t.wear({ [900001] = 7200 })
		t.press("SUCCEEDED")
		t.press("SUCCEEDED")
		if t.shown() ~= STRENGTH then t.no("two uses left no aura, and offered " .. t.shown()) end
		t.press(nil)
		t.press(nil)
		if t.shown() ~= "none" then t.no("two presses with no word and no aura, and offered " .. t.shown()) end
		ns.OfferHeldAgain()
		if t.shown() ~= FORT then t.no("offered again by hand, and the button has " .. t.shown()) end
		-- One silent failure, then it lands, runs out, and fails once more.
		t.press("FAILED")
		ns.Supplies:Button().scripts.PreClick(ns.Supplies:Button(), "LeftButton", true)
		t.cast("SUCCEEDED", "Cast-on", USE[FORT])
		t.wear({ [USE[FORT]] = 30 })
		Mock.advance(3)
		ns.Supplies:Refresh()
		Mock.advance(40)
		t.wear({ [USE[FORT]] = false })
		t.press("FAILED")
		if t.shown() ~= FORT then t.no("it came on between two refusals, and was held: " .. t.shown()) end
	end)

	with("your own state is no refusal of the item", client, BOTH, function(ns, t)
		t.press("FAILED", MOVING)
		t.press("FAILED", MOVING)
		t.press("FAILED", nil, MOVING)
		t.press("FAILED", nil, MOVING)
		if t.shown() ~= FORT then t.no("four presses on the move held it off: " .. t.shown()) end
	end)

	with("a use whose aura cannot be read counts for nothing", client, BOTH, function(ns, t)
		for _ = 1, 3 do
			t.shown()
			ns.Supplies:Button().scripts.PreClick(ns.Supplies:Button(), "LeftButton", true)
			t.cast("SUCCEEDED", "Cast-x", USE[FORT])
			world.hidden = true
			Mock.advance(13)
			ns.Supplies:Refresh()
			world.hidden = false
		end
		if ns.AnyHeldOff() then t.no("an unread aura was taken for a use come to nothing") end
	end)

	with("a hold outlives a hidden reading, and a death lifts it", client, BOTH, function(ns, t)
		t.wear({ [900001] = 7200 })
		t.press("FAILED", BOUNCED)
		world.hidden = true
		ns.addon:UNIT_AURA("UNIT_AURA", "player", nil)
		Mock.advance(700)
		ns.SweepRefusals(GetTime())
		world.hidden = false
		if t.shown() ~= STRENGTH then t.no("a reading the game refused lifted the hold: " .. t.shown()) end
		ns.addon:PLAYER_DEAD()
		if t.shown() ~= FORT then t.no("dead since, and still held off: " .. t.shown()) end
	end)

	with("with no ticks the next in line is offered", client, { bags = { FORT, STRENGTH } }, function(ns, t)
		if t.offers() ~= FORT then return t.no("SKIPPED -- offered " .. t.offers()) end
		ns.NoteRefusal(ns.UnitFullName("player"), BOUNCED, nil, nil, "elixir" .. FORT)
		if t.offers() ~= STRENGTH then t.no("the first refused, and offered " .. t.offers()) end
	end)

	with("one you named yourself waits too", client, { bags = { FORT, STRENGTH }, pick = "elixir" .. FORT }, function(ns, t)
		if t.offers() ~= FORT then return t.no("SKIPPED -- offered " .. t.offers()) end
		ns.NoteRefusal(ns.UnitFullName("player"), BOUNCED, nil, nil, "elixir" .. FORT)
		if t.offers() ~= "none" then t.no("the one named was refused, and offered " .. t.offers()) end
		if not t.says("the game refused Item " .. FORT) then t.no("Right now does not say why") end
	end)

	for _, kind in ipairs({ "flask", "scrollagility", "food" }) do
		local bags = kind == "flask" and { 13510, 13511 } or kind == "scrollagility" and { 10309, 4425 } or {}
		with(kind .. " passes over what is held off you", client, { bags = bags, family = kind }, function(ns, t)
			if kind == "food" then
				world.bags[ns.FOODS[client][1][1]], world.bags[ns.FOODS[client][2][1]] = 5, 5
				ns.addon:BAG_UPDATE_DELAYED()
			end
			for _, order in ipairs(kind == "food" and { "best", "weakest", "fewest" } or { "best" }) do
				ns.db.profile.ownBuffs.foodOrder = order
				local first = t.offers()
				if first == "none" then return t.no("SKIPPED -- nothing offered") end
				local key = (kind == "food" and "food" or kind == "flask" and "flask" or "scroll") .. first
				ns.NoteRefusal(ns.UnitFullName("player"), BOUNCED, nil, nil, key)
				local now = t.offers()
				if now == first or now == "none" then t.no(order .. ": " .. first .. " refused, and offered " .. now) end
				ns.OfferHeldAgain()
			end
		end)
	end

	-- ------------------------------------------------------------- covered

	local TROLLS = { bags = { MINOR_TROLL, LESSER_TROLL }, ticks = { MINOR_TROLL, LESSER_TROLL }, apart = true }
	with("a weaker elixir under a stronger of its kind is not offered", client, TROLLS, function(ns, t)
		if t.offers() ~= LESSER_TROLL then return t.no("SKIPPED -- offered " .. t.offers()) end
		t.wear({ [TROLL_AURA[LESSER_TROLL]] = 3000 })
		if t.shown() ~= "none" then t.no("the stronger on, and the button offers " .. t.shown()) end
		if not t.says(("Item %d is covered by Item %d."):format(MINOR_TROLL, LESSER_TROLL)) then
			t.no("Right now does not say what covers it")
		end
		-- Apart, or the two would read as a pair that does not stack.
		t.wear({ [TROLL_AURA[LESSER_TROLL]] = false })
		t.offers()
		Mock.advance(10)
		t.wear({ [TROLL_AURA[MINOR_TROLL]] = 3000 })
		if t.shown() ~= LESSER_TROLL then t.no("the weaker on, and the stronger is not offered: " .. t.shown()) end
	end)

	with("a covered one is named beside the one to use", client,
		{ bags = { MINOR_TROLL, FORT }, ticks = { MINOR_TROLL, FORT } }, function(ns, t)
		t.wear({ [TROLL_AURA[LESSER_TROLL]] = 3000 })
		if t.offers() ~= FORT then t.no("offered " .. t.offers()) end
		if not t.says(("Item %d is covered by"):format(MINOR_TROLL)) then t.no("the covered one is not named") end
	end)

	with("an elixir that gives anything more is still offered", client,
		{ bags = { MONGOOSE, AGILITY }, ticks = { MONGOOSE, AGILITY } }, function(ns, t)
		t.wear({ [AGILITY_AURA] = 3000 })
		if t.offers() ~= MONGOOSE then t.no("the same agility on, the critical chance not, and offered " .. t.offers()) end
		t.wear({ [AGILITY_AURA] = false, [MONGOOSE_AURA] = 3000 })
		if t.offers() ~= "none" then t.no("all of it on, and offered " .. t.offers()) end
	end)

	with("an aura nobody can read covers nothing", client,
		{ bags = { MINOR_TROLL }, ticks = { MINOR_TROLL } }, function(ns, t)
		world.hide[TROLL_AURA[LESSER_TROLL]] = true
		if t.offers() ~= MINOR_TROLL then t.no("a hidden aura was taken to cover it: " .. t.offers()) end
		if t.says("is covered by") then t.no("Right now claims a cover nobody read") end
	end)
end

-- Forever's spirit elixirs: a scroll of more spirit covers one, a class buff is
-- left to the game's own word.
with("a scroll covers it, Divine Spirit waits for the game's word", "camelot",
	{ bags = { SPIRIT }, ticks = { SPIRIT } }, function(ns, t)
	t.wear({ [SPIRIT_SCROLL_AURA] = 1500 })
	if t.offers() ~= "none" then t.no("fifteen spirit from a scroll on, and offered " .. t.offers()) end
	t.wear({ [SPIRIT_SCROLL_AURA] = false, [DIVINE_SPIRIT] = 3000 })
	if t.offers() ~= SPIRIT then t.no("Divine Spirit on, never refused, and offered " .. t.offers()) end
	ns.NoteRefusal(ns.UnitFullName("player"), BOUNCED, nil, nil, "elixir" .. SPIRIT)
	Mock.advance(1200)
	if t.offers() ~= "none" then t.no("refused under Divine Spirit, and offered again " .. t.offers()) end
	t.wear({ [DIVINE_SPIRIT] = false })
	if t.offers() ~= SPIRIT then t.no("Divine Spirit gone, and offered " .. t.offers()) end
	if SPIRIT_AURA ~= ns.FindOwnSpell("elixir" .. SPIRIT).ranks[1] then t.no("SKIPPED -- not the spirit elixir") end
end)
