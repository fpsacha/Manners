-- Manners -- options window: the cards of Words. Each is a card with what is said for its
-- picture: a bubble in the chat's own colour, and under it the faces of those who get it.
-- `Pictures.Speech` draws one; what is in the bubble is read off the settings as they are
-- (W.READS, by the card's setting): the emote in use, the line set chosen, never words of the
-- window's own.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local KIND = W.KIND
local Pictures = ns.WindowPictures

local function Bind() return ns.WindowBind end

-- What the client writes in chat when an emote is made at somebody, seen by the people near:
-- EmotesTextData (wago.tools, WoW Forever 1.60.1.71619; Italian, which it lacks, from retail
-- 12.1.7.71586; read 31 December 2026), by the tokens of ns.THANK_EMOTES.
local EMOTES = {
	THANK = L["{me} thanks {name}."],
	CHEER = L["{me} cheers at {name}!"],
	BOW = L["{me} bows before {name}."],
	CLAP = L["{me} claps excitedly for {name}."],
	SALUTE = L["{me} salutes {name} with respect."],
	WAVE = L["{me} waves at {name}."],
	NOD = L["{me} nods at {name}."],
	SMILE = L["{me} smiles at {name}."],
	APPLAUD = L["{me} applauds at {name}. Bravo!"],
	BLUSH = L["{me} blushes at {name}."],
	CURTSEY = L["{me} curtsies before {name}."],
	FLEX = L["{me} flexes at {name}. Oooooh so strong!"],
	GREET = L["{me} greets {name} warmly."],
	GRIN = L["{me} grins wickedly at {name}."],
	HAIL = L["{me} hails {name}."],
	HAPPY = L["{me} is very happy with {name}!"],
	HIGHFIVE = L["{me} gives {name} a high five!"],
	HUG = L["{me} hugs {name}."],
	KISS = L["{me} blows {name} a kiss."],
	KNEEL = L["{me} kneels before {name}."],
	LOVE = L["{me} loves {name}."],
	PRAISE = L["{me} lavishes praise upon {name}."],
	PROUD = L["{me} is proud of {name}."],
	WELCOME = L["{me} welcomes {name}."],
	MOO = L["{me} moos at {name}. Mooooooooooo."],
}

-- The chat's own colours.
local COLOUR = { SAY = { 1, 1, 1, 1 }, EMOTE = { 1, 0.565, 0.302, 1 }, WHISPER = { 1, 0.55, 1, 1 }, PARTY = { 0.72, 0.72, 1, 1 },
	RAID = { 1, 0.565, 0.18, 1 }, YELL = { 1, 0.42, 0.42, 1 } }
-- Who hears it.
local NEAR = { "anna", "wren", "tomas" }

local function Emote(token)
	return ns.Swap(ns.Swap(EMOTES[token] or EMOTES.THANK, "{me}", Pictures.MyName()), "{name}", "Anna")
end
Pictures.Emote, Pictures.SPOKEN, Pictures.NEAR = Emote, COLOUR, NEAR

W.READS["click.thankEmote"] = function(card)
	card.text, card.colour, card.faces = Emote(ns.db.profile.prompt.thankEmoteToken), COLOUR.EMOTE, NEAR
end
W.READS["click.thankWhisper"] = function(card)
	card.text, card.colour, card.faces = Pictures.Thanks("Tomas"), COLOUR.WHISPER, { "tomas" }
end

---------------------------------------------------------------------------
-- out loud, or whispered: the two cards of click.channel
---------------------------------------------------------------------------

-- Who reads each of the ways out loud.
local HEARD = { SAY = L["Everybody near."], EMOTE = L["Everybody near."], YELL = L["Everybody near."],
	PARTY = L["Your party."], RAID = L["Your raid."] }
-- The way it was said out loud last, while it is whispered.
local loud = "SAY"

local function Channel(row)
	local now = Bind().Value(row.item)
	if HEARD[now] then loud = now end
	return now
end

local function Choose(row, key)
	if W.Off(row) or Bind().Value(row.item) == key then return end
	W.Apply(row, key)
end

KIND.voice = {
	Build = function(row)
		local aloud = W.PictureCard(row.frame, "speech", false, function() Choose(row, loud) end)
		local whispered = W.PictureCard(row.frame, "speech", false, function() Choose(row, "WHISPER") end)
		-- The rest of the ways, in a small field on the card: the whisper has the other one.
		local field = W.Build("select", aloud, row.item)
		field.parentRow, field.leave = row, "WHISPER"
		field.frame:Hide()
		field.field:SetParent(aloud)
		field.field:SetFrameLevel(aloud:GetFrameLevel() + 3)
		aloud.side, row.pick = field.field, field
		row.cards = { aloud, whispered }
	end,
	Refresh = function(row)
		local now, off = Channel(row), W.Off(row)
		local field, line = row.pick, Pictures.Said()
		field.stands = loud
		field:Refresh()
		field.field:SetSize(math.max(73, math.ceil(W.Measure(field.value)) + 36), W.FIELD_H)
		local aloud, whispered = row.cards[1], row.cards[2]
		aloud.text = loud == "EMOTE" and Pictures.MyName() .. " " .. line or line
		aloud.colour, aloud.faces = COLOUR[loud], NEAR
		whispered.text, whispered.colour, whispered.faces = line, COLOUR.WHISPER, { "anna" }
		aloud:Say(L["Out loud"], HEARD[loud])
		whispered:Say(L["Whispered"], L["Only %s reads it."]:format("Anna"))
		aloud:Look(now ~= "WHISPER" and not off, off)
		whispered:Look(now == "WHISPER" and not off, off)
	end,
	Layout = function(row, width) return W.LayCards(row, row.cards, width) end,
	Most = function() return 248 end,
	-- The one that is chosen is the setting.
	Part = function(row) return row.cards[Bind().Value(row.item) == "WHISPER" and 2 or 1], 0 end,
}
