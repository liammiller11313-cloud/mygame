--!strict
--[[
	GoreLeaving — how a body goes when somebody is looking at it.

	The floor holds so many bodies, and one more dead zombie means one fewer on it. The
	server takes one that nobody can see, and when it has to take one in plain sight it
	says so first (Attributes.Infected.Going) and waits a second and a half. In that time
	each screen lets it sink into the floor and fade, instead of watching it blink out.

	Also what fire leaves: a body somebody burned to death goes black here, on this
	screen's own copy of it. Never a living one and never a template: only the one model
	that a Fire kill named.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local GoreConfig = require(Shared.Config.GoreConfig)

local GoreLeaving = {}

-- FL_Going. Named here as well, for a server that has it before this file's Attributes do.
local GOING: string = (Attributes.Infected :: any).Going or "FL_Going"

local SINK_TIME = 1.2
local SINK_DEPTH = 1.2

local FIRE = GoreConfig.Fire

type Going = {
	model: Model,
	since: number,
	parts: { BasePart },
	starts: { CFrame },
	-- Pieces that lie still and may be moved here; one still falling only fades.
	sinks: { boolean },
	pictures: { Decal },
}

type Burnt = {
	model: Model,
	since: number,
	step: number,
	tints: { { set: (number) -> () } },
}

local leaving: { Going } = {}
local burning: { Burnt } = {}
local still = false
local connections: { RBXScriptConnection } = {}
local watched: Instance? = nil

local function leave(model: Model)
	for _, entry in leaving do
		if entry.model == model then
			return
		end
	end
	local going: Going =
		{ model = model, since = os.clock(), parts = {}, starts = {}, sinks = {}, pictures = {} }
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(going.parts, descendant)
			table.insert(going.starts, descendant.CFrame)
			table.insert(going.sinks, descendant.Anchored)
		elseif descendant:IsA("Decal") then
			-- A Texture too: it is a kind of Decal.
			table.insert(going.pictures, descendant)
		end
	end
	table.insert(leaving, going)
end

local function watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	if model:GetAttribute(GOING) == true then
		leave(model)
		return
	end
	--[[ One connection a body, dropped with the body. The attribute is written once in its
	     life, so this runs once and nothing has to be asked every frame. ]]
	model:GetAttributeChangedSignal(GOING):Connect(function()
		if model:GetAttribute(GOING) == true then
			leave(model)
		end
	end)
end

-- Bodies are never moved out of the Infected folder, so its children are all of them.
local function find()
	local folder = Workspace:FindFirstChild("Infected")
	if not folder or folder == watched then
		return
	end
	watched = folder
	for _, model in folder:GetChildren() do
		watch(model)
	end
	table.insert(connections, folder.ChildAdded:Connect(watch))
end

function GoreLeaving.start()
	find()
	table.insert(
		connections,
		Workspace.ChildAdded:Connect(function(child)
			if child.Name == "Infected" then
				find()
			end
		end)
	)
end

function GoreLeaving.stop()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	watched = nil
end

function GoreLeaving.setStill(value: boolean)
	still = value
end

-- ── burning black ───────────────────────────────────────────────────────────

-- The colors a BodyColors puts back on the limbs whenever it is asked for them.
local LIMB_COLORS = table.freeze({
	"HeadColor3",
	"TorsoColor3",
	"LeftArmColor3",
	"RightArmColor3",
	"LeftLegColor3",
	"RightLegColor3",
})

--[[ Everything on a body that has a color, each with how to write a darker one. Clothes are
     a picture over the skin with a tint of their own, a face is a picture, hair is a mesh
     with one, and a textured mesh has its color in its surface. ]]
local function tintsOf(model: Model): { { set: (number) -> () } }
	local tints = {}
	local function add(from: Color3, set: (Color3) -> ())
		table.insert(tints, {
			set = function(share: number)
				set(from:Lerp(FIRE.Color, share))
			end,
		})
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") and item.Name ~= "HumanoidRootPart" then
			add(item.Color, function(color)
				item.Color = color
			end)
		elseif item:IsA("BodyColors") then
			for _, name in LIMB_COLORS do
				add((item :: any)[name], function(color)
					(item :: any)[name] = color
				end)
			end
		elseif item:IsA("Clothing") then
			add(item.Color3, function(color)
				item.Color3 = color
			end)
		elseif item:IsA("Decal") then
			add(item.Color3, function(color)
				item.Color3 = color
			end)
		elseif item:IsA("SurfaceAppearance") then
			add(item.Color, function(color)
				item.Color = color
			end)
		elseif item:IsA("SpecialMesh") then
			add(Color3.new(item.VertexColor.X, item.VertexColor.Y, item.VertexColor.Z), function(color)
				item.VertexColor = Vector3.new(color.R, color.G, color.B)
			end)
		end
	end
	return tints
end

function GoreLeaving.burn(model: Model)
	for _, entry in burning do
		if entry.model == model then
			return
		end
	end
	table.insert(burning, { model = model, since = os.clock(), step = 0, tints = tintsOf(model) })
end

-- ── every frame ─────────────────────────────────────────────────────────────

function GoreLeaving.step(now: number)
	for index = #leaving, 1, -1 do
		local going = leaving[index]
		if going.model.Parent == nil then
			table.remove(leaving, index)
			continue
		end
		local share = math.clamp((now - going.since) / SINK_TIME, 0, 1)
		local down = Vector3.new(0, -SINK_DEPTH * share * share, 0)
		for which, part in going.parts do
			if going.sinks[which] and not still then
				part.CFrame = going.starts[which] + down
			end
			-- Never back up: a handheld may have hidden this body already (InfectedPoseController).
			part.LocalTransparencyModifier = math.max(part.LocalTransparencyModifier, share)
		end
		for _, picture in going.pictures do
			picture.LocalTransparencyModifier = math.max(picture.LocalTransparencyModifier, share)
		end
		if share >= 1 then
			table.remove(leaving, index)
		end
	end
	for index = #burning, 1, -1 do
		local burnt = burning[index]
		local age = now - burnt.since
		if burnt.model.Parent == nil or burnt.step >= FIRE.Steps then
			table.remove(burning, index)
			continue
		end
		local step = math.min(math.floor(age / FIRE.Seconds * FIRE.Steps), FIRE.Steps)
		if step > burnt.step then
			burnt.step = step
			for _, tint in burnt.tints do
				tint.set(step / FIRE.Steps * FIRE.Share)
			end
		end
	end
end

return GoreLeaving
