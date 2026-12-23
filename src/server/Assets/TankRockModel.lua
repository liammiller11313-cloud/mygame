--!strict
--[[
	TankRockModel — the chunk of road a Tank tears up and throws.

	A broken slab of asphalt with a scrap of yellow line on it, the concrete it
	was laid on, in slabs of its own with the rebar torn out of them, and the
	earth that came up with the lot: clods, a few stones, a root, and the end of
	a pipe that ran there.

	── ONLY THE CORE COUNTS ───────────────────────────────────────────────────
	Specials/Tank makes the core, a cube of concrete, and it is the core that is
	held, thrown, traced and burst. `dress` builds the chunk round it and hides
	it. Every piece is welded to the core and parented under it, so whatever
	destroys the rock takes the look with it; is massless, so the core alone is
	the throw's weight and its middle; and collides with nothing and answers no
	ray and no touch. Massless parts do not become an assembly's root while there
	is one with mass, and no piece is as long as the core on any side besides, so
	the core stays the root.

	── WHAT MAKES IT EARTH, AND NOT BROWN BOXES ───────────────────────────────
	No clod is seen whole. They are tilted blocks and balls sunk into two big
	balls at the heart of it and into each other, so what shows of one is a
	corner, an edge or a low dome. A program settled them: it nudged each until
	little of the two hearts was bare, no flat face showed much more than a stud
	and a half of itself, and nothing hung in front of the face of the Tank that
	holds it. The numbers are not round for that reason, and nudging one of them
	bares a face somewhere: turn it all the way round after a change.

	The road's plates lie level, each a hair over or under its neighbors. Tipped,
	they cut through each other, and the points that came up through the next
	plate were dark slivers all over the road.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaycastUtil = require(ReplicatedStorage:WaitForChild("Shared").Util.RaycastUtil)

local TankRockModel = {}

--[[ The core the rows below were drawn round, in studs. A bigger or a smaller
     one (Tank's ROCK_CORE) gets the whole chunk scaled with it. ]]
local CORE = 4.33

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[ Position, then rotation in DEGREES, applied as CFrame.Angles does. ]]
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

local M = Enum.Material

local ASPHALT = rgb(98, 98, 102)
local ASPHALT_WORN = rgb(114, 113, 114)
local PAINT = rgb(230, 178, 54)
local CONCRETE = rgb(160, 154, 143)
local CONCRETE_DIM = rgb(138, 132, 122)
local GRAVEL = rgb(150, 141, 127)
local DIRT = rgb(154, 128, 97)
local DIRT_DARK = rgb(126, 102, 76)
local DIRT_PALE = rgb(178, 152, 118)
local STONE = rgb(178, 168, 150)
local IRON = rgb(108, 114, 118)
local BORE = rgb(22, 20, 18)
local RUST = rgb(124, 74, 48)
local ROOT = rgb(158, 128, 92)

--[[ The rows are drawn in the road's own frame: X along the yellow line, Y up
     out of the asphalt, Z toward the edge the rebar sticks out of. This tips
     the lot toward the core's +Z, which is the side a Tank turns to whoever it
     is aiming at (heldFrame, in Specials/Tank). It holds the rock over their
     heads, and they would see nothing of a road that lay flat up there. And it
     lifts the lot half a stud: the Tank's head is right under the core, and a
     look that hung round the core's middle would come down over it. ]]
local LEAN = CFrame.new(0, 0.5, 0) * CFrame.Angles(math.rad(52), 0, math.rad(-9))

--[[ One row per piece: name, shape, size, where, color, material, and "shadow"
     for the few big ones that cast one. The core is unseen, so it cannot. ]]
local PIECES: { { any } } = {
	-- The road: plates that lie level, a hair over or under each other
	{ "Asphalt", "block", V(4.3, 0.66, 4.3), at(0, 2.215, -0.11, 0, -27), ASPHALT, M.Asphalt, "shadow" },
	{
		"Asphalt",
		"wedge",
		V(0.66, 3.06, 4.06),
		at(-0.65, 2.115, 1.49, 0, -80, 90),
		ASPHALT_WORN,
		M.Asphalt,
		"shadow",
	},
	{
		"Asphalt",
		"wedge",
		V(0.66, 3.69, 2.49),
		at(1.72, 2.311, 0.84, 0, 29, 90),
		ASPHALT,
		M.Asphalt,
		"shadow",
	},
	{
		"Asphalt",
		"wedge",
		V(0.66, 4.04, 3.26),
		at(0.69, 2.162, -1.69, 0, 114, 90),
		ASPHALT_WORN,
		M.Asphalt,
		"shadow",
	},
	{
		"Asphalt",
		"wedge",
		V(0.66, 2.72, 4.04),
		at(-1.46, 2.178, -1.21, 0, -173, 90),
		ASPHALT,
		M.Asphalt,
		"shadow",
	},
	{ "Asphalt", "block", V(2.23, 0.66, 2.12), at(2.07, 2.062, 2.65, 0, -52), ASPHALT_WORN, M.Asphalt },
	{ "Asphalt", "block", V(2.01, 0.66, 2.23), at(-2.81, 2.343, -2.6, 0, 12), ASPHALT, M.Asphalt },
	-- What is left of the yellow line
	{ "Paint", "block", V(2.97, 0.1, 0.64), at(-1.41, 2.521, 0.64, 0, 12), PAINT, M.Concrete },
	{ "Paint", "block", V(1.43, 0.1, 0.64), at(3.18, 2.616, -0.45, 0, 14), PAINT, M.Concrete },
	-- What it was laid on: broken slabs of concrete, one of them still a bed of gravel
	{
		"Concrete",
		"block",
		V(2.12, 0.64, 2.44),
		at(2.49, 1.43, 0.37, 7, 14, -13),
		CONCRETE,
		M.Concrete,
		"shadow",
	},
	{
		"Concrete",
		"block",
		V(2.54, 0.58, 1.8),
		at(0.48, 1.38, 2.12, -13, -20, 5),
		CONCRETE_DIM,
		M.Concrete,
		"shadow",
	},
	{
		"Concrete",
		"block",
		V(2.01, 0.64, 2.33),
		at(-2.33, 1.43, 1.01, 9, 28, 12),
		CONCRETE,
		M.Concrete,
		"shadow",
	},
	{
		"Concrete",
		"block",
		V(2.44, 0.58, 1.91),
		at(-1.85, 1.38, -1.85, 12, -34, 8),
		CONCRETE_DIM,
		M.Concrete,
	},
	{ "Gravel", "block", V(2.33, 0.64, 1.91), at(1.27, 1.43, -2.17, -9, 18, -7), GRAVEL, M.Pebble },
	-- What was in the earth
	{ "Stone", "block", V(1.43, 0.8, 1.11), at(2.31, -0.98, -1.78, 28, -36, 24), STONE, M.Slate },
	{ "Stone", "block", V(1.11, 0.69, 0.95), at(-2.32, -1.76, -0.5, 20, 48, -34), STONE, M.Slate },
	{ "Stone", "block", V(0.8, 0.95, 1.17), at(0.11, -2.75, -2.22, -40, 22, 31), STONE, M.Slate },
	-- The earth: its two hearts, and then the clods
	{ "Earth", "ball", V(4.13, 4.13, 4.13), at(-0.64, -0.45, -0.32), DIRT_DARK, M.Ground, "shadow" },
	{ "Earth", "ball", V(4.13, 4.13, 4.13), at(0.8, -0.66, -0.8), DIRT_DARK, M.Ground, "shadow" },
	{ "Earth", "block", V(2.23, 1.7, 1.31), at(-1.93, -0.87, -0.85, -7, 84, -4), DIRT, M.Slate },
	{ "Earth", "block", V(1.17, 1.41, 2.53), at(0.6, -2.07, -1.71, -148, 127, -47), DIRT_DARK, M.Ground },
	{ "Earth", "block", V(1.54, 2.54, 1.19), at(-0.22, -1.56, -1.49, 65, -97, -77), DIRT_PALE, M.Ground },
	{ "Earth", "ball", V(1.59, 1.59, 1.59), at(-2.05, 0.34, -1.04), DIRT, M.Ground },
	{ "Earth", "block", V(2.54, 1.38, 2.54), at(1.67, -0.98, -0.01, -78, 22, 42), DIRT_DARK, M.Slate },
	{ "Earth", "block", V(1.23, 1.17, 1.44), at(-1.46, -0.68, 1.02, 113, -31, -36), DIRT, M.Ground },
	{ "Earth", "ball", V(1.79, 1.79, 1.79), at(0.11, -0.8, 0.95), DIRT_DARK, M.Ground },
	{ "Earth", "block", V(2.23, 2.51, 1.73), at(-1.67, -0.16, -0.52, 60, 33, 167), DIRT_PALE, M.Ground },
	{ "Earth", "block", V(1.24, 2.01, 1.23), at(-0.49, -1.91, -0.21, 168, -21, 57), DIRT, M.Slate },
	{ "Earth", "block", V(1.17, 2.44, 1.17), at(-1.65, 0.53, -0.99, -91, 45, -21), DIRT_DARK, M.Ground },
	{ "Earth", "block", V(1.17, 1.35, 2.54), at(0.02, -1.87, -1.83, -45, -76, 45), DIRT, M.Ground },
	{ "Earth", "block", V(1.53, 1.2, 2.54), at(-1.91, -0.69, -1.06, -39, 158, -22), DIRT_DARK, M.Ground },
	{ "Earth", "block", V(1.17, 1.37, 2.48), at(2.14, -0.33, -0.37, 80, 25, 109), DIRT_PALE, M.Slate },
	{ "Earth", "ball", V(1.59, 1.59, 1.59), at(-0.6, -0.16, 1.36), DIRT, M.Ground },
	{ "Earth", "block", V(2.54, 1.39, 1.17), at(1.8, -1.03, -1.52, 23, -152, 102), DIRT_DARK, M.Ground },
	{ "Earth", "ball", V(2.76, 2.76, 2.76), at(1.07, -1.21, -0.04), DIRT, M.Ground },
	{ "Earth", "ball", V(1.6, 1.6, 1.6), at(1.43, -1.7, 0.38), DIRT_DARK, M.Slate },
	{ "Earth", "block", V(1.39, 1.22, 1.45), at(0.78, -0.38, -2.27, 30, -126, 34), DIRT_PALE, M.Ground },
	{ "Earth", "block", V(1.21, 2.01, 1.54), at(-1.19, -0.64, 0.84, -116, 37, 82), DIRT, M.Ground },
	{ "Earth", "ball", V(1.65, 1.65, 1.65), at(2.19, -0.61, 0.17), DIRT_DARK, M.Ground },
	{ "Earth", "block", V(2.54, 1.21, 1.17), at(0.85, 0.05, -2.19, 59, 25, 4), DIRT, M.Slate },
}

--[[ Rebar, the pipe and the root: name, width, color, material and the points
     it runs through, the first of them deep inside. Each leg between two points
     is a cylinder and runs half its width past both, which closes the notch on
     the outside of a bend. What looks like the hole in the pipe is a dark rod
     in it that comes out a hair further than the pipe does. ]]
local RODS: { { any } } = {
	{ "Rebar", 0.25, RUST, M.CorrodedMetal, { V(0.64, 1.38, 1.59), V(1.01, 1.33, 3.55) } },
	{
		"Rebar",
		0.25,
		RUST,
		M.CorrodedMetal,
		{ V(-2.65, 1.44, 0.66), V(-3.82, 1.36, 1.06), V(-4.24, 1.8, 1.33) },
	},
	{ "Pipe", 0.91, IRON, M.CorrodedMetal, { V(-0.86, -0.8, -1.75), V(-1.82, -0.8, -2.98) } },
	{ "Pipe Bore", 0.66, BORE, M.SmoothPlastic, { V(-1.77, -0.8, -2.92), V(-1.92, -0.8, -3.11) } },
	{ "Root", 0.21, ROOT, M.Wood, { V(-0.64, -2.44, -1.48), V(-1.59, -3.5, -2.12), V(-2.44, -3.66, -1.91) } },
	{ "Root", 0.17, ROOT, M.Wood, { V(1.8, -1.8, -1.27), V(3.02, -2.65, -1.7) } },
}

--[[ One piece, placed off the core and welded where it sits: a WeldConstraint
     keeps the offset the two parts have when it is made. ]]
local function put(
	rock: BasePart,
	piece: BasePart,
	row: { any },
	scale: number,
	size: Vector3,
	offset: CFrame
)
	piece.Name = row[1]
	piece.Size = size * scale
	piece.CFrame = rock.CFrame * (offset.Rotation + offset.Position * scale)
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Anchored = false
	piece.Massless = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Locked = true
	piece.CollisionGroup = "Debris"
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = rock
	weld.Part1 = piece
	weld.Parent = piece
end

--[[ Builds the chunk round `rock`, the core, and hides the core in it. Nothing
     is parented and nothing hidden until every piece is made, so an error half
     way leaves the core as it was, a plain cube, with nothing hanging on it. ]]
function TankRockModel.dress(rock: BasePart)
	local scale = rock.Size.X / CORE
	local pieces: { BasePart } = {}

	for _, row in PIECES do
		local piece: BasePart
		if row[2] == "wedge" then
			piece = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			block.Shape = if row[2] == "ball" then Enum.PartType.Ball else Enum.PartType.Block
			piece = block
		end
		put(rock, piece, row, scale, row[3], LEAN * (row[4] :: CFrame))
		piece.Color = row[5]
		piece.Material = row[6]
		piece.CastShadow = row[7] == "shadow"
		table.insert(pieces, piece)
	end

	-- A Cylinder's round faces are at the ends of its X axis; flatOn lays X along the leg.
	for _, row in RODS do
		local width, points = row[2] :: number, row[5] :: { Vector3 }
		for index = 1, #points - 1 do
			local from, to = LEAN * points[index], LEAN * points[index + 1]
			local leg = to - from
			local bar = Instance.new("Part")
			bar.Shape = Enum.PartType.Cylinder
			put(
				rock,
				bar,
				row,
				scale,
				V(leg.Magnitude + width, width, width),
				RaycastUtil.flatOn((from + to) * 0.5, leg.Unit)
			)
			bar.Color = row[3]
			bar.Material = row[4]
			table.insert(pieces, bar)
		end
	end

	for _, piece in pieces do
		piece.Parent = rock
	end
	rock.Transparency = 1
	rock.CastShadow = false
end

return TankRockModel
