--!strict
--[[
	StationModel — THE POWER's generator: a portable site generator in a tube frame, with two floodlights on a mast
	behind it (Events/Jobs/Power).

	`build(frame, low)` puts it together. `frame` is on the floor under the middle of it: Y up, +Z toward whoever
	starts it. That is the side with the pull cord, on the left, and the panel, on the right. `low` is for under a
	ceiling: a shorter mast, 7.4 studs in all.

	The rest are its moving parts, and each is a few property writes: `shine` its floodlights, `needle` the gauge,
	`pull` the cord, `pilot` the small lamp on the panel, `smoke` the exhaust. Nothing runs by itself, nothing is
	parented and nothing runs at require time.

	── WHAT OF IT IS THERE FOR WHOM ────────────────────────────────────────────
	The same two parts nobody sees as the workbench has, for the same reasons (Assets/GunBenchModel): a body solid to
	everything, up to the top of the tank, and a screen a little over it that only the questions of survivors and of
	the horde meet, or an infected that looks for a straight way over a low thing walks into it for ever. Both are
	called Wall, which every search for floor in this game turns down. Nothing else of it collides or answers a ray.

	Three lights and no shadows: two floodlights that look away from each other, and one light that fills the ground
	between them.
]]

local StationModel = {}

local PAINT = Color3.fromRGB(226, 148, 44) -- the light towers' own
local TUBE = Color3.fromRGB(46, 47, 50)
local DARK = Color3.fromRGB(34, 34, 36)
local BLACK = Color3.fromRGB(20, 20, 22)
local STEEL = Color3.fromRGB(118, 120, 124)
local ALLOY = Color3.fromRGB(158, 160, 163)
local RUBBER = Color3.fromRGB(28, 28, 30)
local RUST = Color3.fromRGB(104, 82, 68)
local PAPER = Color3.fromRGB(228, 220, 198)
local RED = Color3.fromRGB(190, 38, 28)
local GREEN = Color3.fromRGB(112, 196, 92)
local LENS_OFF = Color3.fromRGB(92, 97, 104)
local LIGHT = Color3.fromRGB(255, 224, 172)

local METAL, PLASTIC, NEON = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Neon

-- Half of its width and of its depth, and the body's height: what a place for it is measured with.
StationModel.HalfWide = 2.6
StationModel.HalfDeep = 1.6
StationModel.High = 3.4
StationModel.Tall = 9.6 -- with its mast
StationModel.TallLow = 7.4
local SCREEN_HIGH = 3.8

-- The gauge: its hub, and how far the needle turns to each side of straight up.
local HUB = Vector3.new(0.86, 1.95, 1.14)
local SWING = 62
-- Where the cord comes out of its housing, where the handle lies, and where it is at the end of a pull.
local CORD_AT = Vector3.new(-0.74, 1.66, 1.12)
local HANDLE_IN = Vector3.new(-0.62, 1.78, 1.24)
local HANDLE_OUT = Vector3.new(-0.2, 2.75, 2.65)

export type Station = {
	model: Model,
	frame: CFrame,
	body: BasePart,
	lenses: { BasePart },
	lights: { Light },
	needle: BasePart,
	handle: BasePart,
	cord: BasePart,
	lamp: BasePart,
	exhaust: ParticleEmitter,
}

local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
end

-- A frame whose X runs from `from` to `to`, which is how a cylinder lies, and how long it is.
local function between(from: Vector3, to: Vector3): (CFrame, number)
	local along = to - from
	if along.Magnitude < 0.01 then
		return CFrame.new(from), 0.05
	end
	return CFrame.lookAt(from + along / 2, to) * CFrame.Angles(0, math.rad(90), 0), along.Magnitude
end

function StationModel.build(frame: CFrame, low: boolean?): Station
	local model = Instance.new("Model")
	model.Name = "Generator Station"

	local function part(
		name: string,
		size: Vector3,
		own: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local made = Instance.new("Part")
		made.Name = name
		made.Shape = shape or Enum.PartType.Block
		made.Size = size
		made.CFrame = frame * own
		made.Color = color
		made.Material = material
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		made.Anchored = true
		made.CanCollide = false
		made.CanTouch = false
		made.CanQuery = false
		made.CastShadow = false
		made.Parent = model
		return made
	end
	-- Round things: across is how thick. Along X, along Z (what looks at whoever stands before it), and up.
	local round = Enum.PartType.Cylinder
	local function rod(
		name: string,
		long: number,
		across: number,
		own: CFrame,
		color: Color3,
		material: Enum.Material
	)
		return part(name, Vector3.new(long, across, across), own, color, material, round)
	end
	local LIE, STAND = CFrame.Angles(0, math.rad(90), 0), CFrame.Angles(0, 0, math.rad(90))

	-- ── what can be walked into ─────────────────────────────────────────────
	local wide, deep = StationModel.HalfWide * 2, StationModel.HalfDeep * 2
	local body =
		part("Wall", Vector3.new(wide, StationModel.High, deep), at(0, StationModel.High / 2, 0), DARK, METAL)
	body.Transparency = 1
	body.CanCollide = true
	body.CanQuery = true
	model.PrimaryPart = body
	body.PivotOffset = CFrame.new(0, 0, 0)
	local screen = part("Wall", Vector3.new(wide, SCREEN_HIGH, deep), at(0, SCREEN_HIGH / 2, 0), DARK, METAL)
	screen.Transparency = 1
	screen.CanQuery = pcall(function()
		screen.CollisionGroup = "Shattered"
	end)

	-- ── the frame, on two feet and two wheels ───────────────────────────────
	for _, z in { 1.18, -1.18 } do
		rod("Rail", 4.86, 0.22, at(0, 0.36, z), TUBE, METAL)
		rod("Rail", 4.86, 0.22, at(0, 3.14, z), TUBE, METAL).CastShadow = true
		for _, x in { 2.32, -2.32 } do
			rod("Upright", 2.8, 0.22, at(x, 1.75, z) * STAND, TUBE, METAL)
		end
		part("Foot", Vector3.new(0.46, 0.28, 0.4), at(-1.9, 0.14, z), RUBBER, PLASTIC)
		rod("Wheel", 0.34, 0.98, at(1.55, 0.49, z * 1.24) * LIE, RUBBER, PLASTIC)
		rod("Hub", 0.38, 0.44, at(1.55, 0.49, z * 1.24) * LIE, ALLOY, METAL)
	end
	for _, x in { 2.32, -2.32 } do
		rod("Rail", 2.36, 0.22, at(x, 3.14, 0) * LIE, TUBE, METAL)
	end
	part("Tray", Vector3.new(4.5, 0.12, 2.2), at(0, 0.5, 0), DARK, Enum.Material.DiamondPlate).CastShadow =
		true

	-- ── the engine: a block with cooling fins, its recoil starter in front, its muffler behind ──
	part("Crankcase", Vector3.new(1.34, 1.1, 1.3), at(-1.1, 1.1, 0), STEEL, METAL)
	part("Cylinder", Vector3.new(0.84, 0.8, 0.84), at(-1.1, 2, 0), DARK, METAL)
	for index = 0, 3 do
		part("Fin", Vector3.new(1.2, 0.07, 1.16), at(-1.1, 1.75 + index * 0.17, 0), ALLOY, METAL)
	end
	part("Head", Vector3.new(0.9, 0.14, 0.9), at(-1.1, 2.4, 0), DARK, METAL)
	rod("Recoil Cover", 0.44, 1.42, at(-1.1, 1.28, 0.86) * LIE, PAINT, METAL)
	rod("Vent", 0.06, 1.12, at(-1.1, 1.28, 1.09) * LIE, BLACK, PLASTIC)
	rod("Starter", 0.12, 0.62, at(-1.1, 1.28, 1.13) * LIE, TUBE, METAL)
	part("Air Filter", Vector3.new(0.56, 0.62, 0.62), at(-1.96, 1.62, 0.2), DARK, PLASTIC)
	rod("Muffler", 1.5, 0.62, at(-1.05, 1.86, -0.92), RUST, Enum.Material.CorrodedMetal)
	local tip = rod("Exhaust", 0.72, 0.2, at(-2.1, 1.98, -0.92), RUST, Enum.Material.CorrodedMetal)

	-- ── what it turns ───────────────────────────────────────────────────────
	rod("Alternator", 1.5, 1.36, at(0.36, 1.26, -0.14), ALLOY, METAL)
	for _, x in { -0.2, 0.86 } do
		rod("Band", 0.12, 1.46, at(x, 1.26, -0.14), TUBE, METAL)
	end
	rod("End Bell", 0.5, 1.16, at(1.34, 1.26, -0.14), DARK, METAL)

	-- ── the tank ────────────────────────────────────────────────────────────
	part("Tank", Vector3.new(3.7, 0.8, 1.1), at(0, 2.94, 0), PAINT, METAL).CastShadow = true
	for _, z in { 0.55, -0.55 } do
		rod("Tank", 3.7, 0.8, at(0, 2.94, z), PAINT, METAL)
	end
	rod("Fuel Cap", 0.18, 0.5, at(-1.1, 3.42, 0) * STAND, BLACK, PLASTIC)

	-- ── the panel ───────────────────────────────────────────────────────────
	part("Panel Box", Vector3.new(1.76, 1.46, 0.36), at(1.2, 1.7, 0.86), DARK, METAL)
	local plate = part("Panel", Vector3.new(1.62, 1.32, 0.05), at(1.2, 1.7, 1.06), TUBE, PLASTIC)
	rod("Gauge Rim", 0.06, 0.74, at(HUB.X, HUB.Y, 1.1) * LIE, ALLOY, METAL)
	rod("Gauge", 0.06, 0.62, at(HUB.X, HUB.Y, 1.12) * LIE, PAPER, PLASTIC)
	local needle = part("Needle", Vector3.new(0.045, 0.27, 0.03), at(HUB.X, HUB.Y, HUB.Z), RED, PLASTIC)
	rod("Socket", 0.06, 0.42, at(1.7, 1.42, 1.09) * LIE, BLACK, PLASTIC)
	part("Switch", Vector3.new(0.16, 0.26, 0.14), at(0.86, 1.34, 1.11, 18), RED, PLASTIC)
	local lamp =
		part("Pilot", Vector3.new(0.2, 0.2, 0.2), at(1.52, 2.1, 1.1), GREEN, NEON, Enum.PartType.Ball)

	--[[ What is written on it: VOLTS under the gauge, and ON and OFF at the switch. Only read from near by, so it is
	     not drawn from further off. ]]
	local words = Instance.new("SurfaceGui")
	words.Name = "Words"
	words.Face = Enum.NormalId.Back
	words.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	words.PixelsPerStud = 80
	words.MaxDistance = 24
	words.LightInfluence = 1
	for _, row in
		{
			{ "VOLTS", 0.29, 0.62, 13 },
			{ "ON", 0.12, 0.72, 11 },
			{ "OFF", 0.12, 0.86, 11 },
			{ "120 V", 0.81, 0.94, 12 },
		}
	do
		local word = Instance.new("TextLabel")
		word.BackgroundTransparency = 1
		word.AnchorPoint = Vector2.new(0.5, 0.5)
		word.Position = UDim2.fromScale(row[2] :: number, row[3] :: number)
		word.Size = UDim2.fromScale(0.4, 0.12)
		word.Font = Enum.Font.Oswald
		word.TextSize = row[4] :: number
		word.TextColor3 = PAPER
		word.Text = row[1] :: string
		word.Parent = words
	end
	words.Parent = plate

	-- ── the pull cord ───────────────────────────────────────────────────────
	local cord = rod("Cord", 0.2, 0.05, CFrame.new(CORD_AT), PAPER, Enum.Material.Fabric)
	local handle = rod("Handle", 0.52, 0.15, CFrame.new(HANDLE_IN), BLACK, PLASTIC)

	-- ── the mast ────────────────────────────────────────────────────────────
	local bar = if low then 6.5 else 8.7
	local joint = if low then 3.9 else 5
	rod("Mast", joint - 0.4, 0.32, at(0.3, (joint + 0.4) / 2, -1.36) * STAND, TUBE, METAL)
	rod("Mast", bar - joint + 0.2, 0.2, at(0.3, (joint + bar) / 2, -1.36) * STAND, ALLOY, METAL)
	rod("Clamp", 0.24, 0.44, at(0.3, joint, -1.36) * STAND, BLACK, PLASTIC)
	rod("Cross Bar", 2.5, 0.18, at(0.3, bar, -1.36), TUBE, METAL)
	local lenses: { BasePart }, lights: { Light } = {}, {}
	for index, side in { -1, 1 } do
		-- One looks out over whoever is starting it and one the other way, both a little down. A part's Front is its -Z.
		local head = at(0.3 + side * 0.86, bar + 0.42, -1.36)
			* at(0, 0, 0, 0, if side < 0 then 180 else 0)
			* at(0, 0, 0, -16)
		part("Floodlight", Vector3.new(1.5, 1, 0.36), head, PAINT, METAL)
		local lens =
			part("Lamp " .. index, Vector3.new(1.3, 0.8, 0.1), head * at(0, 0, -0.17), LENS_OFF, PLASTIC)
		local flood = Instance.new("SpotLight")
		flood.Face = Enum.NormalId.Front
		flood.Angle = 110
		flood.Range = 45
		flood.Brightness = 2.4
		flood.Color = LIGHT
		flood.Shadows = false
		flood.Enabled = false
		flood.Parent = lens
		table.insert(lenses, lens)
		table.insert(lights, flood)
	end
	local fill = Instance.new("PointLight")
	fill.Range = 24
	fill.Brightness = 0.9
	fill.Color = LIGHT
	fill.Shadows = false
	fill.Enabled = false
	fill.Parent = lenses[1]
	table.insert(lights, fill)

	local exhaust = Instance.new("ParticleEmitter")
	exhaust.Name = "Smoke"
	exhaust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	exhaust.Color = ColorSequence.new(Color3.fromRGB(96, 96, 98))
	exhaust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	exhaust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1.5),
	})
	exhaust.EmissionDirection = Enum.NormalId.Left
	exhaust.Speed = NumberRange.new(1.4, 2.2)
	exhaust.Acceleration = Vector3.new(0, 1.6, 0)
	exhaust.Lifetime = NumberRange.new(1.2, 1.9)
	exhaust.SpreadAngle = Vector2.new(10, 10)
	exhaust.Rate = 5
	exhaust.Enabled = false
	exhaust.Parent = tip

	local station: Station = {
		model = model,
		frame = frame,
		body = body,
		lenses = lenses,
		lights = lights,
		needle = needle,
		handle = handle,
		cord = cord,
		lamp = lamp,
		exhaust = exhaust,
	}
	StationModel.needle(station, 0)
	StationModel.pull(station, 0)
	return station
end

function StationModel.shine(station: Station, on: boolean)
	for _, light in station.lights do
		light.Enabled = on
	end
	for _, lens in station.lenses do
		lens.Material = if on then NEON else PLASTIC
		lens.Color = if on then LIGHT else LENS_OFF
	end
end

-- The gauge, 0 at the left stop to 1 at the right one.
function StationModel.needle(station: Station, share: number)
	local turn = SWING - math.clamp(share, 0, 1) * SWING * 2
	station.needle.CFrame = station.frame
		* CFrame.new(HUB)
		* CFrame.Angles(0, 0, math.rad(turn))
		* CFrame.new(0, 0.12, 0.02)
end

-- The cord, 0 with its handle at the housing to 1 at the end of a pull.
function StationModel.pull(station: Station, share: number)
	local grip = HANDLE_IN:Lerp(HANDLE_OUT, math.clamp(share, 0, 1))
	local own, long = between(CORD_AT, grip)
	station.handle.CFrame = station.frame * CFrame.new(grip)
	station.cord.Size = Vector3.new(math.max(long, 0.05), 0.05, 0.05)
	station.cord.CFrame = station.frame * own
end

function StationModel.pilot(station: Station, runs: boolean)
	station.lamp.Color = if runs then GREEN else RED
end

function StationModel.smoke(station: Station, on: boolean)
	station.exhaust.Enabled = on
end

return StationModel
