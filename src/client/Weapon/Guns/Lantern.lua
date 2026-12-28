--!strict
--[[
	Lantern — the street lantern at the end of the Lamplighter, in the player's own hands.

	It hangs from its ring by its own weight (Guns/Swing) with its panes and its fire, and it is the gauge
	of the gun: it burns a little lower with every flame that leaves it, sinks to a blue bead when the bottle
	is empty, goes out when that is unscrewed, and flares up when the new gas lights. Its light falls on
	whatever is near. How a drop of fire looks is Effects/LampFire's, which has the same one on a wall and
	in a teammate's hands.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GunPieces = require(Shared.Util.GunPieces)

local Client = script.Parent.Parent.Parent
local LampFire = require(Client.Effects.LampFire)
local UiMotion = require(Client.UI.UiMotion)
local Rig = require(script.Parent.Rig)
local Swing = require(script.Parent.Swing)

type Rig = Rig.Rig

local Lantern = {}

-- How far its light goes, and how strong that is: less than a flashlight, and warm.
local RANGE, BRIGHT = 14, 0.95
--[[ A shot takes this much of the flame for a moment, and it is back so fast. The new gas lights with this
     much more, and is quiet again so fast. In a second, both. ]]
local DIPS, RISES = 0.4, 7
local FLARES, CALMS = 0.85, 3.2
-- How fast it follows what is in the bottle.
local FOLLOWS = 9
-- How clear the panes are.
local PANE = 0.78

local state = {
	swing = nil :: Swing.Swing?,
	fire = nil :: LampFire.Fire?,
	light = nil :: PointLight?,
	-- Where the foot of the flame is, in the frame of the pivot.
	foot = Vector3.zero,
	level = 1,
	blue = 0,
	dip = 0,
	flare = 0,
	ammo = -1,
	progress = -1,
	clock = 0,
}

function Lantern.clear()
	if state.fire then
		LampFire.destroy(state.fire)
	end
	state.swing, state.fire, state.light = nil, nil, nil
	state.ammo, state.progress = -1, -1
	state.dip, state.flare = 0, 0
end

-- It hangs still when the gun comes back into the picture.
function Lantern.settle()
	if state.swing then
		Swing.rest(state.swing)
	end
end

--[[ What is on it, its own panes made so that one sees through them. Glass of the engine's own kind hides
     whatever else is clear behind it, and that is the flame. ]]
function Lantern.pane(part: BasePart)
	local picture = part:FindFirstChildOfClass("SurfaceAppearance")
	if picture then
		picture:Destroy()
	end
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(255, 226, 178)
	part.Transparency = PANE
	part.CastShadow = false
end

function Lantern.fit(rig: Rig, full: number)
	Lantern.clear()
	local pieces = rig.pieces
	local lantern = pieces[GunPieces.Lantern]
	if not lantern then
		return
	end
	local ring = lantern.axle.Position
	-- (Its weight is in the middle of what hangs under the ring.)
	state.swing = Swing.new(ring, (ring - lantern.rest.Position).Magnitude, Swing.LANTERN)
	state.level, state.blue, state.clock = 1, 0, 0

	local pane = pieces[GunPieces.Glass]
	if pane then
		Lantern.pane(pane.part)
	end
	local flame = pieces[GunPieces.Flame]
	local size: Vector3
	if flame then
		size = flame.part.Size
		state.foot = flame.rest.Position - Vector3.new(0, size.Y / 2, 0)
		-- What burns is made anew out of it, so that it can lick.
		flame.part.Transparency = 1
	else
		size = lantern.part.Size * Vector3.new(0.3, 0.36, 0.3)
		state.foot = lantern.rest.Position - Vector3.new(0, size.Y * 0.6, 0)
	end
	local fire = LampFire.new(rig.built, "FL_LanternFire", if flame then flame.part else nil, size)
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Color = LampFire.LIGHT
	light.Range = RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = fire.inner
	state.fire, state.light = fire, light
	state.ammo = full
end

function Lantern.isOn(): boolean
	return state.swing ~= nil
end

-- What takes everything that hangs on the ring to where it is, in the frame of the pivot.
local function hang(rig: Rig, pivot: CFrame, by: CFrame)
	for name, piece in rig.pieces do
		if name == GunPieces.Lantern or piece.on == GunPieces.Lantern or name == GunPieces.Glass then
			piece.part.CFrame = pivot * by * piece.rest
		end
	end
	for _, rider in rig.riders do
		if rider.on == GunPieces.Lantern then
			rider.part.CFrame = pivot * by * rider.rest
		end
	end
end

--[[ One frame, once the gun is where it is. `ammo` of `full` is in the bottle, `progress` how far a reload has
     got, or -1, and `aimed` how far it is at the eye. ]]
function Lantern.step(
	rig: Rig,
	pivot: CFrame,
	dt: number,
	ammo: number,
	full: number,
	progress: number,
	aimed: number
)
	local swing, fire, light = state.swing, state.fire, state.light
	if not swing or not fire or not light then
		return
	end
	local by = Swing.step(swing, pivot, dt, aimed, UiMotion.isReduced())
	hang(rig, pivot, by)

	-- ── the flame ───────────────────────────────────────────────────────────
	if ammo < state.ammo and progress < 0 then
		state.dip = 1
	end
	if progress >= LampFire.LIT and state.progress < LampFire.LIT and state.progress >= 0 then
		-- (It lights at once: gas does not come up slowly.)
		state.flare, state.level = 1, 0.9
	end
	state.ammo, state.progress = ammo, progress
	local level, blue = LampFire.levelOf(ammo, full)
	if progress >= LampFire.LIT then
		level, blue = 1, 0
	elseif progress >= LampFire.OUT then
		level, blue = 0, 0
	end
	local follows = math.min(dt * FOLLOWS, 1)
	state.level += (level - state.level) * follows
	state.blue += (blue - state.blue) * follows
	state.dip *= math.exp(-RISES * dt)
	state.flare *= math.exp(-CALMS * dt)
	state.clock += dt
	local calm = if UiMotion.isReduced() then 0.35 else 1
	local burns = state.level * (1 - DIPS * calm * state.dip) + FLARES * calm * state.flare
	local lean = pivot:VectorToObjectSpace(Vector3.yAxis)
	-- (Fire goes up, whichever way its lantern hangs. Most of the way: it is behind panes.)
	local up = (by.UpVector + lean).Unit
	local foot = by * state.foot
	local right = Vector3.zAxis:Cross(up)
	right = if right.Magnitude > 1e-3 then right.Unit else Vector3.xAxis
	local frame = pivot * CFrame.fromMatrix(foot, right, up, right:Cross(up))
	LampFire.put(fire, frame, burns, state.blue, state.clock)
	light.Color = LampFire.color(state.blue)
	light.Brightness = BRIGHT * LampFire.bright(fire, burns, state.blue, state.clock)
	light.Enabled = light.Brightness > 0.01
end

-- Where its flame is, in the world: a shot comes from there. Nil when nothing hangs there.
function Lantern.mouth(pivot: CFrame): Vector3?
	local swing = state.swing
	return if swing then pivot * swing.by * state.foot else nil
end

-- What a test asks for: how much it burns, how blue that is, and how far it swings, in degrees.
function Lantern.reading(): (number, number, number)
	return state.level, state.blue, if state.swing then Swing.off(state.swing) else 0
end

return Lantern
