-- "Food and elixirs after my other buffs" (ownBuffs.foodLast, GitHub issue
-- 101): a player's herb tracking and instant self-buffs kept waiting behind
-- the Well Fed reminder. With the switch on, the families of food, flasks,
-- elixirs and scrolls move behind every other family of your own, tracking
-- included. Off by default.
--
-- Every scenario name starts with "foodlast:" so the mutations in
-- tests/mutations/foodlast.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local freshPrompt, findOption = H.freshPrompt, H.findOption

local KNOWN = { [324] = true, [8232] = true }

local function with(scenario, class, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = class
	local saved = { IsSpellKnown = rawget(_G, "IsSpellKnown"), IsPlayerSpell = rawget(_G, "IsPlayerSpell") }
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local function knows(id) return KNOWN[id] == true end
		rawset(_G, "IsSpellKnown", knows)
		rawset(_G, "IsPlayerSpell", knows)
		freshPrompt(ns, scenario)
		ns.db.profile.sources.self = true
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns)
	end)
	for name, fn in pairs(saved) do rawset(_G, name, fn) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The shaman's own list with a food and an elixir family put ahead of it,
-- each standing on the shield's spells so that it reads as known.
local function withFood(ns)
	local real = ns.GetOwnFamilies
	local list = real("SHAMAN")
	local shield
	for _, family in ipairs(list) do
		if family.key == "shield" then shield = family end
	end
	local out = {
		{ key = "fakefood", food = true, spells = shield.spells },
		{ key = "fakeelixir", consumable = true, spells = shield.spells },
	}
	for _, family in ipairs(list) do out[#out + 1] = family end
	ns.GetOwnFamilies = function() return out end
	return function() ns.GetOwnFamilies = real end
end

local function keys(ns)
	local out = {}
	for _, family in ipairs(ns.KnownOwnFamilies()) do out[#out + 1] = family.key end
	return table.concat(out, ",")
end

do
	local scenario = "foodlast: food and elixirs move behind your own spells only when asked"
	with(scenario, "SHAMAN", function(ns)
		if ns.db.profile.ownBuffs.foodLast ~= false then
			fail(scenario, "a new profile's switch is " .. tostring(ns.db.profile.ownBuffs.foodLast))
		end
		local restore = withFood(ns)
		if keys(ns) ~= "fakefood,fakeelixir,shield,shamanimbue" then fail(scenario, "off, the order is " .. keys(ns)) end
		ns.db.profile.ownBuffs.foodLast = true
		if keys(ns) ~= "shield,shamanimbue,fakefood,fakeelixir" then fail(scenario, "on, the order is " .. keys(ns)) end
		-- With imbues first as well, both hold.
		ns.db.profile.ownBuffs.imbueFirst = true
		if keys(ns) ~= "shamanimbue,shield,fakefood,fakeelixir" then
			fail(scenario, "with imbues first too, the order is " .. keys(ns))
		end
		restore()
	end)
end

do
	local scenario = "foodlast: the switch is on My own buffs and writes the setting"
	with(scenario, "SHAMAN", function(ns)
		local restore = withFood(ns)
		local control = findOption(ns.optionsTable, "ownFoodLast")
		if not control then fail(scenario, "no switch for it") restore() return end
		if control.hidden() then fail(scenario, "hidden while a food is known") end
		control.set(nil, true)
		if ns.db.profile.ownBuffs.foodLast ~= true then fail(scenario, "turning it on wrote nothing") end
		if control.get() ~= true then fail(scenario, "reads off after turning it on") end
		control.set(nil, false)
		if ns.db.profile.ownBuffs.foodLast ~= false then fail(scenario, "turning it off wrote nothing") end
		restore()
		if not control.hidden() then fail(scenario, "shown with no food or elixir known") end
		local placed = false
		local layout = ns.WindowLayout
		for _, sec in ipairs(layout and layout.pages and layout.pages.self and layout.pages.self.sections or {}) do
			for _, item in ipairs(sec.items or {}) do
				local name = type(item) == "table" and item[1] or item
				if name == "who.ownFoodLast" then placed = sec.key end
			end
		end
		if placed ~= "self.use" then fail(scenario, "who.ownFoodLast is placed in " .. tostring(placed)) end
		local listed = false
		local reset = ns.OptionsPage and ns.OptionsPage.RESET and ns.OptionsPage.RESET.self or {}
		for _, path in ipairs(reset) do if path == "ownBuffs.foodLast" then listed = true end end
		if not listed then fail(scenario, "the page's reset leaves ownBuffs.foodLast") end
	end)
end
