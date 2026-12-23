-- The third bug pass of 21 December 2026, the looks: the key on its keycap, where
-- the lines end, a light panel colour under a painting, the icon in its socket,
-- the list's marks, and the plain looks' light and backing.
--
-- Every name starts with "third-looks-plain:" so a mutation in
-- tests/mutations/third-looks-plain.py can name exactly one.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local COMMAND = "CLICK MannersPrompt:LeftButton"
local CROWD = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } }
local ELOWEN = { nameplate1 = { "Elowen", "Thistledown" } }

-- The names the client has for these keys whatever is asked of it: only the
-- modifiers have a short form (GlobalStrings: KEY_MOUSEWHEELUP and its kin,
-- SHIFT_KEY_TEXT_ABBR).
local LONG = {
	MOUSEWHEELUP = "Mouse Wheel Up", MOUSEWHEELDOWN = "Mouse Wheel Down", BUTTON3 = "Middle Mouse",
	BUTTON4 = "Mouse Button 4", BUTTON12 = "Mouse Button 12", SPACE = "Spacebar", NUMPAD1 = "Num Pad 1",
	NUMPADPLUS = "Num Pad +", PAGEDOWN = "Page Down", SCROLLLOCK = "Scroll Lock", HOME = "Home",
}
local MODS = { SHIFT = "s", CTRL = "c", ALT = "a" }
local PADS = { PAD1 = "A", PAD4 = "Y", PADLTRIGGER = "LT", PADLSHOULDER = "LB" }
local function clientText(binding)
	local out, rest = "", binding
	while true do
		local mod, tail = rest:match("^(%u+)%-(.+)$")
		if not (mod and MODS[mod]) then break end
		out, rest = out .. MODS[mod] .. "-", tail
	end
	if PADS[rest] then return out .. "|A:Gamepad_Ltr_" .. PADS[rest] .. "_32:14:14|a" end
	return out .. (LONG[rest] or rest)
end

local function withTree(scenario, names, body, opts)
	opts = opts or {}
	Mock.reset()
	if opts.before then opts.before() end
	FT.install()
	local restore = strangers(names)
	local text, cvar = rawget(_G, "GetBindingText"), rawget(_G, "GetCVar")
	if opts.keys then
		_G.GetBindingText = clientText
		_G.GetCVar = function(name)
			return ({ GamePadEmulateShift = "PADLTRIGGER", GamePadEmulateCtrl = "PADLSHOULDER", GamePadEmulateAlt = "none" })[name]
		end
	end
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then
		ok, err = pcall(function()
			freshPrompt(ns, scenario)
			body(ns, scenario, ns.db.profile.prompt)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	restore()
	_G.GetBindingText, _G.GetCVar = text, cvar
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function tick(ns)
	ns.addon:Tick()
	FT.settle()
end

-- The prompt restyled in a look with these people owed; its regions and look.
local function wear(ns, style, names)
	ns.db.profile.prompt.style = style
	ns.Prompt:ApplyStyle()
	wipe(ns.owed)
	wipe(ns.tried)
	for _, name in ipairs(names) do owe(ns, name) end
	tick(ns)
	local r = ns.Prompt:Regions()
	return r, r.look or r.dress
end

local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Where a line's drawn letters end: its anchors' room, or its words if shorter.
local function reach(fs)
	local x0, x1 = FT.span(fs, "x")
	return x0 + math.min(x1 - x0, fs:GetStringWidth()), x1 - x0
end

-- A centred label's two ends.
local function label(fs)
	local x0, x1 = FT.span(fs, "x")
	local mid, half = (x0 + x1) / 2, fs:GetStringWidth() / 2
	return mid - half, mid + half
end

local function lin(c) if c <= 0.03928 then return c / 12.92 end return ((c + 0.055) / 1.055) ^ 2.4 end
local function lum(r, g, b) return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b) end
local function ratio(a, b) if a < b then a, b = b, a end return (a + 0.05) / (b + 0.05) end

---------------------------------------------------------------------------
-- the key
---------------------------------------------------------------------------

withTree("third-looks-plain: a key the client only has a long name for is written short", CROWD, function(ns, scenario)
	local short = ns.Looks.ShortKey
	local want = {
		MOUSEWHEELUP = "MwU", ["SHIFT-MOUSEWHEELUP"] = "s-MwU", ["CTRL-ALT-BUTTON4"] = "c-a-M4", BUTTON12 = "M12",
		SPACE = "Spc", NUMPAD1 = "N1", ["SHIFT-NUMPADPLUS"] = "s-N+", PAGEDOWN = "PgD",
		-- Short already, and one with no shorter word: as the client says it.
		["SHIFT-F"] = "s-F", F10 = "F10", ["ALT-SHIFT-F10"] = "a-s-F10", SCROLLLOCK = "Scroll Lock", HOME = "Home",
	}
	for key, text in pairs(want) do
		if short(key) ~= text then fail(scenario, key .. " reads " .. tostring(short(key)) .. ", not " .. text) end
	end
	if not tostring(short("PAD1")):find("^|A:") then fail(scenario, "a controller's button lost its glyph: " .. tostring(short("PAD1"))) end
	-- The words are the translation's.
	rawset(ns.L, "MwU", "MRo")
	short("F")
	if short("MOUSEWHEELUP") ~= "MRo" then fail(scenario, "the wheel's short word is not the translation's: " .. tostring(short("MOUSEWHEELUP"))) end
end, { keys = true })

withTree("third-looks-plain: the wheel on a keycap clears the name and the count on every look", ELOWEN, function(ns, scenario, p)
	Mock.bindings = { ["SHIFT-MOUSEWHEELUP"] = COMMAND }
	p.keycap = "show"
	local seen = 0
	for _, style in ipairs(select(2, ns.Looks.Choices())) do
		local r, look = wear(ns, style, { "Elowen Thistledown" })
		if look.keyText and FT.visible(look.keyText) then
			seen = seen + 1
			local kl = label(look.keyText)
			local name = reach(r.name)
			if name > kl + 0.5 then
				fail(scenario, ("%s: the name runs %.1f under the key's %s"):format(style, name - kl, plain(look.keyText:GetText())))
			end
			if FT.visible(r.count) and r.count.points[1] and r.count.points[1][1] == "RIGHT" then
				local _, cx = FT.span(r.count, "x")
				if cx > kl + 0.5 then fail(scenario, ("%s: the count runs %.1f under the key"):format(style, cx - kl)) end
			end
		end
	end
	if seen < 28 then fail(scenario, "SKIPPED -- only " .. seen .. " looks drew a key") end
end, { keys = true })

withTree("third-looks-plain: a key wider than its keycap is written smaller, and full size again after it", CROWD, function(ns, scenario, p)
	p.keycap = "show"
	for _, style in ipairs({ "slate", "rogue", "toast", "luxe", "arcane", "glass", "framed", "minimal", "lightbringer", "frost",
		"ribbon", "letter" }) do
		Mock.bindings = { F = COMMAND }
		local _, look = wear(ns, style, { "Anna Aim" })
		local _, base = look.keyText:GetFont()
		Mock.bindings = { ["SHIFT-PAD1"] = COMMAND }
		tick(ns)
		tick(ns)
		local g = look.paintedArt.g
		local wide = look.keyText:GetStringWidth()
		if wide > g.keyW + 0.5 then
			fail(scenario, ("%s: the trigger and the button are %.1f across a keycap of %.1f"):format(style, wide, g.keyW))
		end
		if not tostring(look.keyText:GetText()):find("LT_32", 1, true) then fail(scenario, style .. ": the trigger's glyph is gone") end
		Mock.bindings = { F = COMMAND }
		tick(ns)
		tick(ns)
		local _, back = look.keyText:GetFont()
		if look.keyText:GetText() ~= "F" or back ~= base then
			fail(scenario, ("%s: F again is %s at %s, not at %s"):format(style, tostring(look.keyText:GetText()), tostring(back), tostring(base)))
		end
	end
	-- Put on again with another key bound since: Luxe asks before its painting is
	-- laid.
	for _, key in ipairs({ "F", "G" }) do
		Mock.bindings = { [key] = COMMAND }
		wear(ns, "slate", { "Anna Aim" })
		local _, look = wear(ns, "luxe", { "Anna Aim" })
		if look.keyText:GetText() ~= key then fail(scenario, "Luxe put on again says " .. tostring(look.keyText:GetText())) end
	end
end, { keys = true })

withTree("third-looks-plain: every painted keycap is wide enough to read", CROWD, function(ns, scenario)
	local Layout = ns.Looks.Painted.Layout
	for key, d in pairs(ns.PaintedData) do
		local g = Layout(d, 320, 44, 13)
		if g.unit == 44 and g.keyW < 0.4 * 44 - 0.01 then fail(scenario, ("%s's keycap is %.1f across"):format(key, g.keyW)) end
		-- It grows away from what is painted to its right.
		local right = g.right - (d.keycap.x - d.keycap.w / 2) * g.unit
		if math.abs(g.keyX + g.keyW / 2 - right) > 0.01 then fail(scenario, key .. "'s keycap moved over the end ornament") end
	end
	-- Hairline's stands on its line.
	local d = ns.PaintedData.hairline
	local g = Layout(d, 320, 44, 13)
	local foot = (d.keycap.y + d.keycap.h / 2) * 44
	if math.abs(g.keyY + g.keyH / 2 - foot) > 0.01 then fail(scenario, "Hairline's keycap stands through its line") end
end)

---------------------------------------------------------------------------
-- where the lines end
---------------------------------------------------------------------------

for _, style in ipairs({ "slate", "monk", "toast", "ribbon", "letter" }) do
	withTree("third-looks-plain: " .. style .. "'s lines take the keycap's place while there is none", ELOWEN, function(ns, scenario, p)
		p.keycap, p.showCount = "show", false
		Mock.bindings = {}
		local r, look = wear(ns, style, { "Elowen Thistledown" })
		local g = look.paintedArt.g
		local art = FT.span(look.kit.art, "x")
		local near, far = art + g.keyX - g.keyW / 2, art + g.keyX + g.keyW / 2
		local function ends() local _, x1 = FT.span(r.name, "x") return x1 end
		local function whole(when)
			local fs = r.name
			local _, room = reach(fs)
			if fs:GetStringWidth() > room + 0.5 then
				fail(scenario, ("%s: Elowen Thistledown is cut, %.0f in %.0f"):format(when, fs:GetStringWidth(), room))
			end
		end
		if ends() < far - 6 then fail(scenario, ("no key bound: the name stops %.1f short of an empty place"):format(far - ends())) end
		whole("no key bound")
		-- Bound since the look was laid out, and unbound again.
		Mock.bindings = { F = COMMAND }
		tick(ns)
		tick(ns)
		if ends() > near then fail(scenario, ("a key bound: the name runs on %.1f under the keycap"):format(ends() - near)) end
		whole("a key bound")
		-- An outcome hides the keycap; the lines do not move for it.
		local before = ends()
		ns.Prompt:ShowOutcome("cast", "Elowen Thistledown")
		if math.abs(ends() - before) > 0.01 then fail(scenario, "the lines moved for an outcome") end
		Mock.advance(3)
		Mock.bindings = {}
		tick(ns)
		tick(ns)
		if ends() < far - 6 then fail(scenario, "the key unbound: the lines keep its place") end
	end)
end

-- They draw the name larger than the player's size, and it shrinks as far as his
-- own would before it is cut.
withTree("third-looks-plain: Ribbon and Letter write a long name smaller before they cut it", ELOWEN, function(ns, scenario, p)
	Mock.bindings = { F = COMMAND }
	p.keycap, p.fontSize = "show", 13
	for _, style in ipairs({ "ribbon", "letter" }) do
		local r = wear(ns, style, { "Elowen Thistledown" })
		ns.Prompt:Paint({ name = "Elowenmaria Thistledown-Northwatch", short = "Elowenmaria Thistledown-Northwatch", class = "PRIEST",
			reason = "owed", buff = ns.ResolveBuff(true) }, 0)
		local _, size = r.name:GetFont()
		local _, room = reach(r.name)
		if r.name:GetStringWidth() <= room then fail(scenario, "SKIPPED -- " .. style .. " has room for the whole name") end
		if size ~= 10 then fail(scenario, style .. " cuts the name at " .. tostring(size) .. ", which could go to 10") end
	end
end)

withTree("third-looks-plain: Demon Hunter's lines stop at the keycap's place and stand on a dark band", ELOWEN, function(ns, scenario, p)
	Mock.bindings = {}
	local r, look = wear(ns, "demonhunter", { "Elowen Thistledown" })
	local g = look.paintedArt.g
	local art = FT.span(look.kit.art, "x")
	local _, x1 = FT.span(r.name, "x")
	if x1 > art + g.keyX - g.keyW / 2 then fail(scenario, "the name runs on to the carving under the keycap's place") end
	local b = look.backing
	if not FT.visible(b[2]) then fail(scenario, "nothing dark is laid under the words") return end
	local bx0 = FT.span(b[1], "x")
	local _, bx1 = FT.span(b[3], "x")
	if bx0 > art + g.textX or bx1 < (reach(r.name)) then fail(scenario, "the band is not as long as the name") end
	-- Over the painting, under the keycap.
	local piece, cap = look.paintedArt.pieces[3], look.paintedArt.keycap
	local function level(t) return t._sublevel end
	if not (level(b[2]) > level(piece) and level(b[2]) < level(cap)) then
		fail(scenario, ("the band is drawn at %s, the painting at %s, the keycap at %s"):format(tostring(level(b[2])), tostring(level(piece)), tostring(level(cap))))
	end
	local _, slate = wear(ns, "slate", { "Elowen Thistledown" })
	if FT.visible(slate.backing[2]) then fail(scenario, "Slate has a band under its words") end
end)

---------------------------------------------------------------------------
-- a light panel colour
---------------------------------------------------------------------------

withTree("third-looks-plain: a light panel colour leaves a painting's words readable", CROWD, function(ns, scenario, p)
	p.classColor = false
	p.showQueue, p.queueRows = true, 3
	for _, panel in ipairs({ { 0.86, 0.84, 0.78, 0.92 }, { 1, 1, 1, 1 } }) do
		p.bgColor = panel
		for style, d in pairs(ns.PaintedData) do
			local r = wear(ns, style, { "Anna Aim", "Brannoc Vale", "Corwin Ash" })
			local function hold(what, c, ground, least)
				if ratio(lum(c[1], c[2], c[3]), ground) < least then
					fail(scenario, ("%s, panel %.2f: %s at %.1f to 1"):format(style, panel[1], what, ratio(lum(c[1], c[2], c[3]), ground)))
				end
			end
			for _, ground in ipairs({ d.ink.lo, d.ink.hi }) do
				hold("the name", r.name._textColor, ground, 4.5)
				hold("the reason", r.sub._textColor, ground, 4)
			end
			local well = lum(d.wellColour[1], d.wellColour[2], d.wellColour[3])
			hold("the list's name", r.rows[1]._textColor, well, 4.5)
			local cr, cg, cb = tostring(r.rows[1]:GetText()):match("|c%x%x(%x%x)(%x%x)(%x%x)")
			if cr then hold("the list's reason", { tonumber(cr, 16) / 255, tonumber(cg, 16) / 255, tonumber(cb, 16) / 255 }, well, 4) end
		end
	end
end)

withTree("third-looks-plain: the list's sheet follows the painting, not a light panel colour", CROWD, function(ns, scenario, p)
	p.showQueue, p.queueRows = true, 3
	p.bgColor = { 0.86, 0.84, 0.78, 0.92 }
	local function dark(style, t)
		local worst = 0
		for i = 2, 3 do
			local stop = t._gradient[i]
			worst = math.max(worst, lum(stop.r or stop[1], stop.g or stop[2], stop.b or stop[3]))
		end
		if worst > 0.03 then fail(scenario, ("%s: the sheet under the pale words has a luminance of %.2f"):format(style, worst)) end
	end
	local _, toast = wear(ns, "toast", { "Anna Aim", "Brannoc Vale" })
	if not (FT.visible(toast.drawerBody) and toast.drawerBody._gradient) then fail(scenario, "SKIPPED -- Toast's list has no sheet") return end
	dark("toast", toast.drawerBody)
	local _, luxe = wear(ns, "luxe", { "Anna Aim", "Brannoc Vale" })
	dark("luxe", luxe.tray[5])
	-- Arcane's marks are light added to dark glass, not paint laid on light glass.
	local _, arcane = wear(ns, "arcane", { "Anna Aim", "Brannoc Vale" })
	if arcane.runes._blend ~= "ADD" then fail(scenario, "Arcane's runes are laid on as over a light panel: " .. tostring(arcane.runes._blend)) end
	if arcane.lightGlass then fail(scenario, "Arcane takes its painting for light glass") end
end)

---------------------------------------------------------------------------
-- the icon in its socket
---------------------------------------------------------------------------

withTree("third-looks-plain: at the most a low prompt allows, the icon fills its socket", CROWD, function(ns, scenario, p)
	for style in pairs(ns.PaintedData) do
		local share = {}
		for _, h in ipairs({ 44, 36, 30, 24 }) do
			p.width, p.height, p.iconSize, p.fontSize = 260, h, 30, 11
			ns.ClampSettings()
			local r, look = wear(ns, style, { "Anna Aim" })
			local g = look.paintedArt and look.paintedArt.on and look.paintedArt.g
			if g then
				share[h] = r.icon:GetWidth() / (2 * g.socketR)
				if share[44] and share[h] < 0.95 * share[44] then
					fail(scenario, ("%s at %d high, icon size %d: the icon fills %.0f%% of the socket, %.0f%% at 44"):format(style, h, p.iconSize, 100 * share[h], 100 * share[44]))
				end
			end
		end
	end
end)

withTree("third-looks-plain: Icon size moves the icon exactly where its slider is live", CROWD, function(ns, scenario, p)
	for _, style in ipairs({ "toast", "ribbon", "letter", "framed", "minimal", "glass", "slate" }) do
		local wide = {}
		for i, size in ipairs({ 14, 30 }) do
			p.iconSize = size
			local r = wear(ns, style, { "Anna Aim" })
			wide[i] = r.icon:GetWidth()
		end
		local look = ns.Looks.Get(style)
		local own = look and look.IconSize and look.IconSize(p)
		if own then
			if math.abs(wide[1] - wide[2]) > 0.01 then
				fail(scenario, ("%s: the slider is greyed out and the icon went from %.1f to %.1f"):format(style, wide[2], wide[1]))
			end
			if math.abs(own - wide[2]) > 0.51 then fail(scenario, ("%s: the page says %d and the icon is %.1f"):format(style, own, wide[2])) end
		elseif wide[1] > wide[2] - 4 then
			fail(scenario, ("%s: the slider is live and the icon stays at %.1f"):format(style, wide[1]))
		end
	end
end)

---------------------------------------------------------------------------
-- the lines' words
---------------------------------------------------------------------------

withTree("third-looks-plain: Luxe keeps the reason when their guild does not fit beside it", CROWD, function(ns, scenario, p)
	p.showGuild = true
	local r, look = wear(ns, "luxe", { "Anna Aim" })
	local entry = { name = "Anna Aim", short = "Anna Aim", class = "PRIEST", reason = "group", buff = ns.ResolveBuff(true),
		guild = "Keepers of the Silver Dawn and of the Long Road" }
	local measured, real = 0, look.kit.sub.GetUnboundedStringWidth
	look.kit.sub.GetUnboundedStringWidth = function(self) measured = measured + 1 return real(self) end
	for i = 1, 3 do
		measured = 0
		ns.Prompt:Paint(entry, 0)
		if plain(r.sub:GetText()) ~= p.reasonGroup or not FT.visible(look.pillFill[2]) then
			fail(scenario, ("paint %d: the tag reads %q, not %q"):format(i, plain(r.sub:GetText()), tostring(p.reasonGroup)))
		end
	end
	if measured > 0 then fail(scenario, "an unchanged line is measured " .. measured .. " times at every repaint") end
	-- One that fits is whole.
	entry.guild = "Dawn"
	ns.Prompt:Paint(entry, 0)
	if not plain(r.sub:GetText()):find("<Dawn>", 1, true) then fail(scenario, "a short guild is left out too: " .. plain(r.sub:GetText())) end
end)

-- A shout with them in reach of it is the evidence their favour is settled on:
-- the prompt shows it landed, on a look of its own and on the built-in ones.
for _, style in ipairs({ "toast", "glass" }) do
	withTree("third-looks-plain: a shout that reached them shows as landed, " .. style, CROWD, function(ns, scenario, p)
		local kind, detail
		local show = ns.Prompt.ShowOutcome
		ns.Prompt.ShowOutcome = function(self, k, name, d, ...) kind, detail = k, d return show(self, k, name, d, ...) end
		p.style = style
		ns.Prompt:ApplyStyle()
		local realKnown, realPlayer = IsSpellKnown, IsPlayerSpell
		H.knowShout(ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		tick(ns)
		IsSpellKnown, IsPlayerSpell = realKnown, realPlayer
		local buff = ns.FindBuff("WARRIOR", "battleshout")
		if not buff then fail(scenario, "SKIPPED -- no Battle Shout") return end
		for _, case in ipairs({ { true, "cast" }, { false, "sent" } }) do
			ns.owed["Anna Aim"] = { expires = GetTime() + 100, at = GetTime() }
			ns.pendingClick = { name = "Anna Aim", buffKey = buff.key, at = GetTime(), selfCast = true, withinShout = case[1], reason = "owed" }
			kind = nil
			ns.addon:UNIT_SPELLCAST_SENT(nil, "player", "", nil, buff.ranks[1])
			if kind ~= case[2] then
				fail(scenario, ("%s: the prompt is told %s, not %s"):format(case[1] and "measured in reach" or "nobody measured", tostring(kind), case[2]))
			end
			if (ns.owed["Anna Aim"] == nil) ~= case[1] then fail(scenario, "SKIPPED -- the favour did not settle on what was measured") end
			local r = ns.Prompt:Regions()
			if not plain(r.name:GetText()):find("Anna", 1, true) then
				fail(scenario, "SKIPPED -- the outcome is not on the prompt: " .. plain(r.name:GetText()))
			end
			if case[1] and plain(r.sub:GetText()):find("confirmed", 1, true) then
				fail(scenario, "the game is said to have confirmed a shout: " .. plain(r.sub:GetText()))
			end
			if detail ~= ns.L["your spell went out"] then fail(scenario, "the small line is " .. tostring(detail)) end
			Mock.advance(3)
			tick(ns)
		end
		ns.Prompt.ShowOutcome = show
	end, { before = function() Mock.class = "WARRIOR" end })
end

---------------------------------------------------------------------------
-- the list
---------------------------------------------------------------------------

withTree("third-looks-plain: a list line held empty under the cursor has no mark on any look", CROWD, function(ns, scenario, p)
	p.showQueue, p.queueRows = true, 3
	local BLANK = { { text = "", held = "Anna Aim" }, { text = "Brannoc Vale", reason = "owed", name = "Brannoc Vale" } }
	local looked = 0
	for _, style in ipairs(select(2, ns.Looks.Choices())) do
		local look = ns.Looks.Get(style)
		if look then
			wear(ns, style, { "Anna Aim", "Brannoc Vale" })
			local function marks(i)
				local out = {}
				for _, field in ipairs({ "marks", "gems", "gemSets", "dots", "beads", "drops", "dropLights" }) do
					if type(look[field]) == "table" and look[field][i] then out[field] = look[field][i] end
				end
				if look.tags and look.tags[i] then out.tag = look.tags[i].dot end
				return out
			end
			look:PaintQueue(BLANK, 2, false)
			local any = false
			for field, t in pairs(marks(1)) do
				any = true
				if t:IsShown() then fail(scenario, style .. ": " .. field .. " is drawn beside nothing") end
			end
			for field, t in pairs(marks(2)) do
				if not t:IsShown() then fail(scenario, style .. ": " .. field .. " is gone beside Brannoc too") end
			end
			-- The same number of lines with the name back: its mark with it.
			look:PaintQueue({ BLANK[2], BLANK[2] }, 2, false)
			for field, t in pairs(marks(1)) do
				if not t:IsShown() then fail(scenario, style .. ": " .. field .. " did not come back with the name") end
			end
			if any then looked = looked + 1 end
		end
	end
	if looked < 27 then fail(scenario, "SKIPPED -- only " .. looked .. " looks have a mark this knows") end
end)

---------------------------------------------------------------------------
-- the plain looks
---------------------------------------------------------------------------

withTree("third-looks-plain: Hairline's backing goes back to its words with the count", CROWD, function(ns, scenario, p)
	local r, look = wear(ns, "hairline", { "Anna Aim" })
	local entry = { name = "Anna Aim", short = "Anna Aim", class = "PRIEST", reason = "owed", buff = ns.ResolveBuff(true) }
	local function ends() local _, x1 = FT.span(look.backing[3], "x") return x1 end
	-- Laid afresh with nobody else waiting.
	p.showCount = false
	ns.Prompt:ApplyStyle()
	ns.Prompt:Paint(entry, 0)
	local alone = ends()
	p.showCount = true
	ns.Prompt:ApplyStyle()
	ns.Prompt:Paint(entry, 2)
	if not FT.visible(r.count) then fail(scenario, "SKIPPED -- no count") return end
	local _, count = FT.span(r.count, "x")
	if ends() < count then fail(scenario, "the backing does not reach the count") end
	ns.Prompt:Paint(entry, 0)
	if math.abs(ends() - alone) > 0.01 then
		fail(scenario, ("with the count gone the backing ends at %.1f, not %.1f"):format(ends(), alone))
	end
	-- A name written smaller for the count's room is full size without it.
	ns.Prompt:Paint(entry, 2)
	entry.name, entry.short = "Elowenmaria Thistledown", "Elowenmaria Thistledown"
	ns.Prompt:Paint(entry, 2)
	ns.Prompt:Paint(entry, 0)
	-- Dark past the last letter, and then the fade.
	if ends() < reach(r.name) + 8 then
		fail(scenario, ("the name's last letters stand past its backing, which ends %.1f after them"):format(ends() - reach(r.name)))
	end
end)

withTree("third-looks-plain: a new favour flashes the socket first, and it breathes after", CROWD, function(ns, scenario, p)
	p.effects, p.flashStyle = "full", "pulse"
	local _, look = wear(ns, "slate", {})
	look:StopAttention()
	look.pulseSpent = nil
	look:Attention(true, true, "pulse")
	if not look.flash:IsPlaying() then fail(scenario, "a favour just done does not flash the socket") end
	if look.breathe:IsPlaying() then fail(scenario, "the breath plays under the flash and puts it out") end
	-- The scan repaints under it.
	look:Attention(false, false, "pulse")
	if look.breathe:IsPlaying() then fail(scenario, "a repaint starts the breath under the flash") end
	Mock.advance(1)
	FT.settle()
	if look.flash:IsPlaying() or not look.breathe:IsPlaying() then fail(scenario, "the breath does not follow the flash") end
	-- Nobody owed: neither.
	look:Attention(true, true, "pulse")
	look:StopAttention()
	Mock.advance(1)
	FT.settle()
	if look.flash:IsPlaying() or look.breathe:IsPlaying() then fail(scenario, "the socket breathes with nobody owed") end
end)

-- A see-through pane lets a bright world come up behind the words: the count
-- needs the dark shadow the name and the reason have there.
withTree("third-looks-plain: the count on a see-through pane has the shadow the name has", CROWD, function(ns, scenario)
	local seen = 0
	for _, style in ipairs(select(2, ns.Looks.Choices())) do
		local _, look = wear(ns, style, { "Anna Aim", "Brannoc Vale", "Corwin Ash" })
		local art = look and look.paintedArt
		if art and art.data.pane then
			local count = look.kit.count
			if not FT.visible(count) then
				fail(scenario, "SKIPPED -- " .. style .. " shows no count")
			else
				seen = seen + 1
				local o, c = count._shadowOffset or { 0, 0 }, count._shadowColor or { 0, 0, 0, 0 }
				if o[1] == 0 and o[2] == 0 or (c[4] or 1) < 0.9 then
					fail(scenario, style .. ": the count stands on the pane with no shadow")
				end
			end
		end
	end
	if seen == 0 then fail(scenario, "SKIPPED -- no look has a see-through pane") end
end)
