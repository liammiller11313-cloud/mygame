--!nonstrict
--[[
	TestSwitches — Studio-only shortcuts to the things a round takes minutes to
	show, and two switches that keep a solo test alive long enough to see them.

	── WHY ──────────────────────────────────────────────────────────────────────
	Three things in this game can only be seen late in a seventeen-minute
	Classic round. An enchantment book needs a boss killed, and the first boss
	is wave 5. The Tank's rock needs a Tank, and a solo Tank has to be survived
	long enough to throw one. Last Light needs the last forty seconds of the
	final wave. A tester driving Studio had to live through each of those before
	they could look at it. FL_DebugTest shows each one in seconds instead, and
	always through the code a round uses, so what they look at is what a round
	would show.

	A tester who drives Studio through scripts cannot aim or shove, either: an
	idle survivor is down about fifty seconds into wave 1, and a special that
	pins one holds them for good, so a Campaign round or a restock check could
	not be walked through alone at all. God keeps every survivor up whatever
	the game does to them. Calm takes the horde away and keeps it away, bosses
	excepted, so a Tank or a book can still be asked for on top.

	── HOW ──────────────────────────────────────────────────────────────────────
	FL_DebugEvent's pattern (RandomEventDirector:debugEvent), exactly: a
	Workspace attribute set from the command bar in the Server view of a Play
	session, listened to only when RunService:IsStudio(), cleared first in case
	Edit mode left a value, and cleared again the moment it is read, so setting
	the same value twice does it twice. Every refusal is printed with its
	reason. Outside Studio nothing listens, and isGod() and isCalm() only ever
	answer false, so the published game behaves exactly as it would without
	this file.

	  Book          the next of EnchantConfig.All (EMBER, FROSTBITE, LEECH,
	                SAVAGE, then round again), 8 studs in front of the first
	                live survivor, through EnchantService:dropBook
	  Book:<id>     that one, by id or display name, in any case
	  Tank          a Tank through DirectorService:releaseBoss, the call a boss
	                wave makes, so it is placed out of sight, hunts the team and
	                throws rocks as a wave's would; refused while one is alive
	  LastLight     Last Light now, on its own clock, recording nothing
	                (ExtractionService:debugRun, which owns the whole of it)
	  God           switches God mode on or off; God:on and God:off set it
	                outright. No survivor takes damage, goes down or dies from
	                anything the game does, and nobody already down bleeds out
	  Calm          Calm mode the same way (Calm:on, Calm:off). Turning it on
	                removes every infected that is up except the bosses, and
	                while it is on nothing but a boss spawns
	  EndRound      ends the running round now as a Victory (EndRound:win too),
	                or EndRound:wipe as a team wipe, through
	                RoundService:endRound, so the results poster and everything
	                after it are a real ending's. A Campaign win skips the finale
	                and the escape film

	God and Calm are the two that stay set. They are plain booleans in this
	file, false when every Play session starts, never saved and never
	replicated. The services they change ask isGod() and isCalm() by name at
	the moment it matters, a read cheap enough for the damage path, and check
	RunService:IsStudio() themselves after it, so nothing left in memory could
	reach a live game:

	  SurvivorService  damage(), the downed and hanging clocks, a ledge's
	                   catch, and the Humanoid.Died handler, which turns a
	                   death the engine causes (the void, a Brickbattle tool)
	                   into a respawn at a spawn point
	  InfectedService  spawn(), the one door every infected comes through
	  DirectorService  its spawn queue, before any placement search

	Neither ends with the round, so every wave 1 says which are still on.
	That line starts "[TestSwitches] FL_DebugTest" like every other line
	here, so an Output filtered on FL_DebugTest shows it too.

	See docs/RANDOM_EVENTS.md, "Studio test switches".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)
local InfectedConfig = require(Shared.Config.InfectedConfig)
local Registry = require(Shared.Util.Registry)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local GA = Attributes.Game

local TestSwitches = {}

local serviceTrove = Trove.new()

--[[ How far in front of the survivor a book lands: a couple of steps, so it is
     seen whole and in the open rather than from on top of it. ]]
local BOOK_AHEAD = 8

--[[ How far short of a wall a book stops when one is nearer than BOOK_AHEAD. A
     book dropped through a wall is a book in the next room. ]]
local WALL_GAP = 2

--[[ How far down the floor under that spot is looked for. Enough for a step,
     a kerb or a slope; past it the spot is over a drop and goes as it is. ]]
local FLOOR_SEARCH = 20

--[[ DirectorService's own name for a boss request in its spawn queue (its
     SOURCE_BOSS). Only ever read through its _queuedCount, and a rename only
     turns the queue check off. ]]
local BOSS_SOURCE = "boss"

--[[ Which of EnchantConfig.All the next plain "Book" drops. It moves on only
     when a book actually lands, so a refused press does not skip one. ]]
local nextBook = 1

--[[ God and Calm. Plain booleans, read by the services they change through
     isGod() and isCalm() below. They start false with every server, so with
     every Play session, and only debugTest writes them, which refuses outside
     Studio and is only ever called from a listener that exists only in
     Studio. Nothing saves them and nothing replicates them. ]]
local godOn = false
local calmOn = false

local function report(value: string, text: string)
	print(string.format("[TestSwitches] FL_DebugTest %q: %s", value, text))
end

local function refuse(value: string, why: string): string
	print(string.format("[TestSwitches] FL_DebugTest %q refused: %s", value, why))
	return "refused"
end

local function rounded(position: Vector3): string
	return string.format(
		"(%d, %d, %d)",
		math.round(position.X),
		math.round(position.Y),
		math.round(position.Z)
	)
end

--[[ "a", "a and b", "a, b and c". ]]
local function listed(items: { string }): string
	if #items <= 1 then
		return items[1] or ""
	end
	return table.concat(items, ", ", 1, #items - 1) .. " and " .. items[#items]
end

--[[ A round in progress with somebody up: the test FL_DebugEvent makes, and
     for the same reason. Prep is refused as well, because wave 1 starting
     clears every book and resets the Director's budget. ]]
local function roundIsLive(): boolean
	if Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
		return false
	end
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return false
	end
	return #survivors:getAliveSurvivors() > 0
end

local NO_ROUND = "no round is in progress with a survivor up; start one and wait for wave 1"

-- ── Book ────────────────────────────────────────────────────────────────────

local function enchantNames(): string
	local names = {}
	for _, id in EnchantConfig.All do
		local enchant = EnchantConfig.get(id)
		table.insert(names, if enchant then enchant.displayName else id)
	end
	return table.concat(names, ", ")
end

--[[ The enchantment "Book:<name>" asks for, by id or display name, any case. ]]
local function enchantNamed(name: string): string?
	local wanted = string.lower(name)
	for _, id in EnchantConfig.All do
		local enchant = EnchantConfig.get(id)
		if string.lower(id) == wanted or (enchant and string.lower(enchant.displayName) == wanted) then
			return id
		end
	end
	return nil
end

--[[ The first live survivor with a body, in join order so the same player is
     picked every press, and that body's root. ]]
local function firstSurvivor(): (Player?, BasePart?)
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getAliveSurvivors) ~= "function" then
		return nil, nil
	end
	local alive = survivors:getAliveSurvivors()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and RigUtil.getRoot(character)
		if root and table.find(alive, player) then
			return player, root
		end
	end
	return nil, nil
end

--[[ Where a book lands: BOOK_AHEAD studs along the way the survivor faces,
     level, or short of a wall that is nearer, and on the floor under that
     spot. A point ON the floor rather than at chest height, because dropBook
     looks for the floor itself from some way above the point it is given, and
     from the floor that search starts under a low ceiling (a Backrooms one is
     about twelve studs up) instead of on top of it. Survivors and the horde
     are looked through, never at. ]]
local function bookSpot(root: BasePart): (Vector3, number)
	local look = root.CFrame.LookVector
	local level = Vector3.new(look.X, 0, look.Z)
	level = if level.Magnitude > 0.1 then level.Unit else Vector3.new(0, 0, -1)

	local ignore: { Instance } = {}
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getSurvivorCharacters) == "function" then
		for _, character in survivors:getSurvivorCharacters() do
			table.insert(ignore, character)
		end
	end
	if root.Parent then
		table.insert(ignore, root.Parent)
	end
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	--[[ Collidable things only: a trigger volume or a puzzle zone is not a
	     wall, and stopping short of one would put the book at the survivor's
	     feet. ]]
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	params.RespectCanCollide = true

	local origin = root.Position
	local ahead = BOOK_AHEAD
	local wall = Workspace:Raycast(origin, level * BOOK_AHEAD, params)
	if wall then
		ahead = math.max((wall.Position - origin).Magnitude - WALL_GAP, 1)
	end
	local spot = origin + level * ahead
	local floor = Workspace:Raycast(spot, Vector3.new(0, -FLOOR_SEARCH, 0), params)
	return if floor then floor.Position else spot, ahead
end

local function dropBook(value: string, named: string?): string
	local enchantId
	if named then
		enchantId = enchantNamed(named)
		if not enchantId then
			return refuse(
				value,
				string.format("no enchantment is called %q; they are %s", named, enchantNames())
			)
		end
	else
		enchantId = EnchantConfig.All[nextBook]
	end
	local enchants = Registry.find("EnchantService")
	if not enchants or typeof(enchants.dropBook) ~= "function" then
		return refuse(value, "EnchantService is not registered, so nothing can drop a book")
	end
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	local player, root = firstSurvivor()
	if not player or not root then
		return refuse(value, "no live survivor has a body right now; set it again in a moment")
	end

	local spot, ahead = bookSpot(root)
	local model = enchants:dropBook(spot, enchantId, nil)
	if not model then
		return refuse(value, string.format("EnchantService:dropBook(%q) placed nothing", enchantId))
	end
	if not named then
		nextBook = nextBook % #EnchantConfig.All + 1
	end

	local enchant = EnchantConfig.get(enchantId)
	local name = if enchant then enchant.displayName else enchantId
	local article = if string.find(name, "^[AEIOUaeiou]") then "an" else "a"
	local upcoming = EnchantConfig.get(EnchantConfig.All[nextBook])
	local studs = math.floor(ahead + 0.5)
	report(
		value,
		string.format(
			"dropped %s %s book %d stud%s in front of %s, at %s%s; it vanishes after %d s, as a boss's does. "
				.. "The next Book is %s",
			article,
			name,
			studs,
			if studs == 1 then "" else "s",
			player.Name,
			rounded(model:GetPivot().Position),
			if ahead < BOOK_AHEAD then " (a wall was nearer)" else "",
			EnchantConfig.Drop.Lifetime,
			if upcoming then upcoming.displayName else tostring(EnchantConfig.All[nextBook])
		)
	)
	return "done"
end

-- ── Tank ────────────────────────────────────────────────────────────────────

--[[ How many bosses are waiting in the Director's spawn queue, or nil when
     that cannot be asked. Any boss: the queue does not tell a Tank from a
     Witch, so a wave's Witch counts as well as a Tank. A queued boss arrives
     when it finds a spot out of everyone's sight or, while its kind is at its
     ceiling, when one of its kind dies. A read and nothing more. It is what
     keeps a second press from queueing a second Tank behind one that is still
     waiting: releaseBoss never retries, and its header says why a retry loop
     on top of it is how a round gets four Tanks. ]]
local function queuedBosses(director: any): number?
	if typeof(director._queuedCount) ~= "function" then
		return nil
	end
	local ok, count = pcall(director._queuedCount, director, BOSS_SOURCE)
	return if ok and typeof(count) == "number" then count else nil
end

--[[ How many spawn requests the Director has dropped from a full queue, or
     nil when that cannot be read. Its _enqueue refuses a request while
     MAX_QUEUED_SPAWNS (DirectorService.MaxQueuedSpawns) are already waiting
     and counts it here, and releaseBoss does not look at the refusal, so a
     Tank asked for into a full queue is neither placed nor queued. Read
     before and after the call; nothing on that path yields, so the
     Director's own report, which empties the count on its tick, cannot run
     in between. ]]
local function droppedSpawns(director: any): number?
	local dropped = director._dropped
	return if typeof(dropped) == "number" then dropped else nil
end

--[[ How far a placed Tank stands from the nearest survivor, for the line. ]]
local function nearestSurvivor(position: Vector3): number?
	local survivors = Registry.find("SurvivorService")
	if not survivors or typeof(survivors.getSurvivorCharacters) ~= "function" then
		return nil
	end
	local best: number? = nil
	for _, character in survivors:getSurvivorCharacters() do
		local root = RigUtil.getRoot(character)
		if root then
			local distance = (root.Position - position).Magnitude
			if not best or distance < best then
				best = distance
			end
		end
	end
	return best
end

--[[
	A Tank through DirectorService:releaseBoss, the call RoundService makes at
	the top of a boss wave, refusing up front whatever would leave the press
	unanswered, so it either places a Tank now or says exactly why not.

	Nobody with a body is refused because releaseBoss would only queue the
	Tank until somebody had one. A Tank already standing, and a boss already
	waiting in the queue, are this switch's own rules, not releaseBoss's:
	releaseBoss places a second Tank beside a living one while the Tank
	ceiling has room, as a wave's pack does (only the Director's flow
	schedule waits for the last Tank to die, and wave rounds switch that
	off), and queues a second boss behind a waiting one. One at a time keeps a
	test readable: one body to watch, one source of rocks.

	The one queue left is releaseBoss's own: nowhere out of everyone's sight
	this instant, which fixes itself the moment somebody turns, and the line
	says to wait for it rather than set Tank again.
]]
local function releaseTank(value: string): string
	local director = Registry.find("DirectorService")
	if not director or typeof(director.releaseBoss) ~= "function" then
		return refuse(value, "DirectorService is not registered, so no boss can be released")
	end
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.getCount) ~= "function" then
		return refuse(value, "InfectedService is not registered, so nothing can spawn")
	end
	if not roundIsLive() then
		return refuse(value, NO_ROUND)
	end
	if typeof(director.isActive) == "function" and not director:isActive() then
		return refuse(
			value,
			"the Director is switched off (prep, a scoreboard or the lobby), so nothing it queues would arrive"
		)
	end
	local alive = infected:getCount(Enums.Infected.Tank)
	if alive > 0 then
		return refuse(
			value,
			if alive == 1
				then "a Tank is already alive; kill it first"
				else string.format("%d Tanks are already alive; kill them first", alive)
		)
	end
	local before = queuedBosses(director)
	if before and before > 0 then
		return refuse(
			value,
			"a boss of any kind (a Tank or a Witch alike) is already waiting in the Director's spawn queue; it "
				.. "arrives when it finds a spot out of everyone's sight or, if its kind is at its ceiling, when "
				.. "one of its kind dies, and a second press would queue a second Tank behind it"
		)
	end
	local survivors = Registry.find("SurvivorService")
	if
		not survivors
		or typeof(survivors.getSurvivorCharacters) ~= "function"
		or #survivors:getSurvivorCharacters() == 0
	then
		return refuse(
			value,
			"nobody has a body this instant (a respawn?), and releaseBoss needs one to keep the Tank out of "
				.. "sight; set it again in a moment"
		)
	end

	local droppedBefore = droppedSpawns(director)
	local model = director:releaseBoss(Enums.Infected.Tank)
	if model then
		local root = RigUtil.getRoot(model)
		local at = if root then root.Position else model:GetPivot().Position
		local distance = nearestSurvivor(at)
		report(
			value,
			string.format(
				"released a Tank at %s%s; it hunts the team and throws rocks as a wave's Tank does",
				rounded(at),
				if distance
					then string.format(", %d studs from the nearest survivor", math.floor(distance))
					else ""
			)
		)
		return "done"
	end

	--[[ Nil is "not yet" or "never", and the Director's own counts tell them
	     apart. A placement that found nowhere out of sight is queued and
	     arrives. A request that met a full queue was dropped there. A rig that
	     could not be built is dropped with DirectorService's own warning. ]]
	local droppedAfter = droppedSpawns(director)
	if droppedBefore and droppedAfter and droppedAfter > droppedBefore then
		--[[ The cap read from the Director rather than copied here, so the line
		     cannot go on quoting an old number after the cap is changed. ]]
		local cap = director.MaxQueuedSpawns
		local waiting = if typeof(cap) == "number"
			then string.format("%d requests already waiting", cap)
			else "as many requests already waiting as it holds"
		return refuse(
			value,
			"releaseBoss found nowhere to stand the Tank, and the Director's spawn queue was full ("
				.. waiting
				.. ": a panic event, or a horde with nowhere out of sight to stand either), so the "
				.. "request was dropped rather than queued and nothing will arrive. Set Tank again once "
				.. "the horde is getting through"
		)
	end
	local after = queuedBosses(director)
	if after == nil then
		report(
			value,
			"releaseBoss placed no Tank this instant, and the Director's queue cannot be read to say why: "
				.. "either nowhere was out of everyone's sight (it is then queued and walks in when somebody "
				.. "turns; do not set Tank again), the queue was full and dropped it, or the rig could not be "
				.. "built (DirectorService warns above)"
		)
		return "queued"
	end
	if after > (before or 0) then
		local why = director._starvedReason
		report(
			value,
			string.format(
				"releaseBoss found nowhere out of everyone's sight right now%s, so the Director queued the Tank: "
					.. "it walks in when it finds a spot out of everyone's sight, so turn round or step behind "
					.. "cover, and it waits for one until it is placed or the round ends. Do not set Tank again, "
					.. "or a second one follows it",
				if typeof(why) == "string" and why ~= "" then " (" .. why .. ")" else ""
			)
		)
		return "queued"
	end
	--[[ With the dropped count unreadable, a full queue looks exactly like
	     this too, and only the warning above (or its absence) tells them
	     apart. ]]
	return refuse(
		value,
		string.format(
			"releaseBoss placed nothing and queued nothing: InfectedService could not build the Tank's rig "
				.. "(see DirectorService's warning above)%s",
			if droppedBefore == nil
				then "; with no warning there, the spawn queue was full and dropped it"
				else ""
		)
	)
end

-- ── Last Light ──────────────────────────────────────────────────────────────

--[[ ExtractionService runs the whole of it and says why it will not: what
     counts as a round it can run in, the pad, the clock and putting it all
     back are its own business, and a second copy of any of that here would
     be a second answer to disagree with the first. ]]
local function runLastLight(value: string): string
	local extraction = Registry.find("ExtractionService")
	if not extraction or typeof(extraction.debugRun) ~= "function" then
		return refuse(value, "ExtractionService is not registered, so there is no Last Light to run")
	end
	local ok, started, text = pcall(extraction.debugRun, extraction)
	if not ok then
		return refuse(value, "ExtractionService:debugRun threw: " .. tostring(started))
	end
	if started ~= true then
		return refuse(value, tostring(text))
	end
	report(
		value,
		"Last Light is running: "
			.. tostring(text)
			.. ". The countdown on screen still shows the real round time, and this run records nothing"
	)
	return "done"
end

-- ── End the round ───────────────────────────────────────────────────────────

--[[
	Ends the running round through RoundService:endRound, the call every round
	ends by, so the results poster and everything after it (the vote and the
	lobby countdown, or the main menu) are exactly what a real ending gets.

	It is for checking what happens after a round without playing one out:
	seventeen minutes for a Classic win, and a Campaign round has to light
	every tower and survive the finale. A command bar cannot call endRound
	itself, because it gets its own copy of the game's modules, not the ones
	running the round. A Campaign win this way skips the finale and the escape
	film; the poster still says ESCAPED for everybody in the round, as the
	end without a film does.

	Its rewards are real as well, and the line it prints says so. endRound
	pays them (money, XP, the leaderboard stats; a win pays the most), and
	with Studio API access on they are saved: ProgressionService flushes the
	profile there and then (ProfileService's autosave runs in Studio too),
	and LeaderboardService writes its stores, Studio or not. So a tester's
	own profile keeps whatever these rounds pay.
]]
local function endTheRound(value: string, argument: string?): string
	local round = Registry.find("RoundService")
	if not round or typeof(round.endRound) ~= "function" or typeof(round.isRunning) ~= "function" then
		return refuse(value, "RoundService is not registered, so there is no round to end")
	end
	local word = string.lower(argument or "")
	local outcome = if word == "" or word == "win"
		then Enums.RoundState.Victory
		elseif word == "wipe" then Enums.RoundState.TeamWipe
		else nil
	if outcome == nil then
		return refuse(
			value,
			string.format(
				"%q is neither win nor wipe; EndRound takes win, wipe, or nothing for a win",
				argument
			)
		)
	end
	if not round:isRunning() then
		return refuse(value, "no round is running (the prep counts); start one first")
	end
	local mode = if typeof(round.getMode) == "function" then tostring(round:getMode()) else "running"
	round:endRound(outcome)
	report(
		value,
		string.format(
			"ended the %s round as %s, through RoundService:endRound; the results poster and the "
				.. "post-round flow follow as after a real ending. Its rewards are real too: the round's "
				.. "money, XP and leaderboard stats are paid, and saved to your profile and the leaderboards "
				.. "when Studio API access is on",
			mode,
			if outcome == Enums.RoundState.Victory then "a Victory" else "a team wipe"
		)
	)
	return "done"
end

-- ── God and Calm ────────────────────────────────────────────────────────────

--[[
	Whether God is on: no survivor takes damage, goes down or dies from
	anything the game does, and nobody already down bleeds out. SurvivorService
	asks at each of the places that happens.

	The read of one boolean, because the first of those places is the damage
	path. The caller checks RunService:IsStudio() itself as well, after this
	and so only while it is true: the switch can only be thrown in Studio, and
	the guard does not take that on trust.
]]
function TestSwitches.isGod(): boolean
	return godOn
end

--[[ Whether Calm is on: nothing but a boss spawns. InfectedService:spawn and
     the Director's spawn queue ask, with the same Studio check of their own. ]]
function TestSwitches.isCalm(): boolean
	return calmOn
end

--[[ What a God or Calm value asks for: "on" or "off" in any case, or nothing
     to turn it over. Nil and the reason for anything else. ]]
local function wantedState(current: boolean, argument: string?): (boolean?, string?)
	if argument == nil then
		return not current, nil
	end
	local word = string.lower(argument)
	if word == "on" then
		return true, nil
	elseif word == "off" then
		return false, nil
	end
	return nil, string.format("%q is neither on nor off", argument)
end

local function setGod(value: string, argument: string?): string
	local wanted, why = wantedState(godOn, argument)
	if wanted == nil then
		return refuse(value, tostring(why) .. "; God takes on, off, or nothing to turn it over")
	end
	local already = if wanted == godOn then " (it already was)" else ""
	godOn = wanted
	if wanted then
		report(
			value,
			"God is ON"
				.. already
				.. ": no survivor takes damage, goes down or dies from anything the game does, nobody already "
				.. "down bleeds out, and a marked ledge stands a survivor back on its lip instead of hanging "
				.. "them. It stays on through every round until God:off"
		)
	else
		report(value, "God is OFF" .. already .. ": survivors take damage, go down and bleed out again")
	end
	return "done"
end

--[[ How the Calm line names a kind: its id split into words where the case
     changes ("BacteriaMonster" is "Bacteria Monster"), and the plurals a
     plain "s" gets wrong. ]]
local IRREGULAR_PLURALS = table.freeze({ Witch = "Witches" })
local function singularOf(kind: string): string
	return (string.gsub(kind, "(%l)(%u)", "%1 %2"))
end
local function pluralOf(kind: string): string
	return IRREGULAR_PLURALS[kind] or (singularOf(kind) .. "s")
end

--[[
	Every infected that is up, off the board, except the bosses, and what went.

	Through InfectedService:despawnAll, one kind at a time: the quiet removal
	the round's own reset uses, so nothing here is a kill. No kill credit, no
	XP, no gore and no death signal for anything to answer, and the counts the
	Director paces against go down with every body. A special holding
	somebody lets go of them on the way out (its onDespawn), a sleeper's nest
	finds itself empty and is forgotten, and Versus sends a played body's
	player back to being a ghost. The bosses stay: a Tank or a Witch on the
	board is something a tester asked for, or a wave sent on purpose.
]]
local function clearHorde(): string
	local infected = Registry.find("InfectedService")
	if
		not infected
		or typeof(infected.getCount) ~= "function"
		or typeof(infected.despawnAll) ~= "function"
	then
		return "InfectedService is not registered, so nothing was removed"
	end
	local kinds = {}
	for kind in InfectedConfig.all() do
		table.insert(kinds, kind)
	end
	table.sort(kinds)

	local removed, bosses = {}, {}
	for _, kind in kinds do
		local definition = InfectedConfig.get(kind)
		local count = infected:getCount(kind)
		if count <= 0 or not definition then
			continue
		end
		local named = string.format("%d %s", count, if count == 1 then singularOf(kind) else pluralOf(kind))
		if definition.isBoss then
			table.insert(bosses, named)
		else
			infected:despawnAll(kind)
			table.insert(removed, named)
		end
	end
	return string.format(
		"%s%s",
		if #removed > 0 then "removed " .. listed(removed) else "nothing was up to remove",
		if #bosses > 0 then " (the bosses stay: " .. listed(bosses) .. ")" else ""
	)
end

local function setCalm(value: string, argument: string?): string
	local wanted, why = wantedState(calmOn, argument)
	if wanted == nil then
		return refuse(value, tostring(why) .. "; Calm takes on, off, or nothing to turn it over")
	end
	local already = if wanted == calmOn then " (it already was)" else ""
	calmOn = wanted
	if not wanted then
		report(value, "Calm is OFF" .. already .. ": the Director spawns again from its next beat")
		return "done"
	end
	--[[ Set first, then swept: nothing between the two can spawn, and from
	     here every spawn but a boss's is refused. ]]
	report(
		value,
		"Calm is ON"
			.. already
			.. ": "
			.. clearHorde()
			.. ". Nothing but a boss spawns until Calm:off: no horde, no specials, no panic waves, no "
			.. "sleepers. Tank still works"
	)
	return "done"
end

-- ── the switch ──────────────────────────────────────────────────────────────

--[[
	Does what one FL_DebugTest value asks, or says why not, and returns what
	happened: "done", "queued" (a Tank waiting for a spot out of sight) or
	"refused". Studio only, here as well as at the listener, so nothing can
	reach it in a live game. See the header for the values.
]]
function TestSwitches:debugTest(value: string): string
	if not RunService:IsStudio() then
		return refuse(value, "test switches only run in Studio")
	end
	local head, tail = string.match(value, "^([^:]*):(.*)$")
	local key = string.lower((string.gsub(head or value, "[%s_%-]", "")))
	local argument = if tail then string.match(tail, "^%s*(.-)%s*$") else nil
	if key == "book" then
		return dropBook(value, if argument and argument ~= "" then argument else nil)
	end
	if not tail and key == "tank" then
		return releaseTank(value)
	end
	if not tail and key == "lastlight" then
		return runLastLight(value)
	end
	if key == "god" then
		return setGod(value, argument)
	end
	if key == "calm" then
		return setCalm(value, argument)
	end
	if key == "endround" then
		return endTheRound(value, argument)
	end
	return refuse(
		value,
		string.format(
			"not a test switch; the values are Book, Book:<%s>, Tank, LastLight, God (God:on, God:off), Calm "
				.. "(Calm:on, Calm:off) and EndRound (EndRound:win, EndRound:wipe)",
			enchantNames()
		)
	)
end

function TestSwitches:start()
	--[[ Never connected in a live game. A value left on Workspace from Edit
	     mode is cleared first: it would already be set, and setting the same
	     value again would then change nothing. ]]
	if not RunService:IsStudio() then
		return
	end
	Workspace:SetAttribute(GA.DebugTest, nil)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.DebugTest), function()
		local wanted = Workspace:GetAttribute(GA.DebugTest)
		if wanted == nil or wanted == "" then
			return
		end
		Workspace:SetAttribute(GA.DebugTest, nil)
		--[[ A switch calls into other services, and one of them throwing is
		     the most useful thing the tester could learn: said under the same
		     prefix as everything else, with where it threw. ]]
		local value = tostring(wanted)
		local ok, err = xpcall(self.debugTest, debug.traceback, self, value)
		if not ok then
			warn(string.format("[TestSwitches] FL_DebugTest %q threw: %s", value, tostring(err)))
		end
	end)

	--[[ God and Calm outlive the round they were set in, so the top of every
	     round says which are still on. A tester who forgot one would
	     otherwise read a quiet wave, or a survivor who will not go down, as a
	     bug in the game. Under the same prefix as every other line here, or
	     an Output filtered on FL_DebugTest would hide the one line meant for
	     somebody who has forgotten. ]]
	local round = Registry.find("RoundService")
	if round and round.waveChanged then
		serviceTrove:add(round.waveChanged:connect(function(index: number)
			if index ~= 1 then
				return
			end
			local on = {}
			if godOn then
				table.insert(on, "God")
			end
			if calmOn then
				table.insert(on, "Calm")
			end
			if #on > 0 then
				print(
					string.format(
						"[TestSwitches] FL_DebugTest reminder: %s %s ON",
						listed(on),
						if #on == 1 then "is" else "are"
					)
				)
			end
		end))
	end
end

function TestSwitches:destroy()
	serviceTrove:destroy()
end

Registry.register("TestSwitches", TestSwitches)

return TestSwitches
