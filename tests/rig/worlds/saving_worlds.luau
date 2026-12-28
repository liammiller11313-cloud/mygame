--[[
	saving_worlds — several servers at once on one DataStore, each running the build it is given, to see what becomes
	of a profile that goes from one to the other.

	It runs the real ProfileService of each build, with the services that hang on it (LookService, RoundBook,
	StatsService where asked), on the core of the test engine, and nothing of the map or the fight. The DataStore
	here takes what Roblox takes and nothing else: a value goes through JSON on the way in and out, and one that
	JSON cannot hold (NaN, a table with holes and names, a table in itself) is an error, as it is there.

	    python3 -I tests/rig/worlds/saving_worlds.py

	ARGS: the folder of the rig, this tree, "immediate" or "deferred" (when the handlers of an event run, which is
	a switch of the place), and then name=folder for each older build. One of them has to be z79.
]]

local RIG, TREE = ARGS[1], ARGS[2]
local BUILDS: { [string]: string } = { new = TREE }
for index = 4, #ARGS do
	local name, folder = string.match(ARGS[index], "^(%w+)=(.+)$")
	BUILDS[name] = folder
end

local core = loadchunk(readfile(RIG .. "/core/init.luau"), "=core")()(RIG)
local A, S, I, P, E = core.A, core.S, core.I, core.P, core.E

S.deferred = ARGS[3] == "deferred"
S.onError = function(problem)
	print("  ERROR: " .. problem.message .. "\n" .. problem.trace)
end

-- A plain table, as Roblox gives it: the runner marks the lists it reads.
local function plain(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = plain(inner)
	end
	return copy
end
local function decode(text: string): any
	return plain(jsondecode(text))
end

-- ── the store ───────────────────────────────────────────────────────────────

local data: { [string]: string } = {}
local store = { down = false, delay = 0.2, asked = 0, writes = 0, byKey = {} :: { [string]: number } }

local function storable(value: any, path: string, above: { [any]: boolean })
	local kind = type(value)
	if kind == "number" then
		assert(value == value and math.abs(value) ~= math.huge, path .. " is no number JSON has")
	elseif kind == "string" then
		assert(utf8.len(value), path .. " is no UTF-8")
	elseif kind == "table" then
		assert(not above[value], path .. " is in itself")
		assert(getmetatable(value) == nil, path .. " has a metatable")
		above[value] = true
		local count, named = 0, false
		for key, inner in value do
			count += 1
			if type(key) == "string" then
				named = true
			else
				assert(type(key) == "number" and key >= 1 and key % 1 == 0, path .. " has a strange key")
			end
			storable(inner, path .. "." .. tostring(key), above)
		end
		assert(named and #value == 0 or not named and #value == count, path .. " is neither a list nor names")
		above[value] = nil
	elseif kind ~= "boolean" and kind ~= "nil" then
		error(path .. " is a " .. kind)
	end
end

A.define("DataStoreService", {
	GetDataStore = function(self, name)
		local made = I.make("DataStore")
		made._b = { store = name }
		return made
	end,
	GetOrderedDataStore = function(self, name)
		local made = I.make("DataStore")
		made._b = { store = name }
		return made
	end,
})
A.define("DataStore", {
	UpdateAsync = function(self, key, transform)
		store.asked += 1
		store.byKey[key] = (store.byKey[key] or 0) + 1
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
		store.writes += 1
		data[at] = jsonencode(value)
		return decode(data[at])
	end,
})
local function profileOf(id: number): any
	local text = data["FL_Profiles_v1/player_" .. id]
	return if text then decode(text) else nil
end
local function spareOf(id: number): any
	local text = data["FL_Profiles_v1/smith_" .. id]
	return if text then decode(text) else nil
end
local function putProfile(id: number, value: any)
	data["FL_Profiles_v1/player_" .. id] = jsonencode(value)
end

-- ── a server ────────────────────────────────────────────────────────────────

A.define("ServiceProvider", {
	GetService = function(self, name)
		return I.findChild(self, name) or I.make(name, self)
	end,
})
A.define("RemoteEvent", {
	FireClient = function(self, player, ...)
		local list = I.rare(player).got or {}
		I.rare(player).got = list
		table.insert(list, { name = self.Name, args = table.pack(...), at = S.now })
	end,
	FireAllClients = function() end,
})
A.define("DataModel", {
	BindToClose = function() end,
})
A.define("Players", {
	GetPlayers = function(self)
		local out = {}
		for _, child in self:GetChildren() do
			if child.ClassName == "Player" then
				table.insert(out, child)
			end
		end
		return out
	end,
})
core.V.isServer, core.V.isStudio = true, false

local worlds = 0
local function world(build: string, modules: { string }, set: ((any) -> ())?): any
	worlds += 1
	local game = I.newGame()
	I.put(game, "JobId", string.format("%s-%d", build, worlds))
	local workspace = I.make("Workspace", game)
	local players = I.make("Players", game)
	local root = BUILDS[build]
	local made = { build = build, game = game, workspace = workspace }
	E.root = root
	P.mount(root, function(name)
		return I.findChild(game, name) or I.make(name, game)
	end, { ReplicatedStorage = true, ServerScriptService = true })
	E.globals(game, workspace)
	local globals, loaded = E.shared, E.modules
	--[[ Every server has its own modules, and is back among them whenever one of its threads requires something. ]]
	local function here<T...>(f, ...)
		local before = { E.root, E.shared, E.modules }
		E.root, E.shared, E.modules = root, globals, loaded
		local results = table.pack(f(...))
		E.root, E.shared, E.modules = before[1], before[2], before[3]
		return table.unpack(results, 1, results.n)
	end
	globals.require = function(module)
		return here(E.require, module)
	end

	function made.find(path: string): any
		local at = game
		for part in string.gmatch(path, "[^/]+") do
			at = assert(I.findChild(at, part), path .. " is not there: " .. part)
		end
		return at
	end
	function made.config(name: string): any
		return here(E.require, made.find("ReplicatedStorage/Shared/Config/" .. name))
	end
	local remotes, registry
	S.task.spawn(function()
		registry = here(E.require, made.find("ReplicatedStorage/Shared/Util/Registry"))
		remotes = here(E.require, made.find("ReplicatedStorage/Shared/Net/Remotes"))
		made.registry, made.remotes = registry, remotes
		if set then
			set(made)
		end
		local services = {}
		local folder = game:GetService("ServerScriptService"):GetChildren()[1]
		for _, path in modules do
			local at: any = folder
			for part in string.gmatch(path, "[^/]+") do
				at = assert(I.findChild(at, part), path)
			end
			table.insert(services, here(E.require, at))
		end
		for _, service in services do
			service:init()
		end
		for _, service in services do
			service:start()
		end
	end)
	made.profiles = registry.find("ProfileService")

	function made.join(id: number, name: string?): any
		local player = I.make("Player", nil, name or ("Player" .. id))
		I.put(player, "UserId", id)
		I.put(player, "DisplayName", name or ("Player" .. id))
		I.setParent(player, players)
		I.raise(players, "PlayerAdded", player)
		return player
	end
	--[[ `last` leaves the handlers of PlayerRemoving to run the other way round: Roblox promises no order. ]]
	function made.leave(player: any, last: boolean?)
		local signal = I.event(players, "PlayerRemoving")
		if last then
			local list = table.clone(signal._list)
			for index = 1, #list // 2 do
				list[index], list[#list + 1 - index] = list[#list + 1 - index], list[index]
			end
			signal._list = list
		end
		I.raise(players, "PlayerRemoving", player)
		I.setParent(player, nil)
	end
	function made.ask(player: any, name: string, ...)
		I.raise(remotes.Event[name], "OnServerEvent", player, ...)
	end
	return made
end

local function run(seconds: number)
	for _ = 1, math.ceil(seconds * S.hz) do
		S.step()
	end
end
local function ready(w: any, player: any, most: number?): boolean
	for _ = 1, (most or 20) * S.hz do
		if w.profiles:isReady(player) then
			return true
		end
		S.step()
	end
	return false
end
local function got(player: any, name: string): { any }
	local out = {}
	for _, entry in I.rare(player).got or {} do
		if entry.name == name then
			table.insert(out, entry.args[1])
		end
	end
	return out
end
local function last(player: any, name: string): any
	local list = got(player, name)
	return list[#list]
end

-- ── checking ────────────────────────────────────────────────────────────────

local passed, failed = 0, 0
local function check(what: string, ok: any, said: any?)
	if ok then
		passed += 1
	else
		failed += 1
		print("  WRONG: " .. what .. (if said ~= nil then " (" .. tostring(said) .. ")" else ""))
	end
end
local function same(a: any, b: any, path: string?): string?
	local at = path or ""
	if type(a) ~= type(b) then
		return string.format("%s: %s and %s", at, tostring(a), tostring(b))
	elseif type(a) ~= "table" then
		return if a == b then nil else string.format("%s: %s and %s", at, tostring(a), tostring(b))
	end
	for key, value in a do
		local problem = same(value, b[key], at .. "." .. tostring(key))
		if problem then
			return problem
		end
	end
	for key in b do
		if a[key] == nil then
			return at .. "." .. tostring(key) .. ": only in the second"
		end
	end
	return nil
end
local function equal(what: string, a: any, b: any)
	local problem = same(a, b)
	check(what, problem == nil, problem)
end
local function scene(name: string, f: () -> ())
	print("· " .. name)
	store.down, store.delay = false, 0.2
	f()
end

local LOOKS = { "Economy/ProfileService", "Economy/LookService" }
local OLD = { "Economy/ProfileService" }

--[[ Somebody who has played for weeks, written by the older build's own hand: joined there, given everything by its
     own functions, and saved by it. ]]
local function rich(build: string, id: number): any
	local w = world(build, OLD)
	local player = w.join(id)
	check("a rich profile loads on " .. build, ready(w, player))
	local p = w.profiles
	local lifetime = {}
	for name in w.config("LeaderboardConfig").blankLifetime() do
		lifetime[name] = 7
	end
	p:addDollars(player, 12345)
	p:addXp(player, 60000)
	p:addScrip(player, 4000)
	p:recordLifetime(player, lifetime)
	p:recordWeapons(player, { M4A1 = 700, UMP45 = 80, Knife = 5 })
	p:grant(player, "M4A1")
	p:grantAbility(player, w.config("AbilityConfig").Definitions[1].id)
	p:setLoadoutName(player, 2, "NIGHT KIT")
	p:setActiveLoadout(player, 2)
	p:rollQuests(player, 20700)
	p:claimLogin(player, 20700)
	p:claimNextPassTier(player)
	p:payTour(player)
	if p.grantOnBench then
		p:grantOnBench(player, "Tiger")
		p:grantOnBench(player, "Suppressor")
		p:grantOnBench(player, "Wally")
		p:addGunXp(player, "M4A1", 90000)
		check(
			"a build",
			p:setBuild(
				player,
				"M4A1",
				{ paint = "Tiger", charm = "Wally", parts = { Muzzle = "Suppressor" } }
			)
		)
		p:setGunName(player, "M4A1", "OLD FAITHFUL", "OLD FAITHFUL")
	end
	w.leave(player)
	run(3)
	-- Once more, so that all that the older build itself makes of it at a load has been made.
	player = w.join(id)
	ready(w, player)
	w.leave(player)
	run(3)
	return profileOf(id)
end

-- What the older builds do not have.
local function without(record: any): any
	local copy = decode(jsonencode(record))
	copy.looks, copy.badges, copy.history, copy.lock = nil, nil, nil, nil
	if copy.smith then
		copy.smith.guns.Keepsakes = nil
	end
	-- A counter the older build does not know yet starts at 0, which is what it counts as where it is not there.
	for key, value in copy.lifetime or {} do
		if value == 0 then
			copy.lifetime[key] = nil
		end
	end
	return copy
end

local FIRST = "z79"

-- ── 1. an old profile ───────────────────────────────────────────────────────

scene("a rich profile of 79z: loaded and saved here, every old field is as it was", function()
	local before = rich(FIRST, 101)
	check("the old build wrote a profile", before ~= nil)
	check(
		"with nothing of the new in it",
		before.looks == nil and before.badges == nil and before.history == nil
	)
	local w = world("new", LOOKS)
	local player = w.join(101)
	check("it loads", ready(w, player) and not w.profiles:isDegraded(player))
	local looks = w.profiles:getLooks(player)
	equal("nothing is worn", looks.worn, {})
	check(
		"no badges, no history",
		next(w.profiles:getBadges(player)) == nil and #w.profiles:getHistory(player) == 0
	)
	check(
		"what the record has earned is had",
		looks.owned.CardClinton and looks.owned.CardAlpha and not looks.owned.CardNeon
	)
	check(
		"the attributes say plain",
		player:GetAttribute("FL_WornCard") == "" and player:GetAttribute("FL_WornBadges") == ""
	)
	w.leave(player)
	run(3)
	local after = profileOf(101)
	equal("field by field", without(after), without(before))
	check(
		"and nothing new is written while there is nothing",
		after.looks == nil
			and after.badges == nil
			and after.history == nil
			and after.smith.guns.Keepsakes == nil
	)
	check("the lock is given back", after.lock == nil)
end)

-- ── 2. a broken one ─────────────────────────────────────────────────────────

scene("wrong types everywhere", function()
	local base = rich(FIRST, 201)
	local junk: { any } = {
		5,
		"text",
		true,
		{},
		{ 1, 2, 3 },
		{ owned = 7, worn = "CardNeon" },
		{ owned = { "CardNeon", "CardMovieTicket" }, worn = { "CardNeon" } },
		{
			owned = { CardNeon = 1, CardMovieTicket = "true", [string.rep("x", 400)] = true },
			worn = { Card = 9, Color = {}, Badges = 4 },
		},
		{
			owned = { CardClinton = true, CardMovieTicket = true },
			worn = { Card = "ColorMint", Color = "CardMovieTicket", Badges = ",,,;" },
		},
		{
			{ mode = "Classic" },
			{ mode = 5, map = "Clinton" },
			9,
			{
				mode = "Classic",
				map = "Clinton",
				wave = -4,
				kills = 1e300,
				revives = "x",
				won = "yes",
				when = 1e300,
				difficulty = "Nightmare",
			},
		},
	}
	for a, first in junk do
		for b, second in junk do
			local id = 2000 + a * 20 + b
			local record = decode(jsonencode(base))
			record.looks, record.badges, record.history = first, second, junk[(a + b) % #junk + 1]
			record.smith.guns.Keepsakes = junk[(a * 3 + b) % #junk + 1]
			putProfile(id, record)
			local w = world("new", LOOKS)
			local player = w.join(id)
			local ok = ready(w, player) and not w.profiles:isDegraded(player)
			check(string.format("junk %d/%d loads", a, b), ok)
			if ok then
				for _, row in w.profiles:getHistory(player) do
					check(
						"a row that is left is whole",
						row.wave >= 0
							and row.kills >= 0
							and row.revives == 0
							and row.won == false
							and row.when <= S.epoch + S.now
							and row.difficulty == nil
					)
				end
				local looks = w.profiles:getLooks(player)
				check(
					"nothing worn that is not had",
					looks.worn.Card == nil and looks.worn.Color == nil and looks.worn.Badges == nil,
					jsonencode(looks.worn)
				)
				check("no card for a number", not looks.owned.CardNeon)
				w.leave(player)
				run(1)
				check(string.format("junk %d/%d saves", a, b), profileOf(id).lock == nil)
				equal("and the old fields are whole", without(profileOf(id)), without(base))
				local again = world("new", LOOKS)
				local back = again.join(id)
				check("and loads again", ready(again, back) and not again.profiles:isDegraded(back))
				again.leave(back)
				run(1)
			end
		end
	end
end)

-- ── 3. buying ───────────────────────────────────────────────────────────────

scene("buying: too poor, too low, twice, unknown, earned, too quick", function()
	local w = world("new", LOOKS)
	local player = w.join(301)
	ready(w, player)
	local function buy(id: any): any
		local before = #got(player, "PurchaseResult")
		w.ask(player, "BuyLook", id)
		run(0.4)
		local answers = got(player, "PurchaseResult")
		return if #answers > before then answers[#answers] else nil
	end
	local answer = buy("CardStreetSign")
	check(
		"too low says the level",
		answer and not answer.ok and answer.reason == "OPENS AT LEVEL 5" and answer.itemId == "CardStreetSign",
		answer and answer.reason
	)
	w.profiles:addXp(player, 2000)
	answer = buy("CardStreetSign")
	check(
		"too poor says what is missing",
		answer and not answer.ok and string.find(answer.reason, "^60 MORE"),
		answer and answer.reason
	)
	w.profiles:addScrip(player, 100)
	answer = buy("CardStreetSign")
	check("bought", answer and answer.ok == true and answer.price == 60, answer and answer.reason)
	check("for its price", w.profiles:getScrip(player) == 40 and player:GetAttribute("FL_Scrip") == 40)
	check("the client is told", last(player, "ProfileSynced").looks.owned.CardStreetSign == true)
	answer = buy("CardStreetSign")
	check(
		"not twice",
		answer
			and not answer.ok
			and answer.reason == "THIS IS YOURS ALREADY"
			and w.profiles:getScrip(player) == 40
	)
	answer = buy("CardNothing")
	check("unknown", answer and not answer.ok and answer.reason == "THAT IS NOT FOR SALE")
	answer = buy("CardZombieville")
	check(
		"an earned one is not sold",
		answer
			and not answer.ok
			and answer.reason == "ESCAPE ZOMBIEVILLE 3 TIMES"
			and w.profiles:getScrip(player) == 40,
		answer and answer.reason
	)
	answer = buy("CardAlpha")
	check("and one that is earned is had", answer and answer.reason == "THIS IS YOURS ALREADY")
	for _, bad in { 5, true, {}, string.rep("C", 5000), 0 / 0 } :: { any } do
		check("no answer to nonsense", buy(bad) == nil)
	end
	check("an empty id is unknown", buy("").reason == "THAT IS NOT FOR SALE")

	-- Two presses in one frame, and one while the first is being written.
	w.profiles:addScrip(player, 60)
	local before = #got(player, "PurchaseResult")
	w.ask(player, "BuyLook", "ColorStreetlight")
	w.ask(player, "BuyLook", "ColorStreetlight")
	w.ask(player, "BuyLook", "ColorMint")
	S.step()
	local answers = got(player, "PurchaseResult")
	check(
		"one bought and one told to wait",
		#answers == before + 2 and answers[before + 1].ok and answers[before + 2].reason == "ONE AT A TIME",
		#answers - before
	)
	check("paid once", w.profiles:getScrip(player) == 70)
	S.task.spawn(function()
		w.profiles:flush(player)
	end)
	run(0.3)
	answer = buy("ColorMint")
	check(
		"while a write is on its way",
		(answer and not answer.ok) and string.find(answer.reason, "LEVEL"),
		answer and answer.reason
	)
	run(6)
	check(
		"what was bought is written by itself",
		profileOf(301).looks.owned.ColorStreetlight == true and profileOf(301).scrip == 70
	)

	-- Sixty at once.
	before = #got(player, "PurchaseResult")
	w.profiles:addXp(player, 200000)
	w.profiles:addScrip(player, 5000)
	local scrip = w.profiles:getScrip(player)
	local requests = store.asked
	for index = 1, 60 do
		w.ask(player, "BuyLook", if index % 2 == 0 then "CardNeon" else "CardMovieTicket")
		if index % 10 == 0 then
			run(0.05)
		end
	end
	run(8)
	local spent = scrip - w.profiles:getScrip(player)
	local owned = w.profiles:getLooks(player).owned
	check(
		"sixty quick ones: paid for what is had",
		spent == (if owned.CardNeon then 200 else 0) + (if owned.CardMovieTicket then 120 else 0),
		spent
	)
	check(
		"few answers",
		#got(player, "PurchaseResult") - before <= 8,
		#got(player, "PurchaseResult") - before
	)
	check("and few writes", store.asked - requests <= 6, store.asked - requests)
	check(
		"and what it came to is written, the price and the cards together",
		profileOf(301).scrip == scrip - spent
			and profileOf(301).looks.owned.CardNeon == owned.CardNeon
			and profileOf(301).looks.owned.CardMovieTicket == owned.CardMovieTicket
	)
	w.leave(player)
	run(3)
end)

-- ── 4. wearing ──────────────────────────────────────────────────────────────

scene("wearing: only what is had, the last press counts, sixty at once", function()
	local w = world("new", LOOKS)
	local player = w.join(401)
	ready(w, player)
	w.profiles:addXp(player, 200000)
	w.profiles:addScrip(player, 5000)
	w.profiles:buyLook(player, "CardNeon")
	w.profiles:buyLook(player, "ColorMint")
	run(1)
	local function wear(kind: any, id: any)
		w.ask(player, "WearLook", kind, id)
		run(0.4)
	end
	wear("Card", "CardNeon")
	check(
		"put on",
		player:GetAttribute("FL_WornCard") == "CardNeon"
			and last(player, "ProfileSynced").looks.worn.Card == "CardNeon"
	)
	wear("Color", "ColorMint")
	check("the color as well", player:GetAttribute("FL_WornColor") == "ColorMint")
	local syncs = #got(player, "ProfileSynced")
	wear("Card", "CardMovieTicket")
	check(
		"not one that is not had, and the screen is told",
		player:GetAttribute("FL_WornCard") == "CardNeon" and #got(player, "ProfileSynced") == syncs + 1
	)
	wear("Card", "ColorMint")
	check("not a color as a card", player:GetAttribute("FL_WornCard") == "CardNeon")
	wear("Card", "CardAlpha")
	check("an earned one", player:GetAttribute("FL_WornCard") == "CardAlpha")
	for _, bad in
		{
			{ 1, 2 },
			{ "Hat", "x" },
			{ "Card", {} },
			{ {}, "CardNeon" },
			{ "Card", string.rep("C", 300) },
			{ "Badges", string.rep("A,", 300) },
			{ "Card" },
			{ "owned", "CardNeon" },
		} :: { any }
	do
		w.ask(player, "WearLook", bad[1], bad[2])
	end
	run(0.5)
	check(
		"nonsense changes nothing",
		player:GetAttribute("FL_WornCard") == "CardAlpha" and w.profiles:getWorn(player).Badges == nil
	)

	check(
		"a badge",
		w.profiles:earnBadge(player, "FirstLight") and not w.profiles:earnBadge(player, "FirstLight")
	)
	check("no badge there is not", not w.profiles:earnBadge(player, "Nothing"))
	w.profiles:earnBadge(player, "BigGame")
	w.profiles:earnBadge(player, "FoundWally")
	w.profiles:earnBadge(player, "AllAlone")
	run(0.1)
	check("the client has them", last(player, "ProfileSynced").badges.BigGame == true)
	wear("Badges", "BigGame,FirstLight,LastOneStanding,BigGame,FoundWally,AllAlone")
	check(
		"three of those that are earned",
		player:GetAttribute("FL_WornBadges") == "BigGame,FirstLight,FoundWally"
			or player:GetAttribute("FL_WornBadges") == "BigGame,FirstLight",
		player:GetAttribute("FL_WornBadges")
	)
	local pinned = player:GetAttribute("FL_WornBadges")
	wear("Badges", "SurvivedDevil")
	check("one that is not earned leaves them", player:GetAttribute("FL_WornBadges") == pinned)
	wear("Badges", "")
	check("and off", player:GetAttribute("FL_WornBadges") == "")

	local changes = 0
	player:GetAttributeChangedSignal("FL_WornCard"):Connect(function()
		changes += 1
	end)
	syncs = #got(player, "ProfileSynced")
	for index = 1, 60 do
		w.ask(player, "WearLook", "Card", if index % 2 == 0 then "CardNeon" else "CardAlpha")
		if index % 6 == 0 then
			run(0.05)
		end
	end
	w.ask(player, "WearLook", "Card", "")
	run(1)
	check(
		"the last of sixty is what is so",
		player:GetAttribute("FL_WornCard") == "" and w.profiles:getWorn(player).Card == nil
	)
	check("and few of them went out", changes <= 6 and #got(player, "ProfileSynced") - syncs <= 6, changes)
	w.leave(player)
	run(3)
end)

-- ── 5. from one server to the next ──────────────────────────────────────────

scene("leaving, and another server at once", function()
	local a, b = world("new", LOOKS), world("new", LOOKS)
	local player = a.join(501)
	ready(a, player)
	a.profiles:addXp(player, 200000)
	a.profiles:addScrip(player, 300)
	a.profiles:buyLook(player, "CardNeon")
	a.profiles:wearLook(player, "Card", "CardNeon")
	a.profiles:earnBadge(player, "FirstLight")
	a.profiles:addHistory(player, {
		mode = "Classic",
		map = "Clinton",
		difficulty = "Hard",
		wave = 15,
		won = true,
		kills = 212,
		revives = 3,
		when = S.epoch + 5,
	})
	store.delay = 1.5
	a.leave(player)
	local there = b.join(501)
	check("it loads there", ready(b, there, 30) and not b.profiles:isDegraded(there))
	check(
		"the card, worn",
		b.profiles:getWorn(there).Card == "CardNeon" and there:GetAttribute("FL_WornCard") == "CardNeon"
	)
	check("the scrip that is left", b.profiles:getScrip(there) == 100, b.profiles:getScrip(there))
	check(
		"the badge and the round",
		b.profiles:getBadges(there).FirstLight
			and b.profiles:getHistory(there)[1].kills == 212
			and b.profiles:getHistory(there)[1].difficulty == "Hard"
	)
	b.leave(there)
	run(6)
end)

-- ── 6. the store down ───────────────────────────────────────────────────────

scene("the DataStore down: all of it for the evening, and not a byte written", function()
	local before = rich(FIRST, 601)
	store.down = true
	local w = world("new", LOOKS)
	local player = w.join(601)
	check("a blank profile after the wait", ready(w, player, 130) and w.profiles:isDegraded(player))
	w.profiles:addXp(player, 200000)
	w.profiles:addScrip(player, 1000)
	local ok = w.profiles:buyLook(player, "CardNeon")
	w.profiles:wearLook(player, "Card", "CardNeon")
	check("a badge for the evening", w.profiles:earnBadge(player, "FirstLight"))
	w.profiles:addHistory(
		player,
		{ mode = "Classic", map = "Clinton", wave = 2, won = false, kills = 1, revives = 0, when = 1 }
	)
	run(1)
	check("bought and worn for the evening", ok and player:GetAttribute("FL_WornCard") == "CardNeon")
	store.down = false
	run(60)
	w.leave(player)
	run(3)
	equal("and the profile is as it was", profileOf(601), before)
end)

scene("the store goes down after a purchase, and comes back: the release waits for it", function()
	local w = world("new", LOOKS)
	local player = w.join(602)
	ready(w, player)
	w.profiles:addXp(player, 200000)
	w.profiles:addScrip(player, 200)
	run(35)
	w.profiles:buyLook(player, "CardNeon")
	store.down = true
	w.leave(player)
	run(40)
	store.down = false
	run(30)
	check(
		"both in it",
		profileOf(602).looks.owned.CardNeon and profileOf(602).scrip == 0 and profileOf(602).lock == nil
	)
end)

-- ── 7. an older server in between ───────────────────────────────────────────

local function equipped(id: number): any
	local w = world("new", LOOKS)
	local player = w.join(id)
	ready(w, player)
	w.profiles:addXp(player, 200000)
	w.profiles:addScrip(player, 1000)
	w.profiles:buyLook(player, "CardNeon")
	w.profiles:buyLook(player, "CardMovieTicket")
	w.profiles:buyLook(player, "ColorMint")
	w.profiles:wearLook(player, "Card", "CardNeon")
	w.profiles:wearLook(player, "Color", "ColorMint")
	w.profiles:earnBadge(player, "FirstLight")
	w.profiles:earnBadge(player, "BigGame")
	w.profiles:wearBadges(player, "BigGame,FirstLight")
	for index = 1, 11 do
		w.profiles:addHistory(player, {
			mode = "Campaign",
			map = "Clinton",
			difficulty = "Easy",
			wave = index,
			won = index % 2 == 0,
			kills = index,
			revives = 0,
			when = S.epoch + index,
		})
	end
	check(
		"eight rows, the newest first",
		#w.profiles:getHistory(player) == 8
			and w.profiles:getHistory(player)[1].wave == 11
			and w.profiles:getHistory(player)[8].wave == 4
	)
	w.leave(player)
	run(3)
	return profileOf(id)
end

for build in BUILDS do
	if build == "new" then
		continue
	end
	scene("new, " .. build .. " for an evening, new again", function()
		local id = 700 + #build * 3 + string.byte(build, 2)
		local before = equipped(id)
		local w = world(build, OLD)
		local player = w.join(id)
		check("it loads there", ready(w, player) and not w.profiles:isDegraded(player))
		w.profiles:addScrip(player, 50)
		w.profiles:addDollars(player, 500)
		-- Long enough for several saves, and for the spare to be written there.
		run(100)
		w.leave(player)
		run(3)
		local between = profileOf(id)
		check(
			build .. " has dropped them",
			between.looks == nil and between.badges == nil and between.history == nil
		)
		local asked = store.byKey["smith_" .. id] or 0
		local back = world("new", LOOKS)
		local again = back.join(id)
		check("it loads here", ready(back, again) and not back.profiles:isDegraded(again))
		local reads = (store.byKey["smith_" .. id] or 0) - asked
		check("with no more requests than before", reads == (if between.smith == nil then 1 else 0), reads)
		back.leave(again)
		run(3)
		local after = profileOf(id)
		equal("looks", after.looks, before.looks)
		equal("badges", after.badges, before.badges)
		equal("history", after.history, before.history)
		check(
			"what was earned there is kept",
			after.scrip == before.scrip + 50 and after.dollars == before.dollars + 500,
			after.scrip - before.scrip
		)
	end)

	scene("taken off here after an evening on " .. build .. ": it stays off", function()
		local id = 800 + string.byte(build, 2)
		-- Only something earned is worn, so once it is off there is nothing of all this left.
		local w = world("new", LOOKS)
		local player = w.join(id)
		ready(w, player)
		w.profiles:wearLook(player, "Card", "CardAlpha")
		w.leave(player)
		run(3)
		check("the spare has it", spareOf(id).smith.guns.Keepsakes.looks.worn.Card == "CardAlpha")
		w = world("new", LOOKS)
		player = w.join(id)
		ready(w, player)
		check("worn", w.profiles:getWorn(player).Card == "CardAlpha")
		w.profiles:wearLook(player, "Card", "")
		w.leave(player)
		run(3)
		check("nothing is left of it", profileOf(id).looks == nil)
		w = world(build, OLD)
		player = w.join(id)
		ready(w, player)
		run(70)
		w.leave(player)
		run(3)
		w = world("new", LOOKS)
		player = w.join(id)
		ready(w, player)
		check(
			"still off",
			w.profiles:getWorn(player).Card == nil and player:GetAttribute("FL_WornCard") == ""
		)
		w.leave(player)
		run(3)
	end)
end

scene("a spare that is older than the profile", function()
	local before = equipped(901)
	-- The profile has moved on, and the last writes of the spare did not get through.
	local spare = spareOf(901)
	spare.at -= 1000
	spare.smith.guns.Keepsakes = {
		looks = {
			owned = { CardLicensePlate = true },
			worn = { Card = "CardLicensePlate", Badges = "FirstLight" },
		},
		badges = { AllAlone = true },
	}
	data["FL_Profiles_v1/smith_901"] = jsonencode(spare)
	local w = world("new", LOOKS)
	local player = w.join(901)
	ready(w, player)
	check(
		"the profile is believed",
		w.profiles:getWorn(player).Card == "CardNeon"
			and not w.profiles:getLooks(player).owned.CardLicensePlate
			and not w.profiles:getBadges(player).AllAlone
	)
	w.leave(player)
	run(3)
	equal("and is as it was", profileOf(901).looks, before.looks)
	-- Even with its bench gone, as long as it has any of the three itself.
	local record = profileOf(901)
	record.smith, record.badges = nil, nil
	putProfile(901, record)
	data["FL_Profiles_v1/smith_901"] = jsonencode(spare)
	w = world("new", LOOKS)
	player = w.join(901)
	ready(w, player)
	check(
		"nothing out of the old spare",
		w.profiles:getWorn(player).Card == "CardNeon"
			and not w.profiles:getBadges(player).AllAlone
			and not w.profiles:getLooks(player).owned.CardLicensePlate
	)
	w.leave(player)
	run(3)
end)

scene("an old spare without any of it still gives the bench back", function()
	local before = rich(FIRST, 902)
	local record = profileOf(902)
	record.smith = nil
	putProfile(902, record)
	local w = world("new", LOOKS)
	local player = w.join(902)
	check("loads", ready(w, player) and not w.profiles:isDegraded(player))
	w.leave(player)
	run(3)
	equal("the bench is back, and paid for once", without(profileOf(902)), without(before))
end)

-- ── 8. a later build ────────────────────────────────────────────────────────

scene("a profile of a later build: what is unknown here is carried along", function()
	equipped(951)
	local record = profileOf(951)
	local function later(looks: any)
		looks.owned.CardHologram = true
		looks.owned.LightLantern = true
		looks.worn.Card = "CardHologram"
		looks.worn.Light = "LightLantern"
		looks.worn.Badges = "BigGame,NightOwl"
	end
	later(record.looks)
	later(record.smith.guns.Keepsakes.looks)
	record.badges.NightOwl = true
	record.smith.guns.Keepsakes.badges.NightOwl = true
	record.smith.guns.Keepsakes.postcards = { tier = 4, paid = true }
	record.postcards = { tier = 4, paid = true }
	record.lock = nil
	putProfile(951, record)
	local w = world("new", LOOKS)
	local player = w.join(951)
	check("it loads", ready(w, player) and not w.profiles:isDegraded(player))
	local looks = w.profiles:getLooks(player)
	check(
		"nobody here is shown it",
		looks.owned.CardHologram == nil
			and looks.worn.Card == nil
			and (looks.worn :: any).Light == nil
			and w.profiles:getBadges(player).NightOwl == nil
	)
	check("and the badge that is known is worn", player:GetAttribute("FL_WornBadges") == "BigGame")
	w.profiles:earnBadge(player, "AllAlone")
	w.leave(player)
	run(3)
	local after = profileOf(951)
	check(
		"still owned",
		after.looks.owned.CardHologram
			and after.looks.owned.LightLantern
			and after.badges.NightOwl
			and after.badges.AllAlone
	)
	check(
		"still worn",
		after.looks.worn.Card == "CardHologram"
			and after.looks.worn.Light == "LightLantern"
			and after.looks.worn.Badges == "BigGame,NightOwl"
	)
	equal("and a whole field of that build", after.smith.guns.Keepsakes.postcards, { tier = 4, paid = true })
	-- An evening on 79z on top.
	local old = world(FIRST, OLD)
	local there = old.join(951)
	ready(old, there)
	run(40)
	old.leave(there)
	run(3)
	w = world("new", LOOKS)
	player = w.join(951)
	ready(w, player)
	w.profiles:wearLook(player, "Card", "CardNeon")
	w.leave(player)
	run(3)
	after = profileOf(951)
	check(
		"and through an older one",
		after.looks.owned.CardHologram
			and after.badges.NightOwl
			and after.looks.worn.Light == "LightLantern"
			and after.smith.guns.Keepsakes.postcards.tier == 4
	)
	check("what is put on here takes the place of it", after.looks.worn.Card == "CardNeon")
end)

-- ── 9. the owner ────────────────────────────────────────────────────────────

scene("the owner of the game has every look, and it is not written down", function()
	local w = world("new", LOOKS)
	local owner = w.config("GameConfig").Owners[1]
	local player = w.join(owner)
	ready(w, player)
	local count = 0
	for _ in w.profiles:getLooks(player).owned do
		count += 1
	end
	check("all of them", count == #w.config("LookConfig").List, count)
	check("nothing to buy", select(2, w.profiles:buyLook(player, "CardNeon")) == "owned")
	w.profiles:wearLook(player, "Card", "CardNeon")
	w.leave(player)
	run(3)
	check(
		"worn, and owned nowhere",
		profileOf(owner).looks.worn.Card == "CardNeon" and next(profileOf(owner).looks.owned) == nil
	)
	w = world("new", LOOKS)
	player = w.join(owner)
	ready(w, player)
	check("still worn", w.profiles:getWorn(player).Card == "CardNeon")
	w.leave(player)
	run(3)
	-- The same profile with somebody who is not: it was never theirs.
	putProfile(9999, profileOf(owner))
	player = w.join(9999)
	ready(w, player)
	check("and for nobody else", w.profiles:getWorn(player).Card == nil)
	w.leave(player)
	run(3)
	check(
		"and it is not kept as worn either",
		profileOf(9999).looks == nil and profileOf(9999).smith.guns.Keepsakes.looks == nil
	)
end)

-- ── 10. what cannot be stored ───────────────────────────────────────────────

scene("rows that make no sense never reach the store", function()
	local w = world("new", LOOKS)
	local player = w.join(1001)
	ready(w, player)
	local p = w.profiles
	check("no mode", not p:addHistory(player, { mode = "Chess", map = "Clinton" }))
	check("no map", not p:addHistory(player, { mode = "Classic", map = "" }))
	check("nothing", not p:addHistory(player, nil) and not p:addHistory(player, 5))
	check(
		"NaN and the endless",
		p:addHistory(player, {
			mode = "Versus",
			map = "Clinton",
			difficulty = "Hard",
			wave = 0 / 0,
			kills = math.huge,
			revives = -5,
			won = 1,
			when = math.huge,
		})
	)
	local row = p:getHistory(player)[1]
	check(
		"are numbers",
		row.wave == 0
			and row.kills > 0
			and row.kills < math.huge
			and row.revives == 0
			and row.won == false
			and row.difficulty == nil
			and row.when <= S.epoch + S.now
	)
	check("no profile, no error", not p:addHistory(w.join(1002), row) and #p:getHistory(player) == 1)
	w.leave(player)
	run(3)
	check("written", #profileOf(1001).history == 1 and profileOf(1001).lock == nil)
end)

scene("the switches off: nothing is answered, sent or worn", function()
	local before = equipped(1101)
	local w = world("new", LOOKS, function(made)
		-- The configs are frozen: the switch is turned in the source, as its owner would.
		for _, name in { "LookConfig", "BadgeConfig" } do
			local module = made.find("ReplicatedStorage/Shared/Config/" .. name)
			local source = readfile(TREE .. "/" .. module._path)
			local off, count = string.gsub(source, name .. "%.Enabled = true", name .. ".Enabled = false")
			assert(count == 1)
			I.rare(module).source = off
		end
	end)
	local player = w.join(1101)
	ready(w, player)
	check(
		"no attribute",
		player:GetAttribute("FL_WornCard") == nil and player:GetAttribute("FL_WornBadges") == nil
	)
	w.ask(player, "BuyLook", "CardMovieTicket")
	w.ask(player, "WearLook", "Card", "")
	run(1)
	check("no answer", #got(player, "PurchaseResult") == 0)
	local synced = last(player, "ProfileSynced")
	check(
		"nothing in the profile that is sent",
		next(synced.looks.owned) == nil and next(synced.looks.worn) == nil and next(synced.badges) == nil
	)
	check("no badge", not w.profiles:earnBadge(player, "AllAlone"))
	w.leave(player)
	run(3)
	local after = profileOf(1101)
	equal(
		"and what they have is kept for when it is on again",
		{ after.looks, after.badges, after.history },
		{ before.looks, before.badges, before.history }
	)
end)

scene(
	"the bench tried out in Studio: nothing that is bought or earned meanwhile is there afterwards",
	function()
		local before = equipped(1201)
		core.V.isStudio = true
		local w = world("new", LOOKS)
		local player = w.join(1201)
		ready(w, player)
		check("lent", w.profiles:lendBench(player, true, 1000, 5000))
		check("bought with lent money", w.profiles:buyLook(player, "CardStreetSign"))
		w.profiles:wearLook(player, "Card", "CardStreetSign")
		w.profiles:earnBadge(player, "AllAlone")
		w.profiles:addHistory(
			player,
			{ mode = "Classic", map = "Clinton", wave = 1, won = true, kills = 1, revives = 0, when = 1 }
		)
		S.task.spawn(function()
			w.profiles:flush(player)
		end)
		run(1)
		equal("not in what is saved meanwhile", profileOf(1201).looks, before.looks)
		check("and back", w.profiles:lendBench(player, false, 0, 0))
		run(1)
		check(
			"as it was",
			w.profiles:getWorn(player).Card == "CardNeon"
				and player:GetAttribute("FL_WornCard") == "CardNeon"
				and not w.profiles:getLooks(player).owned.CardStreetSign
				and not w.profiles:getBadges(player).AllAlone
		)
		w.leave(player)
		run(3)
		core.V.isStudio = false
		local after = profileOf(1201)
		equal("and saved as it was", without(after), without(before))
		equal(
			"all of it",
			{ after.looks, after.badges, after.history },
			{ before.looks, before.badges, before.history }
		)
	end
)

-- ── 11. the rounds ──────────────────────────────────────────────────────────

--[[ A server with the real StatsService and RoundBook, and a round, a match and a fight that do what they are told. ]]
local function arena(): any
	local a: any = {
		mode = "Classic",
		state = "Lobby",
		wave = 0,
		map = "Clinton",
		states = {},
		half = 0,
		sides = {},
		winner = nil,
		won = nil,
	}
	local signal
	local w = world(
		"new",
		{ "Economy/ProfileService", "Economy/RoundBook", "Round/StatsService" },
		function(made)
			local Signal = E.require(made.find("ReplicatedStorage/Shared/Util/Signal"))
			signal = Signal
			a.waveChanged, a.phaseChanged, a.roundEnded = Signal.new(), Signal.new(), Signal.new()
			a.died, a.stateChanged = Signal.new(), Signal.new()
			made.registry.register("RoundService", {
				waveChanged = a.waveChanged,
				phaseChanged = a.phaseChanged,
				roundEnded = a.roundEnded,
				getMode = function()
					return a.mode
				end,
				isRunning = function()
					return a.state == "Starting" or a.state == "InProgress"
				end,
				getWaveIndex = function()
					return a.wave
				end,
				getCampaignWave = function()
					return a.wave + 3
				end,
				getElapsed = function()
					return a.wave * 60
				end,
				lasted = 0,
			})
			made.registry.register("MapService", {
				getCurrentId = function()
					return a.map
				end,
			})
			made.registry.register("InfectedService", { died = a.died })
			made.registry.register("SurvivorService", {
				stateChanged = a.stateChanged,
				getState = function(_, player)
					return a.states[player] or "Spectating"
				end,
			})
			made.registry.register("VersusService", {
				isActive = function()
					return true
				end,
				getHalf = function()
					return a.half
				end,
				getSide = function(_, player)
					return a.sides[player]
				end,
				wonLastRound = function()
					return nil
				end,
				wonLastMatch = function(_, player)
					return a.winner ~= nil and a.sides[player] == a.winner
				end,
			})
			made.registry.register("EveryManService", {
				wonLastRound = function(_, player)
					return a.won == player
				end,
			})
		end
	)
	a.w = w
	local function publish(state: string)
		a.state = state
		w.workspace:SetAttribute("FL_Mode", a.mode)
		w.workspace:SetAttribute("FL_RoundState", state)
	end
	function a.body(player: any)
		a.states[player] = "Healthy"
		a.stateChanged:fire(player, "Healthy", "Spectating")
	end
	function a.begin(mode: string, players: { any }, map: string?)
		a.mode, a.map, a.wave = mode, map or "Clinton", 0
		a.state = "Starting"
		w.registry.find("StatsService"):reset()
		for _, player in players do
			player:SetAttribute("FL_LeftMatch", false)
			a.body(player)
		end
		publish("Starting")
		run(2)
	end
	function a.reach(wave: number)
		publish("InProgress")
		for index = a.wave + 1, wave do
			a.wave = index
			a.waveChanged:fire(index, {})
			run(1.2)
		end
	end
	function a.kill(player: any, count: number)
		for _ = 1, count do
			a.died:fire(nil, "Common", { attacker = player })
		end
	end
	function a.finish(outcome: string)
		publish(outcome)
		a.roundEnded:fire(outcome)
	end
	function a.home()
		a.wave = 0
		table.clear(a.states)
		publish("Lobby")
		run(1)
	end
	function a.leaveMatch(player: any)
		player:SetAttribute("FL_LeftMatch", true)
		a.states[player] = nil
		w.ask(player, "LeaveMatch")
	end
	function a.come(id: number): any
		local player = w.join(id)
		ready(w, player)
		return player
	end
	function a.rows(player: any): { any }
		return w.profiles:getHistory(player)
	end
	return a
end

scene("a round won: a row for everybody who was in it, and for nobody else", function()
	local a = arena()
	local one, two, reader = a.come(1301), a.come(1302), a.come(1303)
	a.w.workspace:SetAttribute("FL_Difficulty", "Hard")
	a.begin("Classic", { one, two })
	a.reach(4)
	a.kill(one, 30)
	a.kill(two, 12)
	local late = a.come(1304)
	a.body(late)
	a.reach(15)
	a.kill(late, 5)
	a.finish("Victory")
	local rows = a.rows(one)
	equal("the row", rows, {
		{
			mode = "Classic",
			map = "Clinton",
			difficulty = "Hard",
			wave = 15,
			won = true,
			kills = 30,
			revives = 0,
			when = rows[1] and rows[1].when,
		},
	})
	check("the second", a.rows(two)[1].kills == 12)
	check("who came late", a.rows(late)[1].kills == 5 and a.rows(late)[1].won)
	check("not who read the menu", #a.rows(reader) == 0)
	run(1)
	check("their screens have it", #last(one, "ProfileSynced").history == 1)
	a.leaveMatch(one)
	run(3)
	a.w.leave(one)
	a.home()
	run(3)
	check(
		"the poster's button and the way out write no second one",
		#profileOf(1301).history == 1 and profileOf(1301).history[1].won == true
	)
	-- And the next one is another.
	a.begin("Campaign", { two }, "Crossroads")
	a.reach(2)
	a.finish("TeamWipe")
	rows = a.rows(two)
	check(
		"the next round on top",
		#rows == 2
			and rows[1].mode == "Campaign"
			and rows[1].map == "Crossroads"
			and rows[1].won == false
			and rows[1].wave == 5
			and rows[1].kills == 0,
		jsonencode(rows)
	)
end)

for _, turned in { false, true } do
	scene(
		"leaving the server in the middle, the handlers "
			.. (if turned then "from the last" else "from the first"),
		function()
			local a = arena()
			local id = if turned then 1402 else 1401
			local one, two = a.come(id), a.come(id + 10)
			a.begin("Classic", { one, two })
			a.reach(3)
			a.kill(one, 9)
			a.w.leave(one, turned)
			run(3)
			local saved = profileOf(id)
			check(
				"written with the last save",
				saved.history
					and #saved.history == 1
					and saved.history[1].won == false
					and saved.history[1].kills == 9
					and saved.history[1].wave == 3,
				jsonencode(saved.history)
			)
			-- Back, and it is won after all.
			local back = a.come(id)
			check("they have it when they are back", #a.rows(back) == 1 and a.rows(back)[1].won == false)
			run(1)
			a.body(back)
			a.reach(6)
			a.kill(back, 4)
			a.finish("Victory")
			local rows = a.rows(back)
			check(
				"one row, and the real one",
				#rows == 1 and rows[1].won and rows[1].kills == 13 and rows[1].wave == 6,
				jsonencode(rows)
			)
		end
	)
end

scene("LEAVE MATCH, and only then the server; and one who leaves before anything began", function()
	local a = arena()
	local one, two, three = a.come(1501), a.come(1502), a.come(1503)
	a.begin("Classic", { one, two, three })
	a.leaveMatch(three)
	run(2)
	check("a prep is no round", #a.rows(three) == 0)
	a.reach(2)
	a.kill(one, 3)
	a.leaveMatch(one)
	a.leaveMatch(one)
	run(2)
	check("lost, at once", #a.rows(one) == 1 and a.rows(one)[1].won == false and a.rows(one)[1].kills == 3)
	a.reach(3)
	a.w.leave(one)
	run(3)
	check("as far as they were in it", #profileOf(1501).history == 1 and profileOf(1501).history[1].wave == 2)
	one = a.come(1501)
	a.finish("Victory")
	check("and not again at the end", #a.rows(one) == 1 and #a.rows(two) == 1 and #a.rows(three) == 0)
	a.home()
	a.begin("Classic", { two })
	a.finish("TeamWipe")
	check("a round that ends before its first wave is none", #a.rows(two) == 1)
end)

scene("back while the old session is still being written, and the round over before that", function()
	local a = arena()
	local one, two = a.come(1601), a.come(1602)
	a.begin("Classic", { one, two })
	a.reach(2)
	a.kill(one, 7)
	store.delay = 4
	-- Roblox has the new one before the old one is out.
	local back = a.w.join(1601)
	run(0.5)
	a.w.leave(one)
	a.body(back)
	run(1.5)
	a.reach(3)
	a.finish("Victory")
	check("not here yet", not a.w.profiles:isReady(back))
	ready(a.w, back, 40)
	run(1)
	local rows = a.rows(back)
	check(
		"the row comes when the profile does",
		#rows == 1 and rows[1].won and rows[1].kills == 7,
		jsonencode(rows)
	)
end)

scene("a Versus match is one row", function()
	local a = arena()
	local one, two, three, four = a.come(1701), a.come(1702), a.come(1703), a.come(1704)
	a.sides = { [one] = "A", [two] = "B", [three] = "A", [four] = "B" }
	a.half = 0
	a.begin("Versus", { one, three })
	a.half = 1
	a.reach(5)
	a.kill(one, 20)
	a.finish("TeamWipe")
	run(2)
	check("nothing at half time", #a.rows(one) == 0 and #a.rows(two) == 0)
	-- One goes home in between.
	a.leaveMatch(four)
	a.sides[four] = nil
	run(1)
	check(
		"who goes then has lost it",
		#a.rows(four) == 1
			and a.rows(four)[1].won == false
			and a.rows(four)[1].wave == 5
			and a.rows(four)[1].difficulty == nil
	)
	a.begin("Versus", { two })
	a.half = 2
	a.reach(3)
	a.kill(two, 8)
	a.kill(one, 1)
	a.half, a.winner = 0, "B"
	a.finish("TeamWipe")
	local rows = a.rows(one)
	check(
		"one row for both halves",
		#rows == 1 and rows[1].kills == 21 and rows[1].wave == 5 and rows[1].won == false,
		jsonencode(rows)
	)
	check(
		"the infected of the first half won it",
		#a.rows(two) == 1
			and a.rows(two)[1].won == true
			and a.rows(two)[1].kills == 8
			and a.rows(two)[1].wave == 5
	)
	check("and nothing more for who had gone", #a.rows(four) == 1)
	a.home()
	-- Another match, whose second half never comes: the server goes on to Classic.
	a.begin("Versus", { one, two })
	a.half = 1
	a.reach(1)
	a.finish("TeamWipe")
	a.half = 0
	a.home()
	a.begin("Classic", { one })
	a.sides = {}
	check("still nothing", #a.rows(one) == 1)
	a.reach(1)
	check(
		"half a match is one that was not won",
		#a.rows(one) == 2
			and a.rows(one)[1].mode == "Versus"
			and a.rows(one)[1].won == false
			and #a.rows(two) == 2
	)
	a.finish("Victory")
	check(
		"and the round after it is its own",
		#a.rows(one) == 3 and a.rows(one)[1].mode == "Classic" and a.rows(one)[1].won and #a.rows(two) == 2
	)
end)

scene("EVERY MAN FOR THEMSELVES: one has won", function()
	local a = arena()
	local one, two = a.come(1801), a.come(1802)
	a.begin("EveryMan", { one, two })
	a.reach(4)
	a.won = two
	a.finish("Victory")
	check(
		"and the other has not",
		a.rows(one)[1].won == false
			and a.rows(two)[1].won == true
			and a.rows(two)[1].difficulty == nil
			and a.rows(two)[1].wave == 4
	)
end)

-- ── the end ─────────────────────────────────────────────────────────────────

for _, warning in E.warnings do
	print("  warned x" .. warning.count .. ": " .. warning.message)
end
print(string.format("%d right, %d wrong, %d errors", passed, failed, #S.errors))
exit(if failed == 0 and #S.errors == 0 then 0 else 1)
