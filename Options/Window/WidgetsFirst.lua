-- Manners -- options window: a new profile's three questions, on the first Home there is
-- (Options/Start.lua, Quick.Asking): who gets your buff, what you say, and which key returns the
-- favour. The picks wait in Quick.first until Start using Manners writes them; the key alone is
-- the game's own and is set as it is pressed.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local function Bind() return ns.WindowBind end
local function UI() return ns.WindowUI end
local function Quick() return ns.QuickSetup end

-- Between two cards; as high as they are at least and at most.
local GAP, LEAST, MOST = 13, 150, 202

local function CardWidth(width) return math.floor((width - 2 * GAP) / 3) end

local function Row(cards, width, high)
	local w = CardWidth(width)
	for i, card in ipairs(cards) do card:Lay((i - 1) * (w + GAP), w, high) end
	return high
end

-- Three cards with a switch each, all of which may be on.
local WHO = {
	{ kind = "owed", art = "giveback", name = L["People who buff me"], says = L["You buff them back."] },
	{ kind = "group", art = "four", name = L["My party and raid"], says = L["Whoever is missing your buff."] },
	{ kind = "strangers", art = "three", name = L["Passers-by"], says = L["Players near me, not in my group."] },
}

KIND.firstwho = {
	Build = function(row)
		row.cards = {}
		for i, one in ipairs(WHO) do
			local card = W.PictureCard(row.frame, one.art, true, function()
				Quick().SetFirstSource(one.kind, not Quick().FirstSource(one.kind))
				UI().Refresh()
			end)
			card:Say(one.name, one.says)
			card.kind = one.kind
			row.cards[i] = card
		end
	end,
	Refresh = function(row)
		row.shown = {}
		for _, card in ipairs(row.cards) do
			-- A shout reaches no passer-by.
			local here = not (card.kind == "strangers" and ns.OnlyReachesGroup())
			card:SetShown(here)
			if here then
				row.shown[#row.shown + 1] = card
				card:Look(Quick().FirstSource(card.kind))
			end
		end
	end,
	Layout = function(row, width) return Row(row.shown, width, row.fill or LEAST) end,
	Most = function() return MOST end,
	Natural = function() return 480 end,
}

-- Three to choose one from; the rest of the choices are on Words.
local SAYS = {
	silent = { art = "nothing", name = L["Say nothing"], says = L["Your buff is all they get."] },
	thank = { art = "emote", name = L["Only an emote"], says = L["/thank, when somebody buffs you."] },
	polite = { art = "aloud", name = L["A polite line"], says = L["Said aloud, as you buff them back."] },
}

KIND.firstvoice = {
	Build = function(row)
		row.cards = {}
		for _, entry in ipairs(Quick().VoiceList()) do
			local one = SAYS[entry.key]
			if one then
				local card = W.PictureCard(row.frame, one.art, false, function()
					Quick().SetFirstPick(Quick().VOICE, entry.key)
					UI().Refresh()
				end)
				card:Say(one.name, one.says)
				card.key = entry.key
				row.cards[#row.cards + 1] = card
			end
		end
	end,
	Refresh = function(row)
		local pick = Quick().FirstPick(Quick().VOICE)
		for _, card in ipairs(row.cards) do card:Look(card.key == pick) end
	end,
	Layout = function(row, width) return Row(row.cards, width, row.fill or LEAST) end,
	Most = function() return MOST end,
	Natural = function() return 480 end,
}

KIND.firstkey = {
	Build = function(row)
		local f = row.frame
		local item = Bind().Item("general.bindKey", {}, row.ctx)
		if item then
			row.key = W.Build("keybinding", f, item)
			row.key.frame:Hide()
			local b = row.key.button
			b:SetParent(f)
			b.text:ClearAllPoints()
			b.text:SetPoint("BOTTOM", b, "CENTER", 0, -2)
			b.round = W.Plate(b, "Line", "BORDER", 0)
			b.round:Tint(T.gold, 0.45)
			b.also = W.Text(b, T.fonts.small, T.hint)
			b.also:SetPoint("TOP", b, "CENTER", 0, -8)
			W.HoverPlate(b, 0.04)
		end
		row.says = W.Wrapping(W.Text(f, T.fonts.label, T.ink))
		row.says:SetText(L["One key, and you never look for a nameplate again."])
		row.later = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
		row.later:SetText(L["You can set it later, on Home."])
		-- The two settings themselves, whose words here say what comes of them.
		local function Runs(sub) return function() if sub then Bind().Run(sub) end end end
		row.start = W.Button(f, L["Start using Manners"], Runs(row.item.subs and row.item.subs[1] or Bind().Item("general.firstDone", {}, row.ctx)))
		row.start.primary = true
		row.start.label:SetFont(W.FontPath(), 15, "")
		W.ButtonLook(row.start)
		row.skip = UI().Words(f, L["Skip"], T.gold, Runs(Bind().Item("general.firstSkip", {}, row.ctx)))
	end,
	Refresh = function(row)
		local key = row.key
		if not key then return end
		key:Refresh()
		row.keyed = not Bind().Hidden(key.item)
		key.button:SetShown(row.keyed)
	end,
	Layout = function(row, width)
		local w, high = CardWidth(width), UI().Measures().hero.button > 32 and 110 or 88
		if row.keyed then
			local b, set = row.key.button, ns.OptionsPage.KeyShown()
			local waits = W.Capturing() == row.key
			b.text:SetText(waits and L["Press a key..."] or set or L["Click, then press a key"])
			b.text:SetFont(W.FontPath(), 20, "")
			W.TextColour(b.text, row.key.off and T.dim or set and not waits and T.ink or T.gold)
			if W.Measure(b.text) > w - 24 then b.text:SetFont(W.FontPath(), 16, "") end
			b.also:SetText(set and not waits and L["Click to choose another."] or L["A mouse button will do too."])
			b:SetSize(w, high)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		end
		W.ButtonLabel(row.start, L["Start using Manners"], high > 100 and 50 or 40)
		row.start:SetWidth(row.start:GetWidth() + 14)
		row.start:ClearAllPoints()
		row.start:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -high / 2)
		row.skip:ClearAllPoints()
		row.skip:SetPoint("RIGHT", row.start, "LEFT", -22, 0)
		local x = row.keyed and w + GAP + 13 or 0
		local room = width - x - row.start:GetWidth() - 22 - row.skip:GetWidth() - 20
		row.says:SetWidth(math.min(room, 290))
		row.later:SetWidth(math.min(room, 290))
		local words = math.ceil(W.TextHeight(row.says)) + 3 + math.ceil(W.TextHeight(row.later))
		row.says:ClearAllPoints()
		row.says:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -math.max(0, math.floor((high - words) / 2)))
		row.later:ClearAllPoints()
		row.later:SetPoint("TOPLEFT", row.says, "BOTTOMLEFT", 0, -3)
		return math.max(high, words)
	end,
	Natural = function() return 480 end,
}
