--!strict
--[[
	Warhead — what looks out of the front of a launcher, and whether anything does.

	The launchers of this place are their owner's own models, and each was built with its rocket in it.
	So a launcher looked loaded all the time: fired, empty, or with the next one already in the hand.
	Nobody touches the models. In every copy that is held, the rocket is found, and it is there while
	the launcher is loaded and gone while it is not. For the RPG-7 Walrus Spec it never is: a tiny
	Wally looks out in its stead ("make sure it shoots out tiny wally's as its rockets").

	── HOW IT IS FOUND ─────────────────────────────────────────────────────────
	Not by a name, because nobody knows what the pieces are called. It is green, on a gun that is steel
	and wood, and it stands at the very front. Whatever is further forward than all of the green is its
	tip. A launcher with nothing like that at its front has no rocket of its own to hide, and then
	Wally is put over the front of it, a little of him inside.

	Both sides ask here: Weapon/Guns/Loaded for the player's own hands, and CarryVisualService for the
	gun everybody else sees.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AmmoConfig = require(Shared.Config.AmmoConfig)
local Enums = require(Shared.Enums)
local GunPieces = require(Shared.Util.GunPieces)
local ModelFacing = require(Shared.Util.ModelFacing)

local Warhead = {}

--[[ A launcher whose round is a piece with a name (Util/GunPieces) is not guessed at, and one that shows
     nothing of what it fires has none to look for. ]]
local PIECE: { [string]: string } = table.freeze({
	[Enums.Weapon.FourthOfJuly] = GunPieces.Magazine,
})
local NONE: { [string]: boolean } = table.freeze({
	[Enums.Weapon.Lamplighter] = true,
})

-- How much greener than red and than blue it has to be. And brighter than black, which is no color.
local GREENER, DARKEST = 1.18, 0.12
-- The share of the gun, from its front, it lies in, and how near to the very end its own front is.
local FRONT, AT_THE_END = 0.45, 0.12
-- With no rocket to go by: how long Wally is, as a share of the gun, and how much of him is ahead of it.
local COVERS, AHEAD = 0.26, 0.55

-- On a copy that has a Wally in its front (Warhead.dress). His parts are in a model of this name.
local ROUND = "FL_Round"
local MARK = "FL_LoadedRound"

--[[ Where a round is in a launcher: its middle with its nose at -Z, how long it is, and the parts of the
     launcher's own one, or none. ]]
export type Seat = { at: CFrame, long: number, own: { BasePart } }

local function isGreen(color: Color3): boolean
	return color.G > DARKEST and color.G > color.R * GREENER and color.G > color.B * GREENER
end

local function isSeen(part: BasePart): boolean
	return part.Transparency < 0.98
end

--[[ The seat of `model`, whose barrel is -Z of `frame` and whose top is +Y. `only` says which of its
     parts are the gun. Nil for one with nothing in it anybody could see, and for `weaponId`s that never have. ]]
function Warhead.seatOf(
	model: Model,
	frame: CFrame,
	only: ((part: BasePart) -> boolean)?,
	weaponId: string?
): Seat?
	if weaponId and NONE[weaponId] then
		return nil
	end
	local piece = if weaponId then PIECE[weaponId] else nil
	if piece then
		local named: { BasePart } = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute(GunPieces.Attribute) == piece then
				table.insert(named, part)
			end
		end
		if #named == 0 then
			return nil
		end
		local from, to = ModelFacing.extents(model, frame, function(part: BasePart)
			return table.find(named, part) ~= nil
		end)
		return { at = frame * CFrame.new((from + to) / 2), long = to.Z - from.Z, own = named }
	end
	local function counts(part: BasePart): boolean
		return isSeen(part) and (only == nil or only(part))
	end
	local low, high = ModelFacing.extents(model, frame, counts)
	if low.X > high.X then
		return nil
	end
	local long = high.Z - low.Z
	local own: { [BasePart]: boolean } = {}
	local tip = math.huge
	local inverse = frame:Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and counts(part) and isGreen(part.Color) then
			local z = (inverse * part.Position).Z
			if z < low.Z + long * FRONT then
				own[part] = true
				tip = math.min(tip, z)
			end
		end
	end
	if next(own) then
		-- What stands before the foremost of it is its fuse. Of the rest only what is right at the end.
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and counts(part) and (inverse * part.Position).Z < tip then
				own[part] = true
			end
		end
		local from, to = ModelFacing.extents(model, frame, function(part: BasePart)
			return own[part] == true
		end)
		if from.Z <= low.Z + long * AT_THE_END then
			local parts: { BasePart } = {}
			for part in own do
				table.insert(parts, part)
			end
			return { at = frame * CFrame.new((from + to) / 2), long = to.Z - from.Z, own = parts }
		end
	end
	local bore = ModelFacing.bore(model, frame)
	local middle = if bore then bore else Vector3.new((low.X + high.X) / 2, (low.Y + high.Y) / 2, low.Z)
	local covers = long * COVERS
	return {
		at = frame * CFrame.new(middle.X, middle.Y, low.Z + covers * (0.5 - AHEAD)),
		long = covers,
		own = {},
	}
end

--[[ What `weaponId` is loaded with instead of the round that was built into its model, as a model `long`
     studs from nose to tail with its pivot in its middle and its nose at -Z. Nil for one that has its own. ]]
function Warhead.instead(weaponId: string, long: number): Model?
	if weaponId ~= Enums.Weapon.RPG7WalrusSpec then
		return nil
	end
	local definition = AmmoConfig.magazineFor(weaponId)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ammo = assets and assets:FindFirstChild(AmmoConfig.FolderName)
	local group = ammo and ammo:FindFirstChild(AmmoConfig.MagazineFolder)
	local template = group and definition and group:FindFirstChild(definition.model)
	if not template or not template:IsA("Model") then
		return nil
	end
	local round = template:Clone()
	round.Name = ROUND
	-- By the middle of its box, and the way its maker said: his nose is at -Z (AmmoConfig.NoseAttribute).
	local turn = round:GetPivot().Rotation
	round.PrimaryPart = nil
	round.WorldPivot = turn
	local box, size = round:GetBoundingBox()
	if round:GetAttribute(AmmoConfig.NoseAttribute) ~= true then
		if size.X > size.Z and size.X >= size.Y then
			turn *= CFrame.Angles(0, math.rad(90), 0)
		elseif size.Y > size.Z then
			turn *= CFrame.Angles(math.rad(-90), 0, 0)
		end
	end
	round.WorldPivot = CFrame.new(box.Position) * turn
	round:ScaleTo(round:GetScale() * long / math.max(size.X, size.Z, size.Y, 0.01))
	return round
end

local said: { [string]: boolean } = {}

-- Whether a part can be seen, with whatever picture is on it.
function Warhead.showPart(part: BasePart, visible: boolean, clear: number?)
	local through = if visible then clear or 0 else 1
	if part.Transparency ~= through then
		part.Transparency = through
		for _, child in part:GetChildren() do
			if child:IsA("Decal") then
				child.Transparency = through
			end
		end
	end
end

--[[ Makes the copy of `weaponId` a survivor is seen with ready to be loaded and empty. Before its parts
     are welded together: what is put in is one of them from then on. ]]
function Warhead.dress(model: Model, weaponId: string)
	local reading = ModelFacing.read(model)
	local seat = if reading then Warhead.seatOf(model, reading.frame, nil, weaponId) else nil
	if not seat then
		return
	end
	local round = Warhead.instead(weaponId, seat.long)
	if not round then
		for _, part in seat.own do
			part:SetAttribute(MARK, part.Transparency)
		end
		return
	end
	if #seat.own == 0 and not said[weaponId] then
		said[weaponId] = true
		print(
			string.format(
				"[Warhead] no green rocket at the front of the model of %s, so a tiny Wally covers its front",
				weaponId
			)
		)
	end
	for _, part in seat.own do
		Warhead.showPart(part, false)
	end
	round:PivotTo(seat.at)
	for _, part in round:GetDescendants() do
		if part:IsA("BasePart") then
			part:SetAttribute(MARK, part.Transparency)
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
		elseif part:IsA("JointInstance") or part:IsA("WeldConstraint") then
			part:Destroy()
		end
	end
	round.Parent = model
end

-- Loaded, or empty. Costs one walk over a gun that has no such thing, and only at a shot or a reload.
function Warhead.show(model: Model, loaded: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local clear = part:GetAttribute(MARK)
			if typeof(clear) == "number" then
				Warhead.showPart(part, loaded, clear)
			end
		end
	end
end

return Warhead
