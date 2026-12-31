-- The Look page as a whole (Options/Window/WidgetsTheme.lua, Layout.lua,
-- Options/Look.lua, Looks/Looks.lua): the tabs over the looks, a look tried on
-- the prompt under the pointer, cards that wear the art the prompt draws, and
-- the chosen look's own settings under the gallery.
--
-- What it promises: tabs For my class (the player's class's looks, first, and
-- only for a class that has some), All and one per shelf, each holding what its
-- name says; For my class open the first time where there is one, else All; the
-- tab last chosen kept for the session; every look on exactly one shelf and on
-- All. The pointer on a card puts that look on the prompt and leaving puts the
-- chosen one back, a card put away or a fight starting too; a click keeps it;
-- in a fight nothing changes and the page says so. The cards' pictures follow
-- Earlier art. The section under the gallery is headed by the chosen look's
-- name and holds what goes with it, greying the round icon where the look
-- rounds it itself. New marks the looks Looks.NEW names.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every name
-- starts with "lookpage:".

local dir, H = ...

-- The Manners prompt's gallery holds every shelf but Icons, which is the combat card's
-- own (Looks.COMBAT_ONLY, tests/scenarios/combat-neon.lua).
local function PROMPT_SHELVES(Looks)
	local out = {}
	for _, cat in ipairs(Looks.CATEGORIES) do
		if cat ~= "icon" then out[#out + 1] = cat end
	end
	return out
end
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local function press(frame)
	local onClick = frame and frame:GetScript("OnClick")
	if onClick then onClick(frame, "LeftButton", false) end
end

local function enter(card)
	card._mouseOver = true
	local fn = card:GetScript("OnEnter")
	if fn then fn(card) end
end

local function leave(card)
	card._mouseOver = false
	local fn = card:GetScript("OnLeave")
	if fn then fn(card) end
end

-- Panel style's entry in the layout: { "appearance.style", widget = "themes", dense = true }.
local function styleEntry(ns)
	for _, section in ipairs(ns.WindowLayout.pages.appearance.sections) do
		for _, item in ipairs(section.items or {}) do
			if type(item) == "table" and item[1] == "appearance.style" then return item end
		end
	end
end

-- One session of `class` (in `locale`, if given) with the options window open
-- on Look, the chosen look `style`. `before(ns)` runs before the window opens.
-- `body(ns, UI, row)`.
-- `undense`: the gallery laid out as the combat prompt's is, with its tabs (a
-- row built without `dense`, WidgetsTheme.lua), for what the tabs promise.
local function with(scenario, spec, body)
	Mock.reset()
	if spec.class then Mock.class = spec.class end
	if spec.locale then Mock.locale = spec.locale end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		if spec.style then ns.db.profile.prompt.style = spec.style end
		if spec.undense then
			local entry = styleEntry(ns)
			if not (entry and entry.dense) then fail(scenario, "Panel style is not laid out dense") end
			if entry then entry.dense = nil end
		end
		if spec.before then spec.before(ns) end
		ns.OpenOptions("appearance", true)
		local UI = ns.WindowUI
		local row = UI.RowFor("appearance.style")
		if not (row and row.cards and row.tabs and UI.RowShown("appearance.style")) then
			fail(scenario, "SKIPPED -- the gallery is not on the Look page")
			return
		end
		body(ns, UI, row)
		noErrors(scenario, ns)
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The keys of the cards shown, in order.
local function shownKeys(row)
	local out = {}
	for _, card in ipairs(row.cards) do
		if card:IsShown() then out[#out + 1] = card.key end
	end
	return out
end

local function cardFor(row, key)
	for _, card in ipairs(row.cards) do
		if card:IsShown() and card.key == key then return card end
	end
end

local function same(a, b)
	if #a ~= #b then return false end
	for i = 1, #a do
		if a[i] ~= b[i] then return false end
	end
	return true
end

-- The tabs shown, left to right then down.
local function shownTabs(row)
	local out = {}
	for key, b in pairs(row.tabs) do
		if b:IsShown() then out[#out + 1] = { key = key, x = b.x or 0, y = b.y or 0 } end
	end
	table.sort(out, function(a, b) if a.y ~= b.y then return a.y < b.y end return a.x < b.x end)
	local keys = {}
	for i, t in ipairs(out) do keys[i] = t.key end
	return keys
end

local function choose(ns, row, tab)
	press(row.tabs[tab])
	ns.RefreshOptionsDisplay()
end

-- ------------------------------------------------------------------ the tabs
local function checkTabs(scenario, ns, row, class, want)
	local Looks = ns.Looks
	local tabs = shownTabs(row)
	local expected = { "mine", "all", "minimal", "classic", "themed", "class" }
	if not same(tabs, expected) then fail(scenario, class .. ": the tabs are " .. table.concat(tabs, ", ")) end
	if row.tab ~= "mine" then fail(scenario, class .. ": the page opened on " .. tostring(row.tab) .. ", not For my class") end
	local mine = shownKeys(row)
	if not same(mine, want) then
		fail(scenario, ("%s: For my class holds %s, not %s"):format(class, table.concat(mine, ", "), table.concat(want, ", ")))
	end
	local label = row.tabs.mine.label:GetText() or ""
	if not label:find(ns.L["For my class"], 1, true) or not label:find(tostring(#want), 1, true) then
		fail(scenario, class .. ": the tab reads " .. label)
	end
	-- Every shelf's tab holds that shelf, in the dropdown's order; All all of them.
	local _, sorting = Looks.Choices()
	choose(ns, row, "all")
	if not same(shownKeys(row), sorting) then fail(scenario, class .. ": All does not hold every look in order") end
	for _, cat in ipairs(PROMPT_SHELVES(Looks)) do
		choose(ns, row, cat)
		local want2 = {}
		for _, key in ipairs(sorting) do
			if Looks.Category(key) == cat then want2[#want2 + 1] = key end
		end
		if not same(shownKeys(row), want2) then fail(scenario, ("%s: the %s tab holds %s"):format(class, cat, table.concat(shownKeys(row), ", "))) end
	end
end

do
	local scenario = "lookpage: a mage's tabs, For my class first and open, holding the three mage looks"
	with(scenario, { class = "MAGE", undense = true }, function(ns, UI, row)
		checkTabs(scenario, ns, row, "MAGE", { "frost", "archmage", "firemage" })
	end)
end

do
	local scenario = "lookpage: a warrior's For my class holds Warrior"
	with(scenario, { class = "WARRIOR", undense = true }, function(ns, UI, row)
		checkTabs(scenario, ns, row, "WARRIOR", { "forge" })
	end)
end

do
	local scenario = "lookpage: a class with no look of its own has no For my class and opens on All"
	with(scenario, { class = "MAGE", undense = true, before = function(ns)
		for key, class in pairs(ns.Looks.FOR_CLASS) do
			if class == "MAGE" then ns.Looks.FOR_CLASS[key] = nil end
		end
	end }, function(ns, UI, row)
		if row.tabs.mine and row.tabs.mine:IsShown() then fail(scenario, "For my class is shown with nothing in it") end
		if row.tab ~= "all" then fail(scenario, "the page opened on " .. tostring(row.tab) .. ", not All") end
		local _, sorting = ns.Looks.Choices()
		if #shownKeys(row) ~= #sorting then fail(scenario, ("All shows %d of %d looks"):format(#shownKeys(row), #sorting)) end
	end)
end

do
	local scenario = "lookpage: the tab chosen is kept while the session lasts"
	with(scenario, { class = "MAGE", undense = true }, function(ns, UI, row)
		choose(ns, row, "classic")
		ns.CloseOptions()
		ns.OpenOptions("general", true)
		ns.OpenOptions("appearance", true)
		if row.tab ~= "classic" then fail(scenario, "the window opened Look again on " .. tostring(row.tab)) end
		local keys = shownKeys(row)
		for _, key in ipairs(keys) do
			if ns.Looks.Category(key) ~= "classic" then fail(scenario, key .. " is shown under Classic") end
		end
		if #keys == 0 then fail(scenario, "Classic shows nothing") end
	end)
end

do
	local scenario = "lookpage: every look is on exactly one shelf, on All, and a class look on Class"
	with(scenario, { class = "MAGE", undense = true }, function(ns, UI, row)
		local Looks = ns.Looks
		local seen = {}
		for _, cat in ipairs(PROMPT_SHELVES(Looks)) do
			choose(ns, row, cat)
			for _, key in ipairs(shownKeys(row)) do seen[key] = (seen[key] or 0) + 1 end
		end
		choose(ns, row, "all")
		local all = {}
		for _, key in ipairs(shownKeys(row)) do all[key] = true end
		for key in pairs(Looks.list) do
			if seen[key] ~= 1 then fail(scenario, ("%s is on %d shelves"):format(key, seen[key] or 0)) end
			if not all[key] then fail(scenario, key .. " cannot be reached from All") end
		end
		for key in pairs(Looks.FOR_CLASS) do
			if not Looks.list[key] then fail(scenario, key .. " is made for a class and is no look") end
			if Looks.Category(key) ~= "class" then fail(scenario, key .. " is made for a class and is not on Class") end
		end
		for key in pairs(Looks.NEW) do
			if not Looks.list[key] then fail(scenario, key .. " is marked New and is no look") end
		end
		-- All draws a heading over each shelf.
		for _, cat in ipairs(PROMPT_SHELVES(Looks)) do
			local h = row.heads[cat]
			if not (h and h:IsShown()) then fail(scenario, "All has no heading for " .. cat) end
		end
		choose(ns, row, "mine")
		for _, h in pairs(row.heads) do
			if h:IsShown() then fail(scenario, "a shelf's heading stays up on For my class") break end
		end
	end)
end

-- ------------------------------------------------------------------ trying a look
do
	local scenario = "lookpage: the pointer on a card puts its look on the prompt, and leaving puts the chosen one back"
	with(scenario, { class = "MAGE", style = "glass" }, function(ns, UI, row)
		local p = ns.db.profile.prompt
		ns.Prompt:ApplyStyle()
		local frost = cardFor(row, "frost")
		enter(frost)
		if ns.Prompt:Regions().look ~= ns.Looks.Get("frost") then
			fail(scenario, "the pointer on Frost Mage left the prompt in " .. tostring(ns.Prompt:Regions().look and ns.Prompt:Regions().look.key))
		end
		ns.RefreshOptionsDisplay()
		if not cardFor(row, "frost") or cardFor(row, "frost").selected then fail(scenario, "the card tried is marked as the one chosen") end
		-- From one card to the next: the second look, and the chosen one under it.
		leave(frost)
		local arcane = cardFor(row, "archmage")
		enter(arcane)
		if ns.Prompt:Regions().look ~= ns.Looks.Get("archmage") then fail(scenario, "the second card's look is not on the prompt") end
		leave(arcane)
		if p.style ~= "glass" then fail(scenario, "after the pointer left the style is " .. tostring(p.style)) end
		if ns.Prompt:Regions().look ~= nil then
			fail(scenario, "after the pointer left the prompt is still " .. tostring(ns.Prompt:Regions().look.key))
		end
	end)
end

do
	local scenario = "lookpage: a click on the card under the pointer keeps its look"
	with(scenario, { class = "MAGE", style = "glass" }, function(ns, UI, row)
		local p = ns.db.profile.prompt
		local frost = cardFor(row, "frost")
		enter(frost)
		press(frost)
		leave(frost)
		if p.style ~= "frost" then fail(scenario, "clicked and left, the style is " .. tostring(p.style)) end
		if ns.Prompt:Regions().look ~= ns.Looks.Get("frost") then fail(scenario, "clicked and left, the prompt is not Frost Mage") end
		ns.RefreshOptionsDisplay()
		local card = cardFor(row, "frost")
		if not (card and card.selected and card.on == true) then fail(scenario, "the card clicked is not marked") end
	end)
end

do
	local scenario = "lookpage: a card put away, or a fight starting, puts the chosen look back"
	with(scenario, { class = "MAGE", style = "glass", undense = true }, function(ns, UI, row)
		local p = ns.db.profile.prompt
		-- Another tab chosen with the pointer on a card: the card goes.
		enter(cardFor(row, "frost"))
		choose(ns, row, "minimal")
		if p.style ~= "glass" or ns.Prompt:Regions().look ~= nil then
			fail(scenario, "a card put away left its look on: " .. tostring(p.style))
		end
		-- The window shut with the pointer on a card.
		choose(ns, row, "mine")
		enter(cardFor(row, "archmage"))
		ns.CloseOptions()
		if p.style ~= "glass" then fail(scenario, "the window shut on a tried look: " .. tostring(p.style)) end
		ns.OpenOptions("appearance", true)
		-- A fight starting: the client says so just before the lockdown.
		enter(cardFor(row, "firemage"))
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		if p.style ~= "glass" or ns.Prompt:Regions().look ~= nil then
			fail(scenario, "a fight began on a tried look: " .. tostring(p.style))
		end
		-- And logging out, so a tried look is never saved.
		enter(cardFor(row, "frost"))
		Mock.frameEvent("PLAYER_LOGOUT")
		if p.style ~= "glass" then fail(scenario, "the game logged out with a tried look saved: " .. tostring(p.style)) end
	end)
end

do
	local scenario = "lookpage: in a fight the pointer changes nothing, and the page says so"
	with(scenario, { class = "MAGE", style = "glass" }, function(ns, UI, row)
		local p = ns.db.profile.prompt
		ns.Prompt:ApplyStyle()
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		local hint = row.hint:GetText() or ""
		if not hint:find(ns.L["In a fight a look cannot change: the one you click goes on when the fight ends."], 1, true) then
			fail(scenario, "in a fight the line under the tabs reads " .. hint)
		end
		local calls, real = 0, ns.Prompt.ApplyStyle
		ns.Prompt.ApplyStyle = function(...)
			calls = calls + 1
			return real(...)
		end
		local card = cardFor(row, "frost")
		enter(card)
		-- Under the pointer: nothing tried, not even the setting the end of the
		-- fight would draw.
		if p.style ~= "glass" then fail(scenario, "the pointer in a fight set the style to " .. tostring(p.style)) end
		leave(card)
		ns.Prompt.ApplyStyle = real
		if calls ~= 0 then fail(scenario, "the pointer in a fight restyled the prompt " .. calls .. " times") end
		if ns.Prompt:Regions().look ~= nil then fail(scenario, "the prompt changed look in a fight") end
		Mock.inCombat = false
		ns.RefreshOptionsDisplay()
		hint = row.hint:GetText() or ""
		if not hint:find(ns.L["Point at a look to try it on the prompt; click to keep it."], 1, true) then
			fail(scenario, "out of the fight the line reads " .. hint)
		end
	end)
end

-- ------------------------------------------------------------------ the pictures
do
	local scenario = "lookpage: the cards' pictures follow Earlier art"
	with(scenario, { class = "MAGE", style = "frost" }, function(ns, UI, row)
		local Looks, p = ns.Looks, ns.db.profile.prompt
		-- Every look with an earlier art has its second picture, and no other.
		for key in pairs(Looks.list) do
			if Looks.HasEarlierArt(key) ~= (Looks.previewsEarlier[key] == true) then
				fail(scenario, key .. (Looks.HasEarlierArt(key) and " has an earlier art and no picture of it: run tools/make_look_previews.py"
					or " has a picture of an earlier art it has not"))
			end
		end
		local function check(on)
			p.classicArt = on
			ns.RefreshOptionsDisplay()
			for _, key in ipairs(shownKeys(row)) do
				local card = cardFor(row, key)
				local earlier = on and Looks.HasEarlierArt(key)
				local file = tostring(card.file)
				if earlier ~= (file:find("_earlier$") ~= nil) then
					fail(scenario, ("Earlier art %s: the %s card wears %s"):format(on and "on" or "off", key, file))
				end
				local icon = earlier and Looks.previewIconEarlier[key] or Looks.previewIcon[key]
				if card.at ~= icon then fail(scenario, ("Earlier art %s: the %s card's icon is laid where the other picture has it"):format(on and "on" or "off", key)) end
				local text = earlier and Looks.previewTextEarlier[key] or Looks.previewText[key]
				if card.textAt ~= text then fail(scenario, ("Earlier art %s: the %s card's words are laid where the other picture has them"):format(on and "on" or "off", key)) end
			end
		end
		check(true)
		check(false)
		if not Looks.HasEarlierArt("frost") then fail(scenario, "SKIPPED -- Frost Mage has no earlier art") end
	end)
end

do
	local scenario = "lookpage: New marks the looks new in this release, and only those"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		choose(ns, row, "all")
		for _, card in ipairs(row.cards) do
			if card:IsShown() and card.newTag:IsShown() ~= (ns.Looks.NEW[card.key] == true) then
				fail(scenario, card.key .. (card.newTag:IsShown() and " is marked New" or " is not marked New"))
			end
			if card:IsShown() and card.title:GetWidth() + card.newTag:GetWidth() > card.w then
				fail(scenario, card.key .. ": the name and New are wider than the card")
			end
		end
	end)
end

-- ------------------------------------------------------------------ the look's own settings
do
	local scenario = "lookpage: after the gallery, folded, what goes for every look"
	with(scenario, { class = "MAGE", style = "frost" }, function(ns, UI, row)
		local L = ns.L
		local m = UI.Model("appearance")
		-- What is no one look's stands in a fold after the cards; the
		-- colours, the key and the round icon are parts of their own.
		local own = UI.Where("appearance.classicArt")
		local round = UI.Where("appearance.roundIcon")
		if not (own and own.sec.key == "appearance.about") then
			fail(scenario, "the look's settings are not in About the looks")
		end
		if own and not own.sec.fold then fail(scenario, "the look's settings are not folded") end
		UI.State().open["appearance.about"] = true
		UI.Refresh()
		local want = { "appearance.classLook", "appearance.peekOnChange", "appearance.classicArt", "appearance.classicArtNote", "appearance.gryphons" }
		for i, path in ipairs(want) do
			local w = UI.Where(path)
			if not (w and w.sec == own.sec) then fail(scenario, path .. " is not with the look's settings") end
			local e = own and own.sec.entries[i]
			if not (e and e.path == path) then fail(scenario, ("the look's settings' row %d is %s, not %s"):format(i, tostring(e and e.path), path)) end
		end
		for _, path in ipairs({ "appearance.keycap", "appearance.accentByReason", "appearance.accentMode",
			"appearance.bgColor", "appearance.roundIcon" }) do
			local w = UI.Where(path)
			if not (w and w.page == "appearance" and w.sec ~= own.sec) then fail(scenario, path .. " is not in a part of its own") end
		end
		-- What Frost Mage decides: the round icon greyed, saying why.
		local W = ns.WindowWidgets
		local e = round.e
		if not (e.row and e.row.off) then fail(scenario, "Round the icon off is live on a look that always rounds it") end
		local note = e.row and W.OffNote(e.row) or ""
		if not note:find(L["Frost Mage"], 1, true) then fail(scenario, "the round icon greys with no word of why: " .. tostring(note)) end
		if not UI.RowShown("appearance.classicArt") or not UI.RowShown("appearance.classicArtNote") then
			fail(scenario, "Earlier art or its line is not shown for a look that has an earlier art")
		end
		UI.ShowPart("appearance", "appearance.key")
		if not UI.RowShown("appearance.keycap") then fail(scenario, "Show my key is not shown for a look that draws one") end
		UI.ShowPart("appearance", "appearance.themes")
		local item = ns.WindowBind.Item("appearance.keycap")
		local values = ns.WindowBind.Values(item)
		if not (values[1] and values[1][2] == L["Same as the look (shown)"]) then
			fail(scenario, "the key's first choice does not say what Frost Mage does: " .. tostring(values[1] and values[1][2]))
		end
		if UI.RowShown("appearance.gryphons") then fail(scenario, "Glass's gryphons are offered on Frost Mage") end
		-- Glass: Earlier art and the key as Glass has them, its gryphons; the
		-- round icon live.
		local Looks = ns.Looks
		ns.db.profile.prompt.style = "glass"
		ns.RefreshOptionsDisplay()
		if UI.RowShown("appearance.classicArt") ~= Looks.HasEarlierArt("glass") then
			fail(scenario, "Earlier art is offered on Glass as it does not have one, or not as it does")
		end
		UI.ShowPart("appearance", "appearance.key")
		if UI.RowShown("appearance.keycap") ~= Looks.DrawsKey("glass") then
			fail(scenario, "Show my key is offered on Glass as it draws no key, or not as it does")
		end
		UI.ShowPart("appearance", round.sec.key)
		if round.e.row.off then fail(scenario, "Round the icon off is greyed on Glass, which reads it") end
		UI.ShowPart("appearance", "appearance.themes")
		-- The painted Glass has a gryphon's head at each end whatever the switch says:
		-- it is there under Earlier art, which is what it draws on.
		if UI.RowShown("appearance.gryphons") then fail(scenario, "the gryphons' switch is offered on the painted Glass, where it does nothing") end
		ns.db.profile.prompt.classicArt = true
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("appearance.gryphons") then fail(scenario, "Glass's gryphons are not under Earlier art") end
		ns.db.profile.prompt.classicArt = false
		-- A look with no earlier art (one painted only, whichever there is) is
		-- offered no Earlier art; under Earlier art, a look then drawing no key
		-- (a built-in look's earlier art, whichever there is) no key.
		local p = ns.db.profile.prompt
		local _, keys = Looks.Choices()
		local function first(test)
			for _, key in ipairs(keys) do
				if test(key) then return key end
			end
		end
		local bare = first(function(key) return not Looks.HasEarlierArt(key) end)
		if not bare then
			fail(scenario, "SKIPPED -- every look has an earlier art")
		else
			p.style = bare
			ns.RefreshOptionsDisplay()
			if UI.RowShown("appearance.classicArt") then fail(scenario, "Earlier art is offered on " .. bare .. ", which has none") end
		end
		p.classicArt = true
		local keyless = first(function(key) return not Looks.DrawsKey(key) end)
		if not keyless then
			fail(scenario, "SKIPPED -- every look draws a key under Earlier art")
		else
			p.style = keyless
			ns.RefreshOptionsDisplay()
			UI.ShowPart("appearance", "appearance.key")
			if UI.RowShown("appearance.keycap") then fail(scenario, "Show my key is offered on " .. keyless .. ", which draws no key") end
		end
		p.classicArt = nil
	end)
end

-- ==================================================================== the gallery first
-- Prompt look opens on every look at once: Use my class's look on each
-- character, then the cards shelf by shelf, For my class first, four to a row
-- with no line under the name (WidgetsTheme.lua, DENSE); the stage over the page
-- names the look under the pointer, Wearing, the name and the shelf on one line,
-- the sample alone in the middle of its well (WidgetsStage.lua).

-- The shown cards, top to bottom and left to right.
local function inOrder(row)
	local out = {}
	for _, card in ipairs(row.cards) do
		if card:IsShown() then out[#out + 1] = card end
	end
	table.sort(out, function(a, b)
		if a.y ~= b.y then return a.y < b.y end
		return a.x < b.x
	end)
	return out
end

do
	local scenario = "lookpage: the key, then the gallery"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		local m = UI.Model("appearance")
		if m.sections[1].key ~= "appearance.key" then fail(scenario, "the page does not open on the key but on " .. m.sections[1].key) end
		local themes = m.sections[2]
		if themes.key ~= "appearance.themes" then fail(scenario, "the gallery does not follow the key, but " .. tostring(themes.key)) return end
		if themes.fold or themes.title:GetText() ~= ns.L["Look"] then fail(scenario, "the gallery is headed " .. tostring(themes.title:GetText())) end
		local e = themes.entries[1]
		if not (#themes.entries == 1 and e.path == "appearance.style" and e.layout.widget == "themes" and e.layout.dense == true) then
			fail(scenario, "the gallery is not Panel style's cards alone, dense")
		end
		local page = ns.WindowLayout.pages.appearance
		if not page.title or not page.blurb then fail(scenario, "the page lost its title or its line") end
		-- The short list still says more is in the full view.
		ns.SetMenuView("simple")
		ns.OpenOptions("appearance", true)
		local more = UI.MenuRow("more")
		if not (more and more.frame:IsShown()) then fail(scenario, "the simple view no longer says more is in the full view") end
		ns.SetMenuView("full")
		-- Another page keeps its head.
		ns.OpenOptions("general", true)
		if (UI.header.title:GetText() or "") == "" or (UI.header.line:GetText() or "") == "" then fail(scenario, "Home lost its title or its line") end
	end)
end

do
	local scenario = "lookpage: every look at once"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		local Looks = ns.Looks
		for tab, b in pairs(row.tabs) do
			if b:IsShown() then fail(scenario, "the " .. tab .. " tab is shown over the cards") end
		end
		if row.tab ~= "all" then fail(scenario, "the gallery is on " .. tostring(row.tab) .. ", not every look") end
		local _, keys = Looks.Choices(false)
		local count = {}
		for _, card in ipairs(row.cards) do
			if card:IsShown() then count[card.key] = (count[card.key] or 0) + 1 end
		end
		for _, key in ipairs(keys) do
			if count[key] ~= 1 then fail(scenario, ("%s has %d cards"):format(key, count[key] or 0)) end
		end
		-- The one worn first, under Worn now; then For my class, holding the mage's looks in
		-- order, and those on no other shelf.
		local mine = Looks.ForClass("MAGE")
		local cards = inOrder(row)
		local worn = row.heads.worn
		if not (cards[1].key == "glass" and cards[1].shelf == "worn" and cards[1].selected) then fail(scenario, "the first card is " .. cards[1].key .. ", not the one worn") end
		if not (worn and worn:IsShown() and (worn.text:GetText() or ""):find(ns.L["Worn now"], 1, true)) then fail(scenario, "no Worn now over it") end
		for i, key in ipairs(mine) do
			local card = cards[i + 1]
			if not (card and card.key == key and card.shelf == "mine") then
				fail(scenario, ("card %d is %s, not %s on For my class"):format(i, tostring(card and card.key), key))
			end
		end
		local head = row.heads.mine
		if not (head and head:IsShown()) then
			fail(scenario, "no For my class heading")
		else
			if not (head.text:GetText() or ""):find(ns.L["For my class"], 1, true) then fail(scenario, "the heading reads " .. tostring(head.text:GetText())) end
			for cat, h in pairs(row.heads) do
				if cat ~= "mine" and cat ~= "worn" and h:IsShown() and h.y <= head.y then fail(scenario, cat .. "'s heading is over For my class") end
			end
		end
		local isMine = {}
		for _, key in ipairs(mine) do isMine[key] = true end
		for _, card in ipairs(cards) do
			if card.shelf ~= "mine" and isMine[card.key] then fail(scenario, card.key .. " is under " .. card.shelf .. " as well") end
			if card.shelf == "mine" and not isMine[card.key] then fail(scenario, card.key .. " is under For my class") end
		end
		for _, cat in ipairs(PROMPT_SHELVES(Looks)) do
			local h = row.heads[cat]
			if not (h and h:IsShown()) then fail(scenario, "no heading for " .. cat) end
		end
	end)
	-- A class with no look of its own: no For my class.
	with(scenario, { class = "MAGE", before = function(ns)
		for key, class in pairs(ns.Looks.FOR_CLASS) do
			if class == "MAGE" then ns.Looks.FOR_CLASS[key] = nil end
		end
	end }, function(ns, UI, row)
		if row.heads.mine and row.heads.mine:IsShown() then fail(scenario, "a For my class heading with nothing under it") end
		local _, keys = ns.Looks.Choices(false)
		if #inOrder(row) ~= #keys then fail(scenario, ("%d cards for %d looks"):format(#inOrder(row), #keys)) end
	end)
end

do
	local scenario = "lookpage: four across"
	local function check(row, width, want)
		row:Layout(width)
		if row.cols ~= want then fail(scenario, ("%d columns at %d wide, not %d"):format(row.cols, width, want)) end
		local rows = {}
		for _, c in ipairs(inOrder(row)) do
			rows[c.y] = rows[c.y] or {}
			table.insert(rows[c.y], c)
		end
		local full = 0
		for _, line in pairs(rows) do
			if #line > want then fail(scenario, ("%d cards in a row at %d wide"):format(#line, width)) end
			for k = 2, #line do
				if line[k].x - (line[k - 1].x + line[k - 1].w) ~= 12 then fail(scenario, ("the gap is not 12 at %d wide"):format(width)) end
			end
			if #line == want then
				full = full + 1
				local last = line[#line]
				if line[1].x ~= 0 or last.x + last.w ~= width then fail(scenario, ("a full row does not run the width at %d"):format(width)) end
			end
		end
		if full == 0 then fail(scenario, ("no full row at %d wide"):format(width)) end
	end
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		check(row, 815, 4)
		check(row, 612, 3)
	end)
	-- Without `dense` (the combat prompt's gallery): three, under the tabs.
	with(scenario, { class = "MAGE", undense = true }, function(ns, UI, row)
		row:Layout(815)
		if row.cols ~= 3 then fail(scenario, "a gallery without dense has " .. row.cols .. " columns at 815") end
		if not (row.tabs.all and row.tabs.all:IsShown()) then fail(scenario, "a gallery without dense has no tabs") end
	end)
end

do
	local scenario = "lookpage: card without its line"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		local W = ns.WindowWidgets
		local tallest = {}
		for _, c in ipairs(inOrder(row)) do
			if c.desc:IsShown() or (c.desc:GetText() or "") ~= "" then fail(scenario, c.key .. "'s card writes its line") end
			-- A picture, the name, and the padding: nothing more.
			local h = 14 + c.picH + 9 + math.ceil(W.TextHeight(c.title)) + 13
			tallest[c.y] = math.max(tallest[c.y] or 0, h)
		end
		for _, c in ipairs(inOrder(row)) do
			if c.h ~= tallest[c.y] then fail(scenario, ("%s's card is %s high, not %s"):format(c.key, tostring(c.h), tostring(tallest[c.y]))) end
		end
	end)
	with(scenario, { class = "MAGE", undense = true }, function(ns, UI, row)
		local written
		for _, c in ipairs(inOrder(row)) do
			if c.desc:IsShown() and (c.desc:GetText() or "") ~= "" then written = true end
		end
		if not written then fail(scenario, "a gallery without dense writes no line on its cards") end
	end)
end

do
	local scenario = "lookpage: the head names the look under the pointer"
	with(scenario, { class = "MAGE", style = "glass" }, function(ns, UI, row)
		local W, L = ns.WindowWidgets, ns.L
		local function check(when, key, trying)
			local title, line = ns.Looks.Card(key)
			local want = L[trying and "Trying on" or "Wearing"] .. " |cfffff5e4" .. W.Trim(title) .. "|r: " .. W.Trim(line)
			local got = UI.header.line:GetText() or ""
			if got ~= want then fail(scenario, when .. " the head reads " .. got) end
		end
		local frost = cardFor(row, "frost")
		enter(frost)
		check("under the pointer", "frost", true)
		leave(frost)
		check("back,", "glass")
		-- In a fight nothing is tried, and the head stays on the look worn.
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		enter(frost)
		check("in a fight", "glass")
		leave(frost)
		Mock.inCombat = false
	end)
end

do
	local scenario = "lookpage: no arrows"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		local stage = ns.WindowStage.Frame()
		if stage.prev or stage.next then fail(scenario, "the stage has its arrows") end
		-- At the page's left edge, in the middle of the band the head keeps for it.
		local at, s = stage.pic.points and stage.pic.points[1], UI.Measures().studio
		if not (at and at[1] == "LEFT" and at[2] == stage and at[4] == UI.Measures().x and -at[5] == stage.top + s.band / 2) then
			fail(scenario, "the sample is not in its place on the cloth")
		end
		if stage.maxSample ~= UI.PageWidth() - 260 then fail(scenario, ("the sample may grow to %s"):format(tostring(stage.maxSample))) end
	end)
end

do
	-- A look whose line is too long for one line of the head makes it a line deeper, for every
	-- look alike, so that a look tried under the pointer moves nothing.
	local scenario = "lookpage: a long line deepens the head for every look"
	with(scenario, { class = "MAGE", style = "frost", before = function(ns)
		local Card = ns.Looks.Card
		ns.Looks.Card = function(key)
			local title, line = Card(key)
			if key == "ebon" then line = string.rep("Frostmagierschleier ", 12) end
			return title, line
		end
	end }, function(ns, UI, row)
		local m = UI.Measures()
		if UI.header.base <= m.studio.head then fail(scenario, "the head is " .. UI.header.base .. " deep, with no room for a second line") end
	end)
	with(scenario, { class = "MAGE", style = "frost" }, function(ns, UI, row)
		if UI.header.base ~= UI.Measures().studio.head then fail(scenario, "the head is " .. UI.header.base .. " deep with short lines") end
	end)
end

do
	-- The note (Trying on, drawn smaller) stands beside the sample, never on it.
	local scenario = "lookpage: the note beside the sample"
	local function check(ns, UI, stage, what)
		local note, pic = stage.note, stage.pic
		if not note:IsShown() or (note:GetText() or "") == "" then fail(scenario, what .. ": no note") return end
		local at = note.points and note.points[1] or {}
		if not (at[1] == "TOPLEFT" and at[2] == stage) then fail(scenario, what .. ": the note is not on the cloth") return end
		if at[4] < stage.left + pic:GetWidth() + 16 then fail(scenario, ("%s: the note starts at %s, on the sample"):format(what, tostring(at[4]))) end
		if at[4] + note:GetWidth() > stage.left + stage.room + 1 then fail(scenario, what .. ": the note runs past the page") end
	end
	with(scenario, { class = "MAGE", style = "glass", locale = "deDE" }, function(ns, UI, row)
		local stage = ns.WindowStage.Frame()
		local fel = cardFor(row, "fel") or cardFor(row, "frost")
		enter(fel)
		if stage.note:GetText() ~= ns.L["Trying on. Click the look to wear it."] then
			fail(scenario, "trying on, the note reads " .. tostring(stage.note:GetText()))
		end
		check(ns, UI, stage, "trying on in German")
		leave(fel)
		-- Drawn big, in the look that stands furthest over and under its bar.
		ns.db.profile.prompt.scale, ns.db.profile.prompt.style, ns.db.profile.prompt.width = 2.5, "lightbringer", 300
		ns.RefreshOptionsDisplay()
		check(ns, UI, stage, "drawn smaller to fit")
		enter(fel)
		check(ns, UI, stage, "trying on at scale 2.5")
		leave(fel)
	end)
end

do
	local scenario = "lookpage: search lands"
	with(scenario, { class = "MAGE" }, function(ns, UI, row)
		local Search = ns.WindowSearch
		for _, case in ipairs({ { "Use my class's look", "appearance.classLook" }, { "Panel style", "appearance.style" } }) do
			ns.OpenOptions("general", true)
			local ref
			for _, entry in ipairs(Search.Find(case[1], UI.SearchEntries(), 8)) do
				if entry.ref and entry.ref.path == case[2] then ref = entry.ref end
			end
			if not ref then
				fail(scenario, ("%q does not find %s"):format(case[1], case[2]))
			else
				local e = UI.Choose(ref)
				if UI.page ~= "appearance" then fail(scenario, ("%q opened %s"):format(case[1], tostring(UI.page))) end
				local top = e and e.y and e.y - (UI.view.scrollY or 0)
				if not (top and top >= 0 and top < 200) then fail(scenario, ("%q lands with its row %s down the view"):format(case[1], tostring(top))) end
			end
		end
	end)
end
