-- The third pass over the suites themselves: what the shared helpers of
-- tests/scenarios.lua promise the files that lean on them.

local dir, H = ...
local fail, load = H.fail, H.load

-- H.looks() is what a file loops over to hold every look to something: a look
-- it left out would be in no check at all, and nothing would say so.
do
	local scenario = "third-suite: every look the picker offers is on the list the checks share"
	Mock.reset()
	local ns = load(scenario)
	if ns then
		local listed, n = {}, 0
		for _, key in ipairs(H.looks()) do
			if listed[key] then fail(scenario, key .. " is listed twice") end
			listed[key] = true
		end
		for key in pairs((ns.Looks.Choices())) do
			n = n + 1
			if not listed[key] then fail(scenario, key .. " is not on it") end
			listed[key] = nil
		end
		for key in pairs(listed) do fail(scenario, key .. " is on it and is no look the picker offers") end
		if n < 3 then fail(scenario, "SKIPPED -- the picker offers no looks") end
	end
	Mock.reset()
end
