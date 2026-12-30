-- The options window's frame, its search, its controls and Diagnostics: the
-- third pass of December 2026.
--
-- Every scenario name starts with "third-window:" so the mutations in
-- tests/mutations/third-window.py can name the one that has to catch them.
-- Globals a scenario replaces are put back after it, whether it finished or
-- threw.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- Remembers what every texture was told to draw, for the one that asks.
dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local TOUCHED = { "C_AddOns", "ChatFrameUtil", "ChatFrame_OpenChat", "GetCVar", "IsSpellKnown", "IsPlayerSpell",
	"GetCursorPosition" }

-- One session with the window open on opts.page as opts.class, every spell
-- known unless opts.known says which; body(ns, UI).
local function with(scenario, opts, body)
	Mock.reset()
	Mock.class = opts.class or "MAGE"
	Mock.locale = opts.locale
	Mock.knownSpells = opts.known or setmetatable({}, { __index = function() return true end })
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local fonts = LibStub("LibSharedMedia-3.0").media.font
	local faces = {}
	for key, file in pairs(fonts) do faces[key] = file end
	-- Every module's folder is enabled; the game's own switch of it is a table.
	local states = {}
	rawset(_G, "C_AddOns", {
		GetAddOnEnableState = function(folder) return states[folder] or 2 end,
		EnableAddOn = function(folder) states[folder] = 2 end,
		DisableAddOn = function(folder) states[folder] = 0 end,
	})
	if opts.settings then Mock.installSettings() end
	if opts.tree then FT.install() end
	local ok, err = pcall(function()
		if opts.before then opts.before() end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		if opts.page then
			ns.OpenOptions(opts.page)
			ns.Prompt:ExitTest()
		end
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	if opts.settings then Mock.removeSettings() end
	if opts.tree then FT.uninstall() end
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	for key in pairs(fonts) do fonts[key] = nil end
	for key, file in pairs(faces) do fonts[key] = file end
	Mock.modifiers.ctrl = false
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function plain(text)
	return (tostring(text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

local function last(frame) return frame.points and frame.points[#frame.points] end

-- Words typed into Find a setting, and the pause that lets the search run.
local function type_(UI, words)
	local box = UI.search.box
	box:SetText(words)
	Mock.runTimers(0.2)
	return UI.search.found
end

local function key(UI, name)
	local box = UI.search.box
	local script = box:GetScript(name == "ENTER" and "OnEnterPressed" or "OnArrowPressed")
	script(box, name)
end

-- The number of the one result marked, or nil with none or two.
local function marked(UI)
	local at
	for i, b in ipairs(UI.search.buttons) do
		if b:IsShown() and b.mark:IsShown() then
			if at then return nil end
			at = i
		end
	end
	return at
end

-- ------------------------------------------------------------ the sidebar
do
	local scenario = "third-window: a module waiting for its reload says Reload under its name, not across it"
	with(scenario, { page = "services" }, function(ns, UI)
		local b = UI.side.buttons.services
		local sw = b.moduleSwitch
		local before = b:GetHeight()
		sw:Click()
		UI.Refresh()
		if not sw.pending then
			fail(scenario, "SKIPPED -- the switch asked for no change")
			return
		end
		local at = last(sw.state)
		if not sw.state:IsShown() or sw.state:GetText() ~= ns.L["Reload"] then fail(scenario, "the row does not say Reload") end
		if not (at and at[2] == b.name and at[3] == "BOTTOMLEFT") then
			fail(scenario, "Reload is not under the page's name")
		end
		if b:GetHeight() <= before then fail(scenario, "the row has no room for its second line: " .. b:GetHeight()) end
		sw:Click()
		UI.Refresh()
		if sw.state:IsShown() or b:GetHeight() ~= before then fail(scenario, "the row stays tall once nothing waits") end
	end)
end

do
	local scenario = "third-window: in a fight a greyed module switch says why under the mouse"
	with(scenario, { page = "services" }, function(ns, UI)
		Mock.inCombat = true
		UI.Refresh()
		local seen = 0
		for id, b in pairs(UI.side.buttons) do
			local sw = b.moduleSwitch
			if sw and not sw:IsEnabled() then
				seen = seen + 1
				if sw._motionWhileOff ~= true then fail(scenario, id .. "'s greyed switch runs no OnEnter") end
				local lines, add = {}, GameTooltip.AddLine
				GameTooltip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
				sw:GetScript("OnEnter")(sw)
				GameTooltip.AddLine = add
				if not table.concat(lines, "\n"):find(ns.L["Available after the fight."], 1, true) then
					fail(scenario, id .. "'s switch says only " .. table.concat(lines, " / "))
				end
			end
		end
		if seen == 0 then fail(scenario, "SKIPPED -- no module switch is greyed in a fight") end
	end)
end

do
	local scenario = "third-window: a click on the author's name opens the whisper without the client's retired names"
	with(scenario, { page = "general" }, function(ns, UI)
		local opened
		_G.ChatFrame_OpenChat = nil
		_G.ChatFrameUtil = { OpenChat = function(text) opened = text end }
		UI.AuthorClicked("LeftButton")
		if opened ~= "/w " .. ns.AUTHOR .. " " then fail(scenario, "the chat box holds " .. tostring(opened)) end
		opened = nil
		_G.ChatFrameUtil = nil
		_G.ChatFrame_OpenChat = function(text) opened = text end
		UI.AuthorClicked("LeftButton")
		if opened == nil then fail(scenario, "a client with the old name alone opens nothing") end
	end)
end

do
	local scenario = "third-window: every tab over a page has a name"
	for _, class in ipairs({ "PRIEST", "WARLOCK", "SHAMAN", "MAGE", "HUNTER", "ROGUE" }) do
		with(scenario, { class = class, page = "general" }, function(ns, UI)
			for _, group in ipairs(ns.WindowLayout.groups) do
				for _, id in ipairs(group) do
					if UI.PageVisible(id) then
						ns.OpenOptions(id)
						-- Over the page, or in the short list where it is its section's only one.
						for _, chip in ipairs(UI.SubsInList(id) and UI.side.subs or UI.subbar.chips) do
							if chip:IsShown() and plain(chip.label:GetText()):gsub("%s", "") == "" then
								fail(scenario, class .. ": a tab on " .. id .. " has no name")
							end
						end
					end
				end
			end
		end)
	end
end

do
	local scenario = "third-window: People's tab for whom to skip is called so"
	with(scenario, { page = "people" }, function(ns, UI)
		local names = {}
		for _, sub in ipairs(UI.SubsShown("people")) do names[UI.SubLabel(sub)] = sub end
		local skip = names[ns.L["Players to skip"]]
		if not skip then fail(scenario, "no tab is called Players to skip") return end
		UI.ShowSub("people", skip.key)
		if not UI.RowShown("who.skipPvP") or not UI.RowShown("advanced.skipSeconds") then
			fail(scenario, "the tab does not hold the PvP switch and the right-click's length")
		end
	end)
	-- A class with nobody to buff has the right-click with its own buffs, and no People.
	with(scenario, { class = "HUNTER", page = "self" }, function(ns, UI)
		local at = UI.Where("advanced.skipSeconds")
		if not (at and at.page == "self" and UI.RowShown("advanced.skipSeconds")) then
			fail(scenario, "a hunter's right-click is on " .. tostring(at and at.page))
		elseif ns.WindowBind.Text(UI.Item("advanced.skipSeconds"), "name") ~= ns.L["A right-click skips something for"] then
			fail(scenario, "a hunter's right-click skips someone")
		end
		if UI.PageListed("people") then fail(scenario, "a hunter has a page of people to skip") end
	end)
end

-- ------------------------------------------------------------ the search
do
	local scenario = "third-window: a result behind a switch names the switch, not the way there"
	with(scenario, { page = "general" }, function(ns, UI)
		ns.db.profile.speech.enabled = false
		ns.RefreshOptionsDisplay()
		local found, seen = type_(UI, "whisper"), 0
		for i, hit in ipairs(found) do
			local b = UI.search.buttons[i]
			if b and hit.first then
				seen = seen + 1
				if b.where:GetText() ~= ns.L["Turn on %s first"]:format(UI.Plain(hit.first)) then
					fail(scenario, "the second line reads " .. tostring(b.where:GetText()))
				end
			end
		end
		if seen == 0 then fail(scenario, "SKIPPED -- no result is behind a switch") end
	end)
end

do
	local scenario = "third-window: the arrow keys walk the results, and Enter takes the one marked"
	with(scenario, { page = "general" }, function(ns, UI)
		local search = UI.search
		search.box:SetFocus()
		if #type_(UI, "sound") < 3 then fail(scenario, "SKIPPED -- fewer than three results") return end
		if marked(UI) ~= 1 then fail(scenario, "the first result is not the one marked") end
		key(UI, "UP")
		if marked(UI) ~= 1 then fail(scenario, "Up from the first left the list: " .. tostring(marked(UI))) end
		key(UI, "DOWN")
		key(UI, "DOWN")
		if marked(UI) ~= 3 then fail(scenario, "two Downs mark " .. tostring(marked(UI))) end
		for _ = 1, 20 do key(UI, "DOWN") end
		local count = 0
		for _, b in ipairs(search.buttons) do if b:IsShown() then count = count + 1 end end
		if marked(UI) ~= count then fail(scenario, "Down ran past the last of " .. count .. ": " .. tostring(marked(UI))) end
		-- The pointer moves the same mark, once it moves: a list that opens
		-- under a resting one leaves Enter its first result.
		local x = 300
		_G.GetCursorPosition = function() return x, 200 end
		type_(UI, "sound")
		local second = search.buttons[2]
		local function frame()
			local update = second:GetScript("OnUpdate")
			if update then update(second, 0.02) end
		end
		second:GetScript("OnEnter")(second)
		frame()
		if marked(UI) ~= 1 then fail(scenario, "a resting pointer took the mark to " .. tostring(marked(UI))) end
		x = 302
		frame()
		if marked(UI) ~= 2 then fail(scenario, "the pointer on the second result marks " .. tostring(marked(UI))) end
		key(UI, "DOWN")
		frame()
		if marked(UI) ~= 3 then fail(scenario, "the pointer left on the second result took the mark back from the keys") end
		key(UI, "UP")
		second:GetScript("OnLeave")(second)
		x = 304
		frame()
		local chosen
		local real = UI.Choose
		UI.Choose = function(ref) chosen = ref end
		key(UI, "ENTER")
		UI.Choose = real
		if chosen ~= second.ref then fail(scenario, "Enter did not take the second result") end
		-- New words begin at the first again.
		type_(UI, "whisper")
		if marked(UI) ~= 1 then fail(scenario, "new words leave the mark at " .. tostring(marked(UI))) end
	end)
end

do
	local scenario = "third-window: every search result can be reached and revisited"
	with(scenario, { page = "general" }, function(ns, UI)
		local s = UI.search
		s.box:SetFocus()
		local hits = type_(UI, "buff")
		if #hits < 18 then fail(scenario, "only the first few matches were kept") return end
		local function shown(i) return s.buttons[i]:IsShown() and s.buttons[i].ref end
		local function page(n)
			local start = 8 * (n - 1) + 1
			if shown(1) ~= hits[start].ref then fail(scenario, "wrong first result on page " .. n) end
			if s.moreLine:GetText() ~= ("%d - %d  /  %d"):format(start, math.min(start + 7, #hits), #hits) then
				fail(scenario, "wrong range on page " .. n)
			end
		end
		page(1)
		if s.previous:IsShown() then fail(scenario, "Back on the first page") end
		press(s.changedMore)
		page(2)
		press(s.previous)
		page(1)
		local wheel = s.results:GetScript("OnMouseWheel")
		if not wheel then fail(scenario, "no wheel") return end
		wheel(s.results, -1)
		page(2)
		wheel(s.results, 1)
		page(1)
		for i = 1, 8 do key(UI, "DOWN") end
		page(2)
		if marked(UI) ~= 1 then fail(scenario, "Down missed the ninth result") end
		key(UI, "UP")
		if marked(UI) ~= 8 or shown(8) ~= hits[8].ref then fail(scenario, "Up missed the eighth result") end
		key(UI, "DOWN")
		key(UI, "DOWN")
		local wanted = hits[10].ref
		key(UI, "ENTER")
		if s.results:IsShown() or UI.page ~= wanted.page then fail(scenario, "Enter missed the chosen page") end
		UI.FocusSearch()
		if marked(UI) ~= 2 or not shown(2) or shown(2).path ~= wanted.path then
			fail(scenario, "returning to the same search lost the selected setting")
		end
		hits = s.found
		for i = 1, #hits do key(UI, "DOWN") end
		page(math.ceil(#hits / 8))
		local last = (#hits - 1) % 8 + 1
		if s.changedMore:IsShown() or marked(UI) ~= last or shown(last) ~= hits[#hits].ref then
			fail(scenario, "the last row is unreachable or Next ran past it")
		end
		for i = last + 1, 8 do if shown(i) then fail(scenario, "old row " .. i .. " remains") end end
		local fresh = type_(UI, "sound")
		if shown(1) ~= fresh[1].ref or marked(UI) ~= 1 or s.previous:IsShown() then fail(scenario, "old page on new search") end
		type_(UI, "zzqqxx")
		if s.previous:IsShown() or s.changedMore:IsShown() or s.moreLine:IsShown() then fail(scenario, "pager on empty search") end
	end)
end

do
	local scenario = "third-window: a confirmation keeps search from taking the keyboard"
	with(scenario, { page = "general" }, function(ns, UI)
		local W = ns.WindowWidgets
		W.Modal(UI.frame, "Confirm?", function() end, function() end)
		Mock.modifiers.ctrl = true
		local down = UI.frame:GetScript("OnKeyDown")
		down(UI.frame, "F")
		Mock.modifiers.ctrl = false
		if UI.search.box:HasFocus() or UI.FocusSearch() or not W.Asking() or UI.frame._propagate == false then
			fail(scenario, "search took input behind the question")
		end
		if W.Asking() then W.Asking():Hide() end
	end)
end

do
	local scenario = "third-window: clicking a result cancels a search still waiting for typing to settle"
	with(scenario, { page = "general" }, function(ns, UI)
		local search = UI.search
		search.box:SetFocus()
		local found = type_(UI, "simple view")
		if not (found[1] and found[1].ref.header == "simple") then fail(scenario, "missing Simple view result") return end
		search.box:SetText("simple")
		if not (search.pending and search.buttons[1]:IsShown()) then fail(scenario, "no pending search over a list") return end
		press(search.buttons[1])
		if search.results:IsShown() or search.box:HasFocus() then fail(scenario, "the choice did not close search") end
		Mock.runTimers(0.2)
		if search.results:IsShown() then fail(scenario, "the delayed search covered the chosen control") end
	end)
end

do
	local scenario = "third-window: back in the box its words are chosen and its list is there again"
	with(scenario, { page = "general" }, function(ns, UI)
		local search = UI.search
		search.box:SetFocus()
		type_(UI, "sound")
		local ref = search.found[1] and search.found[1].ref
		key(UI, "ENTER")
		if search.results:IsShown() then fail(scenario, "the list stayed after a choice") end
		ns.OpenOptions("people")
		search.box._highlight = nil
		UI.FocusSearch()
		local h = search.box._highlight
		if not (h and h[1] == 0 and h[2] == -1) then fail(scenario, "the words are not chosen, so new ones join them") end
		if not search.results:IsShown() then fail(scenario, "the list did not come back") end
		key(UI, "ENTER")
		if UI.page ~= ref.page then fail(scenario, "Enter went to " .. tostring(UI.page) .. ", not " .. tostring(ref.page)) end
		h = search.box._highlight
		if not (h and h[1] == 0 and h[2] == 0) then fail(scenario, "the words stay lit once the cursor is gone") end
	end)
end

do
	local scenario = "third-window: What I changed is put away by a second press, a click on the page and Escape"
	with(scenario, { page = "people" }, function(ns, UI)
		ns.db.profile.timing.skipSeconds = 95
		UI.State().open["people.skip"] = true
		ns.RefreshOptionsDisplay()
		local results, f = UI.search.results, UI.frame
		press(UI.footer.changed)
		if not results:IsShown() then fail(scenario, "What I changed opened nothing") return end
		press(UI.footer.changed)
		if results:IsShown() then fail(scenario, "a second press leaves the list over the page") end
		-- A click beside it: the plain button laid over the page, under the list.
		press(UI.footer.changed)
		local cover
		for _, kid in ipairs(f._kids or {}) do
			local at = kid.GetScript and kid:GetScript("OnClick") and kid:IsShown() and kid:GetFrameLevel() == results:GetFrameLevel() - 1
			if at then cover = kid end
		end
		if not cover then
			fail(scenario, "nothing over the page takes the click")
		else
			cover:Click()
			if results:IsShown() then fail(scenario, "a click on the page leaves the list") end
			if cover:IsShown() then fail(scenario, "the page takes no click once the list is gone") end
		end
		press(UI.footer.changed)
		local down = f:GetScript("OnKeyDown")
		down(f, "ESCAPE")
		if results:IsShown() then fail(scenario, "Escape leaves the list") end
		if not f:IsShown() then fail(scenario, "Escape shut the window") end
		if f._propagate ~= false then fail(scenario, "Escape went on to the game too, which shuts the window") end
		down(f, "ESCAPE")
		if f._propagate ~= true then fail(scenario, "Escape is held back with no list to put away") end
		-- In a fight the window takes no key at all, so Escape is the game's.
		press(UI.footer.changed)
		Mock.inCombat = true
		local was = f._propagate
		down(f, "ESCAPE")
		if f._propagate ~= was or not results:IsShown() then fail(scenario, "Escape was taken in a fight") end
		Mock.inCombat = false
		-- Words typed over it make another list: the button opens its own again.
		type_(UI, "sound")
		press(UI.footer.changed)
		if not (results:IsShown() and UI.search.changed) then
			fail(scenario, "over a typed search What I changed only shut the list")
		end
	end)
end

do
	local scenario = "third-window: modules finds the modules, simple view its switch, and move no arrow of a list"
	with(scenario, { class = "PRIEST", page = "people" }, function(ns, UI)
		local found = type_(UI, "modules")
		if #found ~= 5 then fail(scenario, "modules finds " .. #found .. " settings, not the five modules") end
		for _, hit in ipairs(found) do
			if not tostring(hit.ref.path):find("^general%.modules") then
				fail(scenario, "modules finds " .. tostring(hit.ref.path))
			end
		end
		found = type_(UI, "simple view")
		if not (found[1] and found[1].ref.header == "simple") then
			fail(scenario, "simple view does not find the switch under the search box")
		else
			UI.Choose(found[1].ref)
			local wash = UI.side.view.frame.flashWash
			if not (wash and wash:IsShown()) then fail(scenario, "the simple view's switch is not lit") end
			if ns.MenuView() == "simple" then fail(scenario, "finding the simple view turned it on") end
		end
		for _, hit in ipairs(ns.WindowSearch.Find("move", UI.SearchEntries(), 50)) do
			if tostring(hit.ref.path):find("rderUp$") or tostring(hit.ref.path):find("rderDown$") then
				fail(scenario, "move finds " .. tostring(hit.label) .. ", an arrow of an order list")
			end
		end
	end)
end

do
	local scenario = "third-window: an everyday word finds the setting it means"
	with(scenario, { class = "PRIEST", page = "people" }, function(ns, UI)
		local function finds(words, want)
			local seen = {}
			for i, hit in ipairs(ns.WindowSearch.Find(words, UI.SearchEntries(), 8)) do
				local got = hit.ref.header or hit.ref.via or hit.ref.path
				if got == want then return end
				seen[i] = tostring(got)
			end
			fail(scenario, ("%q does not find %s (found %s)"):format(words, want, table.concat(seen, ", ")))
		end
		finds("transparency", "appearance.alpha")
		finds("alpha", "appearance.alpha")
		finds("unlock", "general.moveToggle")
		finds("error", "diagnostics.fullReport")
		finds("what's new", "general.welcomeAgain")
		finds("volume", "appearance.soundFile")
		finds("role play", "click.preset")
		finds("gamepad", "general.bindKey")
		finds("defaults", "reset")
		finds("discord", "links")
		-- Found, the page's reset is lit and never pressed.
		local asked
		local W = ns.WindowWidgets
		local real = W.Modal
		W.Modal = function() asked = true end
		UI.Choose({ header = "reset" })
		W.Modal = real
		if asked then fail(scenario, "finding the reset pressed it") end
		if not (UI.footer.reset.flashWash and UI.footer.reset.flashWash:IsShown()) then fail(scenario, "the reset is not lit") end
		-- A page with nothing to put back has no reset to find.
		ns.OpenOptions("diagnostics")
		for _, hit in ipairs(ns.WindowSearch.Find("defaults", UI.SearchEntries(), 8)) do
			if hit.ref.header == "reset" then fail(scenario, "Diagnostics' search finds a reset it does not have") end
		end
	end)
end

do
	local scenario = "third-window: a second search folds no label again, until the search is over"
	local real, folds = string.gsub, 0
	with(scenario, { page = "general", before = function()
		-- Search.lua keeps string.gsub as it loads: counted from there on.
		string.gsub = function(...)
			folds = folds + 1
			return real(...)
		end
	end }, function(ns, UI)
		string.gsub = real
		local entries = UI.SearchEntries()
		local Search = ns.WindowSearch
		local first = Search.Find("sound", entries, 8)
		folds = 0
		local again = Search.Find("sound", entries, 8)
		if folds > 20 then fail(scenario, "the second search folded " .. folds .. " times over") end
		if #again ~= #first or again[1] ~= first[1] then fail(scenario, "the second search found otherwise") end
		folds = 0
		UI.ClearSearch()
		Search.Find("sound", entries, 8)
		if folds < 100 then fail(scenario, "the texts are kept after the search is cleared") end
		folds = 0
		UI.Close()
		Search.Find("sound", entries, 8)
		if folds < 100 then fail(scenario, "the texts are kept with the window shut") end
	end)
	string.gsub = real
end

-- ------------------------------------------------------------ the controls
do
	local scenario = "third-window: a switch's name is whole after the window is made wider"
	with(scenario, { page = "people" }, function(ns, UI)
		local W = ns.WindowWidgets
		local path = "who.skipSameClass"
		-- (In the fold Players to skip.)
		UI.State().open["people.skip"] = true
		UI.Refresh()
		local row = UI.RowFor(path)
		if not UI.RowShown(path) then fail(scenario, "SKIPPED -- the switch is not drawn") return end
		-- One line at first, then a column too narrow for it.
		row:Layout(2000)
		local one = row.label:GetHeight()
		row:Layout(260)
		row.label:SetHeight(0)
		local whole = W.TextHeight(row.label)
		if whole <= one then fail(scenario, "SKIPPED -- the name fits one line even there") return end
		row:Layout(2000)
		row:Layout(260)
		if row.label:GetHeight() < whole then
			fail(scenario, ("the name keeps %d of the %d it needs"):format(row.label:GetHeight(), whole))
		end
	end)
end

do
	local scenario = "third-window: a box for a key says it waits for one, through a repaint, and how to clear it"
	with(scenario, { page = "general" }, function(ns, UI)
		local L, W = ns.L, ns.WindowWidgets
		local row = UI.RowFor("general.bindKey")
		if not (row and UI.RowShown("general.bindKey")) then fail(scenario, "SKIPPED -- no box for the key") return end
		local text = row.button.text
		local was = text:GetText()
		row.button:Click("LeftButton")
		if W.Capturing() ~= row then fail(scenario, "the box waits for no key") end
		if text:GetText() ~= L["Press a key..."] then fail(scenario, "waiting, the box reads " .. tostring(text:GetText())) end
		ns.RefreshOptionsDisplay()
		if text:GetText() ~= L["Press a key..."] then fail(scenario, "a repaint made it read " .. tostring(text:GetText())) end
		W.StopCapture()
		if text:GetText() ~= was then fail(scenario, "given up, the box reads " .. tostring(text:GetText())) end
		-- Its tooltip, after the second of hover.
		local lines, add = {}, GameTooltip.AddLine
		GameTooltip.AddLine = function(_, line) lines[#lines + 1] = tostring(line) end
		row.button:GetScript("OnEnter")(row.button)
		Mock.runTimers(W.TIP_DELAY + 0.1)
		GameTooltip.AddLine = add
		if not table.concat(lines, "\n"):find(
			L["Click, then press the key you want. Right-click removes the key, Escape leaves it as it was."], 1, true) then
			fail(scenario, "nothing says how to clear a key: " .. table.concat(lines, " / "))
		end
	end)
end

-- Every box beside a slider, at 0, at its most and at a time of two parts.
for _, locale in ipairs({ false, "deDE" }) do
	local scenario = "third-window: a slider's box fits every value it can show" .. (locale and " (" .. locale .. ")" or "")
	with(scenario, { page = "general", class = "PRIEST", locale = locale or nil }, function(ns, UI)
		local W, seen = ns.WindowWidgets, 0
		for path in pairs(ns.WindowLayout.units) do
			local item = UI.Item(path)
			if item then
				seen = seen + 1
				local row = W.Build("range", UI.frame, item)
				row:Layout(600)
				local def = item.def
				local lo, hi = def.softMin or def.min, def.softMax or def.max
				local words = W.Text(UI.frame, W.Theme.fonts.small)
				for _, v in ipairs({ lo, hi, math.max(lo, math.min(hi, 95)), math.max(lo, math.min(hi, 595)) }) do
					words:SetText(row.show(row, v))
					local room = row.box:GetWidth() - 14
					if W.Measure(words) > room then
						fail(scenario, ("%s: %q needs %d of %d"):format(path, words:GetText(), W.Measure(words), room))
					end
				end
				row.frame:Hide()
			end
		end
		if seen < 5 then fail(scenario, "SKIPPED -- only " .. seen .. " sliders with a unit") end
	end)
end

do
	local scenario = "third-window: a row that folds switches has the game's arrow, by its whole path"
	with(scenario, { class = "HUNTER", page = "pet", tree = true }, function(ns, UI)
		local seen = 0
		for _, sec in ipairs(UI.Model("pet").sections) do
			for _, e in ipairs(sec.entries) do
				if e.row and e.row.chevron and e.kind == "submenu" then
					seen = seen + 1
					local file = e.row.chevron:GetTexture()
					if file ~= "Interface\\ChatFrame\\ChatFrameExpandArrow" then
						fail(scenario, tostring(e.path) .. "'s arrow is the file " .. tostring(file))
					end
				end
			end
		end
		if seen == 0 then fail(scenario, "SKIPPED -- no row folds switches here") end
	end)
end

do
	local scenario = "third-window: the mark of a changed setting is level with its words, clear of the panel's edge"
	with(scenario, { page = "people" }, function(ns, UI)
		ns.db.profile.filters.skipSameClass = not UI.DefaultOf("who.skipSameClass", UI.Item("who.skipSameClass"))
		ns.db.profile.timing.skipSeconds = 95
		UI.State().open["people.skip"] = true
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("who.skipSameClass")
		if not (row.mark and row.mark:IsShown()) then fail(scenario, "SKIPPED -- the switch is not marked") return end
		local at = last(row.mark)
		local x, y = at[4], at[5]
		if at[1] ~= "CENTER" or math.abs(-y - row.hit:GetHeight() / 2) > 1 then
			fail(scenario, ("the mark is %s down a switch %d high"):format(tostring(-y), row.hit:GetHeight()))
		end
		-- The panel's edge is 10 left of the rows (WindowPage.lua, CARD_PAD).
		if x + row.mark:GetWidth() / 2 > 0 then fail(scenario, "the reset mark overlaps the toggle") end
		if not (x < 0 and x > -10) then fail(scenario, "the mark is " .. tostring(x) .. " from the row, over the panel's edge") end
		-- A slider's words are level with it, or on its first line in a narrow column.
		local slider = UI.RowFor("advanced.skipSeconds")
		local own = slider.mark and last(slider.mark)
		if own and -own[5] ~= 20 then fail(scenario, "a slider's mark is " .. -own[5] .. " down it, off its words") end
		if own then
			slider:Layout(200)
			own = last(slider.mark)
			if -own[5] < 14 or -own[5] > 18 then fail(scenario, "over the rail, a slider's mark is " .. -own[5] .. " down it, off its words") end
		end
	end)
end

do
	local scenario = "third-window: Move is drawn in the window's ink from the first paint"
	with(scenario, { page = "general" }, function(ns, UI)
		local W = ns.WindowWidgets
		local label = UI.RowFor("general.moveToggle").button.label
		local ink, c = W.Theme.ink, label._textColor or {}
		if math.abs((c[1] or 0) - ink[1]) > 0.01 or math.abs((c[3] or 0) - ink[3]) > 0.01 then
			fail(scenario, ("Move is drawn in %s, %s, %s"):format(tostring(c[1]), tostring(c[2]), tostring(c[3])))
		end
	end)
end

do
	local scenario = "third-window: the note under the sample goes once the sound it speaks of is changed"
	with(scenario, { page = "appearance" }, function(ns, UI)
		local Stage = ns.WindowStage
		ns.db.profile.sound.enabled = false
		local sub = UI.Where("appearance.soundEnabled").sec.sub
		UI.ShowSub("appearance", sub and sub.key)
		Stage.PlayAlert()
		local function note()
			local found
			local function walk(frame)
				for _, kid in ipairs(frame._kids or {}) do
					if kid.note and kid.eyebrow then found = kid end
					walk(kid)
				end
			end
			walk(UI.frame)
			return found and found.note:GetText()
		end
		local said = note()
		if not (said and said:find(ns.L["Sound is off."], 1, true)) then
			fail(scenario, "SKIPPED -- the sample says " .. tostring(said))
			return
		end
		ns.WindowBind.Commit(UI.Item("appearance.soundEnabled"), true)
		ns.RefreshOptionsDisplay()
		said = note()
		if said and said:find(ns.L["Sound is off."], 1, true) then fail(scenario, "the sound is on and the sample still says it is off") end
		-- Left and opened again, nothing is said of a try long over.
		Stage.PlayAlert()
		ns.OpenOptions("people")
		ns.OpenOptions("appearance")
		UI.ShowSub("appearance", sub and sub.key)
		if (note() or "") ~= "" then fail(scenario, "the page opened again still says " .. tostring(note())) end
	end)
end

do
	local scenario = "third-window: a question's button says what it does, and the other says Cancel"
	with(scenario, { page = "people" }, function(ns, UI)
		local L, W = ns.L, ns.WindowWidgets
		press(UI.footer.reset)
		local m = W.Asking()
		if not m then fail(scenario, "the reset did not ask") return end
		if m.yes.label:GetText() ~= L["Reset"] or m.no.label:GetText() ~= CANCEL then
			fail(scenario, ("the reset is answered with %s or %s"):format(tostring(m.yes.label:GetText()), tostring(m.no.label:GetText())))
		end
		if not (m.text:GetText() or ""):find(ns.WindowLayout.pages.people.title, 1, true) then
			fail(scenario, "the question does not name its page")
		end
		m.no:Click()
		-- A question of the same box with no word of its own is a plain yes.
		local item = UI.Item("general.quickWho")
		m = W.Modal(UI.frame, "?", function() end, function() end)
		if m.yes.label:GetText() ~= YES then fail(scenario, "the last question's word stayed: " .. tostring(m.yes.label:GetText())) end
		m.no:Click()
		if not item then fail(scenario, "SKIPPED -- no Quick choice") end
	end)
end

do
	local scenario = "third-window: every question with a word of its own is a control that asks"
	with(scenario, { page = "general", class = "PRIEST" }, function(ns, UI)
		for path in pairs(ns.WindowLayout.answers) do
			local item = UI.Item(path)
			if not item then
				fail(scenario, path .. " is no control")
			elseif item.def.confirm == nil then
				fail(scenario, path .. " asks nothing")
			end
		end
	end)
end

-- ------------------------------------------------------------ a fight
do
	local scenario = "third-window: a fight that starts closes the game's colour picker and the list, the colour kept"
	with(scenario, { page = "appearance" }, function(ns, UI)
		local W = ns.WindowWidgets
		local path = "appearance.bgColor"
		-- The panel's colour is live on the drawn panel, not on a painting.
		ns.db.profile.prompt.classicArt = true
		ns.Prompt:ApplyStyle()
		UI.Refresh()
		local row = UI.RowFor(path)
		if not (row and row.hit) then fail(scenario, "SKIPPED -- no swatch for the panel") return end
		press(row.hit)
		if not W.PickerUp() then fail(scenario, "SKIPPED -- the picker did not open") return end
		Mock.pickColour(0.2, 0.4, 0.6)
		local r = ns.WindowBind.Value(row.item)
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		if W.PickerUp() then fail(scenario, "the picker stays up with every key in it") end
		local now = ns.WindowBind.Value(row.item)
		if now ~= r then fail(scenario, "the colour chosen went back: " .. tostring(now) .. ", not " .. tostring(r)) end
		-- The list Manners draws where the client's menu is not used.
		local real = ns.GamepadActive
		ns.GamepadActive = function() return true end
		local select = UI.RowFor("appearance.posPreset")
		press(select.field)
		ns.GamepadActive = real
		if not (W.choiceList and W.choiceList.screen:IsShown()) then fail(scenario, "SKIPPED -- the list did not open") return end
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		if W.choiceList.screen:IsShown() then fail(scenario, "the list stays over the screen, and eats the fight's first click") end
	end)
end

do
	local scenario = "third-window: Options in the game's Settings hides no panel of the game's in a fight"
	with(scenario, { settings = true }, function(ns)
		local record = Mock.settings
		local category = record and record.canvases[1]
		if not category then fail(scenario, "SKIPPED -- nothing registered with Settings") return end
		Mock.inCombat = true
		press(category.frame.open)
		if record.hidden > 0 then fail(scenario, "the game was asked to hide its panel in a fight, which it answers in chat") end
		if not ns.OptionsOpen() then fail(scenario, "the window did not open") end
		Mock.inCombat = false
		press(category.frame.open)
		if record.hidden ~= 1 then fail(scenario, "out of a fight the panel stays in the way") end
	end)
end

-- ------------------------------------------------------------ names in Cyrillic
local FRIZ, FRIZ_CYR = "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT___CYR.TTF"
local ANNA = "\208\144\208\189\208\189\208\176"

do
	local scenario = "third-window: a name in Cyrillic is written in letters wherever the window writes a name"
	with(scenario, { page = "people", locale = "frFR" }, function(ns, UI)
		local W, Page = ns.WindowWidgets, ns.OptionsPage
		if W.FontPath() ~= FRIZ then fail(scenario, "SKIPPED -- the client's font is " .. tostring(W.FontPath())) return end
		local function face(fs) return (fs:GetFont()) end
		-- The never-offer list.
		ns.WindowBind.Commit(UI.Item("who.neverAdd"), ANNA)
		ns.WindowBind.Commit(UI.Item("who.neverAdd"), "Anna")
		ns.RefreshOptionsDisplay()
		local never, cyr, latin = UI.RowFor("who.neverPick"), nil, nil
		for i = 1, never.count do
			local line = never.lines[i]
			if line.text:GetText():find(ANNA, 1, true) then cyr = line else latin = line end
		end
		if not (cyr and latin) then
			fail(scenario, "SKIPPED -- the two names are not in the list")
		else
			if face(cyr.text) ~= FRIZ_CYR then fail(scenario, "the never-offer list draws it in " .. tostring(face(cyr.text))) end
			if face(latin.text) ~= FRIZ then fail(scenario, "a Latin name in the list is drawn in " .. tostring(face(latin.text))) end
		end
		-- Home's card, in the font the prompt is set in, and a page's line that names somebody.
		LibStub("LibSharedMedia-3.0"):Register("font", "Friz", FRIZ)
		ns.db.profile.prompt.font = "Friz"
		local real = Page.PromptNow
		local who = ANNA
		Page.PromptNow = function()
			return { kind = "entry", entry = { name = who, short = who, reason = "owed" }, why = who .. " buffed you" }
		end
		local now = Page.RightNow
		Page.RightNow = function() return "Right now: " .. who end
		ns.OpenOptions("general")
		local card = UI.RowFor("general.promptNow")
		card:Refresh()
		if face(card.box.lines.name) ~= FRIZ_CYR then fail(scenario, "Home's card draws the name in " .. tostring(face(card.box.lines.name))) end
		local note = UI.RowFor("who.rightNowSkip")
		note:Refresh()
		if (note.text:GetText() or ""):find(ANNA, 1, true) and face(note.text) ~= FRIZ_CYR then
			fail(scenario, "People's line draws it in " .. tostring(face(note.text)))
		elseif not (note.text:GetText() or ""):find(ANNA, 1, true) then
			fail(scenario, "SKIPPED -- People's line says " .. tostring(note.text:GetText()))
		end
		who = "Anna"
		card:Refresh()
		UI.Refresh()
		note:Refresh()
		if face(card.box.lines.name) ~= FRIZ or face(note.text) ~= FRIZ then fail(scenario, "the next Latin name keeps the Cyrillic cut") end
		Page.PromptNow, Page.RightNow = real, now
		-- A profile named so: at the top, on its page, in its list, and in
		-- what is asked before it goes. The sidebar has no row that writes it.
		ns.db.GetCurrentProfile = function() return ANNA end
		ns.OpenOptions("profiles", true)
		UI.Refresh()
		local pick = UI.RowFor("profiles.choose")
		if face(UI.header.who) ~= FRIZ_CYR then fail(scenario, "the top of the window draws the profile in " .. tostring(face(UI.header.who))) end
		if UI.side.buttons.profiles:IsShown() then fail(scenario, "the sidebar has a row for the one page of Profiles") end
		if UI.side.state:IsShown() and (UI.side.state:GetText() or ""):find(ANNA, 1, true) and face(UI.side.state) ~= FRIZ_CYR then
			fail(scenario, "the sidebar draws the profile in " .. tostring(face(UI.side.state)))
		end
		local current = UI.RowFor("profiles.current")
		if not (current and (current.text:GetText() or ""):find(ANNA, 1, true)) then
			fail(scenario, "SKIPPED -- the page says " .. tostring(current and current.text:GetText()))
		elseif face(current.text) ~= FRIZ_CYR then
			fail(scenario, "the page draws the profile in " .. tostring(face(current.text)))
		end
		if not pick then
			fail(scenario, "SKIPPED -- no list of profiles")
		else
			pick:Refresh()
			if not (pick.value:GetText() or ""):find(ANNA, 1, true) then
				fail(scenario, "SKIPPED -- the list of profiles says " .. tostring(pick.value:GetText()))
			elseif face(pick.value) ~= FRIZ_CYR then
				fail(scenario, "the list draws the profile in " .. tostring(face(pick.value)))
			end
			-- And in the list Manners opens under it with a gamepad on: the names
			-- take turns on its buttons, so each is looked at in the other's place.
			local pad, values = ns.GamepadActive, ns.WindowBind.Values
			ns.GamepadActive = function() return true end
			for _, names in ipairs({ { ANNA, "Anna" }, { "Anna", ANNA } }) do
				ns.WindowBind.Values = function() return { { "one", names[1] }, { "two", names[2] } } end
				press(pick.field)
				local list = W.choiceList
				if not (list and list.screen:IsShown()) then
					fail(scenario, "SKIPPED -- the list under the field did not open")
				else
					for i, name in ipairs(names) do
						local text = list.buttons[i].text
						local want = name == ANNA and FRIZ_CYR or FRIZ
						if text:GetText() ~= name or face(text) ~= want then
							fail(scenario, ("the open list draws %s in %s"):format(tostring(text:GetText()), tostring(face(text))))
						end
					end
					list.screen:Hide()
				end
			end
			ns.GamepadActive, ns.WindowBind.Values = pad, values
		end
		local m = W.Modal(UI.frame, ANNA .. "?", function() end, function() end)
		if face(m.text) ~= FRIZ_CYR then fail(scenario, "a question draws it in " .. tostring(face(m.text))) end
		m.no:Click()
	end)
end

-- ------------------------------------------------------------ a new character
do
	local scenario = "third-window: a character with nothing learned yet has no red dot and no red line"
	with(scenario, { class = "MAGE", page = "who" }, function(ns, UI)
		-- The nameplates off, as a new install has them, and nothing learned.
		local get = rawget(_G, "GetCVar")
		_G.GetCVar = function(name)
			if tostring(name):find("^nameplateShowFriend") then return "0" end
			return get and get(name) or nil
		end
		local learned = false
		local knows = function() return learned end
		_G.IsSpellKnown, _G.IsPlayerSpell = knows, knows
		Mock.knownSpells = {}
		ns.Guard("probe", ns.ProbeCapabilities)
		local Warn, WarnAt = ns.OptionsPage.Warn, ns.OptionsPage.WarnAt
		ns.db.profile.sources.strangers = true
		if ns.caps.anyKnown then fail(scenario, "SKIPPED -- the mage knows a buff") return end
		if Warn.who() then fail(scenario, "Buffs I give has a red dot for being new") end
		if WarnAt["who.autoNote"]() then fail(scenario, "its note is marked as a warning") end
		if Warn.people() then fail(scenario, "People asks for nameplates that would show nobody to buff") end
		local item = UI.Item("who.autoNote")
		local text = ns.WindowBind.Text(item, "name") or ""
		if text:find("ff8080", 1, true) then fail(scenario, "the note is red: " .. text) end
		local first = ns.FirstBuffToLearn()
		if not (first and text:find(first, 1, true)) then fail(scenario, "the note does not name the buff to come: " .. text) end
		-- The first one learned: the nameplates matter from then on.
		learned = true
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		ns.Guard("probe", ns.ProbeCapabilities)
		if not ns.caps.anyKnown then fail(scenario, "SKIPPED -- the probe found no buff") return end
		if not Warn.people() then fail(scenario, "with a buff learned People does not ask for the nameplates") end
		for _, buff in ipairs(ns.GetClassBuffs("MAGE")) do ns.db.profile.buff.skip[buff.key] = true end
		if not Warn.who() then fail(scenario, "every spell switched off and Buffs I give has no red dot") end
	end)
end

-- ------------------------------------------------------------ Diagnostics
do
	local scenario = "third-window: Run a full check-up leaves the simple view as it is, and its report is there"
	with(scenario, { page = "general" }, function(ns, UI)
		ns.SetMenuView("simple")
		ns.OpenOptions("diagnostics", true)
		-- A part of its own in the short list, there in the simple view.
		for _, sub in ipairs(UI.side.subs) do
			if sub:IsShown() and sub.key == "diagnostics.report" then press(sub) break end
		end
		local row = UI.RowFor("diagnostics.fullReport")
		if not (row and row.run and UI.RowShown("diagnostics.fullReport")) then
			fail(scenario, "the simple view has no Run a full check-up")
			return
		end
		press(row.run)
		if ns.MenuView() ~= "simple" then fail(scenario, "the check-up turned the simple view off") end
		if not UI.RowShown("diagnostics.report") then fail(scenario, "the report is not in its box") end
	end)
end

do
	local scenario = "third-window: Diagnostics' panel alone has Lock it, not the strip over it too"
	with(scenario, { page = "diagnostics" }, function(ns, UI)
		ns.db.profile.prompt.locked = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		local hero = UI.RowFor("diagnostics.holdDiag")
		if not hero.fix:IsShown() or hero.fix.label:GetText() ~= ns.L["Lock it"] then fail(scenario, "the panel has no Lock it") end
		if UI.strip.lock:IsShown() or UI.strip.line ~= nil then fail(scenario, "the strip over it says it again") end
		ns.OpenOptions("when", true)
		if not UI.strip.lock:IsShown() then fail(scenario, "on another page the strip lost its Lock it") end
		ns.db.profile.prompt.locked = true
	end)
end

-- ------------------------------------------------ the mark of a choice a look cannot show
do
	local scenario = "third-window: Put the colour on has no mark while its box shows the default"
	with(scenario, { page = "appearance" }, function(ns, UI)
		local seen, marked = 0, 0
		for _, key in ipairs(H.looks()) do
			ns.db.profile.prompt.style = key
			ns.db.profile.prompt.accentMode = "stripe"
			local item = UI.Item("appearance.accentMode")
			local shows = ns.WindowBind.Value(item)
			ns.db.profile.prompt.accentMode = nil
			local usual = ns.WindowBind.Value(item)
			ns.db.profile.prompt.accentMode = "stripe"
			seen = seen + 1
			if (shows ~= usual) ~= (UI.IsChanged("appearance.accentMode", item) == true) then
				fail(scenario, ("%s: the box shows %s, usually %s, and the mark says otherwise"):format(key, tostring(shows), tostring(usual)))
			end
			if shows ~= usual then marked = marked + 1 end
		end
		if seen < 10 or marked == 0 or marked == seen then fail(scenario, ("SKIPPED -- %d of %d looks differ"):format(marked, seen)) end
	end)
end
