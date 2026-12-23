-- The third pass of 22 December, the eleven class looks (Looks/Archmage.lua,
-- Ebon, Fel, Forge, Frost, Gearworks, Leather, Lightbringer, Stormcaller,
-- Warchief, Wild): what each has to keep in step with the prompt while a
-- verdict stands on it, and where its words, its key and its count go on the
-- painted frame.
--
-- Run on the recording CreateFrame in tests/frametree.lua. Every name starts
-- with "third-looks-class:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, owe = H.strangers, H.freshPrompt, H.owe

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local ANNA = { nameplate1 = { "Anna", "Aim" } }
local PAIR = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Brannoc", "Vale" } }
-- some looks: the ten class looks that share one shape (Leather keeps its own).
local TEN = { "archmage", "ebon", "fel", "forge", "frost", "gearworks", "lightbringer", "stormcaller", "warchief", "wild" }
-- some looks: the eleven class looks.
local ELEVEN = { "archmage", "ebon", "fel", "forge", "frost", "gearworks", "leather", "lightbringer", "stormcaller", "warchief", "wild" }

local function withTree(scenario, names, body)
	Mock.reset()
	-- A look is drawn alike on every client; people have two names on this one.
	Mock.setFlavour("camelot")
	FT.install()
	local restore = strangers(names or {})
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then ok, err = pcall(body, ns, scenario) end
	restore()
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function tick(ns)
	ns.addon:Tick()
	FT.settle()
end

-- The prompt in `style`, painted, nobody owed yet.
local function dress(ns, scenario, style, edit)
	freshPrompt(ns, scenario)
	local p = ns.db.profile.prompt
	p.style, p.effects, p.flashStyle = style, "full", "pulse"
	p.showIcon, p.showSub, p.classicArt = true, true, false
	p.width, p.height = 260, 44
	if edit then edit(p) end
	ns.Prompt:ApplyStyle()
	local look = ns.Prompt:Regions().look
	if not (look and look.key == style) then
		fail(scenario, "SKIPPED -- the look is not in use")
		return nil
	end
	return look, p
end

-- Time passes with nothing pressed: every one-shot finishes.
local function rest(ns, seconds)
	Mock.runTimers(seconds or 3)
	FT.settle()
	tick(ns)
end

local function playing(list)
	local n = 0
	for _, g in ipairs(list or {}) do
		if g:IsPlaying() then n = n + 1 end
	end
	return n
end

-- The lights of a landed buff, as the look keeps them.
local function landing(look)
	if look.landing then return look.landing end
	local out = { look.hotAnim }
	for _, list in ipairs({ look.fountAnims, look.sparkAnims }) do
		for _, g in ipairs(list) do out[#out + 1] = g end
	end
	return out
end

local function other(name) return name == "Anna Aim" and "Brannoc Vale" or "Anna Aim" end

-- Both owed, whoever is on top returned.
local function bothOwed(ns, scenario)
	owe(ns, "Anna Aim")
	owe(ns, "Brannoc Vale")
	tick(ns)
	local top = ns.Prompt:PanelName()
	if top ~= "Anna Aim" and top ~= "Brannoc Vale" then
		fail(scenario, "SKIPPED -- neither of the two owed is on the prompt: " .. tostring(top))
		return nil
	end
	return top
end

-- ------------------------------------------------------------------ 1
-- A buff that landed shows its landing whoever is next, and no arrival plays
-- over it.
for _, style in ipairs(ELEVEN) do
	local scenario = "third-looks-class: " .. style .. " keeps its landing with somebody else owed next"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		-- Alone: what the landing is.
		owe(ns, "Anna Aim")
		tick(ns)
		rest(ns)
		ns.owed["Anna Aim"] = nil
		ns.Prompt:ShowOutcome("cast", "Anna Aim")
		local alone = playing(landing(look))
		if alone < 1 then
			fail(scenario, "SKIPPED -- a landing with nobody owed next plays nothing")
			return
		end
		rest(ns)
		local top = bothOwed(ns, scenario)
		if not top then return end
		rest(ns)
		top = ns.Prompt:PanelName()
		-- The Hunter's paw print cools and smokes with it, though the count lay
		-- on it until the press.
		local paw = style == "leather" and { look.smokeFade, look.cool } or {}
		if style == "leather" and look.countMode ~= "paw" then
			fail(scenario, "SKIPPED -- the count does not lie on the paw print: " .. tostring(look.countMode))
			return
		end
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		local lit = playing(landing(look))
		if lit < alone then
			fail(scenario, ("with somebody else owed next %d of the landing's %d lights play"):format(lit, alone))
		end
		if playing(paw) < #paw then
			fail(scenario, ("with somebody else owed next %d of the paw print's %d play"):format(playing(paw), #paw))
		elseif #paw > 0 and not look.smoke:IsShown() then
			fail(scenario, "the paw print's smoke is hidden under the verdict")
		end
		if playing(look.arrive) > 0 then fail(scenario, "the arrival plays over the landing") end
		-- And over a refusal.
		rest(ns)
		owe(ns, top)
		tick(ns)
		rest(ns)
		top = ns.Prompt:PanelName()
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		if playing(look.arrive) > 0 then fail(scenario, "the arrival plays over a refusal") end
	end)
end

-- What the landing took from the rime and the vine is back for the next one owed.
for style, list in pairs({ frost = "flakes", wild = "blossoms" }) do
	local scenario = "third-looks-class: " .. style .. " has its " .. list .. " back for the next person owed"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		rest(ns)
		local top = ns.Prompt:PanelName()
		local function up()
			local n = 0
			for _, t in ipairs(look[list]) do if t:GetAlpha() > 0.99 then n = n + 1 end end
			return n
		end
		if up() < #look[list] then fail(scenario, "SKIPPED -- with somebody owed they are not all up") return end
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		Mock.advance(0.5)
		FT.settle()
		if up() > 0 then fail(scenario, "SKIPPED -- the landing did not take them") return end
		rest(ns, 1)
		rest(ns, 1)
		if ns.Prompt:PanelName() ~= other(top) then fail(scenario, "SKIPPED -- the next person owed is not on the prompt") return end
		if up() < #look[list] then
			fail(scenario, ("the next person owed has %d of %d of them"):format(up(), #look[list]))
		end
	end)
end

-- ------------------------------------------------------------------ 2
-- The held light that says somebody is owed comes back after a verdict.

-- Every light of the look, by what it stands at.
local function lights(look)
	local out = {}
	for i, r in ipairs(look.own) do
		if type(r.GetAlpha) == "function" then out[i] = r:GetAlpha() end
	end
	return out
end

local function differ(a, b)
	local n, worst = 0, 0
	for i, v in pairs(a) do
		local d = math.abs(v - (b[i] or 0))
		if d > 0.01 then n, worst = n + 1, math.max(worst, d) end
	end
	return n, worst
end

for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " on Calm lights up again for whoever is owed after a verdict"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style, function(p) p.effects = "calm" end)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		rest(ns)
		local held = lights(look)
		local function after(what)
			rest(ns, 1)
			rest(ns, 1)
			local n, worst = differ(held, lights(look))
			if n > 0 then
				fail(scenario, ("after %s %d of its lights are not where they stood, by up to %.2f"):format(what, n, worst))
			end
		end
		local top = ns.Prompt:PanelName()
		ns.Prompt:ShowOutcome("sent", top, "your spell went out")
		local dark = lights(look)
		if differ(held, dark) < 1 then
			fail(scenario, "SKIPPED -- a verdict takes no light down")
			return
		end
		after("a cast nobody confirmed")
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		after("a refusal")
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("cast", top)
		after("a landed buff")

		-- The press in the middle of the fade up: it goes down all the same.
		owe(ns, top)
		tick(ns)
		rest(ns)
		ns.owed["Anna Aim"], ns.owed["Brannoc Vale"] = nil, nil
		rest(ns)
		owe(ns, top)
		ns.addon:Tick()
		if playing(look.calm) < 1 then fail(scenario, "SKIPPED -- a new favour on Calm fades nothing up") return end
		Mock.advance(0.1)
		ns.Prompt:ShowOutcome("sent", top, "your spell went out")
		local n, worst = differ(dark, lights(look))
		if n > 0 then
			fail(scenario, ("a press as the light fades up leaves %d of its lights on under the verdict, by up to %.2f"):format(n, worst))
		end
	end)
end

-- On Full, breathed its fill, the same.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " on Full holds its light again after a cast nobody confirmed"
	withTree(scenario, ANNA, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		owe(ns, "Anna Aim")
		tick(ns)
		for _ = 1, 4 do rest(ns, 4) end
		if not look.pulseSpent then fail(scenario, "SKIPPED -- it has not breathed its fill") return end
		local held = lights(look)
		ns.Prompt:ShowOutcome("sent", "Anna Aim", "your spell went out")
		if differ(held, lights(look)) < 1 then fail(scenario, "SKIPPED -- the verdict took no light down") return end
		rest(ns, 1)
		rest(ns, 1)
		local n, worst = differ(held, lights(look))
		if n > 0 then
			fail(scenario, ("%d of its lights are not where they stood, by up to %.2f"):format(n, worst))
		end
	end)
end

-- ------------------------------------------------------------------ 3
-- Somebody new is greeted once the verdict is over, never under it.
for _, style in ipairs(TEN) do
	for _, kind in ipairs({ "cast", "failed" }) do
		local scenario = ("third-looks-class: %s greets the next face after the verdict, not over it (%s)"):format(style, kind)
		withTree(scenario, PAIR, function(ns)
			local look = dress(ns, scenario, style)
			if not look then return end
			local greeting = look.greet or { look.greetAnim }
			if type(greeting) ~= "table" then greeting = { look.greetAnim } end
			owe(ns, "Anna Aim")
			tick(ns)
			for _ = 1, 4 do rest(ns) end
			if ns.Prompt:PanelName() ~= "Anna Aim" then fail(scenario, "SKIPPED -- the one owed is not on the prompt") return end
			-- Gone from the queue with the press: a passer-by is next.
			ns.owed["Anna Aim"] = nil
			ns.BlockPerson("Anna Aim")
			local before = playing(greeting)
			ns.Prompt:ShowOutcome(kind, "Anna Aim", "Out of range.")
			if before > 0 then fail(scenario, "SKIPPED -- a greeting was playing already") return end
			if playing(greeting) > 0 then fail(scenario, "the greeting plays over the verdict") end
			Mock.advance(0.3)
			ns.addon:Tick()
			if playing(greeting) > 0 then fail(scenario, "a scan under the verdict plays the greeting") end
			Mock.runTimers(1)
			ns.addon:Tick()
			if ns.Prompt:PanelName() ~= "Brannoc Vale" then
				fail(scenario, "SKIPPED -- the passer-by did not come next: " .. tostring(ns.Prompt:PanelName()))
				return
			end
			if playing(greeting) < 1 then fail(scenario, "the verdict over, the new face is not greeted") end
		end)
	end
end

-- ------------------------------------------------------------------ 4
-- The next favour behind a refusal takes breaths of its own.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " breathes for the next person owed after a refusal"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		for _ = 1, 4 do rest(ns, 4) end
		if not look.pulseSpent then fail(scenario, "SKIPPED -- it has not breathed its fill") return end
		local top = ns.Prompt:PanelName()
		ns.owed[top] = nil
		ns.Prompt:ShowOutcome("failed", top, "Out of range.")
		Mock.runTimers(1)
		FT.settle()
		tick(ns)
		tick(ns)
		if ns.Prompt:PanelName() ~= other(top) then fail(scenario, "SKIPPED -- the next person owed is not on the prompt") return end
		if not look.pulse[1]:IsPlaying() then fail(scenario, "nothing breathes for them") end
	end)
end

-- ------------------------------------------------------------------ 5
-- Nothing of a look runs under a prompt that is down.
for _, style in ipairs({ "archmage", "forge", "lightbringer" }) do
	for _, art in ipairs({ "painted", "earlier" }) do
		local scenario = ("third-looks-class: %s runs nothing under a prompt that is down (%s art)"):format(style, art)
		withTree(scenario, ANNA, function(ns)
			local look = dress(ns, scenario, style, function(p) p.classicArt = art == "earlier" end)
			if not look then return end
			tick(ns)
			tick(ns)
			local before = playing(look.idle)
			if before < 1 then fail(scenario, "SKIPPED -- with the prompt up nothing of the look runs") return end
			ns.BlockPerson("Anna Aim")
			-- The clock alone: the login's own timers would put a preview up.
			for _ = 1, 3 do
				Mock.advance(3)
				tick(ns)
			end
			if ns.Prompt:GetButton():IsShown() then fail(scenario, "SKIPPED -- the prompt is still up with nobody left: " .. tostring(ns.Prompt:PanelName())) return end
			if playing(look.idle) > 0 then fail(scenario, playing(look.idle) .. " of its lights run under it") end
			ns.tried["Anna Aim\0*"] = nil
			tick(ns)
			tick(ns)
			if playing(look.idle) ~= before then
				fail(scenario, ("up again, %d of its %d lights run"):format(playing(look.idle), before))
			end
		end)
	end
end

-- ------------------------------------------------------------------ 6
-- The words' room on the painted frame: the count, the verdict, the key.

local COMMAND = "CLICK MannersPrompt:LeftButton"

-- The prompt as it comes, with `key` bound to it (nil: none) and somebody owed.
local function plain(ns, scenario, style, key, edit)
	Mock.bindings = key and { [key] = COMMAND } or {}
	local look, p = dress(ns, scenario, style, function(p)
		p.width, p.height, p.fontSize = 220, 44, 13
		if edit then edit(p) end
	end)
	if not look then return nil end
	owe(ns, "Anna Aim")
	tick(ns)
	rest(ns)
	return look, p, ns.Prompt:Regions()
end

-- Somebody of that name on top, `extra` waiting behind them: painted twice, as
-- the second scan finds what the first one laid.
local function face(ns, name, extra)
	local entry = { name = name, short = name, reason = "owed", class = "PRIEST", buff = ns.ResolveBuff(true) }
	ns.Prompt:Paint(entry, extra)
	ns.Prompt:Paint(entry, extra)
	FT.settle()
end

-- Whether a line is whole in the room the look keeps for it.
local function whole(ns, fs)
	local room = ns.Prompt.lib.fit.room[fs]
	local w = ns.Prompt.lib.TextWidth(fs)
	return w and room and w <= room + 0.5, w, room
end

local NAMES = { "Gwen Hollow", "Corwin Ashford", "Brannoc Highmoor", "Elowen Thistledown", "Magnhild Ravenhold" }

for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " says how many wait beside a name with a surname"
	withTree(scenario, ANNA, function(ns)
		for _, key in ipairs({ "", "F" }) do
			local look, _, r = plain(ns, scenario, style, key ~= "" and key or nil)
			if not look then return end
			if key ~= "" and not look.keyUp then fail(scenario, "SKIPPED -- the bound key is not on the keycap") return end
			for _, name in ipairs(NAMES) do
				face(ns, name, 3)
				local how = key ~= "" and "with a key" or "with no key"
				if not (r.count:IsShown() and r.count:GetText() == "+3") then
					fail(scenario, ("%s, %s: nothing says that three more wait"):format(name, how))
				end
				local ok, w, room = whole(ns, r.name)
				if not ok then fail(scenario, ("%s, %s: the name is %s wide in %s"):format(name, how, tostring(w), tostring(room))) end
			end
		end
	end)
end

-- Where a region stands on the prompt: its two sides and its middle, from the
-- art's left edge and down from its top.
local function placed(look, t)
	local art = look.kit.art
	local ax = FT.span(art, "x")
	local a0, a1 = FT.span(art, "y")
	local x0, x1 = FT.span(t, "x")
	local y0, y1 = FT.span(t, "y")
	return { x0 = x0 - ax, x1 = x1 - ax, cy = look.H / 2 + (a0 + a1) / 2 - (y0 + y1) / 2 }
end

-- A verdict run out, the first paint has the key on its keycap and the count
-- beside it, where the press found them: nothing jumps and jumps back.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " has its key and its count back in place as a verdict ends"
	withTree(scenario, PAIR, function(ns)
		local look, _, r = plain(ns, scenario, style, "F")
		if not look or not bothOwed(ns, scenario) then return end
		rest(ns)
		-- The same face and the same one more, before the press and after the verdict.
		local entry = { name = "Anna Aim", short = "Anna", reason = "owed", class = "PRIEST", buff = ns.ResolveBuff(true) }
		local function stands()
			FT.settle()
			return placed(look, look.chipBox).x1, ns.Prompt.lib.fit.room[r.name]
		end
		face(ns, "Anna Aim", 1)
		local x, room = stands()
		if not look.keyText:IsShown() or look.countMode ~= "pair" then
			fail(scenario, "SKIPPED -- the key and the count do not stand side by side: " .. tostring(look.countMode))
			return
		end
		ns.Prompt:ShowOutcome("cast", ns.Prompt:PanelName())
		if look.keyText:IsShown() then fail(scenario, "SKIPPED -- the verdict leaves the key where it was") return end
		Mock.advance(1)
		ns.Prompt:Paint(entry, 1)
		local x2, room2 = stands()
		if not look.keyText:IsShown() then fail(scenario, "the first paint after the verdict has no letter on the keycap") end
		if look.countMode ~= "pair" or math.abs(x2 - x) > 0.5 then
			fail(scenario, ("the count ends at %.0f before the press and at %.0f after the verdict"):format(x, x2))
		end
		if math.abs(room2 - room) > 0.5 then
			fail(scenario, ("the name has %.0f before the press and %.0f after the verdict"):format(room, room2))
		end
	end)
end

-- With no key on the keycap's place, the words and the count have it.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " gives an empty keycap's place to the words"
	withTree(scenario, ANNA, function(ns)
		local look, _, r = plain(ns, scenario, style)
		if not look then return end
		local g = look.paintedArt.g
		local far = g.keyX + g.keyW / 2
		face(ns, "Anna Aim", 0)
		local room = ns.Prompt.lib.fit.room[r.name]
		if g.textX + room < far - 5 then
			fail(scenario, ("with no key bound the name ends at %.0f, the empty place at %.0f"):format(g.textX + room, far))
		end
		face(ns, "Anna Aim", 3)
		local box = placed(look, look.chipBox)
		local x, y = box.x1, box.cy
		if math.abs(x - far) > 1.5 or math.abs(y - g.keyY) > 1 then
			fail(scenario, ("the count ends at %.0f, %.0f, the empty place at %.0f, %.0f"):format(x, y, far, g.keyY))
		end
	end)
end

-- Why nothing happened is said whole, beside its mark or in its place. Letters
-- as wide as the prompt's own font draws them on average, not the mock's half of
-- their height. (`em`: wider ones, for a look whose room holds the longest of
-- them beside its mark.)
local function lettered(body, em)
	return function(ns)
		local was = FT.measure
		FT.measure = function(text, size) return #text * size * (em or 0.415) end
		local ok, err = pcall(body, ns)
		FT.measure = was
		if not ok then error(err, 0) end
	end
end
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " says why a buff was refused, whole"
	withTree(scenario, ANNA, lettered(function(ns)
		local look, _, r = plain(ns, scenario, style, "F")
		if not look then return end
		for _, why in ipairs({ "Out of range.", "Target needs to be in front of you.", "A more powerful spell is already active" }) do
			ns.Prompt:ShowOutcome("failed", "Anna Aim", why)
			-- And at the next scan under it.
			for _, when in ipairs({ "at once", "at the next scan" }) do
				if r.sub:GetText() ~= why then fail(scenario, ("%s: the line says %s"):format(when, tostring(r.sub:GetText()))) end
				local ok, w, room = whole(ns, r.sub)
				if not ok then fail(scenario, ("%s: \"%s\" is %s wide in %s"):format(when, why, tostring(w), tostring(room))) end
				local mark = look.glyph:IsShown()
				if why == "Out of range." and not mark then fail(scenario, when .. ": a short one has lost its mark") end
				if when == "at once" then
					Mock.advance(0.2)
					ns.addon:Tick()
				end
			end
			rest(ns)
			rest(ns)
		end
		-- The next one starts with its mark again.
		ns.Prompt:ShowOutcome("cast", "Anna Aim")
		if not look.glyph:IsShown() then fail(scenario, "the buff that lands next has no mark") end
	end, style == "forge" and 0.44 or nil))
end

-- A prompt too narrow for the keycap: its place is the name's, and nothing of
-- the key is left there.
for _, style in ipairs(TEN) do
	local scenario = "third-looks-class: " .. style .. " gives the name the keycap's place on a narrow prompt"
	withTree(scenario, ANNA, function(ns)
		local look, _, r = plain(ns, scenario, style, "F", function(p) p.width = 110 end)
		if not look then return end
		local g = look.paintedArt.g
		if look.paintedArt.keyFits then fail(scenario, "SKIPPED -- the keycap fits") return end
		face(ns, "Anna Aim", 0)
		if look.keyText:IsShown() then fail(scenario, "the key's letter is left without its keycap") end
		for _, t in ipairs(look.keyChip) do
			if t:IsShown() then fail(scenario, "an empty key's tag stands beside the name") break end
		end
		local far, ends = g.keyX + g.keyW / 2, g.textX + ns.Prompt.lib.fit.room[r.name]
		-- (Prompt keeps ten units of its own at the right of any line.)
		if ends < math.min(far - 5, look.W - 11) then fail(scenario, ("the name ends at %.0f, the keycap's place at %.0f"):format(ends, far)) end
	end)
end

-- The Warrior's keycap and its letter come and go together.
do
	local scenario = "third-looks-class: forge never shows an empty keycap"
	withTree(scenario, ANNA, function(ns)
		local seen = {}
		for _, key in ipairs({ "F", "CTRL-SHIFT-F" }) do
			local look = plain(ns, scenario, "forge", key, function(p) p.width = 170 end)
			if not look then return end
			for _, name in ipairs({ "Anna Aim", "Bartholomew Thistlewhisker the Elder" }) do
				face(ns, name, 0)
				local cap, letter = look.paintedArt.keycap:IsShown(), look.keyText:IsShown()
				seen[key .. name] = letter
				if cap ~= letter then
					fail(scenario, ("%s, %s: the keycap is %s, its letter %s"):format(key, name, cap and "there" or "away", letter and "there" or "away"))
				end
			end
		end
		if not seen["FBartholomew Thistlewhisker the Elder"] then fail(scenario, "a long name takes a letter off the keycap it has no use for") end
		if seen["CTRL-SHIFT-FBartholomew Thistlewhisker the Elder"] then
			fail(scenario, "SKIPPED -- a label too long for its keycap found room beside the long name")
		end
	end)
end

-- ------------------------------------------------------------------ 7
-- A refusal's flash is red to its end, whoever is next; the next buff that
-- lands is not.
for style, field in pairs({ archmage = "sparks", gearworks = "dialHot", lightbringer = "raysHot", warchief = "brandHot" }) do
	local scenario = "third-looks-class: " .. style .. " flashes red for a refusal, whoever is next"
	withTree(scenario, PAIR, function(ns)
		local look = dress(ns, scenario, style)
		if not look then return end
		owe(ns, "Anna Aim")
		tick(ns)
		rest(ns)
		rest(ns)
		local function red()
			local v = look[field]
			local c = (v[1] or v)._color or {}
			return (c[1] or 0) - (c[2] or 0) > 0.3 and (c[1] or 0) - (c[3] or 0) > 0.3, c
		end
		if red() then fail(scenario, "SKIPPED -- it is red with nothing refused") return end
		-- A passer-by is next, in a colour of their own.
		ns.owed["Anna Aim"] = nil
		ns.BlockPerson("Anna Aim")
		ns.Prompt:ShowOutcome("failed", "Anna Aim", "Out of range.")
		if playing(look.refusal) < 1 then fail(scenario, "SKIPPED -- a refusal flashes nothing") return end
		local ok, c = red()
		if not ok then fail(scenario, ("the refusal flashes in %.2f %.2f %.2f"):format(c[1] or 0, c[2] or 0, c[3] or 0)) end
		Mock.advance(0.1)
		ns.addon:Tick()
		if playing(look.refusal) > 0 and not red() then fail(scenario, "a scan under it takes the red away") end
		-- Pressed again at once: the prompt moves on in the middle of the flash,
		-- and the reason is painted that once.
		ns.Prompt:MovedOn({ name = "Brannoc Vale", short = "Brannoc", reason = "nearby" })
		if playing(look.refusal) < 1 then fail(scenario, "SKIPPED -- the flash was over already") return end
		rest(ns)
		rest(ns)
		ns.Prompt:ShowOutcome("cast", "Brannoc Vale")
		if red() then fail(scenario, "the buff that lands next flashes in the refusal's red") end
	end)
end

-- ------------------------------------------------------------------ 8
-- The list's marks stand on its plate, clear of the rim the plate is drawn
-- with: units from its edge to its ground.
for style, rim in pairs({ ebon = 4, frost = 5, lightbringer = function(h) return 14 / 128 * h end }) do
	for _, side in ipairs({ "under", "over" }) do
		local scenario = ("third-looks-class: %s keeps its list's marks off the frame (%s the prompt)"):format(style, side)
		withTree(scenario, PAIR, function(ns)
			Mock.promptCentreY = side == "over" and 120 or nil
			local look = dress(ns, scenario, style, function(p) p.showQueue, p.queueRows = true, 3 end)
			if not look then return end
			if not bothOwed(ns, scenario) then return end
			local rows = { { reason = "owed" }, { reason = "group" }, { reason = "nearby" } }
			look:PaintQueue(rows, 3, side == "over")
			local x0, y0, x1, y1
			for _, t in ipairs(look.listBody) do
				local a, b = FT.span(t, "x")
				local c, d = FT.span(t, "y")
				if a and c then
					c, d = math.min(c, d), math.max(c, d)
					x0, x1 = math.min(x0 or a, a), math.max(x1 or b, b)
					y0, y1 = math.min(y0 or c, c), math.max(y1 or d, d)
				end
			end
			if not x0 then fail(scenario, "SKIPPED -- the list has no plate") return end
			local edge = type(rim) == "function" and rim(y1 - y0) or rim
			for i = 1, 3 do
				local a = FT.span(look.beads[i], "x")
				local c, d = FT.span(look.beads[i], "y")
				c, d = math.min(c, d), math.max(c, d)
				if a < x0 + edge - 0.5 then
					fail(scenario, ("mark %d starts %.1f units in from the plate's edge, its rim is %.1f wide"):format(i, a - x0, edge))
				end
				if type(rim) == "function" and (d > y1 - edge + 1.5 or c < y0 + edge - 1.5) then
					fail(scenario, ("mark %d runs onto the plate's rim"):format(i))
				end
			end
		end)
	end
end

do
	local scenario = "third-looks-class: fel keeps its fire low behind the list's names"
	withTree(scenario, PAIR, function(ns)
		local look, _ = dress(ns, scenario, "fel", function(p) p.showQueue, p.queueRows = true, 3 end)
		if not look then return end
		if not bothOwed(ns, scenario) then return end
		local list, slab = look.listFlow._color or {}, look.flowTex._color or {}
		if not (slab[1] and slab[1] > 0) then fail(scenario, "SKIPPED -- no fire in the slab") return end
		if (list[1] or 1) > slab[1] * 0.45 then
			fail(scenario, ("the list's fire is drawn at %.2f, the slab's at %.2f"):format(list[1] or 1, slab[1]))
		end
	end)
end

-- ------------------------------------------------------------------ 9
-- Gearworks' two lines inside the painted window, at every height.
for _, height in ipairs({ 44, 58 }) do
	local scenario = ("third-looks-class: gearworks writes in its window, not on the brass (%d high)"):format(height)
	withTree(scenario, ANNA, function(ns)
		local look, p = dress(ns, scenario, "gearworks", function(p) p.width, p.height, p.fontSize = 220, height, 13 end)
		if not look then return end
		local g, mid = look.paintedArt.g, look.H / 2
		local top, foot = mid - look.nameY - p.fontSize / 2, mid - look.subY + look.sub / 2
		if top < g.wellTop - 0.1 then fail(scenario, ("the name starts at %.1f, the window at %.1f"):format(top, g.wellTop)) end
		if foot > g.wellBottom + 0.1 then fail(scenario, ("the reason ends at %.1f, the window at %.1f"):format(foot, g.wellBottom)) end
		if math.abs((top + foot) / 2 - g.textY) > 0.3 then
			fail(scenario, ("the two lines stand round %.1f, the window's middle is %.1f"):format((top + foot) / 2, g.textY))
		end
	end)
end

-- ------------------------------------------------------------------ 10
-- The Hunter's painted tag, whose well ends short of the paw print.

-- A first name and a surname are whole beside the key and the count, in
-- letters as wide as a display serif's.
do
	local scenario = "third-looks-class: leather writes a name with a surname whole in its painted well"
	withTree(scenario, ANNA, lettered(function(ns)
		local look, p, r = plain(ns, scenario, "leather", "F")
		if not look then return end
		for _, name in ipairs({ "Elowen Thistledown", "Friedrich Eichwald", "Magnhild Ravenhold" }) do
			for _, extra in ipairs({ 0, 2 }) do
				face(ns, name, extra)
				local ok, w, room = whole(ns, r.name)
				if not ok then fail(scenario, ("%s, %d more waiting: the name is %.0f wide in %.0f"):format(name, extra, w or 0, room or 0)) end
			end
		end
		-- A short one is still drawn larger than the size the player set.
		face(ns, "Anna", 0)
		local size = select(2, r.name:GetFont())
		if not (size > p.fontSize) then fail(scenario, "a short name is drawn at " .. tostring(size)) end
	end, 0.58))
end

-- The count has one place, on the paw print, whatever the name and the reason;
-- the paw's smoke and embers wait under it.
do
	local scenario = "third-looks-class: leather keeps its count on the paw print, off the words"
	withTree(scenario, ANNA, function(ns)
		for _, key in ipairs({ "", "F" }) do
			local look, _, r = plain(ns, scenario, "leather", key ~= "" and key or nil)
			if not look then return end
			local g = look.paintedArt.g
			local wellEnd = g.right - 1.595 * g.unit
			face(ns, "Anna", 0)
			if not (FT.visible(look.ember) and FT.visible(look.smoke)) then fail(scenario, "SKIPPED -- the paw print has no light of its own") return end
			for _, name in ipairs({ "Anna Aim", "Elowen Thistledown" }) do
				for _, extra in ipairs({ 2, 12, 112 }) do
					face(ns, name, extra)
					if not (r.count:IsShown() and r.count:GetText() == "+" .. extra) then
						fail(scenario, ("%s: the count says %s"):format(name, tostring(r.count:GetText())))
					end
					local box = placed(look, look.chipBox)
					if box.x0 < wellEnd or box.x1 > g.keyX - g.keyW / 2 then
						fail(scenario, ("%s, %d: the count's patch runs from %.0f to %.0f, the well ends at %.0f, the keycap starts at %.0f"):format(name,
							extra, box.x0, box.x1, wellEnd, g.keyX - g.keyW / 2))
					end
					if math.abs((box.x0 + box.x1) / 2 - (g.right - 1.237 * g.unit)) > 1 then
						fail(scenario, ("%s, %d: the count's patch stands at %.0f"):format(name, extra, (box.x0 + box.x1) / 2))
					end
				end
				if FT.visible(look.ember) or FT.visible(look.smoke) then fail(scenario, "the paw print smokes under the count") end
			end
		end
	end)
end

-- What came of a press, told apart at a glance; and the reason's ink after it.
do
	local scenario = "third-looks-class: leather writes each verdict in a colour of its own"
	withTree(scenario, ANNA, function(ns)
		local look, _, r = plain(ns, scenario, "leather")
		if not look then return end
		local function ink() local c = r.sub._textColor return { c[1], c[2], c[3] } end
		local reason = ink()
		local seen = {}
		for _, kind in ipairs({ "cast", "failed", "sent" }) do
			ns.Prompt:ShowOutcome(kind, "Anna Aim", "Out of range.")
			seen[kind] = ink()
			rest(ns)
			owe(ns, "Anna Aim")
			tick(ns)
			rest(ns)
			local back = ink()
			for i = 1, 3 do
				if math.abs(back[i] - reason[i]) > 0.02 then fail(scenario, "after " .. kind .. " the reason is not in its own ink") break end
			end
		end
		if not (seen.cast[2] > seen.cast[1] + 0.2) then fail(scenario, "a buff that landed is not green") end
		if not (seen.failed[1] > seen.failed[2] + 0.35) then fail(scenario, "a refusal is not red") end
		if seen.sent[1] < 0.7 or seen.sent[2] < 0.6 or seen.sent[3] > 0.6 then fail(scenario, "a cast nobody confirmed is not yellow") end
	end)
end

-- The key on the painted keycap is as clear in a fight as before it.
do
	local scenario = "third-looks-class: leather keeps the key's letter clear in a fight"
	withTree(scenario, ANNA, function(ns)
		local look, _, r = plain(ns, scenario, "leather", "F")
		if not look then return end
		look:Combat(true)
		if r.name:GetAlpha() > 0.9 then fail(scenario, "SKIPPED -- a fight dims no words") return end
		if look.keyText:GetAlpha() < 0.99 then fail(scenario, ("the letter is dimmed to %.2f"):format(look.keyText:GetAlpha())) end
	end)
end
