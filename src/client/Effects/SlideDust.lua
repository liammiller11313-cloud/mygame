--!strict
--[[
	SlideDust — what somebody sliding throws up behind them.

	One emitter a body, made the first time that body slides and only ever switched on
	and off after that, so four people sliding all evening are four emitters. Other
	players' come from FL_IsSliding; the player's own is switched by SlideController, on
	the frame the key goes down.

	It is the color of the floor they are on, half of the way: dust is dust, and red
	brick throws up red. A plain module and no controller of its own.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local Device = require(Shared.Util.Device)
local SurvivorPoseConfig = require(Shared.Config.SurvivorPoseConfig)

local PA = Attributes.Player

local TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
-- A concrete floor's, which is what most of them are (ImpactController's Concrete).
local PLAIN = Color3.fromRGB(150, 144, 134)

--[[ At 36 studs a second one puff is more than a stud behind the last. So each is wide
     from the start and thin, and they run together into a trail; small and solid ones
     hung behind the body like beads on a string. ]]
local LIFETIME = NumberRange.new(0.35, 0.75)
local SPEED = NumberRange.new(1.5, 5)
local SPREAD = Vector2.new(65, 65)
local SIZE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1, 0.3),
	NumberSequenceKeypoint.new(0.3, 1.9, 0.4),
	NumberSequenceKeypoint.new(1, 3, 0.6),
})
-- Above the floor by most of what a puff grows to, or the floor cuts it in half.
local HEIGHT = 0.7
local FADE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.58, 0.08),
	NumberSequenceKeypoint.new(0.4, 0.72, 0.05),
	NumberSequenceKeypoint.new(1, 1),
})

type Row = { root: BasePart, at: Attachment, dust: ParticleEmitter }

local SlideDust = {}

local rows: { [Player]: Row } = {}
local watched: { [Player]: RBXScriptConnection } = {}

local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true

--[[ How many a second. A trail at the feet, not a cloud: two dozen of them alive on a
     computer, and a third of that on a phone, where they are a few pixels across. ]]
local function rate(): number
	return Device.pick({ Mobile = 14, Tablet = 24 }, 44)
end

local function rowFor(player: Player): Row?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return nil
	end
	local known = rows[player]
	if known and known.root == root and known.at.Parent == root then
		return known
	end

	local at = Instance.new("Attachment")
	at.Name = "FL_SlideDust"
	at.Position = Vector3.new(0, HEIGHT - SurvivorPoseConfig.standHeight(character), 0)
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	dust.Enabled = false
	dust.Texture = TEXTURE
	dust.Lifetime = LIFETIME
	dust.Speed = SPEED
	dust.SpreadAngle = SPREAD
	dust.EmissionDirection = Enum.NormalId.Top
	dust.Size = SIZE
	dust.Transparency = FADE
	dust.Drag = 3
	dust.Acceleration = Vector3.new(0, 1.5, 0)
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-45, 45)
	dust.LightInfluence = 1
	dust.Parent = at
	at.Parent = root
	local row = { root = root, at = at, dust = dust }
	rows[player] = row
	return row
end

local function floorColor(character: Instance, root: BasePart): Color3
	local ignore: { Instance } = { character }
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	floorParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -8, 0), floorParams)
	if not hit then
		return PLAIN
	end
	local ground = hit.Instance
	local color = if ground:IsA("Terrain") then ground:GetMaterialColor(hit.Material) else ground.Color
	return PLAIN:Lerp(color, 0.5)
end

function SlideDust.set(player: Player, on: boolean)
	if not on then
		local row = rows[player]
		if row then
			row.dust.Enabled = false
		end
		return
	end
	local row = rowFor(player)
	if row and not row.dust.Enabled then
		row.dust.Rate = rate()
		row.dust.Color = ColorSequence.new(floorColor(player.Character :: Model, row.root))
		row.dust.Enabled = true
	end
end

local function watch(player: Player)
	if player == Players.LocalPlayer or watched[player] then
		return
	end
	watched[player] = player:GetAttributeChangedSignal(PA.IsSliding):Connect(function()
		SlideDust.set(player, player:GetAttribute(PA.IsSliding) == true)
	end)
end

--[[ Follows everybody else. `trove` is SlideController's. ]]
function SlideDust.start(trove: any)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	trove:connect(Players.PlayerAdded, watch)
	trove:connect(Players.PlayerRemoving, function(player: Player)
		local connection = watched[player]
		watched[player] = nil
		rows[player] = nil
		if connection then
			connection:Disconnect()
		end
	end)
	trove:add(function()
		for _, connection in watched do
			connection:Disconnect()
		end
		table.clear(watched)
		for _, row in rows do
			row.at:Destroy()
		end
		table.clear(rows)
	end)
end

return SlideDust
