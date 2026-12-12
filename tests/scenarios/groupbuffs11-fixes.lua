-- Bug hunt round 11, group buffs: what the fixes in Queue.lua's SpreadBounce
-- and GroupBuffs.lua's CampSafe keep right.
--
--   * a single Blessing refused with "a more powerful spell" covers only the
--     class the paladin's Greater Blessing reaches, not the whole team;
--   * a party- or raid-wide group version (Gift of the Wild, Arcane
--     Brilliance) is not offered while somebody it reaches sits by a
--     campsite feature whose Boosted buff it would replace and "Leave a
--     campsite's Boosted buffs alone" is on.
--
-- Every scenario name starts with "groupbuffs11-fix: " so the mutations in
-- tests/mutations/groupbuffs11-fixes.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load

local STRONGER = "A more powerful spell is already active"

-- --------------------------------------------------- a Blessing bounced
do
	local TOUCHED = { "IsInInstance", "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitIsDeadOrGhost" }
	local original = {}
	for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end
	local MIGHT = { 25291, 19838, 19837, 19836, 19835, 19834, 19740 }
	local GREATER = { 25916, 25782 }
	local CLASS = { party1 = "WARRIOR", party2 = "ROGUE", party3 = "ROGUE", party4 = "WARRIOR" }

	local scenario = "groupbuffs11-fix: a Might bounced on a warrior covers the warriors alone"
	Mock.reset()
	Mock.class = "PALADIN"
	Mock.groupSize = 5
	Mock.playerHeld = {}
	rawset(_G, "IsInInstance", function() return true, "pvp" end)
	local known = {}
	for _, id in ipairs(MIGHT) do known[id] = true end
	rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
	rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
	rawset(_G, "UnitIsDeadOrGhost", function() return false end)
	local baseClass = original.UnitClass
	rawset(_G, "UnitClass", function(unit)
		if CLASS[unit] then return CLASS[unit], CLASS[unit] end
		return baseClass(unit)
	end)
	local undo = H.strangers({ party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" },
		party3 = { "Cara", "Close" }, party4 = { "Dora", "Deep" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		ns.db.profile.sources.strangers = false
		-- The match hides every Might, single and Greater.
		Mock.secretAuraIds = {}
		for _, id in ipairs(MIGHT) do Mock.secretAuraIds[id] = true end
		for _, id in ipairs(GREATER) do Mock.secretAuraIds[id] = true end
		Mock.advance(1)
		local function offered()
			local out = {}
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.buff and entry.buff.key == "might" then out[entry.name] = true end
			end
			return out
		end
		local before = offered()
		if not (before["Bert Beside"] and before["Cara Close"] and before["Dora Deep"]) then
			fail(scenario, "SKIPPED -- the team is not offered Might before the refusal")
			return
		end
		local had = rawget(_G, "SPELL_FAILED_AURA_BOUNCED")
		rawset(_G, "SPELL_FAILED_AURA_BOUNCED", STRONGER)
		local fine, why = pcall(ns.NoteRefusal, "Anna Aim", STRONGER .. ".", nil, nil, "might")
		rawset(_G, "SPELL_FAILED_AURA_BOUNCED", had)
		if not fine then error(why, 0) end
		Mock.advance(1)
		local after = offered()
		if not (after["Bert Beside"] and after["Cara Close"]) then
			fail(scenario, "the rogues left the prompt after a Might bounced on a warrior:"
				.. " a Greater Blessing of Might reaches warriors only")
		end
		if after["Dora Deep"] then
			fail(scenario, "the other warrior is still offered Might: the bounce covered nobody of the class")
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

-- --------------------------------------------- a group version by a campsite
-- Gwen (party1) sits by a campsite feature, named in Camp Benefits' tooltip;
-- the three others lack the buff. With the switch on the group version stays
-- back (it would land on Gwen); with it off it is offered as before.
local CAMP_BENEFITS = 1229741
local PARTY = {
	party1 = { "Gwen", "Hale" }, party2 = { "Bram", "Oake" },
	party3 = { "Cora", "Vell" }, party4 = { "Dain", "Moor" },
}

local function camp(scenario, class, key, known, bags, feature, featureName, line, spare, skipped)
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = class
	Mock.groupSize = 5
	local restoreUnits = H.strangers(PARTY)
	local saved = {}
	for _, n in ipairs({ "IsSpellKnown", "IsPlayerSpell", "GetItemCount", "GetItemInfo", "C_UnitAuras",
		"C_TooltipInfo", "C_Spell", "UnitInParty", "UnitIsVisible", "UnitLevel" }) do saved[n] = rawget(_G, n) end
	local k = {}
	for _, id in ipairs(known) do k[id] = true end
	rawset(_G, "IsSpellKnown", function(id) return k[id] == true end)
	rawset(_G, "IsPlayerSpell", function(id) return k[id] == true end)
	rawset(_G, "GetItemCount", function(id) return bags[id] or 0 end)
	rawset(_G, "GetItemInfo", function() return "Reagent" end)
	rawset(_G, "UnitIsVisible", function() return true end)
	rawset(_G, "UnitLevel", function() return 60 end)
	rawset(_G, "UnitInParty", function(unit) return type(unit) == "string" and unit:find("^party%d") ~= nil end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			if unit == "party1" and spellId == CAMP_BENEFITS then
				return { spellId = spellId, auraInstanceID = 77, expirationTime = Mock.now + 3000, duration = 3600 }
			end
			if unit == "player" then return base.GetUnitAuraBySpellID(unit, spellId) end
			return nil
		end,
	}, { __index = base }))
	rawset(_G, "C_TooltipInfo", { GetUnitBuffByAuraInstanceID = function()
		return { lines = { { leftText = "Camp Benefits" }, { leftText = line } } }
	end })
	local spell = saved.C_Spell or {}
	rawset(_G, "C_Spell", setmetatable({
		GetSpellName = function(id)
			if id == feature then return featureName end
			return spell.GetSpellName and spell.GetSpellName(id)
		end,
	}, { __index = spell }))
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		ns.db.profile.buff.spareCamp = spare
		if skipped then ns.NeverOffer("Gwen Hale") end
		ns.ForgetAuraCache()
		ns.db.profile.groupBuffs.use = true
		ns.db.profile.sources.group = true
		ns.Prompt:ApplyTarget(nil)
		ns.Prompt:InvalidateMacro()
		ns.addon:Tick()
		Mock.advance(4)
		local group
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.groupCast and entry.buff and entry.buff.key == key then group = entry end
		end
		if spare and group then
			fail(scenario, "the group version is offered to " .. tostring(group.groupCast.label)
				.. " though it lands on Gwen by the " .. featureName .. " and the switch is on")
		elseif not spare and not group then
			fail(scenario, "SKIPPED -- no group version offered with the switch off either")
		end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for n, v in pairs(saved) do rawset(_G, n, v) end
	restoreUnits()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local DRUID_KNOWN = { 9885, 9884, 8907, 5234, 6756, 5232, 1126, 21849 }
local LUTE_LINE = "Enchanted Lute: Armor increased by 260, all attributes increased by 8, and all resistances increased by 10."
camp("groupbuffs11-fix: Gift of the Wild is held back over an Enchanted Lute",
	"DRUID", "motw", DRUID_KNOWN, { [17021] = 5 }, 1307234, "Enchanted Lute", LUTE_LINE, true)
camp("groupbuffs11-fix: Gift of the Wild is offered by a Lute with the switch off",
	"DRUID", "motw", DRUID_KNOWN, { [17021] = 5 }, 1307234, "Enchanted Lute", LUTE_LINE, false)

local MAGE_KNOWN = { 10157, 10156, 1461, 1460, 1459, 23028 }
local CANDLE_LINE = "Incense Candle: Intellect increased by 25."
camp("groupbuffs11-fix: Arcane Brilliance is held back over an Incense Candle",
	"MAGE", "intellect", MAGE_KNOWN, { [17020] = 20 }, 1307251, "Incense Candle", CANDLE_LINE, true)
camp("groupbuffs11-fix: a skipped member is protected from Arcane Brilliance",
	"MAGE", "intellect", MAGE_KNOWN, { [17020] = 20 }, 1307251, "Incense Candle", CANDLE_LINE, true, true)
