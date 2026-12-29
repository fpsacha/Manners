-- How long a right-click skips is on People, under After a right-click (on My own
-- buffs for a class with nothing for others), and for your own buffs on My own buffs, with the reminders; the two boxes read seconds and minutes ("12 s", "5 min", "1 h 30 min")
-- and take a typed unit ("5m", "1h"). Each page's reset puts its own back,
-- People's with a rescan; Buffs I give's leaves them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session on `page` as `class`, everything put back.
local function with(scenario, class, page, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.OpenOptions(page)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A value typed into a slider's box and left.
local function type_(row, text)
	row.box:SetFocus()
	row.box:SetText(text)
	row.box:ClearFocus()
end

-- ------------------------------------------------------------------ 1
local scenario = "menupass-skip: the right-click lengths follow Players to skip, open"
for _, class in ipairs({ "MAGE", "HUNTER" }) do
	-- A hunter buffs nobody else: his is with the reminders it quiets.
	local home, section = "people", "people.rightClick"
	if class == "HUNTER" then home, section = "self", "self.when" end
	with(scenario, class, home, function(ns, UI)
		local layout = ns.WindowLayout
		local spot = {}
		for i, sec in ipairs(layout.pages[home].sections) do
			for _, item in ipairs(sec.items or {}) do
				local path = type(item) == "table" and item[1] or item
				spot[path] = { index = i, sec = sec }
			end
			spot[sec.key] = { index = i, sec = sec }
		end
		for _, path in ipairs({ "advanced.skipSeconds" }) do
			local at = spot[path]
			if not at then
				fail(scenario, class .. ": " .. path .. " is not on " .. home)
			else
				if at.sec.key ~= section then fail(scenario, class .. ": " .. path .. " is in " .. tostring(at.sec.key)) end
				if at.sec.fold then fail(scenario, class .. ": " .. path .. " is in a fold") end
				if home == "people" and not (spot["people.skip"] and at.index == spot["people.skip"].index - 1) then
					fail(scenario, class .. ": After a right-click does not come right before Players to skip")
				end
			end
			-- 1.12.1: the Simple view keeps only the essentials; the lengths are in the full view.
			if UI.PageOf(path) ~= home then fail(scenario, class .. ": " .. path .. " is on the page " .. tostring(UI.PageOf(path))) end
			if not UI.RowShown(path) then fail(scenario, class .. ": " .. path .. " is not drawn on " .. home) end
		end
		-- My own buffs' own length, and the choices after it, are with the
		-- reminders they quiet.
		ns.OpenOptions("self")
		for _, path in ipairs({ "advanced.ownSkipMinutes", "advanced.ownSkipChoices" }) do
			local at = UI.Where(path)
			if not (at and at.page == "self" and at.sec.key == "self.when") then
				fail(scenario, class .. ": " .. path .. " is not under When reminders appear")
			elseif not UI.RowShown(path) then
				fail(scenario, class .. ": " .. path .. " is not drawn on My own buffs")
			end
		end
	end)
end

-- ------------------------------------------------------------------ 2
scenario = "menupass-skip: the box reads seconds and minutes"
with(scenario, "MAGE", "people", function(ns, UI)
	local secs, mins = UI.RowFor("advanced.skipSeconds"), nil
	if not (secs and secs.box) then
		fail(scenario, "no slider row for a right-click's length")
		return
	end
	local timing = ns.db.profile.timing
	local function reads(row, field, value, want)
		timing[field] = value
		UI.Refresh()
		if row.box:GetText() ~= want then
			fail(scenario, ("%s at %s reads %q, not %q"):format(field, tostring(value), tostring(row.box:GetText()), want))
		end
	end
	reads(secs, "skipSeconds", 12, "12 s")
	reads(secs, "skipSeconds", 90, "1 min 30 s")
	reads(secs, "skipSeconds", 300, "5 min")
	reads(secs, "skipSeconds", 1800, "30 min")
	-- The slider ends where its thumb is of use; the box takes up to 30 minutes.
	if secs.low:GetText() ~= "3 s" or secs.high:GetText() ~= "10 min" then
		fail(scenario, ("the ends read %q and %q"):format(tostring(secs.low:GetText()), tostring(secs.high:GetText())))
	end
	-- Your own buffs' is on My own buffs.
	ns.OpenOptions("self")
	mins = UI.RowFor("advanced.ownSkipMinutes")
	if not (mins and mins.box) then fail(scenario, "no slider row for your own buffs' length") return end
	reads(mins, "ownSkipMinutes", 0, "Same as for others")
	reads(mins, "ownSkipMinutes", 90, "1 h 30 min")
	reads(mins, "ownSkipMinutes", 15, "15 min")
	reads(mins, "ownSkipMinutes", 120, "2 h")
end)

-- ------------------------------------------------------------------ 3
scenario = "menupass-skip: a length typed with a unit is kept in the setting's own"
with(scenario, "MAGE", "people", function(ns, UI)
	local secs, mins = UI.RowFor("advanced.skipSeconds"), nil
	if not (secs and secs.box) then
		fail(scenario, "no slider row for a right-click's length")
		return
	end
	local timing = ns.db.profile.timing
	local function typed(row, field, text, want)
		timing[field] = (field == "skipSeconds") and 12 or 7
		UI.Refresh()
		type_(row, text)
		if timing[field] ~= want then
			fail(scenario, ("%q typed into %s gave %s, not %s"):format(text, field, tostring(timing[field]), tostring(want)))
		end
	end
	typed(secs, "skipSeconds", "5m", 300)
	typed(secs, "skipSeconds", "45", 45)
	typed(secs, "skipSeconds", "1h", 1800)
	typed(secs, "skipSeconds", "2 Min.", 120)
	typed(secs, "skipSeconds", "1m30", 90)
	ns.OpenOptions("self")
	mins = UI.RowFor("advanced.ownSkipMinutes")
	if not (mins and mins.box) then fail(scenario, "no slider row for your own buffs' length") return end
	typed(mins, "ownSkipMinutes", "2h", 120)
	typed(mins, "ownSkipMinutes", "1h30", 90)
	typed(mins, "ownSkipMinutes", "20", 20)
end)

-- ------------------------------------------------------------------ 4
scenario = "menupass-skip: search finds the right-click length"
with(scenario, "MAGE", "who", function(ns, UI)
	local function rank(query, n)
		local found = ns.WindowSearch.Find(query, UI.SearchEntries(), 8)
		for i = 1, math.min(n, #found) do
			local ref = found[i].ref or {}
			local path = ref.via or ref.path
			if path == "advanced.skipSeconds" or path == "advanced.ownSkipMinutes" then return end
		end
		local seen = {}
		for i, e in ipairs(found) do seen[i] = tostring((e.ref or {}).via or (e.ref or {}).path) end
		fail(scenario, ("%q: neither length is in the top %d (found %s)"):format(query, n, table.concat(seen, ", ")))
	end
	rank("longer", 3)
	rank("right click", 3)
	rank("skip", 8)
end)

-- ------------------------------------------------------------------ 5
scenario = "menupass-skip: Who to skip's reset puts the lengths back and rescans, Buffs I give's leaves them"
with(scenario, "MAGE", "people", function(ns, UI)
	local Page = ns.OptionsPage
	local timing, defaults = ns.db.profile.timing, ns.defaults.profile.timing
	local scans = 0
	local real = ns.addon.StartScanner
	ns.addon.StartScanner = function(...) scans = scans + 1 return real(...) end
	local function press(pageId)
		local ok, answer = pcall(Page.ResetPage, pageId)
		if not ok or answer ~= true then fail(scenario, pageId .. " reset did not run: " .. tostring(answer)) end
	end
	timing.skipSeconds, timing.ownSkipMinutes = 600, 45
	timing.scanInterval = 1.5
	press("who")
	-- How often Manners looks is on that page: the scanner is started again at the default.
	if timing.scanInterval ~= defaults.scanInterval then fail(scenario, "Buffs I give's reset left scanInterval at " .. tostring(timing.scanInterval)) end
	if scans == 0 then fail(scenario, "Buffs I give's reset put the scan interval back and left the scanner at the old one") end
	scans = 0
	if timing.skipSeconds ~= 600 or timing.ownSkipMinutes ~= 45 then
		fail(scenario, "Buffs I give's reset put the right-click lengths back")
	end
	press("people")
	ns.addon.StartScanner = real
	if timing.ownSkipMinutes ~= 45 then fail(scenario, "People's reset put back the length for your own buffs, which is on My own buffs") end
	press("self")
	if timing.skipSeconds ~= defaults.skipSeconds then fail(scenario, "Who to skip's reset left skipSeconds at " .. tostring(timing.skipSeconds)) end
	if timing.ownSkipMinutes ~= defaults.ownSkipMinutes then fail(scenario, "My own buffs' reset left ownSkipMinutes at " .. tostring(timing.ownSkipMinutes)) end
	if scans == 0 then fail(scenario, "Who to skip's reset did not rescan") end
end)
