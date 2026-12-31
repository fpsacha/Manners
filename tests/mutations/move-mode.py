# Mutations for the move screen's coming and going (tests/scenarios/move-mode.lua).
# Each names the scenario that has to catch it.
#
# Run by selftest.py with mutate() in scope.

M, A, B = "Prompt/Move.lua", "Prompt/MoveArt.lua", "Prompt/MoveBar.lua"
P, G = "Modules/Combat/Placement.lua", "Modules/Combat/Groups.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, "move-mode: " + label, expect="move-mode: " + expect, script="runscenarios.py")


_CARDS = "dragging the buff prompt moves none of the combat cards"
_m(G, "		f:SetPoint(\"CENTER\", UIParent, \"CENTER\", p.x, p.y)\n", "		f:SetPoint(\"CENTER\", ns.Prompt.regions.button, \"CENTER\", p.x, p.y)\n", "the cards hang on the prompt itself", _CARDS)
_m(M, "		if held and held.piece.thing == THE_PROMPT and held.part == \"piece\" then THE_PROMPT.put(held.x, held.y) end\n", "", "a repaint takes the prompt from the hand", _CARDS)
_m(M, "	p.point, p.relPoint, p.x, p.y = \"CENTER\", \"CENTER\", x, y\n", "	p.point, p.relPoint = \"CENTER\", \"CENTER\"\n", "the prompt's drop is not kept", _CARDS)
_ALL = "everything Manners shows is in it at once, as in the game, with nothing armed"
_m("Prompt/Refresh.lua", "		if shown and moving then\n", "		if false then\n", "the prompt says Drag to move", _ALL)
_m(P, "	Moments.Pose(all, true)\n", "	Moments.Pose({}, false)\n", "the cards are not lit", _ALL)
_m(P, "		if f then f:SetShown(at ~= nil and at ~= false) end\n", "", "a fight button's picture outlives the move", _ALL)
_m("Modules/Combat/MomentsCard.lua", "		shot:SetTexture(sq.file)\n		shot:SetBlendMode", "		shot:Hide()\n		shot:SetBlendMode", "the fight face ignores Neon", _ALL)
_m(A, "		dim:SetAlpha(0)\n		dim:Hide()\n", "", "the game stays dimmed", _ALL)
_ONE = "the one mode is opened by every Move and Done brings the options back on that page"
_m(M, "	returnPage = back\n	return true\n", "	return true\n", "Done does not come back to the page it was begun on", _ONE)
_m("Options/Shared.lua", "ns.PromptMove.Begin(nil, look and \"prompt\" or nil)", "ns.PromptMove.Begin()", "from Look nothing is chosen", _ONE)
_FIGHT = "a fight in the middle of a drag keeps what the hand has, closes, and it comes back with its undo"
_m(M, "	if held then Drop(true) end\n", "	if held then LetGo() end\n", "what was held at the pull goes back", _FIGHT)
_m(M, "	if db and not Editing() then db.prompt.locked = true end\nend\n\n-- Up again", "end\n\n-- Up again", "a fight leaves the prompt unlocked", _FIGHT)
_m(M, "	if not after then return PromptMove.Sync() end\n", "	do return PromptMove.Sync() end\n", "it does not come back after the fight", _FIGHT)
_m(M, "	Mover.Open(HOST, after and after.steps)\n", "	Mover.Open(HOST)\n", "it comes back without its undo", _FIGHT)
_m(M, "	if PromptMove.Begin(false, was.steps.chosen) then returnPage = was.page end\n", "	PromptMove.Begin(false, was.steps.chosen)\n", "after a fight Done forgets the page", _FIGHT)
_m(M, "local function KeyDown(self, key)\n	if InCombatLockdown() then return end\n", "local function KeyDown(self, key)\n", "a key is taken in a fight", _FIGHT)
_AWAY = "a fight does not bring it back where the player went another way, nor speaks of it unasked"
_m(M, "	if ns.OptionsOpen and ns.OptionsOpen() then return end\n	after = was\n", "	after = was\n", "it comes back over the options window", _AWAY)
_m(M, "		Mover.ShowArt(false)\n		return\n	end\n	Mover.EndTry()\n", "		Mover.ShowArt(false)\n	end\n	Mover.EndTry()\n", "an ordinary pull speaks of moving", _AWAY)
_m(P, "		joined = true\n		Moments.Preview(true)\n", "		joined = true\n		if ns.db.profile.moments.nobody then Moments.Preview(true) end\n", "the fight buttons wait for a combat card",
   "with no combat card on, break free is in it, and a drop of the prompt keeps it up")
_m(M, "		returnPage = nil\n		if Mover.IsOpen(HOST) then Mover.Close(gently) end\n", "		if Mover.IsOpen(HOST) then Mover.Close(gently) end\n", "a stale page waits for the next Done",
   "a lock by any road but Done leaves no page to come back to")
_OUT = "a logout and the game's Edit Mode close it with everything kept"
_m("Prompt/Button.lua", "		if ns.PromptMove then ns.PromptMove.Leave() end\n", "", "it lies over the game's Edit Mode", _OUT)
_m("Queue.lua", "	if ns.PromptMove then ns.Guard(\"move screen at logout\", ns.PromptMove.Leave) end\n", "", "a logout leaves the prompt unlocked", _OUT)
_SETUP = "from the first setup there is the prompt alone, one sentence and Done"
_m(M, "		if not p.active() and not FromSetup() then", "		if not p.active() then", "the first setup's move has every card", _SETUP)
_m(B, "	if ns.PromptMove.FromSetup() then return { \"place\", \"done\" } end\n", "", "the first setup's bar has every tool", _SETUP)
