--!nonstrict
--[[
	CutsceneController — the escape. The camera climbs the radio mast to its
	blazing red lights; far out, a helicopter sees the signal and banks toward
	it, comes in low over the rooftops, finds the team with its searchlight,
	sets down with its door toward them, takes the whole team aboard and flies
	off into the dark.

	── ONE COPY PER CLIENT ──────────────────────────────────────────────────────
	Every client builds its own helicopter, parented under its own camera, and
	flies it from the same clock. Nothing about it replicates: thirty seconds
	of a hundred-part model moving every frame would be a stream
	of physics updates for an object nobody can touch, and a client's own copy
	is smooth at its own frame rate where a replicated one would step at the
	server's. The flight is CutsceneTimeline, pure arithmetic on a landing-zone
	frame and a time, so every client agrees on where it is without being told.

	The model is the player's own if they made one — ReplicatedStorage > Assets
	> Objectives > Helicopter, stripped of every script on the way in — and the
	built-in HelicopterModel otherwise.

	── TAKING THE SCREEN, AND GIVING IT BACK ───────────────────────────────────
	A cutscene borrows nearly everything the player sees: the HUD (through
	OverlayController's cinematic switch), the viewmodel, the spectate camera,
	input and the camera itself. Each is handed back by restore(), and restore
	runs from FIVE independent places, because a scripted camera that never
	lets go is a broken game:
	  1. the clock: Duration + ClientPad after the start, whatever else happened;
	  2. the round leaving InProgress (it ended, or the server went to the lobby);
	  3. stop(), for the code that started it;
	  4. any error in the frame function, which is caught, reported once and
	     ends the cutscene rather than repeating sixty times a second;
	  5. this controller's own destroy().

	── BOARDING ────────────────────────────────────────────────────────────────
	Each person boarding gets a stand-in: a copy of their character with its
	scripts and effects stripped and its root anchored, borrowing the run, jump
	and sit clips from their own Animate script. It runs to the door, hops up
	onto the sill, steps to a seat — the model's "Seat 1", "Seat 2" and on, the
	door's two filled last, so on your own screen the last one in, you, sits in
	the open door — and rides out with the helicopter. The real character is
	never moved: it is hidden while its stand-in is out and handed back as it
	was. One that cannot be copied fades out where it stands, and a five-block
	figure takes its seat.

	── THE RADIO MAST ──────────────────────────────────────────────────────────
	The opening climbs the mast whose red lights the helicopter comes for: the
	red lights Campaign tagged when it powered the mast, else the map's own
	Finale Beacon and its Red Beacon Lights, else (a preview on a map with
	none yet) a stand-in mast near the landing zone. In a real Campaign round
	the lights are already blazing and pulsing; a preview lights and pulses
	them itself and puts every property back after.

	── THE PREVIEW ─────────────────────────────────────────────────────────────
	CampaignConfig.Debug.PreviewCutscene plays it the moment a round begins,
	wherever the local player is standing, so the look can be judged in Studio
	before Campaign exists around it. On a map with a Finale Beacon you are
	first moved about ten studs from the mast's foot, where the team stands at
	the real finale; on one without, it plays where you are. The landing zone
	is picked near you from what the map actually has there (flat, open, sky
	overhead, on your far side from the mast), the whole team boards — you and
	everybody on your side, wherever they are — and at the end the camera
	comes back and the round carries on from there. Nothing on
	the server moves: the preview is this screen only. PreviewReplayKey plays
	it again.

	── WHAT THE REAL FINALE CALLS ──────────────────────────────────────────────
	play(spec) with the server's start time, the landing-zone frame and the
	people boarding; isRunning(); stop(). See play's comment.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AnimationCache = require(Shared.Util.AnimationCache)
local AnimationConfig = require(Shared.Config.AnimationConfig)
local Attributes = require(Shared.Net.Attributes)
local AudioConfig = require(Shared.Config.AudioConfig)
local CampaignConfig = require(Shared.Config.CampaignConfig)
local Enums = require(Shared.Enums)
local GameModeConfig = require(Shared.Config.GameModeConfig)
local HelicopterModel = require(Shared.Models.HelicopterModel)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)
local UITheme = require(Shared.Config.UITheme)

local CutsceneTimeline = require(script.Parent.CutsceneTimeline)
local Covering = require(script.Parent.Parent.UI.Covering)
local UiMotion = require(script.Parent.Parent.UI.UiMotion)

local CUT = CampaignConfig.Cutscene
local DEBUG = CampaignConfig.Debug
local MODELS = CampaignConfig.Models
local COLOR = UITheme.Color
local FONT = UITheme.Font
local GA = Attributes.Game
local PA = Attributes.Player
local ROUND = Enums.RoundState
local FINALE = CampaignConfig.Finale

local SHOT = {}
for _, shot in CUT.Shots do
	SHOT[shot.name] = shot
end

local player = Players.LocalPlayer
local UP = Vector3.yAxis

local RENDER_NAME = "FL_Cutscene"
-- After Roblox's camera (Camera) and CameraController's offsets (Camera + 1).
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 2

--[[ The stand-in rotor: the generator's loop pitched down to a thump, until
     AudioConfig.Campaign.RotorLoop exists and is used instead. ]]
local STAND_IN_ROTOR_PITCH = 0.48
local STAND_IN_ROTOR_VOLUME = 0.9

local PILOT_TYPE_RATE = 42 -- characters a second
local BEAM_COLOR = Color3.fromRGB(235, 242, 255)
local DUST_COLOR = Color3.fromRGB(150, 138, 120)

local CutsceneController = {}

local trove = Trove.new()
local run = nil -- the live cutscene, or nil
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] then
		return
	end
	warned[key] = true
	warn("[CutsceneController] " .. message)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function handheld(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function flat(v: Vector3): Vector3
	local h = Vector3.new(v.X, 0, v.Z)
	if h.Magnitude < 1e-4 then
		return -Vector3.zAxis
	end
	return h.Unit
end

local function foldName(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

--[[ A child (or, failing that, a descendant) whose name matches, forgivingly:
     a model made by hand calls things "main rotor", "MainRotor" or "Main_Rotor". ]]
local function findNamed(root: Instance, name: string): Instance?
	local wanted = foldName(name)
	for _, child in root:GetChildren() do
		if foldName(child.Name) == wanted then
			return child
		end
	end
	for _, descendant in root:GetDescendants() do
		if foldName(descendant.Name) == wanted then
			return descendant
		end
	end
	return nil
end

local function callController(name: string, method: string, ...)
	local controller = Registry.find(name)
	if controller and typeof(controller[method]) == "function" then
		local ok, err = pcall(controller[method], controller, ...)
		if not ok then
			warnOnce(name .. method, name .. ":" .. method .. " failed: " .. tostring(err))
		end
	end
end

-- ── the helicopter ──────────────────────────────────────────────────────────

local function suppliedHelicopter(): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and findNamed(assets, MODELS.Category)
	local found = folder and findNamed(folder, MODELS.Helicopter)
	if found and found:IsA("Model") then
		return found
	end
	return nil
end

--[[ A copy to fly: the player's model if there is one, else the built-in.
     Scripts are destroyed (a free model's Script, or a RunContext = Client
     one, would otherwise run on this machine), everything is anchored and
     made ghostly, and a model far off the built-in's size is scaled to it. ]]
local function buildHelicopter(): Model
	local supplied = suppliedHelicopter()
	local model: Model
	if supplied then
		model = supplied:Clone()
	else
		model = HelicopterModel.build()
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	if not model.PrimaryPart then
		local base = findNamed(model, "Base")
		if base and base:IsA("BasePart") then
			model.PrimaryPart = base
		else
			local largest, volume = nil, -1
			for _, descendant in model:GetDescendants() do
				if descendant:IsA("BasePart") then
					local v = descendant.Size.X * descendant.Size.Y * descendant.Size.Z
					if v > volume then
						largest, volume = descendant, v
					end
				end
			end
			model.PrimaryPart = largest
		end
	end
	if supplied then
		local size = model:GetExtentsSize()
		local longest = math.max(size.X, size.Y, size.Z)
		if longest > 0 and (longest < 20 or longest > 90) then
			pcall(function()
				model:ScaleTo(46 / longest)
			end)
		end
	end
	model.Name = "FL_CutsceneHelicopter"
	return model
end

--[[ The named parts the cutscene drives, each optional: a model missing one
     simply goes without what it does. Offsets are taken relative to the
     model's pivot at rest, so every frame can place them absolutely. ]]
local function resolveParts(model: Model)
	local pivot = model:GetPivot()
	local parts = {}
	local function offset(instance: Instance?): CFrame?
		if not instance then
			return nil
		end
		if instance:IsA("Model") then
			return pivot:ToObjectSpace(instance:GetPivot())
		elseif instance:IsA("BasePart") then
			return pivot:ToObjectSpace(instance.CFrame)
		end
		return nil
	end
	parts.mainRotor = findNamed(model, "Main Rotor")
	parts.mainRest = offset(parts.mainRotor)
	parts.tailRotor = findNamed(model, "Tail Rotor")
	parts.tailRest = offset(parts.tailRotor)
	local lens = findNamed(model, "Searchlight")
	parts.lens = if lens and lens:IsA("BasePart") then lens else nil
	local housing = findNamed(model, "Searchlight Housing")
	parts.housing = if housing and housing:IsA("BasePart") then housing else nil
	if parts.lens then
		parts.lensRest = offset(parts.lens)
		parts.lensMaterial = parts.lens.Material
		if parts.housing then
			parts.housingRest = offset(parts.housing)
			parts.lensOnHousing = parts.housing.CFrame:ToObjectSpace(parts.lens.CFrame)
		end
		parts.spot = parts.lens:FindFirstChildWhichIsA("SpotLight")
	end
	local door = findNamed(model, "Door")
	parts.doorRest = if door and door:IsA("BasePart") then pivot:PointToObjectSpace(door.Position) else nil
	local cabin = findNamed(model, "Cabin")
	if cabin and cabin:IsA("BasePart") then
		parts.cabinRest = pivot:ToObjectSpace(cabin.CFrame)
		parts.cabinSize = cabin.Size
	end
	--[[ Where the people boarding sit: "Seat 1", "Seat 2" and on, each a part
	     whose top is the seat and whose front is the way the sitter faces; 1
	     and 2 are in the open door. A model with none marked gets two on the
	     floor of its Cabin's door side (-X), and one with no Cabin, none. ]]
	parts.seats = {}
	for number = 1, CUT.PassengerCap do
		local seat = findNamed(model, "Seat " .. number)
		if not (seat and seat:IsA("BasePart")) then
			break
		end
		parts.seats[number] = pivot:ToObjectSpace(seat.CFrame * CFrame.new(0, seat.Size.Y / 2, 0))
	end
	if #parts.seats == 0 and parts.cabinRest then
		local size = parts.cabinSize
		local floor = parts.cabinRest * CFrame.new(0, -size.Y / 2, 0)
		local doorZ = 0
		if parts.doorRest then
			local limit = math.max(size.Z / 2 - 1.2, 0)
			doorZ = math.clamp(floor:PointToObjectSpace(parts.doorRest).Z, -limit, limit)
		end
		for _, offset in { -1.15, 1.15 } do
			table.insert(
				parts.seats,
				floor * CFrame.new(-size.X / 2 + 0.55, 0, doorZ + offset) * CFrame.Angles(0, math.rad(90), 0)
			)
		end
	end
	local blur = findNamed(model, "Rotor Blur")
	parts.blur = if blur and blur:IsA("BasePart") then blur else nil
	local anti = findNamed(model, "Anti-Collision Light")
	if anti and anti:IsA("BasePart") then
		parts.anti = anti
		parts.antiLight = anti:FindFirstChildWhichIsA("Light")
	end
	parts.base = model.PrimaryPart
	-- What the camera follows: the middle of the airframe, not its pivot on
	-- the ground under the skids.
	local box = model:GetBoundingBox()
	parts.centre = pivot:PointToObjectSpace(box.Position)
	return parts
end

local function rotorSoundDefinition(): (any, number, number)
	local campaign = AudioConfig.Campaign
	local definition = campaign and campaign.RotorLoop
	if definition and AudioConfig.isConfigured(definition) then
		return definition, 1, 1
	end
	return AudioConfig.Generator.Run, STAND_IN_ROTOR_PITCH, STAND_IN_ROTOR_VOLUME
end

-- ── the landing zone, for the preview ───────────────────────────────────────

local function rayParams(extra: { Instance }?): RaycastParams
	local ignore = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	local camera = Workspace.CurrentCamera
	if camera then
		table.insert(ignore, camera)
	end
	for _, instance in extra or {} do
		table.insert(ignore, instance)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	return params
end

local function groundAt(position: Vector3, params: RaycastParams): Vector3?
	local hit = Workspace:Raycast(position + UP * 60, -UP * 160, params)
	return hit and hit.Position or nil
end

--[[ How open the sky is along `direction` from `lz`: a few rays out to where
     the approach starts, 0 (walled in) to 1 (clear). ]]
local function openness(lz: Vector3, direction: Vector3, params: RaycastParams): number
	local clear = 0
	local samples = { { 30, 260, CUT.ApproachHeight * 0.9 }, { 20, 160, 60 }, { 12, 90, 30 } }
	for _, sample in samples do
		local from = lz + UP * sample[1]
		local to = lz + direction * sample[2] + UP * sample[3]
		if not Workspace:Raycast(from, to - from, params) then
			clear += 1
		end
	end
	return clear / #samples
end

--[[ A place near `origin` a helicopter could set down: flat, with room for the
     rotor and sky overhead, preferring in front of the player. Never fails:
     the least bad candidate wins, and uneven ground is hovered over. ]]
local function pickLanding(origin: Vector3, forward: Vector3)
	local params = rayParams()
	local best, bestScore, bestHover = nil, -math.huge, 0
	for _, distance in { 32, 40, 26, 48 } do
		for step = 0, 11 do
			local direction = (CFrame.Angles(0, math.rad(step * 30), 0) * forward).Unit
			local ground = groundAt(origin + direction * distance, params)
			if ground and math.abs(ground.Y - origin.Y) < 14 then
				local deviation = 0
				for k = 0, 5 do
					local around = ground + (CFrame.Angles(0, math.rad(k * 60), 0) * Vector3.xAxis) * 6
					local sample = groundAt(around, params)
					deviation = math.max(deviation, if sample then math.abs(sample.Y - ground.Y) else 8)
				end
				local overhead = Workspace:Raycast(ground + UP * 3, UP * 60, params) == nil
				local rotorClear = 0
				for k = 0, 7 do
					local out = (CFrame.Angles(0, math.rad(k * 45), 0) * Vector3.xAxis) * 21
					if not Workspace:Raycast(ground + UP * 14, out, params) then
						rotorClear += 1
					end
				end
				local front = math.cos(math.rad(step * 30))
				local score = rotorClear * 3 + (if overhead then 8 else 0) - deviation * 2 + front * 1.5
				if score > bestScore then
					best, bestScore = ground, score
					bestHover = if deviation > 1.5 then math.min(deviation + 1.5, 6) else 0
				end
			end
		end
	end
	if not best then
		best = origin + forward * 32
		bestHover = 4
	end
	return best, bestHover
end

--[[ The whole frame for a preview: the landing zone, the door turned toward
     the player, the approach from the most open sky beyond the landing zone,
     and the way out along the next most open. ]]
local function previewFrame(root: BasePart, prefer: Vector3?)
	local camera = Workspace.CurrentCamera
	local forward = prefer or flat(if camera then camera.CFrame.LookVector else root.CFrame.LookVector)
	local board = root.Position - UP * 2.5
	local lz, hover = pickLanding(board, forward)
	local toTeam = flat(board - lz)
	-- The door is on the left: a nose along toTeam x up puts it facing the team.
	local facing = toTeam:Cross(UP).Unit

	local params = rayParams()
	local bestIn, bestInScore = -toTeam, -math.huge
	local bestOut, bestOutScore = toTeam:Cross(UP).Unit, -math.huge
	for step = 0, 7 do
		local direction = (CFrame.Angles(0, math.rad(step * 45), 0) * Vector3.xAxis).Unit
		local open = openness(lz, direction, params)
		local inScore = open * 4 + direction:Dot(-toTeam) * 1.5
		if inScore > bestInScore then
			bestIn, bestInScore = direction, inScore
		end
	end
	for step = 0, 7 do
		local direction = (CFrame.Angles(0, math.rad(step * 45), 0) * Vector3.xAxis).Unit
		local open = openness(lz, direction, params)
		local outScore = open * 4 + direction:Dot(-toTeam) * 0.8 - math.max(direction:Dot(bestIn), 0) * 3
		if outScore > bestOutScore then
			bestOut, bestOutScore = direction, outScore
		end
	end
	return {
		lz = lz,
		facing = facing,
		inbound = bestIn,
		outbound = bestOut,
		hover = hover,
		board = board,
		door = lz, -- replaced once the model is known
	}
end

-- ── the radio mast ──────────────────────────────────────────────────────────

--[[ Campaign tags each red light it lights on the mast (or the procedural
     one it puts up where a map has none), so a real round's cutscene climbs
     exactly the light everybody has been defending. ]]
local RED_LIGHT_TAG = "FL_CampaignRedLight"

--[[ "Red Beacon Light", "red beacon lights", "Red Beacon Light 3": the base
     name with one trailing "s" or a number, without case, spaces or
     punctuation, however the map's author typed it. ]]
local function isRedLightName(name: string): boolean
	local folded = foldName(name)
	local base = "redbeaconlight"
	if string.sub(folded, 1, #base) ~= base then
		return false
	end
	local rest = string.sub(folded, #base + 1)
	return rest == "" or rest == "s" or string.match(rest, "^%d+$") ~= nil
end

--[[ The map's Finale Beacon: the exact name first, then forgivingly. Never
     anything under the camera, where the cutscene keeps its own props. ]]
local function findFinaleBeacon(): Instance?
	local camera = Workspace.CurrentCamera
	local function usable(instance: Instance): boolean
		return (instance:IsA("Model") or instance:IsA("BasePart") or instance:IsA("Folder"))
			and not (camera ~= nil and instance:IsDescendantOf(camera))
	end
	local exact = Workspace:FindFirstChild(MODELS.FinaleBeacon, true)
	if exact and usable(exact) then
		return exact
	end
	local wanted = foldName(MODELS.FinaleBeacon)
	for _, descendant in Workspace:GetDescendants() do
		if foldName(descendant.Name) == wanted and usable(descendant) then
			return descendant
		end
	end
	return nil
end

local function partsOf(instance: Instance): { BasePart }
	local parts = {}
	if instance:IsA("BasePart") then
		table.insert(parts, instance)
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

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
	local parts = partsOf(instance)
	if #parts == 0 then
		return nil
	end
	local sum = Vector3.zero
	for _, part in parts do
		sum += part.Position
	end
	return sum / #parts
end

--[[ The red lights inside the mast, outermost only: a light built as a model
     of parts that are also called "Red Beacon Light" is one light. ]]
local function redLightsIn(root: Instance): { Instance }
	local lights = {}
	for _, descendant in root:GetDescendants() do
		if (descendant:IsA("Model") or descendant:IsA("BasePart")) and isRedLightName(descendant.Name) then
			local nested = false
			local parent = descendant.Parent
			while parent and parent ~= root do
				if isRedLightName(parent.Name) then
					nested = true
					break
				end
				parent = parent.Parent
			end
			if not nested then
				table.insert(lights, descendant)
			end
		end
	end
	return lights
end

local function prop(
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	ball: boolean?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = if ball then Enum.PartType.Ball else Enum.PartType.Block
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

--[[ For a preview on a map with no Finale Beacon yet: a banded mast with red
     lights near the landing zone, so the opening still has something to
     climb. Local to this screen, and gone with the cutscene. ]]
local function buildStandInMast(state, frame): (Model, { Instance })
	local height = CUT.StandInMastHeight
	local away = -flat(frame.board - frame.lz)
	local base = nil
	for _, angle in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
		local direction = CFrame.Angles(0, math.rad(angle), 0) * away
		local ground = groundAt(frame.lz + direction * CUT.StandInMastDistance, state.params)
		if
			ground
			and math.abs(ground.Y - frame.lz.Y) < 12
			and not Workspace:Raycast(ground + UP * 3, UP * (height + 4), state.params)
		then
			base = ground
			break
		end
	end
	base = base or (frame.lz + away * CUT.StandInMastDistance)

	local model = Instance.new("Model")
	model.Name = "FL_StandInMast"
	local white = Color3.fromRGB(226, 226, 222)
	local orange = Color3.fromRGB(214, 74, 40)
	local bands = math.max(math.floor(height / 10), 1)
	for band = 0, bands - 1 do
		local tall = height / bands
		prop(
			"Mast",
			Vector3.new(1.4, tall, 1.4),
			CFrame.new(base + UP * (tall * (band + 0.5))),
			if band % 2 == 0 then orange else white,
			Enum.Material.Metal
		).Parent =
			model
	end
	prop("Hut", Vector3.new(6, 5, 5), CFrame.new(base + UP * 2.5 - away * 4), white, Enum.Material.Concrete).Parent =
		model
	local lights = {}
	for _, fraction in { 0.5, 0.75 } do
		local light = prop(
			"Red Beacon Light",
			Vector3.new(1.4, 1.4, 1.4),
			CFrame.new(base + UP * (height * fraction) + away * 0.9),
			FINALE.RedColor,
			Enum.Material.Neon,
			true
		)
		light.Parent = model
		table.insert(lights, light)
	end
	local crown = prop(
		"Red Beacon Light",
		Vector3.new(1.8, 1.8, 1.8),
		CFrame.new(base + UP * (height + 0.9)),
		FINALE.RedColor,
		Enum.Material.Neon,
		true
	)
	crown.Parent = model
	table.insert(lights, crown)
	model.Parent = Workspace.CurrentCamera
	state.trove:add(model)
	return model, lights
end

--[[ The red lights blazing as they will once the mast is powered — red Neon,
     solid, one strong light each — for a preview, where nothing has powered
     them. Everything touched is written down first and put back by restore(). ]]
local function lightRedLights(state, lights: { Instance })
	state.redLights = {}
	for _, light in lights do
		local parts = partsOf(light)
		local largest, volume = nil, -1
		for _, part in parts do
			table.insert(state.redSaved, {
				part = part,
				material = part.Material,
				color = part.Color,
				transparency = part.Transparency,
			})
			part.Material = Enum.Material.Neon
			part.Color = FINALE.RedColor
			part.Transparency = 0
			local size = part.Size.X * part.Size.Y * part.Size.Z
			if size > volume then
				largest, volume = part, size
			end
		end
		if largest then
			local glow = Instance.new("PointLight")
			glow.Name = "FL_CutsceneRedLight"
			glow.Color = FINALE.RedColor
			glow.Range = FINALE.RedRange
			glow.Brightness = FINALE.RedBrightness
			glow.Shadows = false
			glow.Parent = largest
			state.trove:add(glow)
			table.insert(state.redLights, { parts = parts, glow = glow })
		end
	end
end

--[[ The aviation pulse Campaign gives a powered mast: about forty flashes a
     minute, never fully off, in step on every screen. Steady under Reduce
     Motion. ]]
local function pulseRedLights(state)
	if not state.redLights then
		return
	end
	local v = 1
	if not state.reduced then
		local phase = serverNow() % FINALE.PulsePeriod
		if phase >= FINALE.PulseOn then
			local fall = (phase - FINALE.PulseOn) / (FINALE.PulsePeriod - FINALE.PulseOn)
			v = FINALE.PulseFloor + (1 - FINALE.PulseFloor) * (1 - fall) ^ 2
		end
	end
	for _, light in state.redLights do
		light.glow.Brightness = FINALE.RedBrightness * v
		for _, part in light.parts do
			part.Transparency = (1 - v) * 0.6
		end
	end
end

--[[ Which way, and how far, to stand off the mast for the climb: away from
     where the helicopter will be (`ideal`), so its light and the helicopter
     line up, turned as little as it takes to keep the light in sight the whole
     way up — past guy wires, the hut and anything else — and stood further
     back only when no bearing is clear close in. `near`, `far` and `offset`
     are the distances the climb ends at, starts at, and sits to one side by;
     `params` lets the rays through the top light itself, never the rest of
     the mast. Returns the bearing and the scale on those distances. ]]
local function chooseBeaconView(
	top: Vector3,
	foot: Vector3,
	ideal: Vector3,
	near: number,
	far: number,
	offset: number,
	params: RaycastParams
): (Vector3, number)
	local height = top.Y - foot.Y
	for _, scale in { 1, 1.5, 2.2 } do
		for _, angle in { 0, 15, -15, 30, -30, 45, -45, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
			local view = (CFrame.Angles(0, math.rad(angle), 0) * ideal).Unit
			local side = view:Cross(UP)
			local clear = true
			for _, k in { 0, 0.2, 0.4, 0.6, 0.8, 1 } do
				local out = (far + (near - far) * k) * scale
				local spot = foot + view * out + side * (offset * scale) + UP * (4 + (height + 0.5 - 4) * k)
				local toward = spot - top
				if toward.Magnitude > 1 then
					local start = top + toward.Unit * 1.5
					if Workspace:Raycast(start, spot - start, params) then
						clear = false
						break
					end
				end
			end
			if clear then
				return view, scale
			end
		end
	end
	return ideal, 1
end

--[[ Fills in the frame's mast: where its top light is, the ground under it,
     and which way the camera stands off it. ]]
local function resolveBeacon(state, frame)
	local lights = {}
	for _, tagged in CollectionService:GetTagged(RED_LIGHT_TAG) do
		if tagged:IsDescendantOf(Workspace) then
			table.insert(lights, tagged)
		end
	end
	local beacon = nil
	local light = false -- whether this cutscene lights them (a preview) or Campaign already has
	if #lights == 0 then
		beacon = findFinaleBeacon()
		if beacon then
			lights = redLightsIn(beacon)
			light = state.preview
			if #lights == 0 and state.preview then
				-- A mast with no red light named: one where Campaign would put its own.
				local ok, box, size = pcall(function()
					if beacon:IsA("Model") then
						return beacon:GetBoundingBox()
					end
					local part = beacon :: BasePart
					return part.CFrame, part.Size
				end)
				if ok and box then
					local ball = prop(
						"Red Beacon Light",
						Vector3.one * FINALE.ProceduralRedSize,
						CFrame.new(box.Position + UP * (size.Y / 2 + FINALE.ProceduralRedLift)),
						FINALE.RedColor,
						Enum.Material.Neon,
						true
					)
					ball.Parent = Workspace.CurrentCamera
					state.trove:add(ball)
					lights = { ball }
				end
			end
		elseif state.preview then
			beacon, lights = buildStandInMast(state, frame)
			light = true
			state.standInMast = true
		end
	end

	local top, highest, topLight = nil, -math.huge, nil
	for _, each in lights do
		local centre = centreOf(each)
		if centre and centre.Y > highest then
			top, highest, topLight = centre, centre.Y, each
		end
	end
	if not top then
		-- Nothing at all to climb: a point high over the landing zone keeps
		-- every shot framed on something.
		top = frame.lz - flat(frame.board - frame.lz) * CUT.StandInMastDistance + UP * CUT.StandInMastHeight
	end
	local exclude = { state.model }
	if beacon then
		table.insert(exclude, beacon)
	end
	local below = Workspace:Raycast(top - UP, -UP * 2000, rayParams(exclude))
	frame.beacon = top
	frame.beaconFoot =
		Vector3.new(top.X, if below then below.Position.Y else top.Y - CUT.StandInMastHeight, top.Z)
	--[[ The camera stands off a tall mast further than a short one, so a
	     lattice tower is framed whole and its climb is not a blur: the
	     distances grow with its height from the config's minimums. ]]
	local height = math.max(top.Y - frame.beaconFoot.Y, 8)
	local near = math.clamp(height * 0.18, CUT.BeaconStandIn, 50)
	local far = near + math.clamp(height * 0.12, CUT.BeaconStandOff - CUT.BeaconStandIn, 40)
	local offset = CUT.BeaconOffset * near / CUT.BeaconStandIn
	local sighting = SHOT.Sighting
	local heliMid = CutsceneTimeline.helicopter((sighting.from + sighting.to) / 2, frame).Position
	local view, scale = chooseBeaconView(
		top,
		frame.beaconFoot,
		flat(top - heliMid),
		near,
		far,
		offset,
		rayParams({ state.model, topLight })
	)
	frame.beaconView = view
	frame.beaconIn = near * scale
	frame.beaconOut = far * scale
	frame.beaconOffset = offset * scale
	--[[ The camera's own checks look straight through the mast: a guy wire
	     between the landing zone and a shot is no reason to drop the camera
	     onto the wire. Walls and buildings still count. ]]
	state.cameraParams = rayParams(if beacon then { state.model, beacon } else { state.model })
	if light then
		lightRedLights(state, lights)
	end
end

--[[ The ground at the foot of the radio mast: straight down from its top red
     light (the mast's own parts let the ray through), or from the middle of
     the whole model when it has no red light named. ]]
local function mastFoot(beacon: Instance): Vector3?
	local top, highest = nil, -math.huge
	for _, light in redLightsIn(beacon) do
		local centre = centreOf(light)
		if centre and centre.Y > highest then
			top, highest = centre, centre.Y
		end
	end
	top = top or centreOf(beacon)
	if not top then
		return nil
	end
	local below = Workspace:Raycast(top - UP, -UP * 2000, rayParams({ beacon }))
	return if below then below.Position else nil
end

--[[
	For the preview: puts you about ten studs from the radio mast's foot, on
	open level ground and facing it, as the team stands at the real finale, so
	the climb up the mast, the landing and the boarding all happen together.

	The spot has to be ground level with the foot (not the hut's roof), clear
	of everything for a body's height (not inside the hut, not in a guy wire),
	and is searched from the side you are already on outward, nearest first.
	Your own character is yours to move, so this replicates like walking
	there would. Returns false, and leaves you where you were, when there is
	no room near it at all.
]]
local function standNearMast(character: Model, beacon: Instance): (boolean, Vector3?)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return false, nil
	end
	local foot = mastFoot(beacon)
	if not foot then
		return false, nil
	end
	local rays = rayParams()
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = rays.FilterDescendantsInstances
	local rig = AnimationConfig.rigOf(character)
	local height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2
	local from = flat(root.Position - foot)
	for _, level in { 2.5, 7 } do
		for _, distance in { 10, 13, 16, 20 } do
			for _, angle in { 0, 30, -30, 60, -60, 90, -90, 120, -120, 150, -150, 180 } do
				local spot = foot + (CFrame.Angles(0, math.rad(angle), 0) * from) * distance
				local hit = Workspace:Raycast(spot + UP * 14, -UP * 40, rays)
				if
					hit
					and hit.Normal.Y > 0.7
					and math.abs(hit.Position.Y - foot.Y) < level
					-- Ground, not the mast's own hut roof or guy-wire anchors.
					and hit.Instance ~= beacon
					and not hit.Instance:IsDescendantOf(beacon)
				then
					local stand = hit.Position
					local room = Workspace:GetPartBoundsInBox(
						CFrame.new(stand + UP * 3.3),
						Vector3.new(3, 5.2, 3),
						overlap
					)
					if #room == 0 then
						local at = stand + UP * height
						character:PivotTo(CFrame.lookAt(at, at + flat(foot - stand)))
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
						return true, foot
					end
				end
			end
		end
	end
	return false, foot
end

-- ── the screen ──────────────────────────────────────────────────────────────

local function buildScreen(preview: boolean, standInMast: boolean?)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FL_Cutscene"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = UITheme.DisplayOrder.Overlay + 2
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local function bar(name: string, anchorY: number): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.new(0, 0, 0)
		frame.AnchorPoint = Vector2.new(0, anchorY)
		frame.Position = UDim2.fromScale(0, anchorY)
		frame.Size = UDim2.fromScale(1, 0)
		frame.ZIndex = 2
		frame.Parent = gui
		return frame
	end
	local top = bar("Top", 0)
	local bottom = bar("Bottom", 1)

	local line = Instance.new("TextLabel")
	line.Name = "Line"
	line.BackgroundTransparency = 1
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.5)
	line.Size = UDim2.fromScale(0.86, 0.46)
	line.Font = FONT.Heading
	line.TextScaled = true
	line.RichText = true
	line.TextColor3 = COLOR.TextPrimary
	line.Text = ""
	line.ZIndex = 3
	line.Parent = bottom
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 30
	limit.MinTextSize = 12
	limit.Parent = line

	local caption = nil
	if preview then
		caption = Instance.new("TextLabel")
		caption.Name = "Preview"
		caption.BackgroundTransparency = 1
		caption.AnchorPoint = Vector2.new(0.5, 0.5)
		caption.Position = UDim2.fromScale(0.5, 0.5)
		caption.Size = UDim2.fromScale(0.9, 0.34)
		caption.Font = FONT.Body
		caption.TextScaled = true
		caption.TextColor3 = COLOR.TextDim
		caption.Text = string.format(
			"CUTSCENE PREVIEW  ·  %s REPLAYS  ·  OFF IN CampaignConfig.Debug.PreviewCutscene%s",
			DEBUG.PreviewReplayKey.Name,
			if standInMast then "  ·  NO FINALE BEACON IN THIS MAP: A STAND-IN MAST" else ""
		)
		caption.ZIndex = 3
		caption.Parent = top
		local small = Instance.new("UITextSizeConstraint")
		small.MaxTextSize = 15
		small.MinTextSize = 9
		small.Parent = caption
	end

	local black = Instance.new("Frame")
	black.Name = "Black"
	black.BorderSizePixel = 0
	black.BackgroundColor3 = Color3.new(0, 0, 0)
	black.BackgroundTransparency = 0
	black.Size = UDim2.fromScale(1, 1)
	black.ZIndex = 10
	black.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, top = top, bottom = bottom, line = line, caption = caption, black = black }
end

--[[ Every other ScreenGui on this player's screen goes for the length of the
     cutscene: the orders card, the objective counters, the event banner, the
     hotbar and whatever is added later, not only the pieces that answer the
     overlay's cinematic switch. Only the ones that were showing are put back,
     and each is held down every frame in case its owner re-enables it. ]]
local function hideOtherScreens(state)
	state.hiddenScreens = {}
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end
	for _, child in playerGui:GetChildren() do
		if child:IsA("ScreenGui") and child.Enabled and child.Name ~= "FL_Cutscene" then
			child.Enabled = false
			state.hiddenScreens[child] = true
		end
	end
end

local function holdScreensDown(state)
	for screen in state.hiddenScreens do
		if screen.Enabled then
			screen.Enabled = false
		end
	end
end

-- ── boarding ────────────────────────────────────────────────────────────────

--[[ Roblox's own Animate clips, for a character whose Animate script has none
     to lend. A stand-in never runs Animate (every script is stripped from it),
     so it borrows the clips by id: the character's own where it has them,
     these where it does not. ]]
local DEFAULT_CLIPS = table.freeze({
	R15 = table.freeze({ run = 913376220, walk = 913402848, jump = 507765000, sit = 2506281703 }),
	R6 = table.freeze({ run = 180426354, walk = 180426354, jump = 125750702, sit = 178130996 }),
})
--[[ The Animation each Animate role keeps its clip under. ]]
local CLIP_CHILD = table.freeze({ run = "RunAnim", walk = "WalkAnim", jump = "JumpAnim", sit = "SitAnim" })
--[[ CarryVisualService's hands mount. A stand-in carrying something holds it
     up the way the real character does, rather than swinging it at its side. ]]
local HANDS_MOUNT = "FL_CarriedHands"
--[[ The speed, studs a second, the run and walk clips are played at 1x for, so
     a stand-in's legs keep pace with how fast it is actually moving. ]]
local CLIP_PACE = 16

local function smoothstep(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

local function turnToward(current: number, goal: number, dt: number, seconds: number): number
	local delta = (goal - current + math.pi) % (2 * math.pi) - math.pi
	return current + delta * (1 - math.exp(-dt / seconds))
end

--[[ The floor under a stand-in on the move: a short ray from just above where
     it is, so a roof or a walkway overhead is not taken for the ground. ]]
local function floorAt(position: Vector3, params: RaycastParams): number?
	local hit = Workspace:Raycast(position + UP * 2, -UP * 12, params)
	return if hit then hit.Position.Y else nil
end

--[[ What a copy keeps none of: anything that runs, sounds, glows, labels or
     pushes. ]]
local function strippedFromStandIn(instance: Instance): boolean
	return instance:IsA("LuaSourceContainer")
		or instance:IsA("Sound")
		or instance:IsA("Light")
		or instance:IsA("ParticleEmitter")
		or instance:IsA("Trail")
		or instance:IsA("Beam")
		or instance:IsA("Fire")
		or instance:IsA("Smoke")
		or instance:IsA("Sparkles")
		or instance:IsA("Highlight")
		or instance:IsA("ForceField")
		or instance:IsA("BillboardGui")
		or instance:IsA("SurfaceGui")
		or instance:IsA("ProximityPrompt")
		or instance:IsA("ClickDetector")
		or instance:IsA("BodyMover")
end

local function fadeStandIn(standIn, alpha: number)
	for _, visual in standIn.visuals do
		if visual.Parent then
			visual.LocalTransparencyModifier = alpha
		end
	end
end

--[[ The clips a stand-in borrows from `character`'s own Animate script, by
     role, with Roblox's defaults for the rig where it has none. ]]
local function clipsOf(character: Model): { [string]: any }
	local rig = AnimationConfig.rigOf(character)
	local defaults = DEFAULT_CLIPS[rig] or DEFAULT_CLIPS.R15
	local animate = character:FindFirstChild("Animate")
	local clips = {}
	for role, child in CLIP_CHILD do
		local holder = animate and animate:FindFirstChild(role)
		local animation = holder
			and (holder:FindFirstChild(child) or holder:FindFirstChildWhichIsA("Animation"))
		clips[role] = if animation
				and animation:IsA("Animation")
				and animation.AnimationId ~= ""
			then animation.AnimationId
			else defaults[role]
	end
	return clips
end

--[[ A straight copy of `character`. A player's character is built
     non-archivable, and Clone() silently leaves out whatever is — a missing
     root or Humanoid is a copy that cannot stand — so the model AND
     everything in it is made archivable for the moment of the copy, and put
     back straight after. ]]
local function copyCharacter(character: Model): (Model?, string?)
	local changed = {}
	local function allow(instance: Instance)
		-- Guarded one by one: an engine-owned object inside a character may
		-- refuse, and one refusal must not lose the whole copy.
		if not instance.Archivable and pcall(function()
			instance.Archivable = true
		end) then
			table.insert(changed, instance)
		end
	end
	allow(character)
	for _, descendant in character:GetDescendants() do
		allow(descendant)
	end
	local ok, copy = pcall(character.Clone, character)
	for _, instance in changed do
		pcall(function()
			instance.Archivable = false
		end)
	end
	if not ok then
		return nil, "Clone failed: " .. tostring(copy)
	end
	if not copy then
		return nil, "Clone returned nothing"
	end
	return copy, nil
end

--[[ A fresh body built from `character`'s avatar description: the second way,
     for a character that would not copy. Yields while the avatar loads. ]]
local function bodyFromDescription(character: Model): (Model?, string?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil, "no Humanoid to read an avatar from"
	end
	local okDescription, description = pcall(humanoid.GetAppliedDescription, humanoid)
	if not okDescription or not description then
		return nil, "GetAppliedDescription: " .. tostring(description)
	end
	local okBody, body = pcall(function()
		return Players:CreateHumanoidModelFromDescription(description, humanoid.RigType)
	end)
	if not okBody or not body then
		return nil, "CreateHumanoidModelFromDescription: " .. tostring(body)
	end
	return body, nil
end

--[[
	Turns a copy of a boarder's character into their stand-in: scripts and
	effects stripped, root anchored so it goes exactly where it is put and
	nothing about it reaches the server, parked out of sight under the camera
	with its own clips loaded. It runs to the door, hops up onto the sill,
	steps to a seat and sits; the real character is never moved, only hidden
	while its stand-in is out, and handed back as it was.

	Nil and the reason when the copy is not a body that can stand (no root,
	no Humanoid, or in pieces), and the copy is destroyed.
]]
local function prepareStandIn(copy: Model, character: Model, camera: Camera)
	local root = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart")) then
		copy:Destroy()
		return nil, "the copy has no HumanoidRootPart"
	end
	if not humanoid then
		copy:Destroy()
		return nil, "the copy has no Humanoid"
	end
	local joints = 0
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("Motor6D") and descendant.Enabled and descendant.Part0 and descendant.Part1 then
			joints += 1
		end
	end
	if joints < 4 then
		copy:Destroy()
		return nil, string.format("the copy has only %d working joints", joints)
	end
	local rig = AnimationConfig.rigOf(character)
	local clips = clipsOf(character)
	if copy:FindFirstChild(HANDS_MOUNT) then
		clips.hold = AnimationConfig.SurvivorHold[rig]
	end
	local realRoot = character:FindFirstChild("HumanoidRootPart")
	if realRoot and realRoot:IsA("BasePart") then
		pcall(copy.PivotTo, copy, realRoot.CFrame)
	end

	local visuals = {}
	for _, descendant in copy:GetDescendants() do
		if strippedFromStandIn(descendant) then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = descendant == root
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			descendant.LocalTransparencyModifier = 1
			table.insert(visuals, descendant)
		elseif descendant:IsA("Decal") then
			descendant.LocalTransparencyModifier = 1
			table.insert(visuals, descendant)
		end
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	pcall(function()
		humanoid.EvaluateStateMachine = false
	end)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	copy.Name = "FL_StandIn"
	-- Out of sight until its run starts, but in the world so its clips load now.
	copy.Parent = camera

	local tracks = {}
	local function load(role: string, looped: boolean, priority: string)
		local id = clips[role]
		local track = if id then AnimationCache.load(animator, id) else nil
		if track then
			track.Looped = looped
			pcall(function()
				track.Priority = (Enum.AnimationPriority :: any)[priority]
			end)
			tracks[role] = track
		end
	end
	load("run", true, "Movement")
	load("walk", true, "Movement")
	load("jump", false, "Action")
	load("sit", true, "Action")
	load("hold", true, "Action2")

	return {
		model = copy,
		root = root,
		clips = clips,
		tracks = tracks,
		visuals = visuals,
		pose = nil,
		-- The root's height above the floor standing, and above a seat sitting.
		height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2,
		seatHeight = root.Size.Y / 2 + 0.5,
	}
end

--[[ A stand-in for one boarder, the quick way: a copy of their character,
     made now. Nil and the reason when the character is not standing up (dead,
     or in pieces) or will not copy. ]]
local function makeStandIn(character: Model, camera: Camera)
	local realRoot = character:FindFirstChild("HumanoidRootPart")
	local realHumanoid = character:FindFirstChildOfClass("Humanoid")
	if not (realRoot and realRoot:IsA("BasePart") and realHumanoid) then
		return nil, "the character has no HumanoidRootPart or Humanoid"
	end
	if realHumanoid.Health <= 0 then
		return nil, "the character is dead"
	end
	local copy, reason = copyCharacter(character)
	if not copy then
		return nil, reason
	end
	return prepareStandIn(copy, character, camera)
end

--[[ Plays one clip, letting go of the last; the hold pose, if any, stays. ]]
local function setPose(standIn, role: string, speed: number?)
	local tracks = standIn.tracks
	local key = if tracks[role] then role elseif role == "walk" then "run" else role
	local track = tracks[key]
	if standIn.pose ~= key then
		for name, other in tracks do
			if name ~= key and name ~= "hold" and other.IsPlaying then
				other:Stop(0.15)
			end
		end
		if track then
			track:Play(0.15, 1, speed or 1)
		end
		standIn.pose = key
	elseif track and speed then
		track:AdjustSpeed(speed)
	end
end

local function setCharacterFade(state, character: Model, alpha: number)
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("BasePart") or descendant:IsA("Decal") then
			descendant.LocalTransparencyModifier = alpha
			state.touched[descendant] = true
		end
	end
end

--[[ Everything a boarder's stand-in will do, worked out once at the start so
     each frame only looks up where it is. `seat` is a seat's top relative to
     the helicopter's pivot, or nil when there is no seat left for them. ]]
local function planBoarder(state, boarder, standIn, seat: CFrame?)
	local parts = state.parts
	local frame = state.frame
	local door = CutsceneTimeline.doorGround(frame)
	local realRoot = boarder.model:FindFirstChild("HumanoidRootPart")
	local distance = 20
	if realRoot and realRoot:IsA("BasePart") then
		local away = realRoot.Position - door
		distance = math.min(Vector3.new(away.X, 0, away.Z).Magnitude, CUT.RunFromMax)
	end
	boarder.door = door
	boarder.runFrom, boarder.runTime = CutsceneTimeline.runPlan(distance, boarder.at)
	boarder.speed = distance / boarder.runTime
	-- Just inside the open door, standing on the cabin floor.
	local sill = (parts.doorRest or Vector3.new(-4, 0, 0)) + Vector3.new(1.6, 0.1, 0)
	boarder.sill = sill + UP * standIn.height
	if seat then
		local front = seat * CFrame.new(0, 0, -0.5)
		boarder.stand = Vector3.new(front.X, sill.Y + standIn.height, front.Z)
		boarder.sitAt = seat * CFrame.new(0, standIn.seatHeight, 0)
	else
		local middle = if parts.cabinRest then parts.cabinRest.Position else sill + Vector3.new(2, 0, 0)
		boarder.stand = Vector3.new(middle.X, sill.Y + standIn.height, middle.Z)
		boarder.sitAt = nil
	end
	local step = Vector3.new(boarder.stand.X - boarder.sill.X, 0, boarder.stand.Z - boarder.sill.Z).Magnitude
	boarder.hopEnd = boarder.at + CUT.HopSeconds
	boarder.stepEnd = boarder.hopEnd + math.max(step / CUT.StepSpeed, 0.15)
	boarder.sitEnd = boarder.stepEnd + CUT.SitSeconds
end

--[[
	The last resort, for your own avatar only: when it would not copy either
	way, your real character boards. It is yours to move, so it is anchored
	and walked the same path a stand-in is, playing its own clips at Action
	priority over the Animate script still running in it; restore() stops
	them, unanchors it and puts it back exactly where it stood.
]]
local function realStandIn(state, character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (root and root:IsA("BasePart") and humanoid and animator) then
		return nil
	end
	local rig = AnimationConfig.rigOf(character)
	local clips = clipsOf(character)
	local tracks = {}
	for role, looped in { run = true, walk = true, jump = false, sit = true } do
		local id = clips[role]
		local track = if id then AnimationCache.load(animator, id) else nil
		if track then
			track.Looped = looped
			pcall(function()
				track.Priority = Enum.AnimationPriority.Action
			end)
			tracks[role] = track
		end
	end
	state.realBoarder = {
		character = character,
		root = root,
		cframe = root.CFrame,
		anchored = root.Anchored,
		tracks = tracks,
	}
	return {
		model = character,
		root = root,
		clips = clips,
		tracks = tracks,
		visuals = {},
		pose = nil,
		real = true,
		height = if rig == "R6" then 2 + root.Size.Y / 2 else humanoid.HipHeight + root.Size.Y / 2,
		seatHeight = root.Size.Y / 2 + 0.5,
	}
end

--[[ Takes a made stand-in on for a boarder. ]]
local function adoptStandIn(state, boarder, standIn, seat: CFrame?)
	planBoarder(state, boarder, standIn, seat)
	state.trove:add(standIn.model)
	boarder.standIn = standIn
	local ids = {}
	for _, id in standIn.clips do
		table.insert(ids, id)
	end
	AnimationCache.preload(ids)
end

--[[ The second way, off the frame: a fresh body built from the boarder's
     avatar description, taken on if it is ready before their run starts. If
     neither way works, the output says why, in their name. ]]
local function standInLater(state, boarder, character: Model, camera: Camera, seat: CFrame?, first: string)
	local body, reason = bodyFromDescription(character)
	if state.done then
		if body then
			body:Destroy()
		end
		return
	end
	local standIn = nil
	if body then
		standIn, reason = prepareStandIn(body, character, camera)
	end
	local who = if boarder.player then boarder.player.Name else character.Name
	if not standIn and character == player.Character then
		-- Your own avatar is in the helicopter whatever happens: you board.
		standIn = realStandIn(state, character)
	end
	if not standIn then
		warnOnce(
			"standIn:" .. who,
			string.format(
				"%s's avatar could not be copied for the cutscene (%s; then %s), so they board out of sight",
				who,
				first,
				tostring(reason)
			)
		)
		return
	end
	planBoarder(state, boarder, standIn, seat)
	if serverNow() - state.startedAt >= boarder.runFrom - 0.1 then
		if not standIn.real then
			standIn.model:Destroy()
		end
		warnOnce(
			"standInLate:" .. who,
			string.format(
				"%s's avatar was ready too late for the cutscene (%s), so they board out of sight",
				who,
				first
			)
		)
		return
	end
	if not standIn.real then
		state.trove:add(standIn.model)
	end
	boarder.standIn = standIn
	local ids = {}
	for _, id in standIn.clips do
		table.insert(ids, id)
	end
	AnimationCache.preload(ids)
end

--[[ One stand-in, one frame: the run to the door in the world, then the hop,
     the step and the sit relative to the helicopter, so whoever is sat down
     rides out with it. ]]
local function driveStandIn(state, boarder, t: number, dt: number, cf: CFrame)
	local standIn = boarder.standIn
	local root = standIn.root
	if not boarder.started then
		boarder.started = true
		local realRoot = boarder.model:FindFirstChild("HumanoidRootPart")
		local from = if realRoot and realRoot:IsA("BasePart") then realRoot.Position else root.Position
		local away = Vector3.new(from.X - boarder.door.X, 0, from.Z - boarder.door.Z)
		if away.Magnitude > CUT.RunFromMax then
			from = boarder.door + away.Unit * CUT.RunFromMax + UP * (from.Y - boarder.door.Y)
		end
		local floor = floorAt(from, state.params)
		boarder.y = if floor then floor + standIn.height else from.Y
		boarder.from = Vector3.new(from.X, 0, from.Z)
		local look = if realRoot and realRoot:IsA("BasePart")
			then flat(realRoot.CFrame.LookVector)
			else flat(boarder.door - from)
		boarder.yaw = yawOf(look)
		fadeStandIn(standIn, 0)
		if standIn.real then
			root.Anchored = true
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if standIn.tracks.hold then
			standIn.tracks.hold:Play(0.1)
		end
	end

	if t < boarder.at then
		-- The run, along the ground, quickest in the middle.
		local u = math.clamp((t - boarder.runFrom) / boarder.runTime, 0, 1)
		local goal = Vector3.new(boarder.door.X, 0, boarder.door.Z)
		local spot = boarder.from:Lerp(goal, u * 0.7 + smoothstep(u) * 0.3)
		local floor = floorAt(Vector3.new(spot.X, boarder.y, spot.Z), state.params)
		if floor then
			boarder.y += (floor + standIn.height - boarder.y) * (1 - math.exp(-dt / 0.06))
		end
		local heading = goal - spot
		if heading.Magnitude > 0.2 then
			boarder.yaw = turnToward(boarder.yaw, yawOf(heading), dt, 0.08)
		end
		root.CFrame = CFrame.new(spot.X, boarder.y, spot.Z) * CFrame.Angles(0, boarder.yaw, 0)
		setPose(standIn, "run", math.clamp(boarder.speed / CLIP_PACE, 0.6, 1.6))
		return
	end

	local sill = cf * boarder.sill
	local stand = cf * boarder.stand
	if t < boarder.hopEnd then
		-- Up onto the sill.
		local u = (t - boarder.at) / CUT.HopSeconds
		local start = Vector3.new(boarder.door.X, boarder.y, boarder.door.Z)
		local spot = start:Lerp(sill, smoothstep(u)) + UP * (math.sin(math.pi * u) * 0.9)
		boarder.yaw = turnToward(boarder.yaw, yawOf(sill - start), dt, 0.06)
		root.CFrame = CFrame.new(spot) * CFrame.Angles(0, boarder.yaw, 0)
		setPose(standIn, "jump")
		return
	end
	if t < boarder.stepEnd then
		-- Across the cabin to the seat.
		local u = (t - boarder.hopEnd) / (boarder.stepEnd - boarder.hopEnd)
		local heading = stand - sill
		if Vector3.new(heading.X, 0, heading.Z).Magnitude > 0.3 then
			boarder.yaw = turnToward(boarder.yaw, yawOf(heading), dt, 0.06)
		end
		root.CFrame = CFrame.new(sill:Lerp(stand, smoothstep(u))) * CFrame.Angles(0, boarder.yaw, 0)
		setPose(standIn, "walk", CUT.StepSpeed / CLIP_PACE * 1.4)
		return
	end
	if boarder.sitAt then
		local seated = cf * boarder.sitAt
		if t < boarder.sitEnd then
			local u = (t - boarder.stepEnd) / CUT.SitSeconds
			local standing = CFrame.new(stand) * CFrame.Angles(0, boarder.yaw, 0)
			root.CFrame = standing:Lerp(seated, smoothstep(u))
		else
			root.CFrame = seated
		end
		setPose(standIn, "sit")
	else
		-- No seat left: on into the cabin and out of sight.
		root.CFrame = CFrame.new(stand) * CFrame.Angles(0, boarder.yaw, 0)
		fadeStandIn(standIn, math.clamp((t - boarder.stepEnd) / CUT.SitSeconds, 0, 1))
	end
end

-- ── one frame ───────────────────────────────────────────────────────────────

--[[ Part of the way from one direction to another, along the arc between. ]]
local function turnDirection(from: Vector3, to: Vector3, alpha: number): Vector3
	local cosine = math.clamp(from:Dot(to), -1, 1)
	local angle = math.acos(cosine)
	if angle < 1e-3 then
		return to
	end
	local sine = math.sin(angle)
	if sine < 1e-3 then
		local mixed = from:Lerp(to, alpha)
		return if mixed.Magnitude > 1e-3 then mixed.Unit else from
	end
	return (from * math.sin((1 - alpha) * angle) + to * math.sin(alpha * angle)) / sine
end

local function placeCamera(state, t: number, dt: number, heliPosition: Vector3)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local position, target, fov, tracks, moving =
		CutsceneTimeline.camera(t, state.frame, state.reduced, heliPosition)

	local shot = CutsceneTimeline.shotAt(t)
	if shot ~= state.shot or not state.look or not tracks then
		state.look = target
	else
		local alpha = 1 - math.exp(-dt / math.max(CUT.LookSmoothing, 1e-3))
		state.look = state.look:Lerp(target, alpha)
	end
	if shot ~= state.shot then
		state.shot = shot
		state.cameraPosition = nil
	end

	if moving then
		--[[ The climb up the mast moves every frame. Its path was checked for a
		     clear view of the light when the cutscene started (chooseBeaconView),
		     so only the ground is kept out of it here. ]]
		local below = Workspace:Raycast(position + UP * 8, -UP * 30, state.cameraParams or state.params)
		if below and position.Y < below.Position.Y + 2 then
			position = Vector3.new(position.X, below.Position.Y + 2, position.Z)
		end
	else
		--[[ Put once per shot — the tracking shots turn to follow, they never
		     move — where the shot wants it, unless something stands between
		     there and what it must see (CutsceneTimeline.cameraAnchor): then just
		     in front of that. Never under the ground. ]]
		if not state.cameraPosition then
			local anchor = CutsceneTimeline.cameraAnchor(t, state.frame)
			local away = position - anchor
			if away.Magnitude > 0.1 then
				local hit = Workspace:Raycast(anchor, away, state.cameraParams or state.params)
				if hit then
					position = hit.Position - away.Unit * 1
				end
			end
			local below = Workspace:Raycast(position + UP * 8, -UP * 30, state.cameraParams or state.params)
			if below and position.Y < below.Position.Y + 2 then
				position = Vector3.new(position.X, below.Position.Y + 2, position.Z)
			end
			state.cameraPosition = position
		end
		position = state.cameraPosition
	end

	local frame = CFrame.lookAt(position, state.look)
	if not state.reduced then
		local pitch, yaw = CutsceneTimeline.shake(t)
		if pitch ~= 0 or yaw ~= 0 then
			frame *= CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
		end
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = frame
	camera.FieldOfView = fov

	if state.dof then
		state.dof.FocusDistance = (state.look - position).Magnitude
	end
end

local function driveHelicopter(state, t: number, dt: number): CFrame
	local model = state.model
	local parts = state.parts
	local cf = CutsceneTimeline.helicopter(t, state.frame)

	if t >= CUT.Dip and model.Parent == nil then
		model.Parent = Workspace.CurrentCamera
	end
	model:PivotTo(cf)

	-- The rotors, each about its own pivot, placed absolutely every frame.
	state.mainAngle = (state.mainAngle + math.rad(CUT.RotorDegreesPerSecond) * dt) % (2 * math.pi)
	state.tailAngle = (state.tailAngle + math.rad(CUT.TailDegreesPerSecond) * dt) % (2 * math.pi)
	local function spin(instance, rest, angle)
		if not instance or not rest then
			return
		end
		local goal = cf * rest * CFrame.Angles(0, angle, 0)
		if instance:IsA("Model") then
			instance:PivotTo(goal)
		elseif instance:IsA("BasePart") then
			instance.CFrame = goal
		end
	end
	spin(parts.mainRotor, parts.mainRest, state.mainAngle)
	spin(parts.tailRotor, parts.tailRest, state.tailAngle)

	--[[ The searchlight: a landing light, forward and down, on the way in and
	     the way out; turned onto the team in between, hunting either side of
	     them until it holds. ]]
	local on, aim, sweep = CutsceneTimeline.searchlight(t)
	if parts.lens then
		local restLens = cf * parts.lensRest
		local restHousing = if parts.housing then cf * parts.housingRest else nil
		if aim > 0.001 then
			local mount = (restHousing or restLens).Position
			local rest = restLens.RightVector
			local toTeam = CFrame.Angles(0, math.rad(sweep), 0) * (state.frame.board + UP * 1.5 - mount)
			local direction = if toTeam.Magnitude > 0.01 then turnDirection(rest, toTeam.Unit, aim) else rest
			local aimed = CFrame.lookAt(mount, mount + direction) * CFrame.Angles(0, math.rad(90), 0)
			if parts.housing then
				parts.housing.CFrame = aimed
				parts.lens.CFrame = aimed * parts.lensOnHousing
			else
				parts.lens.CFrame = aimed
			end
			state.lightAimed = true
		elseif state.lightAimed then
			-- Back to where it was built.
			state.lightAimed = false
			if parts.housing and restHousing then
				parts.housing.CFrame = restHousing
			end
			parts.lens.CFrame = restLens
		end
		if on ~= state.lightOn then
			state.lightOn = on
			parts.lens.Material = if on then Enum.Material.Neon else parts.lensMaterial
			if parts.spot then
				parts.spot.Enabled = on
			end
			if state.beam then
				state.beam.Enabled = on
			end
		end
		if on and state.beam then
			local origin = parts.lens.Position
			local direction = parts.lens.CFrame.RightVector
			local hit = Workspace:Raycast(origin, direction * 140, state.params)
			state.beamEnd.Position = if hit then hit.Position else origin + direction * 140
		end
	end

	if parts.anti then
		local blink = CutsceneTimeline.antiCollision(t)
		if blink ~= state.antiOn then
			state.antiOn = blink
			parts.anti.Material = if blink then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if parts.antiLight then
				parts.antiLight.Enabled = blink
			end
		end
	end

	-- Dust off the ground while the blades are close to it: a haze round the
	-- team under the hover, thickening as it comes down.
	if state.dust then
		local height = cf.Position.Y - state.frame.lz.Y
		local near = t >= SHOT.Spotted.from and t < SHOT.DustOff.from + CUT.LiftSeconds + 0.5 and height < 32
		state.dust.Enabled = near
		if near then
			state.dust.Rate = 30 + (32 - height) * 4
		end
	end

	if state.sound then
		local fadeIn = math.clamp((t - CUT.Dip) / 1.6, 0, 1)
		local fadeOut = 1 - math.clamp((t - SHOT.Fade.from) / (SHOT.Fade.to - SHOT.Fade.from), 0, 1)
		state.sound.Volume = state.soundVolume * fadeIn * fadeOut
	end
	return cf
end

local function driveScreen(state, t: number)
	local screen = state.screen
	local black = CutsceneTimeline.black(t, state.reduced)
	screen.black.BackgroundTransparency = 1 - black
	local bars = CUT.Letterbox * math.clamp((t - 0.2) / 0.6, 0, 1)
	screen.top.Size = UDim2.fromScale(1, bars)
	screen.bottom.Size = UDim2.fromScale(1, bars)

	local text, elapsed = CutsceneTimeline.line(t)
	if text ~= state.lineText then
		state.lineText = text
		if text then
			screen.line.Text =
				string.format('<font color="#%s">PILOT</font>   %s', COLOR.Accent:ToHex(), text)
		else
			screen.line.Text = ""
		end
	end
	if text then
		UiMotion.typeOn(screen.line, elapsed, PILOT_TYPE_RATE)
	end
end

local function driveBoarding(state, t: number, dt: number, cf: CFrame)
	local character = player.Character
	for _, boarder in state.boarders do
		local real = boarder.model
		local present = real ~= nil and real.Parent ~= nil
		if boarder.standIn then
			if t < boarder.runFrom then
				--[[ Waiting, as themselves. Your own body is shown: the
				     first-person rule would hide it from a camera that is now
				     standing beside it. ]]
				if present and real == character then
					setCharacterFade(state, real, 0)
				end
			else
				if present then
					-- Hidden while its stand-in is out; shown when it IS the stand-in.
					setCharacterFade(state, real, if boarder.standIn.real then 0 else 1)
				end
				driveStandIn(state, boarder, t, dt, cf)
			end
		elseif present then
			-- No stand-in at all: they fade out where they stand.
			if t >= boarder.at then
				setCharacterFade(state, real, math.clamp((t - boarder.at) / CUT.BoardFade, 0, 1))
			elseif real == character then
				setCharacterFade(state, real, 0)
			end
		end
	end
end

-- ── giving everything back ──────────────────────────────────────────────────

local function restore(state)
	if state.done then
		return
	end
	state.done = true
	if run == state then
		run = nil
	end
	pcall(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
	state.trove:destroy()

	for instance in state.touched do
		if instance.Parent then
			instance.LocalTransparencyModifier = 0
		end
	end
	-- Your own character, if it boarded as itself: back where it stood.
	local boarded = state.realBoarder
	if boarded then
		for _, track in boarded.tracks do
			pcall(track.Stop, track, 0)
		end
		if boarded.root.Parent then
			boarded.root.Anchored = boarded.anchored
			pcall(boarded.character.PivotTo, boarded.character, boarded.cframe)
			boarded.root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	-- The mast's red lights, as the map had them (a preview lit them).
	for _, saved in state.redSaved do
		local part = saved.part
		if part.Parent then
			part.Material = saved.material
			part.Color = saved.color
			part.Transparency = saved.transparency
		end
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = state.savedFov or 70
	end

	for screen in state.hiddenScreens or {} do
		if screen.Parent then
			screen.Enabled = true
		end
	end

	callController("OverlayController", "setCutscene", false)
	callController("ViewmodelController", "setCinematic", false)
	callController("SpectateController", "setCinematic", false)
	if state.preview or Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) == ROUND.InProgress then
		callController("InputController", "setEnabled", true)
	end
	if state.controls then
		pcall(function()
			state.controls:Enable()
		end)
	end
	if state.onDone then
		task.spawn(state.onDone)
	end
end

-- ── starting one ────────────────────────────────────────────────────────────

--[[
	Plays the cutscene. Returns false if one is already running or cutscenes
	are switched off.

	spec = {
		startedAt: number,     -- Workspace:GetServerTimeNow() of t = 0, shared by every client
		frame: {               -- CutsceneTimeline.Frame, without `door` (worked out here)
			lz, facing, inbound, outbound: Vector3, hover: number, board: Vector3,
		},
		boarders: { { model: Model, player: Player? } }?,   -- in boarding order
		preview: boolean?,     -- this screen only; frees the player's controls after
		onDone: (() -> ())?,   -- after restore, however it ended
	}
]]
function CutsceneController:play(spec): boolean
	if run or not CUT.Enabled then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end

	local state = {
		trove = Trove.new(),
		touched = {},
		redSaved = {},
		boarders = {},
		startedAt = spec.startedAt or serverNow(),
		preview = spec.preview == true,
		onDone = spec.onDone,
		reduced = UiMotion.isReduced(),
		handheld = handheld(),
		mainAngle = 0,
		tailAngle = 0,
		savedFov = camera.FieldOfView,
	}
	run = state

	local ok, err = pcall(function()
		local model = buildHelicopter()
		state.model = model
		state.trove:add(model)
		state.parts = resolveParts(model)
		state.params = rayParams({ model })

		local frame = table.clone(spec.frame)
		local parked = CutsceneTimeline.parked(frame)
		frame.door = if state.parts.doorRest
			then parked:PointToWorldSpace(state.parts.doorRest)
			else parked.Position - parked.RightVector * 4
		state.frame = frame
		resolveBeacon(state, frame)

		if state.parts.blur then
			state.parts.blur.Transparency = CUT.BlurTransparency
		end
		if state.parts.spot and state.handheld then
			state.parts.spot.Shadows = false
		end

		-- The searchlight's shaft through the dark: a camera-facing beam from
		-- the lens to wherever it lands.
		if state.parts.lens then
			local start = Instance.new("Attachment")
			start.Name = "FL_BeamStart"
			start.Parent = state.parts.lens
			local anchor = Instance.new("Part")
			anchor.Name = "FL_BeamEnd"
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CanTouch = false
			anchor.Transparency = 1
			anchor.Size = Vector3.new(0.2, 0.2, 0.2)
			anchor.Parent = model
			local finish = Instance.new("Attachment")
			finish.Parent = anchor
			local beam = Instance.new("Beam")
			beam.Attachment0 = start
			beam.Attachment1 = finish
			beam.Color = ColorSequence.new(BEAM_COLOR)
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.55),
				NumberSequenceKeypoint.new(0.7, 0.85),
				NumberSequenceKeypoint.new(1, 1),
			})
			beam.Width0 = 0.9
			beam.Width1 = 11
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Enabled = false
			beam.Parent = model
			state.beam = beam
			state.beamEnd = anchor
		end

		-- Rotor wash: dust kicked off the ground round the landing zone.
		if not state.handheld then
			local pad = Instance.new("Part")
			pad.Name = "FL_RotorWash"
			pad.Anchored = true
			pad.CanCollide = false
			pad.CanQuery = false
			pad.CanTouch = false
			pad.Transparency = 1
			-- A flat block: the emitter's Cylinder shape stands on the part's Y,
			-- so this is a disc on the ground throwing dust outward.
			pad.Size = Vector3.new(22, 1, 22)
			pad.CFrame = CFrame.new(frame.lz + UP * 0.6)
			pad.Parent = Workspace.CurrentCamera
			state.trove:add(pad)
			local dust = Instance.new("ParticleEmitter")
			dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
			dust.Color = ColorSequence.new(DUST_COLOR)
			dust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.55),
				NumberSequenceKeypoint.new(1, 1),
			})
			dust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 3),
				NumberSequenceKeypoint.new(1, 13),
			})
			dust.Lifetime = NumberRange.new(1.2, 2.2)
			dust.Speed = NumberRange.new(16, 30)
			dust.Acceleration = UP * 4
			dust.Drag = 2
			dust.RotSpeed = NumberRange.new(-40, 40)
			dust.Rotation = NumberRange.new(0, 360)
			dust.Shape = Enum.ParticleEmitterShape.Cylinder
			dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			dust.Rate = 0
			dust.Enabled = false
			dust.Parent = pad
			state.dust = dust
		end

		-- The rotor, from the helicopter itself so it pans and fades with distance.
		local definition, pitch, volume = rotorSoundDefinition()
		local id = if definition then AudioConfig.pickId(definition) else ""
		if id ~= "" and state.parts.base then
			local sound = Instance.new("Sound")
			sound.Name = "FL_Rotor"
			sound.SoundId = id
			sound.Looped = true
			sound.PlaybackSpeed = pitch * ((definition.pitchMin or 1) + (definition.pitchMax or 1)) / 2
			sound.RollOffMode = Enum.RollOffMode.InverseTapered
			sound.RollOffMinDistance = 30
			sound.RollOffMaxDistance = 700
			sound.Volume = 0
			sound.Parent = state.parts.base
			state.sound = sound
			state.soundVolume = (definition.volume or 0.5) * volume
			sound:Play()
		end

		-- A touch of film: graded colour and, off handhelds, a shallow focus.
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "FL_CutsceneGrade"
		grade.Contrast = 0.1
		grade.Saturation = -0.12
		grade.TintColor = Color3.fromRGB(236, 240, 255)
		grade.Parent = camera
		state.trove:add(grade)
		if not state.handheld then
			local dof = Instance.new("DepthOfFieldEffect")
			dof.Name = "FL_CutsceneFocus"
			dof.FarIntensity = 0.3
			dof.NearIntensity = 0.15
			dof.InFocusRadius = 22
			dof.FocusDistance = 40
			dof.Parent = camera
			state.trove:add(dof)
			state.dof = dof
		end

		state.screen = buildScreen(state.preview, state.standInMast)
		state.trove:add(state.screen.gui)

		--[[ The people boarding: everybody else first and you last, so on your
		     screen yours is the one that climbs into the open door. Seats fill
		     inside first (3 onward) and the door (1 and 2) last. ]]
		local order, mine = {}, nil
		for _, entry in spec.boarders or {} do
			if entry.model then
				if entry.model == player.Character then
					mine = entry
				else
					table.insert(order, entry)
				end
			end
		end
		if mine then
			table.insert(order, mine)
		end
		local count = #order
		local seats = state.parts.seats
		local doorSeats = math.min(count, 2, #seats)
		for index, entry in order do
			local seat = if index > count - doorSeats
				then seats[index - (count - doorSeats)]
				else seats[2 + index]
			local boarder = {
				model = entry.model,
				player = entry.player,
				index = index,
				at = CutsceneTimeline.boardAt(index, count),
				seat = seat,
				seated = false,
			}
			if index <= CUT.PassengerCap then
				local made, standIn, reason = pcall(makeStandIn, entry.model, camera)
				if made and standIn then
					adoptStandIn(state, boarder, standIn, seat)
				else
					-- The second way, a body from their avatar, built off the frame.
					local why = tostring(if made then reason else standIn)
					task.spawn(standInLater, state, boarder, entry.model, camera, seat, why)
				end
			end
			table.insert(state.boarders, boarder)
		end
	end)
	if not ok then
		warnOnce("build", "the cutscene could not be built: " .. tostring(err))
		restore(state)
		return false
	end

	-- Take the screen.
	callController("OverlayController", "setCutscene", true)
	callController("ViewmodelController", "setCinematic", true)
	callController("SpectateController", "setCinematic", true)
	callController("InputController", "setEnabled", false)
	hideOtherScreens(state)
	if state.preview then
		pcall(function()
			local module = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5))
			state.controls = module:GetControls()
			state.controls:Disable()
		end)
	end
	camera.CameraType = Enum.CameraType.Scriptable

	-- Exit 2: the round ending, or the server going back to the lobby.
	state.trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), function()
		if Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) ~= ROUND.InProgress then
			restore(state)
		end
	end)

	local last = os.clock()
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		local t = serverNow() - state.startedAt
		-- Exit 1: the clock, whatever else happened.
		if t > CUT.Duration + CUT.ClientPad then
			restore(state)
			return
		end
		-- Exit 4: an error is reported once and ends the cutscene.
		local stepped, failure = pcall(function()
			local cf = driveHelicopter(state, math.max(t, 0), dt)
			placeCamera(state, math.max(t, 0), dt, cf:PointToWorldSpace(state.parts.centre))
			driveScreen(state, math.max(t, 0))
			driveBoarding(state, t, dt, cf)
			pulseRedLights(state)
			holdScreensDown(state)
		end)
		if not stepped then
			warnOnce("frame", "the cutscene stopped on an error: " .. tostring(failure))
			restore(state)
		end
	end)
	return true
end

function CutsceneController:isRunning(): boolean
	return run ~= nil
end

-- Exit 3.
function CutsceneController:stop()
	if run then
		restore(run)
	end
end

-- ── the preview ─────────────────────────────────────────────────────────────

local previewPending = false

--[[ Somebody on your side: everybody outside Versus; in Versus, whoever
     shares your role, by the server's own word for it. ]]
local function onYourSide(other: Player): boolean
	if Attributes.get(Workspace, GA.Mode, "") ~= GameModeConfig.Modes.Versus then
		return true
	end
	local theirs = other:GetAttribute(PA.VersusRole)
	return theirs == nil or theirs == player:GetAttribute(PA.VersusRole)
end

local function inRound(): boolean
	return Attributes.get(Workspace, GA.RoundState, ROUND.Lobby) == ROUND.InProgress
end

--[[ Waits for a body to stand on and for any screen over the round (the
     round-start loadout picker, say) to close, then plays it for this screen
     only, with the local player boarding and every other survivor in sight. ]]
local function previewWhenReady()
	if previewPending or run then
		return
	end
	previewPending = true
	task.spawn(function()
		local deadline = os.clock() + 25
		while os.clock() < deadline do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not inRound() then
				break
			end
			if root and not Covering.anyOpen(true) then
				--[[ The whole team boards, wherever they are on the map: a stand-in
				     starts no further than RunFromMax from the door, so a teammate
				     across the map runs in from the edge of the shot. ]]
				local boarders = { { model = character, player = player } }
				for _, other in Players:GetPlayers() do
					local body = other.Character
					local humanoid = body and body:FindFirstChildOfClass("Humanoid")
					if
						other ~= player
						and body
						and body:FindFirstChild("HumanoidRootPart")
						and humanoid
						and humanoid.Health > 0
						and onYourSide(other)
					then
						table.insert(boarders, { model = body, player = other })
					end
				end
				--[[ At the radio mast, as the team would be at the real finale: you
				     are moved about ten studs from its foot, and the landing zone
				     is picked on your far side from it, clear of its guy wires. ]]
				local prefer = nil
				local beacon = findFinaleBeacon()
				if beacon then
					local moved, foot = standNearMast(character, beacon)
					if moved and foot then
						prefer = flat(root.Position - foot)
					else
						warnOnce(
							"mastRoom",
							"no standing room was found near the Finale Beacon, so the preview plays where you are"
						)
					end
				end
				CutsceneController:play({
					startedAt = serverNow(),
					frame = previewFrame(root, prefer),
					boarders = boarders,
					preview = true,
				})
				break
			end
			task.wait(0.25)
		end
		previewPending = false
	end)
end

function CutsceneController:init() end

function CutsceneController:start()
	if not DEBUG.PreviewCutscene then
		return
	end
	local wasInRound = false
	local function onRoundState()
		local now = inRound()
		if now and not wasInRound then
			task.delay(1.5, previewWhenReady)
		end
		wasInRound = now
	end
	trove:connect(Workspace:GetAttributeChangedSignal(GA.RoundState), onRoundState)
	onRoundState()
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == DEBUG.PreviewReplayKey and inRound() then
			previewWhenReady()
		end
	end)
end

-- Exit 5.
function CutsceneController:destroy()
	self:stop()
	trove:destroy()
end

Registry.register("CutsceneController", CutsceneController)

return CutsceneController
