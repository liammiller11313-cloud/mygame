--!nonstrict
--[[
	JobService — what the radio asks for in a Classic round.

	Three times a round, in the break after waves 2, 5 and 8 (ClassicConfig.Jobs), which begin the long quiet stretches
	between two bosses, a voice asks for something: stand in a circle, start a generator, clear out a nest. Doing it pays
	everybody in the round. Not doing it costs nothing, and nothing waits for it: the waves run on their own clock.

	── WHEN THERE IS NONE ──────────────────────────────────────────────────────
	Every job is over BEFORE seconds before the next boss. One that is due waits while the last boss still stands, while
	half the team is down, or while a random event is on that would be a second thing to do, and it is let go when there
	is less than LEAST seconds left for it. Where the map has no place for any of them the kill goal
	(Events/BonusObjective) comes with the next wave, unless the round has had it. The random events that ask something of
	the team wait for the job as well (EventConfig's besideJob, asked through `refuses`); the others go on.

	Classic alone, and only with ClassicConfig.Jobs on.

	══ A JOB, FOR WHOEVER WRITES ONE ══════════════════════════════════════════
	A file Events/Jobs/<Id>.lua gives back a table. ClassicConfig.Jobs.<Id>.Enabled is asked by this service.

	  id: string
	  supported(context) -> boolean
	       Whether there is a place for it now. Asked right before `start`. May yield (paths).
	  prep(context)                 optional
	       At the prep of every Classic round, a few seconds in, in a thread of its own: for what stands on the map from
	       the start. May yield. Look at `context.over` after a yield: the round may have ended meanwhile.
	  start(context) -> boolean?
	       The job begins. Puts up what is needed, says it on the radio (context.say) and says what is counted
	       (context.show). May yield. `return false`: it found nothing to do after all, and the next job is asked. Then
	       it has to have cleaned up after itself; `stop` is not called.
	  update(context, dt) -> "going" | "done" | "lost"
	       Ten times a second while the job is on, never while the game is paused. Must not yield. "done" pays
	       everybody. When the time runs out the service ends it as "lost" without asking.
	  stop(context, why: "done" | "lost" | "over")
	       The job is over; called once for each start. "over": the round ended, or the map went. Must not yield.
	  rest(context, dt) -> boolean?       optional
	       Asked ten times a second after `prep` and after `stop`, whenever this job is not on, never while paused, for as
	       long as it answers true. For what goes on without the job: a drop that lies there for a minute, a generator that
	       stays dark. (`prep` itself has to have returned first.)
	  clear(context)                optional
	       The round is over: everything that is left goes. After `stop(context, "over")` if the job was on. Always the
	       last call, and it may come twice. Whatever is parented into context.folder is destroyed right after it in any case.
	  held(context, light) -> boolean?    optional
	       For a job that switches the map's lamps: what this light was before (true or false), or nil when it has not
	       touched it. A lamp shot out in the dark is then put back lit next round (RandomEventDirector:heldLight).

	The context is one table for each job and round, the same in every call:
	  context.id, context.state       `state` is the module's own table, for the whole round
	  context.folder                  a Folder straight under Workspace, for everything the job puts into the world
	  context.root                    the map
	  context.team                    how many the round is for, as the job begins (at least 1)
	  context.left                    seconds left, while it is on
	  context.over                    true once the round is over
	  context.dark                    set it to true while the job has the map's lamps out, and to false when they are
	                                  back: no blackout and no walking lamps are drawn meanwhile, and none was on when it
	                                  began (a job with `dark = true` in its MODULE is not begun during one)
	  context.show(name, noun, target)     what the counter reads: "SIGNAL 0 / 20 SECONDS". Call it in `start`.
	  context.count(number)           how far it is. Whole numbers; cheap to call with the same one again.
	  context.goal(instance?)         the thing the sign stands over (a part or a model in Workspace), nil for none.
	                                  Taken off by itself when the job ends.
	  context.say(text, seconds?)     a line from the RADIO, with the click of its key
	  context.place(near, far, room?) somewhere on the floor that far from the team, reached by a path, with `room` studs
	                                  (6) round it. Nil when there is none. Yields. An item pad it stands on is claimed
	                                  until the round is over.
	  context.play(category, key, where)   a sound out of AudioConfig at a point or on a part
	  context.players()               everybody on their feet: { { player, root } }

	The counter, the sign, the pay, the notice and the end of the round are this service's. Everything is called guarded:
	a job that throws is over, and costs the round nothing.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local EventConfig = require(Shared.Config.EventConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local ProgressionConfig = require(Shared.Config.ProgressionConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local JobPlaces = require(script.Parent.JobPlaces)
local OpenGround = require(script.Parent.OpenGround)
local Support = require(script.Parent.Support)

local GA = Attributes.Game
local JOBS = ClassicConfig.Jobs
local ID = EventConfig.Id

-- The ones there may be, asked for by name: one that is not there is not drawn.
local NAMES = { "Signal", "Power", "Nest" }

local TICK = 0.1
local AFTER = 3 -- seconds into the break
local AGAIN = 0.5 -- between two looks at whether it may begin
local LEAST = 45 -- seconds a job is worth beginning with
local DONE_HOLD = 2 -- how long the finished count stays up, as the bonus's does
local PREP_AFTER = 5 -- into the prep: the open ground has been looked for by then (ExtractionService)
local BONUS_AFTER = 6 -- into the wave, when its card is off the screen
local BONUS_TRIES = 5

-- The events that switch the map's lamps.
local LAMPS: { [string]: boolean } = { [ID.LightsWalk] = true }
for id in EventConfig.DarkEvents do
	LAMPS[id] = true
end

-- Up and able: the hurt walk as well.
local UPRIGHT: { [string]: boolean } = {
	[Enums.SurvivorState.Healthy] = true,
	[Enums.SurvivorState.Hurt] = true,
}

local JobService = {}

local serviceTrove = Trove.new()
local random = Random.new()

local modules: { [string]: any } = {}

-- One round of it. Nil outside of Classic, between rounds, and with the switch off.
local night: any = nil
local accumulator = 0

local told: { [string]: boolean } = {}
local function guarded(module: any, what: string, ...: any): (boolean, any)
	if typeof(module[what]) ~= "function" then
		return true, nil
	end
	local ok, answer = pcall(module[what], ...)
	if not ok then
		local key = module.id .. what
		if not told[key] then
			told[key] = true
			warn(string.format("[JobService] %s.%s: %s", module.id, what, tostring(answer)))
		end
		return false, nil
	end
	return true, answer
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function isPaused(): boolean
	return Workspace:GetAttribute(GA.Paused) == true
end

local function enabled(id: string): boolean
	local row = (JOBS :: any)[id]
	return modules[id] ~= nil and (typeof(row) ~= "table" or row.Enabled == true)
end

-- ── what the screens read ───────────────────────────────────────────────────

local function publish(context: any?)
	local shown = context and context.shown
	if not shown then
		Workspace:SetAttribute(GA.JobId, "")
		return
	end
	-- The numbers first, so that whoever hears of the job by its id has them.
	Workspace:SetAttribute(GA.JobName, shown.name)
	Workspace:SetAttribute(GA.JobNoun, shown.noun)
	Workspace:SetAttribute(GA.JobTarget, shown.target)
	Workspace:SetAttribute(GA.JobCount, shown.count)
	Workspace:SetAttribute(GA.JobEndsAt, serverNow() + context.left)
	Workspace:SetAttribute(GA.JobId, context.id)
end

local function setGoal(goal: Instance?)
	for _, old in CollectionService:GetTagged(Attributes.JobGoalTag) do
		if old ~= goal then
			CollectionService:RemoveTag(old, Attributes.JobGoalTag)
		end
	end
	if goal then
		CollectionService:AddTag(goal, Attributes.JobGoalTag)
	end
end

local function click()
	local audio = Registry.find("AudioService")
	if audio then
		for _, player in Players:GetPlayers() do
			audio:playForPlayer(player, AudioConfig.UI.Callout)
		end
	end
end

-- ── the context ─────────────────────────────────────────────────────────────

local function contextFor(id: string): any
	local context: any = {
		id = id,
		state = {},
		folder = night.folder,
		root = Support.mapRoot(),
		team = 1,
		left = 0,
		over = false,
		dark = false,
	}
	function context.show(name: string, noun: string, target: number)
		context.shown = { name = name, noun = noun, target = target, count = 0 }
	end
	function context.count(count: number)
		local shown = context.shown
		if shown then
			shown.count = math.clamp(math.floor(count), 0, shown.target)
			if night and night.on == context then
				Workspace:SetAttribute(GA.JobCount, shown.count)
			end
		end
	end
	function context.goal(goal: Instance?)
		if not context.over then
			setGoal(goal)
		end
	end
	function context.say(text: string, seconds: number?)
		if not context.over then
			click()
			Support.say("RADIO", text, seconds)
		end
	end
	function context.place(near: number, far: number, room: number?): Vector3?
		local at, pad = JobPlaces.find(near, far, room or 6)
		if context.over then
			return nil
		end
		local placer = Registry.find("ItemPlacer")
		if pad and placer then
			placer:reservePad(pad)
			table.insert(context.pads, pad)
		end
		return at
	end
	function context.play(category: string, key: string, where: any): any
		local audio = Registry.find("AudioService")
		return if audio then audio:play(category, key, where) else nil
	end
	function context.players(): { { player: Player, root: BasePart } }
		local out = {}
		local survivors = Registry.find("SurvivorService")
		for _, player in if survivors then survivors:getAliveSurvivors() else {} do
			local root = player.Character and RigUtil.getRoot(player.Character)
			if root and UPRIGHT[survivors:getState(player)] then
				table.insert(out, { player = player, root = root })
			end
		end
		return out
	end
	context.pads = {}
	return context
end

-- ── a round ─────────────────────────────────────────────────────────────────

local function finishRound()
	local ended = night
	if not ended then
		return
	end
	night = nil
	for _, context in ended.contexts do
		context.over = true
	end
	if ended.on then
		guarded(modules[ended.on.id], "stop", ended.on, "over")
	end
	local placer = Registry.find("ItemPlacer")
	for id, context in ended.contexts do
		guarded(modules[id], "clear", context)
		for _, pad in if placer then context.pads else {} do
			placer:releasePad(pad)
		end
	end
	setGoal(nil)
	publish(nil)
	ended.folder:Destroy()
end

local function beginRound()
	finishRound()
	if not ClassicConfig.isOn("Jobs") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "FL_Jobs"
	folder.Parent = Workspace
	night = {
		folder = folder,
		contexts = {},
		order = {}, -- which is asked first; one that has been on goes to the end
		used = {},
		done = 0,
		asked = 0,
		on = nil, -- the context of the job that is on
		hold = 0, -- seconds the finished count is still up
		due = nil, -- { slot, wait, look, looking }
		bonusIn = nil, -- seconds until the kill goal that stands in for a job
		bonusTries = 0,
	}
	local mine = night
	for _, id in NAMES do
		if enabled(id) then
			table.insert(night.order, random:NextInteger(1, #night.order + 1), id)
			night.contexts[id] = contextFor(id)
		end
	end
	task.delay(PREP_AFTER, function()
		OpenGround.warm()
		mine.root = Support.mapRoot()
		for _, id in table.clone(mine.order) do
			if night ~= mine then
				return
			end
			local context = mine.contexts[id]
			context.root = Support.mapRoot()
			local ok = guarded(modules[id], "prep", context)
			context.resting = ok
		end
	end)
end

--[[ Why no job may begin just now, or nil. ]]
local function refusal(): string?
	local round, survivors = Registry.find("RoundService"), Registry.find("SurvivorService")
	if not round or not survivors or Workspace:GetAttribute(GA.RoundState) ~= Enums.RoundState.InProgress then
		return "no round is in progress"
	end
	local wave = round:getWave()
	if not round:isBreather() and (#wave.bosses > 0 or wave.breather <= 0) then
		return "it is a boss's wave, or the last"
	end
	if Workspace:GetAttribute(GA.TankActive) == true then
		return "a boss is still up"
	end
	-- The dead do not count: they come back with the break, or not at all.
	local alive = survivors:getAliveSurvivors()
	local down = 0
	for _, player in alive do
		if not UPRIGHT[survivors:getState(player)] then
			down += 1
		end
	end
	if down * 2 >= #alive then
		return "half of them are down"
	end
	local director = Registry.find("RandomEventDirector")
	local running = if director then EventConfig.get(director:getActiveId()) else nil
	if running and not running.besideJob then
		return running.id .. " is on"
	end
	return nil
end

--[[ How long there is for a job that begins now: `most`, and never into the next boss. ]]
local function timeFor(most: number): number
	local round = Registry.find("RoundService")
	if not round then
		return 0
	end
	local first = round:getWaveIndex() + (if round:isBreather() then 1 else 0)
	local boss = GameModeConfig.getWaveCount()
	for index = first, boss do
		if #GameModeConfig.getWave(index).bosses > 0 then
			boss = index
			break
		end
	end
	return math.min(most, GameModeConfig.getWaveStartTime(boss) - round:getElapsed() - JOBS.Before)
end

-- Whether the lamps are somebody else's already, for a job that wants to put them out.
local function lampsTaken(): boolean
	local director = Registry.find("RandomEventDirector")
	return director ~= nil and LAMPS[director:getActiveId()] == true
end

--[[ Asks each job in turn whether it has a place, and begins the first that has. Yields: in a thread of its own. Says
     whether one is on. ]]
local function begin(mine: any, slot: number, most: number, only: string?): (boolean, string)
	local order = if only then { only } else table.clone(mine.order)
	for _, id in order do
		local module, context = modules[id], mine.contexts[id]
		if not module or not context or (module.dark and lampsTaken()) then
			continue
		end
		local survivors = Registry.find("SurvivorService")
		context.team = math.max(if survivors then survivors:getRosterCount() else 1, 1)
		context.root = Support.mapRoot()
		context.slot = slot
		context.shown = nil
		local ok, has = guarded(module, "supported", context)
		if night ~= mine then
			return false, "the round is over"
		end
		if not ok or has ~= true then
			print(string.format("[JobService] no place for %s now", id))
			continue
		end
		-- The search may have taken a while, and what was in order then need not be now.
		local why = refusal()
		context.left = timeFor(most)
		if why or context.left < LEAST or (module.dark and lampsTaken()) then
			return false, why or "there is no time for it before the next boss"
		end
		context.resting = false
		local began, answer = guarded(module, "start", context)
		if night ~= mine then
			-- The round went while it began: what it has put up since is still its own to take away.
			guarded(module, "stop", context, "over")
			guarded(module, "clear", context)
			return false, "the round is over"
		end
		context.resting = true
		if began and answer ~= false and context.shown then
			table.remove(mine.order, table.find(mine.order, id) or 1)
			table.insert(mine.order, id)
			mine.asked += 1
			mine.on = context
			mine.hold = 0
			publish(context)
			print(
				string.format(
					"[JobService] %s, for %ds at %ds into the round",
					id,
					math.floor(context.left),
					math.floor(Registry.get("RoundService"):getElapsed())
				)
			)
			return true, id
		end
		if not began then
			guarded(module, "stop", context, "lost")
		end
		setGoal(nil)
		print(string.format("[JobService] %s found nothing to do here now", id))
	end
	return false, "none"
end

local function pay(context: any)
	local stats, economy = Registry.find("StatsService"), Registry.find("EconomyService")
	local xp = tonumber((ProgressionConfig.Xp :: any).Bonus) or 0
	local text = string.format("%s DONE · +$%d · +%d XP", context.shown.name, JOBS.Dollars, xp)
	for _, player in Players:GetPlayers() do
		if Support.isTakingPart(player) then
			if economy then
				economy:award(player, JOBS.Dollars)
			end
			if stats then
				-- What one bonus goal is worth, banked with the round, on the counter the bonus uses.
				stats:credit(player, "bonus", 1)
			end
			Remotes.Event.Notice:FireClient(player, { text = text, tone = "Good" })
		end
	end
	if stats and typeof(stats.broadcast) == "function" then
		stats:broadcast()
	end
end

local function finishJob(why: string)
	local context = night.on
	night.on = nil
	setGoal(nil)
	if why == "done" then
		night.done += 1
		context.shown.count = context.shown.target
		Workspace:SetAttribute(GA.JobCount, context.shown.target)
		night.hold = DONE_HOLD
		pay(context)
	else
		publish(nil)
	end
	guarded(modules[context.id], "stop", context, why)
	print(
		string.format(
			"[JobService] %s %s at %d of %d",
			context.id,
			why,
			context.shown.count,
			context.shown.target
		)
	)
end

-- ── ten times a second ──────────────────────────────────────────────────────

local function stepDue(dt: number)
	local due = night.due
	due.wait += dt
	due.look -= dt
	if due.looking or due.look > 0 or due.wait < AFTER then
		return
	end
	due.look = AGAIN
	if timeFor(due.most) < LEAST then
		print("[JobService] no job this time: " .. tostring(due.why))
		night.due = nil
		return
	end
	due.why = refusal()
	if due.why then
		return
	end
	due.looking = true
	local mine = night
	task.spawn(function()
		local ok, began, why = pcall(begin, mine, due.slot, due.most)
		if night ~= mine or mine.due ~= due then
			return
		end
		due.looking = false
		if not ok then
			warn("[JobService] " .. tostring(began))
			mine.due = nil
		elseif began then
			mine.due = nil
		elseif why == "none" then
			-- Nowhere for any of them. The kill goal needs no place.
			print("[JobService] this map has no place for a job now")
			mine.due = nil
			mine.bonusIn, mine.bonusTries = BONUS_AFTER, BONUS_TRIES
		else
			due.why = why
		end
	end)
end

local function stepBonus(dt: number)
	if Workspace:GetAttribute(GA.WavePhase) ~= "Active" then
		return
	end
	night.bonusIn -= dt
	if night.bonusIn > 0 then
		return
	end
	local director = Registry.find("RandomEventDirector")
	night.bonusTries -= 1
	if
		not director
		or not EventConfig.Enabled
		or director:hasRun(ID.BonusObjective)
		or night.bonusTries <= 0
		or timeFor(math.huge) < LEAST
		or director:forceEvent(ID.BonusObjective)
	then
		night.bonusIn = nil
	else
		night.bonusIn = BONUS_AFTER
	end
end

local function step(dt: number)
	local mine = night
	for id, context in mine.contexts do
		if context.resting and context ~= mine.on then
			local ok, more = guarded(modules[id], "rest", context, dt)
			context.resting = ok and more == true
		end
	end
	if mine.on then
		local context = mine.on
		context.left -= dt
		-- A pause has moved the end, which is server time.
		local ends = serverNow() + context.left
		if math.abs(ends - (Workspace:GetAttribute(GA.JobEndsAt) or 0)) > 0.5 then
			Workspace:SetAttribute(GA.JobEndsAt, ends)
		end
		local ok, answer = guarded(modules[context.id], "update", context, dt)
		if night ~= mine then
			return
		elseif not ok then
			finishJob("lost")
		elseif answer == "done" or answer == "lost" then
			finishJob(answer)
		elseif context.left <= 0 then
			finishJob("lost")
		end
	elseif mine.hold > 0 then
		mine.hold -= dt
		if mine.hold <= 0 then
			publish(nil)
		end
	elseif mine.due then
		stepDue(dt)
	elseif mine.bonusIn then
		stepBonus(dt)
	end
end

-- ── public ──────────────────────────────────────────────────────────────────

-- Whether a job is on.
function JobService:isOn(): boolean
	return night ~= nil and night.on ~= nil
end

function JobService:current(): string?
	return if night and night.on then night.on.id else nil
end

-- How many were asked for this round, and how many of them the team did.
function JobService:tally(): { done: number, asked: number }
	return { done = if night then night.done else 0, asked = if night then night.asked else 0 }
end

--[[ Whether a random event has to wait because of a job (RandomEventDirector's eligible): one that would be a second
     thing to do, from the moment a job is due, and anything with lamps while a job has them. ]]
function JobService:refuses(definition: any): boolean
	if not night then
		return false
	end
	if LAMPS[definition.id] then
		for id, context in night.contexts do
			if context.dark or (context == night.on and modules[id].dark) then
				return true
			end
		end
		if night.due and night.due.looking then
			return true
		end
	end
	return (night.on ~= nil or night.due ~= nil or night.bonusIn ~= nil) and definition.besideJob ~= true
end

-- What a light was before a job switched it, or nil.
function JobService:heldLight(light: Instance): boolean?
	for id, context in if night then night.contexts else {} do
		local ok, was = guarded(modules[id], "held", context, light)
		if ok and typeof(was) == "boolean" then
			return was
		end
	end
	return nil
end

function JobService:add(module: any)
	assert(typeof(module) == "table" and typeof(module.id) == "string", "a job has an id")
	modules[module.id] = module
	if not table.find(NAMES, module.id) then
		table.insert(NAMES, module.id)
	end
end

--[[ FL_DebugTest "Job:<id>" (Round/TestSwitches): that job now, whatever the wave and whatever has been. It asks for a
     place as in a round, so that what it says about a map is true. ]]
function JobService:test(_key: string, argument: string?): (string, string)
	if not night then
		return "refused", "jobs belong to a Classic round, and need ClassicConfig.Jobs"
	end
	local wanted: string? = nil
	for _, id in NAMES do
		if string.lower(id) == string.lower(argument or "") and night.contexts[id] then
			wanted = id
		end
	end
	if not wanted then
		return "refused", "it is Job:<id>, of " .. table.concat(night.order, ", ")
	end
	if night.on or night.hold > 0 or (night.due and night.due.looking) then
		return "refused", "another job is on"
	end
	local why = refusal()
	if why then
		return "refused", why
	end
	night.due = { slot = 0, wait = 0, look = 0, looking = true }
	local mine = night
	local ok, began, reason = pcall(begin, mine, 0, JOBS.Most[1], wanted)
	if night == mine then
		mine.due = nil
	end
	if ok and began then
		return "done", "the radio asks for " .. wanted
	end
	return "refused",
		if not ok
			then tostring(began)
			elseif reason == "none" then "there is no place for " .. wanted .. " here now"
			else tostring(reason)
end

-- ── lifecycle ───────────────────────────────────────────────────────────────

function JobService:init()
	Workspace:SetAttribute(GA.JobId, "")
	local folder = script.Parent:FindFirstChild("Jobs")
	for _, name in table.clone(NAMES) do
		local child = folder and folder:FindFirstChild(name)
		if child and child:IsA("ModuleScript") then
			local ok, module = pcall(require, child)
			if ok and typeof(module) == "table" then
				modules[name] = module
			else
				warn(string.format("[JobService] %s failed to load: %s", name, tostring(module)))
			end
		end
	end
end

function JobService:start()
	local round = Registry.find("RoundService")
	if not round then
		warn("[JobService] no RoundService; the radio asks for nothing")
		return
	end
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		local now = Workspace:GetAttribute(GA.RoundState)
		if now == Enums.RoundState.Starting then
			beginRound()
		elseif now ~= Enums.RoundState.InProgress then
			finishRound()
		end
	end)
	serviceTrove:add(round.roundEnded:connect(finishRound))
	local maps = Registry.find("MapService")
	if maps and maps.mapChanged then
		serviceTrove:add(maps.mapChanged:connect(function()
			if night and night.root and night.root ~= Support.mapRoot() then
				finishRound()
			end
		end))
	end
	serviceTrove:add(round.phaseChanged:connect(function(breather: boolean, index: number)
		if not night then
			return
		end
		night.root = night.root or Support.mapRoot()
		local slot = if breather then table.find(JOBS.After, index) else nil
		if slot and ClassicConfig.isOn("Jobs") and #night.order > 0 and not night.on then
			night.due = { slot = slot, most = JOBS.Most[slot], wait = 0, look = 0, looking = false }
		end
	end))
	serviceTrove:connect(RunService.Heartbeat, function(dt: number)
		if not night or isPaused() then
			return
		end
		accumulator += dt
		if accumulator >= TICK then
			local passed = accumulator
			accumulator = 0
			step(passed)
		end
	end)
end

function JobService:destroy()
	serviceTrove:destroy()
	finishRound()
end

Registry.register("JobService", JobService)

return JobService
