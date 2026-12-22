-- The hunt over the whole "fix everything" pass (tests/mutations/third-hunt.py). Most of
-- what it found is held in the files of the parts it was in; this is the rest.

local _, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A line left out is saved as it read: once its translation is mended, it stays out
-- under the new words (Locales/Respelled, RP.Now).
for _, code in ipairs({ "deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "zhCN", "zhTW" }) do
	local scenario = "third-hunt: a left-out line stays out when its translation is mended, " .. code
	Mock.reset()
	Mock.locale = code
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local n, lost, sample = 0, 0, nil
		for old, key in pairs(ns.RESPELLED or {}) do
			-- A text of Phrases.lua that is no line to say cannot be left out.
			local line = ns.InCharacter.EnglishOf(ns.L[key]) ~= nil
			if line then n, sample = n + 1, old end
			local now = ns.InCharacter.Now(old)
			if line and now ~= ns.L[key] then
				lost = lost + 1
				if lost == 1 then fail(scenario, ("%s reads %s, not %s"):format(old, now, tostring(ns.L[key]))) end
			end
		end
		if n < 20 then fail(scenario, "SKIPPED -- only " .. n .. " earlier readings") end
		if lost > 1 then fail(scenario, lost .. " of " .. n .. " are said again") end
		-- And at login, in the saved list.
		local old, key = sample, sample and ns.RESPELLED[sample]
		ns.db.profile.speech.leftOut = { old }
		ns.ClampSettings(ns.db.profile)
		if ns.db.profile.speech.leftOut[1] ~= ns.L[key] then fail(scenario, "the saved list keeps the old words") end
	end
	Mock.reset()
end
