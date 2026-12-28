--!nonstrict
--[[
	Tearing — wood in the way of a body: seen, and torn down.

	A special claws at wood as it claws at anything. A Common in Classic does something of its own: it goes up to the
	planks, gets both hands behind one, hauls at it and rips it off. Every screen draws that for itself (client
	Effects/InfectedMotion.tear) from a count, Attributes.Infected.Tear, one for each haul, and the wood gives in the
	moment the hands come free. A haul takes as long as a claw and its rest together, so wood lasts as long as it did.

	── WHERE THEY STAND ────────────────────────────────────────────────────────
	Bodies of the horde pass through each other, and all of them come for the same door. So each has a place at the
	wood, given out by BarricadeService:claimPlace: up to three side by side with their hands on it, the rest behind
	them in the gaps, reaching over their shoulders. The spots are numbered:

	        8 . . 7 . . 6         the row behind
	          3 . . 1 . . 2       the front row, 1 in the middle (two of them: 2 and 3)
	        ===================   the wood

	and 11 on for the same on its other side. Whoever finds no place waits a few steps behind until one is free.

	── WHAT IT COSTS ───────────────────────────────────────────────────────────
	InfectedBrain calls step() every tick of every body on its way to somebody. A body with no wood near it is through
	after one comparison, and five times a second after a look at a short list of numbers (BarricadeService:isNear).
	Only one that is near some asks where the wood is, and no more often than PROBE_INTERVAL.

	The state is the brain's: `woodAt`, `woodNear`, `woodProbeAt`, `woodGivenUp` and `tearing`, the place it has.
	`tearing` is nil for everybody who tears at nothing, and brain:_cancelSwing gives a place back.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BarricadeConfig = require(Shared.Config.BarricadeConfig)
local ClassicConfig = require(Shared.Config.ClassicConfig)
local Enums = require(Shared.Enums)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local WildWood = require(script.Parent.Parent.Level.WildWood)

local Tearing = {}

local HAUL = ClassicConfig.Tear.Haul

-- How often a body asks whether there is wood about, and, near some, whether it is in its way.
local LOOK_INTERVAL = 0.2
local PROBE_INTERVAL = 0.15
-- A Common's root over the floor, which is what a waypoint lies on.
local ROOT_HEIGHT = 3

-- The rows, in studs from the middle of the wood: arm's length, and behind the one in front.
local FRONT = 2
local BEHIND = 3.7
-- A body is two studs wide. So far apart they stand, and so far from the end of the wood.
local SIDE_BY_SIDE = 2.2
local FROM_END = 1
-- A plank goes over the opening it is nailed across by as much on both sides (Level/BoardService).
local OVERLAP = 0.5
local OTHER_SIDE = 10
-- Where one without a place stops, and what counts as having got there.
local WAIT_AT = 5.6
local THERE = 0.4
-- One that is held up on its way (another body's place, a car) tears from where it is after this long.
local HELD_UP = 0.35
local WALK_MOST = 2.5
-- How often one at the wood asks whether this is still its way.
local REVIEW_MIN, REVIEW_MAX = 1.6, 2.6
local ASK_AGAIN = 0.4
-- After two hauls that found nothing it leaves the wood alone for so long.
local MISSES = 2
local SULK = 3
-- One in so many hauls comes with a voice.
local VOICE_EVERY = 3

-- What no plank holds up: the whole set goes in one blow.
local SMASHES = table.freeze({
	[Enums.Infected.Tank] = true,
	[Enums.Infected.Metallic] = true,
	[Enums.Infected.BacteriaMonster] = true,
})

local random = Random.new()

local function reachOf(brain: any): number
	return math.min(brain.definition.attack.range + BarricadeConfig.ReachBonus, BarricadeConfig.ProbeRange)
end

--[[ Where it looks from: as high over the floor as a Common's root. From the middle of a boss
     one looks over the top of a set of boards. ]]
function Tearing.eyeOf(brain: any): Vector3
	local scale = brain.definition.scale or 1
	return brain.root.Position - Vector3.new(0, math.max(scale - 1, 0) * ROOT_HEIGHT, 0)
end

-- Whether nothing at all stands between it and there: no wall and no wood.
local function seesClear(brain: any, goal: Vector3): boolean
	return RaycastUtil.hasLineOfSight(brain.root.Position, goal, brain:_sightIgnore(), "Infected")
		and not Tearing.isShut(brain, goal)
end

--[[
	The wood in the way, and what was being looked at when it was found.

	A body that follows a path is asked along the path: a door round the corner is not on the
	line to whoever is behind it, and the boards on that line are none of its business while
	its way leads round them. The line itself is asked when it walks straight, and first of all
	when its victim is `close` enough to be clawed: nobody is clawed through a door, and with
	nothing in between there is somebody better to claw than wood.
]]
local function probe(brain: any, barricades: any, goal: Vector3, close: boolean): (BasePart?, Vector3?)
	local reach = reachOf(brain)
	local from = Tearing.eyeOf(brain)
	if close then
		local wood = barricades:blocking(from, goal, reach)
		if wood then
			return wood, goal
		elseif seesClear(brain, goal) then
			return nil, nil
		end
	end
	local points = brain.waypoints
	local index = brain.waypointIndex
	if points and points[index] then
		local at, left = from, reach
		for step = index, math.min(index + 2, #points) do
			local to = points[step].Position + Vector3.new(0, ROOT_HEIGHT, 0)
			local far = (to - at).Magnitude
			if far > 0.5 then
				local wood = barricades:blocking(at, to, left)
				if wood then
					return wood, to
				end
				left -= far
				if left < 0.5 then
					break
				end
				at = to
			end
		end
		return nil, nil
	end
	local wood = barricades:blocking(from, goal, reach)
	return wood, if wood then goal else nil
end

-- ── the spots ───────────────────────────────────────────────────────────────

--[[ The wood as the spots see it: its middle, the way along it, the way out of it towards
     `here`, which side that is, how thick it is and how wide the opening. Nil for wood that
     lies flat. ]]
local function layOf(part: BasePart, here: Vector3): any
	local frame, size = part.CFrame, part.Size
	-- The way through it is its thinnest side that is not up or down.
	local across, thick = nil, math.huge
	for _, axis in { { frame.XVector, size.X }, { frame.YVector, size.Y }, { frame.ZVector, size.Z } } do
		if math.abs(axis[1].Y) < 0.7 and axis[2] < thick then
			across, thick = axis[1], axis[2]
		end
	end
	if not across then
		return nil
	end
	local through = Vector3.new(across.X, 0, across.Z).Unit
	local along = Vector3.new(-through.Z, 0, through.X)
	local wide = math.abs(frame.XVector:Dot(along)) * size.X
		+ math.abs(frame.YVector:Dot(along)) * size.Y
		+ math.abs(frame.ZVector:Dot(along)) * size.Z
	local side = if (here - part.Position):Dot(through) >= 0 then 1 else -1
	return {
		middle = part.Position,
		along = along,
		out = through * side,
		side = side,
		thick = thick,
		wide = wide,
	}
end

--[[ How many stand in front, and the spots of one side: how far along, and how far out. ]]
local function spotsOf(lay: any, isSet: boolean): { [number]: Vector2 }
	local half = lay.wide * 0.5 - FROM_END - (if isSet then OVERLAP else 0)
	local front = math.clamp(math.floor(half * 2 / (FROM_END * 2)) + 1, 1, 3)
	local apart = if front > 1 then math.clamp(half * 2 / (front - 1), FROM_END * 2, SIDE_BY_SIDE) else 0
	local near, far = lay.thick * 0.5 + FRONT, lay.thick * 0.5 + BEHIND
	local spots = {}
	if front == 1 then
		spots[1] = Vector2.new(0, near)
		spots[6] = Vector2.new(SIDE_BY_SIDE * 0.5, far)
		spots[8] = Vector2.new(-SIDE_BY_SIDE * 0.5, far)
	elseif front == 2 then
		spots[2] = Vector2.new(apart * 0.5, near)
		spots[3] = Vector2.new(-apart * 0.5, near)
		spots[6] = Vector2.new(apart, far)
		spots[7] = Vector2.new(0, far)
		spots[8] = Vector2.new(-apart, far)
	else
		spots[1] = Vector2.new(0, near)
		spots[2] = Vector2.new(apart, near)
		spots[3] = Vector2.new(-apart, near)
		spots[6] = Vector2.new(apart * 0.5, far)
		spots[8] = Vector2.new(-apart * 0.5, far)
	end
	return spots
end

local function placeOf(lay: any, spot: Vector2, height: number): Vector3
	local at = lay.middle + lay.along * spot.X + lay.out * spot.Y
	return Vector3.new(at.X, height, at.Z)
end

--[[ Asks for a place at this wood. The front row first, and in each row the spot that is
     nearest; none that has no floor. ]]
local function claim(brain: any, barricades: any, wood: BasePart): any
	local here = brain.root.Position
	local lay = layOf(wood, here)
	if not lay then
		return nil
	end
	local spots = spotsOf(lay, wood.Parent ~= nil and wood.Parent:HasTag(Attributes.BoardsTag))
	local shift = if lay.side > 0 then 0 else OTHER_SIDE
	local wishes, far = {}, {}
	for number, spot in spots do
		local wish = number + shift
		far[wish] = (placeOf(lay, spot, here.Y) - here).Magnitude + (if number >= 6 then 100 else 0)
		table.insert(wishes, wish)
	end
	table.sort(wishes, function(a: number, b: number): boolean
		return if far[a] ~= far[b] then far[a] < far[b] else a < b
	end)
	local ok, plank, spot = barricades:claimPlace(wood, brain.model, wishes)
	if not ok then
		return nil
	end
	local at = if spot then placeOf(lay, spots[spot - shift], here.Y) else here
	if not brain:_hasFloor(at, ROOT_HEIGHT) then
		at = here
	end
	return { part = plank, at = at, inward = -lay.out }
end

-- ── at the wood ─────────────────────────────────────────────────────────────

--[[ Gives the place back. Called with every swing that is cut short (InfectedBrain:_cancelSwing),
     by a body that dies, and by one whose way is another by now. ]]
function Tearing.drop(brain: any)
	local place = brain.tearing
	if not place then
		return
	end
	brain.tearing = nil
	brain.moveIssued = nil
	brain:_leavePlace()
	local barricades = Registry.find("BarricadeService")
	if barricades and place.part then
		barricades:freePlace(nil, brain.model)
	end
end

-- Stands where it is. Not brain:stop(), which throws its path away.
local function stand(brain: any)
	if not brain.standing or brain.moveIssued then
		brain.standing = true
		brain.moveIssued = nil
		brain.humanoid:MoveTo(brain.root.Position)
	end
end

local function face(brain: any, inward: Vector3, dt: number)
	brain:faceTowards(brain.root.Position + inward * 6, dt)
end

--[[ One haul: the hands are on it for HAUL seconds, and then it gives. ]]
local function haul(brain: any, place: any, now: number)
	brain.swinging = true
	brain.walkingSwing = false
	brain.windupEnds = now + HAUL
	brain.barricade = place.part
	brain.barricadeAim = brain.root.Position + place.inward * 6
	brain:_setState(brain.State.Attack)
	-- It knows that somebody is in there. Going by its eyes it would forget them behind a shut door.
	brain.lastAwareAt = now
	place.hauls += 1
	brain.hauls = (brain.hauls or 0) % 1000 + 1
	brain.model:SetAttribute(Attributes.Infected.Tear, brain.hauls)
	if place.hauls % VOICE_EVERY == 1 then
		local audio = Registry.find("AudioService")
		if audio then
			audio:play("Infected", "CommonAttack", brain.root)
		end
	end
end

--[[ And its end (InfectedBrain:_landBarricadeSwing). By the part it has its hands on, not by
     whatever a cast finds first: that is what comes off. ]]
function Tearing.land(brain: any, now: number)
	local attack = brain.definition.attack
	local place = brain.tearing
	brain.swinging = false
	brain.barricade = nil
	brain.barricadeAim = nil
	brain.attackReadyAt = now + math.max(attack.windup + attack.cooldown - HAUL, 0.1)
	brain:_setState(brain.State.Chase)

	local barricades = Registry.find("BarricadeService")
	local part = place.part
	if not barricades or not barricades:isBarricade(part) then
		return -- Somebody else had it off first.
	end
	local here = Tearing.eyeOf(brain)
	local half = part.Size * 0.5
	local inside = part.CFrame:PointToObjectSpace(here)
	local nearest = part.CFrame:PointToWorldSpace(
		Vector3.new(
			math.clamp(inside.X, -half.X, half.X),
			math.clamp(inside.Y, -half.Y, half.Y),
			math.clamp(inside.Z, -half.Z, half.Z)
		)
	)
	if (nearest - here).Magnitude > reachOf(brain) then
		place.misses += 1
		if place.misses >= MISSES then
			brain.woodGivenUp = now + SULK
			Tearing.drop(brain)
		end
		return
	end
	place.misses = 0
	barricades:damage(part, brain.attackDamage * BarricadeConfig.InfectedDamageScale, here)
end

--[[ Whether the wood is still in its way. It stands there with its path in its pocket, so it asks
     for a new one now and then, as it would on the way; and `goal` can have come round to this
     side, where nothing is in between any more. ]]
local function isStillTheWay(brain: any, barricades: any, goal: Vector3): boolean
	if seesClear(brain, goal) then
		brain.waypoints = nil
		return false
	end
	local wood = probe(brain, barricades, goal, false)
	brain:_requestPath(goal)
	return wood ~= nil
end

local function atPlace(
	brain: any,
	barricades: any,
	goal: Vector3,
	now: number,
	dt: number,
	close: boolean
): boolean
	local place = brain.tearing

	if now >= place.askAt then
		place.askAt = now + 1
		local ok, plank = barricades:claimPlace(place.part, brain.model)
		if ok then
			place.part = plank
		end
	end
	if not barricades:isBarricade(place.part) then
		-- That one is off. If there is another behind or beside it the next look finds it.
		Tearing.drop(brain)
		brain.woodProbeAt = 0
		return false
	end
	if close and now >= place.closeAt then
		-- Somebody has come within its reach on this side.
		place.closeAt = now + ASK_AGAIN
		if seesClear(brain, goal) then
			brain.waypoints = nil
			Tearing.drop(brain)
			return false
		end
	end
	if now >= place.reviewAt then
		place.reviewAt = now + random:NextNumber(REVIEW_MIN, REVIEW_MAX)
		if not isStillTheWay(brain, barricades, goal) then
			Tearing.drop(brain)
			return false
		end
	end

	if not place.there then
		local here = brain.root.Position
		local left = Vector3.new(place.at.X - here.X, 0, place.at.Z - here.Z).Magnitude
		if
			left < THERE
			or brain.pressedFor > HELD_UP
			or now > place.since + WALK_MOST
			-- An order that puts it within a step is not one it would be seen to follow.
			or (left < THERE * 4 and brain.pressedFor > 0.1)
		then
			place.there = true
		else
			brain:_leavePlace()
			brain:_setAutoRotate(true)
			brain:_setSpeed(brain.chaseSpeed * (if left < 4 then 0.6 else 1))
			brain:_moveTo(place.at, now)
			return true
		end
	end

	stand(brain)
	face(brain, place.inward, dt)
	if now >= brain.attackReadyAt then
		haul(brain, place, now)
	end
	return true
end

--[[ One that found no place: up to a few steps behind the others, and there it waits. It stands
     off from whoever waits beside it as it would round a survivor. ]]
local function waitBehind(brain: any, wood: BasePart, now: number, dt: number)
	local here = brain.root.Position
	local lay = layOf(wood, here)
	if not lay then
		return
	end
	local offset = here - lay.middle
	local depth = offset:Dot(lay.out)
	local looked = brain:_lookRound(now)
	local standing = brain.standing
	if depth > WAIT_AT + (if standing then 1.5 else 0) and brain.queue:Dot(lay.out) < 0.3 then
		brain:_leavePlace()
		brain:_setAutoRotate(true)
		brain:_setSpeed(brain.chaseSpeed * 0.6)
		local side = math.clamp(offset:Dot(lay.along), -lay.wide * 0.7, lay.wide * 0.7)
		brain:_moveTo(placeOf(lay, Vector2.new(side, WAIT_AT - 0.5), here.Y), now)
		return
	end
	if looked or not standing then
		brain.step = if brain.push.Magnitude > 0.35 then brain:_stepOut(lay.out, nil) else nil
	end
	if brain.step then
		brain.standing = true
		brain:_setSpeed(brain.definition.walkSpeed)
		brain:_moveTo(here + brain.step * 2.5, now)
	else
		stand(brain)
	end
	face(brain, -lay.out, dt)
end

-- ── every tick ──────────────────────────────────────────────────────────────

--[[
	Called with where a body is going, before it goes a step further: true when wood has taken
	the tick, and there is no walking on and no clawing at anybody.

	`close` says that `goal` is somebody within reach of its claw.
]]
function Tearing.step(brain: any, goal: Vector3, now: number, dt: number, close: boolean): boolean
	-- A swing at wood that had begun before a lure or a turret called it finishes at the wood.
	if brain.swinging then
		local wood = brain.barricade
		if not wood then
			return false
		end
		brain:faceTowards(brain.barricadeAim or wood.Position, dt)
		if now >= brain.windupEnds then
			brain:_landBarricadeSwing(wood, now)
		end
		return true
	end

	if now >= brain.woodAt then
		brain.woodAt = now + LOOK_INTERVAL
		local barricades = Registry.find("BarricadeService")
		brain.woodNear = barricades ~= nil and barricades:isNear(brain.root.Position)
	end
	if not brain.woodNear then
		if brain.tearing then
			Tearing.drop(brain)
		end
		return false
	end

	local barricades = Registry.find("BarricadeService")
	if brain.tearing then
		if atPlace(brain, barricades, goal, now, dt, close) then
			return true
		end
	end
	if now < brain.woodGivenUp then
		return false
	end

	-- One that waits keeps waiting between two looks, and a claw is never thrown without one.
	local waiting = brain.waitsAt
	if now < brain.woodProbeAt then
		if waiting then
			if barricades:isBarricade(waiting) then
				waitBehind(brain, waiting, now, dt)
				return true
			end
			brain.waitsAt = nil
		end
		if not close or now < brain.attackReadyAt then
			return false
		end
	end
	local tears = brain.keepsRoom and ClassicConfig.isOn("Tear")
	if not tears and now < brain.attackReadyAt then
		return false
	end
	brain.woodProbeAt = now + (if waiting then ASK_AGAIN else PROBE_INTERVAL)

	local wood, aim = probe(brain, barricades, goal, close)
	if not wood or not aim then
		brain.waitsAt = nil
		return false
	end

	if not tears then
		-- The claw every body has.
		brain.barricade = wood
		brain.barricadeAim = aim
		brain:_beginSwing(wood, now, dt)
		return true
	end

	local place = claim(brain, barricades, wood)
	if not place then
		if not waiting then
			brain.moveIssued = nil
		end
		brain.waitsAt = wood
		brain.lastAwareAt = now
		if now >= brain.repathAt then
			brain.repathAt = now + random:NextNumber(REVIEW_MIN, REVIEW_MAX)
			brain:_requestPath(goal)
		end
		waitBehind(brain, wood, now, dt)
		return true
	end
	brain.waitsAt = nil
	brain.moveIssued = nil
	brain.pressedFor = 0
	place.there = false
	place.since = now
	place.askAt = now + 1
	place.closeAt = now
	place.reviewAt = now + random:NextNumber(REVIEW_MIN, REVIEW_MAX)
	place.hauls = 0
	place.misses = 0
	brain.tearing = place
	return atPlace(brain, barricades, goal, now, dt, close)
end

--[[ Whether wood stands on a line a body could otherwise walk. A ray goes between two planks, a
     body does not, and one that takes the gap for a way never asks for another. ]]
function Tearing.isShut(brain: any, goal: Vector3): boolean
	local barricades = Registry.find("BarricadeService")
	if not barricades or barricades:getStandingCount() == 0 then
		return false
	end
	local from = Tearing.eyeOf(brain)
	return barricades:blocking(from, goal, (goal - from).Magnitude) ~= nil
end

--[[ One blow of a body that is no Common (InfectedBrain:_landBarricadeSwing): true when it was
     one that takes the whole set of boards with it. ]]
function Tearing.smashes(brain: any, barricades: any, wood: BasePart): boolean
	return SMASHES[brain.definition.id] == true and barricades:smash(wood, brain.root.Position)
end

--[[ A body has been walking on the spot for a while (InfectedBrain:_trackStuck). If it is a piece
     of the map's own loose wood that holds it, that can be torn down from now on. ]]
function Tearing.stuck(brain: any, goal: Vector3?)
	if not brain.keepsRoom or not ClassicConfig.isOn("Wild") then
		return
	end
	local points = brain.waypoints
	local point = points and points[brain.waypointIndex]
	local towards = if point then point.Position + Vector3.new(0, ROOT_HEIGHT, 0) else goal
	if towards and WildWood.offer(Tearing.eyeOf(brain), towards) then
		brain.woodAt = 0
		brain.woodProbeAt = 0
	end
end

return Tearing
