-- What the package is made of: the tocs the game reads, and an install that
-- lacks one of its folders. The third pass of December 2026.
--
-- Every scenario name starts with "third-package:" so the mutations in
-- tests/mutations/third-package.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local SUFFIXES = { "", "_Camelot", "_Vanilla", "_TBC", "_Mists", "_Mainline" }
local MODULES = { "Achievements", "Combat", "MyBuffs", "Pets", "Services" }

local function slurp(path)
	local f = io.open(dir .. "/" .. path, "rb")
	if not f then return nil end
	local text = f:read("*a"):gsub("\r\n", "\n")
	f:close()
	return text
end

-- ------------------------------------------------------------------ the languages
-- Each translation is a megabyte the client would compile at every login: the
-- toc's condition keeps it to the clients it is for. A language missing from a
-- toc, or a condition naming other clients than the file answers for, leaves
-- its players in English without a word.
do
	local scenario = "third-package: every toc gives each translation to the clients its file answers for"
	Mock.reset()
	if load(scenario) then
		local codes = {}
		for code in (slurp("tools/build_locale.py") or ""):gmatch("\n    \"(%a%a%a%a)\": %(") do codes[#codes + 1] = code end
		if #codes < 8 then fail(scenario, "tools/build_locale.py's languages could not be read") end
		for _, suffix in ipairs(SUFFIXES) do
			local toc = slurp("Manners" .. suffix .. ".toc") or ""
			for _, code in ipairs(codes) do
				local guard = (slurp("Locales/" .. code .. ".lua") or ""):match("\nif (ns%.LOCALE[^\n]*) then return end\n") or ""
				local answers = {}
				for locale in guard:gmatch("ns%.LOCALE ~= \"(%a+)\"") do answers[#answers + 1] = locale end
				local want = "[AllowLoadTextLocale " .. table.concat(answers, ", ") .. "]"
				local line = toc:match("\n(Locales\\" .. code .. "%.lua[^\n]*)\n")
				if line ~= "Locales\\" .. code .. ".lua " .. want then
					fail(scenario, ("Manners%s.toc says %q for %s, whose file answers for %s"):format(
						suffix, tostring(line), code, table.concat(answers, ", ")))
				end
			end
			local init, first = toc:find("\nLocales\\Init.lua\n", 1, true), toc:find("AllowLoadTextLocale", 1, true)
			if not init or (first and first < init) then
				fail(scenario, "Manners" .. suffix .. ".toc does not load Locales\\Init.lua before the translations")
			end
		end
	end
	Mock.reset()
end

-- ------------------------------------------------------------------ the modules in the AddOns list
do
	local scenario = "third-package: the five modules wear the logo in the AddOns list"
	Mock.reset()
	if load(scenario) then
		for _, name in ipairs(MODULES) do
			for _, suffix in ipairs(SUFFIXES) do
				local path = ("Modules/%s/Manners_%s%s.toc"):format(name, name, suffix)
				local icon = (slurp(path) or ""):match("\n## IconTexture:%s*Interface\\AddOns\\Manners\\([^\n]+)\n")
				if not icon or not slurp(icon:gsub("\\", "/") .. ".tga") then
					fail(scenario, path .. " names no picture of ours: the list draws a red question mark")
				end
			end
		end
	end
	Mock.reset()
end
do
	local scenario = "third-package: the modules' tocs are for the same clients as the addon's own"
	Mock.reset()
	if load(scenario) then
		local want = (slurp("Manners.toc") or ""):match("\n## Interface:%s*([^\n]+)\n")
		for _, name in ipairs(MODULES) do
			local path = ("Modules/%s/Manners_%s.toc"):format(name, name)
			local got = (slurp(path) or ""):match("^## Interface:%s*([^\n]+)\n")
			if not want or got ~= want then
				fail(scenario, ("%s is for %s, Manners.toc for %s: the upload is marked for both"):format(
					path, tostring(got), tostring(want)))
			end
		end
	end
	Mock.reset()
end
