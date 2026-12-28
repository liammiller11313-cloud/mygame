--!nonstrict
--[[
	Figure — the player's own avatar, standing under the light, to be turned round.

	── WHERE THE BODY COMES FROM ───────────────────────────────────────────────
	Built from what Roblox knows of the avatar, off the frame, and kept for the evening: the one that runs
	about in a round has blood on it and a rifle on its back. If that cannot be had, it is a copy of the one in
	the round after all. Until either is there, and if neither ever comes, Roblox's own picture of the avatar
	stands in its place, so the spot under the light is never empty.

	── HOW IT STANDS ───────────────────────────────────────────────────────────
	Nothing moves by itself in the little world of a ViewportFrame, so every part is put where it belongs, once:
	from the root outward along whatever joins them, the joints as they are at rest but for the arms, which
	hang a little free of the body and are bent a little. Hats and hair go along with what they are fixed to.
	Then all of it is anchored. A body with a joint this does not know keeps the places it came with.

	── TURNING ─────────────────────────────────────────────────────────────────
	It is the camera that goes round, which is one write. A finger or the mouse on the figure, A and D, or the
	right stick. It rolls on a little after a finger, and under Reduce Motion it does not. The loop stands only
	while something turns.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Trove = require(Shared.Util.Trove)

local UiMotion = require(script.Parent.Parent.UiMotion)

local player = Players.LocalPlayer

local PICTURE = "rbxthumb://type=Avatar&id=%d&w=420&h=420"
local FIELD = 24
-- How far down in its window the feet stand, from the middle: on the shadow. (Figure.Feet is the same from the top.)
local FEET = 0.9
-- A little to its left when the screen opens: a body seen flat from the front is a passport picture.
local START = math.rad(18)
-- A swipe over the whole figure is so much of a turn.
local SWIPE = math.pi * 1.4
local BY_KEY = math.rad(150)
local ROLL = 5
local DEAD = 0.2

local deg = math.rad
--[[ What the arms do, by the joint's name, in the joint's own frame. Only on a body with elbows: a stiff one has
     its joints a quarter turn round and stands well enough as it is. ]]
local STAND = {
	RightShoulder = CFrame.Angles(deg(4), 0, deg(9)),
	LeftShoulder = CFrame.Angles(deg(-3), 0, deg(-9)),
	RightElbow = CFrame.Angles(deg(20), 0, 0),
	LeftElbow = CFrame.Angles(deg(14), 0, 0),
	RightHip = CFrame.Angles(0, 0, deg(3)),
	LeftHip = CFrame.Angles(0, 0, deg(-3)),
	Neck = CFrame.Angles(0, deg(-6), 0),
}

local Figure = {}
Figure.__index = Figure

Figure.Feet = 0.5 + FEET * 0.5

function Figure.new(parent: Instance, trove: any)
	local grip = Instance.new("TextButton")
	grip.Name = "Figure"
	grip.BackgroundTransparency = 1
	grip.BorderSizePixel = 0
	grip.AutoButtonColor = false
	grip.Text = ""
	-- Something to hold and not to press: a controller turns it with the stick from anywhere.
	grip.Selectable = false
	grip.Parent = parent

	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.BackgroundColor3 = Color3.new()
	shadow.BackgroundTransparency = 0.45
	shadow.BorderSizePixel = 0
	shadow.Position = UDim2.fromScale(0.5, 0.955)
	shadow.Size = UDim2.fromScale(0.62, 0.045)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = shadow
	shadow.Parent = grip

	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.BorderSizePixel = 0
	picture.AnchorPoint = Vector2.new(0.5, 1)
	picture.Position = UDim2.fromScale(0.5, 0.98)
	picture.Size = UDim2.fromScale(1, 0.96)
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Image = if player.UserId > 0 then string.format(PICTURE, player.UserId) else ""
	picture.Parent = grip

	local window = Instance.new("ViewportFrame")
	window.Name = "Avatar"
	window.BackgroundTransparency = 1
	window.BorderSizePixel = 0
	window.Size = UDim2.fromScale(1, 1)
	window.Ambient = Color3.fromRGB(132, 124, 112)
	window.LightColor = Color3.fromRGB(255, 236, 204)
	window.ZIndex = 2
	window.Parent = grip
	local world = Instance.new("WorldModel")
	world.Parent = window
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD
	camera.Parent = window
	window.CurrentCamera = camera

	local self = setmetatable({
		grip = grip,
		picture = picture,
		window = window,
		world = world,
		camera = camera,
		body = nil :: Model?,
		asked = false,
		middle = Vector3.zero,
		size = Vector3.new(4, 6, 2),
		yaw = START,
		speed = 0,
		held = nil :: any,
		at = 0,
		keys = 0,
		stick = 0,
		awake = false,
		loop = Trove.new(),
		looping = false,
	}, Figure)

	trove:connect(grip.InputBegan, function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			self.held = input
			self.at = input.Position.X
			self.speed = 0
			self:run()
		end
	end)
	trove:connect(UserInputService.InputChanged, function(input: InputObject)
		if not self.awake then
			return
		end
		if self.held then
			local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
				and self.held.UserInputType == Enum.UserInputType.MouseButton1
			if input == self.held or mouse then
				local wide = math.max(grip.AbsoluteSize.X, 1)
				local turn = (input.Position.X - self.at) / wide * SWIPE
				self.at = input.Position.X
				self.yaw += turn
				-- What it rolls on with: the last of the swipe, as so much a second.
				self.speed = self.speed * 0.4 + turn * 60 * 0.6
				self:aim()
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local x = input.Position.X
			self.stick = if math.abs(x) > DEAD then x else 0
			if self.stick ~= 0 then
				self:run()
			end
		end
	end)
	trove:connect(UserInputService.InputEnded, function(input: InputObject)
		if input == self.held then
			self.held = nil
		elseif self.held and input.UserInputType == self.held.UserInputType then
			self.held = nil
		elseif input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D then
			self.keys = 0
		end
	end)
	trove:connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if not self.awake or processed or UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.A or input.KeyCode == Enum.KeyCode.D then
			self.keys = if input.KeyCode == Enum.KeyCode.A then -1 else 1
			self:run()
		end
	end)
	trove:connect(window:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:aim()
	end)
	return self
end

--[[ What the bulb does to it, from 0 to 1. The finished picture is made darker, which costs nothing: with
     another lamp in there all of the avatar would be drawn again for every flicker. ]]
function Figure.light(self: any, level: number)
	local tone = Color3.new(level, level, level)
	self.window.ImageColor3 = tone
	self.picture.ImageColor3 = tone
end

-- ── turning ─────────────────────────────────────────────────────────────────

-- Far enough back for all of it, whichever way it is turned, and a little above its middle.
function Figure.aim(self: any)
	local glass = self.window.AbsoluteSize
	local aspect = if glass.Y > 0 then glass.X / glass.Y else 0.5
	local tan = math.tan(math.rad(FIELD) * 0.5)
	local round = math.max(self.size.X, self.size.Z)
	local away = math.max(self.size.Y * 0.54 / tan, round * 0.56 / (tan * aspect)) + round * 0.5
	-- It faces -Z, so that is where one stands to see its face.
	local way = Vector3.new(math.sin(self.yaw), 0.07, -math.cos(self.yaw)).Unit
	-- With its feet where the floor is in the picture, whatever is left free is over its head.
	local seen = (away - round * 0.5) * tan
	local at = Vector3.new(self.middle.X, self.middle.Y - self.size.Y * 0.5 + seen * FEET, self.middle.Z)
	local frame = CFrame.lookAt(at + way * away, at)
	self.camera.CFrame = frame
	-- The bulb hangs over whoever looks and a little to the right, wherever the camera has gone.
	self.window.LightDirection = frame:VectorToWorldSpace(Vector3.new(-0.45, -0.75, -0.75)).Unit
end

function Figure.run(self: any)
	if self.looping or not self.awake then
		return
	end
	self.looping = true
	self.loop:connect(RunService.RenderStepped, function(dt: number)
		local still = UiMotion.isReduced()
		if self.keys ~= 0 or self.stick ~= 0 then
			self.yaw += (self.keys + self.stick) * BY_KEY * dt
			self.speed = 0
		elseif not self.held then
			if still or math.abs(self.speed) < 0.05 then
				self.speed = 0
				self.looping = false
				self.loop:clean()
				return
			end
			self.yaw += self.speed * dt
			self.speed *= math.exp(-ROLL * dt)
		end
		self:aim()
	end)
end

-- ── the body ────────────────────────────────────────────────────────────────

local function partsOf(model: Model): { BasePart }
	local out = {}
	for _, each in model:GetDescendants() do
		if each:IsA("BasePart") then
			table.insert(out, each)
		end
	end
	return out
end

--[[ Every part to its place, from the root outward. See the header. ]]
local function stand(model: Model)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local bends = model:FindFirstChild("RightLowerArm") ~= nil
	-- For two parts: where the second is in the first one's frame.
	local links: { { from: BasePart, to: BasePart, frame: CFrame } } = {}
	local function link(from: any, to: any, frame: CFrame)
		if from and to and from:IsA("BasePart") and to:IsA("BasePart") then
			table.insert(links, { from = from, to = to, frame = frame })
			table.insert(links, { from = to, to = from, frame = frame:Inverse() })
		end
	end
	for _, each in model:GetDescendants() do
		local bend = if bends then STAND[each.Name] or CFrame.identity else CFrame.identity
		if each:IsA("JointInstance") then
			link(each.Part0, each.Part1, each.C0 * bend * each.C1:Inverse())
		elseif each:IsA("WeldConstraint") then
			if each.Part0 and each.Part1 then
				link(each.Part0, each.Part1, each.Part0.CFrame:ToObjectSpace(each.Part1.CFrame))
			end
		elseif each.ClassName == "AnimationConstraint" or each.ClassName == "RigidConstraint" then
			local a, b = (each :: any).Attachment0, (each :: any).Attachment1
			if a and b then
				link(a.Parent, b.Parent, a.CFrame * bend * b.CFrame:Inverse())
			end
		end
	end
	local at: { [BasePart]: CFrame } = { [root] = CFrame.new() }
	local moved = true
	while moved do
		moved = false
		for _, one in links do
			if at[one.from] and not at[one.to] then
				at[one.to] = at[one.from] * one.frame
				moved = true
			end
		end
	end
	for part, frame in at do
		part.CFrame = frame
	end
end

function Figure.take(self: any, model: Model)
	for _, each in model:GetDescendants() do
		if each:IsA("LuaSourceContainer") or each:IsA("Sound") or each:IsA("Tool") then
			each:Destroy()
		end
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- It is there for the shirt and the trousers, which nothing draws without one.
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		pcall(function()
			humanoid.EvaluateStateMachine = false
		end)
	end
	pcall(stand, model)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in partsOf(model) do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
			local frame, half = part.CFrame, part.Size * 0.5
			local reach = Vector3.new(
				math.abs(frame.RightVector.X) * half.X
					+ math.abs(frame.UpVector.X) * half.Y
					+ math.abs(frame.LookVector.X) * half.Z,
				math.abs(frame.RightVector.Y) * half.X
					+ math.abs(frame.UpVector.Y) * half.Y
					+ math.abs(frame.LookVector.Y) * half.Z,
				math.abs(frame.RightVector.Z) * half.X
					+ math.abs(frame.UpVector.Z) * half.Y
					+ math.abs(frame.LookVector.Z) * half.Z
			)
			low, high = low:Min(frame.Position - reach), high:Max(frame.Position + reach)
		end
	end
	if low.X > high.X then
		model:Destroy()
		return
	end
	if self.body then
		self.body:Destroy()
	end
	model.Name = "You"
	model.Parent = self.world
	self.body = model
	self.middle = (low + high) * 0.5
	--[[ Wings and tails go out of the picture rather than make a dwarf of whoever has them. ]]
	local size = high - low
	self.size = Vector3.new(math.min(size.X, 7), math.min(size.Y, 9), math.min(size.Z, 6))
	self.picture.Visible = false
	self:aim()
end

local function built(): Model?
	local description
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local ok, applied = pcall(function()
		return if player.UserId > 0
			then Players:GetHumanoidDescriptionFromUserId(player.UserId)
			else (humanoid :: Humanoid):GetAppliedDescription()
	end)
	description = if ok then applied else nil
	if description then
		local made, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if made and typeof(model) == "Instance" then
			return model :: Model
		end
	end
	return nil
end

local function copied(): Model?
	local character = player.Character
	if not character or not character:FindFirstChildOfClass("Humanoid") then
		return nil
	end
	-- What a player's body is made of is not archivable, and a copy leaves that out without a word.
	local changed = {}
	for _, each in { character :: Instance, table.unpack(character:GetDescendants()) } do
		if not each.Archivable and pcall(function()
			each.Archivable = true
		end) then
			table.insert(changed, each)
		end
	end
	local ok, copy = pcall(character.Clone, character)
	for _, each in changed do
		pcall(function()
			each.Archivable = false
		end)
	end
	if not ok or not copy then
		return nil
	end
	for _, child in copy:GetChildren() do
		if string.sub(child.Name, 1, 3) == "FL_" then
			child:Destroy()
		end
	end
	return copy
end

function Figure.wake(self: any)
	self.awake = true
	self.yaw = START
	self:aim()
	if self.body or self.asked then
		return
	end
	self.asked = true
	task.spawn(function()
		local model = built() or copied()
		self.asked = false
		if model and self.gone then
			model:Destroy()
		elseif model then
			local ok = pcall(self.take, self, model)
			if not ok then
				model:Destroy()
			end
		end
	end)
end

-- Where its window is, and so where its feet are.
function Figure.place(self: any, x: number, y: number, wide: number, tall: number)
	self.grip.Position = UDim2.fromOffset(x, y)
	self.grip.Size = UDim2.fromOffset(wide, tall)
	self:aim()
end

function Figure.rest(self: any)
	self.awake = false
	self.held = nil
	self.keys = 0
	self.stick = 0
	self.speed = 0
	self.looping = false
	self.loop:clean()
end

function Figure.destroy(self: any)
	self.gone = true
	self.loop:destroy()
	self.grip:Destroy()
end

return Figure
