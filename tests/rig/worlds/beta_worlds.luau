--[[
	beta_worlds — the day Beta goes out (BetaConfig.Out), for a profile of every build there has been.

	Two mistakes are possible and neither can be taken back: a new player who has ALPHA SURVIVOR, and somebody who
	was here before and has not. So the same people go from server to server here, of builds with and without badges,
	of the last one before Beta ("new", the switch off) and of Beta ("beta", the switch on), in every order that can
	happen on that day, with a store that fails in the middle. The top of saving_worlds.luau comes before this
	(beta_worlds.py), with the store and the servers.
]]

local ALPHA, CARD = "AlphaSurvivor", "CardAlpha"
-- Builds that know no badge, and those that give this one to everybody who comes in.
local OLDER, GIVING = { "z79", "b76", "a75", "c74" }, { "a80", "b80", "c80", "new" }
local NOBADGES = {}
for _, build in OLDER do
	NOBADGES[build] = true
end
for _, list in { OLDER, GIVING } do
	for index = #list, 1, -1 do
		if not BUILDS[list[index]] then
			print("  (without " .. list[index] .. ")")
			table.remove(list, index)
		end
	end
end

local WITHOUT = { "Economy/ProfileService", "Economy/ProgressionService" }
local WITH =
	{ "Economy/ProfileService", "Economy/LookService", "Economy/ProgressionService", "Economy/BadgeService" }

-- A store whose answer can get lost although it has written, which Roblox's does as well.
local answers = { lost = 0 }
A.define("DataStore", {
	UpdateAsync = function(self, key, transform)
		store.asked += 1
		S.sleep(store.delay)
		if store.down then
			error("502: API Services rejected request with error", 0)
		end
		local at = self._b.store .. "/" .. key
		local value = transform(if data[at] then decode(data[at]) else nil)
		if value == nil then
			return nil
		end
		storable(value, key, {})
		data[at] = jsonencode(value)
		if answers.lost > 0 and string.find(key, "player_", 1, true) then
			answers.lost -= 1
			error("504: the answer did not come back", 0)
		end
		return decode(data[at])
	end,
})

-- Roblox's own badges: whom any of these servers has given which.
local BADGE = 2263056331576456
local onRoblox: { [string]: boolean } = {}
A.define("BadgeService", {
	UserHasBadgeAsync = function(_self, userId, badgeId)
		return onRoblox[userId .. " " .. badgeId] == true
	end,
	AwardBadgeAsync = function(_self, userId, badgeId)
		onRoblox[userId .. " " .. badgeId] = true
		return true
	end,
})

local function server(build: string): any
	return world(build, if NOBADGES[build] then WITHOUT else WITH)
end
local function come(w: any, id: number): any
	local player = w.join(id)
	check(string.format("the profile of %d loads on %s", id, w.build), ready(w, player, 120))
	run(1.5)
	return player
end
local function go(w: any, player: any)
	w.leave(player)
	run(3)
end
-- One visit, and what is done in it.
local function visit(build: string, id: number, f: ((any, any) -> ())?): any
	local w = server(build)
	local player = come(w, id)
	if f then
		f(w, player)
		run(1)
	end
	go(w, player)
	return player
end
local function hasBadge(id: number): boolean
	local record = profileOf(id)
	return record ~= nil and record.badges ~= nil and record.badges[ALPHA] == true
end
local function mark(id: number): any
	return (profileOf(id) or {}).beta
end
local function toldOf(player: any): number
	local times = 0
	for _, card in got(player, "BadgeEarned") do
		times += if table.find(card.ids, ALPHA) then 1 else 0
	end
	return times
end
-- Everything a player can see of it on a server of Beta: the badge, the card, and what is in the store.
local function see(id: number, expected: boolean, what: string, said: string?)
	local w = server("beta")
	local player = come(w, id)
	local looks = w.profiles:getLooks(player)
	check(what .. ": the badge", (w.profiles:getBadges(player)[ALPHA] == true) == expected)
	check(what .. ": the card", (looks.owned[CARD] == true) == expected)
	check(what .. ": the card can be put on", w.profiles:wearLook(player, "Card", CARD) == expected)
	check(what .. ": in the store at once", hasBadge(id) == expected)
	-- One after the other: whoever has done everything waits a little longer for this one.
	run(16)
	check(what .. ": on Roblox", (onRoblox[id .. " " .. BADGE] == true) == expected)
	local record = profileOf(id)
	check(
		what .. ": and the mark with it",
		record.beta ~= nil and (said == nil or record.beta == said),
		record.beta
	)
	check(what .. ": in both copies", record.smith.guns.Keepsakes.beta == record.beta)
	go(w, player)
	check(what .. ": and after they have gone", hasBadge(id) == expected and mark(id) == record.beta)
	local worn = profileOf(id).looks
	check(what .. ": worn, or not", (worn ~= nil and worn.worn.Card == CARD) == expected)
	return player
end

local nextId = 1000
local function newId(): number
	nextId += 1
	return nextId
end

-- What somebody can have done here once, each as the only thing in their profile.
local DEEDS: { { name: string, act: (any, any) -> () } } = {
	{
		name = "a kill's money",
		act = function(w, player)
			w.profiles:addDollars(player, 25)
		end,
	},
	{
		name = "money spent, none earned",
		act = function(w, player)
			w.profiles:trySpend(player, 400)
		end,
	},
	{
		name = "a gun, and exactly the money one begins with",
		act = function(w, player)
			w.profiles:grant(player, "M4A1")
		end,
	},
	{
		name = "a little XP",
		act = function(w, player)
			w.profiles:addXp(player, 1)
		end,
	},
	{
		name = "one round, lost, without a kill",
		act = function(w, player)
			w.profiles:recordLifetime(player, { rounds = 1 })
		end,
	},
	{
		name = "one kill by gun",
		act = function(w, player)
			w.profiles:recordWeapons(player, { M4A1 = 1 })
		end,
	},
	{
		name = "one day's reward",
		act = function(w, player)
			w.profiles:claimLogin(player, 20700)
		end,
	},
	{
		name = "an ability",
		act = function(w, player)
			for _, ability in w.config("AbilityConfig").Definitions do
				if ability.price > 0 then
					w.profiles:grantAbility(player, ability.id)
					return
				end
			end
		end,
	},
	{
		name = "the way round the menu",
		act = function(w, player)
			w.profiles:payTour(player)
			-- And the money for it spent again, to the Dollar.
			w.profiles:addDollars(player, 2000 - w.profiles:getDollars(player))
		end,
	},
	{
		name = "Scrip",
		act = function(w, player)
			w.profiles:addScrip(player, 3)
		end,
	},
}

-- ── who was here before ─────────────────────────────────────────────────────

scene("weeks on a build without badges, and back only after Beta day", function()
	for _, build in OLDER do
		local id = newId()
		local before = rich(build, id)
		check(build .. " knows no badge", before.badges == nil and before.beta == nil)
		-- What the last Alpha makes of the same profile is what Beta has to make of it, but for the mark.
		local kept, written = table.clone(data), {}
		for index, new in { "new", "beta" } do
			data = table.clone(kept)
			visit(new, id)
			written[index] = profileOf(id)
		end
		data = kept
		check("the mark", written[2].beta == "Gave" and written[2].smith.guns.Keepsakes.beta == "Gave")
		written[2].beta, written[2].smith.guns.Keepsakes.beta = nil, nil
		equal("nothing else of theirs is any different", written[2], written[1])
		local player = see(id, true, "weeks on " .. build, "Gave")
		check("they are told, once", toldOf(player) == 1, toldOf(player))
		player = see(id, true, "and again after " .. build, "Gave")
		check("not told a second time", toldOf(player) == 0)
	end
end)

scene("one single thing done, on every build without badges", function()
	for _, build in OLDER do
		for _, deed in DEEDS do
			local id = newId()
			visit(build, id, deed.act)
			see(id, true, deed.name .. " on " .. build, "Gave")
		end
	end
end)

scene("everybody who has been on a build that gives it: written down there, and theirs for good", function()
	for _, build in GIVING do
		local id = newId()
		local player = visit(build, id)
		check(build .. " gives it at the door", hasBadge(id) and toldOf(player) == 1)
		check("and writes no mark", mark(id) == nil and profileOf(id).smith.guns.Keepsakes.beta == nil)
		player = see(id, true, "a minute on " .. build, "Had")
		check("nothing to tell", toldOf(player) == 0)
		-- And whoever comes from further back over one of these.
		for _, older in OLDER do
			local other = newId()
			visit(older, other, DEEDS[1].act)
			visit(build, other)
			see(other, true, older .. " and " .. build, "Had")
			local third = newId()
			visit(build, third)
			visit(older, third, DEEDS[1].act)
			see(third, true, build .. " and back to " .. older)
		end
	end
end)

scene("the card ALPHA stays on whoever wears it", function()
	for _, build in GIVING do
		local id = newId()
		visit(build, id, function(w, player)
			check("put on", w.profiles:wearLook(player, "Card", CARD))
		end)
		local w = server("beta")
		local player = come(w, id)
		check("still on, from " .. build, player:GetAttribute("FL_WornCard") == CARD)
		go(w, player)
		-- With the badge lost on the way, which has not happened yet: they have played, so it is given and stays on.
		local record = profileOf(id)
		record.badges, record.beta, record.dollars = nil, nil, 2600
		record.smith.guns.Keepsakes.badges, record.smith.guns.Keepsakes.beta = nil, nil
		putProfile(id, record)
		w = server("beta")
		player = come(w, id)
		check("and without the badge in it", player:GetAttribute("FL_WornCard") == CARD and hasBadge(id))
		go(w, player)
	end
end)

-- ── who was not ─────────────────────────────────────────────────────────────

local function play(w: any, player: any)
	local p = w.profiles
	p:addDollars(player, 9000)
	p:addXp(player, 60000)
	p:addScrip(player, 4000)
	p:recordLifetime(player, { rounds = 5, kills = 400, victories = 1 })
	p:recordWeapons(player, { M4A1 = 400 })
	p:claimLogin(player, 20700)
	p:grant(player, "M4A1")
	p:payTour(player)
end

scene("a new player on Beta: never the badge, whatever they do and however often they come", function()
	local id = newId()
	local player = see(id, false, "new", "New")
	check("told nothing", toldOf(player) == 0)
	for time = 1, 3 do
		player = visit("beta", id, play)
		check("told nothing the " .. time .. ". time", toldOf(player) == 0)
		see(id, false, "after an evening", "New")
	end
	local record = profileOf(id)
	check("and has everything else", record.xp >= 180000 and record.owned.M4A1 and record.badges.FirstNight)
end)

scene(
	"a new player who has seen Beta comes to an older server that still runs, plays there, and comes back",
	function()
		for _, build in OLDER do
			local id = newId()
			visit("beta", id)
			visit(build, id, play)
			see(id, false, "new, then " .. build)
			visit("beta", id, play)
			visit(build, id, play)
			visit(build, id, play)
			see(id, false, "and again " .. build)
			equal("the mark is the first one", mark(id), "New")
		end
		-- The last build before Beta knows the mark, and does not give it to them either.
		local id = newId()
		visit("beta", id, play)
		local player = visit("new", id, play)
		check("not on the last Alpha server", not hasBadge(id) and toldOf(player) == 0)
		check("which carries the mark along", mark(id) == "New")
		see(id, false, "new, then the last Alpha", "New")
	end
)

scene(
	"Alpha 80a to 80c give it to everybody, somebody who comes over from Beta as well: that is known",
	function()
		for _, build in { "a80", "b80", "c80" } do
			if BUILDS[build] then
				local id = newId()
				visit("beta", id)
				visit(build, id)
				check(build .. " has given it", hasBadge(id))
				-- Nothing is ever taken away.
				local w = server("beta")
				local player = come(w, id)
				check("and it stays", w.profiles:getBadges(player)[ALPHA] == true)
				check("with the first mark", mark(id) == "New", mark(id))
				go(w, player)
			end
		end
	end
)

scene("came in once, before Beta, and did nothing at all", function()
	for _, build in OLDER do
		local id = newId()
		visit(build, id)
		check("there is a profile", profileOf(id) ~= nil)
		local player = see(id, false, "nothing done on " .. build, "Empty")
		check("told nothing", toldOf(player) == 0)
		visit("beta", id, play)
		see(id, false, "and played on Beta", "Empty")
	end
end)

-- ── when something goes wrong ───────────────────────────────────────────────

scene("a profile that cannot be read gets neither, and both at the next load", function()
	local old, fresh = newId(), newId()
	visit("z79", old, DEEDS[5].act)
	local before = data["FL_Profiles_v1/player_" .. old]
	store.down = true
	local w = server("beta")
	local one, two = w.join(old), w.join(fresh)
	check("they play without", ready(w, one, 200) and ready(w, two, 200))
	check("that evening is not kept", w.profiles:isDegraded(one) and w.profiles:isDegraded(two))
	run(2)
	for _, player in { one, two } do
		check("no badge", next(w.profiles:getBadges(player)) == nil and toldOf(player) == 0)
		check("no card", not w.profiles:getLooks(player).owned[CARD])
	end
	store.down = false
	play(w, one)
	play(w, two)
	run(40)
	go(w, one)
	go(w, two)
	check("nothing was written", data["FL_Profiles_v1/player_" .. old] == before and profileOf(fresh) == nil)
	see(old, true, "the next time", "Gave")
	see(fresh, false, "the next time, somebody new", "New")
end)

scene("the store is away for a moment as they come in", function()
	local old, fresh = newId(), newId()
	visit("b76", old, DEEDS[4].act)
	store.down = true
	local w = server("beta")
	local one, two = w.join(old), w.join(fresh)
	run(12)
	store.down = false
	check("they are read after all", ready(w, one, 60) and ready(w, two, 60))
	run(2)
	check("the old one has it", hasBadge(old) and mark(old) == "Gave" and toldOf(one) == 1)
	check("the new one has not", not hasBadge(fresh) and mark(fresh) == "New" and toldOf(two) == 0)
	go(w, one)
	go(w, two)
end)

scene("the answer to the very first write gets lost, and it is asked again", function()
	for _, build in { "z79", "c74" } do
		if BUILDS[build] then
			local old = newId()
			visit(build, old, DEEDS[1].act)
			answers.lost = 2
			see(old, true, "an old one from " .. build)
			check("all of them were lost", answers.lost == 0)
		end
	end
	local fresh = newId()
	answers.lost = 2
	see(fresh, false, "a new one", "New")
	visit("beta", fresh, play)
	see(fresh, false, "a new one, later", "New")
end)

scene("the server is gone in the moment it has read them", function()
	local old, fresh = newId(), newId()
	visit("z79", old, DEEDS[1].act)
	local w = server("beta")
	w.join(old)
	w.join(fresh)
	-- Until the write that takes the lock is there, and not one step longer: this server never writes again.
	for _ = 1, 20 * S.hz do
		if mark(old) and mark(fresh) then
			break
		end
		S.step()
	end
	check("one write has both", mark(old) == "Gave" and hasBadge(old))
	check("and the new one's has the mark", mark(fresh) == "New" and not hasBadge(fresh))
	local at = { data["FL_Profiles_v1/player_" .. old], data["FL_Profiles_v1/player_" .. fresh] }
	w.profiles:destroy()
	run(200)
	data["FL_Profiles_v1/player_" .. old], data["FL_Profiles_v1/player_" .. fresh] = at[1], at[2]
	run(1)
	see(old, true, "back after the crash", "Gave")
	see(fresh, false, "back after the crash, the new one", "New")
end)

scene("still on the last Alpha server as they come to a new one", function()
	local id = newId()
	visit("z79", id, DEEDS[1].act)
	local alpha, beta = server("c80"), server("beta")
	local there = come(alpha, id)
	local here = beta.join(id)
	run(8)
	check("it is waited for", not beta.profiles:isReady(here))
	alpha.leave(there)
	check("and then it is theirs", ready(beta, here, 120))
	run(1)
	check("with what the other one gave", hasBadge(id) and mark(id) == "Had")
	go(beta, here)
end)

scene("a bench that is only in the spare, and a mark that is only there", function()
	if not BUILDS.c74 then
		return
	end
	local id = newId()
	visit("beta", id, function(w, player)
		w.profiles:grantOnBench(player, "Tiger")
	end)
	visit("c74", id, play)
	check("a build without a bench drops it", profileOf(id).smith == nil and mark(id) == nil)
	see(id, false, "read out of the spare", "New")
	-- And the badge of somebody who has it.
	local old = newId()
	visit("c80", old)
	visit("c74", old)
	check("dropped as well", not hasBadge(old))
	see(old, true, "the badge out of the spare")
end)

scene("a mark of a later build is a mark, whatever it says", function()
	for _, word in { "Something", true, 3 } :: { any } do
		local id = newId()
		visit("z79", id, DEEDS[1].act)
		local record = profileOf(id)
		record.beta = word
		putProfile(id, record)
		visit("beta", id)
		check("nothing is decided again", not hasBadge(id) and mark(id) == word)
	end
end)

scene("a trial of the bench or of the street in Studio changes nothing about it", function()
	local old, fresh = newId(), newId()
	visit("z79", old, DEEDS[1].act)
	local w = server("beta")
	local one, two = come(w, old), come(w, fresh)
	core.V.isStudio = true
	for _, player in { one, two } do
		check("lent", w.profiles:lendBench(player, true, 90000, 9000))
		run(35)
		check("and back", w.profiles:lendBench(player, false, 0, 0))
	end
	check("as before", w.profiles:getBadges(one)[ALPHA] == true and not w.profiles:getBadges(two)[ALPHA])
	go(w, one)
	go(w, two)
	core.V.isStudio = false
	check(
		"in the store",
		hasBadge(old) and mark(old) == "Gave" and not hasBadge(fresh) and mark(fresh) == "New"
	)
end)

scene("the switch tried out in Studio, on the real store: nobody is decided about", function()
	local old, fresh, had = newId(), newId(), newId()
	visit("z79", old, DEEDS[1].act)
	visit("c80", had)
	core.V.isStudio = true
	for _, id in { old, fresh, had } do
		local w = server("beta")
		local player = come(w, id)
		check("nobody is told", toldOf(player) == 0)
		check("the card goes by the badge", (w.profiles:getLooks(player).owned[CARD] == true) == (id == had))
		go(w, player)
		check("no mark", mark(id) == nil and hasBadge(id) == (id == had))
	end
	core.V.isStudio = false
	see(old, true, "on the day, all the same", "Gave")
	see(had, true, "and who had it", "Had")
end)

-- ── the switch off ──────────────────────────────────────────────────────────

scene("with the switch off everything is written as 80c writes it, to the letter", function()
	if not BUILDS.c80 then
		return
	end
	local ids = {}
	for _, build in { "z79", "c74", "c80" } do
		if BUILDS[build] then
			local id = newId()
			rich(build, id)
			table.insert(ids, id)
			local poor = newId()
			visit(build, poor)
			table.insert(ids, poor)
		end
	end
	-- And one who has never been here.
	table.insert(ids, newId())
	local kept = table.clone(data)
	for _, id in ids do
		local written = {}
		for index, build in { "c80", "new" } do
			data = table.clone(kept)
			visit(build, id, function(w, player)
				w.profiles:addScrip(player, 7)
				w.profiles:wearLook(player, "Card", CARD)
			end)
			local spare = spareOf(id)
			if spare then
				spare.at = 0
			end
			written[index] = { profileOf(id), spare }
		end
		equal("the profile of " .. id, written[2][1], written[1][1])
		equal("and its spare", written[2][2], written[1][2])
		check("with no mark", written[2][1].beta == nil)
	end
end)

-- ── in any order ────────────────────────────────────────────────────────────

scene("sixty people from server to server in any order, with a store that fails now and then", function()
	math.randomseed(80)
	local alphas = {}
	for _, list in { OLDER, GIVING } do
		for _, build in list do
			table.insert(alphas, build)
		end
	end
	local right = 0
	for _ = 1, 60 do
		local id = newId()
		-- What has to come of it, kept beside the profiles and by nothing the game does.
		local seenBeta, played, given, path = false, false, false, {}
		for _ = 1, math.random(2, 7) do
			local build = if math.random() < 0.45 then "beta" else alphas[math.random(1, #alphas)]
			-- For 80a to 80c see above: after Beta they give what they always gave.
			if seenBeta and (build == "a80" or build == "b80" or build == "c80") then
				build = "new"
			end
			local acts = math.random() < 0.5
			table.insert(path, build .. (if acts then "+" else ""))
			answers.lost = if math.random() < 0.2 then math.random(1, 2) else 0
			if build == "beta" then
				if not seenBeta then
					given = given or played
				end
				seenBeta = true
			elseif not NOBADGES[build] and not seenBeta then
				given = true
			end
			visit(build, id, if acts then DEEDS[math.random(1, #DEEDS)].act else nil)
			played = played or acts
			answers.lost = 0
			if build == "beta" then
				local ok = hasBadge(id) == given and mark(id) ~= nil
				check(
					table.concat(path, " "),
					ok,
					string.format("%s, %s", tostring(hasBadge(id)), tostring(mark(id)))
				)
				right += if ok then 1 else 0
			end
		end
	end
	check("and that was many times", right > 60, right)
end)

-- ── the end ─────────────────────────────────────────────────────────────────

for _, warning in E.warnings do
	print("  warned x" .. warning.count .. ": " .. warning.message)
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
