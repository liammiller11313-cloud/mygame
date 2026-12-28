--!strict
--[[
	Porch — what moves on the Fourth of July in the player's own hands, besides its reload (Guns/Plays): the
	string of firecrackers that swings from its knot, the smoke that stands in the mouth of the tube after a
	shot, and the spare rockets on its back. With fewer of them left than there are straps for one sees them
	go, so a look at the gun says when it is nearly over.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Client = script.Parent.Parent.Parent
local UiMotion = require(Client.UI.UiMotion)
local Rig = require(script.Parent.Rig)
local Swing = require(script.Parent.Swing)

type Rig = Rig.Rig

local Porch = {}

-- How long the mouth smokes after a shot, in seconds.
local SMOKES = 1.4
-- From when to when in a reload the strap a rocket was taken from is empty, though there are more in the pack.
local TAKEN, REFILLED = 0.32, 0.55

local state = {
	swing = nil :: Swing.Swing?,
	smoke = nil :: ParticleEmitter?,
	ammo = -1,
	smokes = 0,
}

function Porch.clear()
	if state.smoke then
		state.smoke:Destroy()
	end
	state.swing, state.smoke = nil, nil
	state.ammo, state.smokes = -1, 0
end

function Porch.settle()
	if state.swing then
		Swing.rest(state.swing)
	end
	state.smokes = 0
end

function Porch.fit(rig: Rig)
	Porch.clear()
	local crackers = rig.pieces[GunPieces.Crackers]
	if not crackers then
		return
	end
	local knot = crackers.axle.Position
	state.swing = Swing.new(knot, (knot - crackers.rest.Position).Magnitude, Swing.CRACKERS)
	local mouth = rig.built:FindFirstChild("Muzzle", true)
	if mouth and mouth:IsA("Attachment") then
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "FL_PorchSmoke"
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(214, 206, 198), Color3.fromRGB(120, 118, 122))
		smoke.Size =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.55) })
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(0.2, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Lifetime = NumberRange.new(0.7, 1.1)
		smoke.Rate = 9
		smoke.Speed = NumberRange.new(0.2, 0.5)
		smoke.SpreadAngle = Vector2.new(25, 25)
		smoke.Acceleration = Vector3.new(0, 0.9, 0)
		smoke.RotSpeed = NumberRange.new(-40, 40)
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.LightInfluence = 1
		smoke.LockedToPart = false
		smoke.Enabled = false
		smoke.Parent = mouth
		state.smoke = smoke
	end
end

function Porch.isOn(): boolean
	return state.swing ~= nil
end

--[[ One frame, once the gun is where it is: `ammo` is what is in the tube, `progress` how far a reload has got,
     or -1, `reserve` how many rockets are left, or -1 for any number, `aimed` how far it is at the eye. ]]
function Porch.step(
	rig: Rig,
	pivot: CFrame,
	dt: number,
	ammo: number,
	progress: number,
	reserve: number,
	aimed: number
)
	local swing = state.swing
	if not swing then
		return
	end
	local by = Swing.step(swing, pivot, dt, aimed, UiMotion.isReduced())
	local crackers = rig.pieces[GunPieces.Crackers]
	crackers.part.CFrame = pivot * by * crackers.rest
	for _, rider in rig.riders do
		if rider.on == GunPieces.Crackers then
			rider.part.CFrame = pivot * by * rider.rest
		end
	end

	if state.ammo >= 0 and ammo < state.ammo then
		state.smokes = SMOKES
	end
	state.ammo = ammo
	local smoke = state.smoke
	if smoke then
		state.smokes = if progress >= 0 then 0 else math.max(state.smokes - dt, 0)
		local on = state.smokes > 0
		if smoke.Enabled ~= on then
			smoke.Enabled = on
		end
	end

	local last = if reserve < 0 then GunPieces.Spares else math.clamp(reserve, 1, GunPieces.Spares)
	local more = reserve < 0 or reserve > GunPieces.Spares
	for i = 1, GunPieces.Spares do
		local there = reserve < 0 or reserve >= i
		if there and i == last and progress >= TAKEN then
			there = more and progress >= REFILLED
		end
		Rig.show(rig, GunPieces.Spare .. i, there)
	end
end

-- What a test asks for: how far the string swings, in degrees.
function Porch.reading(): number
	return if state.swing then Swing.off(state.swing) else 0
end

return Porch
