-- The third pass of 22 December, the eleven class looks (Looks/Archmage.lua,
-- Ebon, Fel, Forge, Frost, Gearworks, Leather, Lightbringer, Stormcaller,
-- Warchief, Wild): what each has to keep in step with the prompt while a
-- verdict stands on it, and where its words, its key and its count go on the
-- painted frame.
--
-- Run on the recording CreateFrame in tests/frametree.lua. Every name starts
-- with "third-looks-class:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local ANNA = { nameplate1 = { "Anna", "Aim" } }
local PAIR = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Brannoc", "Vale" } }
-- The ten that share one shape (Leather keeps its own).
local TEN = { "archmage", "ebon", "fel", "forge", "frost", "gearworks", "lightbringer", "stormcaller", "warchief", "wild" }
local ELEVEN = { "archmage", "ebon", "fel", "forge", "frost", "gearworks", "leather", "lightbringer", "stormcaller", "warchief", "wild" }

local function withTree(scenario, names, body)
	Mock.reset()
	FT.install()
	local restore = strangers(names or {})
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then ok, err = pcall(body, ns, scenario) end
	restore()
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function tick(ns)
	ns.addon:Tick()
	FT.settle()
end

-- The prompt in `style`, painted, nobody owed yet.
local function dress(ns, scenario, style, edit)
	freshPrompt(ns, scenario)
	local p = ns.db.profile.prompt
	p.style, p.effects, p.flashStyle = style, "full", "pulse"
	p.showIcon, p.showSub, p.classicArt = true, true, false
	p.width, p.height = 260, 44
	if edit then edit(p) end
	ns.Prompt:ApplyStyle()
	local look = ns.Prompt:Regions().look
	if not (look and look.key == style) then
		fail(scenario, "SKIPPED -- the look is not in use")
		return nil
	end
	return look, p
end

-- Time passes with nothing pressed: every one-shot finishes.
local function rest(ns, seconds)
	Mock.runTimers(seconds or 3)
	FT.settle()
	tick(ns)
end

local function playing(list)
	local n = 0
	for _, g in ipairs(list or {}) do
		if g:IsPlaying() then n = n + 1 end
	end
	return n
end

-- The lights of a landed buff, as the look keeps them.
local function landing(look)
	if look.landing then return look.landing end
	local out = { look.hotAnim }
	for _, list in ipairs({ look.fountAnims, look.sparkAnims }) do
		for _, g in ipairs(list) do out[#out + 1] = g end
	end
	return out
end

local function other(name) return name == "Anna Aim" and "Brannoc Vale" or "Anna Aim" end

-- Both owed, whoever is on top returned.
local function bothOwed(ns, scenario)
	owe(ns, "Anna Aim")
	owe(ns, "Brannoc Vale")
	tick(ns)
	local top = ns.Prompt:PanelName()
	if top ~= "Anna Aim" and top ~= "Brannoc Vale" then
		fail(scenario, "SKIPPED -- neither of the two owed is on the prompt: " .. tostring(top))
		return nil
	end
	return top
end

-- ------------------------------------------------------------------ 1
-- A buff that landed shows its landing whoever is next, and no arrival plays
-- over it.
for _, style in ipairs(ELEVEN) do
	local scenario = "third-looks-class: " .. style .. " keeps its landing with somebody else owed next"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		-- Alone: what the landing is.
		owe(ns, "Anna Aim")
		tick(ns)
		rest(ns)
		ns.owed["Anna Aim"] = nil
		ns.Prompt:ShowOutcome("cast", "Anna Aim")
		local alone = playing(landing(look))
		if alone < 1 then
			fail(scenario, "SKIPPED -- a landing with nobody owed next plays nothing")
			return
		end
		rest(ns)
		local top = bothOwed(ns, scenario)
		if not top then return end
		rest(ns)
		top = ns.Prompt:PanelName()
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		local lit = playing(landing(look))
		if lit < alone then
			fail(scenario, ("with somebody else owed next %d of the landing's %d lights play"):format(lit, alone))
		end
		if playing(look.arrive) > 0 then fail(scenario, "the arrival plays over the landing") end
		-- And over a refusal.
		rest(ns)
		owe(ns, top)
		tick(ns)
		rest(ns)
		top = ns.Prompt:PanelName()
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		if playing(look.arrive) > 0 then fail(scenario, "the arrival plays over a refusal") end
	end)
end

-- What the landing took from the rime and the vine is back for the next one owed.
for style, list in pairs({ frost = "flakes", wild = "blossoms" }) do
	local scenario = "third-looks-class: " .. style .. " has its " .. list .. " back for the next person owed"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		rest(ns)
		local top = ns.Prompt:PanelName()
		local function up()
			local n = 0
			for _, t in ipairs(look[list]) do if t:GetAlpha() > 0.99 then n = n + 1 end end
			return n
		end
		if up() < #look[list] then fail(scenario, "SKIPPED -- with somebody owed they are not all up") return end
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		Mock.advance(0.5)
		FT.settle()
		if up() > 0 then fail(scenario, "SKIPPED -- the landing did not take them") return end
		rest(ns, 1)
		rest(ns, 1)
		if ns.Prompt:PanelName() ~= other(top) then fail(scenario, "SKIPPED -- the next person owed is not on the prompt") return end
		if up() < #look[list] then
			fail(scenario, ("the next person owed has %d of %d of them"):format(up(), #look[list]))
		end
	end)
end

-- ------------------------------------------------------------------ 2
-- The held light that says somebody is owed comes back after a verdict.

-- Every light of the look, by what it stands at.
local function lights(look)
	local out = {}
	for i, r in ipairs(look.own) do
		if type(r.GetAlpha) == "function" then out[i] = r:GetAlpha() end
	end
	return out
end

local function differ(a, b)
	local n, worst = 0, 0
	for i, v in pairs(a) do
		local d = math.abs(v - (b[i] or 0))
		if d > 0.01 then n, worst = n + 1, math.max(worst, d) end
	end
	return n, worst
end

for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " on Calm lights up again for whoever is owed after a verdict"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style, function(p) p.effects = "calm" end)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		rest(ns)
		local held = lights(look)
		local function after(what)
			rest(ns, 1)
			rest(ns, 1)
			local n, worst = differ(held, lights(look))
			if n > 0 then
				fail(scenario, ("after %s %d of its lights are not where they stood, by up to %.2f"):format(what, n, worst))
			end
		end
		local top = ns.Prompt:PanelName()
		ns.Prompt:ShowOutcome("sent", top, "your spell went out")
		local dark = lights(look)
		if differ(held, dark) < 1 then
			fail(scenario, "SKIPPED -- a verdict takes no light down")
			return
		end
		after("a cast nobody confirmed")
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		after("a refusal")
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		after("a landed buff")

		-- The press in the middle of the fade up: it goes down all the same.
		owe(ns, top)
		tick(ns)
		rest(ns)
		ns.owed["Anna Aim"], ns.owed["Brannoc Vale"] = nil, nil
		rest(ns)
		owe(ns, top)
		ns.addon:Tick()
		if playing(look.calm) < 1 then fail(scenario, "SKIPPED -- a new favour on Calm fades nothing up") return end
		Mock.advance(0.1)
		ns.Prompt:ShowOutcome("sent", top, "your spell went out")
		local n, worst = differ(dark, lights(look))
		if n > 0 then
			fail(scenario, ("a press as the light fades up leaves %d of its lights on under the verdict, by up to %.2f"):format(n, worst))
		end
	end)
end

-- On Full, breathed its fill, the same.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " on Full holds its light again after a cast nobody confirmed"
	withTree(scenario, ANNA, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		owe(ns, "Anna Aim")
		tick(ns)
		for _ = 1, 4 do rest(ns, 4) end
		if not look.pulseSpent then fail(scenario, "SKIPPED -- it has not breathed its fill") return end
		local held = lights(look)
		ns.Prompt:ShowOutcome("sent", "Anna Aim", "your spell went out")
		if differ(held, lights(look)) < 1 then fail(scenario, "SKIPPED -- the verdict took no light down") return end
		rest(ns, 1)
		rest(ns, 1)
		local n, worst = differ(held, lights(look))
		if n > 0 then
			fail(scenario, ("%d of its lights are not where they stood, by up to %.2f"):format(n, worst))
		end
	end)
end

-- ------------------------------------------------------------------ 3
-- Somebody new is greeted once the verdict is over, never under it.
for _, style in ipairs(TEN) do
	for _, kind in ipairs({ "cast", "failed" }) do
		local scenario = ("third-looks-class: %s greets the next face after the verdict, not over it (%s)"):format(style, kind)
		withTree(scenario, PAIR, function(ns)
			local look = dress(ns, scenario, style)
			if not look then return end
			local greeting = look.greet or { look.greetAnim }
			if type(greeting) ~= "table" then greeting = { look.greetAnim } end
			owe(ns, "Anna Aim")
			tick(ns)
			for _ = 1, 4 do rest(ns) end
			if ns.Prompt:PanelName() ~= "Anna Aim" then fail(scenario, "SKIPPED -- the one owed is not on the prompt") return end
			-- Gone from the queue with the press: a passer-by is next.
			ns.owed["Anna Aim"] = nil
			ns.BlockPerson("Anna Aim")
			local before = playing(greeting)
			ns.Prompt:ShowOutcome(kind, "Anna Aim", "Out of range.")
			if before > 0 then fail(scenario, "SKIPPED -- a greeting was playing already") return end
			if playing(greeting) > 0 then fail(scenario, "the greeting plays over the verdict") end
			Mock.advance(0.3)
			ns.addon:Tick()
			if playing(greeting) > 0 then fail(scenario, "a scan under the verdict plays the greeting") end
			Mock.runTimers(1)
			ns.addon:Tick()
			if ns.Prompt:PanelName() ~= "Brannoc Vale" then
				fail(scenario, "SKIPPED -- the passer-by did not come next: " .. tostring(ns.Prompt:PanelName()))
				return
			end
			if playing(greeting) < 1 then fail(scenario, "the verdict over, the new face is not greeted") end
		end)
	end
end

-- ------------------------------------------------------------------ 4
-- The next favour behind a refusal takes breaths of its own.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " breathes for the next person owed after a refusal"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		for _ = 1, 4 do rest(ns, 4) end
		if not look.pulseSpent then fail(scenario, "SKIPPED -- it has not breathed its fill") return end
		local top = ns.Prompt:PanelName()
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		Mock.runTimers(1)
		FT.settle()
		tick(ns)
		tick(ns)
		if ns.Prompt:PanelName() ~= other(top) then fail(scenario, "SKIPPED -- the next person owed is not on the prompt") return end
		if not look.pulse[1]:IsPlaying() then fail(scenario, "nothing breathes for them") end
	end)
end

-- ------------------------------------------------------------------ 5
-- Nothing of a look runs under a prompt that is down.
for _, style in ipairs({ "archmage", "forge", "lightbringer" }) do
	for _, art in ipairs({ "painted", "earlier" }) do
		local scenario = ("third-looks-class: %s runs nothing under a prompt that is down (%s art)"):format(style, art)
		withTree(scenario, ANNA, function(ns)
			local look = dress(ns, scenario, style, function(p) p.classicArt = art == "earlier" end)
			if not look then return end
			tick(ns)
			tick(ns)
			local before = playing(look.idle)
			if before < 1 then fail(scenario, "SKIPPED -- with the prompt up nothing of the look runs") return end
			ns.BlockPerson("Anna Aim")
			-- The clock alone: the login's own timers would put a preview up.
			for _ = 1, 3 do
				Mock.advance(3)
				tick(ns)
			end
			if ns.Prompt:GetButton():IsShown() then fail(scenario, "SKIPPED -- the prompt is still up with nobody left: " .. tostring(ns.Prompt:PanelName())) return end
			if playing(look.idle) > 0 then fail(scenario, playing(look.idle) .. " of its lights run under it") end
			ns.tried["Anna Aim\0*"] = nil
			tick(ns)
			tick(ns)
			if playing(look.idle) ~= before then
				fail(scenario, ("up again, %d of its %d lights run"):format(playing(look.idle), before))
			end
		end)
	end
end
