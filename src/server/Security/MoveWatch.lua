--!nonstrict
--[[
	MoveWatch — whether a body goes where legs could have taken it.

	In Roblox a player's own machine moves their body and tells everybody where it is. That is what makes it feel
	immediate, and it is why a changed client can fly, run three times as fast or stand on the other side of a wall.
	This looks at every living survivor of a round a few times a second and notices four things:

	  Fast   further than their legs and everything that moves them honestly could take them in that time
	  Far    in another place between two looks
	  Air    in the air for long and not coming down
	  Wall   on the other side of something nobody walks through

	What it notices goes into the Watchbook, with how bad it was. That is all it does (WatchRules.Act = false), until
	enough evenings of real people have shown that nobody honest stands in there.

	── WHOSE BODY IT IS ────────────────────────────────────────────────────────
	Nearly everything in this game that throws, carries or puts down a survivor takes their body away from their machine
	first (SetNetworkOwner(nil)), because nothing else works, and gives it back afterwards. So the first question of each
	look is not where the body is but whose it is. Anchored, held by the server, in a seat, pinned, hanging, on its
	back in a Charger's arms: then it is moved by us, and nothing about it is its player's doing. A new way for a boss
	to throw somebody is known here without a word, as long as it does it that way.
	For the rest there is `excuse`. Whoever moves a body on purpose calls it; it costs nothing to call it as well.

	── A LINE THAT HANGS ───────────────────────────────────────────────────────
	A body that stands for three seconds because its player's line hangs, and then is thirty studs further, has walked
	them. So nothing here is measured from one look to the next. What somebody may have gone is reckoned from when their
	body last came to where it stood, and a whole way over six seconds. Two things tell the one from the other: whether
	other messages came from that player meanwhile (a dead line sends none), and whether it goes on and on.
	Meanwhile the server may leave the body where it was last heard of, or think it on in the way it went, through walls
	and into the air, until the next word comes and it leaps to where it is. So a body that stands or drifts straight on
	proves nothing by it. Only when it does something new, which is not a leap, is its line known to be alive, and what it
	did before that is held against it then and not sooner.
	And when the server itself is late, everybody starts anew.

	── WHAT GETS AWAY ──────────────────────────────────────────────────────────
	Somebody a fifth faster than allowed. Somebody who stands still for seconds, sends nothing, and is then where they
	could have walked to. Somebody who flies within arm's reach of a wall. That is meant: an honest player who is
	pulled about is worse than a cheat who gains a little.

	The numbers are WatchRules'. The scenarios are watch_honest, watch_lines, watch_cheats, watch_acts and watch_off.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local RigUtil = require(Shared.Util.RigUtil)
local Trove = require(Shared.Util.Trove)

local LeaveMatch = require(script.Parent.Parent.Round.LeaveMatch)
local SpawnApart = require(script.Parent.Parent.Survivors.SpawnApart)
local Watchbook = require(script.Parent.Watchbook)
local WatchRules = require(script.Parent.WatchRules)

local FAST, FAR, HEARD, AIR, WALL =
	WatchRules.Fast, WatchRules.Far, WatchRules.Heard, WatchRules.Air, WatchRules.Wall
local KINDS = Watchbook.Kinds
local PA = Attributes.Player
local STATE = Enums.SurvivorState
local FLAT = Vector3.new(1, 0, 1)
-- A body that has gone less than this from one look to the next stands.
local STILL = 0.02
local UP = Vector3.yAxis

--[[ On their own legs, or down on the floor. Everybody else is held by something, or not in it. ]]
local THEIRS = table.freeze({
	[STATE.Healthy] = true,
	[STATE.Hurt] = true,
	[STATE.Incapacitated] = true,
})

--[[ What the hands of somebody whose line is alive send. Only that something came, and when. ]]
local HANDS = table.freeze({
	"FireWeapon",
	"SwingMelee",
	"Shove",
	"ReloadWeapon",
	"SetAimState",
	"SetSprintState",
	"SetCrouchState",
	"SwitchSlot",
	"UseItem",
	"ThrowItem",
	"BeginInteract",
	"CancelInteract",
	"PingLocation",
	"WalrusInput",
})

-- One look at a body. The three sums run on for as long as it is watched without a break.
type Look = {
	t: number,
	at: Vector3,
	-- Since when it was there, which can be long before the look.
	since: number,
	-- How far it has gone over the ground, how far it may have, and how long it was too quick.
	way: number,
	may: number,
	quick: number,
	-- Whether it did something of its own in it (see A LINE THAT HANGS).
	new: boolean,
	-- Whether it leapt in it; and whether this look and the one before it both brought something new.
	leapt: boolean,
	steady: boolean,
	-- The most they were allowed for as long as they were there, in studs a second.
	top: number,
	-- How long they had only stood or drifted by then.
	owed: number,
}

type Watch = {
	player: Player,
	body: Model,
	root: BasePart,
	humanoid: Humanoid,
	nextLook: number,
	looks: { Look }, -- the newest last
	way: number,
	may: number,
	quick: number,
	-- Where it is, since when, and the most they were allowed meanwhile.
	at: Vector3,
	movedAt: number,
	-- Since when it has only stood or drifted. A hang may have begun then, long before a trail or a window does.
	quietFrom: number,
	-- And where it was then: the last place it is certain to have been at. With the most they were allowed since.
	sureAt: Vector3,
	sureFrom: number,
	sureTop: number,
	top: number,
	-- Which way it went in the last look, in studs a second, and when that was last another way than before.
	went: Vector3,
	newAt: number,
	-- How far it has drifted straight on since then, and the quickest look of that, in studs a second.
	drift: number,
	driftAt: number,
	-- Where it was when somebody else took it, and when.
	before: Vector3?,
	beforeAt: number,
	-- And what was certain of it by then: the line may have been dead long before (sureAt, sureFrom, sureTop).
	beforeSure: { at: Vector3, from: number, top: number }?,
	excusedTill: number,
	thrown: boolean,
	thrownAt: number,
	downed: boolean,
	peak: number,
	peakTill: number,
	slidTill: number,
	-- Seconds in the air: moving there, and hanging there or drifting straight on.
	air: number,
	hung: number,
	floor: boolean,
	-- Over a floor, but higher than they can stand on it: since when, how low and how high, and what they did there.
	low: { since: number, least: number, most: number, doings: number }?,
	-- Excused because a Tool of their own throws them, and what they have done in the air since (see `aloft`).
	own: boolean,
	up: { since: number, way: number, doings: number, new: boolean, shots: number, shotAt: number }?,
	heard: { number },
	-- Since when the line has been even.
	evenFrom: number,
	flungAt: number,
	-- Through a wall a moment ago: from where, and when.
	past: { from: Vector3, t: number }?,
	-- In the middle of a wall: from where they came into it, and when.
	within: { from: Vector3, t: number }?,
	-- The last place where they stood on a floor with nothing against them.
	good: CFrame?,
}

local MoveWatch = {}

local serviceTrove = Trove.new()
local watches: { [Player]: Watch } = {}
-- How often each account was noticed in this round. By account, because a dropped line is no way to be new.
local times: { [number]: number } = {}
local restTill = 0 -- the server was late: nobody is looked at before this
local frame = 1 / 60 -- how long a frame takes, on average

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local boxParams = OverlapParams.new()
boxParams.FilterType = Enum.RaycastFilterType.Exclude
boxParams.RespectCanCollide = true
boxParams.MaxParts = 1
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include
wallParams.RespectCanCollide = true
local nearParams = OverlapParams.new()
nearParams.FilterType = Enum.RaycastFilterType.Exclude
nearParams.RespectCanCollide = true
-- As far about somebody as a thing can be that has just thrown them.
local SHOVED_NEAR = Vector3.new(24, 24, 24)

--[[ Where a body is. Asked for here and nowhere else, so that a test can put a bad line in between. ]]
function MoveWatch.placeOf(root: BasePart): Vector3
	return root.Position
end

local function flatly(way: Vector3): number
	return (way * FLAT).Magnitude
end

-- How far it is to there on foot at the least. Down is no way: whoever falls is not walking.
local function onFoot(from: Vector3, to: Vector3): number
	local d = to - from
	return Vector3.new(d.X, math.max(d.Y - FAR.Hop, 0), d.Z).Magnitude
end

-- ── a trail ─────────────────────────────────────────────────────────────────

--[[ From here on, and nothing of what was before. What a body that has not moved yet is owed for standing there is
     kept, or a line that hung through all of it would be asked for its walk at once. ]]
local function start(w: Watch, at: Vector3, now: number)
	table.clear(w.looks)
	if (at - w.at).Magnitude > STILL then
		w.at, w.movedAt, w.top = at, now, 0
	end
	w.way, w.may, w.quick = 0, 0, 0
	w.air, w.hung = 0, 0
	w.low = nil
	w.past, w.within = nil, nil
	w.newAt, w.drift, w.driftAt = now, 0, 0
	table.insert(w.looks, {
		t = now,
		at = at,
		since = w.movedAt,
		way = 0,
		may = 0,
		quick = 0,
		new = false,
		leapt = false,
		steady = false,
		top = w.top,
		owed = now - w.quietFrom,
	})
end

local function lookAgo(w: Watch, now: number, seconds: number): Look
	local looks = w.looks
	for index = #looks, 1, -1 do
		if now - looks[index].t >= seconds then
			return looks[index]
		end
	end
	return looks[1]
end

--[[ Somebody else has it, or had it until now. ]]
local function letBe(w: Watch, at: Vector3, now: number, seconds: number, thrown: boolean)
	if now >= w.excusedTill and not w.thrown then
		w.before, w.beforeAt = w.at, math.max(w.movedAt, now - WatchRules.BeforeAt)
		w.beforeSure = { at = w.sureAt, from = w.sureFrom, top = w.sureTop }
	end
	w.excusedTill = math.max(w.excusedTill, now + seconds)
	if thrown then
		w.thrown, w.thrownAt = true, w.excusedTill
		w.own = false
		-- Where the server has them is certain as well. (When it was only late itself, that says nothing of where they are.)
		w.sureAt, w.sureFrom, w.sureTop = at, now, 0
	end
	start(w, at, now)
end

-- ── what they may ───────────────────────────────────────────────────────────

local function speedOf(w: Watch, now: number): number
	local walk = w.humanoid.WalkSpeed
	if walk >= w.peak or now > w.peakTill then
		w.peak, w.peakTill = walk, now + WatchRules.SpeedLasts
	end
	if w.player:GetAttribute(PA.IsSliding) == true then
		w.slidTill = now + WatchRules.SlideLasts
	end
	local speed = math.max(w.peak, WatchRules.SpeedLeast)
	return if now < w.slidTill then math.max(speed, GameConfig.Slide.SpeedMax) else speed
end

--[[ Whether nobody but their own machine moves this body just now. (Not asked of the Humanoid's Sit and PlatformStand:
     a changed client sets both on itself, to fly by. Whoever really sits has a seat, and whom a Charger carries is the
     server's.) ]]
local function isTheirs(w: Watch): boolean
	local root = w.root
	if root.Anchored or w.humanoid.SeatPart ~= nil then
		return false
	end
	local ok, owner = pcall(root.GetNetworkOwner, root)
	return ok and owner == w.player
end

--[[ How long ago the server last had a sign of life of them while their body did nothing new, which is since `since`; or
     nil when there was none: then the line may have hung for all of that. ]]
local function quietFor(w: Watch, since: number, now: number): number?
	local first, last, many = nil, nil, 0
	for index = #w.heard, 1, -1 do
		local t = w.heard[index]
		if t <= since then
			break
		elseif t < now - HEARD.NotLast then
			if first and first - t > HEARD.Gap then
				break
			end
			first, last, many = t, last or t, many + 1
		end
	end
	return if first and last and many >= HEARD.Many and last - first >= HEARD.Long then now - last else nil
end

-- ── what is under them ──────────────────────────────────────────────────────

--[[ Whether there is something to stand on, hold on to or lean on, and what is right under them. ]]
local function footing(w: Watch, at: Vector3): (boolean, RaycastResult?)
	local mine: { Instance } = { w.body }
	rayParams.FilterDescendantsInstances = mine
	rayParams.CollisionGroup = w.root.CollisionGroup
	local under = Workspace:Raycast(at, UP * -AIR.Below, rayParams)
	if under then
		return true, under
	end
	boxParams.FilterDescendantsInstances = mine
	boxParams.CollisionGroup = w.root.CollisionGroup
	return #Workspace:GetPartBoundsInBox(CFrame.new(at - UP * 1.5), AIR.Beside, boxParams) > 0, nil
end

-- How far down the floor may be for somebody who stands on it, and a little more.
local function legsOf(w: Watch): number
	return math.max(w.humanoid.HipHeight + w.root.Size.Y / 2, 3) + AIR.Legs
end

--[[ Whether what is under them is further down than they can stand on it, with nothing beside their legs either. Six studs
     up nothing of the horde reaches anybody, so this is worth as much to a cheat as flying is. ]]
local function hovers(w: Watch, at: Vector3, under: RaycastResult): boolean
	local legs = legsOf(w)
	if under.Distance <= legs then
		return false
	end
	-- (`footing` has just been asked, so the filters are theirs.)
	local size = Vector3.new(AIR.Beside.X, legs + 3, AIR.Beside.Z)
	boxParams.FilterDescendantsInstances = { w.body }
	boxParams.CollisionGroup = w.root.CollisionGroup
	if #Workspace:GetPartBoundsInBox(CFrame.new(at + UP * (3 - legs) / 2), size, boxParams) > 0 then
		return false
	end
	-- The ground itself (Terrain) is in no list of parts, and somebody can stand on the edge of it.
	for _, off in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if Workspace:Raycast(at + off * AIR.Edge, UP * -legs, rayParams) then
			return false
		end
	end
	return true
end

--[[ Whose machine moves this, if it is a player's. ]]
local function ownerOf(part: BasePart): Player?
	if part.Anchored then
		return nil
	end
	local ok, owner = pcall(part.GetNetworkOwner, part)
	return if ok then owner else nil
end

--[[ Whether something loose and solid is beside them (or was, where they were) that another player's machine moves. A
     changed one can give such a thing any speed it likes and throw or push somebody with it, and what comes of that is
     nothing they did. Asked only when something is about to be held against them. ]]
local function shoved(w: Watch, at: Vector3, was: Vector3): boolean
	nearParams.FilterDescendantsInstances = { w.body }
	nearParams.CollisionGroup = w.root.CollisionGroup
	for _, place in { at, was } do
		for _, part in Workspace:GetPartBoundsInBox(CFrame.new(place), SHOVED_NEAR, nearParams) do
			local owner = ownerOf(part)
			if owner and owner ~= w.player then
				return true
			end
		end
	end
	return false
end

--[[ Something loose of their own under their feet: whatever speed it says it has, their own machine said so. Not what
     belongs to the map, whose lifts and carts Roblox may leave to whoever is nearest. ]]
local function isOwnFloor(w: Watch, part: BasePart): boolean
	if ownerOf(part) ~= w.player then
		return false
	end
	local maps = Registry.find("MapService")
	local map = maps and maps:getCurrentRoot()
	return map == nil or not part:IsDescendantOf(map)
end

--[[ Water carries as well, and no part of it is under them. Asked before somebody is said to fly, not at every look. ]]
local function inWater(at: Vector3): boolean
	local terrain = Workspace.Terrain
	if not terrain then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	params.IgnoreWater = false
	local hit = Workspace:Raycast(at + UP * 60, UP * -(60 + AIR.Below), params)
	return hit ~= nil and hit.Material == Enum.Material.Water
end

--[[ Nor does every list of parts have the ground itself (Terrain) in it, and a very tall body has its feet further down than
     the box of `footing` goes. So before somebody is said to fly, the floor is looked for a step to each side as well, as
     far down as `far`: for somebody low over it that is their legs, or a floor they only hover over would do. ]]
local function onEdge(w: Watch, at: Vector3, far: number): boolean
	rayParams.FilterDescendantsInstances = { w.body }
	rayParams.CollisionGroup = w.root.CollisionGroup
	for _, off in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		if Workspace:Raycast(at + off * AIR.Edge, UP * -far, rayParams) then
			return true
		end
	end
	return false
end

-- ── through a wall ──────────────────────────────────────────────────────────

local function clear(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, wallParams) == nil
end

--[[ A way from the one side to the other that is no longer than `most`. First straight over it or past its end, which is
     what a corner is; and when there is none, square by square. Out of rays, there is one: who cannot be sure says so. ]]
local function wayRound(from: Vector3, to: Vector3, most: number): boolean
	local flat = (to - from) * FLAT
	local far = flat.Magnitude
	if far >= most then
		return false
	end
	local along = if far > 0.01 then flat.Unit else Vector3.xAxis
	local side = along:Cross(UP)
	local reach = math.sqrt(most * most - far * far) / 2
	local middle = (from + to) / 2
	for _, way in { side, -side, UP } do
		for share = 1, 3 do
			local off = way * (reach * share / 3)
			if way == UP and off.Y > FAR.Hop then
				break
			end
			if clear(from, middle + off) and clear(middle + off, to) then
				return true
			end
			-- And round the end of a thick one.
			if clear(from, from + off) and clear(from + off, to + off) and clear(to + off, to) then
				return true
			end
		end
	end

	local cell, rays = WALL.Cell, 0
	local wide = math.ceil(most / 2 / cell) + 1
	local seen: { [number]: boolean } = { [0] = true }
	local ring = { { x = 0, z = 0, gone = 0 } }
	while #ring > 0 do
		local nextRing = {}
		for _, spot in ring do
			local at = from + along * (spot.x * cell) + side * (spot.z * cell)
			if flatly(to - at) <= cell * 1.6 and clear(at, to) then
				return true
			end
			for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local x, z = spot.x + step[1], spot.z + step[2]
				local key = x * 4096 + z
				local gone = spot.gone + cell
				if seen[key] or math.abs(z) > wide or math.abs(x) > wide * 2 then
					continue
				end
				local on = from + along * (x * cell) + side * (z * cell)
				-- (On squares every slanting way is longer than it is, by two fifths at the most.)
				if gone + flatly(to - on) > most * 1.4 then
					continue
				end
				rays += 1
				if rays > WALL.Rays then
					return true
				end
				if clear(at, on) then
					seen[key] = true
					table.insert(nextRing, { x = x, z = z, gone = gone })
				end
			end
		end
		ring = nextRing
	end
	return false
end

--[[ A door can be shut behind somebody in the very moment they are through it, by whatever a map has for that. ]]
local function isDoor(part: BasePart): boolean
	local parent = part.Parent
	return string.find(string.lower(part.Name), "door", 1, true) ~= nil
		or (parent ~= nil and string.find(string.lower(parent.Name), "door", 1, true) ~= nil)
end

--[[ Whether the way from the last place to this one goes through the map; and whether it ends in the middle of something,
     which is no answer yet: then it is asked again from the same place at the next look. ]]
local function pastWall(w: Watch, from: Vector3, to: Vector3, speed: number, gap: number): (boolean, boolean)
	local way = to - from
	local far = flatly(way)
	if far < WALL.Least or way.Y > WALL.Rise + far or way.Y < WALL.Drop then
		return false, false
	end
	local maps = Registry.find("MapService")
	local map = maps and maps:getCurrentRoot()
	if not map then
		return false, false
	end
	wallParams.FilterDescendantsInstances = { map }
	wallParams.CollisionGroup = w.root.CollisionGroup
	local hit = Workspace:Raycast(from, way, wallParams)
	if not hit or not hit.Instance.Anchored or isDoor(hit.Instance) then
		return false, false
	end
	-- Both ways: a look that begins inside a thing does not see it, and whoever is in one has not come through it.
	if clear(to, from) then
		return false, true
	end
	local most = math.min(speed * FAR.Share * (gap + WALL.Late) + WALL.Spare, WALL.Longest)
	return not wayRound(from, to, math.max(most, far + WALL.Spare)), false
end

-- ── what is done about it ───────────────────────────────────────────────────

local function service(name: string): any
	return Registry.find(name)
end

--[[ Back to where they last stood with nothing against them, on the ground and with no speed. Taken from their machine
     first, as every move of a body in this game is, and given back when it has heard. False when there is no such
     place any more. ]]
local function putBack(w: Watch, now: number): boolean
	local good, root = w.good, w.root
	if not good then
		return false
	end
	rayParams.FilterDescendantsInstances = { w.body }
	rayParams.CollisionGroup = root.CollisionGroup
	if not Workspace:Raycast(good.Position, UP * -AIR.Below, rayParams) then
		w.good = nil
		return false
	end
	pcall(root.SetNetworkOwner, root, nil)
	w.body:PivotTo(SpawnApart.beside(good, w.player))
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	letBe(w, root.Position, now, WatchRules.Keep + WatchRules.Rest, false)
	task.delay(WatchRules.Keep, function()
		if root.Parent and not root.Anchored then
			-- Not out of the arms of something that has taken them meanwhile: that gives them back itself.
			local survivors = service("SurvivorService")
			if not survivors or not survivors:getPinnedBy(w.player) then
				pcall(root.SetNetworkOwnershipAuto, root)
			end
		end
	end)
	return true
end

--[[ Into the book, and, once that is allowed, put right. ]]
local function notice(w: Watch, kind: string, how: number, now: number)
	local counted = Watchbook.note(w.player, kind, how)
	if not counted or not WatchRules.Act then
		return
	end
	-- Back to where they stood is a help to somebody who was thrown. Being put out for it would be somebody else's doing.
	if kind == KINDS.Flung then
		putBack(w, now)
		return
	end
	local id = w.player.UserId
	times[id] = (times[id] or 0) + 1
	if times[id] >= WatchRules.OutAfter then
		times[id] = 0
		watches[w.player] = nil
		LeaveMatch.putOut(w.player)
	else
		putBack(w, now)
	end
end

-- ── one look ────────────────────────────────────────────────────────────────

--[[ Excused, because a Tool of the pack throws its owner by itself. It is used every second or two for as long as they
     like, so nothing else would ever be asked of whoever has one. But whoever is thrown goes up and comes down, a good
     deal more than AIR.Fall studs in AIR.Most seconds, however often they are thrown again on the way. ]]
local function aloft(w: Watch, at: Vector3, now: number)
	local last = w.looks[#w.looks]
	local gone = at - last.at
	local went = gone / math.max(now - last.t, 1e-3)
	local new = gone.Magnitude > STILL and (went - w.went).Magnitude > math.max(went.Magnitude * 0.02, 0.3)
	w.went = went
	local floor, under = footing(w, at)
	if floor and not (under and hovers(w, at, under)) then
		w.up = nil
		return
	end
	local up = w.up
	if not up then
		w.up = { since = now, way = 0, doings = 0, new = false, shots = 0, shotAt = now }
		return
	end
	up.way += math.abs(gone.Y)
	if new and up.new then
		up.doings += 1
	end
	up.new = new
	if gone.Magnitude > STILL then
		up.shots = 0
	end
	if up.way >= AIR.Fall then
		w.up = nil
	elseif now - up.since >= AIR.Most then
		-- (Or quite still while shot after shot of theirs comes in: their line is alive.)
		local soon = now - up.since <= AIR.Most * 1.5
		if (soon and up.doings >= AIR.OwnDoings) or up.shots >= AIR.OwnShots then
			w.up = nil
			if not inWater(at) and not onEdge(w, at, legsOf(w)) then
				notice(w, KINDS.Air, (now - up.since) / AIR.Most, now)
			end
		elseif not soon and up.shots == 0 then
			w.up = nil -- a little now and then is a poor line: from the beginning
		end
	end
end

--[[ Whether they could have come here on foot, from anywhere they were in these last seconds. Nil when they could, and
     otherwise how many times too far it is. ]]
local function tooFar(w: Watch, to: Vector3, speed: number, now: number): number?
	local quiet = quietFor(w, w.movedAt, now)
	local most = if quiet then quiet + HEARD.Spare else math.huge
	local ok, ping = pcall(w.player.GetNetworkPing, w.player)
	local spare = FAR.Spare + speed * math.clamp(if ok then ping else 0, 0, 1)
	local best = math.huge
	-- What they were allowed since then, and not what they are now: their wind may have run out on the way.
	local top = math.max(speed, w.top)
	local function from(place: Vector3, since: number): boolean
		local reach = top * FAR.Share * math.min(now - since, most) + spare
		local share = onFoot(place, to) / reach
		best = math.min(best, share)
		return share <= 1
	end
	if from(w.at, w.movedAt) then
		return nil
	end
	for index = #w.looks, 1, -1 do
		local look = w.looks[index]
		top = math.max(top, look.top)
		if from(look.at, look.since) then
			return nil
		end
	end
	-- And from where they last did something of their own, which can be longer ago than what is remembered of their way.
	top = math.max(top, w.sureTop)
	if from(w.sureAt, w.sureFrom) then
		return nil
	end
	--[[ Where somebody else took them from: their machine may not have heard of it yet. For as long as the body has not
	     stirred since, that is, however long: their line was dead before it was given back. ]]
	local unheard = now - w.excusedTill < WatchRules.BeforeLasts
		or (not quiet and w.newAt - w.thrownAt < WatchRules.Every * 2)
	if w.before and unheard and from(w.before, w.beforeAt) then
		return nil
	end
	local sure = w.beforeSure
	if sure and unheard and not quietFor(w, sure.from, now) then
		top = math.max(top, sure.top)
		if from(sure.at, sure.from) then
			return nil
		end
	end
	return best
end

local function look(w: Watch, state: string, now: number)
	local at = MoveWatch.placeOf(w.root)
	if not (at.Magnitude < 1e6) then
		return -- a place that is no number is nowhere, and DamageService and the void know what to do about it
	end
	local downed = state == STATE.Incapacitated
	if downed ~= w.downed then
		w.downed = downed
		letBe(w, at, now, WatchRules.Rest, false)
	end
	if not THEIRS[state] or not isTheirs(w) then
		letBe(w, at, now, WatchRules.Rest, true)
		return
	end
	if now < w.excusedTill then
		if w.own then
			aloft(w, at, now)
		end
		start(w, at, now)
		return
	end
	local last = w.looks[#w.looks]
	local gone = at - last.at
	local moved = gone.Magnitude > STILL
	local under: RaycastResult? = nil
	if moved or not w.floor then
		w.floor, under = footing(w, at)
	end
	if w.thrown then
		if w.floor or now - w.thrownAt > WatchRules.ThrownMost then
			w.thrown, w.thrownAt = false, now
		end
		if w.thrown and w.own then
			aloft(w, at, now)
		end
		start(w, at, now)
		return
	end

	w.up = nil
	local dt = math.max(now - last.t, 1e-3)
	local speed = speedOf(w, now)
	local step = flatly(gone)

	--[[ On something that moves by itself, a boss's back or whatever a map has, they are carried and do not run. On it, and
	     not six studs over the heads of a horde that runs. ]]
	if
		under
		and under.Instance.AssemblyLinearVelocity.Magnitude > 4
		and not hovers(w, at, under)
		and not isOwnFloor(w, under.Instance :: BasePart)
	then
		start(w, at, now)
		return
	end

	-- Far
	local gap = now - w.movedAt
	if onFoot(last.at, at) >= FAR.Step + speed * math.max(dt - 0.3, 0) then
		local how = tooFar(w, at, speed, now)
		if how then
			local flung = w.root.AssemblyLinearVelocity.Magnitude >= onFoot(last.at, at) / dt * FAR.Flung
			if flung then
				local again = now - w.flungAt <= FAR.FlungAgain
				w.flungAt = now
				letBe(w, at, now, WatchRules.Rest, true)
				-- (Whoever flies as fast as that does not come down again.)
				w.own = true
				if again then
					notice(w, KINDS.Flung, how, now)
				end
				return
			end
			start(w, at, now)
			notice(w, KINDS.Far, how, now)
			return
		end
		-- They have walked it. It is no speed they had in this look.
		step = 0
	end

	--[[ Something new: another way or another speed than in the look before. A body that stands, and one that drifts
	     straight on at one speed, may be what the server makes of a line that hangs. A leap may be the end of one. ]]
	local went = gone / dt
	local leapt = gone.Magnitude > speed * FAR.Share * dt + WALL.Leap
	local swung = (went - w.went).Magnitude > speed * WALL.Swing
	local turned = moved and (went - w.went).Magnitude > math.max(went.Magnitude * 0.02, 0.3)
	local new = turned and not leapt
	--[[ Two of them one right after the other, or two leaps, each another way. A line that brings a place now and then does
	     not do that, and somebody who hops can be at the same height each time it does: they seem to hang there. ]]
	local steady = (new and last.new) or (turned and leapt and last.leapt)
	w.went = went
	if new then
		w.newAt = now
	end
	local quietFrom = w.quietFrom
	if new or leapt then
		w.quietFrom = now
	end
	w.sureTop = math.max(w.sureTop, speed)
	if new then
		w.sureAt, w.sureFrom, w.sureTop = at, now, speed
	end

	-- Wall. (Whatever ends a while of standing or drifting may be the end of a hang.)
	if leapt or (new and now - quietFrom > WALL.Gap and not quietFor(w, quietFrom, now)) then
		w.evenFrom = now + WALL.Even
	end
	local past = w.past
	if past then
		--[[ Still behind it a moment later, on a line that is alive? A body the server had only thought on is back where it
		     is as soon as the next word of it comes in: in a leap, or, after a short hang, with a jerk. ]]
		if leapt or swung or now - past.t > WALL.Forget then
			w.past = nil
		elseif now - past.t >= WALL.Sure and w.newAt > past.t then
			w.past = nil
			if not clear(past.from, at) then
				start(w, at, now)
				if not shoved(w, at, past.from) then
					notice(w, KINDS.Wall, 1, now)
				end
				return
			end
		end
	elseif new and last.new and not swung and step > 0 and now >= w.evenFrom then
		-- (Both ends of it are places they were seen to go to themselves.)
		local from, since = last.at, now - math.min(gap, WALL.Gap)
		local within = w.within
		if within and now - within.t <= WALL.Within then
			from, since = within.from, within.t
		end
		local through, inside = pastWall(w, from, at, speed, now - since)
		w.within = if inside then { from = from, t = since } else nil
		if through then
			w.past = { from = from, t = now }
		end
	end

	--[[ A drift that ends in a leap or a jerk was only the server's idea of them. The way there and the way back are no
	     way they have gone. Unless it was quicker than their legs already, which no idea of the server's is. ]]
	if leapt or swung then
		if w.drift > 0 then
			local top = speed
			for _, look in w.looks do
				top = math.max(top, look.top)
			end
			if w.driftAt <= top * FAST.QuickAt then
				w.way -= w.drift * 2
			end
		end
		w.drift, w.driftAt = 0, 0
	elseif new then
		w.drift, w.driftAt = 0, 0
	elseif moved then
		w.drift += step
		w.driftAt = math.max(w.driftAt, step / dt)
	end

	-- the sums
	w.way += step
	w.may += speed * dt
	-- (Drifting on at the speed they had, after WalkSpeed has fallen here, is not running.)
	local quick = (new or leapt) and step / dt > speed * FAST.QuickAt and dt < FAST.LongLook and w.air < 0.9
	if quick and shoved(w, at, last.at) then
		letBe(w, at, now, WatchRules.Rest, true)
		return
	elseif quick then
		w.quick += dt
	end
	if moved then
		w.at, w.movedAt, w.top = at, now, 0
	end
	w.top = math.max(w.top, speed)
	local looks = w.looks
	table.insert(looks, {
		t = now,
		at = at,
		since = w.movedAt,
		way = w.way,
		may = w.may,
		quick = w.quick,
		new = new,
		leapt = leapt,
		steady = steady,
		top = w.top,
		owed = now - w.quietFrom,
	})
	while #looks > 2 and now - looks[1].t > WatchRules.Remember do
		table.remove(looks, 1)
	end

	-- Fast
	if quick then
		local lately = lookAgo(w, now, FAST.Lately)
		if w.quick - lately.quick >= FAST.Quick then
			local then_ = lookAgo(w, now, FAST.Window)
			-- (What they had not been seen to walk by the start of it, or were just making up for then, is owed to them.)
			local owed = 0
			for _, look in looks do
				if look.t <= then_.t and look.t >= then_.t - FAST.MakesUp then
					owed = math.max(owed, math.max(look.top, speed) * math.min(look.owed, FAST.Owed))
				end
			end
			local way = w.way - then_.way
			local may = w.may - then_.may + owed
			if way > may * FAST.Share + FAST.Spare then
				local how = (w.way - lately.way) / math.max(w.may - lately.may, 1)
				start(w, at, now)
				notice(w, KINDS.Fast, how, now)
				return
			end
		end
	end

	-- Air
	if w.floor then
		w.air, w.hung = 0, 0
	elseif turned then
		-- (After a hang the body may glide to where it is, through the air as well.)
		if w.hung > WALL.Gap then
			w.air = math.max(w.air - FAST.MakesUp, 0)
		end
		w.air += math.min(dt, 0.3)
		w.hung = 0
	else
		w.hung += dt
	end
	if w.air >= AIR.Most and steady then
		local second = lookAgo(w, now, 1)
		-- (Enough of that second is their own doing: of a line that jerks this says nothing.)
		local doings = 0
		for index = #looks, 1, -1 do
			if looks[index].t < second.t then
				break
			elseif looks[index].steady then
				doings += 1
			end
		end
		if
			doings >= AIR.Doings
			and second.at.Y - at.Y < AIR.Fall
			and not inWater(at)
			and not onEdge(w, at, AIR.Below)
		then
			notice(w, KINDS.Air, w.air / AIR.Most, now)
			return
		end
	elseif w.hung >= AIR.Hangs then
		-- (Since it began to hang there, and not since it last did something slowly: it may have leapt meanwhile.)
		local quiet = quietFor(w, math.max(w.newAt, now - w.hung), now)
		if (quiet and quiet < AIR.Still) or w.hung >= AIR.Silent then
			if not inWater(at) and not onEdge(w, at, AIR.Below) then
				notice(w, KINDS.Air, w.hung / AIR.Still, now)
				return
			end
		end
	end

	-- And low over a floor or a crowd, at one height. (Whoever hops goes up and down by twice as much as `Bob`.)
	if moved then
		if w.floor and not (under and hovers(w, at, under)) then
			w.low = nil
		elseif not w.low then
			w.low = { since = now, least = at.Y, most = at.Y, doings = 0 }
		end
	end
	local low = w.low
	if low then
		low.least, low.most = math.min(low.least, at.Y), math.max(low.most, at.Y)
		if steady then
			low.doings += 1
		end
		if low.most - low.least > AIR.Bob then
			w.low = nil
		elseif now - low.since >= AIR.Low then
			local quiet = if low.doings < AIR.LowDoings then quietFor(w, w.movedAt, now) else nil
			local still = quiet ~= nil and quiet < AIR.Still and now - w.movedAt >= AIR.Hangs
			if
				(low.doings >= AIR.LowDoings or still)
				and not inWater(at)
				and not onEdge(w, at, legsOf(w))
			then
				local long = now - low.since
				w.low = nil
				notice(w, KINDS.Air, long / AIR.Low, now)
				return
			elseif moved then
				w.low = nil -- (as in `aloft`)
			end
		end
	end

	-- And a place to go back to, when there is nothing against them.
	if
		under
		and not w.past
		and not w.low
		and not downed
		and under.Normal.Y > 0.7
		and under.Instance.Anchored
		and w.quick == lookAgo(w, now, FAST.Lately).quick
	then
		w.good = CFrame.new(at) * CFrame.Angles(0, math.rad(w.root.Orientation.Y), 0)
	end
end

-- ── everybody ───────────────────────────────────────────────────────────────

local function watchOf(player: Player, now: number): Watch?
	local body = player.Character
	local w = watches[player]
	if w and w.body == body and w.root.Parent then
		return w
	end
	local root = body and RigUtil.getRoot(body)
	local humanoid = body and body:FindFirstChildOfClass("Humanoid")
	if not body or not root or not humanoid or not body:IsDescendantOf(Workspace) then
		watches[player] = nil
		return nil
	end
	local at = MoveWatch.placeOf(root)
	local fresh: Watch = {
		player = player,
		body = body,
		root = root,
		humanoid = humanoid,
		nextLook = now,
		looks = {},
		way = 0,
		may = 0,
		quick = 0,
		at = at,
		movedAt = now,
		quietFrom = now,
		sureAt = at,
		sureFrom = now,
		sureTop = 0,
		top = 0,
		went = Vector3.zero,
		newAt = now,
		drift = 0,
		driftAt = 0,
		before = nil,
		beforeAt = 0,
		beforeSure = nil,
		excusedTill = now + WatchRules.NewBody,
		thrown = true,
		thrownAt = now + WatchRules.NewBody,
		downed = false,
		peak = 0,
		peakTill = 0,
		slidTill = 0,
		air = 0,
		hung = 0,
		floor = false,
		low = nil,
		own = false,
		up = nil,
		heard = {},
		evenFrom = 0,
		flungAt = -math.huge,
		past = nil,
		within = nil,
		good = nil,
	}
	start(fresh, at, now)
	watches[player] = fresh
	Watchbook.played(player)
	return fresh
end

local function isOn(): boolean
	local round = service("RoundService")
	return WatchRules.Enabled
		and round ~= nil
		and round:isRunning()
		and Workspace:GetAttribute(Attributes.Game.Paused) ~= true
end

local wasOn = false
local function lookRound(dt: number)
	local on = isOn()
	if not on then
		if wasOn then
			table.clear(watches)
		end
		wasOn = false
		return
	end
	wasOn = true
	local now = os.clock()
	frame += (dt - frame) * math.min(dt, 1)
	if dt > WatchRules.Hitch then
		restTill = now + WatchRules.HitchRest
	elseif frame > WatchRules.SlowFrame then
		restTill = math.max(restTill, now + 0.1)
	end
	local survivors = service("SurvivorService")
	if not survivors then
		return
	end
	for _, player in Players:GetPlayers() do
		local known = watches[player]
		if known and now < known.nextLook then
			continue
		end
		local state = survivors:getState(player)
		if state == STATE.Spectating or state == STATE.Dead then
			watches[player] = nil
			continue
		end
		local w = watchOf(player, now)
		if not w then
			continue
		end
		w.nextLook = now + WatchRules.Every
		if now < restTill then
			letBe(w, MoveWatch.placeOf(w.root), now, 0, false)
			continue
		end
		look(w, state, now)
	end
end

--[[ The server is about to move this body, or lets it be moved: nothing it does counts for so many seconds, nor for as
     long as it is still in the air from it after that. `why` is for whoever reads the call. `own` when it is not the
     server that moves it but something in their hand, which they can use as often as they like: then it is still
     looked at whether they come down again. ]]
function MoveWatch:excuse(player: Player, seconds: number, _why: string?, own: boolean?)
	local w = watches[player]
	if not w or w.body ~= player.Character then
		return -- a new body is excused by itself
	end
	local up, now = if own and w.own then w.up else nil, os.clock()
	letBe(w, MoveWatch.placeOf(w.root), now, seconds, true)
	w.own, w.up = own == true, up
	-- (What has waited on a line comes in all at once, and is one.)
	if up and now - up.shotAt >= 1 then
		up.shots, up.shotAt = up.shots + 1, now
	end
end

--[[ Where everybody stands, a line each, for the tester (FL_DebugTest = "Watch"). `argument` is On, Off or Act, which
     set the two switches of this server until it closes. ]]
function MoveWatch:test(_key: string, argument: string?): (string, string)
	local ask = string.lower(argument or "")
	if ask == "act" then
		WatchRules.Enabled, WatchRules.Act = true, true
	elseif ask == "on" then
		WatchRules.Enabled, WatchRules.Act = true, false
	elseif ask == "off" then
		WatchRules.Enabled, WatchRules.Act = false, false
	elseif ask ~= "" then
		return "refused", "it is Watch, Watch:on, Watch:act or Watch:off"
	end
	local lines = {
		string.format(
			"the watch is %s, and %s",
			if WatchRules.Enabled then "on" else "off",
			if WatchRules.Act then "puts back whoever it notices" else "only counts"
		),
	}
	for _, player in Players:GetPlayers() do
		local w = watches[player]
		local words = {}
		for kind, entry in Watchbook.of(player) or {} do
			table.insert(words, string.format("%s x%d (worst %.1f)", kind, entry.count, entry.worst))
		end
		table.sort(words)
		table.insert(
			lines,
			string.format(
				"%s: %s; %s",
				player.Name,
				if not w
					then "not looked at"
					elseif os.clock() < w.excusedTill or w.thrown then "excused just now"
					else string.format("looked at, may go %.0f studs a second", speedOf(w, os.clock())),
				if #words > 0 then table.concat(words, ", ") else "nothing noted"
			)
		)
	end
	return "done", table.concat(lines, "\n    ")
end

function MoveWatch:init() end

function MoveWatch:start()
	-- Whoever goes takes their page along, whether anybody is watched or not: others write into the book as well.
	serviceTrove:connect(Players.PlayerRemoving, function(player: Player)
		watches[player] = nil
		Watchbook.forget(player)
	end)
	serviceTrove:connect(Workspace:GetAttributeChangedSignal(Attributes.Game.RoundState), function()
		if Workspace:GetAttribute(Attributes.Game.RoundState) == Enums.RoundState.Starting then
			table.clear(times)
		end
	end)
	for _, name in HANDS do
		serviceTrove:connect(Remotes.Event[name].OnServerEvent, function(player: Player)
			local w = watches[player]
			if not w then
				return
			end
			local now, heard = os.clock(), w.heard
			-- Five a second are as good as fifty, and a flood costs nothing.
			if #heard > 0 and now - heard[#heard] < 0.2 then
				return
			end
			table.insert(heard, now)
			if #heard > 40 then
				table.remove(heard, 1)
			end
		end)
	end
	serviceTrove:connect(RunService.Heartbeat, lookRound)
end

function MoveWatch:destroy()
	serviceTrove:destroy()
	table.clear(watches)
	table.clear(times)
end

Registry.register("MoveWatch", MoveWatch)

return MoveWatch
