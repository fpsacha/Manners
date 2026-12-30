-- When a name in chat is less precise than the name on a unit, or vice versa.
local _, H = ...

local function check(label, client, body)
	local s = "requestcycle: " .. label
	Mock.reset()
	Mock.setFlavour(client)
	Mock.class, Mock.unitClass = "MAGE", "PRIEST"
	Mock.crossRealm = client ~= "camelot"
	Mock.playerName = { "Mort", client == "camelot" and "Defrette" or nil }
	local names = { nameplate1 = { "Anna", client == "camelot" and "Aim" or nil } }
	local restore = H.strangers(names)
	local realm = _G.GetNormalizedRealmName
	rawset(_G, "GetNormalizedRealmName", function() return "Home" end)
	local ok, err = pcall(function()
		local ns = H.load(s)
		if not ns then return end
		H.freshPrompt(ns, s)
		local db = ns.db.profile
		db.sources.asked, db.sources.strangers, db.sources.group = true, false, false
		local function hear(sender, text, guid, channel)
			local event = "CHAT_MSG_" .. (channel or "SAY")
			ns.addon[event](ns.addon, event, text, sender, "Common", "", "", "", 0, 0, "", 0, 1, guid)
		end
		local function offered(full)
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.name == full and entry.reason == "asked" then return entry.buff.key end
			end
		end
		body(ns, names, hear, offered, function(msg) H.fail(s, msg) end)
		for _, e in ipairs(ns.errors) do H.fail(s, "guarded: " .. tostring(e.err)) end
	end)
	rawset(_G, "GetNormalizedRealmName", realm)
	restore()
	Mock.reset()
	if not ok then H.fail(s, tostring(err)) end
end

check("a public request addressed to a namesake stays with them", "camelot", function(ns, _, hear, offered, fail)
	local function ask(who, want, channel)
		hear("Anna Aim", who .. ", may I ask you for Arcane Intellect, please?", nil, channel)
		if (offered("Anna Aim") == "intellect") ~= want then fail(who .. " in " .. (channel or "SAY")) end
		Mock.advance(65)
	end
	ask("Mort Other", false)
	ask("Hey Mort Other", false, "PARTY")
	ask("Mort", true)
	ask("Mort Defrette", true)
	ask("Hey Mort Defrette", true)
	ask("Mort Other", true, "WHISPER")
end)

check("a repeated first name replaces the request after a unit matched", "camelot", function(ns, names, hear, offered, fail)
	hear("Anna", "int pls", "Player-1-nameplate1")
	if not offered("Anna Aim") then fail("no first prompt") end
	hear("Anna", "buff pls", Mock.SECRET)
	local active, named = ns.StillAsked("Anna Aim", "intellect", GetTime())
	if not active or named then fail("the earlier request outlived a second message from the same sender") end
	if ns.StillAsked("Anna Other", "intellect", GetTime()) then fail("a repeated request lost its surname") end
	names.nameplate2 = { "Anna", "Aim" }
	if ns.AskedFor("nameplate2", ns.UnitFullName("nameplate2"), GetTime(), ns.CastableBuffs()) then
		fail("a different GUID took the repeated request")
	end
end)

check("an ambiguous repeat cannot erase two separate requests", "camelot", function(ns, names, hear, offered, fail)
	names.nameplate2 = { "Anna", "Other" }
	ns.addon:NAME_PLATE_UNIT_ADDED("NAME_PLATE_UNIT_ADDED", "nameplate2")
	hear("Anna", "int pls", "Player-1-nameplate1")
	hear("Anna", "int pls", "Player-1-nameplate2")
	if not offered("Anna Aim") or not offered("Anna Other") then fail("both Annas must first be matched") end
	hear("Anna", "buff pls", Mock.SECRET)
	for _, name in ipairs({ "Anna Aim", "Anna Other" }) do
		local _, named = ns.StillAsked(name, "intellect", GetTime())
		if not named then fail(name .. " lost the specific request") end
	end
end)

check("a foreign request waits for the right nameplate", "mainline", function(ns, names, hear, offered, fail)
	hear("Anna-Away", "int pls")
	if offered("Anna") then fail("a local namesake got the prompt") end
	ns.ServeRequest("Anna", "intellect")
	names.nameplate1 = { "Anna", "Away" }
	if not offered("Anna-Away") then fail("a local cast closed the foreign request") end
end)

check("an unqualified request does not move to another realm", "mainline", function(ns, names, hear, offered, fail)
	names.nameplate1 = { "Anna", "Away" }
	hear("Anna", "int pls")
	if offered("Anna-Away") then fail("the foreign namesake took the local request") end
	names.nameplate1 = { "Anna" }
	if not offered("Anna") then fail("the local request disappeared") end
end)

check("a matching home realm still replaces a paired request", "mainline", function(ns, _, hear, offered, fail)
	hear("Anna-Home", "int pls")
	if not offered("Anna") then fail("no prompt for our own realm") end
	hear("Anna-Home", "buff pls")
	local active, named = ns.StillAsked("Anna", "intellect", GetTime())
	if not active or named then fail("the earlier specific request won") end
	ns.ServeRequest("Anna", "intellect")
	if ns.StillAsked("Anna", "intellect", GetTime()) then fail("the repeated request survived a cast") end
end)

check("a foreign namesake is not the player", "mainline", function(_, names, hear, offered, fail)
	names.nameplate1 = { "Mort", "Away" }
	hear("Mort-Home", "int pls")
	if offered("Mort-Away") then fail("our own message made a request") end
	hear("Mort-Away", "int pls")
	if not offered("Mort-Away") then fail("the other Mort was ignored") end
end)

check("a linked item is no buff even in a polite line", "camelot", function(ns, _, hear, offered, fail)
	local line = "Mort, may I ask you for |H%s|h[Arcane Intellect]|h, please?"
	hear("Anna Aim", line:format("item:1234"))
	if offered("Anna Aim") then fail("the item became a request") end
	Mock.advance(65)
	hear("Anna Aim", line:format("spell:1459"))
	if not offered("Anna Aim") then fail("the spell link was lost too") end
end)
