-- Manners -- options window: Home's cloth. Over the page it is as deep as a scene: the greeting,
-- the prompt as it stands now, who comes after, a few quiet buttons, and the player's own
-- character before the cloth. What is on it are the rows of the layout's `cloth` section
-- (Layout.lua), judged and read as any others (WindowPage.lua) and laid here instead of on the
-- page; the kinds they are drawn by are WidgetsHome.lua's.

local _, ns = ...
local UI = ns.WindowUI
local W = ns.WindowWidgets

local hero = {}
UI.hero = hero

-- Whether the open page has it now: not while the search or the changed settings alone have the
-- page.
function UI.HeroUp()
	local page = UI.Layout().pages[UI.page]
	return page ~= nil and page.hero == true and not UI.Searching() and UI.changedOnly ~= UI.page
end

-- Whether Home is a new profile's first: its questions, and nothing beside them. They step aside
-- for a setting that was looked for (UI.askedPast, set by UI.Reveal until the page is left).
function UI.FirstHome() return ns.QuickSetup.Asking() and not UI.askedPast end

-- Whether a new profile's questions have Home: the window then holds its breath, with nothing
-- in the head but the cross, no foot, and the rail dimmed.
function UI.Asking() return UI.FirstHome() and UI.HeroUp() end

-- Where the character's box begins, from the cloth's left edge: at the page's right end, where
-- the page stops, however far the cloth goes on.
local function FigureAt(m)
	local at = m.hero.figure
	return m.x + UI.PageWidth() + m.right - at[2] - at[1]
end

-- How wide the line under the greeting may be: as far as the character.
function UI.HeroLine(m) return FigureAt(m) - m.x - 8 end

-- How deep the head is, for a line under the title `over` units taller than one line.
function UI.HeroHead(m, over)
	hero.over = over
	return (UI.Asking() and m.hero.first or m.hero.head) + over
end

-- The frame the rows of the cloth are built on.
function UI.HeroFrame()
	if hero.frame then return hero.frame end
	local cloth = UI.hall.cloth
	local f = CreateFrame("Frame", nil, cloth)
	hero.frame = f
	f:SetFrameLevel(cloth:GetFrameLevel() + 4)
	f:EnableMouse(false)
	f:Hide()
	local figure = W.Figure(f)
	hero.figure = figure
	figure:SetFrameLevel(cloth:GetFrameLevel() + 1)
	-- The dark at the character's foot, over it and under everything that is read.
	local dusk = CreateFrame("Frame", nil, f)
	hero.dusk = dusk
	dusk:SetFrameLevel(cloth:GetFrameLevel() + 3)
	dusk:EnableMouse(false)
	local t = dusk:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints(dusk)
	W.Gradient(t, "VERTICAL", { 0.110, 0.024, 0.051, 0.62 }, { 0.110, 0.024, 0.051, 0 })
	return f
end

-- Puts it away with its page, and what is on it.
function UI.HideHero()
	if hero.frame then
		hero.figure:Rest()
		hero.frame:Hide()
		if ns.WindowHome.pop and ns.WindowHome.pop:IsShown() then
			W.StopCapture()
			ns.WindowHome.pop:Hide()
		end
	end
	UI.heroLamp = nil
end

local function Place(row, x, y, w, h)
	local frame = row.frame
	frame:SetSize(w, math.max(1, h))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", hero.frame, "TOPLEFT", x, -y)
	frame:Show()
end

-- Lays what the page's `cloth` sections show: the prompt first, the block beside it, and a run
-- of buttons under both, the one the prompt itself offers (`row.Lead`) before the others.
function UI.LayHero(m, sections)
	local f = UI.HeroFrame()
	if not UI.HeroUp() then
		for _, sec in ipairs(sections) do UI.Flow.HideSection(sec) end
		return UI.HideHero()
	end
	local at, over = m.hero, hero.over or 0
	local cloth = UI.hall.cloth
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", cloth, "TOPLEFT", 0, 0)
	f:SetSize(UI.WIDTH - m.rail, UI.HEADER)
	local x = FigureAt(m)
	local top = at.figure[3]
	hero.figure:ClearAllPoints()
	hero.figure:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
	hero.figure:Lay(at.figure[1], UI.HEADER - top - 11)
	hero.dusk:ClearAllPoints()
	hero.dusk:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 11)
	hero.dusk:SetSize(UI.WIDTH - m.rail - 4, 57)
	UI.heroLamp = { x + at.figure[1] * 0.45, UI.HEADER * 0.68, at.figure[1] * 0.80, at.figure[1] * 0.68 }

	local run, lead = {}, nil
	for _, sec in ipairs(sections) do
		for _, e in ipairs(sec.entries) do
			local row = e.row
			if row and not (sec.visible and e.visible) then
				row.frame:Hide()
			elseif row then
				local slot = e.layout.slot
				if slot == "prompt" then
					local h = row:Layout(at.bar[3])
					e.x, e.y, e.h = m.x + at.bar[1], 0, h
					Place(row, m.x + at.bar[1], at.bar[2] + over, at.bar[3], h)
					lead = row.Lead and row:Lead()
				elseif slot == "next" then
					local w = UI.HeroBeside(m)
					local h = row:Layout(w)
					e.x, e.y, e.h = m.x + at.next[1], 0, h
					Place(row, m.x + at.next[1], at.next[2] + over, w, h)
				else
					run[#run + 1] = e
				end
			end
		end
	end
	local bx, by = m.x, at.buttons + over
	if lead then
		lead:SetHeight(at.button)
		lead:ClearAllPoints()
		lead:SetPoint("TOPLEFT", f, "TOPLEFT", bx, -by)
		bx = bx + lead:GetWidth() + 10
	end
	for _, e in ipairs(run) do
		local row = e.row
		if row.button then
			row.button.height, row.button.onCloth = at.button, true
			W.ButtonLook(row.button)
		end
		local w = row:NaturalWidth()
		-- Onto a second line where a long language needs one.
		if bx > m.x and bx + w > x + 40 then bx, by = m.x, by + at.button + 6 end
		row:Layout(w)
		e.x, e.y, e.h = bx, 0, at.button
		Place(row, bx, by, w, at.button)
		bx = bx + w + 10
	end
	f:Show()
	if UI.Shown() then hero.figure:Stand() end
	-- Once a session, as Home first opens.
	if not hero.greeted and UI.Shown() then
		hero.greeted = true
		hero.figure:Bow()
	end
end

-- The character bows: a favour returned while Home is open, and a new player's first press.
function UI.HeroBow()
	if hero.frame and hero.frame:IsShown() then hero.figure:Bow() end
end

-- The room beside the prompt, as far as the character.
-- (whose shoulders begin a little within its box).
function UI.HeroBeside(m) return FigureAt(m) + 26 - m.x - m.hero.next[1] end
