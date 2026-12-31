-- The icons beside the options window's section titles (Options/Window/Layout.lua
-- and Modules/*/, SECTION_ICONS; WindowPage.lua, SectionIcon): 20 beside an
-- open title, 16 on a fold's head, the title moved over for each; dimmed while
-- every control of the section is greyed out; gone with the section; and a
-- section without one laid out as it always was.
--
-- Every scenario name starts with "section-icons:" so the mutations in
-- tests/mutations/section-icons.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- The shared icons by what they mean, as the sections must wear them.
local ICON = "Interface\\Icons\\"
local WANT = {
	["people.favours"] = "INV_Misc_Coin_01",
	["who.timing"] = "INV_Misc_PocketWatch_01",
	["self.when"] = "INV_Misc_PocketWatch_01",
	["general.minimap"] = "INV_Letter_06", ["profiles.share"] = "INV_Letter_15",
	["click.asking"] = "INV_Letter_15",
	["who.order"] = "Spell_Holy_SurgeOfLight", ["people.first"] = "Spell_Holy_SurgeOfLight",
	["combat.rota"] = "INV_Misc_Key_03",
	["quiet.towns"] = "Spell_Arcane_PortalStormWind", ["quiet.busy"] = "Ability_Mount_RidingHorse",
	["combat.buttons"] = "Spell_Shadow_RaiseDead",
	["people.skip"] = "Spell_Nature_Sleep",
}
-- Every titled section that wears one whatever the class and client.
local WORN = {
	general = { "minimap" }, diagnostics = { "support" },
	who = { "cast", "order", "orderClass", "topUps", "beyond", "castFine", "timing" },
	people = { "group", "first", "skip", "never", "favours" },
	quiet = { "towns", "busy" },
	click = { "thanks", "line", "asking" },
	profiles = { "pick", "start", "auto", "share" },
	combat = { "rota", "buttons" },
	self = { "myself", "when", "weapons", "items", "use", "custom" },
	services = { "water", "food", "target", "portals", "healthstone", "summon", "soulstone", "slowfall",
		"levitate", "waterwalking" },
	achievements = { "notifications", "character" },
}

-- A texture of a spell that says which spell it was asked for.
local SPELL = 1000000

-- The client's C_Spell with its textures answered by `texture`. The mock makes
-- the table anew at every read, so it is put in the global's own place (and
-- taken out by `with`).
local function spellTextures(texture)
	rawset(_G, "C_Spell", nil)
	local real = C_Spell
	rawset(_G, "C_Spell", setmetatable({ GetSpellTexture = texture }, { __index = real }))
end

-- opts.class (default MAGE), opts.all (every spell known), opts.before(ns)
-- (before the window opens for the first time), opts.page.
local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	Mock.class = opts.class or "MAGE"
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		-- After the load, which puts the client's own answers back.
		if opts.all then Mock.knownSpells = setmetatable({}, { __index = function() return true end }) end
		spellTextures(function(id) return SPELL + id end)
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		if opts.before then opts.before(ns) end
		ns.OpenOptions(opts.page or "people")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "C_Spell", nil)
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function layoutSection(ns, key)
	for _, section in ipairs(ns.WindowLayout.pages[key:match("^(%a+)%.")].sections) do
		if section.key == key then return section end
	end
	error("no section " .. key)
end

-- The section as the window built it, on its own page.
local function built(UI, key)
	for _, sec in ipairs(UI.Model(key:match("^(%a+)%.")).sections) do
		if sec.key == key then return sec end
	end
	error("the window has no section " .. key)
end

-- Where a region's one point puts it.
local function at(region)
	local p = region.points and region.points[1] or {}
	return p[4], p[5]
end

local function iconOf(section)
	local icon = section.icon
	if type(icon) == "function" then return icon() end
	return icon
end

-- ------------------------------------------------------------------ drawing
do
	local scenario = "section-icons: an icon stands on a fold's row, the name moved over for it, and none beside a heading"
	with(scenario, {}, function(ns, UI)
		local open, fold = built(UI, "people.group"), built(UI, "people.first")
		if open.icon then fail(scenario, "the heading My party and raid has an icon") end
		local b = fold.button
		if not (b and b:IsShown() and b.icon and b.icon:IsShown()) then
			fail(scenario, "the fold Who comes first has no icon on its row")
		else
			local ix, lx = at(b.icon), at(b.label)
			if b.icon:GetTexture() ~= layoutSection(ns, "people.first").icon then
				fail(scenario, "the fold wears " .. tostring(b.icon:GetTexture()))
			end
			if b.icon:GetWidth() ~= 26 or ix ~= 16 or lx ~= 54 then
				fail(scenario, ("a fold's icon is %s wide at %s, its name at %s"):format(
					tostring(b.icon:GetWidth()), tostring(ix), tostring(lx)))
			end
		end
	end)
end

do
	local scenario = "section-icons: a game icon loses its border by path or by file id, and the addon's own art is drawn whole"
	with(scenario, { before = function(ns)
		-- A live spell's icon is a file id.
		layoutSection(ns, "people.skip").icon = function() return 135932 end
		layoutSection(ns, "people.favours").icon = "Interface\\AddOns\\Manners\\Textures\\Manners64"
	end }, function(_, UI)
		local function want(key, coords)
			local tex = built(UI, key).button.icon
			if not tex:IsShown() then fail(scenario, key .. " shows no icon") return end
			local got = table.concat(tex._texCoord or {}, " ")
			if got ~= coords then fail(scenario, key .. " draws " .. tostring(tex:GetTexture()) .. " at " .. got) end
		end
		want("people.favours", "0 1 0 1")
		want("people.first", "0.08 0.92 0.08 0.92")
		want("people.skip", "0.08 0.92 0.08 0.92")
	end)
end

do
	local scenario = "section-icons: a fold with no icon, or whose function gives none, has its name at the edge"
	with(scenario, { before = function(ns)
		layoutSection(ns, "people.first").icon = nil
		layoutSection(ns, "people.skip").icon = function() error("no such spell") end
	end }, function(_, UI)
		for _, key in ipairs({ "people.first", "people.skip" }) do
			local b = built(UI, key).button
			if b.icon:IsShown() or at(b.label) ~= 16 then
				fail(scenario, key .. " has its name at " .. tostring(at(b.label)))
			end
		end
	end)
end

do
	local scenario = "section-icons: the icon dims while every control of its section is greyed out, and only then"
	with(scenario, {}, function(ns, UI)
		local real, off = ns.WindowBind.Disabled, {}
		local spared
		ns.WindowBind.Disabled = function(item)
			if off[item.path:match("^%w+%.[%w_]+$") or ""] then return true end
			return real(item)
		end
		local other, fold = built(UI, "people.skip"), built(UI, "people.first")
		local ok, err = pcall(function()
			local function dimmed(tex) return tex._desaturated == true and tex:GetAlpha() == 0.55 end
			local function bright(tex) return not tex._desaturated and tex:GetAlpha() == 1 end
			if not (bright(other.button.icon) and bright(fold.button.icon)) then
				fail(scenario, "an icon is dim over controls that can be used")
			end
			for _, sec in ipairs({ other, fold }) do
				for _, e in ipairs(sec.entries) do
					if e.isControl and e.visible then off[e.path], spared = true, e.path end
				end
			end
			UI.Refresh()
			if not dimmed(other.button.icon) then fail(scenario, "every switch of Players to skip is greyed and its icon is not") end
			if not dimmed(fold.button.icon) then fail(scenario, "every switch of the fold is greyed and its icon is not") end
			-- One of them back, and the icon with it.
			off[spared] = nil
			UI.Refresh()
			if not bright(fold.button.icon) then fail(scenario, "one switch can be used and the fold's icon is still dim") end
			if not dimmed(other.button.icon) then fail(scenario, "the other section's icon came back with it") end
		end)
		ns.WindowBind.Disabled = real
		if not ok then error(err, 0) end
	end)
end

do
	local scenario = "section-icons: an icon goes with its page"
	with(scenario, {}, function(_, UI)
		local fold = built(UI, "people.first")
		if not (fold.button:IsVisible() and fold.button.icon:IsShown()) then fail(scenario, "no icon to begin with") end
		UI.ShowPage("quiet")
		if fold.button:IsShown() then fail(scenario, "the fold stayed over another page") end
	end)
end

-- ------------------------------------------------------------------ the layout
do
	local scenario = "section-icons: every section that is to wear an icon has one, the same meaning the same icon"
	with(scenario, { class = "WARLOCK" }, function(ns)
		for page, names in pairs(WORN) do
			for _, name in ipairs(names) do
				local key = page .. "." .. name
				-- A retail warlock gives nobody a buff: how early one is given again stands on Myself
				-- there (Modules/MyBuffs/Layout.lua).
				local moved = ns.WindowLayout.gives == false and (key == "who.topUps" or key == "who.timing")
				local ok, icon = true, "moved"
				if not moved then ok, icon = pcall(iconOf, layoutSection(ns, key)) end
				if not ok or icon == nil then fail(scenario, key .. " has no icon: " .. tostring(icon)) end
				if not moved and WANT[key] and icon ~= ICON .. WANT[key] then
					fail(scenario, key .. " wears " .. tostring(icon) .. ", not " .. WANT[key])
				end
			end
		end
		-- An untitled section (a card, a lead, a page's width) takes none.
		for _, page in pairs(ns.WindowLayout.pages) do
			for _, section in ipairs(page.sections) do
				if section.icon ~= nil and not (section.title or section.header) then
					fail(scenario, section.key .. " has no title and an icon")
				end
			end
		end
	end)
end

do
	local scenario = "section-icons: a hunter's pet page wears its icons"
	with(scenario, { class = "HUNTER" }, function(ns)
		for key, icon in pairs({ ["pet.care"] = ICON .. "Ability_Hunter_MendPet",
			["pet.moments"] = ICON .. "Spell_Nature_Regeneration" }) do
			if layoutSection(ns, key).icon ~= icon then
				fail(scenario, key .. " wears " .. tostring(layoutSection(ns, key).icon))
			end
		end
	end)
end

-- ------------------------------------------------------------------ live icons
do
	local scenario = "section-icons: What to cast wears the buff it casts, and the pinned one before the first"
	with(scenario, { class = "PRIEST", all = true, page = "who" }, function(ns, UI)
		local realInfo = ns.BuffInfo
		ns.BuffInfo = function(buff)
			return buff and { known = true, name = tostring(buff.key), icon = "icon of " .. tostring(buff.key) }
		end
		local ok, err = pcall(function()
			local function icon(sec) return sec.def.icon() end
			local section, sec = layoutSection(ns, "who.cast"), built(UI, "who.cast")
			local first = ns.CastableBuffs()[1]
			if not first then error("this priest can cast nothing") end
			UI.Refresh()
			if icon(sec) ~= "icon of " .. first.key then
				fail(scenario, "with nothing pinned it wears " .. tostring(icon(sec)))
			end
			-- Shadow Protection, or the priest's last buff where he has no such
			-- spell for others: Fear Ward on Mists, and retail's only one.
			local buffs = ns.GetClassBuffs("PRIEST")
			local pin = (ns.FindBuff("PRIEST", "shadow") or buffs[#buffs]).key
			ns.db.profile.buff.choice = pin
			UI.Refresh()
			if icon(sec) ~= "icon of " .. pin then
				fail(scenario, "with " .. pin .. " pinned it wears " .. tostring(icon(sec)))
			end
			ns.BuffInfo = function() return nil end
			if section.icon() ~= ICON .. "Spell_Holy_WordFortitude" then
				fail(scenario, "with no buff to read it wears " .. tostring(section.icon()))
			end
		end)
		ns.BuffInfo = realInfo
		if not ok then error(err, 0) end
	end)
end

do
	local scenario = "section-icons: a service wears its own spell's icon, and a known file while the client gives none"
	with(scenario, { class = "MAGE", all = true, page = "services" }, function(ns)
		local services = ns.Courtesy.AuditData().services
		for key, spell in pairs({ ["services.water"] = services.water.rows[1].spell,
			["services.food"] = services.food.rows[1].spell, ["services.portals"] = services.portal.spells[1] }) do
			local got = layoutSection(ns, key).icon()
			if got ~= SPELL + spell then
				fail(scenario, key .. " wears " .. tostring(got) .. ", not spell " .. tostring(spell) .. "'s")
			end
		end
		-- My target offers water and food: no spell of its own to wear.
		if layoutSection(ns, "services.target").icon() ~= ICON .. "INV_Drink_07" then
			fail(scenario, "My target wears " .. tostring(layoutSection(ns, "services.target").icon()))
		end
		spellTextures(function() return nil end)
		if layoutSection(ns, "services.water").icon() ~= ICON .. "INV_Drink_18" then
			fail(scenario, "with no texture from the client, water wears "
				.. tostring(layoutSection(ns, "services.water").icon()))
		end
	end)
end

do
	local scenario = "section-icons: a service's spell is looked up once for each probe, not at every repaint"
	with(scenario, { class = "MAGE", page = "services" }, function(ns, UI)
		local rows = ns.Courtesy.AuditData().services.water.rows
		local water = layoutSection(ns, "services.water")
		local function wears(spell, when)
			if water.icon() ~= SPELL + spell then
				fail(scenario, when .. " water wears " .. tostring(water.icon()) .. ", not spell " .. spell .. "'s")
			end
		end
		wears(rows[#rows].spell, "with no rank learned")
		-- The spellbook and the services' table, counted while the page is drawn again.
		local known, audit, asked = ns.SpellKnown, ns.Courtesy.AuditData, 0
		ns.SpellKnown = function(...) asked = asked + 1 return known(...) end
		ns.Courtesy.AuditData = function(...) asked = asked + 1 return audit(...) end
		local ok, err = pcall(function()
			UI.Refresh()
			wears(rows[#rows].spell, "drawn again")
		end)
		ns.SpellKnown, ns.Courtesy.AuditData = known, audit
		if not ok then error(err, 0) end
		if asked > 0 then fail(scenario, "a repaint asked for the spells " .. asked .. " times") end
		-- A rank trained is worn after the probe that follows it.
		Mock.knownSpells = setmetatable({}, { __index = function() return true end })
		ns.Guard("probe", ns.ProbeCapabilities)
		wears(rows[1].spell, "with every rank learned")
	end)
end

do
	local scenario = "section-icons: a service's icon comes from the older call on a client without C_Spell's"
	with(scenario, { class = "SHAMAN", all = true, page = "services" }, function(ns)
		local spell = ns.Courtesy.AuditData().services.waterwalking.spell
		local real = rawget(_G, "GetSpellTexture")
		spellTextures(false)
		rawset(_G, "GetSpellTexture", function(id) return SPELL + id end)
		local got = layoutSection(ns, "services.waterwalking").icon()
		rawset(_G, "GetSpellTexture", real)
		if got ~= SPELL + spell then fail(scenario, "Water Walking wears " .. tostring(got)) end
	end)
end
