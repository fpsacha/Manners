-- Manners -- racial abilities on the combat prompt (CurseForge, a warrior's ask:
-- "can racial powers be added to the list for reminder only in combat?"). The
-- rows are MomentsData.lua's, one list per client data set (ns.MOMENT_RACIALS:
-- Stoneform, Escape Artist, Will to Survive, Gift of the Naaru, Read Leyline,
-- where the client has them); here each goes on the end of every class's list,
-- since a race is no class (Read Leyline, `mana`, only where the class has a mana
-- bar). Loaded after ActionsData.lua and OwnBuffs.lua so their rows keep
-- their slots as they were.
--
-- A row names its race (`race`, the client's race file name): Moments.lua's
-- Learn offers it only to a character of that race who knows the spell, so
-- nobody else gets a switch or a card. Off until switched on, like every row;
-- lit only on a need read in the fight (MomentsSense.lua: `selfcleanse`,
-- `selfimpaired`, `stuck`, `lowhealth`, `lowmana`). The options page groups them under
-- Racial abilities (Options.lua, ActionGroup).
--
-- Left out, with no need Manners can read for them in a fight: Berserking,
-- Blood Fury, War Stomp, Shadowmeld, Perception and the like. Will of the
-- Forsaken keeps its own break-free button (BreakFree.lua).

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")

local LAST_SLOT = 64

local function AddRacials()
	local rows = ns.MOMENT_RACIALS
	if type(rows) ~= "table" or #rows == 0 or type(ns.MOMENTS) ~= "table" then return end
	for class, list in pairs(ns.MOMENTS) do
		local last = 0
		for _, row in ipairs(list) do last = math.max(last, row.slot or 0) end
		for _, racial in ipairs(rows) do
			if last < LAST_SLOT and not (racial.mana and not ns.MANA_CLASSES[class]) then
				last = last + 1
				-- A copy for each class: the slot is the class list's own.
				local row = {}
				for field, value in pairs(racial) do row[field] = value end
				row.slot = last
				list[#list + 1] = row
			end
		end
	end
	for _, racial in ipairs(rows) do
		ns.MOMENT_DEFAULTS[racial.key] = false
		ns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = racial.key
	end
end

AddRacials()
