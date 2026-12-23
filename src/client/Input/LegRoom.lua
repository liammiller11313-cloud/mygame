--!strict
--[[
	LegRoom — nobody walks between a Tank's legs.

	Only his root is solid, and it hangs over people's heads (Shared/Util/BigBody). So
	while one is near, this keeps a post where his legs are: a part nobody sees, on this
	machine only, in a collision group that meets survivors and nothing else. Whoever
	plays here simulates their own body, so here is where it has to be; and the server has
	no such part, so his walking, his path, the horde, bullets and claws know nothing of it.

	── NOBODY IS CAUGHT BY IT ──────────────────────────────────────────────────
	It stops people who come to him. When he comes to them it moves them aside, and only
	where there is room: with a wall or an edge behind them, and as soon as he is in them
	for any other reason, the post lets go, and it is not solid again before they are clear
	of him. Then he steps over them. The same goes for whoever is down, pinned, seated or
	being thrown about, and for a body that moves faster than one walks: a charge has its
	own way with people.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local BigBody = require(Shared.Util.BigBody)
local Enums = require(Shared.Enums)
local Registry = require(Shared.Util.Registry)
local Trove = require(Shared.Util.Trove)

local PA = Attributes.Player
local STATE = Enums.SurvivorState

local GROUP = "Legs"
-- From middle to middle, further off than this he is no concern of theirs.
local NEAR = 16
local LOOK_EVERY = 0.1

--[[ From the post to the middle of a survivor: standing against it front on, and clear of
     it whichever way they are turned. ]]
local TOUCHING = 0.5
local CLEAR = 1.3
--[[ In them this deep, it lets go at once; this deep, once it has been so long. ]]
local DEEP = 1.5
local PRESSED = 0.6
local PRESSED_TIME = 0.15
-- His own speed, in studs a second: from here he is coming at them, and from here it is a charge.
local COMING = 1
local CHARGING = 32
--[[ What has to be free behind somebody he pushes, and how far down there may be floor. ]]
local BEHIND = 2.2
local FLOOR = 7

type Post = {
	model: Model,
	part: Part,
	at: Vector3,
	free: boolean, -- they have been clear of him since the post last let go
	pressed: number, -- seconds
}

local LegRoom = {}

local player = Players.LocalPlayer
local trove = Trove.new()
local posts: { [Model]: Post } = {}
local lookIn = 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.CollisionGroup = "Survivor"
params.RespectCanCollide = true

local function drop(model: Model)
	local post = posts[model]
	if post then
		posts[model] = nil
		post.part:Destroy()
	end
end

local function putUp(model: Model, legs: BigBody.Legs)
	local part = Instance.new("Part")
	part.Name = "FL_Legs"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(legs.below, legs.radius * 2, legs.radius * 2)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.CollisionGroup = GROUP
	-- Nobody is to be held up by it, or to stick to it.
	part.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	part.Parent = Workspace
	posts[model] = { model = model, part = part, at = legs.root.Position, free = false, pressed = 0 }
end

-- Whoever plays here, if they are on their feet and their body is their own to move.
local function walker(): (Model?, BasePart?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local state = player:GetAttribute(PA.State)
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or not humanoid
		or root.Anchored
		or humanoid.Sit
		or root.CollisionGroup ~= "Survivor"
		or (state ~= STATE.Healthy and state ~= STATE.Hurt)
		or player:GetAttribute(PA.IsWalrus) == true
	then
		return nil, nil
	end
	return character, root
end

--[[ Whether somebody pushed along `away` has nowhere to go: something solid behind them,
     at the chest or at the shins, or no floor. ]]
local function cornered(character: Model, root: BasePart, away: Vector3): boolean
	local ignore: { Instance } = { character }
	local horde = Workspace:FindFirstChild("Infected")
	if horde then
		table.insert(ignore, horde)
	end
	params.FilterDescendantsInstances = ignore
	local at = root.Position
	for _, low in { 0, 1.5 } do
		if Workspace:Raycast(at - Vector3.new(0, low, 0), away * BEHIND, params) then
			return true
		end
	end
	return Workspace:Raycast(at + away * BEHIND, Vector3.new(0, -FLOOR, 0), params) == nil
end

local function keep(post: Post, legs: BigBody.Legs, character: Model?, root: BasePart?, dt: number)
	local at = legs.root.Position
	local moved = (at - post.at) / math.max(dt, 1e-3)
	post.at = at
	local part = post.part
	part.CFrame = CFrame.new(at - Vector3.new(0, legs.below / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)

	local solid = false
	if character and root then
		local gap = root.Position - at
		gap = Vector3.new(gap.X, 0, gap.Z)
		local off = gap.Magnitude - legs.radius
		if off > CLEAR then
			post.free = true
		end
		local deep = TOUCHING - off
		post.pressed = if deep > PRESSED then post.pressed + dt else 0
		solid = post.free and BigBody.level(legs, root.Position) and moved.Magnitude < CHARGING
		if solid and off < CLEAR then
			local away = if gap.Magnitude > 0.05 then gap.Unit else Vector3.xAxis
			if
				deep > DEEP
				or post.pressed > PRESSED_TIME
				or (moved:Dot(away) > COMING and cornered(character, root, away))
			then
				solid = false
			end
		end
		if not solid and off <= CLEAR then
			post.free = false
		end
	end
	if part.CanCollide ~= solid then
		part.CanCollide = solid
	end
end

--[[ Who is near enough to matter. Never more than a few, and only the big ones, so the
     whole horde is gone through ten times a second and not every frame. ]]
local function look(root: BasePart)
	local horde = Workspace:FindFirstChild("Infected")
	if not horde then
		return
	end
	for _, model in horde:GetChildren() do
		if model:IsA("Model") and not posts[model] then
			local legs = BigBody.legs(model)
			if legs and (legs.root.Position - root.Position).Magnitude < NEAR + legs.below then
				putUp(model, legs)
			end
		end
	end
end

local function step(dt: number)
	local character, root = walker()
	lookIn -= dt
	if lookIn <= 0 then
		lookIn = LOOK_EVERY
		if root then
			look(root)
		end
	end
	for model, post in posts do
		local legs = if model.Parent then BigBody.legs(model) else nil
		if not legs or (root and (legs.root.Position - root.Position).Magnitude > NEAR * 2) then
			drop(model)
		else
			keep(post, legs, character, root, dt)
		end
	end
end

function LegRoom:start()
	trove:connect(RunService.PreSimulation, step)
end

function LegRoom:destroy()
	for model in posts do
		drop(model)
	end
	trove:destroy()
end

Registry.register("LegRoom", LegRoom)

return LegRoom
