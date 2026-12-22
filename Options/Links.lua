-- Manners -- Links: where to find Manners outside the game, to copy.
--
-- The footer's square Links button opens a small window with the Discord
-- server, the CurseForge page and GitHub, each in a read-only box with
-- Select all: the game opens no browser, so a link is copied, not clicked.

local ns = select(2, ...)
local L = ns.L

local Links = {}
ns.Links = Links

Links.LIST = {
	{ key = "discord", name = L["Discord: questions, ideas and news"], url = "https://discord.gg/JHc8YSDvur" },
	{ key = "curseforge", name = L["CurseForge: downloads and comments"], url = "https://www.curseforge.com/wow/addons/manners" },
	{ key = "github", name = L["GitHub: bug reports and ideas"], url = "https://github.com/fpsacha/Manners/issues" },
}

local WIDTH, PAD = 480, 20
local INNER = WIDTH - 2 * PAD
local window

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
	-- Counted on the note, which the three boxes share.
	local note = box.copied
	note.at = (note.at or 0) + 1
	local mine = note.at
	if C_Timer and C_Timer.After then
		C_Timer.After(3, function()
			if note.at == mine then note:Hide() end
		end)
	end
end

local function Build()
	local W = ns.WindowWidgets
	local T = W.Theme
	window = CreateFrame("Frame", "MannersLinks", UIParent)
	window:SetFrameStrata("DIALOG")
	if window.SetToplevel then window:SetToplevel(true) end
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	window:Hide()
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "MannersLinks") end
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
	end)
	W.SmallWindow(window, L["Manners links"])
	local how = W.Wrapping(W.Text(window, T.fonts.small, T.hint))
	how:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -46)
	how:SetWidth(INNER)
	how:SetText(L["The game opens no browser: select a link, press Ctrl+C, and paste it in your browser."])

	local close = W.Button(window, L["Close"], function() window:Hide() end)
	close:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PAD, 14)
	window.close = close
	-- One line at the window's foot for every box: the hint, then "Copied".
	local function Foot(text, colour)
		local fs = W.Text(window, T.fonts.small, colour)
		fs:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", PAD, 20)
		fs:SetText(text)
		fs:Hide()
		return fs
	end
	local hint, copied = Foot(L["Press Ctrl+C to copy."], T.hint), Foot(L["Copied"], T.gold)

	window.boxes = {}
	-- One below the other by the height the words take in this language.
	local y = 46 + math.ceil(W.TextHeight(how)) + 14
	for _, link in ipairs(Links.LIST) do
		local label = W.Wrapping(W.Text(window, T.fonts.label, T.ink))
		label:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -y)
		label:SetWidth(INNER)
		label:SetText(link.name)
		y = y + math.ceil(W.TextHeight(label)) + 6
		local field = CreateFrame("Frame", nil, window)
		field:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -y)
		W.Field(field)
		local box = CreateFrame("EditBox", nil, field)
		local select = W.Button(window, L["Select all"], function()
			box:SetFocus()
			box:HighlightText()
			copied:Hide()
			hint:Show()
		end)
		W.ButtonLabel(select, L["Select all"], 26)
		select:SetPoint("LEFT", field, "RIGHT", 8, 0)
		local width = INNER - select:GetWidth() - 8
		field:SetSize(width, 26)
		box:SetPoint("TOPLEFT", field, "TOPLEFT", 0, 0)
		box:SetSize(width, 26)
		box:SetAutoFocus(false)
		box:SetMaxLetters(0)
		W.SetFont(box, T.fonts.small)
		box:SetTextColor(T.inkSoft[1], T.inkSoft[2], T.inkSoft[3])
		box:SetTextInsets(8, 8, 6, 6)
		ReadOnly(box)
		box.fixed = link.url
		box:SetText(link.url)
		box:SetCursorPosition(0)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		box:SetScript("OnKeyDown", function(self, key)
			if key == "C" and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then
				ns.Guard("links", Copied, self)
			end
		end)
		box.hint, box.copied, box.select = hint, copied, select
		window.boxes[link.key] = box
		y = y + 26 + 14
	end
	window:SetSize(WIDTH, y + 48)
end

function Links.Show()
	if not window then Build() end
	window:Show()
	if window.Raise then window:Raise() end
end

function Links.Window() return window end
