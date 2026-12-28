--!strict
--[[
	WallyHands — what is seen and heard while Wally gets somebody up who is alone.

	A little walrus beside the one on the floor, his tune, and his warm light growing for as
	long as it takes. WallyService decides whether he comes and what it does; everything
	here is only to look at, belongs to nobody, and can be taken away at any moment.

	If he lies right there already, because whoever went down was carrying him, there is
	no second one: the light is his own.

	The light is a part of its own and not one on the survivor's body. A body can be
	taken away in the middle of it, and the light on Wally's carrier has the same name.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioConfig = require(Shared.Config.AudioConfig)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local WallyConfig = require(Shared.Config.WallyConfig)

local WallyHands = {}

-- How far beside the one on the floor he stands, and how near the real one makes a second one too many.
local BESIDE = 2.6
local NEAR = 9
-- His light over the ground, and what it grows from and to.
local OVER = 1.4
local RANGE = { 5, 17 }
local BRIGHTNESS = { 0.5, 2.6 }

export type Hands = {
	step: (share: number) -> (),
	stop: () -> (),
}

--[[ A likeness of him: nothing to take, to claw at or to stumble over. The pickup's tags and
     attributes go, because every one of them is a promise some other service would keep. ]]
local function likeness(ground: Vector3, facing: Vector3): Model?
	local factory: any = Registry.find("PlaceholderFactory")
	local ok, model = pcall(function()
		return factory and factory:buildLoosePickup(Enums.Slot.Throwable, Enums.Throwable.Wally)
	end)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		return nil
	end
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag)
	end
	for name in model:GetAttributes() do
		model:SetAttribute(name, nil)
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		elseif part:IsA("Light") then
			part:Destroy()
		end
	end
	model.Name = "WallyHelping"
	local _, size = model:GetBoundingBox()
	local at = ground + Vector3.new(0, size.Y * 0.5, 0)
	local toward = Vector3.new(facing.X, at.Y, facing.Z)
	model:PivotTo(if (toward - at).Magnitude > 0.1 then CFrame.lookAt(at, toward) else CFrame.new(at))
	model.Parent = Workspace
	return model
end

--[[
	He is there. `body` is where the survivor lies and `aside` which way his place is from
	there, `floor` finds the ground under a point, and `real` is where the round's own Wally
	stands just now, if he stands anywhere.
]]
function WallyHands.begin(body: Vector3, aside: Vector3, floor: (Vector3) -> Vector3?, real: Vector3?): Hands
	local here = real ~= nil and (real - body).Magnitude <= NEAR
	local flat = Vector3.new(aside.X, 0, aside.Z)
	local place = body + (if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis) * BESIDE
	-- Over an edge, or behind it: right where they are, then.
	local ground = floor(place)
	if not ground or math.abs(ground.Y - body.Y) > 5 then
		ground = floor(body) or body - Vector3.yAxis * 2.5
	end
	local spot = if here then real :: Vector3 else ground :: Vector3
	local model = if here then nil else likeness(spot, body)

	local lamp = Instance.new("Part")
	lamp.Name = "WallyHelpingLight"
	lamp.Size = Vector3.one * 0.2
	lamp.Anchored = true
	lamp.CanCollide = false
	lamp.CanTouch = false
	lamp.CanQuery = false
	lamp.CastShadow = false
	lamp.Transparency = 1
	lamp.Position = spot + Vector3.yAxis * OVER
	local light = Instance.new("PointLight")
	light.Color = WallyConfig.GlowColor
	light.Range = RANGE[1]
	light.Brightness = BRIGHTNESS[1]
	light.Shadows = false
	light.Parent = lamp
	lamp.Parent = Workspace

	local audio: any = Registry.find("AudioService")
	if audio then
		local tune = AudioConfig.Wally.MusicBox
		pcall(function()
			audio:playOn(if AudioConfig.isConfigured(tune) then tune else AudioConfig.Wally.Chime, lamp)
		end)
	end

	return {
		step = function(share: number)
			-- In steps, because every one of them goes to every screen.
			local grown = math.floor(math.clamp(share, 0, 1) * 25 + 0.5) / 25
			local range = RANGE[1] + (RANGE[2] - RANGE[1]) * grown
			if light.Range ~= range then
				light.Range = range
				light.Brightness = BRIGHTNESS[1] + (BRIGHTNESS[2] - BRIGHTNESS[1]) * grown
			end
		end,
		stop = function()
			lamp:Destroy()
			if model then
				model:Destroy()
			end
		end,
	}
end

return WallyHands
