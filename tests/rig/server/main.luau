--[[
	main — one scenario against one tree. Started by tests/rig/server.py:

	    luaurun main.luau <rig> <tree> <scenario file> [name=value ...] [-q | -v]

	Reads the scenario, starts a server, gives it `S` (see README.md), steps the frames until its `run` is over or
	its time is up, and prints what went wrong. The last line is the SUMMARY that server.py and the builders read.
]]

local rig, tree, file = ARGS[1], ARGS[2], ARGS[3]
local config: any = { tree = tree }
local quiet, loud = false, false
for i = 4, #ARGS do
	local name, value = string.match(ARGS[i], "^([%w_]+)=(.*)$")
	if name then
		config[name] = if value == "true"
			then true
			elseif value == "false" then false
			else tonumber(value) or value
	elseif ARGS[i] == "-q" then
		quiet = true
	elseif ARGS[i] == "-v" then
		loud = true
	end
end
config.seed = config.seed or 1

local scenario = string.match(file, "([^/]+)%.luau$") or file
local core = loadchunk(readfile(rig .. "/core/init.luau") :: string, "=tests/rig/core/init.luau")()(rig)
local T, S, I, E = core.T, core.S, core.I, core.E

local function part(name: string)
	local f, message = loadchunk(
		readfile(rig .. "/server/" .. name .. ".luau") :: string,
		"=tests/rig/server/" .. name .. ".luau"
	)
	assert(f, message)
	return f()
end
-- The scenario first: it can want a server of another kind (`config = { studio = true }`).
local source = readfile(file)
assert(source, "no such scenario: " .. file)
local chunk, message = loadchunk(source, "=" .. string.match(file, "[^/]+$") :: string)
assert(chunk, message)
local plan = chunk()
if plan.config then
	for name, value in plan.config do
		if config[name] == nil then
			config[name] = value
		end
	end
end

local G = part("engine")(core, rig, config)
local maps = part("maps")(core)
local K = part("client")(core, G)
local Z = part("puzzles")(core, G)
G.K, G.maps, G.Z = K, maps, Z
K.random = T.Random.new(4711 + config.seed)

--[[ Which maps there are: `maps=none`, `maps=bare`, or names with commas; all four without it. ]]
G.furnish = function()
	if config.maps == "none" then
		return
	end
	local folder = I.make("Folder", G.services.ServerStorage, "Maps")
	local wanted = if type(config.maps) == "string" and config.maps ~= "bare"
		then string.split(config.maps, ",")
		else maps.IDS
	for _, id in wanted do
		I.setParent(if config.maps == "bare" then maps.bare(id) else maps[id](), folder)
	end
end
if config.assets then
	local newBody = part("avatar")(core)
	G.beforeBoot = function()
		S.task.spawn(function()
			maps.assets(G, newBody)
		end)
	end
end

-- The wire: `tape=<file> of=<player>` (README.md, "From the server to the screen").
local tape = if config.tape
	then loadchunk(readfile(rig .. "/wire/tape.luau") :: string, "=tests/rig/wire/tape.luau")()(
		core,
		G,
		rig,
		config
	)
	else nil

-- `season=3`: THE LONG NIGHT began so many days ago, by the server's own clock. scenes/replay.luau has the same option.
if config.season then
	local before = G.beforeBoot
	G.beforeBoot = function(...)
		G.lib("Config/SeasonConfig").StartsAt = math.floor(S.epoch) - config.season * 86400
		if before then
			before(...)
		end
	end
end

-- ── what went wrong ─────────────────────────────────────────────────────────

local checks, fails = 0, {} :: { string }
local function where(): string
	local trace = debug.traceback()
	for line in string.gmatch(trace, "[^\n]+") do
		local at = string.match(line, "([^/%s]+%.luau:%d+)")
		if
			at
			and not string.find(line, "tests/rig/server/", 1, true)
			and not string.find(line, "tests/rig/core/", 1, true)
		then
			return at
		end
	end
	return "?"
end
local function fail(text: string)
	table.insert(fails, string.format("[%.1fs] %s  (%s)", S.now, text, where()))
	if not quiet then
		print("FAIL " .. fails[#fails])
	end
end

--[[ The game catches a good many of its own errors and says so in a warning. Such a warning is an error too: it has
     a line of the game's code in it, or the bootstrap's word FAILED. `S.allow(pattern)` lets one through. ]]
local allowed: { string } = {}
local caught: { any } = {}
local caughtBy = {}
local warnings = 0
E.onWarn = function(text: string)
	warnings += 1
	if loud then
		print("WARN " .. text)
	end
	if string.find(text, "src/%a+/[%w_/%.]+%.lua:%d+:") or string.find(text, "FAILED —", 1, true) then
		for _, pattern in allowed do
			if string.find(text, pattern) then
				return
			end
		end
		local key = string.gsub(text, "%d+%.?%d*", "#")
		if caughtBy[key] then
			caughtBy[key].count += 1
		else
			caughtBy[key] =
				{ message = "(caught by the game) " .. text, trace = "", count = 1, first = S.now }
			table.insert(caught, caughtBy[key])
		end
	end
end
-- What the game printed last: the test switches (FL_DebugTest, FL_DebugEvent) answer in no other way.
local printed: { { at: number, text: string } } = {}
E.onPrint = function(text: string)
	table.insert(printed, { at = S.now, text = text })
	if #printed > 400 then
		table.remove(printed, 1)
	end
	if loud then
		print("  " .. text)
	end
end

-- `caught=true`: also what the game caught and said nothing about, with the place of the pcall.
local swallowed: { [string]: number } = {}
if config.caught then
	E.onCaught = function(message: string, trace: string)
		local at = "?"
		for line in string.gmatch(trace, "[^\n]+") do
			if string.find(line, "^src/") then
				at = line
				break
			end
		end
		local key = string.gsub(string.match(message, "^[^\n]*") :: string, "%d+%.?%d*", "#") .. "  <- " .. at
		swallowed[key] = (swallowed[key] or 0) + 1
	end
end

-- ── S ───────────────────────────────────────────────────────────────────────

local X = {}
X.E, X.G, X.config, X.K, X.puzzles = G.X, G, config, K, Z
X.game = nil
--[[ The last line the game printed since `from` (seconds) that has `text` in it, or nil. ]]
function X.printed(text: string, from: number?): string?
	for i = #printed, 1, -1 do
		if printed[i].at < (from or 0) then
			return nil
		end
		if string.find(printed[i].text, text, 1, true) then
			return printed[i].text
		end
	end
	return nil
end

function X.expect(ok: any, format: string?, ...): boolean
	checks += 1
	if not ok then
		fail(string.format(format or "what is on this line", ...))
		return false
	end
	return true
end
--[[ A fault of the game that is known and not mended yet: said on every run (`KNOWN …`), but no failure, so that
     whoever tests something else is not sent after it. Whoever mends it makes an `expect` of it. ]]
function X.known(ok: any, format: string, ...)
	checks += 1
	if not ok then
		print("KNOWN " .. string.format(format, ...))
	end
end
function X.till(f: () -> any, seconds: number, what: string?): any
	local ends = S.now + seconds
	while true do
		local value = f()
		if value then
			checks += 1
			return value
		end
		if S.now >= ends then
			checks += 1
			fail(string.format("after %.0f s still not: %s", seconds, what or "what was waited for"))
			return nil
		end
		S.sleep(0)
	end
end
function X.wait(seconds: number?)
	S.sleep(seconds)
end
function X.now(): number
	return S.now
end
function X.lib(path: string): any
	return G.lib(path)
end
function X.module(path: string): any
	return G.module(path)
end
function X.service(name: string): any
	return G.lib("Util/Registry").get(name)
end
--[[ A library that lies beside the scenarios: `S.use("bots")`. It is made once for each run. ]]
local used: { [string]: any } = {}
function X.use(name: string): any
	if used[name] == nil then
		local text = readfile(rig .. "/scenarios/" .. name .. ".luau")
		assert(text, "no library scenarios/" .. name .. ".luau")
		used[name] = assert(loadchunk(text, "=" .. name .. ".luau"))()(X)
	end
	return used[name]
end
function X.attr(name: string, ...): any
	local world = G.services.Workspace
	if select("#", ...) > 0 then
		world:SetAttribute(name, (...))
	end
	return world:GetAttribute(name)
end
function X.world(): any
	return G.services.Workspace
end
function X.log(format: string, ...)
	if not quiet then
		print(string.format("[%.1fs] ", S.now) .. string.format(format, ...))
	end
end
--[[ A value given on the command line, or `default`. ]]
function X.opt(name: string, default: any): any
	if config[name] == nil then
		return default
	end
	return config[name]
end
--[[ A caught error whose text has `pattern` in it is meant to be there. ]]
function X.allow(pattern: string)
	table.insert(allowed, pattern)
end
function X.join(name: string, options: any?): any
	local client = G.join(name, options)
	if client.refused then -- banned: Roblox lets them no further than this
		return client
	end
	K.equip(client)
	K.boot(client, options)
	return client
end
function X.leave(client: any)
	G.leave(client)
end
--[[ A new server on the same stores. Whoever was here has left. ]]
function X.restart()
	G.stop()
	G.start()
	S.sleep(0)
end
function X.errors(): number
	return #S.errors + #caught
end

--[[ How hard the round is, once it runs: what the vote made of it, or, on a tree from before the vote, the Director's
     own switch. Says which of them did it, or nil when this tree knows no difficulty of that name. ]]
local function setHardness(name: string): string?
	local GA = G.lib("Net/Attributes").Game
	if X.attr(GA.Difficulty) == name then
		return "vote"
	end
	local presets = G.lib("Config/DirectorConfig").Difficulty
	local director = X.service("DirectorService")
	if type(presets) == "table" and presets[name] and type(director.setDifficulty) == "function" then
		director:setDifficulty(name)
		return if X.attr(GA.Difficulty) == name then "director" else nil
	end
	return nil
end

--[[
	A round that runs, the way players get there: they join, pick the mode, vote for the map, and the countdown runs
	out. `options`: map, mode, players (a number, or names), difficulty, clients (who are here already), played (how
	many rounds each has behind them; without it they are here for the first time).
]]
function X.round(options: any?): { any }
	options = options or {}
	local mode = options.mode or "Classic"
	local clients = options.clients or {}
	if #clients == 0 then
		local names = if type(options.players) == "table"
			then options.players
			else { "Ana", "Ben", "Cat", "Dan", "Eve", "Fox", "Gus", "Hal" }
		local n = if type(options.players) == "table" then #options.players else options.players or 2
		for i = 1, n do
			table.insert(clients, X.join(names[i]))
		end
	end
	X.till(function()
		for _, c in clients do
			if not c.loaded then
				return false
			end
		end
		return true
	end, 20, "every client has loaded")
	-- Whoever has never finished a round is treated as new: EASY without a vote for somebody alone, and a medkit to
	-- start with. `played` says how many rounds they have behind them.
	if options.played then
		local profiles = X.service("ProfileService")
		for _, c in clients do
			X.till(function()
				return c.gone or profiles:isReady(c.player)
			end, 40, c.name .. "'s profile is there")
			if not c.gone then
				profiles:getLifetime(c.player).rounds = options.played
			end
		end
	end
	local GA = G.lib("Net/Attributes").Game
	-- Trees that ask how hard it is to be (Config/HardnessConfig) are told by a vote, as the map is.
	if options.difficulty then
		for _, c in clients do
			c.hardness = options.difficulty
		end
	end
	for _, c in clients do
		c.fire("RequestMode", mode)
	end
	if options.map then
		local voted = {}
		X.till(function()
			for _, c in clients do
				if
					not voted[c]
					and (c.count.MapVoteOpened or c.count.MapVoteState or c.count.MapVoteChanged or 0) > 0
				then
					voted[c] = true
				end
				if S.frame % 20 == 0 then
					c.fire("CastMapVote", options.map)
				end
			end
			return X.attr(GA.RoundState) ~= "Lobby"
		end, 90, "the round begins")
	else
		X.till(function()
			return X.attr(GA.RoundState) ~= "Lobby"
		end, 90, "the round begins")
	end
	X.till(function()
		for _, c in clients do
			if not c.gone and not c.root() then
				return false
			end
		end
		return true
	end, 40, "everybody has a body")
	if options.map then
		X.expect(
			X.attr(GA.CurrentMap) == options.map,
			"the round is on %s, not on %s",
			tostring(X.attr(GA.CurrentMap)),
			options.map
		)
	end
	if options.difficulty then
		X.hardness = setHardness(options.difficulty)
	end
	return clients
end
--[[ Everybody says READY, over and over until the gate is gone. ]]
function X.ready(clients: { any }, seconds: number?)
	local GA = G.lib("Net/Attributes").Game
	local ends = S.now + (seconds or 60)
	while S.now < ends and X.attr(GA.WavePhase) == "Prep" do
		for _, c in clients do
			if not c.get("Player", "Ready") then
				c.fire("SetReady", true)
			end
		end
		S.sleep(1)
	end
end

-- ── the run ─────────────────────────────────────────────────────────────────

--[[ Seconds of processor time of this process: the machine is shared, so the clock on the wall says little. ]]
local function cpu(): number
	local fields =
		string.split(string.match(readfile("/proc/self/stat") :: string, "%) (.*)$") :: string, " ")
	return (tonumber(fields[12]) + tonumber(fields[13])) / 100
end
local limit = config.seconds or plan.seconds or 300
if plan.before then
	plan.before(X)
end
G.start()
local done, died = false, false
if config.profile then
	profile(true)
end
local thread = coroutine.create(function()
	plan.run(X)
	done = true
end)
S.resume(thread)
while not done and S.now < limit do
	if coroutine.status(thread) == "dead" then
		died = true
		break
	end
	G.step()
	if config.cpu and S.frame % 100 == 0 and cpu() > config.cpu then
		fail(string.format("stopped after %d s of real time", config.cpu))
		break
	end
end
if died and not done then
	fail("the scenario itself broke off (its error is below)")
elseif not done and S.now >= limit then
	fail(string.format("not over after %d s of the server's time", limit))
end
setlimit()
if tape then
	tape.write()
end

if config.profile then
	-- Where the time went: on top of the stack, and anywhere in it.
	local book, looks = profile()
	local rows = {}
	for name, n in book do
		table.insert(rows, { name = name, own = n[1], all = n[2] })
	end
	for _, by in { "own", "all" } do
		table.sort(rows, function(a, b)
			return a[by] > b[by]
		end)
		print(string.format("-- %d looks, by %s", looks, by))
		for i = 1, math.min(#rows, 34) do
			print(
				string.format(
					"%5.1f%% %5.1f%%  %s",
					rows[i].own / looks * 100,
					rows[i].all / looks * 100,
					rows[i].name
				)
			)
		end
	end
end

-- ── the report ──────────────────────────────────────────────────────────────

local errors = 0
for _, list in { S.errors, caught } do
	for _, entry in list do
		local let = false
		for _, pattern in allowed do
			if string.find(entry.message, pattern) then
				let = true
			end
		end
		if not let then
			errors += 1
			if errors <= 40 then
				print(string.format("ERROR x%d, first at %.1fs: %s", entry.count, entry.first, entry.message))
				if entry.trace ~= "" then
					print("    " .. string.gsub(entry.trace, "\n", "\n    "))
				end
			end
		end
	end
end
for text, count in swallowed do
	print(string.format("CAUGHT x%d %s", count, text))
end
if next(core.A.missing) then
	for name, count in core.A.missing do
		print(string.format("ENGINE has no %s (asked for %d times)", name, count))
	end
end
if quiet then
	for _, text in fails do
		print("FAIL " .. text)
	end
end
print(
	string.format(
		"SUMMARY scenario=%s seed=%s checks=%d fails=%d errors=%d warns=%d virtual=%.0fs cpu=%.1fs",
		scenario,
		tostring(config.seed),
		checks,
		#fails,
		errors,
		warnings,
		S.now,
		cpu()
	)
)
exit(if #fails == 0 and errors == 0 then 0 else 1)
