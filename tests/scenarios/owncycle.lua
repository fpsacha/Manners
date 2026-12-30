-- The time between a cast or summon and its result.
local dir, H = ...
local fail = H.fail
local A, B = 900541, 900542
local names = { [A] = "First Shield", [B] = "Second Shield" }
local pet = "BattlePet-0-00000000AAAA"

local function session(scenario, body, client)
	Mock.reset()
	Mock.setFlavour(client or "camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells, Mock.playerHeld = { [A] = true, [B] = true }, {}
	local undo = H.strangers({})
	local journal = { calls = 0 }
	local saved = { "C_UnitAuras", "C_Spell", "C_PetJournal", "C_AddOns" }
	local globals = {}
	for _, key in ipairs(saved) do globals[key] = rawget(_G, key) end
	local ok, err = pcall(function()
		local function summon()
			journal.calls, journal.out = journal.calls + 1, pet
		end
		rawset(_G, "C_PetJournal", {
			GetSummonedPetGUID = function() return journal.out end,
			GetNumPets = function() return 1, 1 end,
			PetIsSummonable = function(id) return id == pet end,
			SummonPetByGUID = summon, SummonRandomPet = summon,
		})
		local ns = H.load(scenario)
		if not ns then return end
		local base = C_Spell
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return names[id] or base.GetSpellName(id) end,
			GetSpellIDForSpellIdentifier = function(s)
				if s == names[A] then return A elseif s == names[B] then return B end
			end,
		}, { __index = base }))
		rawset(_G, "C_UnitAuras", setmetatable({
			GetAuraDataBySpellName = function() return nil end,
		}, { __index = C_UnitAuras }))
		H.freshPrompt(ns, scenario)
		ns.db.profile.sources.self = true
		ns.db.profile.ownBuffs.pick.pet = client and "auto" or "off"
		ns.ProbeCapabilities()
		body(ns, journal)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded " .. e.where .. ": " .. tostring(e.err)) end
	end)
	undo()
	for _, key in ipairs(saved) do rawset(_G, key, globals[key]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function cast(ns, id, target)
	local key = "Cast-own-" .. tostring(id) .. "-" .. tostring(Mock.now)
	ns.addon:UNIT_SPELLCAST_SENT(nil, "player", target or "", key, id)
	ns.addon:UNIT_SPELLCAST_SUCCEEDED(nil, "player", key, id)
end

for _, event in ipairs({ "PLAYER_DEAD", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED", "suspend" }) do
	local scenario = "owncycle: custom spell check interrupted by " .. event
	session(scenario, function(ns)
		assert(ns.OwnSpells.Add(tostring(A)))
		cast(ns, A)
		if event == "suspend" then
			local state = 2
			rawset(_G, "C_AddOns", {
				GetAddOnEnableState = function() return state end,
				DisableAddOn = function() state = 0 end,
				EnableAddOn = function() state = 2 end,
			})
			assert(MannersAPI:SetModuleEnabled("mybuffs", false))
			assert(not MannersAPI:ModuleActive("mybuffs"))
			assert(MannersAPI:SetModuleEnabled("mybuffs", true))
			assert(MannersAPI:ModuleActive("mybuffs"))
		else
			Mock.frameEvent(event)
		end
		Mock.runTimers(2)
		if #ns.OwnSpells.List() ~= 1 then fail(scenario, "removed after " .. event) return end
		-- With a clear read after the next cast the rule still applies.
		cast(ns, A)
		Mock.runTimers(2)
		if #ns.OwnSpells.List() ~= 0 then fail(scenario, "stopped checking later casts") end
	end)
end

do
	local scenario = "owncycle: two fast casts cannot remove a confirmed buff"
	session(scenario, function(ns)
		assert(ns.OwnSpells.Add(tostring(A)))
		cast(ns, A)
		Mock.runTimers(1.6)
		cast(ns, A)
		Mock.playerHeld[A] = true
		Mock.runTimers(0.5)
		if not ns.db.char.ownSpells[1].seen then return fail(scenario, "no first verdict") end
		Mock.playerHeld[A] = nil
		Mock.runTimers(2)
		if #ns.OwnSpells.List() ~= 1 then fail(scenario, "second timer removed a confirmed buff") end
	end)
end

do
	local scenario = "owncycle: a delayed verdict stays with its own spell"
	session(scenario, function(ns)
		assert(ns.OwnSpells.Add(tostring(A)))
		assert(ns.OwnSpells.Add(tostring(B)))
		cast(ns, A)
		cast(ns, B, "Anna Aim")
		Mock.runTimers(2)
		if not (ns.OwnSpellLines()[2] or ""):find("another's", 1, true) then
			fail(scenario, "the outcome overwrote the next spell's check-up")
		end
		if #ns.OwnSpells.List() ~= 1 or ns.OwnSpells.List()[1].id ~= B then fail(scenario, "wrong spell removed") end
	end)
end

do
	local scenario = "owncycle: removing a spell link leaves the item with the same number"
	session(scenario, function(ns)
		assert(ns.OwnSpells.Add(tostring(A)))
		assert(ns.OwnSpells.AddItem(A, B, "Bottle"))
		local link = "|Hspell:" .. A .. "|h[First Shield]|h"
		assert(ns.OwnSpells.Remove(link))
		local list = ns.OwnSpells.List()
		if #list ~= 1 or list[1].item ~= A then return fail(scenario, "the spell link removed the bottle") end
		if ns.OwnSpells.Remove(link) then return fail(scenario, "the absent spell removed the bottle") end
		assert(ns.OwnSpells.Remove("item:" .. A))
		assert(ns.OwnSpells.Add(tostring(A)))
		if ns.OwnSpells.Remove("|Hitem:" .. A .. "|h[Bottle]|h") then fail(scenario, "the absent bottle removed a spell") end
	end)
end

do
	local scenario = "owncycle: removing a spell by name keeps the item with its number"
	session(scenario, function(ns)
		assert(ns.OwnSpells.Add(tostring(A)))
		assert(ns.OwnSpells.AddItem(A, B, "Bottle"))
		assert(ns.OwnSpells.Remove(names[A]))
		local list = ns.OwnSpells.List()
		if #list ~= 1 or list[1].item ~= A then return fail(scenario, "the spell name removed the bottle") end
		if ns.OwnSpells.Remove(names[A]) then return fail(scenario, "an absent spell name removed the bottle") end
		assert(ns.OwnSpells.Remove(tostring(A)))
	end)
end

for _, client in ipairs({ "camelot", "mists", "mainline" }) do
	local scenario = "owncycle: confirmed journal summons lost before the next check on " .. client
	session(scenario, function(ns, j)
		for i = 1, ns.Pet.GIVE_UP + 1 do
			Mock.advance(ns.Pet.TRY_EVERY + 1)
			ns.Pet:Tick(GetTime())
			if j.calls ~= i then return fail(scenario, "journal stopped at " .. j.calls) end
			Mock.frameEvent("COMPANION_UPDATE", "CRITTER")
			j.out = nil
			Mock.frameEvent("PLAYER_DEAD")
		end
	end, client)

	local named = "owncycle: a confirmed manual summon is not a dismissal on " .. client
	session(named, function(ns, j)
		j.out = pet
		ns.Pet:PutAway(pet)
		Mock.frameEvent("COMPANION_UPDATE", "CRITTER")
		j.out = nil
		Mock.frameEvent("PLAYER_DEAD")
		Mock.advance(ns.Pet.TRY_EVERY + 1)
		ns.Pet:Tick(GetTime())
		if j.calls ~= 1 then fail(named, "a successful summon was mistaken for dismissal") end
	end, client)

	local away = "owncycle: a pet put away stays away though it stands a moment longer on " .. client
	session(away, function(ns, j)
		j.out = pet
		Mock.frameEvent("COMPANION_UPDATE", "CRITTER")
		ns.Pet:PutAway(pet)
		Mock.frameEvent("COMPANION_UPDATE", "CRITTER")
		j.out = nil
		Mock.frameEvent("COMPANION_UPDATE", "CRITTER")
		for _ = 1, 2 do
			Mock.advance(ns.Pet.TRY_EVERY + 1)
			ns.Pet:Tick(GetTime())
		end
		if j.calls ~= 0 then fail(away, "brought back the pet just put away") end
	end, client)
end
