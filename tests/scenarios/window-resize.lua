-- The options window can be made bigger (1.11.20): a grip in its bottom-right
-- corner, dragged, sizes it between its usual 1100 x 720 and the screen; the
-- rows are laid out across the new width and the page scrolls within the new
-- height. The size is kept in ns.db.global.window (w, h) with the place, never
-- in the profile; a right click on the grip puts the usual size back
-- (Options/Window/Window.lua, UI.Resized, UI.SetWindowSize, UI.SavedSize).
--
-- Every scenario name starts with "window-resize:" so the mutations in
-- tests/mutations/window-resize.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local function near(a, b, eps) return type(a) == "number" and type(b) == "number" and math.abs(a - b) < (eps or 0.5) end

local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		if opts.saved then
			ns.db.global.window = ns.db.global.window or {}
			for k, v in pairs(opts.saved) do ns.db.global.window[k] = v end
		end
		ns.OpenOptions(opts.page or "quiet")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The width a full-width row on the page is laid out at.
local function rowWidth(UI, path)
	local row = UI.RowFor(path)
	local frame = row and (row.frame or row)
	return frame and frame.GetWidth and frame:GetWidth() or nil
end

do
	local scenario = "window-resize: the grip makes the window bigger, the rows wider and the page taller"
	with(scenario, {}, function(ns, UI)
		local f = UI.frame
		if not UI.grip then fail(scenario, "the window has no grip to resize it by") return end
		if not near(f:GetWidth(), 1100) or not near(f:GetHeight(), 720) then
			fail(scenario, ("a new window is %s x %s, not 1100 x 720"):format(tostring(f:GetWidth()), tostring(f:GetHeight())))
		end
		local path = "when.hideMounted"
		-- The page's room with the sub-divisions bar's (fewer rows of chips
		-- in a wider window).
		local function Room() return UI.view.height + (UI.subbar.height or 0) end
		local before, tall = rowWidth(UI, path), Room()
		-- 1140 wide is still one column (tests/scenarios/menu.lua has the
		-- columns a wider window flows into), so the row has all of it.
		UI.SetWindowSize(1140, 800)
		if not near(f:GetWidth(), 1140) or not near(f:GetHeight(), 800) then
			fail(scenario, ("set to 1140 x 800 it is %s x %s"):format(tostring(f:GetWidth()), tostring(f:GetHeight())))
		end
		if UI.WIDTH ~= 1140 or UI.HEIGHT ~= 800 then fail(scenario, "the window's own size reads " .. UI.WIDTH .. " x " .. UI.HEIGHT) end
		local after = rowWidth(UI, path)
		if before and not (after and near(after - before, 40)) then
			fail(scenario, ("a row laid out at %s before is %s after, not 40 wider"):format(tostring(before), tostring(after)))
		end
		if not near(UI.view.child:GetWidth(), 1140 - UI.SIDEBAR - 13) then fail(scenario, "the scrolled page is as narrow as before") end
		-- And between two paints, while the grip is dragged.
		f:SetSize(1160, 800)
		UI.Resized()
		f:SetSize(1180, 800)
		UI.Resized()
		if not near(UI.view.child:GetWidth(), 1180 - UI.SIDEBAR - 13) then fail(scenario, "dragged, the scrolled page is as narrow as before") end
		UI.SetWindowSize(1140, 800)
		if not near(Room() - tall, 80) then
			fail(scenario, ("the page's room went from %s to %s"):format(tostring(tall), tostring(Room())))
		end
		local saved = Mock.sv.global and Mock.sv.global.window
		if not (saved and saved.w == 1140 and saved.h == 800) then fail(scenario, "the size is not kept in the window's state") end
		if Mock.sv.profile.window ~= nil then fail(scenario, "the window's size went into the profile") end
	end)
end

do
	local scenario = "window-resize: a right click on the grip puts the usual size back"
	with(scenario, {}, function(ns, UI)
		UI.SetWindowSize(1200, 760)
		local click = UI.grip and UI.grip:GetScript("OnClick")
		if not click then fail(scenario, "the grip has no click") return end
		click(UI.grip, "RightButton")
		if not near(UI.frame:GetWidth(), 1100) or not near(UI.frame:GetHeight(), 720) then
			fail(scenario, "after a right click it is " .. tostring(UI.frame:GetWidth()) .. " x " .. tostring(UI.frame:GetHeight()))
		end
		local s = UI.State()
		if s.w ~= nil or s.h ~= nil then fail(scenario, "the usual size is still kept as a size of its own") end
	end)
end

do
	local scenario = "window-resize: the size it was left at opens again, held to the usual size and the screen"
	with(scenario, { saved = { w = 1200, h = 760 } }, function(ns, UI)
		if not near(UI.frame:GetWidth(), 1200) or not near(UI.frame:GetHeight(), 760) then
			fail(scenario, "a window left at 1200 x 760 opened at " .. tostring(UI.frame:GetWidth()) .. " x " .. tostring(UI.frame:GetHeight()))
		end
		UI.SetWindowSize(400, 300)
		if not near(UI.frame:GetWidth(), 1100) or not near(UI.frame:GetHeight(), 720) then
			fail(scenario, "made smaller than the usual size: " .. tostring(UI.frame:GetWidth()) .. " x " .. tostring(UI.frame:GetHeight()))
		end
		UI.SetWindowSize(99999, 99999)
		local maxW, maxH = UIParent:GetWidth() - 40, UIParent:GetHeight() - 40
		if UI.frame:GetWidth() > maxW + 0.5 or UI.frame:GetHeight() > maxH + 0.5 then
			fail(scenario, "made bigger than the screen: " .. tostring(UI.frame:GetWidth()) .. " x " .. tostring(UI.frame:GetHeight()))
		end
		local s = UI.State()
		s.w, s.h = "wide", 0 / 0
		local w, h = UI.SavedSize()
		if w ~= 1100 or h ~= 720 then fail(scenario, "a damaged saved size read as " .. tostring(w) .. " x " .. tostring(h)) end
		if s.w ~= nil or s.h ~= nil then fail(scenario, "a damaged saved size was kept") end
	end)
end
