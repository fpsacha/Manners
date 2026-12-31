-- Manners -- the prompt's repaint, which every scan ends in, and the preview.

local _, ns = ...
local L = ns.L
local Prompt = ns.Prompt
local S, R, lib = Prompt.state, Prompt.regions, Prompt.lib
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime
local HideQueue, Substitute, SetLine, ShowChip = lib.HideQueue, lib.Substitute, lib.SetLine, lib.ShowChip
local ClearHold, LightFuse, NoteVerdicts, Retired = lib.ClearHold, lib.LightFuse, lib.NoteVerdicts, lib.Retired
local CursorHolds, ArmingForFight, EMPTY_FUSE_SECONDS = lib.CursorHolds, lib.ArmingForFight, lib.EMPTY_FUSE_SECONDS
local FullEffects, OutroAlpha, EntryIcon = lib.FullEffects, lib.OutroAlpha, lib.EntryIcon
local RemainingText = lib.RemainingText
local ForFight = lib.ForFight

-- Who was last painted on the panel, by name, and why they were on it.
local lastTop, lastTopReason
-- The newest favour stamp a repaint has seen, and how old a favour can be and
-- still count as just done; one first seen late is not news.
local seenDebtAt
local ARRIVAL_SECONDS = 3

-- The floor between two sounds. Without it the sound is tied to the name
-- changing, and the name changing is exactly what churns.
local SOUND_FLOOR_SECONDS = 3
local lastSoundAt

-- Whether this client has a picture of its own for a spell nobody here has learned: for one
-- its data lacks it answers with the red question mark (Aspect of the Falcon on Forever).
local QUESTION = 134400
local function Pictured(spell)
	local id = spell.ranks and spell.ranks[1]
	local icon = id and ns.plain(ns.safecall(C_Spell and C_Spell.GetSpellTexture or _G.GetSpellTexture, id))
	return icon ~= nil and icon ~= QUESTION and not tostring(icon):lower():find("questionmark", 1, true)
end

-- The spell a sample shows, and why it would be up: the one you would give; for
-- somebody with none, his own (a hunter's aspect); before anything is learned,
-- the first his class will; for a class with none at all (a rogue who asks
-- people for theirs), one to ask for, or one of its own. Home's card shows the same
-- (Options/Shared.lua).
function ns.SampleBuff()
	local buff = ns.ResolveBuff(true)
	if buff then return buff, "owed" end
	for _, family in ipairs(ns.KnownOwnFamilies()) do
		if not ns.ItemFamily(family) then
			for _, spell in ipairs(family.spells) do
				if ns.OwnSpellKnown(spell) then return spell, "self" end
			end
		end
	end
	local first = (ns.GetClassBuffs(ns.caps.class) or {})[1]
	if first then return first, "owed" end
	-- Asking for one, where that is on (Ask.lua; without Flavour.lua there is none to show).
	if ns.Ask and ns.Ask.Sample and ns.AskLive and ns.AskLive() then return ns.Ask.Sample(), "ask" end
	-- Else the first of its own it will learn, or, with only things from the bags, the first
	-- of those: never somebody who buffed it, which would ask for a buff it has not got.
	local bagged
	for _, family in ipairs(ns.GetOwnFamilies(ns.caps.class) or {}) do
		for _, spell in ipairs(not ns.ItemFamily(family) and not family.tracking and family.spells or {}) do
			if not spell.neverAuto and Pictured(spell) then return spell, "self" end
		end
		if not ns.ItemFamily(family) and not family.tracking and family.spells[1] then return family.spells[1], "self" end
		if not family.tracking then bagged = bagged or family.spells[1] end
	end
	if bagged then return bagged, "self" end
	return ns.Ask and ns.Ask.Sample and ns.Ask.Sample() or nil, "nearby"
end

local function TestEntry()
	local buff, reason = ns.SampleBuff()
	-- The first setup shows the same made-up person on every page, this one too.
	local anna = ns.FirstSetup and ns.FirstSetup.Placing()
	return {
		name = "Preview",
		short = anna and (reason == "self" and ns.plain(UnitName("player")) or "Anna Aim") or "|cffffd100" .. L["PREVIEW"] .. "|r",
		class = "PRIEST",
		reason = reason,
		ask = reason == "ask" or nil,
		buff = buff,
		known = false,
	}
end

-- Who stands on it in the move screen: a name anybody knows.
local function MovedEntry()
	local entry = TestEntry()
	if entry.reason ~= "self" then entry.short = ns.PromptMove.FromSetup() and "Anna Aim" or "Arthas" end
	return entry
end

local TEST_SECONDS = 20

-- `line` is the whole chat line for a preview that ended on its own, written
-- where the reason is known so each reason is one sentence to translate.
-- `quiet` ends it without one, for a caller that says what happened itself:
-- unlocking, where "Drag to move" replaces the mock-up on the panel. One that
-- began without a line (ToggleTest) ends without one too.
function Prompt:ExitTest(line, quiet)
	if not S.testMode then return end
	quiet = quiet or S.testQuiet
	S.testMode, S.testExpiry = false, nil
	self:ApplyTarget(nil)
	if not quiet then ns.addon:Print(line or L["preview off."]) end
	-- Every way a preview ends comes through here, so this tells an open
	-- options page that its button reads "Preview" again.
	if ns.RepaintOptions then ns.RepaintOptions() end
end

-- Read by the options page to label its button.
function Prompt:InTest()
	return S.testMode == true
end

-- `quiet` for a preview nobody typed for: the options window's own, the
-- greeting's, and Home's button, which reads "Hide preview" while one is up.
function Prompt:ToggleTest(quiet)
	if S.testMode then
		S.testQuiet = quiet
		self:ExitTest()
		self:Refresh()
		return
	end
	-- Time-limited, because a preview left on looks like a working prompt; the
	-- clock stops while the options window is open. Not in a fight: the panel
	-- cannot be put up, and an armed macro would still cast under "PREVIEW".
	if InCombatLockdown() then
		ns.addon:Print(L["|cffff8080not during a fight|r -- the preview can be shown once it ends."])
		return
	end
	-- Refresh stands a mock-up aside when somebody real is waiting, so ask
	-- first, with Refresh's own test word for word, rather than start a preview
	-- that would end on its first pass. The options window holds one up anyway.
	local db = ns.db and ns.db.profile
	-- Except while snoozed: nobody real is on a snoozed prompt, so a preview
	-- there stands in front of nobody. Refresh makes the same exception.
	if db and db.enabled and db.prompt.locked and not InCombatLockdown()
		and not ns.SnoozeLeft() and not (ns.OptionsOpen and ns.OptionsOpen()) and not (ns.FirstSetup and ns.FirstSetup.Placing())
		and #ns.BuildQueue() > 0 then
		ns.addon:Print(L["somebody real is on the prompt, so there is nothing to preview -- open |cffffd100/manners|r to style it; a preview holds while that window is open."])
		return
	end
	S.testMode, S.testQuiet = true, quiet
	S.testExpiry = GetTime() + TEST_SECONDS
	self:ApplyTarget(nil)
	self:Refresh()
	-- Should Refresh stand it aside after all, it has said so itself, and
	-- repainted on the way out.
	if not S.testMode then return end
	-- The options page's button now has to read "Stop preview"; see ExitTest.
	if ns.RepaintOptions then ns.RepaintOptions() end
	if quiet then return end
	ns.addon:Print(L["preview on -- it stays while the options window is open, then %ds longer. Click it, or type |cffffd100/manners test|r, to put it away."]
		:format(TEST_SECONDS))
end

-- Show and Hide are protected, and in combat the client refuses both silently.
-- `false` means the panel stayed where the fight found it.
local function SetPanelShown(want)
	if InCombatLockdown() then return false end
	if want then R.button:Show() else R.button:Hide() end
	return true
end

-- The outro belongs to one branch (an outcome over an empty queue); every
-- other repaint cancels it and brings the panel back from where it had got.
function Prompt:Refresh()
	if not R.button or not ns.db then return end
	self.outroWanted = nil
	local fadedTo = OutroAlpha()
	self:RefreshPanel()
	if not self.outroWanted then self:ComeBack(fadedTo) end
	-- Last, over everything the repaint changed: the bar macro follows the
	-- panel's words and whether it is up, not only the button (Clicks.lua,
	-- click macro). Nothing is asked of the client while nothing changed.
	ns.SyncMacroBody()
end

-- Listing somebody repaints the prompt at once, whatever the route, so the
-- macro is not left armed at them until the next scan. Core loads first.
do
	local putOnNeverList = ns.PutOnNeverList
	if putOnNeverList then
		ns.PutOnNeverList = function(name, typed)
			local listed = putOnNeverList(name, typed)
			if listed then ns.Guard("never repaint", Prompt.Refresh, Prompt) end
			return listed
		end
	end
end

-- Who else in the queue one press on `top` lands on (a shout; on Mists and
-- retail any buff on a group member), as [name] = true, or nil: they are not
-- listed or counted, since no press of theirs comes. Kept on the entry as
-- `covers`, whatever it is on the prompt for, so that Home and the launcher count
-- as the prompt does (Options/Shared.lua, Options/Launcher.lua).
-- Only the person a press is aimed at was named, and three more counted behind
-- them. So a group's reminder says the group: kept on the entry as `wide`, in a
-- group cast's own terms (GroupBuffs.lua: missing, low, label,
-- members), and the group named in the person's place, unless they are on the
-- prompt for a reason of their own (they buffed you, they are your target).
-- Counted are the ones read as missing it or running out, as the line says; with
-- nothing read of the one aimed at, the prompt goes on naming them. A buff of your
-- class alone: not a resurrection, a cure or a favour, which are for one person.
function Prompt:MarkWide(top, queue)
	top.covers = nil
	if top.wide then top.wide, top.display = nil, nil end
	if not (top.buff and ns.LandsOnParty(top) and ns.FindBuff(ns.caps.class, top.buff.key)) then return nil end
	local covers, names, missing, low = nil, {}, 0, 0
	local function Count(entry)
		if RemainingText(entry.remaining) then
			low = low + 1
		elseif entry.known == false then
			missing = missing + 1
		end
	end
	for _, entry in ipairs(queue or {}) do
		if entry.name ~= top.name and entry.inGroup and not entry.groupCast
			and entry.reason ~= "self" and entry.ranged ~= false
			and entry.buff and entry.buff.key == top.buff.key then
			covers = covers or {}
			covers[entry.name] = true
			names[#names + 1] = entry.name
			Count(entry)
		end
	end
	top.covers = covers
	if top.reason ~= "group" or not (covers or top.buff.selfCast) then return covers end
	if top.known ~= false and not RemainingText(top.remaining) then return covers end
	Count(top)
	local inRaid = ns.plain(IsInRaid and IsInRaid()) == true
	top.wide = { members = names, missing = missing, low = low,
		label = not inRaid and L["your party"] or ns.PARTY_IS_SUBGROUP and L["your group"] or L["your raid"] }
	top.display = not inRaid and L["Your party"] or ns.PARTY_IS_SUBGROUP and L["Your group"] or L["Your raid"]
	return covers
end

function Prompt:RefreshPanel()
	local db = ns.db.profile
	if not db then return end
	local p = db.prompt

	local now = GetTime()

	-- The combat dim comes off here, above every early return: it means "the
	-- button cannot be pointed at anybody new", which is true exactly while the
	-- lockdown is.
	if not InCombatLockdown() then self:SetCombatHold(false) end

	-- Switched off by any road while things are being moved: the move goes too, for a
	-- class with no prompt of its own as well (its fight buttons are in the move).
	if not db.enabled and ns.PromptMove then ns.PromptMove.Off() end

	-- Nothing to cast on anybody, yourself included: a hunter with an aspect
	-- learned has a prompt, for his own. In the move screen it stands there all the same.
	local moving = ns.PromptMove and ns.PromptMove.Active()
	if not ns.CanCastAnything() and not S.testMode and not moving then
		-- Disarmed like every branch that hides the panel: a probe that
		-- answered nothing for a moment (a client still loading spell data)
		-- left the last person's macro on the binding, and a fight froze it.
		-- Ahead of the off and snooze branches, so they never got to.
		self:ApplyTarget(nil)
		self:StopAttention()
		HideQueue()
		lastTop = nil
		ClearHold()
		-- SPELLS_CHANGED can land mid-fight, and the panel cannot come down
		-- then.
		if not SetPanelShown(false) then
			self:PaintHeldInert(L["it goes after this fight"])
		end
		return
	end

	-- A preview gives way at the pull, options window open or not: the fight
	-- keeps what this pass leaves, and that was a mock-up with nothing on the
	-- button, over people who were waiting.
	if S.testMode and ArmingForFight() then self:ExitTest(nil, true) end

	if S.testMode then
		-- While the options window is open the clock is pushed on and somebody
		-- real does not end it, so the prompt can be styled in a city.
		local styling = ns.OptionsOpen and ns.OptionsOpen() or ns.FirstSetup and ns.FirstSetup.Placing()
		if styling then
			S.testExpiry = now + TEST_SECONDS
		elseif S.testExpiry and now > S.testExpiry then
			self:ExitTest(L["preview off -- timed out."])
		elseif db.enabled and p.locked and not InCombatLockdown() and not ns.SnoozeLeft(now)
			and #ns.BuildQueue() > 0 then
			-- Somebody real is waiting. Never let a mock-up stand in front of
			-- an actual person who just buffed you.
			self:ExitTest(L["preview off -- somebody real turned up."])
		end
	end

	if S.testMode then
		-- Preview is a disarm, asked again on every pass: one started in combat
		-- could only clear `current`, and the first pass after the fight must
		-- clear the macro for real.
		self:ApplyTarget(nil)
		-- A preview started in a fight paints on whatever the fight left: a
		-- hidden panel stays hidden until it ends. Everything below is art and
		-- runs anyway.
		if not R.button:IsShown() and SetPanelShown(true) then
			self:PlayIntro()
		end
		-- Mock rows with mock reasons, since the reason bar is being styled
		-- too. The count covers every row listed, as a real one does: each
		-- row below is somebody else waiting.
		local mock, reasons = {}, { "owed", "group", "nearby", "nearby", "nearby" }
		local test = TestEntry()
		-- Nobody real in a mock row, so none of it can be pressed (no entry);
		-- the icon is drawn as a real row's would be.
		local icon = p.showIcon and EntryIcon(test) or nil
		for i = 1, (p.showQueue and p.queueRows or 0) do
			mock[i] = { text = L["Someone %d"]:format(i), reason = reasons[i], icon = icon }
		end
		self:Paint(test, ns.FirstSetup and ns.FirstSetup.Placing() and 0 or math.max(2, #mock))
		self:StartAttention(false)
		-- Never in a fight, where the list's lines may not move (each name's
		-- button is anchored to one, Rows.lua): the pull ended the preview above,
		-- and ToggleTest starts none in a fight.
		self:PaintQueue(mock)
		return
	end

	-- Ahead of the unlocked branch: an unlocked prompt must obey /manners off.
	if not db.enabled then
		self:ApplyTarget(nil)
		self:StopAttention()
		HideQueue()
		lastTop = nil
		ClearHold()
		-- In a fight the macro under the name could not be cleared; say so.
		if not SetPanelShown(false) then
			self:PaintHeldInert(L["switched off: it goes after this fight"])
		end
		return
	end

	if not p.locked then
		self:ApplyTarget(nil)
		self:StopAttention()
		HideQueue()
		ClearHold()
		local shown = SetPanelShown(true)
		if shown and moving then
			-- In the move screen it looks as it does with somebody on it.
			if S.activeLook then S.activeLook:ClearOutcome() end
			R.resultFill:Hide()
			self:Paint(MovedEntry(), 0)
		elseif shown then
			-- For the game's Edit Mode, which moves it its own way.
			SetLine(R.nameText, "|cffffd100" .. L["Drag to move"] .. "|r")
			S.outcomePainted = nil
			-- What happens next, in the look's own reason-line colour: the
			-- red warning this used to be said something was wrong, and
			-- nothing is. "not buffing while unlocked" is the tooltip's
			-- (Button.lua).
			if R.subText:IsShown() then SetLine(R.subText, L["It locks when Edit Mode closes"]) end
			ShowChip(false)
			R.countText:SetText("")
			R.resultFill:Hide()
			self:UngreyIcon()
			if S.activeLook then S.activeLook:ClearOutcome() end
			self:PaintAccent("owed")
		else
			-- "Drag to move" is refused in a fight too (OnDragStart gives up on
			-- lockdown), so say what the panel is instead.
			self:PaintHeldInert(L["drag it after this fight"])
		end
		return
	end

	if InCombatLockdown() then
		-- The panel cannot leave the screen, and blanking the art (or a
		-- visibility driver) would leave an invisible button that still casts
		-- from its binding. So this branch says true things on art.

		-- Switched off and on (or unlocked and locked) inside the fight: the
		-- macro still names the person the fight froze, so the bookkeeping
		-- must too. Not pointing `current` at somebody new: it is the same one.
		if not S.current and S.frozenEntry and R.button:GetAttribute("macrotext1") then
			S.current = S.frozenEntry
		end

		-- The pulse claims somebody is still owed, and the debt can expire or
		-- be settled mid-fight.
		local debt = S.current and S.current.name and ns.owed[S.current.name]
		if not S.current or S.current.reason ~= "owed" or not debt or ns.DebtExpiry(debt) <= now then
			self:StopAttention()
		end

		-- The panel is frozen at whoever was on it when the fight started, so
		-- it must not look live: the dim, the blanked list and the line all say
		-- it is held.
		self:SetCombatHold(true)
		HideQueue()
		-- Asked for rather than assumed: a missing method would take the whole
		-- scan tick with it.
		if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(R.button) then
			GameTooltip:Hide()
		end
		-- A click still works in combat, so its outcome wins over the held
		-- line. Art only: a panel the fight found hidden stays hidden.
		local verdict = self:OutcomeLive()
		-- The round over, the panel steps back once the last verdict is read.
		if self:FightRotaDone() then self:ReapplyCombatDim() end
		if verdict then
			self:PaintOutcome()
		else
			-- Repainted from `current`, the frozen macro's identity, so an
			-- expired outcome's headline does not stand over the next person's
			-- macro.
			if S.current then
				SetLine(R.nameText, self:RenderPrimary(S.current, 0))
				S.outcomePainted = nil
				-- The ring as well: a refusal turned it red, and the name
				-- line is not the only thing the flash wrote over.
				self:PaintAccent(S.current.reason)
				-- Held on the one person, or on its way round the fight's rota
				-- (Fight.lua): which of how many the next press is for.
				if R.subText:IsShown() then
					local at, of = self:FightRotaAt()
					-- With the prompt's key lent to the fight key (Combat module) a
					-- press no longer steps the round: a click does.
					local moves = ns.FightKey and ns.FightKey:Taken() and L["%d of %d -- a click moves on"]
						or L["%d of %d -- a press moves on"]
					-- A round of one is over after its press. With no round (a
					-- shout, Buff the group in turn off) the button keeps this cast.
					SetLine(R.subText, "|cffb0b0b0" .. (at and of > 1 and moves:format(at, of)
						or at and L["in a fight -- one press left"]
						or L["in a fight -- every press casts it"]) .. "|r")
					-- For the fuse after the fight, which keeps the panel as
					-- it stands: this line is the fight's alone.
					S.fightLine = true
				end
				-- No count: it is a claim about the queue this branch just
				-- blanked.
				ShowChip(false)
				R.countText:SetText("")
				-- A shout the fight held, found on you by a plain read: said
				-- as done, art and alpha only (Paint.lua).
				self:PaintShoutDone(S.current)
			else
				-- The commonest way in: a click emptied the queue and a fight
				-- started with nobody on the panel, so the click's green
				-- headline would otherwise stand for the whole fight over an
				-- empty button.
				-- Or the fight's rota went round once and the button casts nothing
				-- now (Fight.lua): said as such, not as an empty queue.
				self:PaintHeldInert(self:FightRotaDone() and L["everybody has had a press"]
					or L["it goes after this fight"])
			end
		end
		-- Feared, charmed or asleep with Will of the Forsaken ready
		-- (Modules/Combat/BreakFree.lua): the panel, when it is up, names it and its
		-- key over whatever either arm above painted, and the hold's dim comes
		-- off. Art only; the button beside the prompt says the same anyway.
		local breakFree = ns.BreakFree
		if breakFree then breakFree.PaintPrompt(self, p) end
		return
	end

	-- Snoozed, below the combat branch: a snooze started in a fight waits for
	-- it to end, when the panel can come down.
	if ns.SnoozeLeft(now) then
		self:ApplyTarget(nil)
		R.button:Hide()
		S.outcomePainted = nil
		self:StopAttention()
		HideQueue()
		lastTop = nil
		ClearHold()
		return
	end

	-- With the cursor on the panel, every verdict written down (see
	-- BuildQueue), so the cursor's hold can tell the dead from the unseen.
	local queue, verdicts = ns.BuildQueue(S.hovering)
	NoteVerdicts(verdicts)
	-- The pull's own pass arms the whole fight: nobody offered from memory
	-- alone (Fight.lua, ForFight).
	if ArmingForFight() then queue = ForFight(queue) end
	local top = self:PickTop(queue, queue[1])
	S.pickedFrom = queue

	if not top then
		-- An empty queue in a crowd is usually a gap, so the first empty scan
		-- lights a short fuse and a refill puts it out. Nobody retired gets
		-- one. Nothing is disarmed while it burns: a panel on screen must stay
		-- clickable for the person it names.
		local retired = Retired(S.current, now)

		-- Not on the pull's own pass: nothing could take the panel down again
		-- until the fight ended, an empty box over it once the words were read.
		self:HoldRefusal()
		if self:OutcomeLive() and not ArmingForFight() then
			-- The click is what empties the queue, so its confirmation nearly
			-- always lands here. Disarmed: PostClick files nothing without a
			-- current entry, so the button is inert for the half second it
			-- stays up.
			self:ApplyTarget(nil)
			R.button:Show()
			self:StopAttention()
			HideQueue()
			self:PaintOutcome()
			lastTop = nil
			ClearHold()
			-- Nobody left: fade as its time runs out. The hide is still the
			-- repaint the outcome's own timer asks for.
			if FullEffects() then
				self.outroWanted = true
				self:PlayOutro(S.outcomeAt)
			end
			return
		end

		-- No fuse on the pull's own pass (see ArmingForFight): it would freeze
		-- the dropped person's macro for the whole fight.
		if R.button:IsShown() and S.current and not retired and not ArmingForFight() then
			LightFuse(now)
			-- Kept on the panel, though the queue no longer holds them: the
			-- reading the spoken line was armed on went with it, so the macro
			-- is armed without the line and the tooltip quotes none. The press
			-- judges the line again (Press.lua, HoldLine). Undone at once below
			-- when the fuse has burnt out.
			self:ApplyTarget(S.current, true)
			-- A fight that ended with nobody left in the queue: the second
			-- line still said where the fight's rota stood, over a panel that
			-- is no longer in one.
			if S.fightLine then
				S.fightLine = nil
				self:Paint(S.current, 0)
			end
			-- Nor does it burn out under the cursor (see hovering): the
			-- player is on the way to clicking it. OnLeave repaints. Not
			-- when the queue emptied on a verdict, theirs or your own state
			-- (see CursorHolds).
			if CursorHolds(S.current, now) then return end
			if now - S.emptyAt < EMPTY_FUSE_SECONDS then return end
		end

		self:ApplyTarget(nil)
		R.button:Hide()
		S.outcomePainted = nil
		self:StopAttention()
		HideQueue()
		lastTop = nil
		ClearHold()
		return
	end
	S.emptyAt = nil
	-- Somebody to offer: a refusal held for want of anybody has had its time.
	S.outcomeHold = nil

	-- Who else is waiting, which of them are listed, and whether the pick is in
	-- the queue: counted, not read off queue order, because the pick is not
	-- always queue[1] (ties keep the current one; a held one may be absent).
	-- Nor anybody the press on the pick lands on too (MarkWide).
	local rows, others, inQueue = {}, 0, false
	local wanted = (p.showQueue and p.queueRows) or 0
	local covers = self:MarkWide(top, queue)
	for _, entry in ipairs(queue) do
		if entry.name == top.name then
			-- The queue's own entry, not merely the name: a paint of the copy
			-- the hold kept is never a paint from the queue.
			inQueue = inQueue or entry == top
		elseif not (covers and covers[entry.name]) then
			others = others + 1
			if #rows < wanted then
				-- The name and the words apart: PaintQueue colours the words
				-- for the look it is painting in.
				rows[#rows + 1] = {
					text = Substitute("{name}", entry, 0),
					detail = self:ReasonText(entry),
					reason = entry.reason,
					-- The entry itself: a click on the name presses it as it
					-- stands (Rows.lua), and the icon of what it offers is
					-- drawn at the row's left.
					entry = entry,
					icon = p.showIcon and EntryIcon(entry) or nil,
				}
			end
		end
	end

	-- Armed once the count above says whether the pick is the queue's own
	-- entry. A copy the hold kept carries the reading of a scan the latest one
	-- overruled, so it is armed without the spoken line, and the tooltip
	-- quotes none; the press judges the line again (Press.lua, HoldLine).
	self:ApplyTarget(top, not inQueue)
	-- The pull's own repaint (Core.lua, PLAYER_REGEN_DISABLED): the queue it
	-- built is what the fight's rota is made from (Fight.lua, ArmFightRota).
	if Prompt.armedForFight == true and not InCombatLockdown() then S.fightQueue = queue end

	local wasHidden = not R.button:IsShown()
	-- One cast for the group is the same offer whoever of them it is aimed at.
	local offered = top.wide and "\0" .. top.buff.key or top.name
	local isNew = offered ~= lastTop
	if isNew then
		ns.Trail("prompt", ("on the prompt: %s, %s"):format(tostring(top.buff and top.buff.key),
			tostring(top.reason)), top.name)
	end
	-- The moment somebody becomes owed, which includes a passer-by already on
	-- the panel who then buffs you.
	local becameOwed = top.reason == "owed" and (isNew or lastTopReason ~= "owed")
	lastTop = offered
	lastTopReason = top.reason
	-- Narrower again: the favour itself was only just done, keyed on the debt's
	-- own stamp. A favour first seen while somebody else was on the panel is
	-- not news when its giver reaches the top later.
	local newest = seenDebtAt
	for _, owed in pairs(ns.owed or {}) do
		if type(owed) == "table" and type(owed.at) == "number"
			and owed.at > (newest or -math.huge) then
			newest = owed.at
		end
	end
	local debt = top.reason == "owed" and ns.owed and ns.owed[top.name]
	local debtAt = type(debt) == "table" and type(debt.at) == "number" and debt.at or nil
	local arrived = debtAt ~= nil and debtAt > (seenDebtAt or -math.huge)
		and now - debtAt <= ARRIVAL_SECONDS
	seenDebtAt = newest

	-- Stamped where the panel is painted, not where the pick is made (PreClick
	-- picks too). Renewed by paints from the queue, never by a paint the hold
	-- itself produced, or somebody long gone would own the prompt. A paint
	-- from the queue is a fresh start for the cursor's hold as well: whoever
	-- a scan turned down is back (see heldTurnedDown).
	if inQueue or not S.heldEntry then S.heldAt, S.heldTurnedDown = now, nil end
	S.heldEntry = top

	self:Paint(top, others)
	S.fightLine = nil
	R.button:Show()

	if wasHidden then
		self:PlayIntro()
		-- A panel coming up part-way through a global cooldown shows what is
		-- left of it; the cast that started it was sent while it was down.
		self:SyncCooldown()
	elseif isNew then
		self:SwapText()
	end

	-- A moment with a hunter's pet (HunterPet.lua) is skippable, and makes no sound.
	if top.bond then isNew, becameOwed = false, false end

	-- A floor under the sound as well as the name: a swapped name can be
	-- ignored, a sound cannot. And the flash's filter: both exist to make you
	-- look, so they agree about who is worth it -- where anybody can be owed:
	-- a class with no buffs to give (a hunter's aspects, a shaman before Earth Shield) files no favour, and
	-- "Only for people who buff me", on out of the box, silenced it for good.
	-- With that filter on, the flash's own moment sounds too: a passer-by
	-- already on the panel who then buffs you is not a new name.
	if (isNew or (becameOwed and db.sound.owedOnly)) and db.sound.enabled
		and (not db.sound.owedOnly or top.reason == "owed"
			or not (ns.caps and ns.caps.hasClassBuffs == true and (ns.caps.anyKnown == true or not ns.OnlyTalentBuffs()) and db.sources.owed ~= false))
		and not (lastSoundAt and (now - lastSoundAt) < SOUND_FLOOR_SECONDS) then
		lastSoundAt = now
		ns.Guard("prompt sound", ns.PlayPromptSound, db.sound.file)
	end

	if top.reason == "owed" then
		self:StartAttention(becameOwed, arrived)
	else
		self:StopAttention()
	end

	self:PaintQueue(rows)

	-- Last, over all of it: the outcome belongs to the press just made.
	if self:OutcomeLive() then
		self:PaintOutcome()
	else
		-- Nothing live, so nothing grey: the outcome ends only in OutcomeLive
		-- and MovedOn, and each gives the icon its colour back as it does.
		R.resultFill:Hide()
		if S.activeLook then S.activeLook:ClearOutcome() end
	end
end

-- Says on the panel that the pause is the game's, on the sub-line only: the
-- person is still the one being offered.
function Prompt:SayWaiting(left)
	if not R.button or not R.subText then return end
	if InCombatLockdown() then return end
	-- The colour rides in the string: set on the font string it would stay
	-- after the wait. Rounded up, so a refused press never reads "ready in
	-- 0.0s".
	ns.Guard("waiting line", function()
		SetLine(R.subText, "|cffb8b8c7" .. L["ready in %.1fs"]:format(
			math.max(0.1, math.ceil((left or 0) * 10) / 10)) .. "|r")
	end)
end

function Prompt:GetButton()
	return R.button
end

-- The entry the panel is armed at, or nil with no panel up or a preview
-- showing. Read by the launcher's tooltip and menu.
function Prompt:Showing()
	if not R.button or S.testMode or not R.button:IsShown() then return nil end
	return S.current
end
