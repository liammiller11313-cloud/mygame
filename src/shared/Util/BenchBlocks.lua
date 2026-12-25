--!strict
--[[
	BenchBlocks — the workbench out of plain Parts, for a place where nobody has imported its file.

	The bench is modeled in Blender (models/Gunsmith-1.glb). Until that file is in the place, and for any
	piece of it that did not come in well, Assets/ImportedSmith asks here for a piece of the same name, in
	the same frame and of the same size, and lays it into the same folder. So whoever puts the bench
	together (UI/Gunsmith/Scene, and the bench inside a round) never asks which of the two it has.

	It has to be decent to look at and not more: wood that is not all one color, metal that shines, a
	pegboard with holes in it. What is small and repeated (a can, a cartridge, a divider) is a handful of
	parts, because there are a dozen of each.

	Frames are the ones of docs/GUNSMITH.md. A thing that stands on the bench has the bench's own: the
	middle of its top, X to the right, Y up, Z toward whoever sits at it. A thing that is moved about has
	one of its own.
]]

local SmithPieces = require(script.Parent.SmithPieces)

local BenchBlocks = {}

local V = Vector3.new
local AT = CFrame.new
local M = Enum.Material

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local WOOD = rgb(122, 80, 47)
local WOOD_DARK = rgb(88, 57, 34)
local WOOD_PALE = rgb(156, 112, 68)
local STEEL = rgb(148, 150, 152)
local STEEL_DARK = rgb(72, 74, 78)
local BRASS = rgb(206, 158, 74)
local RUBBER = rgb(36, 50, 43)
local LINE = rgb(98, 124, 104)
local PAPER = rgb(214, 200, 160)
local WHITE = rgb(236, 234, 228)
local BLACK = rgb(26, 26, 28)
local FELT = rgb(48, 34, 28)

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local ALONG = CFrame.Angles(0, math.rad(90), 0)

local function turned(x: number, y: number, z: number, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

-- What is built here, by name: each is handed the model it goes into.
local MAKE: { [string]: (Model) -> () } = {}

local function part(into: Model, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
	local made = Instance.new("Part")
	made.Name = "Block"
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Material = material or M.Wood
	made.Parent = into
	return made
end

-- Round, `long` along the X of `at`.
local function rod(
	into: Model,
	long: number,
	thick: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local made = part(into, V(long, thick, thick), at, color, material or M.Metal)
	made.Shape = Enum.PartType.Cylinder
	return made
end

local function ball(into: Model, across: number, at: CFrame, color: Color3, material: Enum.Material?): Part
	local made = part(into, V(across, across, across), at, color, material or M.SmoothPlastic)
	made.Shape = Enum.PartType.Ball
	return made
end

local function point(into: Model, name: string, at: CFrame)
	local first = into:FindFirstChildWhichIsA("BasePart")
	if first then
		local mark = Instance.new("Attachment")
		mark.Name = name
		mark.CFrame = first.CFrame:ToObjectSpace(at)
		mark.Parent = first
	end
end

-- No two boards of an old bench are of one color.
local function shade(color: Color3, index: number): Color3
	local by = 0.9 + (index * 37 % 11) * 0.02
	return Color3.new(math.min(color.R * by, 1), math.min(color.G * by, 1), math.min(color.B * by, 1))
end

-- ── the bench itself ────────────────────────────────────────────────────────

function MAKE.GS_Top(into)
	for index = 0, 4 do
		local z = -2.1 + index
		part(
			into,
			V(14.4, 0.3, 0.985),
			AT(0, -0.15, z + (if index == 4 then -0.03 else 0)),
			shade(WOOD, index)
		)
	end
	-- What is seen between them, and the worn edge in front.
	part(into, V(14.36, 0.2, 4.9), AT(0, -0.17, -0.1), rgb(40, 25, 15))
	part(into, V(14.4, 0.1, 0.05), turned(0, -0.03, 2.405, 45, 0, 0), WOOD_PALE)
	for index = 0, 5 do
		local x = -6.6 + index * 2.64
		for _, z in { -2.0, 0.05, 2.05 } do
			rod(into, 0.012, 0.09, AT(x, 0.002, z) * UPRIGHT, STEEL_DARK)
		end
	end
end

function MAKE.GS_Mat(into)
	part(into, V(7.4, 0.05, 2.76), AT(-0.35, 0.025, 0), RUBBER, M.Fabric)
	for index = -7, 7 do
		local long = index % 2 == 0
		local line = part(
			into,
			V(if long then 0.014 else 0.008, 0.004, 2.5),
			AT(-0.35 + index * 0.5, 0.052, 0),
			LINE,
			M.SmoothPlastic
		)
		line.Transparency = if long then 0.35 else 0.65
	end
	for index = -2, 2 do
		local line = part(into, V(7.2, 0.004, 0.012), AT(-0.35, 0.052, index * 0.5), LINE, M.SmoothPlastic)
		line.Transparency = if index == 0 then 0.35 else 0.6
	end
	-- The rulers on two of its edges.
	for index = 0, 28 do
		local tall = if index % 4 == 0 then 0.13 else 0.07
		part(
			into,
			V(0.014, 0.004, tall),
			AT(-3.85 + index * 0.25, 0.053, 1.33 - tall * 0.5),
			PAPER,
			M.SmoothPlastic
		)
	end
	for index = 0, 10 do
		local wide = if index % 2 == 0 then 0.13 else 0.07
		part(
			into,
			V(wide, 0.004, 0.014),
			AT(-4.0 + wide * 0.5, 0.053, -1.25 + index * 0.25),
			PAPER,
			M.SmoothPlastic
		)
	end
end

function MAKE.GS_Shelf(into)
	part(into, V(14.4, 0.12, 1.05), AT(0, 0.57, -2.72), WOOD_DARK)
	part(into, V(14.4, 0.32, 0.08), AT(0, 0.51, -2.24), shade(WOOD, 3))
	part(into, V(14.4, 0.03, 0.03), turned(0, 0.665, -2.21, 45, 0, 0), WOOD_PALE)
	for _, x in { -6.4, 0, 6.4 } do
		part(into, V(0.14, 0.51, 0.9), AT(x, 0.255, -2.75), WOOD_DARK)
	end
	-- The nails the charms hang from.
	for index = 0, 9 do
		rod(into, 0.16, 0.022, turned(-1.6 + index * 0.36, 0.42, -2.13, 0, 90, 0), STEEL)
	end
end

function MAKE.GS_Board(into)
	part(into, V(16, 6.5, 0.12), AT(0, 3.25, -3.46), rgb(134, 104, 68), M.WoodPlanks)
	part(into, V(16, 0.16, 0.2), AT(0, 6.45, -3.36), WOOD_DARK)
	for _, x in { -7.95, 7.95 } do
		part(into, V(0.16, 6.5, 0.2), AT(x, 3.25, -3.36), WOOD_DARK)
	end
	-- Holes: rows of them drawn as one dark dotted line each would be a texture, so there are only a few.
	for row = 0, 7 do
		for column = 0, 14 do
			local hole = part(
				into,
				V(0.05, 0.05, 0.01),
				AT(-7 + column + (row % 2) * 0.5, 1.2 + row * 0.7, -3.398),
				rgb(52, 36, 24),
				M.SmoothPlastic
			)
			hole.CastShadow = false
		end
	end
end

function MAKE.GS_BoardTools(into)
	local paint = rgb(196, 176, 132)
	local function outline(x: number, y: number, wide: number, tall: number, turn: number)
		local shape =
			part(into, V(wide, tall, 0.01), turned(x, y, -3.392, 0, 0, turn), paint, M.SmoothPlastic)
		shape.Transparency = 0.55
		shape.CastShadow = false
	end
	-- A hammer.
	outline(-5.4, 3.9, 0.36, 2.2, 0)
	part(into, V(0.16, 1.9, 0.12), AT(-5.4, 3.8, -3.3), WOOD_PALE)
	part(into, V(0.8, 0.26, 0.2), AT(-5.4, 4.8, -3.28), STEEL_DARK, M.Metal)
	-- Three spanners, big to small.
	for index = 0, 2 do
		local tall = 1.7 - index * 0.32
		local x = -4.1 + index * 0.62
		outline(x, 4.0, 0.3, tall + 0.25, 0)
		part(into, V(0.14, tall, 0.05), AT(x, 4.0, -3.33), STEEL, M.Metal)
		for _, y in { tall * 0.5, -tall * 0.5 } do
			rod(into, 0.06, 0.32, AT(x, 4.0 + y, -3.33) * ALONG, STEEL)
		end
	end
	-- A saw, and a square.
	outline(4.4, 4.2, 2.6, 0.9, -8)
	part(into, V(2.1, 0.46, 0.03), turned(4.1, 4.15, -3.34, 0, 0, -8), STEEL, M.Metal)
	part(into, V(0.6, 0.8, 0.12), turned(5.4, 4.0, -3.32, 0, 0, -8), shade(WOOD, 2))
	outline(2.0, 4.1, 0.2, 1.7, 0)
	part(into, V(0.12, 1.5, 0.04), AT(2.0, 4.1, -3.34), STEEL, M.Metal)
	part(into, V(0.9, 0.14, 0.06), AT(2.4, 3.4, -3.33), STEEL, M.Metal)
	-- And one that somebody took and never brought back.
	outline(0.2, 4.3, 0.34, 1.9, 24)
	outline(-0.18, 5.15, 0.9, 0.24, 24)
end

function MAKE.GS_Face(into)
	local wood = shade(WOOD_DARK, 1)
	part(into, V(2.85, 0.6, 0.12), AT(-5.775, -0.6, 2.36), wood)
	part(into, V(3.55, 0.6, 0.12), AT(5.425, -0.6, 2.36), wood)
	part(into, V(8.0, 0.1, 0.12), AT(-0.35, -0.85, 2.36), wood)
	part(into, V(8.0, 0.56, 0.04), AT(-0.35, -0.58, 0.2), rgb(16, 11, 8))
end

function MAKE.GS_DrawerFront(into)
	part(into, V(8.0, 0.6, 0.16), AT(0, 0, 0.08), WOOD)
	part(into, V(7.6, 0.4, 0.02), AT(0, 0, 0.17), shade(WOOD, 5))
	rod(into, 1.1, 0.07, AT(0, -0.03, 0.3), BRASS)
	for _, x in { -0.5, 0.5 } do
		rod(into, 0.14, 0.09, AT(x, -0.03, 0.23) * ALONG, BRASS)
	end
	part(into, V(0.9, 0.24, 0.03), AT(0, 0.19, 0.185), BRASS, M.Metal)
	part(into, V(0.78, 0.15, 0.03), AT(0, 0.19, 0.19), PAPER, M.SmoothPlastic)
	for _, x in { -3.7, 3.7 } do
		for _, y in { -0.2, 0.2 } do
			rod(into, 0.01, 0.07, AT(x, y, 0.165) * ALONG, STEEL_DARK)
		end
	end
end

function MAKE.GS_DrawerBox(into)
	part(into, V(8.0, 0.06, 2.0), AT(0, -0.26, -1), WOOD_DARK)
	part(into, V(7.84, 0.02, 1.9), AT(0, -0.225, -1), FELT, M.Fabric)
	for _, x in { -3.96, 3.96 } do
		part(into, V(0.08, 0.44, 2.0), AT(x, -0.07, -1), shade(WOOD, 4))
	end
	part(into, V(7.84, 0.4, 0.08), AT(0, -0.09, -1.96), shade(WOOD, 4))
end

function MAKE.GS_Divider(into)
	part(into, V(0.06, 0.4, 1.86), AT(0, 0.2, 0), shade(WOOD, 6))
	part(into, V(0.07, 0.02, 1.86), AT(0, 0.41, 0), WOOD_PALE)
end

function MAKE.GS_Legs(into)
	for _, x in { -6.6, 6.6 } do
		for _, z in { -2.2, 1.9 } do
			part(into, V(0.44, 2.95, 0.44), AT(x, -1.775, z), shade(WOOD_DARK, x > 0 and 2 or 7))
		end
		part(into, V(0.16, 0.4, 3.7), AT(x, -2.6, -0.15), WOOD_DARK)
	end
	part(into, V(13.2, 0.12, 3.6), AT(0, -2.46, -0.15), shade(WOOD, 8))
	-- An ammunition can, a crate and a heap of rags on the lower board.
	part(into, V(1.5, 0.95, 0.75), AT(-4.6, -1.92, 0.3), rgb(74, 84, 58), M.Metal)
	part(into, V(1.54, 0.16, 0.79), AT(-4.6, -1.4, 0.3), rgb(82, 92, 64), M.Metal)
	rod(into, 0.7, 0.07, AT(-4.6, -1.28, 0.3), STEEL_DARK)
	part(into, V(2.2, 1.0, 1.5), AT(2.9, -1.9, -0.1), WOOD_PALE, M.WoodPlanks)
	for _, y in { -2.2, -1.6 } do
		part(into, V(2.24, 0.12, 1.54), AT(2.9, y, -0.1), WOOD, M.Wood)
	end
	part(into, V(1.3, 0.28, 0.9), turned(5.1, -2.26, 0.2, 0, 24, 3), rgb(150, 70, 52), M.Fabric)
	part(into, V(0.9, 0.2, 0.7), turned(5.3, -2.04, 0.1, 5, -18, -6), rgb(168, 158, 134), M.Fabric)
end

function MAKE.GS_Lamp(into)
	-- Its mouth at (-0.4, 5.4, 0.3). None of it throws a shadow: the light it stands for comes past it.
	local at = V(-0.4, 5.4, 0.3)
	local enamel = rgb(58, 82, 66)
	local function ring(y: number, across: number, tall: number, color: Color3, material: Enum.Material?)
		rod(into, tall, across, CFrame.new(at + V(0, y, 0)) * UPRIGHT, color, material)
	end
	ring(0.05, 1.9, 0.1, enamel)
	ring(0.16, 1.6, 0.14, enamel)
	ring(0.3, 1.2, 0.16, enamel)
	ring(0.45, 0.8, 0.16, enamel)
	ring(0.66, 0.34, 0.3, STEEL_DARK)
	ring(1.9, 0.05, 2.3, BLACK, M.SmoothPlastic)
	ball(into, 0.42, CFrame.new(at + V(0, 0.02, 0)), rgb(255, 226, 172), M.Neon)
	rod(into, 0.9, 0.02, CFrame.new(at + V(0.6, -0.45, 0)) * UPRIGHT, BRASS)
	ball(into, 0.09, CFrame.new(at + V(0.6, -0.93, 0)), BRASS, M.Metal)
	for _, made in into:GetChildren() do
		if made:IsA("BasePart") then
			made.CastShadow = false
		end
	end
end

-- ── what stands about on it ─────────────────────────────────────────────────

function MAKE.GS_Vise(into)
	local blue = rgb(52, 74, 96)
	part(into, V(1.3, 0.24, 1.0), AT(5.7, 0.12, -1.4), blue, M.Metal)
	part(into, V(0.7, 0.6, 0.7), AT(5.7, 0.5, -1.4), blue, M.Metal)
	part(into, V(1.3, 0.34, 0.34), AT(5.7, 0.94, -1.62), blue, M.Metal)
	part(into, V(1.3, 0.34, 0.24), AT(5.7, 0.94, -1.1), blue, M.Metal)
	part(into, V(1.2, 0.26, 0.06), AT(5.7, 1.0, -1.42), STEEL, M.Metal)
	part(into, V(1.2, 0.26, 0.06), AT(5.7, 1.0, -1.25), STEEL, M.Metal)
	rod(into, 0.9, 0.16, AT(5.7, 0.62, -0.75) * ALONG, STEEL)
	rod(into, 1.0, 0.07, turned(5.7, 0.62, -0.4, 0, 0, 24), STEEL)
end

function MAKE.GS_ToolRoll(into)
	part(into, V(1.9, 0.05, 1.5), AT(5.0, 0.025, 0.1), rgb(112, 104, 72), M.Fabric)
	part(into, V(1.0, 0.06, 1.46), AT(5.42, 0.055, 0.1), rgb(98, 90, 62), M.Fabric)
	local colors = { rgb(178, 52, 38), rgb(44, 78, 118), rgb(196, 152, 52), rgb(56, 60, 62) }
	for index, color in colors do
		local z = -0.42 + (index - 1) * 0.34
		rod(into, 0.62, 0.17, AT(4.44, 0.12, z), color, M.SmoothPlastic)
		rod(into, 0.8, 0.06, AT(5.12, 0.11, z), STEEL)
	end
end

function MAKE.GS_HexKey(into)
	-- Its own frame: the tip of the short end, which points down.
	rod(into, 0.34, 0.07, AT(0, 0.17, 0) * UPRIGHT, STEEL_DARK)
	ball(into, 0.075, AT(0, 0.34, 0), STEEL_DARK, M.Metal)
	rod(into, 1.0, 0.07, AT(0.5, 0.34, 0), STEEL_DARK)
end

function MAKE.GS_Mug(into)
	local at = V(-5.3, 0, -0.9)
	rod(into, 0.55, 0.54, CFrame.new(at + V(0, 0.275, 0)) * UPRIGHT, WHITE, M.SmoothPlastic)
	rod(into, 0.012, 0.46, CFrame.new(at + V(0, 0.553, 0)) * UPRIGHT, rgb(44, 27, 17), M.SmoothPlastic)
	-- His face on it: two eyes, a snout, two tusks.
	for _, x in { -0.07, 0.07 } do
		ball(into, 0.05, CFrame.new(at + V(x, 0.42, 0.262)), BLACK)
		ball(into, 0.13, CFrame.new(at + V(x * 0.8, 0.3, 0.24)), rgb(150, 104, 74))
		part(
			into,
			V(0.035, 0.14, 0.03),
			CFrame.new(at + V(x * 0.8, 0.19, 0.285)),
			rgb(255, 250, 236),
			M.SmoothPlastic
		)
	end
	part(into, V(0.07, 0.34, 0.07), CFrame.new(at + V(-0.36, 0.28, 0)), WHITE, M.SmoothPlastic)
	for _, y in { 0.42, 0.14 } do
		part(into, V(0.14, 0.07, 0.07), CFrame.new(at + V(-0.3, y, 0)), WHITE, M.SmoothPlastic)
	end
end

function MAKE.GS_Radio(into)
	local at = V(5.3, 0.63, -2.75)
	part(into, V(1.4, 0.8, 0.5), CFrame.new(at + V(0, 0.4, 0)), rgb(92, 62, 44), M.Wood)
	part(into, V(0.76, 0.6, 0.02), CFrame.new(at + V(-0.24, 0.4, 0.255)), rgb(46, 40, 32), M.Fabric)
	part(into, V(0.4, 0.2, 0.02), CFrame.new(at + V(0.42, 0.55, 0.255)), rgb(232, 206, 140), M.SmoothPlastic)
	for _, x in { 0.32, 0.54 } do
		rod(into, 0.06, 0.14, CFrame.new(at + V(x, 0.25, 0.27)) * ALONG, BRASS)
	end
	rod(into, 1.3, 0.025, turned(at.X + 0.8, at.Y + 1.3, at.Z - 0.1, 0, 0, 62), STEEL)
end

function MAKE.GS_LabelMaker(into)
	local at = V(3.0, 0.63, -2.72)
	part(into, V(1.2, 0.34, 0.42), CFrame.new(at + V(0, 0.17, 0)), rgb(64, 92, 104), M.SmoothPlastic)
	rod(into, 0.12, 0.66, CFrame.new(at + V(-0.16, 0.41, 0)) * UPRIGHT, rgb(32, 34, 36), M.SmoothPlastic)
	rod(into, 0.03, 0.5, CFrame.new(at + V(-0.16, 0.48, 0)) * UPRIGHT, PAPER, M.SmoothPlastic)
	part(
		into,
		V(0.6, 0.1, 0.16),
		turned(at.X + 0.62, at.Y + 0.4, at.Z, 0, 0, 14),
		rgb(52, 74, 84),
		M.SmoothPlastic
	)
	part(into, V(0.5, 0.02, 0.18), CFrame.new(at + V(-0.8, 0.12, 0.02)), rgb(178, 40, 32), M.SmoothPlastic)
end

function MAKE.GS_LabelStrip(into)
	part(into, V(1, 0.02, 0.2), AT(0, 0, 0), rgb(178, 40, 32), M.SmoothPlastic)
	part(into, V(1, 0.022, 0.016), AT(0, 0.001, 0.088), rgb(150, 30, 24), M.SmoothPlastic)
	part(into, V(1, 0.022, 0.016), AT(0, 0.001, -0.088), rgb(150, 30, 24), M.SmoothPlastic)
end

function MAKE.GS_Can(into)
	-- Upright on its bottom. The label goes round it, and the cap is GS_CanBand's.
	rod(into, 0.78, 0.4, AT(0, 0.39, 0) * UPRIGHT, STEEL)
	rod(into, 0.46, 0.412, AT(0, 0.36, 0) * UPRIGHT, WHITE, M.SmoothPlastic)
	rod(into, 0.04, 0.42, AT(0, 0.02, 0) * UPRIGHT, STEEL_DARK)
end

function MAKE.GS_CanBand(into)
	rod(into, 0.2, 0.32, AT(0, 0.89, 0) * UPRIGHT, WHITE, M.SmoothPlastic)
	rod(into, 0.05, 0.38, AT(0, 0.79, 0) * UPRIGHT, WHITE, M.SmoothPlastic)
	rod(into, 0.14, 0.422, AT(0, 0.36, 0) * UPRIGHT, WHITE, M.SmoothPlastic)
end

function MAKE.GS_Block(into)
	part(into, V(3.1, 0.2, 0.5), AT(-2.2, 0.1, 1.87), WOOD_PALE)
	part(into, V(3.06, 0.022, 0.46), AT(-2.2, 0.209, 1.87), shade(WOOD_PALE, 8))
	for index = 0, 19 do
		local x, z = -3.55 + (index % 10) * 0.3, 1.76 + math.floor(index / 10) * 0.22
		rod(into, 0.004, 0.135, AT(x, 0.2215, z) * UPRIGHT, rgb(38, 25, 15), M.Wood)
	end
end

function MAKE.GS_Round(into)
	rod(into, 0.24, 0.115, AT(0, 0.12, 0) * UPRIGHT, BRASS)
	rod(into, 0.02, 0.12, AT(0, 0.01, 0) * UPRIGHT, rgb(166, 122, 54))
	rod(into, 0.06, 0.09, AT(0, 0.265, 0) * UPRIGHT, rgb(186, 112, 74))
	ball(into, 0.09, AT(0, 0.295, 0), rgb(186, 112, 74), M.Metal)
end

function MAKE.GS_Oil(into)
	local at = V(-5.6, 0, 0.6)
	rod(into, 0.4, 0.5, CFrame.new(at + V(0, 0.2, 0)) * UPRIGHT, rgb(166, 66, 40))
	rod(into, 0.14, 0.34, CFrame.new(at + V(0, 0.47, 0)) * UPRIGHT, rgb(166, 66, 40))
	rod(into, 0.7, 0.05, turned(at.X + 0.2, at.Y + 0.8, at.Z, 0, 0, 62), BRASS)
end

function MAKE.GS_Rag(into)
	local cloth = rgb(166, 70, 54)
	part(into, V(0.8, 0.05, 0.6), turned(-4.9, 0.03, 1.5, 0, 18, 0), cloth, M.Fabric)
	part(into, V(0.5, 0.09, 0.32), turned(-4.8, 0.07, 1.46, 4, -22, 5), shade(cloth, 1), M.Fabric)
	part(into, V(0.34, 0.07, 0.3), turned(-5.06, 0.08, 1.58, -6, 40, -4), shade(cloth, 8), M.Fabric)
end

function MAKE.GS_Jar(into)
	local at = V(4.5, 0, 1.6)
	rod(into, 0.3, 0.42, CFrame.new(at + V(0, 0.16, 0)) * UPRIGHT, rgb(120, 122, 122))
	local glass =
		rod(into, 0.52, 0.5, CFrame.new(at + V(0, 0.26, 0)) * UPRIGHT, rgb(206, 220, 214), M.SmoothPlastic)
	glass.Transparency = 0.6
	rod(into, 0.12, 0.52, CFrame.new(at + V(0, 0.58, 0)) * UPRIGHT, rgb(150, 112, 60))
end

function MAKE.GS_Brushes(into)
	local at = V(5.9, 0, 1.3)
	rod(into, 0.5, 0.44, CFrame.new(at + V(0, 0.25, 0)) * UPRIGHT, rgb(110, 114, 112))
	for index = 0, 3 do
		local lean = turned(
			at.X + (index - 1.5) * 0.07,
			at.Y + 0.62,
			at.Z + (index % 2) * 0.08 - 0.04,
			index * 6 - 9,
			0,
			(1.5 - index) * 9
		)
		rod(into, 0.7, 0.05, lean * UPRIGHT, shade(WOOD_PALE, index * 3), M.Wood)
		part(into, V(0.12, 0.16, 0.05), lean * AT(0, 0.42, 0), rgb(70, 54, 40), M.Fabric)
	end
end

-- ── Wally, who sits on the shelf ────────────────────────────────────────────

local FUR = rgb(142, 98, 70)
local BELLY = rgb(196, 160, 124)

function MAKE.GS_Wally(into)
	local at = V(4.15, 0.63, -2.7)
	ball(into, 0.6, CFrame.new(at + V(0, 0.27, 0)), FUR, M.Fabric)
	ball(into, 0.44, CFrame.new(at + V(0, 0.24, 0.11)), BELLY, M.Fabric)
	for _, side in { -1, 1 } do
		part(
			into,
			V(0.14, 0.32, 0.12),
			turned(at.X + side * 0.3, at.Y + 0.28, at.Z + 0.08, 0, 0, side * 32),
			FUR,
			M.Fabric
		)
		part(
			into,
			V(0.18, 0.1, 0.3),
			turned(at.X + side * 0.17, at.Y + 0.05, at.Z + 0.28, 0, side * 16, 0),
			FUR,
			M.Fabric
		)
	end
	point(into, "Neck", CFrame.new(at + V(0, 0.5, 0)))
end

function MAKE.GS_WallyHead(into)
	-- Its own frame: the neck. He looks along +Z.
	ball(into, 0.46, AT(0, 0.19, 0), FUR, M.Fabric)
	for _, side in { -1, 1 } do
		ball(into, 0.2, AT(side * 0.075, 0.12, 0.18), BELLY, M.Fabric)
		ball(into, 0.055, AT(side * 0.1, 0.27, 0.19), BLACK, M.Glass)
		part(
			into,
			V(0.045, 0.2, 0.04),
			turned(side * 0.07, -0.02, 0.24, -6, 0, side * 4),
			rgb(250, 244, 226),
			M.SmoothPlastic
		)
		for index = 0, 1 do
			rod(
				into,
				0.012,
				0.012,
				AT(side * (0.06 + index * 0.05), 0.12 - index * 0.03, 0.27) * ALONG,
				BLACK,
				M.SmoothPlastic
			)
		end
	end
	ball(into, 0.09, AT(0, 0.2, 0.25), BLACK, M.SmoothPlastic)
end

-- ── the module ──────────────────────────────────────────────────────────────

local names = {}
for name in MAKE do
	table.insert(names, name)
end
table.sort(names)
BenchBlocks.names = table.freeze(names)

--[[ The piece of that name, with its pivot where the frame of the modeled one is. Nil for a name that is
     none of the bench's. ]]
function BenchBlocks.build(name: string): Model?
	local make = MAKE[name]
	if not make or string.sub(name, 1, #SmithPieces.Bench) ~= SmithPieces.Bench then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = name
	make(model)
	model.WorldPivot = CFrame.identity
	return model
end

return table.freeze(BenchBlocks)
