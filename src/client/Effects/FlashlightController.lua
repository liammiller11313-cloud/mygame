--!strict
--[[
	FlashlightController — the light this player actually sees by.

	AtmosphereService takes the map from a low orange sun to pitch dark across
	fifteen waves. CarryVisualService hangs a torch on every survivor's weapon so a
	teammate's beam sweeping a doorway is a real read from forty studs away. This
	file exists because of the one thing that cannot cover: a gun points where the
	ARM points, and a player aims with the CAMERA.

	So the local player gets a second light, from the eye, and their own gun's is
	suppressed for them alone — see ViewmodelController, which already walks the
	same models to hide the weapon itself. Everyone else's beam still comes off
	their gun, which is where they can see it.

	── WHY IT IS PARENTED TO THE CAMERA ─────────────────────────────────────────
	The same trick the viewmodel uses. A part parented to Workspace.CurrentCamera
	is not part of the world: it does not replicate, nothing can collide with it,
	and it survives the camera being replaced only if we re-parent — which is why
	the camera is re-checked every frame rather than cached.

	── OFF-AXIS ─────────────────────────────────────────────────────────────────
	GameConfig.Flashlight.ViewOffset moves the beam a hand's width right and down
	of the eye. That is not decoration: a beam projected from exactly the eye
	lights nothing the player can perceive as lit, because every surface it
	reaches is one they are looking at head-on, with no shading gradient anywhere
	in frame. Moving it off-axis puts the shape back.

	── WHEN IT IS OFF ───────────────────────────────────────────────────────────
	Dead and spectating. A free camera flying over the map trailing a spotlight
	is not a survivor with a torch, it is a bug — and a dead player lighting the
	room for the living would be one too.

	And for a cutscene, for the same reason: CutsceneController flies the camera
	round a radio mast and a helicopter, and this runs after it every frame, so
	the torch would ride the lens and light every shot. That is its own switch
	(setCinematic) rather than setEnabled, so a cutscene ending never switches
	back on a torch something else had turned off. OverlayController's
	cinematic switch pushes it, for a cutscene and for the end-of-round card
	alike, so the torch comes back only once neither has the screen.

	── RIGHT IN FRONT OF SOMETHING ─────────────────────────────────────────────
	A beam that shows the far end of a street burns out whatever is pale at arm's
	length: the paper you came to read, a white door, the money in the loot room.
	So it is turned down by what stands before it (GameConfig.Flashlight.Near),
	smoothly, and is all there again a room's length away.

	Walls and things only. A body never does it, for the same reason a downed
	survivor keeps the light: with a zombie in your face the dark round it is the
	last thing that should get darker.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Enums = require(Shared.Enums)
local GameConfig = require(Shared.Config.GameConfig)
local RaycastUtil = require(Shared.Util.RaycastUtil)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local STATE = Enums.SurvivorState
local TORCH = GameConfig.Flashlight

--[[ After the camera, so the beam is aimed at the CFrame that will actually be
     rendered this frame rather than at last frame's. One priority above the
     viewmodel would be pointless — neither reads the other — so it shares it. ]]
local RENDER_PRIORITY = Enum.RenderPriority.Camera.Value + 3
local RENDER_NAME = "FL_Flashlight"

--[[ States with no body to hold a torch. Dead and spectating only: a downed
     survivor still has a light in Left 4 Dead, and taking it away at exactly
     the moment they are on the floor in the dark waiting for help would be
     cruel in a way the game never intends to be. ]]
local DARK_STATES: { [string]: boolean } = {
	[STATE.Dead] = true,
	[STATE.Spectating] = true,
}

local FlashlightController = {}

local player = Players.LocalPlayer
local trove = Trove.new()

local host: BasePart? = nil
local light: SpotLight? = nil
local enabled = true
local cinematic = false

local NEAR = TORCH.Near
-- Where it looks for something close: how far to the side of the middle, and what that counts for.
local LOOKS = table.freeze({
	table.freeze({ aside = 0, counts = 0.5 }),
	table.freeze({ aside = -0.22, counts = 0.25 }),
	table.freeze({ aside = 0.22, counts = 0.25 }),
})
-- How often it looks and how often it asks who is there to be looked past, in seconds.
local LOOK_EVERY, WHO_EVERY = 0.1, 1

local rays = RaycastUtil.excluding({})
local lookAt, whoAt = 0, 0
-- How much of the beam there should be, and how much there is.
local wanted, given = 1, 1

local function build()
	local part = Instance.new("Part")
	part.Name = "FL_Torch"
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true

	local spot = Instance.new("SpotLight")
	spot.Name = "Beam"
	spot.Angle = TORCH.Angle
	spot.Brightness = TORCH.Brightness
	spot.Range = TORCH.Range
	spot.Color = TORCH.Color
	--[[ -Z, matching the part's own front. The part is posed straight from the
	     camera CFrame, whose LookVector is also -Z, so the beam and the view are
	     the same direction by construction rather than by a correction. ]]
	spot.Face = Enum.NormalId.Front
	spot.Shadows = false
	spot.Parent = part

	host = part
	light = spot
	trove:add(part)
end

local function survivorState(): string
	return Attributes.get(player, PA.State, STATE.Spectating)
end

-- Everybody with a body, alive or not, and the gun in front of the eye.
local function lookPast(camera: Camera)
	local list: { Instance } = { camera }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	for _, name in { "Infected", "FL_Gore" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(list, folder)
		end
	end
	rays.FilterDescendantsInstances = list
end

local function dim(camera: Camera, dt: number): number
	local now = os.clock()
	if now >= whoAt then
		whoAt = now + WHO_EVERY
		lookPast(camera)
	end
	if now >= lookAt then
		lookAt = now + LOOK_EVERY
		local eye = camera.CFrame
		local share = 0
		for _, look in LOOKS do
			local way = (eye.LookVector + eye.RightVector * look.aside).Unit
			-- Up to where the beam is all there anyway.
			local far = RaycastUtil.solidAhead(eye.Position, way, NEAR.Full, rays) or NEAR.Full
			share += look.counts * math.clamp((far - NEAR.From) / (NEAR.Full - NEAR.From), 0, 1)
		end
		wanted = NEAR.Least + (1 - NEAR.Least) * share
	end
	given += (wanted - given) * (1 - math.exp(-dt / NEAR.Ease))
	return given
end

local function update(dt: number)
	local part, spot = host, light
	if not part or not spot then
		return
	end

	local camera = Workspace.CurrentCamera
	if not camera or not enabled or cinematic or DARK_STATES[survivorState()] then
		spot.Enabled = false
		--[[ Unparented as well as switched off. A disabled light still costs the
		     renderer a light in its budget, and the whole point of the state
		     check is that this player is not using one. ]]
		part.Parent = nil
		return
	end

	--[[ Re-parented rather than cached: the camera is replaced on death, on
	     spectate and on rejoin, and a beam left in the old one is a beam that
	     never moves again. Checking a parent is cheaper than the connection that
	     would tell us it changed. ]]
	if part.Parent ~= camera then
		part.Parent = camera
	end
	spot.Enabled = true
	part.CFrame = camera.CFrame * TORCH.ViewOffset
	local bright = TORCH.Brightness * dim(camera, dt)
	if math.abs(spot.Brightness - bright) > 0.01 then
		spot.Brightness = bright
	end
end

--[[ Whether this player's own beam is drawn. Nothing calls it yet: the light is
     always on by design, and this is the switch a Witch mechanic or a graphics
     setting would reach for. See GameConfig.Flashlight's header. ]]
function FlashlightController:setEnabled(value: boolean)
	enabled = value ~= false
end

function FlashlightController:isEnabled(): boolean
	return enabled
end

--[[ Off while a cutscene or the end-of-round card has the screen, pushed by
     OverlayController's cinematic switch. See WHEN IT IS OFF. ]]
function FlashlightController:setCinematic(value: boolean)
	cinematic = value == true
end

function FlashlightController:init()
	if not TORCH.Enabled then
		return
	end
	build()
end

function FlashlightController:start()
	if not TORCH.Enabled then
		return
	end
	RunService:BindToRenderStep(RENDER_NAME, RENDER_PRIORITY, update)
	trove:add(function()
		RunService:UnbindFromRenderStep(RENDER_NAME)
	end)
end

function FlashlightController:destroy()
	trove:destroy()
	host = nil
	light = nil
end

Registry.register("FlashlightController", FlashlightController)

return FlashlightController
