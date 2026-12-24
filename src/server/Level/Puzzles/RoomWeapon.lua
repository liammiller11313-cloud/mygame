--!strict
--[[
	RoomWeapon — the weapon that lies in a loot room, as everybody holds it.

	That one is part of the map: its owner put their own model there. Once the same weapon has a model
	made for this game (Assets/ImportedModels) that is the one in everybody's hands, and its owner wants
	it to be the one in the room as well: "have your model place its physical spot in the lootroom. Same
	for all loot room weapons."

	So it takes that spot: the same middle, pointing the same way, the same side up, as long as the other
	one was, and resting on whatever that rested on. Which way theirs points is read off it by the rule
	every place that draws a gun goes by (Util/ModelFacing), so it does not matter how it was laid down.

	The other one is gone from the running game only, which is a copy. Nobody who has not imported a new
	one sees any of this, and with the import taken out of the folder theirs lies there again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)
local ModelFacing = require(Shared.Util.ModelFacing)
local Registry = require(Shared.Util.Registry)
local WeaponConfig = require(Shared.Config.WeaponConfig)

local RoomWeapon = {}

-- It is made as long as theirs. Further off than this from its own size, theirs was not read right.
local LEAST, MOST = 0.3, 3
-- How far down the top of a gun looks when that cannot be how anybody would lay one.
local ON_ITS_BACK = -0.7

local function isSeen(part: BasePart): boolean
	return part.Transparency < 0.98
end

-- How low the lowest thing one can see of it is, in the world.
local function lowest(model: Model): number
	local low = math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and isSeen(part) then
			local turn, half = part.CFrame.Rotation, part.Size / 2
			local reach = math.abs(turn.XVector.Y) * half.X
				+ math.abs(turn.YVector.Y) * half.Y
				+ math.abs(turn.ZVector.Y) * half.Z
			low = math.min(low, part.Position.Y - reach)
		end
	end
	return low
end

-- A room's weapon can be one mesh by itself: a model round it, to read it by.
local function asModel(theirs: Instance): (Model?, boolean)
	if theirs:IsA("Model") then
		return theirs, false
	end
	local round = Instance.new("Model")
	local copy = theirs:Clone()
	copy.Parent = round
	return round, true
end

--[[ Puts the new model of `itemId` where `theirs` is, and answers it. Nil, and nothing done, when that
     weapon has none, or when what lies there is one already. ]]
function RoomWeapon.stand(theirs: Instance, itemId: string): Model?
	local factory: any = Registry.find("PlaceholderFactory")
	local definition = WeaponConfig.get(itemId)
	if not factory or not definition or theirs:GetAttribute(GunPieces.Made) == true then
		return nil
	end
	local ours: Model? = factory:buildWeaponModel(itemId)
	if not ours then
		return nil
	elseif ours:GetAttribute(GunPieces.Made) ~= true then
		ours:Destroy()
		return nil
	end

	local lying, wrapped = asModel(theirs)
	local was = lying and ModelFacing.read(lying, definition.modelRotation)
	local is = ModelFacing.read(ours)
	local low, high = Vector3.zero, Vector3.zero
	if lying and was then
		low, high = ModelFacing.extents(lying, was.frame, isSeen)
	end
	local long = high.Z - low.Z
	if not lying or not was or not is or low.X > high.X or long < 0.1 then
		if wrapped and lying then
			lying:Destroy()
		end
		ours:Destroy()
		return nil
	end

	local own, top = ModelFacing.extents(ours, is.frame, isSeen)
	ours:ScaleTo(ours:GetScale() * math.clamp(long / math.max(top.Z - own.Z, 0.1), LEAST, MOST))
	is = ModelFacing.read(ours) :: ModelFacing.Reading
	own, top = ModelFacing.extents(ours, is.frame, isSeen)
	-- Middle on middle, in the way theirs lies. And then on the same floor: they are not equally thick.
	local spot = was.frame * CFrame.new((low + high) / 2)
	if spot.UpVector.Y < ON_ITS_BACK then
		-- (Nobody lays a gun on its back. That one was built upside down.)
		spot *= CFrame.Angles(0, 0, math.pi)
	end
	ours:PivotTo(spot * CFrame.new(-(own + top) / 2) * is.frame:Inverse() * ours:GetPivot())
	ours:PivotTo(ours:GetPivot() + Vector3.new(0, lowest(lying) - lowest(ours), 0))

	-- A lamp its owner hung on theirs is there for the room.
	local host = ours.PrimaryPart or ours:FindFirstChildWhichIsA("BasePart", true)
	for _, item in theirs:GetDescendants() do
		if item:IsA("Light") and host then
			item:Clone().Parent = host
		end
	end
	ours.Name = theirs.Name
	ours.Parent = theirs.Parent
	if wrapped then
		lying:Destroy()
	end
	theirs:Destroy()
	return ours
end

return RoomWeapon
