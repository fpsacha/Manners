-- For the achievements' scenarios (tests/scenarios/achievements-*.lua): one
-- session of the module on a clock of its own, and the dates to set it to.
-- The mock's date() answers noon of every day: here it reads the wall clock
-- handed to it, through `shift`, the seconds this computer's clock is ahead at
-- that moment (a change of the clocks is a shift that changes).
--
-- dofile(dir .. "/tests/achievements_clock.lua")(H) answers the helpers.

local DAY = 86400

-- Seconds since 1970 of a date, and back (the proleptic calendar, by Hinnant's
-- civil-days sums).
local function epochOf(y, m, d, hour, min)
	if m <= 2 then y, m = y - 1, m + 12 end
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local doy = math.floor((153 * (m - 3) + 2) / 5) + d - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return (era * 146097 + doe - 719468) * DAY + (hour or 12) * 3600 + (min or 0) * 60
end
local function partsOf(at)
	local z = math.floor(at / DAY) + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local d, m, y = doy - math.floor((153 * mp + 2) / 5) + 1, mp < 10 and mp + 3 or mp - 9, yoe + era * 400
	if m <= 2 then y = y + 1 end
	return y, m, d, math.floor(at % DAY / 3600)
end

-- A settle as the core tells it: GetTime() is the clock a refusal names.
local function settled(api, name, debt, pending, spell)
	api:Fire("Favour.Settled", name, debt, pending, spell)
	return GetTime()
end
-- The moment a refusal can still come in is over: the goals are settled.
local function over() Mock.runTimers(3) end
local function owed(class) return { at = GetTime(), class = class or "MAGE" } end

-- Everything there is to learn is learned, and every switch a goal may wait for is
-- on: `learnAll` in env.setup, `allOn` in env.loaded.
local function learnAll()
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
end
local function allOn(ns)
	local profile = ns.db.profile
	for _, key in ipairs({ "asked", "ask", "cures", "courtesyTarget", "courtesyRefresh", "courtesyPortals",
		"courtesyHealthstones", "courtesySummons", "courtesySoulstone", "courtesySlowFall", "courtesyLevitate",
		"courtesyWaterWalking" }) do profile.sources[key] = true end
	profile.prompt.thankEmote = true
end

return function(H)
	local fail, load, drive = H.fail, H.load, H.drive

	-- One session of the module on that clock, starting at `at`, its record empty.
	-- body(ns, api, st, go): go(at) puts the clock there, what came before settled. `env.setup` runs on the
	-- reset mock, `env.rows` is the favour ledger it is first switched on with,
	-- `env.before(ns)` runs before the module loads and `env.loaded(ns)` after it,
	-- before its first frame; `env.modules` are the other optional folders loaded
	-- after it, and `env.saved` is a record it had: loadModule puts it back once the
	-- module's files have run, as the client does.
	local function clocked(scenario, at, env, body)
		Mock.reset()
		MannersAchievementsDB = nil
		if env.setup then env.setup() end
		local shift = env.shift or function() return 0 end
		local realDate = rawget(_G, "date")
		rawset(_G, "date", function(fmt, when)
			when = when or time()
			local y, m, d, hour = partsOf(when + shift(when))
			if fmt == "%Y%m%d" then return ("%04d%02d%02d"):format(y, m, d) end
			if fmt == "%Y-%m-%d" then return ("%04d-%02d-%02d"):format(y, m, d) end
			if fmt == "%H" then return ("%02d"):format(hour) end
			if fmt == "*t" then return { year = y, month = m, day = d, hour = hour, min = 0, sec = 0 } end
			return realDate(fmt, when)
		end)
		Mock.epoch = at
		if env.rows then
			Mock.sv.char = { ledger = { entries = env.rows,
				totals = { received = 0, returned = 0, letGo = 0, group = 0, strangers = 0 } } }
		end
		local ok, err = pcall(function()
			local ns = load(scenario, true)
			if not ns then return end
			if not env.rows then drive(scenario, ns) else ns.addon:OnInitialize() end
			if env.before then env.before(ns) end
			if env.saved then
				local key = MannersAPI:Plain(UnitGUID("player")) .. ":" .. select(2, UnitClass("player"))
				MannersAchievementsDB = { characters = { [key] = env.saved } }
			end
			if not H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc") then return end
			for _, module in ipairs(env.modules or {}) do
				if not H.loadModule(scenario, ("Modules/%s/Manners_%s.toc"):format(module, module)) then return end
			end
			if env.loaded then env.loaded(ns) end
			-- The first frame: every module is loaded.
			Mock.runTimers(0)
			local function go(when)
				if when - Mock.epoch > 3 then over() end
				Mock.advance(when - Mock.epoch)
			end
			body(ns, MannersAPI, ns.Achievements.State(), go)
			for _, e in ipairs(ns.errors or {}) do
				if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
			end
		end)
		rawset(_G, "date", realDate)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	return { DAY = DAY, epochOf = epochOf, clocked = clocked, settled = settled, over = over, owed = owed,
		learnAll = learnAll, allOn = allOn }
end
