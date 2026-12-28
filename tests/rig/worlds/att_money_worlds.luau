--[[
	att_money_worlds — tries to lose, to double and to get for nothing what a profile holds: counters that an older
	build does not know, a store that fails at every single call of an evening (and one that fails after it has
	written), a full profile, numbers no counter ever has. The top of saving_worlds.luau comes before this.
]]

local STREET =
	{ "Economy/ProfileService", "Economy/LookService", "Economy/ProgressionService", "Economy/SeasonService" }
local BEGINS = S.epoch - 3 * 86400
-- One call that fails: before anything is written, or after, which Roblox may do as well.
A.define("DataStore", {
	UpdateAsync = function(self, key, transform)
		store.asked += 1
		local how = if store.fail then store.fail(store.asked) else nil
		S.sleep(store.delay)
		if how == "before" then
			error("502: API Services rejected request with error", 0)
		end
		local at = self._b.store .. "/" .. key
		local value = transform(if data[at] then decode(data[at]) else nil)
		if value ~= nil then
			storable(value, key, {})
			data[at] = jsonencode(value)
		end
		if how == "after" then
			error("504: the answer got lost", 0)
		end
		return if value ~= nil then decode(data[at]) else nil
	end,
})
local function street(startsAt: number?): any
	return world("new", STREET, function(made)
		made.config("SeasonConfig").StartsAt = startsAt or BEGINS
	end)
end
local function come(w: any, id: number, most: number?): any
	local player = w.join(id)
	check("the profile of " .. id .. " loads on " .. w.build, ready(w, player, most))
	return player
end
local function go(w: any, player: any, seconds: number?)
	w.leave(player)
	run(seconds or 3)
end
-- What an evening leaves behind, without the lock and what a visit alone changes.
local function lasting(record: any): any
	local copy = decode(jsonencode(record))
	for _, name in { "lock", "quests", "questDay", "weekly", "questWeek" } do
		copy[name] = nil
	end
	return copy
end

scene("every counter of the record, through a server of the older build and back", function()
	rich("z79", 11)
	local w = world("new", LOOKS)
	local player = come(w, 11)
	local row = {}
	for name in w.config("LeaderboardConfig").blankLifetime() do
		row[name] = 9
	end
	w.profiles:recordLifetime(player, row)
	w.profiles:earnBadge(player, "FirstLight")
	go(w, player)
	local before = profileOf(11).lifetime
	local old = world("z79", OLD)
	player = come(old, 11)
	old.profiles:addDollars(player, 50)
	old.profiles:recordLifetime(player, { kills = 100, rounds = 1 })
	go(old, player)
	w = world("new", LOOKS)
	player = come(w, 11)
	go(w, player)
	local after = profileOf(11).lifetime
	before.kills += 100
	before.rounds += 1
	equal("the record", before, after)
end)

scene("a counter of a later build, on a server of this one and back", function()
	local w = world("new", LOOKS)
	local player = come(w, 12)
	w.profiles:earnBadge(player, "FirstLight")
	w.profiles:recordLifetime(player, { kills = 5 })
	go(w, player)
	local record = profileOf(12)
	record.lifetime.tamed = 41
	record.smith.guns.Keepsakes.counts = record.smith.guns.Keepsakes.counts or {}
	record.smith.guns.Keepsakes.counts.tamed = 41
	putProfile(12, record)
	w = world("new", LOOKS)
	player = come(w, 12)
	w.profiles:recordLifetime(player, { kills = 5 })
	go(w, player)
	local counts = profileOf(12).smith.guns.Keepsakes.counts
	check(
		"it is kept beside the others",
		counts and counts.tamed == 41 and profileOf(12).lifetime.kills == 10
	)
	for index, bad in
		{ "x", 5, { "a" }, { kills = "x" }, { bestRun = { 1 } }, { wavesSurvived = -5, bestRun = 1e300 } }
	do
		record = profileOf(12)
		record.smith.guns.Keepsakes.counts = bad
		record.lifetime.bestRun, record.lifetime.wavesSurvived = nil, nil
		putProfile(12, record)
		w = world("new", LOOKS)
		player = come(w, 12)
		local lifetime = w.profiles:getLifetime(player)
		check(
			"nonsense " .. index,
			lifetime.kills == 10
				and lifetime.wavesSurvived == 0
				and type(lifetime.bestRun) == "number"
				and lifetime.bestRun >= 0
				and lifetime.bestRun < 1e12
		)
		go(w, player)
	end
end)

--[[ One evening with something of everything in it. `evening` says what they were told they have, and the next server
     has to agree with it. ]]
local function evening(id: number): (any, any)
	local w = street()
	local player = w.join(id)
	if not ready(w, player, 300) then
		return nil, w
	end
	local p = w.profiles
	if p:isDegraded(player) then
		go(w, player, 200)
		return nil, w
	end
	p:addWatts(player, 505, 20700)
	p:addScrip(player, 200)
	p:addXp(player, 5000)
	run(1)
	for lamp = 1, 5 do
		w.ask(player, "TakeGift", lamp)
		run(0.4)
	end
	w.ask(player, "BuyGift", 2)
	run(1)
	p:stamp(player, "Clinton", "Out")
	S.task.spawn(p.flush, p, player)
	w.ask(player, "BuyGift", 4)
	S.step()
	local season = p:getSeason(player)
	local told = {
		scrip = p:getScrip(player),
		taken = season.taken,
		bought = season.bought,
		watts = season.watts,
		candle = p:hasOnBench(player, "Candle"),
		honey = p:ownsLook(player, "ColorHoney"),
	}
	-- In the same second as the last thing they bought.
	go(w, player, 200)
	return told, w
end
local function agree(what: string, id: number, told: any)
	local record = profileOf(id)
	if not told then
		check(what .. ": nothing was written", record == nil or record.season == nil)
		return
	end
	check(what .. ": a season is there", record and record.season ~= nil)
	if record and record.season then
		check(what .. ": watts", record.season.watts == told.watts, record.season.watts)
		check(what .. ": taken", record.season.taken == told.taken, record.season.taken)
		check(what .. ": bought", record.season.bought == told.bought, record.season.bought)
		check(what .. ": Scrip", record.scrip == told.scrip, record.scrip)
		check(what .. ": the candle", (record.smith and record.smith.owned.Candle == true) == told.candle)
		check(what .. ": honey", (record.looks and record.looks.owned.ColorHoney == true) == told.honey)
		check(what .. ": the lock is gone", record.lock == nil)
	end
end

scene(
	"the store fails at one call of the evening, whichever it is, and before or after it has written",
	function()
		local asked = store.asked
		agree("whole", 200, (evening(200)))
		local calls = store.asked - asked
		check("there are some calls", calls >= 4, calls)
		print("  calls in an evening: " .. calls)
		for at = 1, calls do
			for _, how in { "before", "after" } do
				for _, many in { 1, 4 } do
					local id = 1000 + at * 100 + (if how == "after" then 10 else 0) + many
					local first = store.asked + at
					store.fail = function(count)
						return if count >= first and count < first + many then how else nil
					end
					local told = evening(id)
					store.fail = nil
					agree(string.format("call %d fails %d times, %s", at, many, how), id, told)
				end
			end
		end
	end
)

scene("how large a full profile is", function()
	local w = street()
	local player = come(w, 300)
	local p = w.profiles
	p:addDollars(player, 9e9)
	p:addScrip(player, 9e9)
	p:addXp(player, 9e9)
	p:addWatts(player, 9000, 20700)
	for id in w.config("WeaponConfig").all() do
		if w.config("EconomyConfig").get(id) then
			p:grant(player, id)
		end
		p:grantWeapon(player, id)
		p:recordWeapons(player, { [id] = 9e12 })
	end
	local Smith = w.config("GunsmithConfig")
	for _, list in { Smith.Parts, Smith.Paints, Smith.Charms } do
		for id in list do
			p:grantOnBench(player, id)
		end
	end
	for weaponId in Smith.Guns do
		p:addGunXp(player, weaponId, 9e9)
		p:setGunName(player, weaponId, string.rep("W", 16), "W")
		local parts = {}
		for id, part in Smith.Parts do
			parts[part.slot or "x"] = id
		end
		p:setBuild(
			player,
			weaponId,
			{ parts = parts, paint = next(Smith.Paints), charm = next(Smith.Charms) }
		)
	end
	for lamp = 1, 30 do
		p:takeGift(player, lamp)
		p:buyGift(player, lamp)
	end
	local Look = w.config("LookConfig")
	for _, look in Look.List do
		if not look.earn then
			p:get(player).looks.owned[look.id] = true
		end
		p:wearLook(player, look.kind, look.id)
	end
	for _, badge in w.config("BadgeConfig").List do
		p:earnBadge(player, badge.id)
	end
	for _, map in w.config("SheetConfig").Maps do
		for _, stamp in w.config("SheetConfig").Stamps do
			p:stamp(player, map, stamp.id)
		end
	end
	local row = {}
	for name in w.config("LeaderboardConfig").blankLifetime() do
		row[name] = 9e14
	end
	p:recordLifetime(player, row)
	for index = 1, 12 do
		p:addHistory(player, {
			mode = "Campaign",
			map = "Zombieville",
			difficulty = "Medium",
			wave = 999,
			won = true,
			kills = 9e14,
			revives = 9e14,
			when = S.epoch - index,
		})
	end
	for id in w.config("CodeConfig").Codes or {} do
		p:markRedeemed(player, id)
	end
	p:addTold(player)
	go(w, player)
	local size = #(data["FL_Profiles_v1/player_300"] or "")
	print(string.format("  %d bytes, and the second key %d", size, #(data["FL_Profiles_v1/smith_300"] or "")))
	check("far from the four million a key takes", size > 5000 and size < 200000, size)
	local before = lasting(profileOf(300))
	player = come(w, 300)
	go(w, player)
	equal("and all of it is there the next time", before, lasting(profileOf(300)))
end)

print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
