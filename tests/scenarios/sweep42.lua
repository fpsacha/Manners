-- The sweep of 26 December 2026: what three players' reports of a missing
-- prompt led to, and what a reading of the options found.
--
-- Every scenario name starts with "sweep42:".

local dir, H = ...
local fail = H.fail

do
	local scenario = "sweep42: a plate that stood through a loading screen is still known"
	local saved = rawget(_G, "UnitExists")
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		rawset(_G, "UnitExists", function(u) return u == "player" or u == "nameplate3" end)
		ns.nameplateUnits.nameplate7 = true
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, true)
		if ns.nameplateUnits.nameplate3 ~= true then fail(scenario, "nameplate3 stands and is not on the list") end
		if ns.nameplateUnits.nameplate7 then fail(scenario, "a plate that is gone was kept") end
		if ns.nameplateUnits.nameplate4 then fail(scenario, "a plate nobody holds was listed") end
	end)
	rawset(_G, "UnitExists", saved)
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
