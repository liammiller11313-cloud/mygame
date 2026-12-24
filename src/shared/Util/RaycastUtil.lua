--!strict
--[[
	RaycastUtil — shared raycasting for the combat path.

	Bullets in this game are hitscan, but "hitscan" is not one raycast. A round
	has to pass through the things it should pass through (other zombies, when
	the weapon has penetration) and stop on the things it should not (walls), and
	it must never be blocked by the shooter's own body, a corpse, or a gib.

	`pierce` below does that with a single, reusable loop so no two weapons can
	drift into disagreeing about what a bullet ignores.
]]

local BoneSkin = require(script.Parent.BoneSkin)

local RaycastUtil = {}

export type PierceHit = {
	instance: BasePart,
	position: Vector3,
	normal: Vector3,
	material: Enum.Material,
	distance: number,
	--[[ The body the part belongs to: the Model with a Humanoid it sits in (a
	     zombie, a survivor, a corpse, a Versus ghost), found the way
	     RigUtil.getCharacterFromPart finds it, so a part in a rig's own
	     sub-Model (armour, a backpack) belongs to the rig. Nil for everything
	     else, a building's wall and a gib alike. A round that goes through the
	     hit never meets this body again, or only the part when this is nil;
	     see pierce. ]]
	model: Model?,
	--[[ True when isFree let the round through at no cost, decided as the ray
	     was cast. A caller counting what a cast spent reads this rather than
	     asking again, because the answer can change under it: the shot's own
	     damage kills a zombie the round paid to go through, and asked
	     afterwards that zombie reads as a free corpse. ]]
	free: boolean?,
}

-- A per-hit question pierce asks: isPierceable and isFree are both one.
export type PierceTest = (RaycastResult) -> boolean

--[[ Params that ignore a list of instances. The default for almost every cast. ]]
function RaycastUtil.excluding(ignoreList: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreList
	params.IgnoreWater = true
	params.RespectCanCollide = false
	return params
end

--[[ Params that hit ONLY a list of instances. Used by melee arcs and the shove
     cone, which want to sweep for bodies and genuinely not care about walls. ]]
function RaycastUtil.including(includeList: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = includeList
	params.IgnoreWater = true
	params.RespectCanCollide = false
	return params
end

--[[
	Casts a ray that passes through up to `maxPierces` bodies before stopping,
	and stops immediately on anything that is not a body.

	`isPierceable` decides, per hit, whether the round continues. Returning false
	adds the hit and ends the cast — that is a wall. Returning true adds the hit
	and keeps going, spending one pierce — that is a zombie.

	`isFree`, optional, picks out the pierceable hits that spend NOTHING: a
	corpse, a gib, a teammate the round could not hurt. Without it they each
	took a pierce, so a round with no penetration stopped dead on a gib, and
	every other one lost a body of reach to each corpse in front of it. Free
	passes are still hits (in order, in the list, marked `free`) and are
	still capped, at MAX_FREE_PASSES, so the cast always ends. Past the cap
	they spend a pierce like anything else, and are not marked.

	What the round goes through leaves the rest of the cast: a body whole (the
	Model with a Humanoid it belongs to, see bodyOf), anything else as the one
	part it hit. Never the nearest Model whatever it is. For a loose part in one of a
	map's Folders that Model is the map itself, and for a part directly under
	a building it is the building: going through a thrown chair took every
	wall in the building out of the rest of the ray, and a round went on to
	the zombie on the far side of them.

	Returns hits in the order they were struck, which is what damage falloff and
	penetration falloff both need.
]]
--[[ The body a part belongs to: the first Model with a Humanoid, at most six
     levels up. The same walk as RigUtil.getCharacterFromPart, which
     isPierceable, passesFree and the hit loop use, kept here so this file
     does not need RigUtil. Only the nearest Model was asked before, so a part in
     a rig's own sub-Model (armour, a backpack) filtered only itself and one
     pellet struck the same zombie once per part in line. A map or a building
     has no Humanoid, so it never qualifies. ]]
local function bodyOf(instance: Instance): Model?
	local current: Instance? = instance
	local depth = 0
	while current and depth < 6 do
		if current:IsA("Model") and current:FindFirstChildOfClass("Humanoid") then
			return current
		end
		current = current.Parent
		depth += 1
	end
	return nil
end

--[[ How many free passes one round may make on top of its pierces. They spend
     no penetration, but the loop still needs an end, and a round that has
     threaded this many corpses has done enough; past it they count again. ]]
local MAX_FREE_PASSES = 12
--[[ One params for every pierce, reset per call. Called once per pellet at up to
     dozens of shots a second, and a fresh RaycastParams and a cloned ignore list
     each time was the only allocation in that loop. Safe to share because a
     pierce never yields and isPierceable is a plain predicate. ]]
local pierceParams = RaycastUtil.excluding({})

function RaycastUtil.pierce(
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	maxPierces: number,
	ignoreList: { Instance },
	isPierceable: PierceTest,
	isFree: PierceTest?
): { PierceHit }
	local hits: { PierceHit } = {}
	local params = pierceParams
	params.FilterDescendantsInstances = ignoreList

	local currentOrigin = origin
	local unit = direction.Unit
	local remaining = maxDistance
	local pierced = 0
	local freePasses = 0

	--[[ Every pass either ends the cast or spends a pierce or a free pass, and
	     both are capped, so this always ends: at most maxPierces + 1 bodies
	     (the +1 is the last body struck) and MAX_FREE_PASSES free passes, and
	     then the wall that stops the round. ]]
	while remaining > 0 do
		local result = workspace:Raycast(currentOrigin, unit * remaining, params)
		if not result then
			break
		end

		local instance = result.Instance
		--[[ The unseen box a body of wire walks in is air to a round: no hit, nothing
		     spent, and the same line again without it (BoneSkin.isWalkBox). ]]
		if BoneSkin.isWalkBox(instance) then
			params:AddToFilter(instance)
			continue
		end
		local travelled = (result.Position - currentOrigin).Magnitude
		local body = bodyOf(instance)

		local hit: PierceHit = {
			instance = instance,
			position = result.Position,
			normal = result.Normal,
			material = result.Material,
			distance = (result.Position - origin).Magnitude,
			model = body,
		}
		table.insert(hits, hit)

		if not isPierceable(result) then
			break
		end

		if isFree and freePasses < MAX_FREE_PASSES and isFree(result) then
			freePasses += 1
			hit.free = true
		else
			pierced += 1
			if pierced > maxPierces then
				break
			end
		end

		-- Step slightly past the surface so the next cast does not re-hit it.
		remaining -= travelled + 0.1
		currentOrigin = result.Position + unit * 0.1

		-- What it just went through must not be hit twice by the same round:
		-- the whole body, or the one part (see the header for why no more).
		params:AddToFilter(body or instance)
	end

	return hits
end

--[[
	The first thing a round going along `delta` meets, and how far off it is: one cast, and
	past the unseen box a body of wire walks in (BoneSkin.isWalkBox). For whoever casts one
	line instead of a pierce. The cast goes on from just inside that box, because a ray does
	not see a part it begins in.
]]
function RaycastUtil.firstMet(from: Vector3, delta: Vector3, params: RaycastParams): (RaycastResult?, number)
	local result = workspace:Raycast(from, delta, params)
	if not result or not BoneSkin.isWalkBox(result.Instance) then
		return result, if result then result.Distance else 0
	end
	local gone = result.Distance + 0.02
	local reach = delta.Magnitude
	if gone >= reach then
		return nil, 0
	end
	local way = delta.Unit
	result = workspace:Raycast(from + way * gone, way * (reach - gone), params)
	return result, if result then gone + result.Distance else 0
end

--[[
	The one RaycastParams every line-of-sight test reuses.

	hasLineOfSight is the most-called cast in the game — every brain retarget and
	re-path, every Director spawn visibility check, every melee sweep candidate —
	and at SustainPeak that is well over a thousand calls a second. Allocating a
	fresh RaycastParams for each of them is pure garbage.

	Reusing one looks unsafe and is not: Luau is single-threaded, and nothing
	between the filter assignment and the cast below yields, so no other caller
	can observe or overwrite the filter mid-cast. Only touch this from
	hasLineOfSight, and only in the lines just before its cast.
]]
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true
sightParams.RespectCanCollide = false
-- What sightParams.CollisionGroup holds, so the usual call compares a string
-- rather than writing a property.
local sightGroup = "Default"

--[[
	True when nothing solid sits between two points. The Director uses this to
	keep spawns out of sight, and hit validation uses it to reject a claimed hit
	through a wall.

	`collisionGroup` is for the other question this gets asked: not "can I see
	there" but "can this BODY go there in a straight line". They used to be the
	same question. A broken window that keeps bodies out (DestructionConfig.
	Glass) sits in the "Shattered" group, which a Default cast goes straight
	through — right for eyes and bullets, wrong for feet. Asked as the body's
	own group, the line stops on whatever would stop the body and on nothing
	that would not. Omitted, it is Default, as every sightline in the game was.
]]
function RaycastUtil.hasLineOfSight(
	from: Vector3,
	to: Vector3,
	ignoreList: { Instance },
	collisionGroup: string?
): boolean
	local delta = to - from
	local distance = delta.Magnitude
	if distance < 0.1 then
		return true
	end
	local group = collisionGroup or "Default"
	if group ~= sightGroup then
		sightParams.CollisionGroup = group
		sightGroup = group
	end
	sightParams.FilterDescendantsInstances = ignoreList
	local result = workspace:Raycast(from, delta.Unit * distance, sightParams)
	return result == nil
end

-- From here up a part is looked through: glass, and the invisible volumes of a map. This many of them.
local CLEAR, CLEAR_PASSES = 0.6, 4

--[[
	The first thing `way` (a direction, one stud long) that cannot be looked through, up to `reach`: how
	far off it is, and what was hit there. Nil for a clear view.

	For what the CAMERA sees, on the client: the torch and the outlines. A window or an invisible
	barrier says nothing about what is behind it, so the ray goes on through those.
]]
function RaycastUtil.solidAhead(
	from: Vector3,
	way: Vector3,
	reach: number,
	params: RaycastParams
): (number?, RaycastResult?)
	local gone = 0
	for _ = 1, CLEAR_PASSES do
		local hit = workspace:Raycast(from + way * gone, way * (reach - gone), params)
		if not hit then
			return nil, nil
		end
		gone += hit.Distance
		if hit.Instance.Transparency < CLEAR then
			return gone, hit
		end
		gone += 0.05
		if gone >= reach then
			return nil, nil
		end
	end
	return nil, nil
end

--[[
	Drops a point onto the ground BENEATH it, returning the surface position and
	normal. Spawn placement uses this so an infected never appears half-buried in
	a floor or hovering a stud above it.

	── IT USED TO START THE RAY 80 STUDS IN THE AIR ────────────────────────────
	`searchHeight` was used for both halves: the cast began at `position + up *
	searchHeight` and ran down `searchHeight * 2`. So with the 80 the Director
	passes, "the ground beneath this point" was answered by the first surface
	found on the way down from eighty studs overhead — which, anywhere near a
	building, is its ROOF.

	That is not an edge case, it is most of a city map. A ring sample taken at a
	survivor's own height beside a two-storey building resolved to the top of the
	building, the body was placed there, and the players saw zombies standing in
	the air on rooftops that then never reached them. It also explains a Jockey
	steering toward a ledge overhead and a Spitter pooling acid on a roof: every
	one of the seven callers wants the floor under a point, and every one of them
	could be handed something above it instead.

	So the parameter now means what its callers always assumed: how far DOWN to
	look. The rise above is a separate, small clearance — enough that a point
	sunk into a kerb or a node a designer pushed into the floor still finds the
	surface it is sitting in, and far too little to reach a roof.

	── WHAT THIS CANNOT DO ─────────────────────────────────────────────────────
	It still cannot tell a street from the roof of a low shed the point happens
	to be standing on, because from a downward ray those are the same reading.
	Nothing about a raycast can. That question is "can a body walk from here to
	the team", and it belongs to the caller. SpawnPlacement now answers it with
	three rules rather than the one that used to be here: a height band against
	the nearest survivor, an overhead-cover test that catches the interior roof a
	height band cannot see, and a check that the floor is part of the loaded map
	at all — which is what the third return value below exists for.

	Reuses one params object, on the same reasoning as sightParams above: every
	spawn attempt in the placement ladder calls this — three relaxation passes
	times a dozen candidates each — and a fresh RaycastParams per call is garbage
	generated at exactly the moment a horde is being placed.
]]
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = true
groundParams.RespectCanCollide = false

--[[ How far above the point the cast begins when the caller does not say. Sized
     for a point embedded in the surface it belongs to — a kerb, a sunk part, a
     node dragged a little into the floor — and deliberately far below one
     storey, so a roof can never answer a question about a street. ]]
local DEFAULT_RISE = 10

function RaycastUtil.groundAt(
	position: Vector3,
	searchDepth: number,
	ignoreList: { Instance },
	riseAbove: number?
): (Vector3?, Vector3?, BasePart?)
	local rise = riseAbove or DEFAULT_RISE
	local from = position + Vector3.new(0, rise, 0)
	groundParams.FilterDescendantsInstances = ignoreList
	local result = workspace:Raycast(from, Vector3.new(0, -(rise + searchDepth), 0), groundParams)
	if not result then
		return nil, nil, nil
	end
	--[[ The INSTANCE is the third return, added for one caller and cheap for the
	     rest: SpawnPlacement needs to know whether the floor it found belongs to
	     the loaded map or to something else in Workspace, and re-casting the same
	     ray to find out would be a second raycast to learn a thing this one
	     already held. Every existing caller takes two values and is unaffected. ]]
	return result.Position, result.Normal, result.Instance
end

--[[
	The CFrame that lays a Cylinder part FLAT on a surface, centred on `centre`.

	A Roblox cylinder's round faces sit at the ends of its X axis, so lying one
	flat means pointing X along the surface normal. The obvious construction —
	a look-at frame toward the normal, then a quarter turn about Z — gets this
	wrong on every surface there is: a look-at frame puts Z along the normal,
	and turning about Z can never move X onto it. The disc comes out standing on
	its edge like a wheel. The Spitter's acid pool and the Bacteria Monster's
	colonies were both built that way.

	The quarter turn is about Y instead, which swings Z's job onto X. Checked
	numerically on a floor, a ramp and a wall before this replaced the other.

	The up vector only has to be anything not parallel to the normal; a
	look-at along the world up axis is otherwise degenerate.
]]
function RaycastUtil.flatOn(centre: Vector3, normal: Vector3): CFrame
	local up = if math.abs(normal.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	return CFrame.lookAt(centre, centre + normal, up) * CFrame.Angles(0, math.pi * 0.5, 0)
end

return RaycastUtil
