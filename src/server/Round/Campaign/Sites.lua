--!nonstrict
--[[
	Sites — where Campaign's light towers stand.

	A plain module CampaignService requires, not a registered service. Nothing
	runs at require time.

	── HOW MANY ────────────────────────────────────────────────────────────────
	One per `Light Tower Spot` marker the map's author placed (at most
	Towers.MaxTowers), when there are any; otherwise Towers.Count, or
	LongRouteCount on a route of LongRoute studs or more (`towerCount`).

	── WHERE: THE AUTHOR'S MARKERS ─────────────────────────────────────────────
	A marker is any part or model named `Light Tower Spot` or `Light Tower Spot
	n`. Numbered ones go in number order and unnumbered ones after them, by how
	far along the route they are from the survivor spawn (straight-line where
	the map has no route). Each stands its tower on the floor under it, and its
	front face is the way the tower's Panel looks. One thing only is asked of
	a marker: open sky over where the tower's lamps will be (see SKY, below).
	A marker under a tree, an awning or a balcony has its tower moved, as
	little as clears it and never more than 9 studs, and the Output says so;
	with nowhere clear that near, the tower stands on the marker and Towers
	says its lamps are covered. The author has otherwise already chosen.

	── WHERE: EVERYWHERE ELSE ──────────────────────────────────────────────────
	`gather` collects candidate spots from what the map already has, each with
	a penalty for how much less likely it is to be good ground — supply-drop
	parts, free item pads, the route's own nodes and the points along it where
	the towers are meant to be, infected spawn nodes, the ground in front of
	ammo crates, and a ring of samples round the spawn — and tests each one
	against the world: a floor under it (not one MapConfig.NeverStandOn names),
	room round it, sky over it, and a footprint the trailer fits on (nothing big
	in the way, and floor under all four corners, so not a table, a ledge or the
	edge of a roof). Its raycasts see past Workspace.FL_Campaign, every
	character and the horde, and stop only on what a body would bump into.

	`pick` then places the towers one at a time along the route, each at the
	candidate scoring lowest for its target point: how far from the target it
	is, plus its penalties, plus a little seeded jitter so a replayed map is
	not the same round twice. Tower 1 is a short walk from the spawn, every pair
	stands MinSpacing apart, on a route each is further along it than the last,
	and none is more than MaxHop past the one before (along the route, or in a
	straight line on a map with none). A slot is filled from the first of these
	that has a candidate fitting it: footprint passed with open sky over the
	lamps (SKY, below), footprint passed under something, then footprint
	failed (open sky first), so a trailer is never stood over a ledge or into
	a wall while a sound spot under a tree fits. A slot nothing fits is
	skipped, and the round has fewer towers.

	`pick` is PURE (it reads its input and the config and nothing else) and is
	ported line for line to scripts/campaign_towers.py, which runs it against
	the real config and holds it to the exact Luau it was ported from.

	── SKY ─────────────────────────────────────────────────────────────────────
	A light tower under a tree hides its own lamps and beam, so no spot with
	anything solid over where the lamps will be is taken while a clear one fits
	(ModelKit.overhang: what the eye sees, leaves that nobody bumps into
	included). `gather` asks it of every spot that passed the tests above, then
	moves the covered ones, those nearest a tower's target first, each to the
	nearest spot round it, out to 16 studs and a clear walk from it, that
	passes every test again with open sky over its lamps. Where nothing round
	one is clear, or NUDGE_BUDGET spots round them have been looked at in all
	(the prep builds the towers in one frame, and a wooded map has hundreds of
	covered spots), the best spot found is kept, marked covered: `pick` takes
	it only when no clear spot fits the slot, so a covered spot is never chosen
	over a clear one and never costs the round a tower. Towers.build asks the
	same of the real lamps once the tower is seated, and warns in the Output,
	naming what is over them, when they are still covered.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local MapConfig = require(Shared.Config.MapConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)

local Support = require(script.Parent.Parent.Parent.Events.Support)
local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Site = Types.Site

-- One spot `pick` may choose. `heading` only for an author's marker (its front
-- face); `order` its number (0 for none); `covered` true when something is
-- still over where its lamps would be (SKY). Everything else is `gather`'s verdict.
export type Candidate = {
	position: Vector3,
	source: string,
	pad: BasePart?,
	along: number,
	open: string,
	headroom: boolean,
	footprint: boolean,
	covered: boolean?,
	order: number?,
	heading: Vector3?,
}

export type SiteInput = {
	spawn: Vector3,
	flowLength: number, -- route studs ahead of the spawn; 0 when the map has no route
	count: number,
	candidates: { Candidate },
	authored: boolean,
	wallyPad: Vector3?,
	rng: Random,
}

local SITES = CampaignConfig.Sites
local TOWERS = CampaignConfig.Towers
local MODELS = CampaignConfig.Models

local OPEN_PENALTY = table.freeze({
	Strict = 0,
	Relaxed = SITES.OpenPenaltyRelaxed,
	Any = SITES.OpenPenaltyAny,
})

-- Item spawn pads, the route's nodes and the infected spawn nodes, as tagged.
local TAG_PAD = "FL_ItemSpawn"
local TAG_SPAWN_NODE = "FL_SpawnNode"
-- How far below an author's marker its floor may be.
local MARKER_DROP = 50
-- How far a survivor spawn point sits over its floor (LevelService's height).
local SPAWN_DROP = 20
-- Candidates nearer than this to a better one are the same spot.
local SAME_SPOT = 6
-- The footprint's corners stand on floor no further than this off the centre's.
local CORNER_STEP = 3
-- A part in the footprint whose top is no higher than this over the floor (a
-- kerb, a step, a floor decal's slab) does not block it: the trailer stands over it.
local KERB_HEIGHT = 1
-- How far either way along the route the tangent at a candidate is measured.
local TANGENT_REACH = 6
--[[ The sky over where a tower's lamps will be (ModelKit.overhang). The
     built-in tower's lamps are 11.9 studs up and reach 2.3 studs round its
     mast, and the mast stands MAST_OFFSET studs off the middle of the
     trailer's box (which is what goes on the spot) along the box's long side,
     away from the side its heading looks along. Where that heading is known
     (an author's marker), the columns asked are the crown and LAMP_BEARINGS
     on each of CROWN_RINGS round it; where it is not yet (pick turns each
     tower from the one before), the spot and LAMP_BEARINGS on each of
     LAMP_RINGS round it. Whichever way it turns, its lamps stand 1.4 to 5.25
     studs from the spot, so the outer ring runs just past the furthest and
     no further: at 6.5, as it first was, a building beside the trailer
     counted as cover over lamps that never stand under it. Each column runs
     from LAMP_LOW over the floor (under the lamps, so a canopy that comes
     down to their height is met from below) up OVERHANG_RISE more (a tree,
     an awning, a balcony, a bridge: anything the beam would hit before it
     reads). ]]
local MAST_OFFSET = 3.32
local CROWN_RINGS = { 2, 4 }
local LAMP_RINGS = { 3, 5.3 }
local LAMP_BEARINGS = 8
local LAMP_LOW = 10
local OVERHANG_RISE = 40
--[[ A spot with something over its lamps is moved to the nearest spot round
     it, on these rings, that passes every test it did with open sky over its
     lamps, on a floor no further than NUDGE_STEP up or down from its own, so
     the tower stays on the same level, and with nothing a body bumps into on
     the straight line NUDGE_WALK studs over the floor from the one to the
     other: about a survivor's waist, so a kerb or a low step is no wall but a
     fence, a hedge or a wall is, and a tower is never moved round to the far
     side of one from the pad or the route it was found on, where the team
     may not reach it. An author's marker is moved no further than
     MARKER_RINGS' last ring: it was put there on purpose. ]]
local NUDGE_RINGS = { 4, 8, 12, 16 }
local MARKER_RINGS = { 3, 6, 9 }
local NUDGE_BEARINGS = 8
local NUDGE_STEP = 3
local NUDGE_WALK = 3
--[[ The most spots round covered ones looked at in one round's gather, all
     of it in the one frame the prep builds the towers in: each costs a floor
     ray, up to 34 of sky and at times a whole test (about 20 more), and a
     wooded map has hundreds of covered spots, at 32 spots round each. Six
     whole searches' worth, spent on the covered spots nearest a tower's
     target first; past it a covered spot stays where it is. Measured offline
     on a route through unbroken pine forest: about 6,000 rays and queries
     in all, where searching every covered spot took about 70,000. ]]
local NUDGE_BUDGET = 192
-- Debug.DrawSites: the cubes it leaves, chosen and not.
local DRAW_CHOSEN = Color3.fromRGB(70, 220, 90)
local DRAW_REJECTED = Color3.fromRGB(130, 130, 130)

local Sites = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Sites] " .. message)
end

-- ════════════════════════════════════════════════════════════════════════════
--  The pick (pure; ported to scripts/campaign_towers.py)
-- ════════════════════════════════════════════════════════════════════════════

local function flatUnit(vector: Vector3?): Vector3?
	if not vector then
		return nil
	end
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 1e-3 then level.Unit else nil
end

--[[ Where along the route each of `count` towers is aimed: Sites.Fractions of
     the route ahead of the spawn, or NoFlowTargets studs straight out from it
     on a map with no route. A count the config has no fractions for is spaced
     evenly. ]]
function Sites.targets(count: number, flowLength: number): { number }
	local targets = {}
	if flowLength > 0 then
		local fractions = SITES.Fractions[count]
		for slot = 1, count do
			local fraction = if fractions then fractions[slot] else slot / (count + 1)
			table.insert(targets, fraction * flowLength)
		end
	else
		local reach = SITES.NoFlowTargets
		for slot = 1, count do
			local target = reach[slot]
				or (reach[#reach] + (slot - #reach) * (reach[#reach] - reach[#reach - 1]))
			table.insert(targets, target)
		end
	end
	return targets
end

local function siteOf(candidate: Candidate, heading: Vector3): Site
	return {
		position = candidate.position,
		heading = heading,
		source = candidate.source,
		pad = candidate.pad,
		along = candidate.along,
		open = candidate.open,
	}
end

-- Panel back toward `previous`: the heading runs from it to the site.
local function headingFrom(candidate: Candidate, previous: Vector3): Vector3
	return flatUnit(candidate.heading) or flatUnit(candidate.position - previous) or Vector3.zAxis
end

-- The author's markers: numbered first in number order, then the rest by how far along.
local function pickAuthored(input: SiteInput, count: number): { Site }
	local order = table.clone(input.candidates)
	table.sort(order, function(a: Candidate, b: Candidate): boolean
		local left, right = a.order or 0, b.order or 0
		if (left > 0) ~= (right > 0) then
			return left > 0
		end
		if left ~= right then
			return left < right
		end
		return a.along < b.along
	end)
	local sites = {}
	local previous = input.spawn
	for slot = 1, math.min(count, #order) do
		local candidate = order[slot]
		table.insert(sites, siteOf(candidate, headingFrom(candidate, previous)))
		previous = candidate.position
	end
	return sites
end

local function fits(input: SiteInput, candidate: Candidate, sites: { Site }): boolean
	local spawn = input.spawn
	local fromSpawn = (candidate.position - spawn).Magnitude
	if fromSpawn < SITES.SpawnClearance then
		return false
	end
	if input.wallyPad and (candidate.position - input.wallyPad).Magnitude < SITES.WallyClearance then
		return false
	end
	local previous = sites[#sites]
	if not previous then
		return fromSpawn >= SITES.FirstBandMin and fromSpawn <= SITES.FirstBandMax
	end
	for _, site in sites do
		if (candidate.position - site.position).Magnitude < SITES.MinSpacing then
			return false
		end
	end
	--[[ On a route each tower stands further along it than the last. With no
	     route "along" is only the distance from the spawn, which the ring
	     samples share a dozen at a time (all `gather` offers on a map with no
	     markup), so there the targets alone set the order: a third tower on
	     the 240-stud ring beside the second rather than no third tower. ]]
	local hop
	if input.flowLength > 0 then
		if candidate.along <= previous.along then
			return false
		end
		hop = candidate.along - previous.along
	else
		hop = (candidate.position - previous.position).Magnitude
	end
	return hop <= SITES.MaxHop
end

local function scoreOf(input: SiteInput, candidate: Candidate, target: number): number
	local stage = if candidate.footprint then candidate.open else "Any"
	return math.abs(candidate.along - target)
		+ (SITES.SourcePenalty[candidate.source] or SITES.SourcePenalty.Ring)
		+ (OPEN_PENALTY[stage] or OPEN_PENALTY.Any)
		+ (if candidate.headroom then 0 else SITES.HeadroomPenalty)
		+ input.rng:NextNumber(0, SITES.Jitter)
end

--[[ The towers' sites, tower 1 first. See the header for the rules; an empty
     list when nothing fits, which is F9's no-sites round. ]]
function Sites.pick(input: SiteInput): { Site }
	local count = math.clamp(math.floor(input.count), 0, TOWERS.MaxTowers)
	if input.authored then
		return pickAuthored(input, count)
	end
	local targets = Sites.targets(count, input.flowLength)
	local used = {}
	local sites = {}
	for slot = 1, count do
		local best, bestScore = nil, math.huge
		--[[ Footprint passed with open sky, then footprint passed under
		     something (SKY), then footprint failed, open sky first: each pass
		     only when nothing in the one before fits the slot. ]]
		for pass = 1, 4 do
			for index, candidate in input.candidates do
				local rank = (if candidate.footprint then 1 else 3) + (if candidate.covered then 1 else 0)
				if not used[index] and rank == pass and fits(input, candidate, sites) then
					local score = scoreOf(input, candidate, targets[slot])
					if score < bestScore then
						best, bestScore = index, score
					end
				end
			end
			if best then
				break
			end
		end
		if best then
			used[best] = true
			local candidate = input.candidates[best]
			local previous = if #sites > 0 then sites[#sites].position else input.spawn
			table.insert(sites, siteOf(candidate, headingFrom(candidate, previous)))
		end
	end
	return sites
end

-- ════════════════════════════════════════════════════════════════════════════
--  Gathering (impure: the map, the services, the raycasts)
-- ════════════════════════════════════════════════════════════════════════════

local function levelService(): any?
	local level = Registry.find("LevelService")
	return if level and typeof(level.getFlowLength) == "function" then level else nil
end

local function callLevel(name: string, ...: any): any
	local level = levelService()
	if not level or typeof(level[name]) ~= "function" then
		return nil
	end
	local ok, result = pcall(level[name], level, ...)
	return if ok then result else nil
end

--[[ How many towers this map gets, and whether its author placed them.
     Markers win; without them Count, or LongRouteCount on a long route. ]]
function Sites.towerCount(root: Model): (number, boolean)
	local markers = ModelKit.findAll(root, MODELS.TowerSpot)
	if #markers > 0 then
		return math.min(#markers, TOWERS.MaxTowers), true
	end
	local length = tonumber(callLevel("getFlowLength")) or 0
	return if length >= TOWERS.LongRoute then TOWERS.LongRouteCount else TOWERS.Count, false
end

-- What the world tests see past: everything Campaign built, every character, the horde, the gore.
local function worldIgnore(): { Instance }
	local ignore = {}
	for _, name in { MODELS.WorldFolder, "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	return ignore
end

local function tagged(tag: string, root: Instance): { BasePart }
	local parts = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(root) then
			table.insert(parts, instance)
		end
	end
	return parts
end

-- The middle of a part or model, turned as it is.
local function centreOf(instance: Instance): CFrame
	return (ModelKit.bounds(instance))
end

-- Wally's floor model, placed by his own prep just before Campaign's.
local function wallyPosition(): Vector3?
	for _, instance in CollectionService:GetTagged(Attributes.WallyTag) do
		if instance:IsDescendantOf(Workspace) then
			if instance:IsA("Model") then
				return instance:GetPivot().Position
			elseif instance:IsA("BasePart") then
				return instance.Position
			end
		end
	end
	return nil
end

-- The highest point of a part, however it is turned.
local function topOf(part: BasePart): number
	local frame, half = part.CFrame, part.Size / 2
	return frame.Position.Y
		+ math.abs(frame.RightVector.Y) * half.X
		+ math.abs(frame.UpVector.Y) * half.Y
		+ math.abs(frame.LookVector.Y) * half.Z
end

--[[ The world's verdict on one spot: its floor, room round it, sky over it,
     and whether the trailer's footprint fits there turned along `direction`.
     Nil when it has no floor a tower may stand on, or is at the workbench. ]]
local function test(
	point: Vector3,
	own: Instance?,
	direction: Vector3,
	params: RaycastParams,
	overlap: OverlapParams
)
	local floor, floorPart = ModelKit.groundBelow(point, if own then { own } else {}, SITES.FloorDrop)
	if not floor then
		return nil
	end
	-- The workbench of this round stands already (Round/GunBench), and a tower's ring keeps off it.
	local bench = Registry.find("GunBench")
	if bench and bench:isNear(floor, SITES.BenchClearance) then
		return nil
	end

	-- Room: how many of OpenRays rays at OpenHeight reach the strict and relaxed lengths.
	local eye = floor + Vector3.yAxis * SITES.OpenHeight
	local strictRays, strictReach = SITES.OpenStrict[1], SITES.OpenStrict[2]
	local relaxedRays, relaxedReach = SITES.OpenRelaxed[1], SITES.OpenRelaxed[2]
	local strict, relaxed = 0, 0
	for ray = 0, SITES.OpenRays - 1 do
		local bearing = ray * (math.pi * 2 / SITES.OpenRays)
		local along = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		local hit = Workspace:Raycast(eye, along * strictReach, params)
		local reach = if hit then hit.Distance else strictReach
		if reach >= strictReach then
			strict += 1
		end
		if reach >= relaxedReach then
			relaxed += 1
		end
	end
	local open = if strict >= strictRays then "Strict" elseif relaxed >= relaxedRays then "Relaxed" else "Any"

	local headroom = Workspace:Raycast(
		floor + Vector3.yAxis * 0.5,
		Vector3.yAxis * SITES.HeadroomNeed,
		params
	) == nil

	-- The footprint: nothing bigger than FootprintLargest in the box, and floor under each corner.
	local size = SITES.Footprint
	local lift = Vector3.yAxis * SITES.FootprintLift
	local frame = CFrame.lookAt(floor + lift, floor + lift + direction)
	local footprint = true
	for _, part in Workspace:GetPartBoundsInBox(frame, size, overlap) do
		if part ~= floorPart and not part:IsA("Terrain") and topOf(part) > floor.Y + KERB_HEIGHT then
			local extent = part.Size
			if math.max(extent.X, extent.Y, extent.Z) > SITES.FootprintLargest then
				footprint = false
				break
			end
		end
	end
	if footprint then
		for _, corner in
			{
				Vector3.new(size.X / 2, 0, size.Z / 2),
				Vector3.new(-size.X / 2, 0, size.Z / 2),
				Vector3.new(size.X / 2, 0, -size.Z / 2),
				Vector3.new(-size.X / 2, 0, -size.Z / 2),
			}
		do
			local spot = (frame - lift):PointToWorldSpace(corner)
			local under = ModelKit.groundBelow(spot, {}, CORNER_STEP * 2)
			if not under or math.abs(under.Y - floor.Y) > CORNER_STEP then
				footprint = false
				break
			end
		end
	end
	return {
		position = floor,
		open = open,
		headroom = headroom,
		footprint = footprint,
	}
end

--[[ How covered the sky over a tower's lamps would be with the tower on
     `floor`, turned along `heading` when that is known: how many of the
     columns over its lamps have something solid over them (ModelKit.overhang,
     see LAMP_RINGS; counting stops past `limit`), and the first such thing.
     Measured under a pcall: a fault in it reads as open sky and is said
     once, since a throw here would take every tower from the round. ]]
local function skyCover(floor: Vector3, heading: Vector3?, limit: number?): (number, Instance?)
	local columns
	if heading then
		-- The trailer's long side runs across the heading, its mast toward the end on the heading's left (-X).
		local crown = floor - heading:Cross(Vector3.yAxis).Unit * MAST_OFFSET
		columns = ModelKit.columnsAround(crown, CROWN_RINGS, LAMP_BEARINGS)
	else
		columns = ModelKit.columnsAround(floor, LAMP_RINGS, LAMP_BEARINGS)
	end
	local ok, cover, over =
		pcall(ModelKit.overhang, columns, floor.Y + LAMP_LOW, floor.Y + LAMP_LOW + OVERHANG_RISE, nil, limit)
	if not ok then
		warnOnce(
			"overhang",
			"the sky over the towers' spots could not be measured, so none is moved for it: "
				.. tostring(cover)
		)
		return 0, nil
	end
	return cover, over
end

-- How many more spots round covered ones one gather may look at (NUDGE_BUDGET).
type Meter = { left: number }

--[[
	A spot cleared of what hangs over its lamps (SKY, in the header).
	`verdict` is test()'s answer for the spot, and `own`, `direction`,
	`params` and `overlap` are what test() was asked with; `heading`, which
	way the tower will be turned, where that is known (skyCover). Returns the
	verdict to use, how many columns over its lamps are covered there (0:
	open sky) and the first thing over them:
	  * the spot's own, when its sky is open;
	  * else the nearest spot round it on `rings`, on a floor within
	    NUDGE_STEP of its own and a clear walk from it (NUDGE_WALK), whose
	    footprint passes and whose sky is open;
	  * else, with `settle`, the best of those and the spot itself (a
	    footprint that passed first, as pick ranks them, then the least
	    covered), and without it (an author's marker) the spot itself.
	Each spot round it looked at takes one from `meter`, when there is one,
	and the search ends where it runs out. The sky is asked before the rest
	of test(), which costs more, only as far as could beat the best so far,
	and only a spot that could be the answer is tested whole.
]]
local function clearSky(
	verdict,
	own: Instance?,
	direction: Vector3,
	params: RaycastParams,
	overlap: OverlapParams,
	rings: { number },
	settle: boolean,
	heading: Vector3?,
	meter: Meter?
): (any, number, Instance?)
	local cover, over = skyCover(verdict.position, heading)
	if cover == 0 then
		return verdict, 0, nil
	end
	local best, bestCover, bestOver = verdict, cover, over
	local waist = Vector3.yAxis * NUDGE_WALK
	for _, radius in rings do
		for step = 0, NUDGE_BEARINGS - 1 do
			if meter then
				if meter.left <= 0 then
					return best, bestCover, bestOver
				end
				meter.left -= 1
			end
			local angle = step * (math.pi * 2 / NUDGE_BEARINGS)
			local point = verdict.position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			local floor = ModelKit.groundBelow(point, if own then { own } else {}, SITES.FloorDrop)
			if floor and math.abs(floor.Y - verdict.position.Y) <= NUDGE_STEP then
				-- While the best so far has a failed footprint, one that passes wins under any sky.
				local limit = if not settle then 0 elseif best.footprint then bestCover - 1 else nil
				local movedCover, movedOver = skyCover(floor, heading, limit)
				if
					(movedCover == 0 or (settle and (not best.footprint or movedCover < bestCover)))
					and not Workspace:Raycast(verdict.position + waist, floor - verdict.position, params)
				then
					local moved = test(floor, own, direction, params, overlap)
					if moved and moved.footprint then
						if movedCover == 0 then
							return moved, 0, nil
						end
						best, bestCover, bestOver = moved, movedCover, movedOver
					end
				end
			end
		end
	end
	return best, bestCover, bestOver
end

--[[
	Everything `pick` needs, read off the live map: the survivor spawn, the
	route ahead of it, the tower count, where Wally is, and the candidates —
	the author's markers, or every other spot tested against the world. A
	fresh Random each round, so the jitter differs from one round to the next.

	`everywhere` looks at the whole map even when its author placed markers:
	Events/OpenGround, which wants open ground for a flare and not a tower's.
]]
function Sites.gather(root: Model, count: number?, everywhere: boolean?): SiteInput
	local spawnFrame = callLevel("getSurvivorSpawnCFrame", 1)
	local spawnAt = if typeof(spawnFrame) == "CFrame" then spawnFrame.Position else root:GetPivot().Position
	local spawn = ModelKit.groundBelow(spawnAt, {}, SPAWN_DROP) or spawnAt

	local total = tonumber(callLevel("getFlowLength")) or 0
	local spawnFlow = if total > 0 then tonumber(callLevel("getFlowDistance", spawn)) or 0 else 0
	--[[ A route numbered from its far end has the spawn near its last node:
	     then "along" is measured back down it, so the towers still run away
	     from the spawn rather than all sitting behind it. ]]
	local reversed = total > 0 and spawnFlow > total / 2
	local flowLength = if total <= 0 then 0 elseif reversed then spawnFlow else math.max(total - spawnFlow, 0)
	local function along(point: Vector3): number
		if total > 0 then
			local flow = tonumber(callLevel("getFlowDistance", point)) or 0
			return if reversed then spawnFlow - flow else flow - spawnFlow
		end
		return (point - spawn).Magnitude
	end

	local towers, authored = Sites.towerCount(root)
	authored = authored and everywhere ~= true
	local input: SiteInput = {
		spawn = spawn,
		flowLength = flowLength,
		count = count or towers,
		candidates = {},
		authored = authored,
		wallyPad = wallyPosition(),
		rng = Random.new(),
	}

	local ignore = worldIgnore()
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = ignore
	overlap.RespectCanCollide = true

	if authored then
		for _, marker in ModelKit.findAll(root, MODELS.TowerSpot) do
			local frame = centreOf(marker.instance)
			local floor = ModelKit.groundBelow(frame.Position, { marker.instance }, MARKER_DROP)
			if not floor then
				warnOnce(
					"markerfloor:" .. marker.instance:GetFullName(),
					string.format(
						"%s has no floor a tower may stand on within %d studs under it; the tower stands where it is",
						marker.instance:GetFullName(),
						MARKER_DROP
					)
				)
				local _, size = ModelKit.bounds(marker.instance)
				floor = frame.Position - Vector3.yAxis * (size.Y / 2)
			else
				--[[ The one test a marker is asked (SKY): a tree, an awning or a
				     balcony over where its lamps go moves the tower to the
				     nearest clear spot within MARKER_RINGS, and the author is
				     told where. With none, it stands on the marker and
				     Towers.build warns that its lamps are covered. ]]
				local spot = { position = floor, open = "Strict", headroom = true, footprint = true }
				local turned = flatUnit(-frame.LookVector) or Vector3.zAxis
				local cleared =
					clearSky(spot, marker.instance, turned, params, overlap, MARKER_RINGS, false, turned)
				if cleared ~= spot then
					local _, over = skyCover(floor, turned)
					warnOnce(
						"markersky:" .. marker.instance:GetFullName(),
						string.format(
							"%s is under %s, which would hide the light tower's lamps and beam, so the tower "
								.. "stands %.0f studs away at (%d, %d, %d), where the sky over its lamps is open; "
								.. "move the marker there to keep it where you put it",
							marker.instance:GetFullName(),
							if over then over:GetFullName() else "something",
							(cleared.position - floor).Magnitude,
							math.round(cleared.position.X),
							math.round(cleared.position.Y),
							math.round(cleared.position.Z)
						)
					)
					floor = cleared.position
				end
			end
			table.insert(input.candidates, {
				position = floor,
				source = "Spot",
				pad = nil,
				along = along(floor),
				open = "Strict",
				headroom = true,
				footprint = true,
				order = marker.order,
				-- The Panel looks out of the marker's front face, so the heading is its back.
				heading = -frame.LookVector,
			})
		end
		return input
	end

	--[[ The raw spots, best source first, so a spot the same as one already in
	     the list is dropped in favour of the cheaper one. ]]
	local raw = {}
	local function offer(point: Vector3, source: string, own: Instance?, pad: BasePart?)
		if (point - spawn).Magnitude < SITES.SpawnClearance - SAME_SPOT then
			return
		end
		for _, earlier in raw do
			if (earlier.point - point).Magnitude < SAME_SPOT then
				return
			end
		end
		table.insert(raw, { point = point, source = source, own = own, pad = pad })
	end

	for _, part in Support.dropPoints() do
		offer(part.Position, "SupplyDrop", part, nil)
	end
	local placer = Registry.find("ItemPlacer")
	for _, pad in tagged(TAG_PAD, root) do
		local free = not placer or typeof(placer.isPadFree) ~= "function"
		if not free then
			local ok, answer = pcall(placer.isPadFree, placer, pad)
			free = ok and answer == true
		end
		if free then
			offer(pad.Position + Vector3.yAxis * (pad.Size.Y / 2), "Pad", pad, pad)
		end
	end
	if total > 0 then
		-- The route's points where the towers are aimed, then its own nodes.
		for _, target in Sites.targets(input.count, flowLength) do
			local point =
				callLevel("getPointAtFlow", if reversed then spawnFlow - target else spawnFlow + target)
			if typeof(point) == "Vector3" then
				offer(point, "Flow", nil, nil)
			end
		end
		for _, node in tagged("FL_FlowNode", root) do
			offer(node.Position, "Flow", node, nil)
		end
	end
	for _, node in tagged(TAG_SPAWN_NODE, root) do
		offer(node.Position, "SpawnNode", node, nil)
	end
	for _, crate in CollectionService:GetTagged(MapConfig.AmmoCrates.Tag) do
		if crate:IsDescendantOf(root) and (crate:IsA("Model") or crate:IsA("BasePart")) then
			local frame = centreOf(crate)
			local front = flatUnit(frame.LookVector) or Vector3.zAxis
			offer(frame.Position + front * SITES.CrateOffset, "Crate", crate, nil)
		end
	end
	for _, radius in SITES.RingRadii do
		for bearing = 0, SITES.RingBearings - 1 do
			local angle = bearing * (math.pi * 2 / SITES.RingBearings)
			local point = spawn + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			local keep
			if total > 0 then
				-- Kept only near the route: the nearest point on it within FlowLeash.
				local onRoute = callLevel("getPointAtFlow", callLevel("getFlowDistance", point) or 0)
				keep = typeof(onRoute) == "Vector3" and (onRoute - point).Magnitude <= SITES.FlowLeash
			else
				keep = radius <= SITES.NoFlowReach
			end
			if keep then
				offer(point, "Ring", nil, nil)
			end
		end
	end

	--[[ Each spot tested where it is, and asked whether anything is over
	     where its lamps would be (SKY): only whether, so far, which stops at
	     the first covered column. ]]
	local aims = Sites.targets(input.count, flowLength)
	local covered = {}
	for _, spot in raw do
		local direction
		if total > 0 then
			local here = tonumber(callLevel("getFlowDistance", spot.point)) or 0
			local ahead = callLevel("getPointAtFlow", here + TANGENT_REACH)
			local behind = callLevel("getPointAtFlow", here - TANGENT_REACH)
			direction = if typeof(ahead) == "Vector3" and typeof(behind) == "Vector3"
				then flatUnit(ahead - behind)
				else nil
		end
		direction = direction or flatUnit(spot.point - spawn) or Vector3.zAxis
		local verdict = test(spot.point, spot.own, direction, params, overlap)
		if verdict then
			local candidate = {
				position = verdict.position,
				source = spot.source,
				pad = spot.pad,
				along = along(verdict.position),
				open = verdict.open,
				headroom = verdict.headroom,
				footprint = verdict.footprint,
				covered = skyCover(verdict.position, nil, 0) > 0,
				order = nil,
				heading = nil,
			}
			table.insert(input.candidates, candidate)
			if candidate.covered then
				local gap = math.huge
				for _, aim in aims do
					gap = math.min(gap, math.abs(candidate.along - aim))
				end
				table.insert(covered, {
					candidate = candidate,
					verdict = verdict,
					own = spot.own,
					direction = direction,
					gap = gap,
					index = #covered + 1,
				})
			end
		end
	end

	--[[ Then the covered ones, moved clear where they can be (SKY): nearest
	     a tower's target first, the likeliest to be chosen, until
	     NUDGE_BUDGET spots round them have been looked at. Past that one
	     stays where it is, still marked covered. ]]
	table.sort(covered, function(a, b): boolean
		if a.gap ~= b.gap then
			return a.gap < b.gap
		end
		return a.index < b.index
	end)
	local meter: Meter = { left = NUDGE_BUDGET }
	for _, entry in covered do
		if meter.left <= 0 then
			break
		end
		local cleared, cover = clearSky(
			entry.verdict,
			entry.own,
			entry.direction,
			params,
			overlap,
			NUDGE_RINGS,
			true,
			nil,
			meter
		)
		local candidate = entry.candidate
		if cleared ~= entry.verdict then
			candidate.position = cleared.position
			-- Moved off its pad, it no longer stands on it (Towers reserves any pad under it all the same).
			candidate.pad = nil
			candidate.along = along(cleared.position)
			candidate.open = cleared.open
			candidate.headroom = cleared.headroom
			candidate.footprint = cleared.footprint
		end
		candidate.covered = cover > 0
	end
	return input
end

--[[ Debug.DrawSites: a small cube at every candidate, green where a tower was
     put and grey where none was, in `folder` (Workspace.FL_Campaign.Debug).
     Returns them, for the caller's trove. ]]
function Sites.draw(input: SiteInput, sites: { Site }, folder: Instance): { BasePart }
	local function isChosen(candidate: Candidate): boolean
		for _, site in sites do
			if site.position == candidate.position then
				return true
			end
		end
		return false
	end
	local parts = {}
	for _, candidate in input.candidates do
		local cube = Instance.new("Part")
		cube.Name = "Site " .. candidate.source
		cube.Size = Vector3.new(1, 1, 1)
		cube.Anchored = true
		cube.CanCollide = false
		cube.CanQuery = false
		cube.CanTouch = false
		cube.CastShadow = false
		cube.Material = Enum.Material.Neon
		cube.Color = if isChosen(candidate) then DRAW_CHOSEN else DRAW_REJECTED
		cube.CFrame = CFrame.new(candidate.position + Vector3.yAxis * 0.5)
		cube.Parent = folder
		table.insert(parts, cube)
	end
	return parts
end

return Sites
