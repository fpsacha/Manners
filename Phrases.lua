-- Manners -- the "In character" phrase set.
--
-- The other sets are a list of lines the player can read and edit in the phrase
-- box. This one is chosen at the moment of the click instead, from lines written
-- for the player's own people and side, and for why the buff is going out:
-- thanking somebody who buffed you first, answering somebody who asked, or
-- offering it unasked. A dwarf says something a dwarf would say.
--
-- And it listens to the moment, which is where the best lines come from: the
-- speaker's class, the spell going out, the spell they gave you when this is a
-- thank-you (and what that spell does), how often the two of you have traded
-- this session, whether this is a city, the wilds, a dungeon or a battlefield,
-- the hour (and whether it is the speaker's people's hour), and the class of
-- the person being helped. Each of those is a pool of lines below; a pool
-- joins the draw only when the moment is known to be its moment, and anything
-- the client will not say (a secret, a missing function, a throw) simply
-- leaves its pool out. See RP.Pick for how the pools are weighed against each
-- other, and for the short memory that keeps a line from being heard twice in
-- a row.
--
-- It is active while "In character" is the chosen set and the box still holds
-- the examples it put there; editing the box makes the lines the player's own,
-- as editing any set does. Speech.lua's ns.PickPhrase and ns.PhraseSetText ask this
-- file, and do exactly what they did before whenever it is not the chosen set,
-- or not loaded at all.
--
-- Somebody else's race is asked for one thing, whether they are kin, and their
-- class for one more, which lines about helping their class apply; on this
-- client both are often secrets, and then neither is used.
--
-- Adding lines: every line is a whole L["..."] literal in the pool it belongs
-- to, in the shape the tables below already have. A pool may hold any number;
-- more lines add variety, not airtime (see RP.SPREAD). {name} is their short
-- name and {buff} the spell going out; {gift} is for RP.TRADE and RP.GIFT
-- alone, the only pools that join when somebody has given you something.

local _, ns = ...

local RP = {}
ns.InCharacter = RP

-- Read through a proxy that remembers each translation's English key, because
-- the box keeps whatever language it was filled in: a player who picks the set
-- before the lines are translated has English examples saved, and they must
-- still count as untouched once a later release translates them. The proxy
-- only forwards: every key reaching it is written below as a whole L["..."]
-- literal, which is what the translation audit collects.
--
-- A line reworded in English may be translated as it was, and then the new
-- and the old English are one text. The pools are read before RP.LEGACY, so
-- ENGLISH_NOW keeps the first key read, for the pools as they are, and
-- ENGLISH the last, for the pools before the rewording (RP.BEFORE) and what
-- RP.LEGACY holds.
local ENGLISH, ENGLISH_NOW = {}, {}
local L = setmetatable({}, {
	__index = function(_, key)
		local translated = ns.L
		local text = translated[key]
		ENGLISH[text] = key
		if ENGLISH_NOW[text] == nil then ENGLISH_NOW[text] = key end
		return text
	end,
})

-- UnitRace's second return, the untranslated file name, to the people whose
-- lines it speaks. Allied races share their parent people's voice: a Mag'har
-- says Lok'tar as readily as any orc. The Haranir, new with Midnight, have
-- had lines of their own since 1.7.2, written from what Blizzard has published
-- of them (warcraft.wiki.gg's Haranir and Harandar pages and the quests they
-- cite); a race missing here speaks with its faction's voice and the general
-- lines, which is better than guessing at a culture. The file name is the
-- client's ChrRaces.ClientFileString, not the race's name: "Scourge" for the
-- Forsaken, "EarthenDwarf" for the Earthen, and "Harronir" for the Haranir
-- (wago.tools ChrRaces 86 and 91; Blizzard's own glue screens say HARRONIR).
RP.FAMILY = {
	Dwarf = "dwarf", DarkIronDwarf = "dwarf", EarthenDwarf = "dwarf",
	Human = "human", KulTiran = "human",
	NightElf = "nightelf",
	VoidElf = "voidelf",
	Gnome = "gnome", Mechagnome = "gnome",
	Draenei = "draenei", LightforgedDraenei = "draenei",
	Worgen = "worgen",
	Orc = "orc", MagharOrc = "orc",
	Scourge = "forsaken",
	Tauren = "tauren", HighmountainTauren = "tauren",
	Troll = "troll", ZandalariTroll = "troll",
	BloodElf = "bloodelf",
	Nightborne = "nightborne",
	Goblin = "goblin",
	Vulpera = "vulpera",
	Pandaren = "pandaren",
	Dracthyr = "dracthyr",
	Harronir = "haranir",
}

-- Marks on lines that are true only of some moments, by the line: Back says
-- that something is given back, which the whispered thank-you to somebody you
-- can't buff back never does (Speech.lua, ns.ThankWhisper); Mana speaks of the
-- speaker's own mana or spells; Swing sends the one helped off to hit things.
-- RP.Pick leaves a marked line out where it would be untrue. Marked where they
-- stand, like RP.ABOUT's, since a pool's first lines are the box's examples.
RP.BACK, RP.MANA, RP.SWING = {}, {}, {}
local function Marks(set)
	return function(text)
		set[text] = true
		return text
	end
end
local Back, Mana, Swing = Marks(RP.BACK), Marks(RP.MANA), Marks(RP.SWING)

-- Lines an allied race leaves out: it shares its parent people's voice
-- (RP.FAMILY), not their life story. The Earthen have no mother, the Lightforged
-- never fled the Legion, the Zandalari are not Darkspear. By UnitRace's file
-- name and the English line; the box's examples stay as they are.
RP.NOT_SAID_BY = {
	ZandalariTroll = {
		["Beat me to it, {name}! Darkspear hate bein' second. Now we're even."] = true,
		["I'll tell all of Sen'jin 'bout ya, {name}. Makes a change from crabs."] = true,
		["Old Sen'jin said a gift is a promise, {name}. I keep mine. Here."] = true,
		["Back on da Echo Isles that earned a feast, {name}. Here's da short version."] = true,
		["Nice, {name}. Darkspear pay back quick. We got places to be. Mostly da beach."] = true,
		["No problem, {name}. Darkspear always got time for a friend. And a nap."] = true,
		["Sure, {name}. Hold still, like a fisherman at Sen'jin waitin' on a bite."] = true,
		["Take this, {name}. Darkspear never send a friend off empty-handed."] = true,
		["Darkspear know what it is to need a friend far from home, {name}. Here."] = true,
		["From Sen'jin Village, {name}. Smells a bit like fish. Works fine, though."] = true,
		["Da Echo Isles are in our blood, {name}, yours and mine. Here's a bit of home."] = true,
		["Sen'jin will hear of this one, {name}. With this, it gets a happy endin'."] = true,
		["Darkspear fight together or not at all, {name}, and share da mojo. Here."] = true,
	},
	MagharOrc = {
		["We once took strength from demons, {name}. Yours comes on far better terms."] = true,
		["The camps taught us who our friends are, {name}. You're one. Here."] = true,
		["We were slaves once, {name}. Now we choose whom we help. Today, it's you."] = true,
	},
	EarthenDwarf = {
		["Come to Ironforge, {name}. Me mam'll feed ye till ye can't stand. Thank ye!"] = true,
		["Keep yer powder dry and yer friends closer, me da said. Here, {name}."] = true,
		["Take this, {name}. Me grandad fought three wars with a pickaxe and this."] = true,
		["Ask a Bronzebeard, {name}, and ye get it with both hands. Here."] = true,
		["Yer cousin's cousin wed mine, {name}, I'd wager. Family gets the good stuff."] = true,
		["Me grandmother'd climb out of her tomb if I did any less fer kin, {name}."] = true,
	},
	DarkIronDwarf = {
		["Me cousins down Blackrock way would've set it alight first, {name}. Fer luck."] = true,
		["Ask a Bronzebeard, {name}, and ye get it with both hands. Here."] = true,
	},
	Mechagnome = {
		["Oh, thank you, {name}! I haven't felt this good since before the troggs."] = true,
		["Thanks, {name}! Ironforge has been good to us gnomes, and so have you."] = true,
		["Ironforge took us gnomes in when we needed it, {name}. I'm passing it along."] = true,
		["Here, {name}. One day we'll walk back into Gnomeregan together, lights on."] = true,
	},
	KulTiran = {
		["Job's done, {name}! My grandad built half of Stormwind saying that. Thanks."] = true,
		["Gladly, {name}. Elwynn folk never turn away a neighbour, armour and all."] = true,
		["Of course, {name}. Stormwind raised me on the Light, porridge and saying yes."] = true,
		["Right away, {name}. At Northshire we answered before the second bell."] = true,
		["There, {name}. Stormwind taught me to march and to mind who marches with me."] = true,
	},
	LightforgedDraenei = {
		["Thank you, {name}. I've fled demons across the stars, but never from a debt."] = true,
		["Of course, {name}. I've outrun the Burning Legion; I can manage this."] = true,
		["Millennia on the run, {name}. Sharing the Light with friends is nicer."] = true,
		["Take this; stay close, {name}. We draenei are very good at leaving in a hurry."] = true,
	},
	HighmountainTauren = {
		["In Mulgore we return a gift before the grass under it grows back, {name}."] = true,
		["Bloodhoof Village will hear of this at supper, {name}. Thank you."] = true,
		["Cairne taught us to honour every kindness, {name}, and so I do."] = true,
		["In Thunder Bluff we'd beat a drum for that, {name}. Imagine it. Thank you."] = true,
		["Thank you, {name}. If you pass through Mulgore, ask for me. The big one."] = true,
		["From the high mesas of Thunder Bluff, {name}, where even the wind is friendly."] = true,
	},
}

-- Each people's lines by what the moment is: "thanks" for returning a favour,
-- "asked" for answering a request, "offer" for a buff nobody asked for, "group"
-- for somebody in your own party -- no road, no stranger, no "well met" to a
-- person you have fought beside for an hour -- and "kin" for somebody of the
-- same people. A people with the hour in its bones (the night elves' night,
-- the pandaren's breakfast) has "night" or "morning" lines too, heard next to
-- everybody's at that hour (RP.TIME). A people with a city of its own in
-- RP.HOME may have "city" lines, said there in place of anybody's (RP.PLACE),
-- and "outsider" lines, by moment, about how other peoples take to it, which
-- join that moment's lines for somebody who is not kin, away from home. A kin
-- line joins whichever of the others is being said, so it greets nobody:
-- "well met" is wrong to somebody who just buffed you. No line says "buff"
-- either -- the set is in character, and {buff} is the spell's own name.
--
-- The first few lines of a pool are the phrase box's examples (RP.Examples
-- says how many of which), and a box players have saved is recognised by
-- them: reword or reorder those and every box saved with them reads as the
-- player's own lines, and In character stops. Add new lines after them, and
-- a reworded example goes into RP.LEGACY.reworded as it read before (the
-- second rewording's into RP.LEGACY.reworded2).
-- RP.LEGACY also keeps the lines beta.9 saved, which have been rewritten since.
RP.RACE = {
	dwarf = {
		thanks = {
			L["Thank ye kindly, {name}! First round's on me when we're back at the forge."],
			L["Much obliged, {name}. Ye've a friend in the mountain now."],
			L["Thank ye, {name}! I'd have been fine without it, mind. But thank ye."],
			L["Bless ye, {name}! I'd hug ye, but ye'd be needin' a healer after."],
			Back(L["Paid back already, {name}. Quicker than I've ever settled a bar tab."]),
			L["I'll tell this at the Thunderbrew like ye saved me life, {name}. Thank ye!"],
			Back(L["Grand, {name}! I'd carve ye a statue, but this is quicker."]),
			L["The Titans made us of stone, {name}, but that still touched me. Thank ye."],
			Back(L["Thank ye, {name}. Back at ye, before me pride notices I needed it."]),
			Back(L["Thank ye, {name}. Muradin said a debt left unpaid rusts. Here, before it does."]),
			L["Thank ye, {name}. Even me ram looked impressed, and he hates everybody."],
			L["The Explorers' League'll ask where ye dug up such manners, {name}. Thanks!"],
			L["Thank ye, {name}. Warmed me right down to me boots, that did."],
			Back(L["Mined half o' Khaz Modan, {name}. Never struck a vein that rich. Yer cut."]),
			L["Like a Kharanos hearth in a Dun Morogh blizzard, that, {name}. Thank ye."],
			Back(L["Came back to ye like a Wildhammer's stormhammer, {name}. Less painful, mind."]),
			L["Come to Ironforge, {name}. Me mam'll feed ye till ye can't stand. Thank ye!"],
			Back(L["Checked it fer gunpowder out o' habit, {name}. Clean as a whistle. Here's yers!"]),
			L["Thank ye, {name}. Ye'll be the talk o' the Great Forge tonight."],
			L["Not even Magni could've done that kinder, {name}. Louder, aye. Thank ye."],
			L["Thank ye, {name}. I'd offer me beard as surety, but I'm terrible fond of it."],
			Back(L["Back at ye, {name}, quick as a ram goin' downhill. Stoppin' is the hard part."]),
			L["Thank ye, {name}. Ye'd make a fine honorary dwarf. We'll work on yer singin'."],
			L["Thank ye, {name}. If ye ever need a tunnel dug, I'm yer dwarf."],
			Back(L["Keep yer powder dry and yer friends closer, me da said. Here, {name}."]),
		},
		asked = {
			L["Aye, {name}, ye only had to ask. Hold still now, like a good anvil."],
			L["Say no more, {name}. Stone and steel, here it comes."],
			L["Ask a dwarf fer help, {name}, and ye'll get it. Loudly."],
			L["Right, {name}. Brace yerself; I do everything like I'm swingin' a hammer."],
			L["Aye, {name}, and a story about it ye didn't ask fer. Where to begin..."],
			L["One {buff}, pulled fresh like a proper pint, {name}."],
			L["Done, {name}. Dwarven work: over-built, under-priced and guaranteed."],
			L["Easy, {name}. Last time I helped a gnome, it cost me both eyebrows."],
			L["Aye, {name}. Mountain kings never refuse. I'm more a foothill, but same rule."],
			L["Tempered and quenched, {name}. Mind, it's still hot."],
			L["Done afore ye finished, {name}. Dwarves hear 'please' through solid rock."],
			L["Aye, {name}. In Dun Morogh ye help quick, or ye both freeze standin' there."],
			L["Aye, {name}. Ye'll feel it in yer boots first. That's how ye know it's dwarven."],
			L["Aye, {name}. Say no, and ye'd ask a gnome, and then I'd feel responsible."],
			L["Course, {name}. A dwarf who won't help is no dwarf. Just a short, grumpy rock."],
			L["Mountaineer's promise, {name}: done right, done once. Mostly."],
			L["Fer you, {name}? Easy as findin' ale in Ironforge."],
			L["Ask a Bronzebeard, {name}, and ye get it with both hands. Here."],
			L["Aye, {name}. Stand on that rock while I see to ye. Good rock, that. Granite."],
			L["Aye, {name}. In the mines, ye shout and somebody comes runnin'. Here I am."],
		},
		offer = {
			L["Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me."],
			L["Off ye go, {name}, with a wee blessin' from me. Steady as the mountain."],
			L["Here, {name}. Ale's for after; this is for before."],
			L["Magni'd melt down his crown fer a friend, {name}. This is the cheaper option."],
			L["A dwarf's got yer back, {name}. Well, yer knees. Close enough."],
			L["Take this, {name}. If a trogg bothers ye, tell it a dwarf sent ye. Then run."],
			L["If it wears off, {name}, give it a good thump. That's how we fix everything."],
			L["Take this, {name}. I'd give ye some stubbornness too, but I'm usin' all mine."],
			L["That'll warm ye, {name}. Mind the wendigos: big, hairy and grumpy. Like me."],
			L["Take this, {name}. Me grandad fought three wars with a pickaxe and this."],
			L["Dwarven make, {name}. Drop it off Thandol Span and it'd still work. Don't."],
			L["Stonewrought Dam holds back a whole loch, {name}. This'll hold ye together."],
			L["Won't keep yer boots dry in the Wetlands, {name}. Nothin' does. The rest, aye."],
			L["Old miner's rule, {name}: never go down a hole without a lamp, a mate and this."],
			L["Brann Bronzebeard went explorin' with less, {name}, and wrote three books."],
			L["Mountaineers swear by it, {name}. Ye'll climb no better, but land softer."],
			L["Ironforge's gates have never fallen, {name}. Neither should ye. Take this."],
			L["Me cousins down Blackrock way would've set it alight first, {name}. Fer luck."],
			L["Off to Uldaman, {name}? Take this, and touch nothin' with runes on it."],
			L["Fer the road, {name}. It's no keg o' Thunderbrew, but it travels better."],
			L["A gift from under the mountain, {name}. Mind yer head on the way out."],
			L["A rifleman needs dry powder and a good mate, {name}. I'm the mate. Here."],
			L["If yer road passes Grim Batol, {name}, keep walkin'. And take this."],
			L["From one explorer to another, {name}. The League'll want yer notes after."],
			L["If ye ride a gryphon, {name}, hold on with yer knees and yer prayers. Here."],
			L["A dwarf never lets a friend walk into the dark unready, {name}. Take this."],
		},
		kin = {
			L["Stone and hammer keep ye, cousin {name}!"],
			L["Three Hammers, one round, and this one's on me, cousin {name}!"],
			L["Yer cousin's cousin wed mine, {name}, I'd wager. Family gets the good stuff."],
			L["Two dwarves, and one of us freshly blessed, {name}. Pity whatever's in our way."],
			L["Bronzebeard, Wildhammer, Dark Iron, Earthen, {name}: one family. Here, cousin."],
			L["Here, {name}. Between the pair of us now, we could out-stubborn a mountain."],
			L["Me grandmother'd climb out of her tomb if I did any less fer kin, {name}."],
			L["The Titans carved us from the same rock, {name}, so here's a chip off mine."],
			L["Kin's kin, {name}, far from the mountain or under it. This is how we mind ours."],
		},
		group = {
			L["There, {name}, that'll see ye through. Stand behind me. Aye, I know. Crouch."],
			L["Right, {name}: ye get this, I take the front, and we argue about loot after."],
			L["Here, {name}. If I sing after this, the fight's gone well. Or very badly."],
			L["Dwarves never leave a mate behind, {name}, nor without a blessin'. Nor a keg."],
			L["There, {name}. Beards out! Them without beards, look fierce. This helps."],
			L["Knocked on the nearest rock fer luck, {name}, and put the luck on ye. Solid."],
			L["Here, {name}, from me pack. It's mostly gunpowder in there. And a sandwich."],
			L["That'll hold ye, {name}. Dwarves don't retreat. Our legs aren't built fer it."],
			L["Take this, stay close, {name}. If it goes dark, follow the cursin'. That's me."],
			L["Ye're sorted, {name}. Dwarves always know which way is down. Up's yer problem."],
			L["Here, {name}. Anythin' o' stone, let me talk to it first. Might be a cousin."],
			L["There, {name}, that'll take a knock. If the ceilin' creaks, I'll tell ye."],
			L["There, {name}, some mountain fer ye. I'll hold the line. Mountains don't move."],
			L["That'll steady yer ankles, {name}. Troggs go fer ankles. Mine, mostly."],
			L["There, {name}, fer yer poor head. Low beams. Never met one meself."],
			L["A hammer, a grudge, a good breakfast, and this fer ye, {name}. We'll be fine."],
			L["Ironforge's carvers never quit halfway, {name}. Nor does a dwarf's blessin'."],
			L["Keep up, {name}! There's a spring in yer step now. Short legs; we never stop."],
		},
		morning = {
			L["Mornin', {name}! Too early for ale. Almost. Have this first."],
			L["Up with the forge fires, {name}! A dwarf's day starts with a hammer and this."],
			L["Early, {name}? Nonsense. The mine's been open two hours. Here."],
			L["Mornin', {name}. Me eyes are still abed, but me hands knew to give ye this."],
			L["Mornin', {name}. Porridge, a pipe and this. The other two are mine."],
			L["The rams had me up at dawn, {name}. Headbutted the door till I came out. Here."],
			L["Mornin', {name}. Ears still ringin' from last night's singin'. Here."],
		},
		pet = {
			L["Steady, {name}. Ye've a better nose than any dwarf in Ironforge."],
			L["That's the spot, {name}. Ye've earned a scratch, and a share o' me jerky."],
			L["Easy now, {name}. The road's long, but we've stout hearts between us."],
			L["Come, {name}. We'll find a warm fire and a cold mountain, in that order."],
			L["Good beast, {name}. Bronzebeard himself would want ye on his hunt."],
		},
		petpraise = {
			L["Well fought, {name}! Ye've the heart of a mountain, so ye have."],
			L["Ha! Grand work, {name}. I'll tell it at the Thunderbrew with ye in it."],
			L["That's me partner! Fine work, {name}. Not a trogg could've stood it."],
			L["Ha! Brilliant, {name}! That one'll never trouble Dun Morogh again."],
			L["Grand work, {name}. Ye fight like a Wildhammer, an' smell like one too."],
		},
		petcomfort = {
			L["Easy, {name}, easy. I've got ye. Rest a while."],
			L["There now, {name}. Ye're tougher than granite, but rest anyway."],
			L["Shh, {name}. Nothin' gets past me while ye catch yer breath."],
			L["Hold on, {name}. Stout heart, stout beast. Ye'll mend."],
			L["Rest yer paws, {name}. I'll keep the beasties off ye."],
		},
	},
	human = {
		thanks = {
			Back(L["My thanks, {name}. Let me return the kindness before a bard gets it wrong."]),
			L["Kindly done, {name}. Let no one say we forget a friend."],
			L["Thank you, {name}. I'd knight you, but apparently I 'need permission'."],
			Back(L["Repaid on the spot, {name}. In Stormwind that'd take three forms and a stamp."]),
			Back(L["Thanks, {name}. Prompter than Stormwind ever paid its stonemasons."]),
			Back(L["Much obliged, {name}. Mother said always return a kindness. And the dish."]),
			L["Thank you, {name}. In Elwynn, no kindness goes home unanswered."],
			Back(L["You shame me, {name}; I should have thought of it first. Allow me."]),
			L["Heartier than Westfall Stew, {name}, and I've wept over that stew. Thank you."],
			L["Thank you, {name}. I'll tell Marshal Dughan. He won't care, but I'll tell him."],
			L["Job's done, {name}! My grandad built half of Stormwind saying that. Thanks."],
			L["Lakeshire will finish its bridge before I forget this, {name}. So, never."],
			Back(L["Kul Tirans say a kindness goes back on the next tide, {name}. There it goes."]),
			L["Thank you, {name}. Northshire's brothers would call that the Light at work."],
			L["Not since Mum packed my lunches, {name}, have I felt so looked after. Thanks."],
			L["Into my memoirs, {name}. Chapter nine: 'Everyone Was Lovely'. Thank you."],
			L["I'll toast you at the Pig and Whistle, {name}. Then the pig. Then the whistle."],
			L["Thanks, {name}. My next horse gets your name. He'll be a very good horse."],
			Back(L["I owe you a pint at the Lion's Pride, {name}. This will tide you over."]),
			L["Much obliged, {name}. In Elwynn that's neighbourly. Out here, it's heroic."],
			Back(L["Thanks, {name}. We humans don't live long enough to leave a kindness waiting."]),
			L["Thanks, {name}. If the Stockade held folk for kindness, you'd be in for life."],
			L["By the Light, {name}, that was good of you. Uther would have liked you."],
			Back(L["Darkshire could use folk like you, {name}. Your kindness, returned."]),
		},
		asked = {
			L["Of course, {name}. Hold still and look heroic; it helps the bards."],
			L["Right away, {name}. Keep your shield high."],
			L["More work? Gladly, {name}. It beats the lumber mill."],
			L["Of course, {name}. Humans excel at helping and overpromising. This is helping."],
			L["Certainly, {name}. Westfall farm manners: you help first and ask why later."],
			L["Hold still, {name}, like a statue in the Valley of Heroes. You'd fit right in."],
			L["Right away, {name}. The Light helps those who ask. So do I, and I'm quicker."],
			L["Sailors' rule, {name}: somebody calls for help, you row. Here."],
			L["Of course, {name}. Stand up straight; my old sergeant is watching, somewhere."],
			L["Of course, {name}. A polite request is rarer than a quiet night in Duskwood."],
			L["Right away, {name}. I'll play the Archbishop; you pretend to be impressed."],
			L["Stormwind rose from rubble, {name}. I can manage one {buff}."],
			L["Of course, {name}. Last one I did was a Westfall scarecrow. Long story."],
			L["Aye, {name}. Kul Tiran terms: a handshake, and I spare you the shanty."],
			L["Right away, {name}. Bolvar always said the realm runs on small kindnesses."],
			L["Gladly, {name}. Elwynn folk never turn away a neighbour, armour and all."],
			L["Of course, {name}. The Light provides. Today it's using me as the courier."],
			L["Of course, {name}. Stormwind raised me on the Light, porridge and saying yes."],
			L["Right away, {name}. At Northshire we answered before the second bell."],
		},
		offer = {
			L["The road ahead is long, {name}. This won't shorten it, but it'll help."],
			L["Fair winds and following seas, {name}, and this to carry you along."],
			L["Take this, {name}. Elves have centuries to be generous; I've got fifty years."],
			L["A little something, {name}. Don't tell the guards; they'll all want one."],
			L["Here, {name}. If a kobold asks, you don't have a candle."],
			L["For you, {name}. A human gift: well meant, hastily made, surprisingly sturdy."],
			L["Mind the murlocs, {name}. Take this; I've seen what they do to a picnic."],
			L["Every road needs a hero, {name}. Today it's me, apparently. Take this."],
			L["Stay out of Duskwood after dark, {name}. It's always dark. Take this."],
			L["Redridge gnolls take anything not nailed down, {name}. This is nailed down."],
			L["If you meet Hogger, {name}, take this and a friend. Mostly the friend."],
			L["The Light and a good pair of boots, {name}. Now you've got one of them."],
			L["Every hero in Stormwind began with a kindness and a borrowed sword, {name}."],
			L["Here, {name}. The Defias can't steal this one. They've tried everything else."],
			L["Uther blessed strangers on the road, {name}. I've less hammer, same idea."],
			L["Take this, {name}. Goldshire custom: no traveller leaves empty-handed."],
			L["The wolves in Elwynn look friendly, {name}. They are not. Take this."],
			L["Lothar held the line with less, {name}. Granted, he had a very big sword."],
			L["Westfall farmers share even in a bad year, {name}. So here's my share."],
			L["Redridge, Duskwood, Westfall, {name}: worse roads every mile. Take this."],
			L["Take this, {name}. The guards can't be everywhere. Out here, they're nowhere."],
			L["Bound for Hillsbrad, {name}? Take this. Nobody there agrees whose it is."],
			L["Stromgarde still stands, {name}, mostly out of stubbornness. So will you. Here."],
			L["A Stormwind welcome, {name}: a smile, a blessing and the way to the inn."],
			L["The Argent Dawn says the Light is for all who'll carry it, {name}. Carry some."],
		},
		-- Stormwind and Kul Tiras are both this family, and both Arathor's.
		kin = {
			L["Arathor's children stand together, {name}, and share what strength they have."],
			L["A fellow human, {name}! Take this. Then let's found a kingdom before lunch."],
			L["Stormwind or Boralus, {name}, we'll both moan about the weather. This helps."],
			L["Human to human, {name}: everything happens to us, so here's a little help."],
			L["Short lives, long to-do lists, {name}. We humans must help each other along."],
			L["Stormwind stone or Kul Tiran oak, {name}, this will help you outlast them all."],
			L["Humans stick together, {name}, so take this. The rest are taller or furrier."],
			L["We built half the world on bread, stubbornness and favours like this, {name}."],
			L["Don't tell the dwarves, {name}: humans invented the tavern. And this round."],
		},
		group = {
			L["There, {name}. Humans have always won by outnumbering things, and by sharing."],
			L["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."],
			L["Here, {name}. I'll draw up a plan too, and we can all ignore it together."],
			L["Every hero in the songs had friends who did this, {name}. I'll be yours."],
			L["There, {name}. Stormwind taught me to march and to mind who marches with me."],
			L["That should keep us safe, {name}. If not, we regroup at the nearest inn."],
			L["I made us a flag, {name}, and you a blessing. The flag's a hankie on a stick."],
			L["A light of your own, {name}. Humans can't see in the dark, and we hate it."],
			L["That's for your back, {name}; I'll watch it too. The Light has the rest."],
			L["There, {name}. Humans rise to the occasion, and this should stop the tripping."],
			L["Your share, {name}. Do this well; some elf will tell the story for an age."],
			L["Farmers, sailors, bakers, {name}: every army Stormwind raised got one of these."],
			L["Form up, {name}, and take this. One steady line beats a crowd of brave fools."],
			L["We'll make Stormwind proud, {name}. This should keep the town criers kind."],
			L["The Light keeps us, {name}. Here's some for you. I've packed bandages too."],
			L["Take this, {name}. Everyone goes home; I promised somebody's mother. Yours."],
			L["We look like a proper Stormwind patrol now, {name}. Shinier, even."],
			L["Stay sharp, {name}, this'll help. Lordaeron learned: never trust the bread."],
		},
		pet = {
			L["Easy there, {name}. Stormwind's finest couldn't ask for better company."],
			L["Good to have you at my side, {name}. Truly."],
			L["Who's the best hunting partner in the Eastern Kingdoms? You are, {name}."],
		},
		petpraise = {
			L["Well done, {name}! The Light itself couldn't have timed that better."],
			L["That's how it's done, {name}. I'd put you up against any knight."],
			L["Brilliant, {name}. You turned that fight before I'd drawn twice."],
		},
		petcomfort = {
			L["Easy, {name}. I'm here. Lie still and let me look at you."],
			L["You're all right, {name}. I've got you. Breathe."],
			L["Steady, {name}. Rest now; I'll keep watch for both of us."],
		},
	},
	nightelf = {
		thanks = {
			Back(L["Ishnu-alah, {name}. Returned the same day, which for a kaldorei is rushing."]),
			L["Thank you, {name}. Elune smiles on the generous."],
			L["Thank you, {name}. Even the wisps glow brighter, and they're hard to impress."],
			Back(L["Elune saw that, {name}. She sees everything, so I had best return it."]),
			Back(L["Thank you, {name}. Kindness planted, kindness grown. Here."]),
			L["Thank you, {name}. The Ancients will hear of this. They're dreadful gossips."],
			L["Thank you, {name}. I'll tell the Sentinels to stop aiming at you."],
			L["My people never hurry, {name}. For you, an exception."],
			L["Ande'thoras-ethil, {name}. May your troubles be diminished, as mine just were."],
			L["We gave up immortality at Hyjal, {name}. Kindness has been worth double since."],
			L["Thank you, {name}. My ears went a shade darker. Kaldorei blush there first."],
			L["Azshara's court never gave a thing away, {name}. You've outdone a queen."],
			L["The owls turned their heads for that, {name}. All the way round. High praise."],
			Back(L["I outlived the Sundering, {name}. I'll not outlive a debt to you. Here."]),
			L["All those centuries of memories, {name}, and this one goes near the front."],
			L["I'll tell the moon about you tonight, {name}. She likes a good story."],
			L["In Darnassus they'd sing of that, {name}. Quietly, for about a century."],
			Back(L["Thank you, {name}. A Sentinel settles a debt of honour by moonset. So do I."]),
			L["Shan'do Stormrage would approve, {name}. Expect to hear so in a century or two."],
			L["The Cenarion Circle preaches balance, {name}. You've just tipped it my way."],
			L["Better than a moonwell, {name}. Don't tell the priestesses I said so."],
			L["Even Fandral would smile at that, {name}, and his face has forgotten how."],
			L["Thank you, {name}. I'd send a hippogryph with my thanks, but they bite."],
			L["That warms me like moonlight, {name}. Not very warm, I admit. Still, thank you."],
		},
		asked = {
			L["Gladly, {name}. Be still, and let the moonlight find you."],
			L["Of course, {name}. Elune's blessings are meant to be shared."],
			L["At last, {name}! I've waited ten thousand years for someone to ask."],
			L["No riddle, no omen from Elune, {name}. Just a plain yes, for once."],
			L["Of course, {name}. Ask in Darnassian next time and I'll add a bow."],
			L["Elune already said yes, {name}. I'm merely catching up."],
			L["Of course, {name}. Stand still and pretend you're a tree. It helps."],
			L["Step into the light, {name}. The last kaldorei I did this for Shadowmelded."],
			L["Certainly, {name}. Ask a kaldorei anything, except how old we are."],
			L["In Darnassus, {name}, this takes a moonwell and a priestess. Out here, just me."],
			L["The last army to ask me for help was fighting demons, {name}. You're politer."],
			L["Gladly, {name}. Consider it on loan from Elune. She's never once collected."],
			L["Of course, {name}. One moment; my hair is older than kingdoms, and it tangles."],
			L["Darnassian has nine words for 'yes', {name}. I'll spare you eight of them."],
			L["Of course, {name}. The Sentinels would want a password. I'll accept 'please'."],
			L["Of course, {name}. I'll be swift. Swift for a kaldorei, that is. Do sit down."],
			L["Gladly, {name}. The Sentinels taught me to answer a call before it echoes."],
			L["Be still, {name}. What's done in haste is undone by nightfall, the druids say."],
			L["Gladly, {name}. Elune asks little of us: kindness, patience and good aim."],
			L["Of course, {name}. The forest gave me plenty. It would sulk if I didn't share."],
		},
		offer = {
			L["Elune-adore, {name}. Her light goes with you. Walk softly; trees sleep lightly."],
			L["May the forest shelter you, {name}, wherever you roam."],
			L["A gift from the shadows, {name}. No, don't look. You won't find me."],
			L["Elune lights your path, {name}. I'm merely holding the lantern."],
			L["The owls pointed you out, {name}. They have strong opinions. Here."],
			L["Tyrande would insist, {name}, and nobody argues with Tyrande."],
			L["Take this, {name}. The last one went to a hippogryph. It was less grateful."],
			L["Take this, {name}. Half the wildlife's a druid, and all of it is watching."],
			L["Walk with Elune, {name}. If she's busy, walk with this."],
			L["A ward against satyrs, {name}. Once Highborne; you can tell by the sneer."],
			L["The trees spoke well of you, {name}. I thought I'd add my blessing."],
			L["Most furbolgs are friendly, {name}. This is for the other ones."],
			L["Moonwell water would be better, {name}, but it travels badly. This doesn't."],
			L["A gift from Teldrassil, {name}. It's a long way down; I nearly dropped it."],
			L["I'd stay to chat, {name}, but kaldorei chats run to the next full moon. Here."],
			L["Bandu thoribas, {name}: prepare to fight. There. Now you're prepared."],
			L["From the kaldorei, the moon and a very old tree, {name}. Mostly from me."],
			L["Ashenvale remembers every axe, {name}. Carry this, and leave yours sheathed."],
			L["With this, {name}, the Sentinels will know you're a friend. Probably. Wave."],
			L["May the moon guide you, {name}, and this keep you until it rises."],
			L["Moonglade welcomes all who come in peace, {name}. So does this."],
			L["Darkshore is beautiful, {name}, and full of things that bite. Take this."],
			L["My people learned the hard way not to hoard magic, {name}. So, here."],
			L["Felwood was a forest once, {name}. Take this, and come back as you are."],
			L["Bound for Stonetalon, {name}? Take this. Mind the goblins' saws; the trees do."],
			L["Take this, {name}. If you meet an Ancient, bow. They notice, and never forget."],
		},
		kin = {
			L["Ishnu-alah, {name}. Elune keeps her children close, and so do I."],
			L["Of course I saw you, {name}. It takes a kaldorei to spot one in need of this."],
			L["Kaldorei to kaldorei, {name}: we gave up eternity, not each other. Take this."],
			L["A kaldorei never leaves kin in the dark, {name}. Unless it's for cover."],
			L["Two kaldorei, {name}, and no helmet fits either pair of ears. This does."],
			L["Sentinel, druid or simply stubborn, {name}? This suits all three."],
			L["Twenty thousand years of 'we tried that', {name}. This, though, always works."],
			L["There, {name}. Let's Shadowmeld together sometime and see who notices."],
			L["The druids dream for years on end, {name}. I'll stay awake and mind you. Here."],
			L["Our people are few, {name}, so each of us gets looked after. Here."],
		},
		group = {
			L["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."],
			L["That's from the one you can't see, {name}. Not a mistake; that's the plan."],
			L["Elune watches the whole party, {name}. I just pass her light along."],
			L["Ten thousand years of companions, {name}. You lot rank high enough for this."],
			L["Here, {name}. We misplaced half a continent once. I'm not misplacing you."],
			L["Take this, {name}. If I fall, I'll float about as a wisp, looking wise."],
			L["I fought beside Neltharion once, {name}. He never got this from me. You do."],
			L["Take this and follow me, {name}. I know these paths. They were a forest, mind."],
			L["Here, {name}. With this, we shan't fail. If we do, I'll remember you for ages."],
			L["Heroes have charged in blind for ages, {name}. Take this; let's try eyes open."],
			L["That'll keep you till dawn, {name}. I'll take first watch. And second."],
			L["Here, quietly, {name}. Keep your voices low; the forest listens, and remembers."],
			L["We held the Legion with fewer, {name}, and less help than this. We'll be fine."],
			L["A Sentinel never looses an arrow she'd want back, {name}, nor a blessing."],
			L["Dark in there, {name}? Take this and follow me. The night is where we live."],
			L["Moving out, {name}, blessed and silent as owls. Or as dwarves, if we can't."],
			L["Take this, {name}. I watch the shadows; nothing moves in them without my say."],
		},
		night = {
			L["The moon's up, {name}; here's her blessing. For a kaldorei, it's mid-morning."],
			L["Everyone sensible is asleep, {name}, so Elune's light is all yours tonight."],
			L["Elune's light is on you, {name}. Here's a second layer."],
			L["Dark at last, {name}. Now I can see what I'm doing. Here."],
			L["Same stars as ten thousand years ago, {name}. Same blessing. Both aged well."],
			L["Moonrise, {name}. Every kaldorei just woke up a little. Here's my share of it."],
		},
		morning = {
			L["Morning, {name}. My people slept through these; this will help us both adapt."],
			L["Dawn, {name}. Elune's gone to bed, so I'm covering for her."],
			L["The sun's up, {name}, and so, reluctantly, am I. Have this while I wake."],
			L["Too bright, {name}. I'll squint through this one; Elune forgives squinting."],
			L["Daybreak, {name}: the one hour a night elf is easy to spot. Quick, take this."],
			L["Up early, {name}? I'm up late. Let's meet in the middle, with this."],
		},
		pet = {
			L["Elune walks with us, {name}. Breathe the forest in while it is quiet."],
			L["The wild remembers us both, {name}. Stay close a while."],
			L["Ten thousand years of hunters, {name}, and none had a truer friend."],
			L["Walk softly beside me, {name}. The forest is listening."],
			L["Moonlight suits you, {name}. Stay near me."],
		},
		petpraise = {
			L["Swift and true, {name}. Cenarius himself would be proud of you."],
			L["Well hunted, {name}. The forest sings of that one tonight."],
			L["That was the wild at its finest, {name}. Well done."],
			L["Elune guided your claws, {name}. Well done."],
			L["Silent and swift, {name}. A Sentinel could not have done better."],
		},
		petcomfort = {
			L["Be still, {name}. Elune's light is on you; let it mend you."],
			L["Hush, {name}. I am here, and the night is gentle."],
			L["Rest, {name}. The Emerald Dream can wait a while longer for you."],
			L["Lie still, {name}. The moon will rise, and you will heal."],
			L["Rest now, {name}. I will keep the watch tonight."],
		},
	},
	voidelf = {
		thanks = {
			L["The shadows remember kindness, {name}. So do I."],
			L["My thanks, {name}. The ren'dorei do not forget a kindness."],
			L["Thank you, {name}. The voices approve of you, which is frankly alarming."],
			L["Thank you, {name}. Few give gifts to someone who glows this ominously."],
			Back(L["Kindness is rare in the Void, {name}. I'll return yours before it notices."]),
			Back(L["Silvermoon threw us out, {name}. Kindness like yours deserves returning."]),
			Back(L["Returned in full, {name}. It may be slightly purple. That's normal."]),
			Back(L["The Void only takes, {name}. I, however, give back."]),
			L["Thank you, {name}. The whispers went quiet. That's how I know it was sincere."],
			L["Thank you, {name}. I'd smile, but people say it's unsettling. So: imagine one."],
			Back(L["Returned, {name}: cold hands, warm intentions. That's us in a sentence."]),
			Back(L["Returned, {name}. You may hear it twice; my spells echo now."]),
			L["The Void offered me forbidden knowledge, {name}. Yours was the nicer gift."],
			L["Alleria says the Void can be mastered, {name}. Kindness, I find, is easier."],
			L["Much obliged, {name}. Most people give us a wide berth. You gave me this."],
			L["Thank you, {name}. My shadow bowed as well. It never does. You've impressed it."],
		},
		asked = {
			L["As you wish, {name}. The shadows answer kindly today."],
			L["Consider it done, {name}. The Void obeys us, not the other way round."],
			L["Certainly, {name}. The whispers said no, so it's an easy yes."],
			L["Of course, {name}. One {buff}, lightly seasoned with the Void."],
			L["Of course, {name}. Hold still; the shadows are shy with strangers."],
			L["Gladly, {name}. Ren'dorei manners: the Void waits its turn."],
			L["Asked so nicely, {name}? Then you'll have my best."],
			L["Of course, {name}. Stand in the light, please; the Void gets ideas in corners."],
			L["Of course, {name}. The Void asked why. I said 'manners'. It's still puzzled."],
			L["Gladly, {name}. Nobody asks us for anything but 'please stop whispering'."],
			L["Happy to, {name}. Just let me finish arguing with myself. There. I won."],
			L["Certainly, {name}. I could rift over there first, but that feels showy."],
			L["Asking questions got us exiled, {name}. Answering one is quite safe, I'm told."],
			L["Of course, {name}. A slight chill and a faint chorus are both perfectly normal."],
		},
		offer = {
			L["A touch of shadow for you, {name}. Quite safe. Mostly."],
			L["Walk carefully in the dark places, {name}. This will light a little of them."],
			L["A little something from the Telogrus Rift, {name}. It's cleaner than it sounds."],
			L["Take this, {name}. Any tentacles you see are purely decorative."],
			L["The shadows asked after you, {name}. Take this; they can mind their manners."],
			L["Here, {name}. We walked into the Void so you wouldn't have to."],
			L["I checked your shadow, {name}. Nothing lurking. Take this anyway."],
			L["Umbric sends his regards, {name}, and this. He doesn't, but he would."],
			L["Take this, {name}. It may whisper a compliment. Pretend you didn't hear."],
			L["Here, {name}. Looks sinister, works beautifully. Rather like me."],
			L["Take this, {name}. The Void had worse in mind for you. I intercepted."],
			L["If the dark whispers at you today, {name}, pay it no mind. Take this."],
			L["Here, {name}. We ren'dorei don't often get to be the nice surprise."],
			L["I left Quel'Thalas with only a knack for the dark, {name}. Here's the knack."],
			L["Here, {name}. Don't thank the shadows; they'll only want something. Thank me."],
			L["I owe a kindness for every ominous look I've given, {name}. I'm badly behind."],
		},
		kin = {
			L["We ren'dorei look after our own, {name}."],
			L["Silvermoon's loss, {name}. Here: we look after our own splendidly without it."],
			L["Your whispers and mine should meet sometime, {name}. Here's a start."],
			L["Two ren'dorei, {name}. Take this; then look brooding. It's expected."],
			L["Nobody else understands the hair, {name}. Here, from one of the few who do."],
			L["Telogrus felt like home in the end, {name}. Draughty, dark. This will warm you."],
			L["Ren'dorei to ren'dorei, {name}: mine whispered to give you this. Yours?"],
		},
		group = {
			L["Stay close, {name}, and take this. The whispers are much quieter in company."],
			L["There, {name}. If the shadows start giving orders, ignore them. I usually do."],
			L["Here, {name}. Keep an eye on my shadow. It wanders off when there's a fight."],
			L["That glow is my gift to you, {name}. The purple one is me. Pay it no mind."],
			L["Ren'dorei make fine companions, {name}. We bring our own dark, and gifts."],
			L["Here, {name}. If I talk to nobody, I'm fine. If nobody talks back, worry."],
			L["Yours, {name}. If it goes wrong I'll open a rift. Only for me, but I'll wave."],
			L["Enjoy this little gift, {name}. Ren'dorei rarely get invited anywhere twice."],
			L["Take this, {name}. Keep the lanterns lit; not for me, but the shadows behave."],
			L["Here, {name}. Watch the corners; I'll keep an eye on what's in them."],
			L["The Void gave me power, {name}. It never said I'd have friends to share it."],
			L["For you, {name}. If you hear whispers mid-fight, they're cheering. For us."],
			L["Take this, {name}. Anything eldritch turns up, I'll talk. I speak a little."],
		},
		night = {
			L["Night suits the ren'dorei, {name}. We match the decor. Here's a little of it."],
			L["The shadows are longest now, {name}, and in a very generous mood."],
			L["Late, {name}? The whispers love a late hour, and asked me to give you this."],
			L["Midnight, {name}. My shadow and I agree on one thing tonight: you get this."],
			L["Stars out, {name}. I've seen what's between them. This keeps that away."],
		},
		pet = {
			L["The Void whispers, {name}, but you're the only voice I listen to."],
			L["Stay near, {name}. Out here, you're the steadiest thing I have."],
			L["You never flinch at the shadows, {name}. I could learn from you."],
		},
		petpraise = {
			L["Well done, {name}. Even the Void took a step back from that."],
			L["Perfect, {name}. Alleria herself would want you at her side."],
			L["That's it, {name}! Darkness on our side, and you in front."],
		},
		petcomfort = {
			L["Easy, {name}. I'll keep the whispers away while you rest."],
			L["Breathe, {name}. The dark lets go of us both in time."],
			L["Stay with me, {name}. Rest now; the shadows are mine to watch."],
		},
	},
	gnome = {
		thanks = {
			Back(L["Thanks, {name}! Kindness received, catalogued and returned!"]),
			Back(L["Reciprocity engaged! Much obliged, {name}."]),
			Back(L["By my calculations, {name}, you're owed exactly one {buff}."]),
			L["Thanks, {name}! I'd build you a thank-you machine, but it'd explode."],
			L["Thank you, {name}! Gnomeregan's finest couldn't have timed that better."],
			Back(L["You're too kind, {name}! Returning the favour took only four schematics."]),
			L["Drat, {name}! I was going to invent gratitude, but you beat me to it."],
			L["Oh, {name}, how kind! My heart's doing that whirring thing again."],
			L["Noted in my lab journal, {name}, page four hundred: 'people are lovely'."],
			Back(L["Splendid, {name}! Returning it at once, before I'm tempted to improve it."]),
			Back(L["Thanks, {name}! Kindness is a reversible reaction. I checked. Here's yours."]),
			L["My mechanostrider would salute you, {name}, but it only knows falling over."],
			Back(L["My transporter would've sent this to Gadgetzan, {name}. Hand-delivered instead!"]),
			L["Oh, thank you, {name}! I haven't felt this good since before the troggs."],
			L["I'll name my next invention after you, {name}! It's a very small cannon."],
			L["Thanks, {name}! Ironforge has been good to us gnomes, and so have you."],
			L["Thanks, {name}! You're on my list of favourites. It's short. Mostly clockwork."],
			L["Thanks, {name}! A gift with no gears in it. I didn't know they made those."],
			L["Thank you, {name}! I'd pay you back with interest, but my abacus is in pieces."],
			Back(L["Paid back, {name}! In Gnomeregan, you'll get a window seat. We'll add windows."]),
			L["Exactly what I needed, {name}, and I didn't even have to build it. Thanks!"],
			L["The tall folk rarely notice us gnomes, {name}. You did. Thank you!"],
			L["Thanks, {name}! Tinker Town will hear all about it. Loudly, over the machinery."],
			L["It worked first time, {name}! Nothing I make works first time. Marvellous!"],
		},
		asked = {
			L["Request received, {name}! Processing... done!"],
			L["One upgrade, coming right up, {name}! Stand still for calibration."],
			L["Of course, {name}! I built a machine for this. It's in pieces, so: by hand."],
			L["Certainly, {name}! Stand on the X. There's no X. Stand anywhere."],
			L["Right away, {name}! Goggles on. Not for you, I just like them."],
			L["{buff}, {name}? Simple in theory and practice. Suspicious!"],
			L["Happy to, {name}! Keep hands, feet and eyebrows well clear."],
			L["Right away, {name}! Stand back three paces. Four. Five. There, perfect."],
			L["Happy to, {name}! It beats sorting springs by size. Though that's fun too."],
			L["Excellent request, {name}! No moving parts. I'll try to add some next time."],
			L["Standard model or deluxe, {name}? They're the same. Deluxe sounds nicer."],
			L["Coming up, {name}! Fresh off the workbench, still warm, only slightly smoking."],
			L["Approved, {name}! Stamped, signed and filed under 'obviously'."],
			L["Of course, {name}! A twist of the gyromatic micro-adjustor... there!"],
			L["Gnomes never refuse a problem, {name}. Occasionally we cause them. Here!"],
			L["Right away, {name}! Tested on three volunteers and one very brave squirrel."],
			L["Happy to, {name}! Measure twice, zap once. Gnome proverb. Well, my proverb."],
			L["Of course, {name}! The High Tinker says help where you can. I can, so here!"],
			L["On it, {name}! I'll need a ladder. No? Just this, then."],
			L["Delighted, {name}! It's nice to fix something that doesn't fight back."],
		},
		offer = {
			L["Hold still, {name}, this is perfectly safe. Probably!"],
			L["Science says you need this, {name}. Who am I to argue?"],
			L["A small upgrade for you, {name}. No cogs required."],
			L["Take it, {name}, I've a spare. I've three spares of everything."],
			L["Try this, {name}! Version one had legs. Version two is much better."],
			L["The High Tinker says share our genius, {name}. Here's a sample!"],
			L["Gnomeregan Forever, {name}! This lasts rather less, but it's free."],
			L["I'm small, {name}, but my gifts come full-sized. Here!"],
			L["Don't worry, {name}! It worked on the chicken, and the chicken's thrilled."],
			L["Field notes say it works on everyone, {name}. Let's make it unanimous!"],
			L["One size fits all, {name}, gnome to tauren. I measured. The tauren was patient."],
			L["Take this, {name}! Unlike my Net-o-Matic, it never lands on me."],
			L["The Gnomish Army Knife does twelve things badly, {name}. This does one well."],
			L["Guarantee void if exposed to troggs, dragonfire or enthusiasm, {name}. Enjoy!"],
			L["Nothing up my sleeves, {name}! Well, a spanner and two fuses. Nothing sinister."],
			L["Here, {name}! It's small, but so is a keystone, and look what those hold up."],
			L["I'd explain how it works, {name}, but that takes three days and a chalkboard."],
			L["That hum's my gift settling, {name}. If you hear ticking, it's my pocket watch."],
			L["A dash of arcane, a pinch of science, {name}, and no troggs involved. Here!"],
			L["Ironforge took us gnomes in when we needed it, {name}. I'm passing it along."],
			L["Here, {name}! It doesn't whistle, spin or catch fire. I'm working on all three."],
			L["Here, {name}! Unwrapped, sorry. The wrapping machine wrapped itself again."],
			L["My mechanostrider wanted to give you something, {name}. It lacks the hands."],
			L["Off on an adventure, {name}? Take this, and bring me back anything that ticks."],
			L["Reliable as the Deeprun Tram, {name}. That's a compliment, I promise. Here!"],
			L["For you, {name}! One part magic to two parts confidence. Mostly confidence."],
		},
		kin = {
			L["For Gnomeregan, {name}! Here, eye to eye. Always nice to give at eye level."],
			L["Fellow gnome, {name}! A boost for you. I'll hold the schematic, you the bucket."],
			L["Flesh or cogs, {name}, we're all gnomes. Some need oiling. This is oil."],
			L["Gnome to gnome, {name}: here's a boost. You did turn the reactor off, yes?"],
			L["Two gnomes, {name}! With this boost and you on my shoulders, we're a night elf."],
			L["I checked my sums on this, {name}. You check yours; we're both offended."],
			L["That one's free, {name}. You still owe me a sprocket. Every gnome does."],
			L["Here, {name}. One day we'll walk back into Gnomeregan together, lights on."],
			L["Between gnomes, {name}: this one won't explode. I checked. Twice. Mostly."],
			L["A start, {name}. Shall we build something huge, to see the tall folk's faces?"],
		},
		group = {
			L["Party-wide calibration complete, {name}! Nobody touch anything shiny."],
			L["I've run the numbers, {name}: with this on you, we win. I rounded up."],
			L["There, {name}. If I shout 'duck', don't look for a duck. Last time went badly."],
			L["There, {name}. Formation: tall folk at the front, me somewhere safe and clever."],
			L["Everyone gets one, {name}! Standardised parts are the secret of a good machine."],
			L["My plan, {name}: step one, give you this. Step two is still in development."],
			L["Don't panic, {name}. That's my gadget for any mishap. Version two next week."],
			L["Here, {name}. If I vanish, check under the nearest boot. Politely, please."],
			L["Yours, {name}. When this is over, I want samples. Of everything. Big one first."],
			L["I meant to do that, {name}. The explosions, I'm still deciding about."],
			L["Clipboard ready, {name}! First entry: gave you this. Then everyone's heroics."],
			L["There, {name}. If we get separated, follow the smoke. It'll be me."],
			L["Here, {name}. Everyone keep their fingers. I've counted. I'll recount after."],
			L["Ready, {name}? Spare gears, spare fuses, and now a spare boost for you."],
			L["Take this, {name}, and leave the traps to me. I built most of them. Not these."],
			L["Here, {name}, before we go in. Anyone seen my wrench? It's mildly important."],
			L["For Gnomeregan, {name}! And for you, here. And for everywhere else, too."],
			L["Take this, {name}. If I'm carried off, retrieve my notes first. Then me."],
			L["An experiment, {name}. Hypothesis: this keeps you upright. Let's test it."],
		},
		morning = {
			L["Morning, {name}! Up since three. The toaster needed an engine; you needed this."],
			L["Good morning, {name}! The coffee brews itself now, so I had time for this."],
			L["Early start, {name}! Best ideas come before breakfast. This was one of them."],
			L["Morning, {name}! Tinker Town's been clanking since dawn, and so have I. Here!"],
			L["Up early, {name}? I dreamt of a better sprocket and couldn't wait. Here!"],
			L["Morning, {name}! The sun's a bit dim today, so I made you a brighter one."],
		},
		pet = {
			L["By my calculations, {name}, you are ninety percent wonderful."],
			L["Who needs a mechanostrider with you around, {name}? Not me!"],
			L["Remind me to build you a little hat, {name}. A sensible hat."],
		},
		petpraise = {
			L["Splendid, {name}! Efficiency rating: off the charts!"],
			L["Marvellous, {name}! I couldn't have engineered a better bite."],
			L["Ha! Textbook, {name}. I'm writing that one down for Mekkatorque."],
		},
		petcomfort = {
			L["Easy, {name}. Diagnostics say you need rest. Lots of rest."],
			L["There, there, {name}. Nothing a little patching won't fix."],
			L["Hold still, {name}. Bandages first, inventions later."],
		},
	},
	draenei = {
		thanks = {
			Back(L["The Light rewards kindness, {name}. I'm simply its fastest courier."]),
			Back(L["Archenon poros, {name}. Your gift is returned."]),
			L["Thanks, {name}. I'd offer a lift in the Exodar, but you've seen how it lands."],
			Back(L["A gift freely given, {name}. The naaru hum a little louder. Returned."]),
			Back(L["Kindly done, {name}. On Argus we'd have carved that in crystal. Here."]),
			L["Across a dozen worlds, {name}, kindness is the one tongue I never had to learn."],
			L["What a kindness, {name}. It almost makes up for the Legion. Almost."],
			L["Thank you, {name}. I'd say it in Draenei, but that takes eleven minutes."],
			Back(L["Thank you, {name}. My people call that a debt of honour. Here."]),
			L["Sargeras once offered my people gifts, {name}. We ran. Yours, I'll keep."],
			Back(L["Thank you, {name}. I've fled demons across the stars, but never from a debt."]),
			L["Thank you, {name}. I'll add you to my prayers. The list goes back to Argus."],
			L["The Legion took a world from us, {name}. Folk like you keep giving bits back."],
			L["You gave first, {name}. A prophet would call it an omen. I call it manners."],
			Back(L["With the Light's compliments, {name}. It asked me to add 'nicely done'."]),
		},
		asked = {
			L["Of course, {name}. The naaru guide your steps; this puts a spring in them."],
			L["Gladly, {name}. The Light answers those who ask."],
			L["Velen foresaw you asking, {name}. I foresaw saying yes."],
			L["The Light is not rationed, {name}. Take as much as you like."],
			L["Of course, {name}. I've outrun the Burning Legion; I can manage this."],
			L["At once, {name}. Hooves planted, crystals humming, here it comes."],
			L["Gladly, {name}. I followed a talking crystal across the stars. This is easy."],
			L["Certainly, {name}. Velen taught us patience. Luckily, this takes none."],
			L["Gladly, {name}. The naaru never say no. They say 'hmmm', but it means yes."],
			L["On the Exodar this took three crystals and a prayer, {name}. Here: the prayer."],
			L["Of course, {name}. I only refuse demons, and they so rarely say please."],
			L["Gladly, {name}. We were refugees long enough to know what asking costs."],
			L["Of course, {name}. My people crossed the stars looking for friends. Found one."],
			L["Ask a draenei, {name}: one yes, one blessing, possibly a history lesson."],
		},
		offer = {
			L["The Light is with you, {name}. Go in peace, or at least go prepared."],
			L["Walk in the Light, {name}. May it shelter you always."],
			L["Take this, {name}. My people always travel Light."],
			L["Take this, {name}. The Legion is always coming. I'd know."],
			L["I'm out of miracles today, {name}. Will {buff} do?"],
			L["For the road, {name}. Mine has been twenty-five thousand years long."],
			L["Blessed by a naaru, {name}. Well, I stood near one. It still counts."],
			L["Take this, {name}. It glows a bit. Everything we own does."],
			L["Here, {name}. We draenei pack for the end of the world. We've had the practice."],
			L["Take this, {name}. The crystals only hum like that for friends."],
			L["The naaru shine on all, {name}. Here is your share."],
			L["A stranger shared bread with me on Azuremyst, {name}. I'm still paying it back."],
			L["Velen sees a thousand futures, {name}. I see one: you, better prepared. Here."],
			L["Don't drink from the streams on Bloodmyst, {name}. Do take this."],
			L["Eredar magic from before the fall, {name}. We only kept the good kind. Here."],
		},
		kin = {
			L["Archenon poros, {name}! The children of Argus look after one another."],
			L["Home is where two draenei meet, {name}. Today it's here; this is my welcome."],
			L["We crossed the stars together, {name}. Sharing the Light still means something."],
			L["Tails up, {name}; take this. Argus would be proud of what we made of exile."],
			L["Two draenei, {name}: fifty thousand years of worry. This should ease yours."],
			L["Horns, hooves, hope, {name}, and this. The Legion found no cure for any of it."],
			L["Children of Velen, {name}: exiled, hopeful and dreadfully polite. Hence this."],
			L["Third world's the charm, {name}. Take this; we're owed one that stays put."],
		},
		group = {
			L["There, {name}. I lost a world once; I'm keeping hold of this party."],
			L["Millennia on the run, {name}. Sharing the Light with friends is nicer."],
			L["The naaru would call sharing Light a fellowship, {name}. I call it good luck."],
			L["I've watched worlds end, {name}. With this on you, nothing ahead worries me."],
			L["Stay together, {name}. The Light finds us easier that way; I just proved it."],
			L["Take this; stay close, {name}. We draenei are very good at leaving in a hurry."],
			L["Draenei take the long view, {name}. This fight's a footnote. This gift isn't."],
			L["Here, {name}. Now I go first; anything watching sees a very tall optimist."],
			L["We draenei follow prophets, {name}. Today I'll follow you, blessed as you are."],
			L["The Exodar carried thousands, {name}. I'd rather carry this little party. Here."],
			L["Shoulder to shoulder, {name}. Mine's higher, but the principle holds. Here."],
			L["A short prayer for the party, {name}. The long one would take an age."],
		},
		pet = {
			L["The naaru smile on us, {name}. Rest a moment with me."],
			L["You are a good friend, {name}. Argus never gave me better."],
			L["Walk with me, {name}. The road is kinder with two."],
		},
		petpraise = {
			L["Light be praised, {name}! You fought with a true heart."],
			L["Well done, {name}. Velen himself would bless you for that."],
			L["Magnificent, {name}. The crystals of the Exodar shine for you."],
		},
		petcomfort = {
			L["Be at peace, {name}. The Light is with you, and so am I."],
			L["Hush, {name}. Rest now. I will not leave your side."],
			L["Breathe, {name}. We have outlasted worse than this together."],
		},
	},
	worgen = {
		thanks = {
			L["Much obliged, {name}. Gilneas never forgets a kindness, and nor does my nose."],
			L["Thank you, {name}. You have my gratitude, and my best howl."],
			L["Thank you, {name}. If worgen had tails, mine would be wagging."],
			L["You've made a friend for life, {name}. Loyalty is rather our thing."],
			L["The beast in me wants to growl, {name}. The Gilnean in me insists on thanks."],
			L["Thank you, {name}. I'd offer a hand, but mine have claws now."],
			L["We walled ourselves off for years, {name}. You make that look silly."],
			L["Obliged, {name}. You've earned a spot by the fire. The good spot."],
			L["Thank you, {name}. Gilneas had a word for folk like you: neighbour."],
			Back(L["Returned, {name}, with a stiff upper lip. The lower one shows teeth; ignore it."]),
			L["Thank you, {name}. I'd tip my hat, but it doesn't fit over the ears these days."],
			L["Thank you, {name}. Most folk just scratch my ears and hope for the best."],
			Back(L["Returned, {name}. A Gilnean pays debts; a worgen pays them at a sprint."]),
			L["My mother would have had you round for tea, {name}. Thank you."],
		},
		asked = {
			L["Certainly, {name}. Hold still, I don't bite. Much."],
			L["Right you are, {name}. Stand steady now."],
			L["Right away, {name}. Stay, now. I've always wanted to say that."],
			L["Gladly, {name}. Rain or shine, and in Gilneas it's rain."],
			L["Certainly, {name}. Mind the claws."],
			L["Say no more, {name}. These ears heard you before you'd decided to ask."],
			L["Of course, {name}. You asked nicer than the last fellow who threw me a stick."],
			L["Glad to, {name}. Few people ask a seven-foot wolf for favours. I love it."],
			L["Certainly, {name}. I'll stay in this form. The other one causes a scene."],
			L["Straight to business without tea, {name}? How un-Gilnean."],
			L["Of course, {name}. In Gilneas, nobody had to ask twice."],
			L["Of course, {name}. It would be rude to keep you waiting."],
			L["Of course, {name}. Anything but a bath."],
		},
		offer = {
			L["Stay off the moors after dark, {name}. Take this."],
			L["Keep your wits about you, {name}, and this too. Something is always hunting."],
			L["I'd have brought this sooner, {name}, but I stopped to chase something."],
			L["For you, {name}. No, I don't want a treat. Well. Perhaps a small one."],
			L["Gilneans always offer, {name}. The claws are just part of the outfit."],
			L["An old Gilnean remedy, {name}. Good for colds, gloom and most curses. Not mine."],
			L["Run with this, {name}. Trust me, I know about running."],
			L["Brought you this, {name}. Don't make a fuss over it."],
			L["Here, {name}. Gilnean roads were never safe alone, and nor are these."],
			L["For you, {name}. Not everything that prowls was as well raised as I was."],
			L["From a Gilnean of good family, {name}. The fur is new; the manners are old."],
			L["Someone did this for me in Duskhaven once, {name}. I never forgot."],
			L["Liam would have cried 'For Gilneas!', {name}. I'll just say: for you."],
			L["Tal'doren's druids taught me to leash the beast, {name}. It lets me do this."],
			L["Take this, {name}, and be careful out there. Advice from someone bitten once."],
			L["Here, {name}. In Gilneas we'd have sent it with a jar of preserves."],
			L["Take this, {name}. I'd offer my coat, but it's attached."],
			L["Here, {name}. Chin up, hackles down. Words to live by."],
		},
		kin = {
			L["The curse binds us, {name}; Gilneas binds us tighter. Here, from one of yours."],
			L["No need to explain the ears to you, {name}, nor to thank me for this."],
			L["Fur, fog, rain, {name}. Only a Gilnean knows all three. This helps with them."],
			L["Pack looks after pack, {name}. Always has."],
			L["Shed this badly too, {name}? Take this; I'll knit a third worgen from the fur."],
			L["Two worgen, {name}, one blessing. Somewhere, a cat's having a very bad day."],
			L["Here, {name}. Works in either form; I forget which one I left home in."],
			L["Gilnean to Gilnean, {name}: the best-mannered wolves in Azeroth share. Here."],
		},
		group = {
			L["Pack rules, {name}: nobody wanders off, everyone gets one, no talk of fleas."],
			L["A pack again, {name}, someone to look after. I hadn't known how I'd missed it."],
			L["Take this, {name}. I smell trouble first; it's the curse's one perk."],
			L["There, {name}. If I howl, it's a battle cry. Howl back if you like."],
			L["That'll keep you up, {name}. Lead on. I'll trot. Undignified, but quick."],
			L["Here, {name}. If I stare at a wall, something's behind it. Or it's a wall."],
			L["Years on the Greymane Wall, {name}. Next to that, this is a holiday. Here."],
			L["Take this for the mauling, {name}. After, a proper cup of tea."],
			L["Here, {name}, so you mend as quickly as I do. Worgen mend quickly."],
			L["That'll see you to the next rest, {name}. I'll take first watch; I hear it all."],
			L["Take this, {name}, and stay together. Being a lone wolf is overrated."],
		},
		night = {
			L["Night again, {name}: my best and my worst. Giving you this is the best part."],
			L["Look at that moon, {name}. Gilneas taught us not to trust it. Trust this."],
			L["Gilneas at night was fog and footsteps, {name}. Now the footsteps bring this."],
			L["Curfew in Gilneas was sundown, {name}. Take this; there's a reason it was."],
			L["Something's rustling out there, {name}. Take this; stay close. I'll look."],
			L["Past dark, {name}: ears up, nose working, manners on. Manners means this."],
		},
		morning = {
			L["Morning, {name}. The rug by the fire was warm, but I got up to give you this."],
			L["Smells like rain this morning, {name}. This won't keep you dry, but it'll help."],
			L["Up already, {name}? I've prowled since first light, waiting to give you this."],
			L["Morning, {name}. Tea, toast, a shave, and this. The shave takes longer now."],
			L["Morning, {name}. The birds woke me, so I woke the birds. You just get this."],
			L["Morning, {name}. The fog's lifting, as it never did in Gilneas. Take this."],
		},
		pet = {
			L["We both know the wild, {name}. Stay close to me."],
			L["Gilneas lost much, {name}. It never gave me a better friend."],
			L["Steady, {name}. You and I don't need a wall to feel at home."],
		},
		petpraise = {
			L["Ha! Well hunted, {name}! That's the Gilnean spirit."],
			L["That's it, {name}. Not one step back. Gilneas would be proud."],
			L["Brilliant, {name}. The Greymane Wall never held so well."],
		},
		petcomfort = {
			L["Easy, {name}. The beast in me knows hurt. Rest now."],
			L["Shh, {name}. I'm here. Let the fog roll by while you rest."],
			L["Stay down, {name}. I'll stand watch until you're ready."],
		},
	},
	orc = {
		thanks = {
			Back(L["Throm-ka, {name}! Honour is repaid."]),
			Back(L["You give freely, {name}. I return the favour."]),
			L["Orcs keep their thanks short, {name}. Thanks."],
			Back(L["Orcs return every blow twice, {name}. The kind ones too."]),
			Back(L["You helped me, I help you, {name}. That is the old way."]),
			Back(L["In the old days I'd have repaid you with a boar, {name}. This keeps better."]),
			Back(L["Owing somebody itches worse than Durotar sand, {name}. There. Itch gone."]),
			Back(L["Strong stuff, {name}. I could wrestle a kodo now. So can you."]),
			Back(L["Ambushed by kindness, {name}. No orc trains for that. Returned in full."]),
			Back(L["Honour is a debt, {name}, and orcs pay on the spot."]),
			L["An orc remembers a kindness like a scar, {name}: fondly, and for good."],
			Back(L["I'd give you my axe, {name}, but we're not that close yet. Take this."]),
			L["Thanks, {name}. My wolf growled at you. That's how he says it."],
			L["I've had gifts from shamans and chieftains, {name}. None came so freely."],
			L["We once took strength from demons, {name}. Yours comes on far better terms."],
			L["The spirits saw that, {name}. They'll remember it, and so will I."],
			L["I'll carve that on my axe handle, {name}. Next to the notches. Thank you."],
			Back(L["Kindness unasked is rare as rain in Durotar, {name}. Returned."]),
			Back(L["In my clan, {name}, a gift is answered with a bigger one. Here."]),
			Back(L["A Frostwolf never counts what a friend gives, {name}. Only what he gives back."]),
			Back(L["The camps taught us who our friends are, {name}. You're one. Here."]),
			L["Thanks, {name}. Thrall says the Horde's strength is its friends. You count."],
			Back(L["Good. Strong. Kind. Three things I respect, {name}. Have this."]),
			Back(L["Grom would have roared his thanks, {name}. I'll spare your ears and send this."]),
		},
		asked = {
			-- Dabu: the grunt's "I obey", not the peon's "zug zug".
			L["Dabu, {name}. It is done."],
			L["Hold still, {name}. Strength for the fight ahead."],
			L["Ask an orc for help and you get it, {name}. Ask for subtlety and you wait."],
			L["Help, yes. Hugging, no. Hold still, {name}."],
			L["You want {buff}? You have {buff}, {name}. Next."],
			L["Don't flinch, {name}. My helping face looks exactly like my fighting face."],
			L["Short question, short answer, {name}: yes."],
			L["Done, {name}. I was a peon once; I never refuse honest work."],
			L["A challenge, {name}? Ah, a request. I accept either way."],
			L["Yes, {name}. I was sharpening my axe, but it'll keep. It always keeps."],
			L["In the Valley of Honor this would cost you a duel, {name}. For you, a nod."],
			L["Now, {name}? Now. Orcs never learned the word 'later'."],
			L["One {buff}, {name}. Orc style: fast, direct, a bit too hard."],
			L["Stand still, {name}. I aim this like a throwing axe, and I rarely miss."],
			L["Lok'tar, {name}. It means 'victory'. Today it also means 'yes'."],
			L["Done, {name}. If you need anything carried, hit or shouted at, ask again."],
			L["You ask straight, {name}. I answer straight. Here."],
			L["The shamans say the spirits help those who stand still, {name}. Stand still."],
			L["A good request, {name}: clear, brave and short. Like a good battle plan."],
			L["Done, {name}. Thrall says help freely. I say help quickly. Both right."],
		},
		offer = {
			L["Lok'tar ogar, {name}! Take this into battle. A tavern brawl also counts."],
			L["Blood and thunder, {name}! Take my strength and go earn your glory."],
			L["Among orcs, {name}, making you stronger is how we say we like you."],
			L["An orc giving gifts unasked? Tell no one, {name}. It ruins the image."],
			L["The Warchief wants us diplomatic, {name}. This is my diplomacy."],
			L["Take this strength, {name}, and hit something for me. Or set it on fire."],
			L["Don't thank me, {name}. Just win, and do it loudly."],
			L["I'd make a speech, {name}, but it's mostly shouting. Just take it."],
			L["An orc at your back, {name}, even when I'm not there. Take this."],
			L["'Strike first,' Grom always said, {name}. So: here, before you could ask."],
			L["Take it, {name}. A grunt who walks past a comrade gets a talking-to. From me."],
			L["Frostwolves share the hunt, {name}. I caught nothing today, so share this."],
			L["Walk the Durotar way, {name}: head up, sun on your neck, my strength in you."],
			L["Here, {name}. The spirits favour the generous."],
			L["Orcs give two things freely, {name}: advice and this. Skip the advice."],
			L["The Barrens don't end, {name}. They just get more zhevra. Take this."],
			L["Strength for your arm, {name}. The honour, I see, you brought yourself."],
			L["My wolf wanted you to have his bone, {name}. I talked him down to this."],
			L["Any grunt in Razor Hill would do the same, {name}. Most would shout first."],
			L["For the fight ahead, {name}. There's always one. Orcs plan for it."],
			L["We were slaves once, {name}. Now we choose whom we help. Today, it's you."],
			L["Go with this, {name}. Let them hear you coming. Or don't. Surprise works too."],
			L["A gift from Durotar, {name}. Like the land: rough, warm and short on shade."],
			L["The elements are fickle, {name}. I am not. Take this."],
			L["Strength, {name}. Not the kind you lift. The kind you keep."],
			L["Nobody crosses the Barrens alone if an orc can help it, {name}. Here."],
		},
		kin = {
			L["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."],
			L["An orc, {name}! Here: somebody who shouts at my volume deserves this."],
			L["Frostwolf, Warsong, Blackrock, {name}: we argue like family, and share like it."],
			L["Between orcs no words are needed, {name}. Good; I'm out of them. Take this."],
			L["Grunt or shaman, {name}, the same stubborn blood. Here's more strength for it."],
			L["Two orcs, {name}, and nobody's shouted yet. The shamans will call it an omen."],
			L["Our clans probably feuded once, {name}. Everybody's did. Let this settle it."],
			L["Between orcs, {name}, 'victory or death'. This should tilt it towards victory."],
			L["Your tusks and mine have seen worse days, {name}. With this, today's better."],
		},
		group = {
			L["The plan, {name}: you take this, we hit it. Questions? No? Good plan."],
			L["A true warband, {name}: loud, angry, blessed, and on the same side for once."],
			L["Stay with the warband, {name}. Strength in numbers, in axes, and in this."],
			L["Take this so I needn't carry you out, {name}. I would. Complaining all the way."],
			L["Fight well with this, {name}, and tonight you share our fire. And our boasting."],
			L["That's courage, {name}. Nobody runs now. Walking briskly away is allowed."],
			L["Here, {name}. Now I go first. I have the thickest skull here, and I'm proud."],
			L["When the drums start, {name}, charge with this in you. No drums? I'll hum."],
			L["That's for your back, {name}. Watch mine. I'll be busy with their front."],
			L["One clan today, {name}: Whoever Showed Up. Its members get one of these."],
			L["Take this, {name}. Anything big through that door is mine. Bigger, ours."],
			L["Scars are stories, {name}. With this, let's all come out with short ones."],
			L["Old chieftains had war councils, {name}. We have me pointing, and this."],
			L["Take this before I charge, {name}. If I charge early, it's tradition."],
			L["Form up, {name}, and take this! Shamans in the middle, fools at the front. Me."],
			L["Tonight we feast, {name}. First we earn it, and this will help."],
			L["Take this, {name}. If I fall, sing about it loudly in Orgrimmar. Lie a little."],
			L["Strength and honour, {name}. The honour's yours; the strength I just gave you."],
		},
		pet = {
			L["Strong and loyal, {name}. A true companion of the Horde."],
			L["Rest a while, {name}. Even a warrior needs a moment of peace."],
			L["The spirits chose well when they sent you to me, {name}."],
			L["Come, {name}. We hunt together, or not at all."],
			L["Good beast, {name}. Durotar raised us both hard."],
		},
		petpraise = {
			L["Lok'tar, {name}! You fought with honour!"],
			L["Well fought, {name}! You'd shame half the warriors in Orgrimmar."],
			L["Strength and honour, {name}. That kill was yours."],
			L["For the Horde, {name}! That one fell well."],
			L["Ha! Blood and thunder, {name}! A worthy kill."],
		},
		petcomfort = {
			L["Easy, {name}. You bled for us both. Rest now."],
			L["Breathe, {name}. A true warrior rises again. Take your time."],
			L["Stay down, {name}. I'll guard you; no blade gets past me."],
			L["Lie still, {name}. No orc leaves a companion behind."],
			L["Wounds are honour, {name}. Wear them proudly, then rest."],
		},
	},
	forsaken = {
		thanks = {
			L["Thank you, {name}. It would warm my heart, if it still beat."],
			-- Not "from the living": Forsaken buff each other all the time.
			Back(L["Such warmth, for one so cold? Returned in full, {name}."]),
			L["Thank you, {name}. I'd blush, but the blood stopped reaching my face."],
			L["My undying gratitude, {name}. For once, the phrase is accurate."],
			L["Most kind, {name}. You've lifted me from 'deceased' to 'mildly deceased'."],
			L["The last gift I got was the plague, {name}. Yours is a big improvement."],
			Back(L["Sylvanas says we repay every debt, {name}. She rarely means the nice ones."]),
			Back(L["Repaid at once, {name}. We Forsaken never carry debts. They rot."]),
			L["Thank you, {name}. I'll keep this somewhere safe. My ribcage has room."],
			Back(L["Kindness returned, {name}. Even the flies around me look impressed."]),
			L["I'll drink to you tonight, {name}. It all leaks out, but it's the thought."],
			L["Thank you, {name}. You've made my list of reasons to keep going. It's short."],
			L["Thank you, {name}. No contract, no fine print. Varimathras never managed that."],
			L["Grave dirt and gratitude, {name}: all I own. You'll prefer the gratitude."],
			L["I'd have Lordaeron's bells rung for you, {name}, but they only do funerals now."],
			L["Thank you, {name}. Next time I'm in Brill, you get first pick of the pumpkins."],
			L["Most of the living wouldn't have bothered, {name}. I'll resent them, not you."],
			L["Better than anything I've pulled out of Undercity's sewers, {name}. Thanks."],
			L["Thank you, {name}. One tip in return: never drink what an apothecary hands you."],
			L["Thank you, {name}. I'd shake your hand, but I'd like to keep mine attached."],
			L["You've done what the apothecaries never could, {name}: made me feel something."],
			L["A gift for the dead, {name}? Most people bring flowers. Then they run."],
			L["Gratitude, {name}. Freshly exhumed, barely used."],
			L["That tingled, {name}. Either that was you, or something's nesting in me again."],
			L["Bless you too, {name}. Not literally, please; the Light stings. Thank you."],
			L["Thank you, {name}. I'd drop dead of shock, but I've done that one already."],
			L["Nicest spell cast on me since Arthas, {name}. Low bar, but you cleared it."],
			L["I'll have the apothecaries name a plague after you, {name}. A small one."],
			L["I'll rest easier now, {name}. Not in peace, mind. Just easier."],
			L["Please don't tell the Dark Lady I was nice to somebody, {name}."],
			Back(L["Here's {buff}, {name}. Fresh, unlike everything else about me."]),
			Back(L["Kindness, {name}? I checked it for poison out of habit. It's clean. So is this."]),
			L["You've put a spring in my step, {name}. Possibly literally. Something's loose."],
			L["Death took my pulse, my looks and my sense of smell, {name}. Not my manners."],
			L["Thanks, {name}. Somewhere in Brill, a ghoul is jealous of me right now."],
			L["I'd put you in my will, {name}, but it was read years ago."],
			L["That's going on my headstone, {name}. Under the bit that's already there."],
			L["Thank you, {name}. Don't mind the smell. It's not personal, it's posthumous."],
			L["Thank you, {name}. Most people only cast on me to make me lie back down."],
			L["Thank you, {name}. I'll have Mordo stitch that in, so it can't fall out."],
			L["Faranell will want to know how you did that, {name}. Don't tell him. Thank you."],
			L["Kindly done, {name}. I'd offer you a seat, but mine came with a lid."],
			L["Steadier hands than the man who sewed my arm on, {name}. Thank you."],
			L["First time in years I've been improved without a needle, {name}. Thanks."],
			L["Thank you, {name}. If I twitch, don't be alarmed. It means I'm pleased."],
			L["Gratitude, {name}, from what remains of me. Most of it. The important parts."],
			L["You'd make a fine apothecary, {name}. That's the worst I'll ever say of you."],
			L["Tell nobody in Brill about this, {name}. I've a reputation for being dreadful."],
			L["Last one to look after me was a necromancer, {name}. You're much better at it."],
			L["People rarely put anything nice into a Forsaken, {name}. Usually it's a sword."],
			L["For that, {name}, I'll stop scowling a while. No promises; the face is set."],
			L["I'd write to thank you, {name}, but post from the dead is slow. And one-way."],
			L["Deathknell gave me a shovel and a grudge, {name}. You gave me something better."],
			L["Into the ledger it goes, {name}. In ink this time, not the other stuff."],
			L["The Dark Lady says nothing is free, {name}. She hasn't met you."],
			L["I feel that in my bones, {name}. Mostly because they show."],
			Back(L["Mother said always repay a kindness, {name}. She's in Brill now. Under it."]),
			L["Shadow I shrug off, {name}. Kindness gets right through. Thank you."],
			L["I can't feel much these days, {name}, so I'll take your word it was lovely."],
			L["Nobody's wished me a long life in years, {name}. I've got one anyway. Thanks."],
			Back(L["Cannibalize is for enemies, {name}. Friends get {buff}."]),
			L["The will of the Forsaken shrugs off every charm, {name}. Not yours, it seems."],
			L["My jaw's wired on, {name}, so this thank-you smile is a feat of engineering."],
			L["Thanks, {name}. Most of my old life went with the Plague. There's room for you."],
			L["That's put colour in my cheeks, {name}. Grey, mostly, but it's a start."],
			L["I'd send you flowers, {name}, but they wilt when I pick them up."],
			L["The Scourge never once said thank you, {name}. So let me say it properly."],
			L["Kindness to the dead, {name}? The priests in Brill used to charge for that."],
		},
		asked = {
			L["Certainly, {name}. Try not to die. It's overrated."],
			L["You need only ask, {name}. The dead are patient."],
			L["Ask the dead for a favour, {name}. We rarely have other plans."],
			L["Certainly, {name}. Stand clear; I'd hate to drop anything on you."],
			L["A moment, {name}. Rigor mortis is hard on the casting hand."],
			L["Nice to be asked for something, {name}, besides the way to the graveyard."],
			L["Gladly, {name}. It takes my mind off the smell. Mine, I mean."],
			L["Certainly, {name}. Hold still. My aim drifts when my eye does."],
			L["In Undercity nobody says please, {name}. Mostly they gurgle. Here you are."],
			L["Just {buff}, {name}? The apothecaries always want a sample too."],
			L["I always rise when called, {name}. Unfortunate history. Here you are."],
			L["Anything for you, {name}. Within reason, and what's left of mine."],
			L["Of course, {name}. I'd say 'over my dead body', but that's been tried."],
			L["Right away, {name}. The dead don't dawdle. We shamble with purpose."],
			L["Of course, {name}. Free will is a gift. I spend mine on things like this."],
			L["At once, {name}. I've had far worse requests from the Apothecarium."],
			L["Of course, {name}. After a winter in the Plaguelands, this counts as a holiday."],
			L["{buff}, {name}? With the Dark Lady's compliments."],
			L["Of course, {name}. I don't sleep or eat, so I may as well be useful."],
			L["Glad to, {name}. The Scourge used my hands for worse."],
			L["Certainly, {name}. The apothecaries taught me a steady hand. Mostly on rats."],
			L["The Dark Lady said serve the Horde, {name}. She never said sulk about it."],
			L["Right away, {name}. In Deathknell they woke me with far ruder requests."],
			L["Silverpine's worgen never ask this nicely, {name}. You're a pleasant change."],
			L["Of course, {name}. I've nothing on until the end of the world."],
			L["Done, {name}. Quicker than the bat to the Sepulcher, and you keep your lunch."],
			L["'Please' works on me, {name}. So does 'oi, corpse'. I'm not proud. Here."],
			L["Why not, {name}? It's that or stand here decomposing."],
			L["Right away, {name}. I've stood here so long the moss had started to hope."],
			L["With pleasure, {name}. Well. With what passes for it now."],
			L["Here, {name}. I won't ask what it's for. The dead are discreet."],
			L["Ask away, {name}. Death made me patient, and Undercity made me bored."],
			L["Done, {name}. Come back when it fades. I'm not going anywhere. Ever."],
			L["Certainly, {name}. Better work than hauling ichor for Faranell."],
			L["Easiest thing I've done all week, {name}, and I dug myself out of a grave."],
			L["Of course, {name}. Eternity's long; I can spare a moment of it."],
			L["Gladly, {name}. Beats standing in the Ruins of Lordaeron looking haunted."],
			L["Ask a Forsaken, get an answer, {name}. Ask an apothecary, get a waiver."],
			L["At your service, {name}. The Lich King never said please. You did."],
		},
		offer = {
			L["Stay among the living a little longer, {name}."],
			L["Take this, {name}. The grave can wait."],
			L["I was a physician in Lordaeron, {name}. Old habits die harder than I did."],
			L["No charge, {name}. The apothecaries would have made you sign something."],
			L["A gift from the grave, {name}. Don't worry, I washed it."],
			L["I've seen where heroes end up, {name}. I live there. Take this."],
			L["Take this, {name}. I learned the hard way you can't take it with you."],
			L["The only thing I own that isn't slightly damp, {name}. It's yours."],
			L["Hold on to yourself, {name}; this helps. The pieces are hard to find later."],
			L["Take this, {name}. The Plaguelands are full of people who didn't."],
			L["A small kindness, {name}. Tirisfal could use more of them."],
			L["Tirisfal fog gets into everything, {name}. So does this, but pleasantly."],
			L["Here, {name}. Kept cool for you, like everything I carry."],
			L["I've outlived everyone I knew, {name}. I'd rather not outlive you. Take this."],
			L["Pardon me, {name}. I'm told I lurk. I'm trying to lurk helpfully."],
			L["Out of my own pocket, {name}. The dead don't need much."],
			L["I've already had the worst day there is, {name}. Let's spare you yours."],
			L["Wind's off the Plaguelands, {name}. Take this, and breathe through your mouth."],
			L["The crows have been watching you, {name}. Let's disappoint them."],
			L["Here, {name}. Tirisfal grows nothing but pumpkins and grudges. This is neither."],
			L["The one thing from Undercity you needn't boil first, {name}."],
			L["Eternity is long, {name}, and I've spent a fair bit of it practising this."],
			L["For the road, {name}. Undercity-made, so do keep it away from open flame."],
			L["It's odourless, {name}, which I'm told makes it my best feature."],
			L["Forsaken are famously patient, {name}. I just couldn't wait to give you this."],
			L["No strings attached, {name}. I cut mine when the Lich King lost his grip."],
			L["Fresh from Tirisfal, {name}. Well, fresh for Tirisfal."],
			L["Passing Pyrewood, {name}? Take this. The village has a bad habit after dark."],
			L["The Scarlets would call this unholy, {name}. From me, they'd say it of bread."],
			L["Don't flinch, {name}. It's a spell, not a bite."],
			L["Here, {name}. The Royal Apothecary Society had no hand in this one. Promise."],
			L["You look tired, {name}; from me, that's a professional opinion. So: this."],
			L["You looked a bit peaky, {name}. Then again, I'm a poor judge of colour."],
			L["On the house, {name}. The house is a crypt, but it's paid off."],
			L["Take this, {name}. Agamand Mills is full of folk who also had places to be."],
			L["Bound for Tarren Mill, {name}? Take this. The neighbours throw things."],
			L["Every life I keep is one the Scourge doesn't get, {name}."],
			L["The living sleep, {name}. I go about doing this instead."],
			L["Mind yourself, {name}, and take this. Not all Tirisfal's dead have my manners."],
			L["The Deathguard can't watch every road, {name}. This can."],
			L["Don't mind me, {name}. Just a passing corpse doing a good turn."],
			L["It's free, {name}. The embalming afterwards is not, so do be careful."],
			L["A Forsaken's gift, {name}: cold, a little grim, and good for you."],
			L["Off to the Scarlet Monastery, {name}? Take this. They'll take the rest."],
			L["I'd give you advice, {name}, but mine is mostly about digging. Have this."],
			L["Don't mind the hand that gave you this, {name}. It's mine. Usually."],
		},
		kin = {
			L["We Forsaken must look after each other, {name}."],
			L["Between us corpses, {name}, you're well preserved. This should keep you so."],
			L["Lose a finger, {name}, and I've a spare. Forsaken share. Today, it's this."],
			L["Is your jaw clicking too, {name}? Here; it won't help that, but it'll help."],
			L["A small victory for Sylvanas, {name}: one of hers, better off than yesterday."],
			L["Brill or Deathknell, {name}? We all woke up somewhere. Now wake up to this."],
			L["When the Scourge calls, {name}, we won't be home. Or easy to take. Here."],
			L["The Bulwark holds, {name}, and so do we: held together, and held up by this."],
			L["Lordaeron raised us twice, {name}. Let me raise your spirits a third time."],
			L["We walked out on the Lich King, {name}. He never found help this good. Here."],
			L["The Dark Lady needs us whole, {name}. This gets you near enough."],
			L["You smell of Tirisfal, {name}. From us, a compliment. So is this."],
			L["We've forever, {name}. Take this; let's not spend it waiting for the lift."],
			L["Forsaken to Forsaken, {name}: take this. The sewer shortcut is not a shortcut."],
			L["If the Deathguard ask, {name}, I was issuing supplies. This one's yours."],
			L["Our kind don't get many kindnesses, {name}. Let's keep them in the family."],
			L["Same grave dirt, same Dark Lady, {name}. That's family, and family gets this."],
			L["Keep the faith, {name}. In each other, I mean. Here's mine, in you."],
			L["The dead look after the dead, {name}. The living could learn a thing or two."],
			L["We've both seen the inside of a grave, {name}. Dreadful service. Here's better."],
			L["Mordo did your stitches too, {name}? This should help them hold."],
			L["Our time will come, {name}. We've nothing but time, so I'll spend some on you."],
			L["Recall the Lich King's voice, {name}? Mine's kinder, and it gives you this."],
			L["You kept your nose, {name}. Not all of us did. Keep the rest with this."],
			L["We were all Lordaeron once, {name}. Some kept the accent. I kept the manners."],
			L["The living do try, {name}. Be kind to them, as I am to you. Here."],
			L["Still got both eyes, {name}? Show-off. Take this anyway."],
			L["Did you call on your old family too, {name}? Mine took it badly. You get this."],
		},
		group = {
			L["Take this; stay alive, {name}. Undercity's housing list is already very long."],
			L["That's for you, {name}. If I fall down, give it a minute. Old habit."],
			L["Here, {name}. I'll take the front. What's the worst that could happen? Again?"],
			L["There you are, {name}. Now keep upwind of me. It's better for morale."],
			L["Last party I joined, {name}, I woke in a crypt. This is me improving on that."],
			L["Here, {name}. Anything that bites, point it at me. Nothing left worth eating."],
			L["For you; heal the others first, {name}. I run on spite and embalming fluid."],
			L["Take this, {name}. If it goes badly, don't worry. I've died before; it passes."],
			L["Fought the Scourge from both sides, {name}. This side shares its blessings."],
			L["Stay close, {name}; take this. I won't scream at the ghouls. Old neighbours."],
			L["I've walked the Plaguelands at night, {name}. With this, so can you."],
			L["The corpse at the back blessed you, {name}. That's me. Please don't bury it."],
			L["Take this; stay together, {name}. Easier than putting somebody back together."],
			L["Take this; don't wait for me, {name}. I shamble, but forever. I'll catch up."],
			L["Here, {name}. Keep the torches clear of me. I'm old, dry and very flammable."],
			L["That's yours, {name}. Don't check me for a pulse. It worries people."],
			L["Take this, {name}; mind the green puddles. I've seen what they do. I'm it."],
			L["Lordaeron fell with me in it, {name}. With this on you, today won't be worse."],
			L["Take this and stick together, {name}. The apothecaries pay well for strays."],
			L["For you, {name}. If this ends underwater, don't mind me. Breathing's optional."],
			L["The Dark Lady blesses no one, {name}. I've made an exception for this party."],
			L["When we win, {name}, drinks at the Gallows' End in Brill. This one's on me now."],
			L["That's from me, {name}, not the flies. They're with me, though."],
			L["Here, {name}. I'll watch the rear. Nothing sneaks up on one who can't blink."],
			L["Here, {name}. If I lose an arm in there, bring it out. I'm fond of it."],
			L["That's yours, {name}. Leave the bodies to me afterwards. Waste not."],
			L["Take this and send them my way, {name}. I don't bleed. I come apart a little."],
			L["Here, {name}. When they cast fear, look to me. I'll be the one not running."],
			L["Take this, {name}, and mind the abominations. Distant cousins. We don't speak."],
			L["That's for your legs, {name}. If I walk oddly, it's fine. It's a new leg."],
			L["Here; shout if you need more, {name}. My ears are mostly where I left them."],
			L["Take this so nobody falls, {name}. If somebody does, I know the spirit healer."],
			L["Don't fret the odds, {name}. Lordaeron's army had better ones. You have this."],
			L["Here, {name}. Good party: all on our feet, and only one of us needs embalming."],
			L["There, {name}. Now watch my back. Some of the stitching there is very old."],
			L["Here, {name}. Should I fall, no hurry raising me. I could use the lie-down."],
		},
		night = {
			L["The dead keep terrible hours, {name}. Nice to have someone to give this to."],
			L["Midnight, {name}: the best hour to be up. Have this, and stay up with me."],
			L["The living are all asleep, {name}. We Forsaken call this the quiet shift. Here."],
			L["Late, {name}? In Undercity, this is lunchtime. Have some."],
			L["The Scourge used to walk at this hour, {name}. Now it's ours, and so is this."],
			L["Night, {name}. Nobody can tell I'm pale. Or that I'm kind. Take this."],
			L["Dark as the Undercity, {name}. Proper lighting. Here's a little glow for you."],
			L["Fog, moonlight, mildew, {name}: Tirisfal weather. This keeps the damp out."],
			L["The banshees start singing now, {name}. Take this; they're only practising."],
			L["Stars over Tirisfal, {name}: the one thing up there that never rotted. Here."],
			L["Past midnight, {name}. The graveyards are quiet. Take this; stay out of them."],
			L["An owl saw me and left, {name}. Sensible bird. You stayed, so this is yours."],
			L["Moonlight suits us, {name}. It hides the stitching. This hides the rest."],
			L["Don't stay up for me, {name}. I gave up sleep years ago. Take this and rest."],
			L["Long night, {name}? Mine's been going since the Plague. This helps with yours."],
			L["Night in Tirisfal, {name}. Even the bats keep their voices down. Here, quietly."],
			L["The banshees call this the witching hour, {name}. Here's some witchery."],
		},
		morning = {
			L["Morning, {name}? I've been up all night, and all of last decade. Have this."],
			L["The sun's up, {name}. Take this; I'll stand in the shade. Things peel."],
			L["Early start, {name}. I miss yawning. Have this and do one for me."],
			L["Sunrise, {name}. My least favourite colour. This is my favourite gift."],
			L["Dawn over Tirisfal, {name}: grey, then less grey. This adds a little colour."],
			L["Morning, {name}. The Gallows' End porridge moved again. Have this instead."],
			L["The roosters in Brill still crow, {name}. Nobody's told them. Here's a wake-up."],
			L["Morning, {name}. The Deathguard get a change of shift. I don't. Have this."],
			L["Morning, {name}. I don't wake up now; I stop lying down. Then I hand out this."],
			L["Mornings were the worst of being alive, {name}. This should make yours better."],
			L["The early bird gets the worm, {name}. The early Forsaken gets you this."],
			L["Breakfast, {name}? I'll pass; my appetite went with my insides. Have this."],
			L["Up with the sun, {name}? I'm up with everything. Take this while I am."],
		},
		-- Said in Undercity alone (RP.HOME), in place of anybody's lines for a
		-- city, which were written with Stormwind's warm beds in mind.
		city = {
			L["Take this before the lift, {name}. The last man who rushed it is still falling."],
			L["Undercity has it all, {name}: a bank, an inn, and this, free. Mind the sewers."],
			L["Even the rats bow to the Dark Lady here, {name}. Take this before one asks."],
			L["Take this; mind the canal, {name}. It's green for a reason, and it isn't moss."],
			L["Undercity's lovely this time of year, {name}. It's always this time. Here."],
			L["We moved into Lordaeron's cellar, {name}, kept the good silver, and share this."],
			L["The Royal Quarter's that way, {name}. Take this; the banshees keep score."],
			L["The bat handler swears they're friendly, {name}. Take this before you test it."],
			L["Magic Quarter's that way, {name}. Take this; don't drink the glowing puddles."],
			L["The throne room's upstairs, {name}. Nobody sits in it. Take this instead."],
			L["The Apothecarium's that way, {name}. Take this; don't touch, sniff or sign."],
			L["Rogues' Quarter's through there, {name}. Take this; count your fingers after."],
			L["Never turn your back on a dreadlord, {name}. We learned that here. Take this."],
			L["The War Quarter's that way, {name}. Here, so you arrive as cheerful as it is."],
			L["Trade Quarter's round the ring, {name}. It's all second-hand. This isn't."],
		},
		-- Lines about how the living take to a Forsaken, which would be nonsense
		-- to another one: RP.Pick adds them to the moment's own pool only for
		-- somebody who is not kin, and never at home, where nearly everybody is.
		outsider = {
			thanks = {
				L["Most folk greet a Forsaken with holy water, {name}. You're a welcome change."],
				L["Few stop for a Forsaken, {name}. You did, and I noticed. Thank you."],
				Back(L["Warm, generous and alive, {name}. I can only match you on one. Here it is."]),
				L["You came near enough to cast, {name}. Most of the living won't. Thank you."],
				L["Kind to a Forsaken, {name}? They'll talk about you in Orgrimmar."],
				L["A credit to the living, {name}, thanked by the dead. Not fierce competition."],
			},
			asked = {
				L["Contrary to rumour, {name}, not everything a Forsaken hands out is a plague."],
				L["Forsaken can't be charmed, {name}, they say. Asking nicely works, though."],
				L["You asked a Forsaken for help, {name}. Somewhere, a paladin just fainted."],
			},
			offer = {
				L["Take this instead of small talk, {name}. Mine tends to unsettle people."],
				L["They say the Forsaken have no friends, {name}. I'm recruiting. Signing gift."],
				L["Take this, {name}. If anyone asks, the Forsaken were perfectly charming."],
				L["Take this; stay alive, {name}. I've tried the alternative. Can't recommend it."],
				L["I don't bite, {name}. I bless. Not the living, usually. You're an exception."],
				L["Yes, {name}, I'm dead. No, it isn't catching. Here."],
				L["Take this, {name}. The Bulwark taught me to look out for the living."],
				L["Living's a fragile hobby, {name}. Let's keep you at it."],
				L["Take this, {name}. I'd hate for us to end up neighbours."],
				L["Stay warm, {name}. One of us ought to, and this should help."],
			},
		},
		pet = {
			L["You don't mind the smell, {name}. That's why we get on."],
			L["Of all the living, {name}, you're the only one I trust."],
			L["Stay close, {name}. The dead keep poor company, but you don't."],
		},
		petpraise = {
			L["Well done, {name}. Death itself stepped aside for you."],
			L["Excellent, {name}. The Dark Lady would approve."],
			L["Ha. Vicious, {name}. You'd make a fine Deathstalker."],
		},
		petcomfort = {
			L["Still breathing, {name}? Good. Stay that way, for me."],
			L["Easy, {name}. One of us dying was enough. Rest."],
			L["There, {name}. I've no warmth to give, but I'm here."],
		},
	},
	tauren = {
		thanks = {
			L["The Earth Mother saw your kindness, {name}. She nudged me. Quite hard."],
			L["Thank you, {name}. May the winds guide you."],
			L["Thank you, {name}. I'm deeply moved, and it takes a lot to move a tauren."],
			L["It's a long way up to a tauren's heart, {name}. You found it."],
			Back(L["I felt that from horn to hoof, {name}. Returned, hoof to horn."]),
			Back(L["A gift given is a seed planted, {name}. Here is the harvest."]),
			Back(L["That deserves a feast, {name}. The feast can wait; {buff} can't."]),
			L["Thank you, {name}. Should you ever need a wall to hide behind, I'm free."],
			L["Thank you, {name}. My grandmother said kindness comes back on the wind."],
			Back(L["Returned faster than a wind rider, {name}, and with much less screeching."]),
			Back(L["Returned, {name}. The quilboar never learned to give back, and look at them."]),
			L["Thank you, {name}. My ancestors are all nodding. It's a great deal of nodding."],
			Back(L["In Mulgore we return a gift before the grass under it grows back, {name}."]),
			L["Thank you, {name}. I'll name my next kodo calf after you. They're lovely."],
			Back(L["Kindness is rarer than shade in the Barrens, {name}. Here's some back."]),
			L["I'll carve this on a totem, {name}. Tauren carve slowly; expect it by spring."],
			L["Bloodhoof Village will hear of this at supper, {name}. Thank you."],
			Back(L["Cairne taught us to honour every kindness, {name}, and so I do."]),
			Back(L["Thank you, {name}. Hamuul says the land repays those who tend it. So do I."]),
			L["In Thunder Bluff we'd beat a drum for that, {name}. Imagine it. Thank you."],
			L["The Earth Mother gives without counting, {name}. You've been listening to her."],
			L["Thank you, {name}. My heart's as full as a kodo after the spring grass."],
			L["The elders on Elder Rise would approve, {name}. Slowly, after a long talk."],
			L["Thank you, {name}. If you pass through Mulgore, ask for me. The big one."],
		},
		asked = {
			L["Of course, {name}. Stand tall and be at peace. I'll handle the tall part."],
			L["Ask and it is given, {name}. The herd shares what it has."],
			L["Of course, {name}. Stand back a pace; I do this with my whole body."],
			L["Gladly, {name}. Mind the tail."],
			L["The Earth Mother gives freely, {name}, and so do her largest children."],
			L["Gladly, {name}. Tauren are slow to anger and quick to help."],
			L["Refuse you, {name}? My ancestors would never let me hear the end of it."],
			L["Of course, {name}. A tauren says yes the way the plains grow grass: easily."],
			L["Of course, {name}. One moment; my hands are big and the spell is small."],
			L["After a season herding kodo, {name}, a polite request is a holiday. Here."],
			L["The Earth Mother says share, {name}. My stomach says lunch. She outranks it."],
			L["Of course, {name}. Stand still as a totem; this won't take long."],
			L["Spirits of the plains, lend me your strength. Here, {name}."],
			L["Magatha would want a favour for it, {name}. Baine would just say yes. So: yes."],
			L["Hold still, {name}. I've practised on kodo, and they're far less polite."],
			L["Of course, {name}. A shu'halo never refuses a traveller. Or a second helping."],
			L["Of course, {name}. The plains taught me patience; the kodo taught me to share."],
			L["Gladly, {name}. Ancestors, steady my hand. Not my hooves; they're fine."],
			L["Always, {name}. Cairne never once turned a friend away. I won't be the first."],
			L["Ask anything, {name}. A tauren has strength to spare and time to listen."],
		},
		offer = {
			L["Take this, {name}, and walk with the Earth Mother. You can't get lost."],
			L["May An'she light your path, {name}, and this go with you."],
			L["You looked like you could use a friend, {name}. I'm a very big one."],
			L["Take this, {name}. The Earth Mother would scold me if I walked past."],
			L["Tread lightly, {name}, and take this. From someone who never has."],
			L["The wind said you'd pass, {name}, so I had this ready. Terrible gossip."],
			L["Take this, {name}. I'd lend you my kodo too, but he's less generous than me."],
			L["The shu'halo say carry what you can for others, {name}. I can carry a lot."],
			L["Take this, {name}. If the centaur trouble you, say Thunder Bluff sends regards."],
			L["Here, {name}. Plainstriders run from me for no reason at all. You needn't."],
			L["For you, {name}. Visit Mulgore sometime. The grass is soft and nobody hurries."],
			L["Here, {name}. Grandmother blessed travellers and fed them. I'm out of bread."],
			L["The spirits asked me to mind you, {name}. I said yes before they'd finished."],
			L["Here, {name}. Kodo share the watering hole; I can share this."],
			L["Here, {name}. Tauren leave the world a little better, and a little trampled."],
			L["The Earth Mother would offer you a nap, {name}. I offer this."],
			L["Druids call it a blessing, hunters luck, {name}. Tauren call it manners."],
			L["Take this, {name}. If a harpy screeches at you, screech back. They hate that."],
			L["Here, {name}. A tauren blessing: sturdy, slow to fade, smells faintly of sage."],
			L["Here, {name}. The Venture Company would charge you for this. I won't."],
			L["From the high mesas of Thunder Bluff, {name}, where even the wind is friendly."],
			L["The ancestors watch the roads, {name}. I just help them out a little."],
			L["A gift should be heavy with meaning and light to carry, {name}. This is both."],
			L["The Earth Mother made the world wide so I'd meet folk like you, {name}. Here."],
			L["Hunt with respect and the land feeds you, {name}. That's my wisdom. Here."],
			L["Here, {name}. Not every tauren would share. The Grimtotem certainly wouldn't."],
		},
		kin = {
			L["The Earth Mother watches over us both, {name}. Today I'll help her."],
			L["Somebody warn the doorframes, {name}. Two of us, and now you're even sturdier."],
			L["Plains or peaks, {name}, a shu'halo heart is a big one. Here's some of mine."],
			L["Horns and helmets, {name}. Only another tauren knows the pain. This eases it."],
			L["Rain on fur takes a week to dry, {name}. This keeps you warm meanwhile."],
			L["Between tauren, {name}: the lifts were built by somebody smaller. Here."],
			L["Our ancestors watch us both, {name}. Let them see me share this with you."],
			L["From Mulgore to Feralas, {name}, the herd finds itself, and looks after itself."],
		},
		group = {
			L["Take this, {name}, and get behind me. There's room for the whole party."],
			L["The herd moves together, {name}, blessed. Mind my hooves; the herd has learned."],
			L["Low ceilings ahead, {name}? I'll be the first to find out. Take this."],
			L["Here, {name}. I'm slow to anger, but I hold a grudge for the whole party."],
			L["Take this, {name}. Need a wall to hide behind? I'm most of one. Come on."],
			L["That'll steady you, {name}. When I war stomp, everybody sit down anyway."],
			L["Everyone fed? Everyone blessed? Good, {name}. Tauren never lead a hungry herd."],
			L["That'll keep the chill off, {name}. If the water's deep, you're riding on me."],
			L["Take this and stay close, {name}. My ancestors walk with us, more quietly."],
			L["Here, {name}. If I fall, don't try to carry me. Drag me. Fondly."],
			L["With this we'll move like a stampede, {name}. Sorry about the flowers."],
			L["Take this, {name}. Nobody walks alone at the rear; I'll be there, looming."],
			L["There, {name}. Say when to charge. Tauren are slow to start, slower to stop."],
			L["Take this; nobody wander, {name}. The last who did in the Barrens still is."],
			L["Here, {name}. A herd is strongest when nobody wanders off to graze."],
			L["Here, {name}; watch the ground. Quilboar dig traps; I find them hoof first."],
			L["Into the fight with a calm heart and this, {name}. The rage can come later."],
			L["May the Earth Mother keep this herd, {name}. I've done my part."],
		},
		morning = {
			L["An'she rises, {name}, and so do we, with this. Slower, in my case."],
			L["An'she is the Earth Mother's eye, {name}. He's watching; let's look generous."],
			L["Morning, {name}. The kodo are up, the grass is wet, and this is yours."],
			L["I've greeted the sun, the wind, two plainstriders, {name}. Now you, with this."],
			L["Dew on the grass, dew on my fur, {name}. This'll warm you through."],
			L["Early, {name}. That mist over Mulgore? Kodo breath. This smells far better."],
		},
		night = {
			L["Mu'sha keeps the night watch, {name}. I'll keep an eye on you too. Here."],
			L["The moon's out, {name}. Mu'sha sees you and approves of this. I asked."],
			L["Late, {name}. The kodo are asleep, and they snore like thunder. Take this."],
			L["Stars out, {name}. Each one's an ancestor. That one's winking at your blessing."],
			L["Mulgore is so quiet at night you hear the grass argue, {name}. Here, quietly."],
			L["Quiet now, {name}. At this hour, even my hooves tiptoe. And give gifts."],
		},
		pet = {
			L["The Earth Mother made you well, {name}. Walk with me."],
			L["Peace, {name}. The winds of Mulgore are gentle today."],
			L["You and I were meant to share this road, {name}."],
			L["Walk with me, {name}. The plains are wide and the sky is kind."],
			L["You hear the land as I do, {name}. Stay close."],
		},
		petpraise = {
			L["Well done, {name}! The Earth Mother watches you with pride."],
			L["Mighty, {name}. Your strength honours the ancestors."],
			L["That was a great hunt, {name}. The plains will sing of it."],
			L["Proud work, {name}. An'she smiles on your hunt."],
			L["Mighty indeed, {name}! The herds will speak of you."],
		},
		petcomfort = {
			L["Rest, {name}. The Earth Mother will heal what I cannot."],
			L["Be calm, {name}. The ancestors watch over you, and so do I."],
			L["Slowly, {name}. Breathe with the land. You are safe now."],
			L["Be still, {name}. Let the earth hold you a while."],
			L["Rest, {name}. Even the strongest bull lies down sometimes."],
		},
	},
	troll = {
		thanks = {
			Back(L["Ya too kind, {name}! This one's from me."]),
			L["Thanks, mon! Da spirits smile on ya, {name}."],
			Back(L["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."]),
			L["Death's gonna be real disappointed, {name}. Thanks, mon."],
			L["Fine work, {name}. Almost as fine as me. Almost."],
			Back(L["A troll can grow back a hand, {name}. Can't grow back honour. Here."]),
			L["Ya just made a troll smile, {name}, and we got a lot of teeth."],
			L["Da loa keep a tally, {name}. You're on da good side of it."],
			Back(L["Beat me to it, {name}! Darkspear hate bein' second. Now we're even."]),
			Back(L["I owe ya now, {name}, and trolls only like owin' da loa. Settled."]),
			L["I'll tell all of Sen'jin 'bout ya, {name}. Makes a change from crabs."],
			L["My hair just stood up taller, {name}. Didn't know it could. Thanks, mon."],
			Back(L["Da spirits say give it back, {name}. They nag, but they're right."]),
			Back(L["Mojo for mojo, {name}: oldest trade in da jungle."]),
			Back(L["Vol'jin said repay kindness quick, {name}. He said a lot. Dat one stuck."]),
			Back(L["That deserves a dance, {name}. Lucky ya: {buff} instead."]),
			Back(L["Jungle rule, {name}: what ya give comes back, often with teeth. Not this one."]),
			L["A gift for a troll, {name}? We never forget a kindness."],
			Back(L["Old Sen'jin said a gift is a promise, {name}. I keep mine. Here."]),
			Back(L["Back on da Echo Isles that earned a feast, {name}. Here's da short version."]),
			L["That one's goin' in da stories by da fire, {name}. Ya get a good part."],
			Back(L["Nice, {name}. Darkspear pay back quick. We got places to be. Mostly da beach."]),
			L["Stranglethorn gives nothin' for free, {name}. Nice to see somebody does."],
			L["Zalazane would've kept that for himself, {name}. Good thing ya ain't him."],
		},
		asked = {
			L["Sure thing, {name}. Hold still; mojo hates a movin' target."],
			L["No trouble, {name}. Da loa like ya."],
			L["Stay away from da voodoo, {name}. Except this one. This one's fine."],
			L["Close ya eyes, {name}. Mojo gets shy when people watch."],
			L["Ya don't gotta ask twice, {name}. Ya barely gotta ask once."],
			L["Sure, {name}. A troll is mostly swagger. Da rest is this."],
			L["Ya asked polite, {name}. Polite gets da good stuff."],
			L["Ya came to da right troll, {name}. Da wrong one's over there, fishin'."],
			L["Yes, {name}. Da loa owe me a favour, and I'm spendin' it on you."],
			L["Got a pouch full of mojo, {name}. Don't touch da other pouch."],
			L["Anything for ya, {name}. Not my hair, though. Hair is sacred."],
			L["Troll magic, {name}, served hot. Blow on it first."],
			L["Right away, {name}. A Zandalari priest would make a week of this."],
			L["Easy one, {name}. Hard one's gettin' a raptor to sit still."],
			L["Troll rule, {name}: never make a friend beg or a raptor wait. Here."],
			L["Don't wiggle, {name}. Last one who did got da spell and a new haircut."],
			L["No problem, {name}. Darkspear always got time for a friend. And a nap."],
			L["Sure, {name}. Hold still, like a fisherman at Sen'jin waitin' on a bite."],
			L["Yes, {name}. Never turn a friend away, Vol'jin always said. He'd know."],
			L["Sure thing, {name}. I'll hum a little. Witch doctors say it helps."],
		},
		offer = {
			L["Da loa watch over ya, {name}. They're real nosy that way."],
			L["Stay sharp, {name}. Take this with ya."],
			L["Ya look like somebody who appreciate quality, {name}. Here: quality."],
			L["Here, {name}. Walk like ya own the jungle. I do."],
			L["Everybody need mojo, {name}. I make so much I gotta give it away."],
			L["A little somethin' for ya, {name}. Don't ask where da loa got it."],
			L["Go on, {name}. Whatever tries to eat ya now gets indigestion."],
			L["Ya look dangerous now, {name}. Almost as dangerous as a troll."],
			L["No charge, {name}. Ya don't owe da loa a thing. Probably."],
			L["Raptors got bigger teeth than me, {name}. Now they got a problem."],
			L["Troll hospitality, {name}: ya get mojo, ya get a smile, ya don't get my fish."],
			L["Walk with mojo, {name}. Everybody else is just walkin'."],
			L["Free mojo, {name}! Quick, before da witch doctor finds out."],
			L["Da loa said give this to da next good soul, {name}. That's you."],
			L["Here, {name}. Hakkar never shared. Look what happened to him."],
			L["Jungle's got two kinds of folk, {name}: ready, and lunch. You're ready."],
			L["Easy, {name}. This one tickles. Don't laugh; it gets offended."],
			L["Take this, {name}. Darkspear never send a friend off empty-handed."],
			L["Darkspear know what it is to need a friend far from home, {name}. Here."],
			L["Watch for da Bloodscalps, {name}. Same tusks as me, worse manners. Take this."],
			L["Walk easy, {name}, with this. Life's long if ya don't rush it, short if ya do."],
			L["My granny was a witch doctor, {name}. Share, she said, and look scary doin' it."],
			L["From Sen'jin Village, {name}. Smells a bit like fish. Works fine, though."],
			L["Stay loose, {name}. Tense folk trip on roots. Take this, and relax."],
			L["Da spirits whisper ya name, {name}. Somebody's. They said give ya this."],
		},
		kin = {
			L["We look after our own, {name}. Always, mon."],
			L["Da rest of Azeroth stand straight, {name}. We got style. Now ya got mojo too."],
			L["Ya tusks look sharp, {name}. Mine too. Now da rest of ya does."],
			L["Every troll's family, {name}, and family gets this. Even ones owin' me gold."],
			L["Da Echo Isles are in our blood, {name}, yours and mine. Here's a bit of home."],
			L["Two trolls, {name}. Da room just got taller and more relaxed. Here, for ya."],
			L["Da loa got their eyes on both of us, {name}. Let 'em see me share."],
			L["Troll to troll, {name}: only we know how hard it is to buy boots. Here."],
			L["Our ancestors had empires, {name}. We got each other, and this. Fair trade."],
		},
		group = {
			L["Stay close, {name}. Trolls regenerate; da rest of ya get this instead."],
			L["Crew's got style, {name}. Now it's got mojo too."],
			L["We go in together, {name}, blessed, and come out together. That's the plan."],
			L["Nobody fallin' today, {name}; ya got this. Death can wait for da next group."],
			L["Take this, {name}; keep ya head down. I keep mine up. Somebody gotta look good."],
			L["Take this, {name}. Raptor formation: fast, loud, and nobody look back."],
			L["Take this, {name}. If a big snake shows up, don't run. Stand behind me."],
			L["Need more mojo, {name}? Just shout. Not too loud; da loa are nappin'."],
			L["Sen'jin will hear of this one, {name}. With this, it gets a happy endin'."],
			L["My tusks can't be everywhere, {name}, but this can. Stay near."],
			L["Nobody panic, {name}. Panic is bad mojo. This here is good mojo."],
			L["Take this, {name}. See an idol with glowin' eyes? Don't touch it. Trust me."],
			L["Stay loose, {name}, and take this. Fights go better when ya smilin'. Mostly."],
			L["Darkspear fight together or not at all, {name}, and share da mojo. Here."],
			L["Ready, {name}? Take this. Any Gurubashi, let me talk first. Then ya hit 'em."],
			L["Take this and watch for traps, {name}. Trolls built half da old temples."],
			L["Da loa are watchin' this group, {name}. Let's give 'em a show. Start here."],
			L["I got ya back, {name}. Trolls got long arms for a reason."],
		},
		night = {
			L["Night's the best time for mojo, {name}. Nobody sees where it's from."],
			L["Da jungle wakes at night, {name}. So do I. This one's fresh."],
			L["High moon, {name}, restless spirits. This keeps 'em off ya."],
			L["Hir'eek da bat loa keeps late hours too, {name}. This is from us both."],
			L["This late, {name}, only trolls and trouble are up. I'm da nice one. Here."],
			L["Stars out, {name}. Each one a loa, Granny said. They all saw me give ya this."],
		},
		pet = {
			L["Ya be da best friend dis troll ever had, {name}."],
			L["Easy, {name}. Da loa smile on us both today."],
			L["Stay close, {name}, mon. Dis jungle be ours."],
			L["Come on, {name}. Da jungle be waitin' for us, mon."],
			L["Ya and me, {name}, we be da best hunters on da Echo Isles."],
		},
		petpraise = {
			L["Dat be how we do it, {name}! Ya got da spirit of da loa!"],
			L["Haha! Fine huntin', {name}! Ya make me proud, mon."],
			L["Ya strike like a raptor, {name}! Dey never see ya comin'."],
			L["Ha! Dat be a fine kill, {name}! Da loa be laughin'!"],
			L["Beautiful, {name}! Vol'jin himself be proud o' dat one, mon."],
		},
		petcomfort = {
			L["Easy, {name}. Da spirits not be takin' ya today."],
			L["Rest, {name}. Dis troll got ya, mon. Breathe slow."],
			L["Shh, {name}. Ya be safe now. Da loa be watchin' over ya."],
			L["Hold on, {name}. Dis troll got da mojo to fix ya."],
			L["Lay down, {name}. Ya safe here wit' me, mon."],
		},
	},
	bloodelf = {
		thanks = {
			L["Such courtesy does you credit, {name}. Nearly as much as it does me."],
			Back(L["How gracious, {name}. Allow me to return the favour."]),
			L["Thank you, {name}. I haven't felt this radiant since... well, this morning."],
			L["Kind of you, {name}. We sin'dorei never turn down free magic. Ask anyone."],
			L["Exquisite, {name}. I would know; I only accept the exquisite."],
			L["Lovely, {name}. I'll be insufferable about this all day. More than usual."],
			L["Thank you, {name}. It even goes with my gold trim. You have an eye."],
			Back(L["Returned in kind, {name}. A prettier kind, admittedly. I can't help it."]),
			L["Thank you, {name}. Visit Silvermoon; I'll show you all of it but Murder Row."],
			Back(L["Returned, {name}. Unlike Kael'thas, I give things back."]),
			L["Thank you, {name}. I felt that to the tips of my ears, and that's a long way."],
			L["Thank you, {name}. That was so kind my eyes nearly changed colour again."],
			L["A gift, unasked? Farstriders would call that an ambush. A lovely one, {name}."],
			L["Better than a mana crystal, {name}, and I've given those up. Mostly. Thank you."],
			L["Quick of you, {name}. Elves live for centuries, and you still beat me to it."],
			L["Charming, {name}. The sun favours the generous, and so do I."],
			L["Thank you, {name}. I'll mention you at court. Well, at a very exclusive picnic."],
			L["Thank you, {name}. Courtesy is rare outside Silvermoon. Yours shines."],
			L["Unasked kindness, {name}! Somebody tell Rommath; he'll want to study it."],
		},
		asked = {
			L["Naturally, {name}. Only the finest for you."],
			L["For you, {name}? Of course. The sun gives freely."],
			L["Patience, {name}. Radiance can't be rushed, only admired."],
			L["Of course, {name}. {buff}, delivered with impeccable posture."],
			L["You asked nicely, {name}. In Silvermoon that counts for everything."],
			L["One moment, {name}. I never cast anything without checking my hair."],
			L["At once, {name}. Keeping someone waiting is so terribly unfashionable."],
			L["Certainly, {name}. Stand back a step; my sleeves are enchanted and very wide."],
			L["Magisters would bill you for this, {name}. I only ask to be admired."],
			L["At once, {name}. If it goes well, tell everyone. If not, blame the robe."],
			L["At once, {name}. The dragonhawk can wait; it's used to waiting while I dress."],
			L["Gladly, {name}. We once took the Light from a naaru. Asking is so much nicer."],
			L["Three centuries of casting, {name}, and you're the first to say please."],
			L["Gladly, {name}. Silvermoon's brooms sweep themselves, so my hands are free."],
			L["Of course, {name}. I keep my other spells for the rude."],
		},
		offer = {
			L["Anar'alah belore, {name}. May the sun guide you, and light your good side."],
			L["Shorel'aran, {name}. Fight with elegance, and with this."],
			L["Take this, {name}. Whatever happens out there is merely a setback."],
			L["Everyone deserves to shine, {name}. Only a little less than me, of course."],
			L["The sun is with you, {name}. I simply held the door for it."],
			L["Go on, {name}, take it. The Sunwell's back; we can afford to be generous."],
			L["For you, {name}: {buff}, lightly scented with Silvermoon."],
			L["Here, {name}. Hand-cast in Silvermoon, so do try not to scuff it."],
			L["A little Sunwell for you, {name}. It's been through a lot; treat it kindly."],
			L["Be prepared, {name}. We weren't, once, and now we have a scar for a road."],
			L["Here, {name}. I only give to the worthy. How convenient that you walked by."],
			L["Take this, {name}. It's been in my family for moments."],
			L["We sin'dorei have lost much, {name}. Never our generosity. Or our cheekbones."],
			L["Take this, {name}. Should a mana wyrm follow you, it's only jealous."],
			L["Seven thousand years to perfect generosity, {name}. We started last week."],
			L["Take this, {name}. It came through the Undercity orb, so it's slightly dizzy."],
			L["For you, {name}. It matches everything. I checked, obviously."],
			L["Take this, {name}. If a ghoul stops you, say Silvermoon's still standing."],
		},
		kin = {
			L["The Sunwell shines for us both, {name}. Let me share its light."],
			L["Two sin'dorei, {name}: twice the elegance. Here's the finishing touch."],
			L["You too, {name}? Two sin'dorei, one mirror. Take this; now you look better."],
			L["Like the phoenix, {name}, we keep rising. This helps you look good doing it."],
			L["Between sin'dorei, {name}: yes, the Horde is loud. This, at least, is quiet."],
			L["Sin'dorei to sin'dorei, {name}: we never speak of the green eyes. Take this."],
			L["Magister or Farstrider, {name}, the sun rises for us all. Here's some of it."],
			L["We knew Quel'Thalas before the Scourge, {name}. Here; let's earn the after."],
		},
		group = {
			L["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."],
			L["Stand where the light is good, {name}. With this on you, we'll look splendid."],
			L["A party at last, {name}. I did dress for one, and I brought gifts."],
			L["The sun shines on all of us, {name}. Mostly on me, but I share it. Here."],
			L["One for you, {name}, and one for the party's image, which I've taken on myself."],
			L["Here, {name}. If I fall, arrange me nicely. The rest I leave to the priest."],
			L["Take this; touch no enchanted relics, {name}. Well, I may. I've had training."],
			L["Every expedition needs somebody radiant, {name}. That's me. This is for you."],
			L["We fight together, {name}, and I'll tell it beautifully. Here, for your part."],
			L["Whoever mends us is to be thanked, {name}. Whoever blesses you, admired. Me."],
			L["Take this, {name}. If it goes badly, we blame the Scourge. It's traditional."],
			L["Mana potions are for emergencies, {name}. I've had eleven. This is for you."],
			L["We walked out of the ashes once, {name}. With this, we'll walk out of anything."],
		},
		morning = {
			L["The sun has risen, {name}, and so have I. We coordinate. Here's its light."],
			L["Dawn over Quel'Thalas is lovelier, {name}, but this blessing will do. Just."],
			L["Morning light, {name}: the most flattering hour. This makes it more so."],
			L["Breakfast in Eversong is fruit, tea and arcane, {name}. Skip to the arcane."],
			L["Dawn, {name}. Red and gold across the sky. Here's some of it, for you."],
			L["Morning, {name}. Only Silvermoon's guardians are up this early. And me. Here."],
		},
		pet = {
			L["You are a credit to Quel'Thalas, {name}. Truly."],
			L["Even the Sunwell's light can't outshine you, {name}."],
			L["Stay by me, {name}. Elegance suits us both."],
		},
		petpraise = {
			L["Splendid, {name}! Grace and fury, perfectly balanced."],
			L["Well done, {name}. The rangers of Silvermoon would envy you."],
			L["Exquisite, {name}. Not a single wasted motion."],
		},
		petcomfort = {
			L["Be still, {name}. Let the sun's light find you."],
			L["Shh, {name}. Rest now; I'll stand watch."],
			L["Easy, {name}. We're both still here, and that's enough."],
		},
	},
	nightborne = {
		thanks = {
			L["Your generosity is noted, {name}. In triplicate. Suramar remembers its friends."],
			Back(L["Most gracious, {name}. Allow me to repay you in kind."]),
			L["Thank you, {name}. Ten thousand years under a dome; I'm still practising that."],
			L["A gift with no favour owed? The court would faint. Thank you, {name}."],
			Back(L["Returned, {name}. We keep careful accounts of kindness. And of slights."]),
			L["I'll mention you to First Arcanist Thalyssra, {name}. Favourably, even."],
			L["Most kind, {name}. In Suramar we'd hold a banquet. Consider it held."],
			Back(L["I'd send a formal letter of thanks, {name}, but this seemed quicker."]),
			L["In Elisande's court a gift hid a knife, {name}. Yours hides none. Thank you."],
			L["Thank you, {name}. My manasaber approves of you, and she approves of no one."],
			L["Exquisite, {name}. Once I'd have said 'adequate'. The world has humbled me."],
			L["You fed a mind that once went hungry, {name}. We never forget those who do."],
			L["Centuries of court etiquette, {name}, and 'thank you' still says it best."],
			L["Thank you, {name}. You're invited to the next masquerade. Masks mandatory."],
			Back(L["Thank you, {name}. Oculeth would open a portal to say so. I'll simply cast."]),
		},
		asked = {
			L["Of course, {name}. A little arcane polish, just for you."],
			L["A reasonable request, {name}. Granted."],
			L["Certainly, {name}. The short version; the long one takes a lunar cycle."],
			L["A request, how refreshing. The court only ever made demands. Here, {name}."],
			L["Done, {name}, and free. Elisande would have charged you a favour for it."],
			L["There, {name}. No need to bow. A small nod would be lovely, though."],
			L["Of course, {name}. I've perfected this since before most cities had walls."],
			L["Granted, {name}. I'd ask a favour back, but I'm trying to be less Suramar."],
			L["Certainly, {name}. Forgive the flourish. We can't cast plainly; we've tried."],
			L["At once, {name}. Elisande once stopped time. I only need a second."],
			L["Of course, {name}. The ley lines here are shallow, but I'll make do."],
			L["Very well, {name}. Stand in the moonlight. Or by that lamp. Lamps will do."],
			L["Naturally, {name}. Suramar had a spell for everything. I remember several."],
		},
		offer = {
			L["Take this, {name}. Arcane gifts are wasted on the idle."],
			-- Suramar's arcana, not the Nightwell: they were weaned off it.
			L["A spark of Suramar's arcana for you, {name}. Use it wisely."],
			L["I've gone without magic once, {name}. I don't recommend it. Take this."],
			L["The world outside the dome is so large, {name}. And so under-enchanted. Here."],
			L["Arcwine is traditional, {name}, but {buff} travels better."],
			L["Do take this, {name}. It's rude to refuse Suramar's hospitality. Very rude."],
			L["Here, {name}. I'm told this is how outsiders say hello. Charming custom."],
			L["Take this, {name}. Magic hoarded is magic spoiled, as Suramar learned."],
			L["Once, I'd have made you bow for this, {name}. We've all grown."],
			L["The Kirin Tor do this too, {name}, bless them. Quite nicely, for newcomers."],
			L["A gift from under the dome, {name}. Kept fresh for a very, very long time."],
			L["Enjoy this, {name}. I used to cast it on nobility. You're an improvement."],
			L["I packed for the outside world like a gala, {name}. Four capes. Take this."],
			L["Here, {name}. Suramar work: overdesigned, overdecorated, and flawless."],
			L["Here, {name}. In Suramar this came with a string quartet. Do hum something."],
		},
		kin = {
			L["Suramar's children shine together again, {name}. Let me add to your glow."],
			L["Shal'dorei, {name}! You packed arcwine? No? Then take this instead."],
			L["Suramar's own, {name}. Take this; the rest of the world won't do it so well."],
			L["We survived the Legion and the withering, {name}. We can spare this."],
			L["Our tailors made it out of Suramar too, {name}. Take this to go with the robes."],
			L["We both remember going hungry, {name}. Never again; here, take what I have."],
			L["Out from under the dome, {name}. The sky's so big. This helps."],
			L["Two shal'dorei, {name}. The locals will think it's a gala. Gifts are expected."],
		},
		group = {
			L["An expedition, {name}! In Suramar this blessing needed six permits."],
			L["The dome kept us safe, {name}. Now one another must. Gladly; here."],
			L["Arcane for everyone, {name}. The court would call it waste. I call it company."],
			L["Take this, {name}, and follow my lead. Ten thousand years of walking in step."],
			L["In a party one shares one's magic, {name}. How novel. I rather like it."],
			L["An outing is a masquerade, {name}: smile, keep moving, and take a gift."],
			L["Stay in the light of my spells, {name}. It's the most flattering in the party."],
			L["After Elisande's court, {name}, this is a holiday. Nobody poisons the gifts."],
			L["Lost? Follow the one who glows, {name}. That's me. Here, now you glow too."],
			L["Take this, {name}. If I start lecturing on ley lines, do interrupt. Politely."],
			L["I watched my people wither, {name}. I won't watch friends fade. Nobody falls."],
			L["Here, {name}. Tell me if I'm being grand. I lose track. It's the millennia."],
		},
		night = {
			L["Night at last, {name}. Add this glow and some lanterns: nearly Suramar."],
			L["Under the dome it was always night, {name}. I feel at home, and generous."],
			L["The stars are out, {name}. We had better ones in Suramar. This will do too."],
			L["Nightborne, {name}, and here's the night. I'm dressed for it; now so are you."],
			L["At this hour, {name}, Suramar dressed for dinner. Here's your finery."],
		},
		morning = {
			L["Daylight, {name}. Ten thousand years under a dome, and it startles me. Here."],
			L["An early hour, {name}. The court never rose before noon. I'm reforming. Here."],
			L["Morning, {name}. The sun here is so very... unenchanted. Take this instead."],
			L["Morning, {name}. The dome never had one. I'm getting a taste for them. Here."],
			L["Dawn, {name}: the hour the court finally stopped gossiping. Here, quietly."],
		},
		pet = {
			L["You remind me there is more to life than arcwine, {name}."],
			L["Stay with me, {name}. Suramar's beauty pales beside a friend."],
			L["How fortunate I am, {name}, to walk with one so loyal."],
		},
		petpraise = {
			L["Superb, {name}. Elisande's finest could not have done better."],
			L["Well done, {name}. That was as precise as a ley line."],
			L["Remarkable, {name}. The Nightwell would glow for you."],
		},
		petcomfort = {
			L["Rest, {name}. I will not let the Withered take you."],
			L["Calm, {name}. Breathe slowly; the worst has passed."],
			L["Hush, {name}. Let the stars keep you while you heal."],
		},
	},
	goblin = {
		thanks = {
			Back(L["A favour for a favour, {name}! Pleasure doing business."]),
			Back(L["Thanks, {name}! Consider your account settled in full."]),
			L["Aw, {name}. I'd invoice you, but I'm feeling sentimental. It'll pass."],
			L["Thanks, {name}! I checked it for fine print. There wasn't any. Weird!"],
			Back(L["Returned with interest, {name}. Minus the interest. Don't get used to it."]),
			L["Much obliged, {name}! You've just been upgraded to preferred customer."],
			L["I'd name a rocket after you, {name}, but my rockets never last long. Thanks!"],
			Back(L["I'd have charged fifty gold for that, {name}. Let's call us even."]),
			L["Thanks, {name}! Quick hands. You'd do well in Booty Bay."],
			Back(L["A deal where both sides profit, {name}! I'd heard of those. Never seen one."]),
			Back(L["First free gift since Kezan blew up, {name}. Returning it before I price it."]),
			Back(L["Thanks, {name}! I appraised it at priceless. Here's one appraised the same."]),
			Back(L["Kindness in, kindness out, {name}. Best returns since the kaja'mite boom."]),
			Back(L["Even trade, {name}? My accountant just fainted. He does that around fair deals."]),
			L["Thanks, {name}! I'd shake on it, but I count my fingers after. Habit, not you."],
			L["Thanks, {name}! Gadgetzan could use a few more like you."],
		},
		asked = {
			L["You got it, {name}! Time is money, friend!"],
			L["Deal, {name}! I'll put it on your tab. Kidding!"],
			L["Right away, {name}! Satisfaction guaranteed or your {buff} back."],
			L["{buff}, {name}! Tips optional. Encouraged. Optional."],
			L["Fast, cheap or good, {name}? Today you get all three. Don't spread it around."],
			L["Sure thing, {name}! No explosions this time, I promise. Mostly promise."],
			L["For you, {name}? No charge. Put that in writing and I'll deny it."],
			L["Sure, {name}! Quote's zero gold. Lowest I've ever quoted. It stings a little."],
			L["Coming up, {name}! Full warranty included. Valid until it wears off."],
			L["Sure, {name}! I'd tinker with it, but you look in a hurry."],
			L["Easy, {name}. Steamwheedle rule: keep customers alive. They pay longer."],
			L["Gadgetzan's got the water trade, {name}. I've got this. Better margins."],
			L["Kezan standard, {name}: fast, loud, and done before you read the terms."],
			L["On it, {name}! Goblins never keep a customer waiting. Unless it pays."],
		},
		offer = {
			L["This one's on the house, {name}. Don't tell the Trade Prince."],
			L["Top-shelf stuff, zero fees, {name}. Today only!"],
			L["Free sample, {name}! If you like it, you know where to find me."],
			L["Here, {name}. If anything explodes near you today, that was unrelated."],
			L["Goodwill's an asset, {name}. Here's some {buff} for my books."],
			L["Take this, {name}. Safety first! Or third. It's on the list somewhere."],
			L["Cast in record time, {name}! The record's mine. I set it just now."],
			L["Kaja'Cola gives you ideas, {name}. This does the rest. Take it!"],
			L["Here, {name}. Go make your fortune. I'll want a cut."],
			L["Zeppelin's late again, {name}, so I've time to be generous."],
			L["Here, {name}. Patent pending. Try it out and tell your rich friends."],
			L["Consider this an investment, {name}. In you. I expect heroic returns."],
			L["Take it, {name}! My last shipment sank off Kezan, so everything's clearance."],
			L["The Venture Company charges for this, {name}. I'm the competition. Here."],
			L["Every goblin has a soft spot, {name}. Mine's small and guarded. You found it."],
			L["Take this, {name}. It's the only thing I own with no lien on it."],
			L["You'll be rich someday, {name}. I can tell. Remember who gave you this."],
		},
		kin = {
			L["Anything for a fellow entrepreneur, {name}!"],
			L["Kezan's finest, together again, {name}. Here, free. Keep a hand on your purse."],
			L["Fellow goblin, {name}? Then you know this is a very, very rare discount."],
			L["Goblins look after goblins, {name}. It's cheaper than hiring guards."],
			L["Kezan's gone, {name}, but the greed made it out. Not today, though. Here."],
			L["Between goblins, {name}, this never happened. I have a reputation."],
			L["Bilgewater or Steamwheedle, {name}, we float to the top. This helps."],
			L["Remember the volcano, {name}? We sold tickets. This one's free. Proud times."],
		},
		group = {
			L["Group rate, {name}! Everybody here gets it half off. Of free."],
			L["Nobody dies on my contract, {name}. Here's insurance. The paperwork's awful."],
			L["We split the take even, {name}. This is your share. I did the maths. Trust me."],
			L["There, {name}. Everyone's stronger, and everyone owes me. Invoices later."],
			L["Stick together, {name}. Mercenaries cost gold; friends only cost this."],
			L["Everybody's covered, {name}. Not insured, mind. Covered. Different price."],
			L["The risk report on this outing says 'no', {name}. This lowers the risk."],
			L["Take this, {name}. Nobody touches the big red lever. There's always one."],
			L["Here, {name}. If this goes south, I've got a rocket. Seats one. Working on it."],
			L["We're a company now, {name}. I'm treasurer. Here's your benefits package."],
			L["Stay alive, {name}. Nobody sells resurrections yet, so take this. Free."],
			L["Take this, {name}, and stay close. I've already sold the story of this trip."],
		},
		morning = {
			L["Early bird gets the gold, {name}! Here's a freebie. Don't tell the other birds."],
			L["Morning, {name}! Markets open in an hour. Until then, I'm feeling generous."],
			L["Up early, {name}? Smart. Time is money, and this is cheapest in the morning."],
			L["Dawn, {name}. Rich goblins sleep in. I'm not rich yet, so I'm handing out this."],
			L["Fresh day, fresh ledger, {name}. You're the first entry. The good column."],
		},
		pet = {
			L["You're worth more than a bank vault, {name}. And you don't charge interest."],
			L["Best investment I ever made, {name}. Zero upkeep. Mostly."],
			L["Stick with me, {name}. Partners split everything fifty-fifty."],
		},
		petpraise = {
			L["Ka-ching! Nice work, {name}! That's a bonus for you."],
			L["Now that's what I call a return on investment, {name}!"],
			L["Boom! Great job, {name}. I'll get you a raise."],
		},
		petcomfort = {
			L["Whoa, easy, {name}. You're too valuable to lose."],
			L["Hold together, {name}. I'm not filing an insurance claim on you."],
			L["Rest up, {name}. Take all the time you need. On the house."],
		},
	},
	vulpera = {
		thanks = {
			Back(L["Thank you, {name}! The caravan always repays a kindness. Usually in string."]),
			L["How kind, {name}! You're on the caravan's good list now."],
			Back(L["Oh, I'll keep this, {name}! I keep everything. Here's one for you."]),
			Back(L["Thanks, {name}! Here's yours back. Well, a new one. Hardly used."]),
			L["My ears just went straight up, {name}. That means I'm very pleased."],
			L["By tonight's campfire, {name}, this story will have a sandworm in it. Thanks!"],
			Back(L["I'd gift-wrap yours, {name}, but all my wrapping is somebody's old map."]),
			L["The alpacas saw that, {name}. They'll tell everyone how nice you are. Thanks!"],
			Back(L["Thank you, {name}! I'd give you my best button, but this is better. Slightly."]),
			Back(L["Ooh, a present, {name}! I'll trade you one of mine."]),
			L["Thanks, {name}! That goes in the good pouch. Not the rock pouch. The good one."],
			L["In Vol'dun that would've cost a whole waterskin, {name}. Thank you!"],
			L["Thanks, {name}! Your name goes on the wagon. Between the alpaca and the dent."],
			L["Kindness is the one thing the desert never buried, {name}. Thank you."],
			Back(L["Kiro says repay quick, {name}, before you forget which pocket it's in. Here!"]),
			L["Nobody's given me anything I didn't dig up first, {name}. Thank you!"],
		},
		asked = {
			L["Of course, {name}! Shake the sand out and hold still."],
			L["Coming right up, {name}! Caravan service, no waiting."],
			L["Sure, {name}! Let me dig it out... rope, rocks, a nice rock... here it is!"],
			L["Hold on, {name}! Tail's in the way, one moment... there!"],
			L["One {buff}, {name}! Only slightly sandy."],
			L["Ask a vulpera and you'll get something, {name}. Usually odd. Not today!"],
			L["Yours, {name}! Vulpera love giving things. Almost as much as finding them."],
			L["Here, {name}! Patched it up myself. Holds better than it looks."],
			L["Sure, {name}! Stand upwind. Sandstorm last week; I'm still shedding it."],
			L["YES! Sorry, {name}, too loud? The desert's very big. You have to shout in it."],
			L["Of course, {name}. Caravan rule: nobody asks twice for water or for help."],
			L["On it, {name}! Small spell, big fox, bigger ears. Wait. Other way round."],
			L["For you, {name}? Easy! Caravan folk never say no to a neighbour."],
		},
		offer = {
			L["Every traveller needs something for the road, {name}. I checked: not a rock."],
			L["Keep this, {name}. The desert is long and the water is short."],
			L["Found this lying around, {name}. Kidding! It's fresh. Take it!"],
			L["Here, {name}. Best thing in my pack, and I've got a lot of pack."],
			L["In the dunes you share your shade and your spells, {name}. Here."],
			L["Some {buff} for you, {name}. I'd haggle, but you look busy."],
			L["A gift from the whole caravan, {name}! They'll never know."],
			L["For the road, {name}. Roads are the best part. Roads, and snacks."],
			L["Here, {name}! I swapped a hat for a thing, and the thing for this. Good trade!"],
			L["Nobody walks past anybody in the dunes, {name}. Bad luck, and rude. Here."],
			L["My nose says trouble's ahead of you, {name}. Take this. My nose is never wrong."],
			L["Too many spells in my pack, {name}. They jingle. Take one, please."],
			L["If you find anything shiny later, {name}, you know where my ears are. Here!"],
			L["Wait, {name}! You nearly left without this. Deserts eat people who do that."],
			L["Stew's not ready yet, {name}, so this is the starter."],
		},
		kin = {
			L["A fellow wanderer! The caravan is never far, {name}, nor its gifts."],
			L["Ears up, {name}! Always nice to share a spell with a fellow fox."],
			L["Vulpera to vulpera, {name}: here's this. I've three spare spoons too."],
			L["Vol'dun raised us both, {name}. Sand in the fur, luck in the pack. Have some."],
			L["Ears to ears, {name}: I heard you needed this."],
			L["Remember the caravan fires, {name}? Everybody sang badly and shared. Here."],
			L["Vol'dun's far behind us, {name}, half of it in our fur. This I brought for you."],
		},
		group = {
			L["Caravan rules, {name}: stick together, share water and this. Never the alpaca."],
			L["Anything shiny in there, {name}, I saw it first. This shiny bit is yours."],
			L["One for the party, {name}! A caravan's only as fast as its slowest alpaca."],
			L["Here, {name}. Keep your pack shut. I don't mean to take things. I give, too."],
			L["Lost in a city, never in a cave, {name}. Caves are houses with no rent. Here."],
			L["Take this, {name}. I'm small, so I'll check the tiny tunnels. You take the big."],
			L["Shout if you need more, {name}. I've probably got it. It's probably dented."],
			L["There, {name}. I'll take the back. Nobody gets left behind in a caravan."],
			L["A caravan with no wagon, {name}! Fast, light, nowhere to nap. Here's a boost."],
			L["Scouted ahead by nose, {name}: danger and old cheese. Take this first."],
			L["Everybody fed? Everybody watered? Good. Now this, {name}. Caravan order."],
		},
		night = {
			L["We vulpera travel by night, {name}. Cool sand, sleepy scorpids, and this."],
			L["Desert nights get cold, {name}. Here, something warm-ish."],
			L["Stars out, {name}. All signposts, and I can't read them. I can give you this."],
			L["Good hour for foxes, {name}. The ears work best when it's quiet. So does this."],
			L["Past dark and I'm just waking up, {name}. First thing: this, for you."],
			L["I'll curl up in my tail later, {name}. Best blanket I own. First, this."],
		},
		pet = {
			L["Every caravan needs a friend like you, {name}."],
			L["The desert's kinder with you beside me, {name}."],
			L["You and me against the sands, {name}. Always."],
		},
		petpraise = {
			L["Ha! Clever and quick, {name}! A true caravan guardian."],
			L["Well done, {name}! The whole caravan will hear about this."],
			L["Sharp work, {name}! Nobody messes with our camp."],
		},
		petcomfort = {
			L["Easy, {name}. Curl up and rest. I'll keep watch."],
			L["There now, {name}. Every caravan stops to tend its own."],
			L["Breathe, {name}. The sand can wait. You come first."],
		},
	},
	pandaren = {
		thanks = {
			Back(L["A kindness returned is a kindness doubled, {name}."]),
			L["Thank you, {name}. You have restored my balance."],
			L["Somewhere, a Sha just went hungry. Thank you, {name}."],
			L["Thank you, {name}. Aysa would bow, Ji would cheer. I will do both, badly."],
			L["Thank you, {name}. I will think of you at my next meal, and the one after."],
			L["Chen always said: never refuse a gift. Or a drink. Thank you, {name}."],
			L["I was about to nap, {name}, but this is better. Slightly. Thank you."],
			L["A hozen would have thrown something, {name}. I was raised better. Thank you."],
			L["That was very pandaren of you, {name}. All that's missing is a dumpling."],
			L["At Halfhill that earns a prize turnip, {name}. I left mine at home. Thank you."],
			Back(L["Grandmother kept a jar of kindnesses, {name}. Yours goes in; this comes out."]),
			L["Thank you, {name}. In the Jade Forest my door is open, and my pantry more so."],
			L["You move like the Shado-Pan, {name}. I never saw that coming. Thank you."],
			L["Like rain on a rice paddy, {name}. The paddy never says thank you. I do."],
			L["Thank you, {name}. Li Li would put this in her travel journal. With drawings."],
			L["Thank you, {name}. The August Celestials are busy, so I thank you for all four."],
			L["Stormstout ale knocks a pandaren flat, {name}. So did that. Thank you."],
			Back(L["Now we are even, {name}. A pandaren never lets a kindness go cold."]),
		},
		asked = {
			L["Of course, {name}. Patience, and it is done. Patience is the slow part."],
			L["With pleasure, {name}. A kind deed is never wasted."],
			L["At once, {name}. Quick for a pandaren, which is not saying much."],
			L["Master Shang Xi said: help whoever asks, {name}. I listened."],
			L["A Tushui master would make you meditate first, {name}. I will skip that part."],
			L["Anything for you, {name}. Except the last dumpling. Let us not be silly."],
			L["One {buff}, {name}, brewed strong. The recipe stays a secret."],
			L["Stand like a crane, {name}: one leg, calm face. Two legs is also fine."],
			L["We never refuse a request, {name}. Or a second helping."],
			L["The last to ask me for help, {name}, was an island-sized turtle. You're easier."],
			L["Pandaren help like we cook, {name}: slowly, generously, and far too much of it."],
			L["Certainly, {name}. Let me put down my bowl. ...There. That was the hard part."],
			L["Yes, {name}. Grandfather said never make guests ask twice. He said it twice."],
			L["Hold still, {name}. I am calm, you are calm, the spell is calm. Nobody panic."],
		},
		offer = {
			L["Take this, {name}. And perhaps a cup of tea afterward?"],
			L["Balance in all things, {name}. Take this, and go with a light heart."],
			L["Take this, {name}. A grummle would sell it to you for a luckydo."],
			L["The jinyu say the waters foretold this, {name}. They say that a lot."],
			L["The Huojin say act first. The Tushui say think first. I say: here, {name}."],
			L["A pandaren stood up to give you this, {name}. Treasure it."],
			L["Fight like a monk, {name}: calm, quick, and done in time for lunch. Here."],
			L["Go gently with this, {name}. The turtle got where it was going, unhurried."],
			L["A hug would be forward, {name}. This is next best, and less furry."],
			L["Take this, {name}. If a fight finds you, roll away. Rolling is very underrated."],
			L["For you, {name}. It is warm, round and full of good intentions. Like me."],
			L["Take this, {name}. My kite is stuck in a tree, so I have time for good deeds."],
			L["I carried this from Pandaria, {name}. Also a keg. The keg is mine."],
			L["The virmen stole my carrots, {name}, but this they will never get. Here."],
			L["On the Wandering Isle, {name}, strangers get soup. This travels better."],
			L["Pandaren look soft, {name}. So does this, until it saves you."],
			L["Chi-Ji says there is always hope, {name}. I say there is always a spare. Here."],
		},
		kin = {
			L["We must share a brew when the road allows, {name}! For now, share this."],
			L["Shen-zin Su would be proud of us, {name}, and of this. Or asleep. Hard to tell."],
			L["Two pandaren, {name}. An innkeeper just felt a chill. Here, it warms."],
			L["Liu Lang would approve, {name}: two of us far from home, sharing. Here."],
			L["Tushui or Huojin, {name}, we both left the turtle. Here's a taste of home."],
			L["Pandaren to pandaren, {name}: the brews out here are thin. This is not."],
			L["We both smell of rice wine and road dust, {name}. This smells of neither. Here."],
			L["Pandaren look after pandaren, {name}. Mostly by feeding them. This comes first."],
		},
		group = {
			L["A gift, a fight, then a meal, {name}. That is the correct order."],
			L["Stay together, {name}, like dumplings in a steamer. Warm now, and ready."],
			L["We move as one, {name}, and now blessed as one. Slowly, perhaps."],
			L["Balance, {name}: one fights, one heals, one carries snacks. And one gives this."],
			L["Take this, {name}. If we fall, we fall together, and then nap. Let us not."],
			L["Here, {name}. Stay behind me. I am soft, but I am very wide."],
			L["Take this, {name}. If we win, I will cook. If we lose, I will cook, but sadly."],
			L["Breathe, {name}. In, and out. Feel that? Now hit things, calmly."],
			L["Quickly, {name}, take this. I am in a hurry. It happens about once a decade."],
			L["A party is like a brew, {name}: odd ingredients. I've just added one more."],
			L["Here, {name}. If I fall, roll me somewhere safe. Carrying me is not an option."],
			L["Pandaren fight like water, {name}. Here, before we make a splash."],
		},
		morning = {
			L["Up before the tea, {name}? Brave. Here, instead of the tea."],
			L["Morning, {name}. First this, then breakfast, then more breakfast."],
			L["A new day, {name}, and nobody has spilled anything. Let us begin with this."],
			L["Halfhill's farmers have been up for hours, {name}. I just rose, but with this."],
			L["Morning mist, {name}. Just like home, until a kobold walked by. Have this."],
			L["Good morning, {name}. My stomach woke first and ordered me to give you this."],
		},
		night = {
			L["Past my first nap, {name}, before my second. Take this while I'm awake."],
			L["Late, {name}. The brewmasters sleep. The brews don't, and nor does this."],
			L["Midnight snack time, {name}. This is the appetiser."],
			L["Dark already, {name}? Grandfather's stories would start now. Take this first."],
			L["The moon is round and full tonight, {name}, as I am. Here, from both of us."],
		},
		pet = {
			L["Patience and friendship, {name}. You have both."],
			L["Sit with me a moment, {name}. The road will wait."],
			L["Life is better with good company, {name}. And good tea."],
		},
		petpraise = {
			L["Well done, {name}! Balance and strength, together."],
			L["Wonderful, {name}! That deserves a feast. Maybe two."],
			L["Ha! Swift as a monk's fist, {name}."],
		},
		petcomfort = {
			L["Rest, {name}. Breathe deep. Find your balance again."],
			L["Easy, {name}. The wounds will heal; the spirit endures."],
			L["Quiet now, {name}. Let the pain drift away like mist."],
		},
	},
	dracthyr = {
		thanks = {
			L["Your kindness is noted, {name}. Dragons do not forget."],
			Back(L["Thank you, {name}. Returned on swift wings."]),
			L["Wings, fire and scales, {name}, and still you thought I needed help. Touching."],
			L["I would bow, {name}, but last time my wings cleared a table. Thank you."],
			L["That goes straight into my hoard, {name}. Kind deeds are the only gold I keep."],
			L["I was made to be a weapon, {name}. I much prefer this part. Thank you."],
			L["Thank you, {name}. Wrathion would have made a speech of it. I will not."],
			Back(L["Returned with a little fire in it, {name}. Only a little. I am practising."]),
			L["A mortal gift, {name}: small, brief and kind. I am learning to like all three."],
			Back(L["Thank you, {name}. Mortal customs are new to me. Do I pay you? No? Then this."]),
			L["Thank you, {name}. I have scales where most have feelings. That got through."],
			L["You're on my list of favourite mortals, {name}. It was empty until today."],
			L["The red in me is grateful, {name}. The black in me is suspicious. The red wins."],
			L["Thank you, {name}. Dragons are not used to receiving. I find I like it."],
			L["A dragon's thanks comes with a roar, {name}. I will spare the neighbours."],
		},
		asked = {
			L["Very well, {name}. Stand still, I would hate to singe you."],
			L["Granted, {name}. A dragon keeps its word."],
			L["Certainly, {name}. Stand clear of the tail."],
			L["Of course, {name}. Is this still how it is done? I was asleep for a while."],
			L["Gladly, {name}. All five dragonflights are in me, and all five say yes."],
			L["Right away, {name}. Dragon-sized help, in a conveniently smaller form."],
			L["Of course, {name}. Neltharion only gave orders. A request is much nicer."],
			L["Right away, {name}. Stand back a little; I am still learning how big I am."],
			L["Certainly, {name}. Claws are not ideal for spellwork, but I manage."],
			L["Of course, {name}. Dragons usually demand tribute. I'm waiving it, this once."],
			L["Of course, {name}. Please don't scream. Mortals often do. It's the horns."],
			L["My breath is fire, {name}, so we will do this the other way."],
			L["Gladly, {name}. Mortals so rarely ask a dragon for anything but mercy."],
			L["A small magic, {name}, but I cast it with enormous dignity."],
		},
		offer = {
			L["Take this, {name}. Even a dragon needs allies. Especially one this size."],
			L["A gift from the Dragon Isles, {name}. Fly well."],
			L["Alexstrasza says every life is precious, {name}. I am starting with yours."],
			L["I slept through ten thousand years of good deeds, {name}. Catching up now."],
			L["Tell them a dragon did this, {name}. It sounds far grander than it was."],
			L["Scalecommander's orders, {name}: take this. I'm no Scalecommander, but still."],
			L["Take this, {name}. Ancient dragon magic, only slightly out of date."],
			L["A dragon giving, {name}, not taking. I am trying something new."],
			L["In visage form I look harmless, {name}. So did Lady Prestor. I give, not take."],
			L["A gift from above, {name}. I landed specially. It took two tries."],
			L["Here, {name}. Every dragon should guard something. I have chosen you, for now."],
			L["Take this, {name}. It's from five dragonflights, so it clashes with everything."],
			L["I'd fly you there myself, {name}, but dracthyr carry no riders. Take this."],
			L["The titans gave the Aspects their gifts, {name}. Mine is smaller, and later."],
			L["A little essence for you, {name}. It is what I'm made of, so handle it gently."],
			L["Take this, {name}. It will feel warm. Most things do, after I touch them."],
		},
		kin = {
			L["The Forbidden Reach is far behind us, {name}. What we learned there, I share."],
			L["Two dracthyr, {name}. Mind the wings; no room for four. Take this."],
			L["Remember when the world was new to us, {name}? This still feels new."],
			L["In visage form nobody can tell, {name}. Between us: this suits scales best."],
			L["Made for war, {name}, and look at us: sharing. Somebody's plans went wrong."],
			L["Visage or scales, {name}, I'd know one of us anywhere. So here is yours."],
			L["Mortals always ask if we'll fly them, {name}. Still no. But this, yes."],
			L["Between dracthyr, {name}: the horns never get easier with hats. This helps."],
		},
		group = {
			L["Take this, {name}. Then tell me when to breathe fire. And when not to."],
			L["I woke in a cave of strangers, {name}. Now I give gifts to company. Better."],
			L["Neltharion made us to fight alone, {name}. We improved on him. Here."],
			L["Here, {name}. Stay clear of my tail. It hasn't learned whose side it's on."],
			L["A flight of our own, {name}, sharing its gifts. So this is what dragons meant."],
			L["Take this, {name}. If I say 'take cover', I mean behind my wings."],
			L["That's for you, {name}. Stand beside me, never in front. I can't aim my breath."],
			L["Take this, {name}; leave the big ones to me. Well, the ones smaller than me."],
			L["Stay close, {name}, and take this. I can glide us all down. Up is your problem."],
			L["Keep moving, {name}. A dragon in a hurry gives gifts. One waiting is just big."],
			L["Here, {name}. Now tell me the plan slowly. I was made for battles, not plans."],
			L["Mortals live so briefly, {name}. This should make today a little longer."],
		},
		pet = {
			L["You're a good companion, {name}. Better than most dragons."],
			L["Stay near, {name}. I'll keep you warm when the wind turns."],
			L["I slept for ten thousand years, {name}, and woke to find you."],
		},
		petpraise = {
			L["Excellent, {name}. You fight like a whole dragonflight."],
			L["Impressive, {name}. Not even a black dragon could do better."],
			L["Well done, {name}! The Dragon Isles have a new champion."],
		},
		petcomfort = {
			L["Easy, {name}. I've weathered storms; we'll weather this."],
			L["Rest, {name}. I'll shield you with my wings."],
			L["Stay calm, {name}. The flames are mine to bear, not yours."],
		},
	},
	haranir = {
		thanks = {
			L["Thank you, {name}. Where I come from, a kindness is tended like a root."],
			L["Thank you, {name}. Hagar sent me to see the goddess's work. You're her best."],
			Back(L["Kindness echoes, {name}, and I grew up in a cavern. Here it comes back to you."]),
			L["My Legacy Stone showed who I'd stand beside, {name}. It forgot you. Thank you."],
			L["We read lives in a root's rings, {name}. Yours just grew a kind one."],
			Back(L["The Shul'ka gave up everything to guard us, {name}. I can give this much."]),
			L["The world is more than Harandar, the Song said, {name}. Thanks for proving it."],
			L["Thank you, {name}. Orweyna said outsiders had much to teach us. I'm learning."],
			L["Our oaths forbid speaking to outsiders, {name}. I'll risk a thank you."],
			L["My people lived up here once, {name}. Thanks to you, I can see why."],
			L["We're raised on dedication and humility, {name}, so I'll just say thank you."],
			L["Back home I'd dance for that, {name}. Up here people stare, so: thank you."],
			L["Thank you, {name}. You've left me glowing like a moth back in Harandar."],
			Back(L["Har'mara is the Village of Balance, {name}. I'd hate to go home lopsided."]),
			L["If Aln'hara can hear anything where she is, {name}, I hope she heard that."],
		},
		asked = {
			L["Of course, {name}. Protect, tend and serve, my people say. This is the serving."],
			L["Of course, {name}. I answered the goddess's call. Yours is far easier to hear."],
			L["Of course, {name}. Dalnir would call this a distraction. Dalnir isn't here."],
			L["Of course, {name}. The roots never ask for anything. It's nice to be asked."],
			L["Gladly, {name}. Back home I'd have had to pretend I never saw you."],
			L["Of course, {name}. Mind the quills; they're friendlier than they look."],
			L["Gladly, {name}. Don't stand still too long; in Harandar you'd sprout mushrooms."],
			L["Of course, {name}. I was raised to do exactly as I was told. For once, I will."],
			L["No alndust in this one, {name}. Nothing will come to life and bite you."],
			L["Of course, {name}. Half the names up here are new to me. Yours I'll keep."],
			L["{buff}, {name}, grown under the World Trees and picked fresh."],
			L["Of course, {name}. Hagar is handling things at home; I'll handle them up here."],
			L["At my initiation I was asked who I really am, {name}. Someone who says yes."],
		},
		offer = {
			L["Take this, {name}, from a long way below. The roots send their regards."],
			L["Take this, {name}, and may Aln'hara be with you."],
			L["The sky has no ceiling, {name}. Anything could fall on you. Take this."],
			L["Follow the visions, Hagar said, {name}. Today they pointed at you. Take this."],
			L["My people would have watched you from the brush, {name}. I'd rather do this."],
			L["Harandar stayed out of the world's wars, {name}. You weren't so lucky. Here."],
			L["The Zur'ashar paint every tale worth telling, {name}. Here; make yours long."],
			L["Take this, {name}. The goddess's world is a garden, and gardens have thorns."],
			L["We tend roots in Harandar, {name}. You look as if you could use some tending."],
			L["My ancestors grew restless and sought a purpose, {name}. I've found mine. Here."],
			L["Har'mara lives at peace with its neighbours, {name}. This is how it begins."],
			L["The first outsiders I met were fighting off a saptor, {name}. Best take this."],
			L["My people have kept hope alive for ages on very little, {name}. Have some."],
			L["I'm still learning what to say to strangers, {name}. This seemed safest."],
			L["My people live beside a wound that never heals, {name}. Here; come back whole."],
		},
		kin = {
			L["Two haranir out in the world, {name}. The elders would fret. I'll help instead."],
			L["Did the Song call you up as well, {name}? It called me to give you this."],
			L["Keep to the brush, they told us, {name}. We're both bad at it. Take this."],
			L["Harandar's roots run under all this, {name}. Some of their strength, for you."],
			L["Looking for the goddess too, {name}? Two pairs of eyes, then, and this."],
			L["Told to give up childish adventures, {name}? Me too. Here, for the next one."],
			L["Nobody up here speaks Hara'ni, {name}. So I'll just say it with this."],
			L["Outsiders ask where we're from, {name}. I point down. Here's a bit of down."],
		},
		group = {
			L["Stay close, {name}. A haranir needs something to guard, and today it's you."],
			L["We once mastered every beast on our mountain, {name}. With this, these won't."],
			L["Word from Harandar, {name}: the haranir join the fight. This is my part."],
			L["My people's oldest shame is fighting each other, {name}. Here; together, then."],
			L["Here, {name}. Mind your step; where I'm from, the floor is mostly roots."],
			L["Take this, {name}. If anything crawls up from below, leave it to me."],
			L["Dangerous, {name}? My ancestors went into the deep with less than this."],
			L["Do not fear the dark, {name}. Orweyna's words, and my gift, go with you."],
			L["Take this, {name}. I'll take the ledges. Clawed feet were made for them."],
			L["The goddess's world is worth fighting for, {name}. This bit too. Here."],
			L["I've cleared weeds, mud skippers and fungi, {name}. You I'll just bless."],
			L["The Zur'ashar won't paint this fight, {name}. Take this; let's win it anyway."],
		},
		pet = {
			L["Easy, {name}. Back in Harandar we tend friends like roots: gently."],
			L["You're the best thing the surface has given me, {name}."],
			L["Stay close, {name}. Up here the sky goes on forever."],
		},
		petpraise = {
			L["Well done, {name}! Aln'hara would have smiled at that."],
			L["Protect, tend and serve, {name}. You did all three just now."],
			L["Fierce as the Shul'ka, {name}. I'm proud of you."],
		},
		petcomfort = {
			L["Rest, {name}. Let the roots hold you while you heal."],
			L["Easy, {name}. You glow a little dimmer, but you're still here."],
			L["Breathe, {name}. Every root grows back stronger."],
		},
	},
}

-- For kin of a people with no kin lines of their own (a race the addon does
-- not know).
RP.KIN = {
	L["It is good to see one of our own, {name}. This is how we greet them."],
	L["Our people are few, {name}. That makes each of us worth this."],
	L["Our people look after each other, {name}. Always have."],
	L["Same blood, same road, {name}. Here's my share of it."],
	L["I'd know our people anywhere, {name}. This is for you."],
	L["Family's family, {name}, however far from home."],
}

-- Faction pride without a word about the other side. "Neutral" is a pandaren
-- on the Wandering Isle or a dracthyr before choosing, and anybody whose
-- faction the client would not say. A group member hears a side's group
-- lines, and its offers (said to a stranger on a road) only while it has
-- none.
RP.FACTION = {
	Alliance = {
		thanks = {
			L["Thank you, {name}. The Alliance looks after its own, and today that's me."],
			Back(L["Kindness answered, {name}. For the Alliance!"]),
			L["Thank you, {name}. Stormwind has a statue for every hero. I'll put in a word."],
			Back(L["The Alliance way, {name}: you help me, I help you, a dwarf buys the drinks."]),
			Back(L["Bolvar would bow, Magni would hug, {name}. I'll just return it."]),
			L["If the Alliance gave medals for manners, {name}, you'd need a second tabard."],
			Back(L["Returned in full, {name}. An ally who gives first is worth a whole garrison."]),
			L["Thank you, {name}. I'll mention you in my letter home. Mother reads them aloud."],
			L["Thank you, {name}. Even the Stormwind guards would smile at that."],
			L["The Alliance at its finest, {name}: nobody asked, somebody helped. Thanks."],
			L["I'll tell everyone on the Deeprun Tram, {name}. It's a long tram. Thank you."],
			L["Most gallant, {name}. If I had a lion on my tabard, it would be purring."],
			L["Our kings bicker, {name}, but their people get on splendidly. Thank you."],
			Back(L["The Alliance was forged by folk keeping their word, {name}. Here's mine."]),
		},
		asked = {
			L["Of course, {name}. Allies help each other. It's practically in the name."],
			L["At once, {name}. The Alliance does not leave a friend wanting."],
			L["Of course, {name}. It's in the Alliance charter. Somewhere near the back."],
			L["By order of the Alliance, {name}: one {buff}, effective at once."],
			L["Anything for an ally, {name}. Within reason. This is well within reason."],
			L["Right away, {name}. SI:7 knew you would ask. I only just found out."],
			L["Straight away, {name}. The Alliance marches on requests like yours. And bread."],
			L["Yes, {name}. From Stormwind to Ironforge, 'please' opens every gate."],
			L["Right away, {name}. I've worn the blue all day hoping somebody would ask."],
			L["Hold still, {name}. I learned this faster than the Alliance anthem."],
			L["Of course, {name}. Armies win wars; small favours win allies. Here's one."],
		},
		offer = {
			L["For the Alliance, {name}! Stay strong out there. Stronger, now."],
			L["Onward, {name}, and take this. The Alliance is with you."],
			L["Take this, {name}. Had a gnome made it, it would come with twelve levers."],
			L["Compliments of the Alliance, {name}. We've done these since the Second War."],
			L["Chin up, {name}; take this. Somewhere in Stormwind, a bard writes about you."],
			L["Every ally counts, {name}. Today, you count double."],
			L["Anduin would want me to share, {name}, and I'd hate to disappoint him."],
			L["Take this, {name}. Stormwind's walls can't follow you, so this will have to."],
			L["Here, {name}. The gryphons get you there; this gets you back."],
			L["Alliance rule, {name}: keep your word, your walls, your friends. Here, friend."],
			L["Every ally deserves a lion at their back, {name}. I'm the nearest lion."],
			L["A gift from the Alliance, {name}. Signed, sealed and hand-delivered."],
			L["The Alliance never forgets the brave, {name}. Here; give it something to keep."],
		},
		group = {
			L["Together we stand, {name}, and share. For the Alliance!"],
			L["Right, {name}: take this, shields up, and nobody charges before the plan does."],
			L["The finest company the Alliance ever fielded, {name}. Best equipped, too, now."],
			L["Together, {name}, we're practically a regiment. A small, well-blessed regiment."],
			L["That's me watching your back, {name}. The Alliance was built by people who did."],
			L["Shields together, {name}, and take this. The Alliance never won in single file."],
			L["If this goes in the history books, {name}, let it say I blessed you first."],
			L["Take this, {name}. Whoever carries the banner gets painted looking noble."],
			L["Dwarven nerve, elven patience, human stubbornness, {name}. And this. All set."],
			L["Keep the lion roaring, {name}, with this in you. Softly, mind. We're sneaking."],
		},
	},
	Horde = {
		thanks = {
			Back(L["Strength and honour, {name}. And kindness, it turns out. Repaid in full."]),
			L["The Horde takes care of its own, {name}."],
			Back(L["Strength given, strength returned, {name}. That's all of Horde diplomacy."]),
			L["I'd carve your name on Orgrimmar's gates, {name}, but they're full. Thanks."],
			Back(L["Some would send you an invoice, {name}. The Horde sends you this instead."]),
			L["You did not have to do that, {name}. That is why the Horde remembers it."],
			L["In the Horde we do not say thank you twice, {name}. So: once, and meant."],
			Back(L["In the Horde a debt is carried like an axe, {name}: openly, and not for long."]),
			L["Thanks, {name}. The gate grunts will hear of it. They'll grunt. Means respect."],
			L["The Horde keeps two lists, {name}: grudges and favours. Yours is the short one."],
			Back(L["Honour says repay you, {name}. Manners say smile. I'm working on the smile."]),
			L["That landed softer than any zeppelin I've ridden, {name}. Thank you."],
			L["Thanks, {name}, in Orcish, Taur-ahe, Zandali and Gutterspeak. Pick one."],
			L["Thrall taught the Horde honour, {name}. Nobody had to teach you. Thank you."],
			Back(L["You gave first, {name}. In the Horde that earns first cut of the roast. Here."]),
			L["The Warchief can't thank everyone himself, {name}. He's delegated it to me."],
		},
		asked = {
			L["Consider it done, {name}. For the Horde, and for anyone who asks nicely."],
			L["You only had to ask, {name}. The Horde answers."],
			L["The Horde usually helps with axes, {name}. Today, {buff}."],
			L["Done, {name}. No speeches. The Horde has plenty of those already."],
			L["You asked, {name}. In Orgrimmar, that counts as a formal treaty."],
			L["Asking is no weakness, {name}. Refusing an ally would be."],
			L["No need to bang a war drum, {name}. You asked; it's done."],
			L["Of course, {name}. In the Horde, 'please' outranks everyone but the Warchief."],
			L["In Orgrimmar we'd have argued about it first, {name}. Tradition. Here."],
			L["Consider it requisitioned, {name}. The quartermaster needn't hear about it."],
			L["Done, {name}. If anyone asks, I scowled the whole time. I've a reputation."],
			L["Of course, {name}. Horde hospitality: rough edges, full helpings."],
			L["The Horde came together because somebody always said yes, {name}. Yes."],
		},
		offer = {
			L["For the Horde, {name}! Go with strength. I've just handed you some."],
			L["Go with honour, {name}, and with this. Victory awaits."],
			L["Take this, {name}; do something worth a song. Loud songs. The Horde likes loud."],
			L["Walk tall, {name}. The Horde made room for those the world turned away. Here."],
			L["Take this, {name}, and a word of Horde wisdom: hit first, apologise never."],
			L["Victory or death, {name}. I'd prefer victory, so take this."],
			L["Blood and thunder, {name}! Here's your thunder. Go and be it."],
			L["For the Horde, {name}, and for you. The Horde's big; you're closer."],
			L["Here, {name}. Stronger together, they say, and I've just done my half."],
			L["Carry this, {name}. It weighs less than a Horde banner and flies just as proud."],
			L["Here, {name}. The Horde feeds its own, arms its own, and now enchants them."],
			L["Take this, {name}. Whatever's out there is about to meet the Horde."],
			L["Here, {name}. Wherever you're headed, arrive looking like the Horde sent you."],
			L["The Crossroads never turned a traveller away, {name}. Nor do I. This is free."],
			L["The Horde raises you tough, {name}. This is for the days tough isn't enough."],
			L["Take this, {name}. A Horde gift: no ribbon, no speech, no refunds."],
			L["Stand tall, {name}. Taller than that. There. Now you look like the Horde."],
		},
		group = {
			L["Our strength is each other, {name}. Here's some of mine. For the Horde!"],
			L["Forward, {name}, and take this. The Horde advances together. Retreats... never."],
			L["Together we're a war band, {name}. Apart, we're just loud. Take this."],
			L["Shoulder to shoulder, {name}. Here. Whoever charges first buys the grog."],
			L["Nobody gets left behind, {name}, or left out. I've counted us twice. Here."],
			L["Rule of the warband, {name}: nobody eats until everybody has one of these."],
			L["Drums up, {name}, and take this. If we can't be quiet, we'll be terrifying."],
			L["The Horde never won a thing alone, {name}. Take this; let's not start now."],
			L["We fight like the Horde, {name}: all at once, nobody waits. So take this now."],
			L["Right, {name}. Spoils shared, blame shared, this shared. Glory to the loudest."],
			L["Take this and look at us, {name}. The Warchief would be proud. From a distance."],
			L["Tusks, horns, long ears, bare bone, {name}, and now this. Finest warband going."],
			L["The war stories get bigger after, {name}. With this, give them a head start."],
		},
	},
	Neutral = {
		thanks = {
			L["Thank you, {name}. Good hearts turn up on every side, and apparently here."],
			L["Thank you, {name}. No side, no title, just kindness. Legends start like this."],
			L["Thank you, {name}. Kindness has no faction, which is handy, since I have none."],
			L["Thank you, {name}. Whichever side gets you is getting a bargain."],
			L["Whoever claims me in the end, {name}, I'll remember you first. Thank you."],
			L["Strictly neutral, {name}, but gratitude doesn't count. Thank you."],
			Back(L["Thank you, {name}. I carry no banner, so both hands are free to return this."]),
			Back(L["The Steamwheedle stay neutral for gold, {name}. I return favours for free."]),
			L["Neither side has taught me their thanks yet, {name}, so here's the plain kind."],
			L["Thank you, {name}. I stand between two great banners, and still you noticed me."],
			L["Two sides at war, {name}, and us being lovely right in the middle. Thank you."],
		},
		asked = {
			L["Gladly, {name}, whatever banner you fly. I don't even own a banner."],
			L["Certainly, {name}. I help everyone. It's the one thing I've decided."],
			L["Everyone asks me which side I'm on, {name}. Much nicer to be asked for help."],
			L["Of course, {name}. No war council to ask; just me, and I say yes."],
			L["Here you are, {name}. No oath, no colours, no fee."],
			L["I can't pick a side yet, {name}, but I can pick a good cause. This is one."],
			L["At once, {name}. I have no side to be on, so for now I am entirely on yours."],
			L["Of course, {name}. Nobody pays me to take sides, so I take requests instead."],
			L["Neutral does not mean unwilling, {name}. It means I help first and argue never."],
		},
		offer = {
			L["Friends can come from any side, {name}. Or from none, like me. Here."],
			L["Soon they'll hand us tabards, {name}. Until then, we look after each other."],
			L["I haven't chosen a side yet, {name}, so I'm being kind to both. Take this."],
			L["A gift with no strings, {name}. I don't even have a faction to tie them to."],
			L["Go on, {name}, with this. Two whole factions are waiting to argue over us."],
			L["No quartermaster yet, {name}, so nobody's counting. Have plenty."],
			L["Take this, {name}. Neutral ground travels with me; you're standing on some."],
			L["The Argent Dawn helps whoever needs it, {name}. I'm learning from the best."],
			L["Booty Bay's rule: no fighting on the docks, {name}. Mine: no refusing a gift."],
			L["The one thing both factions agree on, {name}. They just don't know it yet."],
			L["This goes with any tabard, {name}. I made sure by giving it no colours at all."],
			L["For you, {name}. Neither Orgrimmar nor Stormwind sent it. It works anyway."],
			L["Here, {name}. I belong to no nation yet, so I practise belonging to everyone."],
		},
		group = {
			L["Side by side, {name}, whatever comes. Take this."],
			L["No flag over this party, {name}, just us, and this. That's plenty."],
			L["One day we'll pick sides, {name}. Today we share this and pick fights together."],
			L["Whatever side the rest of the world is on, {name}, I'm on yours. Here."],
			L["Neutral in the war, {name}, but generous to this group. Take this."],
			L["They call us a neutral party, {name}. Nobody said it couldn't give gifts."],
			L["Whatever we fight today, {name}, it's nothing personal. Take this. Be thorough."],
			L["One side in this party, {name}: ours. Smallest faction, best perks. Here."],
			L["No orders from any capital, {name}. We choose our road, and our gifts. Here."],
			L["No war to win today, {name}, just this one fight. And you've got this for it."],
		},
	},
}

-- Anybody's, in character without belonging to one people: they keep a race
-- from repeating itself, and they are all an unknown race has.
RP.GENERAL = {
	thanks = {
		Back(L["One good turn deserves another, {name}."]),
		Back(L["Have some {buff} in return, {name}."]),
		Back(L["Kindness should go both ways, {name}. Thank you."]),
		Back(L["You went first, {name}, so I'll go second and we'll call it friendship."]),
		Back(L["I'd write you a song, {name}, but {buff} is less off-key."]),
		Back(L["A gift for a gift, {name}. At this rate we'll be unstoppable by supper."]),
		Back(L["All square, {name}. Unless you'd like to make it best of three."]),
		Back(L["You started it, {name}. I'm only finishing it."]),
		Back(L["That was kind, {name}. The day just got noticeably better. Here's my half."]),
		Back(L["I was about to do that for you, {name}. Honestly. Here's proof."]),
		L["Thank you, {name}. I'll sleep better tonight, and I sleep in a ditch."],
		Back(L["Two good things today, {name}: your kindness, and the chance to return it."]),
		Back(L["You had me in your debt for all of three seconds, {name}. There."]),
		Back(L["Gratitude is best served quickly, {name}. Here it is, still warm."]),
		L["Well, {name}, now I have to be a better person all day. Thanks for that."],
		Back(L["Returned with a bow, {name}. A figurative one. My back isn't what it was."]),
		L["Thank you, {name}. Somebody had to go first, and I'm glad it was you."],
		L["Thank you, {name}. You've rescued a day I'd written off at breakfast."],
	},
	asked = {
		L["You asked, {name}, and here it is."],
		L["{buff}, coming right up, {name}."],
		L["Gladly, {name}. One moment."],
		L["Asked and answered, {name}. Next question?"],
		L["Say the word and it's yours, {name}. You said several. Here."],
		L["For you, {name}? Gladly. I was hoping someone would ask."],
		L["Of course, {name}. Easiest yes I'll say all day."],
		L["Right away, {name}. Finally, a question I know the answer to."],
		L["Of course, {name}. Nicely asked, gladly given."],
		L["Hold still, {name}. It works best on people who aren't fidgeting. So, nobody."],
		L["Here you are, {name}. I'd make you wait for effect, but that seems rude."],
		L["Yes, {name}. I'd have said it sooner if you'd asked sooner."],
		L["Say no more, {name}. Done before you finished asking."],
		L["There, {name}. Next time, don't ask; just stand near me looking hopeful."],
		L["Coming up, {name}. This is the one part of my day that goes to plan."],
		L["Asking nicely works, {name}. Tell everyone. The world could use the news."],
		L["At once, {name}. Stay put, or this lands on your shadow instead."],
	},
	offer = {
		L["Safe travels, {name}. {buff} packs lighter than a sword."],
		L["A small blessing for the road, {name}."],
		L["Go well, {name}, and take this. Come back in one piece."],
		L["No reason, {name}. It just felt like a day for {buff}."],
		L["Don't mind me, {name}. Just passing, with a spare {buff}."],
		L["Consider it a gift, {name}. I'd wrap it, but it glows through the paper."],
		L["Here, {name}. Pass it on when you meet someone who needs it."],
		L["Whatever brings you here, {name}, this should help it go better than planned."],
		L["Just being neighbourly, {name}. Very, very temporary neighbours."],
		L["You looked about to do something brave, {name}. Here, for that."],
		L["No need to stop, {name}. It works while you walk."],
		L["Nothing asked, nothing owed, {name}. Nothing to do but go and be splendid."],
		L["Call it a wager, {name}, that you'll do something worthwhile with it."],
		L["A gift from a passing stranger, {name}. The best kind, the old stories say."],
		L["It's rude to pass someone without a greeting, {name}. This is mine."],
		L["Same road as me, {name}? Then take this for the journey."],
		L["Take this, {name}. If today goes well, remember me. If badly, I was never here."],
		L["Hold still a moment, {name}. There. Best-prepared person in sight."],
	},
	group = {
		L["Everyone ready? You are now, {name}."],
		L["A little something for the party, {name}."],
		L["Stay close, {name}. We go further together, and further still with this."],
		L["House rules, {name}: nobody dies, nobody sulks, everybody gets one of these."],
		L["There, {name}. Now if this goes badly, it won't be my fault."],
		L["All set, {name}. I'd give a speech, but we'd be here all day."],
		L["Look after that, {name}. It's the only one I brought for you."],
		L["Now we look the part, {name}. Let's go and be it."],
		L["Fresh {buff} all round, {name}. The rest is luck and elbows."],
		L["Anyone have a plan, {name}? No? Mine was this. Wonderful. Onward."],
		L["One each, {name}. Don't swap; they're fitted."],
		L["Take this, {name}. Whoever starts the fight has to tell the story afterwards."],
		L["Good friends, sharp steel, {buff}. What else is there, {name}?"],
		L["For you, {name}. Stay where I can see you. I can't help what I can't find."],
		L["If this ends up a legend, {name}, I want a line in it: the one giving you this."],
		L["Hold on tight, {name}. This helps. And to each other, if it comes to that."],
		L["Chin up, {name}, and take this. Whatever's ahead has never met this lot before."],
		L["Here, {name}, to keep you in one piece. I'm only equipped for small repairs."],
		L["Well, {name}, with this on you we look ready. Let's go before we learn more."],
		L["Take this, {name}. If we get lost, we're exploring. Nobody scolds an explorer."],
	},
}

---------------------------------------------------------------------------
-- the moment
--
-- Every pool below is somewhere a line can only be said in one kind of
-- moment. Each joins the draw in RP.Pick only when that moment is known to be
-- this one, and every line in them works whichever of the four moments it is
-- (thanks, asked, offer, group) unless its pool says otherwise.
---------------------------------------------------------------------------

-- A class's line that is about one of its spells, by the line, to that
-- spell's buff key: said only while that spell is the one going out (RP.Pick).
-- The warlock's lines were written when Unending Breath was a warlock's only
-- buff, and four are about water; on Mists a warlock hands out Dark Intent
-- (Buffs.lua: Automatic never casts Unending Breath there). The shaman's storm
-- lines were written for Skyfury, which is Retail's alone: everywhere else, and
-- on a tank on Retail, a shaman hands out a shield of earth. The evoker's line
-- about time is the bronze blessing's. Marked where they stand rather than
-- moved, since a pool's first lines are the box's examples.
RP.ABOUT = {}
local function About(key, text)
	RP.ABOUT[text] = key
	return text
end

-- The speaker's class (UnitClass's second return), by moment as the peoples'
-- lines are; a group member hears the offers when there are no group lines.
-- A class with no lines of its own simply has none here.
RP.CLASS = {
	MAGE = {
		thanks = {
			L["Thank you, {name}. I'd conjure a gift in return, but it would only be water."],
			L["Much obliged, {name}. I'll write it up properly later. Several pages."],
			L["Thank you, {name}. They never taught gratitude at Dalaran. I'm self-taught."],
			L["Kind of you, {name}. Everyone assumes mages need no help. We do."],
			L["Thank you, {name}. I nearly Counterspelled that on reflex. So glad I didn't."],
			L["Even a frost mage would thaw at that, {name}. Thank you."],
			L["Thank you, {name}. Noted in my spellbook, between Frost Nova and lunch."],
			Back(L["Repaid at once, {name}, before I pass a bookshop. I've lost weeks that way."]),
			L["Twenty years in the library, {name}, and no book on saying thanks. So: thanks."],
			L["Arcane theory says nothing comes free, {name}. Theory was wrong. Thank you."],
			L["Thank you, {name}. I'll name a minor cantrip after you. A very nice one."],
			L["Most people want water from me, {name}. You gave first. Thank you."],
			Back(L["Thank you, {name}. The Kirin Tor would call this a fair exchange."]),
		},
		asked = {
			L["Of course, {name}. And yes, I suppose you'll want water as well."],
			L["As requested, {name}. I'll find my page again later."],
			L["At once, {name}. Carefully, too; I've blinked into two walls today."],
			L["Gladly, {name}. Knowledge should be shared. The Kirin Tor say so, reluctantly."],
			L["Certainly, {name}. I'll cast it slowly. The hand movements are the best part."],
			L["Of course, {name}. Think of it as homework, and I've done it for you."],
			L["Of course, {name}. An archmage taught me this. He also taught me to duck."],
			L["At once, {name}. Arcane, not fire. I did check."],
			L["Certainly, {name}. It's this or a lecture on ley lines, and you've been kind."],
			L["You asked a mage, {name}. The spell is instant; the explanation is not."],
			L["I've cast this a thousand times, {name}. Nine hundred and ninety went well."],
			L["Certainly, {name}. Stand still. Fidgeters have been known to end up woolly."],
			L["Certainly, {name}. Stand back a little. Arcane sparks get everywhere."],
			L["Of course, {name}. You asked so nicely I nearly conjured you a scone."],
			L["Gladly, {name}. A mage who hoards spells is just a sad old book."],
		},
		offer = {
			L["Here, {name}. I had a spare thought and nowhere to put it."],
			L["Take this, {name}. I'd add bread, but conjured bread tastes of nothing."],
			L["{buff} for you, {name}. No charge, unlike the portals."],
			L["Here, {name}. Most folk I point at turn into sheep. Today's your lucky day."],
			L["Nothing on fire, nothing frozen, {name}. I'm branching out."],
			L["For you, {name}. I was practising, and you happened to be the nearest head."],
			L["Here, {name}. Freshly cast, and hardly crackling at all."],
			L["Kings once hired Dalaran for this, {name}. You get it for nothing."],
			L["Take this, {name}. It wears off, unlike my last experiment."],
			L["For you, {name}: everything I learned in Dalaran, minus the essays."],
			L["Here, {name}. Arcane magic is best shared, before it gets ideas of its own."],
			L["Mana takes an age to come back, {name}, so I spend mine where it counts. Here."],
			L["Here, {name}. A mage who walks past without helping is just a very tall hat."],
			L["Here, {name}. A gift from Dalaran, which is to say, from me."],
			L["Here, {name}. Think of me as a portal to a cleverer you."],
		},
		group = {
			L["Now that you're clever, {name}, stand between me and the angry things."],
			L["Take this, {name}. For the record, I only blink away when it's tactical."],
			L["This first, {name}. Water's on me after; please don't ask for it mid-fight."],
			L["Minds sharpened, {name}. I'll handle the fire, the frost and the panicking."],
			L["Here, {name}. If I say 'Frost Nova', run. If I say 'run', also run."],
			L["Take this, {name}. Pyroblast takes a while; interrupt it and it's personal."],
			L["Yours, {name}. If I ice-block, I'm not frozen with fear. It's on purpose."],
			L["This now, {name}; portals home after. Getting there alive is on all of us."],
			L["Take this, {name}. Anything you'd rather not fight, point at. Wool by teatime."],
			L["Here, {name}. I'll drop a Blizzard on them. Watch, but from outside it."],
			L["Take this, {name}. Keep them off me, and I'll keep them on fire."],
			L["That's for you, {name}. If I go quiet, I'm saving mana, not sulking. Usually."],
			L["Take this, {name}. If it goes badly, I've a teleport home. I'd never use it."],
			L["Here, {name}. Water in the bag, portals on request, sheep on sight."],
			L["Take this, {name}. If I polymorph something, nobody hit the sheep."],
			L["Your mind's sharpened, {name}. Mine's on Fireball. Let's be quick."],
		},
	},
	PRIEST = {
		thanks = {
			Back(L["How thoughtful, {name}. The Light keeps accounts; I settle mine early."]),
			L["Thank you, {name}. I'll put in a good word with the Light. It owes me several."],
			L["Thank you, {name}. A small miracle, and I didn't even have to pray for it."],
			L["Thank you, {name}. My faith in people is restored. It was only resting."],
			L["Thank you, {name}. You're in tonight's prayers. Near the top."],
			L["Healers are rarely on this end of it, {name}. I'd forgotten how nice it is."],
			L["Thank you, {name}. You've saved me a prayer, and I'm always one short."],
			L["Thank you, {name}. I'd give a sermon on generosity, but you've just given it."],
			L["Thank you, {name}. I'll light a candle for you. Two. I'm feeling reckless."],
			L["Even my shadowy side is smiling, {name}. It has no face, so take my word."],
			L["Thank you, {name}. For once, somebody tended the shepherd."],
			L["Bless you, {name}. Properly this time, with feeling."],
		},
		asked = {
			L["Of course, {name}. The Light keeps no hours, and neither, sadly, do I."],
			L["Straight away, {name}. Most prayers take longer; you've found a shortcut."],
			L["Certainly, {name}. The Light shines on those who ask. I just aim it."],
			L["With pleasure, {name}. Faith moves mountains; I'm starting smaller."],
			L["Of course, {name}. Confessions are extra, and I'd rather not hear them."],
			L["Of course, {name}. Nobody who asks goes without. The Light's rule, and mine."],
			L["Certainly, {name}. A warm glow means the Light. A cold one, tell me at once."],
			L["Of course, {name}. I'll pray it lasts. I'm told I have an in."],
			L["Certainly, {name}. I heal, I smite, I do funerals. This is the cheerful bit."],
			L["Of course, {name}. Kneel or don't; the Light isn't fussy."],
			L["Gladly, {name}. Asking is half of faith. The rest is standing still."],
		},
		offer = {
			L["Bless you, {name}. No, you didn't sneeze; I'm simply thorough."],
			L["Here, {name}. Think of it as a prayer that arrived early."],
			L["The Light asked me to pass this along, {name}. I'm paraphrasing."],
			L["Take this, {name}. It saves us both an awkward resurrection later."],
			L["Freely given, {name}. Faith costs nothing. The robes, sadly, did."],
			L["Here, {name}. Think of me as a small, walking temple. No steps to climb."],
			L["A blessing for a stranger, {name}. The Light insists there's no such thing."],
			L["Take this, {name}. No collection plate follows. Look: empty hands."],
			L["Here, {name}. I'd preach, but you look like somebody with somewhere to be."],
			L["Small mercies are my speciality, {name}. Here's one."],
			L["Here, {name}. I'd float over properly, but levitating in public draws a crowd."],
			L["For you, {name}. I'm meant to save souls; I'll start with your knees."],
			L["Here, {name}. The Light walks with you; I'm just carrying its bags."],
			L["Here, {name}. A little Light for the dark roads. Most roads are dark."],
		},
		group = {
			L["Your turn, {name}. Now, I beg you all: make my job boring."],
			L["Everyone near me, {name}; the Light has a limited range. You're in it now."],
			L["There, {name}. If anyone falls, I'll be very disappointed, then fix it."],
			L["Done, {name}. I'll be at the back, praying loudly."],
			L["Here, {name}. If I scream, it's a spell and everything runs. Don't join in."],
			L["That's for you, {name}. If I Fade, I haven't gone. I'm just very uninteresting."],
			L["This one's on me, {name}. Shields come later, one each. Pace yourselves."],
			L["Take this, {name}. Let's all come back from this the usual way: walking."],
			L["That's me keeping you alive, {name}. You keep me from saying 'I told you so'."],
			L["I prayed over this group, {name}. The Light said 'good luck'. I'll take it."],
			L["Blessed, {name}. Stand where I can see you; I heal what I can see."],
			L["Here, {name}. I'll keep you standing. You keep things off the healer."],
			L["Take this, {name}. Pick fights with care; my mana is not a bottomless well."],
		},
	},
	DRUID = {
		thanks = {
			L["Thank you, {name}. I'd offer you berries, but I ate them all."],
			L["Thanks, {name}. Like rain in a dry season."],
			L["Much obliged, {name}. My cat form wants to bring you a rabbit. I've said no."],
			L["Thank you, {name}. I'll plant a tree in your honour. Give it a century."],
			L["Thank you, {name}. May your road stay green and your water sweet."],
			L["Kindly done, {name}. I felt that right down to my roots."],
			Back(L["Nature returns everything eventually, {name}. I'm quicker. Thank you."]),
			L["Barkskin keeps most things out, {name}. Kindness got straight through. Thanks."],
			L["Thank you, {name}. As a bear this would be a hug. Be glad I'm in this shape."],
			L["Thank you, {name}. Even the moss on my shoulders looks pleased."],
			L["Thank you, {name}. Like spring after a long Winterspring winter."],
		},
		asked = {
			L["Certainly, {name}. Give me a moment to remember which shape has hands."],
			L["Of course, {name}. Hold still, like an oak. Oaks are wonderful at it."],
			L["Gladly, {name}. The wild shares everything. Well, not the bears."],
			L["Right away, {name}. The wild's had a good season; it can spare this."],
			L["Of course, {name}. Nature doesn't take requests, but I do."],
			L["Gladly, {name}. Ask a tree and you'll wait a year. Ask a druid and it's now."],
			L["Of course, {name}. The balance tips a little your way. Don't tell the balance."],
			L["I'd have run over, {name}, but as a cheetah, and you'd have screamed. Here."],
			L["Of course, {name}. The wild is kind to all who ask. Midges excepted."],
			L["Of course, {name}. The roots heard you before I did."],
			L["Gladly, {name}. Let me shake the leaves off first."],
		},
		offer = {
			L["Fresh from the Emerald Dream, {name}. Sorry if I yawn."],
			L["Take this, {name}. Nature provides, and I'm its errand runner today."],
			L["The wild calls you friend now, {name}. Handy, since most of it has teeth."],
			L["I'd have picked you flowers, {name}, but this keeps better."],
			L["Here, {name}. Cenarius would want you to have it. I'm nearly sure."],
			L["Here, {name}. For cold nights, sharp claws and long roads."],
			L["Take this, {name}. The wild has been watching you, and it's decided you'll do."],
			L["There, {name}. Walk lightly, and the forest will walk with you."],
			L["For you, {name}. The Moonglade sends its regards. It sends very few."],
			L["Nature is cruel, lovely and damp, {name}. This helps with two of those."],
			L["I tie strangers up in roots most days, {name}. This is the nicer part."],
			L["Here, {name}. The Emerald Dream sent me with this. Or I dreamt it did."],
			L["For you, {name}. A little green to carry through the dry places."],
			L["Take this, {name}. The wild has room for one more friend."],
		},
		group = {
			L["Ready, {name}? Take this. Now, whatever happens, nobody startle the bear."],
			L["There, {name}. I'll be the cat, the bear or, if we must swim, the seal."],
			L["Take this, {name}. I've one rebirth in me. Please, nobody make me choose."],
			L["Close ranks, {name}, and take this. The forest is watching, and rooting for us."],
			L["Here, {name}. I'll heal or I'll maul. Tell me which before it's urgent."],
			L["This is free, {name}. My one Innervate goes to the most desperate. No acting."],
			L["Take this, {name}. If I start glowing and hooting, that's moonkin. Serious."],
			L["For you, {name}. If it gets crowded, I'll bring the sky down. Hold your hats."],
			L["We move like a herd, {name}, all blessed. Mixed herd. One is sometimes a bear."],
			L["Rooted, ready and blessed, {name}. Let's go and upset the wildlife."],
			L["Take this, {name}. I'll root what runs and soothe what bites."],
			L["Here, {name}. Keep close; Tranquility only reaches so far."],
		},
	},
	PALADIN = {
		thanks = {
			L["Kindness, {name}? My favourite virtue. Just ahead of polishing."],
			Back(L["For that, {name}, my best blessing. Not the second best. The best."]),
			Back(L["Virtue rewarded on the spot, {name}! I do love it when that happens."]),
			Back(L["Thank you, {name}. My oath says to repay kindness. I'd do it anyway."]),
			L["I'll judge you favourably, {name}. I judge most things harshly. Thank you."],
			L["Thank you, {name}. My aura just brightened. It does that when I'm touched."],
			L["A kindness, {name}! I'll have it engraved on my shield, beside the dents."],
			L["Much obliged, {name}. My warhorse sends thanks as well. He's more reserved."],
			L["I swore to protect the good, {name}. You've just gone to the top of the list."],
			Back(L["Thank you, {name}. The Light shines back on you, polished."]),
			L["A gift for a paladin, {name}? I'm blushing under the visor."],
			Back(L["Thank you, {name}. Consider your kindness repaid, and then some."]),
		},
		asked = {
			L["By the Light, {name}, of course! I've been hoping somebody would ask."],
			L["You have my blessing, {name}, in every sense."],
			L["Certainly, {name}. Kneel if you like. I won't insist. I'll be delighted."],
			L["Gladly, {name}. I never run short of blessings. Mana, now and then."],
			L["Certainly, {name}. Hold still. My aim is righteous; my gauntlets are clumsy."],
			L["Gladly, {name}. Helping is the oath. Shining while I do it is a bonus."],
			L["Of course, {name}. Stand fast, chin up, and look deserving. There. You do."],
			L["Of course, {name}. You'd be amazed how rarely anyone asks the tin can for help."],
			L["Of course, {name}. A moment while I pick the blessing. I do have favourites."],
			L["Of course, {name}. Which blessing? Never mind; I picked the best one."],
			L["Gladly, {name}. Paladins were made for this. And for hitting undead."],
		},
		offer = {
			L["The Light asks nothing in return, {name}. I, however, accept thanks."],
			L["Go with the Light, {name}. I'll be right behind you, clanking."],
			L["The blessing's free, {name}. You've been spared the sermon. This time."],
			L["There, {name}. It won't last forever, so be heroic while it does."],
			L["Stand tall, {name}. The Light walks with you, and it has excellent posture."],
			L["Take this, {name}. I'd give you my hammer too, but it's very attached to me."],
			L["Blessings are for handing out, {name}. Hoarding them is frowned upon. By me."],
			L["Justice for the wicked, blessings for the rest, {name}. You're the rest."],
			L["Take this, {name}. My libram says to share. It says a lot; this bit I like."],
			L["Chivalry isn't dead, {name}. It's in heavy armour, and it brought you this."],
			L["Wear it with pride, {name}. Pride's a sin, but only in large amounts."],
			L["For you, {name}. My order blesses everyone who walks this road."],
			L["Here, {name}. My aura was already shining in your direction."],
			L["Take this, {name}. A blessing is lighter to carry than plate."],
		},
		group = {
			L["You're blessed, {name}. Keep behind my shield and we'll do fine."],
			L["Stand fast, {name}, blessed. We have the Light, and I have a very large hammer."],
			L["One blessing each, {name}. The Light is generous, but it insists on turns."],
			L["Splendid, {name}, you're blessed. Don't look at me. I'm rather bright today."],
			L["That's my blessing, {name}. Stay inside my aura too. It's warmer than it looks."],
			L["Take this, {name}. If I stun something, hit it while it's thinking things over."],
			L["Blessed, {name}. The glowing ground is mine too; stand in it. It bites them."],
			L["Take this blessing, {name}. I judge them, you sentence them. Efficient court."],
			L["Blessed, {name}. If I shout 'for the Light', it means charge. Or pray. Or both."],
			L["Armour polished, hammer blessed, {name}, and now you too. My horse is sulking."],
			L["That's your blessing, {name}. Mine is a thick helmet. Let them come to me."],
			L["Blessed, {name}. I'll keep my aura up; you keep your head down."],
			L["Blessed, {name}. Now, undead first, the rest after. The Light has priorities."],
			L["Take this, {name}. If I bubble, I'm not hiding. I'm reconsidering."],
		},
	},
	WARLOCK = {
		thanks = {
			L["How kind, {name}. My imp says thank you too. He's lying, but I'm not."],
			L["Thank you, {name}. It's been ages since anyone gave me something uncursed."],
			Back(L["Thank you, {name}. I'll repay you with something I didn't find in a crypt."]),
			L["Most gracious, {name}. I've asked the voidwalker to stop looming at you."],
			L["Thank you, {name}. Most folk cross the road when they see me."],
			L["No blood, no bargain, no binding, {name}? What a strange way to trade. Thanks."],
			L["Thank you, {name}. Should anything haunt you, send it my way."],
			Back(L["How thoughtful, {name}. Everything I'm given, I return. Except souls. Here."]),
			L["Thank you, {name}. A gift with no strings? I'll check for strings later."],
			L["Thank you, {name}. My felhunter licked your boot. That means approval."],
			L["How generous, {name}. In my circles this is practically scandalous."],
		},
		asked = {
			L["Of course, {name}. No soul required. This time."],
			L["You asked a warlock for help, {name}. Bold. I like you already."],
			L["Of course, {name}. The imp offered to help, and I said no, for all our sakes."],
			L["Certainly, {name}. Of all my spells, this is the one I can do at parties."],
			L["Gladly, {name}. A good deed on my record; the Shadow Council would be appalled."],
			L["Of course, {name}. Please don't read the book I'm holding. For your own sake."],
			L["Certainly, {name}. Feel watched? That's only the Eye of Kilrogg. Hold still."],
			L["Of course, {name}. I only curse people who don't ask nicely. You're quite safe."],
			L["Yes, {name}, it's the one without screaming. Hold still."],
			About("breath", L["Of course, {name}. Going somewhere wet? I won't ask. Warlocks never ask."]),
			L["Of course, {name}. No contract this time. I checked twice."],
			L["Certainly, {name}. Ignore the smell of sulphur. It's harmless. Mostly."],
			L["Gladly, {name}. A warlock asked politely is a happy warlock."],
		},
		offer = {
			L["Here, {name}. Don't ask where it came from. Really, don't."],
			About("breath", L["Fall in a lake someday, {name}, and you'll think of me fondly."]),
			About("breath", L["Breathe easy, {name}. I'd hate to lose you to anything as dull as water."]),
			L["Here, {name}. You'll want a soulstone too, but that's a bigger conversation."],
			L["Take this, {name}. It's the only spell of mine the priests approve of."],
			L["Take this, {name}. My mother still thinks I'm a mage. Let's keep it that way."],
			L["Here, {name}. It isn't green, it doesn't whisper, and it won't follow you home."],
			L["Here, {name}. Dark magic, used for good. Do tell my old tutor; he'll hate it."],
			L["Here, {name}. I keep the darker spells for people who've earned them."],
			L["Here, {name}. I'm not all curses and fear. Mostly, but not all."],
			L["My grimoire has a chapter on kindness, {name}. It's short, but I've read it."],
			L["Here, {name}. Dark arts, light touch."],
			L["For you, {name}. Paid for with my own mana, not anyone's soul."],
			L["Here, {name}. Keep it quiet; I have a reputation to protect."],
		},
		group = {
			L["Everyone ready, {name}? Souls intact? Take this; let's keep it that way."],
			L["Take this and stay close, {name}. The voidwalker takes hits; I take the credit."],
			About("breath", L["Swim all you like, {name}. If anyone drifts off, I'll summon them back."]),
			L["Take this, {name}. Do pet the felhunter, but hide it first. He eats magic."],
			L["For you, {name}. If I fear something, don't chase it. It comes back angrier."],
			L["I trade blood for mana, {name}, and mana for this. It looks worse than it is."],
			L["This now, {name}; healthstones after. For a crisis, mind, not as a snack."],
			L["Take this, {name}, and keep clear when I cast Hellfire. I burn too. Tragic."],
			L["That's from me, {name}, not the imp. He's on fire, and ours. Don't douse him."],
			L["Take this, {name}. If something green falls from the sky, that's mine. Cheer."],
			L["Take this, {name}. Mind the summoning circle; it's not for standing in."],
			L["Here, {name}. My curses go on them, and this goes on you. Fair's fair."],
			L["For you, {name}. The demons work for me; you need only put up with them."],
		},
	},
	WARRIOR = {
		thanks = {
			L["Thank you, {name}! Sorry, was that loud? I only have the one volume."],
			L["Much obliged, {name}. No spells to give back, but I do a very sincere shout."],
			L["Thanks, {name}. Now I'm twice as angry. In the good way."],
			L["Thanks, {name}. You've earned a place right behind me. Safest spot there is."],
			L["Thank you, {name}. Kindness makes me soft. Luckily I've plenty of armour."],
			L["Thank you, {name}. My armourer thanks you too. I paid for his house."],
			L["Thanks, {name}. I'd bandage something for you, but you look annoyingly fine."],
			L["Thank you, {name}. I switched to my grateful stance for that. It's rarely used."],
			L["You've given me magic, {name}. No idea where to keep it. I'll wear it. Thanks."],
			L["Owing folk makes me restless, {name}, and restless makes me charge things."],
			L["Thank you, {name}! Now point me at something and stand back."],
			L["Thanks, {name}. Grateful and furious. Mostly grateful."],
			L["Thank you, {name}. I'd write you a poem, but I only know battle cries."],
		},
		asked = {
			L["You want a shout, {name}? I was going to shout anyway."],
			L["Of course, {name}. A fighter who asks for courage already has some."],
			L["Right away, {name}. Square your shoulders. There, that's half of it."],
			L["Happily, {name}! Go hit something for me."],
			L["Right, {name}. Deep breath. Not you. Me."],
			L["Happy to, {name}. First request today that didn't involve lifting something."],
			L["Coming up, {name}. Plant your feet. This one has a kick to it."],
			L["Of course, {name}. Most folk only ask me to stop. This is a nice change."],
			L["Of course, {name}. Took me years to learn. Years of yelling at trees, mostly."],
			L["Right you are, {name}! Ears covered? Good."],
			L["Course, {name}. I've been holding that shout in all day."],
			L["You want courage, {name}? I deliver it loudly."],
		},
		offer = {
			L["Consider yourself shouted at, {name}. Affectionately."],
			L["No incense, no prayers, {name}. Just me, shouting encouragingly."],
			L["Chin up, {name}, and take this! If anything bothers you, I'll charge it."],
			L["There, {name}! Anything that doesn't feel braver now wasn't listening."],
			L["Here, {name}, some courage. Spend it freely; I've plenty more."],
			L["Here, {name}. Something sharper than a whetstone: morale."],
			L["Take this, {name}. Warriors don't carry spells, so we carry each other."],
			L["Here, {name}. You look about to walk into something big. Walk in harder."],
			L["Here, {name}. No magic in it. Just a warrior believing in you, very firmly."],
			L["Take this, {name}. It's loud, it's free, and I mean it."],
			L["Here, {name}. Tell whatever you fight that a warrior vouched for you."],
			L["That one was for you, {name}. The next one's for whatever's in your way."],
			L["Every fighter needs somebody yelling behind them, {name}. Here I am."],
			L["Go on, {name}. Fight like you heard me. You did."],
		},
		group = {
			L["Listen up, {name}! That's it. That was the whole speech."],
			L["Take this, {name}. Where's the danger? Never mind, I'll find it. Face first."],
			L["Right, {name}! Take this. I go first, shout loudest; nobody touches the healer."],
			L["Everybody angrier? Good. Onward, {name}, and mind my backswing."],
			L["Here, {name}. I need hitting before I'm useful. Don't panic when it happens."],
			L["This first, {name}. Bandages are in my pack too; I tied the knots. Very secure."],
			L["Right, {name}: take this. I take hits, you take credit, we split the repairs."],
			L["For you, {name}. If I go red and quiet, that's Berserker Rage. Loud is fine."],
			L["Take this, {name}. My shield's seen worse than this. So has my face. Onward."],
			L["Right, {name}: I hit first, you hit hardest. That shout will help."],
			L["Take this, {name}. Stay off my left; that's where the shield swings."],
			L["That was my shout, {name}! Nobody runs in before me. I mean it, rogues."],
		},
	},
	DEATHKNIGHT = {
		thanks = {
			Back(L["The living rarely lend me much, {name}. I'll be prompt, in case it catches on."]),
			L["Thank you, {name}. I owe you one fight at your side, on a day of your choosing."],
			L["The skulls came with the armour, {name}. The gratitude is all my own."],
			L["My one healing spell only mends the dead, {name}. Do stay healthy. Thank you."],
			L["Your kindness is safe with me, {name}. Very little else is. Thank you."],
			L["I've stood at the runeforge all night for less than that, {name}. Thank you."],
			Back(L["The Ebon Blade answers courtesy in kind, {name}, and insults with the blade."]),
			L["Tonight's watch will pass quicker for that, {name}, and I keep a great many."],
			L["Thank you, {name}. Ride with me a while, if your horse will stand next to mine."],
			L["Thank you, {name}. I'll have the dead salute you. Badly, but with feeling."],
		},
		asked = {
			L["Very well, {name}. Stand fast; the horn is loud, and the cold follows it."],
			L["Of course, {name}. Most of what I do is quick or final. This is the quick kind."],
			L["You have my horn and my word, {name}. One is louder; the other lasts longer."],
			L["Of course, {name}. Mind the runeblade. It doesn't know you yet."],
			L["Gladly, {name}. I'd far rather sound a horn for a friend than a dirge."],
			L["At once, {name}. A knight who makes an ally wait isn't worth their runes."],
			L["Yes, {name}. Step into view; this helm was made for glaring, not for looking."],
			L["The Ebon Blade serves the living now, {name}. Even the impatient ones."],
			L["Of course, {name}. Pay no mind to the frost on your boots. It brushes off."],
			L["The paladins at Light's Hope ask far more stiffly, {name}. They still get it."],
		},
		offer = {
			L["Hear that, {name}? Winter, on your side for once."],
			L["The horn sounds for you, {name}. It used to sound only for the Scourge."],
			L["Take this, {name}, and advice from a death knight: never fight fair, nor alone."],
			L["Acherus floats over the Plaguelands, {name}. It's good to come down and help."],
			L["The road's dark, {name}; I'm usually the darkest thing on it. Take this along."],
			L["You looked a little short of an army, {name}. A horn is the next best thing."],
			L["Here, {name}. My ghoul wanted to say hello. I've spared you that."],
			L["Take this, {name}. Cold, loud and well meant, like most of my order."],
			L["Whatever waits out there, {name}, I've likely killed its cousin. Take this."],
			L["Take this and keep moving, {name}. Trouble tends to follow death knights about."],
		},
		group = {
			L["Take this, {name}. If I raise an army, be civil. They didn't ask to be here."],
			L["That's for you, {name}. Walk where I walk; the frost holds us up over any lake."],
			L["For you, {name}. If I look hurt, let me hit something. That's how I mend."],
			L["Take this, {name}. My ghoul goes in first. He won't mind. Long past minding."],
			L["Here, {name}, to keep up. The dead don't tire, and I forget the living do."],
			L["Take this and don't fall, {name}. I can bring you back, but it's unsettling."],
			L["That's for you, {name}. Leave the fevers to me; they spread on their own."],
			L["The horn has sounded, {name}. Whatever heard it knows we're coming."],
			L["Take this, {name}. Whatever we kill today stays dead. I'll see to it myself."],
			L["Take this, pick a target, {name}, and I'll pick it too. Shorter arguments."],
		},
	},
	MONK = {
		thanks = {
			Back(L["Take a gift with both hands, my master said, {name}. And return it with both."]),
			L["Thank you, {name}. I feel light enough to run up a waterfall. I may try."],
			L["I meditated on generosity for years, {name}. You skipped to the end. Thank you."],
			L["I came out into the world to find good people, {name}. That's one. Thank you."],
			L["The masters at the Peak of Serenity would bow to that, {name}. So do I."],
			L["Kindly done, {name}. The next brigand who jumps me gets one kick fewer."],
			L["A kindness is like a strike, {name}: it's all in the timing. Yours was perfect."],
			Back(L["Thank you, {name}. These hands were trained to strike. Today they get to give."]),
			Back(L["Thank you, {name}. Answered the monk's way: no wasted motion, no wasted words."]),
			L["Gratitude makes even a monk clumsy, {name}. Forgive the elbows. Thank you."],
		},
		asked = {
			L["Of course, {name}. My master took a year to teach me this. I'll take a moment."],
			L["One of the old legacies, {name}, handed down to me and now to you."],
			L["Nothing calms the mind like being useful, {name}. You've done me a favour."],
			L["Of course, {name}. My hands know this one by heart. I just tell them who."],
			L["At once, {name}. The fist is for foes; the open palm is for friends."],
			L["Of course, {name}, one moment. Mid-form; bad luck to stop on the left foot."],
			L["Gladly, {name}. I was only standing still to see what it felt like."],
			L["At once, {name}. If you blinked, you missed it. That's fine; it's on you now."],
			L["Of course, {name}. It costs me a breath and a moment, and I've plenty of both."],
			L["Of course, {name}. Ask me every day, if you like. Monks love a routine."],
		},
		offer = {
			L["I passed you twice on my morning run, {name}. The third time, I stopped. Here."],
			L["Your stance says long day, {name}. Monks notice. Take this."],
			L["A monk gives before being asked, {name}. It saves us both the bowing."],
			L["Take this, {name}. My master said one kind act before every meal. I'm hungry."],
			L["Kindness is the hardest stance to hold, {name}. I'm practising. Here."],
			L["I practised patience by not giving you this, {name}. I lasted three heartbeats."],
			L["Take this, {name}, and be gentle out there. Unless a hozen starts it."],
			L["A calm mind finds the road, {name}. This should keep you steady on it."],
			L["The Last Emperor left Pandaria a legacy, {name}. I'm leaving you a small one."],
			L["For you, {name}. No lesson attached. My masters would be appalled."],
		},
		group = {
			L["For your feet, {name}. Stay light on them; a heavy step is an easy target."],
			L["Take this, {name}. If they surround us, I'll spin. Stand back; I'm not tidy."],
			L["Fight from your centre, {name}. If you can't find yours, borrow mine."],
			L["Take this, {name}. If one freezes mid-swing, that's me. Leave it till last."],
			L["That's for you, {name}. You go high, I'll go low. Nobody guards both at once."],
			L["Ready, {name}? Take this. Loose shoulders, soft knees, firm intentions."],
			L["Take this, {name}. Any weapon I take off them stays taken. They held it badly."],
			L["Here, {name}. Leave the runners to me. Nothing outruns a monk with a grudge."],
			L["Take this, {name}. If I end a fight with one touch, don't ask. It took years."],
			L["This steadies the temper, {name}. Anger opens a door, and the Sha walk in."],
		},
	},
	EVOKER = {
		thanks = {
			L["That was well cast, {name}. I would know. Thank you."],
			L["I have studied fire, time and the Dream, {name}. You still surprised me."],
			L["Dragons give big gifts slowly, {name}. Yours was small and quick. I prefer it."],
			L["I'll dip a wing to you when I next fly over, {name}. Watch for it."],
			L["I've known dragons with worse manners, {name}, and some of them were Aspects."],
			Back(L["Thank you, {name}. I answer in kind, with magic older than your kingdoms."]),
			L["Thank you, {name}. I'm delighted. You can tell by the faint smoke."],
			L["Generous, {name}, and not a trace of showing off. I must learn that part."],
			Back(L["Thank you, {name}. Returned at once. My aim is perfect; my patience is not."]),
			L["Thank you, {name}. I shall cite you, should I ever write a treatise on manners."],
		},
		asked = {
			L["Gladly, {name}. Help from a dragon once took a quest. Things have improved."],
			L["Hold still, {name}. Or hover, if you are able. No? Standing will do."],
			L["Watch closely, {name}. My casting is said to be a joy to watch. Mostly by me."],
			L["It would be my pleasure, {name}. Truly. I don't say 'truly' lightly."],
			L["Of course, {name}. Magic this old ought to be spent kindly, and you qualify."],
			L["Of course, {name}. Ask again tomorrow; I'll have improved it overnight."],
			L["You need only ask, {name}. I am curious how it will look on you."],
			L["Certainly, {name}. Think of something calm. Not dragons."],
			L["On the Forbidden Reach we practised on rocks, {name}. You are an improvement."],
			L["Of course, {name}. You're standing exactly where I'd have put you. Well done."],
		},
		offer = {
			L["Take this, {name}. I meant to explain the spell first. Too late now."],
			L["For you, {name}. Unasked, unearned and entirely deserved. Draconic logic."],
			L["I spotted you from afar, {name}. Evokers have sharp eyes and little restraint."],
			L["Evokers study for years to cast this well, {name}. You need only stand there."],
			L["You'll be glad of this soon, {name}. Don't ask how I know. Bronze business."],
			L["I could be flying right now, {name}, and instead I'm helping you. Do take note."],
			L["Here, {name}. Old magic, new caster. We're both doing rather well."],
			L["Not my grandest spell, {name}, but the one I'd most like to be known for."],
			L["I have read about heroes, {name}. You look like the early chapters. Take this."],
			L["Magic can't stay up in the sky, {name}. Sooner or later it lands on somebody."],
		},
		group = {
			L["Take this, {name}. If I seize you and fly, it is a rescue, not an abduction."],
			L["That's for you, {name}. I fight from a little way back. The view is better."],
			L["Take this, {name}, and leave their spellcasters to me. Their technique offends."],
			L["Hold the line, {name}, with this. I'll be the bright thing over your shoulder."],
			L["Take this, {name}. Dragons fight in three dimensions; enemies rarely look up."],
			L["I've made you all a little more than you were, {name}. The rest is up to you."],
			L["Here, {name}. If I take a long breath, do not startle me. It is still growing."],
			L["Fight well with this, {name}. I am taking notes on how mortals do it. Loudly."],
			About("bronze", L["Time is on our side, {name}. I have checked with it, and borrowed some for you."]),
			L["Take this, {name}, and try to keep up. Not showing off; flying is just quicker."],
		},
	},
	SHAMAN = {
		thanks = {
			L["Rain, fire and a rockslide this week, {name}. That was the first gentle thing."],
			L["The fifth element is spirit, {name}, and yours is a generous one. Thank you."],
			L["Thank you, {name}. The rain can wash everything off me today but that."],
			L["Earth is patient and fire is not, {name}. My thanks takes after fire."],
			L["Most days I speak for the elements, {name}. Today's thanks are my own."],
			L["Thank you, {name}. The elements answer need, not rank. So, it seems, do you."],
			L["The Earthen Ring mends the world a crack at a time, {name}. You've mended one."],
			Back(L["Water carves canyons by never giving up, {name}. I'll repay you the same way."]),
			L["Lightning is quick, {name}, but never thoughtful. You were both. Thank you."],
			L["Thank you, {name}. The ground felt steadier under me for that."],
			L["Thank you, {name}. The spirits nodded. They rarely nod."],
			L["Thank you, {name}. The earth was listening, and it approves."],
			Back(L["Gratitude flows like water, {name}. Here it comes back to you."]),
		},
		asked = {
			About("skyfury", L["Of course, {name}. I'll ask the sky. It rarely says no to me."]),
			L["Feet on the earth, eyes on the sky, {name}. What you asked for, they give."],
			L["Gladly, {name}. Thunder takes a moment to arrive. I don't."],
			About("skyfury", L["Gladly, {name}. A shaman who won't share the storm has no business calling it."]),
			About("skyfury", L["Of course, {name}. Lightning can be gentle. It just prefers not to be."]),
			About("skyfury", L["Of course, {name}. Let me apologise to the wind for borrowing it. There."]),
			About("skyfury", L["Gladly, {name}. Calling the wind is easy. Steering it is the trick."]),
			L["We serve the elements and they serve the world, {name}. You're in it."],
			About("skyfury", L["Gladly, {name}. Mind your hair; the air gets lively."]),
			L["Of course, {name}. You'll smell of rain for an hour. Everyone I help does."],
			L["Gladly, {name}. Fire, earth, water, air, and today, you."],
			L["Of course, {name}. The ancestors always answer a kind question."],
		},
		offer = {
			About("skyfury", L["The sky has a little fury to spare, {name}. Take some."]),
			About("skyfury", L["Take this, {name}. The storm doesn't know you yet, but I've introduced you."]),
			About("skyfury", L["A storm at your back for once, {name}, instead of in your face."]),
			About("skyfury", L["Here, {name}. I don't hand storms to just anyone. You've the shoulders for it."]),
			About("skyfury", L["Rain for the crops, storm for the fight, {name}. You look more like a fight."]),
			About("skyfury", L["Here, {name}. If you hear thunder later, it isn't weather. It's encouragement."]),
			L["From four elements and one shaman, {name}. The shaman did the walking."],
			L["Walk well with this, {name}. The earth holds up everybody, but it likes you."],
			About("skyfury", L["I'd give you fair weather, {name}, but the sky only lends me the stormy kind."]),
			L["Here, {name}. Thank the next clean stream you drink from. It's listening."],
			L["Here, {name}. The elements are generous today; I'm only passing it on."],
			About("skyfury", L["For you, {name}. A little thunder in your pocket for later."]),
			L["Take this, {name}. The wind told me you could use it."],
		},
		group = {
			L["Take this, {name}. If I fall, wait. The spirits sometimes send me back."],
			L["Earth below, sky above, {name}, us between, and this on you. Keep that order."],
			L["Take this, {name}. If I call up an elemental, be polite. They hold grudges."],
			L["That's for you, {name}. Let them bunch together. Lightning loves a crowd."],
			About("skyfury", L["This is a taste, {name}. When I call the storm into your blood, you'll know it."]),
			L["The wind picked our side today, {name}, and asked me to give you this."],
			L["The elements favour the polite, {name}, and gave you this. Thank the rain."],
			L["Take this, {name}. We're a small storm. Small storms still knock down fences."],
			L["That's from me, {name}, not the totems. Don't kick them. The fire one sulks."],
			L["Take this, {name}. A river in the way? Don't go round. I'll have us walk on it."],
			L["Take this, {name}. Stand near the totems; they're not decoration."],
			L["Here, {name}. If I drop a totem, hit things fast. Really fast."],
			L["Take this, {name}. Earth to stand on, water to heal, fire to share."],
		},
	},
}

-- About the spell going out, whichever moment it is, by the entry's buff key
-- (Buffs.lua). A spell with no lines here simply has none.
RP.SPELL = {
	intellect = {
		L["A sharper mind for you, {name}. Mine cost me an eyebrow in Dalaran."],
		L["A clearer head for you, {name}. What you fill it with is your own affair."],
		L["Thoughts humming, {name}? Normal. If they hum back, come and find me."],
		L["A little arcane for your thoughts, {name}. Keep the change."],
		L["Brilliance, bottled, {name}. The Kirin Tor would charge you for the bottle."],
		-- On retail it goes to warriors and rogues too: a line for whoever.
		L["Sharper wits, {name}. Spend them on spells, locks or riddles; I won't judge."],
		L["On loan from the Violet Citadel, {name}. Late returns are fined in sheep."],
		L["Clever enough to spot the trap now, {name}. Avoiding it is a separate spell."],
		L["There, {name}. Wiser already: look, you're standing further from me."],
		L["The one spell of mine that's never set anything alight, {name}. Enjoy."],
		L["A gnome's instructions make sense now, {name}. Still don't follow them."],
		L["Read anything you like now, {name}. Just not the Scholomance library."],
		L["The answer to your next riddle is in there now, {name}. Somewhere."],
		L["A sharper mind, {name}. Uldaman's puzzles won't know what hit them."],
		L["Dalaran teaches this in year one, {name}, then six years of footnotes."],
	},
	fortitude = {
		L["Fortitude, {name}: a priest's polite way of saying 'stand in front'."],
		L["Every bit of stamina is one less panicked prayer from me, {name}."],
		L["Tougher already, {name}. Please don't take that as a dare."],
		L["There are other Power Words, {name}. 'Shield', and in emergencies, 'Run'."],
		L["Sturdier now, {name}. Falls, bears and bad decisions all hurt a bit less."],
		L["{buff}, {name}. Three words where 'be tougher' would do."],
		L["A little more of you to go round, {name}. Spend it slowly."],
		L["Harder to knock down now, {name}. The ground will miss you."],
		L["Stubbornness, really, {name}. Dwarves are born with it; the rest of us pray."],
		L["The only armour that never needs repairing, {name}. The smiths hate it."],
		L["A little more of you to hit before anything important breaks, {name}."],
		L["The Light's own padding, {name}. Wear it under the armour."],
		L["Hardier now, {name}. Murlocs will need a second try at you."],
		L["Stamina for the walk to Stratholme, {name}, and the longer walk back."],
	},
	spirit = {
		L["Consider your spirits lifted, {name}. Divinely, as it happens."],
		L["Like a good night's sleep, {name}, without all the lying down."],
		L["A second helping of spirit, {name}. The Light always insists on seconds."],
		L["Keep your spirit where it is, {name}. Loose ones wander off."],
		L["Cheer up, {name}. That's not advice this time; it's a spell."],
		L["Recover faster, {name}, from long fights and longer walks."],
		L["A deep breath's worth of calm, {name}, without having to take one."],
		L["The Light's own second wind, {name}. Don't waste it on arguments."],
		L["Sit down after the next fight, {name}, and feel how quickly you fill up."],
		L["Divine Spirit, {name}: the Light reminding you it still believes in you."],
		L["A calmer heart and a fuller well, {name}. The second one shows quicker."],
		L["Spirit is the patience between fights, {name}. Here's more of it."],
		L["A spirit like a still lake, {name}. Throw a stone in; watch it settle."],
	},
	shadow = {
		L["Proof against shadow, {name}. I know its tricks; I've borrowed a few."],
		L["Should the Void call, {name}, you can now pretend you're out."],
		L["For when the dark gets personal, {name}. It usually does."],
		L["The shadows will have to knock first now, {name}."],
		L["The dark still bites, {name}, but now it has to chew."],
		L["A lining against the dark, {name}. Like a cloak, only on the inside."],
		L["Dark spells slide off you now, {name}. The cultists will take it personally."],
		L["Priests study the Shadow to guard against it, {name}. Mostly."],
		L["For crypts, cults and Scholomance, {name}. The dark gets chatty in all three."],
		L["It won't keep off gloom, {name}. For that you want company. Here I am."],
		L["A ward for Scholomance's halls, {name}. The whispers there never stop."],
		L["Shadow bolts land like wet socks now, {name}. Unpleasant, not fatal."],
		L["I know the Void by name, {name}. It won't find yours on its list."],
		L["Should a necromancer point at you, {name}, let him be disappointed."],
		L["Stratholme's ghosts will find you poor company now, {name}. Good."],
	},
	motw = {
		L["Marked by the wild, {name}. The deer will tip their antlers as you pass."],
		L["You may smell faintly of moss, {name}. That's how you know it's working."],
		L["Mark of the Wild, {name}. The wolves will still bite, but they'll feel bad."],
		L["The wild's own seal of approval, {name}. The squirrels were consulted."],
		L["A little of the wild in you now, {name}. Resist the urge to howl."],
		L["Hide, claw and a thick coat, {name}. The wild packs light but thorough."],
		L["Cenarius signs every one of these, {name}. Well, a tree does, on his behalf."],
		L["The forest's own armour, {name}. It doesn't clank, and it smells of rain."],
		L["A tougher hide in seconds, {name}. The oaks took centuries and are furious."],
		L["It's a loan from the wild, {name}. Try not to bring it back chewed."],
		L["The Cenarion Circle sends its regards, {name}. They send them in moss."],
		L["Bark on your skin, wind in your stride, {name}. The forest dressed you."],
		L["Even the Barrens look friendlier like this, {name}. They are not."],
		L["A gift from Moonglade, {name}. The owls insisted you have it."],
		L["Wear it like moss on stone, {name}: quiet, stubborn and hard to shift."],
	},
	thorns = {
		L["Anything that bites you now gets a mouthful, {name}."],
		L["Let the boar charge, {name}. It'll leave with regrets and splinters."],
		L["Like a rose, {name}: lovely to look at, a mistake to grab."],
		L["Thorns, {name}. I grew them myself, so do be polite to them."],
		L["A hedge you can wear, {name}. Neatly trimmed; I'm not a barbarian."],
		L["Nature never turns the other cheek, {name}. It grows spikes on it."],
		L["Raptors learn slowly, {name}. This teaches them one bite at a time."],
		L["Prickly on the outside, {name}. What's inside is your own business."],
		L["Mind your cloak, {name}. Wool and brambles never did get along."],
		L["Anything that hugs you now, {name}, will rethink its life choices."],
		L["A thorny coat for Stranglethorn, {name}. Fitting, really."],
		L["The briar's oldest trick, {name}: be more trouble than you look."],
		L["A gnoll will bite you once, {name}. After that, it'll stick to bread."],
	},
	kings = {
		L["Blessing of Kings, {name}. No crown, no throne, no taxes owed."],
		L["Long may you reign, {name}. For the next while, anyway."],
		L["A little more of everything, {name}. Kings never did settle for less."],
		L["A king's blessing, {name}. Worn by better heads than mine, and some worse."],
		L["Every strength a little higher, {name}. Kings like to hedge their bets."],
		L["Crown not included, {name}. Everything else is, a little."],
		L["All of you, only more so, {name}. Wear it well."],
		L["A blessing fit for royalty, {name}. You'll have to do your own waving."],
		L["Stronger, cleverer, hardier, {name}. Kings had advisers for that; you have me."],
		L["Royal treatment, {name}, minus the courtiers and the poisoned wine."],
		L["King Terenas wore this well, {name}. Wear it better; his luck ran out."],
		L["Every part of you a little nobler, {name}. Even the knees."],
		L["The finest blessing in my libram, {name}. The others are jealous of you."],
		L["Blessed like royalty, {name}. Do try to look surprised."],
		L["A blessing older than Stormwind's walls, {name}. Wear it with care."],
	},
	might = {
		L["Might doesn't make right, {name}, but it does help the argument."],
		Swing(L["A firmer swing for you, {name}. The Light loves a good follow-through."]),
		Swing(L["Stronger arms, {name}. Kindly point them at something that deserves it."]),
		L["Blessing of Might, {name}. It'll surprise you. It'll surprise them far more."],
		Swing(L["Swing away, {name}. The Light will take the credit if it goes well."]),
		L["Hit harder, {name}. Them, I mean. Not me. Never the paladin."],
		Swing(L["More weight behind every swing, {name}. The Light calls it conviction."]),
		L["Doors, crates and ogres will all give way easier now, {name}."],
		Swing(L["Your weapon will feel lighter, {name}. It isn't. You're just holier."]),
		L["The Light's own elbow grease, {name}. Put it somewhere useful."],
		Swing(L["Swing it like you mean it, {name}. The Light certainly does."]),
		L["Stronger by a hand's breadth, {name}. Ogres tend to notice."],
		Swing(L["Might for your arm, {name}. Point it at Blackrock, not the furniture."]),
		L["The Light hits harder through you now, {name}. Do aim it well."],
		L["Strike for the weak, {name}, and strike hard. That's the whole sermon."],
	},
	wisdom = {
		L["Wisdom for you, {name}. I kept a little back for myself. Very little."],
		L["Wisdom for your mana, {name}. The other kind still comes from bad decisions."],
		L["Your mana creeps back on its own now, {name}, like a cat that's forgiven you."],
		L["Fewer sips between fights, {name}. The innkeepers will be heartbroken."],
		L["Drink less, cast more, {name}. The Light's own budget advice."],
		L["Blessing of Wisdom, {name}: the one blessing that pays for itself."],
		L["A steadier well to draw from, {name}. Draw deep."],
		L["Wisdom usually comes with age, {name}. This comes with a paladin. Quicker."],
		L["May you know when to fight and when to sit down, {name}."],
		L["A wise blessing for a wise choice, {name}: keeping a paladin around."],
		L["Wisdom, {name}. It won't stop you waking the whole cave. It'll help after."],
		L["A blessing for casters and other deep thinkers, {name}."],
		L["The Light refills your cup a sip at a time, {name}. Don't spill it."],
		L["Wisdom, {name}: the Light's quiet way of saying 'pace yourself'."],
	},
	salvation = {
		L["A blessing of quiet, {name}. Monsters will forget whose fault it was."],
		L["Blessing of Salvation, {name}. You are now somebody else's problem."],
		L["Saved, {name}. Not your soul, mind. Just your hide."],
		L["Hit hard, {name}. If anything turns round, look innocent. The Light will."],
		L["The monsters will find you forgettable now, {name}. Today, that's a compliment."],
		L["Go on, hit it, {name}. It'll blame whoever's wearing the most plate."],
		L["The art of being in the fight, {name}, and out of the argument."],
		L["The Light's kindest alibi, {name}. Use it often."],
		L["Salvation, {name}: the ogre will remember the warrior and forget you."],
		L["Do your worst, {name}. Whatever you hit will look straight past you."],
		L["Out of sight, out of mind, {name}. Out of the ogre's, anyway."],
		L["Let the one with the shield be interesting, {name}. You be effective."],
	},
	light = {
		L["The Light will find you easier now, {name}. Try not to squint."],
		L["Holy Light lands harder on you now, {name}. Please don't make me prove it."],
		L["You'll heal easier, {name}. The Light appreciates a willing patient."],
		L["Blessing of Light, {name}. Saving you is simpler now. Not that you'll need it."],
		L["The Light knows the way to you now, {name}. Let's keep its visits social."],
		L["A blessing that makes my job easier, {name}. Generous and lazy all at once."],
		L["Holy Light fits you better now, {name}, like a well-cut tabard."],
		L["Mending you just got cheaper, {name}. Not that I'd ever send a bill."],
		L["Flash of Light lands brighter on you now, {name}. Healers will notice."],
		L["For the bravest and the most bruised, {name}. You look like both."],
		L["The Light was always fond of you, {name}. Now it shows it."],
	},
	sanctuary = {
		L["Block a blow now, {name}, and the Light hits back for you. It's petty."],
		L["Every blow lands softer now, {name}. Complaints go to the Light."],
		L["All the shelter of a temple, {name}, and none of the roof repairs."],
		L["Claim sanctuary, {name}. It's easier when you bring your own."],
		L["Every blow is a little less rude now, {name}. The Light teaches manners."],
		L["Nobody can evict you from this sanctuary, {name}. I checked the deeds."],
		L["An ogre's club lands like a pillow now, {name}. A heavy, angry pillow."],
		L["Sanctuary, {name}: the Light standing just behind your shield."],
		L["Take the hit, {name}. The Light will take a little of the sting."],
		L["A temple's peace around you, {name}, even in the middle of a brawl."],
	},
	battleshout = {
		L["Instructions, {name}: hit things harder. There is no page two."],
		L["Your sword arm is sorted, {name}. For the rest of you, see a priest."],
		L["Battle Shout, {name}. Not a spell, really. A strongly worded suggestion."],
		L["RAAAGH! That one was for you, {name}. Everyone else just overheard."],
		L["Priests pray, mages study, {name}. I clear my throat, and you stand taller."],
		L["Words matter, {name}. Mostly the loud ones. That one was for you."],
		L["The shout wears off, {name}. The ringing in your ears takes rather longer."],
		L["There were words in that shout once, {name}. They slowed it down."],
		L["Shoulders back, blade up, {name}. That's what all the noise was saying."],
		L["Your blood's up now, {name}. Spend it on something with teeth."],
		L["I don't cast, {name}. I bellow. It works just as well."],
		L["Every bird for miles just took flight, {name}. You stayed. Good."],
	},
	breath = {
		L["A little breath from the damned, {name}. They weren't using it."],
		L["Unending Breath, {name}. The fish will have so many questions."],
		L["Stay down as long as you like, {name}. The air's on me."],
		L["Swim deep, {name}. If a murloc asks, you're only visiting."],
		L["Air from a place where air isn't strictly air, {name}. Breathe it anyway."],
		L["The Vile Reef awaits, {name}. Breathe easy down there; I've seen to it."],
		L["Dropped something in a lake, {name}? Now's your chance."],
		L["No gills, {name}. I read the small print; gills were extra."],
		L["Breathe underwater, {name}. It's not natural, but then, neither am I."],
		L["Blackfathom's flooded halls are yours now, {name}. Mind the naga."],
		L["Air you'll never run short of, {name}. Down there, at least."],
		L["Hold your breath, {name}? No need. That's rather the point."],
		L["Lungs full of borrowed air, {name}. Give it back when you surface."],
	},
	commandingshout = {
		L["An order, {name}: stay standing. Your bones heard it, even if you didn't."],
		L["Grit is a habit, {name}. I've lent you a few years of mine."],
		L["I command, you endure, {name}. The shortest chain of command in any army."],
		L["Officers order from the back, {name}. I shout from the front, so you hold on."],
		L["A good shout can hold a line together, {name}. A line of one is easy."],
		L["I learned this drilling recruits, {name}. They hated me, and they all lived."],
		L["One shout's for hitting, {name}. This one's for being hit and not minding."],
		L["Most fights go to whoever lasts longest, {name}. Today, that's you."],
	},
	hornofwinter = {
		L["This horn once sounded for a worse master, {name}. It much prefers you."],
		L["I can't runeforge your weapon, {name}, but the horn comes close."],
		L["All Northrend's cold in a single note, {name}. Swing while it's still ringing."],
		L["I'd play something cheerful, {name}, but this horn only knows the one note."],
		L["Winter took me once, {name}. Now it comes when I call, and it fights for you."],
		L["The Ebon Blade charges when this sounds, {name}. Today you charge with us."],
		L["Cold enough to wake the dead, {name}. I would know. It'll wake you up, too."],
		L["No warm words from me, {name}. Cold ones carry further, and carry strength."],
	},
	emperor = {
		L["Shaohao cast out his doubt and fear, {name}. What he kept, I pass to you."],
		L["Shoulders down and jaw loose, {name}. Now it can settle in properly."],
		L["An open palm for friends, {name}. The fist is kept for everyone else."],
		L["I swept temple steps for a year to learn this, {name}. The steps stayed dusty."],
		L["Strength, grace and a clear head, {name}: the emperors' gifts. Now yours."],
		L["A gift from a land that hid in the mists, {name}. Use it out in the open."],
		L["Harmony is hard to find, {name}. Hold on to this bit of it."],
		L["Nothing in it you didn't have already, {name}. I've only woken it up."],
	},
	whitetiger = {
		L["Strength is better shown than talked about, {name}. So I'll say no more."],
		L["Strike where the guard is thin, {name}. The Tiger's eyes will show you where."],
		L["Xuen never strikes by halves, {name}. Now neither do you."],
		L["You don't get the stripes, {name}. Only the nerve that goes with them."],
		L["I trained in Kun-Lai's snow for this, {name}. Your feet stay warm, at least."],
		L["The Tiger's blessing isn't gentle, {name}, but it's on your side."],
		L["Fierce, not angry, {name}. Xuen taught me the difference. Now it's yours."],
		L["Wait, watch, then pounce, {name}. With the tiger's gift, you'll need one try."],
	},
	darkintent = {
		L["Dark Intent, {name}. A grim name for a kind act. Warlocks name things badly."],
		L["Thank the demon who taught me this, {name}. On second thoughts, don't."],
		L["You'll feel no different, {name}. Your enemies will. That's rather the point."],
		L["A little fel, well filtered, {name}. You'll barely smell the sulphur."],
		L["A spark of the Nether rides with you now, {name}. I've trained it to sit."],
		L["Don't feel guilty about the power, {name}. I've done the guilty part already."],
		L["Darkness suits you, {name}. I mean that kindly."],
		L["I'd wish you luck, {name}, but warlocks prefer to arrange it."],
	},
	skyfury = {
		L["The sky lends you its temper, {name}. Strike once, and the storm follows it in."],
		L["The earth keeps you steady, {name}. Now the sky wants a turn."],
		L["The storm rides with you now, {name}. Do warn it before you go indoors."],
		L["If your hair stands on end, {name}, that's the storm agreeing with me."],
		L["I asked the sky to stand behind you, {name}. It's very tall and easily annoyed."],
		L["Lightning never strikes twice, they say, {name}. With this on you, it might."],
		L["I listen to the wind, {name}. Today it asked me to bless you. Done."],
		L["Thunder in your arms, {name}. Let the next fool who blocks your way hear it."],
	},
	bronze = {
		L["A few borrowed moments from the bronze, {name}. Nozdormu keeps careful count."],
		L["Time won't wait for you, {name}, but for the next while it'll dawdle."],
		L["Not all help arrives in time, {name}. This kind brings its own."],
		L["Should you need to slip away, {name}, time will cover for you."],
		L["Bronze magic, {name}. You'll arrive a breath before you're needed."],
		L["Time is a river, {name}. I've found you a quicker current."],
		L["Time heals all wounds, {name}. I'd rather it helped you dodge them."],
		L["The bronze say I learned this tomorrow, {name}. I've stopped arguing with them."],
	},
	sourceofmagic = {
		L["My spare magic is yours now, {name}. Every spell I overcharge spills your way."],
		L["Only one of you gets this, {name}. I chose. Try to look modest about it."],
		L["I'd give you my patience as well, {name}, but I've barely enough for me."],
		L["We're linked for the hour, {name}. Don't worry, it only runs one way."],
		L["I've seen how hard you work, {name}. Let me carry a little of it."],
		L["My magic runs hot, {name}. By the time it reaches you, it's cooled nicely."],
		L["Cast freely, {name}. Your mana is partly my concern now."],
		L["If you run dry, {name}, it means I've been idle. Do say so."],
	},
	earthshieldtank = {
		L["The earth stands between you and harm now, {name}. Every blow mends you."],
		L["Stone has your back, {name}. Each hit they land patches you up a little."],
		L["The spirits of earth owed me a favour, {name}. I've spent it on you."],
		L["Hold the line, {name}. The ground itself is holding you."],
		L["You take the hits, {name}, and the stone takes them personally."],
		L["Charge in, {name}. What they break, the earth puts back."],
	},
	beacon = {
		L["You're my Beacon, {name}. Every heal I give the others shines on you too."],
		L["The Light will find you wherever you stand, {name}. I've made sure of it."],
		L["Stand tall, {name}. When I mend the others, you get the echo."],
		L["A lighthouse for the whole group, {name}. Try not to stand in the dark."],
		L["Wherever I heal, {name}, a little of it reaches you."],
	},
	oathoflight = {
		L["I swear it, {name}: while this oath holds, my Light finds you first."],
		L["An oath sworn to you alone, {name}. Don't make me regret it."],
		L["My word is yours for a while, {name}. Paladins keep their word."],
		L["I've sworn to keep you standing, {name}. I take oaths seriously."],
	},
	symbiosis = {
		L["A little of you, a little of me, {name}. Nature loves a fair trade."],
		L["We're bound for the hour, {name}. Borrow my gifts; I'll borrow yours."],
		L["Every living thing leans on another, {name}. Today we lean on each other."],
		L["Lend me a trick, {name}, and I'll lend you one of mine."],
		L["The Dream calls this a partnership, {name}. I call it common sense."],
	},
	blisteringscales = {
		L["Scales off my own back, {name}. Let them hit you and see what happens."],
		L["Wear these, {name}. Anything that bites you will regret its teeth."],
		L["Dragonscale armour, freshly shed, {name}. It bites back."],
		L["These scales burst when struck, {name}. Do let them strike."],
		L["A dragon's hide for an hour, {name}. Stand in front and enjoy it."],
	},
	spiritofthealpha = {
		L["Run at the front of the pack, {name}. The wolf spirit makes them all chase you."],
		L["Lead the hunt, {name}. Every beast in here will want your throat, not ours."],
		L["The alpha's spirit is yours now, {name}. Howl, and they'll all turn your way."],
		L["First through the door, {name}. The pack follows, and so does everything else."],
	},
	beaconoffaith = {
		L["My second Beacon, {name}. Whatever I give the others, you share in it too."],
		L["Two lights to steer by now, {name}, and you're one of them."],
		L["The Light has room for two, {name}. Keep shining over there."],
		L["Faith marks you as well, {name}. My heals will find both of you."],
	},
	symbioticrelationship = {
		L["We're bonded for the hour, {name}. When I mend myself, you mend too."],
		L["Roots in the same soil, {name}. What heals one of us helps the other."],
		L["A bond of the grove, {name}. Look after yourself and you look after me."],
		L["Nature pairs us up for a while, {name}. Try not to make me regret it."],
	},
	detectgroup = {
		L["Now you'll see what creeps up on us, {name}. Try not to scream."],
		L["A warlock's sight, {name}, lent for a while. Some shadows stare back."],
		L["Eyes open, {name}. Whatever hides near us is about to be found."],
		L["See the unseen, {name}. Mind you, some things hide for good reason."],
		L["Invisible things hate this spell, {name}. That's half of why I cast it."],
		L["Nothing sneaks past you now, {name}. Not even my imp, and he tries."],
	},
	fearward = {
		L["Stand firm, {name}. Let the next fright break against you."],
		L["A ward against fear, {name}. Go on, be brave."],
		L["Should your feet want to run, {name}, they'll have to leave without you."],
		L["Nothing will make you run now, {name}. Go on, face it."],
		L["When Onyxia roars, {name}, you'll be the one who doesn't run."],
		L["Courage, sealed in, {name}. The first fright bounces off you."],
		L["The Light holds your nerve for you, {name}. Only once, mind."],
	},
}

-- Thanks only, and only when the spell they gave you is known: {gift} is
-- theirs, {buff} is yours. Left out when the two are the same spell.
RP.TRADE = {
	Back(L["Folk will think we're duelling, {name}. Thanks for the {gift}."]),
	L["{gift} for {buff}. No auctioneer's cut, {name}."],
	L["Beaten to it, {name}! Your {gift} was quicker than my manners."],
	L["{gift} in, {buff} out. Finest economy in all Azeroth."],
	Back(L["{gift}, for me? All I have is this, {name}, but it's heartfelt."]),
	L["Your {gift} fits perfectly, {name}. Did you measure me?"],
	L["A treaty in spells, {name}: {gift} for {buff}."],
	L["{gift}! I feel taller already. Have some {buff}."],
	L["I was about to ask for {gift}, {name}. You read my mind."],
	Back(L["Your {gift} still fizzes, {name}. Here's some fizz back."]),
	L["Such a kind {gift}, {name}. I'll tell the whole inn. Twice."],
	L["You cast {gift} first, {name}? My mother would despair of me."],
	L["I'll remember your {gift} fondly, {name}. Until it wears off."],
	L["{gift} for {buff}, free. Somewhere, a goblin weeps."],
	L["Your {gift}, my {buff}. We'll be unbearable now."],
	L["Thanks for the {gift}, {name}. I'll earn it before it fades."],
	Back(L["For {gift} I'd hand you both moons, {name}. This'll have to do."]),
	L["You brought {gift}, I brought {buff}. Now it's a party."],
	L["{gift} means 'good luck'. {buff} means 'you too'."],
	L["Your {gift} came first; my {buff} tries twice as hard."],
	L["If anyone asks, {buff} came before {gift}. Deal?"],
	L["{gift} made my day; {buff} should make your hour."],
	L["Saved my {buff} for someone worthy. Then came {gift}."],
	L["Your {gift} went to my head; my {buff} goes to yours."],
	L["{gift} on me, {buff} on you. We wear each other's work."],
	L["{gift} and {buff} fade. Kindness lasts. Well, longer."],
	L["You shared {gift}; I share {buff}. Ale's next."],
	L["{gift} caught me empty-handed. Not any more: {buff}."],
	L["{gift}, best thing all day. {buff}, my bid for second."],
	L["{gift} deserves a statue. I'm no sculptor, so: {buff}."],
	L["{gift} for {buff}? Keep this up and we'll draw a queue."],
	L["{gift} was kind. {buff} is kind back, and competitive."],
	L["{gift} came like good news. {buff}, by return post."],
	L["{gift}, meet {buff}. Do get along, you two."],
	L["Trade you {buff} for {gift}? Ah, you've already paid."],
	L["{gift} and {buff}. The inn will say we rehearsed."],
}

-- Thanks only, like RP.TRADE, and about what the spell they gave you does
-- rather than its name: Arcane Intellect makes you clever, Thorns prickly, a
-- shout loud. By that spell's buff key (Buffs.lua), found from the debt's
-- spell id; heard next to the trade lines and more often than them, since
-- what a spell does is the part of the moment only this favour has. The
-- trade lines stay the most varied, and the same priest will give you
-- Fortitude all evening.
RP.GIFT = {
	intellect = {
		L["{gift}! I just had three clever thoughts, {name}. This was one."],
		L["With {gift}, {name}, I finally understand my own notes. Thanks."],
		Back(L["Cleverer already, {name}. Clever enough to know I owe you one. Here."]),
		L["Your {gift} found me the word for this, {name}: 'thanks'."],
		L["{gift}! I understood a goblin contract, {name}. I'm appalled."],
		L["Thank you, {name}. My thoughts are lining up politely."],
		L["I'll use your {gift} for more than arguing, {name}. Probably."],
		Mana(L["Thank you, {name}. My next spell gets three extra syllables, just to show off."]),
		L["My thoughts are tidier than my bags now, {name}. Thank you."],
		L["Your {gift} lit a candle in my head, {name}. Thank you."],
	},
	fortitude = {
		L["{gift}, {name}? I'll stand at the front for once. Briefly."],
		L["Knees, elbows and pride, {name}: all fortified. Thank you."],
		L["Hit me now, {name}. Actually, don't. But thank you; I'd survive it."],
		L["Nigh unbreakable now, {name}. Let's never test the 'nigh'. Thank you."],
		Back(L["{gift}! My healer owes you a letter, {name}. I owe you this."]),
		L["Every bruise I don't get today, {name}, I owe to your {gift}."],
		L["I could lose an argument with an ogre now and live, {name}. Thank you."],
		L["Thank you, {name}. I feel like a castle wall. A grateful one."],
		L["Thank you, {name}. The next boar to charge me is in for a long afternoon."],
		L["I feel unkillable, {name}. Unwise, but thank you."],
		L["Thank you, {name}. I'll take the next ogre's punch on your behalf."],
	},
	spirit = {
		L["{gift}! I feel ten years younger, {name}. Thank you."],
		L["I feel twice as calm and half as grumpy, {name}. Thank you."],
		Back(L["Your {gift} nearly made me sing, {name}. Take this. It's kinder."]),
		L["{gift}, {name}? I've forgiven three people already. Thank you."],
		L["I was on fumes, {name}. Your {gift} was a hot meal and a hearth."],
		Mana(L["I've stopped counting mana between fights, {name}. Thank you."]),
		L["My spirit's topped up, {name}, and the rest of me is grateful too."],
		Mana(L["My mana came back before my breath did, {name}. Thank you."]),
		L["Like a hot cup of tea by the fire, {name}. Thank you."],
	},
	shadow = {
		L["Shadow-proof, thanks to you, {name}. The whispers are furious."],
		Back(L["Nothing dark gets in now, {name}. Here's something bright going the other way."]),
		L["{gift}! Shadowfang Keep can keep its shadows, {name}. Thank you."],
		L["The next shadow bolt's in for a letdown, {name}. Thank you."],
		L["On your {gift} I'll brave Duskwood tonight, {name}. Or tomorrow."],
		L["Thank you, {name}. The Scholomance whispers can talk to the wall now."],
		L["The shadows keep a polite distance now, {name}. Thank you."],
	},
	motw = {
		Back(L["{gift}! A squirrel just nodded at me, {name}. Here's yours."]),
		L["Tougher hide, sharper senses, {name}. I may have to fight the urge to forage."],
		L["I feel all wild and leafy, {name}. Thank you. Sorry if I shed bark."],
		L["Thicker skin from your {gift}, {name}. Arrows and insults both."],
		L["{gift}! A bird tried to nest on me, {name}. Thanks, I think."],
		L["Thanks for the {gift}, {name}. The woods feel like home now."],
		L["Thank you, {name}. I've an urge to stand in the rain and grow. I'll resist."],
		L["Every bramble in the Barrens will think twice now, {name}. Thank you."],
		L["Thank you, {name}. Rain, cold and wolves: let them all try."],
		L["Your {gift} smells of pine and rain, {name}. Thank you."],
		L["Thank you, {name}. I feel like an ancient oak, minus the slowness."],
	},
	thorns = {
		Back(L["{gift}, {name}! Nobody's hugging me today. Have this instead."]),
		L["Prickly now, thanks to you, {name}. More than usual, I mean."],
		L["Your {gift}, {name}! Let the next kobold try for my candle."],
		L["{gift}! I'm a thicket with opinions now, {name}. Thank you."],
		L["Thank you, {name}. The next thing that bites me will need a moment to reflect."],
		L["Every mosquito in Dustwallow will regret me now, {name}. Thank you."],
		L["Anything that grabs me now gets a fistful of briars, {name}. Thank you."],
	},
	kings = {
		L["{gift} from you, {name}? I'll try not to found a dynasty."],
		L["A little better at everything, {name}. Is this how kings feel? No wonder."],
		L["Your {gift}! My first decree, {name}: thank you."],
		L["{gift} on a commoner, {name}? I'll try to look regal."],
		L["With your {gift} I could rule a small kingdom, {name}. Westfall."],
		L["Thank you, {name}. Every bit of me is grateful, and they rarely agree."],
		Back(L["Better than any crown, {name}. Thank you, and here's mine."]),
		L["Thank you, {name}. I'll try to be a little more regal about everything."],
	},
	might = {
		L["Stronger arms already, {name}. I'll try not to hug anyone. Thank you."],
		L["With {gift} I could lift a kodo, {name}. I won't, but thank you."],
		L["Your {gift} has my arms very confident, {name}. Thank you."],
		L["{gift}! Opened a jar I've fought since Stranglethorn, {name}."],
		L["Thank you, {name}. My next swing is dedicated to you. So is the dent."],
		L["Your {gift} has my sword arm singing, {name}. Thank you."],
		L["Thank you, {name}. My weapon feels lighter, and so does my mood."],
	},
	wisdom = {
		Back(L["{gift} from you, {name}, and my first wise act is this."]),
		L["Wiser already, {name}. Wise enough to know a kindness when I see one."],
		Mana(L["My mana thanks you for {gift}, {name}. It's the shy one of us."]),
		Mana(L["Your {gift} refills me faster than I spend, {name}. Nearly."]),
		Mana(L["Your {gift}, {name}: mana back, and an urge to give advice."]),
		Mana(L["My mana fills like a well after rain, {name}. Thank you."]),
		Mana(L["My mana will thank you all day, {name}. I'll do it now."]),
	},
	salvation = {
		L["{gift}! The monsters forgot me at once, {name}. I won't."],
		L["Nothing wants to fight me now, {name}. It's lovely. Thank you."],
		L["{gift}! Nothing's glared at me in minutes, {name}. Thank you."],
		L["{gift}! A mouse at a dragon's feast, {name}: unseen, well fed."],
		L["Thanks to {gift} I'm just a rumour in a fight, {name}."],
		L["Thank you, {name}. Monsters look right through me, as they should."],
		L["Whoever's at the front gets all the glares now, {name}. Lovely. Thank you."],
	},
	light = {
		L["The Light finds me easier now, {name}. I'll try to deserve it."],
		L["Easier to heal now, {name}. Whoever patches me up thanks you too."],
		L["With your {gift}, {name}, mending feels like coming home."],
		L["{gift}! The Light and I are on first-name terms now, {name}."],
		L["With {gift} the Light hears me first, {name}. No need to shout."],
		L["Thank you, {name}. Every heal lands on me like warm sunlight now."],
		L["Every heal I get will carry your name now, {name}. Thank you."],
	},
	sanctuary = {
		L["Blows land softer on me now, {name}. My bruises thank you, and so do I."],
		L["Every hit gentler, thanks to you, {name}. I'll make sure they notice."],
		L["Your {gift} softens every blow, {name}. I'm upholstered."],
		L["{gift}! Now the Light takes every hit personally, {name}."],
		L["With your {gift} I'm half fortress, half chapel, {name}."],
		L["Thank you, {name}. Every blow I block now bites back for me."],
		L["The Light stands guard over me now, {name}. Thank you."],
	},
	battleshout = {
		Back(L["You shouted at me, {name}, and I've never felt so encouraged. Here."]),
		L["My ears are ringing, {name}, and my arms feel twice as strong. Thank you!"],
		L["{gift}, {name}! I felt that in my teeth. In a good way."],
		L["I'll answer your {gift} quietly, {name}. Somebody should."],
		Back(L["Your {gift} nearly had me charging a wall, {name}. Here, calmly."]),
		L["All Azeroth heard your {gift}, {name}. Thank you for my share."],
		L["That shout put iron in my spine, {name}. Thank you."],
		L["I didn't catch the words, {name}, but my arms did. Thank you!"],
		L["Thank you, {name}. I'll hit the next thing twice as hard and blame you."],
		L["Thank you, {name}. I'll answer your shout with my best swing."],
	},
	breath = {
		L["I can breathe underwater, {name}! I may never need to, but thank you."],
		L["Lungs like a murloc, thanks to you, {name}. I'll try not to gurgle."],
		L["With {gift} I'll raid every sunken wreck, {name}. Half's yours."],
		L["I won't ask where {gift} gets its air, {name}. Just: thanks."],
		L["With {gift} I'll cross Lordamere Lake, {name}. Underneath."],
		L["Thank you, {name}. The bottom of the lake is mine to explore now."],
		L["No more racing to the surface for air, {name}. Thank you."],
	},
	-- The favours Manners never offers (Buffs.lua, favourOnly), which are in
	-- no buff: RP.GiftKey finds these by the spell's own id.
	soulstone = {
		L["If I fall, {name}, I'll be back to thank you properly."],
		L["A spare life in my pocket, {name}. I'll try not to spend it. Thank you."],
		L["Thank you, {name}. Death can knock now; I've a key to the back door."],
		L["Dying's only a delay with your {gift}, {name}. Thank you."],
		L["Thank you, {name}. If the worst happens, I'll get up and say it twice."],
		L["Thank you, {name}. I'll carry my second chance very carefully."],
		L["Two lives? Then I can be brave twice over, {name}. Thank you."],
	},
	fearward = {
		L["Let the next thing roar at me, {name}. I'm not running this time. Thank you."],
		L["{gift}! One fright, already dealt with, {name}. Thank you."],
		L["Thank you, {name}. The next scream I hear won't be mine."],
		L["No running in circles for me, {name}. Not the first time, anyway. Thank you."],
		L["Brave on credit, thanks to you, {name}. I'll spend it wisely."],
		L["Thank you, {name}. The next roar gets a shrug from me."],
		L["Your {gift} has my nerve sealed tight, {name}. Thank you."],
	},
	waterwalking = {
		L["Thank you, {name}. Lakes, rivers, puddles: all floors now."],
		L["{gift}! The short way across it is, {name}. Dry boots and all."],
		L["Walking on water, {name}. Folk will start a religion. Thank you."],
		L["The murlocs will be furious, {name}. Thank you for the shortcut."],
		L["Thank you, {name}. I'll be across before it fades. Probably."],
		L["Thank you, {name}. I'll stroll across like I own the river."],
	},
	detectinvis = {
		L["{gift}! Whatever hid round here, {name}, hides no more."],
		L["I can see what's hiding now, {name}. Some of it should stay hidden. Thanks."],
		L["Thank you, {name}. Every lurker around just lost their only trick."],
		L["Thank you, {name}. Now I can see what your imp gets up to."],
		L["My eyes see more than my wits can handle, {name}. Thank you."],
		L["Thank you, {name}. Nothing invisible will catch me napping now."],
		L["Thank you, {name}. I see the stalkers now, and they can see me smile."],
	},
	commandingshout = {
		L["I'll be the last one standing, {name}, just to hear you shout again."],
		L["You ordered me to live, {name}. I mean to follow it to the letter. Thanks."],
		L["Thank you, {name}. Every sinew I have just closed ranks."],
		L["Never been shouted into good health before, {name}. Thank you."],
		L["Yes, Sergeant {name}! Your shout brings out the recruit in me. Thank you."],
		L["{gift}! That voice could turn a stampede, {name}. Thanks."],
	},
	hornofwinter = {
		L["That horn froze my breath and fired my arms, {name}. Thank you."],
		L["Most folk hear that horn from the wrong end of a battle, {name}. Thank you."],
		L["I heard your horn and swung harder, {name}. Nobody had to tell me twice."],
		L["Thank you, {name}. I'll be humming that note for the rest of the day."],
		L["Thanks to you, {name}, I'll never grumble about winter again."],
		L["{gift}! I won't ask what the horn's made of, {name}. Thank you."],
	},
	emperor = {
		L["An emperor's legacy, {name}. I'll try to leave it no worse than I found it."],
		L["Like a month of training before breakfast, {name}. Thank you."],
		L["Thank you, {name}. I feel calm enough to brew tea in a thunderstorm."],
		L["Thank you, {name}. I bowed without thinking. Is that part of it?"],
		L["{gift}! Pandaria's finest, {name}. Don't tell the brewmasters."],
		L["Stronger, quicker and steadier at once, {name}. My teachers never managed that."],
	},
	whitetiger = {
		L["{gift}, {name}! Even my mistakes will look deliberate now."],
		L["I feel a tiger pacing in my chest, {name}. It wants to hunt. Thank you."],
		L["Thank you, {name}. I'll be very polite to cats from now on."],
		L["I could out-stare a tiger now, {name}. Not Xuen. A small one."],
		L["Every strike I throw now has claws in it, {name}. Thank you."],
		L["I'd thank Xuen as well, {name}, but he answers thanks with a sparring match."],
	},
	darkintent = {
		L["{gift}! I feel sharper and slightly sinister, {name}. Thanks."],
		L["Dark but generous, {name}, like a good stout. Thank you."],
		L["Thank you, {name}. If I start cackling in a fight, you'll know why."],
		L["A present from a warlock, {name}. My family would faint. Thank you."],
		L["Like borrowing a sharp knife from a stranger in an alley, {name}. Thanks."],
		L["More dangerous today and worse sleep tonight, {name}. A fair trade. Thanks."],
	},
	skyfury = {
		L["Thank you, {name}. Now I know why shamans always look so windswept."],
		L["{gift}! Swift as the wind, {name}, and as hard to argue with."],
		L["Your {gift} has me crackling, {name}. Shake hands carefully."],
		L["My weapon keeps hitting things twice, {name}. Thank you, and thank the storm."],
		L["The sky's on my side now, {name}. I'll try not to stand on any hilltops."],
		L["I'm half thunderstorm now, {name}. Thank you, and sorry about the rain."],
	},
	bronze = {
		L["{gift}! A step ahead of everything, {name}, myself included."],
		L["Thank you, {name}. I'll be out of trouble before trouble notices."],
		L["Thank you, {name}. I can feel the sands shifting in my favour."],
		L["Thank you, {name}. Even my running away will look dignified now."],
		L["Haven't I thanked you already, {name}? Time's gone odd. Thanks again."],
		L["Thank you, {name}. Nozdormu won't miss the moments; he has all of them."],
	},
	sourceofmagic = {
		L["Thank you, {name}. Your magic and mine get on surprisingly well."],
		L["Of everyone here, {name}, you chose me? I'm flattered and refreshed."],
		L["{gift}! I'll be the last one here to run dry, {name}. Thank you."],
		L["I could cast all day now, {name}. Please keep breathing fire."],
		L["Thank you, {name}. Everyone I help today owes you a little too."],
		L["Your leftovers beat my best, {name}. Most humbling. Thank you."],
	},
	earthshieldtank = {
		L["Thank you, {name}. With the earth at my back, I'll stand anything."],
		L["{gift}! Let them hit me now, {name}. I'll only get better."],
		L["Thank you, {name}. I'll try to deserve every pebble."],
	},
	beacon = {
		L["A Beacon, for me? I'll shine where the hits land, {name}. Thank you."],
		L["Thank you, {name}. Every heal of yours has my address on it now."],
		L["{gift}! I'll lead, {name}, and your Light can follow."],
	},
	oathoflight = {
		L["An oath, sworn to me? Thank you, {name}. I'll try to be worth keeping."],
		L["Thank you, {name}. I'll stand in front; you keep your word."],
	},
	symbiosis = {
		L["Thank you, {name}. I'll take good care of your trick, and you of mine."],
		L["{gift}! We're a matched pair now, {name}. Let's not waste it."],
	},
	blisteringscales = {
		L["Your own scales, {name}? I'll wear them proudly. Thank you."],
		L["{gift}! Let them swing at me now, {name}. They'll regret it."],
	},
	spiritofthealpha = {
		L["Thank you, {name}. I'll lead the pack and keep their eyes on me."],
		L["{gift}! Let them all come for me now, {name}. I am the alpha."],
	},
	beaconoffaith = {
		L["Thank you, {name}. I'll try to be a light worth following."],
		L["{gift}! Two lights on me now, {name}. I will keep mine lit."],
	},
	symbioticrelationship = {
		L["Thank you, {name}. Whatever I mend in myself, I'll send your way."],
		L["{gift}! Bonded, then, {name}. I'll take good care of us both."],
	},
}

-- How often the two of you have traded this session (RP.Familiar): "again"
-- for the second or third time, "regular" for the fourth and on.
RP.HISTORY = {
	again = {
		L["We have to stop meeting like this, {name}. Actually, no. Here's another one."],
		L["Again, {name}? Splendid. I've been practising since last time."],
		L["You again, {name}? Another one for you, then. People will say we're friends."],
		L["Same face, same spell, {name}. I do love a tradition."],
		L["Another round, {name}? I'm keeping score, and we're both winning."],
		L["Ah, {name}! My favourite repeat customer. Another one, on the house."],
		L["Our paths keep crossing, {name}, and I keep having one of these for you."],
		L["Once more, {name}. Do stop me if you've heard this one."],
		L["I kept some aside, {name}, in case you came back. Good instinct, mine."],
		L["Back already, {name}? The day's improving. Here, same as last time."],
		L["Again, {name}? At this rate I'll learn your middle name. Have another."],
		L["Once is kindness, twice is a habit, {name}. I've never broken a habit yet."],
		L["An encore, {name}, for my most faithful audience."],
		L["One more of these, {name}, and we'll have to draw up a guild charter."],
		L["I'll remember your face now, {name}, and I'm terrible with faces. Here."],
		L["Us again, {name}. The world must be short of people to bless. Here."],
		L["Last time went so well, {name}, I've changed nothing."],
		L["Good to see someone I know, {name}. Rarer than you'd think. Have this."],
		L["Oh, it's you, {name}. Good. I hate giving these to strangers."],
	},
	regular = {
		L["{name}, at this point we should just share a reagent pouch."],
		L["Same time tomorrow, {name}? I'll bring {buff}. You bring you."],
		L["I've lost count of these, {name}, and I've decided that's a compliment."],
		L["Keep this up, {name}, and the bards will write a dull song about our favours."],
		L["I could do this one in my sleep by now, {name}. I may have."],
		L["The usual, {name}? Of course the usual."],
		L["We should have a secret handshake by now, {name}. Until then, this."],
		L["By now, {name}, I think we've built a small economy between us."],
		L["Old friends by now, {name}. Old acquaintances, at least, with this habit."],
		L["Let the record show: {name} and I, undefeated at being prepared."],
		L["My spellbook opens to your page on its own now, {name}."],
		L["If you stopped turning up, {name}, who would I give these to? The guards?"],
		L["We keep this up, {name}, and one of us owes the other a drink."],
		L["We're a local landmark now, {name}: the pair who bless each other. Here."],
		L["Regular as the tides, {name}, and twice as welcome. As is this."],
		L["I'd trust you with my last potion, {name}. For now, take this."],
		L["Next time we share a fire, {name}. This time, take this."],
		L["I'd miss this if it stopped, {name}. So let's not stop."],
		L["There's nobody I'd rather keep blessing, {name}."],
		L["You always turn up at the right moment, {name}, and I'm always ready. Here."],
	},
}

-- Where this is (RP.Place): "city" is resting, in a city or an inn; "wild" is
-- outdoors; "instance" is a dungeon or a raid; "battle" is a battleground or
-- an arena, where the lines keep to pride and say nothing of the other side.
-- A scenario is none of them. A people's own city has its own lines
-- (RP.RACE's "city"), said there in place of these.
RP.PLACE = {
	city = {
		L["Safe walls, warm beds, and now {buff}. You're spoiled, {name}."],
		L["The guards have it covered, {name}, but I like to be thorough."],
		L["Careful, {name}. Look this capable in town and folk will ask you favours."],
		L["Not a monster for miles, {name}. Still, take this. One never knows the cooking."],
		L["For the crowds, {name}. In town, they're the real danger."],
		L["Rest easy, {name}. I'll count that my good deed and go find a pint."],
		L["Even in town, {name}, a dragon has been known to drop in. Better safe."],
		L["Best do it in here, {name}. Out there, nobody stands still long enough."],
		L["Mind the pickpockets, {name}. This is the one thing on you they can't lift."],
		L["City rules, {name}: no blades drawn, no spells thrown. This one's allowed."],
		L["Nothing to fight here but stray cats, {name}. Take this anyway."],
		L["For the walk to the bank, {name}. It's always further than it looks."],
		L["Enjoy a warm hearth while you can, {name}, and take this for the road."],
		L["The watch has the walls, {name}. I'll see to you."],
		L["For the stairs, {name}. Whoever built this place never met a short way up."],
		L["Everything else in town has a price, {name}. This slipped past the merchants."],
		L["Buy nothing from anyone who calls you 'friend', {name}. Except me. It's free."],
	},
	wild = {
		L["Out here everything wants to eat you, {name}. Now it'll need a bigger fork."],
		L["No guards for miles, {name}, and the boars know it. Take this."],
		L["Nobody out here but us and the wildlife, {name}. With this, we're tougher."],
		L["If a bear asks, {name}, you were like this when I found you."],
		L["The wolves have been eyeing you, {name}. This should give them pause."],
		L["Wild country, {name}. Best not to meet it armed with good intentions alone."],
		L["Map, canteen, {buff}. Now you can get lost properly, {name}."],
		L["Camp's a long way off, {name}. Consider this a roof you can carry."],
		L["Out past the last farm, {name}, you're on your own. Nearly. Here."],
		L["Nearest inn's a day's walk, {name}; the nearest teeth, closer. Take this."],
		L["Two hills and a swamp to the next town, {name}. Here; the swamp has opinions."],
		L["Take this; camp carefully, {name}. Every nice clearing has an owner with claws."],
		L["Fresh air, open sky, {name}, and this. Enjoy it while nothing's chasing you."],
		L["Something's following you, {name}. Probably a boar. This is in case it isn't."],
		L["Take this and stay on the road, {name}. The road has guards. Some of the time."],
		L["Rain's coming, {name}, and so are the wolves. One of those I can help with."],
	},
	instance = {
		L["A villain in here rehearses a speech, {name}. Take this, then let's interrupt."],
		L["Whatever waits at the end of this place, {name}, this will make it regret it."],
		L["Nobody leaves here alive, they say, {name}. Take this; let's prove them wrong."],
		L["Our host had years to prepare, {name}. We have {buff}."],
		L["Nobody builds a dungeon with a back door, {name}. Take this instead."],
		L["Dark halls, old traps, worse tempers. At least you're ready, {name}."],
		L["Better I hand you this now, {name}, than a eulogy later."],
		L["There's treasure in here, {name}, and something large sat on it. This first."],
		L["If a door slams shut behind us, {name}, that's tradition. Take this first."],
		L["Take this, {name}, and mind the patrols. They walk the same loop and resent it."],
		L["Whoever built this place spent it all on skulls, {name}. Here's a little light."],
		L["The last lot through here were never seen again, {name}. They lacked this."],
		L["Take this, {name}; check the ceiling. In places like this, something drops in."],
		L["Take this, {name}. If we meet a talking skull, let me do the talking."],
		L["Here, {name}. If the walls start whispering, don't answer. It encourages them."],
		L["Touch nothing that glows, pull nothing that clicks, {name}. Wear this."],
		L["Take this and stick together in here, {name}. Echoes carry, and so do grudges."],
	},
	battle = {
		L["Glory, honour or a bet, {name}: whatever we're fighting over, take this."],
		L["Win or lose, {name}, nobody will say you went in unprepared."],
		L["I'd rather not be carried out, {name}, and nor would you. Take this."],
		L["Honour's on the line, {name}, and so are we. Here's something for both."],
		L["Take this and stay with the group, {name}. Lone heroes make short songs."],
		L["Our banner looks better with you under it, {name}, and blessed. Stand tall."],
		L["Take this, {name}. Keep your head down and your colours up."],
		L["Hold the line with this, {name}. The songs are about the ones who stood."],
		L["Take this and come back in one piece, {name}. That's all I ask."],
		L["Drums are for courage, {name}. This is for everything else."],
		L["Some fight for glory, {name}. I fight for whoever's beside me, and bless them."],
		L["Take this, {name}. Fight for the banner, come back for the singing. It's awful."],
	},
}

-- The hour on the realm's clock (RP.Hour): "morning" from five until eleven,
-- "night" from ten at night until five. Anybody's; a people whose hour it is
-- has its own lines as well (RP.RACE's "night" and "morning").
RP.TIME = {
	morning = {
		L["Early bird, {name}? Here's something better than a worm."],
		L["Good morning, {name}. Consider this your first cup of something strong."],
		L["Early start, {name}. The day hasn't gone wrong yet, and this should keep it so."],
		L["Not even lunch yet, {name}, and you're already better prepared than I am."],
		L["Morning, {name}. The monsters are still yawning. Take this before they stop."],
		L["A fresh day and a fresh {buff}, {name}. Let's not waste either."],
		L["Up with the sun, {name}? Show-off. Here; the sun doesn't get one."],
		L["Rise and shine, {name}. This is the shine; breakfast can wait."],
		L["Everything's golden and nobody's shouted yet, {name}. Add this to it."],
		L["Too early for heroics, {name}? Nonsense. Here; heroics go best before lunch."],
		L["The birds are singing, {name}. They haven't seen what's out there. Take this."],
		L["First good deed of the day, {name}. It's all downhill from here."],
		L["Still yawning, {name}? This works faster than tea."],
		L["Early, {name}. The dawn patrol thinks we're mad, handing out blessings now."],
	},
	night = {
		L["Out this late, {name}? The night is hungrier than the day. Take this."],
		L["Past bedtime, {name}. The sensible folk are asleep, so you get this."],
		L["Can't sleep either, {name}? Then let me be useful. Here."],
		L["Mind the dark, {name}, and take this. Not everything out there is as friendly."],
		L["It's late, {name}. This should keep you going till the sun remembers us."],
		L["Only the owls and us awake, {name}, and the owls get no {buff}."],
		L["The inns have locked up, {name}. This is the only thing still being served."],
		L["It's the hour for ghost stories, {name}. Take this, in case one is true."],
		L["Candles low, stars high, {name}. A good hour for small kindnesses."],
		L["Quiet hour, {name}. Every creak sounds like an ambush. This helps with that."],
		L["This late, {name}, even the guards talk to themselves. I'd rather bless you."],
		L["This is the hour things climb out of graves, {name}. Take this; walk briskly."],
		L["Tomorrow you'll wonder why you stayed up, {name}. This is one good reason."],
	},
}

-- The class of the person being helped (RP.Target): "sameclass" when it is
-- the speaker's own, or their class token otherwise. Gentle, and never at
-- their expense: the joke is on the help, the speaker or the world. Two of the
-- same class hear RP.SAME for that class, and these "sameclass" lines when it
-- has none.
RP.TARGET = {
	sameclass = {
		L["Takes one to know one, {name}. Takes one to do it properly, too."],
		L["From one of our trade to another, {name}. No need to check my work."],
		L["Professional courtesy, {name}. We don't charge each other."],
		L["Two of a kind, {name}. We could write the manual. This is chapter one."],
		L["Don't look so surprised, {name}. Same trainer, I expect. Same blessing too."],
		L["I'd critique your technique, {name}, but mine looks the same. Here."],
		L["Don't tell the others, {name}: ours is the finest calling. Proof: this."],
		L["Look at us, {name}. Two experts, making this look easy. It isn't, is it?"],
		L["Between colleagues, {name}: I don't know how half of it works. This half, I do."],
		L["We walked the same road to get here, {name}. Take this for the next stretch."],
		L["If anyone asks, {name}, we trained each other. Starting with this."],
		L["Calling to calling, {name}. We should compare notes. Here's mine."],
		L["Colleague, {name}. We look after our own."],
		L["Good to see the old craft in steady hands, {name}. Steadier with this."],
	},
	WARRIOR = {
		L["I'd shout some encouragement, {name}, but you do that far better. Here instead."],
		L["Charge in as usual, {name}. I'll simply feel better about it now."],
		L["For the one who goes in first, {name}. Somebody has to, and it's never me."],
		L["You take the hits so the rest of us don't, {name}. It's the least I can do."],
		L["Take this, {name}, and charge. I'll be right behind you."],
		L["For the one who fixes every problem by hitting it, {name}. It usually works."],
		L["I'd shake your hand, {name}, but both are holding something sharp. Take this."],
		L["A little help for a lot of armour, {name}. I hope it fits under there."],
		L["You'll charge something enormous soon, {name}. I'm just helping it lose."],
	},
	PALADIN = {
		L["Save your Light for later, {name}. This one's from me."],
		L["You bless everyone else all day, {name}. Here's one going the other way."],
		L["The Light already favours you, {name}. Here's a little more of it."],
		L["Even the Light's own champion needs a hand now and then, {name}."],
		L["I'd ask for a blessing back, {name}, but then we'd be here all day."],
		L["For the one who carries a hammer and a conscience, {name}. Heavy load."],
		L["Don't thank the Light for this one, {name}. This was me."],
		L["No need to kneel, {name}. I know it's a habit. Take this standing."],
	},
	HUNTER = {
		L["One for you, {name}, and a pat on the head for your companion."],
		L["You watch everyone's back from range, {name}. I've got yours."],
		L["Hunter's Mark for them, {buff} for you, {name}. Much nicer."],
		L["Take this and aim true, {name}. If it charges anyway, run to the rest of us."],
		L["Keen eye, steady hand, {name}. Here's something for the long hunt."],
		L["Nothing for the pet this time, {name}. It's already had three of my sandwiches."],
		L["I'd have brought arrows, {name}, but I never know which kind you like."],
		L["You can track anything, {name}, but you never saw this one coming."],
	},
	ROGUE = {
		L["Quick hands, quiet feet, {name}. Here's luck to go with them."],
		L["Quick, {name}, before you vanish again."],
		L["Poison on the blades, {buff} on you. Very thorough, {name}."],
		L["I'd slip it in your pocket, {name}, but you'd notice. You always notice."],
		L["For the one who opens every locked box, {name}. This one comes unlocked."],
		L["Nobody sees you coming, {name}. Now it's even worse news when they do."],
		L["Take this, {name}. Very discreet. It even walks quietly."],
		L["I'd have wrapped it, {name}, but you'd only pick the knot."],
		L["Keep this one, {name}. You don't even have to steal it."],
	},
	PRIEST = {
		L["For once, {name}, somebody's looking after the priest."],
		L["Save your prayers for the rest of us, {name}. This one's already answered."],
		L["Light or Shadow, {name}, I don't ask which. This suits both."],
		L["Sit down after the next fight, {name}. That's an order, from a patient. Here."],
		L["You keep us all standing, {name}. Here's a little of it coming back."],
		L["You've knelt beside all of us, {name}. Stand tall a minute, and take this."],
		L["Something that needed no prayer, {name}. You've said plenty of those today."],
	},
	DEATHKNIGHT = {
		L["No voice in your head comes with this one, {name}. Refreshing, isn't it?"],
		L["The Ebon Blade asks no favours, {name}. I'm giving one anyway."],
		L["A little warmth, {name}. I know you don't feel the cold. It's the thought."],
		L["You came back from the dead, {name}. The least I can do is help you stay back."],
		L["Runes, plague and frost, {name}. Take this too; it completes the set."],
		L["A skeletal horse and a sword that talks back, {name}. Here's something normal."],
		L["No need to drag me over on a chain, {name}. I was coming anyway. With this."],
		L["Welcome back to the land of the living, {name}. Its general direction. Here."],
	},
	SHAMAN = {
		L["The elements look after you, {name}, but they don't make house calls."],
		L["Tell the spirits I said hello, {name}, and showed them this."],
		L["Plant a totem in my honour, {name}, for this. A small one. I'm modest."],
		L["Earth, fire, water, air and me, {name}. Admittedly the least of the five."],
		L["Totems up already, {name}? Then this goes with them."],
		L["The wind would have brought you this, {name}, but it's flighty. I'm reliable."],
		L["You speak for the land, {name}. I hope this makes it speak kindly of me."],
		L["The spirits said you'd earned this, {name}. I didn't ask; they volunteered."],
	},
	MAGE = {
		L["A gift for a mage, {name}. Hard to find one you can't conjure."],
		L["You solve most problems with sheep, {name}. This covers the rest."],
		L["You could teleport out of any trouble, {name}. This is for the trouble first."],
		L["For the clever one, {name}. Please don't thank me by making me a sheep."],
		L["Blink wherever you like, {name}. This comes too."],
		L["Stand a little back from the fire you're about to start, {name}. Here."],
		L["You keep us all fed and watered, {name}. Your turn to be looked after."],
		L["Portal fees are steep, {name}. Call this a down payment on my next one."],
	},
	WARLOCK = {
		L["Entirely demon-free, {name}. I checked."],
		L["Your imp may be jealous, {name}. Tell it there's plenty to go round."],
		L["No contract, no fine print, {name}. Just a gift."],
		L["For the one who hands out healthstones, {name}. Nobody ever thanks you."],
		L["Here, {name}. Summon the rest of us later and we'll call it even."],
		L["Your voidwalker can stop hovering, {name}. I mean well."],
		L["Your felhunter eats magic, {name}. Keep it off this one; it's for you."],
		L["For the one who reads what nobody else dares, {name}."],
		L["Carrying a bag of souls all day, {name}? Your shoulders must need this."],
	},
	MONK = {
		L["Roll wherever you like, {name}. This rolls with you."],
		L["Brew first or fight first, {name}? Either way, take this."],
		L["Inner peace for you, {name}, and outer peace too, as long as this lasts."],
		L["Chi flows better with a little help, {name}. Or so a monk once told me."],
		L["Kick, flip, roll, {name}. I'll just stand here and do this bit."],
		L["Teach me to flip without spilling my drink, {name}, and we're even."],
		L["Tea, meditation and this, {name}. The three pillars of a good day."],
	},
	DRUID = {
		L["Tell the bear this is for them too, {name}."],
		L["Hold still, {name}. I've never once managed to catch you as a cheetah."],
		L["Nature looks after you already, {name}. Today she sent me to help."],
		L["Whatever shape you're in next, {name}, this goes with you."],
		L["For the forest's friend, {name}. Give my regards to the trees."],
		L["Cenarion work is never done, {name}. Here's a little help."],
		L["I'd give it to the cat, {name}, but the cat would pretend not to care."],
		L["Take this, {name}. Say hello to your moonkin form; it always looks so startled."],
	},
	DEMONHUNTER = {
		L["You were not prepared, {name}. Now you are."],
		L["You hunt what hunts the rest of us, {name}. You've earned a small kindness."],
		L["You gave up so much to fight the Legion, {name}. Here's a little back."],
		L["For the one who leaps first, {name}. Do land somewhere friendly."],
		L["Fel and fury, {name}, and now a little kindness. It'll balance out."],
		L["I'd ask if you saw this coming, {name}, but you see everything."],
		L["You can see souls, {name}. Mine's the one being generous."],
		L["Illidan never let anyone help him, {name}. You're wiser than that."],
		L["A demon inside and a Legion outside, {name}. Here's one thing on your side."],
	},
	EVOKER = {
		L["For you, {name}. Please don't breathe on it."],
		L["A little help for a dragon, {name}. I'll be telling my grandchildren."],
		L["You slept through whole ages, {name}. Here's something to catch you up."],
		L["Take to the skies after this, {name}. I'll wave from down here."],
		L["A dragon on our side, {name}. I've never felt safer being generous."],
		L["A gift for a dragon, {name}. Normally folk bring gold and hope to leave again."],
		L["For the one who could fly me to the next town, {name}. Not asking. Hinting."],
		L["I've met a few dragons, {name}. You're the first I didn't run from. Here."],
		L["For the world's youngest ancient, {name}."],
	},
}

-- The same class meeting itself, by that class (UnitClass's second return),
-- in place of RP.TARGET's "sameclass" lines: two mages have a joke two of
-- anything else do not.
RP.SAME = {
	MAGE = {
		L["{buff} for a mage, {name}. Like lending a library a book."],
		L["Mage to mage, {name}: I won't ask you for water if you won't. Take this."],
		L["Two mages, {name}. We can portal anywhere and still be late. Take this."],
		L["A mage for a mage, {name}. Our old masters would approve."],
		L["A mage enchanting a mage, {name}. We'll both pretend we needed it."],
		L["We'd never admit which spells we still read off the page, {name}. Not this one."],
		L["One mage is a scholar, {name}. Two is an argument. Here's my opening point."],
		L["We both know this spell by heart, {name}. Humour me."],
		L["A little extra for you, {name}. Try not to spend it all on one fireball."],
	},
	PRIEST = {
		L["Priest to priest, {name}: who blesses the blessers? Today, me."],
		L["Between us, {name}, we'll pretend the warriors listen. Take this."],
		L["A priest looking after a priest, {name}. It feels almost forbidden."],
		L["Two priests, {name}. Twice the praying, half the panic. Here's my share."],
		L["If it all goes wrong, {name}, we two are the last ones standing. Take this."],
		L["Rest your prayers a while, {name}. Mine can keep watch."],
		L["I'd preach to you, {name}, but you've heard it. You've probably given it. Here."],
		L["Same vows and same sore knees, {name}. Here's something for yours."],
		L["If one of us falls, {name}, the other knows the words. Take this; let's not."],
	},
	DRUID = {
		L["Two druids, {name}. The Cenarion Circle would call this a quorum. Take this."],
		L["Druid to druid, {name}: bear or cat, you'll have this, and leaves in your hair."],
		L["From one shapeshifter to another, {name}: this one fits every shape."],
		L["No handshake, {name}. Two druids, neither the right shape. Take this instead."],
		L["Between us, {name}, we've a shape for every problem, and this for the rest."],
		L["Fellow druid, {name}? The trees told me you were coming, so I had this ready."],
		L["Take this, {name}. If you see me as a cat later, pretend you don't know me."],
	},
	PALADIN = {
		L["Paladin to paladin, {name}: heavy hammer, light heart, and this blessing."],
		L["A blessing for a paladin, {name}. Now we're both insufferably radiant."],
		L["Two paladins, {name}. Somewhere, a priest is relieved. Take this."],
		L["One of us should be humble about this, {name}. Neither of us will be."],
		L["Same oath, different polish, {name}. Yours is shinier. Take this to match."],
		L["Between us, {name}, we could light a cathedral. This lights you, for a start."],
		L["Two suits of plate, {name}. Nobody hears us sneak up. Take this anyway."],
		L["Your libram and mine agree on this one, {name}. Rare, that."],
	},
	WARLOCK = {
		L["Warlock to warlock, {name}: take this, and keep your imp away from mine."],
		L["Fellow warlock, {name}? Then you'll know this one's harmless."],
		L["Two warlocks, {name}. Let's not compare soul shards in public. Take this."],
		L["Between us, {name}, the demons do all the work. This bit I do myself."],
		L["Another warlock, {name}. Let's be polite; I've seen what you summon. Here."],
		L["A spell from one warlock to another, {name}. Check it for curses. I would."],
		L["Fellow warlock, {name}. The only one who won't ask where this came from."],
		L["Two warlocks, one kind deed, {name}. The Burning Legion must be livid."],
		L["I'd summon you a drink, {name}, but you know how summoning goes. Have this."],
	},
	WARRIOR = {
		L["Two warriors, {name}. Somewhere, a healer just sighed. Take this."],
		L["Warrior to warrior, {name}: first into the fight buys the drinks. I'm buying."],
		L["Shout for shout, {name}. We'll deafen the whole place together."],
		L["No plan, {name}? Perfect. Take this; we'll get along."],
		L["Warriors, {name}: the only folk who think shouting is a spell. We're right."],
		L["Warrior to warrior, {name}: take this. Shield up, temper hot."],
		L["You know this one, {name}. You've probably shouted it at me already."],
		L["Our trainer would be proud, {name}. He'd shout it, but he'd be proud."],
		L["Fellow warrior? Then you know the blacksmith's name too, {name}. Here."],
	},
	DEATHKNIGHT = {
		L["We both served the Scourge, {name}. I won't ask what you did. Just take this."],
		L["Two death knights, {name}. We've died twice between us. Take this; stop there."],
		L["Between us, {name}, we can drop the echoing voice. Just take this."],
		L["Mograine would approve of this, {name}. Grimly. He does everything grimly."],
		L["Two horns and one winter, {name}. Mine sounds today; yours can have tomorrow."],
		L["The living keep their distance from us, {name}. I won't. Here."],
		L["We both broke free at Light's Hope, {name}. Every gift since is our own choice."],
		L["Do you still dream, {name}? I only ask our own kind. Take this either way."],
		L["Take this and walk with me after dark, {name}. Our eyes are lantern enough."],
	},
	MONK = {
		L["Fellow monk, {name}? Take this; we'll spar later and both pretend we held back."],
		L["Two monks and one teapot, {name}. Whoever pours is the humbler, so I'll pour."],
		L["Compare masters, {name}? Mine was the hardest. Everyone's was. Here."],
		L["Take this, {name}. Meditate with me later. If one of us snores, the other did."],
		L["Monk to monk, {name}: I won't tell you to breathe. I'll just give you this."],
		L["Two monks, {name}. Xuen sees a contest, Yu'lon a lesson. I see a friend. Here."],
		L["Why is every monastery on a mountaintop, {name}? Take this for the climb."],
		L["Take this, {name}; do the forms with me at dawn. Two monks in step is music."],
		L["Strangers ask you for wisdom, {name}? I give them this, and tell them to eat."],
	},
	EVOKER = {
		L["Some followed Sarkareth into the dark, {name}. We chose the sky, and this."],
		L["Shall I cast this in Draconic, {name}? The mortals will think we're arguing."],
		L["Not even the Aspects knew what to make of us, {name}. I do. Here."],
		L["Do you hold a spell a moment too long, {name}, to feel it gather? I just did."],
		L["Our people are still choosing their customs, {name}. I'd like this one kept."],
		L["Valdrakken was built for grown dragons, {name}. Take this; we'll feel taller."],
		L["Our magic hums when two of us stand close, {name}. Listen. That's this one."],
		L["Scalecommanders drilled us both, {name}. Shouts still straighten my back. Here."],
		L["Whichever side you took, {name}, we were kin before there were sides. Here."],
	},
	SHAMAN = {
		L["Heard the earth grumble just now, {name}? That was it handing you this."],
		L["Race you to the next town as wolves, {name}? Take this first. No lightning."],
		L["My ancestors and yours have met by now, {name}. They'd want you to have this."],
		About("skyfury", L["Two shamans, one sky, {name}. I asked first, so this storm is mine to give."]),
		L["Folk stare when we talk to rocks, {name}. Let them. The rocks gave you this."],
		About("skyfury", L["Between two shamans, {name}, a storm is just a conversation. Here's my half."]),
		L["The elements could go quiet any day, {name}. Today they answered: this."],
		L["Ever tried to stop listening, {name}? I did. Everything got louder. Here."],
		About("skyfury", L["People want storms stopped or started, {name}. I ask the sky; it gave you this."]),
	},
}

-- A spell given to a class it does little for, by the spell's buff key and
-- then the class helped (UnitClass's second return): Arcane Intellect fills
-- mana, and a warrior or a rogue has none. Heard as part of RP.TARGET's pool
-- for that class, so whoever is helped gets no more of the draw than before,
-- and only while the buff is manaOnly on this client: on Mists the intellect
-- key is Arcane Brilliance, whose crit a warrior has every use for.
-- The joke is on the spell or on the one casting it, never on the one who has
-- no use for it.
RP.ONTO = {
	intellect = {
		WARRIOR = {
			L["No mana to fill, {name}. It'll just stand about being clever, like me."],
			L["My spell on a warrior, {name}. Call it a small experiment."],
			L["I only know the one spell for friends, {name}. Rage or mana, you're getting it."],
			L["Your rage doesn't need this, {name}, but I'd feel rude walking past you."],
			L["No mana to speak of, {name}. Think of it as tactics."],
			L["A clever warrior, {name}. The ogres won't know what to do with you."],
			L["Intellect for a warrior, {name}. Charge smarter, not harder."],
		},
		ROGUE = {
			L["No mana, I know, {name}. A sharp mind never hurt a sharp blade."],
			L["It's meant for mana, {name}. You'll find a use. Rogues always find a use."],
			L["Not your kind of magic, {name}. Call it a very clever lockpick."],
			L["Clever enough to pick a better pocket, {name}. Not mine, please."],
			L["Brains for your blades, {name}. Use them to plan the getaway."],
			L["You've no mana, {name}, but you've schemes. This feeds the schemes."],
		},
	},
}

-- A people's own city, for its "city" lines, by the ids the client's maps
-- name it with: Undercity is 1458 on WoW Forever's world (as on Classic's) and
-- 90 on Retail's. A people with no city lines needs none.
RP.HOME = {
	forsaken = { [1458] = true, [90] = true },
}

-- The five lines beta.9 put in the box, frozen: a box saved with them is
-- still the untouched set however the pools above are rewritten, and the load
-- repair (RP.Repair) turns it into the examples as they read now. Nothing
-- here is ever said; these only recognise. Per people: its first thanks,
-- asked and offer; per side: the same three; then the general lines. A
-- people with none (the Haranir) saved its side's three and the general
-- thanks and offer; any other saved its three, its side's offer and the
-- general group line.
--
-- And `reworded`: example lines rewritten since boxes were saved with them,
-- each as it reads now and then as it read before, for RP.BEFORE below.
RP.LEGACY = {
	race = {
		dwarf = {
			L["Thank ye kindly, {name}! First round's on me when we're back at the forge."],
			L["Aye, {name}, ye only had to ask. Hold still now!"],
			L["Here, {name}, a wee somethin' to keep ye on yer feet."],
		},
		human = {
			L["My thanks, {name}. Allow me to return the kindness."],
			L["Of course, {name}. Stand fast a moment."],
			L["The road ahead is long, {name}. Take this with you."],
		},
		nightelf = {
			L["Ishnu-alah, {name}. Your kindness is returned."],
			L["Gladly, {name}. Be still, and let the moonlight find you."],
			L["Elune-adore, {name}. Walk softly beneath the stars."],
		},
		voidelf = {
			L["The shadows remember kindness, {name}. So do I."],
			L["As you wish, {name}. The shadows answer kindly today."],
			L["A touch of shadow for you, {name}. Quite safe. Mostly."],
		},
		gnome = {
			L["Thanks, {name}! Kindness received, catalogued and returned!"],
			L["Request received, {name}! Processing... done!"],
			L["Hold still, {name}, this is perfectly safe. Probably!"],
		},
		draenei = {
			L["The Light rewards kindness, {name}, and so shall I."],
			L["Of course, {name}. May the Naaru guide your steps."],
			L["The Light is with you, {name}. Go in peace."],
		},
		worgen = {
			L["Much obliged, {name}. Gilneas never forgets a kindness."],
			L["Certainly, {name}. Hold still, I don't bite. Much."],
			L["Stay off the moors after dark, {name}. Take this."],
		},
		orc = {
			L["Throm-ka, {name}! Honour is repaid."],
			L["Dabu, {name}. It is done."],
			L["Lok'tar ogar, {name}! Take this into battle."],
		},
		forsaken = {
			L["Thank you, {name}. It would warm my heart, if it still beat."],
			L["Certainly, {name}. Try not to die. It's overrated."],
			L["Stay among the living a little longer, {name}."],
		},
		tauren = {
			L["The Earth Mother sees your kindness, {name}. I return it."],
			L["Of course, {name}. Stand tall and be at peace."],
			L["Walk with the Earth Mother, {name}."],
		},
		troll = {
			L["Ya be too kind, {name}! Dis one be from me."],
			L["Sure ting, {name}. Hold still now."],
			L["Da loa be watchin' over ya, {name}."],
		},
		bloodelf = {
			L["Such courtesy does you credit, {name}. Anar'alah belore."],
			L["Naturally, {name}. Only the finest for you."],
			L["Anar'alah belore, {name}. May the sun guide you."],
		},
		nightborne = {
			L["Your generosity is noted, {name}. Suramar remembers its friends."],
			L["Of course, {name}. A little arcane polish, just for you."],
			L["Take this, {name}. Arcane gifts are wasted on the idle."],
		},
		goblin = {
			L["A favour for a favour, {name}! Pleasure doing business."],
			L["You got it, {name}! Time is money, friend!"],
			L["This one's on the house, {name}. Don't tell the Trade Prince."],
		},
		vulpera = {
			L["Thank you, {name}! The caravan always repays a kindness."],
			L["Of course, {name}! Shake the sand out and hold still."],
			L["Every traveller needs something for the road, {name}."],
		},
		pandaren = {
			L["A kindness returned is a kindness doubled, {name}."],
			L["Of course, {name}. Patience, and it is done."],
			L["Take this, {name}. And perhaps a cup of tea afterward?"],
		},
		dracthyr = {
			L["Your kindness is noted, {name}. Dragons do not forget."],
			L["Very well, {name}. Stand still, I would hate to singe you."],
			L["Take this, {name}. Even a dragon needs allies."],
		},
	},
	side = {
		Alliance = {
			L["Thank you, {name}. The Alliance looks after its own."],
			L["Of course, {name}. Allies help each other."],
			L["For the Alliance, {name}! Stay strong out there."],
		},
		Horde = {
			L["Strength and honour, {name}. Your kindness is repaid."],
			L["Consider it done, {name}. For the Horde."],
			L["For the Horde, {name}! Go with strength."],
		},
		Neutral = {
			L["Thank you, {name}. Good hearts are found everywhere."],
			L["Gladly, {name}, whatever banner you fly."],
			L["Friends can come from any side, {name}."],
		},
	},
	general = {
		thanks = L["One good turn deserves another, {name}."],
		offer = L["Safe travels, {name}. Take some {buff} with you."],
		group = L["Everyone ready? You are now, {name}."],
	},
	-- The second rewording, after 1.7.x: every example line that was only local
	-- colour now speaks to the spell just cast, as it reads now and then as
	-- it read before. Kept apart from `reworded` because a box saved
	-- between the two holds `reworded`'s new lines with these lines' old ones
	-- (RP.BETWEEN); RP.BEFORE follows both, this list first. Listed before
	-- `reworded` so that, where a translation reads alike for both, the
	-- English key read last is the older one.
	reworded2 = {
		{ L["Off ye go, {name}, with a wee blessin' from me. Steady as the mountain."],
			L["Off ye go, {name}, steady as the mountain."] },
		{ L["There, {name}, that'll see ye through. Stand behind me. Aye, I know. Crouch."],
			L["Stand behind me, {name}. Aye, I know. Crouch a bit."] },
		{ L["Right, {name}: ye get this, I take the front, and we argue about loot after."],
			L["Right, {name}: I take the front, ye take the loot, and we argue after."] },
		{ L["Here, {name}. If I sing after this, the fight's gone well. Or very badly."],
			L["If I start singin', {name}, the fight's gone well. Or very badly."] },
		{ L["Fair winds and following seas, {name}, and this to carry you along."],
			L["Fair winds and following seas, {name}."] },
		{ L["Arathor's children stand together, {name}, and share what strength they have."],
			L["Arathor's children stand together, {name}."] },
		{ L["There, {name}. Humans have always won by outnumbering things, and by sharing."],
			L["Keep close, {name}. Humans have always won by outnumbering things."] },
		{ L["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."],
			L["Stay in formation, {name}. We haven't got one, but stay in it anyway."] },
		{ L["Here, {name}. I'll draw up a plan too, and we can all ignore it together."],
			L["I'll draw up a plan, {name}, and then we can all ignore it together."] },
		{ L["Elune-adore, {name}. Her light goes with you. Walk softly; trees sleep lightly."],
			L["Elune-adore, {name}. Walk softly; the trees are light sleepers."] },
		{ L["Ishnu-alah, {name}. Elune keeps her children close, and so do I."],
			L["Ishnu-alah, {name}. Elune keeps her children close."] },
		{ L["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."],
			L["Quick one, {name}? By kaldorei reckoning we'll be done before we start."] },
		{ L["That's from the one you can't see, {name}. Not a mistake; that's the plan."],
			L["I'll be the one you can't see, {name}. That's not a mistake; that's the plan."] },
		{ L["Elune watches the whole party, {name}. I just pass her light along."],
			L["Elune watches the whole party, {name}. I'm just the one who waves at her."] },
		{ L["The moon's up, {name}; here's her blessing. For a kaldorei, it's mid-morning."],
			L["The moon's up, {name}. For a kaldorei, this is the middle of the morning."] },
		{ L["Morning, {name}. My people slept through these; this will help us both adapt."],
			L["Morning, {name}. My people slept through these for millennia. I'm adapting."] },
		{ L["Walk carefully in the dark places, {name}. This will light a little of them."],
			L["Walk carefully in the dark places, {name}."] },
		{ L["Stay close, {name}, and take this. The whispers are much quieter in company."],
			L["Stay close, {name}. The whispers are much quieter in company."] },
		{ L["There, {name}. If the shadows start giving orders, ignore them. I usually do."],
			L["If the shadows start giving orders, {name}, ignore them. I usually do."] },
		{ L["Here, {name}. Keep an eye on my shadow. It wanders off when there's a fight."],
			L["Keep an eye on my shadow, {name}. It wanders off when there's a fight."] },
		{ L["Night suits the ren'dorei, {name}. We match the decor. Here's a little of it."],
			L["Night suits the ren'dorei, {name}. We match the decor."] },
		{ L["For Gnomeregan, {name}! Here, eye to eye. Always nice to give at eye level."],
			L["For Gnomeregan, {name}! Always nice to talk to somebody at eye level."] },
		{ L["I've run the numbers, {name}: with this on you, we win. I rounded up."],
			L["I've run the numbers, {name}: with you here, we win. I rounded up."] },
		{ L["There, {name}. If I shout 'duck', don't look for a duck. Last time went badly."],
			L["If I shout 'duck', {name}, don't look for a duck. That went badly last time."] },
		{ L["Morning, {name}! Up since three. The toaster needed an engine; you needed this."],
			L["Morning, {name}! Up since three. The toaster needed a new engine."] },
		{ L["There, {name}. I lost a world once; I'm keeping hold of this party."],
			L["Stay near, {name}. I lost a world once; I'm keeping hold of this party."] },
		{ L["Millennia on the run, {name}. Sharing the Light with friends is nicer."],
			L["Twenty-five thousand years on the run, {name}. Walking with friends is nicer."] },
		{ L["The naaru would call sharing Light a fellowship, {name}. I call it good luck."],
			L["The naaru would call this a fellowship, {name}. I call it good luck."] },
		{ L["Keep your wits about you, {name}, and this too. Something is always hunting."],
			L["Keep your wits about you, {name}. Something is always hunting."] },
		{ L["The curse binds us, {name}; Gilneas binds us tighter. Here, from one of yours."],
			L["The curse binds us, {name}, but Gilneas binds us tighter."] },
		{ L["Pack rules, {name}: nobody wanders off, everyone gets one, no talk of fleas."],
			L["Pack rules, {name}: nobody wanders off, and nobody mentions the fleas."] },
		{ L["A pack again, {name}, someone to look after. I hadn't known how I'd missed it."],
			L["A pack again, {name}. I hadn't known how much I'd missed one."] },
		{ L["Take this, {name}. I smell trouble first; it's the curse's one perk."],
			L["I'll catch the scent of trouble first, {name}. It's the one perk of the curse."] },
		{ L["Night again, {name}: my best and my worst. Giving you this is the best part."],
			L["Night again, {name}. I'm at my best and my worst. This is the best part."] },
		{ L["Morning, {name}. The rug by the fire was warm, but I got up to give you this."],
			L["Morning, {name}. I'd have been up sooner, but the rug by the fire was so warm."] },
		{ L["Blood and thunder, {name}! Take my strength and go earn your glory."],
			L["Blood and thunder, {name}! Go and earn your glory."] },
		{ L["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."],
			L["Throm-ka, {name}! The blood of the clans runs strong in you."] },
		{ L["The plan, {name}: you take this, we hit it. Questions? No? Good plan."],
			L["The plan, {name}: we hit it. Questions? No? Good plan."] },
		{ L["A true warband, {name}: loud, angry, blessed, and on the same side for once."],
			L["A true warband, {name}. Loud, angry, and all on the same side for once."] },
		{ L["Stay with the warband, {name}. Strength in numbers, in axes, and in this."],
			L["Stay with the warband, {name}. Strength in numbers. And in axes."] },
		{ L["Take this; stay alive, {name}. Undercity's housing list is already very long."],
			L["Stay alive, {name}. Undercity's housing list is already very long."] },
		{ L["That's for you, {name}. If I fall down, give it a minute. Old habit."],
			L["If I fall down, {name}, give it a minute. Old habit."] },
		{ L["Here, {name}. I'll take the front. What's the worst that could happen? Again?"],
			L["I'll take the front, {name}. What's the worst that could happen? Again?"] },
		{ L["The dead keep terrible hours, {name}. Nice to have someone to give this to."],
			L["The dead keep terrible hours, {name}. Nice to have company for once."] },
		{ L["Morning, {name}? I've been up all night, and all of last decade. Have this."],
			L["Morning already, {name}? I've been up all night. And all of last decade."] },
		{ L["Take this, {name}, and walk with the Earth Mother. You can't get lost."],
			L["Walk with the Earth Mother, {name}. She's everywhere, so you can't get lost."] },
		{ L["May An'she light your path, {name}, and this go with you."],
			L["May An'she light your path, {name}."] },
		{ L["The Earth Mother watches over us both, {name}. Today I'll help her."],
			L["The Earth Mother watches over us both, {name}."] },
		{ L["Take this, {name}, and get behind me. There's room for the whole party."],
			L["Get behind me, {name}. There's room back there for the whole party."] },
		{ L["The herd moves together, {name}, blessed. Mind my hooves; the herd has learned."],
			L["The herd moves together, {name}. Mind my hooves; the herd has learned to."] },
		{ L["An'she rises, {name}, and so do we, with this. Slower, in my case."],
			L["An'she rises, {name}, and so do we. Slower, in my case."] },
		{ L["Mu'sha keeps the night watch, {name}. I'll keep an eye on you too. Here."],
			L["Mu'sha keeps the night watch, {name}. I'll tell her to keep an eye on you."] },
		{ L["Stay close, {name}. Trolls regenerate; da rest of ya get this instead."],
			L["Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful."] },
		{ L["We go in together, {name}, blessed, and come out together. That's the plan."],
			L["We go in together, {name}, we come out together. That's the plan, mon."] },
		{ L["Shorel'aran, {name}. Fight with elegance, and with this."],
			L["Shorel'aran, {name}. Fight with elegance."] },
		{ L["The Sunwell shines for us both, {name}. Let me share its light."],
			L["The Sunwell shines for us both, {name}."] },
		{ L["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."],
			L["Do keep pace, {name}. We have a reputation for arriving beautifully."] },
		{ L["Stand where the light is good, {name}. With this on you, we'll look splendid."],
			L["Stand where the light is good, {name}. If we must fight, we'll look splendid."] },
		{ L["A party at last, {name}. I did dress for one, and I brought gifts."],
			L["A party at last, {name}. I did dress for one."] },
		{ L["The sun has risen, {name}, and so have I. We coordinate. Here's its light."],
			L["The sun has risen, {name}, and so have I. We coordinate."] },
		{ L["Suramar's children shine together again, {name}. Let me add to your glow."],
			L["Suramar's children shine together again, {name}."] },
		{ L["An expedition, {name}! In Suramar this blessing needed six permits."],
			L["An expedition, {name}! In Suramar this needed six permits and a masquerade."] },
		{ L["The dome kept us safe, {name}. Now one another must. Gladly; here."],
			L["The dome kept us safe, {name}. Now we must make do with one another. Gladly."] },
		{ L["Night at last, {name}. Add this glow and some lanterns: nearly Suramar."],
			L["Night at last, {name}. Add a few thousand lanterns and it's nearly Suramar."] },
		{ L["Daylight, {name}. Ten thousand years under a dome, and it startles me. Here."],
			L["Daylight, {name}. Ten thousand years under a dome, and it still startles me."] },
		{ L["Nobody dies on my contract, {name}. Here's insurance. The paperwork's awful."],
			L["Nobody dies on my contract, {name}. The paperwork's a nightmare."] },
		{ L["We split the take even, {name}. This is your share. I did the maths. Trust me."],
			L["We split the take even, {name}. I'll do the maths. Trust me."] },
		{ L["A fellow wanderer! The caravan is never far, {name}, nor its gifts."],
			L["A fellow wanderer! The caravan is never far, {name}."] },
		{ L["Caravan rules, {name}: stick together, share water and this. Never the alpaca."],
			L["Caravan rules, {name}: stay together, share the water, nobody sells the alpaca."] },
		{ L["Anything shiny in there, {name}, I saw it first. This shiny bit is yours."],
			L["Anything shiny in there, {name}, I saw it first. Caravan law."] },
		{ L["We vulpera travel by night, {name}. Cool sand, sleepy scorpids, and this."],
			L["We vulpera travel by night, {name}. Cool sand, sleepy scorpids."] },
		{ L["Balance in all things, {name}. Take this, and go with a light heart."],
			L["Balance in all things, {name}. Now go with a light heart."] },
		{ L["We must share a brew when the road allows, {name}! For now, share this."],
			L["We must share a brew when the road allows, {name}!"] },
		{ L["A gift, a fight, then a meal, {name}. That is the correct order."],
			L["A fight, then a meal, {name}. That is the correct order. Never the reverse."] },
		{ L["Stay together, {name}, like dumplings in a steamer. Warm now, and ready."],
			L["Stay together, {name}, like dumplings in a steamer. Warm, and ready."] },
		{ L["We move as one, {name}, and now blessed as one. Slowly, perhaps."],
			L["We move as one, {name}. Slowly, perhaps, but as one."] },
		{ L["Past my first nap, {name}, before my second. Take this while I'm awake."],
			L["Past my first nap, {name}, and before my second. Quickly, while I'm awake."] },
		{ L["The Forbidden Reach is far behind us, {name}. What we learned there, I share."],
			L["The Forbidden Reach feels far behind us now, {name}."] },
		{ L["Take this, {name}. Then tell me when to breathe fire. And when not to."],
			L["Tell me when to breathe fire, {name}. And, please, when not to."] },
		{ L["I woke in a cave of strangers, {name}. Now I give gifts to company. Better."],
			L["I woke in a cave full of strangers, {name}. This is far better company."] },
		{ L["Neltharion made us to fight alone, {name}. We improved on him. Here."],
			L["Neltharion made us to fight alone, {name}. We have improved on him."] },
		{ L["Thank you, {name}. Hagar sent me to see the goddess's work. You're her best."],
			L["Hagar sent me to see the goddess's work, {name}. You're some of her best."] },
		{ L["Two haranir out in the world, {name}. The elders would fret. I'll help instead."],
			L["Two haranir out in the world, {name}. No wonder the elders are up in arms."] },
		{ L["We once mastered every beast on our mountain, {name}. With this, these won't."],
			L["We once mastered every beast on our mountain, {name}. These won't take long."] },
		{ L["Word from Harandar, {name}: the haranir join the fight. This is my part."],
			L["Word from Harandar, {name}: the haranir are ready to join the fight."] },
		{ L["It is good to see one of our own, {name}. This is how we greet them."],
			L["It is good to see one of our own, {name}."] },
		{ L["Thank you, {name}. Stormwind has a statue for every hero. I'll put in a word."],
			L["Stormwind has a statue for every hero, {name}. I'm putting in a word for yours."] },
		{ L["Onward, {name}, and take this. The Alliance is with you."],
			L["Onward, {name}. The Alliance is with you."] },
		{ L["Together we stand, {name}, and share. For the Alliance!"],
			L["Together we stand, {name}. For the Alliance!"] },
		{ L["Right, {name}: take this, shields up, and nobody charges before the plan does."],
			L["Right, {name}: shields up, heads down, and nobody charges before the plan does."] },
		{ L["The finest company the Alliance ever fielded, {name}. Best equipped, too, now."],
			L["The finest company the Alliance ever fielded, {name}. Or at least the nearest."] },
		{ L["Go with honour, {name}, and with this. Victory awaits."],
			L["Go with honour, {name}. Victory awaits."] },
		{ L["Take this, {name}; do something worth a song. Loud songs. The Horde likes loud."],
			L["Go and do something worth a song, {name}. Loud songs. The Horde likes loud."] },
		{ L["Walk tall, {name}. The Horde made room for those the world turned away. Here."],
			L["Walk tall, {name}. The Horde always made room for those the world turned away."] },
		{ L["Our strength is each other, {name}. Here's some of mine. For the Horde!"],
			L["Our strength is each other, {name}. For the Horde!"] },
		{ L["Forward, {name}, and take this. The Horde advances together. Retreats... never."],
			L["Forward, {name}. The Horde advances together. Retreats... never, officially."] },
		{ L["Together we're a war band, {name}. Apart, we're just loud. Take this."],
			L["Together we're a war band, {name}. Apart, we're just loud."] },
		{ L["Friends can come from any side, {name}. Or from none, like me. Here."],
			L["Friends can come from any side, {name}. Or, like me, from none in particular."] },
		{ L["Side by side, {name}, whatever comes. Take this."],
			L["Side by side, {name}, whatever comes."] },
		{ L["No flag over this party, {name}, just us, and this. That's plenty."],
			L["No flag over this party, {name}, just us. That's plenty."] },
		{ L["One day we'll pick sides, {name}. Today we share this and pick fights together."],
			L["One day we'll pick sides, {name}. Today we pick fights, together."] },
		{ L["Your stance says long day, {name}. Monks notice. Take this."],
			L["Your stance says you've had a long day, {name}. Monks notice these things."] },
		{ L["We have to stop meeting like this, {name}. Actually, no. Here's another one."],
			L["We have to stop meeting like this, {name}. Actually, no, we don't."] },
		{ L["A villain in here rehearses a speech, {name}. Take this, then let's interrupt."],
			L["Somewhere in here a villain is rehearsing a speech, {name}. Let's interrupt."] },
	},
	-- The review of the lines after 1.6.4: the trolls' examples, written
	-- more plainly, and a goblin's group line. Then the race voices: Magni
	-- is the living king of Ironforge in this world, not a diamond.
	reworded = {
		{ L["Ya too kind, {name}! This one's from me."],
			L["Ya be too kind, {name}! Dis one be from me."] },
		{ L["Death's gonna be real disappointed, {name}. Thanks, mon."],
			L["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] },
		{ L["Sure thing, {name}. Hold still; mojo hates a movin' target."],
			L["Sure ting, {name}. Hold still; da mojo don't like a movin' target."] },
		{ L["No trouble, {name}. Da loa like ya."],
			L["No worries, {name}. Da loa got ya covered."] },
		{ L["Stay away from da voodoo, {name}. Except this one. This one's fine."],
			L["Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine."] },
		{ L["Da loa watch over ya, {name}. They're real nosy that way."],
			L["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] },
		{ L["Stay sharp, {name}. Take this with ya."],
			L["Stay sharp out dere, {name}. Take dis wit' ya."] },
		{ L["Here, {name}. Walk like ya own the jungle. I do."],
			L["Take dis, {name}. Walk like ya own da jungle. I do."] },
		{ L["We look after our own, {name}. Always, mon."],
			L["Hey, {name}! Always good to see family, mon."] },
		{ L["Crew's got style, {name}. Now it's got mojo too."],
			L["Dis crew got style, {name}. Now it got mojo too."] },
		{ L["We go in together, {name}, we come out together. That's the plan, mon."],
			L["We go in together, {name}, we come out together. Dat be da whole plan, mon."] },
		{ L["Night's the best time for mojo, {name}. Nobody sees where it's from."],
			L["Night be da best time for mojo, {name}. Nobody see where it come from."] },
		{ L["We split the take even, {name}. I'll do the maths. Trust me."],
			L["We split the loot even, {name}. I'll do the maths. Trust me."] },
		{ L["Magni'd melt down his crown fer a friend, {name}. This is the cheaper option."],
			L["Magni turned to diamond fer the cause, {name}. This is the cheaper option."] },
	},

}

-- And what the examples' translations read before they were reworded: the
-- 1.6.6 pass "Translations read for fluency" changed lines that are examples
-- (Ishnu-alah spelled in Hangul for the night elves, the dwarves' and trolls'
-- lines in most languages), and a box saved by an earlier release holds them
-- as they read then, in the language it was filled in. Per language (esES
-- answers esMX), each English key with the lines it was translated as, never
-- said: RP.Active reads a line of a box that is one of these as the line it
-- is today. A translation of an example edited from now on needs its old
-- text here too: python tools/legacy_lines.py --check says which are
-- missing, --lua prints the table.
RP.LEGACY_TRANSLATED = {
	deDE = {
		["A gift freely given, {name}. The naaru hum a little louder. Returned."] = { "Freimütig gegeben, {name}. Die Naaru summen etwas lauter. Erwidert." },
		["Blood and thunder, {name}! Take my strength and go earn your glory."] = { "Blut und Donner, {name}! Nimm meine Stärke und verdien dir deinen Ruhm." },
		["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] = { "Bwonsamdi sein jetzt echt enttäuscht, {name}. Danke, Mann." },
		["Da loa be watchin' over ya, {name}."] = { "Die Loa, die wachen über Euch, {name}." },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "Die Loa wachen über Euch, {name}. Die sein echt neugierig." },
		["Forward, {name}, and take this. The Horde advances together. Retreats... never."] = { "Vorwärts, {name}, und nimm das. Die Horde rückt gemeinsam vor. Rückzug... nie." },
		["Go with honour, {name}, and with this. Victory awaits."] = { "Geh mit Ehre, {name}, und mit dem hier. Der Sieg wartet." },
		["Night be da best time for mojo, {name}. Nobody see where it come from."] = { "Nacht sein die beste Zeit für Mojo, {name}. Keiner sieht, woher's kommt." },
		["No worries, {name}. Da loa got ya covered."] = { "Keine Sorge, {name}. Die Loa sein bei Euch." },
		["Nobody dies on my contract, {name}. Here's insurance. The paperwork's awful."] = { "Niemand stirbt in meinem Vertrag, {name}. Hier die Versicherung. Der Papierkram ist furchtbar." },
		["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."] = { "Ein schnelles, {name}? Dann nehmt das gleich. Nach Kaldorei-Zeit sind wir schon fertig." },
		["Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine."] = { "Haltet Euch vom Voodoo fern, {name}. ...Außer von dem hier. Das sein gut." },
		["Stay close, {name}, and take this. The whispers are much quieter in company."] = { "Bleibt nah, {name}, und nehmt das. Die Flüstern sind in Gesellschaft viel leiser." },
		["Stay close, {name}. Trolls regenerate; da rest of ya get this instead."] = { "Bleib nah, {name}. Trolle regenerieren; der Rest von euch kriegt stattdessen das." },
		["Stay with the warband, {name}. Strength in numbers, in axes, and in this."] = { "Bleib bei der Kriegsschar, {name}. Stärke liegt in der Zahl, in Äxten und hierin." },
		["Stone and hammer keep ye, cousin {name}!"] = { "Stein und Hammer schütz' Euch, {name}, Kind des Berges!" },
		["Take this, {name}, and walk with the Earth Mother. You can't get lost."] = { "Nehmt das, {name}, und geht mit der Erdmutter. Verirren könnt Ihr Euch nicht." },
		["Take this, {name}. The Earth Mother would scold me if I walked past."] = { "Nehmt das, {name}. Die Erdmutter würde schimpfen, ging ich vorbei." },
		["That's from the one you can't see, {name}. Not a mistake; that's the plan."] = { "Das kommt von der, die Ihr nicht seht, {name}. Kein Versehen; das ist der Plan." },
		["The Earth Mother saw your kindness, {name}. She nudged me. Quite hard."] = { "Die Erdmutter sah Eure Güte, {name}. Sie hat mich angestupst. Ziemlich fest." },
		["The Earth Mother watches over us both, {name}. Today I'll help her."] = { "Die Erdmutter wacht über uns beide, {name}. Heute helfe ich ihr." },
		["The dead keep terrible hours, {name}. Nice to have someone to give this to."] = { "Die Toten halten furchtbare Zeiten, {name}. Schön, jemanden zu haben, dem man das geben kann." },
		["The plan, {name}: you take this, we hit it. Questions? No? Good plan."] = { "Der Plan, {name}: Du nimmst das, wir hauen drauf. Fragen? Nein? Guter Plan." },
		["There, {name}. If I shout 'duck', don't look for a duck. Last time went badly."] = { "So, {name}. Rufe ich 'runter', sucht nicht nach unten. Das ging letztes Mal schief." },
		["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."] = { "Throm-ka, {name}! Das Blut der Clans fließt stark in dir. Jetzt noch stärker." },
		["We go in together, {name}, we come out together. Dat be da whole plan, mon."] = { "Zusammen rein, {name}, zusammen raus. Das sein der ganze Plan, Mann." },
	},
	esES = {
		["A gift with no favour owed? The court would faint. Thank you, {name}."] = { "¿Un regalo sin deber favores? La corte se desmayaría. Gracias, {name}." },
		["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] = { "Bwonsamdi se va a llevar un buen chasco, {name}. Gracia', mon." },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "Lo' loa velan por ti, {name}. Son mu' fisgones, mon." },
		["Da loa watch over ya, {name}. They're real nosy that way."] = { "Lo' loa te cuidan, {name}. Son bien curioso'." },
		["Death's gonna be real disappointed, {name}. Thanks, mon."] = { "La muerte se va a llevar un buen chasco, {name}. Gracia', mon." },
		["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."] = { "Sigue el paso, {name}; ya estás bendecido. Somos famosos por llegar con estilo." },
		["Here, {name}, a wee somethin' to keep ye on yer feet."] = { "Aquí tienes, {name}, algo pa' que no flaquees." },
		["Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me."] = { "Toma, {name}, un detallito pa' que no flaquees. Chiquito, como yo." },
		["Here, {name}. Ale's for after; this is for before."] = { "Toma, {name}. La cerveza, pa' después; esto, pa' antes." },
		["Keep your wits about you, {name}, and this too. Something is always hunting."] = { "Mantente atento, {name}, y lleva esto también. Siempre hay algo cazando." },
		["Mornin', {name}! Too early for ale. Almost. Have this first."] = { "¡Buenos días, {name}! Temprano pa' la cerveza. Casi. Toma esto antes." },
		["Morning, {name}? I've been up all night, and all of last decade. Have this."] = { "¿Ya es de día, {name}? He estado despierto toda la noche, y toda la última década. Toma esto." },
		["Night be da best time for mojo, {name}. Nobody see where it come from."] = { "La noche e' la mejor hora pa'l mojo, {name}. Nadie ve de dónde sale." },
		["Night suits the ren'dorei, {name}. We match the decor. Here's a little of it."] = { "La noche le sienta bien a los ren'dorei, {name}. Pegamos con la decoración. Toma un poco." },
		["No trouble, {name}. Da loa like ya."] = { "Sin problema, {name}. Lo' loa te quieren." },
		["Past my first nap, {name}, before my second. Take this while I'm awake."] = { "Después de mi primera siesta, {name}, antes de la segunda. Toma esto mientras estoy despierto." },
		["Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine."] = { "Aléjate del vudú, {name}. ...Menos de este vudú. Este tá bien." },
		["Stay away from da voodoo, {name}. Except this one. This one's fine."] = { "Aléjate del vudú, {name}. Meno' de este. Este está bien." },
		["Stay close, {name}. Trolls regenerate; da rest of ya get this instead."] = { "No te alejes, {name}. Los trols regeneramos; los demás os lleváis esto en su lugar." },
		["Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful."] = { "No te alejes, {name}. Un trol se regenera; lo' demás, cuidadito." },
		["Stay together, {name}, like dumplings in a steamer. Warm now, and ready."] = { "Seguid juntos, {name}, como dumplings en la vaporera. Calientes ya, y listos." },
		["Sure thing, {name}. Hold still; mojo hates a movin' target."] = { "Seguro, {name}. No te mueva': el mojo odia lo que se mueve." },
		["Sure ting, {name}. Hold still now."] = { "Claro que sí, {name}. No te mueva' ahora." },
		["Sure ting, {name}. Hold still; da mojo don't like a movin' target."] = { "Claro, {name}. No te mueva': el mojo odia los blancos móviles." },
		["Take this, {name}. A grummle would sell it to you for a luckydo."] = { "Toma, {name}. Un grummel te lo vendería por un amuleto de la suerte." },
		["That's from the one you can't see, {name}. Not a mistake; that's the plan."] = { "Esto es de la que no ves, {name}. No es un error; es el plan." },
		["There, {name}. If I shout 'duck', don't look for a duck. Last time went badly."] = { "Listo, {name}. Si grito '¡agachaos!', no busques nada en el suelo. La última vez salió mal." },
		["We go in together, {name}, we come out together. Dat be da whole plan, mon."] = { "Entramo' juntos, {name}, salimo' juntos. Ese e' to' el plan, mon." },
		["We go in together, {name}, we come out together. That's the plan, mon."] = { "Entramo' junto', {name}, y salimo' junto'. Ese e' el plan, mon." },
		["We look after our own, {name}. Always, mon."] = { "Cuidamo' de los nuestro', {name}. Siempre, mon." },
		["Ya be too kind, {name}! Dis one be from me."] = { "¡Ere' mu' amable, {name}! Esta va de mi parte." },
		["Ya look like somebody who appreciate quality, {name}. Here: quality."] = { "Parece' alguien que aprecia la calidad, {name}. Toma: calidad." },
		["Ya too kind, {name}! This one's from me."] = { "¡Qué amable ere', {name}! Esto va de mi parte." },
		["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."] = { "Ya estás listo, {name}. Mantén la formación. No tenemos, pero mantenla." },
	},
	frFR = {
		["A gift with no strings, {name}. I don't even have a faction to tie them to."] = { "Un cadeau sans attaches, {name}. Je n'ai même pas de faction où m'attacher." },
		["A party at last, {name}. I did dress for one, and I brought gifts."] = { "Enfin un groupe, {name}. Je m'étais habillé pour l'occasion, et j'ai apporté des cadeaux." },
		["Among orcs, {name}, making you stronger is how we say we like you."] = { "Chez les orcs, {name}, vous rendre plus fort, c'est dire qu'on vous aime bien." },
		["Ask a dwarf fer help, {name}, and ye'll get it. Loudly."] = { "Demandez d'l'aide à un nain, {name} : vous l'aurez. Et vous l'entendrez." },
		["Aw, {name}. I'd invoice you, but I'm feeling sentimental. It'll pass."] = { "Oh, {name}. J'vous facturerais bien, mais je suis d'humeur sentimentale. Ça passera." },
		["Aye, {name}, ye only had to ask. Hold still now!"] = { "Pour sûr, {name}, suffisait d'demander. Bougez plus !" },
		["Aye, {name}, ye only had to ask. Hold still now, like a good anvil."] = { "Pour sûr, {name}, suffisait d'demander. Bougez plus, comme une bonne enclume." },
		["Bless ye, {name}! I'd hug ye, but ye'd be needin' a healer after."] = { "Merci, {name} ! Une accolade ? Non, z'auriez besoin d'un soigneur après." },
		["Blood and thunder, {name}! Take my strength and go earn your glory."] = { "Sang et tonnerre, {name} ! Prends ma force et va gagner ta gloire." },
		["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] = { "Bwonsamdi, il va être bien déçu, {name}. Merci, l'ami." },
		["Crew's got style, {name}. Now it's got mojo too."] = { "L'équipe a du style, {name}. Et maint'nant, du mojo." },
		["Da loa be watchin' over ya, {name}."] = { "Les loa, ils veillent sur vous, {name}." },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "Les loa, ils veillent sur vous, {name}. Des vrais fouineurs, ceux-là." },
		["Deal, {name}! I'll put it on your tab. Kidding!"] = { "Marché conclu, {name} ! Je le mets sur votre ardoise. J'rigole !" },
		["Dis crew got style, {name}. Now it got mojo too."] = { "C'groupe a du style, {name}. Et maint'nant, du mojo." },
		["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."] = { "Suivez le rythme, {name} ; vous êtes béni maintenant. Nous sommes connus pour nos belles entrées." },
		["Early bird gets the gold, {name}! Here's a freebie. Don't tell the other birds."] = { "L'or appartient à ceux qui se lèvent tôt, {name} ! Un cadeau. Le dites pas aux autres lève-tôt." },
		["Elune watches the whole party, {name}. I just pass her light along."] = { "Elune veille sur tout le groupe, {name}. Je ne fais que transmettre sa lumière." },
		["For the Alliance, {name}! Stay strong out there. Stronger, now."] = { "Pour l'Alliance, {name} ! Restez fort là-dehors. Plus fort, désormais." },
		["Forward, {name}, and take this. The Horde advances together. Retreats... never."] = { "En avant, {name}, et prends ceci. La Horde avance ensemble. La retraite... jamais." },
		["Go with honour, {name}, and with this. Victory awaits."] = { "Va avec honneur, {name}, et avec ceci. La victoire t'attend." },
		["Here, {name}, a wee somethin' to keep ye on yer feet."] = { "Tenez, {name}, un p'tit quelque chose pour vous garder d'aplomb." },
		["Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me."] = { "Tenez, {name}, un p'tit quelque chose pour vous garder d'aplomb. P'tit, comme moi." },
		["Here, {name}. If anything explodes near you today, that was unrelated."] = { "Tenez, {name}. Si quelque chose explose près de vous aujourd'hui, j'y suis pour rien." },
		["Here, {name}. Walk like ya own the jungle. I do."] = { "Tenez, {name}. Marchez comme si la jungle était à vous. Moi, c'est l'cas." },
		["Hey, {name}! Always good to see family, mon."] = { "Hé, {name} ! C'est toujours bon d'voir la famille, ça." },
		["I woke in a cave of strangers, {name}. Now I give gifts to company. Better."] = { "Je me suis éveillé dans une grotte pleine d'inconnus, {name}. Maintenant, j'offre des cadeaux à des amis." },
		["If I start singin', {name}, the fight's gone well. Or very badly."] = { "Si j'me mets à chanter, {name}, c'est qu'le combat s'passe bien. Ou très mal." },
		["Kind of you, {name}. We sin'dorei never turn down free magic. Ask anyone."] = { "Merci, {name}. Nous, sin'dorei, ne refusons jamais la magie gratuite. Notoirement." },
		["Mornin', {name}! Too early for ale. Almost. Have this first."] = { "B'jour, {name} ! Trop tôt pour une bière. Presque. Prenez d'abord ça." },
		["Morning, {name}. The rug by the fire was warm, but I got up to give you this."] = { "Bonjour, {name}. Le tapis près du feu était chaud, mais je me suis levé pour vous donner ceci." },
		["Much obliged, {name}. Ye've a friend in the mountain now."] = { "Mille mercis, {name}. Z'avez un ami dans la montagne, maint'nant." },
		["Night be da best time for mojo, {name}. Nobody see where it come from."] = { "La nuit, c'est l'meilleur moment pour l'mojo, {name}. Personne voit d'où il vient." },
		["Night suits the ren'dorei, {name}. We match the decor. Here's a little of it."] = { "La nuit sied aux Ren'dorei, {name}. On s'accorde au décor. En voici un peu pour vous." },
		["Night's the best time for mojo, {name}. Nobody sees where it's from."] = { "La nuit, c'est l'meilleur moment pour l'mojo, {name}. Personne voit d'où il vient." },
		["No trouble, {name}. Da loa like ya."] = { "Pas d'souci, {name}. Les loa vous aiment bien." },
		["No worries, {name}. Da loa got ya covered."] = { "Pas d'souci, {name}. Les loa, ils vous couvrent." },
		["Nobody dies on my contract, {name}. The paperwork's a nightmare."] = { "Personne meurt sous mon contrat, {name}. La paperasse, c'est l'enfer." },
		["Past my first nap, {name}, before my second. Take this while I'm awake."] = { "Après ma première sieste, {name}, avant la deuxième. Prenez ceci tant que je suis réveillé." },
		["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."] = { "Une rapide, {name} ? Alors prenez ceci tout de suite. Pour un Kaldorei, c'est déjà fini." },
		["Right, {name}: I take the front, ye take the loot, and we argue after."] = { "Bon, {name} : j'prends l'avant, vous prenez l'butin, et on s'dispute après." },
		["Say no more, {name}. Stone and steel, here it comes."] = { "Pas un mot d'plus, {name}. Par la pierre et l'acier, ça vient !" },
		["Stand behind me, {name}. Aye, I know. Crouch a bit."] = { "Derrière moi, {name}. Oui, j'sais. Baissez-vous un peu." },
		["Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine."] = { "Restez loin du vaudou, {name}. ...Sauf c'vaudou-là. Lui, il est bien." },
		["Stay close, {name}. A haranir needs something to guard, and today it's you."] = { "Restez près de moi, {name}. Un Haranir a besoin de quelque chose à garder, et aujourd'hui, c'est vous." },
		["Stay close, {name}. Trolls regenerate; da rest of ya get this instead."] = { "Reste près, {name}. Les trolls s'régénèrent ; vous autres, vous aurez ça à la place." },
		["Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful."] = { "Restez près d'moi, {name}. Les trolls, ça régénère ; vous autres, faites attention." },
		["Stay out of the Plaguelands if you can, {name}. Go well armed if you can't."] = { "Évitez les Maleterres si vous le pouvez, {name}. Sinon, partez bien armé." },
		["Stay sharp out dere, {name}. Take dis wit' ya."] = { "Faites gaffe dehors, {name}. Prenez ça avec vous." },
		["Stay with the warband, {name}. Strength in numbers, in axes, and in this."] = { "Reste avec la bande, {name}. La force est dans le nombre, dans les haches, et dans ceci." },
		["Stone and hammer keep ye, cousin {name}!"] = { "Pierre et marteau vous gardent, cousin {name} !" },
		["Sure thing, {name}. Hold still; mojo hates a movin' target."] = { "Bien sûr, {name}. Bougez plus ; le mojo déteste les cibles qui bougent." },
		["Sure ting, {name}. Hold still now."] = { "Bien sûr, {name}. Bougez plus, là." },
		["Sure ting, {name}. Hold still; da mojo don't like a movin' target."] = { "Bien sûr, {name}. Bougez plus, là ; le mojo, il aime pas les cibles qui bougent." },
		["Take dis, {name}. Walk like ya own da jungle. I do."] = { "Prenez ça, {name}. Marchez comme si la jungle était à vous. Moi, c'est l'cas." },
		["Take this, {name}, and walk with the Earth Mother. You can't get lost."] = { "Prenez ceci, {name}, et marchez avec la Terre-mère. Impossible de vous perdre." },
		["Thank you, {name}. Hagar sent me to see the goddess's work. You're her best."] = { "Merci, {name}. Hagar m'envoie contempler l'œuvre de la déesse. Vous en êtes un des plus beaux." },
		["Thanks, mon! Da spirits smile on ya, {name}."] = { "Merci, l'ami ! Les esprits, ils vous sourient, {name}." },
		["Thanks, {name}! I checked it for fine print. There wasn't any. Weird!"] = { "Merci, {name} ! J'ai cherché les petites lignes. Y en avait pas. Bizarre !" },
		["That's from the one you can't see, {name}. Not a mistake; that's the plan."] = { "Ceci vient de celle que vous ne voyez pas, {name}. Pas une erreur : c'est le plan." },
		["The Earth Mother watches over us both, {name}. Today I'll help her."] = { "La Terre-mère veille sur nous deux, {name}. Aujourd'hui, je l'aide." },
		["The Light is with you, {name}. Go in peace, or at least go prepared."] = { "La Lumière est avec vous, {name}. Allez en paix, ou au moins bien préparé." },
		["The moon's up, {name}; here's her blessing. For a kaldorei, it's mid-morning."] = { "La lune est levée, {name}, alors voici sa bénédiction. Pour un Kaldorei, c'est le milieu de la matinée." },
		["The plan, {name}: you take this, we hit it. Questions? No? Good plan."] = { "Le plan, {name} : tu prends ceci, on cogne. Des questions ? Non ? Bon plan." },
		["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."] = { "Throm-ka, {name} ! Le sang des clans coule fort en toi. Plus fort maintenant." },
		["Two haranir out in the world, {name}. The elders would fret. I'll help instead."] = { "Deux haranirs dans le monde, {name}. Les anciens s'inquiéteraient. Moi, j'aide." },
		["We go in together, {name}, we come out together. Dat be da whole plan, mon."] = { "On entre ensemble, {name}, on sort ensemble. C'est tout l'plan, l'ami." },
		["We go in together, {name}, we come out together. That's the plan, mon."] = { "On entre ensemble, {name}, on sort ensemble. C'est ça, l'plan, l'ami." },
		["Word from Harandar, {name}: the haranir join the fight. This is my part."] = { "Nouvelles d'Harandar, {name} : les haranirs rejoignent le combat. Voici ma part." },
		["Ya be too kind, {name}! Dis one be from me."] = { "Trop gentil, {name} ! Et çui-là, il vient d'moi." },
		["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."] = { "Vous m'avez donné du bon mojo, {name}. Maint'nant, vous en r'cevez, extra épicé." },
		["Ya look like somebody who appreciate quality, {name}. Here: quality."] = { "Vous avez l'air d'aimer la qualité, {name}. Tenez : d'la qualité." },
		["Ya too kind, {name}! This one's from me."] = { "Trop gentil, {name} ! Çui-là, il vient d'moi." },
		["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."] = { "Vous voilà prêt, {name}. Restez en formation. On n'en a pas, mais restez-y." },
	},
	itIT = {
		["A little something from the Telogrus Rift, {name}. It's cleaner than it sounds."] = { "Un pensierino dalla Faglia di Telogrus, {name}. È più pulito di quanto sembri." },
		["A party at last, {name}. I did dress for one, and I brought gifts."] = { "Finalmente un gruppo, {name}. Mi ero vestito apposta, e ho portato regali." },
		["A true warband, {name}: loud, angry, blessed, and on the same side for once."] = { "Una vera banda da guerra, {name}: rumorosa, furiosa, benedetta e, per una volta, dalla stessa parte." },
		["Anything for a fellow entrepreneur, {name}!"] = { "Tutto per un collega imprenditore, {name}!" },
		["Bless ye, {name}! I'd hug ye, but ye'd be needin' a healer after."] = { "Evviva, {name}! Ti abbraccerei, ma poi ti servirebbe un guaritore.", "Benedetto te, {name}! Ti abbraccerei, ma poi ti servirebbe un guaritore." },
		["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] = { "Bwonsamdi ce resta malissimo, {name}. Grazie, cumpà." },
		["Crew's got style, {name}. Now it's got mojo too."] = { "Stu gruppo tene stile, {name}. E mo' pure 'o mojo." },
		["Da loa be watchin' over ya, {name}."] = { "'E loa te guardano 'e spalle, {name}." },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "'E loa te guardano 'e spalle, {name}. So' curiosi assaje." },
		["Da loa watch over ya, {name}. They're real nosy that way."] = { "'E loa te tengono d'uocchio, {name}. So' curiuse assaje." },
		["Death's gonna be real disappointed, {name}. Thanks, mon."] = { "'A morte ce resta proprio male, {name}. Grazie, cumpà." },
		["Dis crew got style, {name}. Now it got mojo too."] = { "Sta compagnia tene stile, {name}. Mo' tene pure 'o mojo." },
		["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."] = { "Tieni il passo, {name}; ora sei benedetto. Siamo noti per arrivare con stile." },
		["Here, {name}. Walk like ya own the jungle. I do."] = { "Piglia, {name}. Cammina comm'a padrone d''a giungla. Io 'o faccio." },
		["Hey, {name}! Always good to see family, mon."] = { "Uè, {name}! Fa sempre piacere vedé 'a famiglia, cumpà." },
		["I woke in a cave of strangers, {name}. Now I give gifts to company. Better."] = { "Mi sono svegliato in una grotta di estranei, {name}. Ora faccio doni ai compagni. Meglio." },
		["Ley lines run under all of Azeroth, {name}. Today a little runs your way."] = { "Le linee arcane scorrono sotto tutta Azeroth, {name}. Oggi un filo arriva fino a te." },
		["Morning, {name}. The rug by the fire was warm, but I got up to give you this."] = { "Buongiorno, {name}. Il tappeto vicino al fuoco era caldo, ma mi sono alzato per darti questo." },
		["Morning, {name}? I've been up all night, and all of last decade. Have this."] = { "Già mattina, {name}? Sono stato sveglio tutta la notte, e tutto l'ultimo decennio. Prendi questo." },
		["Night be da best time for mojo, {name}. Nobody see where it come from."] = { "'A notte è l'ora d''o mojo, {name}. Nisciuno vede da dove vene." },
		["Night's the best time for mojo, {name}. Nobody sees where it's from."] = { "'A notte è 'o mumento meglio p''o mojo, {name}. Nisciuno vede 'a do' vene." },
		["No trouble, {name}. Da loa like ya."] = { "Nisciun problema, {name}. 'E loa te vonno bene." },
		["No worries, {name}. Da loa got ya covered."] = { "Nun te preoccupà, {name}. Ce pensano 'e loa." },
		["Past my first nap, {name}, before my second. Take this while I'm awake."] = { "Dopo il primo pisolino, {name}, prima del secondo. Prendi questo finché sono sveglio." },
		["Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine."] = { "Statte luntano d''o voodoo, {name}. ...Tranne chisto. Chisto va bbuono." },
		["Stay away from da voodoo, {name}. Except this one. This one's fine."] = { "Statte luntano d''o voodoo, {name}. Chisto no: chisto è bbuono." },
		["Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful."] = { "Stamme vicino, {name}. 'E troll se rigenerano; vuje no, quindi occhio." },
		["Stay sharp out dere, {name}. Take dis wit' ya."] = { "Occhi aperti llà fore, {name}. Pigliate chisto." },
		["Stay sharp, {name}. Take this with ya."] = { "Uocchie aperte, {name}. Portate chisto." },
		["Sure thing, {name}. Hold still; mojo hates a movin' target."] = { "Va bbuono, {name}. Nun te movere: 'o mojo odia chi se move." },
		["Sure ting, {name}. Hold still now."] = { "Sicuro, {name}. Mo' nun te movere." },
		["Sure ting, {name}. Hold still; da mojo don't like a movin' target."] = { "Sicuro, {name}. Nun te movere: 'o mojo nun ama 'e bersagli mobili." },
		["Take dis, {name}. Walk like ya own da jungle. I do."] = { "Piglia, {name}. Cammina da padrone d''a giungla. Comme a me." },
		["Take it, {name}, I've a spare. I've three spares of everything."] = { "Prendi, {name}, ho il ricambio. Ho tre ricambi di tutto." },
		["Take this, {name}. A grummle would sell it to you for a luckydo."] = { "Prendi, {name}. Un grummle te lo venderebbe in cambio di un portafortuna." },
		["Take this, {name}. I smell trouble first; it's the curse's one perk."] = { "Prendi questo, {name}. Fiuto i guai per primo; l'unico vantaggio della maledizione." },
		["Take this; stay alive, {name}. Undercity's housing list is already very long."] = { "Prendi questo; resta vivo, {name}. La lista d'attesa per un alloggio a Sepulcride è già lunghissima." },
		["Thanks, mon! Da spirits smile on ya, {name}."] = { "Grazie assaje, cumpà! 'E spiriti te sorrideno, {name}." },
		["That's from the one you can't see, {name}. Not a mistake; that's the plan."] = { "Questo viene da quella che non vedi, {name}. Non è un errore; è il piano." },
		["We go in together, {name}, we come out together. Dat be da whole plan, mon."] = { "Trasimmo insieme, {name}, e ascimmo insieme. Chisto è tutto 'o piano, cumpà." },
		["We go in together, {name}, we come out together. That's the plan, mon."] = { "Trasimmo 'nzieme, {name}, e ascimmo 'nzieme. Chisto è 'o piano, cumpà." },
		["We look after our own, {name}. Always, mon."] = { "Nuje penzammo a 'e nuoste, {name}. Sempe, cumpà." },
		["We once mastered every beast on our mountain, {name}. With this, these won't."] = { "Un tempo abbiamo domato ogni bestia della nostra montagna, {name}. Con questo, queste non reggeranno." },
		["Ya be too kind, {name}! Dis one be from me."] = { "Si' troppo gentile, {name}! Chisto t'o dong' io." },
		["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."] = { "M'hai dato buon mojo, {name}. Mo' te lo torno, cu 'o peperoncino." },
		["Ya look like somebody who appreciate quality, {name}. Here: quality."] = { "Tieni 'a faccia 'e chi apprezza 'a qualità, {name}. Ecco: qualità." },
		["Ya too kind, {name}! This one's from me."] = { "Si' troppo gentile, {name}! Chisto è da parte mia." },
		["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."] = { "Sei pronto, {name}. Resta in formazione. Non ne abbiamo una, ma restaci." },
	},
	koKR = {
		["A little something from the Telogrus Rift, {name}. It's cleaner than it sounds."] = { "텔로그루스 균열에서 온 작은 선물이에요, {name}. 생각보다 깨끗해요." },
		["An'she rises, {name}, and so do we, with this. Slower, in my case."] = { "안셰가 떠오르네, {name}. 우리도 이걸 품고 일어나지. 난 좀 느리지만." },
		["Anar'alah belore, {name}. May the sun guide you, and light your good side."] = { "Anar'alah belore, {name}. 태양이 그대를 인도하고, 잘 나온 쪽을 비추기를." },
		["Anar'alah belore, {name}. May the sun guide you."] = { "Anar'alah belore, {name}. 태양이 그대를 인도하기를." },
		["Archenon poros, {name}! The children of Argus look after one another."] = { "Archenon poros, {name}! 아르거스의 자손은 서로를 돌보지요." },
		["Archenon poros, {name}. Your gift is returned."] = { "Archenon poros, {name}. 받은 선물을 돌려드립니다." },
		["Dabu, {name}. It is done."] = { "Dabu, {name}. 다 됐다." },
		["Elune-adore, {name}. Her light goes with you. Walk softly; trees sleep lightly."] = { "엘룬 아도르, {name}. 그분의 빛이 함께하길. 살살 걸어요. 나무들은 잠귀가 밝거든요." },
		["Elune-adore, {name}. Walk softly beneath the stars."] = { "Elune-adore, {name}. 별빛 아래 사뿐히 걷기를." },
		["Elune-adore, {name}. Walk softly; the trees are light sleepers."] = { "Elune-adore, {name}. 사뿐히 걸으시오. 나무들은 잠귀가 밝으니." },
		["Ishnu-alah, {name}. Elune keeps her children close."] = { "Ishnu-alah, {name}. 엘룬께선 자녀들을 늘 곁에 두시지요." },
		["Ishnu-alah, {name}. Returned the same day, which for a kaldorei is rushing."] = { "Ishnu-alah, {name}. 당일에 갚다니, 칼도레이로선 서두른 셈이오." },
		["Ishnu-alah, {name}. Your kindness is returned."] = { "Ishnu-alah, {name}. 그대의 호의를 돌려드리리다." },
		["Lok'tar ogar, {name}! Take this into battle."] = { "Lok'tar ogar, {name}! 이걸 품고 전장으로 가라!" },
		["Lok'tar ogar, {name}! Take this into battle. A tavern brawl also counts."] = { "Lok'tar ogar, {name}! 이걸 품고 전장으로 가라. 술집 싸움도 전장이다." },
		["May An'she light your path, {name}, and this go with you."] = { "안셰가 그대 길을 비추길, {name}. 이것도 함께하길." },
		["No charge, {name}. The apothecaries would have made you sign something."] = { "공짜요, {name}. 약제사들이었으면 뭔가에 서명부터 시켰을 거요." },
		["Shorel'aran, {name}. Fight with elegance."] = { "Shorel'aran, {name}. 우아하게 싸우시길." },
		["Such courtesy does you credit, {name}. Anar'alah belore."] = { "그 예의, 칭찬할 만하군요, {name}. Anar'alah belore." },
		["Take this, {name}, and walk with the Earth Mother. You can't get lost."] = { "이걸 받게, {name}. 대지 어머니와 함께 걷게나. 길 잃을 일은 없을 걸세." },
		["Take this, {name}. A grummle would sell it to you for a luckydo."] = { "받게, {name}. 그러믈이었으면 행운 부적 받고 팔았을 걸세." },
		["The Earth Mother watches over us both, {name}. Today I'll help her."] = { "대지 어머니께서 우리 둘을 지켜보시지, {name}. 오늘은 내가 거들겠네." },
		["The Forbidden Reach is far behind us, {name}. What we learned there, I share."] = { "금지된 섬은 먼 뒤에 있소, {name}. 거기서 배운 걸 나누겠소." },
		["The curse binds us, {name}; Gilneas binds us tighter. Here, from one of yours."] = { "저주가 우릴 묶지만, {name}, 길니어스는 더 단단히 묶지. 받게, 자네 동족이 주는 걸세." },
		["The jinyu say the waters foretold this, {name}. They say that a lot."] = { "진유는 물이 이걸 예언했다 하더군, {name}. 늘 그 소리지만." },
		["Throm-ka, {name}! Honour is repaid."] = { "Throm-ka, {name}! 명예로 갚는다!" },
		["Throm-ka, {name}! The blood of the clans runs strong in you."] = { "Throm-ka, {name}! 네 안에 부족의 피가 힘차게 흐르는군." },
		["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."] = { "스롬카, {name}! 네 안에 부족의 피가 힘차게 흐른다. 이제 더 힘차게." },
	},
	ptBR = {
		["A gift freely given, {name}. The naaru hum a little louder. Returned."] = { "Um presente dado de coração, {name}. Os Naarus zumbem mais alto. Retribuído." },
		["A little something from the Telogrus Rift, {name}. It's cleaner than it sounds."] = { "Uma lembrancinha da Fenda Telogrus, {name}. É mais limpa do que parece." },
		["Ask a dwarf fer help, {name}, and ye'll get it. Loudly."] = { "Pede ajuda a um anão, {name}, e cê ganha. Aos berros." },
		["Bless ye, {name}! I'd hug ye, but ye'd be needin' a healer after."] = { "Brigadão, {name}! Te daria um abraço, mas depois cê ia precisar de curador." },
		["Da loa watch over ya, {name}. They're real nosy that way."] = { "Os loa olham por você, {name}. São bem enxeridos nisso." },
		["Do keep pace, {name}; you're blessed now. We're known for arriving beautifully."] = { "Acompanha, {name}; agora você está abençoado. Somos conhecidos por chegar com estilo." },
		["Keep your wits about you, {name}, and this too. Something is always hunting."] = { "Fica esperto, {name}, e leva isto também. Sempre tem algo caçando." },
		["Ley lines run under all of Azeroth, {name}. Today a little runs your way."] = { "Linhas ley correm sob toda Azeroth, {name}. Hoje, um pouco corre para você." },
		["Morning, {name}? I've been up all night, and all of last decade. Have this."] = { "Já é manhã, {name}? Fiquei acordado a noite toda, e a última década inteira. Toma isto." },
		["Much obliged, {name}. Ye've a friend in the mountain now."] = { "Valeu demais, {name}. Agora cê tem amigos na montanha." },
		["No charge, {name}. They'd call me mad in Booty Bay."] = { "De graça, {name}. Na Angra do Butim, iam me chamar de louco." },
		["No trouble, {name}. Da loa like ya."] = { "Sem problema, {name}. Os loa vão com a sua cara." },
		["Of course, {name}. The naaru guide your steps; this puts a spring in them."] = { "Claro, {name}. Os Naarus guiam seus passos; isto dá um gás neles." },
		["Past my first nap, {name}, before my second. Take this while I'm awake."] = { "Depois do primeiro cochilo, {name}, antes do segundo. Toma isto enquanto estou acordado." },
		["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."] = { "Uma rapidinha, {name}? Então toma isto já. Na conta kaldorei, já acabamos." },
		["Right, {name}: I take the front, ye take the loot, and we argue after."] = { "Combinado, {name}: eu vou na frente, cê pega o saque e depois a gente briga." },
		["Stay out of the Plaguelands if you can, {name}. Go well armed if you can't."] = { "Fique longe das Terras Pestilentas se puder, {name}. Se não puder, vá bem armado." },
		["Stay sharp, {name}. Take this with ya."] = { "Fica esperto, {name}. Leva isso contigo." },
		["Take this; stay alive, {name}. Undercity's housing list is already very long."] = { "Toma isto; continua vivo, {name}. A fila de moradia da Cidade Baixa já é enorme." },
		["Thank you, {name}. Hagar sent me to see the goddess's work. You're her best."] = { "Obrigado, {name}. Hagar me mandou ver a obra da Deusa. Você é das melhores." },
		["Thanks, mon! Da spirits smile on ya, {name}."] = { "Valeu, mano! Os espíritos sorriem procê, {name}." },
		["The Forbidden Reach is far behind us, {name}. What we learned there, I share."] = { "Os Confins Proibidos ficaram pra trás, {name}. O que aprendemos lá, eu compartilho." },
		["The naaru would call sharing Light a fellowship, {name}. I call it good luck."] = { "Os naaru chamariam dividir a Luz de comunhão, {name}. Eu chamo de sorte." },
		["The naaru would call this a fellowship, {name}. I call it good luck."] = { "Os Naarus chamariam isto de irmandade, {name}. Eu chamo de sorte." },
		["This one's on the house, {name}. Don't tell the Trade Prince."] = { "Essa é por conta da casa, {name}. Não conta pro Príncipe Mercante." },
		["Ya be too kind, {name}! Dis one be from me."] = { "Cê é gente boa demais, {name}! Essa vai de mim." },
		["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."] = { "Cê me deu mojo bom, {name}. Agora toma de volta, extra apimentado." },
		["Ya look like somebody who appreciate quality, {name}. Here: quality."] = { "Cê tem cara de quem curte qualidade, {name}. Toma: qualidade." },
		["Ya too kind, {name}! This one's from me."] = { "Cê é gentil demais, {name}! Essa é por minha conta." },
		["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."] = { "Tá pronto, {name}. Mantém a formação. Não temos uma, mas mantém." },
	},
	zhCN = {
		["An'she rises, {name}, and so do we, with this. Slower, in my case."] = { "安塞升起了，{name}，我们也带着这个起来。我慢一点。" },
		["Crew's got style, {name}. Now it's got mojo too."] = { "这队人有派头，{name}。现在还有巫毒咧。" },
		["Da loa be watchin' over ya, {name}."] = { "洛阿在守着你咧，{name}。" },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "洛阿在守着你咧，{name}。他们就是这么爱管闲事。" },
		["Da loa watch over ya, {name}. They're real nosy that way."] = { "洛阿看着你咧，{name}。它们就是这么爱管闲事。" },
		["Death's gonna be real disappointed, {name}. Thanks, mon."] = { "死神这下要失望透咧，{name}。谢啦，老兄。" },
		["Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me."] = { "喏，{name}，一点小意思，保你站得稳。小，跟俺一个样。" },
		["If I start singin', {name}, the fight's gone well. Or very badly."] = { "要是俺唱起歌来，{name}，就是仗打得顺。或者糟透了。" },
		["May An'she light your path, {name}, and this go with you."] = { "愿安塞照亮你的道路，{name}，也愿这个与你同行。" },
		["No trouble, {name}. Da loa like ya."] = { "小事，{name}。洛阿喜欢你咧。" },
		["No worries, {name}. Da loa got ya covered."] = { "莫担心，{name}。洛阿罩着你咧。" },
		["Right, {name}: I take the front, ye take the loot, and we argue after."] = { "说好了，{name}：俺打头阵，你捡战利品，完事再吵。" },
		["Shorel'aran, {name}. Fight with elegance, and with this."] = { "秀瑞尔·阿兰，{name}。优雅地战斗，带上这个。" },
		["Stand behind me, {name}. Aye, I know. Crouch a bit."] = { "站俺后头，{name}。嗯，俺知道。你蹲低点儿。" },
		["Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful."] = { "跟紧点，{name}。巨魔能再生，你们其他人可得小心咧。" },
		["Stone and hammer keep ye, cousin {name}!"] = { "愿石与锤护着你，老表{name}！" },
		["Such courtesy does you credit, {name}. Nearly as much as it does me."] = { "如此礼数，为你增光，{name}。差不多跟为我增的光一样多。" },
		["Sure thing, {name}. Hold still; mojo hates a movin' target."] = { "没问题，{name}。别动，巫毒最讨厌移动靶咧。" },
		["Sure ting, {name}. Hold still; da mojo don't like a movin' target."] = { "小事一桩，{name}。莫乱动，巫毒不喜欢移动靶咧。" },
		["Take this, {name}. A grummle would sell it to you for a luckydo."] = { "拿着，{name}。换作咕噜，会拿它跟你换个幸运符。" },
		["Thank ye kindly, {name}! First round's on me when we're back at the forge."] = { "多谢啦，{name}！回到熔炉边，头一轮酒俺请！" },
		["Thank ye, {name}! I'd have been fine without it, mind. But thank ye."] = { "谢啦，{name}！没它俺也扛得住，真的。不过还是谢啦！" },
		["Thank you, {name}. Aysa would bow, Ji would cheer. I will do both, badly."] = { "谢谢，{name}。阿伊莎会鞠躬，吉会欢呼。我都来，都不像样。" },
		["Thanks, mon! Da spirits smile on ya, {name}."] = { "谢啦，伙计！众灵在冲你笑咧，{name}。" },
		["The Sunwell shines for us both, {name}."] = { "太阳之井为我们闪耀，{name}。" },
		["This one's on the house, {name}. Don't tell the Trade Prince."] = { "这次免费，{name}。可别告诉贸易亲王。" },
		["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."] = { "你给了我好巫毒，{name}。现在还你一份，加辣的咧。" },
		["Ya too kind, {name}! This one's from me."] = { "你太客气咧，{name}！这个是我送的。" },
	},
	zhTW = {
		["A little something from the Telogrus Rift, {name}. It's cleaner than it sounds."] = { "來自泰洛古斯裂隙，{name}。比聽起來乾淨。" },
		["A party at last, {name}. I did dress for one, and I brought gifts."] = { "終於組隊了，{name}。我專門打扮過，還帶了禮物。" },
		["A villain in here rehearses a speech, {name}. Take this, then let's interrupt."] = { "這裡頭有個反派在排練台詞，{name}。拿著，然後咱們去打斷他。" },
		["An expedition, {name}! In Suramar this blessing needed six permits."] = { "遠征，{name}！在蘇拉瑪，這份祝福得蓋六個章。" },
		["An'she rises, {name}, and so do we, with this. Slower, in my case."] = { "安塞升起了，{name}，我們也帶著這個起來。我慢一點。" },
		["An'she rises, {name}, and so do we. Slower, in my case."] = { "安榭升起，{name}，我們也起身。我慢一點。" },
		["Bless you, {name}. No, you didn't sneeze; I'm simply thorough."] = { "聖光保佑，{name}。連坐騎和背包，我很周到。" },
		["Bwonsamdi gonna be real disappointed, {name}. Thanks, mon."] = { "邦桑迪會超失望的，{name}。謝啦，老兄。" },
		["Da loa be watchin' over ya, {name}."] = { "羅亞在看著你哩，{name}。" },
		["Da loa be watchin' over ya, {name}. Dey real nosy like dat."] = { "羅亞在看著你哩，{name}。祂們可愛管閒事了。" },
		["Elune watches the whole party, {name}. I just pass her light along."] = { "艾露恩看顧著整支隊伍，{name}。我只是把她的光傳下去。" },
		["Elune-adore, {name}. Her light goes with you. Walk softly; trees sleep lightly."] = { "艾露恩-阿多爾，{name}。她的光與你同行。腳步輕些，樹木睡得淺。" },
		["For you, {name}. Unasked, unearned and entirely deserved. Draconic logic."] = { "給你，{name}。不必開口，不必掙，完全應得。龍的邏輯。" },
		["Go and do something worth a song, {name}. Loud songs. The Horde likes loud."] = { "幹件值得高歌的事，{name}。部落就愛大聲。" },
		["Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me."] = { "來，{name}，小小心意讓你站穩腳。小，跟俺一樣！" },
		["Here, {name}. If I sing after this, the fight's gone well. Or very badly."] = { "拿著，{name}。要是之後我唱起歌，說明仗打得好。要麼就是糟透了。" },
		["Here, {name}. Walk like ya own the jungle. I do."] = { "給你，{name}。走路要像叢林是你家的。咱就這樣走。" },
		["I've run the numbers, {name}: with this on you, we win. I rounded up."] = { "我算過了，{name}：你身上有了這個，咱們贏。我四捨五入了。" },
		["If I start singin', {name}, the fight's gone well. Or very badly."] = { "俺要是開唱，{name}，不是打得很順，就是很慘。" },
		["Ishnu-alah, {name}. Elune keeps her children close, and so do I."] = { "伊什努-阿拉，{name}。艾露恩護佑她的孩子，我也一樣。" },
		["May An'she light your path, {name}, and this go with you."] = { "願安塞照亮你的道路，{name}，也願這個與你同行。" },
		["May An'she light your path, {name}."] = { "願安榭照亮你的路，{name}。" },
		["Morning, {name}. My people slept through these; this will help us both adapt."] = { "早，{name}。我的族人向來睡過這時候；這個能幫咱倆適應。" },
		["Night at last, {name}. Add this glow and some lanterns: nearly Suramar."] = { "終於入夜了，{name}。加上這道光和幾盞燈：差不多就是蘇拉瑪了。" },
		["Quick one, {name}? Take this now. By kaldorei reckoning we're already done."] = { "速戰速決，{name}？那先拿著這個。按卡多雷的算法，咱們已經結束了。" },
		["Right, {name}: I take the front, ye take the loot, and we argue after."] = { "好，{name}：俺打頭陣，你撿寶，打完再吵！" },
		["Say no more, {name}. Stone and steel, here it comes."] = { "甭多說，{name}！岩石與鋼鐵，接著！" },
		["Shorel'aran, {name}. Fight with elegance, and with this."] = { "秀瑞爾·阿蘭，{name}。優雅地戰鬥，帶上這個。" },
		["Stand behind me, {name}. Aye, I know. Crouch a bit."] = { "躲俺後面，{name}。對，俺知道。蹲低點。" },
		["Stand where the light is good, {name}. With this on you, we'll look splendid."] = { "站在光線好的地方，{name}。你身上有了這個，咱們都光彩照人。" },
		["Stay together, {name}, like dumplings in a steamer. Warm now, and ready."] = { "待在一起，{name}，像蒸籠裡的餃子。現在熱乎了，準備好了。" },
		["Suramar's children shine together again, {name}. Let me add to your glow."] = { "蘇拉瑪的子民又一同閃耀了，{name}。讓我為你增添光彩。" },
		["Take dis, {name}. Walk like ya own da jungle. I do."] = { "{name}，走路要像叢林你家開的。咱就是。" },
		["Take this, {name}. A grummle would sell it to you for a luckydo."] = { "拿著，{name}。山上的挑夫會跟你要幸運符換。" },
		["Take this; stay alive, {name}. Undercity's housing list is already very long."] = { "拿著，活下去，{name}。幽暗城的住房排隊名單已經很長了。" },
		["Thank ye kindly, {name}! First round's on me when we're back at the forge."] = { "多謝啦，{name}！回熔爐頭一杯俺請！" },
		["Thank ye, {name}! I'd have been fine without it, mind. But thank ye."] = { "謝啦，{name}！沒這個俺也行，真的！但還是謝啦。" },
		["Thanks, mon! Da spirits smile on ya, {name}."] = { "謝啦老兄！眾靈對你笑哩，{name}。" },
		["The naaru would call sharing Light a fellowship, {name}. I call it good luck."] = { "那魯會把分享聖光稱作情誼，{name}。我管它叫好運。" },
		["There, {name}. Humans have always won by outnumbering things, and by sharing."] = { "好了，{name}。人類向來靠人多取勝，也靠互相幫襯。" },
		["There, {name}. If I shout 'duck', don't look for a duck. Last time went badly."] = { "好了，{name}。我要是喊「趴下」，別低頭找東西。上回就這麼砸了。" },
		["Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now."] = { "索姆-卡，{name}！氏族之血在你體內奔湧。現在更猛了。" },
		["Velen foresaw you asking, {name}. I foresaw saying yes."] = { "維倫預見了你會問，{name}。我預見我會答應。" },
		["We must share a brew when the road allows, {name}! For now, share this."] = { "等路上得閒，咱們得一起喝一壺，{name}！眼下先分這個。" },
		["We vulpera travel by night, {name}. Cool sand, sleepy scorpids, and this."] = { "我們狐人夜裡趕路，{name}。涼沙、犯睏的蠍子，還有這個。" },
		["Ya be too kind, {name}! Dis one be from me."] = { "你太客氣啦，{name}！這份算咱的。" },
		["Ya gave me good mojo, {name}. Now ya get some back, extra spicy."] = { "你給咱好巫毒，{name}。現在還你，加辣的。" },
		["Ya too kind, {name}! This one's from me."] = { "你太客氣啦，{name}！這個咱送的。" },
		["You're ready, {name}. Stay in formation. We haven't got one, but stay in it."] = { "你準備好了，{name}。保持隊形。咱們沒隊形，但也得保持。" },
	},
}

-- Every line of a ready-made set and of an "In character" example, in every
-- language the addon is translated into, by the hash of its text (LineHash
-- below) to the English key of the line, which is its place in RP.OTHER_KEYS.
-- A box keeps the language it was filled in, and a client's own Locales file
-- holds only its own language, so a box saved by a client in German and opened
-- by one in English could not be told from the player's own words: In
-- character stopped, and a fixed set stayed German. This is the table that
-- carries the other languages' text; RP.InThisLanguage turns each line of a
-- box into the client's own reading, and the box counts as untouched when the
-- result is a set or the examples. Written by python tools/legacy_lines.py
-- --write-other, which --check says is out of date after any change to a set,
-- an example or a translation of one: do not edit it by hand.
-- BEGIN other-languages (python tools/legacy_lines.py --write-other writes everything up to END)
RP.OTHER_KEYS = {
	"A boon for the road, {name}.",
	"A favour for a favour, {name}! Pleasure doing business.",
	"A fellow wanderer! The caravan is never far, {name}, nor its gifts.",
	"A fellow wanderer! The caravan is never far, {name}.",
	"A fight, then a meal, {name}. That is the correct order. Never the reverse.",
	"A gift freely given, {name}. The naaru hum a little louder. Returned.",
	"A gift from the Dragon Isles, {name}. Fly well.",
	"A gift from the shadows, {name}. No, don't look. You won't find me.",
	"A gift with no favour owed? The court would faint. Thank you, {name}.",
	"A gift, a fight, then a meal, {name}. That is the correct order.",
	"A gift, freely given.",
	"A kindness returned is a kindness doubled, {name}.",
	"A little something from the Telogrus Rift, {name}. It's cleaner than it sounds.",
	"A little something, {name}. Don't tell the guards; they'll all want one.",
	"A pack again, {name}, someone to look after. I hadn't known how I'd missed it.",
	"A pack again, {name}. I hadn't known how much I'd missed one.",
	"A party at last, {name}. I did dress for one, and I brought gifts.",
	"A party at last, {name}. I did dress for one.",
	"A reasonable request, {name}. Granted.",
	"A small upgrade for you, {name}. No cogs required.",
	"A spark of Suramar's arcana for you, {name}. Use it wisely.",
	"A touch of shadow for you, {name}. Quite safe. Mostly.",
	"A true warband, {name}. Loud, angry, and all on the same side for once.",
	"A true warband, {name}: loud, angry, blessed, and on the same side for once.",
	"A villain in here rehearses a speech, {name}. Take this, then let's interrupt.",
	"Alexstrasza says every life is precious, {name}. I am starting with yours.",
	"Among orcs, {name}, making you stronger is how we say we like you.",
	"An expedition, {name}! In Suramar this blessing needed six permits.",
	"An expedition, {name}! In Suramar this needed six permits and a masquerade.",
	"An orc giving gifts unasked? Tell no one, {name}. It ruins the image.",
	"An'she rises, {name}, and so do we, with this. Slower, in my case.",
	"An'she rises, {name}, and so do we. Slower, in my case.",
	"Anar'alah belore, {name}. May the sun guide you, and light your good side.",
	"Anything for a fellow entrepreneur, {name}!",
	"Anything shiny in there, {name}, I saw it first. Caravan law.",
	"Anything shiny in there, {name}, I saw it first. This shiny bit is yours.",
	"Arathor's children stand together, {name}, and share what strength they have.",
	"Arathor's children stand together, {name}.",
	"Arcane for everyone, {name}. The court would call it waste. I call it company.",
	"Archenon poros, {name}! The children of Argus look after one another.",
	"Archenon poros, {name}. Your gift is returned.",
	"As you wish, {name}. The shadows answer kindly today.",
	"Ask a dwarf fer help, {name}, and ye'll get it. Loudly.",
	"Ask an orc for help and you get it, {name}. Ask for subtlety and you wait.",
	"Ask and it is given, {name}. The herd shares what it has.",
	"Ask the dead for a favour, {name}. We rarely have other plans.",
	"At last, {name}! I've waited ten thousand years for someone to ask.",
	"At once, {name}. Quick for a pandaren, which is not saying much.",
	"Aw, {name}. I'd invoice you, but I'm feeling sentimental. It'll pass.",
	"Aye, {name}, ye only had to ask. Hold still now, like a good anvil.",
	"Azeroth needs you on your feet, {name}.",
	"Balance in all things, {name}. Now go with a light heart.",
	"Balance in all things, {name}. Take this, and go with a light heart.",
	"Bless ye, {name}! I'd hug ye, but ye'd be needin' a healer after.",
	"Bless you, {name}. No, you didn't sneeze; I'm simply thorough.",
	"Blood and thunder, {name}! Go and earn your glory.",
	"Blood and thunder, {name}! Take my strength and go earn your glory.",
	"Buffed. You're welcome, {name}.",
	"Bwonsamdi gonna be real disappointed, {name}. Thanks, mon.",
	"By my calculations, {name}, you're owed exactly one {buff}.",
	"Caravan rules, {name}: stay together, share the water, nobody sells the alpaca.",
	"Caravan rules, {name}: stick together, share water and this. Never the alpaca.",
	"Careful by the shore, {name}. Where there's one murloc, there are nine.",
	"Certainly, {name}. Hold still, I don't bite. Much.",
	"Certainly, {name}. Stand clear of the tail.",
	"Certainly, {name}. The short version; the long one takes a lunar cycle.",
	"Certainly, {name}. The whispers said no, so it's an easy yes.",
	"Certainly, {name}. Try not to die. It's overrated.",
	"Cheers, {name}!",
	"Coming right up, {name}! Caravan service, no waiting.",
	"Consider it done, {name}. The Void obeys us, not the other way round.",
	"Consider us even, {name}.",
	"Consider yourself shouted at, {name}. Affectionately.",
	"Crew's got style, {name}. Now it's got mojo too.",
	"Da loa be watchin' over ya, {name}. Dey real nosy like dat.",
	"Da loa watch over ya, {name}. They're real nosy that way.",
	"Dabu, {name}. It is done.",
	"Daylight, {name}. Ten thousand years under a dome, and it startles me. Here.",
	"Daylight, {name}. Ten thousand years under a dome, and it still startles me.",
	"Deal, {name}! I'll put it on your tab. Kidding!",
	"Death's gonna be real disappointed, {name}. Thanks, mon.",
	"Dis crew got style, {name}. Now it got mojo too.",
	"Do keep pace, {name}. We have a reputation for arriving beautifully.",
	"Do keep pace, {name}; you're blessed now. We're known for arriving beautifully.",
	"Don't spend it all at once, {name}.",
	"Early bird gets the gold, {name}! Here's a freebie. Don't tell the other birds.",
	"Elune lights your path, {name}. I'm merely holding the lantern.",
	"Elune saw that, {name}. She sees everything, so I had best return it.",
	"Elune watches the whole party, {name}. I just pass her light along.",
	"Elune watches the whole party, {name}. I'm just the one who waves at her.",
	"Elune-adore, {name}. Her light goes with you. Walk softly; trees sleep lightly.",
	"Elune-adore, {name}. Walk softly; the trees are light sleepers.",
	"Every traveller needs something for the road, {name}. I checked: not a rock.",
	"Everyone deserves to shine, {name}. Only a little less than me, of course.",
	"Fair winds and following seas, {name}, and this to carry you along.",
	"Fair winds and following seas, {name}.",
	"Fall in a lake someday, {name}, and you'll think of me fondly.",
	"Follow the visions, Hagar said, {name}. Today they pointed at you. Take this.",
	"For Gnomeregan, {name}! Always nice to talk to somebody at eye level.",
	"For Gnomeregan, {name}! Here, eye to eye. Always nice to give at eye level.",
	"For the Alliance, {name}! Stay strong out there. Stronger, now.",
	"For the Horde, {name}! Go with strength. I've just handed you some.",
	"For you, {name}.",
	"For you, {name}. No, I don't want a treat. Well. Perhaps a small one.",
	"For you, {name}. Unasked, unearned and entirely deserved. Draconic logic.",
	"For you, {name}? Of course. The sun gives freely.",
	"Fortune favour you, {name}.",
	"Forward, {name}, and take this. The Horde advances together. Retreats... never.",
	"Forward, {name}. The Horde advances together. Retreats... never, officially.",
	"Found this lying around, {name}. Kidding! It's fresh. Take it!",
	"Free sample, {name}! If you like it, you know where to find me.",
	"Fresh from the Emerald Dream, {name}. Sorry if I yawn.",
	"Friends can come from any side, {name}. Or from none, like me. Here.",
	"Friends can come from any side, {name}. Or, like me, from none in particular.",
	"From Kalimdor to the Eastern Kingdoms, {name}, may every road bring you home.",
	"From one wanderer of Azeroth to another.",
	"Get behind me, {name}. There's room back there for the whole party.",
	"Gladly, {name}. Be still, and let the moonlight find you.",
	"Gladly, {name}. The Light answers those who ask.",
	"Go and do something worth a song, {name}. Loud songs. The Horde likes loud.",
	"Go well, {name}. You will need it.",
	"Go with honour, {name}, and with this. Victory awaits.",
	"Go with honour, {name}. Victory awaits.",
	"Go with the Light, {name}. I'll be right behind you, clanking.",
	"Granted, {name}. A dragon keeps its word.",
	"Group rate, {name}! Everybody here gets it half off. Of free.",
	"Hagar sent me to see the goddess's work, {name}. You're some of her best.",
	"Have some {buff}, {name}.",
	"Hear that, {name}? Winter, on your side for once.",
	"Here, {name}, a wee somethin' to keep ye on yer feet. Wee, like me.",
	"Here, {name}, some {buff} to help you along.",
	"Here, {name}. Ale's for after; this is for before.",
	"Here, {name}. Best thing in my pack, and I've got a lot of pack.",
	"Here, {name}. Don't ask where it came from. Really, don't.",
	"Here, {name}. I had a spare thought and nowhere to put it.",
	"Here, {name}. I'll draw up a plan too, and we can all ignore it together.",
	"Here, {name}. I'll take the front. What's the worst that could happen? Again?",
	"Here, {name}. If I sing after this, the fight's gone well. Or very badly.",
	"Here, {name}. If anything explodes near you today, that was unrelated.",
	"Here, {name}. Keep an eye on my shadow. It wanders off when there's a fight.",
	"Here, {name}. Think of it as a prayer that arrived early.",
	"Here, {name}. Walk like ya own the jungle. I do.",
	"Hey, {name}! Always good to see family, mon.",
	"Hold still, {name}, this is perfectly safe. Probably!",
	"Hold still, {name}. Strength for the fight ahead.",
	"How gracious, {name}. Allow me to return the favour.",
	"How kind, {name}! You're on the caravan's good list now.",
	"I passed you twice on my morning run, {name}. The third time, I stopped. Here.",
	"I slept through ten thousand years of good deeds, {name}. Catching up now.",
	"I was a physician in Lordaeron, {name}. Old habits die harder than I did.",
	"I woke in a cave full of strangers, {name}. This is far better company.",
	"I woke in a cave of strangers, {name}. Now I give gifts to company. Better.",
	"I would bow, {name}, but last time my wings cleared a table. Thank you.",
	"I'd have brought this sooner, {name}, but I stopped to chase something.",
	"I'll be the one you can't see, {name}. That's not a mistake; that's the plan.",
	"I'll catch the scent of trouble first, {name}. It's the one perk of the curse.",
	"I'll draw up a plan, {name}, and then we can all ignore it together.",
	"I'll take the front, {name}. What's the worst that could happen? Again?",
	"I've gone without magic once, {name}. I don't recommend it. Take this.",
	"I've run the numbers, {name}: with this on you, we win. I rounded up.",
	"I've run the numbers, {name}: with you here, we win. I rounded up.",
	"If I fall down, {name}, give it a minute. Old habit.",
	"If I shout 'duck', {name}, don't look for a duck. That went badly last time.",
	"If I start singin', {name}, the fight's gone well. Or very badly.",
	"If something whispers to you in the dark, {name}, don't answer.",
	"If the shadows start giving orders, {name}, ignore them. I usually do.",
	"If your road runs through the Plaguelands, {name}, you'll be glad of this.",
	"Ishnu-alah, {name}. Elune keeps her children close, and so do I.",
	"Ishnu-alah, {name}. Elune keeps her children close.",
	"Ishnu-alah, {name}. Returned the same day, which for a kaldorei is rushing.",
	"It is good to see one of our own, {name}.",
	"It's a long way up to a tauren's heart, {name}. You found it.",
	"Keep an eye on my shadow, {name}. It wanders off when there's a fight.",
	"Keep close, {name}. Humans have always won by outnumbering things.",
	"Keep this with you, {name}, and if something whispers in the dark, don't answer.",
	"Keep this, {name}. The desert is long and the water is short.",
	"Keep your wits about you, {name}, and this too. Something is always hunting.",
	"Keep your wits about you, {name}. Something is always hunting.",
	"Kind of you, {name}. We sin'dorei never turn down free magic. Ask anyone.",
	"Kindly done, {name}. Let no one say we forget a friend.",
	"Kindness echoes, {name}, and I grew up in a cavern. Here it comes back to you.",
	"Least I could do, {name}.",
	"Ley lines run under all of Azeroth, {name}. Today a little runs your way.",
	"Lok'tar ogar, {name}! Take this into battle. A tavern brawl also counts.",
	"Low ceilings ahead, {name}? I'll be the first to find out. Take this.",
	"Magni turned to diamond fer the cause, {name}. This is the cheaper option.",
	"Magni'd melt down his crown fer a friend, {name}. This is the cheaper option.",
	"May An'she light your path, {name}, and this go with you.",
	"May An'she light your path, {name}.",
	"May the Barrens be kinder to you than they were to me, {name}.",
	"May the Light watch over you, {name}.",
	"May the forest shelter you, {name}, wherever you roam.",
	"May your blade stay keen, {name}.",
	"Millennia on the run, {name}. Sharing the Light with friends is nicer.",
	"More work? Gladly, {name}. It beats the lumber mill.",
	"Mornin', {name}! Too early for ale. Almost. Have this first.",
	"Morning already, {name}? I've been up all night. And all of last decade.",
	"Morning, {name}! Up since three. The toaster needed a new engine.",
	"Morning, {name}! Up since three. The toaster needed an engine; you needed this.",
	"Morning, {name}. I'd have been up sooner, but the rug by the fire was so warm.",
	"Morning, {name}. My people slept through these for millennia. I'm adapting.",
	"Morning, {name}. My people slept through these; this will help us both adapt.",
	"Morning, {name}. The rug by the fire was warm, but I got up to give you this.",
	"Morning, {name}? I've been up all night, and all of last decade. Have this.",
	"Most gracious, {name}. Allow me to repay you in kind.",
	"Mu'sha keeps the night watch, {name}. I'll keep an eye on you too. Here.",
	"Mu'sha keeps the night watch, {name}. I'll tell her to keep an eye on you.",
	"Much obliged, {name}. Gilneas never forgets a kindness, and nor does my nose.",
	"Much obliged, {name}. Ye've a friend in the mountain now.",
	"My Legacy Stone showed who I'd stand beside, {name}. It forgot you. Thank you.",
	"My thanks, {name}. Let me return the kindness before a bard gets it wrong.",
	"My thanks, {name}. The ren'dorei do not forget a kindness.",
	"My undying gratitude, {name}. For once, the phrase is accurate.",
	"Naturally, {name}. Only the finest for you.",
	"Neltharion made us to fight alone, {name}. We have improved on him.",
	"Neltharion made us to fight alone, {name}. We improved on him. Here.",
	"Night again, {name}. I'm at my best and my worst. This is the best part.",
	"Night again, {name}: my best and my worst. Giving you this is the best part.",
	"Night at last, {name}. Add a few thousand lanterns and it's nearly Suramar.",
	"Night at last, {name}. Add this glow and some lanterns: nearly Suramar.",
	"Night be da best time for mojo, {name}. Nobody see where it come from.",
	"Night suits the ren'dorei, {name}. We match the decor.",
	"Night suits the ren'dorei, {name}. We match the decor. Here's a little of it.",
	"Night's the best time for mojo, {name}. Nobody sees where it's from.",
	"No charge, {name}. The apothecaries would have made you sign something.",
	"No charge, {name}. They'd call me mad in Booty Bay.",
	"No dragon in disguise, {name}. Just a traveller with {buff} to share.",
	"No flag over this party, {name}, just us, and this. That's plenty.",
	"No flag over this party, {name}, just us. That's plenty.",
	"No incense, no prayers, {name}. Just me, shouting encouragingly.",
	"No trouble, {name}. Da loa like ya.",
	"No worries, {name}. Da loa got ya covered.",
	"Nobody dies on my contract, {name}. Here's insurance. The paperwork's awful.",
	"Nobody dies on my contract, {name}. The paperwork's a nightmare.",
	"Of course, {name}! I built a machine for this. It's in pieces, so: by hand.",
	"Of course, {name}! Shake the sand out and hold still.",
	"Of course, {name}. A little arcane polish, just for you.",
	"Of course, {name}. Dalnir would call this a distraction. Dalnir isn't here.",
	"Of course, {name}. Elune's blessings are meant to be shared.",
	"Of course, {name}. Hold still and look heroic; it helps the bards.",
	"Of course, {name}. I answered the goddess's call. Yours is far easier to hear.",
	"Of course, {name}. Patience, and it is done. Patience is the slow part.",
	"Of course, {name}. Protect, tend and serve, my people say. This is the serving.",
	"Of course, {name}. Stand back a pace; I do this with my whole body.",
	"Of course, {name}. Stand tall and be at peace. I'll handle the tall part.",
	"Of course, {name}. The naaru guide your steps; this puts a spring in them.",
	"Off ye go, {name}, steady as the mountain.",
	"Off ye go, {name}, with a wee blessin' from me. Steady as the mountain.",
	"Oh, I'll keep this, {name}! I keep everything. Here's one for you.",
	"One day we'll pick sides, {name}. Today we pick fights, together.",
	"One for the party, {name}! A caravan's only as fast as its slowest alpaca.",
	"One good buff deserves another, {name}.",
	"One good turn, {name}. Azeroth could use a few more of those.",
	"One upgrade, coming right up, {name}! Stand still for calibration.",
	"Onward, {name}, and take this. The Alliance is with you.",
	"Onward, {name}. The Alliance is with you.",
	"Orcs keep their thanks short, {name}. Thanks.",
	"Orcs return every blow twice, {name}. The kind ones too.",
	"Our strength is each other, {name}. For the Horde!",
	"Our strength is each other, {name}. Here's some of mine. For the Horde!",
	"Pack rules, {name}: nobody wanders off, and nobody mentions the fleas.",
	"Pack rules, {name}: nobody wanders off, everyone gets one, no talk of fleas.",
	"Party-wide calibration complete, {name}! Nobody touch anything shiny.",
	"Past my first nap, {name}, and before my second. Quickly, while I'm awake.",
	"Past my first nap, {name}, before my second. Take this while I'm awake.",
	"Patience, {name}. Radiance can't be rushed, only admired.",
	"Quick one, {name}? By kaldorei reckoning we'll be done before we start.",
	"Quick one, {name}? Take this now. By kaldorei reckoning we're already done.",
	"Ragnaros still burns under Blackrock Mountain, {name}. Let's keep him down there.",
	"Reciprocity engaged! Much obliged, {name}.",
	"Repaid on the spot, {name}. In Stormwind that'd take three forms and a stamp.",
	"Request received, {name}! Processing... done!",
	"Returning the favour, {name}.",
	"Right away, {name}! Satisfaction guaranteed or your {buff} back.",
	"Right away, {name}. Keep your shield high.",
	"Right away, {name}. Stay, now. I've always wanted to say that.",
	"Right you are, {name}. Stand steady now.",
	"Right, {name}: I take the front, ye take the loot, and we argue after.",
	"Right, {name}: shields up, heads down, and nobody charges before the plan does.",
	"Right, {name}: take this, shields up, and nobody charges before the plan does.",
	"Right, {name}: ye get this, I take the front, and we argue about loot after.",
	"Safe travels, {name}. The roads are not kind.",
	"Say no more, {name}. Stone and steel, here it comes.",
	"Science says you need this, {name}. Who am I to argue?",
	"Shorel'aran, {name}. Fight with elegance, and with this.",
	"Shorel'aran, {name}. Fight with elegance.",
	"Side by side, {name}, whatever comes.",
	"Side by side, {name}, whatever comes. Take this.",
	"Some of Deathwing's brood wear human faces, {name}. Mind who you trust.",
	"Somewhere in here a villain is rehearsing a speech, {name}. Let's interrupt.",
	"Somewhere, a Sha just went hungry. Thank you, {name}.",
	"Soon they'll hand us tabards, {name}. Until then, we look after each other.",
	"Stand behind me, {name}. Aye, I know. Crouch a bit.",
	"Stand where the light is good, {name}. If we must fight, we'll look splendid.",
	"Stand where the light is good, {name}. With this on you, we'll look splendid.",
	"Stay alive, {name}. Undercity's housing list is already very long.",
	"Stay among the living a little longer, {name}.",
	"Stay away from da voodoo, {name}. ...Except dis voodoo. Dis one fine.",
	"Stay away from da voodoo, {name}. Except this one. This one's fine.",
	"Stay close, {name}, and take this. The whispers are much quieter in company.",
	"Stay close, {name}. A haranir needs something to guard, and today it's you.",
	"Stay close, {name}. The whispers are much quieter in company.",
	"Stay close, {name}. Trolls regenerate; da rest of ya get this instead.",
	"Stay close, {name}. Trolls regenerate; da rest of ya gotta be careful.",
	"Stay in formation, {name}. We haven't got one, but stay in it anyway.",
	"Stay near, {name}. I lost a world once; I'm keeping hold of this party.",
	"Stay off the moors after dark, {name}. Take this.",
	"Stay out of the Plaguelands if you can, {name}. Go well armed if you can't.",
	"Stay sharp out dere, {name}. Take dis wit' ya.",
	"Stay sharp out there, {name}.",
	"Stay sharp, {name}. Take this with ya.",
	"Stay together, {name}, like dumplings in a steamer. Warm now, and ready.",
	"Stay together, {name}, like dumplings in a steamer. Warm, and ready.",
	"Stay with the warband, {name}. Strength in numbers, in axes, and in this.",
	"Stay with the warband, {name}. Strength in numbers. And in axes.",
	"Stone and hammer keep ye, cousin {name}!",
	"Stormwind has a statue for every hero, {name}. I'm putting in a word for yours.",
	"Strength to your arm, {name}.",
	"Such courtesy does you credit, {name}. Nearly as much as it does me.",
	"Such warmth, for one so cold? Returned in full, {name}.",
	"Suramar's children shine together again, {name}.",
	"Suramar's children shine together again, {name}. Let me add to your glow.",
	"Sure thing, {name}. Hold still; mojo hates a movin' target.",
	"Sure ting, {name}. Hold still; da mojo don't like a movin' target.",
	"Sure, {name}! Let me dig it out... rope, rocks, a nice rock... here it is!",
	"Take dis, {name}. Walk like ya own da jungle. I do.",
	"Take it, {name}, I've a spare. I've three spares of everything.",
	"Take this into Blackrock Mountain, {name}, and come back to tell the tale.",
	"Take this with you, {name}.",
	"Take this, {name}, and get behind me. There's room for the whole party.",
	"Take this, {name}, and may Aln'hara be with you.",
	"Take this, {name}, and walk with the Earth Mother. You can't get lost.",
	"Take this, {name}, from a long way below. The roots send their regards.",
	"Take this, {name}. A grummle would sell it to you for a luckydo.",
	"Take this, {name}. And perhaps a cup of tea afterward?",
	"Take this, {name}. Any tentacles you see are purely decorative.",
	"Take this, {name}. Arcane gifts are wasted on the idle.",
	"Take this, {name}. Elves have centuries to be generous; I've got fifty years.",
	"Take this, {name}. Even a dragon needs allies. Especially one this size.",
	"Take this, {name}. I meant to explain the spell first. Too late now.",
	"Take this, {name}. I smell trouble first; it's the curse's one perk.",
	"Take this, {name}. I'd add bread, but conjured bread tastes of nothing.",
	"Take this, {name}. My people always travel Light.",
	"Take this, {name}. Nature provides, and I'm its errand runner today.",
	"Take this, {name}. The Earth Mother would scold me if I walked past.",
	"Take this, {name}. The Legion is always coming. I'd know.",
	"Take this, {name}. The grave can wait.",
	"Take this, {name}. The storm doesn't know you yet, but I've introduced you.",
	"Take this, {name}. Then tell me when to breathe fire. And when not to.",
	"Take this, {name}. Whatever happens out there is merely a setback.",
	"Take this; stay alive, {name}. Undercity's housing list is already very long.",
	"Tell me when to breathe fire, {name}. And, please, when not to.",
	"Thank ye kindly, {name}! First round's on me when we're back at the forge.",
	"Thank ye, {name}! I'd have been fine without it, mind. But thank ye.",
	"Thank you, {name}! The caravan always repays a kindness. Usually in string.",
	"Thank you, {name}. Aysa would bow, Ji would cheer. I will do both, badly.",
	"Thank you, {name}. Elune smiles on the generous.",
	"Thank you, {name}. Even the wisps glow brighter, and they're hard to impress.",
	"Thank you, {name}. Few give gifts to someone who glows this ominously.",
	"Thank you, {name}. Hagar sent me to see the goddess's work. You're her best.",
	"Thank you, {name}. I haven't felt this radiant since... well, this morning.",
	"Thank you, {name}. I'd blush, but the blood stopped reaching my face.",
	"Thank you, {name}. I'd knight you, but apparently I 'need permission'.",
	"Thank you, {name}. I'm deeply moved, and it takes a lot to move a tauren.",
	"Thank you, {name}. If worgen had tails, mine would be wagging.",
	"Thank you, {name}. It would warm my heart, if it still beat.",
	"Thank you, {name}. May the winds guide you.",
	"Thank you, {name}. Returned on swift wings.",
	"Thank you, {name}. Ten thousand years under a dome; I'm still practising that.",
	"Thank you, {name}. The voices approve of you, which is frankly alarming.",
	"Thank you, {name}. Where I come from, a kindness is tended like a root.",
	"Thank you, {name}. You have my gratitude, and my best howl.",
	"Thank you, {name}. You have restored my balance.",
	"Thanks for the buff, {name}!",
	"Thanks, mon! Da spirits smile on ya, {name}.",
	"Thanks, {name}! Consider your account settled in full.",
	"Thanks, {name}! Here's yours back. Well, a new one. Hardly used.",
	"Thanks, {name}! I checked it for fine print. There wasn't any. Weird!",
	"Thanks, {name}! I'd build you a thank-you machine, but it'd explode.",
	"Thanks, {name}! Kindness received, catalogued and returned!",
	"Thanks, {name}. I'd offer a lift in the Exodar, but you've seen how it lands.",
	"That's for you, {name}. If I fall down, give it a minute. Old habit.",
	"That's from the one you can't see, {name}. Not a mistake; that's the plan.",
	"The Earth Mother saw your kindness, {name}. She nudged me. Quite hard.",
	"The Earth Mother watches over us both, {name}.",
	"The Earth Mother watches over us both, {name}. Today I'll help her.",
	"The Forbidden Reach feels far behind us now, {name}.",
	"The Forbidden Reach is far behind us, {name}. What we learned there, I share.",
	"The Legion's been at this world for ten thousand years, {name}. It hasn't won yet.",
	"The Light asks nothing in return, {name}. I, however, accept thanks.",
	"The Light is with you, {name}. Go in peace, or at least go prepared.",
	"The Light rewards kindness, {name}. I'm simply its fastest courier.",
	"The Scourge is always recruiting, {name}. Don't give them the satisfaction.",
	"The Sunwell shines for us both, {name}.",
	"The Sunwell shines for us both, {name}. Let me share its light.",
	"The Titans shaped this world, {name}. Keeping it whole falls to the likes of us.",
	"The arcane favours you, {name}.",
	"The curse binds us, {name}, but Gilneas binds us tighter.",
	"The curse binds us, {name}; Gilneas binds us tighter. Here, from one of yours.",
	"The dead keep terrible hours, {name}. Nice to have company for once.",
	"The dead keep terrible hours, {name}. Nice to have someone to give this to.",
	"The dome kept us safe, {name}. Now one another must. Gladly; here.",
	"The dome kept us safe, {name}. Now we must make do with one another. Gladly.",
	"The finest company the Alliance ever fielded, {name}. Or at least the nearest.",
	"The herd moves together, {name}, blessed. Mind my hooves; the herd has learned.",
	"The herd moves together, {name}. Mind my hooves; the herd has learned to.",
	"The horn sounds for you, {name}. It used to sound only for the Scourge.",
	"The jinyu say the waters foretold this, {name}. They say that a lot.",
	"The moon's up, {name}. For a kaldorei, this is the middle of the morning.",
	"The moon's up, {name}; here's her blessing. For a kaldorei, it's mid-morning.",
	"The naaru would call sharing Light a fellowship, {name}. I call it good luck.",
	"The naaru would call this a fellowship, {name}. I call it good luck.",
	"The plan, {name}: we hit it. Questions? No? Good plan.",
	"The plan, {name}: you take this, we hit it. Questions? No? Good plan.",
	"The road ahead is long, {name}. This won't shorten it, but it'll help.",
	"The shadows remember kindness, {name}. So do I.",
	"The sky has a little fury to spare, {name}. Take some.",
	"The sky has no ceiling, {name}. Anything could fall on you. Take this.",
	"The sun has risen, {name}, and so have I. We coordinate.",
	"The sun has risen, {name}, and so have I. We coordinate. Here's its light.",
	"The world outside the dome is so large, {name}. And so under-enchanted. Here.",
	"There, {name}, that'll see ye through. Stand behind me. Aye, I know. Crouch.",
	"There, {name}. Humans have always won by outnumbering things, and by sharing.",
	"There, {name}. I lost a world once; I'm keeping hold of this party.",
	"There, {name}. If I shout 'duck', don't look for a duck. Last time went badly.",
	"There, {name}. If the shadows start giving orders, ignore them. I usually do.",
	"This one's on me, {name}.",
	"This one's on the house, {name}. Don't tell the Trade Prince.",
	"This should help against Stranglethorn's panthers, {name}. The ones you see, anyway.",
	"This should help, {name}. Take care out there.",
	"Throm-ka, {name}! Honour is repaid.",
	"Throm-ka, {name}! The blood of the clans runs strong in you.",
	"Throm-ka, {name}! The blood of the clans runs strong in you. Stronger now.",
	"Together we stand, {name}, and share. For the Alliance!",
	"Together we stand, {name}. For the Alliance!",
	"Together we're a war band, {name}. Apart, we're just loud.",
	"Top-shelf stuff, zero fees, {name}. Today only!",
	"Twenty-five thousand years on the run, {name}. Walking with friends is nicer.",
	"Two haranir out in the world, {name}. No wonder the elders are up in arms.",
	"Two haranir out in the world, {name}. The elders would fret. I'll help instead.",
	"Up before the tea, {name}? Brave. Here, instead of the tea.",
	"Velen foresaw you asking, {name}. I foresaw saying yes.",
	"Very well, {name}. Stand still, I would hate to singe you.",
	"Walk carefully in the dark places, {name}.",
	"Walk carefully in the dark places, {name}. This will light a little of them.",
	"Walk in the Light, {name}. May it shelter you always.",
	"Walk tall, {name}. The Horde always made room for those the world turned away.",
	"Walk with the Earth Mother, {name}. She's everywhere, so you can't get lost.",
	"Watch the long grass in Stranglethorn, {name}. The panthers are watching you.",
	"We Forsaken must look after each other, {name}.",
	"We go in together, {name}, blessed, and come out together. That's the plan.",
	"We go in together, {name}, we come out together. Dat be da whole plan, mon.",
	"We go in together, {name}, we come out together. That's the plan, mon.",
	"We have to stop meeting like this, {name}. Actually, no, we don't.",
	"We have to stop meeting like this, {name}. Actually, no. Here's another one.",
	"We look after our own, {name}. Always, mon.",
	"We move as one, {name}, and now blessed as one. Slowly, perhaps.",
	"We move as one, {name}. Slowly, perhaps, but as one.",
	"We must share a brew when the road allows, {name}!",
	"We must share a brew when the road allows, {name}! For now, share this.",
	"We once mastered every beast on our mountain, {name}. These won't take long.",
	"We once mastered every beast on our mountain, {name}. With this, these won't.",
	"We ren'dorei look after our own, {name}.",
	"We split the loot even, {name}. I'll do the maths. Trust me.",
	"We split the take even, {name}. I'll do the maths. Trust me.",
	"We split the take even, {name}. This is your share. I did the maths. Trust me.",
	"We vulpera travel by night, {name}. Cool sand, sleepy scorpids, and this.",
	"We vulpera travel by night, {name}. Cool sand, sleepy scorpids.",
	"Winds at your back, {name}.",
	"Wings, fire and scales, {name}, and still you thought I needed help. Touching.",
	"With pleasure, {name}. A kind deed is never wasted.",
	"With this you could face a murloc, {name}. Not the nine behind it.",
	"Word from Harandar, {name}: the haranir are ready to join the fight.",
	"Word from Harandar, {name}: the haranir join the fight. This is my part.",
	"Ya be too kind, {name}! Dis one be from me.",
	"Ya gave me good mojo, {name}. Now ya get some back, extra spicy.",
	"Ya look like somebody who appreciate quality, {name}. Here: quality.",
	"Ya too kind, {name}! This one's from me.",
	"You dropped this, {name}.",
	"You give freely, {name}. I return the favour.",
	"You got it, {name}! Time is money, friend!",
	"You looked like you could use a friend, {name}. I'm a very big one.",
	"You need only ask, {name}. The dead are patient.",
	"You're ready, {name}. Stay in formation. We haven't got one, but stay in it.",
	"You've made a friend for life, {name}. Loyalty is rather our thing.",
	"Your generosity is noted, {name}. In triplicate. Suramar remembers its friends.",
	"Your kindness is noted, {name}. Dragons do not forget.",
	"Your stance says long day, {name}. Monks notice. Take this.",
	"Your stance says you've had a long day, {name}. Monks notice these things.",
	"{name} \\o",
	"{name}, you look like you need this.",
	"{name}.",
}
RP.OTHER_HASH = {
	[361774] = 462, [874704] = 434, [1257712] = 187, [2650649] = 130, [2788810] = 210, [3693110] = 211,
	[6739775] = 172, [7398612] = 119, [7425467] = 6, [7693751] = 281, [7762479] = 453, [7845183] = 455,
	[8066599] = 42, [9482101] = 84, [10180862] = 55, [10422469] = 458, [10438931] = 488, [15154699] = 2,
	[16134556] = 110, [17900983] = 165, [17953606] = 131, [20075545] = 342, [21275604] = 418, [21798674] = 183,
	[22358906] = 222, [22481666] = 85, [22774299] = 126, [26098017] = 145, [26587171] = 161, [27676140] = 441,
	[29656001] = 199, [29776821] = 186, [29922129] = 318, [30369235] = 382, [30584287] = 421, [30621010] = 484,
	[32067802] = 267, [32571832] = 232, [32592518] = 122, [34220632] = 405, [35601611] = 36, [35949627] = 432,
	[38276695] = 198, [38329887] = 332, [38852408] = 334, [39076519] = 114, [40500865] = 404, [40647239] = 10,
	[40791608] = 40, [43740096] = 192, [44333340] = 240, [45337592] = 206, [46745894] = 475, [47050641] = 241,
	[48121372] = 266, [48696133] = 404, [49109627] = 381, [49901130] = 419, [50708038] = 104, [50991313] = 164,
	[51491201] = 171, [51519873] = 28, [51808301] = 414, [52886693] = 411, [54601514] = 221, [54742705] = 173,
	[55659669] = 95, [57172643] = 270, [57829973] = 348, [58687549] = 364, [60935406] = 463, [61351621] = 396,
	[62521652] = 253, [62872114] = 444, [63823185] = 107, [63905910] = 283, [64622433] = 147, [64859634] = 243,
	[65364828] = 454, [69014768] = 76, [69022454] = 485, [69122703] = 247, [69470207] = 33, [70155693] = 254,
	[72360037] = 98, [72997857] = 239, [74350629] = 406, [74427613] = 109, [75172503] = 126, [76610820] = 355,
	[77536104] = 261, [78896595] = 126, [81117471] = 46, [85322077] = 300, [86587511] = 31, [87162498] = 95,
	[88132716] = 483, [90138163] = 438, [92123577] = 402, [93450262] = 152, [100610976] = 460, [102459263] = 443,
	[104062761] = 9, [108849327] = 416, [109960437] = 201, [111238854] = 195, [112789632] = 242, [113260480] = 372,
	[115020422] = 325, [115592487] = 87, [116105059] = 400, [116798001] = 46, [117200310] = 477, [118299613] = 153,
	[118808656] = 164, [119163082] = 308, [119400822] = 208, [120923255] = 434, [121456284] = 243, [122014669] = 315,
	[122230856] = 417, [123649611] = 226, [123663919] = 481, [124492394] = 125, [124503489] = 46, [125084078] = 224,
	[125822618] = 459, [127576685] = 283, [127857374] = 106, [128406580] = 212, [128844417] = 343, [128918281] = 492,
	[131925619] = 293, [132562920] = 138, [134362469] = 166, [134681744] = 21, [136051397] = 232, [137394030] = 313,
	[137522975] = 437, [139765472] = 398, [140368819] = 200, [140507487] = 360, [140600905] = 84, [141532718] = 478,
	[141926095] = 11, [142117979] = 113, [143629472] = 347, [144289512] = 93, [146511330] = 166, [147047296] = 235,
	[147350341] = 140, [148976260] = 1, [149660900] = 156, [150538513] = 91, [151285745] = 281, [154362536] = 35,
	[157321985] = 325, [160647714] = 10, [162610247] = 146, [166039623] = 317, [166847199] = 444, [167044651] = 50,
	[167073833] = 471, [167135618] = 306, [168696717] = 19, [168765631] = 218, [171599253] = 341, [173267650] = 175,
	[174379499] = 450, [175304935] = 449, [177553247] = 416, [178308841] = 365, [178956068] = 371, [181419114] = 149,
	[181991410] = 64, [183337516] = 420, [186596265] = 307, [188898673] = 337, [190052505] = 90, [190870802] = 150,
	[190888053] = 208, [191813834] = 438, [193890905] = 92, [194611347] = 375, [195617139] = 246, [195847966] = 94,
	[196106703] = 133, [196453832] = 214, [197223069] = 36, [197339274] = 193, [201830970] = 201, [202025568] = 483,
	[203118764] = 422, [205058686] = 89, [206253708] = 159, [206357278] = 336, [207499730] = 424, [208127967] = 427,
	[210033811] = 114, [210568985] = 120, [213214116] = 250, [214639513] = 387, [214661278] = 290, [215101491] = 249,
	[216130395] = 353, [217126264] = 375, [217443020] = 488, [219441294] = 426, [220057581] = 225, [220152650] = 276,
	[221803959] = 1, [221836807] = 162, [222800576] = 412, [222907188] = 59, [223939681] = 347, [224962130] = 336,
	[226218589] = 5, [227292560] = 454, [228163007] = 425, [230024266] = 228, [230390548] = 481, [232368607] = 288,
	[234383944] = 57, [234908601] = 48, [235327866] = 351, [237622620] = 84, [238763884] = 177, [239352818] = 135,
	[239673459] = 156, [240161805] = 426, [240962530] = 163, [241340568] = 117, [242429141] = 447, [242654459] = 119,
	[242668324] = 44, [243624568] = 200, [243758013] = 289, [243801003] = 206, [245908871] = 389, [247539585] = 263,
	[247896490] = 99, [250790127] = 346, [251564519] = 73, [253340344] = 333, [255829233] = 242, [256582965] = 374,
	[257002103] = 323, [257575457] = 417, [258101803] = 193, [258462977] = 90, [258858677] = 118, [262337611] = 174,
	[264467452] = 302, [265905182] = 105, [266053770] = 467, [266365463] = 447, [266875469] = 384, [267260470] = 138,
	[268132565] = 256, [268722269] = 158, [272192671] = 13, [272606035] = 434, [272925804] = 375, [273679846] = 223,
	[273726653] = 31, [274762137] = 57, [276647943] = 15, [276760983] = 409, [276839012] = 29, [278719608] = 428,
	[278841027] = 247, [279424047] = 471, [280272116] = 208, [280892229] = 203, [281711819] = 71, [282210846] = 4,
	[282281357] = 30, [282378117] = 37, [283032205] = 76, [283073120] = 127, [283443127] = 368, [283863779] = 383,
	[283881033] = 57, [286744942] = 329, [287386589] = 356, [287633404] = 214, [287801488] = 461, [288127992] = 166,
	[288775558] = 370, [289264579] = 57, [289504698] = 280, [290450555] = 135, [292251934] = 223, [292543833] = 133,
	[293634509] = 336, [294714388] = 52, [295041263] = 33, [295514167] = 395, [296759399] = 359, [296909880] = 142,
	[296983186] = 288, [297619137] = 39, [298110307] = 96, [298164909] = 401, [303007848] = 324, [304039254] = 165,
	[304703405] = 97, [304877739] = 101, [304975177] = 302, [305247071] = 277, [306034546] = 114, [307188983] = 409,
	[310345653] = 196, [311250163] = 260, [311852307] = 464, [312894890] = 316, [314744736] = 432, [317818657] = 66,
	[317993528] = 157, [319795677] = 147, [321411895] = 173, [323317363] = 470, [323380071] = 207, [323420248] = 201,
	[325154573] = 390, [325229454] = 19, [327963268] = 45, [328465396] = 412, [328799688] = 28, [330039501] = 468,
	[330589186] = 63, [330872015] = 420, [330906229] = 272, [333327395] = 393, [333568287] = 339, [334239703] = 312,
	[336246901] = 200, [336516816] = 101, [336990130] = 222, [337166320] = 440, [337790808] = 147, [338125738] = 141,
	[338196386] = 329, [340295021] = 213, [342466653] = 457, [342641033] = 408, [343773719] = 207, [344546400] = 373,
	[345959262] = 386, [346242372] = 104, [348853440] = 152, [348896335] = 417, [349477708] = 440, [349824412] = 98,
	[351525682] = 205, [352690908] = 438, [354605729] = 5, [355927955] = 47, [356760405] = 164, [357156890] = 53,
	[357197598] = 245, [357469596] = 392, [357692271] = 438, [358936192] = 152, [359885276] = 404, [361195297] = 223,
	[362764023] = 21, [363115765] = 174, [363995468] = 17, [366881482] = 100, [369078908] = 306, [369437404] = 215,
	[370576271] = 62, [371154355] = 299, [371977922] = 14, [373174878] = 286, [373475724] = 164, [373911219] = 29,
	[373988268] = 9, [376398533] = 213, [376530652] = 4, [378919873] = 4, [381170695] = 100, [382170958] = 442,
	[382622384] = 53, [383132495] = 208, [385156752] = 61, [385250348] = 170, [387656102] = 119, [388351651] = 130,
	[388743640] = 330, [388866105] = 195, [389579358] = 234, [389679773] = 196, [389948250] = 370, [390732851] = 293,
	[391995398] = 287, [393959941] = 455, [397590146] = 286, [397890433] = 21, [398306549] = 344, [399348087] = 5,
	[400226251] = 294, [400256646] = 296, [400771945] = 257, [401879267] = 151, [402451574] = 459, [403234630] = 257,
	[404304872] = 49, [404710261] = 8, [405703723] = 30, [406063892] = 375, [407228526] = 111, [409071975] = 154,
	[409309098] = 254, [409913787] = 59, [410415062] = 83, [410778504] = 203, [412827179] = 94, [413440966] = 418,
	[417499929] = 240, [419331454] = 114, [419900461] = 9, [420743732] = 71, [422933749] = 190, [423351311] = 224,
	[423556843] = 67, [423943603] = 189, [426111804] = 404, [426681076] = 40, [426812082] = 354, [428097045] = 304,
	[429203519] = 110, [429316643] = 410, [432178161] = 78, [435196951] = 85, [436839351] = 141, [437449716] = 254,
	[437978442] = 111, [438707536] = 146, [440249612] = 328, [442152246] = 343, [443897978] = 480, [445222137] = 445,
	[445297092] = 185, [445345713] = 134, [449356617] = 237, [449938165] = 334, [450105699] = 272, [451322581] = 141,
	[451377611] = 283, [452605458] = 319, [453155189] = 395, [454387409] = 35, [454798498] = 294, [460166694] = 212,
	[460374177] = 223, [460545985] = 113, [465321704] = 121, [465894004] = 136, [468899102] = 107, [469312104] = 210,
	[469750207] = 300, [471588014] = 454, [472420576] = 103, [472522905] = 56, [473034490] = 26, [474622399] = 471,
	[474651415] = 147, [476674272] = 102, [476986517] = 383, [478038685] = 361, [479794606] = 205, [480911143] = 278,
	[480951633] = 75, [481918936] = 284, [482550060] = 362, [484138181] = 355, [485181371] = 289, [485224810] = 356,
	[486224275] = 54, [486345549] = 199, [486747962] = 181, [486790523] = 362, [487627634] = 385, [488550641] = 174,
	[490822636] = 159, [491701801] = 257, [491838843] = 429, [493394062] = 48, [495263478] = 5, [498112626] = 277,
	[498824803] = 59, [499334752] = 82, [501069567] = 314, [501666924] = 319, [501814977] = 433, [501911702] = 146,
	[501974987] = 169, [503284546] = 197, [504337203] = 472, [504684517] = 423, [504750198] = 476, [505536290] = 318,
	[505654391] = 472, [506630007] = 11, [506832919] = 351, [507283244] = 419, [508018945] = 381, [509394808] = 229,
	[509489174] = 424, [510369132] = 330, [511626962] = 341, [513263939] = 49, [514377179] = 271, [514777850] = 338,
	[515144973] = 340, [517793126] = 166, [517992386] = 217, [519044963] = 95, [519234715] = 176, [520823410] = 422,
	[521321770] = 129, [521489848] = 243, [521841494] = 464, [521882070] = 315, [521936806] = 477, [524082481] = 424,
	[525944418] = 394, [526270069] = 140, [529552061] = 185, [529961482] = 472, [532001071] = 225, [532632614] = 428,
	[533290248] = 487, [533532202] = 447, [535896952] = 107, [537946820] = 255, [538627511] = 130, [539960839] = 339,
	[540046559] = 275, [541723677] = 53, [541807427] = 9, [542076223] = 466, [542279334] = 379, [542981780] = 1,
	[542982037] = 348, [543707680] = 116, [544532832] = 454, [545594409] = 295, [548276449] = 64, [548856273] = 74,
	[549839668] = 120, [552046116] = 239, [552590161] = 275, [552995886] = 193, [553010830] = 139, [555187393] = 345,
	[555883821] = 288, [558382598] = 286, [562276627] = 332, [565350886] = 167, [566291305] = 449, [568787234] = 244,
	[570188411] = 426, [570384690] = 405, [571883797] = 256, [572390761] = 85, [573010573] = 207, [574019749] = 239,
	[574364236] = 313, [574776594] = 12, [575655735] = 397, [575696193] = 215, [576841026] = 327, [577448027] = 54,
	[581189715] = 210, [581247672] = 292, [582755530] = 15, [584215670] = 243, [585185171] = 21, [587875823] = 30,
	[588278759] = 102, [589253950] = 19, [589361773] = 210, [590216189] = 445, [593038117] = 393, [595327646] = 348,
	[595365984] = 215, [595774967] = 269, [596907340] = 326, [597642187] = 270, [598819208] = 133, [598903132] = 233,
	[599748261] = 17, [599837036] = 51, [601492026] = 84, [601808460] = 32, [601846226] = 54, [602173624] = 250,
	[602317782] = 447, [603834927] = 121, [605655395] = 282, [605668431] = 446, [606508910] = 329, [607933347] = 301,
	[608006692] = 263, [608080483] = 304, [610402385] = 194, [610483190] = 292, [611125374] = 302, [612306290] = 297,
	[612363235] = 378, [612553342] = 108, [613324059] = 192, [616229013] = 177, [616720938] = 174, [617228970] = 342,
	[618236948] = 2, [618436917] = 402, [618949710] = 198, [620288699] = 433, [620880082] = 358, [621002243] = 231,
	[622939797] = 429, [624570933] = 486, [628023288] = 155, [628300666] = 303, [628351155] = 167, [629478799] = 424,
	[629667242] = 115, [630982356] = 271, [631087668] = 97, [632513392] = 202, [632656956] = 128, [632702935] = 36,
	[635378892] = 235, [636816584] = 261, [641676097] = 280, [642444998] = 245, [643373325] = 69, [645220857] = 391,
	[645604770] = 245, [647048209] = 116, [649860255] = 104, [651568973] = 326, [652574623] = 471, [655032413] = 388,
	[655471738] = 426, [655629449] = 14, [655725939] = 44, [656089676] = 58, [659488315] = 144, [662847054] = 256,
	[665811891] = 242, [666746932] = 444, [666755077] = 382, [667499805] = 176, [670698928] = 175, [671227336] = 394,
	[673178195] = 72, [676556960] = 211, [676795663] = 54, [676807880] = 452, [678115827] = 41, [678473128] = 162,
	[679361579] = 142, [679966833] = 220, [681803008] = 333, [683618912] = 144, [683967771] = 399, [685132757] = 111,
	[688445131] = 491, [689494953] = 478, [689532728] = 146, [689898140] = 436, [690140479] = 183, [690347760] = 134,
	[693483055] = 386, [693658334] = 132, [693802122] = 112, [694148987] = 68, [696680341] = 421, [697936393] = 259,
	[700008451] = 225, [700164910] = 227, [701895163] = 80, [702315737] = 200, [702886024] = 14, [703093010] = 61,
	[703158269] = 173, [706610067] = 425, [706913575] = 317, [707546992] = 486, [707929522] = 394, [708296553] = 71,
	[709581009] = 159, [709614677] = 345, [710794088] = 397, [710801364] = 261, [714684142] = 39, [715331885] = 217,
	[715582169] = 487, [715717176] = 350, [715793295] = 353, [716471117] = 458, [718615263] = 13, [718677756] = 15,
	[720941728] = 56, [722476545] = 462, [730142420] = 64, [730346882] = 464, [731411427] = 337, [731419287] = 428,
	[733973285] = 117, [736188716] = 80, [736704701] = 228, [738348258] = 132, [738470834] = 332, [738820549] = 488,
	[739293446] = 324, [740475648] = 287, [741905229] = 278, [742112504] = 307, [742565136] = 127, [743114200] = 125,
	[744051180] = 188, [744111463] = 242, [745151642] = 18, [746167991] = 342, [746575209] = 436, [747424168] = 15,
	[748298649] = 237, [749465652] = 397, [749567613] = 227, [749988290] = 75, [751568664] = 456, [753603672] = 441,
	[754371196] = 105, [755124060] = 296, [756011019] = 35, [756506577] = 435, [756591085] = 117, [757175274] = 308,
	[757400923] = 225, [760450734] = 242, [760722011] = 53, [761906654] = 357, [762753088] = 192, [764252203] = 203,
	[765219583] = 418, [765977320] = 150, [766149730] = 411, [769767945] = 361, [769924434] = 171, [770658082] = 244,
	[774472758] = 189, [774725487] = 262, [775204341] = 317, [776262879] = 472, [776740686] = 52, [778418386] = 184,
	[780286755] = 14, [780712632] = 302, [782020591] = 488, [782427314] = 135, [782535508] = 287, [783152117] = 370,
	[783727135] = 42, [784257469] = 328, [784506244] = 485, [785601958] = 389, [785638072] = 128, [785971653] = 332,
	[786483965] = 43, [789653640] = 36, [791577929] = 241, [792075589] = 293, [792804450] = 148, [792992631] = 107,
	[793767696] = 351, [794335207] = 78, [794799208] = 50, [795889451] = 287, [797152109] = 65, [797813577] = 273,
	[798230937] = 353, [798485937] = 313, [798892090] = 79, [800096829] = 163, [802061043] = 12, [802402993] = 83,
	[803291860] = 279, [805409818] = 23, [805540986] = 258, [806619591] = 327, [807011822] = 287, [807260228] = 244,
	[808476208] = 233, [808941722] = 258, [809163910] = 373, [809813322] = 73, [809905917] = 326, [810460958] = 250,
	[812115803] = 385, [813032280] = 282, [813677804] = 91, [816386347] = 106, [816881746] = 377, [817266221] = 334,
	[817847217] = 412, [819319319] = 272, [820319202] = 23, [820436469] = 360, [820818380] = 213, [820927197] = 32,
	[821578387] = 307, [822208312] = 104, [822816368] = 7, [823056477] = 245, [823734937] = 234, [824204569] = 51,
	[825046301] = 221, [825850715] = 363, [826735251] = 228, [826958122] = 299, [827801974] = 132, [831863295] = 98,
	[832701882] = 110, [837458219] = 261, [838745952] = 193, [839405896] = 242, [839570191] = 324, [840091018] = 43,
	[840984837] = 434, [842551420] = 219, [842910881] = 434, [843446807] = 249, [845181024] = 222, [846271991] = 56,
	[846551148] = 117, [849531115] = 269, [852349773] = 470, [853484023] = 190, [853745482] = 401, [855830482] = 58,
	[855908145] = 308, [856473688] = 6, [860822859] = 450, [862270880] = 408, [862332446] = 144, [863595210] = 60,
	[863626896] = 360, [864281862] = 383, [864388274] = 204, [865289701] = 479, [865648560] = 181, [866591096] = 484,
	[869157913] = 157, [870749546] = 169, [872419319] = 180, [872809494] = 131, [873282239] = 242, [874272961] = 449,
	[876167653] = 282, [876789670] = 436, [876897941] = 154, [877076214] = 97, [877094626] = 419, [877381589] = 16,
	[878410050] = 292, [878737740] = 466, [879792623] = 235, [881022774] = 27, [881067246] = 137, [881486740] = 230,
	[881952542] = 455, [882114295] = 464, [883190134] = 216, [884454042] = 265, [886104425] = 197, [886430221] = 467,
	[886860015] = 467, [887380136] = 213, [887850651] = 25, [889320771] = 182, [890814591] = 27, [890831062] = 449,
	[891608427] = 226, [892192433] = 28, [892603322] = 100, [894295042] = 434, [895549245] = 389, [898174318] = 43,
	[899894141] = 459, [900005165] = 374, [900268616] = 63, [900515487] = 204, [903771611] = 283, [904672020] = 233,
	[904686470] = 262, [905136798] = 318, [907576092] = 415, [908659558] = 345, [909258248] = 489, [912057189] = 56,
	[912639258] = 451, [912729155] = 344, [912851765] = 481, [913018253] = 284, [916297794] = 460, [916299960] = 280,
	[917337761] = 393, [917718488] = 417, [917983731] = 102, [922066241] = 352, [922293822] = 426, [924073707] = 168,
	[925291930] = 425, [925889118] = 15, [927434008] = 229, [927891651] = 288, [928064941] = 303, [928429655] = 199,
	[931630447] = 216, [931679515] = 188, [932903605] = 96, [933712128] = 165, [937101639] = 218, [938244949] = 175,
	[939700726] = 135, [939724023] = 335, [939838609] = 113, [941295841] = 418, [941944428] = 387, [942608056] = 123,
	[942854282] = 461, [946495131] = 342, [947246113] = 428, [947642025] = 113, [947650507] = 338, [948120649] = 37,
	[949641174] = 83, [950187111] = 293, [951372519] = 232, [951949624] = 14, [951953216] = 308, [953046205] = 270,
	[953391800] = 430, [956038193] = 252, [958069942] = 390, [958100131] = 210, [958237062] = 385, [958425022] = 167,
	[958556024] = 9, [960134213] = 151, [961585031] = 28, [962791970] = 365, [963726376] = 26, [965820456] = 125,
	[966161183] = 400, [966194367] = 476, [966528934] = 410, [970034843] = 393, [970099034] = 213, [970584921] = 340,
	[970658774] = 178, [973289176] = 352, [973522840] = 159, [976376990] = 216, [976419482] = 351, [977607476] = 337,
	[977709893] = 361, [978631356] = 299, [980227842] = 106, [980551128] = 70, [981329096] = 125, [981689259] = 315,
	[981798629] = 222, [983616898] = 180, [983864845] = 283, [984185517] = 191, [984349743] = 168, [985975296] = 198,
	[991508705] = 49, [992053175] = 304, [993167969] = 157, [993260607] = 27, [995868841] = 89, [996972565] = 34,
	[998005328] = 249, [998175061] = 376, [999830272] = 214, [999869623] = 132, [1000372873] = 481, [1000920908] = 362,
	[1001828127] = 412, [1002324248] = 17, [1003204015] = 385, [1004001797] = 235, [1004167916] = 19, [1004880517] = 177,
	[1005787627] = 247, [1006747265] = 399, [1007662944] = 348, [1010213186] = 231, [1011081525] = 125, [1014236280] = 337,
	[1017987228] = 268, [1018354402] = 380, [1020249333] = 146, [1020955067] = 73, [1022796217] = 81, [1025598520] = 142,
	[1025603970] = 323, [1026617971] = 271, [1029119777] = 118, [1030210568] = 368, [1030506304] = 390, [1031957448] = 384,
	[1032650456] = 151, [1033020460] = 269, [1033327218] = 460, [1034860093] = 441, [1035297836] = 2, [1035759260] = 12,
	[1035771276] = 108, [1035791950] = 18, [1035809741] = 333, [1036153181] = 392, [1036832404] = 283, [1037713303] = 387,
	[1038581900] = 391, [1039479510] = 315, [1040111796] = 61, [1040283558] = 484, [1041742147] = 295, [1041988507] = 167,
	[1046960467] = 475, [1049128745] = 39, [1049300824] = 446, [1049985283] = 473, [1050303494] = 279, [1050632002] = 491,
	[1052290122] = 341, [1053483600] = 40, [1054385604] = 10, [1055151401] = 273, [1057085275] = 107, [1057207175] = 188,
	[1058159771] = 451, [1058746237] = 421, [1058828503] = 50, [1060190435] = 284, [1061026485] = 384, [1061505989] = 441,
	[1062205487] = 311, [1062604977] = 218, [1063074299] = 51, [1063204560] = 352, [1064493985] = 67, [1065170813] = 229,
	[1066641818] = 84, [1067604364] = 236, [1070289434] = 429, [1070459407] = 299, [1072135116] = 3, [1073003672] = 306,
	[1073204674] = 312, [1074955812] = 485, [1076434685] = 276, [1076767063] = 81, [1077104629] = 124, [1077661689] = 341,
	[1078937098] = 324, [1079713633] = 174, [1080132947] = 429, [1081199632] = 158, [1081966402] = 402, [1083004043] = 354,
	[1083042499] = 118, [1084554553] = 458, [1084818053] = 64, [1084839024] = 309, [1085592790] = 146, [1087578319] = 391,
	[1087591248] = 84, [1088111417] = 437, [1090011724] = 143, [1091221527] = 394, [1092840750] = 374, [1093953684] = 1,
	[1094565832] = 224, [1094769687] = 163, [1096148565] = 68, [1096257053] = 153, [1096749199] = 134, [1097800749] = 425,
	[1097863816] = 121, [1100048683] = 433, [1100380250] = 369, [1100626871] = 1, [1100853514] = 357, [1100983793] = 395,
	[1101027264] = 283, [1103405556] = 120, [1105304225] = 271, [1105428856] = 303, [1108081600] = 439, [1108533260] = 257,
	[1108984786] = 18, [1109378881] = 54, [1109430624] = 353, [1110961243] = 468, [1112028338] = 236, [1113316770] = 33,
	[1114431479] = 95, [1114615750] = 126, [1116387633] = 311, [1117021496] = 280, [1117233805] = 365, [1117379648] = 349,
	[1117486618] = 52, [1117650809] = 203, [1117936980] = 420, [1119487034] = 255, [1119505946] = 474, [1120193795] = 479,
	[1121620782] = 303, [1123199608] = 247, [1124027765] = 176, [1125672125] = 73, [1125902303] = 317, [1126181827] = 44,
	[1127553094] = 435, [1128246731] = 250, [1129841289] = 456, [1130680048] = 42, [1131595194] = 448, [1131738856] = 253,
	[1133100193] = 241, [1133798907] = 299, [1133963463] = 122, [1134335386] = 406, [1134666697] = 332, [1134957889] = 140,
	[1135194388] = 202, [1135875824] = 418, [1136557545] = 25, [1136642485] = 251, [1138060658] = 405, [1140136716] = 240,
	[1140526383] = 307, [1141157665] = 396, [1141382555] = 78, [1141826126] = 57, [1142199261] = 12, [1143131405] = 304,
	[1143204748] = 238, [1144045078] = 94, [1145551521] = 214, [1150628375] = 302, [1150982498] = 79, [1151306824] = 274,
	[1152294519] = 196, [1152976620] = 76, [1157329308] = 377, [1157395469] = 209, [1157439873] = 416, [1160258047] = 151,
	[1160293674] = 210, [1160532748] = 37, [1160631449] = 282, [1161401581] = 256, [1162240557] = 144, [1162797367] = 364,
	[1164200999] = 288, [1165084813] = 272, [1165358210] = 234, [1166410662] = 16, [1168720052] = 49, [1169972221] = 339,
	[1170135303] = 470, [1171050429] = 179, [1173320561] = 16, [1173656854] = 485, [1173881783] = 305, [1174566177] = 455,
	[1174787955] = 6, [1175070171] = 81, [1177457478] = 354, [1178412136] = 68, [1180125948] = 17, [1180142596] = 371,
	[1180552104] = 268, [1180626803] = 275, [1180734375] = 3, [1181842728] = 392, [1182014866] = 123, [1183221550] = 103,
	[1183390609] = 437, [1183538225] = 378, [1185616600] = 63, [1186094057] = 123, [1188161215] = 205, [1191343432] = 366,
	[1192559660] = 253, [1193994934] = 300, [1194310681] = 457, [1195359637] = 368, [1196531552] = 482, [1199054881] = 442,
	[1199174033] = 87, [1199335714] = 268, [1201232440] = 6, [1205458059] = 256, [1206001377] = 182, [1206331960] = 133,
	[1209274842] = 88, [1212553570] = 488, [1212763314] = 475, [1212888795] = 6, [1213286761] = 182, [1215632487] = 292,
	[1216957039] = 40, [1217089408] = 364, [1218359066] = 176, [1218832322] = 95, [1220167116] = 235, [1221146434] = 452,
	[1222970741] = 310, [1223754991] = 170, [1223915298] = 464, [1226657045] = 74, [1227226481] = 118, [1227413570] = 42,
	[1228063876] = 437, [1228437715] = 431, [1232101464] = 452, [1233290115] = 423, [1233806683] = 134, [1235195677] = 166,
	[1236244879] = 178, [1236524659] = 76, [1236790806] = 223, [1238081417] = 125, [1238795487] = 38, [1239338584] = 47,
	[1239618199] = 425, [1240090465] = 163, [1240398034] = 288, [1240696853] = 280, [1242242952] = 45, [1242503214] = 234,
	[1243780397] = 349, [1244254343] = 445, [1244531032] = 229, [1245372561] = 310, [1246416477] = 314, [1247273646] = 326,
	[1247337801] = 187, [1247483415] = 176, [1248143156] = 189, [1248159659] = 442, [1248263366] = 463, [1249147878] = 395,
	[1249899916] = 272, [1250282326] = 211, [1251036055] = 242, [1255038070] = 126, [1256448939] = 184, [1256646685] = 7,
	[1257317902] = 247, [1259197696] = 203, [1259277062] = 29, [1259823176] = 255, [1260038844] = 477, [1260314521] = 101,
	[1261197186] = 468, [1261848628] = 65, [1262052392] = 433, [1262863065] = 374, [1262972837] = 410, [1263997995] = 293,
	[1264667422] = 171, [1266976619] = 477, [1269117209] = 464, [1269390849] = 323, [1269403446] = 470, [1270186005] = 297,
	[1270978326] = 74, [1271562020] = 338, [1272174000] = 258, [1274086711] = 137, [1276335992] = 298, [1276731560] = 238,
	[1276964305] = 137, [1278684594] = 352, [1279031096] = 219, [1279888659] = 236, [1280551509] = 237, [1280926789] = 179,
	[1281971229] = 36, [1283708770] = 26, [1284472646] = 291, [1285316084] = 436, [1286516125] = 22, [1289743389] = 167,
	[1292741295] = 18, [1293108129] = 52, [1293926467] = 389, [1296908621] = 111, [1299595076] = 428, [1299685720] = 306,
	[1301966371] = 363, [1302207491] = 461, [1302345180] = 274, [1303340326] = 38, [1304073702] = 423, [1304309327] = 390,
	[1304863962] = 37, [1306455654] = 194, [1306597212] = 428, [1307140197] = 309, [1307291178] = 273, [1308544175] = 197,
	[1308755325] = 14, [1309713963] = 151, [1310337488] = 265, [1310427610] = 296, [1310984121] = 418, [1313350276] = 368,
	[1313789731] = 145, [1314667201] = 160, [1314783678] = 223, [1314966104] = 459, [1315613888] = 224, [1316325655] = 36,
	[1316510993] = 473, [1319121879] = 447, [1320367047] = 181, [1322001238] = 270, [1324162298] = 154, [1324530634] = 4,
	[1324626923] = 306, [1325671703] = 482, [1326299310] = 156, [1327298597] = 316, [1327569682] = 152, [1334998249] = 255,
	[1336692402] = 13, [1336780613] = 220, [1336944237] = 392, [1337077835] = 156, [1341309331] = 67, [1341914091] = 93,
	[1342283531] = 308, [1342515292] = 74, [1343614299] = 202, [1343934060] = 450, [1344067787] = 161, [1344143063] = 380,
	[1344270331] = 401, [1345368575] = 102, [1345398210] = 32, [1345829658] = 422, [1345976816] = 422, [1346236163] = 108,
	[1348049792] = 376, [1348598027] = 361, [1349099340] = 226, [1349772151] = 158, [1350756187] = 50, [1351685682] = 172,
	[1351764287] = 481, [1351804830] = 452, [1352191663] = 200, [1352290345] = 478, [1353873662] = 398, [1354216808] = 144,
	[1357134629] = 41, [1357525483] = 182, [1358386707] = 341, [1358442627] = 106, [1359828270] = 416, [1362522415] = 388,
	[1364667123] = 274, [1364804552] = 448, [1367412856] = 346, [1369047227] = 104, [1370740077] = 455, [1371029706] = 338,
	[1371193955] = 363, [1373839533] = 47, [1375103987] = 426, [1375653317] = 28, [1376086040] = 141, [1377318997] = 460,
	[1377865462] = 160, [1378258182] = 45, [1379165701] = 425, [1385125927] = 89, [1385219963] = 359, [1385348737] = 221,
	[1385483787] = 121, [1386612600] = 457, [1387788435] = 105, [1387931197] = 216, [1387958872] = 479, [1388218912] = 8,
	[1388577199] = 430, [1389331994] = 290, [1389606201] = 160, [1390456186] = 188, [1390685165] = 2, [1391872374] = 340,
	[1394081743] = 49, [1395103851] = 214, [1395562718] = 61, [1396940181] = 227, [1396993614] = 27, [1397507958] = 380,
	[1397723446] = 70, [1398994091] = 154, [1401939534] = 354, [1402518644] = 403, [1403858784] = 448, [1404890029] = 248,
	[1405774571] = 450, [1406580817] = 355, [1407030746] = 93, [1407269666] = 449, [1407471648] = 405, [1408507220] = 153,
	[1408667051] = 215, [1408718349] = 378, [1409320547] = 234, [1409642545] = 202, [1410916263] = 230, [1413480250] = 427,
	[1413625766] = 268, [1414993351] = 344, [1417229148] = 205, [1418258422] = 68, [1420569579] = 45, [1420818027] = 416,
	[1421022605] = 122, [1421303597] = 385, [1422247722] = 448, [1423494676] = 423, [1423943254] = 400, [1424357266] = 308,
	[1424906250] = 217, [1425059406] = 239, [1425302117] = 236, [1426308655] = 21, [1426386864] = 70, [1426847074] = 395,
	[1427007212] = 86, [1427101234] = 157, [1427898306] = 274, [1428914780] = 349, [1430058086] = 373, [1432381198] = 407,
	[1432580775] = 58, [1433925367] = 319, [1434973327] = 222, [1435952751] = 244, [1436210215] = 445, [1436595445] = 409,
	[1438173983] = 254, [1438899242] = 53, [1440789041] = 133, [1441842709] = 53, [1442410512] = 22, [1444458423] = 97,
	[1445360344] = 86, [1447668991] = 399, [1448552602] = 18, [1450548963] = 211, [1450954350] = 101, [1453251459] = 368,
	[1453603526] = 462, [1454656858] = 379, [1456575721] = 65, [1457145782] = 420, [1457501669] = 419, [1459807180] = 131,
	[1459975851] = 476, [1460832159] = 93, [1461604352] = 371, [1463778596] = 145, [1464063737] = 46, [1464135564] = 248,
	[1464291488] = 270, [1464868733] = 262, [1465035119] = 383, [1467901944] = 18, [1469133670] = 10, [1470862899] = 44,
	[1470895744] = 97, [1471172334] = 460, [1473549119] = 10, [1474939529] = 346, [1475027116] = 140, [1475100228] = 352,
	[1477677444] = 60, [1477907866] = 30, [1478778507] = 228, [1480984898] = 404, [1481043364] = 216, [1482402585] = 322,
	[1482689220] = 149, [1483616804] = 224, [1484987227] = 141, [1485046431] = 156, [1487047951] = 111, [1487472891] = 408,
	[1490077765] = 76, [1491150385] = 439, [1492909922] = 122, [1494824005] = 103, [1497167308] = 158, [1497783732] = 7,
	[1498346671] = 340, [1498751864] = 427, [1499095093] = 260, [1500099977] = 14, [1500710160] = 313, [1502522751] = 372,
	[1505639355] = 209, [1508904690] = 293, [1509655081] = 83, [1509803273] = 21, [1509957302] = 373, [1512254826] = 359,
	[1512900709] = 136, [1517663240] = 277, [1518313409] = 161, [1519280333] = 1, [1519538198] = 297, [1519946436] = 137,
	[1520740173] = 207, [1520799895] = 284, [1520856168] = 483, [1523356967] = 311, [1523941765] = 410, [1524423776] = 225,
	[1524822449] = 150, [1524904081] = 142, [1525088709] = 358, [1528772081] = 401, [1528909097] = 488, [1529651731] = 267,
	[1529701957] = 197, [1531538864] = 220, [1531763282] = 354, [1536666263] = 296, [1536836195] = 390, [1537691049] = 396,
	[1539635659] = 70, [1539714240] = 169, [1541013982] = 424, [1541673070] = 407, [1541934283] = 302, [1542125114] = 376,
	[1543060296] = 36, [1544690717] = 320, [1545725905] = 466, [1546376553] = 468, [1546609733] = 285, [1547987166] = 128,
	[1549202254] = 458, [1549311281] = 232, [1549796136] = 264, [1550064203] = 72, [1550107859] = 194, [1550657865] = 223,
	[1550726318] = 436, [1552934898] = 175, [1553276648] = 171, [1554355524] = 421, [1554972527] = 264, [1555533776] = 475,
	[1555856268] = 316, [1556571555] = 256, [1556984378] = 213, [1557433990] = 391, [1557953898] = 477, [1558644162] = 254,
	[1558971591] = 181, [1560092631] = 192, [1562154025] = 182, [1562522567] = 359, [1563851975] = 66, [1563905369] = 49,
	[1564601164] = 269, [1566399683] = 130, [1567107331] = 318, [1567381925] = 189, [1568112158] = 130, [1569620267] = 138,
	[1571076186] = 315, [1574088999] = 130, [1574481937] = 20, [1575186424] = 232, [1576325270] = 401, [1577719886] = 131,
	[1580461645] = 248, [1581328771] = 369, [1583607522] = 133, [1584672825] = 136, [1586890674] = 58, [1586906411] = 27,
	[1588362636] = 254, [1588557602] = 445, [1588868866] = 112, [1589066990] = 263, [1590208426] = 80, [1590841831] = 295,
	[1594230830] = 49, [1594759557] = 199, [1595803735] = 218, [1596282115] = 188, [1596901191] = 471, [1598407436] = 5,
	[1601324644] = 50, [1601429190] = 409, [1601714514] = 377, [1602767098] = 451, [1603642979] = 310, [1604587986] = 396,
	[1605933376] = 363, [1607298805] = 332, [1607316669] = 399, [1607677382] = 113, [1608285775] = 309, [1609243501] = 109,
	[1609333911] = 316, [1611132986] = 429, [1611915487] = 238, [1613316505] = 189, [1615002676] = 259, [1617714550] = 330,
	[1617749234] = 457, [1620627970] = 219, [1621991209] = 179, [1624023707] = 237, [1625248997] = 249, [1627012365] = 317,
	[1627217601] = 372, [1627256574] = 231, [1627276552] = 23, [1628076484] = 94, [1628278115] = 413, [1628457631] = 124,
	[1629118137] = 430, [1631108631] = 473, [1631177455] = 150, [1631787475] = 380, [1634110046] = 480, [1634230918] = 273,
	[1634724398] = 11, [1635248045] = 275, [1638150486] = 321, [1638457990] = 147, [1640256553] = 238, [1640323351] = 85,
	[1645052643] = 224, [1646284383] = 441, [1647077179] = 40, [1650356015] = 203, [1651115990] = 407, [1651808034] = 343,
	[1654516997] = 480, [1655675539] = 118, [1656627711] = 179, [1656670980] = 94, [1657097599] = 51, [1658410932] = 26,
	[1658732981] = 261, [1659603758] = 444, [1660263865] = 267, [1662171739] = 40, [1662402380] = 164, [1662755568] = 201,
	[1663577673] = 336, [1663734658] = 100, [1665088638] = 162, [1665804308] = 15, [1666164164] = 229, [1667434208] = 392,
	[1667451219] = 147, [1668761358] = 335, [1669514181] = 489, [1670230662] = 487, [1670303381] = 440, [1672870364] = 315,
	[1673117906] = 446, [1673364413] = 194, [1674303770] = 317, [1676693712] = 483, [1677367011] = 349, [1678045459] = 381,
	[1678401774] = 433, [1680808346] = 447, [1681019875] = 116, [1681162983] = 358, [1681369875] = 5, [1681403658] = 480,
	[1681662076] = 129, [1682135398] = 355, [1683926883] = 460, [1687915868] = 411, [1689250111] = 183, [1690891714] = 201,
	[1691481713] = 139, [1691577678] = 472, [1693210265] = 135, [1694373097] = 491, [1694662746] = 411, [1695436142] = 250,
	[1695803517] = 109, [1695878265] = 127, [1698656054] = 165, [1699719933] = 344, [1700721159] = 91, [1701015894] = 17,
	[1702294919] = 429, [1704991091] = 247, [1705498337] = 353, [1707288151] = 106, [1707309149] = 387, [1708785181] = 392,
	[1710135815] = 3, [1711258643] = 453, [1711872759] = 444, [1712218635] = 265, [1713286591] = 424, [1713516770] = 187,
	[1713799330] = 361, [1715279065] = 171, [1716000731] = 321, [1717136855] = 351, [1718865602] = 469, [1718965382] = 276,
	[1719843846] = 263, [1720164011] = 450, [1720934866] = 273, [1722358195] = 400, [1722980813] = 379, [1724290901] = 441,
	[1724629326] = 481, [1724854655] = 155, [1725708342] = 277, [1725882056] = 408, [1725925081] = 271, [1727053408] = 357,
	[1727314724] = 172, [1728370844] = 476, [1728475715] = 93, [1729363028] = 188, [1729823342] = 3, [1729893056] = 317,
	[1729919633] = 194, [1730135852] = 267, [1731975409] = 8, [1732664234] = 484, [1735136555] = 107, [1738005351] = 184,
	[1738097050] = 396, [1739024562] = 55, [1740435916] = 341, [1740524079] = 118, [1745297992] = 12, [1746476594] = 99,
	[1746554391] = 26, [1747859430] = 117, [1748242483] = 458, [1748791630] = 39, [1751525876] = 77, [1752410151] = 162,
	[1754266366] = 346, [1754812723] = 349, [1755288385] = 163, [1755695857] = 16, [1755849049] = 323, [1757645112] = 439,
	[1759646316] = 406, [1760448045] = 26, [1760859123] = 479, [1761243477] = 437, [1761526003] = 332, [1761872437] = 331,
	[1763698239] = 85, [1763859069] = 175, [1764155965] = 447, [1767102357] = 158, [1767666062] = 251, [1769899532] = 128,
	[1770031990] = 117, [1771088814] = 373, [1773373539] = 219, [1774438945] = 221, [1774871510] = 340, [1776889411] = 103,
	[1776970006] = 345, [1780247462] = 174, [1780460430] = 254, [1780549130] = 271, [1783235313] = 303, [1783348646] = 2,
	[1783893982] = 343, [1785894709] = 353, [1786261182] = 43, [1790193167] = 307, [1791305018] = 192, [1792069615] = 171,
	[1792157765] = 154, [1792184018] = 59, [1792238830] = 106, [1794358177] = 240, [1794732371] = 361, [1795772111] = 301,
	[1796157603] = 138, [1796941503] = 196, [1798346898] = 164, [1798699912] = 1, [1798871310] = 74, [1799064106] = 349,
	[1800280496] = 34, [1800577388] = 335, [1801357284] = 467, [1802645229] = 185, [1803901363] = 29, [1803933988] = 339,
	[1804092675] = 428, [1806116769] = 95, [1807120774] = 310, [1807508123] = 162, [1807797046] = 115, [1807988716] = 355,
	[1808874251] = 35, [1810067676] = 150, [1810098223] = 449, [1812137501] = 90, [1814384758] = 412, [1814946516] = 313,
	[1815265468] = 351, [1816549953] = 356, [1821509116] = 298, [1823620151] = 272, [1824017342] = 242, [1824281485] = 439,
	[1825014375] = 63, [1826105025] = 393, [1827391845] = 433, [1828247815] = 79, [1828712371] = 27, [1830085219] = 287,
	[1830720929] = 382, [1831691011] = 410, [1832180024] = 127, [1832466421] = 478, [1833671972] = 451, [1834777326] = 248,
	[1835907454] = 266, [1837264463] = 343, [1837549509] = 112, [1838371281] = 482, [1839263389] = 197, [1840643097] = 346,
	[1840672094] = 143, [1841164496] = 68, [1841973963] = 46, [1842054507] = 271, [1843459116] = 124, [1843548180] = 98,
	[1843736322] = 92, [1844405829] = 381, [1844475888] = 44, [1845706479] = 346, [1845837977] = 193, [1846334904] = 206,
	[1847627498] = 83, [1847703311] = 381, [1848239126] = 89, [1848818152] = 38, [1849246338] = 227, [1852036131] = 157,
	[1852687102] = 449, [1852733968] = 336, [1853209436] = 291, [1855428598] = 400, [1856107838] = 236, [1856652108] = 23,
	[1857315511] = 460, [1857515393] = 362, [1857648220] = 80, [1859630400] = 202, [1860326109] = 47, [1862002506] = 373,
	[1862339040] = 294, [1862354280] = 177, [1863448085] = 309, [1865043400] = 164, [1867369259] = 214, [1868668168] = 38,
	[1869384225] = 266, [1869588379] = 305, [1872140669] = 376, [1872334721] = 338, [1872361295] = 136, [1873729049] = 192,
	[1874178032] = 75, [1874946881] = 98, [1875642658] = 205, [1877090189] = 177, [1878034543] = 347, [1878129116] = 389,
	[1878840411] = 145, [1879668713] = 51, [1880920262] = 1, [1881135178] = 256, [1881207324] = 48, [1889545476] = 96,
	[1891128369] = 290, [1891892607] = 200, [1893113426] = 432, [1893663688] = 291, [1894840770] = 417, [1896435773] = 347,
	[1896946342] = 8, [1897487233] = 412, [1898640540] = 150, [1900432252] = 384, [1901215867] = 234, [1902100148] = 454,
	[1902206483] = 408, [1903355188] = 123, [1904537109] = 302, [1904849257] = 398, [1905201744] = 399, [1905328714] = 390,
	[1906690001] = 98, [1906719182] = 24, [1909176902] = 158, [1909662579] = 18, [1912708247] = 386, [1913119054] = 238,
	[1913697165] = 188, [1915046541] = 330, [1915164823] = 398, [1915793558] = 170, [1916417975] = 485, [1916778240] = 167,
	[1917708976] = 15, [1918099373] = 398, [1919073149] = 104, [1919924025] = 286, [1920940716] = 366, [1921376878] = 356,
	[1922622277] = 182, [1923092117] = 398, [1924137188] = 175, [1925033155] = 401, [1925566287] = 251, [1925588361] = 22,
	[1926307538] = 465, [1926803304] = 418, [1927421811] = 258, [1929335790] = 445, [1929838992] = 321, [1932176124] = 279,
	[1933104254] = 304, [1933167806] = 469, [1933791492] = 219, [1935033597] = 75, [1935389813] = 444, [1936413336] = 44,
	[1937891050] = 199, [1938173359] = 421, [1938392557] = 367, [1938630159] = 114, [1939666443] = 430, [1940219671] = 321,
	[1940415326] = 93, [1940737916] = 425, [1942267602] = 125, [1943764602] = 255, [1946383993] = 95, [1946783517] = 263,
	[1947475308] = 457, [1949010734] = 174, [1949449045] = 223, [1950101074] = 4, [1950367527] = 44, [1950560279] = 62,
	[1950937337] = 347, [1952851700] = 443, [1954079049] = 410, [1954558163] = 378, [1957203136] = 367, [1957739891] = 334,
	[1958949741] = 323, [1959901934] = 350, [1960308723] = 141, [1962778087] = 180, [1963316401] = 439, [1963421152] = 214,
	[1966813884] = 158, [1968622992] = 6, [1971887950] = 422, [1973324311] = 367, [1973548205] = 4, [1975970771] = 425,
	[1977169993] = 366, [1977991846] = 285, [1979507615] = 186, [1980418557] = 443, [1981112453] = 46, [1981949710] = 116,
	[1982833265] = 129, [1982837780] = 102, [1984593668] = 222, [1985767584] = 446, [1985913268] = 71, [1986886648] = 187,
	[1987235878] = 314, [1987669226] = 225, [1988090099] = 371, [1988187100] = 213, [1989379037] = 331, [1989643502] = 312,
	[1992408673] = 289, [1993694802] = 191, [1995910386] = 420, [1997777498] = 265, [1997966346] = 248, [1998614326] = 313,
	[2000185330] = 182, [2000296257] = 237, [2001016501] = 229, [2001019467] = 372, [2003855186] = 280, [2004553609] = 19,
	[2005648325] = 278, [2007893794] = 65, [2008887393] = 99, [2009982212] = 413, [2010191238] = 489, [2010794947] = 143,
	[2012725271] = 12, [2017003367] = 476, [2019161966] = 95, [2019924315] = 367, [2020645914] = 191, [2021583117] = 69,
	[2021616493] = 122, [2022866187] = 227, [2022942614] = 479, [2023260166] = 327, [2023732173] = 365, [2024363910] = 403,
	[2024663184] = 319, [2025020971] = 214, [2025481566] = 141, [2027119643] = 172, [2028100615] = 188, [2028780615] = 437,
	[2028873451] = 98, [2028881529] = 361, [2029010968] = 456, [2030512647] = 40, [2031493937] = 389, [2032474245] = 355,
	[2032875693] = 178, [2035072574] = 163, [2035179925] = 195, [2036157350] = 97, [2036904156] = 422, [2036944589] = 461,
	[2039202141] = 455, [2041386341] = 487, [2041773916] = 9, [2043471955] = 42, [2043513814] = 311, [2043534669] = 354,
	[2046057846] = 218, [2046572188] = 80, [2047898330] = 30, [2048597955] = 306, [2048618404] = 311, [2049670495] = 52,
	[2049698779] = 191, [2050293814] = 294, [2050347355] = 3, [2050853053] = 24, [2052169623] = 100, [2052242849] = 353,
	[2053980976] = 185, [2054075497] = 331, [2055541825] = 138, [2056143195] = 395, [2056359856] = 371, [2057151322] = 173,
	[2057505158] = 234, [2057771503] = 17, [2058017156] = 407, [2058213173] = 458, [2059193078] = 352, [2059472395] = 43,
	[2060712464] = 73, [2061187845] = 397, [2063464541] = 103, [2064097346] = 462, [2064929863] = 392, [2067216822] = 269,
	[2067798196] = 328, [2069743511] = 403, [2069900416] = 25, [2070565448] = 131, [2072582566] = 333, [2074440778] = 241,
	[2074501289] = 153, [2075345924] = 279, [2076047057] = 82, [2077674991] = 304, [2078293713] = 249, [2078687857] = 485,
	[2079959089] = 194, [2080098367] = 164, [2080752977] = 109, [2080811505] = 335, [2084440926] = 198, [2084565824] = 160,
	[2085206853] = 11, [2086484997] = 57, [2086890406] = 197, [2087001442] = 162, [2087794960] = 14, [2089638089] = 484,
	[2092263280] = 357, [2093005829] = 275, [2093652334] = 241, [2094350771] = 294, [2094581668] = 364, [2095212640] = 211,
	[2095393746] = 205, [2096702513] = 348, [2097412216] = 440, [2097741920] = 305, [2100390046] = 158, [2101164511] = 177,
	[2103862181] = 310, [2105292242] = 119, [2105376187] = 363, [2106043618] = 160, [2107754392] = 41, [2110567688] = 314,
	[2111802232] = 113, [2112436365] = 263, [2113569080] = 7, [2114444678] = 165, [2114627706] = 385, [2117221297] = 318,
	[2119286354] = 402, [2121181297] = 44, [2121971035] = 135, [2122207463] = 190, [2124214551] = 202, [2124388225] = 465,
	[2127071893] = 18, [2128932052] = 167, [2129016886] = 206, [2130358241] = 20, [2130461513] = 281, [2131071240] = 475,
	[2131138470] = 218, [2131738373] = 12, [2131865141] = 413, [2132108619] = 200, [2132452974] = 342, [2132565349] = 342,
	[2133058248] = 334, [2133112298] = 365, [2134778573] = 226, [2135407499] = 287, [2138300899] = 70, [2139722823] = 142,
	[2139904436] = 191, [2141259094] = 261, [2142678360] = 358, [2144024924] = 356, [2147082974] = 409, [2148964941] = 26,
	[2152085784] = 210, [2152450213] = 131, [2152930568] = 157, [2153077231] = 231, [2153386929] = 163, [2154925510] = 416,
	[2156283240] = 77, [2156391930] = 104, [2157593073] = 307, [2158001589] = 388, [2161149277] = 379, [2162174516] = 353,
	[2163977024] = 108, [2164148886] = 430, [2164253893] = 252, [2165212171] = 144, [2165487278] = 489, [2165836932] = 453,
	[2165870710] = 296, [2166111208] = 375, [2168597523] = 20, [2169090431] = 60, [2170476476] = 13, [2171676074] = 35,
	[2172458745] = 34, [2174669273] = 32, [2174753445] = 185, [2175455275] = 155, [2178496597] = 441, [2178999023] = 85,
	[2179401551] = 276, [2179470395] = 415, [2183148657] = 276, [2184014804] = 474, [2184540389] = 105, [2185891544] = 459,
	[2185994264] = 345, [2187264678] = 348, [2187893643] = 375, [2187901217] = 232, [2188550884] = 396, [2189098859] = 431,
	[2190034929] = 57, [2190062816] = 323, [2191129326] = 476, [2192745620] = 65, [2192914146] = 161, [2196676833] = 65,
	[2197149509] = 67, [2198407616] = 110, [2198542418] = 78, [2198550448] = 140, [2201449054] = 123, [2201853398] = 452,
	[2202673751] = 63, [2203795728] = 230, [2204688935] = 173, [2205939573] = 438, [2206239712] = 244, [2206724011] = 471,
	[2207212170] = 209, [2207238197] = 303, [2209204620] = 477, [2209424172] = 325, [2210177530] = 325, [2210183476] = 484,
	[2212351959] = 132, [2213657221] = 463, [2214372058] = 270, [2214427102] = 397, [2214650862] = 256, [2215133276] = 386,
	[2216790331] = 318, [2216962132] = 357, [2217224304] = 335, [2219566856] = 442, [2220671266] = 24, [2222588060] = 334,
	[2223219033] = 483, [2223536432] = 413, [2223911270] = 152, [2226428263] = 375, [2226564557] = 141, [2227055631] = 373,
	[2227250399] = 331, [2229077983] = 358, [2229709441] = 93, [2230002616] = 363, [2230602981] = 275, [2230622390] = 204,
	[2231001241] = 383, [2232784227] = 100, [2232964763] = 92, [2233522537] = 347, [2234064154] = 34, [2234127192] = 5,
	[2235742879] = 107, [2236299533] = 90, [2236739232] = 218, [2237607945] = 52, [2238905790] = 259, [2239643208] = 227,
	[2241645008] = 38, [2242007641] = 391, [2242399278] = 331, [2242431733] = 262, [2247745043] = 282, [2249937662] = 170,
	[2254360419] = 461, [2254659836] = 135, [2255636868] = 103, [2257898239] = 346, [2258215535] = 25, [2258732938] = 452,
	[2262034141] = 220, [2262694945] = 347, [2264186233] = 41, [2265126825] = 244, [2265530423] = 467, [2270657110] = 344,
	[2270761885] = 478, [2270819754] = 343, [2272356006] = 363, [2272379262] = 75, [2273337552] = 176, [2274016369] = 108,
	[2276422689] = 259, [2277260454] = 360, [2277277873] = 346, [2277440770] = 260, [2279575991] = 74, [2279619613] = 414,
	[2281242496] = 446, [2281303471] = 366, [2282229937] = 292, [2286251965] = 381, [2287123443] = 224, [2287826707] = 319,
	[2288553041] = 286, [2290357168] = 403, [2293852781] = 411, [2293967761] = 39, [2294239565] = 268, [2295961605] = 298,
	[2298615574] = 216, [2299445730] = 217, [2299475711] = 20, [2300017401] = 309, [2303120102] = 45, [2303754113] = 269,
	[2303880944] = 305, [2304162982] = 467, [2304322738] = 356, [2307170215] = 14, [2308075754] = 31, [2308489969] = 180,
	[2310252132] = 88, [2310440902] = 424, [2314941081] = 215, [2315521958] = 6, [2315580894] = 96, [2316528993] = 63,
	[2317057984] = 265, [2317379158] = 183, [2322421040] = 82, [2322712564] = 97, [2324499917] = 305, [2328373379] = 400,
	[2328885145] = 170, [2331014163] = 344, [2331050132] = 465, [2331454220] = 332, [2331560404] = 434, [2332006584] = 386,
	[2334978848] = 246, [2335328037] = 362, [2335346764] = 92, [2336995885] = 421, [2339678384] = 91, [2340068777] = 60,
	[2340474974] = 186, [2340667267] = 103, [2341181661] = 195, [2342725490] = 323, [2343261127] = 380, [2343814952] = 328,
	[2344952710] = 252, [2345128932] = 314, [2346844963] = 300, [2348990921] = 206, [2349528723] = 446, [2349975121] = 369,
	[2350757433] = 438, [2351522217] = 217, [2352135411] = 119, [2355799342] = 372, [2356334156] = 66, [2356793477] = 300,
	[2357077406] = 321, [2357227953] = 307, [2358790485] = 43, [2360333388] = 308, [2360885919] = 379, [2362223252] = 52,
	[2363259553] = 86, [2365084755] = 156, [2366898454] = 268, [2367768149] = 375, [2368385312] = 311, [2368429288] = 202,
	[2369219446] = 175, [2369326960] = 360, [2369871119] = 388, [2370612134] = 16, [2371027363] = 17, [2372363678] = 245,
	[2376870710] = 418, [2376962043] = 377, [2377280709] = 114, [2379347518] = 287, [2381512703] = 463, [2383159114] = 423,
	[2387255831] = 354, [2389343009] = 84, [2390870980] = 185, [2390887242] = 354, [2392049959] = 2, [2392227448] = 196,
	[2392252376] = 206, [2392987018] = 335, [2393385699] = 62, [2393422698] = 241, [2393790561] = 452, [2399626520] = 312,
	[2399867418] = 198, [2402246581] = 394, [2402982995] = 177, [2403308629] = 388, [2405468121] = 163, [2406568590] = 478,
	[2408728821] = 11, [2408916184] = 298, [2409904011] = 29, [2410431859] = 443, [2411176188] = 344, [2411913039] = 480,
	[2412705773] = 351, [2413247805] = 365, [2414437524] = 117, [2416567198] = 486, [2417812885] = 48, [2420102316] = 380,
	[2420851383] = 320, [2422131797] = 120, [2423000440] = 251, [2424417937] = 152, [2425411620] = 484, [2426569116] = 357,
	[2426788771] = 488, [2430229472] = 285, [2430322720] = 488, [2431203259] = 35, [2431204018] = 61, [2432405439] = 472,
	[2435348132] = 291, [2436179063] = 162, [2436556439] = 239, [2436896916] = 473, [2437308052] = 15, [2437344203] = 213,
	[2437581599] = 296, [2439428406] = 149, [2439701251] = 29, [2439943203] = 212, [2439988036] = 359, [2441138781] = 187,
	[2441584121] = 171, [2442779499] = 79, [2443504066] = 318, [2444320747] = 456, [2445218116] = 426, [2445794507] = 147,
	[2445941058] = 414, [2447632476] = 116, [2448561749] = 125, [2448999201] = 190, [2449578149] = 228, [2449832634] = 305,
	[2450454189] = 236, [2452808146] = 148, [2453209615] = 11, [2453388458] = 334, [2456160611] = 338, [2456514449] = 453,
	[2456579573] = 265, [2459174365] = 282, [2461874552] = 176, [2463098510] = 25, [2463690051] = 297, [2464453604] = 260,
	[2464577710] = 246, [2468841443] = 188, [2470927862] = 226, [2472900739] = 292, [2473983127] = 46, [2474614777] = 228,
	[2475408350] = 332, [2475886474] = 293, [2475990396] = 230, [2476829247] = 160, [2477590494] = 310, [2477909753] = 8,
	[2478129852] = 474, [2478189016] = 291, [2479740045] = 7, [2482605692] = 263, [2483388154] = 416, [2483592182] = 235,
	[2484551591] = 243, [2485181401] = 192, [2485264749] = 140, [2486783322] = 104, [2487002606] = 377, [2487383390] = 469,
	[2488266830] = 446, [2489791673] = 262, [2491664645] = 338, [2492037440] = 204, [2492432694] = 368, [2493575532] = 314,
	[2494302915] = 458, [2494328891] = 69, [2494399360] = 431, [2494583535] = 369, [2494957643] = 152, [2495281049] = 137,
	[2496448651] = 58, [2500667815] = 246, [2500710307] = 331, [2503074658] = 417, [2503910745] = 74, [2505839267] = 299,
	[2506135236] = 91, [2507150314] = 187, [2507415505] = 91, [2508263585] = 234, [2508388701] = 261, [2508931935] = 350,
	[2509613866] = 129, [2509678304] = 293, [2511248827] = 269, [2511666834] = 89, [2512363330] = 391, [2513213607] = 345,
	[2513460586] = 127, [2515672518] = 33, [2517069610] = 392, [2518092722] = 128, [2518308813] = 364, [2518689604] = 435,
	[2519447575] = 180, [2519500341] = 288, [2519562582] = 116, [2519872193] = 477, [2521107925] = 325, [2522512431] = 222,
	[2523704987] = 290, [2525840355] = 136, [2528949697] = 220, [2529397267] = 407, [2529779467] = 230, [2531328530] = 90,
	[2532273269] = 7, [2532339793] = 408, [2536318336] = 55, [2538200302] = 460, [2539055750] = 267, [2540290441] = 291,
	[2548023563] = 110, [2548518839] = 308, [2548573801] = 102, [2549641415] = 398, [2550307363] = 447, [2551038877] = 192,
	[2551445034] = 57, [2551450116] = 66, [2552816698] = 270, [2553722720] = 366, [2554848737] = 383, [2555781896] = 448,
	[2556800002] = 371, [2557578725] = 237, [2558102088] = 124, [2558559558] = 25, [2559487149] = 435, [2560788515] = 337,
	[2561570643] = 126, [2562351392] = 396, [2562750491] = 63, [2563131419] = 135, [2568481511] = 230, [2568682514] = 414,
	[2569104589] = 480, [2569625864] = 422, [2571358656] = 217, [2572215659] = 377, [2572658436] = 123, [2579356335] = 272,
	[2580144297] = 130, [2580341438] = 162, [2580513324] = 277, [2580545343] = 25, [2581007957] = 124, [2581498112] = 320,
	[2581746267] = 278, [2582365878] = 480, [2582505772] = 34, [2583174142] = 272, [2584045350] = 132, [2584515700] = 351,
	[2584806325] = 386, [2585960730] = 404, [2586127954] = 440, [2586422887] = 101, [2586451304] = 10, [2586992987] = 341,
	[2587095918] = 153, [2588382606] = 92, [2589112803] = 192, [2589500397] = 87, [2591179391] = 62, [2593660304] = 482,
	[2593784421] = 172, [2597388352] = 483, [2599599336] = 489, [2599960868] = 37, [2600391781] = 266, [2600634636] = 453,
	[2601529898] = 42, [2603676762] = 55, [2605139151] = 3, [2605376686] = 331, [2605542875] = 127, [2606850249] = 92,
	[2608346758] = 409, [2608347177] = 219, [2608389599] = 159, [2609022969] = 382, [2609273322] = 179, [2609624068] = 246,
	[2610609045] = 427, [2612959115] = 435, [2613362603] = 370, [2613430997] = 469, [2613950819] = 415, [2614161871] = 34,
	[2614608229] = 105, [2616300632] = 142, [2617787855] = 140, [2620195338] = 251, [2620227689] = 481, [2621568239] = 489,
	[2624318286] = 304, [2625000886] = 137, [2626170427] = 444, [2626510701] = 254, [2626897667] = 62, [2627070464] = 327,
	[2627462485] = 406, [2628247064] = 145, [2629660165] = 118, [2630084627] = 55, [2630177856] = 128, [2630534281] = 279,
	[2635024445] = 124, [2635150071] = 47, [2636659688] = 430, [2637081533] = 384, [2638183743] = 283, [2638919519] = 253,
	[2639530786] = 335, [2639907071] = 450, [2640137163] = 296, [2640667162] = 52, [2640687964] = 20, [2640926075] = 249,
	[2641179318] = 310, [2641251785] = 195, [2642128642] = 77, [2642372576] = 126, [2643931372] = 97, [2645036015] = 366,
	[2645785023] = 461, [2646430928] = 153, [2649125027] = 284, [2649234125] = 110, [2649802940] = 319, [2650608080] = 152,
	[2652320248] = 25, [2652941875] = 435, [2653358892] = 380, [2654769811] = 288, [2654878595] = 472, [2655661638] = 184,
	[2656594698] = 76, [2659030241] = 1, [2659285620] = 239, [2659293491] = 394, [2659404582] = 183, [2660041658] = 226,
	[2660475167] = 427, [2660618225] = 129, [2660835411] = 126, [2662544725] = 103, [2665464989] = 99, [2666234897] = 247,
	[2666441693] = 267, [2666755284] = 32, [2668753918] = 304, [2668834075] = 81, [2671472858] = 61, [2673287157] = 83,
	[2675357770] = 88, [2679212776] = 23, [2679510939] = 187, [2680690573] = 89, [2681066222] = 155, [2681420083] = 463,
	[2682041502] = 34, [2683409454] = 290, [2684818051] = 207, [2687755319] = 96, [2687941285] = 310, [2688192022] = 161,
	[2689331335] = 463, [2689490559] = 316, [2689535385] = 391, [2689644617] = 306, [2689906956] = 364, [2690694636] = 423,
	[2690777493] = 42, [2691671336] = 189, [2691858891] = 77, [2693489705] = 462, [2693987476] = 465, [2695401494] = 431,
	[2695970305] = 67, [2696149334] = 413, [2696189255] = 414, [2696796982] = 33, [2696803749] = 343, [2697394416] = 74,
	[2700366400] = 366, [2700519840] = 7, [2700615662] = 414, [2702800086] = 65, [2703477740] = 305, [2704634836] = 81,
	[2705794809] = 145, [2708251443] = 221, [2709087745] = 178, [2709693379] = 279, [2711556139] = 168, [2712106459] = 50,
	[2712797905] = 169, [2713497466] = 329, [2713761677] = 72, [2714714113] = 69, [2716103407] = 264, [2716655515] = 78,
	[2717178957] = 465, [2717758023] = 259, [2720756708] = 173, [2720937150] = 370, [2721215239] = 239, [2722421556] = 31,
	[2722720005] = 15, [2723729935] = 294, [2726421947] = 61, [2726460319] = 42, [2726809554] = 199, [2726818019] = 228,
	[2728205714] = 298, [2729386770] = 434, [2730152604] = 135, [2730275432] = 59, [2732096900] = 18, [2733189353] = 336,
	[2733733752] = 394, [2734792800] = 373, [2734897538] = 42, [2735438692] = 164, [2735627428] = 153, [2735770329] = 311,
	[2736687795] = 169, [2740592094] = 191, [2746148742] = 314, [2747535964] = 341, [2748177915] = 397, [2748640862] = 434,
	[2749857943] = 245, [2750437741] = 48, [2750776075] = 362, [2750807893] = 144, [2751363216] = 274, [2751402454] = 32,
	[2751784635] = 440, [2752707334] = 56, [2753064243] = 403, [2753407274] = 438, [2753597652] = 377, [2754858550] = 37,
	[2755043151] = 378, [2755364856] = 6, [2755835149] = 339, [2755987429] = 181, [2755997346] = 358, [2757572580] = 189,
	[2757576980] = 369, [2757704961] = 90, [2759366177] = 260, [2759640297] = 457, [2760443053] = 358, [2760785309] = 289,
	[2762437064] = 390, [2765050524] = 62, [2766163433] = 140, [2767610052] = 287, [2768716812] = 142, [2768911944] = 356,
	[2770160761] = 77, [2770732192] = 31, [2771665160] = 241, [2772980253] = 86, [2774631230] = 325, [2775412987] = 279,
	[2776369376] = 222, [2777106824] = 259, [2777612198] = 216, [2780770753] = 352, [2780791965] = 282, [2781408981] = 364,
	[2782073140] = 197, [2782353906] = 394, [2783880939] = 232, [2784084284] = 99, [2784247661] = 420, [2788298016] = 309,
	[2788576033] = 416, [2790095280] = 320, [2790602900] = 4, [2790634436] = 462, [2794649205] = 234, [2795160758] = 84,
	[2796024340] = 464, [2797651212] = 21, [2798157943] = 248, [2799025697] = 131, [2801906629] = 278, [2802345855] = 80,
	[2803065901] = 397, [2804878652] = 408, [2806000148] = 33, [2806229472] = 99, [2807807952] = 390, [2810930107] = 244,
	[2812505438] = 112, [2814612002] = 328, [2818253534] = 360, [2818376012] = 384, [2819561377] = 180, [2820711620] = 196,
	[2820978486] = 337, [2821162385] = 102, [2822572035] = 66, [2822853548] = 8, [2823760319] = 43, [2824615267] = 20,
	[2824870299] = 154, [2825106097] = 255, [2825527963] = 134, [2825737416] = 296, [2826528100] = 32, [2828721760] = 128,
	[2829501828] = 138, [2829737582] = 479, [2829988336] = 279, [2831859467] = 274, [2833151958] = 491, [2834884084] = 446,
	[2835738178] = 216, [2835803682] = 297, [2835961130] = 297, [2836376353] = 464, [2836962017] = 8, [2840186005] = 64,
	[2840190789] = 5, [2840473890] = 12, [2840812814] = 297, [2841452956] = 378, [2841900602] = 461, [2842457319] = 168,
	[2844121094] = 12, [2844846266] = 396, [2846434049] = 129, [2846445704] = 364, [2848433285] = 156, [2848893590] = 48,
	[2849276704] = 113, [2850221795] = 316, [2850873138] = 329, [2851808134] = 406, [2851818194] = 490, [2852628423] = 76,
	[2853664595] = 102, [2854455551] = 301, [2855395026] = 98, [2855858933] = 70, [2857488240] = 417, [2858797136] = 201,
	[2860413236] = 276, [2860538941] = 68, [2863546799] = 145, [2864058369] = 299, [2865740774] = 22, [2867064291] = 473,
	[2867479259] = 152, [2868393238] = 379, [2870118425] = 16, [2871137169] = 317, [2871631290] = 183, [2873999615] = 108,
	[2875054469] = 121, [2876273712] = 87, [2876311586] = 50, [2876808705] = 41, [2878175544] = 87, [2880300055] = 134,
	[2881565832] = 463, [2882196665] = 123, [2883317614] = 414, [2884157428] = 451, [2886812066] = 244, [2888019559] = 227,
	[2888068293] = 203, [2888379713] = 30, [2888606409] = 263, [2888644843] = 55, [2888832503] = 264, [2889280747] = 10,
	[2891320488] = 154, [2891962523] = 312, [2892713989] = 289, [2894637645] = 442, [2894672374] = 412, [2896207920] = 428,
	[2897957592] = 154, [2898003297] = 482, [2898717691] = 146, [2899677154] = 198, [2899995494] = 240, [2900303488] = 327,
	[2901279180] = 228, [2902172946] = 322, [2902826406] = 422, [2903603203] = 291, [2905011030] = 153, [2905515681] = 466,
	[2907428328] = 39, [2908741025] = 389, [2908988938] = 103, [2909756120] = 66, [2909973507] = 449, [2910589784] = 262,
	[2911542289] = 454, [2915516156] = 470, [2917923385] = 159, [2918285820] = 111, [2921510275] = 17, [2921762141] = 143,
	[2922138275] = 17, [2922544464] = 462, [2923463127] = 116, [2925632145] = 430, [2925664566] = 208, [2925814127] = 281,
	[2929147642] = 482, [2929270190] = 372, [2930583552] = 289, [2930815980] = 54, [2931475022] = 367, [2932548185] = 451,
	[2937340209] = 51, [2937564066] = 170, [2938021106] = 278, [2938058877] = 107, [2938188319] = 72, [2940800513] = 301,
	[2941077863] = 399, [2941967179] = 324, [2943308827] = 199, [2944337503] = 106, [2946062864] = 429, [2946319624] = 384,
	[2946893471] = 132, [2946958963] = 474, [2948469068] = 319, [2949571091] = 173, [2950594399] = 20, [2951407067] = 48,
	[2953042598] = 490, [2953256160] = 492, [2953547349] = 485, [2953995229] = 62, [2958007211] = 80, [2959318606] = 439,
	[2960538977] = 204, [2961096159] = 99, [2961693141] = 407, [2961880527] = 226, [2962426990] = 149, [2963951021] = 7,
	[2965282572] = 350, [2965763078] = 374, [2968341775] = 167, [2968473125] = 492, [2968786059] = 30, [2970872949] = 20,
	[2971891877] = 286, [2972413883] = 378, [2973339686] = 428, [2975192269] = 363, [2975536379] = 273, [2976019091] = 209,
	[2976794674] = 198, [2977251863] = 159, [2977778431] = 236, [2978414905] = 104, [2979594819] = 194, [2980439878] = 9,
	[2980996006] = 251, [2981203727] = 117, [2981370296] = 205, [2982113531] = 39, [2983432667] = 352, [2984162284] = 108,
	[2984282541] = 301, [2985878444] = 355, [2986042292] = 481, [2986335894] = 166, [2986364476] = 415, [2986738074] = 37,
	[2987423198] = 24, [2988807605] = 449, [2989677534] = 413, [2990496874] = 333, [2993720719] = 482, [2995203658] = 438,
	[2996863072] = 423, [2998031625] = 277, [2998296137] = 81, [2999230935] = 93, [2999668200] = 413, [2999854281] = 138,
	[3000840161] = 139, [3001314922] = 386, [3002942604] = 53, [3004552515] = 55, [3006012439] = 186, [3006827041] = 108,
	[3007116394] = 257, [3007282507] = 185, [3007316467] = 378, [3009045812] = 89, [3009565316] = 231, [3009722153] = 124,
	[3012317969] = 404, [3013027625] = 180, [3013172555] = 194, [3013342660] = 291, [3013548221] = 402, [3015151178] = 205,
	[3015514442] = 431, [3015760521] = 365, [3016047878] = 485, [3017651416] = 406, [3018453750] = 236, [3018971272] = 212,
	[3019575985] = 13, [3022897058] = 204, [3024115167] = 75, [3024750053] = 59, [3026272626] = 45, [3026388913] = 376,
	[3027200876] = 488, [3027864318] = 204, [3028894131] = 286, [3029114268] = 451, [3029139580] = 381, [3030939569] = 400,
	[3031899763] = 469, [3035086169] = 208, [3037321566] = 76, [3040647756] = 378, [3041064829] = 115, [3041406548] = 419,
	[3042831069] = 473, [3044053122] = 201, [3045954569] = 393, [3046369027] = 245, [3047726212] = 262, [3048933961] = 474,
	[3052006778] = 403, [3055318950] = 448, [3059393454] = 436, [3061332088] = 237, [3063197157] = 313, [3067208629] = 294,
	[3067489084] = 260, [3067667004] = 82, [3068264838] = 100, [3068267092] = 146, [3068807126] = 199, [3070041236] = 424,
	[3071806281] = 258, [3073738536] = 90, [3073941855] = 311, [3074102831] = 118, [3074693276] = 193, [3075860355] = 320,
	[3077739157] = 463, [3077803418] = 33, [3078551853] = 72, [3079021527] = 280, [3080406197] = 82, [3082247116] = 266,
	[3084861654] = 327, [3084880197] = 231, [3084974600] = 235, [3087679984] = 387, [3089375113] = 432, [3089938982] = 361,
	[3090659006] = 130, [3091340384] = 342, [3091990512] = 363, [3092274527] = 326, [3094193457] = 22, [3094969202] = 389,
	[3095606990] = 92, [3095624509] = 439, [3097464357] = 9, [3099786905] = 166, [3100374952] = 106, [3100391976] = 301,
	[3102112129] = 258, [3102347821] = 178, [3104255994] = 151, [3111857882] = 200, [3114557925] = 10, [3115220207] = 61,
	[3117229471] = 330, [3117388647] = 472, [3119211963] = 360, [3120545032] = 69, [3120718235] = 432, [3121154942] = 250,
	[3121835137] = 322, [3122118681] = 28, [3122564007] = 105, [3123027477] = 425, [3124526836] = 64, [3125241311] = 301,
	[3127329510] = 94, [3127706475] = 286, [3127828435] = 253, [3128655142] = 165, [3130445652] = 286, [3131110461] = 78,
	[3132896083] = 123, [3132971157] = 69, [3133076559] = 115, [3133653937] = 403, [3134081066] = 392, [3134328291] = 179,
	[3134710793] = 68, [3136934146] = 16, [3140409844] = 415, [3140616228] = 442, [3141697625] = 264, [3143542113] = 26,
	[3143667785] = 324, [3144090742] = 266, [3144120212] = 323, [3145290719] = 291, [3145577262] = 472, [3148021855] = 222,
	[3149370802] = 371, [3150254044] = 30, [3151971362] = 246, [3152337320] = 436, [3152578053] = 88, [3153292118] = 265,
	[3153528310] = 218, [3153843025] = 33, [3153975677] = 476, [3154035276] = 252, [3155456837] = 461, [3156310816] = 479,
	[3156665261] = 486, [3156787819] = 430, [3158364768] = 331, [3159195230] = 448, [3161156992] = 28, [3162000382] = 448,
	[3162091160] = 139, [3162129466] = 225, [3163547154] = 85, [3165893478] = 162, [3166165247] = 450, [3167354783] = 173,
	[3168180411] = 316, [3168913316] = 362, [3170199705] = 439, [3171116789] = 96, [3171474932] = 418, [3172172742] = 124,
	[3173186201] = 233, [3173303577] = 453, [3173439053] = 133, [3173921631] = 349, [3174005559] = 312, [3174045310] = 398,
	[3175609629] = 180, [3176216647] = 370, [3178589696] = 443, [3178969255] = 249, [3179747978] = 440, [3180435041] = 99,
	[3182045787] = 251, [3184744600] = 245, [3184948682] = 209, [3185668934] = 402, [3186147984] = 127, [3186269982] = 257,
	[3186719012] = 459, [3187654548] = 71, [3188157922] = 295, [3188198143] = 289, [3188770983] = 84, [3188842098] = 10,
	[3189108062] = 70, [3189117489] = 360, [3189648440] = 325, [3190045045] = 238, [3190734132] = 309, [3191895661] = 212,
	[3192301401] = 168, [3192935795] = 270, [3193174021] = 307, [3195153674] = 386, [3198741662] = 176, [3202238590] = 308,
	[3204033760] = 353, [3204868325] = 150, [3206545073] = 328, [3206789064] = 489, [3208018723] = 148, [3209383795] = 410,
	[3211661701] = 181, [3213015458] = 281, [3213700586] = 374, [3214100619] = 117, [3214810280] = 141, [3214887103] = 480,
	[3214908080] = 405, [3216642708] = 206, [3216745336] = 468, [3216828780] = 96, [3217436823] = 3, [3218067001] = 144,
	[3218403590] = 314, [3218426911] = 348, [3218896556] = 431, [3220182364] = 420, [3221781811] = 212, [3227024055] = 386,
	[3228623910] = 274, [3229642674] = 24, [3232041020] = 139, [3233407298] = 322, [3233834078] = 217, [3234905120] = 388,
	[3235521738] = 49, [3235538422] = 278, [3235948876] = 185, [3237781622] = 68, [3238052644] = 474, [3240373689] = 115,
	[3240622044] = 110, [3243538882] = 63, [3244809975] = 298, [3246060697] = 437, [3246435570] = 79, [3248426149] = 260,
	[3249595094] = 427, [3251497926] = 159, [3253433000] = 487, [3255235072] = 327, [3255573392] = 453, [3256085139] = 190,
	[3256457615] = 73, [3256661909] = 382, [3258213031] = 238, [3258233683] = 172, [3259781843] = 293, [3261043431] = 58,
	[3263639532] = 79, [3263755139] = 64, [3263974764] = 364, [3265788690] = 19, [3267314709] = 119, [3267923806] = 280,
	[3268064039] = 397, [3268113331] = 206, [3268288043] = 175, [3268664174] = 78, [3269361086] = 276, [3269833490] = 339,
	[3269891171] = 56, [3271390684] = 249, [3271479519] = 259, [3271694680] = 281, [3271830110] = 479, [3273355665] = 208,
	[3275723797] = 116, [3275829763] = 411, [3277169943] = 326, [3277221270] = 86, [3277808353] = 452, [3277870271] = 78,
	[3278142443] = 91, [3279359132] = 426, [3279706475] = 440, [3279890545] = 410, [3281325121] = 341, [3281539396] = 483,
	[3281782376] = 430, [3282226944] = 409, [3283386686] = 420, [3288264928] = 196, [3288375833] = 444, [3290012212] = 439,
	[3291881021] = 212, [3292771626] = 143, [3293814577] = 387, [3294366581] = 393, [3294926677] = 187, [3300285335] = 297,
	[3301783091] = 475, [3302429127] = 422, [3306135803] = 298, [3306786184] = 339, [3309553293] = 374, [3310596643] = 333,
	[3310916752] = 66, [3311084802] = 178, [3311329319] = 35, [3311813508] = 206, [3311882203] = 276, [3312764637] = 487,
	[3313313062] = 2, [3315978186] = 29, [3316419223] = 125, [3316738814] = 41, [3316950745] = 334, [3318203173] = 333,
	[3318337384] = 151, [3322526688] = 411, [3324400529] = 151, [3325812840] = 197, [3326744738] = 448, [3327248699] = 50,
	[3327375032] = 306, [3327867221] = 38, [3331149120] = 466, [3332669128] = 372, [3333442503] = 47, [3337123794] = 81,
	[3337679219] = 374, [3338866774] = 149, [3338902363] = 325, [3338930809] = 115, [3339586018] = 161, [3340080201] = 126,
	[3340316426] = 491, [3341143644] = 149, [3342387280] = 463, [3343330336] = 337, [3343998954] = 143, [3345717667] = 81,
	[3345920198] = 153, [3346544028] = 357, [3346551234] = 174, [3346999344] = 409, [3348504177] = 288, [3348965967] = 267,
	[3351444627] = 169, [3351509608] = 83, [3351967093] = 113, [3352091905] = 142, [3353143239] = 321, [3353536561] = 401,
	[3354383871] = 232, [3354624223] = 258, [3357457552] = 107, [3357735270] = 350, [3358137605] = 297, [3358294054] = 72,
	[3359105121] = 26, [3359469067] = 31, [3359636668] = 336, [3363155148] = 241, [3364116133] = 432, [3365744546] = 204,
	[3366815174] = 180, [3367049490] = 178, [3367162210] = 276, [3369437710] = 120, [3370724234] = 8, [3372135902] = 38,
	[3372330646] = 301, [3377153125] = 468, [3378435595] = 85, [3378625547] = 181, [3379054910] = 298, [3379611071] = 69,
	[3379776412] = 227, [3380620397] = 21, [3380944003] = 123, [3381470071] = 335, [3381747510] = 446, [3384582674] = 38,
	[3384744470] = 421, [3385717104] = 111, [3386528732] = 348, [3389008858] = 233, [3390774270] = 34, [3391909990] = 105,
	[3392782482] = 470, [3393737667] = 336, [3393789157] = 56, [3394705723] = 476, [3395258311] = 456, [3396590197] = 61,
	[3396705324] = 300, [3397701573] = 34, [3401169778] = 277, [3401406951] = 220, [3403155927] = 379, [3403189102] = 53,
	[3403441012] = 346, [3405285978] = 409, [3405475996] = 183, [3405524881] = 102, [3405819871] = 148, [3406571938] = 427,
	[3406884493] = 238, [3408309727] = 337, [3409038100] = 312, [3409530888] = 186, [3411365293] = 387, [3412056328] = 405,
	[3415233454] = 359, [3415297543] = 74, [3415574867] = 199, [3416712249] = 324, [3418005806] = 87, [3418111819] = 359,
	[3419636251] = 372, [3421791653] = 320, [3422463701] = 413, [3422754813] = 62, [3423454396] = 303, [3423509401] = 155,
	[3423629982] = 253, [3424885071] = 237, [3427193117] = 161, [3428686322] = 385, [3429492693] = 419, [3429554631] = 395,
	[3430462846] = 133, [3431134778] = 196, [3431663409] = 302, [3432188250] = 445, [3433205458] = 168, [3433304153] = 308,
	[3433929892] = 86, [3434298876] = 484, [3435043648] = 340, [3435397793] = 320, [3436105744] = 246, [3437399035] = 191,
	[3437648910] = 167, [3440273717] = 45, [3440280058] = 80, [3440796033] = 421, [3441372604] = 131, [3442860540] = 431,
	[3443776202] = 210, [3444008872] = 134, [3444141373] = 264, [3444508182] = 121, [3444528511] = 436, [3444690053] = 146,
	[3445279831] = 407, [3445960721] = 89, [3446346402] = 477, [3446843976] = 383, [3449244687] = 285, [3451826715] = 112,
	[3451922748] = 466, [3454356524] = 483, [3454369177] = 208, [3454793370] = 255, [3454945058] = 131, [3455542855] = 456,
	[3460305662] = 35, [3463559136] = 257, [3463985648] = 177, [3464193585] = 73, [3464379073] = 96, [3467622278] = 328,
	[3470598572] = 397, [3471211102] = 350, [3471981763] = 491, [3474814024] = 112, [3476605910] = 471, [3478369083] = 229,
	[3478376755] = 484, [3479352969] = 95, [3479868080] = 45, [3480560345] = 99, [3480843815] = 478, [3481779644] = 443,
	[3481801834] = 136, [3483805162] = 372, [3484062043] = 415, [3486263635] = 100, [3486882290] = 258, [3490736690] = 111,
	[3490798318] = 113, [3492598667] = 197, [3492800426] = 473, [3494253057] = 60, [3496060694] = 179, [3497801225] = 31,
	[3498695252] = 174, [3499340814] = 443, [3499572152] = 474, [3499652969] = 97, [3500112259] = 489, [3500379449] = 36,
	[3500407199] = 235, [3500455566] = 300, [3501113940] = 67, [3501504985] = 367, [3502663291] = 79, [3502819604] = 292,
	[3504597040] = 359, [3505957004] = 415, [3507098218] = 121, [3507519029] = 70, [3508254627] = 388, [3508419498] = 431,
	[3508792525] = 119, [3511661734] = 380, [3511696144] = 481, [3511698576] = 478, [3513177111] = 399, [3513947924] = 407,
	[3515661870] = 387, [3517658820] = 250, [3518293960] = 157, [3519228249] = 395, [3521693463] = 22, [3523172593] = 139,
	[3524884633] = 328, [3525481260] = 264, [3526494737] = 194, [3526598649] = 390, [3527094197] = 410, [3529546550] = 4,
	[3534637002] = 281, [3535664786] = 144, [3536109561] = 322, [3537323423] = 184, [3538321597] = 467, [3538329596] = 257,
	[3539140613] = 487, [3539207563] = 60, [3539759503] = 175, [3539825427] = 419, [3540084115] = 150, [3541513470] = 491,
	[3541976194] = 215, [3542313528] = 31, [3542788569] = 2, [3543577048] = 408, [3544513174] = 69, [3544536026] = 71,
	[3544831968] = 62, [3545382216] = 178, [3546650537] = 211, [3547830178] = 11, [3549981341] = 51, [3550970058] = 355,
	[3551239474] = 32, [3551850254] = 91, [3554124538] = 6, [3554612638] = 109, [3554963074] = 240, [3555315503] = 289,
	[3557462538] = 200, [3558250162] = 166, [3558357747] = 350, [3558459476] = 306, [3558829986] = 457, [3561380432] = 315,
	[3562539100] = 262, [3563388380] = 59, [3563438855] = 225, [3563497230] = 371, [3564607941] = 338, [3564818329] = 248,
	[3565057046] = 316, [3565352824] = 168, [3565475365] = 358, [3566289284] = 469, [3566528792] = 400, [3567064025] = 374,
	[3567833790] = 466, [3568318319] = 441, [3568874700] = 143, [3569296949] = 160, [3569640935] = 275, [3570380863] = 16,
	[3572279437] = 324, [3572605540] = 13, [3572876476] = 362, [3573440136] = 94, [3573692189] = 295, [3575186963] = 331,
	[3575369549] = 186, [3576129453] = 308, [3576782314] = 408, [3577552432] = 2, [3577752730] = 47, [3578792801] = 461,
	[3579054492] = 298, [3583424411] = 403, [3584486144] = 264, [3584665077] = 212, [3585135092] = 170, [3586310657] = 171,
	[3586428904] = 183, [3587150236] = 403, [3588877570] = 56, [3589250985] = 25, [3589812833] = 369, [3592493942] = 466,
	[3592599694] = 170, [3592730126] = 127, [3592945205] = 354, [3593530577] = 348, [3594965647] = 98, [3596567990] = 313,
	[3596993433] = 266, [3597027287] = 299, [3599200149] = 179, [3599982771] = 295, [3601232347] = 295, [3602720081] = 429,
	[3603018104] = 226, [3604244936] = 72, [3606252569] = 208, [3606500246] = 465, [3606909999] = 285, [3607343691] = 196,
	[3607888757] = 405, [3608678097] = 207, [3609295552] = 30, [3613513243] = 120, [3616207956] = 7, [3616211342] = 190,
	[3617760249] = 148, [3617870773] = 393, [3622695380] = 387, [3623993332] = 183, [3625133633] = 362, [3626154537] = 66,
	[3628765607] = 249, [3629496685] = 88, [3630386428] = 345, [3630647243] = 414, [3631259064] = 29, [3632331365] = 469,
	[3638457310] = 71, [3638920079] = 27, [3641141594] = 412, [3641290000] = 132, [3642360001] = 198, [3643438154] = 322,
	[3647581995] = 136, [3647803017] = 475, [3648686334] = 399, [3649271415] = 442, [3650569630] = 77, [3651032198] = 207,
	[3651078667] = 384, [3651606052] = 145, [3651728151] = 259, [3652609896] = 177, [3652758493] = 28, [3653154542] = 155,
	[3653773919] = 80, [3654699611] = 58, [3656320872] = 172, [3657230120] = 266, [3657424501] = 269, [3657484321] = 462,
	[3659481798] = 345, [3660941273] = 184, [3661463215] = 253, [3663100371] = 134, [3663450118] = 438, [3665651567] = 72,
	[3666591624] = 129, [3667939504] = 114, [3669930927] = 382, [3669960319] = 350, [3671797251] = 190, [3673437633] = 471,
	[3673682209] = 315, [3673996241] = 357, [3674980250] = 209, [3676163954] = 193, [3676251781] = 79, [3676866092] = 39,
	[3677753201] = 252, [3679148435] = 88, [3679716424] = 101, [3680371900] = 351, [3680651887] = 255, [3680697012] = 426,
	[3683443238] = 243, [3683637967] = 380, [3684727453] = 184, [3686191963] = 316, [3688083793] = 282, [3689873005] = 22,
	[3694050455] = 24, [3694974370] = 191, [3695760751] = 51, [3696411029] = 165, [3696616077] = 163, [3697026387] = 454,
	[3697294856] = 489, [3697792738] = 334, [3697940337] = 220, [3700080991] = 86, [3701397318] = 65, [3703432216] = 260,
	[3704012236] = 340, [3704191690] = 388, [3704213739] = 149, [3706004420] = 207, [3706884875] = 112, [3707432027] = 431,
	[3709190106] = 155, [3710089860] = 402, [3710179070] = 77, [3710603915] = 231, [3711171280] = 268, [3711388484] = 90,
	[3712491497] = 327, [3713651969] = 53, [3715893134] = 435, [3716288197] = 294, [3716457718] = 87, [3717081578] = 148,
	[3717365440] = 476, [3718096042] = 487, [3719118907] = 24, [3720184208] = 120, [3720384323] = 195, [3721456319] = 119,
	[3724289572] = 216, [3725037511] = 356, [3725552984] = 419, [3726541418] = 384, [3727469581] = 142, [3727957977] = 19,
	[3728369909] = 300, [3728669995] = 482, [3729555452] = 313, [3730747840] = 195, [3731289657] = 292, [3731321024] = 94,
	[3731405878] = 486, [3732589494] = 149, [3734745544] = 155, [3735212862] = 129, [3735875590] = 321, [3736343693] = 236,
	[3738326601] = 57, [3738766025] = 329, [3739488352] = 218, [3741234584] = 273, [3742155641] = 407, [3742168992] = 253,
	[3742443452] = 27, [3743122172] = 41, [3744851619] = 11, [3746360768] = 49, [3746873343] = 229, [3747939455] = 121,
	[3749530101] = 204, [3751427860] = 100, [3751787743] = 230, [3751995643] = 43, [3753181243] = 451, [3753474999] = 157,
	[3753608757] = 327, [3754524459] = 339, [3755494846] = 487, [3756213726] = 243, [3758070350] = 457, [3759325323] = 335,
	[3761584022] = 330, [3761814485] = 265, [3762226216] = 256, [3763688408] = 210, [3765297808] = 122, [3766197338] = 198,
	[3766276793] = 82, [3767874616] = 82, [3768113260] = 269, [3768500061] = 447, [3769083378] = 454, [3769368267] = 358,
	[3769403617] = 456, [3771988995] = 307, [3772936830] = 442, [3774555928] = 186, [3776089683] = 133, [3778996051] = 483,
	[3779081005] = 241, [3780104045] = 285, [3781211411] = 440, [3781370149] = 116, [3782765326] = 486, [3782980193] = 179,
	[3783359140] = 186, [3786963579] = 52, [3787606592] = 371, [3787719448] = 322, [3788646987] = 274, [3789416821] = 347,
	[3790899142] = 376, [3792998802] = 460, [3793275219] = 356, [3793287701] = 176, [3794410858] = 370, [3794715192] = 205,
	[3795077789] = 360, [3795709037] = 329, [3796432358] = 160, [3797674335] = 344, [3797691324] = 318, [3799463742] = 221,
	[3800113730] = 31, [3800299665] = 445, [3801016694] = 250, [3801502190] = 423, [3801710797] = 224, [3802302297] = 227,
	[3802627691] = 54, [3803246173] = 101, [3807213778] = 47, [3807651210] = 94, [3808620942] = 254, [3810105489] = 59,
	[3810126339] = 414, [3810269284] = 326, [3811186085] = 171, [3811980627] = 427, [3812001098] = 224, [3814880716] = 265,
	[3816227221] = 19, [3816563399] = 277, [3817825467] = 355, [3818091545] = 139, [3818530276] = 201, [3819548861] = 8,
	[3819744161] = 20, [3821211350] = 193, [3823617082] = 394, [3824124864] = 342, [3825506711] = 169, [3827430759] = 147,
	[3827550707] = 79, [3828394640] = 324, [3828683340] = 67, [3828965355] = 56, [3829254492] = 478, [3829382760] = 361,
	[3831699967] = 67, [3832541371] = 267, [3833119522] = 229, [3834713191] = 137, [3836158475] = 462, [3837495696] = 211,
	[3837734078] = 450, [3838669781] = 128, [3839058960] = 292, [3841028362] = 283, [3842510579] = 88, [3842646717] = 474,
	[3842750311] = 314, [3843920564] = 172, [3844056336] = 41, [3845469760] = 270, [3845492080] = 277, [3846201600] = 486,
	[3847679044] = 212, [3848649442] = 115, [3848746473] = 209, [3849103829] = 416, [3849232473] = 325, [3849340012] = 81,
	[3850123556] = 295, [3850763099] = 330, [3851274036] = 77, [3853525564] = 219, [3854273139] = 383, [3854972913] = 290,
	[3855958132] = 369, [3856347497] = 215, [3857375270] = 379, [3857481620] = 479, [3858448745] = 130, [3859830621] = 301,
	[3861243073] = 401, [3861657812] = 55, [3862187999] = 295, [3865314192] = 66, [3867297974] = 122, [3868203871] = 473,
	[3870372375] = 366, [3870456092] = 406, [3870773055] = 253, [3871847354] = 441, [3873114268] = 55, [3874279644] = 427,
	[3875422752] = 385, [3875511166] = 28, [3875850490] = 168, [3876214595] = 90, [3877685503] = 160, [3878450355] = 240,
	[3878761472] = 424, [3880661870] = 147, [3881935078] = 433, [3882003193] = 284, [3882326547] = 220, [3883323397] = 122,
	[3886668387] = 412, [3887564694] = 319, [3887752473] = 72, [3887900865] = 124, [3888220998] = 382, [3894278447] = 149,
	[3895502410] = 333, [3896028137] = 259, [3897646916] = 470, [3897801994] = 329, [3898097577] = 120, [3899576843] = 220,
	[3900646304] = 39, [3900993960] = 211, [3902796523] = 156, [3903778701] = 309, [3903868387] = 322, [3903884537] = 337,
	[3904209796] = 468, [3906019785] = 82, [3908160227] = 22, [3910491790] = 136, [3911886578] = 311, [3911996518] = 419,
	[3912103464] = 36, [3913364193] = 433, [3913747496] = 323, [3913839138] = 251, [3914578848] = 67, [3916520190] = 143,
	[3916916978] = 47, [3917073419] = 328, [3917695385] = 16, [3917701627] = 213, [3918987124] = 87, [3919835985] = 435,
	[3920603630] = 37, [3920860908] = 290, [3921376752] = 415, [3922051813] = 243, [3922382397] = 243, [3924591899] = 248,
	[3924694936] = 349, [3927545161] = 65, [3927720784] = 402, [3927976935] = 452, [3928807725] = 219, [3929414962] = 138,
	[3929627674] = 115, [3930659632] = 318, [3930785821] = 445, [3932598042] = 246, [3933245482] = 110, [3933271296] = 421,
	[3934103532] = 85, [3934579294] = 101, [3934836536] = 155, [3936737392] = 296, [3937500690] = 115, [3937655740] = 203,
	[3937757002] = 437, [3938503886] = 96, [3939117903] = 169, [3940153006] = 319, [3941473919] = 138, [3941574382] = 396,
	[3943808221] = 247, [3945397756] = 111, [3945398939] = 89, [3946517027] = 58, [3946536659] = 137, [3946627718] = 284,
	[3947350142] = 182, [3948506689] = 340, [3948649340] = 157, [3948835784] = 343, [3949527063] = 24, [3949576241] = 230,
	[3949670509] = 321, [3950224321] = 251, [3950394247] = 271, [3952804936] = 93, [3953041976] = 154, [3954194819] = 391,
	[3956457110] = 320, [3956712534] = 480, [3959543363] = 267, [3960848675] = 240, [3960900123] = 235, [3961827382] = 27,
	[3964868195] = 470, [3965341378] = 193, [3966289855] = 285, [3966496109] = 381, [3967510237] = 24, [3967663760] = 101,
	[3968789717] = 86, [3970356274] = 73, [3971449614] = 450, [3973624367] = 417, [3973785306] = 305, [3975580113] = 453,
	[3976126553] = 474, [3978272689] = 71, [3979053642] = 189, [3980221751] = 274, [3981448592] = 457, [3983420005] = 128,
	[3984496333] = 320, [3985730814] = 132, [3986020528] = 312, [3986574442] = 399, [3991202429] = 112, [3992049521] = 64,
	[3992137583] = 23, [3992256677] = 302, [3993559979] = 92, [3993614635] = 454, [3993875577] = 382, [3996325315] = 191,
	[3998801319] = 54, [3999073108] = 466, [3999397399] = 109, [3999860274] = 48, [4000170599] = 383, [4004643552] = 369,
	[4004981495] = 376, [4005581169] = 365, [4006930437] = 455, [4007780206] = 92, [4008010153] = 405, [4013031963] = 4,
	[4013422721] = 202, [4014508638] = 294, [4014809833] = 278, [4016249592] = 305, [4016506033] = 275, [4016870722] = 203,
	[4016936349] = 148, [4017124134] = 272, [4020308163] = 285, [4020389398] = 451, [4021774734] = 165, [4026397888] = 69,
	[4028264087] = 109, [4034187428] = 75, [4034363458] = 280, [4034764778] = 9, [4035807984] = 261, [4036074585] = 187,
	[4036299969] = 70, [4036878753] = 114, [4037079411] = 437, [4039031557] = 185, [4039121956] = 237, [4040050783] = 491,
	[4041199876] = 145, [4041414323] = 376, [4044156018] = 342, [4044279880] = 260, [4045463165] = 23, [4045828852] = 122,
	[4046940086] = 467, [4047205463] = 139, [4048734129] = 385, [4048961467] = 54, [4050319437] = 459, [4050672292] = 252,
	[4051265230] = 121, [4051426647] = 134, [4051616254] = 211, [4052450656] = 379, [4054063153] = 178, [4054209193] = 420,
	[4054561925] = 233, [4055890525] = 50, [4056307012] = 172, [4057794397] = 136, [4060316962] = 279, [4062775824] = 486,
	[4063066572] = 40, [4063087777] = 248, [4063563824] = 40, [4064981644] = 19, [4065809820] = 436, [4066042641] = 322,
	[4067253510] = 417, [4072219485] = 423, [4072405310] = 375, [4074867037] = 190, [4076168289] = 88, [4076577117] = 442,
	[4076615723] = 68, [4077979835] = 471, [4078991404] = 486, [4079606061] = 173, [4080054401] = 368, [4080567911] = 21,
	[4080898729] = 63, [4081107295] = 41, [4081515487] = 219, [4082950760] = 477, [4083579454] = 150, [4083856199] = 456,
	[4086076272] = 233, [4088251069] = 87, [4088638939] = 252, [4088714345] = 406, [4088827723] = 352, [4089060053] = 395,
	[4089183475] = 290, [4089468407] = 183, [4091948122] = 46, [4093745587] = 469, [4094474172] = 3, [4096689682] = 455,
	[4096863380] = 367, [4097030363] = 225, [4097627877] = 240, [4099705146] = 344, [4099967099] = 273, [4101530238] = 330,
	[4103305588] = 221, [4103906982] = 86, [4105434253] = 195, [4105584030] = 44, [4106521560] = 195, [4106522790] = 45,
	[4106657197] = 230, [4107788451] = 491, [4109292533] = 338, [4109777003] = 382, [4110306785] = 266, [4110644480] = 156,
	[4110649100] = 469, [4111406539] = 186, [4111538109] = 347, [4112298852] = 29, [4112327268] = 255, [4112523771] = 137,
	[4113072377] = 184, [4113377129] = 349, [4114579224] = 413, [4115128252] = 38, [4115642896] = 201, [4115657661] = 231,
	[4117507375] = 238, [4118422932] = 271, [4118436526] = 456, [4118831076] = 368, [4119047898] = 184, [4119321926] = 215,
	[4119559782] = 105, [4122424858] = 239, [4123587826] = 393, [4127127113] = 151, [4128658227] = 181, [4129384219] = 181,
	[4130605864] = 475, [4131198609] = 299, [4132871024] = 273, [4133165187] = 281, [4134822970] = 223, [4137214689] = 340,
	[4138298989] = 252, [4140632060] = 209, [4140948576] = 435, [4141071041] = 432, [4141216281] = 48, [4141506668] = 127,
	[4141572041] = 232, [4141608309] = 284, [4142079026] = 120, [4142600602] = 82, [4144069623] = 60, [4145268540] = 60,
	[4145389478] = 333, [4146253646] = 245, [4146696184] = 161, [4148211228] = 231, [4148926945] = 389, [4149102979] = 140,
	[4149108369] = 398, [4150615238] = 303, [4151553215] = 169, [4151705880] = 458, [4152066831] = 13, [4152195396] = 473,
	[4154671665] = 370, [4155256177] = 261, [4155548688] = 357, [4155878431] = 46, [4155955030] = 284, [4156340825] = 228,
	[4158134574] = 109, [4158324871] = 263, [4160437485] = 105, [4160759608] = 281, [4161367391] = 330, [4161391131] = 369,
	[4161982540] = 312, [4162001253] = 3, [4162397119] = 168, [4163760315] = 433, [4165693260] = 376, [4169338486] = 60,
	[4171402261] = 406, [4171514814] = 51, [4171717412] = 400, [4172150977] = 467, [4173763752] = 209, [4174924496] = 78,
	[4176850816] = 215, [4178859314] = 207, [4179917763] = 339, [4180419781] = 13, [4180590545] = 233, [4181451382] = 290,
	[4183272416] = 5, [4183490435] = 303, [4184102950] = 112, [4184114435] = 443, [4184532768] = 73, [4184934797] = 119,
	[4185083420] = 275, [4186935564] = 282, [4191832078] = 71, [4192248571] = 268, [4193165128] = 453, [4194166038] = 278,
	[4194437757] = 368, [4195917991] = 244, [4198699924] = 35, [4198743929] = 404, [4199195057] = 166, [4199277808] = 233,
	[4200186237] = 317, [4200206719] = 217, [4200949743] = 114, [4200975453] = 468, [4201517171] = 226, [4202077519] = 345,
	[4202619809] = 464, [4204214508] = 329, [4207026266] = 401, [4207082694] = 118, [4207360097] = 381, [4207448350] = 367,
	[4210939591] = 252, [4211828760] = 109, [4212573512] = 170, [4212821349] = 13, [4213536039] = 262, [4217799282] = 190,
	[4218158331] = 247, [4219331567] = 11, [4221076296] = 239, [4221715615] = 110, [4222004222] = 264, [4222121400] = 468,
	[4222778035] = 458, [4224784419] = 405, [4226541222] = 108, [4227458923] = 91, [4228677710] = 377, [4228866117] = 268,
	[4229333072] = 76, [4231508125] = 373, [4232606725] = 23, [4233071491] = 161, [4233796129] = 321, [4233887556] = 202,
	[4234125105] = 459, [4234749083] = 370, [4235469902] = 189, [4236335593] = 336, [4237999374] = 444, [4238875304] = 32,
	[4239436774] = 158, [4240972449] = 59, [4242317409] = 83, [4242477243] = 214, [4243885554] = 289, [4244034058] = 246,
	[4245036956] = 285, [4245402220] = 455, [4245428428] = 300, [4246047024] = 183, [4246332608] = 258, [4247894803] = 139,
	[4248238619] = 443, [4248905714] = 310, [4249882346] = 366, [4250843594] = 77, [4251068962] = 182, [4251227092] = 391,
	[4252282665] = 402, [4253103341] = 359, [4255604911] = 432, [4258217246] = 257, [4258680259] = 415, [4258946792] = 58,
	[4259694191] = 432, [4259839765] = 88, [4260531280] = 367, [4260841400] = 350, [4264623560] = 377, [4266609618] = 37,
	[4268894024] = 129, [4270053009] = 304, [4270068436] = 23, [4271226518] = 43, [4272650246] = 411, [4274115715] = 22,
	[4274344233] = 315, [4274862175] = 148, [4275492415] = 343, [4276410443] = 365, [4277272201] = 482, [4280734240] = 165,
	[4281403682] = 83, [4282152913] = 106, [4282160895] = 250, [4283335873] = 470, [4283563788] = 429, [4283993812] = 485,
	[4284479679] = 217, [4285472214] = 159, [4286959717] = 64, [4287267472] = 143, [4288145394] = 411, [4288745161] = 459,
	[4289291348] = 388, [4289777965] = 404, [4291705428] = 226, [4292396491] = 148, [4293386001] = 465, [4294965476] = 33,
}
-- END other-languages

do
	-- The same sum tools/legacy_lines.py makes: 33 times the sum so far plus the
	-- byte, modulo the largest prime under 2^32, exact in Lua's doubles.
	local function LineHash(line)
		local h = 5381
		for i = 1, #line do h = (h * 33 + line:byte(i)) % 4294967291 end
		return h
	end

	-- The box with each line the addon has in any language as this client reads
	-- it; a line it does not know stays as it is. Never written back: only
	-- compared with this client's sets and examples.
	function RP.InThisLanguage(text)
		local keys, hashes, translated = RP.OTHER_KEYS, RP.OTHER_HASH, ns.L
		return (text:gsub("[^\n]+", function(line)
			local n = hashes[LineHash(line)]
			if n then return translated[keys[n]] end
		end))
	end
end
ns.InThisLanguage = RP.InThisLanguage

-- The pools the examples are drawn from as they read before the lines in
-- RP.LEGACY.reworded were rewritten: a box saved then, by 1.6.4 or by an
-- earlier version, is built from these (RP.Active). Made here, before the
-- thinning below, which thins these as it thins the pools, so that on a
-- client in another language each old line drops out or stays as its
-- translation says, as it did when the box was saved. Never said.
--
-- RP.BETWEEN is the same for RP.LEGACY.reworded2 alone: the box every release
-- from 1.6.5 to the second rewording saved holds `reworded`'s new lines and
-- `reworded2`'s old ones. RP.BEFORE goes back through both, `reworded2` first,
-- so a line reworded twice (a troll's and a goblin's group line) reads as it
-- did in 1.6.4.
do
	local was, since = {}, {}
	for _, pair in ipairs(RP.LEGACY.reworded) do was[pair[1]] = pair[2] end
	for _, pair in ipairs(RP.LEGACY.reworded2) do
		since[pair[1]] = pair[2]
		was[pair[1]] = was[pair[2]] or pair[2]
	end
	-- A copy of a pool with a reworded line in it, or of a table of pools;
	-- any other pool is shared. The thinning replaces the pools inside the
	-- tables that hold them, so those are always copied.
	local function Copy(tbl, map)
		local out, copy = {}, false
		for key, value in pairs(tbl) do
			if type(value) == "table" then
				value, copy = Copy(value, map), true
			elseif map[value] then
				value, copy = map[value], true
			end
			out[key] = value
		end
		return copy and out or tbl
	end
	local function Before(tbl) return Copy(tbl, was) end
	local function Recent(tbl) return Copy(tbl, since) end
	RP.BEFORE, RP.BETWEEN = {}, {}
	for _, name in ipairs({ "RACE", "KIN", "FACTION", "GENERAL", "CLASS", "HISTORY", "PLACE" }) do
		RP.BEFORE[name] = Before(RP[name])
		RP.BETWEEN[name] = Recent(RP[name])
	end
end

-- On a client in another language, a line nobody has translated yet is left
-- out rather than said in English: Locales/Init.lua's English fallback is right
-- for a button and wrong for a line said aloud in /say. A translation is a
-- value its Locales/<code>.lua set on ns.L itself, so rawget finds it where the
-- fallback, in the metatable, is not. Every pool the picking reads is thinned
-- here, at load, so the box's examples, Roll a few and the prompt all keep to
-- the same lines; a pool left with none is taken away and joins no draw (a
-- people with no group lines left speaks its offers, see RP.PoolFor).
-- RP.BEFORE and RP.BETWEEN are thinned the same way; RP.LEGACY only
-- recognises, and is left whole.
--
-- A language with no translations at all keeps its English lines: thinned,
-- the set would have nothing left to say.
do
	local locale, translated = ns.LOCALE, ns.L
	if locale ~= nil and locale ~= "enUS" and locale ~= "enGB"
		and type(translated) == "table" and next(translated) ~= nil then
		-- A list of lines (the first entry is one), or a table of such lists.
		local function Keep(tbl)
			if type(tbl) ~= "table" then return tbl end
			if type(tbl[1]) ~= "string" then
				for key, value in pairs(tbl) do tbl[key] = Keep(value) end
				return tbl
			end
			local kept = {}
			for _, text in ipairs(tbl) do
				local key = ENGLISH[text]
				if key ~= nil and rawget(translated, key) ~= nil then kept[#kept + 1] = text end
			end
			if kept[1] == nil then return nil end
			return kept
		end
		for _, name in ipairs({ "RACE", "KIN", "FACTION", "GENERAL", "CLASS", "SPELL", "TRADE", "GIFT",
			"HISTORY", "PLACE", "TIME", "TARGET", "SAME", "ONTO" }) do
			RP[name] = Keep(RP[name])
		end
		RP.BEFORE = Keep(RP.BEFORE)
		RP.BETWEEN = Keep(RP.BETWEEN)
	end
end

-- How many lines the set can say here, counted once: every pool the pick
-- reads, after the thinning above, so a translated client counts what it
-- will say. What I say names it above the box, which holds only a handful of
-- examples -- a player read those eight lines as all there was (1.5.0).
local lineCount
function RP.Count()
	if lineCount then return lineCount end
	local seen, n = {}, 0
	local function walk(tbl)
		if type(tbl) ~= "table" then return end
		for _, v in pairs(tbl) do
			if type(v) == "string" then
				if not seen[v] then seen[v], n = true, n + 1 end
			else
				walk(v)
			end
		end
	end
	for _, name in ipairs({ "RACE", "KIN", "FACTION", "GENERAL", "CLASS", "SPELL", "TRADE", "GIFT",
		"HISTORY", "PLACE", "TIME", "TARGET", "SAME", "ONTO", "HOME" }) do
		walk(RP[name])
	end
	lineCount = n
	return n
end

-- How much of the draw each pool gets. A pool's share is its weight times
-- the number of its lines that fit, counted up to RP.SPREAD, split evenly
-- between them: a pool of one line is heard a third as often as a full one
-- (a single line said too often grates), and a pool of thirty no more often
-- than one of three, so writing more lines buys variety and never airtime.
--
-- A people's own lines come first, by a long way: a Forsaken should sound
-- Forsaken, a dwarf like a dwarf, in every moment, and above all in a
-- thank-you, the line most players hear. The rare moments made for this very
-- click (somebody met again, a gift to answer, kin, the people's own hour and
-- city) come next, so they are heard when they apply, and of a gift, what it
-- does is said more than its name. The moments that are nearly always true (a
-- place, the hour, the spell, whom you are helping, the speaker's class) weigh
-- little each, since several apply at once, and half that when returning a
-- favour (see RP.Pick). Worked through for full pools: a stranger outdoors at
-- midday hears their people about two times in three, a thank-you for a known
-- spell included (a little less in a busy run, since the memory below skips
-- lines said lately); somebody met a third time hears about it one pick in
-- four. Kin weighs less than the people's lines because a kin pool is small,
-- and a small pool at full weight is heard over and over.
RP.WEIGHT = {
	race = 36, kin = 12, class = 3, faction = 2, general = 1, group = 2,
	spell = 3, trade = 2, gift = 3, history = 17, place = 3, time = 3,
	hour = 8, home = 10, target = 4,
}
RP.SPREAD = 3

-- Lines a language gives a man's voice. The English lines are written for
-- anybody to say ("I'm old, dry and very flammable"); where a language agrees
-- an adjective, a participle or a noun with its speaker, the translation had to
-- pick, and picked the masculine. RP.Pick leaves these out for a woman
-- (UnitSex 3) unless that would leave the pool under RP.SPREAD lines, and says
-- them to everybody else. Keyed by the English line, so a retranslation does not
-- lose its place; esMX reads esES's. Found with tools/audit_i18n_gender.py and
-- read line by line: a line about somebody else, or in a form that does not
-- change with the speaker ("sono felice"), is not one.
RP.MASCULINE = {
	frFR = {
		["A gift for the dead, {name}? Most people bring flowers. Then they run."] = true,
		["Please don't tell the Dark Lady I was nice to somebody, {name}."] = true,
		["Here, {name}. Keep the torches clear of me. I'm old, dry and very flammable."] = true,
		["Hold still, {name}. I've practised on kodo, and they're far less polite."] = true,
		["Thank you, {name}. Somebody had to go first, and I'm glad it was you."] = true,
		["Certainly, {name}. It's this or a lecture on ley lines, and you've been kind."] = true,
		["Thank you, {name}. My aura just brightened. It does that when I'm touched."] = true,
		["Thank you, {name}. I switched to my grateful stance for that. It's rarely used."] = true,
		["Your {gift} softens every blow, {name}. I'm upholstered."] = true,
		["I'll remember your face now, {name}, and I'm terrible with faces. Here."] = true,
		["Take this, {name}. If it goes badly, don't worry. I've died before; it passes."] = true,
	},
	itIT = {
		["A gift for the dead, {name}? Most people bring flowers. Then they run."] = true,
		["Thank ye, {name}. I'd offer me beard as surety, but I'm terrible fond of it."] = true,
		["I was a physician in Lordaeron, {name}. Old habits die harder than I did."] = true,
		["I've outlived everyone I knew, {name}. I'd rather not outlive you. Take this."] = true,
		["Pardon me, {name}. I'm told I lurk. I'm trying to lurk helpfully."] = true,
		["Here, {name}. Keep the torches clear of me. I'm old, dry and very flammable."] = true,
		["Night, {name}. Nobody can tell I'm pale. Or that I'm kind. Take this."] = true,
		["Hold still, {name}. I've practised on kodo, and they're far less polite."] = true,
		["This late, {name}, only trolls and trouble are up. I'm da nice one. Here."] = true,
		["I heard your horn and swung harder, {name}. Nobody had to tell me twice."] = true,
		["I'm half thunderstorm now, {name}. Thank you, and sorry about the rain."] = true,
		-- RP.GIFT's Oath of Light: "degno".
		["An oath, sworn to me? Thank you, {name}. I'll try to be worth keeping."] = true,
	},
	esES = {
		["A gift for the dead, {name}? Most people bring flowers. Then they run."] = true,
	},
	ptBR = {
		["A gift for the dead, {name}? Most people bring flowers. Then they run."] = true,
		["A spare life in my pocket, {name}. I'll try not to spend it. Thank you."] = true,
		["Thank you, {name}. Death can knock now; I've a key to the back door."] = true,
		["Dying's only a delay with your {gift}, {name}. Thank you."] = true,
		["Thank you, {name}. If the worst happens, I'll get up and say it twice."] = true,
		["Let the next thing roar at me, {name}. I'm not running this time. Thank you."] = true,
		["{gift}! One fright, already dealt with, {name}. Thank you."] = true,
		["Thank you, {name}. The next scream I hear won't be mine."] = true,
		["No running in circles for me, {name}. Not the first time, anyway. Thank you."] = true,
		["Thank you, {name}. Lakes, rivers, puddles: all floors now."] = true,
		["Walking on water, {name}. Folk will start a religion. Thank you."] = true,
		["The murlocs will be furious, {name}. Thank you for the shortcut."] = true,
		["Thank you, {name}. I'll be across before it fades. Probably."] = true,
		["Thank you, {name}. Every lurker around just lost their only trick."] = true,
		["Thank you, {name}. Now I can see what your imp gets up to."] = true,
		["My eyes see more than my wits can handle, {name}. Thank you."] = true,
		-- The thanks for a buff for one target at a time (RP.GIFT): "Obrigado".
		["Thank you, {name}. With the earth at my back, I'll stand anything."] = true,
		["Thank you, {name}. I'll try to deserve every pebble."] = true,
		["A Beacon, for me? I'll shine where the hits land, {name}. Thank you."] = true,
		["Thank you, {name}. Every heal of yours has my address on it now."] = true,
		["An oath, sworn to me? Thank you, {name}. I'll try to be worth keeping."] = true,
		["Thank you, {name}. I'll stand in front; you keep your word."] = true,
		["Thank you, {name}. I'll take good care of your trick, and you of mine."] = true,
		["Your own scales, {name}? I'll wear them proudly. Thank you."] = true,
	},
}

-- How many picks back a line is remembered: one said lately gets no share
-- while any other line still fits, so five people helped in a row hear five
-- different lines. By the line as written, so the same joke to another name
-- still counts. Nothing is saved; a reload forgets.
RP.RECENT = 12

-- Lines reworded without saying anything else (a word mended, a "Take this" less),
-- each English reading they had to the one they have: a line the player left out
-- (speech.leftOut) stays out under its new words (RP.Now). Not the box's
-- examples, which RP.LEGACY keeps. A mended translation needs no row here:
-- tools/respelled_lines.py writes those.
RP.RESPELLED = {
	["The Naaru smile on us, {name}. Rest a moment with me."] =
		"The naaru smile on us, {name}. Rest a moment with me.",
	["Lok'tar, {name}! You fought with honor!"] =
		"Lok'tar, {name}! You fought with honour!",
	["Strength and honor, {name}. That kill was yours."] =
		"Strength and honour, {name}. That kill was yours.",
	["Mighty, {name}. Your strength honors the ancestors."] =
		"Mighty, {name}. Your strength honours the ancestors.",
	["Take this, {name}. It's the only thing I own that isn't slightly damp."] =
		"The only thing I own that isn't slightly damp, {name}. It's yours.",
	["Take this, {name}. The only thing in Undercity that needn't be boiled first."] =
		"The one thing from Undercity you needn't boil first, {name}.",
	["Take this, {name}. It's odourless, which I'm told makes it my best feature."] =
		"It's odourless, {name}, which I'm told makes it my best feature.",
	["Take this, {name}. It's what we do instead of sleeping."] =
		"The living sleep, {name}. I go about doing this instead.",
	["Take this, {name}. The Deathguard can't watch every road."] =
		"The Deathguard can't watch every road, {name}. This can.",
	["Take this, {name}. I'd give you advice, but mine is mostly about digging."] =
		"I'd give you advice, {name}, but mine is mostly about digging. Have this.",
	["That'll stiffen yer ankles, {name}. Troggs go fer ankles. Mine, mostly."] =
		"That'll steady yer ankles, {name}. Troggs go fer ankles. Mine, mostly.",
	["Shed this badly too, {name}? Take this; I'll knit a third worgen with the rest."] =
		"Shed this badly too, {name}? Take this; I'll knit a third worgen from the fur.",
	["That sees you to the rest, {name}. I'll take first watch; I hear everything."] =
		"That'll see you to the next rest, {name}. I'll take first watch; I hear it all.",
	["Mana potions are for emergencies, {name}. This is for you. I've had eleven."] =
		"Mana potions are for emergencies, {name}. I've had eleven. This is for you.",
	["There, {name}. Now let's Shadowmeld together sometime and see who notices."] =
		"There, {name}. Let's Shadowmeld together sometime and see who notices.",
	["Heroes charge in blind for millennia, {name}. Take this; let's try eyes open."] =
		"Heroes have charged in blind for ages, {name}. Take this; let's try eyes open.",
	["Two orcs, {name}, and nobody's shouted yet. This the shamans will call an omen."] =
		"Two orcs, {name}, and nobody's shouted yet. The shamans will call it an omen.",
	["People rarely put anything into a Forsaken, {name}. Usually it's a sword."] =
		"People rarely put anything nice into a Forsaken, {name}. Usually it's a sword.",
	["Brace yourselves, {name}. This helps. And each other, if it comes to that."] =
		"Hold on tight, {name}. This helps. And to each other, if it comes to that.",
	["Heard the earth grumble just now, {name}? It was giving you this. Good."] =
		"Heard the earth grumble just now, {name}? That was it handing you this.",
	["No reason, {name}. It just felt like a {buff} sort of day."] =
		"No reason, {name}. It just felt like a day for {buff}.",
	["Mograine would approve of this, {name}. Grimly; he approves of all grimly."] =
		"Mograine would approve of this, {name}. Grimly. He does everything grimly.",
	["Right, {name}: I hit first, you hit hardest. That'll help."] =
		"Right, {name}: I hit first, you hit hardest. That shout will help.",
	["Strangers ask you for wisdom, {name}? I give them this. And say eat something."] =
		"Strangers ask you for wisdom, {name}? I give them this, and tell them to eat.",
	["Excellent, {name}. You fight like a true dragonflight."] =
		"Excellent, {name}. You fight like a whole dragonflight.",
	["That'll keep you warm, {name}. Tauren wade. If it's deep, you're riding on me."] =
		"That'll keep the chill off, {name}. If the water's deep, you're riding on me.",
	["Take this, {name}. Whatever we fight today, it's nothing personal. Thorough."] =
		"Whatever we fight today, {name}, it's nothing personal. Take this. Be thorough.",
	["Walk with me after dark, {name}. With eyes like ours, and this, no lantern."] =
		"Take this and walk with me after dark, {name}. Our eyes are lantern enough.",
}

-- How long after the last exchange with somebody the next still belongs to the
-- same visit, in seconds (RP.Heard, RP.Familiar).
RP.VISIT = 120

do
	-- The reason on a queue entry to the kind of line it wants. A group member
	-- you target keeps the group lines (the reason says "target", inGroup still
	-- says where they stand: see RP.Pick); the target, nearby and anything new
	-- outside your group get an offer.
	local KIND = { owed = "thanks", asked = "asked", group = "group" }

	local GetTime = _G.GetTime

	-- Our own race, faction and class are ours to read, but through ns.plain
	-- anyway: a secret must never reach a comparison.
	local function Ask(fn, ...)
		if type(fn) ~= "function" then return nil end
		local ok, a, b = pcall(fn, ...)
		if not ok then return nil end
		return ns.plain(a), ns.plain(b)
	end

	-- What the client answers where "no" is an answer too (IsResting says
	-- false, IsInInstance false): known is false when it would not say at
	-- all -- no such function, a throw, or a secret in either answer.
	local function Read(fn, ...)
		if type(fn) ~= "function" then return false end
		local ok, a, b = pcall(fn, ...)
		if not ok then return false end
		local secret = _G.issecretvalue
		if secret and (secret(a) or secret(b)) then return false end
		return true, a, b
	end

	-- A class token that may be compared and used as a key: MAGE, PRIEST.
	local function ClassToken(value)
		value = ns.plain(value)
		if type(value) ~= "string" or #value > 20 or not value:find("^%u+$") then return nil end
		return value
	end

	-- The lines this speaker leaves out: RP.MASCULINE's for a woman, in a
	-- language that has them; nil for everybody else. The sex is the player's
	-- own, which the client always says.
	local function Leaving()
		local code = ns.LOCALE == "esMX" and "esES" or ns.LOCALE
		local list = RP.MASCULINE[code]
		if not list or type(_G.UnitSex) ~= "function" then return nil end
		if ns.plain(_G.UnitSex("player")) ~= 3 then return nil end
		return list
	end

	-- The English a line was read under, for the tests.
	function RP.EnglishOf(text) return ENGLISH[text] end

	-- No line at all, for a mark that says nothing now, and the pools that say
	-- thanks: every other is said over something handed across, so a thank-you
	-- with nothing given back keeps to these (both RP.Pick).
	local NONE = {}
	local THANKS = { race = true, faction = true, general = true, class = true, trade = true }

	-- RP.GIFT's pools, for LeaveOut's floor.
	local GIFT_POOL = {}
	for _, pool in pairs(RP.GIFT) do GIFT_POOL[pool] = true end

	-- Which lines of this pool are left out (text -> true), or nil: none are
	-- flagged, or leaving them out would take the pool below RP.SPREAD lines.
	-- `floor` is how many lines the pool must keep, RP.SPREAD unless said:
	-- the thanks for a gift (RP.GIFT) keep none, since a woman who would hear
	-- only a man's voice in a pool of two is better heard in another pool.
	local function LeaveOut(pool, leaving, floor)
		local out, total, n = nil, 0, 0
		for _, text in ipairs(pool) do
			total = total + 1
			if leaving[ENGLISH[text]] then
				out = out or {}
				out[text] = true
				n = n + 1
			end
		end
		if out and total - n < (floor or RP.SPREAD) then return nil end
		return out
	end

	-- The player's people ("dwarf", or nil for a race with no family), side
	-- ("Alliance", "Horde" or "Neutral") and class token (nil when unknown).
	function RP.Player()
		local _, race = Ask(_G.UnitRace, "player")
		local faction = Ask(_G.UnitFactionGroup, "player")
		if faction ~= "Alliance" and faction ~= "Horde" then faction = "Neutral" end
		local _, class = Ask(_G.UnitClass, "player")
		return RP.FAMILY[race], faction, ClassToken(class)
	end

	-- The lines a table has for this kind of moment; a group member hears the
	-- offers when there are no group lines (a people's at half weight: see
	-- RP.Pick).
	local function PoolFor(tbl, kind)
		if type(tbl) ~= "table" then return nil end
		return tbl[kind] or (kind == "group" and tbl.offer) or nil
	end
	RP.PoolFor = PoolFor

	-- The unit token on the entry, while it still holds the person on it. It
	-- was taken when the queue was built and may since be somebody else, so
	-- their name has to still be on it.
	local function Holding(entry)
		if type(entry) ~= "table" or type(entry.unit) ~= "string" then return nil end
		local ok, name = pcall(ns.UnitFullName, entry.unit)
		if not ok or name == nil or name ~= entry.name then return nil end
		return entry.unit
	end

	-- Whether the person on the prompt is of our people. Their race is often
	-- a secret for a stranger, and then they are not kin as far as anybody
	-- can tell.
	function RP.IsKin(entry, family)
		if not family then return false end
		local unit = Holding(entry)
		if not unit then return false end
		local _, race = Ask(_G.UnitRace, unit)
		return race ~= nil and RP.FAMILY[race] == family
	end

	-- Which RP.TARGET pool the person being helped calls for: "sameclass" for
	-- our own class (RP.Pick then adds RP.SAME's lines), their class token
	-- otherwise, nil when it is unknown. The queue read their class with their
	-- name; a token still holding them is asked when it did not.
	function RP.Target(entry, mine)
		if type(entry) ~= "table" then return nil end
		local theirs = ClassToken(entry.class)
		if not theirs then
			local unit = Holding(entry)
			if unit then
				local _, class = Ask(_G.UnitClass, unit)
				theirs = ClassToken(class)
			end
		end
		if not theirs then return nil end
		if theirs == mine then return "sameclass" end
		return theirs
	end

	local function SpellName(id)
		local spells = _G.C_Spell
		local name = spells and Ask(spells.GetSpellName, id)
		if name == nil then name = Ask(_G.GetSpellInfo, id) end
		return name
	end

	local function GiftId(entry)
		local owed = ns.owed
		local debt = type(owed) == "table" and type(entry.name) == "string" and owed[entry.name]
		local id = type(debt) == "table" and ns.plain(debt.spell) or nil
		if type(id) ~= "number" then return nil end
		return id
	end

	-- The name of the spell they gave you, for {gift}, or nil when it is not
	-- known. The debt records it (Core's NoteFavour files the spell with the
	-- favour); a debt kept across a reload does not, and gets no trade line.
	-- Roll a few hands in a stand-in as entry.gift.
	function RP.Gift(entry)
		if type(entry) ~= "table" then return nil end
		local name = entry.gift
		if name == nil then
			local id = GiftId(entry)
			if not id then return nil end
			name = SpellName(id)
		end
		name = ns.plain(name)
		if type(name) ~= "string" or name == "" or name:find("[|\r\n]") then return nil end
		return name
	end

	-- The favours no buff of Buffs.lua holds (its favourOnly ids), by every
	-- rank's id: a Soulstone, Water Walking, and on retail Unending
	-- Breath, which elsewhere is a warlock's buff and found under BUFF_BY_ID
	-- first, as Detect Invisibility now is everywhere it exists (its buff names
	-- these lines as its `gift`) and Fear Ward is (a priest's buff, fearward). 27239 is Burning Crusade's sixth Soulstone.
	local FAVOUR_KEY = {
		[20707] = "soulstone", [20762] = "soulstone", [20763] = "soulstone",
		[20764] = "soulstone", [20765] = "soulstone", [27239] = "soulstone",
		[546] = "waterwalking",
		[132] = "detectinvis", [2970] = "detectinvis", [11743] = "detectinvis",
		[5697] = "breath",
	}

	-- The buff key of the spell they gave you ("intellect", "thorns"), for
	-- RP.GIFT, or nil: the debt's spell looked up in Buffs.lua's ids, where
	-- any rank or group version of it is filed, or among the favours above.
	-- Roll a few's stand-in hands its key in as entry.giftKey.
	function RP.GiftKey(entry)
		if type(entry) ~= "table" then return nil end
		local key = entry.giftKey
		if key == nil then
			local id = GiftId(entry)
			local byId = ns.BUFF_BY_ID
			local buff = id and type(byId) == "table" and byId[id]
			key = type(buff) == "table" and buff.key or (id and FAVOUR_KEY[id]) or nil
			-- A buff thanked with another pool's lines (Buffs.lua, gift): Detect
			-- Invisibility for your group, by the lines written for it as a favour.
			if type(buff) == "table" and type(buff.gift) == "string" then key = buff.gift end
		end
		if type(key) ~= "string" then return nil end
		return key
	end

	-- Where this is, for RP.PLACE: "instance" in a dungeon or raid, "battle"
	-- in a battleground or an arena, "city" while resting (a city or an inn),
	-- "wild" anywhere else outdoors; nil in a scenario, and whenever the client
	-- will not say, since the wilds guessed in an inn read wrong.
	function RP.Place()
		local known, inside, what = Read(_G.IsInInstance)
		if not known then return nil end
		if inside then
			if what == "party" or what == "raid" then return "instance" end
			if what == "pvp" or what == "arena" then return "battle" end
			return nil
		end
		local sure, resting = Read(_G.IsResting)
		if not sure then return nil end
		if resting then return "city" end
		return "wild"
	end

	-- Whether the player stands in their own people's city (RP.HOME), by the
	-- map the client says they are on: false for a people with none, and
	-- whenever the client will not say.
	function RP.Home(family)
		local maps = family and RP.HOME[family]
		local C_Map = _G.C_Map
		if type(maps) ~= "table" or type(C_Map) ~= "table" then return false end
		local known, id = Read(C_Map.GetBestMapForUnit, "player")
		return known and type(id) == "number" and maps[id] == true
	end

	-- Two lists of lines as one pool, so the moment can add to a pool without
	-- adding to its share of the draw; either alone when the other is missing.
	local function Both(a, b)
		if type(a) == "string" then a = { a } end
		if type(b) ~= "table" or b[1] == nil then return a end
		if type(a) ~= "table" then return b end
		local out = {}
		for i = 1, #a do out[i] = a[i] end
		for i = 1, #b do out[#a + i] = b[i] end
		return out
	end

	-- The hour on the realm's clock, for RP.TIME and a people's own hour:
	-- "morning" from five until eleven (5:00 to 10:59), "night" from ten at
	-- night until five (22:00 to 4:59), nil in between and when the client
	-- will not say.
	function RP.Hour()
		local known, hour = Read(_G.GetGameTime)
		if not known or type(hour) ~= "number" then return nil end
		if hour >= 5 and hour <= 10 then return "morning" end
		if hour >= 22 or hour <= 4 then return "night" end
		return nil
	end

	-- How often buffs have passed between the player and each person this
	-- session, for RP.HISTORY: counted from what Core tells the ledger, in memory
	-- only, since "again" is about today's session. A favour counts once when it
	-- arrives and its return completes it; a buff given unasked or asked for
	-- counts once. And one visit counts once: a second blessing for somebody who
	-- has not moved since the first, or one given back seconds later, is no
	-- meeting again ("Back already?"), so what follows within RP.VISIT seconds
	-- adds nothing, and only a visit's first buff speaks of meeting (RP.Familiar).
	local met = {}        -- [name] = exchanges this session
	local seen = {}       -- [name] = when the last of them was
	local waiting = {}    -- [name] = true while a counted favour is unreturned
	-- [name] = the last settle, for a refusal to take back, and forgotten at the
	-- next visit's first favour: while a visit lasts, that you gave in it.
	local lastSettle = {}
	local people = 0      -- names in met, so a long session cannot grow it forever
	local MAX_PEOPLE = 500

	local function Count(name, by)
		if met[name] == nil then
			if people >= MAX_PEOPLE then
				wipe(met)
				wipe(seen)
				wipe(waiting)
				wipe(lastSettle)
				people = 0
			end
			people = people + 1
		end
		met[name] = math.max(0, (met[name] or 0) + by)
	end

	local function SameVisit(name)
		return seen[name] ~= nil and GetTime() - seen[name] < RP.VISIT
	end

	function RP.Heard(event, a, b)
		if event == "Received" then
			-- a = the favour (name, spell, class), b = nothing we cast helps them
			local name = type(a) == "table" and a.name
			if type(name) ~= "string" then return end
			if not waiting[name] and not SameVisit(name) then Count(name, 1) end
			if not SameVisit(name) then lastSettle[name] = nil end
			seen[name] = GetTime()
			if not b then waiting[name] = true end
		elseif event == "Settled" then
			-- a = the name, b = the debt that stood, nil for a buff unasked
			if type(a) ~= "string" then return end
			local gift = not b
			-- A debt kept from before a reload was never counted here.
			local counted = (gift or not waiting[a]) and not SameVisit(a)
			if counted then Count(a, 1) end
			waiting[a] = nil
			lastSettle[a] = { clock = GetTime(), gift = gift, counted = counted, before = seen[a] }
			seen[a] = GetTime()
		elseif event == "Refused" then
			-- a = the name, b = the stamp on the settle the server refused
			local undo = type(a) == "string" and lastSettle[a]
			if not undo or undo.clock ~= b then return end
			lastSettle[a] = nil
			seen[a] = undo.before
			if not undo.gift then waiting[a] = true elseif undo.counted then Count(a, -1) end
		elseif event == "LetGo" then
			if type(a) == "string" then waiting[a] = nil end
		end
	end

	-- Which RP.HISTORY pool this exchange calls for: "again" for the second
	-- or third this session, "regular" from the fourth, nil for the first. A
	-- thank-you is for a favour already counted; anything else is one more,
	-- unless it belongs to the visit going on. Nor does the second buff of a
	-- visit speak of meeting again, on the fifth visit as on the first; a
	-- thank-you may still while nothing has gone their way in it, since the
	-- favour it answers is what began the visit. Roll a few hands in its own
	-- count as entry.met.
	function RP.Familiar(entry, kind)
		if type(entry) ~= "table" then return nil end
		local n = entry.met
		if type(n) ~= "number" then
			local name = entry.name
			if type(name) ~= "string" then return nil end
			if SameVisit(name) and (kind ~= "thanks" or lastSettle[name]) then return nil end
			n = met[name] or 0
			if not (kind == "thanks" and waiting[name]) and not SameVisit(name) then n = n + 1 end
		end
		if n >= 4 then return "regular" end
		if n >= 2 then return "again" end
		return nil
	end

	-- The lines said lately, oldest first, and how many times each is among
	-- them, by the line as written (RP.RECENT). A line counts once a press
	-- carries it (Prompt/Press.lua, OnPostClick), not when it is picked: the
	-- prompt picks a line for its tooltip, and the press can leave it out.
	local lately, latelyCount = {}, {}
	-- The last line said, as written, for Never say my last line again (What
	-- I say, Options/Say.lua). Kept apart from the memory above, whose length
	-- is RP.RECENT's. Like it, for this session only: a reload forgets it.
	-- false once a press has said one of the player's own lines instead
	-- (RP.SaidOwn): the last line said is then no In character line at all.
	local lastSaid

	function RP.Remember(text)
		if type(text) ~= "string" then return end
		lastSaid = text
		lately[#lately + 1] = text
		latelyCount[text] = (latelyCount[text] or 0) + 1
		local keep = tonumber(RP.RECENT) or 0
		while #lately > keep do
			local old = table.remove(lately, 1)
			local left = latelyCount[old] - 1
			latelyCount[old] = left > 0 and left or nil
		end
	end

	-- The last In character line a press or a whispered thank-you carried this
	-- session, as written ({name} and {buff} still in it), or nil: nil too when
	-- the last line a press carried was one of the player's own (RP.SaidOwn), so
	-- the button never leaves out an older line than the one just heard.
	function RP.Last() return lastSaid or nil end

	-- A press said a line that is no In character line (My own lines, mixed in:
	-- Speech.lua's MixedIn hands it back with no line as written). Called by
	-- Prompt/Press.lua, OnPostClick.
	function RP.SaidOwn() lastSaid = false end

	-- Whether the last line a press carried was one of the player's own.
	function RP.LastWasOwn() return lastSaid == false end

	-- Lines left out (What I say; speech.leftOut): the lines as written that the
	-- pick never chooses, as a set, made again only when the list changes (a
	-- box edit writes a new table, the button adds a row). Repaired at load by
	-- Core's ClampSettings; a row matching no line costs nothing.
	local outList, outCount, outSet = nil, -1, {}
	local function LeftOut()
		local db = ns.db and ns.db.profile
		local list = db and type(db.speech) == "table" and db.speech.leftOut
		if type(list) ~= "table" then return nil end
		if list ~= outList or #list ~= outCount then
			outList, outCount, outSet = list, #list, {}
			for _, text in ipairs(list) do
				if type(text) == "string" then outSet[text] = true end
			end
		end
		if outCount == 0 then return nil end
		return outSet
	end

	-- A row of Lines left out as the line reads now, for the load-time repair
	-- (Core's ClampSettings): RP.RESPELLED's, and the trolls', whose every "the"
	-- became "da". In another language, by the line's earlier readings there
	-- (Locales/Respelled). Any other row as it is.
	function RP.Now(text)
		local key = ns.RESPELLED and ns.RESPELLED[text]
		local translated = ns.L
		local mended = key and translated[key]
		if mended and ENGLISH[mended] then return mended end
		local now = RP.RESPELLED[text] or text:gsub("^The ", "Da "):gsub(" ([Tt])he ", function(t)
			return t == "T" and " Da " or " da "
		end)
		return ENGLISH[now] == now and now or text
	end

	-- One line for this person, now, with the channel command in front, and
	-- the line as written for RP.Remember; or nil when nothing fits. Every
	-- pool the moment calls for is gathered, each at its share of the draw
	-- (RP.WEIGHT, RP.SPREAD), and every candidate is measured before the roll
	-- rather than after it, so a long name or spell leaves the shorter lines
	-- to choose from instead of silence. A line said in the last RP.RECENT
	-- gets no share while another still fits, and only then: the memory never
	-- silences the set.
	--
	-- entry.lean (Roll a few's context rows) keeps the draw to the pool of
	-- that name, where it has a line that fits. The queue never sets it.
	function RP.Pick(entry, command, budget)
		if type(entry) ~= "table" or type(command) ~= "string" or type(budget) ~= "number" then
			return nil
		end
		local family, faction, class = RP.Player()
		-- Never a stranger's "for the road" to somebody in your own group.
		local kind = KIND[entry.reason] or (entry.inGroup and "group") or "offer"
		local name = entry.short or entry.name
		-- First name only (Speech.lua, ns.SaidName): the words, never the whisper's address.
		if ns.SaidName then name = ns.SaidName(name) end
		-- Say names of (Speech.lua, ns.SaysNameOf): the line without it, for a stranger.
		local named = ns.SaysNameOf(entry)
		local single = entry.buff and ns.BuffName(entry.buff)
		local key = type(entry.buff) == "table" and entry.buff.key
		-- {buff} is the spell that goes out: a group cast's own name
		-- (GroupBuffs.lua), which the macro casts.
		local buff = entry.groupCast and ns.EntrySpellName and ns.EntrySpellName(entry) or single
		-- A line that names the single spell outright ("Mark of the Wild,
		-- {name}.") would be wrong under Gift of the Wild, so it sits out.
		local notSaying = entry.groupCast and single ~= buff and single or nil
		local gift = kind == "thanks" and RP.Gift(entry) or nil
		-- "Your Fortitude for my Fortitude" is no trade: like with like, by the
		-- single names on both sides or by the buff, since the favour may have
		-- been the group version (a Prayer of Fortitude, filed under the same
		-- key in Buffs.lua), which is named otherwise.
		if gift ~= nil and (gift == single or (key and RP.GiftKey(entry) == key)) then gift = nil end
		-- The same for a buff thanked with another pool's lines (Buffs.lua, gift).
		if gift ~= nil and key and entry.buff.gift and RP.GiftKey(entry) == entry.buff.gift then gift = nil end
		local weight, spread, about = RP.WEIGHT, RP.SPREAD, RP.ABOUT
		local leaving = Leaving()
		-- The marked lines (RP.BACK and the two next to it) that would be untrue
		-- here: a return where nothing is returned, the mana of somebody with
		-- none, a swing for somebody who casts. And what an allied race does not
		-- say of itself (RP.NOT_SAID_BY).
		local nothingBack = entry.nothingBack == true
		local helped = RP.Target(entry, class)
		local back = nothingBack and RP.BACK or NONE
		local mana = class and not ns.MANA_CLASSES[class] and RP.MANA or NONE
		local swing = ns.CASTER_CLASSES[helped == "sameclass" and class or helped] and RP.SWING or NONE
		local _, people = Ask(_G.UnitRace, "player")
		local never = RP.NOT_SAID_BY[people] or NONE
		-- The lines the player left out (speech.leftOut). A pool all left out
		-- adds nothing, as a pool with nothing that fits; with nothing left in
		-- any pool the pick answers nil, as when no line fits the macro.
		local out = LeftOut()

		local lines, weights, tags, texts, total = {}, {}, {}, {}, 0
		local function add(pool, share, tag)
			if nothingBack and not THANKS[tag] then return end
			if type(pool) == "string" then pool = { pool } end
			if type(pool) ~= "table" or type(share) ~= "number" then return end
			local left = leaving and LeaveOut(pool, leaving, GIFT_POOL[pool] and 0 or nil)
			local first = #lines + 1
			for _, text in ipairs(pool) do
				-- A line that would say an empty name or spell is left out,
				-- not said with a hole in it.
				local usable = type(text) == "string"
					and (name or not text:find("{name}", 1, true))
					and (named or ns.WithoutName(text))
					and (buff or not text:find("{buff}", 1, true))
					and (gift or not text:find("{gift}", 1, true))
					and not (notSaying and text:find(notSaying, 1, true))
					-- Nor one about a spell of ours (RP.ABOUT) while another goes out.
					and (about[text] == nil or about[text] == key)
					and not (back[text] or mana[text] or swing[text])
					and not never[ENGLISH[text]]
					-- Nor a line this language gives a man's voice, for a woman.
					and not (left and left[text])
					-- Nor one the player left out.
					and not (out and out[text])
				if usable then
					local said = named and text or ns.WithoutName(text)
					said = ns.Swap(ns.Swap(ns.Swap(said, "{name}", name), "{buff}", buff), "{gift}", gift)
					said = said:gsub("[ \t\r\n]+", " "):match("^ *(.-) *$")
					local line = "/" .. command .. " " .. said
					if said ~= "" and #line <= budget then
						lines[#lines + 1] = line
						tags[#lines] = tag
						texts[#lines] = text
					end
				end
			end
			local fits = #lines - first + 1
			if fits == 0 then return end
			local each = share * math.min(fits, spread) / fits
			for i = first, #lines do
				weights[i] = each
				total = total + each
			end
		end

		-- Who is speaking. A people with no group lines speaks its offers to
		-- the group at half weight: some of them are for a stranger on a road.
		-- Its lines about how other peoples take to it are the moment's own
		-- too, for somebody who is not kin, away from home.
		local race = RP.RACE[family]
		local kin = RP.IsKin(entry, family)
		local place = RP.Place()
		local home = place == "city" and RP.Home(family)
		local own = race and race[kind]
		if own then
			local outsider = not kin and not home and race.outsider
			add(Both(own, outsider and outsider[kind]), weight.race, "race")
		else
			add(PoolFor(race, kind), weight.race / 2, "race")
		end
		if kin then add((race and race.kin) or RP.KIN, weight.kin, "kin") end
		local side = RP.FACTION[faction]
		if kind == "group" then
			-- The side's offers are for a stranger on a road: said to the
			-- group only while the side has no group lines to say.
			if side.group then
				add(side.group, weight.group, "group")
			else
				add(side.offer, weight.faction, "faction")
			end
			add(RP.GENERAL.group, weight.group, "group")
		else
			add(PoolFor(side, kind), weight.faction, "faction")
			add(RP.GENERAL[kind], weight.general, "general")
		end
		add(PoolFor(RP.CLASS[class], kind), weight.class, "class")

		-- And the moment. Returning a favour, the pools that do not say thank
		-- you -- the spell, the place, the hour, whoever is helped -- weigh
		-- half, so a thank-you mostly sounds like one.
		local aside = kind == "thanks" and 0.5 or 1
		add(key and RP.SPELL[key], weight.spell * aside, "spell")
		if gift then add(RP.TRADE, weight.trade, "trade") end
		-- Filed with the trade lines, so Roll a few's favour row shows either.
		if gift then add(RP.GIFT[RP.GiftKey(entry)], weight.gift, "trade") end
		add(RP.HISTORY[RP.Familiar(entry, kind)], weight.history, "history")
		-- At home, the people's own city in place of anybody's.
		local city = home and race and race.city
		if city then
			add(city, weight.home, "home")
		else
			add(RP.PLACE[place], weight.place * aside, "place")
		end
		local hour = RP.Hour()
		add(RP.TIME[hour], weight.time * aside, "time")
		add(race and hour and race[hour], weight.hour, "hour")
		-- Whoever is helped, and the spell on a class it does little for: a
		-- spell Buffs.lua marks manaOnly on this client, since Mists' Arcane
		-- Brilliance gives a warrior the same crit it gives a mage. Two of a class
		-- hear what the class says to its own and what any two of a trade would,
		-- as one pool.
		local them = RP.TARGET[helped]
		if helped == "sameclass" then them = Both(RP.SAME[class], them) end
		local onto = key and entry.buff.manaOnly and RP.ONTO[key]
		add(Both(them, onto and onto[helped]), weight.target * aside, "target")
		if total <= 0 then return nil end

		local lean = entry.lean
		if lean ~= nil then
			local leaning = 0
			for i = 1, #lines do
				if tags[i] == lean then leaning = leaning + weights[i] end
			end
			if leaning > 0 then
				for i = 1, #lines do
					if tags[i] ~= lean then weights[i] = 0 end
				end
				total = leaning
			end
		end

		-- Nothing said lately, while anything else is left to say.
		local fresh = 0
		for i = 1, #lines do
			if not latelyCount[texts[i]] then fresh = fresh + weights[i] end
		end
		if fresh > 0 and fresh < total then
			for i = 1, #lines do
				if latelyCount[texts[i]] then weights[i] = 0 end
			end
			total = fresh
		end

		local roll = math.random() * total
		local chosen
		for i = 1, #lines do
			roll = roll - weights[i]
			if roll < 0 then
				chosen = i
				break
			end
		end
		-- Only rounding misses: the last line with any share.
		if not chosen then
			for i = #lines, 1, -1 do
				if weights[i] > 0 then
					chosen = i
					break
				end
			end
		end
		if not chosen then return nil end
		return lines[chosen], texts[chosen]
	end

	-- Line n of a pool, or with names (ENGLISH or ENGLISH_NOW), as it read
	-- before translation; a pool of one line as a plain string has only a
	-- line 1. On a client in another language the pools were thinned at load,
	-- so line n there is the nth translated line, and the box shows no line
	-- the set would not say.
	local function Nth(pool, n, names)
		local text = pool
		if type(pool) == "table" then
			text = pool[n]
		elseif n ~= 1 then
			return nil
		end
		if type(text) ~= "string" then return nil end
		return names and names[text] or text
	end

	-- A list of example lines, and put(pool, now, before) to add a pool's
	-- first lines to it: `now` of them for the box as it is, or with older,
	-- `before` of them (none when not given) for the box as beta.10 to 1.5.0
	-- filled it, one line of each of fewer pools. Players still have that one
	-- saved, and it must still read as the untouched set (RP.Active).
	-- Today's box shows each line once, in case two lines were translated
	-- alike; the older box never checked, and is rebuilt as it was. With
	-- english, today's pools (RP) are put back by the key they were read
	-- under first, the older ones (RP.BEFORE) by the last.
	local function Lines(english, older, pools)
		local names = english and (pools == RP and ENGLISH_NOW or ENGLISH)
		local out, seen = {}, {}
		local function put(pool, now, before)
			for i = 1, older and (before or 0) or now do
				local text = Nth(pool, i, names)
				if text == nil then return end
				if older or not seen[text] then
					seen[text] = true
					out[#out + 1] = text
				end
			end
		end
		return out, put
	end

	-- The box begins with a people's lines and its side's: what a thank-you,
	-- an answer and an offer sound like, then a group and kin. The people's
	-- most, since the set speaks mostly as them; beta.10 to 1.5.0 showed a
	-- line of each, the side's offer and the general group line. A people
	-- with no lines of its own (as the Haranir until 1.7.2) has its side's lines in their
	-- place and the general ones in the side's. From pools, RP or RP.BEFORE.
	local function Head(put, family, faction, pools)
		local race, side, general = pools.RACE[family], pools.FACTION[faction] or {}, pools.GENERAL
		if race then
			put(race.thanks, 4, 1) put(race.asked, 3, 1) put(race.offer, 4, 1) put(side.offer, 2, 1)
			put(race.group, 3) put(side.group, 2) put(general.group, 0, 1) put(race.kin or pools.KIN, 1)
		else
			put(side.thanks, 4, 1) put(side.asked, 3, 1) put(side.offer, 4, 1)
			put(general.thanks, 2, 1) put(general.offer, 2, 1) put(side.group, 3) put(general.group, 2)
		end
	end

	-- Then the set noticing the moment: the class's offers, somebody met
	-- again, a dungeon, and the people's own hours where it has them.
	local function Tail(put, class, family, pools)
		put(PoolFor(pools.CLASS[class], "offer"), 2, 1)
		put(pools.HISTORY.again, 1, 1)
		put(pools.PLACE.instance, 1, 1)
		local race = pools.RACE[family]
		if race then put(race.night, 1) put(race.morning, 1) end
	end

	-- What the phrase box shows for a people, side and class: the first few
	-- lines of their pools, always the same ones, so the box can be
	-- recognised as untouched. With english, the same lines as they read
	-- before translation; with older, the box as beta.10 to 1.5.0 filled it;
	-- with pools, from those (RP.BEFORE) rather than from today's.
	local function Examples(family, faction, class, english, older, pools)
		pools = pools or RP
		local out, put = Lines(english, older, pools)
		Head(put, family, faction, pools)
		Tail(put, class, family, pools)
		return table.concat(out, "\n")
	end
	RP.Examples = Examples

	function RP.Text()
		return Examples(RP.Player())
	end

	-- The five lines beta.9 put in the box for a people and side, from
	-- RP.LEGACY, where they are kept as it saved them.
	local function Frozen(family, faction, english)
		local legacy = RP.LEGACY
		local race, side, general = legacy.race[family], legacy.side[faction] or {}, legacy.general
		local five = race and { race[1], race[2], race[3], side[3], general.group }
			or { side[1], side[2], side[3], general.thanks, general.offer }
		local out = {}
		for i = 1, 5 do
			local text = Nth(five[i], 1, english and ENGLISH)
			if text then out[#out + 1] = text end
		end
		return table.concat(out, "\n")
	end

	local FACTIONS = { "Alliance", "Horde", "Neutral" }
	local lastText, lastAnswer

	-- The boxes the examples have been, each as Lines' older and the pools it
	-- is made of: today's; 1.6.5 to the second rewording's, before
	-- RP.LEGACY.reworded2 (RP.BETWEEN); 1.6.4's, today's box of the lines as they
	-- read before both rewordings; and beta.10 to 1.5.0's eight, of those lines
	-- too.
	local TODAY = { false, RP }
	local SAVED = { TODAY, { false, RP.BEFORE }, { true, RP.BEFORE } }
	-- And the box of 1.6.5 to the second rewording (RP.BETWEEN), next to today's.
	SAVED[2], SAVED[3], SAVED[4] = { false, RP.BETWEEN }, SAVED[2], SAVED[3]

	-- Whether text is the examples of any people, side and class, in the
	-- client's language or, with english, as they read before translation;
	-- with older, the boxes earlier versions filled count too: 1.6.4's, the
	-- eight lines of beta.10 to 1.5.0 and beta.9's five. Every class's
	-- examples begin with their people's and side's, so only the classes of a
	-- beginning the text has are tried.
	local function IsExamples(text, english, older)
		local classes = { false }
		for class in pairs(RP.CLASS) do classes[#classes + 1] = class end
		local families = { false }
		for family in pairs(RP.RACE) do families[#families + 1] = family end
		local forms = older and SAVED or { TODAY }
		for _, faction in ipairs(FACTIONS) do
			for _, family in ipairs(families) do
				family = family or nil
				for _, form in ipairs(forms) do
					local out, put = Lines(english, form[1], form[2])
					Head(put, family, faction, form[2])
					local head = table.concat(out, "\n")
					if text:sub(1, #head) == head then
						for _, class in ipairs(classes) do
							if text == Examples(family, faction, class or nil, english, form[1], form[2]) then
								return true
							end
						end
					end
				end
				if older and text == Frozen(family, faction, english) then return true end
			end
		end
		return false
	end

	-- The box with each line that is one of an example's earlier translations
	-- (RP.LEGACY_TRANSLATED) as that line reads now, line by line. A line that
	-- is not one is left as it is, so a box with a line of the player's own in
	-- it still matches no examples.
	local earlier
	local function Modernise(text)
		if earlier == nil then
			earlier = {}
			local byLocale = RP.LEGACY_TRANSLATED
			local set = byLocale and byLocale[ns.LOCALE == "esMX" and "esES" or ns.LOCALE]
			for key, olds in pairs(set or {}) do
				local now = rawget(ns.L, key)
				if now ~= nil then
					for _, old in ipairs(olds) do earlier[old] = now end
				end
			end
		end
		-- A box filled by a client in another language first (RP.OTHER_HASH).
		text = RP.InThisLanguage(text)
		return (text:gsub("[^\n]+", earlier))
	end

	-- Whether "In character" is what speaks. The box is compared with the
	-- examples of every people, side and class, not only this character's: on a
	-- shared profile, the dwarf mage who picked the set has not edited anything
	-- the orc warrior should lose. English examples count too, and the boxes
	-- earlier versions saved (1.6.4's, beta.10 to 1.5.0's eight lines, beta.9's
	-- five), and those with the examples as they were translated then.
	function RP.Active(speech)
		if type(speech) ~= "table" or speech.presetChoice ~= "incharacter" then return false end
		local text = speech.phrases
		if type(text) ~= "string" then return false end
		if text == lastText then return lastAnswer end
		local answer = IsExamples(text, false, true) or IsExamples(text, true, true)
		if not answer then
			local now = Modernise(text)
			answer = now ~= text and IsExamples(now, false, true)
		end
		lastText, lastAnswer = text, answer
		return answer
	end

	-- The load-time repair (Core's ClampSettings) for this set: examples saved in
	-- English, or in an earlier version's shorter box, become this character's
	-- examples as they read now, as the fixed sets' English text does. On an
	-- English client an untouched box of today's is left as it is.
	function RP.Repair(speech)
		if not RP.Active(speech) or IsExamples(speech.phrases) then return end
		speech.phrases = RP.Text()
	end

	-- What each reason is called when Roll a few prints it.
	local ROLL = {
		{ reason = "owed", label = L["Returning a favour:"] },
		{ reason = "asked", label = L["Answering a request:"] },
		{ reason = "group", label = L["In your group:"] },
		{ reason = "nearby", label = L["Offering unasked:"] },
	}
	-- And two moments the set notices, each leaning on the lines written for
	-- it so the row shows one: a favour whose spell is known, and somebody met
	-- for the third time.
	local GIFTED = { reason = "owed", lean = "trade", label = L["Returning a favour of %s:"] }
	local AGAIN = { reason = "nearby", lean = "history", met = 3, label = L["Meeting somebody a third time:"] }
	local AGAIN_OWED = { reason = "owed", lean = "history", met = 3, label = AGAIN.label }

	-- A spell somebody else might have given: the first of these that is not
	-- the one this character gives, named as the client names it, and its key.
	local STAND_INS = { { "PRIEST", "fortitude" }, { "DRUID", "motw" }, { "MAGE", "intellect" } }
	local function StandInGift(buff)
		local mine = buff and ns.BuffName(buff)
		for _, pick in ipairs(STAND_INS) do
			local other = ns.FindBuff(pick[1], pick[2])
			local id = other and other.ranks and other.ranks[1]
			local name = id and SpellName(id)
			if type(name) == "string" and name ~= "" and name ~= mine then return name, pick[2] end
		end
		return nil
	end

	-- Roll a few for this set: a line for each reason speech is on for, since
	-- the set speaks differently for each, then a favour whose spell is known
	-- and somebody met again, all through ns.PickPhrase and the same budget
	-- the cast path measures. Speaking only when returning a favour keeps to
	-- the favours.
	function RP.Roll(somebody)
		local speech = ns.db and ns.db.profile and ns.db.profile.speech
		local only = speech and speech.onlyWhenReturning
		local buff = ns.ResolveBuff(true)
		local gift, giftKey = StandInGift(buff)
		local rows = only and { ROLL[1] } or { ROLL[1], ROLL[2], ROLL[3], ROLL[4] }
		if gift then rows[#rows + 1] = GIFTED end
		rows[#rows + 1] = only and AGAIN_OWED or AGAIN
		for _, row in ipairs(rows) do
			local fake = { short = somebody, name = somebody, reason = row.reason, buff = buff,
				sampleClass = ns.caps and ns.caps.class,
				lean = row.lean, met = row.met, gift = row.lean == "trade" and gift or nil,
				giftKey = row.lean == "trade" and giftKey or nil }
			local line = ns.PickPhrase(fake, ns.PhraseBudget(fake))
			local label = row.label
			if row == GIFTED then label = label:format(gift) end
			ns.addon:Print("|cff888888" .. label .. "|r "
				.. (line or "|cffff8080" .. L["(nothing -- speech off, or no usable lines)"] .. "|r"))
		end
	end
end

-- On the list after Roleplay, which it is the per-character version of.
ns.PHRASE_SETS.incharacter = {
	label = L["In character"],
	summary = L["an in-character line"],
	text = RP.Text,
}
table.insert(ns.PHRASE_SET_ORDER, 2, "incharacter")
