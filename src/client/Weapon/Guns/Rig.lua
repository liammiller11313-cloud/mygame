--!strict
--[[
	Rig — a gun in the player's hands, as its pieces: what each is, where it lies when nothing
	moves it, and where it is now. And the left arm, which goes with some of them.

	The server marked the pieces (Shared/Util/GunPieces, Assets/ImportedModels). The kinds of guns
	beside this file say how far each of them is from its place, and this one puts it there.
	Everything is kept in the frame of the gun's pivot: barrel -Z, top +Y.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local ViewmodelArms = require(script.Parent.Parent.ViewmodelArms)

local Rig = {}

export type Piece = {
	part: BasePart,
	rest: CFrame,
	-- What it turns about or slides along: the X of this.
	axle: CFrame,
	-- How far it goes, as the server says: degrees, or studs at the size it is drawn in.
	reach: number,
	turns: boolean,
	-- How far it is from its place now, and as it was last put. Degrees or studs.
	at: number,
	put: number,
}

export type Rig = {
	built: Model,
	pieces: { [string]: Piece },
	-- Parts that have no motion of their own and go with a piece: a light on a slide.
	riders: { { part: BasePart, rest: CFrame, on: string } },
	arm: { { part: BasePart, rest: CFrame } },
	scale: number,
	-- Where on the gun the left hand is, and how far from there it is drawn now.
	hold: Vector3,
	hand: Vector3,
	-- The pieces that also go where something else takes them: a magazine out of its well.
	carried: { [string]: CFrame },
	carriedPut: { [string]: CFrame },
}

local TURNS = table.freeze({
	[GunPieces.Barrels] = true,
	[GunPieces.HammerR] = true,
	[GunPieces.HammerL] = true,
	[GunPieces.Triggers] = true,
	[GunPieces.Hammer] = true,
	[GunPieces.Trigger] = true,
})

-- ── small tools for all of them ─────────────────────────────────────────────

function Rig.share(u: number, span: { number }): number
	return math.clamp((u - span[1]) / (span[2] - span[1]), 0, 1)
end

function Rig.smooth(a: number): number
	return a * a * (3 - 2 * a)
end

--[[ A quick push that fades: nothing before its moment, all of it a quarter of the way in, and
     nothing again `long` later. ]]
function Rig.bump(u: number, moment: number, long: number): number
	local a = (u - moment) / long
	if a <= 0 or a >= 1 then
		return 0
	end
	return if a < 0.25 then a * 4 else (1 - (a - 0.25) / 0.75) ^ 2
end

--[[ Where a track of keys stands at `u`. A key is its moment and then its numbers, and it goes
     from one to the next without a jerk at either. ]]
function Rig.along(track: { { number } }, u: number): { number }
	local last = track[1]
	for _, key in track do
		if u <= key[1] then
			local span = key[1] - last[1]
			local a = if span > 0 then Rig.smooth(math.clamp((u - last[1]) / span, 0, 1)) else 1
			local now = table.create(#key - 1)
			for i = 2, #key do
				now[i - 1] = last[i] + (key[i] - last[i]) * a
			end
			return now
		end
		last = key
	end
	return { table.unpack(last, 2) }
end

function Rig.toward(from: number, to: number, step: number): number
	return if math.abs(to - from) <= step then to else from + math.sign(to - from) * step
end

-- ── finding them ────────────────────────────────────────────────────────────

-- The server's welds. Nothing here hangs on them, and what moves goes its own way.
local function free(part: BasePart)
	for _, joint in part:GetChildren() do
		if joint:IsA("WeldConstraint") or joint:IsA("JointInstance") then
			joint:Destroy()
		end
	end
end

-- Looks a finished viewmodel over, its arms included. Nil for a gun nothing on which moves.
function Rig.build(built: Model): Rig?
	local pivot = built:GetPivot()
	local scale = built:GetScale()
	local pieces: { [string]: Piece } = {}
	local any = false
	for _, part in built:GetDescendants() do
		local name = if part:IsA("BasePart") then part:GetAttribute(GunPieces.Attribute) else nil
		local axle = if name then part:FindFirstChild(GunPieces.Axle) else nil
		if typeof(name) == "string" and axle and axle:IsA("Attachment") then
			local turns = TURNS[name] == true
			local reach = tonumber(part:GetAttribute(GunPieces.Reach)) or 0
			pieces[name] = {
				part = part :: BasePart,
				rest = pivot:ToObjectSpace((part :: BasePart).CFrame),
				axle = pivot:ToObjectSpace(axle.WorldCFrame),
				reach = if turns then reach else reach * scale,
				turns = turns,
				at = 0,
				put = 0,
			}
			any = true
			free(part :: BasePart)
		end
	end
	if not any then
		return nil
	end
	local rig: Rig = {
		built = built,
		pieces = pieces,
		riders = {},
		arm = {},
		scale = scale,
		hold = Vector3.zero,
		hand = Vector3.zero,
		carried = {},
		carriedPut = {},
	}
	for _, part in built:GetDescendants() do
		local on = if part:IsA("BasePart") then part:GetAttribute(GunPieces.On) else nil
		if typeof(on) == "string" and pieces[on] then
			free(part :: BasePart)
			table.insert(rig.riders, {
				part = part :: BasePart,
				rest = pivot:ToObjectSpace((part :: BasePart).CFrame),
				on = on,
			})
		end
	end
	local support = built:FindFirstChild("Support", true)
	if support and support:IsA("Attachment") then
		rig.hold = pivot:PointToObjectSpace(support.WorldPosition)
	end
	for _, child in built:GetChildren() do
		if child:IsA("BasePart") and child:GetAttribute(ViewmodelArms.LeftArm) then
			table.insert(rig.arm, { part = child, rest = pivot:ToObjectSpace(child.CFrame) })
		end
	end
	return rig
end

-- ── putting them ────────────────────────────────────────────────────────────

-- What takes a piece from its place to where it is now.
function Rig.moved(piece: Piece): CFrame
	return piece.axle
		* (if piece.turns then CFrame.Angles(math.rad(piece.at), 0, 0) else CFrame.new(piece.at, 0, 0))
		* piece.axle:Inverse()
end

--[[ Puts every piece that has moved since the last time, and what rides on it. The rest have
     gone along with the model's pivot. ]]
function Rig.place(rig: Rig, pivot: CFrame)
	for name, piece in rig.pieces do
		local carried = rig.carried[name] or CFrame.identity
		if piece.at ~= piece.put or carried ~= (rig.carriedPut[name] or CFrame.identity) then
			piece.put = piece.at
			rig.carriedPut[name] = carried
			local by = carried * Rig.moved(piece)
			piece.part.CFrame = pivot * by * piece.rest
			for _, rider in rig.riders do
				if rider.on == name then
					rider.part.CFrame = pivot * by * rider.rest
				end
			end
		end
	end
end

-- How long the arm is from the hand to its elbow, as first person draws it, and how much of the
-- hand's way the elbow goes along with.
local FOREARM = 1.7
local ELBOW_FOLLOWS = 0.35

--[[ The left hand, `at` so far from where it holds the gun, in the gun's own frame.

     With `turn` and `place`, how the gun is held away from the hip just now, the arm does not turn
     over with the gun: it comes from below as it always does, and its elbow stays behind when the
     hand goes somewhere. Without them it is only moved, which is right for an arm whose elbow is
     behind the gun and would come up through it. ]]
function Rig.reach(rig: Rig, pivot: CFrame, at: Vector3, turn: CFrame?, place: Vector3?)
	if #rig.arm == 0 or (not turn and at == rig.hand) then
		rig.hand = at
		return
	end
	rig.hand = at
	if not turn then
		for _, limb in rig.arm do
			limb.part.CFrame = pivot * CFrame.new(at) * limb.rest
		end
		return
	end
	-- As it would look from the hip: how far the hand has gone, and from where the arm comes now.
	local gone = (place or Vector3.zero) + turn * (rig.hold + at) - rig.hold
	local was = ViewmodelArms.LeftRun.Unit
	local now = (was * FOREARM - gone * (1 - ELBOW_FOLLOWS)).Unit
	local axis = was:Cross(now)
	local swing = if axis.Magnitude > 1e-4
		then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(was:Dot(now), -1, 1)))
		else CFrame.identity
	local by = pivot * CFrame.new(rig.hold + at) * turn:Inverse() * swing * CFrame.new(-rig.hold)
	for _, limb in rig.arm do
		limb.part.CFrame = by * limb.rest
	end
end

return Rig
