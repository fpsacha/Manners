-- Manners -- the ledger's names, to copy.
--
-- The ledger's Copy names button (Ledger.lua, BuildFooter) opens a small
-- window holding the names on the tab being read, one per line with the class
-- in brackets, in a read-only box already selected: the game hands an addon no
-- clipboard, so the list is copied with Ctrl+C and pasted wherever the player
-- keeps such things (asked for in the Discord's #help). A name is listed once,
-- however many rows it has, newest first as the tab shows it.

local _, ns = ...
local L = ns.L

local Copy = {}
ns.LedgerCopy = Copy

local WIDTH, HEIGHT, PAD = 380, 420, 20
local INNER = WIDTH - 2 * PAD
local window

-- The class as the player reads it, nil for a class the client has no word for.
local function ClassName(class)
	local names = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
	local name = class and type(names) == "table" and names[class]
	return type(name) == "string" and name ~= "" and name or nil
end

-- The names on one of the ledger's tabs ("all", "favours", "given"), each once,
-- newest first: the text for the box, and how many names it holds.
function Copy.Text(filter)
	local seen, lines = {}, {}
	for _, e in ipairs(ns.Ledger.Entries(filter)) do
		local name = e.name
		if type(name) == "string" and name ~= "" and not seen[name] then
			seen[name] = #lines + 1
			lines[#lines + 1] = name
		end
		-- By the newest row that knows the class: a row can be without it.
		local at, class = seen[name], ClassName(e.class)
		if at and class and lines[at] == name then lines[at] = ("%s (%s)"):format(name, class) end
	end
	return table.concat(lines, "\n"), #lines
end

-- A read-only box: what is typed is put back.
local function ReadOnly(box)
	box:SetScript("OnTextChanged", function(self, userInput)
		if userInput and self.fixed ~= nil then
			self:SetText(self.fixed)
			self:HighlightText()
		end
	end)
end

local function Copied(box)
	box.hint:Hide()
	box.copied:Show()
	box.copiedAt = (box.copiedAt or 0) + 1
	local mine = box.copiedAt
	if C_Timer and C_Timer.After then
		C_Timer.After(3, function()
			if box.copiedAt == mine then
				box.copied:Hide()
				box.hint:Show()
			end
		end)
	end
end

local function Select(box)
	box:SetFocus()
	box:HighlightText()
	box.copied:Hide()
	box.hint:Show()
end

local function Build()
	local W = ns.WindowWidgets
	local T = W.Theme
	window = CreateFrame("Frame", "MannersLedgerCopy", UIParent)
	window:SetSize(WIDTH, HEIGHT)
	window:SetFrameStrata("DIALOG")
	if window.SetToplevel then window:SetToplevel(true) end
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	window:Hide()
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "MannersLedgerCopy") end
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
	end)
	local body = W.Solid(window, "BACKGROUND", -6, { 0.04, 0.04, 0.06, 0.96 })
	body:SetAllPoints()
	W.Border(window, T.fieldEdge)

	local title = W.Text(window, T.fonts.large, T.gold)
	title:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -14)
	title:SetText(L["Copy names"])
	window.title = title

	local height = HEIGHT - 48 - 52
	local field = CreateFrame("Frame", nil, window)
	field:SetSize(INNER, height)
	field:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -48)
	W.Field(field)
	local scroll = CreateFrame("ScrollFrame", nil, field)
	scroll:SetAllPoints(field)
	scroll:EnableMouseWheel(true)
	local box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetSize(INNER, height)
	scroll:SetScrollChild(box)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self.GetVerticalScrollRange and self:GetVerticalScrollRange() or 0
		local now = self:GetVerticalScroll() or 0
		self:SetVerticalScroll(math.max(0, math.min(range, now - delta * 40)))
	end)
	box:SetAutoFocus(false)
	box:SetMaxLetters(0)
	W.SetFont(box, T.fonts.small)
	box:SetTextColor(T.inkSoft[1], T.inkSoft[2], T.inkSoft[3])
	box:SetTextInsets(8, 8, 6, 6)
	ReadOnly(box)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnKeyDown", function(self, key)
		if key == "C" and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then
			ns.Guard("ledger copy", Copied, self)
		end
	end)
	window.box, window.scroll = box, scroll

	local close = W.Button(window, L["Close"], function() window:Hide() end)
	close:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD, 14)
	window.close = close
	local select = W.Button(window, L["Select all"], function() ns.Guard("ledger copy", Select, box) end)
	select:SetPoint("RIGHT", close, "LEFT", -8, 0)
	box.select = select
	box.hint = W.Text(window, T.fonts.small, T.hint)
	box.hint:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 20)
	box.hint:SetText(L["Press Ctrl+C to copy."])
	box.copied = W.Text(window, T.fonts.small, T.gold)
	box.copied:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 20)
	box.copied:SetText(L["Copied"])
	box.copied:Hide()
end

-- Opens the window on one tab's names, selected and ready for Ctrl+C.
function Copy.Show(filter)
	if not window then Build() end
	local text = Copy.Text(filter)
	local box = window.box
	-- In the font that has the letters: a name in Cyrillic was a row of boxes.
	local lib = ns.Prompt and ns.Prompt.lib
	local _, size, flags = box:GetFont()
	if lib and lib.FaceFor and size then
		box:SetFont(lib.FaceFor(ns.WindowWidgets.FontPath(), text), size, flags or "")
	end
	box.fixed = text
	box:SetText(text)
	box:SetCursorPosition(0)
	-- Back to the first name: the scroll of a longer list stays behind.
	window.scroll:SetVerticalScroll(0)
	window:Show()
	window:Raise()
	Select(box)
end

function Copy.Hide()
	if window then window:Hide() end
end

-- For the scenarios.
function Copy.Window()
	return window
end
