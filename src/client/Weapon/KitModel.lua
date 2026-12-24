--!nonstrict
--[[
	KitModel — a medkit that opens, made out of any medkit.

		local kit = KitModel.new(0.62)          -- so many studs wide
		kit:place(frame, 70)                    -- its middle, front toward +Z, lid down 70 degrees
		kit:takeRoll()                          -- the roll of bandage is in somebody's hand now

	The kit in the hands has to be the kit off the floor, and that is whatever model the
	map brought (ItemIcon draws the same one on the hotbar). None of those has a lid that
	comes off: it is one mesh, or some blocks nobody named. So two copies are put face to
	face, each pressed to half its depth. Shut, they are the kit to the eye, the front of
	one being its front and the back of the other its back; and the front one swings down
	on its lower edge, which is how a first aid case opens. What is inside is made here:
	a lining on each half, two rolls of bandage, a box.

	Everything is anchored and moved by one PivotTo a half, however many parts it has.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)

local ItemIcon = require(script.Parent.Parent.UI.ItemIcon)

local LINING = Color3.fromRGB(196, 190, 174)
local GAUZE = Color3.fromRGB(240, 238, 230)
local CORE = Color3.fromRGB(196, 170, 128)
local STRAP = Color3.fromRGB(58, 56, 50)
local PACKET = Color3.fromRGB(74, 112, 138)

-- A kit deeper than this share of its width is pressed flatter, or its lid would fill the hands.
local DEEPEST = 0.42
-- Between the two halves, so that neither lining shows through the other's.
local SEAM = 0.004
-- How wide a roll is, along its own axis, and how thick when it is new, for a kit a stud wide.
local ROLL_WIDE = 0.2
local ROLL_THICK = 0.26

local KitModel = {}
KitModel.__index = KitModel

KitModel.Gauze = GAUZE
KitModel.Core = CORE

--[[ A part that is only ever looked at. ]]
function KitModel.part(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.Fabric
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local AXES = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }

--[[ The axis of `frame` that `way` runs along best, in the world. ]]
local function nearest(frame: CFrame, way: Vector3, but: Vector3?): Vector3
	local best, most = Vector3.zAxis, -math.huge
	for _, axis in AXES do
		local world = frame:VectorToWorldSpace(axis)
		if (not but or math.abs(world:Dot(but)) < 0.5) and world:Dot(way) > most then
			best, most = world, world:Dot(way)
		end
	end
	return best
end

local function partsOf(model: Model): { BasePart }
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

--[[ How far the parts reach either way from `frame`, along its own axes. ]]
local function reach(parts: { BasePart }, frame: CFrame): (Vector3, Vector3)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in parts do
		if part.Transparency < 0.98 then
			local at, half = frame:ToObjectSpace(part.CFrame), part.Size * 0.5
			local x, y, z = at.XVector * half.X, at.YVector * half.Y, at.ZVector * half.Z
			local r = Vector3.new(
				math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
				math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
				math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			)
			low, high = low:Min(at.Position - r), high:Max(at.Position + r)
		end
	end
	return low, high
end

--[[ One half of the case: every part of a copy brought to size, pressed to half its depth
     and stood where it is in the kit's own frame, with the pivot at the kit's middle. ]]
local function press(model: Model, frame: CFrame, scale: number, flat: number, forward: number)
	for _, part in partsOf(model) do
		local at = frame:ToObjectSpace(part.CFrame)
		-- Which of its own three sides lies along the depth, and how squarely.
		local along = Vector3.new(math.abs(at.XVector.Z), math.abs(at.YVector.Z), math.abs(at.ZVector.Z))
		local function squeeze(share: number): number
			return scale * (1 + (flat - 1) * share * share)
		end
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Enum.MeshType.FileMesh then
			-- Its Scale is what is seen, and the part's own size is nothing to it.
			mesh.Scale *= Vector3.new(squeeze(along.X), squeeze(along.Y), squeeze(along.Z))
		end
		part.Size *= Vector3.new(squeeze(along.X), squeeze(along.Y), squeeze(along.Z))
		local p = at.Position
		part.CFrame = CFrame.new(p.X * scale, p.Y * scale, p.Z * scale * flat + forward) * at.Rotation
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	end
	model.PrimaryPart = nil -- or the pivot below would be that part's and not this
	model.WorldPivot = CFrame.identity
end

function KitModel.new(wide: number)
	local folder = Instance.new("Model")
	folder.Name = "FL_HealKit"

	local whole, centre, toCamera = ItemIcon.modelOf(Enums.HealthItem.Medkit, Enums.Slot.Health)
	local tall, deep = wide * 0.7, wide * 0.36
	local back: Model, lid: Model = Instance.new("Model"), Instance.new("Model")
	if whole and centre and toCamera then
		local pivot = whole:GetPivot()
		local front = nearest(pivot, toCamera)
		-- Lying on its back in the map, its top is whatever points away from the front's foot.
		local up = nearest(pivot, if math.abs(front.Y) > 0.7 then pivot.LookVector else Vector3.yAxis, front)
		local frame = CFrame.fromMatrix(centre, up:Cross(front), up, front)
		local low, high = reach(partsOf(whole), frame)
		local size = high - low
		frame *= CFrame.new((low + high) * 0.5)
		local scale = wide / math.max(size.X, size.Y * 1.15, 0.05)
		tall, deep = size.Y * scale, math.min(size.Z * scale, wide * DEEPEST)
		local flat = deep / math.max(size.Z * scale, 0.01) * 0.5
		wide = size.X * scale
		back, lid = whole, whole:Clone()
		press(back, frame, scale, flat, -deep * 0.25 - SEAM)
		press(lid, frame, scale, flat, deep * 0.25 + SEAM)
	end
	back.Name, lid.Name = "Back", "Lid"
	back.Parent, lid.Parent = folder, folder

	--[[ The linings: a hair in front of each half, and short of its edges, so that the
	     case's own color is the rim round them. The handle counts in the height, so the
	     lining sits a little low. ]]
	local across, down = wide * 0.88, tall * 0.74
	local low = -tall * 0.06
	local contents: { BasePart } = {}
	local function inside(
		to: Model,
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		...: any
	): BasePart
		local part = KitModel.part(to, name, size, color, ...)
		part.CFrame = at
		if to == back then
			table.insert(contents, part)
		end
		return part
	end
	local z = SEAM * 2
	inside(back, "Lining", Vector3.new(across, down, 0.01), CFrame.new(0, low, z), LINING)
	inside(lid, "Lining", Vector3.new(across, down, 0.01), CFrame.new(0, low, -z), LINING)
	inside(lid, "Strap", Vector3.new(across, down * 0.12, 0.014), CFrame.new(0, low + down * 0.1, -z), STRAP)

	local thick, rollWide = wide * ROLL_THICK, wide * ROLL_WIDE
	local deepIn = z + thick * 0.3
	local spot = CFrame.new(across * 0.24, low + down * 0.1, deepIn)
	local cylinder = Enum.PartType.Cylinder
	-- Standing on end, two of them side by side; the one that is taken is on the right.
	local stand = CFrame.Angles(0, 0, math.pi / 2)
	local rolls = {}
	for index, x in { across * 0.24, -across * 0.12 } do
		local at = CFrame.new(x, low + down * 0.1, deepIn) * stand
		local roll = inside(back, "Roll", Vector3.new(rollWide * 1.6, thick, thick), at, GAUZE, nil, cylinder)
		local core = inside(
			back,
			"Core",
			Vector3.new(rollWide * 1.62, thick * 0.3, thick * 0.3),
			at,
			CORE,
			nil,
			cylinder
		)
		if index == 1 then
			rolls = { roll, core }
		end
	end
	inside(
		back,
		"Packet",
		Vector3.new(across * 0.2, down * 0.5, wide * 0.06),
		CFrame.new(-across * 0.36, low - down * 0.04, z + wide * 0.03),
		PACKET,
		Enum.Material.SmoothPlastic
	)
	inside(
		back,
		"Strap",
		Vector3.new(across, down * 0.1, 0.012),
		CFrame.new(0, low - down * 0.22, z + thick * 0.78),
		STRAP
	)

	back.WorldPivot, lid.WorldPivot = CFrame.identity, CFrame.identity
	return setmetatable({
		model = folder,
		back = back,
		lid = lid,
		rolls = rolls,
		contents = contents,
		taken = false,
		seen = true,
		wide = wide,
		tall = tall,
		deep = deep,
		rollThick = thick,
		-- In the kit's own frame: where the roll that is taken stands, and the lid's hinge.
		rollAt = spot,
		hinge = CFrame.new(0, -tall * 0.5, SEAM),
	}, KitModel)
end

--[[ Stands the kit with its middle at `frame`, its front toward the frame's +Z, and its lid
     let down by so many degrees. ]]
function KitModel:place(frame: CFrame, open: number)
	--[[ What is inside stands out farther than half the case is deep, and would come through
	     the lid while that is shut. ]]
	local seen = open > 20
	if seen ~= self.seen then
		self.seen = seen
		self:_paint()
	end
	self.back:PivotTo(frame)
	self.lid:PivotTo(frame * self.hinge * CFrame.Angles(math.rad(open), 0, 0) * self.hinge:Inverse())
end

function KitModel:_paint()
	for _, part in self.contents do
		local gone = not self.seen or (self.taken and table.find(self.rolls, part) ~= nil)
		part.Transparency = if gone then 1 else 0
	end
end

function KitModel:takeRoll(taken: boolean)
	if self.taken ~= taken then
		self.taken = taken
		self:_paint()
	end
end

function KitModel:destroy()
	self.model:Destroy()
end

return KitModel
