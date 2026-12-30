-- A tagged line remains one the player wrote even if its wording happens
-- to be in a ready-made set. The untagged version keeps the set's rules.
local _, H = ...
local function check(label, body)
	local scenario = "linescheck: " .. label
	Mock.reset()
	Mock.class = "PALADIN"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local random = math.random
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local speech = ns.db.profile.speech
		speech.enabled, speech.buffTags, speech.channel = true, true, "SAY"
		speech.onlyWhenReturning, speech.presetChoice = false, "custom"
		local name = H.full("Anna Aim")
		local entry = { name = name, short = name, reason = "nearby", class = "PRIEST",
			buff = ns.ResolveBuff(true), groupCast = { spellName = "Greater Blessing of Might" } }
		body(ns, speech, entry)
	end)
	math.random = random
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

check("the tagged Cheers keeps its half of the picks", function(ns, speech, entry)
	speech.phrases = "Safe travels.\n[Might] Cheers, {name}!"
	math.random = function() return 1 end
	assert(ns.PickPhrase(entry, 255) == "/say Cheers, " .. entry.name .. "!", "the matching line was demoted")
	entry.groupCast.spellName = "Greater Blessing of Wisdom"
	assert(ns.PickPhrase(entry, 255) == "/say Safe travels.", "another spell took the tag")
	speech.phrases = "Cheers, {name}!\nSafe travels."
	assert(ns.PickPhrase(entry, 255) == "/say Safe travels.", "the untagged fallback became a first choice")
end)

check("the tagged emote fits its exact budget", function(ns, speech, entry)
	speech.channel = "EMOTE"
	speech.phrases = "[Might] Cheers, {name}!"
	local want = "/emote Cheers, " .. entry.name .. "!"
	assert(ns.PickPhrase(entry, #want) == want, "the tag gained the preset's quotes")
	assert(ns.PickPhrase(entry, #want - 1) == nil, "the emote exceeded its budget")
	speech.phrases = "Cheers, {name}!"
	assert(ns.PickPhrase(entry, #want) == nil, "the preset lost its quotes")
end)
