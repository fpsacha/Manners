-- Hunt 41: a hunter's pet, and other people's casts.
--
-- HunterPet.lua hears every unit's UNIT_SPELLCAST_SUCCEEDED, _FAILED and _INTERRUPTED. On
-- WoW Forever and retail the payload of a cast by anybody but you or your pet is hidden,
-- the unit's token with it (Blizzard_APIDocumentationGenerated, UnitDocumentation.lua:
-- SecretWhenUnitSpellCastRestricted = true, on the forever and live branches), and an
-- addon that compares a hidden value gets a Lua error. Plain Lua 5.1 cannot show that (==
-- on a userdata answers false), so this file watches: while an event is handed over, a
-- line of HunterPet.lua that compares a local holding a hidden value is written down.
--
-- Every name starts with "hunt41-api:".

local dir, H = ...
local fail, load, freshPrompt = H.fail, H.load, H.freshPrompt

local FILE = "Modules/Pets/HunterPet.lua"
local compares, guardedBy = {}, {}
do
	local n = 0
	for line in io.lines(dir .. "/" .. FILE) do
		n = n + 1
		local code = line:gsub("%-%-.*$", "")
		guardedBy[n] = code:match('if event == "([%u_]+)" and ')
		for name in code:gmatch("([%w_%.]+)%s*[~=]=") do
			compares[n] = compares[n] or {}
			compares[n][name] = line:gsub("^%s+", "")
		end
	end
end

-- The event as the client hands it to the frame, where it asked for it, and what
-- HunterPet.lua compared that it may not.
local function hear(frame, event, ...)
	local seen = {}
	debug.sethook(function(_, line)
		if not compares[line] then return end
		local source = debug.getinfo(2, "S").source:gsub("\\", "/")
		if source:sub(-#FILE) ~= FILE then return end
		-- A line that asks for another event first never gets to the comparison.
		if guardedBy[line] and guardedBy[line] ~= event then return end
		local i = 1
		while true do
			local name, value = debug.getlocal(2, i)
			if not name then break end
			if compares[line][name] and issecretvalue(value) then
				seen[#seen + 1] = FILE .. ":" .. line .. " compares the hidden " .. name
			end
			i = i + 1
		end
	end, "l")
	local ok, err = pcall(Mock.deliver, frame, event, ...)
	debug.sethook()
	if not ok then seen[#seen + 1] = tostring(err) end
	return seen
end

for _, flavour in ipairs({ "camelot", "mainline", "vanilla" }) do
	for _, event in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
		local scenario = "hunt41-api: " .. flavour .. ": a hunter near somebody else's " .. event
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "HUNTER"
		local ns = load(scenario)
		if ns then
			freshPrompt(ns, scenario)
			ns.BuildQueue()
			if not (ns.Beast and ns.Beast.frame) then
				fail(scenario, "SKIPPED -- the hunter's pet listens to nothing")
			else
				-- The near miss: your own cast, plain on every client. (Mock.deliver hides
				-- everybody else's on WoW Forever and retail, as the client does; Classic
				-- Era's stays plain.)
				local own = hear(ns.Beast.frame, event, "player", "Cast-1", 75)
				if #own > 0 then fail(scenario, "your own cast: " .. table.concat(own, "; ")) end
				local other = hear(ns.Beast.frame, event, "party1", "Cast-2", 1459)
				if #other > 0 then
					fail(scenario, "a Lua error at every cast in sight: " .. table.concat(other, "; "))
				end
			end
		end
		Mock.reset()
	end
end
