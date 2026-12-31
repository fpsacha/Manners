-- The options window's delayed tooltips and sub-menus (Options/Window/Widgets.lua,
-- WindowPage.lua, Modules/Pets/Options.lua): a control's tooltip comes after a
-- second of hover and adds only what the label does not say; a long run of
-- switches folds into a row that opens a list, with how many are on; what waits
-- for a switch that is off is drawn greyed with the reason beside it.
--
-- Every scenario name starts with "menu-tooltips:".
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "menu-tooltips: "
local HAWK, MONKEY = 13165, 13163
local CALL_PET, REVIVE_PET = 883, 982

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session with the options window open on `page`, as `class`, on `client`
-- (nil: the one the run is for).
local function session(scenario, class, page, body, client)
	Mock.reset()
	if client then Mock.setFlavour(client) end
	Mock.class = class or "MAGE"
	FT.install()
	local savedKnown, savedPlayer = rawget(_G, "IsSpellKnown"), rawget(_G, "IsPlayerSpell")
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		if class == "HUNTER" then
			local set = { [HAWK] = true, [MONKEY] = true, [CALL_PET] = true, [REVIVE_PET] = true }
			IsSpellKnown = function(id) return set[id] == true end
			IsPlayerSpell = IsSpellKnown
		end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.OpenOptions(page, true)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		noErrors(scenario, ns)
	end)
	IsSpellKnown, IsPlayerSpell = savedKnown, savedPlayer
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- What a row's tooltip says: its lines, after `seconds` of the pointer on it
-- (nil: the pointer leaves again at once).
local function hover(row, seconds, leaveAfter)
	local lines = {}
	local tip = GameTooltip
	local add, show, owner = tip.AddLine, tip.Show, tip.SetOwner
	tip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
	tip.Show, tip.SetOwner = function() end, function() end
	local frame = row.hit or row.field or row.button
	local enter = frame and frame:GetScript("OnEnter")
	if enter then enter(frame) end
	if leaveAfter then
		Mock.runTimers(leaveAfter)
		local leave = frame:GetScript("OnLeave")
		if leave then leave(frame) end
	end
	Mock.runTimers(seconds)
	tip.AddLine, tip.Show, tip.SetOwner = add, show, owner
	return lines, enter ~= nil
end

-- ------------------------------------------------------------------ 1
-- A tooltip waits about a second, and is not shown at all to a pointer that
-- moves on before it.
do
	local scenario = P .. "the tooltip comes after a second of hover"
	session(scenario, "MAGE", "click", function(ns, UI)
		local row = UI.RowFor("click.enabled")
		if not (row and UI.RowShown("click.enabled")) then
			fail(scenario, "SKIPPED -- Say a line when I buff someone is not drawn")
			return
		end
		local lines, entered = hover(row, 0.5)
		if not entered then
			fail(scenario, "SKIPPED -- the row has no tooltip")
			return
		end
		if #lines > 0 then fail(scenario, "the tooltip came after half a second: " .. table.concat(lines, " / ")) end
		lines = hover(row, 1.2)
		if #lines == 0 then fail(scenario, "no tooltip a second and a bit into the hover") end
		lines = hover(row, 2, 0.4)
		if #lines > 0 then fail(scenario, "a pointer that left after 0.4 s still got a tooltip") end
	end)
end

-- ------------------------------------------------------------------ 2
-- The tooltip adds: the layout's text stands in for the desc, and the label
-- is never said again.
do
	local scenario = P .. "the tooltip says what the label leaves out"
	session(scenario, "MAGE", "click", function(ns, UI)
		ns.db.profile.prompt.thankEmote = true
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("click.thankAsk")
		if not (row and UI.RowShown("click.thankAsk")) then fail(scenario, "SKIPPED -- no Ask me before thanking row") return end
		ns.WindowLayout.tips["click.thankAsk"] = "Nothing goes out until you press."
		local want = ns.WindowLayout.tips["click.thankAsk"]
		local lines = hover(row, 1.2)
		if table.concat(lines, "\n") ~= want then
			fail(scenario, "the tooltip says " .. table.concat(lines, " / ") .. ", not the layout's tip")
		end
		local name = ns.WindowBind.Text(row.item, "name")
		for _, line in ipairs(lines) do
			if line == name then fail(scenario, "the tooltip repeats the label") end
		end
		-- A tip that only says the label says nothing.
		local saved = ns.WindowLayout.tips["click.thankAsk"]
		ns.WindowLayout.tips["click.thankAsk"] = name .. "."
		lines = hover(row, 1.2)
		ns.WindowLayout.tips["click.thankAsk"] = saved
		if #lines > 0 then fail(scenario, "a tip that is the label said it again: " .. table.concat(lines, " / ")) end
	end)
end

-- ------------------------------------------------------------------ 3
-- Nothing is said twice: a reason the page draws under a greyed control is not
-- in its tooltip as well.
do
	local scenario = P .. "the tooltip stays silent on what the page shows"
	session(scenario, "MAGE", "appearance", function(ns, UI)
		local p = ns.db.profile.prompt
		p.style, p.accentMode, p.showIcon, p.effects = "glass", "icon", false, "calm"
		ns.RefreshOptionsDisplay()
		UI.Reveal("appearance.flashStyle")
		local row = UI.RowFor("appearance.flashStyle")
		if not (row and UI.RowShown("appearance.flashStyle") and row.off) then
			fail(scenario, "SKIPPED -- Flash when someone buffs me is not drawn greyed")
			return
		end
		local reason = ns.L["Needs the spell icon, the colour marker or Full animations."]
		if not (row.offNote and row.offNote:IsShown() and row.offNote:GetText() == reason) then
			fail(scenario, "the page does not say why the row is greyed")
		end
		local lines = hover(row, 1.2)
		for _, line in ipairs(lines) do
			if line == reason then fail(scenario, "the tooltip says the reason the row already shows") end
		end
	end)
end

-- ------------------------------------------------------------------ 4
-- A moment's tooltip: When and What, in the layout's own words.
do
	local scenario = P .. "a moment's tooltip says when and what"
	session(scenario, "HUNTER", "pet", function(ns, UI)
		local path = "who.beastPraise"
		local tip = ns.WindowLayout.tips[path]
		if type(tip) ~= "table" or not (tip.when and tip.what) then
			fail(scenario, "the layout has no when and what for " .. path)
			return
		end
		UI.State().open[ns.WindowWidgets.SubKey("who.beastMomentsMenu")] = true
		UI.Reveal(path)
		local row = UI.RowFor(path)
		if not (row and UI.RowShown(path)) then fail(scenario, "SKIPPED -- the moment is not drawn") return end
		local lines = hover(row, 1.2)
		local text = table.concat(lines, "\n")
		if not (text:find(ns.L["When:"], 1, true) and text:find(tip.when, 1, true)) then
			fail(scenario, "the tooltip lacks When: " .. text)
		end
		if not (text:find(ns.L["What:"], 1, true) and text:find(tip.what, 1, true)) then
			fail(scenario, "the tooltip lacks What: " .. text)
		end
	end)
end

-- ------------------------------------------------------------------ 5
-- A long run of switches is one row: closed, its members are not drawn; the
-- row counts how many are on and opens the list.
do
	local scenario = P .. "a sub-menu counts its switches and opens"
	session(scenario, "HUNTER", "pet", function(ns, UI)
		local menu = UI.RowFor("who.beastCareMenu")
		if not (menu and UI.RowShown("who.beastCareMenu")) then
			fail(scenario, "no Looking after it row on the pet page")
			return
		end
		if UI.RowShown("who.beastRevive") then fail(scenario, "a switch of a shut sub-menu is drawn") end
		local on, total = 0, 0
		for _, path in ipairs(menu.item.layout.members) do
			local item = ns.WindowBind.Item(path, {}, menu.ctx)
			if item and not ns.WindowBind.Hidden(item) then
				total = total + 1
				if ns.WindowBind.Value(item) == true then on = on + 1 end
			end
		end
		if total == 0 then fail(scenario, "the sub-menu holds nothing") end
		local want = ns.L["%d of %d on"]:format(on, total)
		if menu.summary:GetText() ~= want then
			fail(scenario, "the row says " .. tostring(menu.summary:GetText()) .. ", not " .. want)
		end
		menu.hit:GetScript("OnClick")(menu.hit)
		if not UI.RowShown("who.beastRevive") then fail(scenario, "its switches are not drawn once it is opened") end
		-- All off, then All on.
		menu.allOff:GetScript("OnClick")(menu.allOff)
		if ns.db.profile.beast.revive ~= false or ns.db.profile.beast.call ~= false then
			fail(scenario, "All off left a switch on")
		end
		if menu.summary:GetText() ~= ns.L["%d of %d on"]:format(0, total) then
			fail(scenario, "the row does not say none are on: " .. tostring(menu.summary:GetText()))
		end
		menu.allOn:GetScript("OnClick")(menu.allOn)
		if ns.db.profile.beast.revive ~= true or ns.db.profile.beast.call ~= true then
			fail(scenario, "All on left a switch off")
		end
		-- Search lands inside a shut one and opens it.
		menu.hit:GetScript("OnClick")(menu.hit)
		if UI.RowShown("who.beastRevive") then fail(scenario, "a second click did not shut it") end
		UI.Reveal("who.beastRevive")
		if not UI.RowShown("who.beastRevive") then fail(scenario, "finding a switch in a shut sub-menu does not open it") end
	end)
end

-- ------------------------------------------------------------------ 6
-- What waits for a switch that is off is greyed, not taken away, and says why.
do
	local scenario = P .. "what waits for a switch is greyed with the reason beside it"
	session(scenario, "HUNTER", "pet", function(ns, UI)
		local wait = ns.L["Waiting for the switch above"]
		ns.db.profile.beast.all = false
		ns.RefreshOptionsDisplay()
		local menu = UI.RowFor("who.beastCareMenu")
		if menu.summary:GetText() ~= wait then
			fail(scenario, "the sub-menu says " .. tostring(menu.summary:GetText()) .. " with its switch off")
		end
		-- Its switch is in the card over it, so the reason names it.
		local bond = UI.RowFor("who.beastBond")
		if not (UI.RowShown("who.beastBond") and bond.off) then
			fail(scenario, "Bond with my pet is not drawn greyed under a switch that is off")
			return
		end
		local why = bond.offNote and bond.offNote:IsShown() and tostring(bond.offNote:GetText()) or ""
		if not why:find(ns.L["Everything for my pet"], 1, true) then
			fail(scenario, "Bond with my pet is greyed and does not name its switch: |" .. why .. "|")
		end
		if UI.RowShown("who.beastPace") then fail(scenario, "How often moments come is drawn under a bond that cannot be") end
		-- Open, the sub-menu says it beside its buttons, and its buttons do nothing.
		menu.hit:GetScript("OnClick")(menu.hit)
		if menu.allOn:IsEnabled() or menu.allOff:IsEnabled() then fail(scenario, "All on and All off are live under a master that is off") end
		if not menu.wait:IsShown() then fail(scenario, "the open sub-menu gives no reason for its greyed rows") end
		if not UI.RowShown("who.beastCall") then fail(scenario, "the open sub-menu's rows are taken away under a master that is off") end
		local before = ns.db.profile.beast.call
		menu.allOff:GetScript("OnClick")(menu.allOff)
		menu.allOn:GetScript("OnClick")(menu.allOn)
		if ns.db.profile.beast.call ~= before then fail(scenario, "All on changed a switch under a master that is off") end
		-- Back on: the reason goes.
		ns.db.profile.beast.all = true
		ns.RefreshOptionsDisplay()
		if bond.offNote and bond.offNote:IsShown() then fail(scenario, "the reason stayed with its switch on") end
		if menu.wait:IsShown() then fail(scenario, "the sub-menu's reason stayed with its switch on") end
	end)
end

-- ------------------------------------------------------------------ 7
-- A sub-menu under a switch goes with it while that switch is off, and so do
-- the switches of one that was left open.
do
	local scenario = P .. "an open sub-menu goes with the switch it is under"
	local journal = rawget(_G, "C_PetJournal")
	rawset(_G, "C_PetJournal", { GetSummonedPetGUID = function() end })
	session(scenario, "MAGE", "pet", function(ns, UI)
		ns.db.profile.beast.companion = true
		UI.State().open[ns.WindowWidgets.SubKey("who.beastCompanionMenu")] = true
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("who.beastCompanionQuest") then fail(scenario, "SKIPPED -- the open sub-menu's switches are not drawn") return end
		ns.db.profile.beast.companion = false
		ns.RefreshOptionsDisplay()
		if UI.RowShown("who.beastCompanionMenu") then fail(scenario, "the sub-menu stays under a switch that is off") end
		if UI.RowShown("who.beastCompanionQuest") then fail(scenario, "its switches stay on the page without it") end
		local first = UI.SwitchFor("who.beastCompanionQuest")
		if not (first and first.path == "who.beastCompanion") then fail(scenario, "a search for one does not name the switch to turn on first") end
	end, "camelot") -- a client with a pet journal
	rawset(_G, "C_PetJournal", journal)
end
