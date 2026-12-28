--!strict
--[[
	Rig — a gun in the player's hands, as its pieces: what each is, where it lies when nothing
	moves it, and where it is now. And the arms, which go with some of them.

	The server marked the pieces (Shared/Util/GunPieces, Assets/ImportedModels). The kinds of guns
	beside this file say how far each of them is from its place, and this one puts it there.
	Everything is kept in the frame of the gun's pivot: barrel -Z, top +Y.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunParts = require(Shared.Util.GunParts)
local GunPieces = require(Shared.Util.GunPieces)
local SmithPieces = require(Shared.Util.SmithPieces)

local ViewmodelArms = require(script.Parent.Parent.ViewmodelArms)

local Rig = {}

export type Piece = {
	part: BasePart,
	rest: CFrame,
	-- What it turns about or slides along: the X of this. One that is only seen or not has its own place.
	axle: CFrame,
	-- How far it goes, as the server says: degrees, or studs at the size it is drawn in.
	reach: number,
	turns: boolean,
	-- How far it is from its place now, and as it was last put. Degrees or studs.
	at: number,
	put: number,
	-- Where a hand takes it. Of a bolt: it has its handle on it.
	knob: Vector3?,
	-- The lower end of a magazine that was made longer at the workbench (Util/GunParts).
	foot: Vector3?,
	-- The piece it goes along with.
	on: string?,
	-- A second motion, before the first: what it turns about, how far that goes, how far it is
	-- turned now and as it was last put, in degrees.
	spin: CFrame?,
	turned: number,
	spun: number,
	spunPut: number,
}

export type Limb = { part: BasePart, rest: CFrame }

export type Rig = {
	built: Model,
	pieces: { [string]: Piece },
	-- Parts that have no motion of their own and go with a piece: a light on a slide. `clear` is how
	-- much of it is seen through while it can be seen, and `added` one that was put on at the workbench.
	riders: { { part: BasePart, rest: CFrame, on: string, clear: number, added: boolean } },
	arm: { Limb },
	scale: number,
	-- Where on the gun the left hand is, and how far from there it is drawn now.
	hold: Vector3,
	hand: Vector3,
	-- The same of the right one, which leaves the grip for a bolt and for nothing else.
	rightArm: { Limb },
	rightHold: Vector3,
	rightHand: Vector3,
	-- Where a shell goes in, under a gun that is loaded one by one. And where a casing comes out.
	port: Vector3?,
	eject: Vector3?,
	-- The pieces by their names, whatever one of them goes along with before it.
	order: { string },
	-- Which of them were put somewhere else just now.
	stirred: { [string]: boolean },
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
	[GunPieces.Cylinder] = true,
	[GunPieces.Cover] = true,
	[GunPieces.Belt] = true,
	[GunPieces.Frizzen] = true,
	[GunPieces.Lever] = true,
	[GunPieces.Valve] = true,
})
local IDENTITY = CFrame.identity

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

-- The point that says where a fitted magazine ends, in the frame of the pivot, or nil for a gun's own.
function Rig.footOf(part: BasePart, pivot: CFrame): Vector3?
	local foot = part:FindFirstChild(GunParts.Foot)
	return if foot and foot:IsA("Attachment") then pivot:PointToObjectSpace(foot.WorldPosition) else nil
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
			local knob = part:FindFirstChild(GunPieces.Knob)
			local spin = part:FindFirstChild(GunPieces.Spin)
			local on = part:GetAttribute(GunPieces.On)
			pieces[name] = {
				part = part :: BasePart,
				rest = pivot:ToObjectSpace((part :: BasePart).CFrame),
				axle = pivot:ToObjectSpace(axle.WorldCFrame),
				reach = if turns then reach else reach * scale,
				turns = turns,
				at = 0,
				put = 0,
				knob = if knob and knob:IsA("Attachment")
					then pivot:PointToObjectSpace(knob.WorldPosition)
					else nil,
				foot = Rig.footOf(part :: BasePart, pivot),
				on = if typeof(on) == "string" then on else nil,
				spin = if spin and spin:IsA("Attachment") then pivot:ToObjectSpace(spin.WorldCFrame) else nil,
				turned = tonumber(part:GetAttribute(GunPieces.Turned)) or 0,
				spun = 0,
				spunPut = 0,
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
		rightArm = {},
		rightHold = Vector3.zero,
		rightHand = Vector3.zero,
		order = {},
		stirred = {},
		carried = {},
		carriedPut = {},
	}
	-- Whatever goes along with another one after that one. Two that go along with each other do not.
	local placed: { [string]: boolean } = {}
	for _ = 1, 4 do
		for name, piece in pieces do
			if not placed[name] and (not piece.on or not pieces[piece.on] or placed[piece.on]) then
				placed[name] = true
				table.insert(rig.order, name)
			end
		end
	end
	for name, piece in pieces do
		if not placed[name] or (piece.on and not pieces[piece.on]) then
			piece.on = nil
			if not placed[name] then
				table.insert(rig.order, name)
			end
		end
	end
	for _, part in built:GetDescendants() do
		local on = if part:IsA("BasePart") then part:GetAttribute(GunPieces.On) else nil
		local own = part:GetAttribute(GunPieces.Attribute)
		if
			typeof(on) == "string"
			and pieces[on]
			and not (own and pieces[own] and pieces[own].part == part)
		then
			free(part :: BasePart)
			table.insert(rig.riders, {
				part = part :: BasePart,
				rest = pivot:ToObjectSpace((part :: BasePart).CFrame),
				on = on,
				clear = (part :: BasePart).Transparency,
				added = part:GetAttribute(SmithPieces.Mark) ~= nil,
			})
		end
	end
	local support = built:FindFirstChild("Support", true)
	if support and support:IsA("Attachment") then
		rig.hold = pivot:PointToObjectSpace(support.WorldPosition)
	end
	local port = built:FindFirstChild(GunPieces.Port, true)
	if port and port:IsA("Attachment") then
		rig.port = pivot:PointToObjectSpace(port.WorldPosition)
	end
	local eject = built:FindFirstChild(GunPieces.Eject, true)
	if eject and eject:IsA("Attachment") then
		rig.eject = pivot:PointToObjectSpace(eject.WorldPosition)
	end
	for _, child in built:GetChildren() do
		if not child:IsA("BasePart") then
			continue
		end
		local limbs = if child:GetAttribute(ViewmodelArms.LeftArm)
			then rig.arm
			elseif child:GetAttribute(ViewmodelArms.RightArm) then rig.rightArm
			else nil
		if limbs then
			table.insert(limbs, { part = child, rest = pivot:ToObjectSpace(child.CFrame) })
		end
	end
	return rig
end

--[[ Shows a piece or takes it out of the picture, and what was put on it at the workbench with it: a
     long magazine that is gone leaves no foot in the air. ]]
function Rig.show(rig: Rig, name: string, seen: boolean)
	local piece = rig.pieces[name]
	local through = if seen then 0 else 1
	if not piece or piece.part.Transparency == through then
		return
	end
	piece.part.Transparency = through
	for _, rider in rig.riders do
		if rider.added and rider.on == name then
			rider.part.Transparency = if seen then rider.clear else 1
		end
	end
end

-- ── putting them ────────────────────────────────────────────────────────────

--[[ What takes a piece from its place to where it is now: `at` of its first motion if that is given,
     and without its second one if it is asked for `plain`. ]]
function Rig.moved(piece: Piece, at: number?, plain: boolean?): CFrame
	local far = at or piece.at
	local by = piece.axle
		* (if piece.turns then CFrame.Angles(math.rad(far), 0, 0) else CFrame.new(far, 0, 0))
		* piece.axle:Inverse()
	local spin = piece.spin
	if spin and piece.spun ~= 0 and not plain then
		by *= spin * CFrame.Angles(math.rad(piece.spun), 0, 0) * spin:Inverse()
	end
	return by
end

-- The same with what it goes along with, and what a hand does with that. Not what one does with itself.
function Rig.under(rig: Rig, name: string): CFrame
	local on = rig.pieces[name].on
	if not on then
		return IDENTITY
	end
	return Rig.under(rig, on) * (rig.carried[on] or IDENTITY) * Rig.moved(rig.pieces[on])
end

--[[ Puts every piece that has moved since the last time, and what rides on it. The rest have
     gone along with the model's pivot. ]]
function Rig.place(rig: Rig, pivot: CFrame)
	local stirred = rig.stirred
	for _, name in rig.order do
		local piece = rig.pieces[name]
		local carried = rig.carried[name] or IDENTITY
		stirred[name] = piece.at ~= piece.put
			or piece.spun ~= piece.spunPut
			or carried ~= (rig.carriedPut[name] or IDENTITY)
			or (piece.on ~= nil and stirred[piece.on])
		if stirred[name] then
			piece.put = piece.at
			piece.spunPut = piece.spun
			rig.carriedPut[name] = carried
			local by = Rig.under(rig, name) * carried * Rig.moved(piece)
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

--[[ An arm whose hand is `at` so far from where it holds the gun, while the gun itself is held
     `turn` and `place` away from the hip: it does not turn over with the gun. It comes from below as
     it always does, and its elbow stays behind when the hand goes somewhere. ]]
local function stretch(
	limbs: { Limb },
	pivot: CFrame,
	hold: Vector3,
	run: Vector3,
	at: Vector3,
	turn: CFrame,
	place: Vector3
)
	-- As it would look from the hip: how far the hand has gone, and from where the arm comes now.
	local gone = place + turn * (hold + at) - hold
	local was = run.Unit
	local now = (was * FOREARM - gone * (1 - ELBOW_FOLLOWS)).Unit
	local axis = was:Cross(now)
	local swing = if axis.Magnitude > 1e-4
		then CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(was:Dot(now), -1, 1)))
		else IDENTITY
	local by = pivot * CFrame.new(hold + at) * turn:Inverse() * swing * CFrame.new(-hold)
	for _, limb in limbs do
		limb.part.CFrame = by * limb.rest
	end
end

--[[ The left hand, `at` so far from where it holds the gun, in the gun's own frame, with `turn` and
     `place` as above. Without them it is only moved, which is right for an arm whose elbow is
     behind the gun and would come up through it. ]]
function Rig.reach(rig: Rig, pivot: CFrame, at: Vector3, turn: CFrame?, place: Vector3?)
	local before = rig.hand
	rig.hand = at
	if turn then
		stretch(rig.arm, pivot, rig.hold, ViewmodelArms.LeftRun, at, turn, place or Vector3.zero)
	elseif at ~= before then
		for _, limb in rig.arm do
			limb.part.CFrame = pivot * CFrame.new(at) * limb.rest
		end
	end
end

--[[ The right one, off the grip. On it it goes along with the gun like everything else, so one that
     has not left it and is not on its way back costs nothing. ]]
function Rig.reachRight(rig: Rig, pivot: CFrame, at: Vector3, turn: CFrame, place: Vector3)
	if at == Vector3.zero and rig.rightHand == Vector3.zero then
		return
	end
	rig.rightHand = at
	if at == Vector3.zero then
		for _, limb in rig.rightArm do
			limb.part.CFrame = pivot * limb.rest
		end
		return
	end
	--[[ On the grip the arm has turned over with the gun and here it does not, so it goes from the
	     one to the other with how far away the hand is. ]]
	local off = math.clamp(at.Magnitude / 0.35, 0, 1)
	local free = turn:Lerp(IDENTITY, 1 - off)
	stretch(rig.rightArm, pivot, rig.rightHold, ViewmodelArms.RightRun, at, free, place * off)
end

return Rig
