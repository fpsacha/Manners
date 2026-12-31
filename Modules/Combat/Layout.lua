-- Manners: Combat -- the fight cards that are not actions of the page: break free, the cure
-- (one card or two), Mend Pet and the two wards. Each keeps its own file, its own secure
-- button, state driver and rules; where it stands, how big it is and what is drawn round
-- its icon are the cards' (Groups.lua), so it is a card like any other to the player.
--
-- A CARD, given to AddCard by the file that makes the button:
--   key        its name in the groups (moments.groups): "@breakfree", "@cure" ...
--   rank       how urgent, on the scale of Moments.Priority: the more urgent card is over
--              the other where two overlap
--   beside     the card it joins when it is new to the groups (the second cure, the second
--              ward); without it, the end of the first group
--   applies()  whether this character has it and its switch is on
--   button()   its secure button, nil until it is made
--   words()    every word it may come to say, but for a person's name
--   dress(frame, size, side, text)  its regions drawn anew, its word as CardWords.lua says it
--              (nil: no word); out of a fight only
--   level(n)   the button's level in the client's stack, with every frame of its own
--   face()     its icon, its name and its word, for the move and the options page
--   placed(at) after every card stands: what hangs round it (the cure's row of names)

local ns = assert(MannersAPI:ModuleContext("combat"), "Manners module API is missing")

local Layout = {}
ns.CombatLayout = Layout

local cards = {}

function Layout.AddCard(card)
	cards[#cards + 1] = card
	cards[card.key] = card
end
function Layout.Cards() return cards end
function Layout.Card(key) return cards[key] end

-- One of them was switched on or off, or made: every card put again. Out of a fight only.
function Layout.Put()
	if ns.Moments and ns.Moments.Place then ns.Guard("fight cards", ns.Moments.Place) end
end

-- A button can fade under a stationary pointer. A late mouse exit can
-- arrive after a different button has already taken the tooltip.
function Layout.HideTip(button)
	local tip = _G.GameTooltip
	if tip and tip:IsOwned(button) then tip:Hide() end
end

-- What such a card draws, all of it regions of the button, which take its alpha: at rest
-- nothing of it is seen. `key`, small in the corner: the key it is bound to.
function Layout.Face(button)
	local look = { owner = button, art = ns.MomentCard.Art(button) }
	look.icon = look.art.icon
	look.word = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	look.word:SetText("")
	look.key = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	look.key:SetPoint("TOPRIGHT", look.icon, "TOPRIGHT", -2, -2)
	look.key:SetText("")
	return look
end

-- Its word, as the cards have measured it; anything else, a person's name, whole or not at
-- all: `other` stands in for one with no room (its tooltip has the name). Regions alone, so
-- a fight allows it.
function Layout.Say(look, what, other)
	local text = look.text
	look.says, look.other = what, other
	look.word:SetText(text and text.said[what] or what)
	if not (text and other) or text.said[what] or text.room == math.huge then return end
	local wide = ns.CardWords.Now(look.word)
	if not wide or wide > text.room then look.word:SetText(text.said[other] or other) end
end

-- Its picture, and its word by it. Out of a fight only, and only when something of it changed.
function Layout.Dress(look, frame, size, side, text)
	local Card = ns.MomentCard
	local sig = table.concat({ frame, size, tostring(side), text and text.key or "", text and text.dx or 0, Card.Font() }, ":")
	if look.dressed == sig then return end
	look.dressed = sig
	Card.Picture(look.art, frame, size)
	look.text = text
	look.word:SetShown(side ~= nil)
	if side then ns.CardWords.Dress(look.word, look.owner, side, text) end
	Layout.Say(look, look.says or "", look.other)
end
