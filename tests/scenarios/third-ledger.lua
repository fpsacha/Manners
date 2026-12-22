-- The favour ledger, its Copy names window, the small box of buffs given and
-- the notes of What's new: the third pass of December 2026.
--
-- Every scenario name starts with "third-ledger:" so the mutations in
-- tests/mutations/third-ledger.py can name the one that has to catch them.
-- Globals a scenario replaces are put back after it, whether it finished or
-- threw.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "GetCurrentKeyBoardFocus", "LOCALIZED_CLASS_NAMES_MALE",
	"MenuUtil", "CreateFrame" }

-- One driven session with an empty ledger and body(ns) run.
local function with(scenario, body, before)
	Mock.reset()
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local fonts = LibStub("LibSharedMedia-3.0").media.font
	local faces = {}
	for key, file in pairs(fonts) do faces[key] = file end
	local restore
	local ok, err = pcall(function()
		if before then restore = before() end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		H.clearClicks(ns)
		Mock.advance(60)
		wipe(ns.owed)
		ns.db.char.ledger = nil
		ns.Ledger.Load()
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	if type(restore) == "function" then restore() end
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	for key in pairs(fonts) do fonts[key] = nil end
	for key, file in pairs(faces) do fonts[key] = file end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function open(ns, tab)
	ns.Ledger.Show()
	local window = ns.Ledger.Window()
	for _, t in ipairs(tab and window.tabs or {}) do
		if t.key == tab then t.scripts.OnClick(t) end
	end
	return window
end

local function plain(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function face(fs) return fs._font and fs._font.path end

-- ---------------------------------------------------------------- names in Cyrillic
-- The ledger's font is the prompt's, and Friz Quadrata has no Cyrillic letters
-- on a client that writes in Latin ones: the prompt drew Анна properly and her
-- row was a run of empty boxes, in the ledger and in Copy names.
local FRIZ, FRIZ_CYR = "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT___CYR.TTF"
local ANNA = "\208\144\208\189\208\189\208\176"

do
	local scenario = "third-ledger: a Cyrillic name is drawn in the font's Cyrillic cut, on its row and in Copy names"
	with(scenario, function(ns)
		LibStub("LibSharedMedia-3.0"):Register("font", "Friz Quadrata TT", FRIZ)
		ns.db.profile.prompt.font = "Friz Quadrata TT"
		-- Eight Latin rows over a Cyrillic one, so the last row changes hands.
		ns.Ledger.Settled(ANNA, nil, { inGroup = false }, 1459)
		for i = 1, 7 do ns.Ledger.Settled("Walker " .. i, nil, { inGroup = false }, 1459) end
		local window = open(ns, "all")
		local row = window.rows[#window.rows]
		if face(row.name) ~= FRIZ then
			fail(scenario, "SKIPPED -- a Latin row is in " .. tostring(face(row.name)))
			return
		end
		ns.Ledger.Scroll(1)
		if plain(row.name:GetText()) ~= ANNA then fail(scenario, "SKIPPED -- the last row is not the Cyrillic one") return end
		if face(row.name) ~= FRIZ_CYR then
			fail(scenario, "the Cyrillic name's row is in " .. tostring(face(row.name)))
		end
		ns.Ledger.Scroll(-1)
		if face(row.name) ~= FRIZ then fail(scenario, "a Latin name after it stayed in " .. tostring(face(row.name))) end

		ns.LedgerCopy.Show("all")
		local box = ns.LedgerCopy.Window().box
		if face(box) ~= FRIZ_CYR then fail(scenario, "Copy names holds a Cyrillic name and is in " .. tostring(face(box))) end
		local size = box._font.size
		ns.Ledger.Clear()
		ns.Ledger.Settled("Walker", nil, { inGroup = false }, 1459)
		ns.LedgerCopy.Show("all")
		if face(box) == FRIZ_CYR then fail(scenario, "Copy names with Latin names alone stayed in the Cyrillic cut") end
		if box._font.size ~= size then fail(scenario, "Copy names changed its letters' size with the face") end
	end, function() Mock.locale = "frFR" end)
end

-- ---------------------------------------------------------------- three buffs, one row
-- A priest's three buffs in one landing are one favour, whatever becomes of it.
-- With your buff already on her each was let go before the next arrived, so the
-- list held three copies of the row and the all-time count grew by three.
do
	local scenario = "third-ledger: three buffs in one landing from somebody who has your buff are one row"
	with(scenario, function(ns)
		local L = ns.Ledger
		for _, id in ipairs({ 21562, 27841, 10958 }) do
			local seen = { name = "Anna Aim", class = "PRIEST", key = id }
			ns.TellLedger("Received", seen)
			ns.TellLedger("LetGo", "Anna Aim", "covered")
		end
		local list, sum = L.Entries("all"), L.Summary()
		if #list ~= 1 then fail(scenario, ("%d rows for one landing"):format(#list)) return end
		local e = list[1]
		if e.times ~= 3 or #e.spells ~= 3 then
			fail(scenario, ("the row says %d times, %d spells"):format(e.times, #e.spells))
		end
		if e.why ~= "covered" or e.state ~= "letgo" then fail(scenario, "the row is " .. tostring(e.state) .. ", " .. tostring(e.why)) end
		if sum.totals.received ~= 1 or sum.totals.letGo ~= 1 then
			fail(scenario, ("one favour counts as %d received, %d let go"):format(sum.totals.received, sum.totals.letGo))
		end
		if sum.received ~= 0 or sum.useless ~= 1 or sum.owed ~= 0 then
			fail(scenario, ("today reads %d received, %d with nothing to return, %d owed"):format(sum.received, sum.useless, sum.owed))
		end
		local today = ns.db.char.ledger.today
		if today.received ~= 0 or today.useless ~= 1 then
			fail(scenario, ("today's own count reads %d received, %d with nothing to return"):format(today.received, today.useless))
		end
		-- A buff of hers later on is a favour of its own.
		Mock.advance(60)
		ns.TellLedger("Received", { name = "Anna Aim", class = "PRIEST", key = 21562 })
		ns.TellLedger("LetGo", "Anna Aim", "covered")
		if #L.Entries("all") ~= 2 then fail(scenario, "a buff a minute later was folded into the first row") end
	end)
end

-- ---------------------------------------------------------------- the box's two numbers
-- "Buffs given: 1 today, 4 in all" after a new character's first shout: the
-- total counts everybody a cast repaid and today's count only the one it was
-- aimed at. Through a real press, on Mists, where a shout reaches the party.
do
	local scenario = "third-ledger: a shout that repays three counts the same today and in all"
	with(scenario, function(ns)
		ns.LedgerBox.Set(true)
		local function box() return tostring(ns.LedgerBox.Frame().text:GetText()) end
		local people = { "Anna", "Bert", "Carl" }
		for _, name in ipairs(people) do
			ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = "PRIEST" }
			ns.TellLedger("Received", { name = name, class = "PRIEST", key = 21562 })
		end
		Mock.advance(4)
		ns.addon:Tick()
		H.pressButton(ns)
		if not (ns.pendingClick and ns.pendingClick.shoutMembers and #ns.pendingClick.shoutMembers == 2) then
			fail(scenario, "SKIPPED -- the press was not a shout for all three")
			return
		end
		ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", nil, "Cast-guid-1", 6673)
		if ns.Ledger.Summary().totals.returned ~= 3 then
			fail(scenario, "SKIPPED -- the shout returned " .. ns.Ledger.Summary().totals.returned .. " favours, not three")
			return
		end
		if box() ~= ns.L["Buffs given: %d today, %d in all"]:format(3, 3) then
			fail(scenario, "one shout that repaid three reads \"" .. box() .. "\"")
		end
		ns.addon:UNIT_SPELLCAST_FAILED("UNIT_SPELLCAST_FAILED", "player", "Cast-guid-1", 6673)
		if box() ~= ns.L["Buffs given: %d today, %d in all"]:format(0, 0) then
			fail(scenario, "refused, the shout still reads \"" .. box() .. "\"")
		end
	end, function()
		Mock.setFlavour("mists")
		Mock.class = "WARRIOR"
		Mock.groupSize = 4
		Mock.rangeless = { [6673] = true }
		local known = function(id) return id == 6673 end
		rawset(_G, "IsSpellKnown", known)
		rawset(_G, "IsPlayerSpell", known)
		return H.strangers({ party1 = { "Anna", "" }, party2 = { "Bert", "" }, party3 = { "Carl", "" } })
	end)
end

-- ---------------------------------------------------------------- the class of a name
-- A group cast that repaid the person it was aimed at is filed under another it
-- reached, and that record carries no class: the name was drawn white, and Copy
-- names, which lists each name's newest row, left the class out.
do
	local scenario = "third-ledger: a name keeps its class when a group cast is filed under it"
	with(scenario, function(ns)
		LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Priest", MAGE = "Mage", DRUID = "Druid" }
		local L = ns.Ledger
		local cast = { buffKey = "intellect", inGroup = true, group = { spell = 23028, members = { "Bert", "Carl" } } }
		-- Somebody the ledger has met before, out of sight by now.
		L.Received({ name = "Bert", class = "MAGE", key = 1459 })
		L.LetGo("Bert")
		Mock.advance(60)
		L.Settled("Bert", nil, cast, 23028)
		if L.Entries("all")[1].class ~= "MAGE" then
			fail(scenario, "somebody met before is filed with the class " .. tostring(L.Entries("all")[1].class))
		end
		-- Somebody new, in your group: the game knows.
		Mock.unitClass = "DRUID"
		local restore = H.strangers({ party1 = { "Carl", "Reed" } })
		Mock.groupSize = 2
		L.Settled("Carl Reed", nil, cast, 23028)
		Mock.groupSize = 0
		restore()
		if L.Entries("all")[1].class ~= "DRUID" then
			fail(scenario, "a group member new to the ledger is filed with the class " .. tostring(L.Entries("all")[1].class))
		end
		-- A row from before, saved with no class over an older one that has it.
		local s = ns.db.char.ledger
		s.entries[#s.entries + 1] = { kind = "given", name = "Bert", at = s.entries[#s.entries].at, to = "group", spell = 1459 }
		local text = ns.LedgerCopy.Text("all")
		if text ~= "Bert (Mage)\nCarl Reed (Druid)" then
			fail(scenario, "Copy names reads: " .. text:gsub("\n", " / "))
		end
	end)
end

-- ---------------------------------------------------------------- the list holds still
-- The place in the list was kept as a count from its newest row, so with every
-- favour in a raid the rows slid down one under somebody reading further down.
do
	local scenario = "third-ledger: a new buff does not move the rows under somebody reading further down"
	with(scenario, function(ns)
		for i = 1, 30 do
			ns.Ledger.Settled("Walker " .. i, nil, { inGroup = false }, 1459)
			Mock.advance(1)
		end
		local window = open(ns, "all")
		ns.Ledger.Scroll(12)
		local before = window.rows[1].entry
		if not before or before.name ~= "Walker 18" then fail(scenario, "SKIPPED -- the list was not scrolled to Walker 18") return end
		for i = 1, 3 do ns.Ledger.Received({ name = "Corwin " .. i, class = "MAGE", key = 1459 }) end
		if window.rows[1].entry ~= before then
			fail(scenario, "the first row went from Walker 18 to " .. tostring(window.rows[1].entry and window.rows[1].entry.name))
		end
		if window.showing:GetText() ~= ns.Ledger.TEXT.SHOWING:format(16, 22, 33) then
			fail(scenario, "the place in the list reads " .. tostring(window.showing:GetText()))
		end
		-- A wheel notch goes on from there, and at the top a new row still shows.
		ns.Ledger.Scroll(-1)
		if window.rows[2].entry ~= before then fail(scenario, "the wheel went on from another row") end
		ns.Ledger.ScrollTo(0)
		ns.Ledger.Received({ name = "Dora Day", class = "MAGE", key = 1459 })
		if window.rows[1].entry.name ~= "Dora Day" then fail(scenario, "at the top of the list a new favour does not show") end
		-- Another tab starts at its top.
		ns.Ledger.Scroll(5)
		open(ns, "favours")
		if window.rows[1].entry.name ~= "Dora Day" then fail(scenario, "another tab does not open at its top") end
	end)
end

-- ---------------------------------------------------------------- Copy names, reopened
-- Rolled to the end of a long list and opened again on a short one, the box kept
-- its scroll: the names lay far above what it showed, and it looked empty.
do
	local scenario = "third-ledger: Copy names opens at the first name after a longer list was scrolled"
	with(scenario, function(ns)
		for i = 1, 300 do ns.Ledger.Settled("Walker " .. i, nil, { inGroup = false }, 1459) end
		ns.Ledger.Received({ name = "Anna Aim", class = "PRIEST", key = 21562 })
		ns.LedgerCopy.Show("all")
		local window = ns.LedgerCopy.Window()
		local scroll = window.box:GetParent()
		for _ = 1, 200 do scroll:GetScript("OnMouseWheel")(scroll, -1) end
		if scroll:GetVerticalScroll() <= 0 then fail(scenario, "SKIPPED -- the box did not scroll") return end
		window:Hide()
		ns.LedgerCopy.Show("favours")
		if scroll:GetVerticalScroll() ~= 0 then
			fail(scenario, ("one name, and the box shows what is %d units under it"):format(scroll:GetVerticalScroll()))
		end
	end)
end

-- Report a bug's box is the same kind, and kept its scroll the same way.
do
	local scenario = "third-ledger: a new report is shown from its first line after an older one was scrolled"
	with(scenario, function(ns)
		ns.BugReport.Show()
		local window = ns.BugReport.Window()
		window.radios[1]:Click("LeftButton")
		ns.BugReport.Make()
		local scroll = window.boxB.scroll
		for _ = 1, 20 do scroll:GetScript("OnMouseWheel")(scroll, -1) end
		if scroll:GetVerticalScroll() <= 0 then fail(scenario, "SKIPPED -- the report did not scroll") return end
		ns.BugReport.Make()
		if scroll:GetVerticalScroll() ~= 0 then
			fail(scenario, ("the new report opens %d units down"):format(scroll:GetVerticalScroll()))
		end
	end)
end

-- ---------------------------------------------------------------- the menu's tick and the page's
do
	local scenario = "third-ledger: the box switched on from the minimap menu repaints the options"
	with(scenario, function(ns)
		local entry
		local function item(text, fn)
			local d = {}
			for _, name in ipairs({ "CreateButton", "CreateRadio", "CreateCheckbox" }) do
				d[name] = function(_, t, a, b) return item(t, b or a) end
			end
			for _, name in ipairs({ "CreateTitle", "CreateDivider", "SetEnabled", "SetTooltip" }) do d[name] = function() end end
			if text == ns.L["Show a small box counting the buffs I give"] then entry = fn end
			return d
		end
		MenuUtil = { CreateContextMenu = function(owner, generator) generator(owner, item()) end }
		Mock.broker.OnClick({}, "RightButton")
		if not entry then fail(scenario, "SKIPPED -- the menu has no such entry") return end
		local real, count = ns.RepaintOptions, 0
		ns.RepaintOptions = function(...) count = count + 1 return real(...) end
		entry()
		ns.RepaintOptions = real
		if ns.db.profile.givenBox ~= true then fail(scenario, "SKIPPED -- the entry did not switch the box on") end
		if count == 0 then fail(scenario, "the page keeps the switch as it was") end
	end)
end

-- ---------------------------------------------------------------- the keyboard, at a pull
-- Copy names, Report a bug and Manners links are windows of their own, each with
-- a box that takes the keyboard, and only the options window gave it back when a
-- fight started (and only once it had been built): every key went into the box
-- and no spell went out until Escape. Never the options window here.
-- Every frame of the client's says its name; the mock's do in these.
local function named()
	local create = CreateFrame
	CreateFrame = function(kind, name, ...)
		local f = create(kind, name, ...)
		f.GetName = function() return name end
		return f
	end
end

for _, case in ipairs({
	{ "Copy names", function(ns)
		ns.Ledger.Settled("Walker", nil, { inGroup = false }, 1459)
		ns.LedgerCopy.Show("all")
		return ns.LedgerCopy.Window().box
	end },
	{ "Report a bug's words", function(ns)
		ns.BugReport.Show()
		local box = ns.BugReport.Window().words
		box:SetText("the prompt froze")
		box:SetFocus()
		return box
	end },
	{ "Manners links", function(ns)
		ns.Links.Show()
		local box = ns.Links.Window().boxes.discord
		box:SetFocus()
		return box
	end },
}) do
	local scenario = "third-ledger: a fight that starts gives back the keyboard from " .. case[1]
	with(scenario, function(ns)
		GetCurrentKeyBoardFocus = function() return Mock.focus end
		local box = case[2](ns)
		if not (box and box:HasFocus()) then fail(scenario, "SKIPPED -- the box does not have the keyboard") return end
		if ns.OptionsWindow then fail(scenario, "SKIPPED -- the options window was built") end
		local words = box:GetText()
		ns.addon:PLAYER_REGEN_DISABLED()
		if box:HasFocus() then fail(scenario, "the box keeps every key of the fight") end
		if box:GetText() ~= words then fail(scenario, "what was in the box is gone") end
	end, named)
end

do
	local scenario = "third-ledger: a fight that starts leaves a box that is not Manners' alone"
	with(scenario, function(ns)
		GetCurrentKeyBoardFocus = function() return Mock.focus end
		local chat = CreateFrame("EditBox", "ChatFrame1EditBox", UIParent)
		chat:SetFocus()
		ns.addon:PLAYER_REGEN_DISABLED()
		if not chat:HasFocus() then fail(scenario, "somebody typing in chat lost the line they were on") end
		chat:ClearFocus()
	end, named)
end

-- Half a number is a number all the same. A box of the options window keeps what is
-- in it when the cursor leaves, so the 1 of a 180 being typed when a fight began was
-- the setting from then on, with nothing left for Escape to put back. Words are kept
-- as they stand: thrown away they would have to be thought of again.
for _, case in ipairs({
	{ "advanced.reciprocateWindow", "1", "puts a half-typed number back under a slider" },
	{ "advanced.x", "1", "puts a half-typed number back in a box with arrows" },
	{ "advanced.format", "For {name}", "keeps the words typed in the options window", true },
}) do
	local path, typed, says, kept = unpack(case)
	local scenario = "third-ledger: a fight that starts " .. says
	with(scenario, function(ns)
		GetCurrentKeyBoardFocus = function() return Mock.focus end
		ns.OpenOptions("advanced")
		ns.WindowUI.Reveal(path)
		local row = ns.WindowUI.RowFor(path)
		local box = row and row.box
		if not box then fail(scenario, "SKIPPED -- the options window has no such box") return end
		local function value() return ns.WindowBind.Value(row.item) end
		local was, shown = value(), box:GetText()
		if tostring(was) == typed then fail(scenario, "SKIPPED -- it is " .. typed .. " already") return end
		box:SetFocus()
		box:SetText(typed)
		ns.addon:PLAYER_REGEN_DISABLED()
		if box:HasFocus() then fail(scenario, "the box keeps every key of the fight") end
		local want, reads = kept and typed or was, kept and typed or shown
		if value() ~= want then
			fail(scenario, ("%s typed over %s left the setting at %s"):format(typed, tostring(was), tostring(value())))
		end
		if box:GetText() ~= reads then fail(scenario, "the box reads " .. tostring(box:GetText()) .. " and not " .. reads) end
	end, named)
end

-- ---------------------------------------------------------------- where the windows stand
-- The ledger is drawn a quarter larger, and a scaled frame's offsets are in its own
-- units: a place dragged to before is the same point on the screen, and so is one
-- dragged to now, whatever the scale is by the next time it opens.
do
	local scenario = "third-ledger: the ledger opens where it was dragged to, whatever its scale"
	with(scenario, function(ns)
		local s = ns.db.char.ledger
		s.window = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 100, y = -90 }
		ns.Ledger.Show()
		local window = ns.Ledger.Window()
		local function corner(what, x, y)
			local left, _, _, top = Mock.rectUI(window)
			if math.abs(left - x) > 0.01 or math.abs(Mock.geometry.height - top - y) > 0.01 then
				fail(scenario, ("%s its corner is at %.1f, %.1f and not at %d, %d"):format(
					what, left, Mock.geometry.height - top, x, y))
			end
		end
		local large = window:GetScale()
		if not (large > 1) then fail(scenario, "SKIPPED -- the window is drawn at its own size on a wide screen") end
		corner("a place saved before:", 100, 90)
		-- Dragged: the client answers in the window's own units.
		window.points = { { "TOPLEFT", UIParent, "TOPLEFT", 240 / large, -50 / large } }
		window.scripts.OnDragStop(window)
		if math.abs(s.window.x - 240) > 0.01 or math.abs(s.window.y + 50) > 0.01 then
			fail(scenario, ("dragged to 240, -50 it is kept as %.1f, %.1f"):format(s.window.x, s.window.y))
		end
		ns.Ledger.Hide()
		Mock.geometry = { width = 1024, height = 768 }
		ns.Ledger.Show()
		if not (window:GetScale() < large) then fail(scenario, "a narrower screen left the window as large") end
		corner("on a narrower screen", 240, 50)
	end, function() Mock.geometry = { width = 1600, height = 900 } end)
end

-- The box of buffs given lay under the game's red error lines (UIErrorsFrame, 122
-- under the top of the screen on every client).
do
	local scenario = "third-ledger: the box of buffs given starts clear of the game's error lines, and stays where it was dragged"
	with(scenario, function(ns)
		ns.LedgerBox.Set(true)
		local _, bottom = Mock.rectUI(ns.LedgerBox.Frame())
		if Mock.geometry.height - bottom > 122 then
			fail(scenario, ("its foot is %d under the top"):format(Mock.geometry.height - bottom))
		end
	end, function() Mock.geometry = { width = 1600, height = 900 } end)
	with(scenario, function(ns)
		ns.db.char.givenBoxAt = { point = "TOP", relPoint = "TOP", x = 10, y = -120 }
		ns.LedgerBox.Set(true)
		local p = ns.LedgerBox.Frame().points[1]
		if not (p and p[1] == "TOP" and p[4] == 10 and p[5] == -120) then
			fail(scenario, "a box dragged somewhere else is not where it was put")
		end
	end)
end

-- ---------------------------------------------------------------- the scroll bar's look
-- Closed with the mouse on its bar (Escape), the ledger may never hear the mouse
-- leave, and the thumb came back in the wide, light look it has under the mouse.
do
	local scenario = "third-ledger: closed with the mouse on the scroll bar, the ledger opens with the thumb at rest"
	with(scenario, function(ns)
		for i = 1, 30 do ns.Ledger.Settled("Walker " .. i, nil, { inGroup = false }, 1459) end
		local window = open(ns, "all")
		local function look()
			local c = window.thumb._color
			return ("%g wide, %.2f %.2f %.2f"):format(window.thumb:GetWidth(), c[1], c[2], c[3])
		end
		local rest = look()
		window.bar.scripts.OnEnter(window.bar)
		if look() == rest then fail(scenario, "SKIPPED -- the thumb looks the same under the mouse") return end
		ns.Ledger.Hide()
		ns.Ledger.Show()
		if look() ~= rest then fail(scenario, ("it is %s and not %s"):format(look(), rest)) end
	end)
end

-- ---------------------------------------------------------------- the colour-blind set
-- Prompt look's Colour-blind friendly set was the prompt's alone: the ledger, whose
-- colours are to mean the same, kept the ones the player had put away.
do
	local scenario = "third-ledger: the ledger wears the colour set chosen for the prompt"
	with(scenario, function(ns)
		local reason = ns.Prompt.lib.ReasonColor
		local function same(what, got, want)
			if not (got and got[1] == want[1] and got[2] == want[2] and got[3] == want[3]) then
				fail(scenario, ("%s is in %s"):format(what, got and table.concat({ got[1], got[2], got[3] }, ", ") or "no colour"))
			end
		end
		ns.Ledger.Received({ name = "Anna Aim", class = "PRIEST", key = 21562 })
		ns.Ledger.Settled("Gwen Hollow", nil, { inGroup = true, class = "MAGE" }, 1459)
		local window = open(ns, "all")
		local green = window.stats[2].value._textColor
		same("with the standard set, a favour owed", window.rows[2].badge._textColor, reason("owed"))
		ns.db.profile.prompt.reasonPalette = "colourblind"
		ns.Ledger.Settled("Walker", nil, { inGroup = false }, 1459)
		same("a buff to a stranger", window.rows[1].stripe._color, reason("nearby"))
		same("a buff to your group", window.rows[2].stripe._color, reason("group"))
		same("a favour owed", window.rows[3].stripe._color, reason("owed"))
		same("the count of favours received", window.stats[1].value._textColor, reason("owed"))
		if window.stats[2].value._textColor[1] == green[1] then
			fail(scenario, "Returned is still the green that lies close to the orange")
		end
	end)
end
