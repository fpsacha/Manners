-- The hand in the move screen (Prompt/Move.lua), for the scenarios: the pointer, its button
-- and the clock, in points from the middle of the screen.
--
--   local w = dofile(dir .. "/tests/hand.lua")(ns)     and w.done() at the end
return function(ns)
	local Mover = ns.Mover
	local w = { x = 9000, y = 9000 }
	local was = rawget(_G, "GetCursorPosition")
	rawset(_G, "GetCursorPosition", function()
		local s = UIParent:GetEffectiveScale()
		return (w.x + UIParent:GetWidth() / 2) * s, (w.y + UIParent:GetHeight() / 2) * s
	end)
	function w.tick(seconds)
		Mock.advance(seconds or 0.15)
		Mover.Tick(seconds or 0.15)
	end
	function w.to(x, y, seconds)
		w.x, w.y = x, y
		w.tick(seconds)
	end
	-- Everything that is on its way there.
	function w.settle()
		for _ = 1, 4 do w.tick() end
	end
	function w.down(x, y)
		w.to(x, y)
		Mover.Glass():GetScript("OnMouseDown")(Mover.Glass(), "LeftButton")
	end
	function w.up() Mover.Glass():GetScript("OnMouseUp")(Mover.Glass(), "LeftButton") end
	-- Pressed at one point and held at another, long enough for anything to open.
	function w.hold(x, y, tox, toy)
		w.down(x, y)
		w.to(tox, toy)
		w.tick()
	end
	function w.drag(...)
		w.hold(...)
		w.up()
		w.tick()
	end
	function w.click(x, y)
		w.down(x, y)
		w.up()
	end
	function w.wheel(x, y, by)
		w.to(x, y)
		Mover.Glass():GetScript("OnMouseWheel")(Mover.Glass(), by)
	end
	function w.card(key)
		local at = ns.Moments.Groups.at[key]
		return at.x, at.y
	end
	-- The middle of a card's tag, the pointer brought onto the card first.
	function w.tag(key)
		w.to(w.card(key))
		local b = Mover.TagBox(key)
		return (b[1] + b[2]) / 2, (b[3] + b[4]) / 2
	end
	-- A corner of a piece's outline, by its two directions; or the middle of a side.
	function w.corner(id, dx, dy)
		local o = Mover.Outline(Mover.Find(id))
		return dx < 0 and o[1] or o[2], dy < 0 and o[3] or o[4]
	end
	function w.side(id, side)
		local o = Mover.Outline(Mover.Find(id))
		if side == "right" then return o[2], (o[3] + o[4]) / 2 + 30 end
		return (o[1] + o[2]) / 2 + 30, o[3]
	end
	-- What is on the top bar and its two plates, in order, and on the toolbar beside the
	-- chosen thing; without the rules.
	local function Said(keys)
		local out = {}
		for _, key in ipairs(keys) do
			if not key:find("[rR]ule") then out[#out + 1] = key end
		end
		return table.concat(out, " ")
	end
	function w.bar() return Said(Mover.BarParts()) end
	function w.tools() return Said(Mover.ToolParts()) end
	-- A button of either pressed; false where it is not there.
	function w.press(key)
		local b = Mover.BarPart(key)
		if not b then return false end
		b:GetScript("OnClick")(b)
		return true
	end
	-- True when the screen took the key.
	function w.key(key)
		local keys = Mover.Keys()
		keys:GetScript("OnKeyDown")(keys, key)
		local took = keys._propagate == false
		keys:GetScript("OnKeyUp")(keys, key)
		return took
	end
	function w.done()
		rawset(_G, "GetCursorPosition", was)
		Mock.modifiers = {}
	end
	return w
end
