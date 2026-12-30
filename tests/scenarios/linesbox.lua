-- The box of many lines (What I say > Your lines) keeps what was typed when the
-- player leaves it. A player wrote their own lines, closed the window, and found
-- them gone: the box committed on Accept alone, and closing the window takes the
-- focus without pressing it. Leaving a one-line box has always committed; this
-- box now does too (Options/Window/WidgetsEntry.lua, MultiLeft). Accept still
-- commits at once, a box that is only for typing into (the paste box) waits for
-- it, and Escape puts the text back.
--
-- Every scenario name starts with "linesbox:" so the mutations in
-- tests/mutations/linesbox.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function session(scenario)
	Mock.reset()
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Prompt:ExitTest()
	local ctx = { changes = {}, holds = {}, pages = {}, relayouts = 0 }
	ctx.Window = CreateFrame("Frame", "MannersOptionsTest", UIParent)
	ctx.Window:SetSize(1100, 720)
	ctx.OnChange = function(item) ctx.changes[#ctx.changes + 1] = item.path end
	ctx.OnHold = function(on) ctx.holds[#ctx.holds + 1] = on end
	ctx.ScrollPage = function(delta) ctx.pages[#ctx.pages + 1] = delta end
	ctx.Relayout = function(row) ctx.relayouts = ctx.relayouts + 1 row:Layout(row.width) end
	return ns, ctx
end

local function build(scenario, ns, ctx, kind, path)
	local item = ns.WindowBind.Item(path, {}, ctx)
	if not item then
		fail(scenario, "SKIPPED -- the model has no " .. path)
		return nil
	end
	local row = ns.WindowWidgets.Build(kind, ctx.Window, item)
	row:Layout(560)
	return row
end

local function run(scenario, body)
	local ok, err = pcall(body, scenario)
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
	Mock.reset()
end

local MINE = "Thank you, {name}.\nMuch obliged."

run("linesbox: the first lines in an empty setting survive closing", function(scenario)
	local ns, ctx = session(scenario)
	if not ns then return end
	local sp = ns.db.profile.speech
	sp.enabled, sp.presetChoice, sp.mixedLines = true, "mixed", ""
	local row = build(scenario, ns, ctx, "multiline", "click.mixedLines")
	if row then
		Mock.type(row.box, MINE)
		row.box:ClearFocus()
		if sp.mixedLines ~= MINE then fail(scenario, "the first lines were discarded") end
	end
end)

run("linesbox: leaving the box keeps the lines typed", function(scenario)
	local ns, ctx = session(scenario)
	local row = ns and build(scenario, ns, ctx, "multiline", "click.phrases")
	if row then
		local SP = ns.db.profile.speech
		SP.presetChoice = "polite"
		SP.phrases = ns.PhraseSetText("polite")
		row:Refresh()
		Mock.type(row.box, MINE)
		if SP.phrases == MINE then fail(scenario, "typing committed before the box was left") end
		row.box:ClearFocus()
		if SP.phrases ~= MINE then
			fail(scenario, "leaving the box threw the lines away: " .. tostring(SP.phrases))
		end
		if row.accept:IsEnabled() then fail(scenario, "Accept stays lit after the lines were kept") end
	end
end)

run("linesbox: Escape puts the lines back", function(scenario)
	local ns, ctx = session(scenario)
	local row = ns and build(scenario, ns, ctx, "multiline", "click.phrases")
	if row then
		local SP = ns.db.profile.speech
		SP.presetChoice = "polite"
		SP.phrases = ns.PhraseSetText("polite")
		local before = SP.phrases
		row:Refresh()
		Mock.type(row.box, MINE)
		Mock.press(row.box, "ESCAPE")
		if SP.phrases ~= before then fail(scenario, "Escape kept the lines typed: " .. tostring(SP.phrases)) end
		if row.box:GetText() ~= before then fail(scenario, "Escape left the typed text in the box") end
	end
end)

run("linesbox: a box for typing into waits for Accept", function(scenario)
	local ns, ctx = session(scenario)
	local paste = ns and build(scenario, ns, ctx, "multiline", "profiles.sharePaste")
	if paste then
		Mock.type(paste.box, "not settings at all")
		paste.box:ClearFocus()
		-- Editing the destination name repaints the paste box.
		paste:Refresh()
		for _, p in ipairs(ctx.changes) do
			if p == "profiles.sharePaste" then fail(scenario, "leaving the paste box applied what was in it") end
		end
		if paste.err:IsShown() then
			fail(scenario, "leaving the paste box tried its text: " .. tostring(paste.err:GetText()))
		end
		if paste.box:GetText() ~= "not settings at all" then
			fail(scenario, "leaving the paste box emptied it: " .. tostring(paste.box:GetText()))
		end
		if not paste.accept:IsEnabled() then fail(scenario, "the paste can no longer be accepted") end
		paste.accept:Click()
		paste:Refresh()
		if not paste.err:IsShown() or paste.box:GetText() ~= "not settings at all" then
			fail(scenario, "the refused paste did not stay for correction")
		end
		paste.frame:Hide()
		paste.frame:Show()
		paste:Refresh()
		if paste.err:IsShown() or paste.box:GetText() ~= "" or paste.accept:IsEnabled() then
			fail(scenario, "the refused paste followed the player back to the page")
		end
	end
end)

run("linesbox: a list waits for Accept on the same profile", function(scenario)
	local ns, ctx = session(scenario)
	local paste = ns and build(scenario, ns, ctx, "multiline", "who.neverPaste")
	if not paste then return end
	ns.ClearNeverList()
	Mock.type(paste.box, "Anna\nHugo")
	paste.box:ClearFocus()
	paste:Refresh()
	paste.accept:Click()
	if not ns.IsNeverOffered("Anna") or not ns.IsNeverOffered("Hugo") then
		fail(scenario, "the pasted list was lost on repaint")
	end
	if paste.box:GetText() ~= "" or paste.accept:IsEnabled() then fail(scenario, "Accept left the list in the box") end
	Mock.type(paste.box, "Jane")
	Mock.press(paste.box, "ESCAPE")
	paste:Refresh()
	if paste.box:GetText() ~= "" or ns.IsNeverOffered("Jane") then fail(scenario, "Escape kept the list") end
	Mock.type(paste.box, "Ben")
	ns.db:SetProfile("Another profile")
	paste:Refresh()
	if paste.box:GetText() ~= "" or paste.accept:IsEnabled() or paste.box:HasFocus() then
		fail(scenario, "the unaccepted list crossed profiles")
	end
end)

run("linesbox: a profile can be named after pasting its settings", function(scenario)
	local ns = session(scenario)
	if not ns then return end
	local UI = ns.WindowUI
	-- The mock tracks the current name in SetProfile but has no getter.
	ns.db.GetCurrentProfile = function() return Mock.sv.profileName or "Default" end
	ns.db.profile.prompt.width = 320
	local settings = ns.ExportSettings()
	ns.db.profile.prompt.width = 300
	ns.OpenOptions("profiles")
	local paste = UI.RowFor("profiles.sharePaste")
	Mock.type(paste.box, settings)
	ns.WindowWidgets.Apply(UI.RowFor("profiles.pasteInto"), "new")
	Mock.type(UI.RowFor("profiles.pasteName").box, "Imported")
	if paste.box:GetText() ~= settings or not paste.accept:IsEnabled() then
		fail(scenario, "typing the destination erased the settings")
		return
	end
	paste.accept:Click()
	if ns.db:GetCurrentProfile() ~= "Imported" or ns.db.profile.prompt.width ~= 320 then
		fail(scenario, "after pasting: " .. ns.db:GetCurrentProfile() .. ", width " .. tostring(ns.db.profile.prompt.width))
	end
	if paste.box:GetText() ~= "" or paste.accept:IsEnabled() then fail(scenario, "the accepted paste stayed") end
	for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.err)) end
end)
