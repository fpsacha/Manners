"""Listing images for CurseForge, Wago and the README, drawn by the renderers.

These used to be product shots painted by hand in Pillow, with the panel's
size and colours read out of Core.lua and everything else restated here. Every
restated detail was a way for the pictures to drift from the addon, and they
did: the panel they showed was an older look. Now nothing about the prompt, the
ledger or the options window is drawn here. tools/render_prompt.py,
tools/render_ledger.py and tools/render_options.py load the addon on the mock
client, put it into a state and draw the frame tree it built; this file only
chooses the states, lays the results out on a painted scene (tools/backdrops)
or a plain dark tone and writes the captions. Five things are laid on
afterwards, none of them the addon's to draw: a mouse pointer and a key, a
mouse with a button lit, a ring round a control of the
window (found in the frame tree), a row of action bar slots (the game's, not
the addon's; the Manners slot shows the spell the prompt would cast, which is
the prompt's own icon), and a controller button's glyph where the prompt's key
chip holds the client's inline atlas for it (the renderer has no atlas art).

    python tools/make-screenshots.py            # into .github/media
    python tools/make-screenshots.py --strict   # refuse to draw anything doubtful
    python tools/make-screenshots.py --out DIR --addon OTHER_TREE
    python tools/make-screenshots.py --out DIR --only looks,options   # some of them, while working

What it writes, in the gallery's order (GALLERY below, which .github/gallery.md
and .github/media/UPLOAD.md follow), the stills 1280 pixels wide and the
animated ones 800. The order tells the story a browsing player needs: the
moment the addon is for, who it offers, the looks, the ledger, the window.
A full run into .github/media also writes drawn.json (tools/drawn_record.py),
which tests/validate.py holds this file, the backdrops and the icons to.

    manners-prompt.png             the moment: somebody buffed you, one press, your buff lands
    manners-reasons.png            the five reasons somebody is offered, each in its colour
    manners-looks.png              eight of the thirty-one looks, nothing alike
    manners-looks-class.png        a look for every class
    manners-look-STYLE.gif         a buff landing in a look, animated (FILMS: Glass, Lightbringer, Stormcaller)
    manners-more.png               a resurrection, a cure, water asked for, asking for a buff
    manners-yourself.png           three prompts for the player's own buffs
    manners-ledger.png             the favour ledger with a day of ordinary play in it
    manners-list.png               the list under the prompt, a name lit, and what each click does
    manners-fight.png              the fight cards: four lit, each with its word, and eight frames for them
    manners-options.png            the options window on Buffing, People: who gets your buff
    manners-setup.png              the guided first setup, on its first question
    manners-actionbar.png          the Manners macro on an action bar, the prompt on a key and on a controller
    manners-languages.png          the prompt in each of the eight translations
    manners-looks-simple.png       the quiet looks
    manners-palette.png            the standard and the colour-blind reason colours

The faces and the icons of the options window and of the setup are the game's own,
read off the game on this PC: MANNERS_GAME_ART names the folder tools/game_art.py
filled, which stays outside the repository. Without it they are stand-ins, white
where a face would be: CI draws so, and drawn.json is not written then.

Every player name is invented. Real names from a live session once reached a
draft of these images; they belong to real people and were scrubbed. Keep it
that way.

--strict refuses to write anything when a picture would show something other
than what it claims: a state the addon cannot build or that raised a guarded
error, the wrong person or the wrong reason on the prompt, a list that is not
the people and buffs the picture names or a name under the cursor the tooltip
is not about, a tooltip that no longer says what each click does, a
resurrection, cure, courtesy or ask that is a plain buff under that caption,
an options window that fails render_options' own checks (text cut, rows
overlapping, a control off the window, contrast under 4.5:1), that is not on
the page its picture names or lacks a setting it rings, an icon neither
tools/icons nor its painted stand-ins have, a look on none of the three
pictures of looks, a ledger row the queue would never have produced, an animated picture whose frames do not move, a line the client
would cut with an ellipsis, a translated picture still in English, a character
the font cannot draw (a Chinese line in a Latin face comes out as boxes), or no
TrueType face at all. Without it the same
problems are printed and the images are written anyway, so a local run still
shows what went wrong. CI runs it strictly.

Needs lupa, Pillow and numpy, as the renderers do. The picture of the languages
needs Chinese and Korean faces: Microsoft YaHei, JhengHei and Malgun Gothic on
Windows, Noto Sans CJK on Linux (fonts-noto-cjk).
"""
import argparse
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import drawn_record  # noqa: E402 - what the pictures were drawn from
import fonts  # noqa: E402 - the caption faces
import render_prompt as rp  # noqa: E402 - the prompt's drawing code

# render_ledger replaces render_prompt's layout class with its own reading of
# one unsettled anchoring case when it is imported. That reading is right for
# the ledger and deliberately not for the prompt, so both are kept and each
# picture is drawn with its own.
PromptTree = rp.Tree
import render_ledger as rl  # noqa: E402 - the ledger's drawing code
LedgerTree = rl.Tree
import render_options as ro  # noqa: E402 - the options window's drawing code
import render_cards as rc  # noqa: E402 - the fight cards' states and their letters

ROOT = rp.ROOT
OUT = os.path.join(ROOT, ".github", "media")
WIDTH = 1280
# The renderers draw at twice the size and scale down; the pictures here are
# composed at that size too, so the backdrop and the panels are shrunk together.
SS = rp.SUPER

# The client language each translated picture is drawn in, and the name the
# picture gives it. The spell name is what that client calls Arcane Intellect:
# the mock answers in English for every client, and a German prompt offering
# "Arcane Intellect" is a picture of a client that does not exist. The names are
# those of spell 10157 in SpellName, Forever 1.60.1.71542, each locale's own
# table on wago.tools; the Italian one gives it in English.
LANGUAGES = [
    ("deDE", "Deutsch", "Arkane Intelligenz"),
    ("esES", "Español", "Intelecto Arcano"),
    ("frFR", "Français", "Intelligence des arcanes"),
    ("itIT", "Italiano", "Arcane Intellect"),
    ("koKR", "한국어", "신비한 지능"),
    ("ptBR", "Português (Brasil)", "Intelecto Arcano"),
    ("zhCN", "简体中文", "奥术智慧"),
    ("zhTW", "繁體中文", "秘法智慧"),
]

# Faces with the Chinese and Korean glyphs in, by platform. Latin text drawn with them is
# still text; the Latin faces render_prompt prefers have no Chinese at all.
CJK_REGULAR = [
    r"C:\Windows\Fonts\msyh.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc",
    "/usr/share/fonts/google-noto-cjk/NotoSansCJK-Regular.ttc",
    "/System/Library/Fonts/PingFang.ttc",
]
CJK_BOLD = [
    r"C:\Windows\Fonts\msyhbd.ttc",
    "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/noto-cjk/NotoSansCJK-Bold.ttc",
    "/usr/share/fonts/google-noto-cjk/NotoSansCJK-Bold.ttc",
    "/System/Library/Fonts/PingFang.ttc",
] + CJK_REGULAR
# Windows keeps a face to a script: these stand before YaHei for the two it
# does not draw, or draws in mainland shapes. Noto Sans CJK has all of them.
CJK_OWN = {
    "koKR": (r"C:\Windows\Fonts\malgun.ttf", r"C:\Windows\Fonts\malgunbd.ttf"),
    "zhTW": (r"C:\Windows\Fonts\msjh.ttc", r"C:\Windows\Fonts\msjhbd.ttc"),
}
CJK_LOCALES = ("zhCN", "zhTW", "koKR")
LATIN_REGULAR = list(rp.FONT_CANDIDATES)
LATIN_BOLD = list(rp.BOLD_CANDIDATES)
# Whether this run draws in the face the published pictures are drawn in, the
# renderer's first choice. CI's is wider by a fifth, and one check reads its
# result differently there (see Layer, `may_cut`).
IN_PUBLISHED_FACE = os.path.exists(LATIN_REGULAR[0])

# The looks drawn landing a buff, as animated pictures: the look, the name the
# picture gives it and the line under it. Named here because the states below
# are made from them.
FILMS = [
    ("glass", "Glass", "The look you start with."),
    ("stormcaller", "Shaman", "Chain lightning arcs when your buff lands."),
    ("lightbringer", "Paladin", "The sun of the Light flares when your buff lands."),
]

problems = []


def problem(msg):
    if msg not in problems:
        problems.append(msg)
        print("  problem: " + msg, file=sys.stderr)


# ---------------------------------------------------------------- states
#
# The renderers' own states are built to test the look -- one person each, or
# the same four names over and over. The listing pictures want a scene, so they
# have states of their own, added to the renderers' lists at run time. They
# drive the addon the way render_prompt.lua's do, through the handlers and
# entry points the client and Core would call, and never paint anything.
#
# Each prompt state leaves the person the addon put on top, and why, in
# ShotTop, so the run can check the picture shows what its caption says.

# The spell API the states and the options window are drawn over, shared by
# both chunks: the mock names every spell it does not know Arcane Intellect and
# gives every spell the same icon. These are the names the pictures need
# besides its own (a mage's armor), and the icon each spell is shown with,
# keyed by the name the client gives it. An icon is the client's file id, drawn
# from its file in tools/icons (ICON_FILES, below).
SPELL_LUA = r"""
local OWN_NAMES = {}
for _, id in ipairs({ 10220, 10219, 7320, 7302, 7301, 7300, 168 }) do OWN_NAMES[id] = "Frost Armor" end
-- What the newer kinds of entry cast: a priest's Resurrection, a druid's two
-- cures, a mage's Conjure Water (every rank, so whichever the addon picks is
-- named).
for _, id in ipairs({ 2006, 2010, 10880, 10881, 20770 }) do OWN_NAMES[id] = "Resurrection" end
OWN_NAMES[8946], OWN_NAMES[2782] = "Cure Poison", "Remove Curse"
for _, id in ipairs({ 5504, 5505, 5506, 6127, 10138, 10139, 10140, 468766 }) do OWN_NAMES[id] = "Conjure Water" end
local ICONS = {
	["Blessing of Wisdom"] = 135970,
	["Blessing of Kings"] = 135995,
	["Blessing of Might"] = 135906,
	["Blessing of Salvation"] = 135969,
	["Blessing of Light"] = 135944,
	["Frost Armor"] = 135843,
	["Power Word: Fortitude"] = 135987,
	["Resurrection"] = 135955,
	["Cure Poison"] = 136067,
	["Conjure Water"] = 132794,
}

-- The mock's spell API with those over it. `translated` is what this client
-- calls Arcane Intellect, or nothing.
local function spellApi(translated)
	rawset(_G, "C_Spell", nil)
	local base = C_Spell
	local api = {}
	for k, v in pairs(base) do api[k] = v end
	api.GetSpellName = function(id)
		local name = OWN_NAMES[id] or base.GetSpellName(id)
		if name == "Arcane Intellect" and translated and translated ~= "" then return translated end
		return name
	end
	api.GetSpellTexture = function(id)
		return ICONS[OWN_NAMES[id] or base.GetSpellName(id)] or base.GetSpellTexture(id)
	end
	return api
end
"""

PROMPT_STATES = r"""
local R, spellName = ...

-- What the states below change in the mock, each as the mock has it: every
-- state is put back to these before it runs (see the end), so a paladin in one
-- picture is never the paladin in the next.
local realUnitClass, realPowerMax = UnitClass, UnitPowerMax
local realKnown, realPlayerSpell = IsSpellKnown, IsPlayerSpell
local realLevel, realInventoryItem = rawget(_G, "UnitLevel"), rawget(_G, "GetInventoryItemID")
local realTip = { GameTooltip.SetOwner, GameTooltip.AddLine, GameTooltip.AddDoubleLine }
local realShift, realBindingText = rawget(_G, "IsShiftKeyDown"), rawget(_G, "GetBindingText")
-- What the newer moments stand in front of the mock: who is dead, what
-- somebody wears that harms them, what the bags hold, whether you rest.
local WORLD = { "UnitIsDeadOrGhost", "UnitIsGhost", "UnitHasIncomingResurrection", "UnitAffectingCombat",
	"C_UnitAuras", "GetItemCount", "IsResting" }
local realWorld = {}
for _, name in ipairs(WORLD) do realWorld[name] = rawget(_G, name) end

local function people(names)
	Mock.unitNames = names
	UnitExists = function(unit)
		if unit == "player" then return true end
		return names[unit] ~= nil
	end
end

-- The mock says "in my party" for every unit once there is a group at all; a
-- picture of the list wants the party to be the party tokens and nobody else.
local function partyIsParty()
	UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party") ~= nil end
	UnitInSubgroup = UnitInParty
end

--SPELLS

-- What this client calls the buff, and the icons and names the mock lacks,
-- put in front of the mock, which answers in English whatever the language.
-- A table left from the last state is taken away first, so the mock's own
-- comes back underneath.
local function spells()
	rawset(_G, "C_Spell", spellApi(spellName))
end

-- Who each unit is, for the pictures that give different people different
-- buffs: the mock calls every unit a priest with a mana bar. A warrior or a
-- rogue has none, which is what sends a paladin's Wisdom to somebody else.
local function classes(map)
	UnitClass = function(unit)
		local class = map[unit]
		if not class then return realUnitClass(unit) end
		return class:sub(1, 1) .. class:sub(2):lower(), class
	end
	UnitPowerMax = function(unit, ...)
		local class = map[unit]
		if class == "WARRIOR" or class == "ROGUE" then return 0 end
		return realPowerMax(unit, ...)
	end
end

-- What the player has learned: the ranks of those of the class's buffs for
-- others named by key, and any other spell ids.
local function know(ns, class, keys, ids)
	local set = {}
	for _, id in ipairs(ids or {}) do set[id] = true end
	for _, key in ipairs(keys or {}) do
		local buff = ns.FindBuff(class, key)
		for _, id in ipairs(buff and buff.ranks or {}) do set[id] = true end
	end
	IsSpellKnown = function(id) return set[id] == true end
	IsPlayerSpell = IsSpellKnown
end

-- What the tooltip is told, kept with its colours: the mock keeps the words
-- alone. The picture draws the box; every word in it is the addon's.
local function recordTooltip()
	ShotTip = nil
	GameTooltip.SetOwner = function(self, owner, anchor)
		realTip[1](self, owner, anchor)
		ShotTip = { anchor = anchor, owner = type(owner) == "table" and owner._serial or nil, lines = {} }
	end
	GameTooltip.AddLine = function(self, text, r, g, b, wrap)
		realTip[2](self, text)
		if ShotTip then
			ShotTip.lines[#ShotTip.lines + 1] = { text = tostring(text), r = r, g = g, b = b, wrap = wrap and true or false }
		end
	end
	GameTooltip.AddDoubleLine = function(self, left, right, lr, lg, lb, rr, rg, rb)
		realTip[3](self, left, right)
		if ShotTip then
			ShotTip.lines[#ShotTip.lines + 1] = { left = tostring(left), right = tostring(right),
				lr = lr, lg = lg, lb = lb, rr = rr, rg = rg, rb = rb }
		end
	end
end

-- As render_prompt.lua boots: up with nobody about, well past the login and
-- every cooldown, and the nameplates the state names known to the scan.
local function boot(ns, names)
	-- The player is somebody else in the pictures: Mort Defrette is the one who
	-- buffs you there, and nobody is offered a buff back to themselves.
	Mock.playerName = { "Tamsin", "Alder" }
	spells()
	people(names)
	ns.addon:OnInitialize()
	ns.addon:OnEnable()
	ns.addon:PLAYER_ENTERING_WORLD()
	Mock.runTimers(3)
	Mock.advance(60)
	wipe(ns.owed)
	wipe(ns.tried)
	ns.pendingClick = nil
	for unit in pairs(names) do
		if unit:find("^nameplate") then ns.nameplateUnits[unit] = true end
	end
	ns.Guard("probe", ns.ProbeCapabilities)
	return ns
end

-- The player a paladin, who gives a fighter another blessing than a caster:
-- the five reasons side by side are then not five times one icon.
local function blessings(ns, names, map)
	Mock.class = "PALADIN"
	classes(map)
	know(ns, "PALADIN", { "wisdom", "might", "kings" })
	boot(ns, names)
	ns.MoveBuff("wisdom", -1)
end

-- The panel a little wider than the default, for the moments that name
-- Mort Defrette in full: "could not buff Mort Defrette" is cut at
-- 220 with the fonts CI draws with, and the hero's steps keep one size.
local function roomy(ns)
	ns.db.profile.prompt.width = 260
end

local function owe(ns, name, class)
	ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = class or "PRIEST" }
end

-- Somebody asking for the buff in /say, as the client delivers the line.
local function ask(ns, name, unit, line)
	ns.addon:CHAT_MSG_SAY("CHAT_MSG_SAY", line or "int pls?", name, "Common", "", "", "", 0, 0, "", 0, 1,
		"Player-1-" .. unit)
end

local function settle(ns)
	ns.Prompt:ApplyStyle()
	ns.addon:Tick()
	FrameTree.settle()
	local queue = ns.BuildQueue()
	local top = queue[1]
	ShotTop = top and { name = top.name, reason = top.reason } or false
	-- Everybody the addon would offer, in order, and what each would get.
	ShotQueue = {}
	for i, entry in ipairs(queue) do
		ShotQueue[i] = { name = entry.name, reason = entry.reason, buff = entry.buff and entry.buff.key or false }
	end
end

local function list(ns, rows)
	ns.db.profile.prompt.showQueue = true
	ns.db.profile.prompt.queueRows = rows
end

local ELOWEN = { "Mort", "Defrette" }
local BRAM = { "Bram", "Cinderfell" }
local MARIBEL = { "Maribel", "Quickwater" }
local OSKAR = { "Oskar", "Fenwick" }
local SABLE = { "Sable", "Harrow" }
local MIRA = { "Mira", "Holt" }

-- The mouse on a name in the list, as the client does it: the row's own
-- OnEnter lights it and puts the tooltip up (Prompt/Button.lua).
local function hover(ns, n)
	local button = ns.Prompt:Regions().rowButtons[n]
	local onEnter = button:GetScript("OnEnter")
	onEnter(button)
	FrameTree.settle()
	ShotHover = { id = button._serial, row = n }
end

-- A key or a controller button bound to the prompt, in a look that shows the
-- key (Arcane), with the client's own words for it: tests/mockmacros.lua
-- answers GetBindingText as the client does, a pad button as the inline atlas
-- of its glyph, which the picture paints where the chip holds it.
local function keyed(ns, key)
	Mock.bindings = { [key] = "CLICK MannersPrompt:LeftButton" }
	rawset(_G, "GetBindingText", Mock.bindingText)
	boot(ns, { nameplate1 = ELOWEN })
	ns.db.profile.prompt.style = "arcane"
	-- The key on the prompt is what this picture is of: Show my key, always.
	ns.db.profile.prompt.keycap = "show"
	owe(ns, "Mort Defrette")
	settle(ns)
	ns.ClampSettings()
	ShotStyle = ns.db.profile.prompt.style
end

-- A weapon in each hand and what the bags hold, as the client answers about
-- them: the mock's item API is the weapon's enchants alone. Item ids are
-- Buffs.lua's; the dagger is a made-up id of subclass 15, as GetItemInfoInstant
-- answers one.
local INSTANT_POISON, DAGGER = 8928, 900015
local ITEMS = {
	[INSTANT_POISON] = { name = "Instant Poison VI", icon = 132273 },
	[DAGGER] = { weapon = 15 },
}
local function carrying(counts, hands, level)
	rawset(_G, "C_Item", nil)
	local base = C_Item
	local api = {}
	for k, v in pairs(base or {}) do api[k] = v end
	api.GetItemCount = function(id) return counts[id] or 0 end
	api.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id].name end
	api.RequestLoadItemDataByID = function() end
	api.GetItemIconByID = function(id) return ITEMS[id] and ITEMS[id].icon end
	api.GetItemInfoInstant = function(id)
		local item = ITEMS[id] or {}
		if item.weapon then return id, "Weapon", "", "INVTYPE_WEAPON", 135932, 2, item.weapon end
		return id, "Miscellaneous", "", "", item.icon or 135932, 15, 0
	end
	rawset(_G, "C_Item", api)
	rawset(_G, "GetInventoryItemID", function(unit, slot)
		if unit == "player" then return hands[slot] end
	end)
	rawset(_G, "UnitLevel", function(unit)
		if unit == "player" then return level end
		return 12
	end)
end

-- The newer moments' own settle: a few seconds on first, past every reading
-- the addon keeps of who is dead or what they wear, and what the top of the
-- queue is offered for, which the reason alone no longer says (a resurrection
-- and a cure are both "group").
local function settleKind(ns)
	Mock.advance(4)
	settle(ns)
	local top = ns.BuildQueue()[1]
	ShotKind = top and {
		res = top.res and true or false, cure = top.cure and true or false,
		courtesy = top.courtesy and top.courtesy.stage or false, ask = top.ask and true or false,
		spell = ns.EntrySpellName(top),
	} or false
end

-- A buff landing in a look, for the animated pictures: the favour waiting,
-- and the same favour returned. The time is the picture's (`--at`).
local function landing(style, landed)
	return function(ns)
		boot(ns, { nameplate1 = ELOWEN })
		roomy(ns)
		ns.db.profile.prompt.style = style
		owe(ns, "Mort Defrette")
		settle(ns)
		ns.ClampSettings()
		ShotStyle = ns.db.profile.prompt.style
		if landed then
			ns.Prompt:ShowOutcome("cast", "Mort Defrette", ns.L["favour returned"])
			FrameTree.settle()
		end
	end
end

local added = {
	-- More than buffs, one moment each. A priest in a party of three, one of
	-- them dead: the resurrection comes before the member missing Fortitude.
	{ key = "shot-res", at = 0.85, setup = function(ns)
		Mock.class = "PRIEST"
		Mock.groupSize = 3
		partyIsParty()
		know(ns, "PRIEST", { "fortitude" }, { 2006, 2010 })
		rawset(_G, "UnitIsDeadOrGhost", function(unit) return unit == "party1" end)
		rawset(_G, "UnitIsGhost", function() return false end)
		rawset(_G, "UnitHasIncomingResurrection", function() return false end)
		rawset(_G, "UnitAffectingCombat", function() return false end)
		boot(ns, { party1 = OSKAR, party2 = MIRA })
		settleKind(ns)
	end },
	-- A druid whose party wears Mark of the Wild already, one of them
	-- poisoned, with Cure my party and raid ticked.
	{ key = "shot-cure", at = 0.85, setup = function(ns)
		Mock.class = "DRUID"
		Mock.groupSize = 3
		Mock.held = { [1126] = true }
		partyIsParty()
		know(ns, "DRUID", {}, { 1126, 8946, 2782 })
		local base = C_UnitAuras
		rawset(_G, "C_UnitAuras", setmetatable({
			GetAuraDataByIndex = function(unit, index, filter)
				if filter ~= "HARMFUL" then return base.GetAuraDataByIndex(unit, index, filter) end
				if unit ~= "party1" or index ~= 1 then return nil end
				return { name = "Deadly Poison", spellId = 2818, dispelName = "Poison",
					expirationTime = Mock.now + 60, duration = 60, isHarmful = true, auraInstanceID = 9001 }
			end,
		}, { __index = base }))
		boot(ns, { party1 = BRAM, party2 = MIRA })
		ns.db.profile.sources.cures = true
		ns.ForgetCureRead("party1")
		settleKind(ns)
	end },
	-- A mage with water in the bags and Water and food ticked, asked in /say.
	{ key = "shot-water", at = 0.85, setup = function(ns)
		Mock.class = "MAGE"
		know(ns, "MAGE", { "intellect" }, { 5504, 5505, 5506, 6127, 10138, 10139, 10140 })
		rawset(_G, "GetItemCount", function() return 20 end)
		rawset(_G, "IsResting", function() return false end)
		boot(ns, { nameplate1 = MARIBEL })
		ns.db.profile.sources.asked = true
		ns.db.profile.sources.courtesyRefresh = true
		ask(ns, "Maribel Quickwater", "nameplate1", "water pls")
		settleKind(ns)
	end },
	-- A warrior, who has nothing to give, beside a priest: with Ask people
	-- for a buff I'm missing ticked, the prompt offers to ask.
	{ key = "shot-ask", at = 0.85, setup = function(ns)
		Mock.class = "WARRIOR"
		Mock.unitClass = "PRIEST"
		Mock.playerHeld = {}
		rawset(_G, "IsResting", function() return false end)
		rawset(_G, "UnitAffectingCombat", function() return false end)
		boot(ns, { nameplate1 = SABLE })
		ns.db.profile.sources.ask = true
		-- Nobody is asked until they have stayed in reach a while; the picture skips the wait.
		if ns.Ask then ns.Ask.ARRIVE_SECONDS = 0 end
		settleKind(ns)
	end },
	-- A favour to return, the pulse near its brightest: one of the five
	-- reasons, from a druid; and the prompt each translated picture shows.
	{ key = "shot-favour", at = 0.85, setup = function(ns)
		blessings(ns, { nameplate1 = ELOWEN }, { nameplate1 = "DRUID" })
		owe(ns, "Mort Defrette", "DRUID")
		settle(ns)
	end },
	{ key = "shot-owed", at = 0.85, setup = function(ns)
		Mock.playerName = { "Tamsin", "Alder" }
		boot(ns, { nameplate1 = ELOWEN })
		owe(ns, "Mort Defrette")
		settle(ns)
	end },
	-- The hero's moment: that same favour returned, the cast confirmed. The
	-- queue is read before the outcome is painted, so ShotTop is still the
	-- favour the button was about to return; what the prompt then shows is
	-- the addon's own outcome for a buff that landed. The time is where the
	-- landing reads best: the rings off the icon spread, the wave crossing
	-- the panel, the words fully drawn.
	{ key = "shot-landed", at = 0.20, setup = function(ns)
		boot(ns, { nameplate1 = ELOWEN })
		roomy(ns)
		owe(ns, "Mort Defrette")
		settle(ns)
		ns.Prompt:ShowOutcome("cast", "Mort Defrette", ns.L["favour returned"])
		FrameTree.settle()
	end },
	-- The same favour as it arrives: which frame is taken is the picture's
	-- choice (`--at`), not the state's.
	{ key = "shot-moment-arrival", at = 0.05, setup = function(ns)
		boot(ns, { nameplate1 = ELOWEN })
		roomy(ns)
		owe(ns, "Mort Defrette")
		settle(ns)
	end },
	{ key = "shot-target", at = 0.85, setup = function(ns)
		blessings(ns, { target = BRAM }, { target = "WARRIOR" })
		settle(ns)
	end },
	{ key = "shot-asked", at = 0.85, setup = function(ns)
		blessings(ns, { nameplate1 = MARIBEL }, { nameplate1 = "ROGUE" })
		ns.db.profile.sources.asked = true
		ask(ns, "Maribel Quickwater", "nameplate1", "kings pls?")
		settle(ns)
	end },
	{ key = "shot-group", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		blessings(ns, { party1 = OSKAR }, { party1 = "PALADIN" })
		settle(ns)
	end },
	{ key = "shot-nearby", at = 0.85, setup = function(ns)
		blessings(ns, { nameplate1 = SABLE }, { nameplate1 = "ROGUE" })
		settle(ns)
	end },
	-- The list with a name under the cursor. A paladin on Forever, with the
	-- buff order Buffs I give shows in its own picture (Wisdom first): a caster
	-- is offered Wisdom and a fighter Kings, so the icons beside the names are
	-- not all one. Five people, five reasons: the target on the panel, the
	-- other four in the list, and the cursor on the second.
	{ key = "shot-click", at = 0.85, setup = function(ns)
		Mock.class = "PALADIN"
		Mock.groupSize = 2
		partyIsParty()
		classes({ target = "WARRIOR", nameplate1 = "DRUID", nameplate2 = "ROGUE",
			party1 = "PALADIN", nameplate3 = "ROGUE" })
		know(ns, "PALADIN", { "wisdom", "might", "kings" })
		boot(ns, { target = BRAM, nameplate1 = ELOWEN, nameplate2 = MARIBEL, party1 = OSKAR,
			nameplate3 = SABLE })
		recordTooltip()
		ns.db.profile.sources.asked = true
		list(ns, 4)
		ns.MoveBuff("wisdom", -1)
		owe(ns, "Mort Defrette", "DRUID")
		ask(ns, "Maribel Quickwater", "nameplate2", "kings pls?")
		-- The whole tooltip, which the picture's captions rest on: Short, the
		-- default, says what the clicks do only with Shift held.
		ns.db.profile.prompt.tooltip = "full"
		settle(ns)
		hover(ns, 2)
	end },
	-- A mage with Arcane Intellect up and no armor.
	{ key = "shot-self-armor", at = 0.85, setup = function(ns)
		Mock.class = "MAGE"
		know(ns, "MAGE", { "intellect" }, { 168 })
		Mock.playerHeld = { [10157] = true, [10156] = true, [1461] = true, [1460] = true, [1459] = true }
		boot(ns, {})
		settle(ns)
	end },
	-- A rogue with a poison in the bags and a bare dagger in each hand.
	{ key = "shot-self-poison", at = 0.85, setup = function(ns)
		Mock.class = "ROGUE"
		carrying({ [INSTANT_POISON] = 2 }, { [16] = DAGGER, [17] = DAGGER }, 60)
		know(ns, "ROGUE", {}, {})
		boot(ns, {})
		-- A weapon's poison is off by default since 1.12: ticked to Automatic,
		-- as the rogue in the picture has.
		for _, families in pairs(ns.OWN_BUFFS or {}) do
			for _, family in ipairs(families) do
				if family.enhance then ns.db.profile.ownBuffs.pick[family.key] = "auto" end
			end
		end
		settle(ns)
	end },
	-- A mage who has dropped her own Arcane Intellect: the buff she gives
	-- everybody else, come round to her.
	{ key = "shot-self-intellect", at = 0.85, setup = function(ns)
		Mock.class = "MAGE"
		know(ns, "MAGE", { "intellect" })
		Mock.playerHeld = {}
		boot(ns, {})
		ns.ForgetUnitAuras(ns.plain(UnitGUID("player")))
		settle(ns)
	end },
	-- A key on the prompt, and a controller's first face button.
	{ key = "shot-key", at = 0.85, setup = function(ns) keyed(ns, "F") end },
	{ key = "shot-pad", at = 0.85, setup = function(ns) keyed(ns, "PAD1") end },
	-- All five reasons on screen at once, in either palette.
	{ key = "shot-palette-standard", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { target = BRAM, nameplate1 = ELOWEN, party1 = OSKAR, nameplate2 = SABLE, nameplate3 = MARIBEL })
		ns.db.profile.sources.asked = true
		list(ns, 4)
		owe(ns, "Mort Defrette")
		ask(ns, "Maribel Quickwater", "nameplate3")
		settle(ns)
	end },
	{ key = "shot-palette-colourblind", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { target = BRAM, nameplate1 = ELOWEN, party1 = OSKAR, nameplate2 = SABLE, nameplate3 = MARIBEL })
		ns.db.profile.sources.asked = true
		list(ns, 4)
		ns.db.profile.prompt.reasonPalette = "colourblind"
		owe(ns, "Mort Defrette")
		ask(ns, "Maribel Quickwater", "nameplate3")
		settle(ns)
	end },
}
-- The same moment in every look the Look tab offers: a favour to return, two
-- passers-by waiting behind it (the count), and a key bound to the prompt, as
-- most players who use it have -- the looks that show the key only show it
-- with one bound. ShotStyle is the look the profile ends up on, so a look the
-- addon refused or put back is caught rather than drawn under another's name.
for _, style in ipairs({ "glass", "framed", "playerframe", "toast", "arcane", "minimal", "ghost", "hairline", "pill", "slate", "outline", "luxe", "ribbon", "letter", "warchief", "gearworks", "frost", "firemage", "archmage", "fel", "wild", "lightbringer", "stormcaller", "ebon", "leather", "forge", "priest", "rogue", "monk", "demonhunter", "evoker" }) do
	added[#added + 1] = { key = "shot-look-" .. style, at = 0.85, setup = function(ns)
		Mock.bindings = { F = "CLICK MannersPrompt:LeftButton" }
		boot(ns, { nameplate1 = ELOWEN, nameplate2 = SABLE, nameplate3 = MIRA })
		ns.db.profile.prompt.style = style
		-- A little wider than a new profile: a painted look with its keycap and
		-- the count both up has less room, and a thirteen-letter name is cut.
		ns.db.profile.prompt.width = math.max(ns.db.profile.prompt.width, 290)
		owe(ns, "Mort Defrette")
		settle(ns)
		ns.ClampSettings()
		ShotStyle = ns.db.profile.prompt.style
	end }
end
for _, style in ipairs({ --GIFS
}) do
	added[#added + 1] = { key = "shot-wait-" .. style, at = 0.85, setup = landing(style, false) }
	added[#added + 1] = { key = "shot-land-" .. style, at = 0.20, setup = landing(style, true) }
end
-- Every state starts from the mock as it was: what an earlier one made of the
-- classes, the spellbook, the bags and the tooltip is put back first.
local function restore()
	UnitClass, UnitPowerMax = realUnitClass, realPowerMax
	IsSpellKnown, IsPlayerSpell = realKnown, realPlayerSpell
	rawset(_G, "C_Item", nil)
	rawset(_G, "UnitLevel", realLevel)
	rawset(_G, "GetInventoryItemID", realInventoryItem)
	rawset(_G, "IsShiftKeyDown", realShift)
	rawset(_G, "GetBindingText", realBindingText)
	for _, name in ipairs(WORLD) do rawset(_G, name, realWorld[name]) end
	GameTooltip.SetOwner, GameTooltip.AddLine, GameTooltip.AddDoubleLine = realTip[1], realTip[2], realTip[3]
	ShotTip, ShotHover, ShotQueue, ShotKind = nil, nil, nil, nil
end
for _, state in ipairs(added) do
	local setup = state.setup
	state.setup = function(ns)
		restore()
		return setup(ns)
	end
	state.title = state.key
	table.insert(R.states, state)
end
"""
PROMPT_STATES = PROMPT_STATES.replace("--SPELLS\n", SPELL_LUA)
PROMPT_STATES = PROMPT_STATES.replace("--GIFS\n", ", ".join('"%s"' % f[0] for f in FILMS) + "\n")

# The options window's, added to render_options.lua's in the same way: the
# spell icons put in front of the mock's one for all (re-read by the probe,
# which asked for them at login).
OPTIONS_STATES = r"""
local R = ...
--SPELLS

R.BEFORE.icons = function(ns)
	rawset(_G, "C_Spell", spellApi(nil))
	ns.Guard("probe", ns.ProbeCapabilities)
	-- No version in the footer: a store picture outlives the release it was drawn on.
	ns.BUILD = ""
	-- The modules as they ship: Achievements is off until it is switched on
	-- (## DefaultState in its toc).
	local base = C_AddOns
	rawset(_G, "C_AddOns", setmetatable({
		GetAddOnEnableState = function(folder) return folder == "Manners_Achievements" and 0 or 2 end,
	}, { __index = base }))
end

-- A key on the prompt, as most players who use it have: without one the Start
-- here page carries a red dot, which says the setup is not done.
R.BEFORE.keybound = function()
	Mock.bindings = { F = "CLICK MannersPrompt:LeftButton" }
end

-- Nor in the foot's link to what is new.
R.AFTER.nonews = function(ns)
	ns.WindowUI.footer.news:Hide()
end

-- A turn of the wheel down Home, so the box that sets the key is in sight too.
R.AFTER.down = function(ns)
	ns.WindowUI.ScrollTo(56)
end

"""
OPTIONS_STATES = OPTIONS_STATES.replace("--SPELLS\n", SPELL_LUA)

# A day of ordinary play, oldest first, through Ledger.lua's own entry points:
# favours returned, one still owed, one that ran out, one nothing you cast
# could return, buffs given to the group and to strangers.
#
# The ledger is written to directly, which skips the addon's judgement of who
# can be offered anything: a row saying Arcane Intellect went to a warrior is a
# row the addon never writes, and one was drawn four rows under a warrior it
# said nothing could reach. So every person here is also put to the queue, the
# way it weighs a favour it has no unit token for -- by class alone -- and a row
# the queue disagrees with is recorded in ShotDoubts for the run to report.
LEDGER_STATES = r"""
local R = ...

-- Whether the queue would offer this person anything. A debt with no token is
-- the one path that judges somebody by class and nothing else, so it asks the
-- addon's own question without restating which classes have mana.
local function offered(ns, name, class)
	local saved = ns.owed[name]
	ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = class }
	local found = false
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name then found = true end
	end
	ns.owed[name] = saved
	return found
end

local function doubt(msg)
	ShotDoubts[#ShotDoubts + 1] = msg
end

local function received(ns, name, class, spell, useless)
	-- A useless favour is one nothing you cast could return; any other is one
	-- the prompt would have offered to pay back.
	if offered(ns, name, class) == (useless == true) then
		doubt(name .. " (" .. class .. ") is drawn as "
			.. (useless and "beyond anything you cast" or "a favour you could return")
			.. ", and the queue says otherwise")
	end
	ns.Ledger.Received({ name = name, class = class, key = spell }, useless)
end
local function returned(ns, name, ago)
	ns.Ledger.Settled(name, { at = GetTime() - ago }, { buffKey = "intellect" }, 1459)
end
local function gave(ns, name, class, inGroup)
	if not offered(ns, name, class) then
		doubt(name .. " (" .. class .. ") is drawn as given Arcane Intellect, "
			.. "which the queue would never offer them")
	end
	ns.Ledger.Settled(name, nil, { inGroup = inGroup, class = class }, 1459)
end

local function day(ns)
	received(ns, "Isolde Brightwind", "PALADIN", 20217)
	Mock.advance(40)
	returned(ns, "Isolde Brightwind", 40)
	Mock.advance(3 * 3600)
	gave(ns, "Pell Ambersong", "HUNTER", false)
	Mock.advance(300)
	gave(ns, "Nadia Coldbrook", "WARLOCK", false)
	Mock.advance(2400)
	received(ns, "Faelan Dunmere", "DRUID", 1126)
	Mock.advance(900)
	ns.Ledger.LetGo("Faelan Dunmere")
	Mock.advance(3600)
	-- The group's two have mana: Arcane Intellect is no use to anybody
	-- without, and the prompt does not offer it to them.
	gave(ns, "Oskar Fenwick", "PALADIN", true)
	Mock.advance(15)
	gave(ns, "Wren Tallowmere", "HUNTER", true)
	Mock.advance(1200)
	received(ns, "Korwin Blackbriar", "WARRIOR", 6673, true)
	Mock.advance(900)
	received(ns, "Rowan Ashvale", "PRIEST", 21562)
	Mock.advance(25)
	returned(ns, "Rowan Ashvale", 25)
	Mock.advance(600)
	gave(ns, "Sable Harrow", "SHAMAN", false)
	Mock.advance(400)
	received(ns, "Mort Defrette", "DRUID", 1126)
	Mock.advance(30)
end

table.insert(R.states, { key = "shot-ledger", title = "shot-ledger", setup = function(ns)
	day(ns)
	-- Months of play behind the day, so the counts at the top are worth
	-- showing: the lifetime counts are kept apart from the list, which holds
	-- only its last 200 rows, so these stand beside it as they would in game.
	local t = ns.db.char.ledger.totals
	t.received, t.returned, t.letGo, t.group, t.strangers = 164, 137, 21, 58, 212
	ns.addon:HandleSlash("ledger")
	-- At its own size: the picture enlarges it, and has the caption beside it.
	ns.Ledger.Window():SetScale(1)
end })
"""


def fwd(p):
    return p.replace("\\", "/")


def prompt_states(addon_dir, locale="", spell_name=""):
    """render_prompt.lua, loaded as render_prompt.load_states loads it, with the
    listing states added. Loaded here rather than through load_states because
    the states are compiled in the same Lua runtime, which that hides."""
    rp.draw_from(addon_dir)  # its art from the tree drawn
    lua = rl.lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().print = lambda *a: None
    run = lua.eval("function(path, dir, addon, locale) "
                   "local f = assert(loadfile(path)) return f(dir, addon, locale) end")
    R = run(fwd(os.path.join(ROOT, "tools", "render_prompt.lua")), fwd(ROOT), fwd(addon_dir),
            locale)
    # The width the addon is told a line is, as render_prompt sets it: the
    # face this picture draws with, so a line it shrank to fit is drawn fitting.
    # In the face the line is set in, as render_prompt measures: Ribbon, Letter
    # and Leather set their names in a display serif much wider than the
    # regular face, and a width taken in the wrong one fits a name the picture
    # then draws cut.
    lua.globals().FrameTree.measure = lambda text, size, _path=None: (
        rp.get_font(float(size) * 4, face=lua.globals().FrameTree.fontPath).getlength(rp.plain_text(text)) / 4)
    lua.compile(PROMPT_STATES)(R, spell_name)
    return lua, R


def ledger_states(addon_dir):
    rp.draw_from(addon_dir)  # its art from the tree drawn
    lua = rl.lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().print = lambda *a: None
    run = lua.eval("function(path, dir, addon, measure) "
                   "local f = assert(loadfile(path)) return f(dir, addon, measure) end")
    R = run(fwd(os.path.join(ROOT, "tools", "render_ledger.lua")), fwd(ROOT), fwd(addon_dir),
            rl.measure)
    lua.compile(LEDGER_STATES)(R)
    return lua, R


def options_states(addon_dir, cls):
    """render_options.lua, loaded as render_options.load loads it, as the
    class `cls`, with the listing's states added. Loaded here rather than
    through render_options.load because the states are compiled in the same
    Lua runtime, which that hides."""
    rp.draw_from(addon_dir)  # its art from the tree drawn
    lua = ro.lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().print = lambda *a: None
    run = lua.eval("function(path, dir, addon, locale, class, measure, wrap) "
                   "local f = assert(loadfile(path)) return f(dir, addon, locale, class, measure, wrap) end")
    R = run(fwd(os.path.join(ROOT, "tools", "render_options.lua")), fwd(ROOT), fwd(addon_dir),
            "", cls, ro.measure, ro.lua_wrap)
    lua.compile(OPTIONS_STATES)(R)
    return lua, R


def use_faces(locale):
    """Point render_prompt at a face that has the language's script in it."""
    if locale in CJK_LOCALES:
        regular, bold = [[f] for f in CJK_OWN[locale]] if locale in CJK_OWN else ([], [])
        rp.FONT_CANDIDATES[:] = regular + CJK_REGULAR + LATIN_REGULAR
        rp.BOLD_CANDIDATES[:] = bold + CJK_BOLD + LATIN_BOLD
    else:
        rp.FONT_CANDIDATES[:] = LATIN_REGULAR
        rp.BOLD_CANDIDATES[:] = LATIN_BOLD
    rp._font_cache.clear()


def snap_of(R, lua, key, *args):
    """One state's snapshot, or None with the reason recorded."""
    lua.globals().ShotTop = None
    lua.globals().ShotQueue = None
    lua.globals().ShotHover = None
    lua.globals().ShotTip = None
    try:
        snap = R["run"](key, *args)
    except Exception as e:  # noqa: BLE001 - a Lua error is a state that cannot be built
        problem("%s: the addon could not be put into this state: %s" % (key, e))
        return None, None
    if snap is None:
        problem("%s: the renderer has no such state" % key)
        return None, None
    snap = rp.to_py(snap)
    if snap.get("errors"):
        problem("%s: %d guarded error(s), first %s" % (key, snap["errors"], snap.get("firstError")))
    top = rp.to_py(lua.globals().ShotTop)
    return snap, top if isinstance(top, dict) else None


def shown_texts(snap, tree_class):
    tree = tree_class(snap)
    out = []
    for r in tree.regions.values():
        if r["kind"] != "FontString" or not r.get("text"):
            continue
        if not all(c.get("shown", True) for c in tree.chain(r)):
            continue
        if (r.get("alpha") if r.get("alpha") is not None else 1) <= 0:
            continue
        out.append(rp.plain_text(r["text"]).strip())
    return [t for t in out if t]


def expect_top(key, top, name, reason):
    if not top:
        problem("%s: nobody is on the prompt; the picture would show it empty" % key)
    elif top.get("name") != name or top.get("reason") != reason:
        problem("%s: the prompt shows %s (%s), not %s (%s)"
                % (key, top.get("name"), top.get("reason"), name, reason))


def expect_names(key, texts, names):
    # Read without case: a look may set names in capitals.
    joined = "\n".join(texts).lower()
    for name in names:
        if name.lower() not in joined:
            problem("%s: %s is not drawn anywhere on it" % (key, name))


# ---------------------------------------------------------------- glyphs

_notdef = {}
_glyph = {}


def missing_glyphs(path, text):
    """The characters of `text` the face at `path` draws as its missing-glyph
    box. Pillow draws whatever the face gives it without complaint, so a
    Chinese line in a Latin face is a row of identical boxes that nothing else
    would notice."""
    if path is None:
        return sorted(set(c for c in text if not c.isspace()))
    font = ImageFont.truetype(path, 24)
    if path not in _notdef:
        # A private-use character no face used here defines.
        _notdef[path] = bytes(font.getmask("\U0010FFFD"))
    out = set()
    for c in set(text):
        if c.isspace() or c == "\u200b":
            continue
        key = (path, c)
        if key not in _glyph:
            _glyph[key] = bytes(font.getmask(c)) == _notdef[path]
        if _glyph[key]:
            out.add(c)
    return sorted(out)


def check_glyphs(key, texts):
    for bold in (False, True):
        path = rp.font_path(bold)
        if path is None:
            problem("%s: no TrueType face is installed; the renderer would draw the bitmap "
                    "default" % key)
            return
        gone = missing_glyphs(path, "".join(texts))
        if gone:
            problem("%s: %s cannot draw %s -- it would come out as boxes"
                    % (key, os.path.basename(path), "".join(gone[:12])))


# ---------------------------------------------------------------- layers

# Set while a layer is drawn: the flat colour the renderer's backdrop is
# replaced with, and the canvas it left behind, before it was clipped.
_matte = [None]
_last = [None]
_backdrop = rp.Canvas.backdrop
_image = rp.Canvas.image


def _matte_backdrop(self, kind=None, seed=7):
    if _matte[0] is None:
        return _backdrop(self, kind, seed)
    self.rgb[:] = _matte[0]


def _keep_image(self):
    _last[0] = self.rgb.copy()
    return _image(self)


rp.Canvas.backdrop = _matte_backdrop
rp.Canvas.image = _keep_image

# The lines drawn cut while the current layer is drawn. The addon leaves a
# line that does not fit to the client, which cuts it and adds an ellipsis, so
# the text the addon set is whole and only the drawing shows the cut: a
# translated passer-by row once went out cut short with every check on the
# text passing. The test is the one render_prompt.draw_text cuts
# on, asked before it draws; the ledger's single lines go through it as well.
_cut = []
_draw_text = rp.draw_text

# An inline atlas in a line: |A:name:height:width|a, which the client draws as a
# picture in the line (a controller button's glyph on a key chip). The renderer
# has no atlas art and would draw the markup as letters, so the markup is left
# out here, the region noted, and the picture paints a glyph where it was.
ATLAS = re.compile(r"\|A:([^:|]*):(\d+):(\d+)[^|]*\|a")
_atlases = []


def _noting_cuts(canvas, tree, r, box, alpha, px, grown=1.0):
    text = r.get("text")
    if text is not None and ATLAS.search(str(text)):
        _atlases.append(r["id"])
        bare = ATLAS.sub("", str(text))
        if not bare.strip():
            return
        r = dict(r, text=bare)
        text = bare
    width = box[2] - box[0]
    if text is not None and r.get("wordWrap") is False and width > 0:
        font = r.get("font") or {}
        f = rp.get_font((font.get("size") or 12) * tree.eff_scale(r) * px)
        full = "".join(p[0] for p in rp.runs(str(text), (1, 1, 1, 1)))
        if f.getlength(full) > width + 0.5:
            _cut.append(rp.plain_text(text).strip())
    return _draw_text(canvas, tree, r, box, alpha, px, grown)


rp.draw_text = _noting_cuts


class Layer:
    """A drawn UI element that can be laid over any backdrop.

    Every way the renderer puts a region on its canvas -- blended, added,
    multiplied -- is linear in what was there before. So drawing the same
    frames once over black and once over white gives, per pixel, what the UI
    adds (`add`) and how much of the world shows through (`through`), and over
    any backdrop the result is add + through * backdrop, exactly: the glow, the
    translucent panel and the text over it land on the painted world as they
    would have been drawn on it. Kept at the renderer's supersampled size and
    cropped to what the UI covers."""

    def __init__(self, draw, key, frame=None, may_cut=()):
        del _cut[:]
        del _atlases[:]
        _matte[0] = 0.0
        draw()
        black = _last[0]
        _matte[0] = 1.0
        draw()
        white = _last[0]
        _matte[0] = None
        # `may_cut`: lines the addon hangs between two edges for the client to
        # cut where they do not fit (a ledger row's line, whose tooltip has
        # it whole). In the published face a cut one is still a
        # picture nobody wants and is refused; in a wider face it says nothing
        # about the published picture, and is noted.
        for line in dict.fromkeys(_cut):
            # Nor does any other line: a wider face (the runner's DejaVu) cuts
            # what the published one fits, the more so in a painted look's well.
            if not IN_PUBLISHED_FACE:
                print("  note: %s: cut in this face, as the client would cut it: %s" % (key, line),
                      file=sys.stderr)
            else:
                problem("%s: a line is drawn cut: %s" % (key, line))
        # The lines holding an inline atlas, left blank for a glyph.
        self.atlases = sorted(set(_atlases))
        add, through = black, np.clip(white - black, 0, 1)
        covered = (add.max(axis=2) > 1.5 / 255) | (through.min(axis=2) < 1 - 1.5 / 255)
        ys, xs = np.nonzero(covered)
        pad = 2 * SS
        y0, y1 = max(0, ys.min() - pad), min(add.shape[0], ys.max() + 1 + pad)
        x0, x1 = max(0, xs.min() - pad), min(add.shape[1], xs.max() + 1 + pad)
        self.add = add[y0:y1, x0:x1]
        self.through = through[y0:y1, x0:x1]
        # Where the screen is on it: the screen point at the top left of what
        # was drawn and the pixels to a unit (the prompt's renderer leaves
        # them on draw_state; the options window's are handed in), and how
        # much was cropped off, so a point in screen units can be found on
        # the layer afterwards.
        self.frame = frame or getattr(rp.draw_state, "frame", None)
        self.crop = (x0, y0)

    @property
    def size(self):
        """Width and height in output pixels."""
        return self.add.shape[1] / SS, self.add.shape[0] / SS

    def scaled(self, k):
        """This layer at `k` times its size. The renderer draws at whole
        scales only (see `pixels`); what it adds and what it lets through are
        both linear, so a drawn layer may be brought down to any size."""
        h, w = self.add.shape[:2]
        size = (max(1, int(round(w * k))), max(1, int(round(h * k))))

        def fit(a):
            return np.stack([np.asarray(Image.fromarray(a[..., c].astype(np.float32), "F").resize(size, Image.LANCZOS))
                             for c in range(3)], axis=-1)
        out = object.__new__(Layer)
        out.add, out.through = np.clip(fit(self.add), 0, None), np.clip(fit(self.through), 0, 1)
        out.atlases, out.crop = self.atlases, (self.crop[0] * k, self.crop[1] * k)
        left, top, px = self.frame
        out.frame = (left, top, px * k)
        return out

    def at(self, x, y):
        """Where the screen point (x, y), in UI units with y up, is on this
        layer, in output pixels from its top left."""
        left, top, px = self.frame
        return ((x - left) * px - self.crop[0]) / SS, ((top - y) * px - self.crop[1]) / SS


def pixels(zoom):
    """Renderer pixels per UI unit for a zoom, which has to be whole. The
    addon fits its lines to widths measured at the true font size, and the
    renderer opens its face at a whole-pixel size: at a fractional scale a
    label rounds a hair wider than it was measured and is drawn cut with an
    ellipsis the game would never show ("All ti..." for "All time")."""
    px = zoom * SS
    if px != int(px):
        raise ValueError("zoom %s gives %s pixels per unit, not a whole number" % (zoom, px))
    return int(px)


def prompt_layer(key, snap, zoom):
    rp.Tree = PromptTree
    # Wide enough that a glow or a list under the button is never clipped;
    # the layer is cropped to what the prompt covers afterwards.
    rp.TILE_W, rp.TILE_H = 640, 360
    return Layer(lambda: rp.draw_state(snap, px=pixels(zoom)), key)


def ledger_layer(key, snap, zoom, may_cut=()):
    rp.Tree = LedgerTree
    return Layer(lambda: rl.draw_window(snap, px=pixels(zoom)), key, may_cut=may_cut)


def options_layer(key, scene, zoom):
    """The options window, laid out in `scene`, as a layer. The window is
    drawn framed on itself, as render_options draws it, and the frame is
    kept so a control can be found on the layer."""
    frame = ro.window_frame(scene)
    px = pixels(zoom)
    return Layer(lambda: ro.draw_scene(scene, px, None, frame), key, frame=(frame[0], frame[3], px))


class Sheet:
    """A transparent sheet laid over the board like a layer, painted in
    output pixels: what the pictures add to the addon's own drawing -- a
    tooltip box, a mouse pointer, a ring round a control. It never stands in
    for something the addon draws; the words on it are the addon's."""

    def __init__(self, w, h):
        self.w, self.h = int(np.ceil(w)), int(np.ceil(h))
        self.add = np.zeros((self.h * SS, self.w * SS, 3), np.float32)
        self.alpha = np.zeros((self.h * SS, self.w * SS), np.float32)

    @property
    def through(self):
        return np.repeat((1 - self.alpha)[..., None], 3, axis=2)

    @property
    def size(self):
        return self.w, self.h

    def paint(self, shape, colour, alpha=1.0):
        """Lay `colour` over the sheet where `shape` covers it. `shape(draw,
        k)` draws 255 on a mask `k` pixels to an output pixel, and is drawn
        at four times the size and brought down so its edges are smooth."""
        k = SS * 2
        mask = Image.new("L", (self.w * k, self.h * k), 0)
        shape(ImageDraw.Draw(mask), k)
        mask = mask.resize((self.w * SS, self.h * SS), Image.LANCZOS)
        cov = (np.asarray(mask, np.float32) / 255 * alpha)[..., None]
        self.add = np.asarray(colour, np.float32) * cov + self.add * (1 - cov)
        self.alpha = cov[..., 0] + self.alpha * (1 - cov[..., 0])

    def text(self, x, y, raw, size, colour, bold=False):
        """One line, its colour codes honoured, left edge at x and the top of
        its em square at y. Returns its width."""
        face = rp.get_font(size * SS * 2, bold)
        pieces = rp.runs(raw, tuple(colour) + (1,))
        cx = x
        for piece, c in pieces:
            def shape(d, k, piece=piece, cx=cx):
                d.text((cx * k, y * k), piece, font=face, fill=255)
            self.paint(shape, c[:3])
            cx += face.getlength(piece) / (SS * 2)
        return cx - x

    def picture(self, x, y, rgb):
        """An opaque picture, `rgb` an (h, w, 3) array at the sheet's own
        resolution, laid with its top left at x, y in output pixels."""
        h, w = rgb.shape[:2]
        X, Y = int(round(x * SS)), int(round(y * SS))
        self.add[Y:Y + h, X:X + w] = rgb
        self.alpha[Y:Y + h, X:X + w] = 1.0


def measure_line(raw, size, bold=False):
    """How wide `raw` is drawn at `size` output pixels, colour codes left out."""
    return rp.get_font(size * SS * 2, bold).getlength(rp.plain_text(raw)) / (SS * 2)


def art_sheet(path, size):
    """A picture of ours with its own transparency, `size` output pixels
    across."""
    im = Image.open(path).convert("RGBA").resize((size * SS, size * SS), Image.LANCZOS)
    a = np.asarray(im, np.float32) / 255
    sheet = Sheet(size, size)
    sheet.alpha = a[..., 3]
    sheet.add = a[..., :3] * a[..., 3:]
    return sheet


def actionbar_sheet(zoom, slots):
    """A short row of action bar slots as the game draws its bars: square
    slots on a dark bevelled frame, the icon inset with a faint gloss, the
    key in the top right corner and a macro's name along the bottom; a slot
    on cooldown has the game's dark sweep over what is left of it. Nothing
    here is the addon's: the bar is the game's, and the only thing of
    Manners on it is the spell its macro stands for. `slots` is a list of
    (icon file or None, key text, macro name or None, cooldown left 0..1)."""
    u = zoom
    size, gap, pad = 36 * u, 6 * u, 5 * u
    sheet = Sheet(len(slots) * size + (len(slots) - 1) * gap + pad * 2, size + pad * 2)
    for i, (file, key, name, left) in enumerate(slots):
        x0, y0 = pad + i * (size + gap), pad
        x1, y1 = x0 + size, y0 + size

        def square(d, k, grow=0, x0=x0, y0=y0, x1=x1, y1=y1):
            d.rounded_rectangle([(x0 - grow) * k, (y0 - grow) * k, (x1 + grow) * k, (y1 + grow) * k],
                                radius=(2.5 * u + grow) * k, fill=255)
        # The frame: a dark edge, a grey bevel, the slot's floor.
        sheet.paint(lambda d, k: square(d, k, 2.2 * u), (0.03, 0.03, 0.04), 0.9)
        sheet.paint(lambda d, k: square(d, k, 1.2 * u), (0.36, 0.36, 0.40))
        sheet.paint(square, (0.07, 0.07, 0.09))
        if file is not None:
            inset = 1.5 * u
            w = int(round((size - 2 * inset) * SS))
            sheet.picture(x0 + inset, y0 + inset, game_tile(file, w, w))

            def gloss(d, k, x0=x0, y0=y0, x1=x1):
                d.rounded_rectangle([(x0 + inset) * k, (y0 + inset) * k, (x1 - inset) * k, (y0 + size * 0.42) * k],
                                    radius=2 * u * k, fill=255)
            sheet.paint(gloss, (1.0, 1.0, 1.0), 0.10)
        if left:
            # The sweep: what is still to run, darkened clockwise back to
            # twelve o'clock, and a bright edge where the hand is.
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            hand = -90 + 360 * (1 - left)

            def sector(d, k, x0=x0, y0=y0, x1=x1, y1=y1):
                r = size
                d.pieslice([(cx - r) * k, (cy - r) * k, (cx + r) * k, (cy + r) * k], hand, 270, fill=255)
                # Clipped to the slot: everything outside it taken back.
                d.rectangle([0, 0, sheet.w * k, y0 * k], fill=0)
                d.rectangle([0, y1 * k, sheet.w * k, sheet.h * k], fill=0)
                d.rectangle([0, 0, x0 * k, sheet.h * k], fill=0)
                d.rectangle([x1 * k, 0, sheet.w * k, sheet.h * k], fill=0)
            sheet.paint(sector, (0.0, 0.0, 0.0), 0.55)
            a = np.radians(hand)
            ex, ey = cx + np.cos(a) * size * 0.55, cy + np.sin(a) * size * 0.55

            def edge(d, k):
                d.line([(cx * k, cy * k), (ex * k, ey * k)], fill=255, width=int(1.4 * u * k))
                d.rectangle([0, 0, sheet.w * k, y0 * k], fill=0)
                d.rectangle([0, y1 * k, sheet.w * k, sheet.h * k], fill=0)
                d.rectangle([0, 0, x0 * k, sheet.h * k], fill=0)
                d.rectangle([x1 * k, 0, sheet.w * k, sheet.h * k], fill=0)
            sheet.paint(edge, (1.0, 0.92, 0.70), 0.85)
        # The key, top right, and the macro's name along the bottom, both in
        # the small white the game uses.
        # Outlined, as the game does it, or a digit runs into a pale icon.
        ks = 11 * u
        kw = measure_line(key, ks, True)

        def digit(d, k, stroke=0, x=x1 - 3 * u - kw, y=y0 + 2 * u, key=key):
            d.text((x * k, y * k), key, font=rp.get_font(ks * k, True), fill=255, stroke_width=int(stroke * k))
        sheet.paint(lambda d, k: digit(d, k, 2), (0.0, 0.0, 0.0))
        sheet.paint(digit, (1.0, 1.0, 1.0))
        if name:
            ns_ = 8.5 * u
            nw = measure_line(name, ns_)
            nx, ny = (x0 + x1) / 2 - nw / 2, y1 - ns_ - 3.5 * u
            sheet.text(nx + 0.7 * u, ny + 1.2 * u, name, ns_, (0.0, 0.0, 0.0))
            sheet.text(nx, ny, name, ns_, (1.0, 1.0, 1.0))
    return sheet


def gamepad_sheet(size):
    """A controller's face button, `size` output pixels across: a round dark
    button with a pale rim and its letter, drawn where the prompt's key chip
    holds the client's atlas for the button (which the renderer cannot
    draw). A stand-in for the game's own glyph."""
    sheet = Sheet(size + 4, size + 4)
    cx = cy = 2 + size / 2
    r = size / 2

    def disc(d, k, grow=0):
        d.ellipse([(cx - r - grow) * k, (cy - r - grow) * k, (cx + r + grow) * k, (cy + r + grow) * k], fill=255)
    sheet.paint(lambda d, k: disc(d, k, 0.5), (0.02, 0.02, 0.03), 0.8)
    sheet.paint(disc, (0.80, 0.84, 0.90))
    sheet.paint(lambda d, k: disc(d, k, -size * 0.09), (0.10, 0.11, 0.14))

    def letter(d, k):
        d.text((cx * k, (cy + size * 0.02) * k), "A", font=rp.get_font(size * 0.72 * k, True), fill=255, anchor="mm")
    sheet.paint(letter, (0.96, 0.96, 0.98))
    return sheet


def pointer_sheet(zoom):
    """A mouse pointer, an arrow with a dark edge. It is the pointer's tip at
    (1, 1) on the sheet, so a point is placed by the tip."""
    u = zoom * 1.3
    arrow = [(0, 0), (0, 16), (4, 12.5), (7.2, 19.5), (10, 18.3), (7, 11.6), (12, 11.2)]
    sheet = Sheet(16 * u + 4, 22 * u + 4)

    def outline(d, k):
        d.polygon([(1 * k + x * u * k, 1 * k + y * u * k) for x, y in arrow], fill=255,
                  outline=255, width=int(2.4 * u * k / SS))

    def body(d, k):
        d.polygon([(1 * k + x * u * k, 1 * k + y * u * k) for x, y in arrow], fill=255)
    sheet.paint(outline, (0.02, 0.02, 0.03))
    sheet.paint(body, (1.0, 1.0, 1.0))
    return sheet


def keycap_sheet(size, letter, down=False):
    """A keyboard key, `size` output pixels across, with `letter` on it, up or
    pressed: the player's own key, in the hero and the animated pictures. The keyboard's, not
    the addon's (Glass, the default, shows no key on the prompt)."""
    sheet = Sheet(size + 6, size + 8)
    r = size * 0.16

    def cap(d, k, dx=0, dy=0, grow=0):
        d.rounded_rectangle([(3 + dx - grow) * k, (3 + dy - grow) * k, (3 + size + dx + grow) * k,
                             (3 + size + dy + grow) * k], radius=r * k, fill=255)
    # Pressed, it stands where its shadow was.
    dip = 4 if down else 0
    if not down:
        sheet.paint(lambda d, k: cap(d, k, 0, 4), (0.02, 0.02, 0.03), 0.85)
    sheet.paint(lambda d, k: cap(d, k, 0, dip, 0.6), (1.0, 0.82, 0.25) if down else (0.78, 0.74, 0.66))
    sheet.paint(lambda d, k: cap(d, k, 0, dip, -size * 0.07), (0.16, 0.15, 0.18))

    def face(d, k):
        d.text(((3 + size / 2) * k, (3 + dip + size * 0.47) * k), letter,
               font=rp.get_font(size * 0.5 * k, True), fill=255, anchor="mm")
    sheet.paint(face, (0.97, 0.94, 0.86))
    return sheet


# ---------------------------------------------------------------- icons
#
# The renderers draw a spell's icon as its initials on a tile, which is right
# for a test render -- it says which spell a row has -- and wrong for a listing.
# In the game the prompt shows the spell's own icon, and Arcane Intellect's
# initials are "AI": the largest thing in the hero picture, next to the addon's
# name, read by anybody skimming a gallery in 2026 as artificial intelligence.
# So the pictures draw the game's own icons, as a player sees them: each one
# the pictures use is kept in tools/icons (from the game's icon art as Wowhead
# serves it, 56 pixels; the packager leaves tools/ out, so none ships in the
# addon). Six are not kept there yet, and a painting stands in for each
# (tools/icons/painted, through tools/gemini.py) until the game's own is put
# beside the others under the same name.

# Each icon the pictures draw, by the file id a state hands back or the name
# the options window asks for, and its file in tools/icons.
ICON_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "icons")
ICON_FILES = {
    135932: "spell_holy_magicalsentry",       # Arcane Intellect
    135987: "spell_holy_wordfortitude",       # Power Word: Fortitude
    135898: "spell_holy_divinespirit",        # Divine Spirit
    136121: "spell_shadow_antishadow",        # Shadow Protection
    136078: "spell_nature_regeneration",      # Mark of the Wild
    135995: "spell_magic_magearmor",          # Blessing of Kings
    132333: "ability_warrior_battleshout",    # Battle Shout
    135906: "spell_holy_fistofjustice",       # Blessing of Might
    134400: "inv_misc_questionmark",          # the client's unknown-spell icon
    135970: "spell_holy_sealofwisdom",        # Blessing of Wisdom
    135969: "spell_holy_sealofvengeance",     # Blessing of Salvation
    135944: "spell_holy_prayerofmendingtga",  # Blessing of Light
    135843: "spell_frost_frostarmor02",       # Frost Armor
    132273: "ability_poisons",                # a rogue's poison
    # The names of these three from ManifestInterfaceData, Forever 1.60.1.71542.
    135955: "spell_holy_resurrection",        # Resurrection
    136067: "spell_nature_nullifypoison",     # Cure Poison
    132794: "inv_drink_07",                   # Conjure Water
    # The fight cards', by the numbers tools/render_cards.lua has them under.
    135856: "icon_135856",                    # Counterspell
    135736: "icon_135736",                    # Blink
    136075: "icon_136075",                    # Evocation
    135841: "icon_135841",                    # Ice Block
}
# The prompt cuts an icon's baked border off (SetTexCoord 0.08 to 0.92).
ICON_CROP = 0.08


def icon_file(file):
    name = ICON_FILES.get(file) if not isinstance(file, str) else file.lower()
    for folder in (ICON_DIR, os.path.join(ICON_DIR, "painted")) if name else ():
        path = os.path.join(folder, name + ".jpg")
        if os.path.exists(path):
            return path
    return None


def game_tile(file, w, h):
    """The game's own icon, or the painting that stands in for it, cut as the
    prompt cuts it. One with neither would be a blank square on a store page,
    which reads as a missing texture."""
    path = icon_file(file)
    if not path:
        # The window asks for those of every section, the ones below the fold
        # too: build_options holds it to the ones in sight.
        if not isinstance(file, str):
            problem("no icon for %s in tools/icons" % file)
        return np.full((max(1, h), max(1, w), 3), 0.2, np.float32)
    img = Image.open(path).convert("RGB")
    iw, ih = img.size
    img = img.crop((ICON_CROP * iw, ICON_CROP * ih, (1 - ICON_CROP) * iw, (1 - ICON_CROP) * ih))
    img = img.resize((max(1, w), max(1, h)), Image.LANCZOS)
    return np.asarray(img).astype(np.float32) / 255


rp.icon_tile = game_tile

# The search box's magnifier, one of the client's small pieces of interface art,
# is drawn plainly, as render_options draws its ticks and arrows.
_standin = ro.standin


def _page_art(file, w, h):
    if "searchbox" not in file.lower():
        return _standin(file, w, h)
    k = 4
    img = Image.new("RGBA", (w * k, h * k), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    line = max(2, int(w * k * 0.12))
    d.ellipse([w * k * 0.10, h * k * 0.10, w * k * 0.66, h * k * 0.66], outline=(200, 190, 160, 255), width=line)
    d.line([(w * k * 0.60, h * k * 0.60), (w * k * 0.88, h * k * 0.88)], fill=(200, 190, 160, 255), width=line)
    return np.asarray(img.resize((max(1, w), max(1, h)), Image.LANCZOS)).astype(np.float32) / 255


ro.standin = _page_art


# ---------------------------------------------------------------- the ground

# The scenes behind the pictures, painted (tools/backdrops, through
# tools/gemini.py): a priest buffing somebody on a village road, an inn at
# night, a camp at dusk. Each has its light on the right and its left half
# dark, where the words go. The looks, the languages, the palette and the
# animated ones stand on one plain dark tone instead, so what is compared
# there is the only colour on them.
SCENE_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "backdrops")
PLAIN = (0.052, 0.054, 0.076)
# The captions' colours: the words, the quieter line under them, the numbers.
WORDS, QUIET, GOLD = (240, 236, 228), (206, 200, 210), (255, 209, 64)


def ground(w, h, scene, mean, words, flat):
    """The board's ground, `w` by `h`: a scene cut to cover it and darkened to
    `mean`, or the plain tone. `words`: the captions stand on the left, so the
    left is darkened over the whole height, from black at 0.72 at the edge to
    nothing at three fifths of the width. One slope and no box: a box behind
    each caption showed its edges."""
    y = np.linspace(-0.5, 0.5, h, dtype=np.float32)[:, None]
    x = np.linspace(-0.5, 0.5, w, dtype=np.float32)[None, :]
    if scene:
        im = Image.open(os.path.join(SCENE_DIR, scene + ".jpg")).convert("RGB")
        k = max(w / im.width, h / im.height)
        im = im.resize((int(np.ceil(im.width * k)), int(np.ceil(im.height * k))), Image.LANCZOS)
        # From the right, where the light is: a tall board keeps it.
        left, top = im.width - w, (im.height - h) // 2
        rgb = np.asarray(im.crop((left, top, left + w, top + h)), np.float32) / 255
        rgb = rgb * min(1, mean / float(rgb.mean()))
    else:
        rgb = np.zeros((h, w, 3), np.float32) + np.array(PLAIN, np.float32)
        if flat:
            return rgb
        rgb = rgb * (1.5 - 1.6 * np.clip(x ** 2 + y ** 2, 0, 0.5))[..., None]
    rgb = rgb * (1 - np.clip(x ** 2 * 1.1 + y ** 2 * 1.3, 0, 1) * 0.7)[..., None]
    if words:
        rgb = rgb * (1 - 0.72 * np.clip(1 - (x + 0.5) / 0.6, 0, 1))[..., None]
    return rgb


class Board:
    """One listing picture: the ground, the UI laid over it, then captions."""

    # The ground is the same for the same size and scene: an animated picture
    # has twenty boards of one.
    _grounds = {}

    def __init__(self, height, scene=None, mean=0.18, words=True, width=None, flat=False):
        self.w, self.h = int(width or WIDTH), int(height)
        key = (self.w, self.h, scene, mean, words, flat)
        if key not in Board._grounds:
            Board._grounds.clear()
            Board._grounds[key] = ground(self.w * SS, self.h * SS, scene, mean, words and bool(scene), flat)
        self.rgb = Board._grounds[key].copy()
        self.texts = []

    def place(self, layer, x, y):
        """`layer` with its top-left at x, y in output pixels."""
        X, Y = int(round(x * SS)), int(round(y * SS))
        h, w = layer.add.shape[:2]
        x0, y0 = max(0, X), max(0, Y)
        x1, y1 = min(self.rgb.shape[1], X + w), min(self.rgb.shape[0], Y + h)
        if x0 >= x1 or y0 >= y1:
            return
        dst = self.rgb[y0:y1, x0:x1]
        add = layer.add[y0 - Y:y1 - Y, x0 - X:x1 - X]
        through = layer.through[y0 - Y:y1 - Y, x0 - X:x1 - X]
        dst[:] = add + through * dst

    def centre(self, layer, cx, cy):
        w, h = layer.size
        self.place(layer, cx - w / 2, cy - h / 2)

    def text(self, xy, text, size, bold=False, fill=WORDS, anchor="la"):
        self.texts.append((xy, text, size, bold, fill, anchor))

    def image(self):
        im = Image.fromarray((np.clip(self.rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
        im = im.resize((self.w, self.h), Image.LANCZOS)
        d = ImageDraw.Draw(im)
        for (x, y), text, size, bold, fill, anchor in self.texts:
            f = caption_face(text, size, bold)
            # A soft shadow under every caption, so none depends on the scene
            # behind it being dark.
            d.text((x + 1, y + 2), text, font=f, fill=(0, 0, 0), anchor=anchor)
            d.text((x, y), text, font=f, fill=fill, anchor=anchor)
        return im


def is_cjk(text):
    return any(0x2E80 <= ord(c) <= 0x9FFF or 0xAC00 <= ord(c) <= 0xD7AF for c in text)


def cjk_faces(text, bold):
    korean = any(0xAC00 <= ord(c) <= 0xD7AF for c in text)
    return ([CJK_OWN["koKR"][1 if bold else 0]] if korean else []) + (CJK_BOLD if bold else CJK_REGULAR)


def caption_face(text, size, bold=False):
    if is_cjk(text):
        for path in cjk_faces(text, bold):
            if os.path.exists(path):
                return ImageFont.truetype(path, size)
    return fonts.face("bold" if bold else "regular", size)


def caption_path(text, bold=False):
    """The file caption_face would open for `text`, for the glyph check."""
    if is_cjk(text):
        for path in cjk_faces(text, bold):
            if os.path.exists(path):
                return path
        return None
    for path in fonts.CANDIDATES["bold" if bold else "regular"]:
        if os.path.exists(path):
            return path
    return None


def check_captions(board, name):
    for _, text, _, bold, _, _ in board.texts:
        gone = missing_glyphs(caption_path(text, bold), text)
        if gone:
            problem("%s: the caption %r cannot be drawn: %s" % (name, text, "".join(gone)))


class Film:
    """An animated picture: boards of one size, and how long each is shown,
    in milliseconds. Written as a GIF that loops."""

    def __init__(self, boards, durations):
        self.boards, self.durations = boards, durations
        self.texts = [t for b in boards[:1] for t in b.texts]

    def save(self, path):
        frames = [b.image() for b in self.boards]
        # One palette for every frame, taken from the first and the brightest
        # moments together: a palette a frame would flicker between the
        # frames' own.
        strip = Image.new("RGB", (frames[0].width, frames[0].height * len(frames)))
        for i, f in enumerate(frames):
            strip.paste(f, (0, i * f.height))
        palette = strip.quantize(255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        frames = [f.quantize(palette=palette, dither=Image.Dither.FLOYDSTEINBERG) for f in frames]
        frames[0].save(path, save_all=True, append_images=frames[1:], duration=self.durations, loop=0,
                       optimize=False, disposal=1)
        return frames[0]


def heading(board, title, sub):
    board.text((56, 36), title, 38, bold=True)
    board.text((58, 86), sub, 21, fill=QUIET)


# ---------------------------------------------------------------- pictures

# Each reason's state, the person it puts on top, and the caption beside it --
# in the order the addon ranks them, which is the order the captions give.
REASONS = [
    ("shot-target", "Bram Cinderfell", "target", "Your target", "Whoever you have selected."),
    ("shot-favour", "Mort Defrette", "owed", "Buffed you", "They buffed you first."),
    ("shot-asked", "Maribel Quickwater", "asked", "Asked for it", "They asked in chat. Off until you switch it on."),
    ("shot-group", "Oskar Fenwick", "group", "In your group", "In your party or raid."),
    ("shot-nearby", "Sable Harrow", "nearby", "Passing by", "A stranger missing your buff."),
]
# More than buffs: the state, who it puts on top and why, what the entry has
# to be (ShotKind), the words the prompt has to carry, and the caption.
MORE = [
    ("shot-res", "Oskar Fenwick", "group", "res", ["Oskar Fenwick", "dead"], "A resurrection",
     "Out of a fight, a dead member of your group comes first of all."),
    ("shot-cure", "Bram Cinderfell", "group", "cure", ["Bram Cinderfell", "Poisoned"], "A cure",
     "A poison, disease, curse or harmful spell your class can remove."),
    ("shot-water", "Maribel Quickwater", "asked", "courtesy", ["Maribel Quickwater", "asked for water"],
     "Water, food, a portal",
     "A mage's or a warlock's courtesies, for whoever asks in chat."),
    ("shot-ask", "Sable Harrow", "ask", "ask", ["Sable Harrow", "ask for Power Word: Fortitude"],
     "Asking for a buff",
     "One polite whisper to somebody who could give you theirs."),
]

# An animated picture's frames: the favour waiting, held, then the landing at
# these moments, the last held.
FILM_TIMES = tuple(round(0.04 * i, 2) for i in range(21))
FILM_WAIT, FILM_PRESS, FILM_HOLD = 1200, 120, 1800

# The landing: the favour returned, the cast confirmed, at the frame where it
# reads best (the rings off the icon spread into two, the wave of light
# started across the panel, the words fully drawn). Earlier the rings are
# tight and the words still fading in; later the rings have thinned out and the
# wave is off the panel. It is the state's own time, so this is where
# the state is built.
LANDED_AT = 0.20
LANDED_WORDS = ["buffed Mort Defrette", "favour returned"]

# The hero, the first picture anybody browsing sees, is the moment the addon
# is for, told in three steps down the page: somebody buffed you and is on the
# prompt (the arrival, drawn once it has settled), one click or one key, and
# your buff landing on them. A picture of the landing alone showed what
# happens after the press and never the press. Each step is the title and the
# line beside it; the first and last are held to the words the prompt has to
# be saying, and the words it must not.
HERO_BEFORE = ("shot-moment-arrival", 0.60)
HERO_KEY = "F"
HERO_STEPS = [
    ("Somebody buffed you", "Manners saw who, and puts them on the prompt.",
     ["Mort Defrette", "buffed you"], ["buffed Mort", "could not buff"]),
    ("Click it, or press your key", "One press casts it and hands your target back.",
     None, None),
    ("They have yours back", "You are even.",
     LANDED_WORDS, ["buffed you", "could not buff"]),
]

# The looks, each under the name its card gives it, and the class whose
# colour a class look's name is written in.
LOOK_NAMES = {
    "glass": "Glass", "framed": "Framed", "playerframe": "Player frame", "toast": "Toast", "arcane": "Arcane", "minimal": "Minimal",
    "ghost": "Ghost", "hairline": "Hairline", "pill": "Pill", "slate": "Slate", "outline": "Outline",
    "luxe": "Luxe", "ribbon": "Ribbon", "letter": "Letter", "warchief": "Warchief", "gearworks": "Gearworks",
    "frost": "Frost Mage", "firemage": "Fire Mage", "archmage": "Arcane Mage", "fel": "Warlock", "wild": "Druid",
    "lightbringer": "Paladin", "stormcaller": "Shaman", "ebon": "Death Knight", "leather": "Hunter",
    "forge": "Warrior", "priest": "Priest", "rogue": "Rogue", "monk": "Monk", "demonhunter": "Demon Hunter",
    "evoker": "Evoker",
}
LOOK_CLASS = {
    "frost": "MAGE", "firemage": "MAGE", "archmage": "MAGE", "fel": "WARLOCK", "wild": "DRUID",
    "lightbringer": "PALADIN", "stormcaller": "SHAMAN", "ebon": "DEATHKNIGHT", "leather": "HUNTER",
    "forge": "WARRIOR", "priest": "PRIEST", "rogue": "ROGUE", "monk": "MONK", "demonhunter": "DEMONHUNTER",
    "evoker": "EVOKER",
}
# Three pictures of them: eight that are nothing alike, one for every class,
# the quiet ones. One strip of all of them was a grey line in a gallery. Every
# look is on one of them (main), and beside another of its own height.
LOOKS_BEST = ["glass", "letter", "ribbon", "warchief", "gearworks", "frost", "wild", "lightbringer"]
LOOKS_CLASS = ["frost", "firemage", "archmage", "fel", "priest", "wild", "rogue", "monk", "demonhunter",
               "leather", "stormcaller", "evoker", "forge", "lightbringer", "ebon"]
LOOKS_SIMPLE = ["playerframe", "arcane", "toast", "framed", "minimal", "ghost", "hairline", "pill", "slate", "outline", "luxe"]
# The game's class colours: ChrClasses, retail 12.1.7.71586 (wago.tools).
CLASS_COLOURS = {
    "WARRIOR": "c69b6d", "PALADIN": "f48cba", "HUNTER": "aad372", "ROGUE": "fff468", "PRIEST": "ffffff",
    "SHAMAN": "0070dd", "MAGE": "3fc7eb", "WARLOCK": "8788ee", "DRUID": "ff7c0a",
    "DEATHKNIGHT": "c41e3a", "MONK": "00ff98", "DEMONHUNTER": "a330c9", "EVOKER": "33937f",
}


# The list picture: who the addon puts on the panel and in the list, in order,
# the reason each is there and the buff each would get. A paladin whose buff
# order has Wisdom first gives a caster Wisdom and a fighter Kings, so the
# icons beside the names are not all one. The cursor is on the second name.
CLICK_LIST = [
    ("Bram Cinderfell", "target", "kings"),
    ("Mort Defrette", "owed", "wisdom"),
    ("Maribel Quickwater", "asked", "kings"),
    ("Oskar Fenwick", "group", "wisdom"),
    ("Sable Harrow", "nearby", "kings"),
]
CLICK_ROW = 2

# The pictures of your own buffs: the state, the word under it, the line
# under that, and a word the prompt's second line has to carry.
SELF_SHOTS = [
    ("shot-self-armor", "Armor", "A mage's armor, once you have learned it.", "Frost Armor"),
    ("shot-self-poison", "Poison", "From your bags, for one weapon at a time.", "Instant Poison"),
    ("shot-self-intellect", "Arcane Intellect", "The buff you give everybody, on you.",
     "Arcane Intellect"),
]

# The setup's picture: what it asks, and the words under the window.
SETUP_WORDS = [
    ("Pick who you buff.", "Everyone near you, or only some."),
    ("A key and a look.", "Six looks to start with, of thirty-one."),
    ("Say thanks, or stay silent.", "Then try the button once, for practice."),
]

# The options window's: three things to know of it, and the words it has to show.
OPTION_WORDS = [
    ("Pictures say what it does.", "Click a card to switch it on or off."),
    ("Find any setting.", "Type a word, or press Ctrl F."),
    ("Short until you want more.", "Simple view keeps the essentials."),
]
OPTION_SHOWN = ["Buffing: People", "People who buff me", "My party and raid", "Passers-by", "Simple view"]

# The fight picture: the cards lit and the word under each, in order; and the frames
# beside the plain gold edge, by key and by the name the addon gives each.
FIGHT_CARDS = ["Casting", "No control", "Low health", "Low mana"]
FIGHT_FRAMES = ["gilded", "dragon", "frostbite", "thornwood", "runestone", "clockwork", "felfire", "lightning"]

# The keys picture: the prompt on a key, the Manners macro on a bar, and on a
# controller button. The bar's slots: the icon file (a real one from
# tools/icons, or None for an empty slot), the key printed on the slot, the
# macro's name, and how much of a cooldown is left. The Manners slot's icon
# is filled in from the prompt's own at build time: the spell a press would
# cast, which is what the slot shows in the game.
BAR_SLOTS = [
    ("spell_frost_frostarmor02", "1", None, 0),
    ("spell_holy_mindvision", "2", None, 0),
    ("MANNERS", "3", "Manners", 0.42),
    ("spell_shadow_antishadow", "4", None, 0),
    (None, "5", None, 0),
    ("ability_vanish", "6", None, 0),
]
# The slot's words, the key's and the controller button's.
KEY_COLUMNS = [
    ("On any action bar slot", "Drop the Manners macro on it: it shows the spell a press would cast."),
    ("On a key of your own", "Options > Keybindings > Manners, or on Home."),
    ("On a controller button", "The prompt shows the button's own picture."),
]


def shot_extras(lua):
    """What a state left in the Lua globals besides its tree: the queue, the
    cursor and the tooltip."""
    return {"queue": rp.to_py(lua.globals().ShotQueue) or [],
            "hover": rp.to_py(lua.globals().ShotHover) or None,
            "tip": rp.to_py(lua.globals().ShotTip) or None}


def build_click(addon_dir, snaps):
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    key = "shot-click"
    snap, top = snap_of(R, lua, key)
    if not snap:
        return
    expect_top(key, top, CLICK_LIST[0][0], CLICK_LIST[0][1])
    got = shot_extras(lua)
    queue = [(q["name"], q["reason"], q["buff"]) for q in got["queue"]]
    if queue != CLICK_LIST:
        problem("%s: the addon offers %s, not %s" % (key, queue, CLICK_LIST))
    texts = shown_texts(snap, PromptTree)
    expect_names(key, texts, [name for name, _, _ in CLICK_LIST])
    check_glyphs(key, texts)
    hover, tip = got["hover"], got["tip"]
    if not hover or hover.get("row") != CLICK_ROW:
        problem("%s: the cursor is not on row %d" % (key, CLICK_ROW))
        return
    if not tip or tip.get("owner") != hover.get("id"):
        problem("%s: there is no tooltip over the name under the cursor" % key)
        return
    # The tooltip is the addon's, about the name the cursor is on, and says
    # what each click does: the caption claims no more than that.
    said = "\n".join(rp.plain_text(line.get("text") or line.get("left") or "")
                     for line in tip.get("lines", []))
    if CLICK_LIST[CLICK_ROW][0] not in said:
        problem("%s: the tooltip is not about %s" % (key, CLICK_LIST[CLICK_ROW][0]))
    if tip.get("anchor") != "ANCHOR_NONE":
        problem("%s: the tooltip is anchored %s; the picture sets it over the prompt, as "
                "Prompt/Button.lua PlaceTooltip does beside the prompt" % (key, tip.get("anchor")))
    for words in ("Click to cast", "Right-click to skip", "Shift-right-click to put them on your never-offer"):
        if words not in said:
            problem("%s: the tooltip no longer says %r, which the picture's captions rest on"
                    % (key, words))
    # The name lit: the row's wash is shown, which only its OnEnter does.
    tree = PromptTree(snap)
    wash = [r for r in tree.regions.values()
            if r["kind"] == "Texture" and r.get("parent") == hover.get("id")]
    if not wash or not all(c.get("shown", True) for c in tree.chain(wash[0])):
        problem("%s: the name under the cursor is not lit" % key)
    snap["shot"] = got
    snaps[key] = snap


def build_yourself(addon_dir, snaps):
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for key, _, _, word in SELF_SHOTS:
        snap, top = snap_of(R, lua, key)
        if not snap:
            continue
        if not top or top.get("reason") != "self":
            problem("%s: the prompt is not on the player (%s)" % (key, top))
        texts = shown_texts(snap, PromptTree)
        expect_names(key, texts, ["You", word])
        check_glyphs(key, texts)
        snaps[key] = snap


def atlas_lines(snap):
    """The shown lines of a snapshot that hold an inline atlas: a controller
    button's glyph on a key chip."""
    tree = PromptTree(snap)
    out = []
    for r in tree.regions.values():
        if r["kind"] == "FontString" and r.get("text") and ATLAS.search(str(r["text"])):
            if all(c.get("shown", True) for c in tree.chain(r)):
                out.append(r)
    return out


def build_keys(addon_dir, snaps):
    """The prompt in Arcane with a key bound, and with a controller button
    bound: the chip reads the key, or holds the client's glyph for the
    button, which the picture paints there."""
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for key, chip in (("shot-key", "F"), ("shot-pad", None)):
        lua.globals().ShotStyle = None
        snap, top = snap_of(R, lua, key)
        if not snap:
            continue
        expect_top(key, top, "Mort Defrette", "owed")
        if lua.globals().ShotStyle != "arcane":
            problem("%s: the prompt is drawn in %s, not arcane" % (key, lua.globals().ShotStyle))
        texts = shown_texts(snap, PromptTree)
        expect_names(key, texts, ["Mort Defrette"])
        check_glyphs(key, [ATLAS.sub("", t) for t in texts])
        glyphs = atlas_lines(snap)
        if chip is not None:
            if chip not in texts:
                problem("%s: no line on the prompt reads the bound key %r" % (key, chip))
            if glyphs:
                problem("%s: the prompt holds a controller glyph with a keyboard key bound" % key)
        else:
            if len(glyphs) != 1:
                problem("%s: the prompt shows %d controller glyph(s), not one" % (key, len(glyphs)))
                continue
            m = ATLAS.search(str(glyphs[0]["text"]))
            if ATLAS.sub("", str(glyphs[0]["text"])).strip():
                problem("%s: the key chip reads %r round the glyph; a lone button is the glyph alone"
                        % (key, ATLAS.sub("", str(glyphs[0]["text"]))))
            snap["shot"] = {"glyph": glyphs[0]["id"], "atlas": m.group(1), "height": int(m.group(2))}
        # The spell the prompt would cast, whose icon the bar's Manners slot
        # shows: a real icon, kept in tools/icons.
        tree = PromptTree(snap)
        icon = tree.regions.get(snap.get("icon"))
        file = icon and icon.get("file")
        if not icon_file(file):
            problem("%s: the prompt's icon %s is not one tools/icons keeps, so the bar's slot could not show it"
                    % (key, file))
        snap.setdefault("shot", {})["icon"] = file
        snaps[key] = snap


def window_texts(scene):
    return [ro.plain(r["text"]).strip() for r in scene.regions.values()
            if r["kind"] == "FontString" and r.get("text") and scene.visible(r) and scene.alpha(r) > 0.01]


def build_options(addon_dir, snaps):
    """The options window at its least size, on who gets your buff, as a mage with a key."""
    key = "options"
    ro.use_faces(None)
    _, R = options_states(addon_dir, "MAGE")
    try:
        snap = rp.to_py(R["page"]("people", "icons\nkeybound\nnonews"))
    except Exception as e:  # noqa: BLE001 - a Lua error is a window that cannot be built
        problem("%s: the options window could not be drawn: %s" % (key, e))
        return
    if snap.get("failed") or snap.get("errors") or snap.get("page") != "people":
        problem("%s: %s" % (key, snap.get("failed") or snap.get("firstError")
                            or "the window shows %s" % snap.get("page")))
        return
    scene = ro.Scene(snap)
    texts = window_texts(scene)
    expect_names(key, texts, OPTION_SHOWN)
    if any("What is new" in t for t in texts):
        problem("%s: the foot names a version, which the picture outlives" % key)
    check_glyphs(key, texts)
    if IN_PUBLISHED_FACE:
        for found in ro.check(scene):
            problem("%s: %s" % (key, found["message"]))
    snaps[key] = {"scene": scene}


def build_fight(addon_dir, snaps):
    """Four of a mage's fight cards lit, and one in each of some frames, by the addon's own code."""
    use_faces("enUS")
    # The game's letters are wider than the captions' (render_cards.py, AS_WIDE).
    rp.FONT_CANDIDATES[:0] = rc.AS_WIDE
    rp._font_cache.clear()
    _, R = prompt_states(addon_dir)
    driver = fwd(os.path.join(ROOT, "tools", "render_cards.lua"))
    names = frame_names(addon_dir)
    for key, frame, more, words in [("shot-cards", "plain", "cards=4", FIGHT_CARDS)] + [
            ("shot-frame-" + f, f, "cards=1;words=false", []) for f in FIGHT_FRAMES]:
        try:
            snap = rp.to_py(R["drive"](driver, frame, "lit=all;icons=own;" + more, 0.4))
        except Exception as e:  # noqa: BLE001 - a Lua error is a card that cannot be built
            problem("%s: the cards could not be lit: %s" % (key, e))
            continue
        if snap.get("errors"):
            problem("%s: %d guarded error(s), first %s" % (key, snap["errors"], snap.get("firstError")))
        if frame != "plain" and frame not in names:
            problem("%s: the addon has no name for that frame" % key)
        snap["lift"] = 0
        texts = shown_texts(snap, PromptTree)
        expect_names(key, [t.replace("\n", " ") for t in texts], words)
        check_glyphs(key, [t.replace("\n", " ") for t in texts])
        snaps[key] = snap
    snaps["frame-names"] = names


def frame_names(addon_dir):
    """The frames' names, read off the tree drawn (Looks/Looks.lua)."""
    with open(os.path.join(addon_dir, "Looks", "Looks.lua"), encoding="utf-8") as f:
        return dict(re.findall(r'\b(\w+) = L\["([^"]+)"\]', f.read()))


def build_setup(addon_dir, snaps):
    """The guided first setup on its first question, as a mage who has just
    installed Manners meets it."""
    key = "setup"
    ro.use_faces(None)
    _, R = options_states(addon_dir, "MAGE")
    snap = None
    try:
        for kind, arg in (("login", ""), ("click", "Set it up")):
            snap = rp.to_py(R["step"](kind, arg))
            if snap.get("failed") or snap.get("said"):
                problem("%s: %s %s: %s" % (key, kind, arg, snap.get("failed") or snap.get("said")))
                return
    except Exception as e:  # noqa: BLE001 - a Lua error is a window that cannot be built
        problem("%s: the first setup could not be drawn: %s" % (key, e))
        return
    scene = ro.Scene(snap)
    texts = window_texts(scene)
    expect_names(key, texts, ["Who do you want to buff?", "People who buff me", "My group too", "Everyone near me"])
    check_glyphs(key, texts)
    snaps[key] = {"scene": scene}


def reason_colours(addon_dir):
    """The reasons' colours in both sets, read off the tree drawn
    (Prompt/Prompt.lua), so no picture keeps a copy of them."""
    with open(os.path.join(addon_dir, "Prompt", "Prompt.lua"), encoding="utf-8") as f:
        source = f.read()
    out = {}
    for table in ("REASON_COLOR", "REASON_COLOR_CVD"):
        body = re.search(r"^local %s = \{(.*?)^\}" % table, source, re.M | re.S)
        out[table] = {m.group(1): tuple(float(v) for v in m.group(2, 3, 4)) for m in re.finditer(
            r"^\t(\w+) = \{ ([\d.]+), ([\d.]+), ([\d.]+) \}", body.group(1) if body else "", re.M)}
        for _, _, reason, _, _ in REASONS:
            if reason not in out[table]:
                problem("Prompt/Prompt.lua's %s has no colour for %s" % (table, reason))
                out[table][reason] = (0.5, 0.5, 0.5)
    return out


def build_colours(addon_dir, snaps):
    snaps["colours"] = dict(reason_colours(addon_dir), **{"class": {
        name: tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for name, c in CLASS_COLOURS.items()}})


def build_reasons(addon_dir, snaps):
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for key, name, reason, _, _ in REASONS:
        snap, top = snap_of(R, lua, key)
        if snap:
            expect_top(key, top, name, reason)
            texts = shown_texts(snap, PromptTree)
            expect_names(key, texts, [name])
            check_glyphs(key, texts)
            snaps[key] = snap


def build_moments(addon_dir, snaps):
    """The hero: one favour before the press and after it."""
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    # The hero's two prompts: before the press and after it, each held to
    # its step's words, so a picture whose first prompt already says the buff
    # landed (the hero this one replaced) is refused rather than drawn.
    hero = [("shot-hero-before",) + HERO_BEFORE, ("shot-landed", "shot-landed", None)]
    for (name, key, at), (_, _, words, never) in zip(hero, HERO_STEPS[::2]):
        snap, top = snap_of(R, lua, key, *([at] if at is not None else []))
        if not snap:
            continue
        expect_top(name, top, "Mort Defrette", "owed")
        texts = shown_texts(snap, PromptTree)
        expect_names(name, texts, words)
        joined = "\n".join(texts)
        for gone in never:
            if gone in joined:
                problem("%s: the prompt says %r, which is not its step of the hero" % (name, gone))
        check_glyphs(name, texts)
        snaps[name] = snap


def build_more(addon_dir, snaps):
    """The newer kinds of entry, each held to being that kind: a resurrection
    and a cure are both "group" to the queue, so the reason alone would pass
    a plain buff under either caption."""
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for key, name, reason, kind, words, _, _ in MORE:
        lua.globals().ShotKind = None
        snap, top = snap_of(R, lua, key)
        if not snap:
            continue
        expect_top(key, top, name, reason)
        got = rp.to_py(lua.globals().ShotKind)
        if not isinstance(got, dict) or not got.get(kind):
            problem("%s: the entry on top is not a %s: %s" % (key, kind, got))
        texts = shown_texts(snap, PromptTree)
        expect_names(key, texts, words)
        check_glyphs(key, texts)
        snaps[key] = snap


def build_films(addon_dir, snaps):
    """A buff landing in a look, frame by frame: the favour waiting, then the
    landing at each of FILM_TIMES."""
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for style, _, _ in FILMS:
        frames = [("shot-wait-" + style, None, ["Mort Defrette", "buffed you"])]
        frames += [("shot-land-" + style, t, None) for t in FILM_TIMES]
        for key, t, words in frames:
            name = key if t is None else "%s@%.2f" % (key, t)
            lua.globals().ShotStyle = None
            snap, top = snap_of(R, lua, key) if t is None else snap_of(R, lua, key, t)
            if not snap:
                continue
            expect_top(name, top, "Mort Defrette", "owed")
            got = lua.globals().ShotStyle
            if got != style:
                problem("%s: the prompt is drawn in %s, not %s" % (name, got, style))
            texts = shown_texts(snap, PromptTree)
            if words:
                expect_names(name, texts, words)
            elif "buffed you" in "\n".join(texts).lower():
                problem("%s: the prompt still says buffed you: the buff has not landed" % name)
            check_glyphs(name, texts)
            snaps[name] = snap
        # The words of the landing, once they are fully drawn.
        last = snaps.get("shot-land-%s@%.2f" % (style, FILM_TIMES[-1]))
        if last:
            expect_names("shot-land-" + style, shown_texts(last, PromptTree), ["Mort Defrette"])


def build_palette(addon_dir, snaps):
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for key in ("shot-palette-standard", "shot-palette-colourblind"):
        snap, top = snap_of(R, lua, key)
        if snap:
            expect_top(key, top, "Bram Cinderfell", "target")
            texts = shown_texts(snap, PromptTree)
            expect_names(key, texts, ["Bram Cinderfell", "Mort Defrette", "Maribel Quickwater",
                                      "Oskar Fenwick", "Sable Harrow"])
            check_glyphs(key, texts)
            snaps[key] = snap


def build_looks(addon_dir, snaps):
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    for style in LOOK_NAMES:
        key = "shot-look-" + style
        lua.globals().ShotStyle = None
        snap, top = snap_of(R, lua, key)
        if snap:
            expect_top(key, top, "Mort Defrette", "owed")
            got = lua.globals().ShotStyle
            if got != style:
                problem("%s: the prompt is drawn in %s, not %s" % (key, got, style))
            texts = shown_texts(snap, PromptTree)
            expect_names(key, texts, ["Mort Defrette"])
            check_glyphs(key, texts)
            snaps[key] = snap


def build_languages(addon_dir, snaps):
    # The prompt in English, drawn nowhere: what each translated one is held
    # against, line by line.
    use_faces("enUS")
    lua, R = prompt_states(addon_dir)
    snap, top = snap_of(R, lua, "shot-owed")
    english = set(shown_texts(snap, PromptTree)) if snap else set()
    names = ["Mort Defrette"]

    for loc, _, spell in LANGUAGES:
        use_faces(loc)
        lua, R = prompt_states(addon_dir, loc, spell)
        key = "shot-owed-" + loc
        snap, top = snap_of(R, lua, "shot-owed")
        if not snap:
            continue
        expect_top(key, top, "Mort Defrette", "owed")
        texts = shown_texts(snap, PromptTree)
        expect_names(key, texts, names)
        check_glyphs(key, texts)
        # A line still in English is a translation that did not load, or a
        # string the translation does not have yet: either way not a picture
        # of the addon in that language. Names and numbers are the same in
        # every language and are left out.
        untranslated = [t for t in texts if t in english and any(ch.isalpha() for ch in t)
                        and t not in names]
        if not english:
            problem("%s: there is no English prompt to hold it against" % key)
        if untranslated:
            problem("%s: still in English: %s" % (key, "; ".join(untranslated)))
        snaps[key] = snap
    use_faces("enUS")


def build_ledger(addon_dir, snaps):
    use_faces("enUS")
    lua, R = ledger_states(addon_dir)
    lua.globals().ShotDoubts = lua.table()
    snap, _ = snap_of(R, lua, "shot-ledger", "enUS")
    if snap:
        texts = shown_texts(snap, LedgerTree)
        expect_names("shot-ledger", texts, ["Mort Defrette", "Rowan Ashvale", "Oskar Fenwick"])
        check_glyphs("shot-ledger", texts)
        snaps["shot-ledger"] = snap
    for doubt in (rp.to_py(lua.globals().ShotDoubts) or []):
        problem("shot-ledger: " + doubt)


# What each picture is built from, by name: a run for some of the pictures
# (--only) builds only theirs.
BUILDERS = {
    "reasons": build_reasons, "moments": build_moments, "more": build_more, "films": build_films,
    "palette": build_palette, "looks": build_looks, "languages": build_languages,
    "click": build_click, "yourself": build_yourself, "keys": build_keys,
    "options": build_options, "setup": build_setup, "fight": build_fight, "ledger": build_ledger, "colours": build_colours,
}


def build(addon_dir, wanted=None):
    """Every snapshot the pictures need, checked. Nothing is drawn until all of
    them are in, so a strict run refuses before it writes anything."""
    snaps = {}
    for name, builder in BUILDERS.items():
        if wanted is None or name in wanted:
            builder(addon_dir, snaps)
            use_faces("enUS")
    return snaps


def row_board(rows, scene, title, sub, height=720):
    """One prompt to a row on the right, what it is on the left: `rows` is the
    layer, the title, the line, the title's colour and the number before it."""
    layers = [r[0] for r in rows]
    top = 128
    row = (height - top - 12) / len(rows)
    # A favour's sparkles may reach into the next row; a panel may not.
    if max(l.size[1] for l in layers) > row + 12:
        problem("%s: its prompts are taller than their rows" % title)
    board = Board(height, scene)
    heading(board, title, sub)
    x = WIDTH - 64 - max(l.size[0] for l in layers)
    for i, (layer, name, line, colour, number) in enumerate(rows):
        cy = top + row * i + row / 2
        board.place(layer, x, cy - layer.size[1] / 2)
        tx = 58
        if number:
            disc = Sheet(46, 46)
            disc.paint(lambda d, k: d.ellipse([1 * k, 1 * k, 45 * k, 45 * k], fill=255), colour)

            def digit(d, k, number=number):
                d.text((23 * k, 23.5 * k), str(number), font=rp.get_font(27 * k, True), fill=255, anchor="mm")
            disc.paint(digit, (0.05, 0.05, 0.08))
            board.place(disc, tx, cy - 23)
            tx += 66
        width = x - 24 - tx
        board.text((tx, cy - 15), name, fit_caption([name], 30, width, bold=True), bold=True,
                   fill=tuple(int(round(c * 255)) for c in colour) if colour else WORDS, anchor="lm")
        board.text((tx, cy + 18), line, fit_caption([line], 20, width), fill=QUIET, anchor="lm")
    return board


def picture_prompt(snaps):
    """The first picture on the page, so the moment the addon is for, in three
    steps down it (HERO_STEPS): the prompt as somebody who buffed you comes
    up, the same prompt under the pointer with your key going down beside it,
    then the prompt as your buff lands on them. The panel stands at one place
    in every row, so only what it says changes. Beside them, the painted
    scene of one player buffing another."""
    zoom = 2.0
    before = prompt_layer("shot-hero-before", snaps["shot-hero-before"], zoom)
    after = prompt_layer("shot-landed", snaps["shot-landed"], zoom)
    rects = [PromptTree(snaps[k]).rect(snaps[k]["button"]) for k in ("shot-hero-before", "shot-landed")]
    bw = (rects[0][2] - rects[0][0]) * zoom
    bh = (rects[0][3] - rects[0][1]) * zoom
    board = Board(720, "village", mean=0.22)
    icon = art_sheet(os.path.join(ROOT, ".github", "media", "icon-512.png"), 56)
    board.place(icon, 40, 26)
    board.text((112, 54), "Manners", 34, bold=True, anchor="lm")
    first, row, px = 116, 200, 128
    # The thread down the steps' numbers.
    thread = Sheet(16, row * 2)

    def line(d, k):
        for i in range(2):
            y0, y1 = i * row + 26, (i + 1) * row - 28
            d.line([(8 * k, y0 * k), (8 * k, y1 * k)], fill=255, width=2 * k)
            d.polygon([(2 * k, (y1 - 2) * k), (14 * k, (y1 - 2) * k), (8 * k, (y1 + 8) * k)], fill=255)
    thread.paint(line, (1.0, 0.82, 0.25), 0.55)
    board.place(thread, 68 - 8, first + 16)
    for n, ((title, words, _, _), layer, rect) in enumerate(
            zip(HERO_STEPS, (before, before, after), (rects[0], rects[0], rects[1]))):
        y = first + n * row
        board.text((68, y + 16), str(n + 1), 36, bold=True, fill=GOLD, anchor="mm")
        board.text((102, y + 14), title, 30, bold=True, anchor="lm")
        board.text((102, y + 46), words, 20, fill=QUIET, anchor="lm")
        ax, ay = layer.at(rect[0], rect[3])
        board.place(layer, px - ax, y + 76 - ay)
    # The press: the pointer past the prompt's words, the key at its end.
    y = first + row + 76
    board.place(pointer_sheet(zoom), px + bw * 0.80, y + bh * 0.42)
    cap = keycap_sheet(66, HERO_KEY, down=True)
    board.place(cap, px + bw + 34, y + bh / 2 - cap.h / 2)
    return board


def picture_reasons(snaps):
    colours = snaps["colours"]["REASON_COLOR"]
    rows = [(prompt_layer(key, snaps[key], 2.0), title, line, colours[reason], i + 1)
            for i, (key, _, reason, title, line) in enumerate(REASONS)]
    return row_board(rows, "camp", "Why somebody is on the prompt",
                     "Five reasons, each with its own colour, offered in this order.")


def picture_more(snaps):
    """The newer kinds of entry, one prompt each with what it is beside it,
    laid out as the reasons are."""
    rows = [(prompt_layer(key, snaps[key], 2.0), title, line, None, None)
            for key, _, _, _, _, title, line in MORE]
    return row_board(rows, "camp", "More than buffs",
                     "Each has a switch of its own. Only the resurrection starts on.", 640)


def picture_yourself(snaps):
    """Three prompts for the player: what each is, in a word and a line."""
    rows = [(prompt_layer(key, snaps[key], 2.0), title, line, None, None) for key, title, line, _ in SELF_SHOTS]
    return row_board(rows, "camp", "Your own buffs too",
                     "Whatever you are missing comes up as You. Poisons, oils and food once you switch them on.", 560)


def picture_film(style, title, line):
    """A buff landing in one look, animated: the favour waiting under the
    pointer, the key going down, the landing. Every frame is placed by the
    button's corner, so the panel stands still and only what the look
    animates moves. On one flat tone: the file has 256 colours for every
    frame together, and the look needs them."""
    def make(snaps):
        zoom = 2.0
        keys = ["shot-wait-" + style] + ["shot-land-%s@%.2f" % (style, t) for t in FILM_TIMES]
        layers = [prompt_layer(k, snaps[k], zoom) for k in keys]
        same = sum(1 for a, b in zip(layers[1:], layers[2:])
                   if a.add.shape == b.add.shape and np.array_equal(a.add, b.add))
        if same > len(FILM_TIMES) // 2:
            problem("manners-look-%s.gif: %d of its frames are the same: the landing does not move"
                    % (style, same))
        # How far each layer reaches round its button, so the picture holds
        # the widest of them.
        reach = []
        for k, layer in zip(keys, layers):
            left, bottom, right, top = PromptTree(snaps[k]).rect(snaps[k]["button"])
            ax, ay = layer.at(left, top)
            bx, by = layer.at(right, bottom)
            w, h = layer.size
            reach.append((ax, ay, w - bx, h - by, bx - ax, by - ay))
        pad_l, pad_t = max(r[0] for r in reach), max(r[1] for r in reach)
        pad_r, pad_b = max(r[2] for r in reach), max(r[3] for r in reach)
        bw, bh = reach[0][4], reach[0][5]
        width = 800
        head, foot = 70, 84
        height = int(head + pad_t + bh + pad_b + foot)
        if pad_l + bw + pad_r > width - 20:
            problem("manners-look-%s.gif: the prompt and its light are wider than the picture" % style)
        x0 = (width - bw) / 2 + (pad_l - pad_r) / 4
        y0 = head + pad_t
        pointer = pointer_sheet(1.6)
        tw = caption_face(title, 26, True).getlength(title)

        def frame(n, down):
            board = Board(height, width=width, flat=True)
            board.text((28, 34), title, 26, bold=True, anchor="lm")
            board.text((28 + tw + 18, 36), line, fit_caption([line], 19, width - 74 - tw), fill=QUIET, anchor="lm")
            ax, ay = reach[n][:2]
            board.place(layers[n], x0 - ax, y0 - ay)
            board.place(pointer, x0 + bw * 0.80, y0 + bh * 0.46)
            cap = keycap_sheet(52, HERO_KEY, down=down)
            board.place(cap, width / 2 - cap.w / 2, height - foot + 10)
            return board
        step = int(round((FILM_TIMES[1] - FILM_TIMES[0]) * 1000))
        # The key goes down on the waiting prompt, and is still down as the
        # first of the landing shows.
        boards = [frame(0, False), frame(0, True)] + [frame(n, n <= 2) for n in range(1, len(layers))]
        return Film(boards, [FILM_WAIT, FILM_PRESS] + [step] * (len(FILM_TIMES) - 1) + [FILM_HOLD])
    return make


def picture_ledger(snaps):
    layer = ledger_layer("shot-ledger", snaps["shot-ledger"], 2.0)
    w, h = layer.size
    board = Board(h + 80, "inn")
    x = WIDTH - w - 56
    board.place(layer, x, 40)
    lines = ["Who buffed you, whether you", "returned it, and who you buffed", "without being asked."]
    ways = ["Home, Open the ledger", "or Shift-click the minimap button"]
    if 72 + max(caption_face(line, 24).getlength(line) for line in lines + ways) > x:
        problem("manners-ledger.png: the caption lies across the window")
    board.text((70, 96), "The favour ledger", 44, bold=True)
    for i, line in enumerate(lines):
        board.text((72, 174 + i * 36), line, 24, fill=QUIET)
    for i, line in enumerate(ways):
        board.text((72, 312 + i * 34), line, 22, fill=GOLD if i == 0 else QUIET, bold=i == 0)
    return board


def picture_languages(snaps):
    """One prompt in each of the eight translations, under the language's own
    name for itself: whoever looks for their language finds it."""
    layers = []
    for loc, _, _ in LANGUAGES:
        use_faces(loc)
        layers.append(prompt_layer("shot-owed-" + loc, snaps["shot-owed-" + loc], 2.0))
    use_faces("enUS")
    board = Board(720)
    heading(board, "In your language", "English and these eight, chosen by your game client.")
    top, row, cell = 132, 143, WIDTH / 2
    for i, ((_, label, _), layer) in enumerate(zip(LANGUAGES, layers)):
        cx, y = cell * (i % 2) + cell / 2, top + row * (i // 2)
        w, h = layer.size
        board.text((cx, y + 16), label, 26, bold=True, anchor="mm")
        board.place(layer, cx - w / 2, y + 36 + (row - 36 - h) / 2)
    return board


def picture_palette(snaps):
    """The same prompt and list in both sets, and between them each reason's
    colour in the one and the other, large enough to judge by."""
    layers = [prompt_layer(k, snaps[k], 2.0).scaled(0.86)
              for k in ("shot-palette-standard", "shot-palette-colourblind")]
    top = 196
    names = [(reason, title) for _, _, reason, title, _ in REASONS]
    row = 66
    board = Board(top + max(max(l.size[1] for l in layers), row * len(names)) + 56)
    heading(board, "A palette for colour blindness", "Five colours, redrawn for red-green colour blindness.")
    xs = (36, WIDTH - 36 - layers[1].size[0])
    for x, label, layer in zip(xs, ("Standard", "Colour-blind friendly"), layers):
        board.text((x + layer.size[0] / 2, top - 30), label, 26, bold=True, anchor="mm")
        board.place(layer, x, top)
    left, right = xs[0] + layers[0].size[0] + 14, xs[1] - 14
    sw, sh = 84, 46
    for i, (reason, title) in enumerate(names):
        y = top + 4 + i * row
        for x, table in ((left, "REASON_COLOR"), (right - sw, "REASON_COLOR_CVD")):
            swatch = Sheet(sw, sh)
            swatch.paint(lambda d, k: d.rounded_rectangle([0, 0, sw * k - 1, sh * k - 1], radius=7 * k, fill=255),
                         snaps["colours"][table][reason])
            board.place(swatch, x, y)
        board.text(((left + right) / 2, y + sh / 2), title, fit_caption([title], 21, right - left - 2 * sw - 14),
                   anchor="mm")
    return board


def readable(colour):
    """A class colour, lightened where it is too dark to read on the plain
    tone: a shaman's blue, a demon hunter's violet, a death knight's red."""
    while 0.299 * colour[0] + 0.587 * colour[1] + 0.114 * colour[2] < 120:
        colour = tuple(int(c + (255 - c) * 0.1 + 0.5) for c in colour)
    return colour


def looks_board(snaps, keys, title, sub, cols, name_size, height=720):
    """Some of the looks, the same favour in each, `cols` to a row, each under
    its name: the same zoom and moment throughout, so what differs is the
    look and nothing else. As large as the picture holds them."""
    layers = [prompt_layer("shot-look-" + key, snaps["shot-look-" + key], 2.0) for key in keys]
    rows = (len(keys) + cols - 1) // cols
    board = Board(height)
    heading(board, title, sub)
    top, foot, label, gap = 122, 6, name_size + 9, 7
    cell = WIDTH / cols
    most = sum(max(l.size[1] for l in layers[r * cols:(r + 1) * cols]) for r in range(rows))
    scale = min((height - top - foot - rows * (label + gap)) / most, (cell - 14) / max(l.size[0] for l in layers))
    layers = [layer.scaled(scale) for layer in layers]
    # What a row's prompts leave free is shared out: Druid's antlers stand
    # twice as tall as a plain look.
    tall = [max(l.size[1] for l in layers[r * cols:(r + 1) * cols]) + label for r in range(rows)]
    spare = (height - top - foot - sum(tall)) / rows
    if scale < 0.5:
        problem("%s: its prompts are down to %.2f of twice their size, too small to read" % (title, scale))
    for i, (key, layer) in enumerate(zip(keys, layers)):
        r = i // cols
        # A last row that is not full stands in the middle.
        short = cols - len(keys[r * cols:(r + 1) * cols])
        cx = cell * (i % cols + short / 2) + cell / 2
        y = top + sum(tall[:r]) + spare * r
        colour = snaps["colours"]["class"].get(LOOK_CLASS.get(key))
        board.text((cx, y + name_size / 2 + 2), LOOK_NAMES[key], name_size, bold=True, fill=readable(colour or WORDS),
                   anchor="mm")
        w, h = layer.size
        board.place(layer, cx - w / 2, y + label + (tall[r] - label - h) / 2)
    return board


def picture_looks(snaps):
    return looks_board(snaps, LOOKS_BEST, "Thirty-one looks to choose from",
                       "Every one has an animation of its own.", 2, 24)


def picture_looks_class(snaps):
    return looks_board(snaps, LOOKS_CLASS, "A look for every class", "Three of them for mages. Wear whichever you like.",
                       3, 20)


def picture_looks_simple(snaps):
    return looks_board(snaps, LOOKS_SIMPLE, "Or keep it plain",
                       "The quieter ones, for a screen that is busy enough.", 2, 21)


def mouse_sheet(size, button):
    """A mouse with one button lit, `size` output pixels tall: which click a
    line is about, for whoever reads no line."""
    w = size * 0.68
    sheet = Sheet(w + 4, size + 4)
    r = w / 2

    def body(d, k, less=0):
        d.rounded_rectangle([(2 + less) * k, (2 + less) * k, (2 + w - less) * k, (2 + size - less) * k],
                            radius=(r - less) * k, fill=255)

    def lit(d, k):
        body(d, k, 3)
        d.rectangle([0, (2 + size * 0.42) * k, sheet.w * k, sheet.h * k], fill=0)
        half = (2 + w / 2) * k
        d.rectangle([half - k, 0, sheet.w * k, sheet.h * k] if button == "left" else [0, 0, half + k, sheet.h * k],
                    fill=0)
    sheet.paint(body, (0.86, 0.84, 0.80))
    sheet.paint(lambda d, k: body(d, k, 3), (0.13, 0.13, 0.17))
    sheet.paint(lit, (1.0, 0.82, 0.25))

    def seams(d, k):
        d.line([(2 * k, (2 + size * 0.42) * k), ((2 + w) * k, (2 + size * 0.42) * k)], fill=255, width=2 * k)
        d.line([((2 + w / 2) * k, 2 * k), ((2 + w / 2) * k, (2 + size * 0.42) * k)], fill=255, width=2 * k)
    sheet.paint(seams, (0.86, 0.84, 0.80))
    return sheet


def picture_click(snaps):
    """The prompt with its list, large, the cursor on the second name, which is
    lit; and beside it what each click on a name does. The words are held to
    the addon's own tooltip (build_click), which is not drawn: it covered the
    names the picture is about."""
    key = "shot-click"
    snap = snaps[key]
    zoom = 3.0
    layer = prompt_layer(key, snap, zoom)
    w, h = layer.size
    left, bottom, right, top = PromptTree(snap).rect(snap["shot"]["hover"]["id"])
    board = Board(max(600, h + 150), "inn")
    heading(board, "Click any name", "Off until you want it: Prompt look, Waiting list.")
    x, y = WIDTH - 36 - w, (board.h - h) / 2 + 30
    if x < 400:
        problem("manners-list.png: the list leaves its words %d wide" % x)
    board.place(layer, x, y)
    # The pointer rests at the end of the name's line, past its words, so
    # the names stay legible.
    tx, ty = layer.at(right - 12, (top + bottom) / 2)
    board.place(pointer_sheet(2.4), x + tx - 1, y + ty - 1)
    first, row = 176, (board.h - 176 - 40) / 3
    for i, (button, word, line) in enumerate((
            ("left", "Left-click", "Buffs them"),
            ("right", "Right-click", "Skips them for now"),
            ("right", "Shift-right-click", "Never offers them again"))):
        cy = first + row * i + row / 2
        mouse = mouse_sheet(76, button)
        board.place(mouse, 58, cy - mouse.h / 2)
        width = x - 134 - 8
        board.text((134, cy - 17), word, fit_caption([word], 30, width, bold=True), bold=True, anchor="lm")
        board.text((134, cy + 19), line, fit_caption([line], 22, width), fill=QUIET, anchor="lm")
    return board


def window_board(name, title, sub, words):
    """A window, a heading over it and three things to know under it."""
    def picture(snaps):
        layer = options_layer(name, snaps[name]["scene"], 1.0)
        w, h = layer.size
        top = 126
        board = Board(top + h + 122, "inn", mean=0.15, words=False)
        heading(board, title, sub)
        board.place(layer, (WIDTH - w) / 2, top)
        base = top + h + 26
        for i, (word, line) in enumerate(words):
            x0 = 66 + i * 408
            width = 408 - 46
            board.text((x0, base + 16), str(i + 1), 28, bold=True, fill=GOLD, anchor="mm")
            board.text((x0 + 24, base + 16), word, fit_caption([word], 25, width, bold=True), bold=True, anchor="lm")
            board.text((x0 + 24, base + 50), line, fit_caption([line], 20, width), fill=QUIET, anchor="lm")
        return board
    return picture


picture_options = window_board("options", "Every setting, in plain words", "Open it from the minimap button, or type /manners.",
                               OPTION_WORDS)
picture_setup = window_board("setup", "Set up one question at a time",
                             "It opens at your first login, and any time under Help.", SETUP_WORDS)


def card_layer(key, snap, zoom):
    """Cards as a layer, their words on two lines where the addon writes them so."""
    size, draw = rp.Tree.text_size, rp.draw_text
    use_faces("enUS")
    rp.FONT_CANDIDATES[:0] = rc.AS_WIDE
    rp._font_cache.clear()
    rp.Tree = PromptTree
    rc.two_lines()
    try:
        return prompt_layer(key, snap, zoom)
    finally:
        PromptTree.text_size, rp.draw_text = size, draw
        use_faces("enUS")


def picture_fight(snaps):
    """Four fight cards lit, large, and under them one card in eight of the painted frames."""
    board = Board(720, "camp", words=False)
    heading(board, "In a fight, only what you need", "A card lights up, one click casts it. Each is off until you pick it.")
    cards = card_layer("shot-cards", snaps["shot-cards"], 3.0)
    board.centre(cards.scaled(0.86), WIDTH / 2, 290)
    board.text((WIDTH / 2, 478), "Eighteen painted frames, if you like", 25, bold=True, anchor="mm")
    step = (WIDTH - 80) / len(FIGHT_FRAMES)
    for i, frame in enumerate(FIGHT_FRAMES):
        key = "shot-frame-" + frame
        cx = 40 + step * (i + 0.5)
        board.centre(card_layer(key, snaps[key], 2.0).scaled(0.88), cx, 578)
        board.text((cx, 668), snaps["frame-names"][frame], 20, fill=QUIET, anchor="mm")
    return board


def fit_caption(lines, size, width, bold=False, least=13):
    """The largest size down from `size` at which every line of `lines`
    fits `width`, so a caption is never drawn off its column."""
    while size > least:
        if all(caption_face(line, size, bold).getlength(line) <= width for line in lines):
            break
        size -= 1
    return size


def picture_keys(snaps):
    """A row of the game's action bar slots with the Manners macro on one,
    ringed (the spell the prompt would cast, part way through a cooldown);
    under it the prompt with a key bound, and with a controller button bound,
    its chip holding the button's glyph."""
    zoom = 2.0
    key_layer = prompt_layer("shot-key", snaps["shot-key"], zoom)
    pad_snap = snaps["shot-pad"]
    pad_layer = prompt_layer("shot-pad", pad_snap, zoom)
    if pad_snap["shot"]["glyph"] not in pad_layer.atlases:
        problem("manners-actionbar.png: the controller glyph's line was drawn as letters")
    icon = snaps["shot-key"]["shot"]["icon"]
    slots = [(icon if file == "MANNERS" else file, key, name, left) for file, key, name, left in BAR_SLOTS]
    bar = actionbar_sheet(2.8, slots)
    glyph = gamepad_sheet(pad_snap["shot"]["height"] * zoom * 1.15)
    board = Board(700, "inn", mean=0.07, words=False)
    heading(board, "On a key, a bar or a controller", "One press, from wherever your fingers are.")

    def words(cx, y, title, line, width):
        board.text((cx, y), title, fit_caption([title], 28, width, bold=True), bold=True, anchor="mm")
        board.text((cx, y + 36), line, fit_caption([line], 20, width), fill=QUIET, anchor="mm")
    top = 148
    bx = (WIDTH - bar.w) / 2
    board.place(bar, bx, top)
    at = [s[0] for s in BAR_SLOTS].index("MANNERS")
    u, slot = 2.8, 36 * 2.8
    mark = Sheet(slot + 24, slot + 24)
    mark.paint(lambda d, k: d.rounded_rectangle([3 * k, 3 * k, (slot + 21) * k, (slot + 21) * k], radius=12 * k,
                                                outline=255, width=4 * k), (1.0, 0.82, 0.25))
    board.place(mark, bx + 5 * u + at * (slot + 6 * u) - 12, top + 5 * u - 12)
    (title, line), key_words, pad_words = KEY_COLUMNS
    words(WIDTH / 2, top + bar.h + 38, title, line, WIDTH - 200)
    y = 418
    h = max(key_layer.size[1], pad_layer.size[1])
    for i, (panel, (title, line)) in enumerate(((key_layer, key_words), (pad_layer, pad_words))):
        w, ph = panel.size
        # Sixty pixels from the edge at least, however wide the look's ends are.
        cx = WIDTH * (0.26 if i == 0 else 0.74)
        if cx - w / 2 < 36 or cx + w / 2 > WIDTH - 36:
            problem("manners-actionbar.png: a prompt runs to the picture's edge")
        px, py = cx - w / 2, y + (h - ph) / 2
        board.place(panel, px, py)
        if panel is pad_layer:
            # The glyph on the chip, where the client's atlas sits: the line
            # is centred on the chip, so its middle is the glyph's.
            left, bottom, right, gtop = PromptTree(pad_snap).rect(pad_snap["shot"]["glyph"])
            gx, gy = pad_layer.at((left + right) / 2, (gtop + bottom) / 2)
            board.place(glyph, px + gx - glyph.w / 2, py + gy - glyph.h / 2)
        words(cx, y + h + 40, title, line, 560)
    return board


# The gallery, in the order it tells the story: the moment the addon is for,
# who it offers, the looks still and moving, what else it does, the ledger, the
# list, the fight cards, the options window and its setup, the keys, then languages, the plain looks and the
# colour-blind palette. Most visitors see the first three or four. Each picture's file, its title and description (pasted
# beside it in the CurseForge and Wago galleries) and the alt text every page
# that shows it gives it (README.md, the two descriptions). This is the one
# copy: tests/validate.py holds .github/gallery.md, .github/media/UPLOAD.md and
# those pages to it, and the first picture of each page to the first here. It
# is a plain literal so validate.py can read it without Pillow.
GALLERY = [
    ("manners-prompt.png", "Somebody buffed you. One press.",
     "Somebody buffed you in passing, and Manners puts them on the prompt. Click it or press your key: "
     "they get your buff back, your own target comes straight back, and the favour is returned.",
     "Somebody buffed you: the prompt names Mort Defrette, who buffed you; the same prompt with a mouse pointer "
     "on it and a key beside it; one press, and it reads buffed Mort Defrette, favour returned"),
    ("manners-reasons.png", "Why somebody is on the prompt",
     "Your target, somebody who buffed you, somebody who asked in chat (if you switch it on), your group, and "
     "passers-by missing your buff: each in its own colour, offered in that order.",
     "Five prompts, each a different colour: your target, somebody who buffed you, somebody who asked in "
     "chat, a group member and a passer-by"),
    ("manners-looks.png", "Thirty-one looks to choose from",
     "Eight of the thirty-one, the same favour drawn in each: Glass, the default, Letter, Ribbon, Warchief, "
     "Gearworks, Frost Mage, Druid and Paladin. Click a card under Prompt look to switch.",
     "Eight of the thirty-one looks for the prompt, the same favour drawn in each: Glass, the default, Letter, "
     "Ribbon, Warchief, Gearworks, Frost Mage, Druid and Paladin"),
    ("manners-looks-class.png", "A look for every class",
     "One for each class, and three for mages. Any character can wear any of them.",
     "The fifteen class looks: Frost Mage, Fire Mage, Arcane Mage, Warlock, Priest, Druid, Rogue, Monk, "
     "Demon Hunter, Hunter, Shaman, Evoker, Warrior, Paladin and Death Knight"),
    ("manners-look-glass.gif", "The look you start with",
     "Animated: somebody buffed you, you press, and light runs across the glass as your buff lands.",
     "The Glass look as a buff lands: light runs across the glass"),
    ("manners-look-lightbringer.gif", "The Paladin look, as a buff lands",
     "Animated: somebody buffed you, you press, and the sun of the Light flares round your spell.",
     "The Paladin look as a buff lands: the sun of the Light flares round the spell"),
    ("manners-look-stormcaller.gif", "The Shaman look, as a buff lands",
     "Animated: somebody buffed you, you press, and chain lightning arcs from the totem to the standing "
     "stone.",
     "The Shaman look as a buff lands: chain lightning arcs from the totem to the standing stone"),
    ("manners-more.png", "More than buffs",
     "A resurrection for your group's dead, a cure for a poison, disease, curse or harmful spell, "
     "water, food or a portal for whoever asks in chat, and one polite whisper for a buff you are "
     "missing. Each has its own switch, and only the resurrection starts on.",
     "Four more prompts: a dead member of your group offered a resurrection, a poisoned one a cure, "
     "somebody who asked for water, and a priest you could ask for Power Word: Fortitude"),
    ("manners-yourself.png", "Your own buffs too",
     "When your own armor or buff is missing, you come up on the prompt as \"You\": a mage's armor, your own "
     "Arcane Intellect, and a rogue's poison for the main hand once you switch it on.",
     "Your own buffs on the prompt: a mage's armor, a rogue's poison for the main hand, your own Arcane "
     "Intellect"),
    ("manners-ledger.png", "The favour ledger",
     "Who buffed you, whether you returned it, and who you buffed without being asked. Open it from Home, or "
     "Shift-click the minimap button.",
     "The favour ledger: today's count and all-time totals, then rows "
     "of favours still owed, returned and let go, and buffs given to the group and to strangers"),
    ("manners-list.png", "Click any name",
     "Switch on List the next few below (Prompt look, Waiting list) and every name under the prompt is a button, with the icon "
     "of the buff they would get. Left-click buffs that person, right-click skips them for now, "
     "shift-right-click never offers them again.",
     "Click any name in the list: left-click buffs that person, right-click skips them, "
     "shift-right-click never offers them again"),
    ("manners-fight.png", "In a fight, only what you need",
     "Pick your interrupt, a defensive, a dispel or a heal, and its card lights up when it is needed, with one "
     "word that says why. One click casts it. Eighteen painted frames, or a plain gold edge. Each card is off "
     "until you pick it.",
     "Four fight cards lit for a mage, each with its reason: casting, no control, low health and low mana; under "
     "them a card in eight of the painted frames"),
    ("manners-options.png", "Every setting, in plain words",
     "One window, a few pages, and pictures that say what each setting does. Click a card to switch it on or "
     "off, type a word to find a setting, and stay in the Simple view until you want more.",
     "The options window on who gets your buff, with three picture cards: people who buff me, my party and "
     "raid, and passers-by"),
    ("manners-setup.png", "Set up one question at a time",
     "A guided setup opens at your first login: who to buff, which key, a look, what your character says and "
     "where the button stands, then a press to practise. It opens again under Help, and changes only what you pick.",
     "The guided first setup asking who you want to buff, with three picture cards: people who buff me, my "
     "group too, and everyone near me"),
    ("manners-actionbar.png", "On a key, a bar or a controller",
     "Bind Buff the prompted player to a key, or drop the Manners macro on any action bar slot: the slot "
     "shows the spell a press would cast, with its cooldown. A controller button bound the same way works "
     "too, and the prompt shows the button's picture.",
     "A row of action bar slots with the Manners macro on one, showing the spell a press would cast with its "
     "cooldown sweep; under it the prompt with a key on its chip, and with a controller button's picture"),
    ("manners-languages.png", "In your language",
     "English and eight translations, chosen by your game client: German, Spanish, French, Italian, Korean, "
     "Brazilian Portuguese, Simplified and Traditional Chinese.",
     "The prompt in German, Spanish, French, Italian, Korean, Brazilian Portuguese, Simplified Chinese and "
     "Traditional Chinese"),
    ("manners-looks-simple.png", "Or keep it plain",
     "The quieter looks: Framed, Player frame, Toast, Arcane, Minimal, Ghost, Hairline, Pill, Slate, Outline and Luxe.",
     "Eleven quieter looks for the prompt: Framed, Player frame, Toast, Arcane, Minimal, Ghost, Hairline, Pill, Slate, Outline "
     "and Luxe"),
    ("manners-palette.png", "A palette for colour blindness",
     "The five reason colours redrawn for red-green colour blindness, one setting away under Prompt look > Colour.",
     "The same prompt and list in the standard reason colours and in the colour-blind friendly set, with the "
     "five colours of each side by side"),
]

# What draws each picture, and the builders it needs.
DRAWN = {
    "manners-prompt.png": (picture_prompt, ("moments",)),
    "manners-reasons.png": (picture_reasons, ("reasons", "colours")),
    "manners-looks.png": (picture_looks, ("looks", "colours")),
    "manners-looks-class.png": (picture_looks_class, ("looks", "colours")),
    "manners-looks-simple.png": (picture_looks_simple, ("looks", "colours")),
    "manners-more.png": (picture_more, ("more",)),
    "manners-yourself.png": (picture_yourself, ("yourself",)),
    "manners-ledger.png": (picture_ledger, ("ledger",)),
    "manners-list.png": (picture_click, ("click",)),
    "manners-fight.png": (picture_fight, ("fight",)),
    "manners-options.png": (picture_options, ("options",)),
    "manners-setup.png": (picture_setup, ("setup",)),
    "manners-actionbar.png": (picture_keys, ("keys",)),
    "manners-languages.png": (picture_languages, ("languages",)),
    "manners-palette.png": (picture_palette, ("palette", "colours")),
}
DRAWN.update({
    "manners-look-%s.gif" % style: (picture_film(style, title, line), ("films",))
    for style, title, line in FILMS
})

# The pictures in the gallery's order: the file, what draws it, and the
# builders it needs. A picture drawn here and not in the gallery, or the other
# way round, is a problem (main), so neither list goes stale on its own.
PICTURES = [(name,) + DRAWN[name] for name, *_ in GALLERY if name in DRAWN]


def main():
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    except AttributeError:
        pass
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=OUT, help="where to write them (default: .github/media)")
    ap.add_argument("--addon", default=ROOT, help="the addon tree to draw (default: this one)")
    ap.add_argument("--strict", action="store_true",
                    help="write nothing if any picture would be wrong")
    ap.add_argument("--only", default="",
                    help="comma-separated words: draw only the pictures whose file names hold one "
                         "(looks, options, gif), for a look at one while working on it")
    args = ap.parse_args()

    listed = [g[0] for g in GALLERY]
    for name in sorted(set(DRAWN) - set(listed)):
        problem("%s: drawn, but not in GALLERY, so no page shows it in its place" % name)
    for name in sorted(set(listed) - set(DRAWN)):
        problem("%s: in GALLERY, but nothing here draws it" % name)
    # Every look the tree has is on one of the three pictures of them.
    on = set(LOOKS_BEST + LOOKS_CLASS + LOOKS_SIMPLE)
    for key in sorted(on ^ set(LOOK_NAMES)):
        problem("the look %s is not both named and on a picture of the looks" % key)
    pictures = PICTURES
    wanted = None
    if args.only:
        words = [w.strip() for w in args.only.split(",") if w.strip()]
        pictures = [p for p in PICTURES if any(w in p[0] for w in words)]
        if not pictures:
            ap.error("--only %s names none of: %s" % (args.only, ", ".join(p[0] for p in PICTURES)))
        wanted = {b for p in pictures for b in p[2]}
    snaps = build(os.path.abspath(args.addon), wanted)
    if args.strict and problems:
        print("refusing to draw: %d problem(s) above" % len(problems), file=sys.stderr)
        sys.exit(1)
    boards = []
    for name, make, _ in pictures:
        try:
            boards.append((name, make(snaps)))
        except KeyError as e:
            problem("%s: not drawn, its state %s was not built" % (name, e))
    for name, board in boards:
        check_captions(board, name)
    if args.strict and problems:
        print("refusing to draw: %d problem(s) above" % len(problems), file=sys.stderr)
        sys.exit(1)
    os.makedirs(args.out, exist_ok=True)
    for name, board in boards:
        path = os.path.join(args.out, name)
        if isinstance(board, Film):
            im = board.save(path)
            print("  %-28s %dx%d, %d frames" % (name, im.width, im.height, len(board.boards)))
            continue
        im = board.image()
        im.save(path, optimize=True)
        print("  %-28s %dx%d" % (name, im.width, im.height))
    if not ro.GAME_ART:
        print("  MANNERS_GAME_ART is not set: stand-ins for the window's icons and faces, not pictures to keep")
    elif not args.only and not problems and os.path.samefile(args.out, OUT):
        drawn_record.write(ROOT, [name for name, _ in boards])
    if problems:
        print("%d problem(s); the pictures above may not show what they claim" % len(problems),
              file=sys.stderr)


if __name__ == "__main__":
    main()
