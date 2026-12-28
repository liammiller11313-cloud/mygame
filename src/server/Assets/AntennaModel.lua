--!strict
--[[
	AntennaModel — the field antenna in the middle of THE SIGNAL's circle (Events/Jobs/Signal).

	A radio in an olive case on the floor, a mast on three legs over it and three bars across its top, the way a field
	antenna is put up in a hurry. The lamp on the case is the only light, amber, and small: it says where the thing is at
	night and lights nothing else up.

	Every part is anchored, collides with nothing, answers no raycast and takes no touch: people fight standing in it.
	Nothing runs at require time.
]]

local AntennaModel = {}

local MATERIAL = Enum.Material

local STEEL = Color3.fromRGB(116, 116, 112)
local DARK = Color3.fromRGB(38, 38, 36)
local OLIVE = Color3.fromRGB(82, 86, 58)
local AMBER = Color3.fromRGB(255, 176, 72)

local TALL = 5.6
local LEGS = 3
local LEG_UP, LEG_OUT = 2.2, 1.3 -- where a leg meets the mast, and how far out its foot is
local BARS = table.freeze({ 2.6, 2, 1.4 })

-- The lamp on the case, for whoever makes it blink.
export type Antenna = { model: Model, lamp: BasePart, light: PointLight }

local function part(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Size = size
	piece.CFrame = frame
	piece.Color = color
	piece.Material = material
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	return piece
end

-- `at` is the floor under it. `turn` in radians.
function AntennaModel.build(at: Vector3, turn: number): Antenna
	local model = Instance.new("Model")
	model.Name = "Antenna"
	local base = CFrame.new(at) * CFrame.Angles(0, turn, 0)

	local mast =
		part("Mast", Vector3.new(0.18, TALL, 0.18), base * CFrame.new(0, TALL / 2, 0), STEEL, MATERIAL.Metal)
	mast.Parent = model
	for leg = 1, LEGS do
		local way = CFrame.Angles(0, leg / LEGS * math.pi * 2, 0)
		local foot, top = base * way * Vector3.new(0, 0, LEG_OUT), base * Vector3.new(0, LEG_UP, 0)
		local rod = part(
			"Leg",
			Vector3.new(0.12, 0.12, (top - foot).Magnitude),
			CFrame.lookAt((foot + top) / 2, top),
			STEEL,
			MATERIAL.Metal
		)
		rod.Parent = model
	end
	for index, wide in BARS do
		local bar = part(
			"Bar",
			Vector3.new(wide, 0.1, 0.1),
			base * CFrame.new(0, TALL - 0.2 - (index - 1) * 0.5, 0),
			STEEL,
			MATERIAL.Metal
		)
		bar.Parent = model
	end

	local case = base * CFrame.new(0.95, 0, 0.5) * CFrame.Angles(0, math.rad(24), 0)
	part("Case", Vector3.new(1.5, 0.95, 0.8), case * CFrame.new(0, 0.475, 0), OLIVE, MATERIAL.Metal).Parent =
		model
	part("Panel", Vector3.new(1.3, 0.7, 0.06), case * CFrame.new(0, 0.5, 0.42), DARK, MATERIAL.SmoothPlastic).Parent =
		model
	for index, across in { -0.45, -0.15 } do
		local size = if index == 1 then 0.26 else 0.18
		part(
			"Dial",
			Vector3.new(size, size, 0.08),
			case * CFrame.new(across, 0.62, 0.48),
			STEEL,
			MATERIAL.Metal
		).Parent =
			model
	end
	part(
		"Speaker",
		Vector3.new(0.5, 0.42, 0.05),
		case * CFrame.new(0.32, 0.5, 0.46),
		STEEL,
		MATERIAL.DiamondPlate
	).Parent =
		model
	part(
		"Handle",
		Vector3.new(0.7, 0.07, 0.1),
		case * CFrame.new(-0.2, 1.08, 0),
		DARK,
		MATERIAL.SmoothPlastic
	).Parent =
		model
	-- The cable, from the back of the case up to the mast.
	local plug, clip = case * Vector3.new(-0.6, 0.8, -0.38), base * Vector3.new(0, 1.9, 0)
	part(
		"Cable",
		Vector3.new(0.07, 0.07, (clip - plug).Magnitude),
		CFrame.lookAt((plug + clip) / 2, clip),
		DARK,
		MATERIAL.SmoothPlastic
	).Parent =
		model
	local lamp =
		part("Lamp", Vector3.new(0.22, 0.16, 0.22), case * CFrame.new(0.5, 1.02, 0), AMBER, MATERIAL.Neon)
	lamp.Parent = model

	local light = Instance.new("PointLight")
	light.Name = "FL_AntennaLight"
	light.Color = AMBER
	light.Range = 14
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = lamp

	model.PrimaryPart = mast
	return { model = model, lamp = lamp, light = light }
end

return AntennaModel
