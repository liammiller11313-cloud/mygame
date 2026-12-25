--!strict
--[[
	Charm — what hangs from a gun and swings: a tag on a chain.

	It is one weight on a string that cannot stretch, worked out in the world, so it hangs down
	whichever way the gun is held, trails when somebody runs, and swings on when they stop. A shot
	throws the gun, and that is enough to have it jump.

	Two things are in its way. One that hangs at the side of a gun lies against it, and does not
	sink into it; and a magazine that goes past pushes the tag back, out of its way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Rig = require(script.Parent.Rig)

type Rig = Rig.Rig

local Charm = {}

--[[ How hard it is pulled down (what the world really pulls with would have it tremble), what the
     air takes from it in a second, how far from straight down it may swing, and in how small
     steps it is worked out. Beyond JUMP studs in one frame the hand was put somewhere else. ]]
local PULL = 34
local AIR = 1.6
local WIDEST = math.rad(75)
local STEP = 1 / 120
local MOST_STEPS = 6
local JUMP = 3
-- Further than this from the middle of the gun, in studs, it hangs at a side of it.
local BESIDE = 0.03
--[[ While the magazine is out by less than this share of its way it is next to the tag, which then
     hangs this much toward whoever holds the gun, of a string one long: 36 degrees behind the grip. ]]
local PASSING = 1.3
local ASIDE = math.sin(math.rad(36))

local state = {
	long = 0,
	-- The end of it, now and a step ago.
	at = Vector3.zero,
	was = Vector3.zero,
	fresh = true,
}

function Charm.clear()
	state.long = 0
	state.fresh = true
end

function Charm.fit(rig: Rig)
	Charm.clear()
	local piece = rig.pieces[GunPieces.Charm]
	if piece then
		-- Its weight is in the middle of what hangs.
		state.long = math.max((piece.rest.Position - piece.axle.Position).Magnitude, 0.02)
	end
end

-- The line `way`, leaning at least `least` toward `there`, and changed no more than it takes.
local function toward(way: Vector3, there: Vector3, least: number): Vector3
	local along = way:Dot(there)
	local across = way - there * along
	if along >= least or across.Magnitude < 1e-4 then
		return way
	end
	return across.Unit * math.sqrt(1 - least * least) + there * least
end

function Charm.step(rig: Rig, pivot: CFrame, dt: number)
	local piece = rig.pieces[GunPieces.Charm]
	if not piece or state.long <= 0 then
		return
	end
	local from = (pivot * piece.axle).Position
	local long = state.long
	local side = if math.abs(piece.axle.X) > BESIDE then math.sign(piece.axle.X) else 0
	local magazine = rig.pieces[GunPieces.Magazine]
	local out = if magazine
		then (rig.carried[GunPieces.Magazine] or CFrame.identity).Position.Magnitude
		else 0
	local passing = side == 0 and magazine ~= nil and out > 1e-3 and out < magazine.reach * PASSING
	local down = Vector3.new(0, -1, 0)
	if state.fresh or (from + down * long - state.at).Magnitude > JUMP then
		state.at = from + down * long
		state.was = state.at
		state.fresh = false
	end
	local steps = math.clamp(math.ceil(dt / STEP), 1, MOST_STEPS)
	local each = math.min(dt / steps, STEP * 2)
	local keep = math.exp(-AIR * each)
	for _ = 1, steps do
		local go = (state.at - state.was) * keep + down * (PULL * each * each)
		state.was = state.at
		local to = state.at + go - from
		-- Back onto its string, and never up over the gun.
		local way = if to.Magnitude > 1e-5 then to.Unit else down
		local lean = math.acos(math.clamp(way:Dot(down), -1, 1))
		if lean > WIDEST then
			local across = way - down * way:Dot(down)
			across = if across.Magnitude > 1e-5 then across.Unit else pivot.RightVector
			way = down * math.cos(WIDEST) + across * math.sin(WIDEST)
		end
		if side ~= 0 then
			way = toward(way, pivot.RightVector * side, 0)
		elseif passing then
			way = toward(way, pivot.ZVector, ASIDE)
		end
		state.at = from + way * long
	end
	-- It hangs along that line, and faces the way the gun does.
	local up = (from - state.at).Unit
	local right = pivot.RightVector
	right -= up * right:Dot(up)
	right = if right.Magnitude > 1e-3 then right.Unit else pivot.LookVector:Cross(up).Unit
	local frame = CFrame.fromMatrix(from, right, up, right:Cross(up))
	--[[ As it lies in the file it hangs straight down from its axle, and its own frame there is the
	     gun's. ]]
	local own = CFrame.new(piece.axle.Position):ToObjectSpace(piece.rest)
	piece.part.CFrame = frame * own
	-- One from the workbench can be several parts, and one of them glows.
	local by = piece.part.CFrame * piece.rest:Inverse()
	for _, rider in rig.riders do
		if rider.on == GunPieces.Charm then
			rider.part.CFrame = by * rider.rest
		end
	end
end

return Charm
