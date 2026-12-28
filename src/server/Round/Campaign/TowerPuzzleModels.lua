--!nonstrict
--[[
	TowerPuzzleModels — the shapes of what a light tower's puzzle puts up: the
	junction box and four of its faces, the fuse, the case it lies in, the note's
	clipboard and the switch tag, with everything printed on them. The rest of the
	faces, the fuel can and the key are TowerPuzzleThings', made with what is here.

	Looks only. Campaign/TowerPuzzleProps lays these inside its props and keeps
	the parts the game talks to: what a player aims at, the screen, the switch
	handles, the paper and every light. Nothing here answers a ray, collides or
	casts a shadow, and no other file looks a part up by a name in here.

	── READING A ROW ───────────────────────────────────────────────────────────
	One row a part: { name, size, where, colour, material, flags }. `where` is
	in the thing's own space, position then degrees (`at`), with -Z toward the
	reader, so +X is on the reader's LEFT. Flags: cyl / ball / wedge, the part's
	shape (a Cylinder lies along its own X); round, an ellipsoid filling the
	size, in SmoothPlastic only (it is a SpecialMesh, which a part's material
	may not show on); glass, half see-through.

	Two faces never lie in one plane (0.015 or more apart, or they flicker) and
	nothing is thinner than 0.03.

	── THE JUNCTION BOX ────────────────────────────────────────────────────────
	A weatherproof cabinet in the generator trailer's own paint and steel
	(LightTowerModel), drawn for a JunctionSize of 2 x 2.4 x 0.9 with its middle
	at the origin. The body keeps to that size, which is the room
	TowerPuzzleSpots measured. What stands out of it (the hood, the door folded
	back off its +X side, a "Face" box's conduit on the other) goes into nothing
	on the built-in tower: scripts/campaign_puzzles.py measures it. With the
	tower's Panel on the box's +X side the door and the conduit change sides, so
	the door never folds over the Panel.

	Its faces are drawn on the plate's front under the screen: z 0 on the
	plate, the origin in the middle of the room the screen leaves.

	── OUT OF BLENDER ──────────────────────────────────────────────────────────
	The box, the fuse and its case are meshes where the place has them
	(TowerPuzzleMeshes): the same middle, the same size, the same names. What the
	game asks for by its place stays a part, unseen (`film`): the box's body, the
	case's base, and the two the game writes on, the rail and the number plate.

	Nothing runs at require time but the tables.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GeneratorConfig = require(Shared.Config.GeneratorConfig)

local TowerPuzzleMeshes = require(script.Parent.TowerPuzzleMeshes)

local M = Enum.Material
local FONT = Enum.Font

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

-- Position, then rotation in DEGREES, applied as CFrame.Angles does (LightTowerModel's).
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

-- The trailer's own (LightTowerModel).
local PAINT = rgb(226, 148, 44)
local PAINT_DIM = rgb(132, 84, 24)
local FRAME = rgb(50, 51, 54)
local STEEL = rgb(118, 120, 124)
local ALUMINIUM = rgb(176, 179, 184)
local BLACK = rgb(22, 22, 24)
local CHROME = rgb(198, 200, 204)
local HAZARD = rgb(236, 190, 36)
local WHITE = rgb(228, 228, 228)

local LINING = rgb(172, 174, 168) -- the cabinet door's inside
local CERAMIC = rgb(222, 216, 200)
local COPPER = rgb(186, 112, 62)
local BRASS = rgb(196, 160, 78)
local RUST = rgb(98, 52, 24)
local KEY = rgb(206, 206, 200)
local AMBER = rgb(255, 170, 60)
local OLIVE = rgb(92, 104, 58)
local STENCIL = rgb(236, 206, 90)
local FOAM = rgb(56, 57, 60)
local PAPER = rgb(236, 230, 214)
local MANILA = rgb(214, 186, 122)
local WOOD = rgb(110, 82, 54)
local BOARD = rgb(126, 92, 58)
local HI_VIS = rgb(255, 106, 32)
local BAND_RED = rgb(168, 30, 26)
local DANGER_RED = rgb(190, 32, 28)
local INK = rgb(28, 26, 24)
local FADED = rgb(150, 144, 130) -- writing on a sheet, too small to read
local ENGRAVED = rgb(236, 234, 228) -- white lettering cut in black plate

-- Small print: its resolution, and how far away it is drawn.
local PRINT_PIXELS = 200
local PRINT_DISTANCE = 30
-- The stencil on the case, read from further off.
local STENCIL_PIXELS = 100
local STENCIL_DISTANCE = 60
-- The keys' faces take only half the light they stand in, as a pad lit from behind does: they are read in the dark.
local KEY_GLOW = 0.5

local TowerPuzzleModels = {}
TowerPuzzleModels.at = at

-- ── making parts ────────────────────────────────────────────────────────────

-- A prop part: anchored, nothing collides with it, rays pass through it, no shadow.
local function piece(
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material,
	class: string?
): any
	local part: any = Instance.new(class or "Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end
TowerPuzzleModels.piece = piece

-- `frame` as a mirror standing on its X = 0 plane shows it: right for a part that is alike on its own two sides.
local function mirror(frame: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = frame:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- Lays `rows` on `frame`, into `model`. Returns the first part of each name.
local function lay(model: Model, frame: CFrame, rows: { { any } }, mirrored: boolean?): { [string]: any }
	local made = {}
	for _, row in rows do
		local flags = " " .. (row[6] or "") .. " "
		local function has(flag: string): boolean
			return string.find(flags, " " .. flag .. " ", 1, true) ~= nil
		end
		local where = if mirrored then mirror(row[3]) else row[3]
		local class = if has("wedge") then "WedgePart" else nil
		local part = piece(row[1], row[2], frame * where, row[4], row[5], class)
		if has("cyl") then
			part.Shape = Enum.PartType.Cylinder
		elseif has("ball") then
			part.Shape = Enum.PartType.Ball
		end
		if has("glass") then
			part.Transparency = 0.5
		end
		if has("round") then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
		made[row[1]] = made[row[1]] or part
	end
	return made
end

TowerPuzzleModels.lay = lay

--[[ The first of `rows` called `name`, unseen, `out` nearer to the reader than it is drawn: a
     mesh has its looks, and the game still finds it, or writes on it. ]]
local function film(model: Model, frame: CFrame, rows: { { any } }, name: string, out: number?): BasePart
	for _, row in rows do
		if row[1] == name then
			local part = piece(name, row[2], frame * CFrame.new(0, 0, -(out or 0)) * row[3], row[4], row[5])
			part.Transparency = 1
			part.Parent = model
			return part
		end
	end
	error("no row is called " .. name)
end

-- A length of wire or pipe from `a` to `b`, as a row.
local function run(
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material
): { any }
	local along = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return { name, V((b - a).Magnitude, width, width), along, color, material, "cyl" }
end
TowerPuzzleModels.run = run

-- ── printing on them ────────────────────────────────────────────────────────

--[[ A SurfaceGui on a part's Front face, never through walls. Unlit, so it is
     read in a blackout; `lit` print takes the light it stands in, as paint
     does, and goes dark with it. ]]
local function surface(part: BasePart, pixels: number, distance: number, lit: boolean?): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = if lit then 1 else 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = distance
	gui.Parent = part
	return gui
end
TowerPuzzleModels.surface = surface

-- A text label filling `size` of `parent` at `position`, scaled to fit.
local function words(
	parent: Instance,
	text: string,
	position: UDim2,
	size: UDim2,
	color: Color3,
	font: Enum.Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.RichText = false
	label.Parent = parent
	return label
end
TowerPuzzleModels.words = words

-- One line of print across the part: how far down it starts and how tall it is, as shares of the face.
local function line(parent: Instance, text: string, y: number, h: number, color: Color3, font: Enum.Font)
	words(parent, text, UDim2.fromScale(0.06, y), UDim2.fromScale(0.88, h), color, font)
end

-- A flat block of one colour, by shares of the face.
local function block(parent: Instance, x: number, y: number, w: number, h: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(w, h)
	frame.BackgroundColor3 = color
	frame.Parent = parent
	return frame
end

TowerPuzzleModels.block = block

-- The same, fading out downward (a rust streak) or, when it `rises`, upward (dirt splashed up a foot).
local function stain(parent: Instance, x: number, y: number, w: number, h: number, rises: boolean?)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = if rises then NumberSequence.new(1, 0.35) else NumberSequence.new(0.35, 1)
	fade.Parent = block(parent, x, y, w, h, RUST)
end

-- DANGER over HIGH VOLTAGE, filling the part's Front.
local function danger(part: BasePart)
	local gui = surface(part, PRINT_PIXELS, PRINT_DISTANCE, true)
	block(gui, 0, 0, 1, 0.46, DANGER_RED)
	line(gui, "DANGER", 0.04, 0.38, ENGRAVED, FONT.GothamBlack)
	line(gui, "HIGH VOLTAGE", 0.52, 0.4, INK, FONT.GothamBlack)
end

-- ── the junction box ────────────────────────────────────────────────────────

local CABINET = {
	{ "Body", V(1.88, 2.36, 0.88), at(0, 0, 0), PAINT, M.SmoothPlastic },
	-- The front's frame, proud of the plate that sits in it, and the screws at the plate's corners.
	{ "Stile", V(0.1, 2.4, 0.22), at(-0.95, 0, -0.52), FRAME, M.Metal },
	{ "Stile", V(0.1, 2.4, 0.22), at(0.95, 0, -0.52), FRAME, M.Metal },
	{ "Sill", V(1.8, 0.13, 0.2), at(0, -1.135, -0.53), FRAME, M.Metal },
	{ "Rail", V(1.8, 0.22, 0.17), at(0, -0.565, -0.535), FRAME, M.Metal },
	{ "Screen Rail", V(1.8, 0.05, 0.05), at(0, 0.517, -0.575), FRAME, M.Metal },
	{ "Lower Cover", V(1.8, 0.42, 0.14), at(0, -0.87, -0.51), PAINT, M.SmoothPlastic },
	{ "Screw", V(0.05, 0.085, 0.085), at(-0.95, 1, -0.64, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Screw", V(0.05, 0.085, 0.085), at(0.95, 1, -0.64, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Screw", V(0.05, 0.085, 0.085), at(-0.95, -0.36, -0.64, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Screw", V(0.05, 0.085, 0.085), at(0.95, -0.36, -0.64, 0, 90, 0), CHROME, M.Metal, "cyl" },
	--[[ The rain hood. Its lip is kept high and short, so a player two studs
	     off still reads the top of the screen under it. ]]
	{ "Hood", V(2.12, 0.18, 1.14), at(0, 1.27, -0.21), FRAME, M.Metal, "wedge" },
	{ "Hood Lip", V(2.12, 0.09, 0.05), at(0, 1.205, -0.795), BLACK, M.Metal },
	{ "Hood Cheek", V(0.06, 0.46, 0.33), at(-1.03, 0.95, -0.615, 0, 0, 180), FRAME, M.Metal, "wedge" },
	{ "Hood Cheek", V(0.06, 0.46, 0.33), at(1.03, 0.95, -0.615, 0, 0, 180), FRAME, M.Metal, "wedge" },
	-- The lamp's base, and its cage: two hoops crossing over it.
	{ "Lamp Base", V(0.17, 0.64, 0.64), at(0.6, 1.345, 0, 0, 0, 90), BLACK, M.SmoothPlastic, "cyl" },
	{ "Lamp Cage", V(0.05, 0.44, 0.05), at(0.33, 1.64, 0), FRAME, M.Metal },
	{ "Lamp Cage", V(0.05, 0.44, 0.05), at(0.87, 1.64, 0), FRAME, M.Metal },
	{ "Lamp Cage", V(0.59, 0.05, 0.05), at(0.6, 1.835, 0), FRAME, M.Metal },
	{ "Lamp Cage", V(0.05, 0.44, 0.05), at(0.6, 1.62, -0.27), FRAME, M.Metal },
	{ "Lamp Cage", V(0.05, 0.44, 0.05), at(0.6, 1.62, 0.27), FRAME, M.Metal },
	{ "Lamp Cage", V(0.05, 0.05, 0.59), at(0.6, 1.815, 0), FRAME, M.Metal },
	-- Louvres down both sides.
	{ "Vent", V(0.04, 0.8, 0.58), at(-0.945, 0.3, 0.06), BLACK, M.SmoothPlastic },
	{ "Vent Slat", V(0.09, 0.09, 0.52), at(-0.96, 0.14, 0.06, 0, 0, 25), PAINT_DIM, M.Metal },
	{ "Vent Slat", V(0.09, 0.09, 0.52), at(-0.96, 0.44, 0.06, 0, 0, 25), PAINT_DIM, M.Metal },
	{ "Vent", V(0.04, 0.8, 0.58), at(0.945, 0.3, 0.06), BLACK, M.SmoothPlastic },
	{ "Vent Slat", V(0.09, 0.09, 0.52), at(0.96, 0.14, 0.06, 0, 0, -25), PAINT_DIM, M.Metal },
	{ "Vent Slat", V(0.09, 0.09, 0.52), at(0.96, 0.44, 0.06, 0, 0, -25), PAINT_DIM, M.Metal },
}

-- The two plates on the lower cover. The wiring's box has none: its hatch hangs over them.
local PLATES = {
	{ "Box Plate", V(0.84, 0.32, 0.03), at(0.45, -0.87, -0.595), WHITE, M.SmoothPlastic },
	{ "Danger Plate", V(0.84, 0.32, 0.03), at(-0.45, -0.87, -0.595), WHITE, M.SmoothPlastic },
}

--[[ The door, on its hinge: x outward along it, its inside toward -Z. Folded
     back all but 12 degrees, on the side away from the Panel, so it stands in
     front of nothing a player reads. ]]
local HINGE = at(1.05, 0, -0.6, 0, 12, 0)
local DOOR = {
	{ "Door", V(1.94, 2.34, 0.08), at(1.01, 0, 0.02), PAINT, M.SmoothPlastic },
	{ "Door Gasket", V(1.82, 2.22, 0.05), at(1.01, 0, -0.03), BLACK, M.Rubber },
	{ "Door Lining", V(1.7, 2.1, 0.05), at(1.01, 0, -0.055), LINING, M.SmoothPlastic },
	{ "Door Diagram", V(1.2, 0.86, 0.03), at(1, 0.5, -0.085), WHITE, M.SmoothPlastic },
	{ "Door Pocket", V(1.16, 0.62, 0.12), at(1, -0.52, -0.13), FRAME, M.SmoothPlastic },
	{ "Door Papers", V(0.94, 0.3, 0.05), at(0.97, -0.13, -0.12, 0, 0, 5), PAPER, M.SmoothPlastic },
	{ "Hinge", V(0.36, 0.11, 0.11), at(0, 0.5, 0, 0, 0, 90), FRAME, M.Metal, "cyl" },
	{ "Hinge", V(0.36, 0.11, 0.11), at(0, -0.85, 0, 0, 0, 90), FRAME, M.Metal, "cyl" },
	-- Its outside, for whoever comes round the back.
	{ "Door Handle", V(0.1, 0.36, 0.1), at(1.76, -0.1, 0.11), CHROME, M.Metal },
	{ "Door Sign", V(1.1, 0.7, 0.03), at(0.95, 0.35, 0.075, 0, 180, 0), WHITE, M.SmoothPlastic },
}

--[[ How a "Face" box is fixed to the wall, which stands 0.48 behind its
     middle (TowerPuzzleSpots.mountBox): two lugs, and a conduit out of its -X
     side and into the housing, under the generator's own door handle. ]]
local FITTINGS = {
	{ "Lug", V(0.18, 0.26, 0.05), at(-1.02, 0.9, 0.45), STEEL, M.Metal },
	{ "Lug", V(0.18, 0.26, 0.05), at(-1.02, -0.95, 0.45), STEEL, M.Metal },
	{ "Lug Bolt", V(0.06, 0.12, 0.12), at(-1.04, 0.9, 0.41, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lug Bolt", V(0.06, 0.12, 0.12), at(-1.04, -0.95, 0.41, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Gland", V(0.14, 0.32, 0.32), at(-1, -0.63, 0.02), BLACK, M.SmoothPlastic, "cyl" },
	{ "Conduit", V(0.28, 0.2, 0.2), at(-1.16, -0.63, 0.02), STEEL, M.Metal, "cyl" },
	{ "Conduit Elbow", V(0.22, 0.22, 0.22), at(-1.3, -0.63, 0.02), STEEL, M.Metal, "ball" },
	{ "Conduit", V(0.43, 0.2, 0.2), at(-1.3, -0.63, 0.235, 0, 90, 0), STEEL, M.Metal, "cyl" },
	{ "Conduit Flange", V(0.06, 0.36, 0.36), at(-1.3, -0.63, 0.45, 0, 90, 0), FRAME, M.Metal, "cyl" },
}

--[[ What a "Ground" box stands on, the floor `drop` under its bottom: two
     posts up its back on bolted foot plates, braced, and its two cables down
     into the ground. Posts and cables go SUNK deep, so none hangs over a slope. ]]
local SUNK = 0.3
local function stand(drop: number): { { any } }
	local floor = -1.2 - drop
	local post = drop + 1.9 + SUNK
	local pipe = drop + 0.05 + SUNK
	local postAt, pipeAt = floor - SUNK + post / 2, floor - SUNK + pipe / 2
	return {
		{ "Stand Post", V(0.16, post, 0.14), at(-0.64, postAt, 0.52), FRAME, M.Metal },
		{ "Stand Post", V(0.16, post, 0.14), at(0.64, postAt, 0.52), FRAME, M.Metal },
		{ "Stand Strap", V(1.12, 0.14, 0.08), at(0, 0.45, 0.5), FRAME, M.Metal },
		{ "Stand Strap", V(1.12, 0.14, 0.08), at(0, floor + 0.75, 0.52), FRAME, M.Metal },
		{ "Stand Brace", V(0.1, 1.8, 0.06), at(0, floor + 1.55, 0.52, 0, 0, -38.9), FRAME, M.Metal },
		{ "Stand Foot", V(0.56, 0.08, 0.62), at(-0.64, floor + 0.04, 0.42), BLACK, M.Metal },
		{ "Stand Foot", V(0.56, 0.08, 0.62), at(0.64, floor + 0.04, 0.42), BLACK, M.Metal },
		{ "Stand Bolt", V(0.1, 0.14, 0.14), at(-0.64, floor + 0.12, 0.24, 0, 0, 90), CHROME, M.Metal, "cyl" },
		{ "Stand Bolt", V(0.1, 0.14, 0.14), at(0.64, floor + 0.12, 0.24, 0, 0, 90), CHROME, M.Metal, "cyl" },
		{ "Conduit", V(pipe, 0.24, 0.24), at(0.24, pipeAt, 0.02, 0, 0, 90), STEEL, M.Metal, "cyl" },
		{ "Conduit", V(pipe, 0.13, 0.13), at(-0.2, pipeAt, 0.02, 0, 0, 90), BLACK, M.Rubber, "cyl" },
		{ "Gland", V(0.18, 0.38, 0.38), at(0.24, -1.28, 0.02, 0, 0, 90), BLACK, M.SmoothPlastic, "cyl" },
	}
end

-- What the rail under the face says, by kind. The switches' names go there instead, and the wiring's hatch hangs there.
local RAIL_PRINT = table.freeze({
	Fuse = "MAIN FUSE",
	Code = "ENTER CODE",
	Fuel = "DIESEL ONLY",
	Key = "KEEP LOCKED",
	Echo = "SIGNAL",
	Dial = "RADIO",
	Crank = "PULL TO START",
})

-- The diagram inside the door: the generator, the main fuse and the tower's four lamps.
local function diagram(part: BasePart)
	local gui = surface(part, PRINT_PIXELS / 2, PRINT_DISTANCE, true)
	line(gui, "WIRING DIAGRAM", 0.05, 0.15, INK, FONT.GothamBold)
	block(gui, 0.07, 0.36, 0.24, 0.22, INK)
	words(gui, "GEN", UDim2.fromScale(0.08, 0.38), UDim2.fromScale(0.22, 0.18), ENGRAVED, FONT.GothamBold)
	block(gui, 0.31, 0.455, 0.6, 0.03, INK)
	block(gui, 0.4, 0.4, 0.14, 0.14, DANGER_RED)
	for lamp = 0, 3 do
		block(gui, 0.6 + lamp * 0.0955, 0.46, 0.022, 0.24, INK)
		block(gui, 0.575 + lamp * 0.0955, 0.68, 0.072, 0.1, AMBER)
	end
	line(gui, "LAMPS 1 TO 4", 0.82, 0.13, INK, FONT.GothamBold)
end

-- The pocket on the door, clear in front, and the sheet in it: who looked at the box, and when.
local function pocket(part: BasePart)
	local gui = surface(part, PRINT_PIXELS / 2, PRINT_DISTANCE, true)
	local sheet = block(gui, 0.05, 0, 0.9, 0.92, PAPER)
	line(sheet, "SERVICE LOG", 0.08, 0.22, INK, FONT.GothamBold)
	for row = 0, 3 do
		block(sheet, 0.08, 0.42 + row * 0.14, 0.26, 0.05, FADED)
		block(sheet, 0.42, 0.42 + row * 0.14, 0.5 - row % 2 * 0.12, 0.05, FADED)
	end
end

-- The number of a box on its plate. Returns what it is written on.
local function number(part: BasePart, index: number): SurfaceGui
	local gui = surface(part, PRINT_PIXELS, PRINT_DISTANCE, true)
	line(gui, string.format("JB-%d", index), 0.04, 0.56, INK, FONT.GothamBlack)
	return gui
end

-- What the rail under the face says for a `kind` of face, if anything.
local function railPrint(part: BasePart, kind: string)
	local rail = RAIL_PRINT[kind]
	if rail then
		line(surface(part, PRINT_PIXELS, PRINT_DISTANCE), rail, 0.16, 0.68, ENGRAVED, FONT.GothamBold)
	end
end

-- The drop the mesh of the stand is made for: JunctionHeight less half a box. For any other it is laid out of parts.
local STAND_DROP = 2.35

--[[ The same cabinet out of its meshes, or nil where they are not all here. The door and the
     conduit are made for either side, so that what is written on the door can be read on both. ]]
local function meshCabinet(
	model: Model,
	frame: CFrame,
	kind: string,
	mount: string,
	index: number,
	drop: number,
	mirrored: boolean
): BasePart?
	local door = if mirrored then "BoxDoorLeft" else "BoxDoorRight"
	local pipe = if mirrored then "BoxPipeRight" else "BoxPipeLeft"
	if not TowerPuzzleMeshes.has({ "Box", "BoxSigns", door, pipe, "BoxStand" }) then
		return nil
	end
	TowerPuzzleMeshes.lay(model, frame, "Box")
	TowerPuzzleMeshes.lay(model, frame, door)
	if mount == "Face" then
		TowerPuzzleMeshes.lay(model, frame, pipe)
	elseif mount == "Ground" and math.abs(drop - STAND_DROP) < 0.02 then
		TowerPuzzleMeshes.lay(model, frame, "BoxStand")
	elseif mount == "Ground" then
		lay(model, frame, stand(drop))
	end
	railPrint(film(model, frame, CABINET, "Rail", 0.02), kind)
	if kind ~= "Panel" then
		TowerPuzzleMeshes.lay(model, frame, "BoxSigns")
		number(film(model, frame, PLATES, "Box Plate", 0.01), index)
	end
	return film(model, frame, CABINET, "Body")
end

--[[ The cabinet of light tower `index`'s junction box round `frame` (its
     middle, looking out): all of it but the plate, the lamp and the kind's
     face. `mount` is the plan's: a "Ground" box's floor is `drop` under its
     bottom, and a "Plate" one has nothing to stand on. Returns its body. ]]
function TowerPuzzleModels.cabinet(
	model: Model,
	frame: CFrame,
	kind: string,
	mount: string,
	index: number,
	drop: number,
	mirrored: boolean
): BasePart
	local meshes = meshCabinet(model, frame, kind, mount, index, drop, mirrored)
	if meshes then
		return meshes
	end
	local box = lay(model, frame, CABINET)
	local door = lay(model, frame * (if mirrored then mirror(HINGE) else HINGE), DOOR, mirrored)
	if mount == "Ground" then
		lay(model, frame, stand(drop))
	elseif mount == "Face" then
		lay(model, frame, FITTINGS, mirrored)
	end

	-- The trailer's bumper stripes, along the hood.
	local stripes = surface(box["Hood Lip"], PRINT_PIXELS / 2, STENCIL_DISTANCE, true)
	for stripe = 0, 7 do
		block(stripes, (stripe * 2 + 0.5) / 16, 0, 1 / 16, 1, HAZARD)
	end
	railPrint(box.Rail, kind)
	-- A torn-open wiring bay's hatch hangs over them; any other face leaves them bare.
	if kind ~= "Panel" then
		local plates = lay(model, frame, PLATES)
		line(number(plates["Box Plate"], index), "240 V   60 HZ", 0.6, 0.34, INK, FONT.GothamBold)
		danger(plates["Danger Plate"])
	end
	danger(door["Door Sign"])
	diagram(door["Door Diagram"])
	pocket(door["Door Pocket"])

	-- Wear: rust run down from the louvres on the open side, and dirt splashed up the door's foot.
	local side = surface(box.Body, PRINT_PIXELS / 2, PRINT_DISTANCE, true)
	side.Face = if mirrored then Enum.NormalId.Right else Enum.NormalId.Left
	stain(side, 0.3, 0.54, 0.07, 0.3)
	stain(side, 0.62, 0.54, 0.05, 0.2)
	stain(surface(door["Door Lining"], PRINT_PIXELS / 4, PRINT_DISTANCE, true), 0, 0.8, 1, 0.2, true)
	return box.Body
end

-- ── the box's four faces ────────────────────────────────────────────────────

--[[ The fuse's: a ceramic block with a sprung copper clip for either end of
     the fuse, and between them a dashed line round where it goes and its rating,
     printed. A filled shape there would read as a fuse already in the clips. ]]
local SOCKET = {
	{ "Socket", V(1.62, 0.76, 0.1), at(0, 0, -0.05), CERAMIC, M.SmoothPlastic },
	{ "Clip", V(0.14, 0.05, 0.3), at(-0.47, 0.255, -0.23, 5, 0, 0), COPPER, M.Metal },
	{ "Clip", V(0.14, 0.05, 0.3), at(0.47, 0.255, -0.23, 5, 0, 0), COPPER, M.Metal },
	{ "Clip", V(0.14, 0.05, 0.3), at(-0.47, -0.255, -0.23, -5, 0, 0), COPPER, M.Metal },
	{ "Clip", V(0.14, 0.05, 0.3), at(0.47, -0.255, -0.23, -5, 0, 0), COPPER, M.Metal },
	{ "Clip Lip", V(0.14, 0.05, 0.14), at(-0.47, 0.275, -0.42, -38, 0, 0), COPPER, M.Metal },
	{ "Clip Lip", V(0.14, 0.05, 0.14), at(0.47, 0.275, -0.42, -38, 0, 0), COPPER, M.Metal },
	{ "Clip Lip", V(0.14, 0.05, 0.14), at(-0.47, -0.275, -0.42, 38, 0, 0), COPPER, M.Metal },
	{ "Clip Lip", V(0.14, 0.05, 0.14), at(0.47, -0.275, -0.42, 38, 0, 0), COPPER, M.Metal },
	{ "Terminal", V(0.08, 0.14, 0.14), at(-0.71, 0, -0.12, 0, 90, 0), BRASS, M.Metal, "cyl" },
	{ "Terminal", V(0.08, 0.14, 0.14), at(0.71, 0, -0.12, 0, 90, 0), BRASS, M.Metal, "cyl" },
}
-- The middle of a fuse held in those clips.
local SOCKET_SEAT = at(0, 0, -0.35)

--[[ The empty socket on `base`. Returns where a fuse sits in it, and the
     print, to be hidden once one does: it would show through the glass. ]]
function TowerPuzzleModels.socket(model: Model, base: CFrame): (CFrame, Frame)
	local gui = surface(lay(model, base, SOCKET).Socket, PRINT_PIXELS, PRINT_DISTANCE, true)
	local outline = block(gui, 0, 0, 1, 1, INK)
	outline.BackgroundTransparency = 1
	-- The dashes, along the fuse's two long sides and across its two ends, as shares of the block.
	for dash = 0, 6 do
		for _, y in { 0.17, 0.79 } do
			block(outline, 0.165 + dash * 0.1, y, 0.07, 0.04, INK)
		end
	end
	for dash = 0, 2 do
		for _, x in { 0.13, 0.852 } do
			block(outline, x, 0.255 + dash * 0.19, 0.018, 0.11, INK)
		end
	end
	words(outline, "70A", UDim2.fromScale(0.3, 0.27), UDim2.fromScale(0.4, 0.46), INK, FONT.GothamBold)
	return base * SOCKET_SEAT, outline
end

-- The code's: twelve raised keys on a bezel, and beside them a status light over a key lock.
local KEYPAD = {
	{ "Keypad", V(1.04, 0.88, 0.06), at(0.3, 0, -0.03), STEEL, M.Metal },
	{ "Lock Plate", V(0.48, 0.88, 0.05), at(-0.54, 0, -0.025), STEEL, M.Metal },
	{ "Status Rim", V(0.06, 0.22, 0.22), at(-0.54, 0.22, -0.06, 0, 90, 0), BLACK, M.SmoothPlastic, "cyl" },
	{ "Status", V(0.15, 0.15, 0.15), at(-0.54, 0.22, -0.09), BAND_RED, M.Neon, "ball" },
	{ "Lock", V(0.1, 0.27, 0.27), at(-0.54, -0.2, -0.07, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Lock Slot", V(0.045, 0.15, 0.03), at(-0.54, -0.2, -0.125), BLACK, M.SmoothPlastic },
}
local KEY_SIZE = V(0.26, 0.17, 0.09)
local KEY_PITCH = V(0.31, 0.215, 0)
local KEYS = { { "1", "2", "3" }, { "4", "5", "6" }, { "7", "8", "9" }, { "*", "0", "#" } }
for row, keys in KEYS do
	for column in keys do
		local where = at(0.3 + (2 - column) * KEY_PITCH.X, (2.5 - row) * KEY_PITCH.Y, -0.095)
		table.insert(KEYPAD, { "Key", KEY_SIZE, where, KEY, M.SmoothPlastic })
	end
end

-- The keypad on `base`. Returns its status light.
function TowerPuzzleModels.keypad(model: Model, base: CFrame): BasePart
	local status = lay(model, base, KEYPAD).Status
	-- One print for the twelve of them, on an unseen film a hair in front of their faces.
	local size = V(KEY_PITCH.X * 3, KEY_PITCH.Y * 4, 0.03)
	local film = piece("Key Print", size, base * at(0.3, 0, -0.14), KEY, M.SmoothPlastic)
	film.Transparency = 1
	film.Parent = model
	local gui = surface(film, PRINT_PIXELS, PRINT_DISTANCE)
	gui.LightInfluence = KEY_GLOW
	local width, height = KEY_SIZE.X / size.X, KEY_SIZE.Y / size.Y
	for row, keys in KEYS do
		for column, key in keys do
			local x, y = (column - 0.5) / 3 - width / 2, (row - 0.5) / 4 - height / 2
			local face = block(gui, x, y, width, height, KEY)
			words(face, key, UDim2.fromScale(0, 0.06), UDim2.fromScale(1, 0.88), INK, FONT.GothamBold)
		end
	end
	return status
end

--[[ The wiring's: an open bay, a loom coming into it, and four wires torn off
     their terminals, sprung out and up from them, their copper bare. ]]
local WIRING = {
	{ "Bay", V(1.7, 0.07, 0.17), at(0, 0.43, -0.085), STEEL, M.Metal },
	{ "Bay", V(1.7, 0.07, 0.17), at(0, -0.43, -0.085), STEEL, M.Metal },
	{ "Bay", V(0.07, 0.79, 0.17), at(-0.815, 0, -0.085), STEEL, M.Metal },
	{ "Bay", V(0.07, 0.79, 0.17), at(0.815, 0, -0.085), STEEL, M.Metal },
	{ "Terminal Strip", V(1.42, 0.17, 0.12), at(0, -0.31, -0.06), CERAMIC, M.SmoothPlastic },
	{ "Upper Strip", V(0.86, 0.15, 0.09), at(0.28, 0.31, -0.045), CERAMIC, M.SmoothPlastic },
	run("Loom", V(-0.72, 0.44, -0.08), V(-0.34, 0.17, -0.17), 0.2, BLACK, M.Rubber),
}
-- Each wire by its GeneratorConfig.Wires name: out of the loom, its bend, where the colour stops, its bare end.
local TORN: { { any } } = {
	{ "RED", V(-0.36, 0.2, -0.17), V(0.36, 0.14, -0.19), V(0.52, 0.13, -0.3), V(0.67, 0.19, -0.36) },
	{ "BLUE", V(-0.36, 0.16, -0.18), V(-0.02, 0.05, -0.2), V(0.13, 0.03, -0.31), V(0.27, 0.09, -0.37) },
	{ "GREEN", V(-0.38, 0.12, -0.18), V(-0.22, -0.02, -0.2), V(-0.11, -0.05, -0.31), V(0.01, -0.01, -0.38) },
	{ "YELLOW", V(-0.42, 0.12, -0.16), V(-0.51, 0, -0.18), V(-0.57, -0.04, -0.29), V(-0.66, 0.01, -0.36) },
}
for _, wire in TORN do
	local color = STEEL
	for _, known in GeneratorConfig.Wires do
		if known.name == wire[1] then
			color = known.color
		end
	end
	table.insert(WIRING, run("Wire", wire[2], wire[3], 0.09, color, M.SmoothPlastic))
	table.insert(WIRING, run("Wire", wire[3], wire[4], 0.09, color, M.SmoothPlastic))
	table.insert(WIRING, run("Wire End", wire[4], wire[5], 0.05, COPPER, M.Metal))
end
-- The terminals along either strip, as shares of it: on the lower one, each under its wire.
local STUDS = table.freeze({
	["Terminal Strip"] = { 0.1, 0.36, 0.61, 0.84 },
	["Upper Strip"] = { 0.12, 0.37, 0.62, 0.87 },
})
-- The bay's cover, dropped open on its hinge and hanging crooked: down from the hinge, its inside out.
local HATCH_HINGE = at(0, -0.56, -0.13, 18, 0, 5)
local HATCH = {
	{ "Hatch", V(1.56, 0.54, 0.05), at(0, -0.3, 0), PAINT, M.SmoothPlastic },
	{ "Hatch Hinge", V(1.36, 0.08, 0.08), at(0, 0, 0), STEEL, M.Metal, "cyl" },
}

-- The open wiring bay on `base`, its hatch hanging.
function TowerPuzzleModels.wiring(model: Model, base: CFrame)
	local made = lay(model, base, WIRING)
	for name, places in STUDS do
		local gui = surface(made[name], PRINT_PIXELS, PRINT_DISTANCE, true)
		local width = 0.76 * made[name].Size.Y / made[name].Size.X
		for _, x in places do
			local stud = block(gui, x - width / 2, 0.12, width, 0.76, BRASS)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = stud
			block(stud, 0.12, 0.42, 0.76, 0.16, INK)
		end
	end
	danger(lay(model, base * HATCH_HINGE, HATCH).Hatch)
end

-- ── the fuse ────────────────────────────────────────────────────────────────

--[[ Along X, about its middle: an amber glass tube with its element glowing in
     it, thin enough to read as a wire by day, ribbed caps, a blade either end
     and a printed band. No lettering: it also rides on a survivor's hip, where
     a SurfaceGui would go on showing while the body it hangs on is hidden
     (first person, BecomeWalrus). ]]
local FUSE = {
	{ "Cartridge", V(0.78, 0.41, 0.41), at(0, 0, 0), rgb(214, 158, 74), M.Glass, "cyl glass" },
	{ "Window", V(0.76, 0.08, 0.08), at(0, 0, 0), AMBER, M.Neon, "cyl" },
	{ "Cap", V(0.17, 0.45, 0.45), at(-0.465, 0, 0), ALUMINIUM, M.Metal, "cyl" },
	{ "Cap", V(0.17, 0.45, 0.45), at(0.465, 0, 0), ALUMINIUM, M.Metal, "cyl" },
	{ "Cap Rim", V(0.06, 0.48, 0.48), at(-0.385, 0, 0), STEEL, M.Metal, "cyl" },
	{ "Cap Rim", V(0.06, 0.48, 0.48), at(0.385, 0, 0), STEEL, M.Metal, "cyl" },
	{ "Blade", V(0.12, 0.05, 0.2), at(-0.58, 0, 0), COPPER, M.Metal },
	{ "Blade", V(0.12, 0.05, 0.2), at(0.58, 0, 0), COPPER, M.Metal },
	{ "Band", V(0.22, 0.43, 0.43), at(-0.23, 0, 0), PAPER, M.SmoothPlastic, "cyl" },
	{ "Band Stripe", V(0.06, 0.44, 0.44), at(-0.23, 0, 0), BAND_RED, M.SmoothPlastic, "cyl" },
}
-- How high its middle is when it lies on a bare floor: half its widest.
TowerPuzzleModels.FUSE_LIE = 0.24

-- The fuse along `frame`'s X. Returns its glowing element, which carries its light.
function TowerPuzzleModels.fuse(model: Model, frame: CFrame): BasePart
	local made = TowerPuzzleMeshes.lay(model, frame, "Fuse") or lay(model, frame, FUSE)
	return made.Window
end

-- ── the case ────────────────────────────────────────────────────────────────

--[[ A transit case, open, on its floor point: foam with three slots, the fuse in
     the middle one (`slotIn`) and nothing in the others, so that once it is taken
     nobody sees a fuse here that cannot be. The foam stands high enough for it to
     show over the rim. ]]
local CASE = {
	{ "Base", V(1.66, 0.44, 1.66), at(0, 0.24, 0), OLIVE, M.Metal },
	{ "Rim", V(1.7, 0.14, 0.09), at(0, 0.51, -0.805), ALUMINIUM, M.Metal },
	{ "Rim", V(1.7, 0.14, 0.09), at(0, 0.51, 0.805), ALUMINIUM, M.Metal },
	{ "Rim", V(0.09, 0.14, 1.52), at(-0.805, 0.51, 0), ALUMINIUM, M.Metal },
	{ "Rim", V(0.09, 0.14, 1.52), at(0.805, 0.51, 0), ALUMINIUM, M.Metal },
	{ "Foam Bed", V(1.52, 0.04, 1.52), at(0, 0.47, 0), BLACK, M.Rubber },
	{ "Foam", V(1.52, 0.1, 0.13), at(0, 0.51, -0.25), FOAM, M.Rubber },
	{ "Foam", V(1.52, 0.1, 0.13), at(0, 0.51, 0.25), FOAM, M.Rubber },
	{ "Foam", V(1.52, 0.1, 0.1), at(0, 0.51, -0.71), FOAM, M.Rubber },
	{ "Foam", V(1.52, 0.1, 0.1), at(0, 0.51, 0.71), FOAM, M.Rubber },
	{ "Foam", V(0.1, 0.085, 1.42), at(-0.71, 0.502, 0), FOAM, M.Rubber },
	{ "Foam", V(0.1, 0.085, 1.42), at(0.71, 0.502, 0), FOAM, M.Rubber },
	{ "Corner Guard", V(0.22, 0.26, 0.22), at(-0.76, 0.13, -0.76), FRAME, M.Metal },
	{ "Corner Guard", V(0.22, 0.26, 0.22), at(0.76, 0.13, -0.76), FRAME, M.Metal },
	{ "Corner Guard", V(0.22, 0.26, 0.22), at(-0.76, 0.13, 0.76), FRAME, M.Metal },
	{ "Corner Guard", V(0.22, 0.26, 0.22), at(0.76, 0.13, 0.76), FRAME, M.Metal },
	-- Its latches, undone and hanging, clear of the stencil between them.
	{ "Latch", V(0.18, 0.14, 0.05), at(-0.7, 0.45, -0.86), CHROME, M.Metal },
	{ "Latch", V(0.18, 0.14, 0.05), at(0.7, 0.45, -0.86), CHROME, M.Metal },
	{ "Latch Lever", V(0.14, 0.24, 0.04), at(-0.7, 0.3, -0.92, 25, 0, 0), CHROME, M.Metal },
	{ "Latch Lever", V(0.14, 0.24, 0.04), at(0.7, 0.3, -0.92, 25, 0, 0), CHROME, M.Metal },
	{ "Handle Bail", V(0.22, 0.03, 0.5), at(-0.92, 0.33, 0, 0, 0, 38), STEEL, M.Metal },
	{ "Handle Bail", V(0.22, 0.03, 0.5), at(0.92, 0.33, 0, 0, 0, -38), STEEL, M.Metal },
	{ "Carry Handle", V(0.62, 0.11, 0.11), at(-1, 0.26, 0, 0, 90, 0), BLACK, M.Rubber, "cyl" },
	{ "Carry Handle", V(0.62, 0.11, 0.11), at(1, 0.26, 0, 0, 90, 0), BLACK, M.Rubber, "cyl" },
	{ "Lid Hinge", V(0.3, 0.1, 0.1), at(-0.5, 0.58, 0.87), CHROME, M.Metal, "cyl" },
	{ "Lid Hinge", V(0.3, 0.1, 0.1), at(0.5, 0.58, 0.87), CHROME, M.Metal, "cyl" },
}
--[[ The lid as it lies when shut, on its hinge along the back edge; turned 102 degrees
     open. Its outside is the part's own Front, its up toward the free edge, so the print
     on it is upright to whoever comes to the open case from behind. A SurfaceGui on a
     part's Top has its up along the part's X, which on a lid lying flat is sideways. ]]
local LID_HINGE = at(0, 0.59, 0.85, 102, 0, 0)
local LID = {
	{ "Lid", V(1.7, 1.7, 0.2), at(0, 0.1, -0.85, 90, 0, 180), OLIVE, M.Metal },
	{ "Lid Foam", V(1.5, 0.05, 1.5), at(0, -0.005, -0.85), FOAM, M.Rubber },
	{ "Packing Card", V(0.9, 0.56, 0.03), at(0, -0.04, -0.92, -90, 0, 0), PAPER, M.SmoothPlastic },
}
-- The middle of the fuse, resting on the edges of its slot.
local SLOT = at(0, 0.713, 0)

-- The case on `frame` (its floor point, its front looking at the ring). Returns its base.
function TowerPuzzleModels.case(model: Model, frame: CFrame): BasePart
	if TowerPuzzleMeshes.lay(model, frame, "Case") then
		return film(model, frame, CASE, "Base")
	end
	local base = lay(model, frame, CASE).Base
	local lid = lay(model, frame * LID_HINGE, LID)
	local front = surface(base, STENCIL_PIXELS, STENCIL_DISTANCE)
	words(front, "SPARES", UDim2.fromScale(0.2, 0.18), UDim2.fromScale(0.6, 0.64), STENCIL, FONT.Michroma)
	local outside = surface(lid.Lid, STENCIL_PIXELS / 2, PRINT_DISTANCE, true)
	words(outside, "SPARES", UDim2.fromScale(0.12, 0.3), UDim2.fromScale(0.76, 0.24), STENCIL, FONT.Michroma)
	words(
		outside,
		"FUSE 70A",
		UDim2.fromScale(0.25, 0.56),
		UDim2.fromScale(0.5, 0.14),
		STENCIL,
		FONT.Michroma
	)
	local card = surface(lid["Packing Card"], PRINT_PIXELS / 2, PRINT_DISTANCE, true)
	line(card, "FUSE, 70A", 0.1, 0.4, INK, FONT.GothamBold)
	line(card, "QTY 3", 0.54, 0.32, INK, FONT.GothamBold)
	return base
end

-- Where the fuse lies in the case whose base this is, and that case's floor point.
function TowerPuzzleModels.slotIn(base: BasePart): (CFrame, Vector3)
	local frame = base.CFrame * CASE[1][3]:Inverse()
	return frame * SLOT, frame.Position
end

-- ── the note ────────────────────────────────────────────────────────────────

--[[ The clipboard behind the paper, on the paper's own tilted frame. Nothing
     of it comes over the print: the clip's jaw bites 0.06 into the paper's
     top edge, and the print starts 0.12 down. ]]
local CLIPBOARD = {
	{ "Sheet", V(1.6, 2, 0.03), at(0.03, -0.03, 0.045, 0, 0, 2.2), rgb(222, 214, 194), M.SmoothPlastic },
	{ "Sheet", V(1.6, 2, 0.03), at(-0.03, -0.05, 0.08, 0, 0, -2.8), rgb(204, 196, 176), M.SmoothPlastic },
	{ "Clipboard", V(1.86, 2.4, 0.08), at(0, -0.04, 0.14), BOARD, M.Wood },
	-- Across the paper's own corner, over the edge of it at both ends.
	{ "Tape", V(0.46, 0.13, 0.03), at(-0.69, -0.89, -0.055, 0, 0, -45), rgb(122, 124, 128), M.SmoothPlastic },
	{ "Worn Edge", V(1.5, 0.08, 0.115), at(0.1, -1.225, 0.14, 0, 0, 0.6), rgb(176, 142, 100), M.Wood },
	{ "Clip", V(0.9, 0.2, 0.05), at(0, 1.08, 0.075), ALUMINIUM, M.Metal },
	{ "Clip Jaw", V(0.78, 0.13, 0.05), at(0, 1.005, -0.035, -15, 0, 0), ALUMINIUM, M.Metal },
	{ "Clip Spring", V(0.5, 0.1, 0.1), at(0, 1.1, 0.01), STEEL, M.Metal, "cyl" },
	{ "Clip Lever", V(0.34, 0.2, 0.04), at(0, 1.2, -0.03, 25, 0, 0), ALUMINIUM, M.Metal },
	{ "Nail", V(0.04, 0.09, 0.09), at(-0.83, 1.09, 0.09, 0, 90, 0), CHROME, M.Metal, "cyl" },
	{ "Nail", V(0.04, 0.09, 0.09), at(0.83, 1.09, 0.09, 0, 90, 0), CHROME, M.Metal, "cyl" },
}
--[[ What it is nailed to, on the floor point: a stake and a cross piece, a
     pencil on a string from one end of it and a battery lantern from the other.
     The lantern hangs low, by the empty half of the page: higher, it would
     shine on the print, and it would hang in front of the keypad when the note
     has nowhere better to stand than beside its box (TowerPuzzles.besideBox). ]]
local POST = {
	{ "Post", V(0.26, 4.8, 0.22), at(0, 2.1, 0.59), WOOD, M.Wood },
	{ "Cross Piece", V(2.5, 0.22, 0.12), at(-0.04, 3.66, 0.42), WOOD, M.Wood },
	{ "Strut", V(0.14, 0.12, 0.62), at(0, 2.05, 0.19), WOOD, M.Wood },
	{
		"Dirt",
		V(0.95, 0.36, 0.8),
		at(0.08, -0.05, 0.5, 9, 25, 11),
		rgb(86, 66, 46),
		M.SmoothPlastic,
		"round",
	},
	{ "Pencil String", V(0.03, 0.8, 0.03), at(1.07, 3.18, 0.345), INK, M.Fabric },
	{
		"Pencil",
		V(0.5, 0.09, 0.09),
		at(1.07, 2.52, 0.345, 0, 0, 90),
		rgb(232, 178, 40),
		M.SmoothPlastic,
		"cyl",
	},
	{ "Pencil Tip", V(0.1, 0.06, 0.06), at(1.07, 2.22, 0.345, 0, 0, 90), rgb(214, 178, 132), M.Wood, "cyl" },
	{
		"Pencil Eraser",
		V(0.08, 0.1, 0.1),
		at(1.07, 2.81, 0.345, 0, 0, 90),
		rgb(214, 120, 116),
		M.Rubber,
		"cyl",
	},
	{ "Lantern Hook", V(0.05, 0.05, 0.56), at(-1.2, 3.72, 0.15), FRAME, M.Metal },
	{ "Lantern Cord", V(0.03, 0.96, 0.03), at(-1.2, 3.22, -0.1), INK, M.Fabric },
	{ "Lantern Cap", V(0.1, 0.32, 0.32), at(-1.2, 2.7, -0.1, 0, 0, 90), FRAME, M.Metal, "cyl" },
	{ "Lantern", V(0.26, 0.22, 0.22), at(-1.2, 2.52, -0.1, 0, 0, 90), PAPER, M.Neon, "cyl" },
	{ "Lantern Base", V(0.14, 0.34, 0.34), at(-1.2, 2.32, -0.1, 0, 0, 90), FRAME, M.Metal, "cyl" },
}

--[[ The clipboard behind the paper at `sheet`, and its stake on `frame` (the
     floor point): drawn for a paper 1.6 x 2 whose middle hangs 3 over the
     floor, tilted back 15 degrees. Returns the lantern's glass. ]]
function TowerPuzzleModels.note(model: Model, frame: CFrame, sheet: CFrame): BasePart
	lay(model, sheet, CLIPBOARD)
	return lay(model, frame, POST).Lantern
end

-- ── the tag ─────────────────────────────────────────────────────────────────

--[[ All of it on the paper's own frame, for a paper 1.2 x 1.6: a manila tag's
     clipped head over the paper, the patch round its hole a little proud, wired
     to a steel survey stake that leans back with it, orange flagging tied round
     the stake's top, its long end over the tag's shoulder and down beside it, and a
     light stick strapped on under the tag. ]]
local TAG = {
	{ "Tag Head", V(0.64, 0.31, 0.08), at(0, 0.945, 0), MANILA, M.SmoothPlastic },
	{ "Tag Shoulder", V(0.05, 0.3, 0.29), at(0.455, 0.95, 0, 0, -90, 0), MANILA, M.SmoothPlastic, "wedge" },
	{ "Tag Shoulder", V(0.05, 0.3, 0.29), at(-0.455, 0.95, 0, 0, 90, 0), MANILA, M.SmoothPlastic, "wedge" },
	{ "Eyelet", V(0.115, 0.26, 0.26), at(0, 0.95, 0, 0, 90, 0), rgb(150, 74, 44), M.SmoothPlastic, "cyl" },
	{ "Eyelet Hole", V(0.15, 0.12, 0.12), at(0, 0.95, 0, 0, 90, 0), INK, M.SmoothPlastic, "cyl" },
	{ "Tag Wire", V(0.03, 0.44, 0.03), at(0.06, 1.14, -0.03, 16, 0, -16), INK, M.Metal },
	{ "Tag Wire", V(0.03, 0.44, 0.03), at(-0.06, 1.14, -0.03, 16, 0, 16), INK, M.Metal },
	{ "Stake", V(0.18, 4.4, 0.1), at(0, -0.55, 0.09), STEEL, M.Metal },
	{ "Flagging", V(0.25, 0.26, 0.17), at(0, 1.45, 0.09), HI_VIS, M.SmoothPlastic },
	{ "Flagging", V(0.13, 0.7, 0.03), at(0.34, 1.265, -0.03, 10, 0, 51), HI_VIS, M.SmoothPlastic },
	{ "Flagging", V(0.13, 0.7, 0.03), at(0.665, 0.74, -0.07, 0, 34, 4), HI_VIS, M.SmoothPlastic },
	{ "Flagging", V(0.13, 0.52, 0.03), at(-0.24, 1.25, 0.14, 0, -26, -32), HI_VIS, M.SmoothPlastic },
	{ "Light Stick", V(0.6, 0.12, 0.12), at(0, -1.25, -0.02, 0, 0, 90), PAPER, M.Neon, "cyl" },
	{ "Light Stick End", V(0.76, 0.09, 0.09), at(0, -1.25, -0.02, 0, 0, 90), INK, M.SmoothPlastic, "cyl" },
}

-- The rest of the tag round the paper at `sheet`. Returns the light stick.
function TowerPuzzleModels.tag(model: Model, sheet: CFrame): BasePart
	return lay(model, sheet, TAG)["Light Stick"]
end

return TowerPuzzleModels
