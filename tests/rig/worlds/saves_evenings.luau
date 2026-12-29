--[[
	saves_evenings — made-up evenings round the day Beta goes out, by the dice, with the laws of a profile looked at
	after every step.

	beta_worlds goes the ways somebody has thought of. Here nobody has: some people and some servers of any build, up to
	five at once, and what happens next is thrown. Somebody comes, goes, comes to two servers, leaves after a second, drops
	and is back at once, does one of twenty things; a server dies with everybody on it or closes in order; the store is down
	for up to three minutes, is slow, writes and loses the answer, or asks a transform twice, the first time with what was
	there before. Then Beta goes out, servers of the last Alpha run on, and sometimes one is started again after it.

	Beside every session goes a book of its own (`acts`), which knows nothing of the game's code: what they have done. It is
	copied as `kept` at the very write that carries it. So it can be said after each step what has to be in the store, and at
	every load what has to come out of it.

	THE LAWS
	  1. Whose first profile was written by a server of Beta never has ALPHA SURVIVOR or the card ALPHA, on no server that
	     knows of Beta, in no store and not on Roblox. (A server of 80a to 80c gives it to everybody: known, docs/BETA_DAY.)
	  2. Who had done anything that was written down, or had the badge, is never without both once Beta has read them.
	  3. What is written is what was in the book, and what is loaded is what was written: nothing lost, nothing twice.
	  4. A profile without a mark stays without one as long as no server of Beta has read it.
	  5. (`same=yes`, no Beta and nothing that goes wrong) What this build leaves in the store is what 80c leaves there, to
	     the letter.
]]

local ALPHA, CARD = "AlphaSurvivor", "CardAlpha"
local BADGE = 2263056331576456
local AGE = { c74 = 1, a75 = 2, b76 = 3, z79 = 4, a80 = 5, b80 = 6, c80 = 7, new = 8, beta = 9 }
local OLDEST = { "a75", "b76", "z79" }
local GIVES = { a80 = true, b80 = true, c80 = true, new = true }
local MODULES = {
	"Economy/ProfileService",
	"Economy/LookService",
	"Economy/ProgressionService",
	"Economy/BadgeService",
}
local FEW = { "Economy/ProfileService", "Economy/ProgressionService" }
-- After the street is lit, so that watts can be had.
S.epoch = 1798416000 + 3 * 86400

-- ── the dice ────────────────────────────────────────────────────────────────

local function dice(low: number, high: number): number
	return math.random(low, high)
end
local function chance(of: number): boolean
	return math.random() < of
end
local function pick(list: { any }): any
	return list[dice(1, #list)]
end

-- ── what goes wrong ─────────────────────────────────────────────────────────

local bad = { downUntil = -1, lose = 0, twice = 0 }
local before: { [string]: string } = {}
local making: any = nil
local onWrite: (any, string, any, any) -> ()

A.define("DataStoreService", {
	GetDataStore = function(_self, name)
		local made = I.make("DataStore")
		made._b = { store = name, w = making }
		return made
	end,
	GetOrderedDataStore = function(_self, name)
		local made = I.make("DataStore")
		made._b = { store = name, w = making }
		return made
	end,
})
A.define("DataStore", {
	UpdateAsync = function(self, key, transform)
		local w = self._b.w
		if w and w.dead then
			coroutine.yield()
		end
		S.sleep(store.delay)
		if w and w.dead then
			coroutine.yield()
		end
		if S.now < bad.downUntil then
			error("502: API Services rejected request with error", 0)
		end
		local at = self._b.store .. "/" .. key
		if bad.twice > 0 and chance(bad.twice) then
			-- Somebody else has written meanwhile, as far as Roblox knows: asked with the old one, and again.
			local old = before[at]
			transform(if old then decode(old) else nil)
		end
		local was = if data[at] then decode(data[at]) else nil
		local value = transform(if data[at] then decode(data[at]) else nil)
		if value == nil then
			return nil
		end
		storable(value, key, {})
		before[at] = data[at]
		data[at] = jsonencode(value)
		if string.sub(key, 1, 7) == "player_" then
			onWrite(w, key, was, decode(data[at]))
		end
		if bad.lose > 0 and chance(bad.lose) then
			S.sleep(store.delay)
			error("504: the answer did not come back", 0)
		end
		S.sleep(0.05)
		return decode(data[at])
	end,
})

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
local closing: any = nil
A.define("DataModel", {
	BindToClose = function(_self, f)
		if making then
			table.insert(making.closers, f)
		end
	end,
})

-- ── the books ───────────────────────────────────────────────────────────────

type Book = {
	dollars: number,
	xp: number,
	scrip: number,
	kills: { [string]: number },
	guns: { [string]: number },
	rounds: number,
	looks: { [string]: boolean },
	bench: { [string]: boolean },
	badges: { [string]: boolean },
	owned: { [string]: boolean },
	codes: { [string]: boolean },
	stamps: { [string]: boolean },
	watts: number,
	streak: number,
	tour: boolean,
	tier: number,
	taken: number,
	active: number,
	history: number,
	told: number,
	name: string,
	card: string?,
	done: boolean,
}
local function blank(): Book
	return {
		dollars = 2000,
		xp = 0,
		scrip = 0,
		kills = {},
		guns = {},
		rounds = 0,
		looks = {},
		bench = {},
		badges = {},
		owned = {},
		codes = {},
		stamps = {},
		watts = 0,
		streak = 0,
		tour = false,
		tier = 0,
		taken = 0,
		active = 1,
		history = 0,
		told = 0,
		name = "",
		card = nil,
		done = false,
	}
end
local function copyOf(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = copyOf(inner)
	end
	return copy
end

type Person = {
	id: number,
	-- What has to be in the store.
	kept: Book,
	-- Whose write the first profile was: "beta" is somebody new.
	first: string?,
	-- A server of 80a to 80c that wrote after Beta had seen them.
	spoiled: boolean,
	-- What Beta has to have decided, once it has.
	owed: boolean?,
	-- Roblox had given theirs before that.
	early: boolean?,
	-- The session that brought them the news.
	news: string?,
	path: { string },
	sessions: { any },
}
local people: { [number]: Person } = {}
local byToken: { [string]: any } = {}
local seed, unlucky = 0, 0

local function trouble(person: Person?, what: string, said: any?)
	local path = if person then table.concat(person.path, " ") else ""
	check(string.format("seed %d, %.0f s, %s | %s", seed, S.now, what, path), false, said)
end
local function law(person: Person?, what: string, ok: any, said: any?)
	if ok then
		passed += 1
	else
		trouble(person, what, said)
	end
end

local function badgesIn(record: any): (boolean, boolean)
	local copy = record.smith and record.smith.guns and record.smith.guns.Keepsakes
	return record.badges ~= nil and record.badges[ALPHA] == true,
		copy ~= nil and copy.badges ~= nil and copy.badges[ALPHA] == true
end
local function markIn(record: any): any
	local copy = record.smith and record.smith.guns and record.smith.guns.Keepsakes
	return if record.beta ~= nil then record.beta else copy and copy.beta
end

-- What a build that knows the bench makes of kills with a gun that has never lain on it.
local function levelsPaid(w: any, book: Book)
	if AGE[w.build] < 2 then
		return
	end
	local smith = w.config("GunsmithConfig")
	for id, kills in book.kills do
		if not book.guns[id] and smith.takes(id) then
			local xp = math.min(kills * smith.Xp.Before, smith.xpFor(smith.MaxLevel))
			book.guns[id] = xp
			book.scrip += smith.scripUpTo((smith.levelFor(xp)))
		end
	end
end

-- Law 3, the half about writing: the record against the book of whoever wrote it.
local function written(person: Person, build: string, record: any, book: Book)
	local age = AGE[build]
	local function is(what: string, a: any, b: any)
		law(person, build .. " writes " .. what, a == b, tostring(a) .. ", and it was " .. tostring(b))
	end
	is("dollars", record.dollars, book.dollars)
	is("xp", record.xp, book.xp)
	is("scrip", record.scrip, book.scrip)
	is("rounds", record.lifetime.rounds or 0, book.rounds)
	is("streak", record.loginStreak, book.streak)
	is("the pass", record.passTier, book.tier)
	is("the kit in use", record.active, book.active)
	is("the tour", record.tourPaid == true, book.tour)
	is("a name", record.loadoutNames[2], if book.name ~= "" then book.name else record.loadoutNames[2])
	for id, kills in book.kills do
		is("kills", record.weaponKills and record.weaponKills[id], kills)
	end
	for id in book.owned do
		is(id, record.owned[id] or record.abilities[id], true)
	end
	for code in book.codes do
		is("a code", record.redeemed[code], true)
	end
	if age >= 2 then
		for id, xp in book.guns do
			is("a gun's xp", record.smith and record.smith.guns[id] and record.smith.guns[id].xp, xp)
		end
		for id in book.bench do
			is(id, record.smith and record.smith.owned[id], true)
		end
		-- And what is only in the second copy for the older ones.
		local copy = record.smith and record.smith.guns.Keepsakes or {}
		for _, from in { copy, if age >= 5 then record else copy } do
			for id in book.looks do
				is(id, from.looks and from.looks.owned[id], true)
			end
			for id in book.badges do
				is(id, from.badges and from.badges[id], true)
			end
			if book.watts > 0 then
				is("watts", from.season and from.season.watts, book.watts)
			end
			if book.taken > 0 then
				is("gifts taken", from.season and from.season.taken, book.taken)
			end
			if book.history > 0 then
				is("rounds in the history", from.history and #from.history, book.history)
			end
			if book.told > 0 then
				is("texts told", from.told and from.told.count, book.told)
			end
			for stamp in book.stamps do
				local map, id = string.match(stamp, "^(.-)/(.*)$")
				is(stamp, from.sheets and from.sheets[map] and from.sheets[map][id :: any], true)
			end
		end
	end
end

--[[ Every write of a profile there is. Whose it is stands in its lock, and for the last write of a session in the
     lock that was there. ]]
function onWrite(w: any, key: string, was: any, record: any)
	local person = people[tonumber(string.sub(key, 8)) :: number]
	local build = w.build
	local token = if record.lock then record.lock.session else was and was.lock and was.lock.session
	local arrives = record.lock ~= nil and not (was and was.lock and was.lock.session == token)
	if arrives then
		person.first = person.first or build
		levelsPaid(w, person.kept)
	else
		local session = byToken[token]
		if not session then
			-- Read, and given back before anybody could ask for it.
			table.insert(person.path, "(gone)")
		else
			person.kept = copyOf(session.acts)
		end
	end
	local book = person.kept
	written(person, build, record, book)

	local mark = markIn(record)
	local top, copy = badgesIn(record)
	if build == "beta" then
		if person.owed == nil then
			person.owed = person.first ~= "beta" and (book.done or book.badges[ALPHA] == true)
			if person.owed then
				person.news = if book.badges[ALPHA] then nil else token
				book.badges[ALPHA] = true
			end
			person.early = onRoblox[person.id .. " " .. BADGE] == true
			if person.early and not person.owed then
				unlucky += 1
				table.insert(person.path, "(ROBLOX HAS IT)")
			end
			law(person, "a mark at the first look", mark ~= nil)
		end
		law(
			person,
			"the mark and the badge in both copies",
			record.beta == mark and record.smith.guns.Keepsakes.beta == mark
		)
	end
	if person.owed == nil then
		law(person, "no mark without Beta (law 4)", mark == nil, mark)
	else
		law(person, "the mark stays", mark ~= nil)
		if person.owed then
			law(
				person,
				"who was here has the badge (law 2), written by " .. build,
				copy and (AGE[build] < 5 or top)
			)
		elseif not person.spoiled then
			if build == "a80" or build == "b80" or build == "c80" then
				person.spoiled = top or copy
			else
				law(person, "nobody else has it (law 1), written by " .. build, not top and not copy, mark)
			end
		end
	end
	if person.first == "beta" then
		law(person, "somebody new is called New", mark == "New", mark)
	end
end

-- ── servers ─────────────────────────────────────────────────────────────────

local servers: { any } = {}
-- With `same=yes` an evening is played twice, the second time with 80c in the place of this build (law 5).
local swapped = false
local function start(build: string): any
	if swapped and build == "new" then
		build = "c80"
	end
	making = { closers = {} }
	local link = making
	local w = world(build, if AGE[build] >= 5 then MODULES else FEW)
	link.build, link.config = build, w.config
	making = nil
	w.link, w.here = link, {}
	table.insert(servers, w)
	return w
end
local function crash(w: any)
	w.link.dead = true
	table.remove(servers, table.find(servers, w) :: number)
	for id, session in w.here do
		table.insert(people[id].path, "CRASH")
		people[id].sessions[w] = nil
	end
	w.here = {}
end

-- Law 3, the half about reading, and what is seen on a server that knows of Beta.
local function seen(person: Person, w: any, session: any)
	local p, player, book = w.profiles, session.player, session.acts
	local age = AGE[w.build]
	local function is(what: string, a: any, b: any)
		law(person, w.build .. " has " .. what, a == b, tostring(a) .. ", and it was " .. tostring(b))
	end
	is("dollars", p:getDollars(player), book.dollars)
	is("xp", p:getXp(player), book.xp)
	is("scrip", p:getScrip(player), book.scrip)
	is("rounds", p:getLifetime(player).rounds or 0, book.rounds)
	is("the pass", p:getPassTier(player), book.tier)
	is("a streak", (p:getLoginStreak(player)), book.streak)
	if age < 5 then
		return
	end
	local badges, looks = p:getBadges(player), p:getLooks(player)
	for id in book.badges do
		is(id, badges[id], true)
	end
	for id in book.looks do
		is(id, looks.owned[id], true)
	end
	is("watts", p:getSeason(player).watts, book.watts)
	is("gifts", p:getSeason(player).taken, book.taken)
	is("a history", #p:getHistory(player), book.history)
	if age >= 8 then
		local has, card = badges[ALPHA] == true, looks.owned[CARD] == true
		if person.owed then
			law(person, "the badge and the card on " .. w.build .. " (law 2)", has and card)
			if book.card == CARD then
				law(person, "the card is still on, " .. w.build, looks.worn.Card == CARD)
			end
		elseif person.owed == false and not person.spoiled then
			law(person, "no badge on " .. w.build .. " (law 1)", not has)
			law(person, "no card on " .. w.build .. " (law 1)", not card)
			law(person, "none on Roblox (law 1)", person.early or not onRoblox[person.id .. " " .. BADGE])
		end
		if session.news and S.now > session.news then
			session.news = nil
			local times = 0
			for _, told in got(player, "BadgeEarned") do
				times += if table.find(told.ids, ALPHA) then 1 else 0
			end
			law(person, "is told that it is theirs, once", times == 1, times)
		end
		if person.owed == false and not person.spoiled then
			for _, told in got(player, "BadgeEarned") do
				law(person, "and is told nothing", not table.find(told.ids, ALPHA))
			end
		end
	end
end

local function come(person: Person, w: any): any
	table.insert(person.path, w.build)
	local session = { player = w.join(person.id), w = w }
	w.here[person.id], person.sessions[w] = session, session
	return session
end
--[[ A session whose profile has come: its book begins as what is in the store. Looked at in every step, because the
     first save can come in the next. ]]
local function arrived()
	for _, w in servers do
		for id, session in w.here do
			if session.acts or session.lost or not w.profiles:isReady(session.player) then
				continue
			end
			local person = people[id]
			if w.profiles:isDegraded(session.player) then
				session.lost = true
				table.insert(person.path, "(unread)")
				continue
			end
			local token = w.profiles:get(session.player).session
			session.acts = copyOf(person.kept)
			-- Beta has it out of the store, the others give it as the profile comes.
			if GIVES[w.build] and person.owed ~= false then
				session.acts.badges[ALPHA] = true
			elseif w.build ~= "new" and GIVES[w.build] then
				session.acts.badges[ALPHA] = true
			end
			byToken[token] = session
			session.news = if person.news == token then S.now + 1 else nil
		end
	end
end
local function go(w: any, id: number, inOrder: boolean?)
	local session = w.here[id]
	w.here[id], people[id].sessions[w] = nil, nil
	w.leave(session.player, inOrder)
	table.insert(people[id].path, "·")
end
local function close(w: any)
	for _, f in w.link.closers do
		S.task.spawn(f)
	end
	for id in table.clone(w.here) do
		go(w, id, chance(0.5))
	end
	table.remove(servers, table.find(servers, w) :: number)
end
local function pass(seconds: number)
	for _ = 1, math.ceil(seconds * S.hz) do
		S.step()
		arrived()
	end
end

-- ── what somebody can do ────────────────────────────────────────────────────

local MAPS = { "Clinton", "Zombieville", "Crossroads", "Backrooms" }
local DEEDS: { (p: any, player: any, book: Book, w: any) -> boolean? } = {
	function(p, player, book)
		local sum = dice(1, 40) * 25
		p:addDollars(player, sum)
		book.dollars += sum
		return true
	end,
	function(p, player, book)
		local price = dice(1, 9) * 7 + 1
		if p:trySpend(player, price) then
			book.dollars -= price
			return true
		end
		return false
	end,
	function(p, player, book)
		local more = dice(1, 9000)
		p:addXp(player, more)
		book.xp += more
		return true
	end,
	function(p, player, book)
		local more = dice(1, 900)
		p:addScrip(player, more)
		book.scrip += more
		return true
	end,
	function(p, player, book)
		p:recordLifetime(player, { rounds = 1 })
		book.rounds += 1
		return true
	end,
	function(p, player, book, w)
		local id, kills = pick({ "M4A1", "UMP45", "Knife" }), dice(1, 60)
		p:recordWeapons(player, { [id] = kills })
		book.kills[id] = (book.kills[id] or 0) + kills
		if p.addGunXp and w.config("GunsmithConfig").takes(id) then
			book.guns[id] = p:addGunXp(player, id, kills)
		end
		return true
	end,
	function(p, player, book)
		local id = pick({ "M4A1", "M9", "DualBerettas", "Glock18", "Magnum357" })
		if p:grant(player, id) then
			book.owned[id] = true
			return true
		end
		return false
	end,
	function(p, player, book, w)
		local ability = w.config("AbilityConfig").Definitions[1]
		if p:grantAbility(player, ability.id) then
			book.owned[ability.id] = true
			return true
		end
		return false
	end,
	function(p, player, book)
		local streak = p:claimLogin(player, 20700 + dice(1, 9))
		if streak then
			book.streak = streak
			return true
		end
		return false
	end,
	function(p, player, book)
		local paid = p:payTour(player)
		if paid > 0 then
			book.dollars += paid
			book.tour = true
			return true
		end
		return false
	end,
	function(p, player, book)
		local code = "OG-BRICKBATTLE"
		if p:markRedeemed(player, code) then
			book.codes[code] = true
			return true
		end
		return false
	end,
	function(p, player, book)
		local id = pick({ "Suppressor", "Scope", "Toxic", "Woodland" })
		if p.grantOnBench and p:grantOnBench(player, id) then
			book.bench[id] = true
			return true
		end
		return false
	end,
	function(p, player, book, w)
		if not p.buyLook then
			return false
		end
		local list = {}
		for _, look in w.config("LookConfig").List do
			if look.price > 0 and not look.season then
				table.insert(list, look)
			end
		end
		local look = pick(list)
		if p:buyLook(player, look.id) then
			book.scrip -= look.price
			book.looks[look.id] = true
			return true
		end
		return false
	end,
	function(p, player, book)
		local id = pick({ "LightsOn", "LootRoom", "FoundWally", "FirstLight" })
		if p.earnBadge and p:earnBadge(player, id) then
			book.badges[id] = true
			return true
		end
		return false
	end,
	function(p, player, book)
		if not p.addWatts then
			return false
		end
		local was, is = p:addWatts(player, dice(1, 30), 20700)
		book.watts = is
		return is > was
	end,
	function(p, player, book, w)
		if not p.stamp then
			return false
		end
		local stamps = w.config("SheetConfig")
		local map, one = pick(MAPS), pick(stamps.Stamps)
		if p:stamp(player, map, one.id) then
			book.stamps[map .. "/" .. one.id] = true
			return true
		end
		return false
	end,
	function(p, player, book)
		if not p.addHistory then
			return false
		end
		local row = {
			mode = "Classic",
			map = pick(MAPS),
			wave = dice(1, 15),
			won = false,
			kills = 3,
			revives = 0,
			when = 1,
		}
		if p:addHistory(player, row) then
			book.history = math.min(book.history + 1, 8)
			return true
		end
		return false
	end,
	function(p, player, book)
		if not p.addTold then
			return false
		end
		p:addTold(player)
		book.told += 1
		return true
	end,
	function(p, player, book)
		if p:claimNextPassTier(player) then
			book.tier += 1
			book.scrip = p:getScrip(player)
			return true
		end
		return false
	end,
	function(p, player, book)
		if not p.takeGift or not p:takeGift(player, dice(1, 5)) then
			return false
		end
		-- What lay there is the season's to say. That it stays is what is looked at.
		book.scrip, book.taken = p:getScrip(player), p:getSeason(player).taken
		local profile = p:get(player)
		for id in profile.looks.owned do
			book.looks[id] = true
		end
		for id in profile.smith.owned do
			book.bench[id] = true
		end
		return true
	end,
	-- And what is no sign that somebody has played.
	function(p, player, book)
		local name = "KIT " .. dice(1, 99)
		p:setLoadoutName(player, 2, name)
		book.name = name
		return false
	end,
	function(p, player, book)
		local kit = dice(1, 3)
		p:setActiveLoadout(player, kit)
		book.active = kit
		return false
	end,
	function(p, player, book)
		if p.wearLook and p:wearLook(player, "Card", CARD) then
			book.card = CARD
		end
		return false
	end,
}

-- ── an evening ──────────────────────────────────────────────────────────────

local nobody = 5000
local function evening()
	local out = false
	local crowd: { Person } = {}
	local function born(): Person
		nobody += 1
		local person: Person = {
			id = nobody,
			kept = blank(),
			first = nil,
			spoiled = false,
			owed = nil,
			path = {},
			sessions = {},
		}
		people[nobody] = person
		table.insert(crowd, person)
		return person
	end
	for _ = 1, 4 do
		born()
	end
	--[[ In the order the builds went out, each with the one before still running for a while: that is how it is. And one
	     evening in three in no order at all. ]]
	local wild = chance(0.33)
	local now = if chance(0.5) then dice(1, 4) else dice(4, 8)
	local names = { "c74", "a75", "b76", "z79", "a80", "b80", "c80", "new", "beta" }
	local steps = dice(70, 130)
	local dayAt = if DAY then math.floor(steps * (0.25 + math.random() * 0.4)) else steps + 1
	for step = 1, steps do
		if step == dayAt then
			out = true
			now = 9
			-- The restart: not every server hears of it.
			for _, w in table.clone(servers) do
				if AGE[w.build] < 8 or chance(0.5) then
					close(w)
				end
			end
			start("beta")
			for _ = 1, 3 do
				born()
			end
		end
		bad.lose = if chance(0.25) then 0.3 else 0
		bad.twice = if chance(0.4) then 0.5 else 0
		store.delay = if chance(0.15) then dice(1, 6) else 0.2
		if SAME then
			bad.lose, bad.twice, store.delay = 0, 0, 0.2
		elseif chance(0.06) then
			bad.downUntil = S.now + (if chance(0.6) then dice(2, 40) else dice(40, 180))
		end
		local thrown = math.random()
		if #servers == 0 or (thrown < 0.12 and #servers < 5) then
			local build: string
			if out then
				build = if chance(0.75) then "beta" elseif chance(0.8) then "new" else pick(OLDEST)
			else
				if chance(0.35) then
					now = math.min(now + 1, 8)
				end
				build = if wild
					then names[dice(2, 8)]
					else names[math.max(now - (if chance(0.3) then 1 else 0), 1)]
				-- The one before the bench is only ever the first.
				if build == "c74" and now > 1 then
					build = names[now]
				end
			end
			start(build)
		elseif thrown < 0.15 and not SAME then
			crash(pick(servers))
		elseif thrown < 0.18 then
			close(pick(servers))
		elseif thrown < 0.5 then
			local person, w = pick(crowd), pick(servers)
			if w.here[person.id] then
				go(w, person.id)
				if chance(0.4) then
					pass(math.random() * 0.5)
					come(person, w)
				end
			elseif next(person.sessions) == nil or chance(0.25) then
				-- Whoever has been to a later build does not get to one that has no bench.
				if w.build ~= "c74" or person.first == nil or person.first == "c74" then
					come(person, w)
					if chance(0.15) then
						pass(math.random() * 2)
						go(w, person.id, chance(0.5))
					end
				end
			end
		else
			for _ = 1, dice(1, 6) do
				local w = pick(servers)
				local list = {}
				for id in w.here do
					table.insert(list, id)
				end
				table.sort(list)
				local session = if #list > 0 then w.here[pick(list)] else nil
				if session and session.acts and not w.profiles:isDegraded(session.player) then
					if pick(DEEDS)(w.profiles, session.player, session.acts, w) then
						session.acts.done = true
					end
				end
				if chance(0.3) and session then
					S.task.spawn(function()
						w.profiles:flush(session.player)
					end)
				end
			end
		end
		pass(if chance(0.2) then dice(15, 60) else math.random() * 6)
		for _, w in servers do
			for id, session in w.here do
				if session.acts and not w.profiles:isDegraded(session.player) then
					seen(people[id], w, session)
				end
			end
		end
	end
	-- The end: everybody goes, the store is well, and one last look on a server of Beta, or of this build.
	bad.downUntil, bad.lose, bad.twice, store.delay = -1, 0, 0, 0.2
	for _, w in table.clone(servers) do
		close(w)
	end
	pass(130)
	local w = start(if DAY then "beta" else "new")
	for _, person in crowd do
		come(person, w)
	end
	pass(25)
	for _, person in crowd do
		local session = w.here[person.id]
		law(person, "a last look", session.acts ~= nil)
		if session.acts then
			seen(person, w, session)
			if person.owed then
				law(person, "on Roblox as well", onRoblox[person.id .. " " .. BADGE])
			end
		end
		if TRACE then
			print(
				person.id,
				person.first,
				tostring(person.owed),
				person.spoiled,
				table.concat(person.path, " ")
			)
		end
	end
	close(w)
	pass(10)
	for _, one in servers do
		one.link.dead = true
	end
	table.clear(servers)
	table.clear(byToken)
end

-- Three moments that the dice have found, each by itself.
local function moments()
	local function person(): Person
		nobody += 1
		local one: Person = { id = nobody, kept = blank(), spoiled = false, path = {}, sessions = {} }
		people[nobody] = one
		return one
	end
	local function wait(one: Person, w: any): any
		local session = come(one, w)
		for _ = 1, 60 * S.hz do
			pass(0.01)
			if session.acts or session.lost then
				break
			end
		end
		return session
	end
	local first = person()
	local w = start("z79")
	wait(first, w)
	DEEDS[1](w.profiles, w.here[first.id].player, w.here[first.id].acts, w)
	w.here[first.id].acts.done = true
	close(w)
	pass(3)
	w = start("beta")
	bad.lose = 1
	come(first, w)
	pass(1)
	bad.lose = 0
	pass(8)
	seen(first, w, w.here[first.id])
	local times = 0
	for _, told in got(w.here[first.id].player, "BadgeEarned") do
		times += if table.find(told.ids, ALPHA) then 1 else 0
	end
	law(first, "the answer to the write that gave it was lost, and they are told", times == 1, times)

	local second = person()
	wait(second, w)
	pass(1)
	go(w, second.id)
	pass(3)
	local last = start("new")
	seen(second, last, wait(second, last))
	close(last)
	pass(3)

	local third = person()
	last = start("new")
	wait(third, last)
	pass(8)
	crash(last)
	pass(100)
	wait(third, w)
	law(third, "ten seconds in the last Alpha, and the server died: here all the same", third.owed == true)
	pass(1)
	seen(third, w, w.here[third.id])
	close(w)
	pass(10)
	table.clear(servers)
	table.clear(people)
	table.clear(data)
	table.clear(before)
end
if DAY then
	moments()
end

local low, high = string.match(SEEDS, "^(%d+)%-(%d+)$")
local owed, new, empty = 0, 0, 0
for one = tonumber(low) :: number, tonumber(high) :: number do
	seed = one
	math.randomseed(one * 7919)
	local first, from = nobody, S.now
	table.clear(data)
	table.clear(before)
	evening()
	if SAME then
		local function left(): { [string]: any }
			local out = {}
			for key, text in data do
				local record = decode(text)
				record.at, record.lock = nil, nil
				out[key] = record
			end
			return out
		end
		local here = left()
		table.clear(data)
		table.clear(before)
		table.clear(people)
		nobody, swapped = first, true
		S.now = from
		math.randomseed(one * 7919)
		evening()
		swapped = false
		law(nil, "what is left is what 80c leaves (law 5)", same(here, left()) == nil, same(here, left()))
	end
	for _, person in people do
		owed += if person.owed then 1 else 0
		new += if person.first == "beta" then 1 else 0
		empty += if person.owed == false and person.first ~= "beta" then 1 else 0
	end
	table.clear(people)
end
for _, warning in E.warnings do
	if TRACE then
		print("  warned x" .. warning.count .. ": " .. warning.message)
	end
end
print(unlucky .. " have it on Roblox and lost it here before Beta, with a store or a server that went")
print(
	string.format(
		"%d right, %d wrong, %d errors (%d were here before, %d new, %d empty)",
		passed,
		failed,
		#S.errors,
		owed,
		new,
		empty
	)
)
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
