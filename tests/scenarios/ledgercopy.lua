-- The ledger's Copy names button (LedgerCopy.lua; asked for in the Discord's
-- #help): the names on the tab being read, each once, newest first, with the
-- class in brackets, in a read-only box that is selected when it opens.
--
-- Every scenario name starts with "ledgercopy:" so the mutations in
-- tests/mutations/ledgercopy.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function fresh(ns)
	wipe(ns.owed)
	ns.db.char.ledger = nil
	ns.Ledger.Load()
end

-- Two people who buffed you (one of them twice), two you buffed, and one of
-- no known class.
local function busy(ns)
	local L = ns.Ledger
	L.Received({ name = "Anna Aim", class = "PRIEST", key = 21562 })
	Mock.advance(60)
	L.Settled("Gwen Hollow", nil, { inGroup = true, class = "MAGE" }, 1459)
	Mock.advance(60)
	L.Received({ name = "Brannoc Vale", class = "WARRIOR", key = 6673 }, true)
	Mock.advance(60)
	L.Settled("Gwen Hollow", nil, { inGroup = true, class = "MAGE" }, 1459)
	Mock.advance(60)
	L.Settled("Walker Nobody", nil, { inGroup = false }, 1459)
	Mock.advance(60)
end

local function with(scenario, body)
	Mock.reset()
	local saved = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
	rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", { PRIEST = "Priest", MAGE = "Mage", WARRIOR = "Warrior" })
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then
		ok, err = pcall(function()
			drive(scenario, ns)
			Mock.advance(60)
			fresh(ns)
			body(ns)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", saved)
	Mock.modifiers = {}
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function open(ns, tab)
	ns.addon:HandleSlash("ledger")
	local window = ns.Ledger.Window()
	for _, t in ipairs(window and window.tabs or {}) do
		if t.key == tab then t.scripts.OnClick(t) end
	end
	return window
end

do
	local scenario = "ledgercopy: each name once, newest first, with its class"
	with(scenario, function(ns)
		busy(ns)
		local text, count = ns.LedgerCopy.Text("all")
		local want = "Walker Nobody\nGwen Hollow (Mage)\nBrannoc Vale (Warrior)\nAnna Aim (Priest)"
		if text ~= want then fail(scenario, "every row's names read: " .. tostring(text):gsub("\n", " / ")) end
		if count ~= 4 then fail(scenario, "counted " .. tostring(count) .. " names, not 4") end
		local favours = ns.LedgerCopy.Text("favours")
		if favours ~= "Brannoc Vale (Warrior)\nAnna Aim (Priest)" then
			fail(scenario, "the favours tab's names read: " .. tostring(favours):gsub("\n", " / "))
		end
		local given = ns.LedgerCopy.Text("given")
		if given ~= "Walker Nobody\nGwen Hollow (Mage)" then
			fail(scenario, "the buffs given tab's names read: " .. tostring(given):gsub("\n", " / "))
		end
	end)
end

do
	local scenario = "ledgercopy: the button opens the tab's names, selected and read-only"
	with(scenario, function(ns)
		local window = open(ns, "all")
		if not (window and window:IsShown() and window.copy) then
			fail(scenario, "SKIPPED -- the ledger window has no Copy names button")
			return
		end
		if window.copy:IsShown() then fail(scenario, "Copy names shows on an empty ledger") end
		busy(ns)
		if not window.copy:IsShown() then
			fail(scenario, "Copy names is hidden with names in the list")
			return
		end
		if window.copy.label:GetText() ~= ns.L["Copy names"] then
			fail(scenario, "the button reads " .. tostring(window.copy.label:GetText()))
		end
		if type(window.copy.tip) ~= "string" or window.copy.tip == "" then
			fail(scenario, "the button has no tooltip")
		end

		-- The tab being read is the one copied.
		open(ns, "given")
		window.copy.scripts.OnClick(window.copy)
		local copy = ns.LedgerCopy.Window()
		if not (copy and copy:IsShown()) then
			fail(scenario, "a click on Copy names opened nothing")
			return
		end
		local box = copy.box
		if box:GetText() ~= "Walker Nobody\nGwen Hollow (Mage)" then
			fail(scenario, "on the buffs given tab the box holds: " .. tostring(box:GetText()):gsub("\n", " / "))
		end
		if not box.hint:IsShown() then fail(scenario, "the box opens without saying Ctrl+C copies it") end

		-- Ctrl+C says Copied for a moment; C alone does not.
		Mock.fire(box, "OnKeyDown", "C")
		if box.copied:IsShown() then fail(scenario, "Copied showed without Ctrl") end
		Mock.modifiers = { ctrl = true }
		Mock.fire(box, "OnKeyDown", "C")
		if not box.copied:IsShown() then fail(scenario, "Ctrl+C did not show Copied") end
		Mock.runTimers(3.1)
		if box.copied:IsShown() then fail(scenario, "Copied stayed on") end
		Mock.modifiers = {}

		-- Read-only: typing is put back.
		local held = box.fixed
		box:SetText("typed over")
		Mock.fire(box, "OnTextChanged", true)
		if box:GetText() ~= held then fail(scenario, "the box can be typed in") end

		-- Another tab, pressed again: the box follows.
		open(ns, "favours")
		window.copy.scripts.OnClick(window.copy)
		if box:GetText() ~= "Brannoc Vale (Warrior)\nAnna Aim (Priest)" then
			fail(scenario, "on the favours tab the box holds: " .. tostring(box:GetText()):gsub("\n", " / "))
		end
		copy.close:Click()
		if copy:IsShown() then fail(scenario, "Close left the window up") end

		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
end
