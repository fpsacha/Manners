-- Every page of the options window opens with a line under its title saying
-- what the page is for (WindowPage.lua, PaintBlurb; Layout.lua, `blurb`).
--
-- Every scenario name starts with "menupass-blurb:".
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- Where a region's top and bottom are, down from the top of the page.
local function span(UI, r)
	local _, top = FT.span(UI.view.child, "y")
	local lo, hi = FT.span(r, "y")
	if not (top and lo and hi) then return nil end
	return top - hi, top - lo
end

-- Where the first section with a drawn title or row starts.
local function firstTop(UI)
	local best
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		-- (What stands on the cloth is over the hem, as it should be.)
		local frames = {}
		if sec.title and sec.title:IsShown() then frames[#frames + 1] = sec.title end
		if sec.button and sec.button:IsShown() then frames[#frames + 1] = sec.button end
		for _, e in ipairs(sec.entries) do
			if e.row and not sec.def.cloth and e.row.frame:IsShown() then frames[#frames + 1] = e.row.frame end
		end
		for _, f in ipairs(frames) do
			local t = span(UI, f)
			if t and (not best or t < best) then best = t end
		end
	end
	return best
end

local function with(scenario, class, body)
	Mock.reset()
	FT.install()
	local known, playerSpell = rawget(_G, "IsSpellKnown"), rawget(_G, "IsPlayerSpell")
	local ok, err = pcall(function()
		Mock.class = class
		local ns = load(scenario)
		if not ns then return end
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "IsSpellKnown", known)
	rawset(_G, "IsPlayerSpell", playerSpell)
	Mock.inCombat = false
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The line of the open page: in the head, under the name, whole, and the page under the hem.
local function check(scenario, ns, UI, what)
	local head, line = UI.header, UI.header.line
	local text = line:GetText() or ""
	-- Home's line says what the next press does (blurbNow): nothing on the prompt, no line.
	if UI.page == "general" and ns.OptionsPage.PressLine() == "" then
		if text ~= "" then fail(scenario, what .. ": a line with nothing to say: " .. text) end
		return
	end
	if text == "" then fail(scenario, what .. ": no line under the name") return end
	local _, titleBottom = span(UI, head.title)
	local lineTop, lineBottom = span(UI, line)
	if not (titleBottom and lineTop) then fail(scenario, what .. ": the name or the line has no place") return end
	if lineTop < titleBottom - 0.5 then
		fail(scenario, ("%s: the line (%s) starts inside the name (ends %s)"):format(what, tostring(lineTop), tostring(titleBottom)))
	end
	local jumps = head.jumps:IsShown() and span(UI, head.jumps) or UI.HEADER - 11
	if lineBottom > jumps + 0.5 then fail(scenario, ("%s: the line (%s) runs into what is under it (%s)"):format(what, tostring(lineBottom), tostring(jumps))) end
	local first = firstTop(UI)
	if UI.view.top ~= UI.HEADER or first and first < 0 then
		fail(scenario, ("%s: the page (%s, %s) starts over the hem (%s)"):format(what, tostring(UI.view.top), tostring(first), tostring(UI.HEADER)))
	end
end

do
	local scenario = "menupass-blurb: each page says what it is for"
	-- The layout: a short line on every page.
	with(scenario, "MAGE", function(ns)
		for id, page in pairs(ns.WindowLayout.pages) do
			local b = page.blurb
			if type(b) ~= "string" or b == "" then
				fail(scenario, id .. " has no blurb")
			elseif #b > 120 then
				fail(scenario, id .. "'s blurb is " .. #b .. " characters")
			end
		end
	end)
	-- Drawn: the hunter's sidebar holds every page, a rogue the quiet ones.
	for _, class in ipairs({ "HUNTER", "MAGE" }) do
		with(scenario, class, function(ns, UI)
			ns.OpenOptions()
			local ids = {}
			for _, group in ipairs(ns.WindowLayout.groups) do
				for _, id in ipairs(group) do
					if UI.visiblePages[id] then ids[#ids + 1] = id end
				end
			end
			if #ids < 8 then fail(scenario, class .. " sees only " .. #ids .. " pages") end
			for _, view in ipairs({ "full", "simple" }) do
				ns.SetMenuView(view)
				for _, id in ipairs(ids) do
					ns.OpenOptions(id)
					check(scenario, ns, UI, class .. " " .. id .. " in the " .. view .. " view")
				end
			end
			ns.SetMenuView("full")
		end)
	end
	-- The next page's line takes its place.
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("who")
		local was = UI.header.line:GetText()
		ns.OpenOptions("quiet")
		if UI.page ~= "quiet" or UI.header.line:GetText() == was then fail(scenario, "Buffs I give's line is still over When I hold back") end
	end)
end
