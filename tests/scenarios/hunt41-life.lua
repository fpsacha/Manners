-- Hunt 41, the settings' repair (Core.lua, ClampSettings): the consumables button's place
-- and the combat prompt's sliders were left as a damaged or hand-edited file had them,
-- where the prompt's own place and sliders are put right.
--
-- Every scenario name starts with "hunt41-life:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- One session with `edit(profile)` made in the file and the repair run over it.
local function repaired(scenario, edit, body)
	Mock.reset()
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local ok, err = pcall(function()
			edit(ns.db.profile)
			ns.ClampSettings()
			body(ns.db.profile, ns.defaults.profile)
		end)
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

local function place(at) return ("%s %s %s %s"):format(tostring(at.point), tostring(at.relPoint), tostring(at.x), tostring(at.y)) end

for _, case in ipairs({
	{ text = "an anchor there is none of", field = "point", value = "banana" },
	{ text = "an anchor of the screen there is none of", field = "relPoint", value = "" },
	{ text = "an offset no screen has", field = "x", value = 1e9 },
}) do
	local scenario = "hunt41-life: the consumables button's place is put right as the prompt's is: " .. case.text
	repaired(scenario, function(profile)
		profile.prompt[case.field] = case.value
		profile.supplies[case.field] = case.value
	end, function(profile)
		if profile.prompt[case.field] == case.value then
			fail(scenario, "SKIPPED -- the prompt's own place was not put right: " .. place(profile.prompt))
		elseif profile.supplies[case.field] == case.value then
			fail(scenario, "the button's place was left as the file had it: " .. place(profile.supplies))
		end
	end)
end

do
	local scenario = "hunt41-life: a place the player gave the consumables button is left alone"
	repaired(scenario, function(profile)
		local s = profile.supplies
		s.point, s.relPoint, s.x, s.y = "CENTER", "CENTER", -412, 96
	end, function(profile)
		if place(profile.supplies) ~= "CENTER CENTER -412 96" then fail(scenario, "it was moved to " .. place(profile.supplies)) end
	end)
end

do
	local scenario = "hunt41-life: the combat prompt's sliders are held to their ends"
	local OFF = { cardSize = { -50, 75, 200 }, health = { 1e9, 5, 90 }, mana = { 1e9, 5, 90 }, perLine = { -3, 0, 16 } }
	repaired(scenario, function(profile)
		for key, case in pairs(OFF) do profile.moments[key] = case[1] end
	end, function(profile)
		local wrong = {}
		for key, case in pairs(OFF) do
			local value = profile.moments[key]
			if value < case[2] or value > case[3] then wrong[#wrong + 1] = key .. " " .. tostring(value) end
		end
		table.sort(wrong)
		if #wrong > 0 then fail(scenario, "left as the file had them: " .. table.concat(wrong, ", ")) end
	end)
end

-- A size that is no number (0/0, which every comparison lets through) goes back to its default, which a narrow prompt has no room for.
do
	local scenario = "hunt41-life: an icon size put back to its default fits the prompt"
	repaired(scenario, function(profile)
		profile.prompt.width = 80
		profile.prompt.iconSize = 0 / 0
	end, function(profile)
		local p = profile.prompt
		if p.iconSize ~= 20 then fail(scenario, ("a prompt %s wide holds an icon of %s"):format(tostring(p.width), tostring(p.iconSize))) end
	end)
end
