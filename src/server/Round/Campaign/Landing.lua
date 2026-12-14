--!nonstrict
--[[
	Landing — where the helicopter sets down at the end of a Campaign finale.

	Chosen once, when the finale unlocks (Finale.unlock), so the cutscene never
	waits on a search: the landing zone (LZ) and the hover over it, with the
	finale site as the centre of the boarding and the nose worked out from
	it. Nothing about the flight. The server picks where it lands and who
	boards; every client fits the ways in and out to these itself, with the
	cutscene preview's own previewFrame (CutsceneController), which keeps the
	rotor off the radio mast's axis and the way out off the team.

	Two halves:

	  gather  impure. The candidates and what the world says about each:
	          the ground under it, whether the sky over it is open, how flat
	          it is, how high anything round it stands; and the mast's foot.
	  pick    PURE. The rules, on what gather measured. Always returns a
	          landing. scripts/campaign_finale.py ports it function for
	          function and runs the port against the real config; keep the
	          two in step, since the script holds pick (and flatDistance and
	          facing, which it calls) to the code it was ported from,
	          comments aside, and fails the build when one changes alone.

	── THE CANDIDATES ──────────────────────────────────────────────────────────
	  * every Helicopter Pad in the live map within SearchRadius of the
	    site, nearest the mast's foot first (penalty SourcePenalty.Pad);
	  * the map's Events/SupplyDrops parts within SearchRadius of the site,
	    the places its author already marked for a drop or the EVAC
	    helicopter (SupplyDrop);
	  * ring samples, RingRadii x Bearings round the site, starting on the
	    side the team comes from and turning out either way (Ring).

	── THE RULES (pick) ────────────────────────────────────────────────────────
	A place passes when:
	  * its ground is within FloorBand of the site's ground (gather keeps only
	    places with ground, never a NeverStandOn surface);
	  * it stands at least Cutscene.LandingFromMast, measured flat, from the
	    mast's foot: the ground straight below the highest red light Campaign
	    tagged, the same foot every client's cutscene climbs from. The rule
	    the preview keeps (pickLanding), so the rotor never turns beside the
	    mast from the hover to the dust-off. (Landing.MinFromMast is
	    superseded by it and read by nothing.)
	  * its sky is open: SkyCheck studs up from the centre and from four
	    points Clearance out, all clear;
	  * it is flat: the ground at those four points within MaxStep of the
	    centre's.

	A passing Helicopter Pad wins outright, the nearest the foot first: it
	is the map author's own word for where the helicopter lands. Otherwise
	the lowest |distance from the site - PreferDistance| + penalty wins, the
	first in order on a tie. With nothing passing, the best-scoring place
	with ground (still LandingFromMast from the foot) is hovered over, the
	skids HoverPad above the highest thing within 20 studs of it, at most
	HoverMax (source "Hover"); with no place at all, the helicopter hovers
	HoverMax up, LandingFromMast out from the foot on the site's side.

	The nose: facing = flat(board - lz):Cross(Vector3.yAxis).Unit, which
	turns the helicopter's open LEFT door toward the boarding. At unlock the
	boarding's centre is the finale site; Cutscene.start moves it to where
	the team stands at T0 and works the nose out again by the same rule
	(Landing.facing is public for that).

	── WHAT THE RAYS SEE ───────────────────────────────────────────────────────
	The ground (ModelKit.groundBelow) is what a body could stand on: it sees
	past Workspace.FL_Campaign, every character, the horde, the gore and the
	Finale Beacon, whose hut roof is never a landing zone. The sky and the
	hover's obstacle rays see everything a helicopter would hit, the light
	towers and the mast's hut and legs included, and see past what it would
	not: characters, the horde, the gore, the props and markers Campaign put
	up, the pads and drop markers themselves, and the mast's guy wires and
	invisible parts (the cutscene's own seenThrough rule).

	A plain module its owner requires, not a registered service. Nothing runs
	at require time.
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

local Cutscene = require(script.Parent.Cutscene)
local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)
local Support = require(script.Parent.Parent.Parent.Events.Support)

type Ctx = Types.Ctx
type Landing = Types.Landing

local LANDING = CampaignConfig.Landing
local CUTSCENE = CampaignConfig.Cutscene
local MODELS = CampaignConfig.Models

local UP = Vector3.yAxis

-- "a downward ray from 200 studs above": the ground test starts this high
-- over the site's ground.
local FLOOR_FROM = 200
-- The hover's obstacles: anything on these rings round the centre, out to 20
-- studs (the rotor is 39.4 across), at OBSTACLE_BEARINGS each.
local OBSTACLE_RINGS = { 10, 20 }
local OBSTACLE_BEARINGS = 8
-- A tower nearer the site than this says nothing about which way the team comes from.
local APPROACH_MIN = 5
-- The cutscene's seenThrough: a part this thin across both smaller sides, or this see-through.
local THIN = 1
local INVISIBLE = 0.95

export type Candidate = {
	position: Vector3, -- the ground point (gather keeps only places with ground)
	source: string, -- "Pad" | "SupplyDrop" | "Ring"
	skyClear: boolean, -- all five sky rays clear
	maxStep: number, -- the largest height difference from the centre at the four points (math.huge: no ground)
	obstacleTop: number, -- the highest thing within 20 studs (measured where it can matter, else the ground)
}

export type LandingInput = {
	site: Vector3,
	siteGround: number,
	foot: Vector3, -- the mast's foot: the ground straight below the highest tagged red light
	candidates: { Candidate },
}

local Landing = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Landing] " .. message)
end

-- ── the rules (pure) ────────────────────────────────────────────────────────

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

--[[ The nose's direction once landed, flat and unit: flat(board - lz) crossed
     with up, which turns the open LEFT door toward `board`. Where the board is
     on the landing zone itself, toward `foot` instead, and +X as the last
     word, so it is never NaN. ]]
function Landing.facing(lz: Vector3, board: Vector3, foot: Vector3): Vector3
	local toward = Vector3.new(board.X - lz.X, 0, board.Z - lz.Z)
	if toward.Magnitude < 1e-3 then
		toward = Vector3.new(foot.X - lz.X, 0, foot.Z - lz.Z)
	end
	if toward.Magnitude < 1e-3 then
		toward = Vector3.xAxis
	end
	return toward:Cross(UP).Unit
end

--[[ PURE. Where it lands, from what gather measured: the header's rules.
     Always returns a landing. ]]
function Landing.pick(input: LandingInput): Landing
	local site, foot = input.site, input.foot
	local pad = nil
	local best, bestScore = nil, math.huge
	local fallback, fallbackScore = nil, math.huge
	for _, candidate in input.candidates do
		local position = candidate.position
		local grounded = math.abs(position.Y - input.siteGround) <= LANDING.FloorBand
		if grounded and flatDistance(position, foot) >= CUTSCENE.LandingFromMast then
			local penalty = LANDING.SourcePenalty[candidate.source] or LANDING.SourcePenalty.Ring
			local score = math.abs(flatDistance(position, site) - LANDING.PreferDistance) + penalty
			if candidate.skyClear and candidate.maxStep <= LANDING.MaxStep then
				if candidate.source == "Pad" then
					pad = pad or candidate
				elseif score < bestScore then
					best, bestScore = candidate, score
				end
			end
			if score < fallbackScore then
				fallback, fallbackScore = candidate, score
			end
		end
	end
	local chosen = pad or best
	local position, hover, source
	if chosen then
		position, hover, source = chosen.position, 0, chosen.source
	elseif fallback then
		position = fallback.position
		hover = math.clamp(fallback.obstacleTop - position.Y + LANDING.HoverPad, 0, LANDING.HoverMax)
		source = "Hover"
	else
		local out = Vector3.new(site.X - foot.X, 0, site.Z - foot.Z)
		local first = input.candidates[1]
		if out.Magnitude < 1e-3 and first then
			out = Vector3.new(first.position.X - foot.X, 0, first.position.Z - foot.Z)
		end
		if out.Magnitude < 1e-3 then
			out = Vector3.xAxis
		end
		position = Vector3.new(foot.X, input.siteGround, foot.Z) + out.Unit * CUTSCENE.LandingFromMast
		hover = LANDING.HoverMax
		source = "Hover"
	end
	return {
		position = position,
		facing = Landing.facing(position, site, foot),
		hover = hover,
		board = site,
		source = source,
	}
end

-- ── what the world says (impure) ────────────────────────────────────────────

-- A model's box centre, a part's own; the mean of the parts for anything else.
-- CutsceneController's centreOf, so the server and every client find one top light.
local function centreOf(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	end
	if instance:IsA("Model") then
		local ok, box = pcall(instance.GetBoundingBox, instance)
		if ok then
			return box.Position
		end
	end
	local parts = ModelKit.partsOf(instance)
	if #parts == 0 then
		return nil
	end
	local sum = Vector3.zero
	for _, part in parts do
		sum += part.Position
	end
	return sum / #parts
end

--[[ What a tagged light stands on, which the foot ray passes through:
     CutsceneController's structureOf. The Finale Beacon when the light is in
     it; Workspace.FL_Campaign (and the beacon, when the map has one) for a
     light Campaign put up itself; else the outermost model short of the
     live map. ]]
local function structureOf(light: Instance, beacon: Instance?): { Instance }
	if beacon and (light == beacon or light:IsDescendantOf(beacon)) then
		return { beacon }
	end
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	if world and light:IsDescendantOf(world) then
		return if beacon then { world, beacon } else { world }
	end
	local live = Workspace:FindFirstChild(MapConfig.LiveFolder)
	local outermost = nil
	local node = light.Parent
	while node and node ~= Workspace and node ~= live and not (live and node.Parent == live) do
		if node:IsA("Model") then
			outermost = node
		end
		node = node.Parent
	end
	return { outermost or light }
end

local function characters(): { Instance }
	local list = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	return list
end

--[[ The radio mast's foot, as every client's cutscene finds it
     (CutsceneController.resolveBeacon, the tagged path): the highest red light
     Campaign tagged, a light nested in another tagged one counting once as
     the outermost, and the ground straight below its centre, the ray passing
     through what it stands on, every character and the horde. Nil with no
     tagged light. Two lights about as high are ranked by Cutscene.ranksAbove,
     the rule every client ranks them by, so the foot kept clear here is the
     one the climb starts from on every screen. ]]
function Landing.mastFoot(beacon: Instance?): Vector3?
	local every = CollectionService:GetTagged(Attributes.CampaignRedLightTag)
	local tagged = {}
	for _, light in every do
		if light:IsDescendantOf(Workspace) then
			tagged[light] = true
		end
	end
	local top, topLight = nil, nil
	for _, light in every do
		local outermost = tagged[light] == true
		local parent = light.Parent
		while outermost and parent and parent ~= Workspace do
			outermost = not tagged[parent]
			parent = parent.Parent
		end
		if outermost then
			local centre = centreOf(light)
			if centre and (not top or Cutscene.ranksAbove(centre, top)) then
				top, topLight = centre, light
			end
		end
	end
	if not top then
		return nil
	end
	local ignore = characters()
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	for _, each in structureOf(topLight, beacon) do
		table.insert(ignore, each)
	end
	local hit = Workspace:Raycast(top - UP, -UP * 2000, RaycastUtil.excluding(ignore))
	return Vector3.new(top.X, if hit then hit.Position.Y else top.Y - CUTSCENE.StandInMastHeight, top.Z)
end

local function flatUnit(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

local function survivorSpawn(): CFrame?
	local level = Registry.find("LevelService")
	if not level or typeof(level.getSurvivorSpawnCFrame) ~= "function" then
		return nil
	end
	local ok, frame = pcall(level.getSurvivorSpawnCFrame, level, 1)
	return if ok and typeof(frame) == "CFrame" then frame else nil
end

local function teamCentre(): Vector3?
	local sum, count = Vector3.zero, 0
	for _, character in characters() do
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			sum += root.Position
			count += 1
		end
	end
	return if count > 0 then sum / count else nil
end

--[[ The side the team comes from, seen from `from`: flat and unit, toward the
     last light tower that is not standing right there, else the team's
     centre, else the survivor spawn, else +X. Where the fallback switch box
     faces and where the ring samples start. ]]
function Landing.approach(ctx: Ctx, from: Vector3): Vector3
	local towers = ctx and ctx.towers or {}
	for index = #towers, 1, -1 do
		local site = towers[index].site
		local away = site and Vector3.new(site.position.X - from.X, 0, site.position.Z - from.Z)
		if away and away.Magnitude >= APPROACH_MIN then
			return away.Unit
		end
	end
	local centre = teamCentre()
	local toward = centre and flatUnit(centre - from)
	if toward and flatDistance(centre, from) >= APPROACH_MIN then
		return toward
	end
	local spawn = survivorSpawn()
	toward = spawn and flatUnit(spawn.Position - from)
	if toward and flatDistance(spawn.Position, from) >= APPROACH_MIN then
		return toward
	end
	return Vector3.xAxis
end

--[[ Every Helicopter Pad in the live map (the name, or the name and a
     number, matched forgivingly), nearest `foot` first. ]]
local function padsIn(root: Instance?, foot: Vector3): { BasePart }
	local pads = {}
	if not root then
		return pads
	end
	for _, found in ModelKit.findAll(root, MODELS.HelicopterPad) do
		table.insert(pads, found.instance)
	end
	table.sort(pads, function(a, b)
		local ca, cb = centreOf(a), centreOf(b)
		local da = if ca then flatDistance(ca, foot) else math.huge
		local db = if cb then flatDistance(cb, foot) else math.huge
		return da < db
	end)
	return pads
end

-- The cutscene's seenThrough: a guy wire, a cable, a strut, anything invisible.
local function seenThrough(part: BasePart): boolean
	if part.Transparency >= INVISIBLE then
		return true
	end
	local size = part.Size
	local middle = size.X
		+ size.Y
		+ size.Z
		- math.min(size.X, size.Y, size.Z)
		- math.max(size.X, size.Y, size.Z)
	return middle < THIN
end

--[[ The ground at (x, z): from FLOOR_FROM over the site's ground down to
     FloorBand under it, through the Finale Beacon. Nil where there is none,
     or it is a surface nothing may stand on. ]]
local function groundAt(x: number, z: number, siteGround: number, beacon: Instance?): Vector3?
	local start = Vector3.new(x, siteGround + FLOOR_FROM - 3, z)
	local ground =
		ModelKit.groundBelow(start, if beacon then { beacon } else {}, FLOOR_FROM - 3 + LANDING.FloorBand + 1)
	return ground
end

--[[ Builds a candidate at (x, z): the ground under it and the four points
     round it, the sky over all five, and (only where it can matter, a place
     that fails the sky or the flatness, which pick may hover over) the
     highest thing within 20 studs (OBSTACLE_RINGS). Nil where there is no ground. ]]
local function measure(
	x: number,
	z: number,
	source: string,
	input: LandingInput,
	beacon: Instance?,
	skyParams: RaycastParams
): Candidate?
	local siteGround = input.siteGround
	local centre = groundAt(x, z, siteGround, beacon)
	if not centre then
		return nil
	end
	local clearance = LANDING.Clearance
	local maxStep = 0
	local skyClear = Workspace:Raycast(centre + UP, UP * LANDING.SkyCheck, skyParams) == nil
	for _, offset in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local point = centre + offset * clearance
		local ground = groundAt(point.X, point.Z, siteGround, beacon)
		if ground then
			maxStep = math.max(maxStep, math.abs(ground.Y - centre.Y))
		else
			maxStep = math.huge
		end
		if skyClear then
			local from = if ground then ground + UP else Vector3.new(point.X, centre.Y + 1, point.Z)
			skyClear = Workspace:Raycast(from, UP * LANDING.SkyCheck, skyParams) == nil
		end
	end
	-- Only a place that fails can be hovered over, so only there is it worth the rays.
	local obstacleTop = centre.Y
	if not (skyClear and maxStep <= LANDING.MaxStep) then
		local high = centre.Y + LANDING.SkyCheck
		local drop = UP * -(LANDING.SkyCheck + LANDING.FloorBand)
		local hit = Workspace:Raycast(Vector3.new(centre.X, high, centre.Z), drop, skyParams)
		if hit then
			obstacleTop = math.max(obstacleTop, hit.Position.Y)
		end
		for _, radius in OBSTACLE_RINGS do
			for k = 0, OBSTACLE_BEARINGS - 1 do
				local angle = k * 2 * math.pi / OBSTACLE_BEARINGS
				local at = Vector3.new(
					centre.X + math.cos(angle) * radius,
					high,
					centre.Z + math.sin(angle) * radius
				)
				hit = Workspace:Raycast(at, drop, skyParams)
				if hit then
					obstacleTop = math.max(obstacleTop, hit.Position.Y)
				end
			end
		end
	end
	return {
		position = centre,
		source = source,
		skyClear = skyClear,
		maxStep = maxStep,
		obstacleTop = obstacleTop,
	}
end

--[[ Impure: the candidates round `site` and what the world says about each,
     for pick. See the header. ]]
function Landing.gather(ctx: Ctx, site: Vector3): LandingInput
	local finale = ctx and ctx.finale
	local beacon = finale and finale.beacon
	local root = ctx and ctx.root

	local siteGroundPoint = ModelKit.groundBelow(site, if beacon then { beacon } else {}, LANDING.FloorBand)
	local siteGround = if siteGroundPoint then siteGroundPoint.Y else site.Y
	local foot = Landing.mastFoot(beacon)
	if not foot then
		warnOnce(
			"nofoot",
			"no red light is tagged; the landing zone keeps its distance from the finale site instead"
		)
		foot = Vector3.new(site.X, siteGround, site.Z)
	end
	local input: LandingInput = { site = site, siteGround = siteGround, foot = foot, candidates = {} }

	--[[ A pad wins outright when it passes, so it has to be one the team can
	     run to: further out than SearchRadius from the site, the flight and the
	     boarding would happen out of sight of the finale they just held. ]]
	local pads = {}
	for _, pad in padsIn(root, foot) do
		local centre = centreOf(pad)
		if centre and flatDistance(centre, site) <= LANDING.SearchRadius then
			table.insert(pads, pad)
		else
			warnOnce(
				"farpad:" .. (if root then root.Name else "?"),
				string.format(
					"a %s in %s stands more than %d studs from the finale site and is not used",
					MODELS.HelicopterPad,
					if root then root.Name else "the map",
					LANDING.SearchRadius
				)
			)
		end
	end
	local drops = {}
	for _, part in Support.dropPoints() do
		if flatDistance(part.Position, site) <= LANDING.SearchRadius then
			table.insert(drops, part)
		end
	end

	-- What the sky and the hover's obstacle rays see past (see the header).
	local ignore = characters()
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	if world then
		for _, child in world:GetChildren() do
			if child.Name ~= "Towers" then
				table.insert(ignore, child)
			end
		end
	end
	for _, marker in pads do
		table.insert(ignore, marker)
	end
	for _, marker in drops do
		table.insert(ignore, marker)
	end
	if beacon then
		for _, part in ModelKit.partsOf(beacon) do
			if seenThrough(part) then
				table.insert(ignore, part)
			end
		end
	end
	local skyParams = RaycastUtil.excluding(ignore)

	local function add(x: number, z: number, source: string)
		local candidate = measure(x, z, source, input, beacon, skyParams)
		if candidate then
			table.insert(input.candidates, candidate)
		end
	end

	for _, pad in pads do
		local centre = centreOf(pad)
		if centre then
			add(centre.X, centre.Z, "Pad")
		end
	end
	for _, drop in drops do
		add(drop.Position.X, drop.Position.Z, "SupplyDrop")
	end
	local approach = Landing.approach(ctx, site)
	local step = 2 * math.pi / LANDING.Bearings
	for _, radius in LANDING.RingRadii do
		for k = 0, LANDING.Bearings - 1 do
			-- The side the team comes from first, then out either way from it.
			local angle = math.ceil(k / 2) * (if k % 2 == 1 then step else -step)
			local c, s = math.cos(angle), math.sin(angle)
			local direction = Vector3.new(approach.X * c + approach.Z * s, 0, approach.Z * c - approach.X * s)
			add(site.X + direction.X * radius, site.Z + direction.Z * radius, "Ring")
		end
	end
	return input
end

return Landing
