--!nonstrict
--[[
	Towers — one Campaign light tower: putting it up, the rule that fills it and
	knocks it out, and how it looks in each state.

	A plain module CampaignService requires, not a registered service. Nothing
	runs at require time.

	── THE STATES ──────────────────────────────────────────────────────────────
	  Locked    built and standing down the route from prep, dark, no ring. It
	            can never be captured.
	  Sealed    unlocked with a puzzle still to solve (Campaign/TowerPuzzles):
	            a blue-grey ring that takes no workers, and the thin amber beam
	            while it is the target. `step` never sees it; solved, it goes
	            Dark (`solve`) and is never Sealed again, relit or not.
	  Dark      unlocked: a white ring on the ground. A survivor on their feet
	            inside it is a worker, and the first worker starts it filling
	            (from a little way up, after a clean job at its puzzle:
	            `headStart`).
	  Kindling  filling. Progress never decays: a tower left at half is half
	            done when the team comes back to it.
	  Lit       lamps blazing, a warm beam into the sky, the generator humming
	            (and, on the built-in tower, light shafts from the lenses and
	            grey puffs from the exhaust). A boss standing in the ring for
	            KnockSeconds, or a crowd of Commons in it with nobody to hold it
	            for OverrunSeconds, puts it out.
	  Blown     out. Sparks, the lights off (black exhaust smoke on the
	            built-in tower), and after BlownCooldown it is Dark again,
	            relit at RelightFactor of the work. Once lit, a tower
	            always counts toward the finale, so this never takes the
	            finale away; it only makes the night harder (see `pressure`).

	── WHAT IS PURE ────────────────────────────────────────────────────────────
	`step` is the whole of the rule above as one function of the tower, what is
	in its ring this tick, the roster and the tick's length: no instance, no
	clock, no service. Every duration in it is accumulated from `dt`, so a
	pause (which stops the ticks) freezes every timer with it, and so is
	`tower.age`, the tower's own clock that the threat line's cooldown and the
	blow's cooldown are measured on. `workSeconds`, `hostiles`, `outCount`,
	`pressure` and `skyShift` are pure too. scripts/campaign_towers.py ports
	all of them line for line, runs them against the real CampaignConfig, and
	holds each to the exact Luau it was ported from, so change both or neither.

	── WHAT IT BUILDS ──────────────────────────────────────────────────────────
	The tower is LightTowerModel.build() unless the map's author supplied one
	(ModelKit.resolve: ReplicatedStorage, then ServerStorage > Assets >
	Objectives > Light Tower). It is seated on its site by its bounding box and
	turned so its Panel (+Z) faces back down the route, named FL Light Tower n,
	tagged FL_LightTower and FL_CampaignProp (destruction and paint leave it
	alone), and parented to Workspace.FL_Campaign.Towers, outside the map.
	Its pivot is then moved to the middle of its ring on the floor, facing the
	way it was turned, so anything that wants "where is this tower" reads
	GetPivot() and gets the ring's centre whatever the model's own pivot was.

	Beside it, never inside it (a 140-stud beam inside the model would make its
	bounding box 140 studs tall): one invisible part, FL Light Tower n Ring, at
	the ring's center. In it are the ring (Assets/LightMarks: a round band
	drawn on the ground, unlit, its outer edge exactly Radius out), the two
	attachments the beam runs between (the crown, and BeamHeight above it), the
	beam (LightMarks again: a soft column), the sparks, and the sounds, which
	play from it.

	The built-in tower, and never a supplied one (that is its author's own),
	is dressed as well, inside the model so it goes with it: a soft light
	shaft out of each lens, on only while it is lit; LIGHT TOWER n printed on
	the white strip over its control panel; a big stencilled n on the
	generator's far (-Z) side; and an exhaust that puffs light grey while it
	is lit and pours black smoke for the BlownCooldown after it is knocked out
	or overrun, until its ring turns white again. No parts and no lights: a
	Beam per lens between two attachments in it, two SurfaceGuis, and two
	ParticleEmitters on one attachment over the exhaust. A copy built with
	studio-scripts/BuildLightTower.lua is the bare model, without them.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local SoftShaft = require(Shared.Util.SoftShaft)
local Trove = require(Shared.Util.Trove)

local LightMarks = require(script.Parent.Parent.Parent.Assets.LightMarks)
local LightTowerModel = require(script.Parent.Parent.Parent.Assets.LightTowerModel)
local WorkLightModel = require(script.Parent.Parent.Parent.Assets.WorkLightModel)
local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)

type Tower = Types.Tower
type Site = Types.Site

-- What `step` is told about a ring each tick. `hostiles` is `hostiles()` of
-- InfectedService:countNear's answer; `bossKind` is the boss it found, if any.
export type Census = {
	workers: number,
	hostiles: number,
	commons: number,
	bossKind: string?,
}

local TOWERS = CampaignConfig.Towers
local MODELS = CampaignConfig.Models
local TA = Attributes.LightTower

-- Thresholds are compared this far short, so a timer that has accumulated
-- 0.2 thirteen times is past 2.6 and not short of it by a rounding error.
local EPSILON = 1e-6
-- Debug.QuickTest lights towers this many times faster.
local QUICK_FACTOR = 4
-- The progress at which a first lighting of tower 2 or later calls the horde.
local HALF = 0.5
-- The most of its bar a tower may start with (headStart): short of HALF, so the horde is still called.
local HEAD_START_MOST = 0.45

-- How far over the floor a respawned root is put: LevelService's own height
-- for a survivor spawn, which drops the body onto the floor rather than into it.
local SPAWN_ROOT_HEIGHT = 6
-- Respawn spots: this many bearings round the ring, kept this far clear of the
-- trailer's corners, and on ground no higher or lower than this off the ring's.
local RESPAWN_BEARINGS = 8
local RESPAWN_MARGIN = 1.5
local RESPAWN_STEP = 4

-- The ring on the ground: a band this wide, with this many ticks round it.
local RING_WIDTH = 0.6
local RING_TICKS = 12
local RING_COLOR = table.freeze({
	Sealed = Color3.fromRGB(122, 146, 186),
	Dark = Color3.fromRGB(240, 240, 236),
	Kindling = Color3.fromRGB(255, 170, 60),
	Lit = LightTowerModel.LightColor,
	Blown = Color3.fromRGB(220, 52, 40),
})
--[[ The light over the tower to go to: the amber of the sign over it and of the circle
     round its fuse, note or tag. A lit tower's is LightTowerModel's warm white and twice
     as wide, so from across the map the one that is lit and the one that is next are
     never taken for each other. ]]
local LOCATOR_COLOR = Color3.fromRGB(255, 176, 64)
--[[ How wide it is drawn. A column's light is gone at its edges, so one no wider than
     the config asks for looks thinner than that, and from across a map there are only a
     few pixels of it. ]]
local LOCATOR_WIDTH = TOWERS.LocatorBeamWidth * 1.4

-- The cache: the first item straight out from the Panel, the rest this many
-- degrees either side round the ring.
local CACHE_SPREAD = 28

-- Sparks when a tower blows.
local SPARK_COUNT = 40
local SPARK_COLOR = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 40))

-- With no Lamp in a supplied model: one invisible lamp this far under the top.
local FALLBACK_LAMP_DROP = 0.6

--[[ Open sky over the lamps (Sites' SKY), asked of the real lamps once the
     tower is seated: the crown and LAMP_BEARINGS columns round it, as far out
     as the furthest lamp reaches plus LAMP_MARGIN, from LAMP_BELOW under the
     lowest lamp up to OVERHANG_RISE over the crown, Sites' numbers for the
     built-in tower. ]]
local LAMP_MARGIN = 1.5
local LAMP_BEARINGS = 8
local LAMP_BELOW = 2
-- A work light's column: how far up its ceiling is looked for, how far under it the column ends, and how high it goes with none.
local CEILING_REACH = 40
local CEILING_GAP = 0.2
local OPEN_BEAM = 6
local OVERHANG_RISE = 40

-- Item spawn pads (ItemPlacer's tag), and how far over the ring's floor one may
-- sit and still be under the trailer: a shelf beside it is not.
local TAG_PAD = "FL_ItemSpawn"
local PAD_REACH_UP = 6

-- ── The built-in tower's dressing (never a supplied tower's) ────────────────

--[[ The light shafts. Every lens of LightTowerModel faces out and 40 degrees
     down, its glass 11.92 studs over the floor, so the middle of its light
     meets the floor 18.5 studs out along the shaft (14.2 out across the
     ground): the shaft is that long and fades to nothing at its end. As wide
     as the lens is tall at the glass, so it starts inside the lens's outline
     and under its visor, and SHAFT_WIDTH_FAR at the far end, which keeps every
     shaft clear of the rest of the trailer (the tightest is the hitch, under
     the +X lens's shaft). LightEmission adds it to what is behind, so it shows
     at night and all but vanishes by day, as a real one does. ]]
local SHAFT_LENGTH = 18.5
local SHAFT_WIDTH_LENS = 0.8
local SHAFT_WIDTH_FAR = 8
local SHAFT_TRANSPARENCY = 0.6 -- at the glass; 1 at the far end
local SHAFT_LAYERS = 4 -- one inside the other (Shared/Util/SoftShaft)

--[[ LIGHT TOWER n on the strip over the control panel: dark print on white,
     lit by the world like the strip, so it reads as ink on it. Drawn only
     this near, where it can be read at all (the text is at most 0.13 studs
     high). ]]
local LABEL_PIXELS = 200
local LABEL_DISTANCE = 30
local LABEL_INK = Color3.fromRGB(24, 24, 26)

--[[ The stencilled number on the generator's far side: a box on the housing's
     Front (-Z) face, in the housing's own studs from its middle. That is
     model x 3.35 to 5.005 and y 2.63 to 4.55 in LightTowerModel's rows (the
     housing stands at 2.85, 3.4): on the door nearer the hitch (the left one
     as you face that side), 0.2 clear of its handle (x 3.1, its edge at 3.15)
     and of the seam at x 5.23 (its edge at 5.205), 0.2 over the reflector
     strip's top (2.43) and 0.25 under the roof (4.8). Nothing stands in front
     of it there. At NUMBER_PIXELS the box is 83 x 96 pixels, under the 100
     that text can be drawn at, so TextScaled sizes the digit to the box rather
     than to that cap (its ink comes out about two thirds of the box's height,
     centred). Michroma, the face the
     fuse case's SPARES is stencilled in; a touch see-through, as sprayed
     paint is. ]]
local NUMBER_CENTRE = Vector2.new(1.3275, 0.19)
local NUMBER_SIZE = Vector2.new(1.655, 1.92)
local NUMBER_PIXELS = 50
local NUMBER_DISTANCE = 100
local NUMBER_INK = Color3.fromRGB(28, 26, 24)
local NUMBER_WEAR = 0.08

--[[ The exhaust's smoke comes from a point this far over the middle of the
     rain cap on the exhaust pipe (just clear of the cap's raised edge), and
     rises straight up whatever the cap's tilt. Two looks, each its own
     emitter: puffs, an idling generator's light grey breath, while it is
     lit; soot, the heavy black smoke of one just knocked out or overrun,
     while it is Blown. About 9 puffs or 48 soot particles in the air at a time
     per tower (the rate times the mean lifetime). ]]
local EXHAUST_LIFT = 0.15
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local PUFFS = table.freeze({
	color = ColorSequence.new(Color3.fromRGB(214, 214, 210), Color3.fromRGB(172, 172, 168)),
	-- Faded in over its first moment, so a puff swells out of the pipe instead of popping into being.
	transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	}),
	size = NumberSequence.new(0.4, 2.2),
	lifetime = NumberRange.new(1.8, 2.6),
	rate = 4,
	speed = NumberRange.new(2, 3.2),
	spread = 10,
	rise = 1,
	drag = 0.6,
	-- Partly its own colour whatever the light: it only puffs while the tower's lamps are on over it.
	lightInfluence = 0.4,
})
local SOOT = table.freeze({
	color = ColorSequence.new(Color3.fromRGB(34, 32, 30), Color3.fromRGB(62, 58, 56)),
	transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.1, 0.25),
		NumberSequenceKeypoint.new(0.6, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	}),
	size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.4, 2.6),
		NumberSequenceKeypoint.new(1, 4.6),
	}),
	lifetime = NumberRange.new(2.4, 3.6),
	rate = 16,
	speed = NumberRange.new(4, 6.5),
	spread = 14,
	rise = 2.5,
	drag = 0.8,
	lightInfluence = 1,
})

local Towers = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Towers] " .. message)
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function flatUnit(vector: Vector3, fallback: Vector3): Vector3
	local level = flat(vector)
	return if level.Magnitude > 1e-3 then level.Unit else fallback
end

-- ════════════════════════════════════════════════════════════════════════════
--  The rule (pure; ported to scripts/campaign_towers.py)
-- ════════════════════════════════════════════════════════════════════════════

--[[ How long this tower's current cycle takes with the whole team in its ring
     (up to MaxWorkers): BaseSeconds by tower order, times the crew rate of the
     roster, so that four in the ring of a four-player team, two of a two and
     one of a one all take exactly BaseSeconds. Recomputed every tick, so a
     player leaving changes only the rate. A relight is RelightFactor of it. ]]
function Towers.workSeconds(tower: Tower, roster: number): number
	local base = TOWERS.BaseSeconds
	local seconds = base[math.clamp(tower.index, 1, #base)] * CampaignConfig.crewRate(math.max(roster, 1))
	if tower.relight then
		seconds *= TOWERS.RelightFactor
	end
	if CampaignConfig.Debug.QuickTest then
		seconds /= QUICK_FACTOR
	end
	return seconds
end

--[[ How much of the horde is in a ring, for the contest: a Common or a special
     each count one and a boss that can knock a tower counts BossContestWeight,
     so one Tank stops a full crew. InfectedService.countNear never reports a
     Witch or a sleeper, which is why neither counts. ]]
function Towers.hostiles(commons: number, specials: number, bossKind: string?): number
	local boss = if bossKind == nil
		then 0
		elseif TOWERS.KnockKinds[bossKind] then TOWERS.BossContestWeight
		else 1
	return commons + specials + boss
end

--[[
	One tick of one tower. Returns what happened, at most one thing:

	  "Kindled"  the first worker set it filling this cycle
	  "Half"     a first lighting of tower 2 or later passed halfway
	  "Lit"      it came on (tower.relight says whether it was a relight)
	  "Threat"   a boss has stood in its lit ring for KnockWarnAt seconds,
	             at most once every ThreatSayCooldown of the tower's clock
	  "Blown"    knocked out, or overrun
	  "Dark"     its cooldown is over and it can be relit

	When two of them land on one tick (only a hitch could do it), the later
	one wins: Lit over Half over Kindled, Blown over Threat. A Locked tower
	does nothing; unlocking it is `unlock`'s job.
]]
function Towers.step(tower: Tower, census: Census, roster: number, dt: number): string?
	tower.age += dt
	local state = tower.state
	if state == "Locked" then
		return nil
	end

	if state == "Blown" then
		-- Nobody can work a blown tower, so its readout says so for the cooldown.
		tower.workers = 0
		if tower.age - tower.blownAt >= TOWERS.BlownCooldown - EPSILON then
			tower.state = "Dark"
			tower.progress = 0
			tower.kindled = false
			tower.relight = true
			return "Dark"
		end
		return nil
	end

	tower.workers = census.workers

	if state == "Lit" then
		tower.contested = false
		local before = tower.knock
		if TOWERS.KnockEnabled and census.bossKind ~= nil and TOWERS.KnockKinds[census.bossKind] then
			tower.knock += dt
		else
			tower.knock = 0
		end
		local crowd = CampaignConfig.perRoster(TOWERS.OverrunCount, roster)
		if TOWERS.OverrunEnabled and census.workers == 0 and census.commons >= crowd then
			tower.overrun += dt
		else
			tower.overrun = 0
		end
		tower.threat = math.clamp(
			math.max(tower.knock / TOWERS.KnockSeconds, tower.overrun / TOWERS.OverrunSeconds),
			0,
			1
		)
		if
			tower.knock >= TOWERS.KnockSeconds - EPSILON
			or tower.overrun >= TOWERS.OverrunSeconds - EPSILON
		then
			tower.state = "Blown"
			tower.blownAt = tower.age
			tower.knock = 0
			tower.overrun = 0
			tower.threat = 0
			return "Blown"
		end
		if
			before < TOWERS.KnockWarnAt - EPSILON
			and tower.knock >= TOWERS.KnockWarnAt - EPSILON
			and tower.age - tower.lastThreatSay >= TOWERS.ThreatSayCooldown - EPSILON
		then
			tower.lastThreatSay = tower.age
			return "Threat"
		end
		return nil
	end

	-- Dark or Kindling: the ring fills while somebody is in it and the horde
	-- in it is short of ContestBase more than the workers.
	tower.contested = census.hostiles >= TOWERS.ContestBase + census.workers
	if census.workers <= 0 or tower.contested then
		return nil
	end
	tower.progress = math.min(
		tower.progress + dt * CampaignConfig.crewRate(census.workers) / Towers.workSeconds(tower, roster),
		1
	)
	local event = nil
	if not tower.kindled and tower.progress > 0 then
		tower.kindled = true
		tower.state = "Kindling"
		event = "Kindled"
	end
	if not tower.relight and not tower.halfDone and tower.index >= 2 and tower.progress >= HALF - EPSILON then
		tower.halfDone = true
		event = "Half"
	end
	if tower.progress >= 1 - EPSILON then
		tower.progress = 1
		tower.state = "Lit"
		tower.everLit = true
		tower.knock = 0
		tower.overrun = 0
		tower.threat = 0
		event = "Lit"
	end
	return event
end

-- Towers that have been lit and are out now: how far the dark has spread.
function Towers.outCount(towers: { Tower }): number
	local out = 0
	for _, tower in towers do
		if tower.everLit and tower.state ~= "Lit" then
			out += 1
		end
	end
	return out
end

--[[ The dark spreading, as the population and spawn-rate multipliers
     RoundService puts into its one budget seam: DarkPopulation and DarkSpawn
     more for every tower out, up to DarkCap more. (1, 1) with none out. ]]
function Towers.pressure(out: number): (number, number)
	local population = 1 + math.min(TOWERS.DarkPopulation * out, TOWERS.DarkCap)
	local spawn = 1 + math.min(TOWERS.DarkSpawn * out, TOWERS.DarkCap)
	return population, spawn
end

-- And the sky: how much further into the night it reads, as a fraction of the round.
function Towers.skyShift(out: number): number
	return math.min(TOWERS.DarkSky * out, TOWERS.DarkSkyCap)
end

-- ════════════════════════════════════════════════════════════════════════════
--  Building
-- ════════════════════════════════════════════════════════════════════════════

-- A named piece as one part: the part itself, or a model's primary or largest part.
local function asPart(instance: Instance?): BasePart?
	if not instance then
		return nil
	end
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Model") and instance.PrimaryPart then
		return instance.PrimaryPart
	end
	local best, bestVolume = nil, -1
	for _, part in ModelKit.partsOf(instance) do
		local volume = part.Size.X * part.Size.Y * part.Size.Z
		if volume > bestVolume then
			best, bestVolume = part, volume
		end
	end
	return best
end

-- An invisible anchored holder that nothing collides with, shoots or touches.
local function holderPart(name: string, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	part.CFrame = cframe
	return part
end

--[[ The lamp a supplied model with no Lamp in it is given: invisible, just
     under the top of its box, with a floodlight pointing down and a fill
     light, both built off like the placeholder's. ]]
local function fallbackLamp(model: Model): BasePart
	local box, size = model:GetBoundingBox()
	local lamp =
		holderPart("Lamp", CFrame.new(box.Position + Vector3.yAxis * (size.Y / 2 - FALLBACK_LAMP_DROP)))
	lamp.Locked = false
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Color = LightTowerModel.LightColor
	spot.Range = LightTowerModel.LightRange
	spot.Angle = LightTowerModel.LightAngle
	spot.Brightness = LightTowerModel.LightBrightness
	spot.Shadows = false
	spot.Enabled = false
	spot.Parent = lamp
	local fill = Instance.new("PointLight")
	fill.Color = LightTowerModel.LightColor
	fill.Range = LightTowerModel.FillRange
	fill.Brightness = LightTowerModel.FillBrightness
	fill.Shadows = false
	fill.Enabled = false
	fill.Parent = lamp
	lamp.Parent = model
	return lamp
end

--[[ Moves a model's pivot, and nothing else, to `frame`. A model with a
     primary part keeps its pivot as that part's PivotOffset; one without, as
     its WorldPivot. ]]
local function setPivot(model: Model, frame: CFrame)
	local primary = model.PrimaryPart
	if primary then
		primary.PivotOffset = primary.CFrame:ToObjectSpace(frame)
	else
		model.WorldPivot = frame
	end
end

local function setAttribute(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

-- ── The built-in tower's dressing ───────────────────────────────────────────

--[[ One of the built-in tower's own parts, by its exact name in
     LightTowerModel's rows; nil, with a warning once, if the model has lost
     it, and the tower goes without what was to be added to it. ]]
local function builtPiece(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	if found and found:IsA("BasePart") then
		return found
	end
	warnOnce(
		"piece:" .. name,
		string.format(
			"the built-in light tower has no part called %q, so it goes without what is added to it",
			name
		)
	)
	return nil
end

--[[ A soft shaft of light out of each lens, along the way the lens faces (its
     Front face: LookVector), narrow at the glass and wide at the far end,
     fading out where it meets the floor (SHAFT_LENGTH). Built off: applyLit
     switches them with the lights. Each beam and its two attachments live in
     the lens itself, in its own space, so they stay with it. Appended to
     `shafts` one by one, so a failure part-way keeps the ones made. ]]
local function addShafts(lamps: { BasePart }, shafts: { Beam })
	for _, lamp in lamps do
		local glass = -lamp.Size.Z / 2
		local near = Instance.new("Attachment")
		near.Name = "Shaft Start"
		near.Parent = lamp
		near.CFrame = CFrame.new(0, 0, glass)
		local far = Instance.new("Attachment")
		far.Name = "Shaft End"
		far.Parent = lamp
		far.CFrame = CFrame.new(0, 0, glass - SHAFT_LENGTH)

		local shaft = Instance.new("Beam")
		shaft.Name = "Light Shaft"
		shaft.Attachment0 = near
		shaft.Attachment1 = far
		shaft.FaceCamera = true
		shaft.Segments = 1
		shaft.Width0 = SHAFT_WIDTH_LENS
		shaft.Width1 = SHAFT_WIDTH_FAR
		shaft.Color = ColorSequence.new(LightTowerModel.LightColor)
		shaft.LightEmission = 1
		shaft.LightInfluence = 0
		shaft.Transparency = NumberSequence.new(SHAFT_TRANSPARENCY, 1)
		shaft.Enabled = false
		shaft.Parent = lamp
		table.insert(shafts, shaft)
		-- One alone would have a hard edge.
		for _, inside in SoftShaft.fill(shaft, SHAFT_LAYERS) do
			table.insert(shafts, inside)
		end
	end
end

--[[ An unparented SurfaceGui for one face of a part, lit by the world as paint
     on that face is, holding one line of text; the caller names it, places the
     text and parents the gui to the part. Named by the caller, in a literal,
     so the name test in scripts/campaign_towers.py can see every name. ]]
local function printOn(face: Enum.NormalId, pixels: number, distance: number): (SurfaceGui, TextLabel)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 1
	gui.AlwaysOnTop = false
	gui.MaxDistance = distance
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.TextScaled = true
	text.RichText = false
	text.Parent = gui
	return gui, text
end

--[[ LIGHT TOWER n on the white strip over the control panel. The strip's +Z
     face, the side the Panel faces, is its Back face. ]]
local function printLabel(strip: BasePart, index: number)
	local gui, text = printOn(Enum.NormalId.Back, LABEL_PIXELS, LABEL_DISTANCE)
	gui.Name = "Tower Label"
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(0.88, 0.72)
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = LABEL_INK
	text.Text = string.format("LIGHT TOWER %d", index)
	gui.Parent = strip
end

--[[ The tower's number, stencilled big in its box on the housing's Front
     (-Z) face (NUMBER_CENTRE). Seen from outside, a Front-face gui's left
     edge is the part's +X side and its top the part's +Y, so a box that far
     toward +X and up from the middle sits that far left and up of the gui's
     middle. ]]
local function stencilNumber(housing: BasePart, index: number)
	local size = housing.Size
	local gui, text = printOn(Enum.NormalId.Front, NUMBER_PIXELS, NUMBER_DISTANCE)
	gui.Name = "Tower Number"
	text.Position = UDim2.fromScale(0.5 - NUMBER_CENTRE.X / size.X, 0.5 - NUMBER_CENTRE.Y / size.Y)
	text.Size = UDim2.fromScale(NUMBER_SIZE.X / size.X, NUMBER_SIZE.Y / size.Y)
	text.Font = Enum.Font.Michroma
	text.TextColor3 = NUMBER_INK
	text.TextTransparency = NUMBER_WEAR
	text.Text = tostring(index)
	gui.Parent = housing
end

-- One of the exhaust's two smokes (PUFFS, SOOT), built off; the caller names it.
local function smoke(vent: Attachment, look: typeof(PUFFS)): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = SMOKE_TEXTURE
	emitter.Color = look.color
	emitter.Transparency = look.transparency
	emitter.Size = look.size
	emitter.Lifetime = look.lifetime
	emitter.Rate = look.rate
	emitter.Speed = look.speed
	emitter.SpreadAngle = Vector2.new(look.spread, look.spread)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(0, look.rise, 0)
	emitter.Drag = look.drag
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-30, 30)
	emitter.LightEmission = 0
	emitter.LightInfluence = look.lightInfluence
	emitter.Parent = vent
	return emitter
end

--[[ The exhaust: an attachment EXHAUST_LIFT over the middle of the rain cap,
     turned square to the world rather than to the cap, which is tilted. An
     emitter on an attachment sends its particles out along the attachment's
     up, so the smoke leaves straight up whichever way the tower faces. Puffs
     first, then soot. ]]
local function addExhaust(cap: BasePart): (ParticleEmitter, ParticleEmitter)
	local vent = Instance.new("Attachment")
	vent.Name = "Exhaust Vent"
	vent.Parent = cap
	vent.CFrame = cap.CFrame:ToObjectSpace(CFrame.new(cap.Position + Vector3.yAxis * EXHAUST_LIFT))
	local puffs = smoke(vent, PUFFS)
	puffs.Name = "Exhaust Puffs"
	local soot = smoke(vent, SOOT)
	soot.Name = "Exhaust Smoke"
	return puffs, soot
end

-- How high the column over a work light's crown goes: up to the ceiling and not out of the roof.
local function underCeiling(crown: Vector3): number
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	local hit = Workspace:Raycast(
		crown,
		Vector3.yAxis * CEILING_REACH,
		RaycastUtil.excluding(if world then { world } else {})
	)
	return if hit then math.max(hit.Distance - CEILING_GAP, 0.1) else OPEN_BEAM
end

--[[
	Builds tower `index` on `site`, Locked, and parents it into `folder`
	(Workspace.FL_Campaign.Towers). Everything it makes goes in the tower's
	trove, so `destroy` takes it all down.
]]
function Towers.build(index: number, site: Site, folder: Folder): Tower
	local trove = Trove.new()
	-- On a FIND THE WAY OUT map it is a work light, always ours: a supplied Light Tower goes through the ceiling.
	local indoors = site.indoors == true
	local radius = if indoors then CampaignConfig.Maze.Radius else TOWERS.Radius
	local model, supplied
	if indoors then
		model, supplied = WorkLightModel.build(), false
	else
		model, supplied = ModelKit.resolve(MODELS.LightTower, LightTowerModel.build)
	end
	trove:add(model)
	if supplied then
		local factor =
			ModelKit.fitHeight(model, MODELS.TowerMinHeight, MODELS.TowerMaxHeight, MODELS.TowerTarget)
		if factor ~= 1 then
			warnOnce(
				"scaled",
				string.format(
					"the supplied %q is not %d to %d studs tall, so it was scaled to %d",
					MODELS.LightTower,
					MODELS.TowerMinHeight,
					MODELS.TowerMaxHeight,
					MODELS.TowerTarget
				)
			)
		end
	end
	model.Name = string.format(MODELS.PlacedTowerName, index)

	local heading = flatUnit(site.heading, Vector3.zAxis)
	ModelKit.seatCentred(model, site.position, heading)
	setPivot(model, CFrame.lookAt(site.position, site.position + heading))

	local lamps = ModelKit.childrenPrefixed(model, MODELS.Lamp)
	if #lamps == 0 then
		warnOnce(
			"nolamp",
			string.format(
				"the supplied %q has no part named Lamp; it gets an invisible one",
				MODELS.LightTower
			)
		)
		table.insert(lamps, fallbackLamp(model))
	end
	local strobe = asPart(ModelKit.childNamed(model, MODELS.Strobe))
	local panel = asPart(ModelKit.childNamed(model, MODELS.Panel))

	-- What each lens and light looked like as built, to go back to when it is not lit.
	local lensLook = {}
	for _, lamp in lamps do
		lensLook[lamp] = { material = lamp.Material, color = lamp.Color }
		CollectionService:AddTag(lamp, Attributes.TowerLampTag)
	end
	local lights = {}
	local brightness = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("Light") then
			table.insert(lights, descendant)
			brightness[descendant] = descendant.Brightness
			descendant.Enabled = false
			-- Shadowless, as every light the placeholder carries: four towers lit is
			-- twenty lights on a phone.
			descendant.Shadows = false
		end
	end
	if strobe then
		CollectionService:AddTag(strobe, Attributes.TowerStrobeTag)
	end
	CollectionService:AddTag(model, Attributes.LightTowerTag)
	CollectionService:AddTag(model, Attributes.CampaignPropTag)

	-- The crown the beam rises from: just over the middle of the lamps.
	local _, size = model:GetBoundingBox()
	local crown = Vector3.zero
	for _, lamp in lamps do
		crown += lamp.Position
	end
	crown = crown / #lamps + Vector3.yAxis * 0.6

	--[[ Sites took the spot clear of anything it could see over where the
	     lamps would go, before this tower existed; asked again of the lamps
	     themselves (a supplied tower's may stand elsewhere), and said in the
	     Output when something is still over them, because a tower under a
	     tree hides its own light and beam and nothing on screen says why.
	     Only a warning: the tower stands, so the round keeps its count. ]]
	local reach, lowest = 0, math.huge
	for _, lamp in lamps do
		reach = math.max(reach, flat(lamp.Position - crown).Magnitude)
		lowest = math.min(lowest, lamp.Position.Y)
	end
	local columns = ModelKit.columnsAround(crown, { reach + LAMP_MARGIN }, LAMP_BEARINGS)
	local measured, covered, over = false, 0, nil
	if not indoors then -- where there is always something over it
		measured, covered, over =
			pcall(ModelKit.overhang, columns, lowest - LAMP_BELOW, crown.Y + OVERHANG_RISE)
	end
	if measured and covered > 0 then
		warnOnce(
			string.format("overhang:%d:%d:%d", math.round(crown.X), math.round(crown.Y), math.round(crown.Z)),
			string.format(
				"light tower %d's lamps at (%d, %d, %d) are under %s (%d of %d columns over them covered), which "
					.. "hides its light and beam: no clear spot was found near it. Put a Light Tower Spot where "
					.. "the sky is open, or move what is over it",
				index,
				math.round(crown.X),
				math.round(crown.Y),
				math.round(crown.Z),
				if over then over:GetFullName() else "something",
				covered,
				#columns
			)
		)
	end

	-- The ring, the beam and the sparks, beside the model rather than in it.
	local holder = holderPart(model.Name .. " Ring", CFrame.new(site.position))
	trove:add(holder)
	local circle = LightMarks.ring("Ring", site.position, heading, {
		radius = radius,
		band = RING_WIDTH,
		color = RING_COLOR.Dark,
		clear = TOWERS.RingTransparency,
		ticks = RING_TICKS,
	}, holder)
	LightMarks.showRing(circle, false)

	--[[ Parented BEFORE their world positions are set, as ExtractionService
	     learned: an attachment with no parent stores a world position as its
	     local one. ]]
	local low = Instance.new("Attachment")
	low.Name = "Crown"
	low.Parent = holder
	low.WorldPosition = crown
	local high = Instance.new("Attachment")
	high.Name = "Sky"
	high.Parent = holder
	high.WorldPosition = crown + Vector3.yAxis * (if indoors then underCeiling(crown) else TOWERS.BeamHeight)

	local beam = LightMarks.column(low, high, LOCATOR_COLOR, LOCATOR_WIDTH, LOCATOR_WIDTH)
	LightMarks.showColumn(beam, false)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Enabled = false
	sparks.Color = SPARK_COLOR
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.18, 0)
	sparks.Lifetime = NumberRange.new(0.4, 0.9)
	sparks.Speed = NumberRange.new(14, 26)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, -60, 0)
	sparks.Drag = 2
	sparks.Parent = low

	--[[ The built-in tower's dressing (see the header), inside the model, after
	     its box was measured above and adding no part to it. Never on a
	     supplied tower. Guarded, and before the item pads are reserved and the
	     model is parented: it is only a look, so a failure warns and the tower
	     goes up plain, rather than throwing out of here with pads held. ]]
	local shafts = {}
	local puffs, soot = nil, nil
	if not supplied and not indoors then
		local dressed, why = pcall(function()
			addShafts(lamps, shafts)
			local strip = builtPiece(model, "Panel Label")
			if strip then
				printLabel(strip, index)
			end
			local housing = builtPiece(model, "Housing")
			if housing then
				stencilNumber(housing, index)
			end
			local cap = builtPiece(model, "Exhaust Cap")
			if cap then
				puffs, soot = addExhaust(cap)
			end
		end)
		if not dressed then
			warnOnce(
				"dressing",
				"the built-in light tower's light shafts, label, number or exhaust smoke could not be added, "
					.. "so it goes up without them: "
					.. tostring(why)
			)
		end
	end

	-- Respawn spots stand off the trailer's corners as well as the 7-stud ring.
	local clearance = math.sqrt((size.X / 2) ^ 2 + (size.Z / 2) ^ 2) + RESPAWN_MARGIN

	--[[ T3: the item pad the tower stands on, and any other free one under its
	     footprint, reserved for the round, so no restock (the prep's, right
	     after this, or a breather's) puts a medkit inside the trailer. Released
	     by `destroy`. ]]
	local pads = {}
	local placer = Registry.find("ItemPlacer")
	if placer and typeof(placer.reservePad) == "function" then
		for _, pad in CollectionService:GetTagged(TAG_PAD) do
			if pad:IsA("BasePart") and pad:IsDescendantOf(Workspace) then
				local offset = pad.Position - site.position
				local under = math.abs(offset.Y) <= PAD_REACH_UP
					and offset.X * offset.X + offset.Z * offset.Z <= clearance * clearance
				-- Asked only of a pad under it, and a pad nobody can vouch for is left alone.
				local free = false
				if under then
					free = typeof(placer.isPadFree) ~= "function"
					if not free then
						local ok, answer = pcall(placer.isPadFree, placer, pad)
						free = ok and answer == true
					end
				end
				if pad == site.pad or (under and free) then
					pcall(placer.reservePad, placer, pad)
					table.insert(pads, pad)
				end
			end
		end
	end

	model.Parent = folder
	holder.Parent = folder

	local tower = {
		index = index,
		site = site,
		model = model,
		supplied = supplied,
		state = "Locked",
		progress = 0,
		workers = 0,
		contested = false,
		everLit = false,
		kindled = false,
		halfDone = false,
		relight = false,
		knock = 0,
		overrun = 0,
		blownAt = 0,
		unlockAt = 0,
		lastThreatSay = -math.huge,
		lamps = lamps,
		lights = lights,
		strobe = strobe,
		panel = panel,
		ring = holder,
		beam = beam,
		cache = {},
		trove = trove,
		radius = radius,

		-- Beyond Types.Tower: the tower's own clock, how close a knock or an
		-- overrun is, whether it is the arrow's target, the pads it holds, and
		-- what `apply` and `refreshBrightness` need to put things back.
		age = 0,
		pads = pads,
		threat = 0,
		isTarget = false,
		isNext = false,
		clearance = clearance,
		crown = crown,
		circle = circle,
		sparks = sparks,
		lensLook = lensLook,
		brightness = brightness,
		hum = nil,
		look = nil,
		beamLook = nil,
		lightFactor = 1,
		-- And the built-in tower's dressing, empty and nil on a supplied one: the
		-- light shafts applyLit switches, and the exhaust's two smokes `apply`
		-- switches by state.
		shafts = shafts,
		puffs = puffs,
		soot = soot,
	}
	--[[ The pads are reserved and the model is in the world by now: a throw
	     past this point would leave both behind for every later round, Classic
	     included, because the caller's pcall drops the tower table. ]]
	local finished, why = pcall(function()
		setAttribute(model, TA.Index, index)
		setAttribute(model, TA.Radius, radius)
		Towers.apply(tower)
	end)
	if not finished then
		Towers.destroy(tower)
		error(why, 0)
	end
	return tower
end

-- ════════════════════════════════════════════════════════════════════════════
--  The look
-- ════════════════════════════════════════════════════════════════════════════

local function quantised(value: number): number
	if value <= 0 then
		return 0
	elseif value >= 1 then
		return 1
	end
	local quantum = TOWERS.ProgressQuantum
	return math.floor(value / quantum + 1e-9) * quantum
end

local function startHum(tower)
	if tower.hum then
		return
	end
	local audio = Registry.find("AudioService")
	if not audio or typeof(audio.playOn) ~= "function" then
		return
	end
	-- A loop, so it lives in the tower's trove: destroying it is what stops it
	-- (and frees its voice), the rule AudioConfig.Campaign's header sets.
	local ok, sound = pcall(audio.playOn, audio, AudioConfig.Campaign.TowerRun, tower.ring)
	if ok and typeof(sound) == "Instance" then
		tower.hum = tower.trove:add(sound)
	end
end

local function stopHum(tower)
	local hum = tower.hum
	tower.hum = nil
	if hum then
		tower.trove:remove(hum)
	end
end

local function applyLit(tower, lit: boolean)
	for _, lamp in tower.lamps do
		local look = tower.lensLook[lamp]
		if lit then
			lamp.Material = Enum.Material.Neon
			lamp.Color = LightTowerModel.LightColor
		elseif look then
			lamp.Material = look.material
			lamp.Color = look.color
		end
	end
	for _, light in tower.lights do
		if light.Parent then
			light.Enabled = lit
			if lit then
				light.Brightness = (tower.brightness[light] or light.Brightness) * tower.lightFactor
			end
		end
	end
	-- The built-in tower's light shafts, out of the lenses with the lights.
	for _, shaft in tower.shafts or {} do
		if shaft.Parent then
			shaft.Enabled = lit
		end
	end
	if lit then
		startHum(tower)
	else
		stopHum(tower)
	end
end

--[[ The built-in tower's exhaust: grey puffs while it is lit, black smoke
     while it is Blown (until it goes Dark), nothing in any other state, a
     relight included. Switched off, an emitter's
     smoke already in the air drifts away rather than vanishing. ]]
local function applyExhaust(tower, state: string)
	if tower.puffs then
		tower.puffs.Enabled = state == "Lit"
	end
	if tower.soot then
		tower.soot.Enabled = state == "Blown"
	end
end

--[[
	Writes the tower's attributes, and its look when that has changed: the
	lenses and lights, the ring's colour, the beam (over a lit tower, and over
	the next one to light from before it has power) and the hum, and on the
	built-in tower its light shafts and exhaust smoke. Attributes are
	written only when they change (Progress and Threat in ProgressQuantum
	steps, and always exactly 0 and 1), so ticking five times a second costs
	nothing on the wire while nothing moves.
]]
function Towers.apply(tower: Tower)
	local model = tower.model
	if not model or not model.Parent then
		return
	end
	setAttribute(model, TA.State, tower.state)
	setAttribute(model, TA.Progress, quantised(tower.progress))
	setAttribute(model, TA.Workers, tower.workers)
	setAttribute(model, TA.Contested, tower.contested)
	setAttribute(model, TA.EverLit, tower.everLit)
	setAttribute(model, TA.Threat, quantised(tower.threat))
	setAttribute(model, TA.Relight, tower.relight)

	local state = tower.state
	if state ~= tower.look then
		local was = tower.look
		tower.look = state
		if state == "Lit" or was == "Lit" or was == nil then
			applyLit(tower, state == "Lit")
		end
		applyExhaust(tower, state)
		if tower.circle then
			LightMarks.showRing(tower.circle, state ~= "Locked")
			LightMarks.colorRing(tower.circle, RING_COLOR[state] or RING_COLOR.Dark)
		end
	end

	local beamLook = if state == "Lit" then "Lit" elseif tower.isNext then "Locator" else "Off"
	if beamLook ~= tower.beamLook then
		tower.beamLook = beamLook
		local beam = tower.beam
		if beam then
			LightMarks.showColumn(beam, beamLook ~= "Off")
			if beamLook == "Lit" then
				LightMarks.setColumn(
					beam,
					LightTowerModel.LightColor,
					TOWERS.LitBeamWidth,
					TOWERS.LitBeamWidth * 2
				)
			elseif beamLook == "Locator" then
				LightMarks.setColumn(beam, LOCATOR_COLOR, LOCATOR_WIDTH, LOCATOR_WIDTH)
			end
		end
	end
end

--[[ The lit lights' brightness for how dark the sky is: BrightnessMin at dusk
     to BrightnessMax at full night, as a factor on each light's own built
     brightness (so the placeholder's floodlights read exactly Min to Max and
     its fill light keeps its share). Called on lighting and every
     BrightnessRefresh seconds. ]]
function Towers.refreshBrightness(tower: Tower, skyProgress: number)
	local target = TOWERS.BrightnessMin
		+ (TOWERS.BrightnessMax - TOWERS.BrightnessMin) * math.clamp(tonumber(skyProgress) or 0, 0, 1)
	tower.lightFactor = target / LightTowerModel.LightBrightness
	if tower.state ~= "Lit" then
		return
	end
	for _, light in tower.lights do
		if light.Parent then
			light.Brightness = (tower.brightness[light] or light.Brightness) * tower.lightFactor
		end
	end
end

-- The sparks a blown tower throws off its crown.
function Towers.sparks(tower: Tower)
	local sparks = tower.sparks
	if sparks and sparks.Parent then
		sparks:Emit(SPARK_COUNT)
	end
end

-- Locked to Dark: the ring appears. Nothing else; the orchestrator decides when.
function Towers.unlock(tower: Tower)
	if tower.state == "Locked" then
		tower.state = "Dark"
		tower.progress = 0
		tower.kindled = false
	end
end

--[[ Locked to Sealed: the ring appears blue-grey, with the tower's puzzle
     still to solve (Campaign/TowerPuzzles). It takes no workers, and `step`
     never sees it: the orchestrator steps its puzzle instead. ]]
function Towers.seal(tower: Tower)
	if tower.state == "Locked" then
		tower.state = "Sealed"
		tower.progress = 0
		tower.kindled = false
	end
end

--[[ Sealed to Dark: the puzzle is solved, and the ring goes white to be lit
     like any other. Never touches `relight` or `everLit`, and nothing goes
     back to Sealed: a relight is Blown to Dark inside `step`. ]]
function Towers.solve(tower: Tower)
	if tower.state == "Sealed" then
		tower.state = "Dark"
		tower.progress = 0
		tower.kindled = false
	end
end

--[[ A solved tower starts `share` of its first bar full (a clean job at its
     puzzle). Only while it is Dark and has never been lit: a relight, and a
     tower somebody has begun to charge, are left as they are. ]]
function Towers.headStart(tower: Tower, share: number)
	if tower.state == "Dark" and not tower.everLit and tower.progress == 0 then
		tower.progress = math.clamp(share, 0, HEAD_START_MOST)
	end
end

-- ════════════════════════════════════════════════════════════════════════════
--  Around it
-- ════════════════════════════════════════════════════════════════════════════

local function worldIgnore(): { Instance }
	local ignore = {}
	local world = Workspace:FindFirstChild(MODELS.WorldFolder)
	if world then
		table.insert(ignore, world)
	end
	for _, name in { "Infected", "FL_Gore" } do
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

--[[ Where survivor `slot` comes back at this tower: on the RespawnRing round
     the ring's centre (further out when the trailer's corners reach past it),
     on the floor, facing out. The slot picks the bearing, and the next
     bearings round are tried when one has no floor, a step too high or low,
     or a wall between it and the tower. Nil when none will do, and the round
     uses the map's spawn. ]]
function Towers.ringPoint(tower: Tower, slot: number): CFrame?
	local centre = tower.site.position
	local radius = math.max(TOWERS.RespawnRing, tower.clearance or 0)
	local first = (math.max(math.floor(tonumber(slot) or 1), 1) - 1) % RESPAWN_BEARINGS
	local params = RaycastUtil.excluding(worldIgnore())
	params.RespectCanCollide = true
	local eye = centre + Vector3.yAxis * 3
	for step = 0, RESPAWN_BEARINGS - 1 do
		local bearing = ((first + step) % RESPAWN_BEARINGS) * (math.pi * 2 / RESPAWN_BEARINGS)
		local out = Vector3.new(math.cos(bearing), 0, math.sin(bearing))
		local point = centre + out * radius
		local floor = ModelKit.groundBelow(point + Vector3.yAxis * RESPAWN_STEP, {}, RESPAWN_STEP * 2)
		if floor and math.abs(floor.Y - centre.Y) <= RESPAWN_STEP then
			local reach = (floor + Vector3.yAxis * 3) - eye
			if not Workspace:Raycast(eye, reach, params) then
				local at = floor + Vector3.yAxis * SPAWN_ROOT_HEIGHT
				return CFrame.lookAt(at, at + out)
			end
		end
	end
	return nil
end

--[[ The first lighting's supplies, by tower order (Towers.Cache), on a
     CacheRing-stud ring out from the Panel toward where the team comes from:
     the first straight out, the next either side. Through ItemPlacer's
     spawnPickup, which does not own them, so the tower keeps them and
     `destroy` takes away whatever nobody picked up. ]]
function Towers.dropCache(tower: Tower): number
	local placer = Registry.find("ItemPlacer")
	if not placer or typeof(placer.spawnPickup) ~= "function" then
		return 0
	end
	local rows = TOWERS.Cache
	local row = rows[math.clamp(tower.index, 1, #rows)]
	local front = -flatUnit(tower.site.heading, Vector3.zAxis)
	local anchor: Vector3
	if tower.panel then
		anchor = tower.panel.Position
	else
		-- No Panel: the middle of the model's +Z face, as the contract says.
		local box, size = tower.model:GetBoundingBox()
		anchor = box.Position + front * (size.Z / 2)
	end
	anchor = Vector3.new(anchor.X, tower.site.position.Y, anchor.Z)
	local placed = 0
	for order, pair in row do
		local offset = (order - 1) * CACHE_SPREAD * (if order % 2 == 0 then 1 else -1)
		local direction = CFrame.Angles(0, math.rad(offset), 0):VectorToWorldSpace(front)
		local point = anchor + direction * TOWERS.CacheRing
		local floor = ModelKit.groundBelow(point + Vector3.yAxis * 4, {}, 12) or point
		local ok, model = pcall(placer.spawnPickup, placer, pair[1], pair[2], floor)
		if ok and typeof(model) == "Instance" then
			table.insert(tower.cache, model)
			placed += 1
		end
	end
	return placed
end

-- Everything the tower made: the model, the ring and beam, the hum, the
-- supplies nobody took, and the item pad it was holding.
function Towers.destroy(tower: Tower)
	for _, model in tower.cache do
		if model.Parent then
			model:Destroy()
		end
	end
	table.clear(tower.cache)
	tower.hum = nil
	if tower.trove then
		tower.trove:destroy()
	end
	local placer = Registry.find("ItemPlacer")
	if placer and typeof(placer.releasePad) == "function" then
		for _, pad in tower.pads or {} do
			pcall(placer.releasePad, placer, pad)
		end
	end
	tower.pads = {}
end

return Towers
