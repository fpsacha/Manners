-- Follow an incoming buff to the visible button, including after a previous
-- gift, and when the only way to reach the giver is by their name.
local _, H = ...

local function check(label, client, body)
	local s = "prompt157: " .. label
	Mock.reset()
	Mock.setFlavour(client)
	Mock.class, Mock.unitClass = "MAGE", "PRIEST"
	Mock.held, Mock.nameplates = {}, { "nameplate1" }
	local names = { nameplate1 = { "Anna", "Aim" } }
	local undo = H.strangers(names)
	local w = { mana = 1000 }
	local oldPower, oldMax = UnitPower, UnitPowerMax
	local globals = {
		IsInInstance = function() return w.inside == true, w.inside and "party" or "none" end,
		IsResting = function() return w.rest == true end,
		UnitIsDeadOrGhost = function(unit) return unit == w.dead end,
		UnitIsFeignDeath = function(unit) return unit == w.feign end,
		UnitPower = function(unit, kind) if unit == "player" then return w.mana end return oldPower(unit, kind) end,
		UnitPowerMax = function(unit, kind) if unit == "player" then return 1000 end return oldMax(unit, kind) end,
	}
	local saved = {}
	for k, v in pairs(globals) do saved[k] = rawget(_G, k) rawset(_G, k, v) end
	local ok, err = pcall(function()
		local ns = H.load(s)
		if not ns then return end
		H.freshPrompt(ns, s)
		local db = ns.db.profile
		db.sources.owed, db.sources.strangers, db.sources.group, db.sources.self = true, true, false, false
		db.prompt.thankAsk = false
		H.primeAuras(ns)
		local name = ns.UnitFullName("nameplate1")
		local function received()
			H.favourFrom(ns, "nameplate1", ns.FindBuff("PRIEST", "fortitude").ranks[1], 4001)
		end
		local function offer()
			ns.Prompt:Refresh()
			local e = ns.Prompt:Showing()
			return e and e.name == name and e.reason == "owed" and e
		end
		body(ns, db, w, names, name, received, offer, function(why) H.fail(s, why) end)
		for _, e in ipairs(ns.errors or {}) do H.fail(s, tostring(e.where) .. " " .. tostring(e.err)) end
	end)
	for k in pairs(globals) do rawset(_G, k, saved[k]) end
	undo()
	Mock.reset()
	if not ok then H.fail(s, tostring(err)) end
end

for _, mode in ipairs({ "revived", "feign", "other", "new gift" }) do
	check("a witnessed death ends only the earlier gift", "camelot", function(ns, db, w, names, name, received, offer, fail)
		local function gift()
			local e = H.inQueue(ns)[name]
			assert(e and H.pressAndSend(ns, e, ns.BuffInfo(e.buff).topRank), "no gift")
			Mock.advance(60)
			wipe(ns.tried)
		end
		gift()
		w.dead = mode == "other" and "target" or "nameplate1"
		if mode == "other" then names.target = { "Bert", "Brown" } end
		if mode == "feign" then w.feign = w.dead end
		ns.BuildQueue()
		w.dead, w.feign = nil, nil
		Mock.advance(5)
		if mode == "new gift" then gift() end
		db.sources.strangers = false
		received()
		if mode == "revived" then
			if not ns.owed[name] or not offer() then fail("a gift before their death hid the new favour") end
		elseif ns.owed[name] then fail(mode .. " undid a current gift") end
	end)
end

for _, mode in ipairs({ "city", "dungeon", "mana", "off" }) do
	check("holding favours back ends the hold on a missing giver", mode == "mana" and "vanilla" or "camelot",
		function(ns, db, w, names, name, received, offer, fail)
			local f = db.filters
			f.quietInTowns, f.quietInInstances, f.quietTargets = true, true, false
			f.manaFloor, f.manaFloorKeeps = 50, "self"
			db.sources.strangers = false
			received()
			names.nameplate1 = nil
			Mock.nameplates = {}
			assert(offer(), "no initial offer in " .. mode)
			local button = ns.Prompt:GetButton()
			button.scripts.OnEnter(button)
			w.rest, w.inside, w.mana = mode == "city", mode == "dungeon", mode == "mana" and 100 or 1000
			db.sources.owed = mode ~= "off"
			local _, denied = ns.BuildQueue()
			if denied[name] ~= true then fail(mode .. " still allowed a press") end
			offer()
			Mock.advance(2)
			if offer() then fail(mode .. " left a missing giver on the prompt") end
			if not ns.owed[name] then fail(mode .. " forgot the debt") end
			if mode == "city" or mode == "dungeon" then
				names.target = { "Anna", "Aim" }
				local e = offer()
				if not e or e.unit ~= "target" then fail(mode .. " held a deliberate target") end
				_, denied = ns.BuildQueue()
				if denied[name] == true then fail(mode .. " rejected a deliberate target") end
			end
			db.sources.owed = true
			w.rest, w.inside, w.mana = false, false, 1000
			if not offer() then fail(mode .. " never offered the giver again") end
		end)
end

check("turning off favours leaves a remembered passer-by alone", "camelot",
	function(ns, db, w, names, name, received, offer, fail)
		local e = H.inQueue(ns)[name]
		assert(e and e.reason == "nearby" and ns.passersBy[name], "no initial passer-by")
		received()
		names.nameplate1 = nil
		Mock.nameplates = {}
		assert(offer(), "no initial favour")
		db.sources.owed = false
		e = H.inQueue(ns)[name]
		if not e or e.reason ~= "nearby" or not e.remembered then fail("lost an independent passer-by") end
	end)
