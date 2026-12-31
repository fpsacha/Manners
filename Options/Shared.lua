-- Manners -- options: what several tabs of the page are built from.
--
-- The page is one file per tab, Options/<Tab>.lua, after this one and
-- Launcher.lua in the toc, and Register.lua last, which puts the tabs together
-- and registers them. They share this table: the setting accessors, the tab
-- names and the answers more than one tab asks. Each file copies what it uses
-- into locals of its own when it loads.

local _, ns = ...
local L = ns.L

local Page = {}
ns.OptionsPage = Page

---------------------------------------------------------------------------
-- get/set helpers
--
-- Each group binds to one table in the profile and uses the option's own key,
-- so adding an option is a one-liner rather than a pair of closures. A control
-- whose option key differs from its profile field (the sound controls) names
-- the field outright: moving a setting must never reset it.
---------------------------------------------------------------------------

-- Which profile table a shared getter reads, by the getter itself: what the
-- options window needs to know a control's default and whether it was changed
-- (UI.DefaultOf). A control with a getter of its own is not in it.
local BOUND = {}
Page.BOUND = BOUND

local function bind(pathFn, after, section)
	local get = function(info) return pathFn()[info[#info]] end
	local set = function(info, value)
		pathFn()[info[#info]] = value
		if after then after() end
	end
	local getColor = function(info)
		local c = pathFn()[info[#info]] or { 1, 1, 1, 1 }
		return c[1], c[2], c[3], c[4] == nil and 1 or c[4]
	end
	if section then
		BOUND[get] = section
		BOUND[getColor] = section
	end
	local setColor = function(info, r, g, b, a)
		pathFn()[info[#info]] = { r, g, b, a }
		if after then after() end
	end
	return get, set, getColor, setColor
end

local function restyle() ns.Prompt:ApplyStyle() end
local function rescan() ns.addon:StartScanner() end
local function remacro() ns.Prompt:InvalidateMacro() end
local function restyleAndMacro()
	ns.Prompt:InvalidateMacro()
	ns.Prompt:ApplyStyle()
end

local function P() return ns.db.profile.prompt end
local function S() return ns.db.profile.sources end
local function F() return ns.db.profile.filters end
local function T() return ns.db.profile.timing end
local function SND() return ns.db.profile.sound end
local function SP() return ns.db.profile.speech end
local function B() return ns.db.profile.buff end
local function PR() return ns.db.profile.priority end

local pGet, pSet, pGetColor, pSetColor = bind(P, restyle, "prompt")
-- The launcher's "N waiting" counts favours only while "People who buffed me"
-- is on, so throwing that switch changes the number on the bar.
local sGet, sSet = bind(S, function()
	if ns.RefreshBrokerText then ns.Guard("broker text", ns.RefreshBrokerText) end
end, "sources")
local fGet, fSet = bind(F, nil, "filters")
-- The armed macro is only rebuilt when the candidate changes, so a filter that
-- alters what the macro says -- rather than who is on the prompt -- has to say
-- so. restoreTarget is the only one.
local fGetMacro, fSetMacro = bind(F, remacro, "filters")
local tGet, tSet = bind(T, rescan, "timing")
local spGet, spSet = bind(SP, remacro, "speech")
-- The buff dropdown reads the pin through its own get, so only the setter.
local bSet = select(2, bind(B, restyleAndMacro))
local prGet, prSet = bind(PR, nil, "priority")

Page.restyle, Page.rescan, Page.restyleAndMacro = restyle, rescan, restyleAndMacro
Page.P, Page.S, Page.F, Page.SND, Page.SP, Page.B, Page.PR = P, S, F, SND, SP, B, PR
Page.pGet, Page.pSet, Page.pGetColor, Page.pSetColor = pGet, pSet, pGetColor, pSetColor
Page.sGet, Page.sSet, Page.fGet, Page.fSet = sGet, sSet, fGet, fSet
Page.fGetMacro, Page.fSetMacro, Page.tGet, Page.tSet = fGetMacro, fSetMacro, tGet, tSet
Page.spGet, Page.spSet, Page.bSet, Page.prGet, Page.prSet = spGet, spSet, bSet, prGet, prSet

---------------------------------------------------------------------------
-- what this character has to offer, asked by several tabs
---------------------------------------------------------------------------

local function HasClassBuffs()
	return ns.caps.hasClassBuffs == true
end

-- Whether everything this character could offer reaches its party and nobody
-- else -- a warrior's Battle Shout -- which leaves the strangers toggle with
-- nothing behind it. Core's answer, so the greeting and favour line agree.
local function OnlyReachesGroup()
	return ns.OnlyReachesGroup()
end

-- Whether there is a prompt on this character at all: a buff for somebody
-- else, or one of the class's own learned (a hunter's aspects). Start here's
-- key and preview steps and the Who to buff tab follow it.
local function HasPrompt()
	-- Or somebody to ask for a buff, with that switched on (Ask.lua).
	if ns.AskLive and ns.AskLive() then return true end
	-- Or a resurrection learned, with My group's dead on (Resurrect.lua): a
	-- monk on retail has nothing else, and its switches are on Who to buff.
	if ns.caps.res and ns.Resurrect and ns.Resurrect.Wanted() then return true end
	-- Or a hunter's pet care: Call and Revive Pet are all a retail hunter has.
	if ns.Beast and ns.Beast.KnowsCare and ns.Beast.KnowsCare() then return true end
	-- Or a learned optional class service, even with no class buff of its own.
	if ns.Courtesy and ns.Courtesy.Active and ns.Courtesy.Active() then return true end
	return ns.caps.hasClassBuffs == true or ns.OwnBuffsOnly()
end

-- Whether "Myself" is on and has something to offer: read by the warning that
-- nothing is ticked and by the summary on Start here, through the same answer
-- as the lines about saving mana (Core.lua), so they all agree.
local function OffersSelf()
	return ns.OffersSelf()
end

-- Whether every source on Who to buff is off, so the prompt never appears:
-- who.emptyWarning shows on it and the page's red dot reads it. A source this
-- class cannot use (passers-by, or yourself, for a warrior) does not count as
-- switched on: its toggle is hidden.
local function NoSources()
	local s = S()
	return not (s.owed or s.group or s.asked or (s.strangers and not OnlyReachesGroup())
		or OffersSelf())
end

-- Whether Only in cities and inns could change nothing: not ticked, and Offer nothing in
-- cities and inns on for both. Its row greys by this and says so (Window/Layout.lua).
function Page.TownsQuiet()
	local f = ns.db.profile.filters
	return f.restingOnly ~= true and f.quietInTowns == true
		and f.quietInTownsWhere ~= "cities" and f.quietInTownsWhere ~= "inns"
end

-- How many fight cards of this character's class are switched on, for the line under In a
-- fight. By its own rows: a shared profile holds the other classes' as well, and what else
-- is kept beside them is no card. Learned, and beside them those to be learned.
function Page.CardsOn()
	local on, later, m, usual = 0, 0, ns.db.profile.moments, ns.defaults.profile.moments or {}
	if type(m) ~= "table" or not ns.Moments then return 0, 0 end
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do
		-- (One this client hides what it waits for lights for nobody.)
		if m[row.key] == true and usual[row.key] ~= true and ns.Moments.CanLight(row) then
			if ns.Moments.Has(row.key) then on = on + 1 elseif ns.Moments.Later(row.key) then later = later + 1 end
		end
	end
	return on, later
end

Page.HasClassBuffs, Page.OnlyReachesGroup = HasClassBuffs, OnlyReachesGroup
Page.HasPrompt, Page.OffersSelf, Page.NoSources = HasPrompt, OffersSelf, NoSources

-- A family from the bags (Buffs.lua, `bagged`: food, the sleeping bag, a
-- flask, an elixir, a scroll): whether one of its items is in the bags, asked
-- of the client only for the page, and whether its switch under Myself is
-- shown -- food always, the rest while switched on or one is in the bags.
function Page.BaggedHeld(family)
	-- A companion pet in the journal counts as one in the bags (Companion.lua).
	if family.journal and ns.PetJournalOwned and ns.PetJournalOwned() then return true end
	local count = C_Item and C_Item.GetItemCount
	if type(count) ~= "function" then return false end
	for _, spell in ipairs(family.spells) do
		local n = ns.plain(count(spell.item))
		if type(n) == "number" and n > 0 then return true end
	end
	return false
end

function Page.BaggedShown(family)
	-- A scroll's own switch is gone while Scrolls is off (Options/Who.lua), and
	-- counts here all the same: Scrolls stands under Myself in its place, to
	-- be turned on again.
	-- One on by default (Buffs.lua, onByDefault: Magical Awareness) shows only
	-- while its item is in the bags: on, it would give every class the page.
	if family.onByDefault then return Page.BaggedHeld(family) end
	if family.food then return true end
	return ns.OwnPick(family) ~= "off" or Page.BaggedHeld(family)
end

-- Whether any such switch of this class is shown under Myself.
function Page.BaggedSwitchShown()
	for _, family in ipairs(ns.GetOwnFamilies() or {}) do
		if family.bagged and Page.BaggedShown(family) then return true end
	end
	return false
end

-- Whether a character with no prompt has a switch under Myself that would give it one: a
-- retail death knight with a flask in the bags, which is off until it is turned on. Home's
-- note names the switch then (Start.lua, noBuffs). Food counts while it is on or in the bags.
function Page.OwnSwitchWaiting()
	if HasPrompt() then return false end
	for _, family in ipairs(ns.GetOwnFamilies() or {}) do
		if family.bagged and Page.BaggedShown(family) and not family.food then return true end
		if family.food and (ns.OwnPick(family) ~= "off" or Page.BaggedHeld(family)) then return true end
	end
	return false
end

-- Move: the one button for where things sit, on every page that has one (the window's
-- header, Look, the Combat page, My own buffs). It opens the one move screen
-- (Prompt/Move.lua, PromptMove.Begin): the options window is put away, and everything
-- Manners puts on screen stands there as in the game, to be dragged and sized.
-- Done or Escape locks everything and brings this window back on the
-- page it was opened from. The window draws it twice, in its header (general.moveToggle)
-- and at the top of Look (appearance.move), because its layout places a definition
-- once; this makes both, and the fallback dialog gets them as ordinary buttons.
--
-- It moves a secure prompt, which the client refuses in a fight, so it is greyed out
-- there with the minimap menu's words.
function Page.MoveDesc()
	return L["Shows everything Manners puts on screen, where it is and as big as it is. The white outline is what will move: drag it, or drag a corner to make it bigger or smaller. Done brings you back to this page."]
end

local function MoveControl(order, also)
	return {
		type = "execute",
		name = L["Move"],
		desc = function()
			local text = Page.MoveDesc()
			if InCombatLockdown() then
				text = text .. "\n\n" .. L["The prompt cannot be moved or changed during a fight. This comes back once it ends."]
			end
			return text
		end,
		order = order,
		hidden = function() return also ~= nil and not also() end,
		disabled = function() return InCombatLockdown() end,
		func = function()
			if InCombatLockdown() then return end
			-- From Look the prompt is what it is about.
			local look = ns.OptionsTab and ns.OptionsOpen and ns.OptionsOpen() and ns.OptionsTab() == "appearance"
			if ns.PromptMove then ns.PromptMove.Begin(nil, look and "prompt" or nil) end
		end,
	}
end
Page.MoveControl = MoveControl

-- Whether the copy-for-a-bug-report box is open: a state of the window, not of
-- the profile, put back in OpenOptions and when the Settings page hides.
Page.reportOpen = false
-- And the box holding these settings as text, for the same reasons.
Page.shareOpen = false

-- Each page's name, used for its own title and wherever text on another page
-- points at it, so renaming a page cannot leave a sentence naming the old one.
-- The keys are the page ids, which never change: Ledger.lua repaints by
-- "general", and the tests and bug reports name pages by them. People is a page
-- of the window built from Who to buff's controls, not a group.
--
-- Pets is a hunter's page; any other class has only the small pet that follows it there.
local function PetsName()
	local ok, _, class = pcall(UnitClass, "player")
	return ok and ns.plain(class) == "HUNTER" and L["Pets"] or L["My companion"]
end
Page.PetsName = PetsName
local TAB = {
	general = L["Home"],
	who = L["Buffs I give"],
	people = L["People"],
	self = L["My own buffs"],
	pet = PetsName(),
	when = L["Top-ups and favours"],
	click = L["Words and emotes"],
	quiet = L["When I hold back"],
	combat = L["In a fight"],
	appearance = L["Prompt look"],
	diagnostics = L["Diagnostics"],
}

-- Text that points at a control on another page: the control's name in gold,
-- the page it is on in plain text. Where the dependency can be a `disabled` or
-- a `hidden` instead, it should be.
local function Ref(control, tab)
	return ("|cffffd100%s|r (%s)"):format(control, tab)
end

Page.TAB, Page.Ref = TAB, Ref

-- The page's name by page id, read when asked so a translation is followed. A page not listed here is read by its layout title.
local TITLE = {
	general = function() return L["Home"] end,
	who = function() return L["Buffs I give"] end,
	people = function() return L["People"] end,
	self = function() return L["My own buffs"] end,
	pet = PetsName,
	click = function() return L["Words and emotes"] end,
	quiet = function() return L["When I hold back"] end,
	combat = function() return L["In a fight"] end,
	appearance = function() return L["Prompt look"] end,
	profiles = function() return L["Profiles"] end,
	diagnostics = function() return L["Diagnostics"] end,
}

-- Which page each placed control is on, made on first use from the window's
-- layout (it loads after this file): a plain item, a {path} item, a composite's
-- ids and a section's header.
local pageOfPath

local function MakePageOf()
	local out = {}
	local layout = ns.WindowLayout
	for id, page in pairs(layout and layout.pages or {}) do
		for _, sec in ipairs(page.sections or {}) do
			if sec.header then out[sec.header] = out[sec.header] or id end
			for _, raw in ipairs(sec.items or {}) do
				if type(raw) == "string" then
					out[raw] = out[raw] or id
				-- (Drawn again on another page, it is on its own.)
				elseif type(raw) == "table" and not raw.again then
					if type(raw[1]) == "string" then out[raw[1]] = out[raw[1]] or id end
					for _, path in ipairs(raw.ids or {}) do out[path] = out[path] or id end
				end
			end
		end
	end
	return out
end

-- The name of the page a control is on, as the window shows it now (so a
-- translation, or a control that moves, is followed). nil for a control that
-- is not placed. Text that tells a player where a control is calls this and
-- never writes a page name by hand.
function Page.TabOf(path)
	if not pageOfPath then
		pageOfPath = MakePageOf()
		if next(pageOfPath) == nil then pageOfPath = nil return nil end
	end
	local id = pageOfPath[path]
	if not id then return nil end
	if TITLE[id] then return TITLE[id]() end
	local page = ns.WindowLayout.pages[id]
	return page and page.title or nil
end

-- A page registered or rebuilt: the window's defaults asked of its controls'
-- own getters go with the map (WindowPage.lua, UI.ForgetDefaults).
function Page.ForgetPageMap()
	pageOfPath = nil
	local UI = ns.WindowUI
	if UI and UI.ForgetDefaults then UI.ForgetDefaults() end
end

-- A control's name in gold and the page it is on, for text beside it.
function Page.RefTo(label, path)
	return Ref(label, Page.TabOf(path) or "")
end

---------------------------------------------------------------------------
-- the options window's view: the short list, or everything
--
-- Kept in the profile (menuView, stamped by ClampSettings: no default, so
-- AceDB never strips it): "simple" draws only the essentials the layout names
-- (Options/Window/Layout.lua, `simple`), "full" every setting. The fallback
-- dialog always draws everything.
---------------------------------------------------------------------------

function ns.MenuView()
	local profile = ns.db and ns.db.profile
	local view = type(profile) == "table" and profile.menuView or nil
	if view == "full" then return "full" end
	return "simple"
end

-- "simple" or "full", as the player chose.
function ns.SetMenuView(view)
	local profile = ns.db and ns.db.profile
	if type(profile) ~= "table" then return end
	profile.menuView = view == "simple" and "simple" or "full"
	if ns.RefreshOptionsDisplay then ns.RefreshOptionsDisplay() end
	-- The open page may have nothing on the short list: on to one that has.
	if ns.WindowUI and ns.WindowUI.LeaveEmptyPage then ns.WindowUI.LeaveEmptyPage() end
end

---------------------------------------------------------------------------
-- who the settings come to right now
--
-- A grey line at the top of every page under Buffing: who the prompt
-- is on and how many wait behind them, so a change to a switch can be seen to
-- do something. Read off what the last scan left (the prompt's own entry and
-- the queue it was picked from): never a queue built for a paint. Nil while a
-- preview stands in for the real prompt. Its second answer is true when the
-- line is the launcher's, for something that holds everybody back.
---------------------------------------------------------------------------

-- The prompt can also hold actions that aren't offers to another player.
local ACTION = { care = L["Pet care"], bond = L["Pet care"], thank = L["Thank you"] }
local RIGHT_NOW = {
	owed = L["Right now: |cffffffff%s|r -- %s, buffed you."],
	group = L["Right now: |cffffffff%s|r -- %s, in your group."],
	target = L["Right now: |cffffffff%s|r -- %s, your target."],
	nearby = L["Right now: |cffffffff%s|r -- %s, a passer-by."],
	asked = L["Right now: |cffffffff%s|r -- %s, asked for it."],
	self = L["Right now: |cffffffff%s|r -- %s, your own buff."],
	ask = L["Right now: |cffffffff%s|r -- %s, to ask for."],
}

function Page.RightNow()
	local prompt = ns.Prompt
	if not prompt or (prompt.InTest and prompt:InTest()) then return nil end
	local showing = prompt.Showing and prompt:Showing()
	if not showing then
		-- Nobody because something holds everybody back -- switched off,
		-- unlocked, snoozed, mounted, a place rule, the mana floor -- said as
		-- Home's card says it, not as an empty crowd. In a fight nobody new can
		-- come on until it ends. What the reason names is in gold, and the
		-- grey taken up again after it.
		local card = Page.PromptNow()
		if card.held then
			return "|cff888888" .. L["Right now: %s"]:format((card.reason:gsub("|r", "|r|cff888888"))) .. "|r", true
		end
		if InCombatLockdown() then
			return "|cff888888" .. L["Right now: nobody, and nobody new comes on the prompt until this fight ends."] .. "|r"
		end
		return "|cff888888" .. L["Right now: nobody to offer."] .. "|r"
	end
	local others = 0
	local queue = prompt.state and prompt.state.pickedFrom
	for _, entry in ipairs(type(queue) == "table" and queue or {}) do
		-- Nor whoever the same press lands on (Prompt/Refresh.lua, MarkWide).
		if entry.name ~= showing.name and not (showing.covers and showing.covers[entry.name]) then others = others + 1 end
	end
	local who = tostring(showing.display or showing.short or showing.name)
	local spell = (ns.EntrySpellName and ns.EntrySpellName(showing)) or (showing.buff and ns.BuffName(showing.buff)) or "?"
	local label = ACTION[showing.reason]
	local text
	if label then
		-- A thank entry's display already says "Thank <name>".
		local name = showing.short or who
		local action = L["%s -- %s"]:format("|cffffffff" .. name .. "|r|cff888888", tostring(spell) .. " (" .. label .. ")")
		text = L["Right now: %s"]:format(action)
	else
		text = (RIGHT_NOW[showing.reason] or RIGHT_NOW.nearby):format(who, tostring(spell))
	end
	if others == 1 then
		text = text .. " " .. L["1 more is waiting."]
	elseif others > 1 then
		text = text .. " " .. L["%d more are waiting."]:format(others)
	end
	return "|cff888888" .. text .. "|r"
end

-- What Home's card says: the prompt's person and spell with its icon, why,
-- and what waits behind it. Read off what the last scan left, as RightNow is
-- (the prompt's entry and the queue it was picked from), never a queue built
-- for a paint. Answers a table:
--   kind    "entry" (the real prompt), "preview" (the sample) or "empty"
--   who, spell, icon, why             the card's words, for the first two
--   reason, hint, action              for "empty": the launcher's line, the
--                                     line under it (nil for none), and the one
--                                     button ("on", "resume", "lock", "fix",
--                                     "why", or nil for none)
--   stop                              the launcher's state a "fix" is for
--                                     (Options/Diagnostics.lua, Page.FixOf)
--   held                              true while that reason is something
--                                     holding offers back, not an empty crowd
local REASON = {
	owed = L["Return buff"], group = L["in your group"], target = L["Your target"],
	nearby = L["Passer-by"], asked = L["Asked for"], self = L["Own buff"], ask = L["Ask for a buff"],
}

local function ReasonOf(entry)
	if entry.ask then return REASON.ask end
	if entry.res then return L["Resurrection"] end
	if entry.cure then return L["Cure"] end
	if entry.courtesy then return L["Courtesy"] end
	if entry.thank then return L["Thank you"] end
	if entry.care or entry.bond then return L["Pet care"] end
	return REASON[entry.reason] or REASON.nearby
end

local function IconOf(entry)
	local lib = ns.Prompt and ns.Prompt.lib
	if lib and type(lib.EntryIcon) == "function" then return lib.EntryIcon(entry) end
	return 135932
end

-- The launcher still watches under these, for a target and your own buffs,
-- but they are why nobody else is on the prompt.
local HOLDS = { placeheld = true, shortheld = true, teamhidden = true, mana = true }
-- What the launcher watches for whoever is about: with nobody on the prompt the
-- card says that nobody needs anything. The other watching states say what
-- they watch for themselves.
local PEOPLE = { watching = true, plates = true, passersheld = true }

function Page.PromptNow()
	local prompt = ns.Prompt
	if not prompt then return { kind = "empty", reason = "", action = "why" } end
	if prompt.InTest and prompt:InTest() then
		local buff = ns.SampleBuff()
		return {
			kind = "preview", who = L["Preview"], spell = buff and ns.BuffName(buff) or "",
			icon = IconOf({ buff = buff }), why = L["This is a sample; nothing is cast."],
		}
	end
	local showing = prompt.Showing and prompt:Showing()
	if showing then
		local who = tostring(showing.display or showing.short or showing.name)
		local spell = (ns.EntrySpellName and ns.EntrySpellName(showing)) or "?"
		-- The line the prompt itself shows; a player may have blanked it.
		local why = prompt.ReasonText and prompt:ReasonText(showing)
		return {
			kind = "entry", entry = showing, who = who, spell = spell, icon = IconOf(showing),
			why = type(why) == "string" and why ~= "" and why or ReasonOf(showing),
		}
	end
	-- Nobody on the prompt: why, as the launcher and the status strip say it,
	-- and the one next step.
	local watching, line, _, _, _, _, _, kind
	if ns.LauncherState then watching, line, _, _, _, _, _, kind = ns.LauncherState() end
	local reason = type(line) == "string" and line or ""
	-- A fight has its own answer, and nothing to press.
	if InCombatLockdown() and (kind == nil or watching) then
		return { kind = "empty", reason = L["Nobody new comes on the prompt until this fight ends."], held = false, stop = kind }
	end
	local held = not watching or HOLDS[kind] == true
	if reason == "" or PEOPLE[kind] then
		reason, held = L["Nobody near you needs a buff from you right now."], false
	end
	local action, hint = "why", L["Check what is holding offers back, or look at whom you buff."]
	local own, stop
	if watching and not held then own, stop = Page.OwnWaitLine() end
	if own then
		-- Something of yours is missing and a switch holds it: the reason itself
		-- where nothing else is watched for (a hunter).
		action, hint = "fix", own
		if kind == "ownwatch" then reason, hint = own, nil end
		kind = stop
	elseif kind == "off" then
		action, hint = "on", L["Your settings are kept."]
	elseif kind == "snoozed" then
		action, hint = "resume", L["Your settings are kept."]
	elseif kind == "unlocked" then
		action, hint = "lock", nil
	elseif kind == "blocked" or kind == "nosources" or kind == "shortheld" or kind == "teamhidden" then
		action, hint = "fix", nil
	elseif kind == "ownoff" then
		action, hint = "fix", Page.FixLine(kind, L["Your settings are kept."])
	elseif kind == "passersheld" then
		-- The group is watched and nobody in it needs anything; passers-by are
		-- left alone by choice, which the launcher's line says.
		action, hint = "fix", line
	elseif kind == "unlearned" then
		hint = L["The prompt starts by itself once you learn your first buff."]
	elseif kind == "plates" then
		-- The red line under the card says it.
		hint = nil
	elseif kind == "shared" then
		-- The reason is all there is to it, and nothing to press.
		action, hint = nil, nil
	elseif watching and not held then
		-- Nothing is wrong: no fault to look for.
		hint = L["The prompt comes up by itself when there is something to do."]
	end
	return { kind = "empty", reason = reason, held = held, hint = hint, action = action, stop = kind }
end

-- The queue behind the prompt, in the order it will come: runs of one kind
-- are counted, "your group (2), passers-by (1)".
local WAITING = {
	owed = L["who buffed you"], group = L["your group"], target = L["your target"],
	nearby = L["passers-by"], asked = L["asked for it"], self = L["your own buffs"], ask = L["to ask for"],
}

-- Nil with nobody behind the one on it: the line is only there to name them.
function Page.NextLine()
	local state = Page.PromptNow()
	if state.kind ~= "entry" then return nil end
	local queue = ns.Prompt.state and ns.Prompt.state.pickedFrom
	local runs = {}
	for _, entry in ipairs(type(queue) == "table" and queue or {}) do
		-- Nor whoever the same press lands on, as in RightNow.
		if entry.name ~= state.entry.name and not (state.entry.covers and state.entry.covers[entry.name]) then
			local label = ACTION[entry.reason] or WAITING[entry.reason] or WAITING.nearby
			local last = runs[#runs]
			if last and last.label == label then
				last.n = last.n + 1
			else
				runs[#runs + 1] = { label = label, n = 1 }
			end
		end
	end
	if #runs == 0 then return nil end
	local parts = {}
	for i, run in ipairs(runs) do parts[i] = ("%s (%d)"):format(run.label, run.n) end
	return L["Next: %s"]:format(table.concat(parts, ", "))
end

-- What the addon does, in one sentence: over the prompt's key, and in the old dialog
-- (Start.lua, howItWorks).
Page.HOW_IT_WORKS = L["Manners shows a small button, the prompt, with the next person to buff. Click it, or press your key, and it casts on them; the game does not let addons cast by themselves."]

-- Home's title: a greeting by this computer's clock, with the character's name where the
-- client gives it; a welcome while a new profile's questions wait.
local function FirstHome() return ns.QuickSetup.Asking() and (ns.WindowUI == nil or ns.WindowUI.FirstHome()) end

function Page.Greeting()
	local name = ns.plain(UnitName("player"))
	name = type(name) == "string" and name ~= "" and name or nil
	if FirstHome() then return name and L["Welcome, %s."]:format(name) or L["Welcome."] end
	local hour = tonumber(date("%H"))
	if hour and hour >= 5 and hour < 12 then return name and L["Good morning, %s."]:format(name) or L["Good morning."] end
	if hour and hour >= 12 and hour < 18 then return name and L["Good afternoon, %s."]:format(name) or L["Good afternoon."] end
	return name and L["Good evening, %s."]:format(name) or L["Good evening."]
end

-- The prompt's key as the game writes it, or nil.
function Page.KeyShown()
	local key = ns.Setup.Key()
	if not key then return nil end
	local shown = type(GetBindingText) == "function" and ns.plain(GetBindingText(key)) or nil
	return type(shown) == "string" and shown ~= "" and shown or key
end

-- The first word of somebody's name: what they are called in a sentence.
local function Called(entry)
	local name = tostring(entry.short or entry.name)
	return name:match("^[^ %-]+") or name
end

-- The sentence under Home's title: what the next press does, or with nobody on the prompt why.
function Page.PressLine()
	if FirstHome() then return L["Somebody buffs you. Their name comes up on one button. You buff them back."] end
	local state = Page.PromptNow()
	if state.kind == "preview" then return state.why end
	if state.kind == "empty" then return state.reason end
	local entry = state.entry
	if entry.ask then return L["Your next press asks for a buff."] end
	if entry.reason == "owed" and not (entry.res or entry.cure or entry.courtesy) then
		local key = Page.KeyShown()
		if key then return L["%s was kind to you. Press %s to return the favour."]:format(Called(entry), key) end
		if ns.Setup.CanBind() then return L["%s was kind to you. Set a key, and one press returns the favour."]:format(Called(entry)) end
		return L["Your next press returns a buff."]
	end
	if entry.reason == "self" then return L["Your next press restores your own buff."] end
	-- The card says "Your party": there is no one person on it.
	if entry.groupCast or entry.wide then return L["Your next press buffs your whole group."] end
	return L["Your next press goes to the person on the card."]
end

-- Everything the card shows, as one string: the open page is painted again
-- when it changes.
function Page.PromptNowKey()
	local s = Page.PromptNow()
	return table.concat({ s.kind, tostring(s.who), tostring(s.spell), tostring(s.why), tostring(s.reason),
		tostring(s.action), tostring(s.hint), tostring(Page.NextLine()),
		-- Home's Offer held-back buffs again comes and goes with what is held.
		tostring(ns.AnyHeldOff ~= nil and ns.AnyHeldOff()), tostring(ns.Setup.Key()) }, "|")
end

-- The line as a description, one for each page it leads (a placed control is
-- placed once). `windowOnly`: drawn only by the options window, so the old
-- dialog, which puts Who to buff and Who to skip on one tab, says it once. In
-- the window the strip over the page says what holds offers back, so the line
-- goes while it does: the same sentence is never there twice.
function Page.RightNowNote(order, windowOnly)
	return {
		type = "description",
		order = order,
		fontSize = "medium",
		hidden = function()
			local line, held = Page.RightNow()
			if line == nil then return true end
			if not (ns.OptionsWindow and ns.OptionsWindow:IsShown()) then return windowOnly == true end
			return held == true and ns.WindowUI.StripSays()
		end,
		name = function() return Page.RightNow() or "" end,
	}
end

---------------------------------------------------------------------------
-- the sidebar's red dots
--
-- One predicate per page that can hold a warning, true while that page's
-- warning shows. Each asks the same answers the warning's own `hidden` asks,
-- never the note's text or colour, so the dot and the note cannot disagree.
-- Read at paint time, after every tab file has loaded.
---------------------------------------------------------------------------

-- A buff pinned in Buff to offer that this character has not learned: offered
-- to nobody (who.pinNote in red).
local function PinUnlearned()
	local pin = ns.PinnedBuff()
	return pin ~= nil and not ns.IsBuffKnown(pin)
end

-- Automatic with nothing it can cast (who.autoNote in red). Not before the
-- first of these buffs is learned: nothing is wrong then, and nothing on the
-- page would put it right (autoNote says in grey what is waited for).
local function NothingCastable()
	return ns.caps.anyKnown == true and ns.PinnedBuff() == nil and #ns.CastableBuffs() == 0
end

-- Start here has none: a key is optional (clicking the prompt works), so no
-- key is said in gold under step 2, never as a fault.
Page.Warn = {
	-- pinNote, autoNote; alwaysNote.
	who = function()
		if not HasClassBuffs() then return false end
		return PinUnlearned() or NothingCastable() or F().whenBuffed == "always"
	end,
	-- emptyWarning; strangersPlatesNote (Who.lua, Page.PlatesWanted: passers-by
	-- on and the friendly nameplates off).
	people = function()
		if not HasClassBuffs() then return false end
		return NoSources() or (Page.PlatesWanted ~= nil and Page.PlatesWanted())
	end,
	-- appearance.noSound, appearance.accentDead.
	appearance = function()
		return (SND().enabled == true and SND().file == "None") or Page.AccentDead()
	end,
	-- diagnostics.errorList.
	diagnostics = function()
		return #ns.errors > 0
	end,
}

-- The same warnings one by one, under the control that says each: the
-- rail's red dot says it in its tip (WindowRail.lua, UI.Warnings), only while
-- its page's dot above shows, so the two never point at different things.
Page.WarnAt = {
	["who.emptyWarning"] = function() return HasClassBuffs() and NoSources() end,
	["who.pinNote"] = function() return HasClassBuffs() and PinUnlearned() end,
	["who.autoNote"] = function() return HasClassBuffs() and NothingCastable() end,
	["who.strangersPlatesNote"] = function()
		return HasClassBuffs() and Page.PlatesWanted ~= nil and Page.PlatesWanted() and true or false
	end,
	["when.alwaysNote"] = function() return HasClassBuffs() and F().whenBuffed == "always" end,
	["appearance.noSound"] = function() return SND().enabled == true and SND().file == "None" end,
	["appearance.accentDead"] = function() return Page.AccentDead() and true or false end,
	["diagnostics.errorList"] = function() return #ns.errors > 0 end,
}
