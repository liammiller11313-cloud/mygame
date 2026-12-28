--!nonstrict
--[[
	Pieces — copies of the workbench's models, for the bench on this screen.

	They come out of the folder the server laid them into (Shared/Util/SmithPieces). When that folder is
	not there yet, or has not got a piece, the piece is built here out of blocks, by the same modules the
	server would have used. So asking for a piece of the bench always answers with one.

	Every piece has its pivot at the origin of its own frame, whether it is one mesh or a model of blocks,
	and `resize` keeps it there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BenchBlocks = require(Shared.Util.BenchBlocks)
local PartBlocks = require(Shared.Util.PartBlocks)
local SmithPieces = require(Shared.Util.SmithPieces)

local Pieces = {}

--[[ What the parts, that fit themselves to a gun by being stretched, look like in a drawer: they are modeled
     as a cube, and this is a magazine's or a stock's true measure. ]]
Pieces.Lying = table.freeze({
	GP_LongMag = Vector3.new(0.22, 0.36, 0.52),
	GP_QuickMag = Vector3.new(0.22, 0.28, 0.52),
	GP_ButtPad = Vector3.new(0.2, 0.52, 1),
	GP_CheekRest = Vector3.new(0.24, 1, 1),
})

-- How thick the second longest side of a block is that is worth drawing (as GunBenchModel's), or worth a shadow.
local SPECK, THIN = 0.1, 0.2

local function blocks(name: string): PVInstance?
	if string.sub(name, 1, #SmithPieces.Bench) == SmithPieces.Bench then
		return BenchBlocks.build(name)
	end
	return PartBlocks.build(name)
end

-- A plain lump for something nobody has made anything for: it can still be seen, taken and bought.
local function lump(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local part = Instance.new("Part")
	part.Name = "Lump"
	part.Size = Vector3.new(0.18, 0.22, 0.5)
	part.Color = Color3.fromRGB(62, 64, 68)
	part.Material = Enum.Material.Metal
	part.Parent = model
	model.WorldPivot = CFrame.identity
	return model
end

local function parts(piece: PVInstance): { BasePart }
	local list = {}
	if piece:IsA("BasePart") then
		table.insert(list, piece)
	end
	for _, each in piece:GetDescendants() do
		if each:IsA("BasePart") then
			table.insert(list, each)
		end
	end
	return list
end
Pieces.parts = parts

local function middleSide(size: Vector3): number
	return size.X + size.Y + size.Z - math.max(size.X, size.Y, size.Z) - math.min(size.X, size.Y, size.Z)
end

-- A copy, in `parent`, that nothing can bump into. Never nil.
function Pieces.take(name: string, parent: Instance): PVInstance
	local piece = SmithPieces.take(name) or blocks(name) or lump(name)
	for _, part in parts(piece) do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		-- Of a heap of blocks most are too small for their shadow to be seen.
		if part ~= piece and middleSide(part.Size) < THIN then
			part.CastShadow = false
		end
	end
	piece.Parent = parent
	return piece
end

Pieces.put = SmithPieces.put

-- Bigger or smaller by `by` along each of its own three axes, about its pivot, wherever it stands.
function Pieces.resize(piece: PVInstance, by: Vector3)
	if piece:IsA("BasePart") then
		local frame = piece:GetPivot()
		local at = piece.PivotOffset
		-- The mesh may lie turned in its part's own axes: which of its sides is which of the frame's.
		local turn = at:Inverse()
		local function along(way: Vector3): number
			local own = turn:VectorToWorldSpace(way)
			return math.abs(own.X) * by.X + math.abs(own.Y) * by.Y + math.abs(own.Z) * by.Z
		end
		local size = Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
		piece.Size *= size
		piece.PivotOffset = CFrame.new(at.Position * size) * at.Rotation
		piece.CFrame = frame * piece.PivotOffset:Inverse()
		return
	end
	local frame = piece:GetPivot()
	for _, part in parts(piece) do
		local own = frame:ToObjectSpace(part.CFrame)
		local turn = own.Rotation
		local function along(way: Vector3): number
			-- (As long as it becomes: a block that lies aslant is not to grow more than one that lies straight.)
			return (turn:VectorToWorldSpace(way) * by).Magnitude
		end
		part.Size *= Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
		part.CFrame = frame * (CFrame.new(own.Position * by) * turn)
	end
end

-- The box round what of it can be seen, in its own frame.
function Pieces.box(piece: PVInstance): (Vector3, Vector3)
	local frame = piece:GetPivot()
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in parts(piece) do
		if part.Transparency < 1 then
			local at = frame:ToObjectSpace(part.CFrame)
			local half = part.Size * 0.5
			local x, y, z = at.RightVector * half.X, at.UpVector * half.Y, at.LookVector * half.Z
			local reach = Vector3.new(
				math.abs(x.X) + math.abs(y.X) + math.abs(z.X),
				math.abs(x.Y) + math.abs(y.Y) + math.abs(z.Y),
				math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			)
			low, high = low:Min(at.Position - reach), high:Max(at.Position + reach)
		end
	end
	if low.X > high.X then
		return Vector3.zero, Vector3.zero
	end
	return low, high
end

--[[ In one flat color. What was painted on it comes off with it: a mesh that has a picture of its own shows
     that and not its color. ]]
function Pieces.tint(piece: PVInstance, color: Color3, material: Enum.Material?)
	for _, part in parts(piece) do
		local look = part:FindFirstChildWhichIsA("SurfaceAppearance")
		if look then
			look:Destroy()
		end
		if part:IsA("MeshPart") then
			part.TextureID = ""
		end
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
	end
end

--[[ Out of a heap of blocks what is too thin to be seen. The holes of the pegboard alone are a hundred and
     twenty parts, and a phone draws every one of them for nothing. A modeled piece is one part and stays. ]]
function Pieces.thin(piece: PVInstance)
	if piece:IsA("BasePart") then
		return
	end
	for _, part in parts(piece) do
		if middleSide(part.Size) < SPECK then
			part:Destroy()
		end
	end
end

function Pieces.shadow(piece: PVInstance, casts: boolean)
	for _, part in parts(piece) do
		part.CastShadow = casts
	end
end

return Pieces
