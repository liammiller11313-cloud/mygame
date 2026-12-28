--!strict
--[[
	TubeLoad — a launcher that is not one of ours, made ready to be seen empty and seen loaded.

	The launchers in this place are their owner's own models. Nothing on them is told what it is, so
	Staged had nothing to play and their rocket stood in the front the whole time. Here the copy in the
	player's hands gets what a launcher made for the game brings along: its round as a piece called
	Rocket, lying in the muzzle, with the way it goes in and the place a hand takes it. From there on
	it is loaded like one of ours (Guns/Plays): the hand brings the round up from below, nose first
	to the front, and pushes it in, and while the launcher is empty there is none.

	What the round is, and where, is Shared/Util/Warhead's to say: the rocket that was built into the
	model, or a tiny Wally in its stead.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)
local Warhead = require(Shared.Util.Warhead)

local ViewmodelArms = require(script.Parent.Parent.ViewmodelArms)

local TubeLoad = {}

-- How far out it is brought before it is pushed in, in its own lengths.
local OUT = 1.1
-- How much of a hand's thickness is under the round, and how far behind its middle the fingers end.
local UNDER, BEHIND = 0.35, 0.1

local function isArm(part: BasePart): boolean
	return part:GetAttribute(ViewmodelArms.LeftArm) == true
		or part:GetAttribute(ViewmodelArms.RightArm) == true
end

--[[ Where the left hand holds the gun, in the frame of the pivot, and how thick that hand is: the end of
     the arm that is furthest forward. An arm lies with its fingers at -Y (ViewmodelArms). ]]
local function handOf(built: Model, pivot: CFrame): (Vector3?, number)
	local at: Vector3?, thick = nil, 0
	for _, part in built:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute(ViewmodelArms.LeftArm) == true then
			local ends = if part.Name == "FL_Hand" or part.Name == "FL_Forearm"
				then part.Position
				else part.CFrame * Vector3.new(0, -part.Size.Y / 2, 0)
			local here = pivot:PointToObjectSpace(ends)
			if not at or here.Z < at.Z then
				at, thick = here, math.min(part.Size.X, part.Size.Z)
			end
		end
	end
	return at, thick
end

--[[ Readies a finished viewmodel, its arms included, whose pivot is the gun's own frame. Does nothing
     for a gun with a Rocket of its own, or one that has none to show. ]]
function TubeLoad.ready(built: Model, weaponId: string)
	for _, part in built:GetDescendants() do
		if part:GetAttribute(GunPieces.Attribute) ~= nil then
			return
		end
	end
	local pivot, scale = built:GetPivot(), built:GetScale()
	local seat = Warhead.seatOf(built, pivot, function(part: BasePart): boolean
		return not isArm(part)
	end, weaponId)
	if not seat then
		return
	end
	local parts = seat.own
	local round = Warhead.instead(weaponId, seat.long)
	if round then
		for _, part in seat.own do
			Warhead.showPart(part, false)
		end
		parts = {}
		round:PivotTo(seat.at)
		for _, part in round:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				table.insert(parts, part)
			elseif part:IsA("JointInstance") or part:IsA("WeldConstraint") then
				part:Destroy()
			end
		end
		round.Parent = built
	end

	local body: BasePart? = nil
	local volume, lowest = -1, math.huge
	local inverse = seat.at:Inverse()
	for _, part in parts do
		local size = part.Size
		if size.X * size.Y * size.Z > volume then
			body, volume = part, size.X * size.Y * size.Z
		end
		local turn, half = inverse * part.CFrame, size / 2
		lowest = math.min(
			lowest,
			turn.Y
				- math.abs(turn.XVector.Y) * half.X
				- math.abs(turn.YVector.Y) * half.Y
				- math.abs(turn.ZVector.Y) * half.Z
		)
	end
	if not body then
		return
	end

	body:SetAttribute(GunPieces.Attribute, GunPieces.Rocket)
	body:SetAttribute(GunPieces.Reach, seat.long * OUT / scale)
	for _, part in parts do
		if part ~= body then
			part:SetAttribute(GunPieces.On, GunPieces.Rocket)
		end
	end
	-- Its way out is the X of this: ahead.
	local axle = Instance.new("Attachment")
	axle.Name = GunPieces.Axle
	axle.Parent = body
	axle.WorldCFrame = seat.at * CFrame.Angles(0, math.rad(90), 0)

	local hand, thick = handOf(built, pivot)
	local knob = Instance.new("Attachment")
	knob.Name = GunPieces.Knob
	knob.Parent = body
	knob.WorldCFrame = seat.at * CFrame.new(0, lowest - thick * UNDER, seat.long * BEHIND)
	if hand then
		local support = Instance.new("Attachment")
		support.Name = "Support"
		support.Parent = body
		support.WorldCFrame = pivot * CFrame.new(hand)
	end
end

return TubeLoad
