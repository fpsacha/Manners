-- The hunt of 2026-12-25 through the fight and the list: a list above the
-- prompt that gets shorter under the cursor, and who the fight's rota leaves
-- out where one cast lands on the whole group.
--
-- Every scenario name starts with "hunt41-fight:".

local dir, H = ...
local fail, load = H.fail, H.load

local function flat(text) return (tostring(text):gsub("\n", " / ")) end

local function guarded(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- ------------------------------------------------------------ 1. the list above
-- Anna on the prompt; Bert, Cara and Dane listed. `leaver` goes from the queue
-- altogether while the cursor rests on line `at`. The cursor does not move, so
-- what counts is the button at the height on the screen where it rests.

local function rowName(r, i)
	local row = r.rowButtons[i] and r.rowButtons[i].mannersRow
	-- The first name: off Forever the second word is a realm.
	return row and row.name and row.name:match("^%a+")
end

-- How high line `i`'s button was last laid (Rows.lua, Lay; the mock's GetPoint
-- does not answer with the anchor set).
local function height(r, i)
	return r.rowButtons[i].mannersRow.laidY
end

-- The shown name button at that height, or nil.
local function buttonAt(r, y)
	for i, button in ipairs(r.rowButtons) do
		local own = button:IsVisible() and height(r, i)
		if own and math.abs(own - y) < 1 then return button end
	end
end

local function click(button)
	if not button then return nil end
	if button.scripts.PreClick then button.scripts.PreClick(button, "LeftButton", true) end
	local ran = button.attributes.macrotext1 or button.attributes.macrotext
	if button.scripts.PostClick then button.scripts.PostClick(button, "LeftButton", true) end
	return ran
end

local NAMES = { "Bert", "Cara", "Dane" }

local function shorter(scenario, above, at, leaver)
	Mock.reset()
	Mock.class = "MAGE"
	local names = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bert", "Beside" },
		nameplate3 = { "Cara", "Close" }, nameplate4 = { "Dane", "Dusk" } }
	local restore = H.strangers(names)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		Mock.timers = {}
		ns.db.profile.sources.strangers = true
		ns.db.profile.speech.enabled = false
		local p = ns.db.profile.prompt
		p.showQueue, p.queueRows, p.clickRows, p.style = true, 3, true, "glass"
		if above then
			-- The bottom of the screen, as in par-core1's list above the prompt.
			p.point, p.relPoint, p.x, p.y = "BOTTOM", "BOTTOM", 0, 80
			ns.Prompt:GetButton().GetCenter = function() return 100, 100 end
		end
		ns.Prompt:ApplyStyle()
		ns.addon:Tick()
		local r = ns.Prompt:Regions()
		if (ns.Prompt.state.queueAbove and true or false) ~= above then
			fail(scenario, "SKIPPED -- the list is on the other side of the prompt")
			return
		end
		for i, name in ipairs(NAMES) do
			if rowName(r, i) ~= name then
				fail(scenario, "SKIPPED -- line " .. i .. " does not start as " .. name .. ": " .. tostring(rowName(r, i)))
				return
			end
		end
		local y = height(r, at)
		local under = r.rowButtons[at]
		under.scripts.OnEnter(under)
		names["nameplate" .. (leaver + 1)] = nil
		ns.nameplateUnits["nameplate" .. (leaver + 1)] = nil
		wipe(ns.passersBy)
		Mock.advance(0.4)
		Mock.runTimers(0)
		ns.addon:Tick()
		for i = 1, 3 do
			if rowName(r, i) == NAMES[leaver] then
				fail(scenario, "SKIPPED -- " .. NAMES[leaver] .. " is still listed")
				return
			end
		end
		if not above and height(r, 1) == height(r, 2) then
			fail(scenario, "SKIPPED -- the lines have no heights of their own")
			return
		end
		local ran = click(buttonAt(r, y))
		if not (ran and ran:find(NAMES[at], 1, true)) then
			fail(scenario, ("the cursor rests on %s; %s left the list, and a click there casts: %s")
				:format(NAMES[at], NAMES[leaver], flat(ran)))
		end
		guarded(scenario, ns)
	end)
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

for _, case in ipairs({ { 2, 3 }, { 2, 1 }, { 1, 3 } }) do
	local at, leaver = case[1], case[2]
	local what = ("the cursor on line %d keeps its person when line %d leaves"):format(at, leaver)
	shorter("hunt41-fight: list above, " .. what, true, at, leaver)
	-- The same with the list below the prompt, which holds.
	shorter("hunt41-fight: list below, " .. what, false, at, leaver)
end
