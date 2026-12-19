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
	Finale Beacon, whose hut roof is never a landing zone, all but any
	Helicopter Pad inside it. A map's author may build the mast, its hut and
	its helipad as one model, and a pad in there is ground like a pad
	anywhere else (groundBelow's `keep`: the pads gather kept that are inside
	the beacon, listed once a search), while the hut, the legs and the plinth
	round it stay seen past. That is the landing places' own ground only: the
	site's ground and the mast's foot still see past the whole beacon, as
	every client's foot does. The sky and the hover's obstacle rays see
	everything a helicopter would hit, the light towers and the mast's hut
	and legs included, and see past what it would not: characters, the horde,
	the gore, the props and markers Campaign put up, the pads and drop
	markers themselves, and the mast's guy wires and invisible parts (the
	cutscene's own seenThrough rule).

	── WHAT IT TELLS THE MAP'S AUTHOR ──────────────────────────────────────────
	Nothing on screen shows where the helicopter sets down before the escape,
	so report, once the finale's landing is chosen (Finale's chooseLanding,
	the kept one only), says it in the Output, once a map each: that the
	helicopter will hover, how many of the places tried failed which of
	pick's tests (the two that failed most) and what to build instead; and
	each Helicopter Pad within SearchRadius that is passed over for a test
	it failed, by name, with what was measured there. failedTests is pick's
	four tests, each negated as pick writes it, and scripts/campaign_finale.py
	holds the two to the same four conditions: change a rule in pick and
	change it there too. Nothing report does changes the landing.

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
	skyHit: Instance?, -- the first thing a sky ray met (nil when skyClear), for report
	skyAt: Vector3?, -- where that ray met it, for report
}

-- A Helicopter Pad gather measured, for report.
export type PadTried = {
	pad: Instance, -- a Helicopter Pad within SearchRadius of the site
	candidate: Candidate?, -- what was measured at its middle; nil where it has no ground
}

export type LandingInput = {
	site: Vector3,
	siteGround: number,
	foot: Vector3, -- the mast's foot: the ground straight below the highest tagged red light
	candidates: { Candidate },
	pads: { PadTried }?, -- every pad gather measured, for report; pick never reads it
	tried: number?, -- how many places gather measured, ground or none, for report; pick never reads it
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
     FloorBand under it, seeing past `through` (the Finale Beacon) but for
     `keep` (the Helicopter Pads inside it), both made once a search. Nil
     where there is none, or it is a surface nothing may stand on. ]]
local function groundAt(
	x: number,
	z: number,
	siteGround: number,
	through: { Instance },
	keep: { Instance }
): Vector3?
	local start = Vector3.new(x, siteGround + FLOOR_FROM - 3, z)
	local ground = ModelKit.groundBelow(start, through, FLOOR_FROM - 3 + LANDING.FloorBand + 1, keep)
	return ground
end

--[[ Builds a candidate at (x, z): the ground under it and the four points
     round it, the sky over all five (and the first thing a sky ray met, and
     where, for report), and (only where it can matter, a place that fails
     the sky or the flatness, which pick may hover over) the highest thing
     within 20 studs (OBSTACLE_RINGS). Nil where there is no ground. ]]
local function measure(
	x: number,
	z: number,
	source: string,
	input: LandingInput,
	through: { Instance },
	keep: { Instance },
	skyParams: RaycastParams
): Candidate?
	local siteGround = input.siteGround
	local centre = groundAt(x, z, siteGround, through, keep)
	if not centre then
		return nil
	end
	local clearance = LANDING.Clearance
	local maxStep = 0
	local over = Workspace:Raycast(centre + UP, UP * LANDING.SkyCheck, skyParams)
	local skyClear = over == nil
	local skyHit = if over then over.Instance else nil
	local skyAt = if over then over.Position else nil
	for _, offset in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local point = centre + offset * clearance
		local ground = groundAt(point.X, point.Z, siteGround, through, keep)
		if ground then
			maxStep = math.max(maxStep, math.abs(ground.Y - centre.Y))
		else
			maxStep = math.huge
		end
		if skyClear then
			local from = if ground then ground + UP else Vector3.new(point.X, centre.Y + 1, point.Z)
			over = Workspace:Raycast(from, UP * LANDING.SkyCheck, skyParams)
			skyClear = over == nil
			skyHit = if over then over.Instance else nil
			skyAt = if over then over.Position else nil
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
		skyHit = skyHit,
		skyAt = skyAt,
	}
end

--[[ Impure: the candidates round `site` and what the world says about each,
     for pick. See the header. ]]
function Landing.gather(ctx: Ctx, site: Vector3): LandingInput
	local finale = ctx and ctx.finale
	local beacon = finale and finale.beacon
	local root = ctx and ctx.root
	-- What every ground test sees past, made once a search (see the header).
	local through = if beacon then { beacon } else {}

	local siteGroundPoint = ModelKit.groundBelow(site, through, LANDING.FloorBand)
	local siteGround = if siteGroundPoint then siteGroundPoint.Y else site.Y
	local foot = Landing.mastFoot(beacon)
	if not foot then
		warnOnce(
			"nofoot",
			"no red light is tagged; the landing zone keeps its distance from the finale site instead"
		)
		foot = Vector3.new(site.X, siteGround, site.Z)
	end
	local tried: { PadTried } = {}
	local input: LandingInput =
		{ site = site, siteGround = siteGround, foot = foot, candidates = {}, pads = tried, tried = 0 }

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
				"farpad:" .. pad:GetFullName(),
				string.format(
					"%s stands %s studs from the finale site, more than %d, and is not used",
					pad:GetFullName(),
					if centre
						then string.format("%.0f", flatDistance(centre, site))
						else "an unknown number of",
					LANDING.SearchRadius
				)
			)
		end
	end
	--[[ The pads among those that are inside the Finale Beacon: ground all
	     the same, where the rest of the mast is seen past (see the header).
	     Listed once here, so a ground test costs one short ray more, and only
	     on a map whose mast holds a pad. ]]
	local keep: { Instance } = {}
	if beacon then
		for _, pad in pads do
			if pad:IsDescendantOf(beacon) then
				table.insert(keep, pad)
			end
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

	local places = 0
	local function add(x: number, z: number, source: string): Candidate?
		places += 1
		local candidate = measure(x, z, source, input, through, keep, skyParams)
		if candidate then
			table.insert(input.candidates, candidate)
		end
		return candidate
	end

	-- Each pad with what was measured at its middle (nil: no ground there), for report.
	for _, pad in pads do
		local centre = centreOf(pad)
		if centre then
			table.insert(tried, { pad = pad, candidate = add(centre.X, centre.Z, "Pad") })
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
	input.tried = places
	return input
end

-- ── what it tells the map's author (impure: the Output) ─────────────────────

--[[ PURE. Which of pick's four tests `candidate` fails, in pick's order:
     "band" (its ground more than FloorBand above or below the site's),
     "mast" (nearer than LandingFromMast to the mast's foot, measured flat),
     "sky" (a sky ray met something) and "level" (the ground at the four
     points more than MaxStep off its middle's, or missing). Each is pick's
     own condition, negated, and scripts/campaign_finale.py holds the two to
     the same four: change a rule in pick and change it here too. Empty: it
     passes every test. ]]
local function failedTests(input: LandingInput, candidate: Candidate): { string }
	local failed = {}
	local position, foot = candidate.position, input.foot
	if not (math.abs(position.Y - input.siteGround) <= LANDING.FloorBand) then
		table.insert(failed, "band")
	end
	if not (flatDistance(position, foot) >= CUTSCENE.LandingFromMast) then
		table.insert(failed, "mast")
	end
	if not candidate.skyClear then
		table.insert(failed, "sky")
	end
	if not (candidate.maxStep <= LANDING.MaxStep) then
		table.insert(failed, "level")
	end
	return failed
end

--[[ How report breaks a tie between two reasons that failed as many places:
     the one a map's author can most often fix by moving or clearing
     something first. "ground" is a place with no floor at all. ]]
local REASON_RANK = table.freeze({ sky = 1, level = 2, band = 3, mast = 4, ground = 5 })

--[[ A measurement to a tenth of a stud, rounded away from the limit it broke
     (`up` for one over its limit, down for one under it), so it never reads
     as the limit itself. ]]
local function studs(value: number, up: boolean): string
	local tenths = value * 10
	return string.format("%.1f", (if up then math.ceil(tenths) else math.floor(tenths)) / 10)
end

--[[ What the finale is fought round, in a map builder's words: the radio
     mast; with no Finale Beacon, the light tower that sends the signal; with
     no tower either, the signal pole Campaign puts up at the start. ]]
local function placeName(ctx: Ctx): string
	local finale = ctx and ctx.finale
	if finale and finale.beacon then
		return "the radio mast"
	elseif finale and (tonumber(finale.signalTower) or 0) > 0 then
		return "the light tower that sends the signal"
	end
	return "the signal pole at the start"
end

--[[ One test a pad failed, in a map builder's words: what was measured
     there, the limit, and what to do. `place` is placeName's. `advise` puts
     the Finale Beacon's look-through on the end, for a pad inside it (report
     says which of its reasons carries that): the four points round such a
     pad find the ground through the mast's own parts, so a pad on a deck,
     a platform or a roof of the mast reads as standing over a drop (the
     level test) and, where the deck stands clear of the ground, as having
     that deck over the points (the sky test), unless the pad itself reaches
     them. ]]
local function padWhy(
	key: string,
	input: LandingInput,
	candidate: Candidate,
	place: string,
	advise: boolean
): string
	local position = candidate.position
	local why
	if key == "band" then
		local rise = position.Y - input.siteGround
		why = string.format(
			"the ground there is %s studs %s the foot of %s, and may be at most %d above or below it "
				.. "(keep it about level with the foot, not up on a roof or down in a dip)",
			studs(math.abs(rise), true),
			if rise > 0 then "above" else "below",
			place,
			LANDING.FloorBand
		)
	elseif key == "mast" then
		why = string.format(
			"its middle is %s studs from the foot of %s, and must be at least %d (move it further out)",
			studs(flatDistance(position, input.foot), false),
			place,
			CUTSCENE.LandingFromMast
		)
	elseif key == "sky" then
		local what = candidate.skyHit
		why = string.format(
			"something stands over it%s, and nothing may, for %d studs straight up from its middle and from "
				.. "four points %d studs out to each side (move it into the open, clear of roofs, trees, wires "
				.. "and the mast)",
			if what then " (" .. what:GetFullName() .. ")" else "",
			LANDING.SkyCheck,
			LANDING.Clearance
		)
	elseif candidate.maxStep == math.huge then
		why = string.format(
			"one of the four points %d studs out from its middle has no floor under it (an edge, a drop, or "
				.. "a part named Roof, Wall or Ceiling)",
			LANDING.Clearance
		)
	else
		why = string.format(
			"the ground %d studs out from its middle is up to %s studs higher or lower than its middle, and "
				.. "may be at most %d (give it level ground %d studs all round)",
			LANDING.Clearance,
			studs(candidate.maxStep, true),
			LANDING.MaxStep,
			LANDING.Clearance
		)
	end
	if advise then
		why ..= string.format(
			"; the landing search looks through the %s's own parts round a pad inside it, as if they were "
				.. "not there, so on a deck, a platform or a roof that is part of the mast, make the pad itself "
				.. "wider than %d studs, or move what it stands on out of the %s",
			MODELS.FinaleBeacon,
			LANDING.Clearance * 2,
			MODELS.FinaleBeacon
		)
	end
	return why
end

-- How many of the places tried failed one reason, in a map builder's words.
local function tallyWhy(key: string, count: number, place: string): string
	local have = if count == 1 then "has" else "have"
	local are = if count == 1 then "is" else "are"
	if key == "sky" then
		return string.format(
			"%d %s something overhead (the sky must be clear %d studs up, %d studs all round)",
			count,
			have,
			LANDING.SkyCheck,
			LANDING.Clearance
		)
	elseif key == "level" then
		return string.format(
			"%d %s on ground that is not level (it rises or falls more than %d studs, or ends, within %d studs)",
			count,
			are,
			LANDING.MaxStep,
			LANDING.Clearance
		)
	elseif key == "band" then
		return string.format(
			"%d %s more than %d studs above or below the foot of %s",
			count,
			are,
			LANDING.FloorBand,
			place
		)
	elseif key == "mast" then
		return string.format(
			"%d %s closer than %d studs to the foot of %s",
			count,
			are,
			CUTSCENE.LandingFromMast,
			place
		)
	end
	return string.format(
		"%d %s no floor under %s to land on (nothing with CanCollide on, or a part named Roof, Wall or Ceiling)",
		count,
		have,
		if count == 1 then "it" else "them"
	)
end

--[[ Impure: the lines in the Output the header promises, once a map each,
     for `landing`, what pick made of `input` (gather's):
       * each Helicopter Pad within SearchRadius that it does not land on
         and that fails one of pick's tests, or has no ground under its
         middle, by name, with every test it failed and what was measured
         there. A pad that passes but loses to one nearer the foot says
         nothing: it failed none;
       * a hover: how many of the places tried failed which test, the two
         that failed most, and what to build instead. ]]
function Landing.report(ctx: Ctx, input: LandingInput, landing: Landing)
	if typeof(input) ~= "table" or typeof(landing) ~= "table" then
		return
	end
	local root = ctx and ctx.root
	local map = if root then root.Name else "the map"
	local beacon = ctx and ctx.finale and ctx.finale.beacon
	local place = placeName(ctx)
	local hovering = landing.source == "Hover"
	local pads = input.pads or {}

	local used: Instance? = nil
	for _, each in pads do
		local candidate = each.candidate
		if landing.source == "Pad" and candidate and candidate.position == landing.position then
			used = each.pad
			break
		end
	end
	local instead = if hovering
		then "hovers instead"
		elseif used then string.format("lands on %s instead", used:GetFullName())
		else "sets down where the game found room itself"

	-- Every pad but the one it lands on.
	for _, each in pads do
		local why = {}
		local candidate = each.candidate
		if each.pad ~= used and not candidate then
			table.insert(
				why,
				string.format(
					"there is no floor under its middle the helicopter may land on (nothing with CanCollide on "
						.. "between %d studs above and %d studs below the foot of %s, or only a part named Roof, "
						.. "Wall or Ceiling, or one inside a model of that name)",
					FLOOR_FROM,
					LANDING.FloorBand,
					place
				)
			)
		elseif each.pad ~= used and candidate then
			local failed = failedTests(input, candidate)
			--[[ The look-through (padWhy's `advise`), once, for a pad inside
			     the Finale Beacon: on the level reason when it failed that,
			     else on a sky reason whose first hit is part of the mast lower
			     than the pad's own middle, so under it rather than over it. A
			     deck on legs under MaxStep high passes the level test and
			     fails only the sky (the four points' rays start on the ground
			     under it and meet it), the deck itself named as standing over
			     the pad, which without this would read as nonsense. A part of
			     the mast that is over the pad is just that, and gets nothing. ]]
			local advise: string? = nil
			if beacon and each.pad:IsDescendantOf(beacon) then
				local hit, at = candidate.skyHit, candidate.skyAt
				if table.find(failed, "level") then
					advise = "level"
				elseif
					table.find(failed, "sky")
					and hit
					and at
					and hit:IsDescendantOf(beacon)
					and at.Y < candidate.position.Y
				then
					advise = "sky"
				end
			end
			for _, key in failed do
				table.insert(why, padWhy(key, input, candidate, place, key == advise))
			end
		end
		if #why > 0 then
			warnOnce(
				"pad:" .. each.pad:GetFullName(),
				string.format(
					"%s is passed over: %s. The helicopter %s",
					each.pad:GetFullName(),
					table.concat(why, "; and "),
					instead
				)
			)
		end
	end

	if not hovering then
		return
	end
	local counts = { sky = 0, level = 0, band = 0, mast = 0, ground = 0 }
	for _, candidate in input.candidates do
		for _, key in failedTests(input, candidate) do
			counts[key] += 1
		end
	end
	local tried = math.max(tonumber(input.tried) or 0, #input.candidates)
	counts.ground = tried - #input.candidates
	local order = { "sky", "level", "band", "mast", "ground" }
	table.sort(order, function(a: string, b: string): boolean
		if counts[a] ~= counts[b] then
			return counts[a] > counts[b]
		end
		return REASON_RANK[a] < REASON_RANK[b]
	end)
	local said = {}
	for _, key in order do
		if counts[key] > 0 and #said < 2 then
			table.insert(said, tallyWhy(key, counts[key], place))
		end
	end
	if #said == 0 then
		table.insert(said, "none passes every test")
	end
	warnOnce(
		"hover:" .. map,
		string.format(
			"the helicopter finds nowhere to land near %s in %s, so it will hover %d studs up and the team "
				.. "climbs in from the air. Of the %d places it tried, %s. Put a %s on a flat, open spot %d to "
				.. "%d studs from %s, about level with its foot: a level circle %d studs across with nothing "
				.. "overhead",
			place,
			map,
			math.floor(landing.hover + 0.5),
			tried,
			table.concat(said, ", and "),
			MODELS.HelicopterPad,
			CUTSCENE.LandingFromMast,
			LANDING.SearchRadius,
			place,
			LANDING.Clearance * 2
		)
	)
end

return Landing
