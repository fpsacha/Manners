-- The options window's examples (WidgetsPictures.lua): the picture beside a page's title, on
-- a card and on the first setup's steps, laid from the game's own icons by what is set.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree
local P = "menu-pictures: "

local function with(scenario, class, body, side)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	FT.install()
	local portraits, faction = {}, rawget(_G, "UnitFactionGroup")
	rawset(_G, "SetPortraitTexture", function(t, unit) t:SetTexture("portrait:" .. unit) portraits[#portraits + 1] = unit end)
	rawset(_G, "UnitFactionGroup", function() return side or "Alliance" end)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, portraits)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "SetPortraitTexture", nil)
	rawset(_G, "UnitFactionGroup", faction)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The files a picture shows, in the order they were laid, and the words on it.
local function files(pic)
	local out = {}
	for _, layer in ipairs({ "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }) do
		for _, t in ipairs(pic.kit.pool[layer]) do
			local file = t:IsShown() and t:GetTexture()
			if file then out[#out + 1] = tostring(file) end
		end
	end
	return out
end

local function count(pic, text)
	local n = 0
	for _, file in ipairs(files(pic)) do if file:find(text, 1, true) then n = n + 1 end end
	return n
end

local function words(pic)
	local out = {}
	for _, fs in ipairs(pic.kit.pool.words) do if fs:IsShown() then out[#out + 1] = fs:GetText() or "" end end
	return table.concat(out, " / ")
end

local NO = "LeaveItem"

do
	local scenario = P .. "every page and card names one there is, and none stays behind on a page without one"
	with(scenario, "MAGE", function(ns, UI)
		local layout = ns.WindowLayout
		for id, name in pairs(layout.scenes) do
			if not layout.pages[id] then fail(scenario, "a picture for no page: " .. id) end
			if not ns.WindowPictures.Has(name) then fail(scenario, id .. " asks for " .. name) end
			if ns.WindowPictures.IsCard(name) then fail(scenario, id .. " wears the card's picture " .. name .. " beside its title") end
		end
		for _, id in ipairs({ "people", "extras" }) do
			for _, sec in ipairs(layout.pages[id].sections) do
				for _, item in ipairs(sec.items) do
					for _, name in ipairs(type(item) == "table" and item.pictures or {}) do
						if not ns.WindowPictures.Has(name) then fail(scenario, id .. " has a card with " .. name) end
					end
				end
			end
		end
		for _, id in ipairs({ "people", "appearance", "achievements" }) do
			ns.OpenOptions("quiet")
			if not UI.view.scene:IsShown() then fail(scenario, "When I hold back has none") end
			ns.OpenOptions(id)
			if UI.page == id and UI.view.scene:IsShown() then fail(scenario, id .. " keeps the one of the page before") end
		end
	end)
end

do
	local scenario = P .. "When I hold back crosses out what is held back, as it is set"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("quiet")
		local pic = UI.view.scene
		if count(pic, NO) ~= 0 then fail(scenario, ("with no rule on: %d crosses"):format(count(pic, NO))) end
		ns.WindowBind.Commit(UI.Item("when.hideMounted"), true)
		ns.WindowBind.Commit(UI.Item("who.quietInTowns"), true)
		UI.Refresh()
		if count(pic, NO) ~= 2 then fail(scenario, ("with two rules on: %d crosses"):format(count(pic, NO))) end
	end)
end

do
	local scenario = P .. "Buffs I give turns the warrior down only while Intellect is for people with mana"
	with(scenario, "MAGE", function(ns, UI)
		local item = UI.Item("who.relevantOnly")
		if not item or UI.Hidden(item) then return end -- another client's Intellect is for everybody
		ns.WindowBind.Commit(item, true)
		ns.OpenOptions("who")
		if count(UI.view.scene, NO) ~= 1 then fail(scenario, "the warrior is given one") end
		ns.WindowBind.Commit(item, false)
		UI.Refresh()
		if count(UI.view.scene, NO) ~= 0 then fail(scenario, "with the rule off the warrior is still turned down") end
	end)
end

do
	local scenario = P .. "Words says what is said, and strikes it out in silence"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("click")
		local pic = UI.view.scene
		if count(pic, NO) ~= 1 then fail(scenario, "silent, nothing is struck out") end
		ns.WindowBind.Commit(UI.Item("click.thankEmote"), true)
		UI.Refresh()
		if words(pic) ~= "/thank" or count(pic, NO) ~= 0 then fail(scenario, "with the /thank on it says " .. words(pic)) end
		ns.WindowBind.Commit(UI.Item("click.enabled"), true)
		UI.Refresh()
		if not words(pic):find("Anna", 1, true) then fail(scenario, "with a line on it says " .. words(pic)) end
		-- The player's own line, not the set's.
		ns.db.profile.speech.presetChoice, ns.db.profile.speech.phrases = "custom", "\nWell met, {name}!\nAnother"
		UI.Refresh()
		if words(pic) ~= "Well met, Anna!" then fail(scenario, "with a line of my own it says " .. words(pic)) end
		local sp = ns.db.profile.speech
		sp.buffTags, sp.phrases = true, "[Other] Wrong.\n[" .. ns.BuffName(ns.ResolveBuff(true)) .. "] Hello, {class}."
		UI.Refresh()
		if words(pic) ~= "Hello, priest." then fail(scenario, "tagged bubble says " .. words(pic)) end
		sp.channel, sp.phrases = "WHISPER", "Hello my friend!"
		UI.Refresh()
		if words(pic) ~= "Hello my friend!" then fail(scenario, "whisper bubble says " .. words(pic)) end
		sp.phrases = "[Other] Wrong."
		UI.Refresh()
		if words(pic) ~= "..." then fail(scenario, "a mismatched line says " .. words(pic)) end
	end)
end

do
	local scenario = P .. "every piece shown has a file, whatever was drawn before it"
	with(scenario, "MAGE", function(ns, UI)
		local pic = ns.WindowPictures.New(CreateFrame("Frame", nil, UIParent))
		for round = 1, 2 do
			for _, name in ipairs({ "where", "click", "who", "friend", "party", "press", "services", "combat", "self", "quiet" }) do
				pic:Draw(name, 300)
				for _, layer in ipairs({ "BACKGROUND", "BORDER", "ARTWORK", "OVERLAY" }) do
					for _, t in ipairs(pic.kit.pool[layer]) do
						if t:IsShown() and not t:GetTexture() then
							fail(scenario, name .. " has a piece with no file, which the game does not draw")
							return
						end
					end
				end
				-- A bubble's string is free of its box in the next picture.
				if name == "who" then
					for _, fs in ipairs(pic.kit.pool.words) do
						if fs:IsShown() and (fs._height or 0) > 0 then fail(scenario, "round " .. round .. ": a name keeps the bubble's height") end
					end
				end
			end
		end
	end)
end

do
	local scenario = P .. "a class with no buff for others is not drawn giving one"
	with(scenario, "HUNTER", function(ns)
		if ns.caps.hasClassBuffs then return end -- another client's hunter has one
		local pic = ns.WindowPictures.New(CreateFrame("Frame", nil, UIParent))
		for _, name in ipairs({ "hero", "press" }) do
			pic:Draw(name, 300)
			if count(pic, "TemporaryPortrait") > 0 then fail(scenario, name .. " has somebody else in it") end
			if count(pic, "MagicalSentry") > 0 then fail(scenario, name .. " has a mage's buff in it") end
		end
	end)
end

do
	local scenario = P .. "a drag of the window's grip draws none of them again"
	with(scenario, "MAGE", function(ns, UI)
		for _, id in ipairs({ "quiet", "people", "extras" }) do
			ns.OpenOptions(id)
			local asked, real = 0, ns.WindowBind.Value
			ns.WindowBind.Value = function(...) asked = asked + 1 return real(...) end
			UI.frame:SetSize(1200, 760)
			UI.WIDTH, UI.HEIGHT = 1200, 760
			UI.Reflow()
			ns.WindowBind.Value = real
			if asked > 0 then fail(scenario, id .. " asks for " .. asked .. " values") end
		end
	end)
end

do
	local scenario = P .. "the face of the player is the player's own, and the people are of the same side"
	with(scenario, "MAGE", function(ns, UI, portraits)
		ns.OpenOptions("people")
		local card = UI.RowFor("who.owed").cards[1]
		if portraits[#portraits] ~= "player" or count(card.art, "portrait:player") ~= 1 then fail(scenario, "no portrait of the player on the card") end
		if count(card.art, "Female-Human") ~= 1 then fail(scenario, "Anna is not a human to the Alliance") end
	end)
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("people")
		local card = UI.RowFor("who.owed").cards[1]
		if count(card.art, "Female-Scourge") ~= 1 or count(card.art, "Human") ~= 0 then fail(scenario, "a human buffs a Horde player") end
	end, "Horde")
end

do
	local scenario = P .. "a card that is off loses its colours, and so does the head of a module that is"
	with(scenario, "MAGE", function(ns, UI)
		ns.db.profile.sources.group = true
		ns.OpenOptions("people")
		local row = UI.RowFor("who.group")
		local card = row.cards[2]
		local function grey()
			local n, all = 0, 0
			for _, t in ipairs(card.art.kit.pool.ARTWORK) do
				if t:IsShown() then all = all + 1 if t:IsDesaturated() then n = n + 1 end end
			end
			return n, all
		end
		local n = grey()
		if n > 1 then fail(scenario, n .. " pieces of a card that is on are grey") end -- the empty place alone
		card:GetScript("OnClick")(card)
		UI.Refresh()
		local now, all = grey()
		if now ~= all then fail(scenario, ("off, %d of its %d pieces are grey"):format(now, all)) end
	end)
end

do
	local scenario = P .. "a page's title and its line keep clear of the picture"
	for _, class in ipairs({ "MAGE", "HUNTER", "WARLOCK" }) do
		with(scenario, class, function(ns, UI)
			for id in pairs(ns.WindowLayout.scenes) do
				ns.OpenOptions(id)
				local pic = UI.view.scene
				if UI.page == id and pic and pic:IsShown() then
					local m = UI.Model(id)
					local x = pic.kit.left * pic.kit.k
					local start = 28 + (UI.WIDTH - UI.SIDEBAR - 13 - 2 * 28) - pic:GetWidth() + x
					for what, fs in pairs({ title = m.title, line = m.blurb }) do
						if 28 + fs:GetWidth() > start then
							fail(scenario, ("%s's %s runs to %d, the picture starts at %d (%s)"):format(id, what, 28 + fs:GetWidth(), start, class))
						end
					end
				end
			end
		end)
	end
end

do
	local scenario = P .. "drawn again and again, a picture makes nothing new"
	with(scenario, "MAGE", function(ns, UI)
		ns.OpenOptions("who")
		local pool = UI.view.scene.kit.pool
		for _ = 1, 3 do for id in pairs(ns.WindowLayout.scenes) do ns.OpenOptions(id) end end
		local before = 0
		for _, p in pairs(pool) do before = before + #p end
		for _ = 1, 5 do for id in pairs(ns.WindowLayout.scenes) do ns.OpenOptions(id) end end
		local after = 0
		for _, p in pairs(pool) do after = after + #p end
		if after ~= before then fail(scenario, ("%d pieces became %d"):format(before, after)) end
	end)
end

do
	local scenario = P .. "no picture is a file that is not there"
	with(scenario, "MAGE", function(ns, UI)
		local host = CreateFrame("Frame", nil, UIParent)
		local pic = ns.WindowPictures.New(host)
		for _, name in ipairs({ "friend", "party", "passer", "services", "achievements", "companion", "pets", "mirror", "ask", "silent",
			"thank", "polite", "character", "who", "quiet", "click", "self", "combat", "pet", "give", "play", "profiles", "hero", "press", "where" }) do
			if not ns.WindowPictures.Has(name) then fail(scenario, "no picture called " .. name) return end
			pic:Draw(name, 300)
			for _, file in ipairs(files(pic)) do
				local own = file:match("^Interface\\AddOns\\Manners\\(.+)$")
				if own then
					local f = io.open(dir .. "/" .. own:gsub("\\", "/") .. ".tga", "rb")
					if f then f:close() else fail(scenario, name .. " draws " .. own) end
				end
			end
		end
	end)
end
