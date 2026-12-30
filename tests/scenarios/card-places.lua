-- The fight cards beside a buff prompt with a scale of its own. Where they stand has
-- onerow.lua, groups.lua and carry.lua.
--
-- Every scenario name starts with "card-places: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A warrior, for the class with the most cards on every client.
local function ready(scenario, sw, sh)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = sw, sh
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	return ns
end

-- A prompt with a scale of its own answers in its own units; the fight buttons and the row
-- of cards are placed in the screen's.
do
	local scenario = "card-places: a scaled buff prompt is measured in the screen's own units"
	local ns = ready(scenario, 2000, 1125)
	if ns then
		local prompt = ns.Prompt:GetButton()
		prompt:SetSize(220, 44)
		prompt:SetScale(2)
		prompt.GetCenter = function() return 300, 200 end
		local box = ns.PromptMove.Box()
		if box[1] ~= -400 or box[2] ~= 400 - 562.5 or box[3] ~= 220 or box[4] ~= 44 then
			fail(scenario, ("its middle is at %s, %s, half of it %s by %s"):format(tostring(box[1]), tostring(box[2]), tostring(box[3]), tostring(box[4])))
		end
		-- The row that would stand there keeps clear of all of it.
		prompt.GetCenter = function() return 500, 123.75 end
		ns.db.profile.moments["combat-interrupt-pummel"] = true
		ns.Moments:Refresh()
		local p = ns.Moments.Groups.placed[1]
		if not p then fail(scenario, "SKIPPED -- no card") return end
		if not p.onto or math.abs((p.box[1] + p.box[2]) / 2) < 220 + (p.box[2] - p.box[1]) / 2
			and math.abs((p.box[3] + p.box[4]) / 2 + 562.5 - 2 * 123.75) < 44 + (p.box[4] - p.box[3]) / 2 then
			fail(scenario, ("the row at %s, %s is on the prompt"):format(p.x, p.y))
		end
	end
	Mock.reset()
end
