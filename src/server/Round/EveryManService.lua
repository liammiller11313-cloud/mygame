--!nonstrict
--[[
	EveryManService — EVERY MAN FOR THEMSELVES: who is in, lives, places, the light, the drops, who won.

	RoundService runs the clock, the horde and the results, as in every mode; this knows what is
	new. In any other mode nothing in here does anything: `running` is false.

	── THERE IS ALWAYS EXACTLY ONE WINNER ──────────────────────────────────────
	Everybody who takes part has an entry, and an entry only ever goes one way: In, now and then
	Waiting (dead, coming back) or Away (connection lost, or a body that never came), at last Out.
	The round is over when one is left that is not Out (isOver), and four things see to it that
	this comes: the light leaves no room at the end, in the last stage a death is final, whoever
	is Away has a deadline, and the schedule runs out. `resolve` then ranks everybody, and the
	first of that list has won, also when the last two fell in the same moment.

	Lives are SurvivorService's own ledger (GameConfig.Survivor.DeathsPerRound). There is no
	second count here. Entries are kept by UserId: a rejoin is a new Player.

	── WHO DIED FIRST ──────────────────────────────────────────────────────────
	Signal runs every handler of `died` in the order they connected, InventoryService's before
	ours. So nothing here may need what the dead one carried.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local EveryManConfig = require(Shared.Config.EveryManConfig)
local GameConfig = require(Shared.Config.GameConfig)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Rivals = require(Shared.Util.Rivals)
local Trove = require(Shared.Util.Trove)
local Types = require(Shared.Types)

local LightMarks = require(script.Parent.Parent.Assets.LightMarks)
local LeaveMatch = require(script.Parent.LeaveMatch)
local Spots = require(script.Parent.EveryManSpots)
local SupplyDrop = require(script.Parent.Parent.Events.Events.SupplyDrop)

local GA = Attributes.Game
local PA = Attributes.Player
local LIGHT = EveryManConfig.Light
local DROPS = EveryManConfig.Drops
local BACK = EveryManConfig.Back
local STEPS = LIGHT.Steps

local TICK = 0.25
-- A body that has not come after this long: its owner is as good as gone (an avatar can fail for good).
local BODY_SECONDS = 20
-- Two deaths this close together are one moment, and the zombies decide.
local SAME_MOMENT = 0.1
-- Where a new spot is measured from: the light as it will be this much later, and well inside it.
local LIGHT_AHEAD = 10
local LIGHT_INSIDE = 0.8
local FELL_APART = 40

local DROP_COLOR = Color3.fromRGB(255, 170, 70)
local DROP_FROM, DROP_TO = 3, 120
local DROP_CLEAR = 6
local DROP_BESIDE = 16
local DROP_WIDTH, DROP_TOP_WIDTH = 3, 5

type State = "In" | "Waiting" | "Away" | "Out" | "Gone"
type Entry = {
	userId: number,
	name: string,
	display: string,
	player: Player?,
	state: State,
	deaths: number,
	beaten: number,
	kills: number,
	backAt: number, -- os.clock: when a Waiting one comes back
	awayUntil: number, -- os.clock: when an Away one is out
	fresh: boolean, -- Away since the calm: nothing had been spent
	outAt: number,
	place: number,
	left: boolean,
	paid: boolean, -- settled as they went; the end has nothing more for them
	hurtBy: number?,
	hurtAt: number,
	bodyless: number, -- os.clock since when there is no body, 0 while there is one
	corpse: Model?,
	fell: Vector3?, -- where that was
	spot: Vector3?, -- where they were last put down
	safe: boolean,
	safeSince: number,
	standing: number, -- os.clock since when the body can move, 0 before
	field: ForceField?,
}

local EveryManService = {}

local serviceTrove = Trove.new()
local rng = Random.new()

local running = false -- from prepare's end to stop
local open = false -- the calm is over
local final = false -- the last stage: a death is out
local entries: { [number]: Entry } = {}
local order: { Entry } = {} -- in the order they came
local startedAt = 0 -- server time the calm began
local lastElapsed = 0
local verdict: any = nil

local found: any = nil -- EveryManSpots.Found
local inner: { Vector3 } = {}
local centre = Vector3.zero
local firstRadius = 0
local closingAt = 0 -- server time, 0 while the light is not closing
local lightStep = 0
local burnedAt = 0
local generation = 0

local drop: any = nil -- the one lying there: { context, folder, at, endsAt }
local dropsMade = 0
local closingDrop = false
local lastDrop: Vector3? = nil

local accumulator = 0

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function setGame(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

local function setPlayer(player: Player?, name: string, value: any)
	if player and player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

local function survivorService(): any
	return Registry.find("SurvivorService")
end

local function announce(text: string)
	local round = Registry.find("RoundService")
	if round then
		round:announce("", text)
	end
end

local function entryOf(player: Player): Entry?
	local entry = entries[player.UserId]
	return if entry and entry.player == player then entry else nil
end

-- Their body, and never the one they died in: that is still their Character until the new one has loaded.
local function rootOf(entry: Entry): BasePart?
	local character = entry.player and entry.player.Character
	if not character or character == entry.corpse or not character.Parent then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function isUp(entry: Entry): boolean
	local survivors = survivorService()
	return entry.player ~= nil and survivors ~= nil and survivors:isAlive(entry.player)
end

-- This round's zombies. The attribute is still there on a Player who is just leaving.
local function killsOf(entry: Entry): number
	local now = entry.player and entry.player:GetAttribute(PA.RoundKills)
	if typeof(now) == "number" and now > entry.kills then
		entry.kills = now
	end
	return entry.kills
end

local function deathsOf(entry: Entry): number
	local now = entry.player and entry.state ~= "Away" and entry.player:GetAttribute(PA.Deaths)
	if typeof(now) == "number" and now > entry.deaths then
		entry.deaths = now
	end
	return entry.deaths
end

-- Where everybody else stands, and where somebody is about to.
local function livingBut(entry: Entry?): { Vector3 }
	local out = {}
	for _, other in order do
		if other ~= entry and other.state == "In" then
			local root = rootOf(other)
			local at = if root and isUp(other) then root.Position else other.spot
			if at then
				table.insert(out, at)
			end
		end
	end
	return out
end

-- ── the light ───────────────────────────────────────────────────────────────

--[[ How wide the light is `after` seconds into its closing: what the attributes will say then,
     through steps they have not been told of yet. ]]
local function radiusAfter(after: number): number
	local radius = firstRadius
	for _, step in STEPS do
		if after < step.at then
			break
		end
		local to = math.min(math.max(firstRadius * step.share, step.least), radius)
		radius += (to - radius) * math.clamp((after - step.at) / step.over, 0, 1)
	end
	return radius
end

-- The arrow everybody has. Only a label of our own is taken down (ExtractionService's rule).
local function setWaypoint(position: Vector3?, label: string)
	if position then
		setGame(GA.WaypointPosition, position)
		setGame(GA.WaypointLabel, label)
	elseif Workspace:GetAttribute(GA.WaypointLabel) == label then
		Workspace:SetAttribute(GA.WaypointPosition, nil)
		Workspace:SetAttribute(GA.WaypointLabel, "")
	end
end

local function clearLight()
	closingAt = 0
	lightStep = 0
	setWaypoint(nil, LIGHT.Label)
	setGame(GA.LightCentre, nil)
	setGame(GA.LightAt, 0)
	setGame(GA.LightFrom, 0)
	setGame(GA.LightTo, 0)
	setGame(GA.LightMoveAt, 0)
	setGame(GA.LightMoveEnds, 0)
	setGame(GA.LightHurt, 0)
	setGame(GA.LightLast, false)
end

-- Six numbers once a step; both sides work out the rest (Rivals.radiusAt).
local function moveLight(now: number)
	while lightStep < #STEPS and now >= closingAt + STEPS[lightStep + 1].at do
		lightStep += 1
		local step = STEPS[lightStep]
		local from = Workspace:GetAttribute(GA.LightTo)
		setGame(GA.LightFrom, from)
		setGame(GA.LightTo, math.min(math.max(firstRadius * step.share, step.least), from))
		setGame(GA.LightMoveAt, closingAt + step.at)
		setGame(GA.LightMoveEnds, closingAt + step.at + step.over)
		setGame(GA.LightHurt, step.hurt)
	end
end

--[[ SurvivorService's own door and not DamageService's: no difficulty in it and no sound of
     flesh. Like a zombie's hit it stops a medkit, which is meant. ]]
local function burn(now: number)
	local hurt = Workspace:GetAttribute(GA.LightHurt)
	local survivors = survivorService()
	if typeof(hurt) ~= "number" or hurt <= 0 or not survivors then
		return
	end
	for _, entry in order do
		local root = rootOf(entry)
		if entry.state == "In" and root and isUp(entry) and Rivals.outside(root.Position, now) then
			survivors:damage(
				entry.player,
				hurt * LIGHT.TickSeconds,
				Types.newDamageContext({
					weaponId = "Light",
					damageType = Enums.DamageType.Environment,
					hitPosition = root.Position,
					sourcePosition = centre,
				})
			)
		end
	end
end

-- ── unhurtable for a moment ─────────────────────────────────────────────────

local function endSafe(entry: Entry)
	if entry.field then
		entry.field:Destroy()
		entry.field = nil
	end
	entry.safe = false
	setPlayer(entry.player, PA.Safe, false)
end

local function beginSafe(entry: Entry)
	endSafe(entry)
	entry.safe = true
	entry.safeSince = 0
	entry.standing = 0
	setPlayer(entry.player, PA.Safe, true)
end

--[[ Three seconds from when the body can move: SurvivorService holds it still until its owner's
     game has the map, and nobody is to be shot in that time. ]]
local function stepSafe(entry: Entry, clock: number)
	local root = rootOf(entry)
	if not root then
		return
	end
	if entry.safeSince == 0 then
		entry.safeSince = clock
	end
	if not entry.field or entry.field.Parent ~= root.Parent then
		-- For the others: this one cannot be hurt just now.
		local field = Instance.new("ForceField")
		field.Name = "FL_Safe"
		field.Parent = root.Parent
		entry.field = field
	end
	if not root.Anchored and entry.standing == 0 then
		entry.standing = clock
	end
	if
		(entry.standing > 0 and clock - entry.standing >= BACK.Safe)
		or clock - entry.safeSince >= BACK.SafeCap
	then
		endSafe(entry)
	end
end

-- ── in and out ──────────────────────────────────────────────────────────────

local function countIn(): number
	local count = 0
	for _, entry in order do
		if entry.state ~= "Out" and entry.state ~= "Gone" then
			count += 1
		end
	end
	return count
end

local function countField(): number
	local count = 0
	for _, entry in order do
		if entry.state ~= "Gone" then
			count += 1
		end
	end
	return count
end

local function publishLeft()
	setGame(GA.RivalsLeft, countIn())
end

local function addEntry(player: Player): Entry
	local old = entries[player.UserId]
	if old then
		table.remove(order, table.find(order, old) :: number)
	end
	local entry: Entry = {
		userId = player.UserId,
		name = player.Name,
		display = player.DisplayName,
		player = player,
		state = "In",
		deaths = 0,
		beaten = 0,
		kills = 0,
		backAt = 0,
		awayUntil = 0,
		fresh = false,
		outAt = 0,
		place = 0,
		left = false,
		paid = false,
		hurtBy = nil,
		hurtAt = 0,
		bodyless = os.clock(),
		corpse = nil,
		fell = nil,
		spot = nil,
		safe = false,
		safeSince = 0,
		standing = 0,
		field = nil,
	}
	entries[player.UserId] = entry
	table.insert(order, entry)
	setPlayer(player, PA.Safe, false)
	setPlayer(player, PA.BackAt, 0)
	setPlayer(player, PA.Place, 0)
	setPlayer(player, PA.Beaten, 0)
	return entry
end

-- For good. The place is right as of now; `resolve` settles two who fell in one moment.
local function out(entry: Entry, why: string?)
	if entry.state == "Out" or entry.state == "Gone" then
		return
	end
	killsOf(entry)
	deathsOf(entry)
	endSafe(entry)
	entry.state = "Out"
	entry.outAt = os.clock()
	entry.place = countIn() + 1
	entry.left = why ~= nil
	setPlayer(entry.player, PA.BackAt, 0)
	setPlayer(entry.player, PA.Place, entry.place)
	publishLeft()

	local left = countIn()
	if left > 1 then
		announce(string.format("%s is out. %d still in.", entry.display, left))
		local round = Registry.find("RoundService")
		if round then
			round:refreshBudget()
		end
	end
end

--[[ A spot for this one now: far from everybody, out of their sight, and inside the light that
     will be there when they have got their bearings. ]]
local function spotFor(entry: Entry): Vector3
	local points = {}
	for _, spot in found.spots do
		table.insert(points, spot.at)
	end
	local radius: number? = nil
	if closingAt > 0 then
		table.move(inner, 1, #inner, #points + 1, points)
		radius = radiusAfter(serverNow() - closingAt + LIGHT_AHEAD) * LIGHT_INSIDE
	end
	local living = livingBut(entry)
	--[[ Never on top of somebody who is being put down in this same step, and not where they have
	     just died, though it may well be the furthest from everybody, while there is another. ]]
	local free, again = {}, {}
	for _, point in points do
		local taken = false
		for _, other in living do
			taken = taken or (other - point).Magnitude < 8
		end
		if taken or (radius and Spots.flat(point, centre) > radius) then
			continue
		end
		local near = entry.fell ~= nil and (entry.fell - point).Magnitude < FELL_APART
		table.insert(if near then again else free, point)
	end
	if #free == 0 then
		free = again
	end
	return Spots.choose(free, living, if radius then centre else nil, radius, Spots.watcher(), rng) or centre
end

local function comeBack(entry: Entry)
	local survivors = survivorService()
	local player = entry.player
	if not survivors or not player then
		return
	end
	local spot = spotFor(entry)
	entry.state = "In"
	entry.spot = spot
	entry.hurtBy = nil
	entry.bodyless = os.clock()
	setPlayer(player, PA.BackAt, 0)
	-- Before the body, so that there is no moment without it.
	beginSafe(entry)
	survivors:_releaseBody(player)
	survivors:_respawn(player, Spots.frameAt(spot, centre), GameConfig.Survivor.StartHealth)
end

local function toAway(entry: Entry, clock: number)
	entry.state = "Away"
	entry.awayUntil = clock + EveryManConfig.Away
	entry.fresh = not open
	setPlayer(entry.player, PA.BackAt, 0)
end

local function onHurt(player: Player, _dealt: number, ctx: any)
	local entry = if running then entryOf(player) else nil
	local attacker = ctx and ctx.attacker
	--[[ `damaged` fires after `died` for the hit that killed: by then they are Waiting, and
	     whoever did it must not have a claim on their next life. ]]
	if entry and entry.state == "In" and attacker and attacker ~= player and isUp(entry) then
		entry.hurtBy = attacker.UserId
		entry.hurtAt = os.clock()
	end
end

local function onDied(player: Player, ctx: any)
	local entry = if running then entryOf(player) else nil
	if not entry or entry.state == "Out" or entry.state == "Gone" or entry.state == "Waiting" then
		return
	end
	local clock = os.clock()
	local survivors = survivorService()

	local by = ctx and ctx.attacker
	local winner: Entry? = nil
	if by and by ~= player then
		winner = entryOf(by)
	elseif entry.hurtBy and clock - entry.hurtAt <= EveryManConfig.CreditSeconds then
		winner = entries[entry.hurtBy]
	end
	entry.hurtBy = nil
	local body = rootOf(entry)
	entry.fell = if body then body.Position else entry.spot
	entry.corpse = player.Character
	if winner and winner ~= entry and winner.state ~= "Gone" then
		winner.beaten += 1
		setPlayer(winner.player, PA.Beaten, winner.beaten)
		-- Not to a body that is no more: they may have fallen in the same frame.
		if winner.state == "In" and isUp(winner) then
			survivors:heal(winner.player, EveryManConfig.Beat.Heal, false)
			local inventory = Registry.find("InventoryService")
			if inventory then
				inventory:refillReserve(winner.player, EveryManConfig.Beat.Reserve, true)
			end
		end
	end

	endSafe(entry)
	if final or survivors:isEliminated(player) then
		out(entry)
		return
	end
	entry.state = "Waiting"
	entry.backAt = clock + BACK.After
	setPlayer(player, PA.BackAt, serverNow() + BACK.After)
end

-- Whoever attacks can be hurt again. A Classic Tool sends no remote: NativeToolService says so.
function EveryManService:attacked(player: Player)
	local entry = if running then entryOf(player) else nil
	local root = entry and entry.safe and rootOf(entry)
	-- Held still, they are not in it yet: a trigger kept down since they died must not take it away.
	if root and not root.Anchored then
		endSafe(entry :: Entry)
	end
end

--[[ LEAVE MATCH. In the calm it costs nothing and they may come back; after it they are out. Out
     of lives already, they go to look for another match: what they have won is paid now. ]]
local function onLeave(player: Player)
	local entry = if running then entryOf(player) else nil
	if not entry then
		return
	end
	if entry.state == "Out" then
		if not entry.left and not entry.paid then
			for _, name in { "EconomyService", "ProgressionService" } do
				local service = Registry.find(name)
				if service and typeof(service.settleEarly) == "function" then
					service:settleEarly(player)
				end
			end
			entry.paid = true
		end
		return
	end
	if not open then
		endSafe(entry)
		entry.state = "Gone"
		entry.outAt = os.clock()
		setPlayer(player, PA.BackAt, 0)
		publishLeft()
	elseif entry.state ~= "Gone" then
		out(entry, "left")
	end
end

local function onRemoving(player: Player)
	local entry = if running then entryOf(player) else nil
	if not entry then
		return
	end
	killsOf(entry)
	deathsOf(entry)
	if entry.field then
		entry.field:Destroy()
		entry.field = nil
	end
	entry.safe = false
	if entry.state == "In" or entry.state == "Waiting" or entry.state == "Away" then
		-- Coming back costs a life, and in the last stage nobody has one to spend.
		if final then
			out(entry, "lost")
		else
			toAway(entry, os.clock())
			announce(string.format("%s lost connection.", entry.display))
		end
	end
	entry.player = nil
end

-- ── the drops ───────────────────────────────────────────────────────────────

local function clearDrop()
	if not drop then
		return
	end
	local old = drop
	drop = nil
	setWaypoint(nil, DROPS.Label)
	pcall(SupplyDrop.stop, old.context)
	old.folder:Destroy()
end

local function makeDrop(at: Vector3)
	clearDrop()
	local folder = Instance.new("Folder")
	folder.Name = "FL_RivalDrop"
	-- The pile lies on the marker's top, and that is the floor.
	local marker = Instance.new("Part")
	marker.Name = "Drop"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.new(4, 0.2, 4)
	marker.CFrame = CFrame.new(at - Vector3.yAxis * 0.1)
	marker.Parent = folder
	folder.Parent = Workspace

	local context = { state = {}, marker = marker, quiet = true }
	local ok, landed, why = pcall(SupplyDrop.start, context)
	if not ok or landed == false then
		warn("[EveryMan] no drop: " .. tostring(if ok then why else landed))
		pcall(SupplyDrop.stop, context)
		folder:Destroy()
		return
	end
	drop = { context = context, folder = folder, at = at, endsAt = os.clock() + DROPS.StayFor }

	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Name, high.Name = "Foot", "Sky"
	low.Position, high.Position = Vector3.yAxis * DROP_FROM, Vector3.yAxis * DROP_TO
	low.Parent, high.Parent = marker, marker
	LightMarks.column(low, high, DROP_COLOR, DROP_WIDTH, DROP_TOP_WIDTH)

	-- Once the light is closing the arrow is the light's.
	if closingAt == 0 then
		setWaypoint(at, DROPS.Label)
	end
	Remotes.Event.Notice:FireAllClients({ text = "A DROP IS DOWN", tone = "Good" })
end

--[[ Those of `points` that are not where the last drop was, nor on top of what lies there already:
     many of them are item pads. All of them when there is nowhere else. ]]
local function clearOf(points: { Vector3 }): { Vector3 }
	local pickups = CollectionService:GetTagged(Attributes.PickupTag)
	local free = {}
	for _, point in points do
		local taken = lastDrop ~= nil and (lastDrop - point).Magnitude < DROP_CLEAR
		for _, pickup in if taken then {} else pickups do
			taken = taken or (pickup:GetPivot().Position - point).Magnitude < DROP_CLEAR
		end
		if not taken then
			table.insert(free, point)
		end
	end
	return if #free > 0 then free else points
end

local function stepDrops(now: number, clock: number)
	if drop and (clock >= drop.endsAt or drop.context.state.spawned == nil) then
		clearDrop()
	end
	if closingAt > 0 then
		if not closingDrop and now >= closingAt + DROPS.ClosingAfter then
			closingDrop = true
			-- In the middle, or right beside it when an item lies there.
			local near = { centre }
			for _, point in inner do
				if Spots.flat(point, centre) <= DROP_BESIDE then
					table.insert(near, point)
				end
			end
			makeDrop(clearOf(near)[1])
		end
		return
	end
	local due = DROPS.At[dropsMade + 1]
	if not due or now < startedAt + due then
		return
	end
	dropsMade += 1
	local points = found.drops
	if #points == 0 then
		points = {}
		for _, spot in found.spots do
			table.insert(points, spot.at)
		end
	end
	local at = Spots.fairest(clearOf(points), livingBut(nil))
	if at then
		lastDrop = at
		makeDrop(at)
	end
end

-- ── four times a second ─────────────────────────────────────────────────────

local function stepBodies(clock: number)
	local survivors = survivorService()
	for _, entry in table.clone(order) do
		killsOf(entry)
		local player = entry.player
		if entry.state == "Waiting" and clock >= entry.backAt then
			comeBack(entry)
		elseif entry.state == "In" then
			if rootOf(entry) then
				entry.bodyless = 0
			elseif entry.bodyless == 0 then
				entry.bodyless = clock
			elseif clock - entry.bodyless >= BODY_SECONDS then
				toAway(entry, clock)
			end
		elseif entry.state == "Away" then
			if player and isUp(entry) and rootOf(entry) then
				-- Theirs came after all. It was not their doing, so it costs nothing.
				entry.state = "In"
				entry.bodyless = 0
				beginSafe(entry)
			elseif clock >= entry.awayUntil then
				out(entry, "lost")
				if player and survivors then
					-- And one that comes later still is not let in.
					survivors:leaveRound(player)
				end
			end
		end
		if entry.safe then
			stepSafe(entry, clock)
		end
	end
end

local function stepRound()
	local now, clock = serverNow(), os.clock()
	stepBodies(clock)
	if not running or EveryManService:isOver() then
		return -- RoundService ends it on its next look
	end
	if closingAt > 0 then
		moveLight(now)
		if clock - burnedAt >= LIGHT.TickSeconds - TICK / 2 then
			burnedAt = clock
			burn(now)
		end
		-- A puzzle's arrow may have taken its place.
		setWaypoint(centre, LIGHT.Label)
	end
	stepDrops(now, clock)
end

-- ── what RoundService calls ─────────────────────────────────────────────────

--[[ The round's schedule for this many players, in RoundService's own shape: the calm, then the
     stages back to back. A small field goes without the `full` ones. The first stage says how
     long after it the light begins to close (`lightIn`). ]]
function EveryManService.schedule(count: number): { any }
	local at = EveryManConfig.CalmSeconds
	local list = { { phase = "Prep", index = 0, wave = nil, startsAt = 0, endsAt = at } }
	for _, stage in EveryManConfig.Stages do
		if stage.full and count <= EveryManConfig.SmallField then
			continue
		end
		local wave = table.clone(stage) :: any
		wave.index = #list
		wave.breather = 0
		table.insert(list, {
			phase = "Active",
			index = wave.index,
			wave = wave,
			startsAt = at,
			endsAt = at + stage.duration,
		})
		at += stage.duration
		if stage.closing then
			list[2].lightIn = at - stage.duration - list[2].startsAt
		end
	end
	return list
end

--[[ Everybody who is in the match gets an entry and a spot of their own. The search for spots may
     wait for the engine; from the entries on nothing does, so that RoundService's loop, right
     after this, gives a body to exactly the players counted here. ]]
function EveryManService:prepare()
	self:stop()
	generation += 1
	local mine = generation
	table.clear(entries)
	table.clear(order)
	inner = {}
	verdict = nil
	open, final, closingDrop = false, false, false
	dropsMade, lastDrop = 0, nil
	startedAt = serverNow()
	setGame(GA.RivalsOpen, false)
	setGame(GA.RivalsWinner, 0)
	setGame(GA.RivalsFightAt, 0)

	local maps = Registry.find("MapService")
	local root = maps and maps:getCurrentRoot()
	local ok, err = pcall(function()
		assert(root, "no map is loaded")
		found = Spots.find(root, GameModeConfig.EveryMan.MaxPlayers)
	end)
	if mine ~= generation then
		return
	end
	if not ok then
		-- A round on the map's own spawns is better than none.
		warn("[EveryMan] no spots: " .. tostring(err))
		found = { spots = {}, drops = {}, hub = Vector3.zero, walk = nil }
		local level = Registry.find("LevelService")
		for slot = 1, GameModeConfig.EveryMan.MaxPlayers do
			local frame = level and level:getSurvivorSpawnCFrame(slot)
			if frame then
				table.insert(found.spots, { at = frame.Position - Vector3.yAxis * 6, wide = false })
			end
		end
	end

	local survivors = survivorService()
	local level = Registry.find("LevelService")
	local matchmaking = Registry.find("MatchmakingService")
	for _, player in Players:GetPlayers() do
		--[[ Whoever has joined the server since MatchmakingService left the menu's readers out, while the
		     map loaded. Marked as they are, so that RoundService gives them no body either. ]]
		if matchmaking and matchmaking.started and not matchmaking:asksForRivals(player) then
			player:SetAttribute(PA.LeftMatch, true)
			-- (And with the body they may still have from the round before.)
			if survivors then
				survivors:leaveRound(player)
			end
		end
		if player:GetAttribute(PA.LeftMatch) ~= true then
			addEntry(player)
		end
	end
	local starts
	starts, centre, firstRadius = Spots.open(found, #order, rng)
	for index, entry in order do
		local spot = starts[index]
		if spot and survivors then
			entry.spot = spot
			survivors:setSpawnCFrame(entry.player, Spots.frameAt(spot, centre))
		elseif level and survivors then
			-- More players than spots: the map's own spawns.
			survivors:setSpawnCFrame(entry.player, level:getSurvivorSpawnCFrame(index))
		end
	end
	running = true
	publishLeft()

	task.spawn(function()
		local asked, close = pcall(Spots.inner, found, centre)
		if asked and mine == generation then
			inner = close
		end
	end)
	print(
		string.format(
			"[EveryMan] %d players, the light at (%d, %d, %d), %d studs out at first",
			#order,
			centre.X,
			centre.Y,
			centre.Z,
			firstRadius
		)
	)
end

function EveryManService:onPrep()
	startedAt = serverNow()
	setGame(GA.RivalsFightAt, startedAt + EveryManConfig.CalmSeconds)
end

function EveryManService:onStage(entry: any)
	if not running then
		return
	end
	local stage = entry.wave
	if entry.index == 1 then
		open = true
		setGame(GA.LightAt, serverNow() + entry.lightIn)
		for _, one in order do
			local root = rootOf(one)
			if one.state == "In" and (not root or root.Anchored) then
				beginSafe(one) -- their body, or their map, is still on its way
			end
		end
		setGame(GA.RivalsOpen, true)
	end
	if stage.closing then
		closingAt = serverNow()
		lightStep = 0
		setGame(GA.LightFrom, firstRadius)
		setGame(GA.LightTo, firstRadius)
		setGame(GA.LightMoveAt, closingAt)
		setGame(GA.LightMoveEnds, closingAt)
		setGame(GA.LightAt, closingAt)
		setGame(GA.LightCentre, centre)
		setWaypoint(centre, LIGHT.Label)
	end
	if stage.last then
		final = true
		setGame(GA.LightLast, true)
		-- Whoever is not here has no life left to come back with.
		for _, one in table.clone(order) do
			if one.state == "Away" then
				out(one, "lost")
			end
		end
	end
	local inventory = Registry.find("InventoryService")
	for _, one in order do
		if inventory and one.state == "In" and isUp(one) then
			inventory:refillReserve(one.player, EveryManConfig.StageReserve, true)
		end
	end
end

-- Whether it is decided: one left, or none.
function EveryManService:isOver(): boolean
	if not running then
		return true
	end
	local least = if EveryManConfig.Debug.Solo and RunService:IsStudio() then 0 else 1
	return countIn() <= least
end

function EveryManService:stillIn(): number
	return countIn()
end

function EveryManService:hasRoom(): boolean
	return not running or countField() < GameModeConfig.EveryMan.MaxPlayers
end

-- Whether this one lost their connection and may still have their place back.
function EveryManService:isAway(userId: number): boolean
	local entry = if running then entries[userId] else nil
	return entry ~= nil and entry.state == "Away"
end

--[[ RoundService:letIn's answer in this mode: "in", or "watch". `door` is whether somebody new may
     still come in: until the first stage is over. ]]
function EveryManService:letIn(player: Player, door: boolean): string
	if not running then
		return "in" -- the round is still being set up, and is about to come to them
	end
	local survivors = survivorService()
	local entry = entries[player.UserId]
	if entry and entry.state ~= "Gone" then
		if entry.state == "Out" then
			return "watch"
		elseif entry.player == player then
			return "in"
		end
		-- Back after a lost connection: a new Player with the old one's name. (PlayerRemoving can come after this.)
		killsOf(entry)
		deathsOf(entry)
		entry.player = player
		if final then
			out(entry, "lost")
			return "watch"
		end
		local cost = if entry.state == "Away" and entry.fresh then 0 else 1
		entry.deaths += cost
		setPlayer(player, PA.Place, 0)
		setPlayer(player, PA.Beaten, entry.beaten)
		if entry.deaths >= GameConfig.Survivor.DeathsPerRound then
			out(entry, "lost")
			return "watch"
		end
		local spot = spotFor(entry)
		entry.state = "In"
		entry.spot = spot
		entry.hurtBy = nil
		entry.bodyless = os.clock()
		if open then
			beginSafe(entry)
		end
		survivors:returnSurvivor(
			player,
			Spots.frameAt(spot, centre),
			GameConfig.Survivor.StartHealth,
			entry.deaths,
			0
		)
		announce(string.format("%s is back.", entry.display))
		return "in"
	end

	if not door or not self:hasRoom() then
		return "watch"
	end
	entry = addEntry(player)
	entry.spot = spotFor(entry)
	survivors:setSpawnCFrame(player, Spots.frameAt(entry.spot, centre))
	if open then
		beginSafe(entry)
	end
	publishLeft()
	task.spawn(survivors.spawnSurvivor, survivors, player)
	announce(string.format("%s is in.", entry.display))
	return "in"
end

--[[ The end: everybody ranked, the first of them the winner. Whoever is still in comes first (on
     their feet, then lives, health, zombies), then the others, the later the better; two who
     fell in the same moment by their zombies. Somebody who left keeps the place, but never wins
     while anybody else is there to. ]]
function EveryManService:resolve(elapsed: number): any
	local list: { Entry } = {}
	for _, entry in order do
		if entry.state ~= "Gone" then
			table.insert(list, entry)
		end
	end
	if #list == 0 then
		list = table.clone(order) -- everybody walked out in the calm
	end
	local came: { [Entry]: number } = {}
	local health: { [Entry]: number } = {}
	local up: { [Entry]: number } = {}
	for index, entry in list do
		came[entry] = index
		killsOf(entry)
		deathsOf(entry)
		up[entry] = if entry.state == "In" and rootOf(entry) and isUp(entry) then 1 else 0
		local now = entry.player and entry.player:GetAttribute(PA.Health)
		health[entry] = if typeof(now) == "number" then now else 0
	end
	local function isIn(entry: Entry): boolean
		return entry.state ~= "Out" and entry.state ~= "Gone"
	end
	table.sort(list, function(a, b): boolean
		if isIn(a) ~= isIn(b) then
			return isIn(a)
		elseif isIn(a) then
			if up[a] ~= up[b] then
				return up[a] > up[b]
			elseif a.deaths ~= b.deaths then
				return a.deaths < b.deaths
			elseif health[a] ~= health[b] then
				return health[a] > health[b]
			end
		elseif a.outAt ~= b.outAt then
			return a.outAt > b.outAt
		end
		if a.kills ~= b.kills then
			return a.kills > b.kills
		end
		return came[a] < came[b]
	end)
	--[[ One moment is measured from the first to fall in it, after the sort: asked pair by pair
	     inside it, three deaths in a row could each beat the next in a ring. ]]
	local from = 1
	while from <= #list do
		local to = from
		if not isIn(list[from]) then
			while to < #list and list[from].outAt - list[to + 1].outAt <= SAME_MOMENT do
				to += 1
			end
		end
		if to > from then
			local moment = table.move(list, from, to, 1, {})
			table.sort(moment, function(a, b): boolean
				if a.kills ~= b.kills then
					return a.kills > b.kills
				elseif a.outAt ~= b.outAt then
					return a.outAt > b.outAt
				end
				return came[a] < came[b]
			end)
			table.move(moment, 1, #moment, from, list)
		end
		from = to + 1
	end
	if list[1] and list[1].left then
		for index, entry in list do
			if not entry.left and not entry.paid then
				table.insert(list, 1, table.remove(list, index) :: Entry)
				break
			end
		end
	end

	local places = {}
	for place, entry in list do
		entry.place = place
		setPlayer(entry.player, PA.Place, place)
		table.insert(places, {
			userId = entry.userId,
			name = entry.name,
			display = entry.display,
			place = place,
			beaten = entry.beaten,
			kills = entry.kills,
			left = entry.left,
		})
	end
	local winner = list[1]
	lastElapsed = elapsed
	verdict = {
		winner = if winner then winner.userId else 0,
		winnerName = if winner then winner.display else "",
		elapsed = elapsed,
		places = places,
	}
	-- Before the round's state goes out: every screen reads the name as that arrives.
	setGame(GA.RivalsWinner, verdict.winner)
	setGame(GA.RivalsOpen, false)
	return verdict
end

--[[ Everything this put into the world comes down. The verdict and the entries stay until the next
     round: the payouts and the poster ask for them after this. ]]
function EveryManService:stop()
	generation += 1 -- a prepare still looking for spots is over too: everybody may have quit in the middle of it
	if not running then
		return
	end
	running = false
	clearDrop()
	clearLight()
	setGame(GA.RivalsOpen, false)
	for _, entry in order do
		endSafe(entry)
		setPlayer(entry.player, PA.BackAt, 0)
	end
end

-- ── what the payouts ask ────────────────────────────────────────────────────

-- Whether this player won the round that has just ended; not one that was over too soon to count. nil: not in it.
function EveryManService:wonLastRound(player: Player): boolean?
	if not entries[player.UserId] then
		return nil
	end
	return verdict ~= nil and verdict.winner == player.UserId and lastElapsed >= EveryManConfig.WinCountsAfter
end

function EveryManService:tookPart(player: Player): boolean
	local entry = entries[player.UserId]
	return entry ~= nil and entry.state ~= "Gone"
end

--[[ Dollars for the place: less in a small field and in a short round, so that two friends who
     trade wins make less than two who play. Nothing for leaving. ]]
function EveryManService:payFor(player: Player): number
	local entry = entries[player.UserId]
	if not entry or entry.left or entry.paid or entry.state == "Gone" or entry.place < 1 then
		return 0
	end
	local field = math.clamp(countField(), 1, #EveryManConfig.FieldShare)
	local lasted = if verdict then lastElapsed else math.max(serverNow() - startedAt, 0)
	return math.floor(
		(EveryManConfig.PlacePay[entry.place] or 0)
			* EveryManConfig.FieldShare[field]
			* math.clamp(lasted / EveryManConfig.FullPayAfter, 0, 1)
	)
end

-- ── boot ────────────────────────────────────────────────────────────────────

function EveryManService:init()
	setGame(GA.RivalsOpen, false)
	setGame(GA.RivalsLeft, 0)
	setGame(GA.RivalsWinner, 0)
	setGame(GA.RivalsFightAt, 0)
	clearLight()
end

function EveryManService:start()
	local survivors = survivorService()
	if survivors then
		serviceTrove:add(survivors.damaged:connect(onHurt))
		serviceTrove:add(survivors.died:connect(onDied))
	end
	serviceTrove:connect(LeaveMatch.left, onLeave)
	serviceTrove:connect(Players.PlayerRemoving, onRemoving)

	-- Roblox gives every listener the event, so this costs their own services nothing.
	local function attacked(player: Player)
		self:attacked(player)
	end
	for _, name in { "FireWeapon", "SwingMelee", "ThrowItem", "RequestAbility" } do
		serviceTrove:connect(Remotes.Event[name].OnServerEvent, attacked)
	end
	serviceTrove:connect(Remotes.Event.TurretInput.OnServerEvent, function(player: Player, input: any)
		if typeof(input) == "table" and input.firing == true then
			attacked(player)
		end
	end)

	serviceTrove:connect(RunService.Heartbeat, function(delta: number)
		if not running then
			return
		end
		accumulator += delta
		if accumulator < TICK then
			return
		end
		accumulator = 0
		stepRound()
	end)
end

function EveryManService:destroy()
	self:stop()
	serviceTrove:destroy()
end

Registry.register("EveryManService", EveryManService)

return EveryManService
