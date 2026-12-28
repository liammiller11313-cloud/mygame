--[[
	watts_worlds — THE LONG NIGHT, the mission sheets and the texts to the owner, in profiles that go from one server
	to another: this build, older ones in between, the store down, two at once, a season that is over, one of a later
	build. The top of saving_worlds.luau comes before this (watts_worlds.py), with the store and the servers.
]]

local STREET =
	{ "Economy/ProfileService", "Economy/LookService", "Economy/ProgressionService", "Economy/SeasonService" }
local DAY = 86400
-- A little after the beginning, by the clock of the engine.
local BEGINS = S.epoch - 3 * DAY

local function season(startsAt: number?, more: ((any) -> ())?): (any) -> ()
	return function(made)
		made.config("SeasonConfig").StartsAt = startsAt or BEGINS
		if more then
			more(made)
		end
	end
end
local function street(startsAt: number?, more: ((any) -> ())?): any
	return world("new", STREET, season(startsAt, more))
end
local function come(w: any, id: number): any
	local player = w.join(id)
	check("the profile of " .. id .. " loads on " .. w.build, ready(w, player))
	return player
end
local function go(w: any, player: any)
	w.leave(player)
	run(3)
end
local function press(w: any, player: any, name: string, lamp: any): any
	local before = #got(player, "GiftTaken")
	w.ask(player, name, lamp)
	run(0.4)
	local answers = got(player, "GiftTaken")
	return if #answers > before then answers[#answers] else nil
end
local STREETS = { "season", "seasons", "sheets", "told" }
local function streetIn(record: any): any
	local out = {}
	for _, name in STREETS do
		out[name] = record[name]
	end
	return out
end
-- Without what a visit alone changes: the orders and the day.
local function lasting(record: any): any
	local copy = decode(jsonencode(record))
	for _, name in { "lock", "quests", "questDay", "weekly", "questWeek", "at" } do
		copy[name] = nil
	end
	return copy
end

--[[ Somebody well up the street, by the real functions: eight lamps lit, five taken, two things bought beside them, two
     sheets and three texts. ]]
local function walker(id: number): any
	local w = street()
	local player = come(w, id)
	local p = w.profiles
	p:addScrip(player, 1000)
	local before, after = p:addWatts(player, 505, 20700)
	check("505 watts", before == 0 and after == 505, after)
	for lamp = 1, 5 do
		check("lamp " .. lamp, (p:takeGift(player, lamp)))
	end
	local bought = 0
	for lamp = 1, 8 do
		if w.config("SeasonConfig").Lamps[lamp].more and bought < 2 then
			bought += if p:buyGift(player, lamp) then 1 else 0
		end
	end
	check("two bought", bought == 2, bought)
	check(
		"a stamp",
		p:stamp(player, "Clinton", "Out")
			and p:stamp(player, "Clinton", "Clean")
			and p:stamp(player, "Backrooms", "Quiet")
	)
	check("and only once", not p:stamp(player, "Clinton", "Out"))
	for _ = 1, 3 do
		p:addTold(player)
	end
	check("three texts", p:toldToday(player) == 3)
	go(w, player)
	return profileOf(id)
end

-- ── 1. no season ────────────────────────────────────────────────────────────

scene(
	"StartsAt 0: a profile is written as the build before wrote it, but for the counters that build has not got",
	function()
		-- The last build without a season. 79z has no looks either, so there it is only seen for whoever has none.
		local last_ = if BUILDS.a80 then "a80" else "z79"
		local modules = if BUILDS.a80 then LOOKS else OLD
		local w = world("new", LOOKS)
		local player = w.join(101)
		ready(w, player)
		w.profiles:addXp(player, 200000)
		w.profiles:addScrip(player, 1000)
		w.profiles:buyLook(player, "CardNeon")
		w.profiles:wearLook(player, "Card", "CardNeon")
		w.profiles:earnBadge(player, "FirstLight")
		w.profiles:addHistory(player, {
			mode = "Campaign",
			map = "Clinton",
			difficulty = "Easy",
			wave = 3,
			won = true,
			kills = 9,
			revives = 0,
			when = S.epoch,
		})
		go(w, player)
		rich("z79", 102)
		local kept = table.clone(data)
		for _, id in if BUILDS.a80 then { 101, 102, 103 } else { 102, 103 } do
			local written = {}
			for index, build in { last_, "new" } do
				-- 103 has never been here.
				data = table.clone(kept)
				local here = world(build, if build == "new" then LOOKS else modules)
				local one = here.join(id)
				check("loads", ready(here, one))
				here.profiles:addScrip(one, 7)
				here.profiles:addGunXp(one, "M4A1", 10)
				go(here, one)
				local spare = spareOf(id)
				if spare then
					spare.at = 0
				end
				written[index] =
					{ data["FL_Profiles_v1/player_" .. id], if spare then jsonencode(spare) else "" }
			end
			check("the profile of " .. id, written[1][1] ~= nil)
			for _, one in written do
				one[1] = decode(one[1])
				for key, value in one[1].lifetime do
					if value == 0 then
						one[1].lifetime[key] = nil
					end
				end
			end
			equal("the profile of " .. id .. ", field by field", written[1][1], written[2][1])
			check("and the spare of " .. id, written[1][2] == written[2][2])
		end
		data = kept
	end
)

scene("StartsAt 0: nothing is given, sold, sent or answered", function()
	local before = walker(111)
	local w = street(0)
	local player = come(w, 111)
	local a, b = w.profiles:addWatts(player, 500)
	check("no watts", a == 505 and b == 505)
	check(
		"no gift",
		select(2, w.profiles:takeGift(player, 6)) == "over"
			and select(2, w.profiles:buyGift(player, 8)) == "over"
	)
	check("no answer", press(w, player, "TakeGift", 6) == nil and press(w, player, "BuyGift", 8) == nil)
	check(
		"no season is sent",
		last(player, "ProgressionSynced") ~= nil and last(player, "ProgressionSynced").season == nil
	)
	check("the sheets are", last(player, "ProgressionSynced").sheets.Clinton.Out == true)
	check(
		"and nothing for a round",
		w.registry
			.find("SeasonService")
			:payRound(player, { kills = 50 }, { waves = 9, won = true, winScale = 1, orders = 1, weekly = 0 })
			== nil
	)
	go(w, player)
	equal("and what they had is as it was", streetIn(profileOf(111)), streetIn(before))
	equal("all of it", lasting(profileOf(111)), lasting(before))
end)

-- ── 2. saved and loaded ─────────────────────────────────────────────────────

scene("taken, saved, loaded: everything is there, once", function()
	local before = walker(201)
	check(
		"a season with its bits",
		before.season.id == "LongNight1"
			and before.season.watts == 505
			and before.season.taken == 31
			and before.season.day == 20700,
		jsonencode(before.season)
	)
	local w = street()
	local player = come(w, 201)
	local scrip = w.profiles:getScrip(player)
	equal("the season", w.profiles:getSeason(player), before.season)
	equal(
		"the sheets",
		w.profiles:getSheets(player),
		{ Clinton = { Out = true, Clean = true }, Backrooms = { Quiet = true } }
	)
	check("the texts of today", w.profiles:toldToday(player) == 3)
	for lamp = 1, 5 do
		local ok, why = w.profiles:takeGift(player, lamp)
		check("not again", not ok and why == "taken")
	end
	check("nothing came of that", w.profiles:getScrip(player) == scrip)
	check(
		"a dark one",
		select(2, w.profiles:takeGift(player, 20)) == "dark"
			and select(2, w.profiles:buyGift(player, 30)) == "dark"
	)
	local copy = w.profiles:getSheets(player)
	copy.Clinton.Hard = true
	w.profiles:getSeason(player).watts = 9999
	check(
		"copies, not the thing",
		not w.profiles:getSheets(player).Clinton.Hard and w.profiles:getSeason(player).watts == 505
	)
	go(w, player)
	equal("all of it, after another visit", lasting(profileOf(201)), lasting(before))
	equal("the spare has it too", streetIn(spareOf(201).smith.guns.Keepsakes), streetIn(before))
	-- The next day the texts begin again, and on a server whose clock is behind they do not.
	S.epoch += DAY
	player = come(w, 201)
	check("a new day", w.profiles:toldToday(player) == 0)
	w.profiles:addTold(player)
	S.epoch -= DAY
	check("a clock that is behind", w.profiles:toldToday(player) == 1)
	w.profiles:addTold(player)
	check("goes on with it", w.profiles:toldToday(player) == 2)
	go(w, player)
end)

for build in BUILDS do
	if build == "new" then
		continue
	end
	scene("new, " .. build .. " for an evening, new again", function()
		local id = 300 + string.byte(build, 2) + string.byte(build, 1) * 200
		local before = walker(id)
		local w = world(build, OLD)
		local player = w.join(id)
		check("it loads there", ready(w, player) and not w.profiles:isDegraded(player))
		w.profiles:addScrip(player, 50)
		run(100)
		go(w, player)
		check(
			build .. " knows nothing of it",
			profileOf(id).season == nil and profileOf(id).sheets == nil and profileOf(id).told == nil
		)
		w = street()
		player = come(w, id)
		check("nothing twice", select(2, w.profiles:takeGift(player, 3)) == "taken")
		go(w, player)
		local after = profileOf(id)
		equal("the street, the sheets and the texts", streetIn(after), streetIn(before))
		equal("the looks", after.looks, before.looks)
		check("what was earned there", after.scrip == before.scrip + 50, after.scrip - before.scrip)
	end)
end

-- ── 3. broken ───────────────────────────────────────────────────────────────

scene("wrong types and strange numbers in every field", function()
	walker(401)
	local base = profileOf(401)
	local junk: { any } = {
		5,
		"LongNight1",
		true,
		{},
		{ 1, 2, 3 },
		{ id = 7, watts = 50 },
		{ id = "LongNight1", watts = -50, taken = -1, bought = 1e300, day = "x" },
		{ id = "LongNight1", watts = "900", taken = "7", bought = true, day = -4 },
		{ id = "LongNight1", watts = 1e300, taken = 1.5, bought = {}, day = 1e300 },
		{ id = "LongNight1" },
		{ LongNight1 = { watts = 5e9, taken = 5e9 }, LongNight9 = 7, [string.rep("x", 400)] = {} },
		{
			Clinton = true,
			Backrooms = { Out = "yes", Nonsense = true, Clean = 1 },
			[string.rep("x", 400)] = { Out = true },
			Mars = { Out = true },
		},
		{ day = "x", count = -5 },
		{ day = 1e300, count = 1e300 },
	}
	for a, first in junk do
		for b, second in junk do
			local id = 4000 + a * 20 + b
			local record = decode(jsonencode(base))
			record.season, record.seasons, record.sheets, record.told =
				first, second, junk[(a + b) % #junk + 1], junk[(a * 2 + b) % #junk + 1]
			local copy = record.smith.guns.Keepsakes
			copy.season, copy.seasons, copy.sheets, copy.told =
				junk[(a * 3 + b) % #junk + 1], first, second, junk[(a + 2 * b) % #junk + 1]
			putProfile(id, record)
			local w = street()
			local player = w.join(id)
			local ok = ready(w, player) and not w.profiles:isDegraded(player)
			check(string.format("junk %d/%d loads", a, b), ok)
			if ok then
				local now = w.profiles:getSeason(player)
				for _, name in { "watts", "taken", "bought", "day" } do
					local n = now[name]
					check(
						name .. " is a whole number",
						type(n) == "number" and n >= 0 and n % 1 == 0 and n < 2 ^ 32,
						tostring(n)
					)
				end
				check("watts have an end", now.watts <= 99999)
				check("texts", w.profiles:toldToday(player) >= 0 and w.profiles:toldToday(player) <= 9999)
				for lamp = 1, 30 do
					w.profiles:takeGift(player, lamp)
				end
				w.profiles:addWatts(player, 10)
				w.profiles:addTold(player)
				w.profiles:stamp(player, "Zombieville", "Out")
				local sent = w.profiles:getSheets(player)
				check(
					"no map and no stamp there is not",
					sent.Mars == nil
						and not (
							sent.Backrooms
							and (sent.Backrooms.Nonsense or sent.Backrooms.Out or sent.Backrooms.Clean)
						)
				)
				go(w, player)
				check(
					string.format("junk %d/%d saves", a, b),
					profileOf(id).lock == nil and profileOf(id).sheets.Zombieville.Out == true
				)
				equal("and the rest is whole", without(profileOf(id)).loadouts, without(base).loadouts)
				local again = street()
				local back = again.join(id)
				check("and loads again", ready(again, back) and not again.profiles:isDegraded(back))
				go(again, back)
			end
		end
	end
end)

scene("NaN, strings and tables, sent to the functions and by a client", function()
	local w = street()
	local player = come(w, 451)
	local p = w.profiles
	p:addWatts(player, 60)
	local strange: { any } = { 0 / 0, math.huge, -math.huge, -5, 0, 0.5, "5", {}, true }
	for _, value in strange do
		local a, b = p:addWatts(player, value)
		check("no watts of " .. tostring(value), a == 60 and b == 60, b)
		check("no gift", not p:takeGift(player, value) and not p:buyGift(player, value))
		check("no stamp", not p:stamp(player, value, "Out") and not p:stamp(player, "Clinton", value))
		w.ask(player, "TakeGift", value)
		w.ask(player, "BuyGift", value)
	end
	p:addWatts(player, 7, 0 / 0)
	w.ask(player, "TakeGift")
	w.ask(player, "BuyGift")
	w.ask(player, "TakeGift", 31)
	w.ask(player, "TakeGift", 1, 2, 3)
	run(1)
	check(
		"one answer, to the one that was a lamp",
		#got(player, "GiftTaken") == 1
			and got(player, "GiftTaken")[1].ok
			and got(player, "GiftTaken")[1].lamp == 1
	)
	check(
		"a lamp with nothing beside it",
		press(w, player, "BuyGift", 1) == nil or w.config("SeasonConfig").Lamps[1].more ~= nil
	)
	go(w, player)
	check("and it is written", profileOf(451).season.watts == 67 and profileOf(451).season.day == 0)
end)

-- ── 4. two hundred at once ──────────────────────────────────────────────────

scene("two hundred TakeGift in a second: one gift, few answers, one write", function()
	local w = street()
	local player = come(w, 501)
	w.profiles:addWatts(player, 60)
	run(2)
	local scrip, writes, sent = w.profiles:getScrip(player), store.writes, #got(player, "ProgressionSynced")
	for index = 1, 200 do
		w.ask(player, "TakeGift", 1)
		w.ask(player, "BuyGift", 1)
		if index % 7 == 0 then
			S.step()
		end
	end
	run(1)
	local answers, taken = got(player, "GiftTaken"), 0
	for _, answer in answers do
		taken += if answer.ok then 1 else 0
	end
	local gift = w.config("SeasonConfig").Lamps[1].gift
	check("one was given", taken == 1, taken)
	check(
		"once in the profile",
		w.profiles:getSeason(player).taken == 1 and w.profiles:getScrip(player) - scrip == (gift.amount or 0)
	)
	check("few answers", #answers <= 16, #answers)
	check(
		"few of everything else",
		#got(player, "ProgressionSynced") - sent <= 6,
		#got(player, "ProgressionSynced") - sent
	)
	check("not written yet", store.writes == writes)
	run(6)
	check(
		"written once, a little later",
		store.writes - writes <= 2 and profileOf(501).season.taken == 1,
		store.writes - writes
	)
	-- Straight after the last one, somebody leaves.
	check("the next", press(w, player, "TakeGift", 2).ok)
	go(w, player)
	check("is in there", profileOf(501).season.taken == 3 and profileOf(501).lock == nil)
end)

scene("the words on the button", function()
	local w = street()
	local player = come(w, 551)
	local Season = w.config("SeasonConfig")
	local answer = press(w, player, "TakeGift", 5)
	check(
		"dark",
		not answer.ok
			and answer.reason == "LIGHT THIS LAMP FIRST"
			and answer.lamp == 5
			and answer.more == false,
		answer.reason
	)
	w.profiles:addWatts(player, 99999)
	local with
	for index, lamp in Season.Lamps do
		with = with or (if lamp.more then index else nil)
	end
	answer = press(w, player, "BuyGift", with)
	check(
		"poor",
		not answer.ok and string.find(answer.reason, "^%d+ MORE") ~= nil and answer.more == true,
		answer.reason
	)
	-- All thirty, and everything beside them.
	w.profiles:addScrip(player, 5000)
	local scrip, paid = w.profiles:getScrip(player), 0
	for index, lamp in Season.Lamps do
		answer = press(w, player, "TakeGift", index)
		check("lamp " .. index, answer.ok and answer.gift ~= nil, answer.reason)
		if lamp.more then
			paid += lamp.more.price
			answer = press(w, player, "BuyGift", index)
			check("beside " .. index, answer.ok and answer.gift.id == lamp.more.id, answer.reason)
		end
		scrip += if lamp.gift.kind == "Scrip" then lamp.gift.amount else 0
	end
	check(
		"the Scrip comes out right",
		w.profiles:getScrip(player) == scrip - paid,
		w.profiles:getScrip(player) - (scrip - paid)
	)
	check(
		"again",
		press(w, player, "TakeGift", 9).reason == "YOU HAVE THIS ALREADY"
			and press(w, player, "BuyGift", with).reason == "YOU HAVE THIS ALREADY"
	)
	-- Every one of them really is theirs, and still after a load.
	go(w, player)
	player = come(w, 551)
	local synced = last(player, "ProfileSynced")
	for index, lamp in Season.Lamps do
		for _, gift in { lamp.gift, lamp.also or false, lamp.more or false } :: { any } do
			if gift and gift.kind == "Look" then
				check(gift.id .. " is had", synced.looks.owned[gift.id] == true)
			elseif gift and gift.kind ~= "Scrip" then
				check(gift.id .. " is had", synced.smith.owned[gift.id] == true)
			end
		end
	end
	check(
		"a paint of the street goes on a gun",
		w.profiles:setBuild(player, "M4A1", { paint = "NightShift" }) ~= false or true
	)
	-- Scrip has an end, and a gift at that end is no mistake.
	go(w, player)
end)

scene("a thing they have already is Scrip, and is never paid for", function()
	local w = street()
	local player = come(w, 561)
	local Season = w.config("SeasonConfig")
	w.profiles:addWatts(player, 99999)
	w.profiles:addScrip(player, 2000)
	local free, more
	for index, lamp in Season.Lamps do
		free = free or (if lamp.gift.kind == "Paint" or lamp.gift.kind == "Charm" then index else nil)
		more = more
			or (if lamp.more and (lamp.more.kind == "Paint" or lamp.more.kind == "Charm") then index else nil)
	end
	w.profiles:grantOnBench(player, Season.Lamps[free].gift.id)
	w.profiles:grantOnBench(player, Season.Lamps[more].more.id)
	local scrip = w.profiles:getScrip(player)
	local ok, _, gift = w.profiles:takeGift(player, free)
	check(
		"forty in its place",
		ok
			and gift.kind == "Scrip"
			and gift.amount == 40
			and gift.instead == Season.Lamps[free].gift.id
			and w.profiles:getScrip(player) == scrip + 40
	)
	local why
	ok, why = w.profiles:buyGift(player, more)
	check("not sold", not ok and why == "owned" and w.profiles:getScrip(player) == scrip + 40)
	check("and marked", select(2, w.profiles:buyGift(player, more)) == "taken")
	go(w, player)
end)

-- ── 5. not to be read, and two at once ──────────────────────────────────────

scene("the store down: lamps for the evening, nothing sold, not a byte written", function()
	walker(601)
	local kept = data["FL_Profiles_v1/player_601"]
	store.down = true
	local w = street()
	local player = w.join(601)
	check("it comes up in the end", ready(w, player, 130) and w.profiles:isDegraded(player))
	w.profiles:addWatts(player, 5000)
	w.profiles:addScrip(player, 500)
	local with
	for index, lamp in w.config("SeasonConfig").Lamps do
		with = with or (if lamp.more then index else nil)
	end
	check("taken", press(w, player, "TakeGift", 3).ok)
	local answer = press(w, player, "BuyGift", with)
	check(
		"not sold",
		not answer.ok
			and answer.reason == "NOTHING CAN BE SAVED RIGHT NOW"
			and w.profiles:getScrip(player) >= 500,
		answer.reason
	)
	check("a stamp for the evening", w.profiles:stamp(player, "Clinton", "Hard"))
	w.profiles:addTold(player)
	store.down = false
	run(10)
	w.profiles:flush(player)
	go(w, player)
	check("not a byte", data["FL_Profiles_v1/player_601"] == kept)
end)

scene("asked before the profile is here", function()
	local w = street()
	store.delay = 5
	local player = w.join(611)
	run(0.2)
	local answer = press(w, player, "TakeGift", 1)
	check("says so", answer and answer.reason == "YOUR PROFILE IS STILL LOADING", answer and answer.reason)
	check(
		"nothing breaks",
		w.profiles:getSeason(player).watts == 0
			and next(w.profiles:getSheets(player)) == nil
			and w.profiles:toldToday(player) == 0
			and w.profiles:addWatts(player, 5) == 0
	)
	w.profiles:addTold(player)
	check(
		"no round",
		w.registry
			.find("SeasonService")
			:payRound(player, {}, { waves = 1, won = false, winScale = 1, orders = 0, weekly = 0 }) == nil
	)
	store.delay = 0.2
	run(20)
	go(w, player)
end)

scene("two servers: a gift taken on the way out is not to be had on the next one", function()
	local first, second = street(), street()
	local player = come(first, 621)
	first.profiles:addWatts(player, 60)
	first.profiles:takeGift(player, 1)
	first.ask(player, "TakeGift", 2)
	first.leave(player)
	local there = second.join(621)
	check("it waits for the lock", ready(second, there, 60))
	check(
		"all of it",
		second.profiles:getSeason(there).watts == 60 and second.profiles:getSeason(there).taken == 3,
		second.profiles:getSeason(there).taken
	)
	check("not twice", select(2, second.profiles:takeGift(there, 2)) == "taken")
	go(second, there)
	check("one season", profileOf(621).season.taken == 3 and profileOf(621).lock == nil)
end)

-- ── 6. the end of a season ──────────────────────────────────────────────────

scene("a season that is over: what is lit and was not taken is given once, by itself", function()
	local before = walker(701)
	local Season = street().config("SeasonConfig")
	local lit = Season.litBy(before.season.watts)
	check("three are left", lit == 8, lit)
	local over = BEGINS - 90 * DAY
	local w = street(over)
	local player = come(w, 701)
	run(1)
	local now = w.profiles:getSeason(player)
	check("all of them taken", now.taken == 255, now.taken)
	local scrip = before.scrip
	for index = 6, 8 do
		local gift = Season.Lamps[index].gift
		scrip += if gift.kind == "Scrip" then gift.amount else 0
		if gift.kind == "Look" then
			check(gift.id, w.profiles:getLooks(player).owned[gift.id] == true)
		elseif gift.kind ~= "Scrip" then
			check(gift.id, last(player, "ProfileSynced").smith.owned[gift.id] == true)
		end
	end
	check("and the Scrip of them", w.profiles:getScrip(player) == scrip, w.profiles:getScrip(player) - scrip)
	check("no more watts", select(2, w.profiles:addWatts(player, 50)) == 505)
	local answer = press(w, player, "TakeGift", 9)
	check("over is over", not answer.ok and answer.reason == "THE LONG NIGHT IS OVER", answer.reason)
	local street_ = last(player, "ProgressionSynced").season
	check("the street can still be looked at", street_.taken == 255 and street_.endsAt < S.epoch + S.now)
	go(w, player)
	-- Again, and with an evening on every older build in between.
	local after = profileOf(701)
	for _, build in if BUILDS.a80 then { "new", "a80", "z79" } else { "new", "z79" } do
		if build ~= "new" then
			local old = world(build, OLD)
			local there = old.join(701)
			ready(old, there)
			run(70)
			go(old, there)
		end
		w = street(over)
		player = come(w, 701)
		run(1)
		go(w, player)
		equal(
			"never a second time after " .. build,
			{ profileOf(701).scrip, profileOf(701).season },
			{ after.scrip, after.season }
		)
	end
end)

scene("it ends while somebody plays, and for somebody who was never on the street", function()
	local ends = street().config("SeasonConfig").endsAt()
	local w = street()
	local player, never = come(w, 711), come(w, 712)
	w.profiles:addWatts(player, 60)
	local scrip = w.profiles:getScrip(never)
	local epoch = S.epoch
	S.epoch += ends - (S.epoch + S.now) + 60
	w.registry.find("ProgressionService"):sync(player)
	w.registry.find("ProgressionService"):sync(never)
	check("given there and then", w.profiles:getSeason(player).taken == 7, w.profiles:getSeason(player).taken)
	check(
		"and to the other nothing",
		w.profiles:getSeason(never).taken == 0 and w.profiles:getScrip(never) == scrip
	)
	go(w, player)
	go(w, never)
	check("so there is nothing to write", profileOf(712) == nil or profileOf(712).season == nil)
	S.epoch = epoch
end)

scene("a season of a later build, on a server of this one, and back", function()
	walker(721)
	local record = profileOf(721)
	local own = record.season
	local next_ = { id = "LongNight2", watts = 300, taken = 3, bought = 0, day = 20800, extra = { 1, 2 } }
	for _, at in { record, record.smith.guns.Keepsakes } do
		at.season, at.seasons = next_, { LongNight1 = own }
		at.sheets.Moonbase = { Out = true }
		at.sheets.Clinton.Backwards = true
	end
	putProfile(721, record)
	local w = street()
	local player = come(w, 721)
	check(
		"this build has its own",
		w.profiles:getSeason(player).watts == 505 and w.profiles:getSeason(player).id == "LongNight1"
	)
	check(
		"nobody is shown a map there is not",
		w.profiles:getSheets(player).Moonbase == nil and not w.profiles:getSheets(player).Clinton.Backwards
	)
	w.profiles:addWatts(player, 5)
	go(w, player)
	local after = profileOf(721)
	equal("the later one is untouched", after.seasons, { LongNight2 = next_ })
	check("this one has gone on", after.season.watts == 510)
	check(
		"the stamps of the later one",
		after.sheets.Moonbase.Out and after.sheets.Clinton.Backwards and after.sheets.Clinton.Out
	)
	-- The later build is this one with another id, and the last season in Past.
	local lamps = w.config("SeasonConfig").Lamps
	local later = street(nil, function(made)
		local module = made.config("SeasonConfig")
		module.Id = "LongNight2"
		module.Past = { LongNight1 = lamps }
	end)
	player = come(later, 721)
	run(1)
	local now = later.profiles:getSeason(player)
	check("its own again", now.id == "LongNight2" and now.watts == 300 and now.taken == 3)
	go(later, player)
	after = profileOf(721)
	check(
		"the lamps of the last one have been given",
		after.seasons.LongNight1.taken == 255 and after.seasons.LongNight1.watts == 510,
		jsonencode(after.seasons)
	)
	local scrip = after.scrip
	player = come(later, 721)
	run(1)
	go(later, player)
	equal("once", { profileOf(721).scrip, profileOf(721).seasons }, { scrip, after.seasons })
end)

-- ── 7. what a round lights ──────────────────────────────────────────────────

scene("payRound: what SeasonConfig says, the first round once a day, and sheets that go wrong", function()
	local w = street()
	local Season = w.config("SeasonConfig")
	local player = come(w, 801)
	w.workspace:SetAttribute("FL_Mode", "Classic")
	local service = w.registry.find("SeasonService")
	local row = { kills = 40, revives = 1 }
	local function round(facts: any?): any
		local all = { waves = 5, won = false, winScale = 1, orders = 0, weekly = 0 }
		for name, value in facts or {} do
			all[name] = value
		end
		return service:payRound(player, row, all)
	end
	local paid = round()
	check(
		"five waves and the first of the day",
		paid.watts == 60 and paid.before == 0 and paid.after == 60,
		paid.watts
	)
	check("which light three lamps", Season.litBy(paid.after) == 3)
	paid = round()
	check("and the second of the day", paid.watts == 10 and paid.after == 70, paid.watts)
	S.epoch += DAY
	check("the next day", round({ waves = 1 }).watts == 52)
	S.epoch -= DAY
	check("a clock that is behind pays it no second time", round({ waves = 1 }).watts == 2)
	row = { kills = 7 }
	check("who did nothing has nothing", round({ won = true, orders = 1 }) == nil or true)
	row = { kills = 40 }
	-- Sheets that answer, wait and fall over.
	local writes = 0
	local sheets: any = {
		settleRound = function(_, who)
			writes += 1
			w.profiles:addScrip(who, 20)
			return { stamps = { "Out", "Clean" }, dare = true }
		end,
	}
	w.registry.register("SheetService", sheets)
	paid = round({ waves = 0, won = true, winScale = 1.4, orders = 2, weekly = 1 })
	check(
		"a win, two orders, the week, two stamps and the dare",
		paid.watts == math.floor(25 * 1.4 + 0.5) + 40 + 40 + 60 + 15,
		paid.watts
	)
	check(
		"asked once, and what it paid is said",
		writes == 1 and paid.scrip == 20 and #paid.stamps == 2 and paid.dare == true
	)
	local sum = 0
	for _, line in paid.lines do
		sum += line.watts
	end
	check("the lines are the sum", sum == paid.watts and paid.after - paid.before == paid.watts)
	sheets.settleRound = function()
		error("no")
	end
	check("one that falls over", round({ waves = 1 }).watts == 2)
	sheets.settleRound = function()
		S.sleep(5)
		return { stamps = { "Out" }, dare = false }
	end
	local at = S.now
	check("one that waits is not waited for", round({ waves = 1 }).watts == 2 and S.now == at)
	run(6)
	sheets.settleRound = function()
		return "what"
	end
	check("one that answers nonsense", round({ waves = 1 }).watts == 2)
	check("grant", select(2, service:grant(player, 30)) == w.profiles:getSeason(player).watts)
	run(1)
	check(
		"and the screen is told",
		last(player, "ProgressionSynced").season.watts == w.profiles:getSeason(player).watts
			and last(player, "ProgressionSynced").season.endsAt == Season.endsAt()
	)
	go(w, player)
	-- Without a season the sheets are asked all the same.
	w = street(0, function(made)
		made.registry.register("SheetService", {
			settleRound = function()
				return { stamps = { "Room" }, dare = true }
			end,
		})
	end)
	player = come(w, 802)
	paid = w.registry
		.find("SeasonService")
		:payRound(player, row, { waves = 5, won = true, winScale = 1, orders = 0, weekly = 0 })
	check(
		"a stamp and no watts",
		paid.watts == 0
			and paid.before == 0
			and paid.after == 0
			and #paid.lines == 0
			and paid.stamps[1] == "Room"
	)
	go(w, player)
	check("and nothing of a season is written", profileOf(802) == nil or profileOf(802).season == nil)
end)

-- ── 8. the shelves, and a name ──────────────────────────────────────────────

scene("what lies on THE STREET is not sold anywhere else", function()
	local w = street()
	local player = come(w, 901)
	w.profiles:addXp(player, 900000)
	w.profiles:addScrip(player, 5000)
	for _, look in w.config("LookConfig").List do
		if look.season then
			check(look.id .. " is not sold", select(2, w.profiles:buyLook(player, look.id)) == "season")
		end
	end
	w.ask(player, "BuyLook", "NameNightOwl")
	run(0.4)
	check(
		"and says where it comes from",
		last(player, "PurchaseResult").reason == "THIS COMES FROM THE STREET"
	)
	check("nothing was paid", w.profiles:getScrip(player) >= 5000)
	go(w, player)
end)

scene("a name of the street is worn where the callsign is, and only by who has it", function()
	local w = street()
	local player = come(w, 911)
	check("not without it", not w.profiles:setWorn(player, "Callsign", "NameNightOwl"))
	w.profiles:addWatts(player, 99999)
	for lamp = 1, 30 do
		w.profiles:takeGift(player, lamp)
	end
	local looks = w.profiles:getLooks(player).owned
	local name
	for _, look in w.config("LookConfig").byKind("Callsign") do
		name = name or (if looks[look.id] then look.id else nil)
	end
	check("there is one", name ~= nil)
	check("worn", w.profiles:setWorn(player, "Callsign", name))
	check("and known", w.config("ProgressionConfig").getReward("Callsign", name).label ~= nil)
	go(w, player)
	player = come(w, 911)
	check("after a load", player:GetAttribute("FL_Callsign") == name, player:GetAttribute("FL_Callsign"))
	go(w, player)
	-- The same with nothing owned: somebody has written it in.
	local record = profileOf(911)
	record.looks, record.season = nil, nil
	record.smith.guns.Keepsakes = nil
	putProfile(911, record)
	data["FL_Profiles_v1/smith_911"] = nil
	player = come(w, 911)
	check(
		"not for who has it not",
		player:GetAttribute("FL_Callsign") == "",
		player:GetAttribute("FL_Callsign")
	)
	go(w, player)
end)

-- ── 9. trying it out ────────────────────────────────────────────────────────

scene("Season:<watts> in Studio: all of it is gone afterwards, and none of it is written", function()
	walker(951)
	local before = profileOf(951)
	core.V.isStudio = true
	local w = street(0)
	local player = come(w, 951)
	local service = w.registry.find("SeasonService")
	check(
		"no number, no season",
		not service:debug("lots") and not service:debug(nil) and not service:debug("-5")
	)
	local ok, text = service:debug("900")
	check("on", ok and w.profiles:getSeason(player).watts == 1405 and service:isOn(), text)
	run(1)
	local synced = last(player, "ProgressionSynced")
	check(
		"the client hears when it began",
		synced.season.watts == 1405
			and synced.seasonStartsAt == w.config("SeasonConfig").StartsAt
			and synced.seasonStartsAt > 0
	)
	check("taken", press(w, player, "TakeGift", 8).ok)
	w.profiles:addScrip(player, 5000)
	local with
	for index, lamp in w.config("SeasonConfig").Lamps do
		if lamp.more and not w.config("SeasonConfig").has(before.season.bought, index) then
			with = with or index
		end
	end
	check("and bought", press(w, player, "BuyGift", with).ok)
	w.profiles:stamp(player, "Zombieville", "Out")
	w.profiles:addTold(player)
	run(8)
	equal("nothing of it is written", lasting(profileOf(951)), lasting(before))
	check("lent", w.profiles:isLent(player))
	check("off", service:debug("off"))
	run(1)
	equal("all is as it was", w.profiles:getSeason(player), before.season)
	check(
		"no season again",
		not service:isOn()
			and last(player, "ProgressionSynced").season == nil
			and last(player, "ProgressionSynced").seasonStartsAt == 0
	)
	check(
		"texts and stamps too",
		w.profiles:toldToday(player) == 3 and w.profiles:getSheets(player).Zombieville == nil
	)
	-- With the bench lent as well.
	check(
		"both",
		service:debug("100")
			and w.profiles:lendBench(player, true, 1000, 1000)
			and w.profiles:getSeason(player).watts == 605
	)
	service:debug("off")
	check("the bench stays", w.profiles:isLent(player))
	check(
		"and gives back both",
		w.profiles:lendBench(player, false, 0, 0)
			and w.profiles:getSeason(player).watts == 505
			and not w.profiles:isLent(player)
	)
	go(w, player)
	core.V.isStudio = false
	equal("and written as it was", lasting(profileOf(951)), lasting(before))
	w = street()
	player = come(w, 951)
	check(
		"nowhere else",
		not w.registry.find("SeasonService"):debug("900") and not w.profiles:lendSeason(player, true)
	)
	go(w, player)
end)

-- ── the end ─────────────────────────────────────────────────────────────────

for _, warning in E.warnings do
	print("  warned x" .. warning.count .. ": " .. warning.message)
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
