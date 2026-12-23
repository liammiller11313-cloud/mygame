--!nonstrict
--[[
	Finale — the radio mast.

	Finding the Finale Beacon, its Red Beacon Lights and its Power Switch at
	prep; the standby look, the POWER ON target and the landing zone when the
	last light tower lights; the powered look, the breaker, the hum, the lures
	and the panic at POWER ON; and through the finale, the lure every
	LureEvery seconds and the chopper's two callouts.

	CampaignService owns the state machine and calls in here: arm from its
	prep, unlock once every light tower has been lit (state already
	"Unlocked"), powerOn from the completed hold (state already "Finale"),
	step from its tick, reset when the round is over. It flips the state,
	fires the beats and says the RADIO lines of unlock and POWER ON itself;
	this module does what happens to the mast, and the finale's own lure and
	callouts.

	── WHERE IT LOOKS ──────────────────────────────────────────────────────────
	In the live map only (ctx.root), by ModelKit's forgiving names:
	  * the Finale Beacon: ModelKit.findBeacon, in ModelKit.findFirst's order
	    (the exact name anywhere first, then a forgiving one) over a Model, a
	    lone Part (its own model) or a Folder of parts, the three the cutscene
	    preview's findFinaleBeacon takes (ModelKit.mastShaped). One with no
	    part in it is passed over, and named in the Output when nothing else
	    is found; two or more is a warning (ModelKit.beaconsIn) and the first
	    is used. The one used is tagged FL_CampaignBeacon, which every
	    client's cutscene takes ahead of its own search, so no screen climbs
	    a different mast;
	  * its Red Beacon Lights: ModelKit.findAll inside it ("Red Beacon Light",
	    "Red Beacon Lights", "Red Beacon Light 3", outermost only). None: a
	    ProceduralRedSize ball ProceduralRedLift over its bounding box;
	  * its Power Switch: ModelKit.childNamed inside it. None, or a Model with
	    no part in it to aim at: a hazard-striped switch box at the mast's
	    foot, on the side the team comes from (the warning says which, and
	    names a Folder of the name, which can never be the switch). One
	    nobody standing by it could hold is kept, and the Output says why
	    (checkSwitch);
	  * the Helicopter Pad: Landing.gather, at unlock, which says in the
	    Output when the helicopter will hover and which pads it passed over
	    (Landing.report).

	── A FOLDER FOR A MAST ─────────────────────────────────────────────────────
	Nothing the server does with the beacon needs it to be a Model: its parts
	(ModelKit.partsOf), its box (ModelKit.bounds, which for a Folder is the
	world-aligned box round its parts, and never an empty one's:
	ModelKit.findBeacon takes none without a part), the journal's anchoring and its tag, the
	filters of every ray and box test (which take any instance and all
	inside it), columnFoot, placeSwitch, and Landing's mastFoot (structureOf
	asks IsDescendantOf) and ground test all read a Folder as they read a
	Model. So do the tag's readers, DestructionService's classify and
	PaintService's isProtected, which climb every ancestor, a Folder among
	them; and every client's cutscene takes a Folder of the name too
	(CutsceneController.findFinaleBeacon). A PrimaryPart or a pivot is only
	ever asked of the switch (soundPart, checkSwitch), never of the beacon.

	With no Finale Beacon at all, the last light tower sends the signal (F8):
	the prompt on its Panel, a red ball over its crown, the copy SIGNAL. With
	no light tower either (F9), the survivor spawn, with a switch box in front
	of it and a red ball on a pole on the box.

	Every procedural red light lives in Workspace.FL_Campaign, never in the
	map's own models: that is where the cutscene expects Campaign's own lights,
	and the ray every client drops from the top light to the mast's foot passes
	through all of it (CutsceneController's structureOf). The switch box, its
	pole and an F8 prompt plate go in FL_Campaign.Props.

	── THE JOURNAL ─────────────────────────────────────────────────────────────
	Nothing in the map is written directly. The beacon's parts are anchored,
	the beacon tagged FL_CampaignProp and FL_CampaignBeacon, each red light tagged
	FL_CampaignRedLight, each lens restyled, each PointLight and every
	procedural prop owned, and the power target tagged FL_CampaignPower (and
	made queryable when it was not, or the prompt's ray would pass through it),
	all through ctx.journal, which CampaignService restores after reset: the
	next Classic round on the same map plays under the mast as it was built.

	── THE LENS RULE (the cutscene preview's) ─────────────────────────────────
	Of each Red Beacon Light, only the lens changes: its visible Neon or Glass
	parts, else its single largest visible part, never a part at Transparency
	0.95 or more. A housing, a cage or an invisible helper stays as authored.
	  standby  Neon, RedColor, StandbyTransparency; no light added
	  powered  Neon, RedColor, Transparency 0, and one PointLight (RedRange,
	           RedBrightness, no shadows) in each light's largest lens part,
	           named GLOW_NAME, which CampaignController's pulse drives
	The pulse itself is the client's (CampaignController), as is the
	preview's (CutsceneController), both by the same lens rule.

	── FIND THE WAY OUT ───────────────────────────────────────────────────────
	On a map with MapConfig.wayOut the mast is an exit door (Campaign/WayOut):
	arm finds or builds it and puts the switch box beside it, unlock lights its
	sign and looks for no landing zone, and step hands it the clock. The rest of
	this file is as it is for a mast.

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
local GameConfig = require(Shared.Config.GameConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Remotes = require(Shared.Net.Remotes)
local Trove = require(Shared.Util.Trove)

local PowerSwitchModel = require(Shared.Models.PowerSwitchModel)

local Landing = require(script.Parent.Landing)
local ModelKit = require(script.Parent.ModelKit)
local Types = require(script.Parent.Types)
local WayOut = require(script.Parent.WayOut)

type Ctx = Types.Ctx

local FINALE = CampaignConfig.Finale
local LANDING = CampaignConfig.Landing
local MODELS = CampaignConfig.Models
local COPY = CampaignConfig.Copy
local DEBUG = CampaignConfig.Debug
local GA = Attributes.Game

local UP = Vector3.yAxis

-- The lens rule's invisible helper part, and the solid part a body would
-- bump into (a guy wire or a strut is under THIN across both smaller sides).
local INVISIBLE = 0.95
local THIN = 1
-- The PointLight POWER ON puts in each red light's largest lens part.
local GLOW_NAME = "FL_CampaignRedGlow"
-- RoundService's announcement length, for the chopper's callouts.
local SAY_ANNOUNCE = 3.2
-- The fallback switch box, and how far above or below the mast's foot its
-- floor may be.
local SWITCH_SIZE = PowerSwitchModel.Size
local SWITCH_STEP = 4
-- A switch spot must have none of the mast's hut or platform over it this high up.
local ROOF_CHECK = 60
-- The column foot's drop below the bottom of the beacon.
local FOOT_DROP = 12
-- F9: the switch box this far in front of the spawn, a pole this tall on it.
local SPAWN_SWITCH = 8
local SIGNAL_POLE = 12
-- F8 with no Panel: an invisible plate this big on the tower's +Z face.
local PANEL_PLATE = Vector3.new(4, 4, 1)
--[[ The POWER ON hold's reach, as SurvivorService measures it (its
     INTERACT_RANGE, the same GameConfig number): from the body's root to the
     switch's reach point (its pivotOf: a Part's middle, a Model's pivot), to
     start the hold and to keep it going. A standing body's root is
     STAND_HEIGHT over its floor, the default rig's stand (Cutscene's
     STAND_HEIGHT: R15's HipHeight of 2 and half its 2-stud root, R6's 2-stud
     legs and the same). ]]
local INTERACT_RANGE = GameConfig.Interaction.Range
local STAND_HEIGHT = 3
--[[ A Model switch whose pivot is further than half the reach outside the box
     round its parts is not on the switch: somebody standing at the switch on
     its far side, their root a few studs from it, is that far again from the
     pivot, and out of reach. ]]
local PIVOT_SLACK = INTERACT_RANGE / 2
--[[ Where checkSwitch looks for a floor somebody could reach the switch from:
     straight under its reach point, and REACH_BEARINGS round it at each of
     REACH_RINGS studs out (inside INTERACT_RANGE, so a root there can be in
     reach). FLOOR_LOOK is how far down it looks for the floor it reports. ]]
local REACH_RINGS = { 5, 10 }
local REACH_BEARINGS = 8
local FLOOR_LOOK = 500
-- How far over the reach point checkSwitch's floor ray starts: enough for a pivot on the floor itself.
local FLOOR_LIFT = 0.1

local UNLIT_RED = Color3.fromRGB(92, 20, 16)
local SWITCH_BODY = Color3.fromRGB(64, 68, 72)
local POLE_GREY = Color3.fromRGB(118, 120, 124)
local LZ_RED = Color3.fromRGB(255, 40, 30)

-- What unlock publishes, and reset clears.
local PUBLISHED = table.freeze({
	GA.CampaignMast,
	GA.CampaignMastLabel,
	GA.CampaignLZ,
	GA.CampaignHover,
	GA.CampaignBoard,
	GA.CampaignLZFacing,
})

local Finale = {}

local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[Campaign.Finale] " .. message)
end

--[[ What this module keeps of a round beyond ctx.finale: each red light's
     lens, the finale's trove (the hum, the debug disc), whether it added the
     power tag, and whether unlock and POWER ON have run: the single-fire
     guards, so they hold whoever stamps ctx.finale.unlockedAt and poweredAt
     (unlock and powerOn stamp them here when they are still 0; CampaignService
     leaves them to this module). Weak-keyed by the ctx. ]]
local private: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

local function own(ctx: Ctx): any
	local state = private[ctx]
	if not state then
		state = { lenses = {}, trove = Trove.new(), tagged = false, unlocked = false, powered = false }
		private[ctx] = state
	end
	return state
end

local function forget(ctx: Ctx)
	local state = private[ctx]
	if state then
		state.trove:destroy()
		private[ctx] = nil
	end
end

local function isCtx(ctx: any): boolean
	return typeof(ctx) == "table" and typeof(ctx.finale) == "table" and ctx.journal ~= nil
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- RoundService's setGameAttribute: written only when it changes.
local function publish(name: string, value: any)
	if Workspace:GetAttribute(name) ~= value then
		Workspace:SetAttribute(name, value)
	end
end

local function flatUnit(vector: Vector3): Vector3?
	local flat = Vector3.new(vector.X, 0, vector.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return flat.Unit
end

local function volumeOf(part: BasePart): number
	return part.Size.X * part.Size.Y * part.Size.Z
end

-- The lowest and highest a part reaches, whichever way it is turned.
local function verticalExtent(part: BasePart): (number, number)
	local frame, half = part.CFrame, part.Size / 2
	local reach = math.abs(frame.RightVector.Y) * half.X
		+ math.abs(frame.UpVector.Y) * half.Y
		+ math.abs(frame.LookVector.Y) * half.Z
	return frame.Position.Y - reach, frame.Position.Y + reach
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

--[[ Everything a fallback prop's tests look past: bodies, the horde, gore and
     what Campaign put up itself, but for the light towers, which stand in the
     way of a switch box like any wall (Landing's sky rays see them too). ]]
local function passing(): { Instance }
	local ignore = characters()
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, child in ModelKit.worldFolder():GetChildren() do
		if child.Name ~= "Towers" then
			table.insert(ignore, child)
		end
	end
	return ignore
end

local function rosterCount(): number
	local survivors = Registry.find("SurvivorService")
	if survivors and typeof(survivors.getRosterCount) == "function" then
		local ok, count = pcall(survivors.getRosterCount, survivors)
		if ok and typeof(count) == "number" then
			return count
		end
	end
	return 1
end

local function spawnFrame(): CFrame?
	local level = Registry.find("LevelService")
	if not level or typeof(level.getSurvivorSpawnCFrame) ~= "function" then
		return nil
	end
	local ok, frame = pcall(level.getSurvivorSpawnCFrame, level, 1)
	return if ok and typeof(frame) == "CFrame" then frame else nil
end

-- The floor under a point (ModelKit's ground test), or nil.
local function floorUnder(point: Vector3, exclude: { Instance }?): Vector3?
	return (ModelKit.groundBelow(point, exclude or {}, FOOT_DROP))
end

-- Lures live Commons to the finale site: the POWER ON lure or the finale's cadence.
local function lure(site: Vector3, row: { Radius: number, Seconds: number })
	local infected = Registry.find("InfectedService")
	if not infected or typeof(infected.lureCapped) ~= "function" then
		return
	end
	local limit = math.min(FINALE.LureBase + FINALE.LurePerPlayer * rosterCount(), FINALE.LureCap)
	pcall(infected.lureCapped, infected, site, row.Radius, row.Seconds, limit)
end

-- A RADIO line, queued behind whatever the round is saying (RoundService:announce).
local function say(text: string)
	local round = Registry.find("RoundService")
	if round and typeof(round.announce) == "function" then
		pcall(round.announce, round, COPY.Radio, text, SAY_ANNOUNCE)
	end
end

-- A moment, to every client (Remotes.CampaignBeat): moments only, the state is attributes.
local function beat(kind: string, payload: { [string]: any }?)
	local message = payload or {}
	message.kind = kind
	Remotes.Event.CampaignBeat:FireAllClients(message)
end

-- Seconds to the end of the finale's last wave (FL_RoundEndsAt), while the round runs.
local function timeLeft(): number?
	local round = Registry.find("RoundService")
	if not round or typeof(round.isRunning) ~= "function" or typeof(round.getTimeRemaining) ~= "function" then
		return nil
	end
	local ok, running = pcall(round.isRunning, round)
	if not ok or running ~= true then
		return nil
	end
	local read, left = pcall(round.getTimeRemaining, round)
	return if read and typeof(left) == "number" then left else nil
end

-- ── the lights ──────────────────────────────────────────────────────────────

--[[ The lens rule (see the header): which parts of one Red Beacon Light
     change, and the part its PointLight goes in (the largest lens part, else
     the largest part of a light with nothing visible). ]]
local function lensOf(light: Instance)
	local parts = ModelKit.partsOf(light)
	local lens, largest = {}, nil
	for _, part in parts do
		if part.Transparency < INVISIBLE then
			if part.Material == Enum.Material.Neon or part.Material == Enum.Material.Glass then
				table.insert(lens, part)
			end
			if not largest or volumeOf(part) > volumeOf(largest) then
				largest = part
			end
		end
	end
	if #lens == 0 and largest then
		lens = { largest }
	end
	local holder = nil
	for _, part in lens do
		if not holder or volumeOf(part) > volumeOf(holder) then
			holder = part
		end
	end
	if not holder then
		for _, part in parts do
			if not holder or volumeOf(part) > volumeOf(holder) then
				holder = part
			end
		end
	end
	return { light = light, parts = lens, holder = holder, glow = nil }
end

-- Tags a red light and writes its lens's authored look down before anything changes it.
local function adoptLight(ctx: Ctx, state: any, light: Instance)
	local journal = ctx.journal
	journal:tag(light, Attributes.CampaignRedLightTag)
	local lens = lensOf(light)
	for _, part in lens.parts do
		journal:set(part, "Material", part.Material)
		journal:set(part, "Color", part.Color)
		journal:set(part, "Transparency", part.Transparency)
	end
	table.insert(state.lenses, lens)
end

--[[ Every red light's lens to Neon RedColor at `transparency`, through the
     journal, and with `glow` its one PointLight (made once, owned by the
     journal). ]]
local function restyle(ctx: Ctx, state: any, transparency: number, glow: boolean)
	local journal = ctx.journal
	local done = {}
	for _, lens in state.lenses do
		for _, part in lens.parts do
			if not done[part] and part.Parent then
				done[part] = true
				journal:set(part, "Material", Enum.Material.Neon)
				journal:set(part, "Color", FINALE.RedColor)
				journal:set(part, "Transparency", transparency)
			end
		end
		if glow and not lens.glow and lens.holder and lens.holder.Parent then
			local light = Instance.new("PointLight")
			light.Name = GLOW_NAME
			light.Color = FINALE.RedColor
			light.Range = FINALE.RedRange
			light.Brightness = FINALE.RedBrightness
			light.Shadows = false
			light.Parent = lens.holder
			journal:own(light)
			lens.glow = light
		end
	end
end

-- ── the props Campaign puts up ──────────────────────────────────────────────

local function prop(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function propsFolder(): Instance
	local world = ModelKit.worldFolder()
	return world:FindFirstChild("Props") or world
end

-- Owned by the journal (destroyed on restore) and protected like every Campaign prop.
local function place(ctx: Ctx, instance: Instance, parent: Instance)
	instance.Parent = parent
	ctx.journal:own(instance)
	CollectionService:AddTag(instance, Attributes.CampaignPropTag)
end

--[[ A procedural Red Beacon Light: a ProceduralRedSize ball centred at
     `centre`, in Workspace.FL_Campaign. Built as an unlit red lamp, so the
     standby and the powered looks read as the steps they are. ]]
local function redBall(ctx: Ctx, centre: Vector3): Part
	local ball = prop(
		MODELS.RedBeaconLight,
		Vector3.one * FINALE.ProceduralRedSize,
		CFrame.new(centre),
		UNLIT_RED,
		Enum.Material.Glass
	)
	ball.Shape = Enum.PartType.Ball
	place(ctx, ball, ModelKit.worldFolder())
	return ball
end

--[[ The fallback POWER ON target: Models/PowerSwitchModel's cabinet, standing on
     `floor` with its front (the lever, the hazard stripes) toward `front`, the
     side the team comes from. To a body it is a plain box, SWITCH_SIZE, and to a
     ray too until unlock makes every part of the power target answer one. Its
     pivot is that box's middle. Campaign/WayOut stands one beside its door. ]]
function Finale.switchBox(ctx: Ctx, floor: Vector3, front: Vector3): Model
	local facing = flatUnit(front) or Vector3.xAxis
	local model = PowerSwitchModel.build(CFrame.lookAt(floor, floor + facing))
	model.Name = MODELS.PowerSwitch
	place(ctx, model, propsFolder())
	return model
end

--[[ PURE. Where the fallback switch box is tried, in order: SwitchDistances
     out from the mast's `foot`, nearest first, and round each, SwitchBearings
     bearings starting at the `approach` (the side the team comes from) and
     turning out either way from it, 0, +1, -1, +2, -2 ... steps, the last
     straight behind. All at the foot's height. scripts/campaign_finale.py
     ports it and holds it to this code. ]]
function Finale.switchSpots(foot: Vector3, approach: Vector3): { Vector3 }
	local toward = Vector3.new(approach.X, 0, approach.Z)
	toward = if toward.Magnitude > 1e-6 then toward.Unit else Vector3.xAxis
	local step = 2 * math.pi / FINALE.SwitchBearings
	local spots = {}
	for _, distance in FINALE.SwitchDistances do
		for k = 0, FINALE.SwitchBearings - 1 do
			local angle = math.ceil(k / 2) * (if k % 2 == 1 then step else -step)
			local c, s = math.cos(angle), math.sin(angle)
			local direction = Vector3.new(toward.X * c + toward.Z * s, 0, toward.Z * c - toward.X * s)
			table.insert(spots, foot + direction * distance)
		end
	end
	return spots
end

--[[ The mast's foot for the finale site and the fallback switch: the flat
     centre of the beacon's parts whose middle is above half its height (the
     mast's column, not the hut), dropped to the ground through the beacon. ]]
local function columnFoot(beacon: Instance): Vector3
	local parts = ModelKit.partsOf(beacon)
	if #parts == 0 then
		local frame = ModelKit.bounds(beacon)
		return frame.Position
	end
	local low, high = math.huge, -math.huge
	for _, part in parts do
		local bottom, top = verticalExtent(part)
		low = math.min(low, bottom)
		high = math.max(high, top)
	end
	local half = low + (high - low) * 0.5
	local sumX, sumZ, count = 0, 0, 0
	for _, part in parts do
		if part.Position.Y > half then
			sumX += part.Position.X
			sumZ += part.Position.Z
			count += 1
		end
	end
	local x, z
	if count > 0 then
		x, z = sumX / count, sumZ / count
	else
		local frame = ModelKit.bounds(beacon)
		x, z = frame.Position.X, frame.Position.Z
	end
	local ground = ModelKit.groundBelow(Vector3.new(x, high, z), { beacon }, high - low + FOOT_DROP)
	return ground or Vector3.new(x, low, z)
end

--[[ Where the fallback switch box stands: the first of Finale.switchSpots
     with floor within SWITCH_STEP of the foot's, room for the box (SwitchBox,
     SwitchUp up: nothing of the map's or a light tower in the way, the
     beacon's guy wires and the terrain aside, and none of the mast's own solid
     parts either), none of the mast's hut or platform over it, and a clear
     line to the foot. Else the first spot where the box stands on whatever is
     there with nothing solid in it, or the foot itself: never in the air. The
     second value says whether a spot passed every test. ]]
local function placeSwitch(beacon: Instance, foot: Vector3, approach: Vector3): (Vector3, boolean)
	local ignore = passing()
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	local aroundIgnore = table.clone(ignore)
	table.insert(aroundIgnore, beacon)
	table.insert(aroundIgnore, Workspace.Terrain)
	around.FilterDescendantsInstances = aroundIgnore

	local solid = {}
	for _, part in ModelKit.partsOf(beacon) do
		local size = part.Size
		local middle = size.X
			+ size.Y
			+ size.Z
			- math.min(size.X, size.Y, size.Z)
			- math.max(size.X, size.Y, size.Z)
		if part.Transparency < INVISIBLE and middle >= THIN then
			table.insert(solid, part)
		end
	end
	local inside = OverlapParams.new()
	inside.FilterType = Enum.RaycastFilterType.Include
	inside.FilterDescendantsInstances = solid
	local roof = RaycastParams.new()
	roof.FilterType = Enum.RaycastFilterType.Include
	roof.FilterDescendantsInstances = solid

	local lineIgnore = table.clone(ignore)
	table.insert(lineIgnore, beacon)
	local line = RaycastUtil.excluding(lineIgnore)

	for _, spot in Finale.switchSpots(foot, approach) do
		local floor = ModelKit.groundBelow(spot + UP * SWITCH_STEP, { beacon }, SWITCH_STEP * 2)
		if floor and math.abs(floor.Y - foot.Y) <= SWITCH_STEP then
			local box = CFrame.new(floor + UP * FINALE.SwitchUp)
			local room = #Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, around) == 0
			if room and #solid > 0 then
				room = #Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, inside) == 0
					and Workspace:Raycast(floor + UP, UP * ROOF_CHECK, roof) == nil
			end
			if room then
				local from = floor + UP * 2
				local to = Vector3.new(foot.X, foot.Y + 2, foot.Z)
				if Workspace:Raycast(from, to - from, line) == nil then
					return floor, true
				end
			end
		end
	end
	--[[ Nowhere passed: the first spot, from the team's side, where the box
	     can stand on whatever is there (the mast's own plinth included) without
	     standing inside anything solid; the foot itself when none can. Never in
	     the air. Only what a body would bump into counts here, and the room
	     test is what keeps the box out of a wall: a ray that starts inside one
	     never hits it, so the wall's floor would read as the spot's. ]]
	local firm = OverlapParams.new()
	firm.FilterType = Enum.RaycastFilterType.Exclude
	firm.FilterDescendantsInstances = aroundIgnore
	firm.RespectCanCollide = true
	for _, spot in Finale.switchSpots(foot, approach) do
		local floor = ModelKit.groundBelow(spot + UP * FINALE.SwitchUp, {}, FINALE.SwitchUp + SWITCH_STEP)
		if floor and math.abs(floor.Y - foot.Y) <= FINALE.SwitchUp + SWITCH_STEP then
			local box = CFrame.new(floor + UP * FINALE.SwitchUp)
			if
				#Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, firm) == 0
				and (#solid == 0 or #Workspace:GetPartBoundsInBox(box, FINALE.SwitchBox, inside) == 0)
			then
				return floor, false
			end
		end
	end
	return foot, false
end

-- The first Folder anywhere in `scope` with this name, forgivingly (ModelKit.fold).
local function folderNamed(scope: Instance, wanted: string): Instance?
	local folded = ModelKit.fold(wanted)
	for _, instance in scope:GetDescendants() do
		if instance:IsA("Folder") and ModelKit.fold(instance.Name) == folded then
			return instance
		end
	end
	return nil
end

--[[ checkSwitch's floor: the first thing a body could stand on straight down
     from `point` itself, within `drop`: a CanCollide part or terrain, seeing
     past `exclude`, every character, the horde, the gore and what Campaign
     put up. Not ModelKit.groundBelow, the floor for placing something, which
     starts GROUND_RISE over the point and answers nothing at all when the
     first thing it meets is named in MapConfig.NeverStandOn: there a Roof or
     a Ceiling less than 3 studs over the switch read as nowhere to stand,
     and so did a rooftop the team fights on, and the reach line fired on a
     switch anybody could hold. A player stands on whatever is solid. ]]
local function standingFloor(point: Vector3, exclude: { Instance }, drop: number): Vector3?
	local ignore = table.clone(exclude)
	for _, body in characters() do
		table.insert(ignore, body)
	end
	for _, name in { MODELS.WorldFolder, "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	local params = RaycastUtil.excluding(ignore)
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(point + UP * FLOOR_LIFT, UP * -(drop + FLOOR_LIFT), params)
	return if hit then hit.Position else nil
end

-- A measurement over its limit, to a tenth of a stud rounded up, so it never reads as the limit itself.
local function studsUp(value: number): string
	return string.format("%.1f", math.ceil(value * 10) / 10)
end

--[[ Says so in the Output, once a map, when the map's own Power Switch is
     one nobody standing by it gets to hold, since nothing on screen would:
     the prompt shows whenever the crosshair meets the switch within
     INTERACT_RANGE, but SurvivorService only starts the hold, and keeps it
     going, with the body's root within INTERACT_RANGE of the switch's reach
     point (a Part's middle, a Model's pivot).
       * A Model whose pivot is more than PIVOT_SLACK outside the box round
         its parts: the reach is measured from somewhere that is not the
         switch. A Model's pivot stays put when the parts inside it are
         moved on their own, which is how one gets left behind.
       * A reach point no standing body gets its root within INTERACT_RANGE
         of: no floor straight under it, or REACH_RINGS round it, puts a
         root that close. A floor is standingFloor's (any CanCollide part or
         terrain from the reach point's height down, the mast's own hut floor
         and plinth and a roof the team stands on among them; bodies, the
         horde and what Campaign put up aside, and here the switch itself),
         so a switch up the mast, or over a drop, is out of reach.
     Only the first that applies is said: with the pivot off the switch, the
     second would measure the wrong point. Nothing changes either way: the
     switch stays the POWER ON target. ]]
local function checkSwitch(root: Instance, switch: Instance)
	local point: Vector3
	local what: string
	if switch:IsA("BasePart") then
		point, what = switch.Position, "its middle"
	elseif switch:IsA("Model") then
		point, what = switch:GetPivot().Position, "its pivot"
		local frame, size = ModelKit.bounds(switch)
		local offset = frame:PointToObjectSpace(point)
		local half = size / 2
		local onBox = Vector3.new(
			math.clamp(offset.X, -half.X, half.X),
			math.clamp(offset.Y, -half.Y, half.Y),
			math.clamp(offset.Z, -half.Z, half.Z)
		)
		local gap = (offset - onBox).Magnitude
		if gap > PIVOT_SLACK then
			warnOnce(
				"switchpivot:" .. root.Name,
				string.format(
					"the %s in %s is a Model whose pivot is %s studs from its parts. The hold to POWER ON is "
						.. "measured from that pivot and only starts within %d studs of it, so somebody at the "
						.. "switch may never get it to start: put the pivot back on the switch (right-click the "
						.. "model > Reset Pivot, or set its PrimaryPart to one of its parts)",
					MODELS.PowerSwitch,
					root.Name,
					studsUp(gap),
					INTERACT_RANGE
				)
			)
			return
		end
	else
		return
	end

	local function reaches(x: number, z: number): boolean
		local floor = standingFloor(Vector3.new(x, point.Y, z), { switch }, INTERACT_RANGE + STAND_HEIGHT)
		return floor ~= nil and (floor + UP * STAND_HEIGHT - point).Magnitude <= INTERACT_RANGE
	end
	if reaches(point.X, point.Z) then
		return
	end
	for _, radius in REACH_RINGS do
		for k = 0, REACH_BEARINGS - 1 do
			local angle = k * 2 * math.pi / REACH_BEARINGS
			if reaches(point.X + math.cos(angle) * radius, point.Z + math.sin(angle) * radius) then
				return
			end
		end
	end
	local below = standingFloor(point, { switch }, FLOOR_LOOK)
	warnOnce(
		"switchreach:" .. root.Name,
		string.format(
			"the %s in %s is out of reach: the hold to POWER ON only starts within %d studs of %s, measured "
				.. "from a player's waist, and nobody standing near it gets that close (%s). Put it at the hut "
				.. "door, where somebody standing on the ground can reach it",
			MODELS.PowerSwitch,
			root.Name,
			INTERACT_RANGE,
			what,
			if below
				then string.format(
					"the floor under it is %s studs below %s",
					studsUp(point.Y - below.Y),
					what
				)
				else "there is no floor under it to stand on"
		)
	)
end

--[[ The top of a light tower's crown: the highest visible part of it, over
     the middle of its lamps (the mast's axis) or of the model when it has
     none. ]]
local function crownOf(tower: any): Vector3
	local model = tower.model
	if not model or not model.Parent then
		return tower.site.position + UP * MODELS.TowerTarget
	end
	local top = -math.huge
	for _, part in ModelKit.partsOf(model) do
		if part.Transparency < INVISIBLE then
			local _, high = verticalExtent(part)
			top = math.max(top, high)
		end
	end
	local frame, size = ModelKit.bounds(model)
	if top == -math.huge then
		top = frame.Position.Y + size.Y / 2
	end
	local axis = frame.Position
	local lamps = tower.lamps
	if typeof(lamps) == "table" and #lamps > 0 then
		local sum = Vector3.zero
		for _, lamp in lamps do
			sum += lamp.Position
		end
		axis = sum / #lamps
	end
	return Vector3.new(axis.X, top, axis.Z)
end

-- F8 with no Panel: an invisible plate on the middle of the tower's +Z face, a little proud of it.
local function panelPlate(ctx: Ctx, tower: any): Part?
	local model = tower.model
	if not model or not model.Parent then
		return nil
	end
	local frame, size = ModelKit.bounds(model)
	local plate = prop(
		MODELS.Panel,
		PANEL_PLATE,
		frame * CFrame.new(0, 0, size.Z / 2 + PANEL_PLATE.Z / 2),
		SWITCH_BODY,
		Enum.Material.SmoothPlastic
	)
	plate.Transparency = 1
	plate.CanQuery = true
	place(ctx, plate, propsFolder())
	return plate
end

-- The part a sound plays from: the target itself, its PrimaryPart, else its largest part.
local function soundPart(instance: Instance?): BasePart?
	if not instance or not instance.Parent then
		return nil
	end
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Model") and instance.PrimaryPart then
		return instance.PrimaryPart
	end
	local largest = nil
	for _, part in ModelKit.partsOf(instance) do
		if not largest or volumeOf(part) > volumeOf(largest) then
			largest = part
		end
	end
	return largest
end

-- F8: the last light tower sends the signal.
local function armSignalTower(ctx: Ctx, state: any, tower: any, index: number)
	local finale = ctx.finale
	finale.signalTower = index
	finale.site = tower.site.position
	finale.label = COPY.PromptSignal
	local ball = redBall(ctx, crownOf(tower) + UP * FINALE.ProceduralRedLift)
	adoptLight(ctx, state, ball)
	finale.redLights = { ball }
	local panel = tower.panel
	finale.switch = if panel and panel.Parent then panel else panelPlate(ctx, tower)
end

-- F9: no light tower and no mast: a switch box in front of the survivor spawn, a red light on a pole on it.
local function armSpawnSignal(ctx: Ctx, state: any)
	local finale = ctx.finale
	finale.signalTower = 0
	finale.label = COPY.PromptSignal
	local spawn = spawnFrame()
	if not spawn then
		warnOnce(
			"nospawn",
			"no Finale Beacon, no light tower and no survivor spawn: nothing to send the signal from"
		)
		return
	end
	local front = flatUnit(spawn.LookVector) or -Vector3.zAxis
	local site = floorUnder(spawn.Position) or spawn.Position
	local ahead = site + front * SPAWN_SWITCH
	local spot = floorUnder(ahead + UP * 3) or ahead
	finale.site = site
	finale.switch = Finale.switchBox(ctx, spot, -front)
	local top = spot.Y + SWITCH_SIZE.Y
	local pole = prop(
		"Signal Pole",
		Vector3.new(0.35, SIGNAL_POLE, 0.35),
		CFrame.new(spot.X, top + SIGNAL_POLE / 2, spot.Z),
		POLE_GREY,
		Enum.Material.Metal
	)
	place(ctx, pole, propsFolder())
	local ball = redBall(ctx, Vector3.new(spot.X, top + SIGNAL_POLE + FINALE.ProceduralRedLift, spot.Z))
	adoptLight(ctx, state, ball)
	finale.redLights = { ball }
end

--[[ The landing zone (Landing.gather, then Landing.pick) for the finale
     site. With `keep`, it is the finale's: kept in ctx.finale.landing,
     published (LZ and Hover, and Board and LZFacing from the site), told to
     the map's author (Landing.report: a hover, a pad passed over) and, with
     Debug.DrawSites, drawn as a red disc. One worked out before unlock, not
     kept, says nothing: its site may not be the finale's yet. ]]
local function chooseLanding(ctx: Ctx, state: any, keep: boolean): Types.Landing?
	local site = Finale.getSite(ctx)
	if not site then
		return nil
	end
	local ok, landing, input = pcall(function()
		local measured = Landing.gather(ctx, site)
		return Landing.pick(measured), measured
	end)
	if not ok or typeof(landing) ~= "table" then
		warnOnce("landing", "could not choose the landing zone: " .. tostring(landing))
		return nil
	end
	if not keep then
		return landing
	end
	ctx.finale.landing = landing
	publish(GA.CampaignLZ, landing.position)
	publish(GA.CampaignHover, landing.hover)
	publish(GA.CampaignBoard, landing.board)
	publish(GA.CampaignLZFacing, landing.facing)
	-- Only ever lines in the Output: a fault in them must never cost the finale its landing.
	local told, why = pcall(Landing.report, ctx, input, landing)
	if not told then
		warnOnce("landingreport", "could not explain the landing zone: " .. tostring(why))
	end
	if DEBUG.DrawSites then
		local world = ModelKit.worldFolder()
		local disc = prop(
			"FL Landing Zone",
			Vector3.new(0.2, LANDING.Clearance * 2, LANDING.Clearance * 2),
			CFrame.new(landing.position + UP * 0.1) * CFrame.Angles(0, 0, math.rad(90)),
			LZ_RED,
			Enum.Material.Neon
		)
		disc.Shape = Enum.PartType.Cylinder
		disc.Transparency = 0.5
		disc.Parent = world:FindFirstChild("Debug") or world
		state.trove:add(disc)
	end
	return landing
end

-- ── the round ───────────────────────────────────────────────────────────────

--[[ Prep: find the Finale Beacon in the live map, anchor and tag it, its red
     lights (or the procedural one), the finale site at the mast's foot, and
     its Power Switch (or the fallback box). Without a beacon nothing is put up
     yet: the last light tower that exists when the finale unlocks sends the
     signal. ]]
function Finale.arm(ctx: Ctx)
	if not isCtx(ctx) then
		return
	end
	forget(ctx)
	local state = own(ctx)
	local finale = ctx.finale
	finale.beacon = nil
	finale.redLights = {}
	finale.switch = nil
	finale.site = nil
	finale.label = COPY.PromptMast
	finale.signalTower = 0
	finale.landing = nil
	finale.unlockedAt = 0
	finale.poweredAt = 0
	finale.nextLureAt = 0
	finale.saidClose = false
	finale.saidLast = false
	finale.door = nil

	-- FIND THE WAY OUT: an exit door and no mast. When it cannot be put up, a light or the start sends the signal.
	if CampaignConfig.wayOut() and WayOut.arm(ctx, Finale.switchBox) then
		return
	end

	local root = ctx.root
	local beacon, empty = nil, nil
	if root then
		beacon, empty = ModelKit.findBeacon(root)
	end
	if not beacon then
		--[[ Which stand-in sends the signal is already known: CampaignService
		     builds the light towers before it arms the finale, and unlock
		     takes the last of them (F8), or the switch box at the start when
		     there is none (F9). ]]
		if root and empty then
			warnOnce(
				"emptybeacon:" .. root.Name,
				string.format(
					"%s has no parts in it, so it is not the radio mast and the round plays as if %s had "
						.. "none (%s sends the signal): put the mast's parts inside it",
					empty:GetFullName(),
					root.Name,
					if #(ctx.towers or {}) > 0 then "the last light tower" else "a switch box at the start"
				)
			)
		end
		finale.label = COPY.PromptSignal
		return
	end
	local count = #ModelKit.beaconsIn(root)
	if count > 1 then
		warnOnce(
			"beacons:" .. root.Name,
			string.format(
				"%s has %d models called %q; the radio mast is the first one found, %s",
				root.Name,
				count,
				MODELS.FinaleBeacon,
				beacon:GetFullName()
			)
		)
	end
	finale.beacon = beacon

	local journal = ctx.journal
	for _, part in ModelKit.partsOf(beacon) do
		journal:set(part, "Anchored", true)
	end
	journal:tag(beacon, Attributes.CampaignPropTag)
	-- The mast every screen's cutscene climbs: the one chosen here, never its own pick.
	journal:tag(beacon, Attributes.CampaignBeaconTag)

	local lights = {}
	for _, found in ModelKit.findAll(beacon, MODELS.RedBeaconLight) do
		table.insert(lights, found.instance)
	end
	if #lights == 0 then
		warnOnce(
			"nolight:" .. root.Name,
			string.format(
				"the %s in %s has no %q inside it; a red light is put up over its top instead",
				MODELS.FinaleBeacon,
				root.Name,
				MODELS.RedBeaconLight
			)
		)
		local frame, size = ModelKit.bounds(beacon)
		lights = { redBall(ctx, frame.Position + UP * (size.Y / 2 + FINALE.ProceduralRedLift)) }
	end
	for _, light in lights do
		adoptLight(ctx, state, light)
	end
	finale.redLights = lights

	local foot = columnFoot(beacon)
	finale.site = foot

	local switch = ModelKit.childNamed(beacon, MODELS.PowerSwitch)
	--[[ A switch the map's author did put in that cannot be one, said in the
	     warning below: a Model with no part in it, which nobody can aim at
	     (POWER ON could never be held and the round never won, so the switch
	     box stands in for it, as for none), or a Folder of the name, which
	     childNamed passes over (SurvivorService measures the hold's reach
	     from a Part's middle or a Model's pivot, and a Folder has neither).
	     Cmd+G on the parts inside the Folder makes a Model called "Model"
	     in there, which is still not the name, hence the rename: a Model of
	     the name inside the Folder is found (childNamed looks through it). ]]
	local missing = string.format("no %q inside it", MODELS.PowerSwitch)
	if switch and #ModelKit.partsOf(switch) == 0 then
		switch = nil
		missing = string.format("a %q with no parts in it", MODELS.PowerSwitch)
	elseif not switch and folderNamed(beacon, MODELS.PowerSwitch) then
		missing = string.format(
			"a %q that is a Folder, not a Part or a Model (select its parts, group them with Cmd+G and "
				.. "name that Model %q)",
			MODELS.PowerSwitch,
			MODELS.PowerSwitch
		)
	end
	if not switch then
		local approach = Landing.approach(ctx, foot)
		local floor, placed = placeSwitch(beacon, foot, approach)
		warnOnce(
			"noswitch:" .. root.Name,
			string.format(
				"the %s in %s has %s; a switch box is put %s instead",
				MODELS.FinaleBeacon,
				root.Name,
				missing,
				if placed
					then "at its foot, on the side the team comes from"
					else "right beside its foot (no clear room round it)"
			)
		)
		switch = Finale.switchBox(ctx, floor, approach)
	else
		-- Only ever a line in the Output: a fault in it must never cost the round its switch.
		local checked, why = pcall(checkSwitch, root, switch)
		if not checked then
			warnOnce("checkswitch", "could not check the Power Switch: " .. tostring(why))
		end
	end
	finale.switch = switch
end

--[[ Every light tower has been lit (CampaignService has set the state to
     Unlocked): F8's or F9's signal put up where there is no mast, every red
     light to standby, the power target queryable and tagged, FL_CampaignMast
     and FL_CampaignMastLabel published, and the landing zone chosen now, so
     the cutscene never waits on a search. Once a round. ]]
function Finale.unlock(ctx: Ctx)
	if not isCtx(ctx) then
		return
	end
	local state = own(ctx)
	if state.unlocked then
		return
	end
	state.unlocked = true
	local finale = ctx.finale
	if finale.unlockedAt <= 0 then
		finale.unlockedAt = serverNow()
	end

	if not finale.beacon and not finale.door then
		local towers = ctx.towers or {}
		local last = towers[#towers]
		if last then
			armSignalTower(ctx, state, last, #towers)
		else
			armSpawnSignal(ctx, state)
		end
	end

	restyle(ctx, state, FINALE.StandbyTransparency, false)

	local switch = finale.switch
	if switch and switch.Parent then
		for _, part in ModelKit.partsOf(switch) do
			if not part.CanQuery then
				ctx.journal:set(part, "CanQuery", true)
			end
		end
		state.tagged = not CollectionService:HasTag(switch, Attributes.CampaignPowerTag)
		ctx.journal:tag(switch, Attributes.CampaignPowerTag)
		local frame = ModelKit.bounds(switch)
		publish(GA.CampaignMast, frame.Position)
	else
		warnOnce(
			"notarget",
			"the finale unlocked with nothing to switch on; POWER ON cannot be pressed this round"
		)
	end
	publish(GA.CampaignMastLabel, finale.label)

	if finale.door then
		WayOut.power(ctx)
	elseif not CampaignConfig.wayOut() then
		chooseLanding(ctx, state, true) -- under a ceiling there is nothing to land on, and nothing that lands
	end
end

--[[ Whether holding interact on `target` may power the mast now: the finale
     is unlocked, `target` is the power target and still tagged, and the
     round is running. ]]
function Finale.canPowerOn(ctx: Ctx, target: Instance): boolean
	if not isCtx(ctx) or ctx.state ~= "Unlocked" then
		return false
	end
	local switch = ctx.finale.switch
	if typeof(target) ~= "Instance" or target ~= switch or not target.Parent then
		return false
	end
	if not CollectionService:HasTag(target, Attributes.CampaignPowerTag) then
		return false
	end
	local round = Registry.find("RoundService")
	if not round or typeof(round.isRunning) ~= "function" then
		return false
	end
	local ok, running = pcall(round.isRunning, round)
	return ok and running == true
end

--[[ POWER ON (CampaignService has already set the state to Finale, so a
     second hold finishing finds canPowerOn false; poweredAt is stamped here):
     every red light blazes, the target is untagged, the game's own switch is
     thrown (a map author's own stays as it is), the breaker and the hum, the
     lure toward the site and, for a team of three or more, the panic.
     False when this round's mast was already powered. ]]
function Finale.powerOn(ctx: Ctx, _player: Player): boolean
	if not isCtx(ctx) or (ctx.state ~= "Finale" and ctx.state ~= "Unlocked") then
		return false
	end
	local state = own(ctx)
	if state.powered then
		return false
	end
	state.powered = true
	local finale = ctx.finale
	if finale.poweredAt <= 0 then
		finale.poweredAt = serverNow()
	end

	restyle(ctx, state, 0, true)
	local switch = finale.switch
	if switch then
		CollectionService:RemoveTag(switch, Attributes.CampaignPowerTag)
		-- Only a look: a fault in it must never cost the round what follows.
		local thrown, why = pcall(
			PowerSwitchModel.throw,
			switch,
			function(part: Instance, property: string, value: any)
				return ctx.journal:set(part, property, value)
			end
		)
		if not thrown then
			warnOnce("throw", "could not throw the switch: " .. tostring(why))
		end
	end

	local site = Finale.getSite(ctx)
	local speaker = soundPart(switch) or site
	local audio = Registry.find("AudioService")
	if speaker and audio and typeof(audio.play) == "function" then
		pcall(audio.play, audio, "Campaign", "MastPowerOn", speaker, ModelKit.worldFolder())
		local ok, hum = pcall(audio.play, audio, "Campaign", "MastHum", speaker, ModelKit.worldFolder())
		if ok and typeof(hum) == "Instance" then
			state.trove:add(hum)
		end
	end

	if site then
		lure(site, FINALE.PowerLure)
		local waves = CampaignConfig.perRoster(FINALE.PowerPanicWaves, rosterCount())
		local director = Registry.find("DirectorService")
		if waves > 0 and director and typeof(director.triggerPanicEvent) == "function" then
			pcall(director.triggerPanicEvent, director, site, waves)
		end
	end

	finale.nextLureAt = FINALE.LureEvery
	finale.saidClose = false
	finale.saidLast = false
	return true
end

--[[ Through the finale: the lure toward the site every LureEvery seconds of
     ticks (CampaignService skips its tick while paused, so the cadence holds
     still with the round), and the two callouts as the last wave runs out,
     read off the round's own end (FL_RoundEndsAt, which a pause moves):
     SayChopperClose with the ChopperClose beat at ChopperCallAt, SayLastCall
     at LastCallAt. ]]
function Finale.step(ctx: Ctx, dt: number)
	if not isCtx(ctx) or ctx.state ~= "Finale" then
		return
	end
	local state = private[ctx]
	if not state or not state.powered then
		return
	end
	local finale = ctx.finale
	if typeof(dt) == "number" and dt > 0 then
		finale.nextLureAt -= dt
		if finale.nextLureAt <= 0 then
			finale.nextLureAt += FINALE.LureEvery
			if finale.nextLureAt <= 0 then
				-- One lure however long the tick was: a hitch never fires a burst.
				finale.nextLureAt = FINALE.LureEvery
			end
			local site = Finale.getSite(ctx)
			if site then
				lure(site, FINALE.Lure)
			end
		end
	end
	local left = timeLeft()
	if not left then
		return
	end
	-- On a FIND THE WAY OUT map both lines are about the door: not said in the rare round that got none.
	local told = finale.door ~= nil or not CampaignConfig.wayOut()
	if not finale.saidClose and left <= FINALE.ChopperCallAt then
		finale.saidClose = true
		if told then
			say(COPY.SayChopperClose)
		end
		beat("ChopperClose", { seconds = math.max(math.floor(left + 0.5), 0) })
	end
	local lastCall = if finale.door then CampaignConfig.Door.OpenAt else FINALE.LastCallAt
	if told and not finale.saidLast and left <= lastCall then
		finale.saidLast = true
		say(COPY.SayLastCall)
	end
	if finale.door then
		WayOut.step(ctx, left)
	end
end

--[[ Where the finale is fought: the mast's foot, or the signal tower's ring
     centre. Before the finale unlocks on a map with no mast, the last light
     tower's (it will send the signal); with no tower either, the survivor
     spawn. ]]
function Finale.getSite(ctx: Ctx): Vector3?
	if not isCtx(ctx) then
		return nil
	end
	if ctx.finale.site then
		return ctx.finale.site
	end
	local towers = ctx.towers
	local last = towers and towers[#towers]
	if last and last.site then
		return last.site.position
	end
	local spawn = spawnFrame()
	if spawn then
		return floorUnder(spawn.Position) or spawn.Position
	end
	return nil
end

--[[ Where the helicopter sets down: the landing unlock chose. Asked for
     before then, one worked out for the site as it is, not kept; asked for
     after an unlock whose search failed, worked out, kept and published now. ]]
function Finale.getLanding(ctx: Ctx): Types.Landing?
	if not isCtx(ctx) then
		return nil
	end
	if ctx.finale.landing then
		return ctx.finale.landing
	end
	local state = own(ctx)
	return chooseLanding(ctx, state, state.unlocked)
end

--[[ Round over: the hum and the debug disc gone, the power tag off, the
     published attributes cleared and ctx.finale empty. CampaignService then
     restores ctx.journal, which puts the mast back as it was built and
     destroys every light and prop Campaign made. ]]
function Finale.reset(ctx: Ctx)
	if typeof(ctx) ~= "table" then
		return
	end
	local finale = ctx.finale
	local state = private[ctx]
	if state and state.tagged and typeof(finale) == "table" and finale.switch then
		pcall(CollectionService.RemoveTag, CollectionService, finale.switch, Attributes.CampaignPowerTag)
	end
	forget(ctx)
	WayOut.reset(ctx)
	if typeof(finale) == "table" then
		finale.beacon = nil
		finale.redLights = {}
		finale.switch = nil
		finale.site = nil
		finale.label = COPY.PromptMast
		finale.signalTower = 0
		finale.landing = nil
		finale.unlockedAt = 0
		finale.poweredAt = 0
		finale.nextLureAt = 0
		finale.saidClose = false
		finale.saidLast = false
		finale.door = nil
	end
	for _, name in PUBLISHED do
		publish(name, nil)
	end
end

return Finale
