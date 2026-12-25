--!strict
--[[
	Held — how large a gun with a stock is in the player's own hands, and how near.

	Any other model is drawn as long as its class is (ViewmodelController.fitScale), because
	nobody knows how long it was meant to be, or where on it the hand goes. A rifle came out two
	studs long that way, between hands that were half as long as it was: the hand on the grip
	covered the receiver, which is the part there is something to see on.

	The guns made for this game are as long as the real ones, and the middle of their space is the
	middle of the hand (models/README.md). So the ones that go to a shoulder are drawn at the size
	of the hands that hold them, and near enough for the end of the stock to run out of the
	picture. A pistol, and a gun whose stock is cut off or folded, has nothing behind the hand:
	its class is right about it, and it is drawn just as long as that says. (fitScale leaves alone what is nearly
	right. That is for models of unknown size: beside the other pistols the Glock was a third too large.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)
local ModelFacing = require(Shared.Util.ModelFacing)

local Held = {}

export type Pose = { hip: Vector3, aim: Vector3, tilt: number, length: number, most: number? }

-- Of its full size: a hand as wide as first person draws it is some nine centimetres at that.
local SCALE = 0.56
-- Its place at the hip, as a share of its class's: at the same angle from the eye, and nearer.
local NEARER = 0.72
-- With this much behind the middle of the hand, in studs at its full size, it goes to a shoulder.
local STOCK = 0.9

local function made(built: Model): boolean
	for _, part in built:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute(GunPieces.Attribute) ~= nil then
			return true
		end
	end
	return false
end

--[[ Sizes `built` and answers how it is held, or nil when that is its class's business. Its
     pivot is its grip, barrel -Z and top +Y, and nothing has scaled it yet. ]]
function Held.fit(built: Model, pose: Pose): Pose?
	if not made(built) then
		return nil
	end
	-- By the gun alone: whatever is screwed to its muzzle, the hand that holds it is the same.
	local low, high = ModelFacing.extents(built, built:GetPivot(), ModelFacing.isOwn)
	if high.Z < STOCK * built:GetScale() then
		local _, size = ModelFacing.ownBox(built)
		local longest = math.max(size.X, size.Y, size.Z)
		if longest > 1e-3 then
			built:ScaleTo(built:GetScale() * pose.length / longest)
		end
		return nil
	end
	built:ScaleTo(SCALE)
	return {
		hip = pose.hip * NEARER,
		aim = pose.aim,
		tilt = pose.tilt,
		length = (high.Z - low.Z) * SCALE,
	}
end

--[[ The same hold with a sight on it that is looked through. `view` is how far the plain gun zooms in when
     it is aimed, in degrees.

     An aimed gun is pushed out by as much as aiming zooms in, so it keeps the size it has at the hip
     (ViewmodelController): right for open sights, which are looked over. A glass kept at that size was a
     hole like a thumbnail on a phone. So it goes out as far as the plain gun does and no further, and what
     the sight zooms on top of that makes it larger, a prism the most. Never nearer than the plain gun is,
     or the lens cuts its stock open. A pose of its own comes back: a class's is every gun's. ]]
function Held.toTheGlass(pose: Pose, view: number): Pose
	local near = table.clone(pose)
	near.most = math.tan(math.rad(35)) / math.tan(math.rad(math.min(view, 70)) * 0.5)
	return near
end

return Held
