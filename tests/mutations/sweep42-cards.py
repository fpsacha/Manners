# Mutations for the combat cards after the forty-second sweep. Caught by
# tests/scenarios/sweep42-cards.lua; each puts one fault back.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
CARD = "Modules/Combat/MomentsCard.lua"
MOM = "Modules/Combat/Moments.lua"
OPT = "Modules/Combat/Options.lua"
PLACE = "Modules/Combat/Placement.lua"
P = "sweep42-cards: "
PIN = P + "the buff prompt dragged moves no card of a row with one card sized"
BESIDE = P + "two cards attached on adjoining sides of the buff prompt share no part of the screen"
KIND = P + "by kind of action a card that strips or steals a buff glows blue, as the options say"
RESET = P + "Reset position shows once a card was sized or attached, and says the sizes go back"
TURNS = P + "the bright copy of a frame that turns goes round with it"
LEAST = P + "a card stops shrinking with its shape kept, and the wheel stops and reads there"
SPACE = P + "Space between the cards shows in one spot once two actions are on"

mutate(MOM, "\t\tm.promptY = Round((tonumber(m.promptY) or at and tonumber(at[2]) or DefaultY(H)) - dy)\n",
       "\t\tm.promptY = Round((tonumber(m.promptY) or DefaultY(H)) - dy)\n",
       P + "a row with a sized card is pinned from the options' size", expect=PIN, script=S)

mutate(MOM, "\t\t\t\t\tat.x, at.y = AttachClear(at.x, at.y, w, h, side, held, screen)\n", "",
       P + "two attached cards share a corner", expect=BESIDE, script=S)
mutate(MOM, "\tlocal level = side == \"above\" or side == \"under\"\n\tlocal bestX,", "\tlocal level = side == \"right\" or side == \"left\"\n\tlocal bestX,",
       P + "an attached card slides away from the prompt's side", expect=BESIDE, script=S)

mutate(CARD, "\tif needs.removable or needs.stealable then return \"enemy_dispel\" end\n", "",
       P + "a card that strips a buff glows gold", expect=KIND, script=S)
mutate(CARD, "\t\tlocal kind = KIND_GLOW[Card.Kind(slot.row)] or \"gold\"\n",
       "\t\tlocal kind = KIND_GLOW[slot.row.category] or \"gold\"\n",
       P + "the glow goes by the category alone", expect=KIND, script=S)

mutate(OPT, "\t\t\tor next(type(m.sizes) == \"table\" and m.sizes or {}) ~= nil\n", "",
       P + "Reset position is hidden with a card sized", expect=RESET, script=S)
mutate(OPT, "\t\t\tor next(type(m.attach) == \"table\" and m.attach or {}) ~= nil\n", "",
       P + "Reset position is hidden with a card attached", expect=RESET, script=S)

mutate(CARD, "\t\tif not sq.light then slot.flareSpin:Play() end\n", "",
       P + "the bright copy stands still over a frame that turns", expect=TURNS, script=S)
mutate(CARD, "\t\tslot.flareTurn:SetDuration(sq.turn)\n", "",
       P + "the bright copy turns at another pace", expect=TURNS, script=S)
mutate(MOM, "\tif not (slot.spin and slot.spin:IsPlaying()) then slot.hover:Show() end\n", "\tslot.hover:Show()\n",
       P + "the still copy under the pointer shows over a frame that turns", expect=TURNS, script=S)

mutate(MOM, "\tlocal all = math.max(Least(p), percent / 100 * scale)\n", "\tlocal all = percent / 100 * scale\n",
       P + "a small card is squeezed", expect=LEAST, script=S)
mutate(MOM, "\treturn math.max(Moments.SizeFloor(), math.min(SIZE_MAX, own))\n", "\treturn math.max(SIZE_MIN, math.min(SIZE_MAX, own))\n",
       P + "the size reads under where the card stops", expect=LEAST, script=S)
mutate(MOM, "\tfactor = math.max(Moments.SizeFloor(), math.min(SIZE_MAX, math.floor(factor * 20 + 0.5) / 20))\n",
       "\tfactor = math.max(SIZE_MIN, math.min(SIZE_MAX, math.floor(factor * 20 + 0.5) / 20))\n",
       P + "a size is kept under where the card stops", expect=LEAST, script=S)
mutate(PLACE, "\t\tif slot and frame.mover then frame.mover.scaleMin = Moments.SizeFloor() end\n", "",
       P + "the slider's least is not read again", expect=LEAST, script=S)

mutate(OPT, "\t\thidden = function() return Off() or ns.db.profile.moments.layout == \"stack\" and (CountOn()) <= 1 end,\n",
       "\t\thidden = function() return Off() or ns.db.profile.moments.layout == \"stack\" end,\n",
       P + "the space is hidden in one spot", expect=SPACE, script=S)

mutate('Modules/Combat/Moments.lua',
       ('\telse\n\t\t-- No row stands: Pin has no place of it to keep (the default is above the prompt).\n\t\tMoments.rowAt = nil\n'),
       ('\telse\n\t\t-- No row stands: Pin has no place of it to keep (the default is above the prompt).\n'),
       'sweep42-cards: a row gone is still remembered where it stood',
       expect='sweep42-cards: after Reset position a drag of the buff prompt pins the row from where it stands', script=S)

mutate('Modules/Combat/MomentsCard.lua',
       ('\tif not row.glowKind then row.glowKind = KindByNeeds(row) end\n\treturn row.glowKind\n'),
       ('\treturn KindByNeeds(row)\n'),
       'sweep42-cards: a row\'s kind is worked out at every glow',
       expect='sweep42-cards: a row\'s kind is read once and kept', script=S)
