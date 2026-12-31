-- The move screen up for a scenario (tests/scenarios/move-editor.lua, move-motion.lua, move-free.lua), and
-- everything put back after it.
--
--   local run = dofile(dir .. "/tests/move_run.lua")(dir, H, "move-editor: ")
--   run(name, options, function(w, bad) ... end)     w: tests/hand.lua's hand, and more
-- `before(ns, moments, keys)` in the options is called just before the screen opens, `after()`
-- once all is over, whatever happened.
local WHO = {
	mage = { class = "MAGE", race = "Scourge" },
	priest = { class = "PRIEST", race = "Scourge" },
	hunter = { class = "HUNTER", race = "Scourge" },
}

return function(dir, H, prefix)
local fail, load, drive = H.fail, H.load, H.drive
local Hand = dofile(dir .. "/tests/hand.lua")

-- An undead mage (or `o.who`) with `o.n` cards, break free and the cure off unless `o.others`,
-- the groups of `o.groups(keys)`, and the move screen up.
local function run(name, o, body)
	local scenario = prefix .. name
	local who = WHO[o.who or "mage"]
	Mock.reset()
	Mock.setFlavour(o.flavour or "vanilla")
	Mock.class, Mock.playerRace = who.class, who.race
	Mock.knownSpells = setmetatable({}, { __index = function(_, id) return id ~= 155228 end })
	Mock.screenWidth, Mock.screenHeight = o.sw or 1600, o.sh or 900
	local exists, scale, saved = UnitExists, UIParent:GetScale(), {}
	for _, each in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitIsDead" }) do
		saved[each] = { rawget(_G, each) }
		rawset(_G, each, function() return each ~= "UnitIsDead" and 100 end)
	end
	if o.scale then UIParent:SetScale(o.scale) end
	local w
	local ok, err = pcall(function()
		if who.class == "HUNTER" then rawset(_G, "UnitExists", function(unit) return unit == "pet" or exists(unit) end) end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		local prompt, p = ns.Prompt:GetButton(), ns.db.profile.prompt
		prompt:SetSize(220, 44)
		-- The prompt out of the way, low in a corner, until it is moved.
		p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", -600, -400
		prompt.GetCenter = function()
			local s = p.scale or 1
			return ((o.sw or 1600) / 2 + p.x) / s, ((o.sh or 900) / 2 + p.y) / s
		end
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		p.breakFree, p.cureFight, p.cureFightEach, p.reactiveWards = o.others == true, o.others == true, o.others == true, o.others == true
		ns.db.profile.beast.fightMend = o.others == true
		local m, keys = ns.db.profile.moments, {}
		for i, entry in ipairs(ns.caps.moments.list) do
			m[entry.row.key] = i <= (o.n or 5)
			if i <= (o.n or 5) then keys[i] = entry.row.key end
		end
		local function tick()
			ns.Moments:Refresh()
			for _, each in ipairs({ "BreakFree", "MendPet", "CureFight", "ReactiveWards" }) do ns[each]:Refresh() end
		end
		tick()
		if o.groups then m.groups = o.groups(keys) end
		if o.snap ~= nil then m.moveSnap = o.snap end
		tick()
		if o.before then o.before(ns, m, keys) end
		ns.PromptMove.Begin()
		w = Hand(ns)
		w.ns, w.G, w.m, w.k, w.M, w.p = ns, ns.Moments.Groups, m, keys, ns.Mover, p
		w.retick = tick
		body(w, function(text) fail(scenario, text) end)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	if w then w.done() end
	if o.after then o.after() end
	Mock.inCombat = false
	UIParent:SetScale(scale)
	rawset(_G, "UnitExists", exists)
	for each, was in pairs(saved) do rawset(_G, each, was[1]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
return run
end
