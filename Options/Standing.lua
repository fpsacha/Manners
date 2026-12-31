-- Manners -- options: how the folded parts of People and Words stand, a line each for the row
-- that opens them (Options/Window/Layout.lua, `summary`). Read as the page is painted.

local _, ns = ...
local L = ns.L
local Page = ns.OptionsPage

local Standing = {}
Page.Standing = Standing

-- The first letter large: a list of phrases said as a line. The ASCII ones only, a byte each.
local function Line(text) return (text:gsub("^[a-z]", string.upper)) end

-- A few things in a row, and how many more there are.
local function Listed(list)
	if #list == 2 then return Line(L["%s, and %s"]:format(list[1], list[2])) end
	if #list > 3 then return Line(L["%s, %s and %d more"]:format(list[1], list[2], #list - 2)) end
	return Line(table.concat(list, ", "))
end

-- Players to skip.
function Standing.Skip()
	local f, out = ns.db.profile.filters, {}
	local function Add(on, words) if on == true then out[#out + 1] = words end end
	Add(f.skipFighting, L["in a fight"])
	Add(f.skipSameClass, L["of my class"])
	Add(f.skipPvP, L["flagged for PvP"])
	Add(f.verifiedOnly, L["with hidden buffs"])
	Add(type(f.skipGuilds) == "string" and f.skipGuilds:find("%S") ~= nil, L["in guilds I named"])
	Add(f.skipMuted and type(rawget(_G, "OlympusMuteDB")) == "table", L["muted"])
	Add(f.requireInRange, L["out of range"])
	Add((tonumber(f.minLevel) or 1) > 1, L["below level %d"]:format(tonumber(f.minLevel) or 1))
	Add(f.skipHigherPassers and ns.db.profile.sources.strangers and not ns.OnlyReachesGroup(), L["above my level"])
	Add(f.restingOnly and ns.db.profile.sources.strangers and not ns.OnlyReachesGroup(), L["passers-by outside cities"])
	if #out == 0 then return L["Nobody"] end
	return Listed(out), Line(out[1]) .. (#out > 1 and " +" .. (#out - 1) or "")
end

-- Never buff these people.
function Standing.Never()
	local n = #ns.NeverList()
	if n == 0 then return L["Nobody yet"] end
	return n == 1 and L["1 person"] or L["%d people"]:format(n)
end

-- Returning favours: what counts, and for how long it is kept.
function Standing.Favours()
	local p = ns.db.profile
	local long = ns.WindowWidgets.UnitWords("advanced.reciprocateWindow", p.timing.reciprocateWindow)
	return p.sources.owedClassBuffsOnly and L["Class buffs only, kept for %s"]:format(long) or L["Any buff, kept for %s"]:format(long)
end

-- Who comes first.
function Standing.First()
	local p, out = ns.db.profile.priority, {}
	local function Add(on, words) if on == true then out[#out + 1] = words end end
	Add(p.target, L["my target"])
	Add(p.friends, L["friends and guildmates"])
	Add(p.readyCheck, L["my group at a ready check"])
	Add(p.revived, L["the just revived"])
	Add(p.self, L["myself"])
	if #out == 0 then return L["In the order they turn up"] end
	return Listed(out), Line(out[1]) .. (#out > 1 and " +" .. (#out - 1) or "")
end

-- My own words: the lines written by hand that are said now.
function Standing.Words()
	local speech, n = ns.db.profile.speech, 0
	local own
	if ns.InCharacter and ns.InCharacter.Active(speech) then
		own = speech.mixedLines
	elseif speech.phrases ~= ns.PhraseSetText(speech.presetChoice or "roleplay") then
		own = speech.phrases
	end
	for row in (type(own) == "string" and own or ""):gmatch("[^\r\n]+") do
		if row:find("%S") then n = n + 1 end
	end
	if n == 0 then return L["None yet"] end
	return n == 1 and L["1 line"] or L["%d lines"]:format(n)
end

-- Other people's buffs on somebody.
local LEFT = { { "who.leaveBlessed", L["another paladin's blessing"] }, { "who.spareFishBowl", L["a Fish Bowl"] },
	{ "who.spareCamp", L["a campsite's buffs"] } }
function Standing.Others()
	local Bind, out = ns.WindowBind, {}
	for _, one in ipairs(LEFT) do
		local item = Bind.Item(one[1])
		if item and not Bind.Hidden(item) and Bind.Value(item) == true then out[#out + 1] = one[2] end
	end
	if #out == 0 then return L["None is left alone."] end
	return L["Left alone: %s."]:format(table.concat(out, ", "))
end

-- How often Manners looks, and how soon it tries somebody again.
function Standing.Timing()
	local t = ns.db.profile.timing
	return L["Checked every %s s, tried again after %s s."]:format(tostring(t.scanInterval), tostring(t.retryCooldown))
end

-- The looks: whose is worn.
function Standing.Looks()
	return ns.db.profile.prompt.classLook == true and L["Each character wears a look of its class."] or L["Every character wears the same look."]
end

-- The prompt's colours: one for each reason, or one for all.
function Standing.Colours()
	return ns.db.profile.prompt.accentByReason ~= false and L["Each reason has its own colour."] or L["One colour for everybody."]
end

-- Its writing: the font and how large.
function Standing.Text()
	local p = ns.db.profile.prompt
	return ("%s, %s"):format(tostring(p.font), tostring(p.fontSize))
end

-- Where it stands.
function Standing.Where()
	local here = ns.CurrentPositionPreset()
	for _, preset in ipairs(ns.POSITION_PRESETS) do if preset.key == here then return preset.name end end
	return L["Where I dragged it"]
end

-- How large it is.
function Standing.Size()
	local p = ns.db.profile.prompt
	local size = ("%d x %d"):format(p.width, p.height)
	return p.scale == 1 and size or ("%s, %s %s"):format(size, L["Scale"], tostring(p.scale)), size
end

-- What it does as it comes up.
function Standing.Alerts()
	local style = ns.db.profile.prompt.flashStyle
	local flash = style == "off" and L["No flash."] or style == "once" and L["One flash."] or L["It flashes until you buff them back."]
	return ns.db.profile.sound.enabled and flash or flash .. " " .. L["Sound is off."], flash
end
