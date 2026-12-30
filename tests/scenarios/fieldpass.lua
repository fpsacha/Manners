-- An edit left open while the setting it belongs to changes.
local _, H = ...

local function check(name, body)
	local scenario = "fieldpass: " .. name
	Mock.reset()
	Mock.class = "MAGE"
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.drive(scenario, ns)
		ns.Prompt:ExitTest()
		ns.SetMenuView("full")
		ns.OpenOptions("general", true)
		ns.Prompt:ExitTest()
		local UI = ns.WindowUI
		local function show(path)
			UI.Reveal(path)
			local row = UI.RowFor(path)
			assert(row and UI.RowShown(path), "missing control " .. path)
			return row
		end
		body(ns, show, function(reason) H.fail(scenario, reason) end)
		ns.CloseOptions()
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, "guarded: " .. tostring(e.err)) end
	end)
	Mock.reset()
	if not ok then H.fail(scenario, "threw: " .. tostring(err)) end
end

check("the gold reset supersedes a draft in its own box", function(ns, show, fail)
	local p = ns.db.profile
	p.timing.skipSeconds = 300
	local row = show("advanced.skipSeconds")
	assert(row.mark and row.mark:IsShown(), "no reset mark")
	Mock.type(row.box, "2m")
	row.mark:Click()
	if row.box:HasFocus() then fail("the old edit is still active") end
	row.box:ClearFocus()
	if p.timing.skipSeconds ~= ns.defaults.profile.timing.skipSeconds then fail("the edit undid the reset") end
	Mock.type(row.box, "2m")
	row.box:ClearFocus()
	if p.timing.skipSeconds ~= 120 then fail("the next edit was lost") end
end)

check("a disabled duration gives the keyboard back", function(ns, show, fail)
	local p = ns.db.profile
	p.filters.reachableOnly, p.timing.graceSeconds = true, 60
	local row = show("advanced.graceSeconds")
	Mock.type(row.box, "90")
	p.filters.reachableOnly = false
	row:Refresh()
	assert(row.off, "still enabled")
	if row.box:HasFocus() then fail("a grey field took the keyboard") end
	p.filters.reachableOnly = true
	row:Refresh()
	row.box:ClearFocus()
	if p.timing.graceSeconds ~= 60 then fail("a stale draft survived re-enabling") end
end)

check("drafts stay out of the next profile", function(ns, show, fail)
	local function switch(path, text, to, value)
		local row = show(path)
		Mock.type(row.box, text)
		assert(row.box:HasFocus(), "no focus on " .. path)
		ns.db:SetProfile(to)
		local wanted = value(ns.db.profile)
		if row.box:HasFocus() then fail(path .. " still has the keyboard") end
		row.box:ClearFocus()
		if value(ns.db.profile) ~= wanted then fail(path .. " overwrote " .. to) end
	end
	switch("appearance.alpha", "40%", "Raid", function(p) return p.prompt.alpha end)
	switch("advanced.x", "733", "Town", function(p) return p.prompt.x end)
	switch("advanced.format", "Old {name}", "World", function(p) return p.prompt.format end)
	ns.db.profile.speech.enabled = true
	switch("click.phrases", "Old line for {name}", "Solo", function(p) return p.speech.phrases end)
end)

check("a profile change stops listening for a new key", function(ns, show, fail)
	local row = show("general.bindKey")
	row.button:Click("LeftButton")
	assert(ns.WindowWidgets.Capturing() == row, "the key box never opened")
	ns.db:SetProfile("Raid")
	if ns.WindowWidgets.Capturing() or row.button._keyboard then fail("still listening after the switch") end
end)

check("a disabled hold releases the slider", function(ns, show, fail)
	local p = ns.db.profile
	p.filters.reachableOnly = true
	local row = show("advanced.graceSeconds")
	Mock.mouseDown(row.slider)
	Mock.drag(row.slider, 40)
	assert(row.held, "the slider was not held")
	p.filters.reachableOnly, p.timing.graceSeconds = false, 70
	row:Refresh()
	if row.held or row.slider:GetValue() ~= 70 then fail("the disabled thumb kept its old position") end
	Mock.mouseUp(row.slider)
end)

check("a broken duration leaves the previous interval alone", function(ns, show, fail)
	local row = show("advanced.skipSeconds")
	local timing = ns.db.profile.timing
	local function enter(text, expected)
		timing.skipSeconds = 120
		row:Refresh()
		Mock.type(row.box, text)
		Mock.press(row.box, "ENTER")
		if timing.skipSeconds ~= expected then
			fail(text:sub(1, 20) .. " gave " .. tostring(timing.skipSeconds) .. " seconds")
		end
	end
	for _, text in ipairs({ "12 34", "1..2", "1.2.3", "1e999", "3-5", "20%", "1m-30",
		"1m..5m", "23..", string.rep("9", 320) }) do
		enter(text, 120)
	end
	enter("1m30", 90)
	enter("1m .5m", 90)
	enter("1 min. 30 sec.", 90)
	enter("1 min 30 s", 90)
	enter("1,5 min", 90)
	enter("3 Min.", 180)
end)

check("malformed numbers leave the current setting in place", function(ns, show, fail)
	local p = ns.db.profile
	local function enter(row, text)
		Mock.type(row.box, text)
		Mock.press(row.box, "ENTER")
	end
	local opacity = show("appearance.alpha")
	p.prompt.alpha = 0.7
	opacity:Refresh()
	for _, text in ipairs({ "4%5", "40%%", "4 5", "1e999", "nan" }) do
		enter(opacity, text)
		if p.prompt.alpha ~= 0.7 then fail(text .. " changed opacity to " .. tostring(p.prompt.alpha)) end
		p.prompt.alpha = 0.7
		opacity:Refresh()
	end
	enter(opacity, " 55 % ")
	if p.prompt.alpha ~= 0.55 then fail("spaced percent stopped working") end
	local x = show("advanced.x")
	p.prompt.x = 123
	x:Refresh()
	enter(x, "1e999")
	if p.prompt.x ~= 123 then fail("a nonfinite offset moved the prompt") end
	enter(x, " -15,5 ")
	if p.prompt.x ~= -15.5 then fail("negative decimal comma stopped working") end
end)
