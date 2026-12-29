--[[
	badges_rules — every badge by its sentence, one step before it and there, faster and closer than a whole server
	can: Economy/BadgeService, RobloxBadges, ProfileService, StatsService, LeaderboardService and ProgressionService as
	they are, on the core of the test engine, with a stand-in for the round, the bodies and Roblox's stores.

	    luaurun tests/badges_rules.luau <tree> [part of a name]

	Whole servers with the same badges are tests/rig/scenarios/badges_*.luau.
]]
local rig = ARGS[1] .. "/tests/rig"
if not readfile(rig .. "/core/init.luau") then
	rig = assert(string.match(debug.info(1, "s"), "^=?(.*)/badges_rules%.luau$"), "no tests/rig") .. "/rig"
end
local core = loadchunk(readfile(rig .. "/core/init.luau"), "=core")()(rig)
local T, A, S, I, P, E = core.T, core.A, core.S, core.I, core.P, core.E
local V = core.V
local tree = ARGS[1]

local failed, passed = 0, 0
local function check(what, ok, extra)
	if ok then
		passed += 1
	else
		failed += 1
		print("  FAILED: " .. what .. (if extra ~= nil then "   " .. tostring(extra) else ""))
	end
end

-- Roblox, as far as it is needed.
local disk = {} -- store -> key -> value
local down = false
local badges = { has = {}, asked = 0, awarded = {}, fail = false, no = {}, log = {} }
local function clone(value)
	return if value == nil then nil else jsondecode(jsonencode(value))
end
A.define("DataStoreService", {
	GetDataStore = function(_, name)
		local store = I.make("DataStore")
		I.rare(store).name = name
		return store
	end,
	GetOrderedDataStore = function(_, name)
		local store = I.make("OrderedDataStore")
		I.rare(store).name = name
		return store
	end,
})
for _, class in { "GlobalDataStore", "DataStore", "OrderedDataStore" } do
	pcall(A.define, class, {
		UpdateAsync = function(self, key, fn)
			S.sleep(0.1)
			if down then
				error("the store is down", 0)
			end
			local name = I.rare(self).name
			disk[name] = disk[name] or {}
			local new = fn(clone(disk[name][key]))
			if new ~= nil then
				disk[name][key] = clone(new)
			end
			return new
		end,
		SetAsync = function(self, key, value)
			S.sleep(0.05)
			local name = I.rare(self).name
			disk[name] = disk[name] or {}
			disk[name][key] = value
		end,
		GetAsync = function(self, key)
			S.sleep(0.05)
			return clone((disk[I.rare(self).name] or {})[key])
		end,
	})
end
A.define("BadgeService", {
	UserHasBadgeAsync = function(_, userId, id)
		badges.asked += 1
		S.sleep(0.2)
		if badges.fail then
			error("HTTP 429", 0)
		end
		return badges.has[userId .. ":" .. id] == true
	end,
	AwardBadgeAsync = function(_, userId, id)
		S.sleep(0.2)
		if badges.fail then
			error("HTTP 429", 0)
		end
		if badges.no[id] then
			return false
		end
		table.insert(badges.log, { userId = userId, id = id, at = S.now })
		badges.has[userId .. ":" .. id] = true
		return true
	end,
})
local players = {}
A.define("Players", {
	GetPlayers = function()
		return table.clone(players)
	end,
})

local sent = {} -- everything the server fired at a client
A.define("RemoteEvent", {
	FireClient = function(self, player, ...)
		table.insert(sent, { name = self.Name, to = player, args = { ... } })
	end,
	FireAllClients = function(self, ...)
		table.insert(sent, { name = self.Name, args = { ... } })
	end,
})
pcall(A.define, "UnreliableRemoteEvent", {
	FireClient = function() end,
	FireAllClients = function() end,
})
A.define("DataModel", { BindToClose = function() end })
A.define("ServiceProvider", {
	GetService = function(self, name)
		return I.findChild(self, name) or I.make(name, self)
	end,
})
pcall(A.define, "TextService", {})

local world -- one server
local function server(options)
	options = options or {}
	S.reset()
	table.clear(sent)
	table.clear(players)
	E.clear()
	V.isStudio = options.studio == true
	V.isServer = true
	local game = I.newGame()
	local workspace = I.make("Workspace", game)
	E.root = tree
	P.mount(tree, function(name)
		return I.findChild(game, name) or I.make(name, game)
	end, { ReplicatedStorage = true, ServerScriptService = true })
	E.globals(game, workspace, {})
	-- The folder of remotes is made by the server's own manifest.
	local rs = I.findChild(game, "ReplicatedStorage")
	local Shared = I.findChild(rs, "Shared")
	local sss = I.findChild(game, "ServerScriptService")
	world = { game = game, workspace = workspace, services = {}, rs = rs }
	local function find(root, path)
		local at = root
		for part in string.gmatch(path, "[^/]+") do
			at = assert(I.findChild(at, part), path .. " at " .. part)
		end
		return at
	end
	local base = I.findChild(sss, "Server") or sss:GetChildren()[1]
	local ready = false
	S.task.spawn(function()
		local need = function(path)
			return E.require(find(Shared, path))
		end
		world.need = need
		local Registry = need("Util/Registry")
		local Signal = need("Util/Signal")
		local Attributes = need("Net/Attributes")
		local Enums = need("Enums")
		world.Registry, world.Attributes, world.Enums = Registry, Attributes, Enums
		world.Remotes = need("Net/Remotes")
		world.Badge = need("Config/BadgeConfig")
		local GA, PA = Attributes.Game, Attributes.Player
		world.GA, world.PA = GA, PA

		-- The stand-ins.
		local round =
			{ waveChanged = Signal.new(), phaseChanged = Signal.new(), roundEnded = Signal.new(), on = false }
		local begun = nil
		function round:isRunning()
			return self.on
		end
		function round:getElapsed()
			begun = if self.on then begun or os.clock() else nil
			return if begun then os.clock() - begun else 0
		end
		-- (The wave of a Campaign is no badge's business, and the record wants a number.)
		function round:getCampaignWave()
			return 0
		end
		function round:getMode()
			return workspace:GetAttribute(GA.Mode)
		end
		function round:getState()
			return workspace:GetAttribute(GA.RoundState)
		end
		local bodies = {
			stateChanged = Signal.new(),
			damaged = Signal.new(),
			died = Signal.new(),
			saved = Signal.new(),
			healedOther = Signal.new(),
			state = {},
		}
		function bodies:getState(player)
			return self.state[player] or "Spectating"
		end
		function bodies:isAlive(player)
			local at = self:getState(player)
			return at ~= "Dead" and at ~= "Spectating"
		end
		function bodies:getAliveSurvivors()
			local list = {}
			for _, player in players do
				if self:isAlive(player) then
					table.insert(list, player)
				end
			end
			return list
		end
		function bodies:put(player, state)
			local old = self:getState(player)
			self.state[player] = state
			player:SetAttribute(PA.State, state)
			if old ~= state then
				self.stateChanged:fire(player, state, old)
			end
		end
		local infected = { died = Signal.new() }
		local versus = { won = {} }
		function versus:wonLastRound(player)
			return self.won[player]
		end
		local rivals = {}
		function rivals:wonLastRound(player)
			return self.winner == player
		end
		local campaign = { escaped = {}, fallen = {} }
		function campaign:hasEscaped(player)
			return self.escaped[player] == true
		end
		function campaign:getVerdict()
			return if workspace:GetAttribute(GA.Mode) == "Campaign"
				then { fallen = self.fallen, escaped = {} }
				else nil
		end
		local maps = { id = "Clinton" }
		function maps:getCurrentId()
			return self.id
		end
		local tests = { god = false }
		function tests.isGod()
			return tests.god
		end
		function tests.isCalm()
			return false
		end
		world.round, world.bodies, world.infected = round, bodies, infected
		world.versus, world.rivals, world.campaign, world.maps, world.tests =
			versus, rivals, campaign, maps, tests
		for name, service in
			{
				RoundService = round,
				SurvivorService = bodies,
				InfectedService = infected,
				VersusService = versus,
				EveryManService = rivals,
				CampaignService = campaign,
				MapService = maps,
				TestSwitches = tests,
			}
		do
			Registry.register(name, service)
		end
		workspace:SetAttribute(GA.Mode, "Classic")
		workspace:SetAttribute(GA.RoundState, Enums.RoundState.Lobby)
		workspace:SetAttribute(GA.Difficulty, "Medium")

		local list = {}
		for _, path in
			{
				"Economy/ProfileService",
				"Economy/ProgressionService",
				"Economy/LeaderboardService",
				"Round/StatsService",
				"Economy/BadgeService",
			}
		do
			table.insert(list, E.require(find(base, path)))
		end
		for _, service in list do
			if service.init then
				service:init()
			end
		end
		for _, service in list do
			if service.start then
				service:start()
			end
		end
		world.badges = Registry.get("BadgeService")
		world.profiles = Registry.get("ProfileService")
		world.stats = Registry.get("StatsService")
		ready = true
	end)
	for _ = 1, 200 do
		S.step()
		if ready then
			break
		end
	end
	assert(
		ready,
		"the server did not start: "
			.. (S.errors[1] and S.errors[1].message .. "\n" .. tostring(S.errors[1].trace) or "?")
	)
	return world
end

local function run(seconds)
	for _ = 1, math.ceil(seconds * S.hz) do
		S.step()
	end
end

local function join(id, name)
	local Players = I.findChild(world.game, "Players") or I.make("Players", world.game)
	local player = I.make("Player")
	I.put(player, "UserId", id)
	I.put(player, "Name", name or ("P" .. id))
	I.put(player, "Parent", Players)
	table.insert(players, player)
	I.raise(Players, "PlayerAdded", player)
	return player
end
local function leave(player)
	local Players = I.findChild(world.game, "Players")
	table.remove(players, table.find(players, player))
	I.raise(Players, "PlayerRemoving", player)
	world.bodies.state[player] = nil
	player:Destroy()
end

-- What this player has been told about, message by message.
local function told(player)
	local list = {}
	for _, entry in sent do
		if entry.name == "BadgeEarned" and entry.to == player then
			table.insert(list, entry.args[1])
		end
	end
	return list
end
local function toldIds(player)
	local ids = {}
	for _, message in told(player) do
		for _, id in message.ids do
			table.insert(ids, id)
		end
	end
	return table.concat(ids, " ")
end
local function has(player, id)
	return world.profiles:getBadges(player)[id] == true
end
local function count(player)
	local n = 0
	for _ in world.profiles:getBadges(player) do
		n += 1
	end
	return n
end

-- A round, as RoundService runs one: bodies first, the attribute, the first wave.
local function begin(mode, hardness, who, waves)
	local GA, R = world.GA, world.Enums.RoundState
	world.round.on = true
	world.workspace:SetAttribute(GA.Mode, mode)
	world.workspace:SetAttribute(GA.Difficulty, hardness or "Medium")
	world.stats:reset()
	for _, player in who do
		world.bodies:put(player, "Healthy")
	end
	world.workspace:SetAttribute(GA.RoundState, R.Starting)
	run(0.2)
	world.workspace:SetAttribute(GA.RoundState, R.InProgress)
	for wave = 1, waves or 1 do
		world.workspace:SetAttribute(GA.WaveIndex, wave)
		world.round.waveChanged:fire(wave, {})
		run(0.2)
	end
end
local function finish(outcome)
	world.round.on = false
	world.workspace:SetAttribute(world.GA.RoundState, outcome)
	world.round.roundEnded:fire(outcome)
	run(1)
	world.workspace:SetAttribute(world.GA.RoundState, world.Enums.RoundState.Lobby)
	run(0.3)
end
local function kill(player, kind, weaponId)
	world.infected.died:fire(
		nil,
		kind or "Common",
		{ attacker = player, weaponId = weaponId, region = "Torso" }
	)
end

-- The number of errors in the game's own code is looked at after every part.
local function clean(what)
	check(
		what .. ": no error",
		#S.errors == 0,
		S.errors[1] and S.errors[1].message .. "\n" .. tostring(S.errors[1].trace)
	)
end

local only = ARGS[2]
local function part(name, fn)
	if only and not string.find(name, only, 1, true) then
		return
	end
	table.clear(disk)
	badges.has, badges.log, badges.fail, badges.no, badges.asked = {}, {}, false, {}, 0
	down = false
	local before = failed
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then
		failed += 1
		print("  BROKE: " .. tostring(err))
	end
	clean(name)
	print((if failed == before then "ok      " else "NOT OK  ") .. name)
end

local h = {
	T = T,
	A = A,
	S = S,
	I = I,
	E = E,
	V = V,
	disk = disk,
	badges = badges,
	sent = sent,
	players = players,
	check = check,
	server = server,
	run = run,
	join = join,
	leave = leave,
	told = told,
	toldIds = toldIds,
	has = has,
	count = count,
	begin = begin,
	finish = finish,
	kill = kill,
	part = part,
	world = function()
		return world
	end,
	setDown = function(on)
		down = on
	end,
	done = function()
		print(string.format("%d checks hold, %d do not", passed, failed))
		exit(if failed > 0 then 1 else 0)
	end,
}
local WIN, WIPE = "Victory", "TeamWipe"

h.part("alpha: a new player", function()
	local w = h.server()
	local p = join(101)
	run(3)
	check("alpha", toldIds(p) == "AlphaSurvivor", toldIds(p))
	check("told like any other", h.told(p)[1].before == false)
	check("one badge", h.count(p) == 1)
	-- And once: the same player on another evening.
	h.leave(p)
	run(3)
	local again = join(101)
	run(3)
	check("kept", has(again, "AlphaSurvivor"))
	check("not told again", #h.told(again) == 0)
end)

h.part("first night: the end of a round, won or lost, and in it", function()
	local w = h.server()
	local a, b, c, d = join(1), join(2), join(3), join(4)
	run(3)
	begin("Classic", "Medium", { a, b, d })
	check("not while it runs", not has(a, "FirstNight"))
	-- b walks out, c has only watched the menu, d is dead at the end
	b:SetAttribute(w.PA.LeftMatch, true)
	w.bodies:put(d, "Dead")
	finish(WIPE)
	check("there to the end", has(a, "FirstNight"))
	check("dead, and there", has(d, "FirstNight"))
	check("walked out", not has(b, "FirstNight"))
	check("in the menu", not has(c, "FirstNight"))
	check("a wipe is no win", not has(a, "FirstLight"))
	local before = #h.told(a)
	begin("Classic", "Medium", { a })
	finish(WIPE)
	check("once", #h.told(a) == before)
	begin("Versus", "Medium", { c })
	w.versus.won[c] = false
	finish(WIPE)
	check("Versus counts", has(c, "FirstNight"))
	check("and that was no win", not has(c, "FirstLight"))
	local e = join(5)
	run(3)
	begin("EveryMan", "Medium", { e })
	finish(WIN)
	check("EVERY MAN does not", not has(e, "FirstNight"))
	check("and whoever has not won it has nothing", h.count(e) == 1, toldIds(e))
	local f = join(6)
	run(3)
	begin("Campaign", "Medium", { f })
	finish(WIPE)
	check("Campaign counts", has(f, "FirstNight"))
end)

h.part("first light, and who has won", function()
	local w = h.server()
	local a, b = join(1), join(2)
	run(3)
	begin("Classic", "Medium", { a, b })
	finish(WIN)
	check("won", has(a, "FirstLight") and has(b, "FirstLight"))
	local c, d = join(3), join(4)
	run(3)
	begin("Versus", "Medium", { c, d })
	w.versus.won = { [c] = true, [d] = false }
	finish(WIPE)
	check("Versus: the half that won", has(c, "FirstLight"))
	check("Versus: the half that lost", not has(d, "FirstLight"))
	check("one message for one moment", #h.told(c) == 2, #h.told(c))
	check("in the page's order", h.told(c)[2].ids[1] == "FirstNight" and h.told(c)[2].ids[2] == "FirstLight")
end)

h.part("last one standing", function()
	local w = h.server()
	local a, b = join(1), join(2)
	run(3)
	begin("EveryMan", "Medium", { a, b })
	w.rivals.winner = a
	finish(WIN)
	check("the winner", has(a, "LastOneStanding"))
	check("who has won a round", has(a, "FirstLight"))
	check("nobody else", not has(b, "LastOneStanding") and not has(b, "FirstLight"))
	check("and it is no round of three modes", not has(a, "FirstNight"))
	check("nor alone", not has(a, "AllAlone"))
end)

h.part("all alone", function()
	local w = h.server()
	local a, b = join(1), join(2)
	run(3)
	begin("Classic", "Medium", { a }) -- b sits in the menu
	finish(WIPE)
	check("lost alone", not has(a, "AllAlone"))
	-- Somebody comes in the middle and goes again.
	begin("Classic", "Medium", { a })
	w.bodies:put(b, "Healthy")
	run(0.5)
	w.bodies:put(b, "Spectating")
	w.round.waveChanged:fire(2, {})
	run(0.5)
	finish(WIN)
	check("somebody was there for a while", not has(a, "AllAlone"))
	-- And the one who was left over when the first had gone.
	begin("Classic", "Medium", { a })
	w.bodies:put(b, "Healthy")
	w.bodies:put(a, "Spectating")
	a:SetAttribute(w.PA.LeftMatch, true)
	finish(WIN)
	check("left over is not alone", not has(b, "AllAlone"))
	a:SetAttribute(w.PA.LeftMatch, nil)
	w.bodies:put(b, "Spectating")
	-- Somebody only watches, dead from another round: nobody else in it.
	begin("Classic", "Medium", { a })
	finish(WIN)
	check("alone", has(a, "AllAlone"))
	-- Whoever is still on their feet from the last round is no change of state.
	local c = join(3)
	run(3)
	w.bodies:put(a, "Spectating")
	w.bodies.state[b] = "Healthy"
	begin("Classic", "Medium", { c })
	finish(WIN)
	check("still standing from the last one", not has(c, "AllAlone"))
	w.bodies.state[b] = "Spectating"
	begin("Campaign", "Medium", { c })
	finish(WIN)
	check("in Campaign too", has(c, "AllAlone"))
end)

h.part("survived hard, survived devil", function()
	local w = h.server()
	local a, b, c, d = join(1), join(2), join(3), join(4)
	run(3)
	begin("Classic", "Hard", { a, b, c, d })
	w.bodies:put(b, "Dead")
	w.bodies:put(c, "Incapacitated")
	d:SetAttribute(w.PA.LeftMatch, true)
	finish(WIN)
	check("alive", has(a, "SurvivedHard"))
	check("dead", not has(b, "SurvivedHard") and has(b, "FirstLight"))
	check("down is alive", has(c, "SurvivedHard"))
	check("walked out", not has(d, "SurvivedHard"))
	check("HARD is not DEVIL", not has(a, "SurvivedDevil"))
	begin("Classic", "Devil", { a, b })
	finish(WIPE)
	check("lost", not has(a, "SurvivedDevil"))
	-- What it was at the start counts, and a round that is not the same at its end is none.
	begin("Classic", "Medium", { a, b })
	w.workspace:SetAttribute(w.GA.Difficulty, "Devil")
	finish(WIN)
	check("turned to DEVIL at the end", not has(a, "SurvivedDevil"))
	begin("Classic", "Devil", { a, b })
	w.workspace:SetAttribute(w.GA.Difficulty, "Easy")
	finish(WIN)
	check("turned to EASY at the end", not has(a, "SurvivedDevil"))
	-- Between rounds the attribute stays, and Versus is always MEDIUM.
	begin("Versus", "Devil", { a, b })
	w.versus.won = { [a] = true, [b] = true }
	finish(WIN)
	w.versus.won = {}
	check("not in Versus", not has(a, "SurvivedDevil"))
	begin("Campaign", "Devil", { a, b })
	w.campaign.fallen = { b.Name }
	w.campaign.escaped = { [a] = true, [b] = true }
	finish(WIN)
	check("Campaign, alive", has(a, "SurvivedDevil"))
	check("Campaign, stood up again for the film", not has(b, "SurvivedDevil"))
end)

h.part("survived: nothing with a test switch on", function()
	local w = h.server({ studio = true })
	local a = join(1)
	run(3)
	begin("Classic", "Devil", { a })
	w.tests.god = true
	finish(WIN)
	check("God", not has(a, "SurvivedDevil") and has(a, "FirstLight"))
	w.tests.god = false
	begin("Classic", "Devil", { a })
	finish(WIN)
	check("without", has(a, "SurvivedDevil"))
end)

h.part("a lent profile earns nothing", function()
	local w = h.server({ studio = true })
	local a = join(1)
	run(3)
	w.profiles:lendBench(a, true, 60000, 5000)
	begin("Classic", "Devil", { a })
	w.badges:earn(a, "FoundWally")
	finish(WIN)
	check("only what was there", h.count(a) == 1, toldIds(a))
	w.profiles:lendBench(a, false, 0, 0)
	run(2)
	check("and what was done on it is not in the record", h.count(a) == 1, toldIds(a))
end)

h.part("the four escapes", function()
	local w = h.server()
	for index, map in { "Zombieville", "Clinton", "Crossroads", "Backrooms" } do
		local a, b = join(index * 10), join(index * 10 + 1)
		run(3)
		w.maps.id = map
		begin("Campaign", "Medium", { a, b })
		w.campaign.escaped = { [a] = true }
		finish(WIN)
		check(map, has(a, "Escaped" .. map))
		check(map .. ": not on the helicopter", not has(b, "Escaped" .. map))
		local others = 0
		for _, other in { "Zombieville", "Clinton", "Crossroads", "Backrooms" } do
			others += if has(a, "Escaped" .. other) then 1 else 0
		end
		check(map .. ": and no other", others == 1)
		w.campaign.escaped = {}
		h.leave(a)
		h.leave(b)
		run(1)
	end
	local c = join(99)
	run(3)
	w.maps.id = "Clinton"
	begin("Classic", "Medium", { c })
	w.campaign.escaped = { [c] = true }
	finish(WIN)
	check("a win in Classic is no escape", not has(c, "EscapedClinton"))
	begin("Campaign", "Medium", { c })
	finish(WIPE)
	check("a lost Campaign neither", not has(c, "EscapedClinton"))
end)

h.part("lifeline: the 25th there and then", function()
	local w = h.server()
	local a, b = join(1), join(2)
	run(3)
	w.profiles:recordLifetime(a, { revives = 20 })
	run(1)
	begin("Classic", "Medium", { a, b })
	for _ = 1, 4 do
		w.bodies.saved:fire(a, b, "Revive")
	end
	run(1)
	check("24", not has(a, "Lifeline"))
	-- A special shoved off somebody is no getting up.
	w.bodies.saved:fire(a, b, "Free")
	run(1)
	check("a rescue is not it", not has(a, "Lifeline"))
	finish(WIPE)
	check("24 written down, and not counted twice", not has(a, "Lifeline"), w.profiles:getLifetime(a).revives)
	begin("Classic", "Medium", { a, b })
	run(1)
	check("nor as the next one begins", not has(a, "Lifeline"))
	w.bodies.saved:fire(a, b, "Revive")
	run(1)
	check("25", has(a, "Lifeline"))
	check("while the round runs", w.round.on)
end)

h.part("close work: 500 with a blade or a club", function()
	local w = h.server()
	local a = join(1)
	run(3)
	w.profiles:recordWeapons(a, { FireAxe = 300, Machete = 195, AKM = 4000 })
	run(1)
	local melee = w.profiles:getRecord(a).meleeKills
	check("the two are blades", melee == 495, melee)
	check("495", not has(a, "CloseWork"))
	begin("Classic", "Medium", { a })
	for _ = 1, 4 do
		h.kill(a, "Common", "FireAxe")
	end
	h.kill(a, "Common", "AKM")
	run(1)
	check("499", not has(a, "CloseWork"))
	h.kill(a, "Common", "Machete")
	run(1)
	check("500", has(a, "CloseWork"))
end)

h.part("close work in EVERY MAN leaves no mark", function()
	local w = h.server()
	local a = join(1)
	run(3)
	w.profiles:recordWeapons(a, { FireAxe = 499 })
	begin("EveryMan", "Medium", { a })
	h.kill(a, "Common", "FireAxe")
	run(1)
	check("not counted there, as for the title", not has(a, "CloseWork"))
	finish(WIN)
	begin("Classic", "Medium", { a })
	run(1)
	check("and the last round's row is gone", not has(a, "CloseWork"))
	h.kill(a, "Common", "FireAxe")
	run(1)
	check("500", has(a, "CloseWork"))
end)

h.part("big game: 10 bosses", function()
	local w = h.server()
	local a, b = join(1), join(2)
	run(3)
	w.profiles:recordLifetime(a, { bossKills = 8 })
	begin("Classic", "Medium", { a, b })
	h.kill(a, "Tank", "AKM")
	h.kill(b, "Tank", "AKM")
	h.kill(a, "Hunter", "AKM")
	run(1)
	check("9, and a Hunter is none", not has(a, "BigGame"))
	h.kill(a, "Tank", "AKM")
	run(1)
	check("10", has(a, "BigGame"))
	check("whoever brought it down", not has(b, "BigGame"))
end)

h.part("my own gun: all three on one", function()
	local w = h.server()
	local a = join(1)
	run(3)
	local smith = w.need("Config/GunsmithConfig")
	local profile = w.profiles:get(a)
	local guns = {}
	for id in smith.Guns do
		table.insert(guns, id)
	end
	table.sort(guns)
	local paint, charm = next(smith.Paints), next(smith.Charms)
	for _, id in { guns[1], guns[2] } do
		profile.smith.guns[id] = { xp = smith.xpFor(smith.MaxLevel) }
	end
	w.profiles:grantOnBench(a, paint)
	w.profiles:grantOnBench(a, charm)
	w.profiles:setGunName(a, guns[1], "BETSY", "BETSY")
	run(1)
	check("a name", not has(a, "MyOwnGun"))
	check("painted", w.profiles:setBuild(a, guns[1], { paint = paint }))
	run(1)
	check("a name and a paint", not has(a, "MyOwnGun"))
	w.profiles:setBuild(a, guns[2], { charm = charm })
	run(1)
	check("the charm is on another gun", not has(a, "MyOwnGun"))
	w.profiles:setBuild(a, guns[1], { paint = paint, charm = charm })
	w.profiles:setGunName(a, guns[1], "", "")
	run(1)
	check("the name has gone", not has(a, "MyOwnGun"))
	w.profiles:setGunName(a, guns[1], "BETSY", "BETSY")
	run(1)
	check("all three", has(a, "MyOwnGun"))
end)

h.part("seven nights: a week's three orders", function()
	local w = h.server()
	local a = join(1)
	run(3)
	begin("Classic", "Medium", { a })
	local config = w.need("Config/ProgressionConfig")
	local _, week = w.profiles:getWeekly(a)
	local orders = config.questsForWeek(week)
	check("three", #orders == 3)
	local profile = w.profiles:get(a)
	profile.weekly[orders[1].id] = orders[1].target
	profile.weekly[orders[2].id] = orders[2].target
	profile.weekly[orders[3].id] = 0
	w.profiles:recordLifetime(a, { kills = 1 })
	run(1)
	check("two of them", not has(a, "SevenNights"))
	profile.weekly[orders[3].id] = orders[3].target - 1
	local row = w.stats:get(a)
	row[orders[3].stat] = (row[orders[3].stat] or 0) + 1
	w.campaign.escaped = { [a] = true }
	finish(WIN)
	check("the third (" .. orders[3].stat .. ")", has(a, "SevenNights"), w.profiles:getLifetime(a).weeklies)
end)

h.part("loot room, a tower, Wally", function()
	local w = h.server()
	local a, b, c = join(1), join(2), join(3)
	run(3)
	begin("Classic", "Medium", { a, b })
	w.workspace:SetAttribute(w.GA.VaultSolved, false)
	run(0.5)
	check("shut", not has(a, "LootRoom"))
	w.bodies:put(b, "Dead")
	w.workspace:SetAttribute(w.GA.VaultSolved, true)
	run(0.5)
	check("everybody alive", has(a, "LootRoom"))
	check("not the dead", not has(b, "LootRoom"))
	check("nor the menu", not has(c, "LootRoom"))
	finish(WIPE)
	w.workspace:SetAttribute(w.GA.VaultSolved, false)
	begin("Versus", "Medium", { a, b })
	w.workspace:SetAttribute(w.GA.VaultSolved, true)
	run(0.5)
	check("Classic alone", not has(b, "LootRoom"))
	check("LightsOn is new", w.badges:earn(a, "LightsOn") == true)
	check("and once", w.badges:earn(a, "LightsOn") == false)
	run(0.5)
	local _, times = string.gsub(toldIds(a), "LightsOn", "")
	check("told once", times == 1)
	check("an id nobody knows", w.badges:earn(a, "Nonsense") == false)
	check("no player", w.badges:earn(nil, "LightsOn") == false)
end)

h.part("done before there were badges: all at once", function()
	local w = h.server()
	-- An old profile, with everything in it that a profile can say, and no badges.
	local old = join(7)
	run(3)
	w.profiles:recordLifetime(old, {
		rounds = 40,
		victories = 6,
		revives = 30,
		bossKills = 12,
		weeklies = 2,
		escZombieville = 1,
		escClinton = 2,
		escCrossroads = 1,
		escBackrooms = 1,
		campaignWins = 5,
	})
	w.profiles:recordWeapons(old, { FireAxe = 900 })
	h.leave(old)
	run(3)
	for _, store in h.disk do
		for _, value in store do
			if typeof(value) == "table" then
				value.badges = nil
				if value.smith and value.smith.guns then
					for id, gun in value.smith.guns do
						if typeof(gun) == "table" and gun.badges then
							value.smith.guns[id] = nil
						end
					end
				end
				if typeof(value.guns) == "table" then
					for id, gun in value.guns do
						if typeof(gun) == "table" and gun.badges then
							value.guns[id] = nil
						end
					end
				end
			end
		end
	end
	local back = join(7)
	run(3)
	local messages = h.told(back)
	check("one message", #messages == 1, #messages)
	check("before", messages[1] and messages[1].before == true)
	check("eleven of them", messages[1] and #messages[1].ids == 11, toldIds(back))
	check(
		"in the page's order",
		messages[1] and messages[1].ids[1] == "FirstNight" and messages[1].ids[11] == "SevenNights"
	)
	run(5)
	check("nothing after it", #h.told(back) == 1)
	-- On Roblox: the five that have an id, one after the other.
	run(20)
	check("on Roblox", #h.badges.log == 5, #h.badges.log)
	local apart = math.huge
	for i = 2, #h.badges.log do
		apart = math.min(apart, h.badges.log[i].at - h.badges.log[i - 1].at)
	end
	check("slowly", apart >= 1.5, apart)
end)

h.part("on Roblox: once, later, not in Studio, not when it fails", function()
	local w = h.server()
	local a = join(1)
	run(12)
	check("alpha", #h.badges.log == 1 and h.badges.log[1].id == 2263056331576456)
	h.leave(a)
	run(3)
	a = join(1)
	run(12)
	check("asked, and not given twice", #h.badges.log == 1)
	-- Roblox is down as they earn one.
	h.badges.fail = true
	begin("Classic", "Medium", { a })
	finish(WIPE)
	run(10)
	check("earned here all the same", has(a, "FirstNight"))
	check("not there", #h.badges.log == 1)
	check("said once", #h.E.warnings == 1, #h.E.warnings)
	h.badges.fail = false
	begin("Classic", "Medium", { a })
	finish(WIPE)
	run(10)
	check("after the next round it is", #h.badges.log == 2)

	-- A badge that is switched off: a plain no.
	local b = join(2)
	h.badges.no[2263056331576456] = true
	run(12)
	check("no is no", not h.badges.has["2:2263056331576456"])
	check("and the badge is there in the game", has(b, "AlphaSurvivor"))
end)

h.part("in Studio nothing goes to Roblox", function()
	local w = h.server({ studio = true })
	local a = join(1)
	run(10)
	begin("Classic", "Medium", { a })
	finish(WIN)
	run(10)
	check("earned in the game", has(a, "FirstLight") and has(a, "AlphaSurvivor"))
	check("not one call", h.badges.asked == 0 and #h.badges.log == 0)
	local guest = join(-1)
	run(3)
	check("the players of a test", has(guest, "AlphaSurvivor"))
end)

h.part("a player who leaves while they are given", function()
	local w = h.server()
	local a = join(7)
	run(3)
	w.profiles:recordLifetime(
		a,
		{ rounds = 1, victories = 1, escClinton = 1, escCrossroads = 1, escBackrooms = 1 }
	)
	run(3)
	local given = #h.badges.log
	check("some of them", given >= 1 and given < 5, given)
	h.leave(a)
	run(20)
	check("nobody is given anything after they have gone", #h.badges.log <= given + 1, #h.badges.log)
	check("and nobody is warned about", #h.E.warnings == 0, h.E.warnings[1] and h.E.warnings[1].message)
	local back = join(7)
	run(25)
	check("the rest on the next visit", #h.badges.log == 5, #h.badges.log)
end)

h.part("a profile that could not be read", function()
	h.setDown(true)
	local w = h.server()
	local a = join(1)
	run(140)
	check("it is here and not from the store", w.profiles:isReady(a) and w.profiles:isDegraded(a))
	check("nothing is said of ALPHA", #h.told(a) == 0, toldIds(a))
	check("though they have it", has(a, "AlphaSurvivor"))
	begin("Classic", "Hard", { a })
	finish(WIN)
	check(
		"a round is a round",
		has(a, "FirstNight") and has(a, "FirstLight") and has(a, "SurvivedHard"),
		toldIds(a)
	)
	run(10)
	check("not on Roblox", h.badges.asked == 0)
	h.setDown(false)
	h.leave(a)
	run(3)
	check("and nothing was written", next(h.disk) == nil)
end)

h.part("picked up while the profile is on its way", function()
	local w = h.server()
	local a = join(1)
	check("not yet", w.badges:earn(a, "FoundWally") == false)
	run(3)
	check("there it is", has(a, "FoundWally"), toldIds(a))
end)

h.part("kept after a rejoin, on the same server in the same round", function()
	local w = h.server()
	local a = join(1)
	run(3)
	begin("Classic", "Medium", { a })
	w.badges:earn(a, "FoundWally")
	h.leave(a)
	local b = join(1)
	run(6)
	check("kept", has(b, "FoundWally"))
	check("not told twice", #h.told(b) == 0, toldIds(b))
	w.bodies:put(b, "Healthy")
	finish(WIN)
	check("one and the same person is alone", has(b, "AllAlone"))
end)

h.part("nothing a client fires earns one", function()
	local w = h.server()
	local a = join(1)
	run(3)
	local remotes = w.Remotes.Event
	local list = { "FirstLight", { ids = { "FirstLight" }, before = false }, { "FirstLight" }, 0 / 0, true }
	for name in w.need("Net/Remotes").Event do
		check("a name", typeof(name) == "string")
	end
	for _, value in list do
		pcall(function()
			h.I.raise(remotes.BadgeEarned, "OnServerEvent", a, value)
		end)
	end
	run(2)
	check("still one", h.count(a) == 1)
	-- Nor does an attribute they could write on their own screen: the server's is the server's.
	a:SetAttribute("FL_WornBadges", "SurvivedDevil")
	run(1)
	check("still one", h.count(a) == 1)
end)
h.done()
