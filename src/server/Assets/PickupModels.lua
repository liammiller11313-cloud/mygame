--!strict
--[[
	PickupModels — the things survivors pick up, as built when nobody has
	supplied one.

	The defibrillator is the one that matters: no map places one, so this is the
	unit every team sees on a pad when somebody is dead, on a teammate's back and
	in their hands. The rest stand in for a family a map does not carry (pills,
	adrenaline, the throwables and Wally) and for an item id nobody has heard of.

	PlaceholderFactory calls these through PICKUP_BUILDERS and finishes what they
	leave: the invisible root, the glow and the marker on the floor. A supplied
	model always wins over the one here. See buildPickup there.

	── WHERE EACH ONE IS SEEN ──────────────────────────────────────────────────
	  the floor    whole, lettering and all
	  a back, a hand, the air
	               without its lettering, or what it has spilt on the floor;
	               PlaceholderFactory.buildLoosePickup says why
	  the hotbar   not at all. A tile is forty pixels high and draws no lettering,
	               so UI/ItemIcon has these shapes again in far fewer, bolder
	               parts, its STAND_INS. Change one, change the other.
	So nothing here may need its lettering to be understood. That is why the heart
	and the heart trace on the defibrillator are parts, and the stripe on the
	pills, and the mark on the drum.

	── THE RULES A ROW KEEPS ───────────────────────────────────────────────────
	  * The front is -Z, up is +Y and the floor is 0, with nothing under it: a
	    pickup rests on its pad by half the height of its own box, so a corner
	    below the floor would float the whole thing.
	  * Narrower than the glow on the floor (PlaceholderFactory's MARKER, 2.4
	    studs), so some of it shows round every one.
	  * Two faces never share a plane: 0.015 or more between them, or they flicker.
	  * Lettering lies on a FLAT part. A SurfaceGui is a flat sheet, and on a round
	    bottle its corners would hang in the air beside the label. A round label is
	    flat only as far as its words go, with a plate each side that runs from
	    there back to the round.
	  * What glows (Neon) or is seen through (Glass) is a real shape: a block, a
	    ball, a cylinder or a wedge. Roblox does not promise that a part's Material
	    shows on a SpecialMesh, so a "round" one is plain SmoothPlastic.

	Nothing runs at require time. Every function fills the model it is given, and
	answers the parts a ray should go straight through: see assemble.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Attributes = require(Shared.Net.Attributes)
local UITheme = require(Shared.Config.UITheme)

local PickupModels = {}

--[[ What the lettering on a part is called, so the copies that go on a survivor
     can be made without it. See PlaceholderFactory.buildLoosePickup. ]]
PickupModels.Lettering = "FL_Lettering"

--[[ What a thing has spilt on the floor beside it: taken out of the same copies, or
     a puddle would hang in the air beside a drum in somebody's hands. ]]
PickupModels.Spill = "FL_Spill"

local M = Enum.Material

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

--[[ A Cylinder lies along its own X. `up` stands one on end, leaning `lean`
     degrees toward -X; `fore` points one at the front. Its Size reads height (or
     length) first, then its width twice. ]]
local function up(x: number, y: number, z: number, lean: number?): CFrame
	return at(x, y, z, 0, 0, 90 + (lean or 0))
end

local function fore(x: number, y: number, z: number): CFrame
	return at(x, y, z, 0, 90, 0)
end

--[[ One row per part: name, size, where, colour, material, flags, lettering.
       cyl     a Cylinder, lying along its own X
       ball    a Ball
       wedge   a WedgePart: solid under a slope that rises from its front to its back
       round   an ellipsoid: a Sphere mesh filling the Size, in SmoothPlastic only
       tint / glaze  see-through, 0.25 / 0.45: a bottle's own wall
       ray     a big shape: what the crosshair and a hand's reach find the item by
       grip    where the hand closes, for CarryVisualService
       lit     its lettering shines in the dark
     Lettering goes on the part's Front face. A mark is
       { words, left, top, width, height, colour, font, turn }
     with the four numbers in hundredths of the face and the turn in degrees; one
     with no words is a plain bar. ]]
type Row = { any }

--[[ A straight run between two points, for the wires and the heart trace: a
     square bar, or a round one with "cyl". ]]
local function run(
	name: string,
	from: Vector3,
	to: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material,
	flags: string?
): Row
	local along = to - from
	-- lookAt points -Z down the run, and a quarter turn puts X there.
	local side = if math.abs(along.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	local frame = CFrame.lookAt((from + to) / 2, to, side) * CFrame.Angles(0, math.rad(90), 0)
	return { name, V(along.Magnitude, width, width), frame, color, material, flags }
end

--[[ A flat piece of cloth from one point to another, `wide` across and its face to
     the side of the model, then turned `turn` degrees about its own length. With
     "wedge" it runs out to a point, as the corner of a rag does. ]]
local function cloth(
	from: Vector3,
	to: Vector3,
	wide: number,
	turn: number,
	color: Color3,
	flags: string?
): Row
	local long = (to - from).Magnitude
	local frame = CFrame.lookAt((from + to) / 2, to, Vector3.xAxis) * CFrame.Angles(0, 0, math.rad(turn))
	local size = V(wide, 0.05, long)
	if flags == "wedge" then
		size, frame = V(0.05, wide, long), frame * CFrame.Angles(0, 0, math.rad(90))
	end
	return { "Rag", size, frame, color, M.Fabric, flags }
end

-- The light tower's family of colours: a little dirty, never toy bright.
local RUBBER = rgb(30, 30, 32)
local BLACK = rgb(22, 22, 24)
local DARK = rgb(50, 51, 54)
local IRON = rgb(72, 74, 78)
local STEEL = rgb(142, 145, 150)
local CHROME = rgb(198, 200, 204)
local GREY = rgb(150, 151, 154)
local WHITE = rgb(228, 228, 224)
local CREAM = rgb(232, 226, 208)
local INK = rgb(28, 28, 30)
local RED = rgb(186, 34, 28)
local BLUE = rgb(40, 68, 122)
local YELLOW = rgb(226, 180, 40)

local STENCIL = Enum.Font.Oswald
local PRINT = Enum.Font.RobotoCondensed

-- ── the defibrillator ───────────────────────────────────────────────────────

local SHELL = rgb(226, 104, 34)
local SCREEN = rgb(12, 84, 52)
local TRACE = rgb(170, 255, 190)
local CHARGED = rgb(226, 58, 36)

--[[ A rescue unit in a hard case: a safety-orange shell in two halves with a
     gasket between them, rubber guards on its eight corners, a carry handle along
     the back edge, and two paddles docked on top with a coiled lead from each down
     to the front. The front is a heart monitor with one button, over a plate with
     a heart on it.

     The screen, its trace, the status light and the paddles' thumb buttons are
     Neon. That is not a light: it is what lets the thing be found, and known for
     what it is, in a dark room from either side. ]]
local DEFIBRILLATOR: { Row } = {
	{ "Case", V(1.84, 0.9, 0.94), at(0, 0.5, 0), SHELL, M.SmoothPlastic, "ray" },
	{ "Seam", V(1.9, 0.96, 0.07), at(0, 0.5, 0.07), RUBBER, M.Rubber },
	{ "Bumper", V(0.25, 0.4, 0.4), up(0.8, 0.125, -0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(-0.8, 0.125, -0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(0.8, 0.125, 0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(-0.8, 0.125, 0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(0.8, 0.875, -0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(-0.8, 0.875, -0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(0.8, 0.875, 0.35), RUBBER, M.Rubber, "cyl" },
	{ "Bumper", V(0.25, 0.4, 0.4), up(-0.8, 0.875, 0.35), RUBBER, M.Rubber, "cyl" },
	-- Paddles
	{ "Paddle", V(0.14, 0.58, 0.58), up(0.33, 1.03, -0.08), GREY, M.SmoothPlastic, "cyl ray" },
	{ "Paddle Post", V(0.15, 0.2, 0.12), at(0.33, 1.19, -0.29), DARK, M.SmoothPlastic },
	{ "Paddle Post", V(0.15, 0.2, 0.12), at(0.33, 1.19, 0.12), DARK, M.SmoothPlastic },
	{ "Paddle Grip", V(0.62, 0.18, 0.18), fore(0.33, 1.33, -0.08), RUBBER, M.Rubber, "cyl ray" },
	{ "Paddle Button", V(0.07, 0.12, 0.12), up(0.33, 1.425, -0.28), CHARGED, M.Neon, "cyl" },
	{ "Paddle", V(0.14, 0.58, 0.58), up(-0.33, 1.03, -0.08), GREY, M.SmoothPlastic, "cyl ray" },
	{ "Paddle Post", V(0.15, 0.2, 0.12), at(-0.33, 1.19, -0.29), DARK, M.SmoothPlastic },
	{ "Paddle Post", V(0.15, 0.2, 0.12), at(-0.33, 1.19, 0.12), DARK, M.SmoothPlastic },
	{ "Paddle Grip", V(0.62, 0.18, 0.18), fore(-0.33, 1.33, -0.08), RUBBER, M.Rubber, "cyl ray" },
	{ "Paddle Button", V(0.07, 0.12, 0.12), up(-0.33, 1.425, -0.28), CHARGED, M.Neon, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(0.56, 0.88, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(0.56, 0.75, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(0.56, 0.62, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(-0.56, 0.88, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(-0.56, 0.75, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	{ "Lead", V(0.08, 0.17, 0.17), up(-0.56, 0.62, -0.53, 16), RUBBER, M.Rubber, "cyl" },
	-- Handle
	{ "Carry Handle Arm", V(0.13, 0.5, 0.13), at(0.5, 1.18, 0.37), DARK, M.Metal },
	{ "Carry Handle Arm", V(0.13, 0.5, 0.13), at(-0.5, 1.18, 0.37), DARK, M.Metal },
	{ "Carry Handle", V(1.2, 0.18, 0.18), at(0, 1.42, 0.37), RUBBER, M.Rubber, "cyl ray grip" },
	-- Front
	{ "Panel", V(0.92, 0.5, 0.06), at(0, 0.65, -0.49), BLACK, M.SmoothPlastic },
	{ "Readout", V(0.56, 0.36, 0.03), at(0.13, 0.66, -0.525), SCREEN, M.Neon },
	run("Trace", V(0.39, 0.64, -0.55), V(0.24, 0.64, -0.55), 0.035, TRACE, M.Neon),
	run("Trace", V(0.24, 0.64, -0.55), V(0.17, 0.79, -0.55), 0.035, TRACE, M.Neon),
	run("Trace", V(0.17, 0.79, -0.55), V(0.09, 0.53, -0.55), 0.035, TRACE, M.Neon),
	run("Trace", V(0.09, 0.53, -0.55), V(0.04, 0.64, -0.55), 0.035, TRACE, M.Neon),
	run("Trace", V(0.04, 0.64, -0.55), V(-0.13, 0.64, -0.55), 0.035, TRACE, M.Neon),
	{ "Shock Button", V(0.08, 0.23, 0.23), fore(-0.3, 0.71, -0.55), RED, M.SmoothPlastic, "cyl" },
	{ "Status Light", V(0.09, 0.09, 0.09), at(-0.3, 0.5, -0.53), rgb(80, 230, 110), M.Neon, "ball" },
	{
		"Plate",
		V(0.84, 0.28, 0.05),
		at(0, 0.22, -0.485),
		WHITE,
		M.SmoothPlastic,
		nil,
		{ { "AED", 34, 0, 58, 100, INK, STENCIL } },
	},
	-- Two crossed ovals are a heart.
	{ "Heart", V(0.21, 0.125, 0.06), at(0.248, 0.215, -0.51, 0, 0, -48), RED, M.SmoothPlastic, "round" },
	{ "Heart", V(0.21, 0.125, 0.06), at(0.302, 0.215, -0.512, 0, 0, 48), RED, M.SmoothPlastic, "round" },
	-- Back
	{
		"Battery",
		V(0.96, 0.5, 0.07),
		at(0, 0.5, 0.49, 0, 180, 0),
		DARK,
		M.SmoothPlastic,
		nil,
		{
			{ "BATTERY", 6, 8, 70, 46, WHITE, STENCIL },
			{ "12 V", 6, 56, 34, 34, GREY, STENCIL },
			{ "", 84, 14, 8, 72, SHELL },
		},
	},
}

-- ── pills and adrenaline ────────────────────────────────────────────────────

local AMBER = rgb(222, 112, 18)
local AMBER_DARK = rgb(158, 74, 12)

--[[ An amber pharmacy bottle with a ribbed white cap. The ribs are four square
     blocks, each turned a quarter of the way to the next: their sixteen corners
     stand out all the way round. ]]
local PAIN_PILLS: { Row } = {
	{ "Base", V(0.06, 0.7, 0.7), up(0, 0.03, 0), AMBER_DARK, M.SmoothPlastic, "cyl" },
	{ "Bottle", V(0.84, 0.68, 0.68), up(0, 0.48, 0), AMBER, M.SmoothPlastic, "cyl tint ray" },
	{ "Shoulder", V(0.06, 0.6, 0.6), up(0, 0.92, 0), AMBER, M.SmoothPlastic, "cyl" },
	{ "Pills", V(0.56, 0.56, 0.56), up(0, 0.36, 0), CREAM, M.SmoothPlastic, "cyl" },
	{ "Pill", V(0.17, 0.17, 0.17), at(0.13, 0.68, -0.15), WHITE, M.SmoothPlastic, "ball" },
	{ "Pill", V(0.17, 0.17, 0.17), at(-0.14, 0.69, -0.11), WHITE, M.SmoothPlastic, "ball" },
	{ "Pill", V(0.17, 0.17, 0.17), at(0.02, 0.69, 0.16), WHITE, M.SmoothPlastic, "ball" },
	{ "Label", V(0.42, 0.705, 0.705), up(0, 0.37, 0), WHITE, M.SmoothPlastic, "cyl" },
	{ "Label Stripe", V(0.1, 0.72, 0.72), up(0, 0.55, 0), RED, M.SmoothPlastic, "cyl" },
	{
		"Label Front",
		V(0.32, 0.32, 0.1),
		at(0, 0.33, -0.312),
		WHITE,
		M.SmoothPlastic,
		nil,
		{
			{ "PAIN", 3, 2, 94, 48, INK, STENCIL },
			{ "PILLS", 3, 50, 94, 48, INK, STENCIL },
		},
	},
	{ "Label Side", V(0.18, 0.32, 0.06), at(0.193, 0.33, -0.273, 0, -50.9, 0), WHITE, M.SmoothPlastic },
	{ "Label Side", V(0.18, 0.32, 0.06), at(-0.193, 0.33, -0.273, 0, 50.9, 0), WHITE, M.SmoothPlastic },
	{ "Cap Ring", V(0.05, 0.77, 0.77), up(0, 0.965, 0), WHITE, M.SmoothPlastic, "cyl" },
	{ "Cap", V(0.54, 0.2, 0.54), at(0, 1.08, 0), WHITE, M.SmoothPlastic, "ray" },
	{ "Cap", V(0.54, 0.2, 0.54), at(0, 1.08, 0, 0, 22.5, 0), WHITE, M.SmoothPlastic },
	{ "Cap", V(0.54, 0.2, 0.54), at(0, 1.08, 0, 0, 45, 0), WHITE, M.SmoothPlastic },
	{ "Cap", V(0.54, 0.2, 0.54), at(0, 1.08, 0, 0, 67.5, 0), WHITE, M.SmoothPlastic },
	{ "Cap Top", V(0.05, 0.74, 0.74), up(0, 1.195, 0), WHITE, M.SmoothPlastic, "cyl" },
}

local TIP = rgb(216, 104, 30)

--[[ An auto-injector standing on its orange end. The blue cap comes off, the
     orange end goes to the thigh, and the window shows the dose is still in. ]]
local ADRENALINE: { Row } = {
	{ "Tip", V(0.1, 0.36, 0.36), up(0, 0.05, 0), TIP, M.SmoothPlastic, "cyl" },
	{ "Tip Cap", V(0.26, 0.46, 0.46), up(0, 0.21, 0), TIP, M.SmoothPlastic, "cyl ray" },
	{ "Collar", V(0.07, 0.5, 0.5), up(0, 0.36, 0), DARK, M.SmoothPlastic, "cyl" },
	{ "Barrel", V(0.92, 0.38, 0.38), up(0, 0.83, 0), WHITE, M.SmoothPlastic, "cyl ray" },
	{ "Label", V(0.52, 0.395, 0.395), up(0, 0.69, 0), YELLOW, M.SmoothPlastic, "cyl" },
	{
		"Label Front",
		V(0.17, 0.52, 0.05),
		at(0, 0.69, -0.18),
		YELLOW,
		M.SmoothPlastic,
		nil,
		{ { "ADRENALINE", 2, 2, 96, 96, INK, STENCIL, 90 } },
	},
	{ "Window", V(0.18, 0.28, 0.06), at(0, 1.11, -0.17), DARK, M.SmoothPlastic },
	{ "Dose", V(0.1, 0.21, 0.04), at(0, 1.11, -0.195), rgb(255, 176, 66), M.Neon },
	{ "Collar", V(0.07, 0.45, 0.45), up(0, 1.31, 0), DARK, M.SmoothPlastic, "cyl" },
	{ "Safety Cap", V(0.24, 0.35, 0.35), up(0, 1.46, 0), BLUE, M.SmoothPlastic, "cyl ray" },
	{ "Safety Cap Top", V(0.06, 0.26, 0.26), up(0, 1.61, 0), BLUE, M.SmoothPlastic, "cyl" },
	{ "Clip", V(0.05, 0.72, 0.13), at(0.27, 1.02, 0), CHROME, M.Metal },
	{ "Clip Mount", V(0.12, 0.09, 0.13), at(0.22, 1.37, 0), CHROME, M.Metal },
	{ "Clip End", V(0.1, 0.1, 0.1), at(0.245, 0.66, 0), CHROME, M.Metal, "ball" },
}

-- ── the throwables ──────────────────────────────────────────────────────────

--[[ A length of threaded pipe with an iron cap on each end, a timer and a battery
     taped to it, and two wires up round the cap to the light. The light is on top,
     which is the end ProjectileService hangs the real one at in flight. ]]
local PIPE_BOMB: { Row } = {
	{ "Cap End", V(0.04, 0.44, 0.44), up(0, 0.02, 0), IRON, M.Metal, "cyl" },
	{ "Cap", V(0.26, 0.58, 0.58), up(0, 0.16, 0), IRON, M.Metal, "cyl ray" },
	{ "Cap Lugs", V(0.46, 0.18, 0.46), at(0, 0.16, 0, 0, 20, 0), IRON, M.Metal },
	{ "Thread", V(0.07, 0.47, 0.47), up(0, 0.33, 0), CHROME, M.Metal, "cyl" },
	{ "Pipe", V(1.1, 0.42, 0.42), up(0, 0.82, 0), STEEL, M.Metal, "cyl ray" },
	{ "Thread", V(0.07, 0.47, 0.47), up(0, 1.27, 0), CHROME, M.Metal, "cyl" },
	{ "Cap", V(0.26, 0.58, 0.58), up(0, 1.44, 0), IRON, M.Metal, "cyl ray" },
	{ "Cap Lugs", V(0.46, 0.18, 0.46), at(0, 1.44, 0, 0, -12, 0), IRON, M.Metal },
	{ "Light Base", V(0.06, 0.26, 0.26), up(0, 1.6, 0), BLACK, M.SmoothPlastic, "cyl" },
	{ "Light", V(0.2, 0.2, 0.2), at(0, 1.67, 0), UITheme.Color.Danger, M.Neon, "ball" },
	{ "Tape", V(0.1, 0.46, 0.46), up(0, 0.55, 0), BLACK, M.Fabric, "cyl" },
	{ "Tape", V(0.1, 0.46, 0.46), up(0, 1.06, 0), BLACK, M.Fabric, "cyl" },
	{ "Timer", V(0.38, 0.28, 0.14), at(0, 0.8, -0.25), BLACK, M.SmoothPlastic, "ray" },
	{
		"Display",
		V(0.3, 0.16, 0.03),
		at(0, 0.82, -0.32),
		rgb(96, 12, 8),
		M.Neon,
		"lit",
		{ { "0:04", 4, 0, 92, 100, rgb(255, 150, 120), PRINT } },
	},
	{ "Battery", V(0.18, 0.3, 0.28), at(-0.28, 0.72, 0.02), BLACK, M.SmoothPlastic, "ray" },
	{ "Battery Top", V(0.21, 0.17, 0.31), at(-0.28, 0.955, 0.02), rgb(184, 112, 46), M.SmoothPlastic },
	run("Wire", V(-0.3, 1, -0.04), V(-0.375, 1.51, -0.04), 0.05, RED, M.SmoothPlastic, "cyl"),
	run("Wire", V(-0.375, 1.5, -0.04), V(-0.285, 1.665, -0.035), 0.05, RED, M.SmoothPlastic, "cyl"),
	run("Wire", V(-0.295, 1.66, -0.035), V(-0.09, 1.61, -0.02), 0.05, RED, M.SmoothPlastic, "cyl"),
	run("Wire", V(0.12, 0.92, -0.28), V(0.16, 1.51, -0.345), 0.05, YELLOW, M.SmoothPlastic, "cyl"),
	run("Wire", V(0.16, 1.5, -0.345), V(0.122, 1.665, -0.262), 0.05, YELLOW, M.SmoothPlastic, "cyl"),
	run("Wire", V(0.126, 1.66, -0.271), V(0.038, 1.61, -0.082), 0.05, YELLOW, M.SmoothPlastic, "cyl"),
}

local GLASS = rgb(86, 48, 22)
local FUEL = rgb(222, 128, 30)
local CLOTH = rgb(212, 198, 168)
local CLOTH_SOAKED = rgb(150, 112, 70)

--[[ A brown glass bottle three quarters full, with a rag stuffed in its neck: its
     long end hangs down one side and is soaked, its corners flop over the lip all
     round. The ball makes the shoulders; its lower half is down inside the bottle.

     Only the glass over the fuel is seen through. The shoulders and the neck have
     nothing behind them, and in thin green glass they were lost against grass: what
     was left was an orange jar with a rag floating over it. ]]
local MOLOTOV: { Row } = {
	{ "Base", V(0.06, 0.58, 0.58), up(0, 0.03, 0), GLASS, M.Glass, "cyl" },
	{ "Fuel", V(0.66, 0.53, 0.53), up(0, 0.39, 0), FUEL, M.SmoothPlastic, "cyl" },
	{ "Bottle", V(0.82, 0.6, 0.6), up(0, 0.47, 0), GLASS, M.Glass, "cyl glaze ray" },
	{ "Shoulder", V(0.6, 0.6, 0.6), at(0, 0.88, 0), GLASS, M.Glass, "ball ray" },
	{ "Neck", V(0.4, 0.24, 0.24), up(0, 1.33, 0), GLASS, M.Glass, "cyl ray" },
	{ "Lip", V(0.09, 0.32, 0.32), up(0, 1.55, 0), GLASS, M.Glass, "cyl" },
	{ "Rag", V(0.27, 0.27, 0.27), at(0, 1.64, 0), CLOTH, M.Fabric, "ball ray" },
	{ "Rag", V(0.21, 0.17, 0.17), fore(0.09, 1.68, 0), CLOTH, M.Fabric, "cyl" },
	cloth(V(0.17, 1.68, 0), V(0.19, 1.24, -0.01), 0.21, 0, CLOTH),
	cloth(V(0.19, 1.32, 0.05), V(0.285, 0.93, 0.11), 0.18, -24, CLOTH_SOAKED, "wedge"),
	cloth(V(0.19, 1.34, -0.05), V(0.245, 1, -0.13), 0.18, 24, CLOTH_SOAKED, "wedge"),
	cloth(V(-0.07, 1.75, -0.01), V(-0.21, 1.31, 0.04), 0.22, 14, CLOTH, "wedge"),
	cloth(V(0.03, 1.76, 0.05), V(-0.02, 1.42, 0.22), 0.24, 82, CLOTH, "wedge"),
	{ "Tape", V(0.17, 0.615, 0.615), up(0, 0.36, 0), CREAM, M.SmoothPlastic, "cyl" },
	{
		"Tape Front",
		V(0.24, 0.172, 0.07),
		at(0, 0.36, -0.282),
		CREAM,
		M.SmoothPlastic,
		nil,
		{ { "GAS", 4, 0, 92, 100, INK, Enum.Font.PermanentMarker } },
	},
	{ "Tape Side", V(0.143, 0.172, 0.05), at(0.152, 0.36, -0.249, 0, -45.6, 0), CREAM, M.SmoothPlastic },
	{ "Tape Side", V(0.143, 0.172, 0.05), at(-0.152, 0.36, -0.249, 0, 45.6, 0), CREAM, M.SmoothPlastic },
}

local DRUM = rgb(206, 158, 40)
--[[ The colour of the puddle it lands as, so somebody who sees one go past a
     doorway knows what is about to be on the floor. ]]
local GOO = UITheme.Color.Hazard

--[[ A steel drum that has been dropped before: its top half has shifted on its
     bottom half, the lid is prised up on one side, and what is in it is coming
     out of the seam and down the side to the floor. ]]
local HAZARDOUS_WASTE: { Row } = {
	{ "Rim", V(0.08, 1.26, 1.26), up(0, 0.04, 0), DARK, M.CorrodedMetal, "cyl" },
	{ "Drum", V(0.62, 1.16, 1.16), up(-0.01, 0.38, 0, 1), DRUM, M.CorrodedMetal, "cyl ray" },
	{ "Hoop", V(0.07, 1.24, 1.24), up(0, 0.36, 0, 1), DRUM, M.Metal, "cyl" },
	{ "Drum", V(0.6, 1.16, 1.16), up(0.03, 0.93, 0.01, -3), DRUM, M.Metal, "cyl ray" },
	{ "Hoop", V(0.07, 1.24, 1.24), up(0.03, 0.94, 0.01, -3), DRUM, M.Metal, "cyl" },
	{ "Goo", V(0.12, 1.19, 1.19), up(0.04, 1.25, 0.01), GOO, M.Neon, "cyl" },
	{ "Lid Ring", V(0.09, 1.28, 1.28), up(0.03, 1.33, 0.01, 4), DARK, M.Metal, "cyl ray" },
	{ "Lid", V(0.07, 1.12, 1.12), up(0.028, 1.355, 0.01, 4), DRUM, M.Metal, "cyl" },
	{ "Bung", V(0.07, 0.24, 0.24), up(-0.28, 1.385, -0.12, 4), DARK, M.Metal, "cyl" },
	{ "Bung", V(0.07, 0.14, 0.14), up(0.22, 1.42, 0.2, 4), DARK, M.Metal, "cyl" },
	{ "Ring Clamp", V(0.24, 0.13, 0.1), at(-0.44, 1.295, -0.45, 0, 45, 0), CHROME, M.Metal },
	{ "Run", V(0.6, 0.17, 0.17), up(0.452, 0.94, -0.395), GOO, M.Neon, "cyl" },
	{ "Run", V(0.2, 0.2, 0.2), at(0.45, 0.63, -0.398), GOO, M.Neon, "ball" },
	{ "Run", V(0.6, 0.1, 0.1), up(0.456, 0.33, -0.418), GOO, M.Neon, "cyl" },
	{ "Drip", V(0.32, 0.12, 0.12), up(-0.312, 1.08, -0.44), GOO, M.Neon, "cyl" },
	{ "Drip", V(0.14, 0.14, 0.14), at(-0.314, 0.92, -0.442), GOO, M.Neon, "ball" },
	{ PickupModels.Spill, V(0.11, 0.56, 0.56), up(0.52, 0.055, -0.5), GOO, M.Neon, "cyl" },
	{ PickupModels.Spill, V(0.09, 0.36, 0.36), up(0.77, 0.045, -0.27), GOO, M.Neon, "cyl" },
	{ "Label Edge", V(0.4, 0.4, 0.04), at(-0.04, 0.655, -0.59, 0, 0, 45), BLACK, M.SmoothPlastic },
	{ "Label", V(0.33, 0.33, 0.04), at(-0.04, 0.655, -0.606, 0, 0, 45), WHITE, M.SmoothPlastic },
	{ "Mark", V(0.06, 0.17, 0.04), at(-0.04, 0.7, -0.622), BLACK, M.SmoothPlastic },
	{ "Mark", V(0.06, 0.06, 0.04), at(-0.04, 0.56, -0.622), BLACK, M.SmoothPlastic },
}

local HIDE = rgb(132, 98, 78)
local HIDE_DARK = rgb(104, 76, 60)
local HIDE_PALE = rgb(176, 140, 114)
local IVORY = rgb(242, 236, 220)
local EYE = rgb(22, 20, 20)
local BRASS = rgb(190, 146, 62)

--[[ Wally the Night-Light: a walrus sitting up, with whiskers, two tusks and a
     lit belly where a night-light's bulb would be. The one pickup in the game
     that is a character rather than a tool, so everything on him is round.

     The brass key winds the music box he plays (WallyService). It is on his back
     because that is the side whoever carries him looks at. ]]
local WALLY: { Row } = {
	{ "Body", V(1.3, 1.02, 1.5), at(0, 0.56, 0.18), HIDE, M.SmoothPlastic, "round ray" },
	{ "Neck", V(1.0, 0.74, 0.9), at(0, 0.93, -0.02), HIDE, M.SmoothPlastic, "round" },
	{ "Head", V(0.86, 0.76, 0.8), at(0, 1.16, -0.18), HIDE, M.SmoothPlastic, "round ray" },
	{ "Belly", V(0.72, 0.72, 0.72), at(0, 0.38, -0.32), rgb(255, 214, 140), M.Neon, "ball ray" },
	{ "Muzzle", V(0.36, 0.3, 0.32), at(0.15, 1.04, -0.54), HIDE_PALE, M.SmoothPlastic, "round" },
	{ "Muzzle", V(0.36, 0.3, 0.32), at(-0.15, 1.04, -0.54), HIDE_PALE, M.SmoothPlastic, "round" },
	{ "Nose", V(0.17, 0.12, 0.12), at(0, 1.17, -0.65), EYE, M.SmoothPlastic, "round" },
	{ "Tusk", V(0.12, 0.46, 0.12), at(0.14, 0.83, -0.62, -6, 0, 4), IVORY, M.SmoothPlastic, "round" },
	{ "Tusk", V(0.12, 0.46, 0.12), at(-0.14, 0.83, -0.62, -6, 0, -4), IVORY, M.SmoothPlastic, "round" },
	{ "Whisker", V(0.3, 0.03, 0.03), at(0.38, 1.08, -0.6, 0, 20, 8), IVORY, M.SmoothPlastic, "cyl" },
	{ "Whisker", V(0.3, 0.03, 0.03), at(0.38, 1, -0.6, 0, 20, -8), IVORY, M.SmoothPlastic, "cyl" },
	{ "Whisker", V(0.3, 0.03, 0.03), at(-0.38, 1.08, -0.6, 0, -20, -8), IVORY, M.SmoothPlastic, "cyl" },
	{ "Whisker", V(0.3, 0.03, 0.03), at(-0.38, 1, -0.6, 0, -20, 8), IVORY, M.SmoothPlastic, "cyl" },
	{ "Eye", V(0.13, 0.13, 0.13), at(0.22, 1.3, -0.48), EYE, M.SmoothPlastic, "ball" },
	{ "Eye", V(0.13, 0.13, 0.13), at(-0.22, 1.3, -0.48), EYE, M.SmoothPlastic, "ball" },
	{ "Flipper", V(0.62, 0.16, 0.36), at(0.66, 0.16, -0.2, 0, 24, -14), HIDE_DARK, M.SmoothPlastic, "round" },
	{
		"Flipper",
		V(0.62, 0.16, 0.36),
		at(-0.66, 0.16, -0.2, 0, -24, 14),
		HIDE_DARK,
		M.SmoothPlastic,
		"round",
	},
	{ "Tail", V(0.34, 0.12, 0.5), at(0.21, 0.12, 0.78, 0, 26, 0), HIDE_DARK, M.SmoothPlastic, "round" },
	{ "Tail", V(0.34, 0.12, 0.5), at(-0.21, 0.12, 0.78, 0, -26, 0), HIDE_DARK, M.SmoothPlastic, "round" },
	{ "Key", V(0.26, 0.09, 0.09), at(0, 0.98, 0.6, 0, 90, 0), BRASS, M.Metal, "cyl" },
	{ "Key", V(0.06, 0.28, 0.28), up(0.135, 0.98, 0.8), BRASS, M.Metal, "cyl" },
	{ "Key", V(0.06, 0.28, 0.28), up(-0.135, 0.98, 0.8), BRASS, M.Metal, "cyl" },
}

-- ── anything else ───────────────────────────────────────────────────────────

local PLANK = rgb(168, 124, 74)
local BOARD = rgb(128, 90, 50)

--[[ A slatted wooden crate, for an item id nothing here knows. ]]
local CRATE: { Row } = {
	{ "Crate", V(1.3, 1.1, 1.3), at(0, 0.6, 0), PLANK, M.WoodPlanks, "ray" },
	{ "Post", V(0.18, 1.2, 0.18), at(0.61, 0.6, -0.61), BOARD, M.Wood },
	{ "Post", V(0.18, 1.2, 0.18), at(-0.61, 0.6, -0.61), BOARD, M.Wood },
	{ "Post", V(0.18, 1.2, 0.18), at(0.61, 0.6, 0.61), BOARD, M.Wood },
	{ "Post", V(0.18, 1.2, 0.18), at(-0.61, 0.6, 0.61), BOARD, M.Wood },
	{ "Rail", V(1.04, 0.18, 0.1), at(0, 1.1, -0.65), BOARD, M.Wood },
	{ "Rail", V(1.04, 0.18, 0.1), at(0, 0.1, -0.65), BOARD, M.Wood },
	{ "Rail", V(1.04, 0.18, 0.1), at(0, 1.1, 0.65), BOARD, M.Wood },
	{ "Rail", V(1.04, 0.18, 0.1), at(0, 0.1, 0.65), BOARD, M.Wood },
	{ "Rail", V(0.1, 0.18, 1.04), at(0.65, 1.1, 0), BOARD, M.Wood },
	{ "Rail", V(0.1, 0.18, 1.04), at(0.65, 0.1, 0), BOARD, M.Wood },
	{ "Rail", V(0.1, 0.18, 1.04), at(-0.65, 1.1, 0), BOARD, M.Wood },
	{ "Rail", V(0.1, 0.18, 1.04), at(-0.65, 0.1, 0), BOARD, M.Wood },
	{
		"Board",
		V(1.04, 0.3, 0.06),
		at(0, 0.6, -0.67),
		PLANK,
		M.Wood,
		nil,
		{ { "SUPPLIES", 6, 8, 88, 84, rgb(56, 38, 20), Enum.Font.SpecialElite } },
	},
	{ "Brace", V(1.24, 0.16, 0.08), at(0, 0.6, 0.66, 0, 0, 38), BOARD, M.Wood },
	{ "Lid", V(1.42, 0.07, 0.26), at(0, 1.235, -0.576), PLANK, M.Wood },
	{ "Lid", V(1.42, 0.07, 0.26), at(0, 1.235, -0.288), PLANK, M.Wood },
	{ "Lid", V(1.42, 0.07, 0.26), at(0, 1.235, 0), PLANK, M.Wood },
	{ "Lid", V(1.42, 0.07, 0.26), at(0, 1.235, 0.288), PLANK, M.Wood },
	{ "Lid", V(1.42, 0.07, 0.26), at(0, 1.235, 0.576), PLANK, M.Wood },
	{ "Batten", V(0.17, 0.06, 1.3), at(0.5, 1.295, 0), BOARD, M.Wood },
	{ "Batten", V(0.17, 0.06, 1.3), at(-0.5, 1.295, 0), BOARD, M.Wood },
}

-- ── building one ────────────────────────────────────────────────────────────

--[[ Small letters on small parts: enough pixels to be sharp at arm's length, and
     past this many studs nobody can read them. ]]
local LETTERING_PIXELS = 260
local LETTERING_DISTANCE = 45

local function letter(part: Part, marks: { { any } }, lit: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Name = PickupModels.Lettering
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = LETTERING_PIXELS
	gui.LightInfluence = if lit then 0 else 1
	gui.MaxDistance = LETTERING_DISTANCE
	for _, mark in marks do
		local words: string = mark[1]
		local left: number, top: number = mark[2] / 100, mark[3] / 100
		local width: number, height: number = mark[4] / 100, mark[5] / 100
		if words == "" then
			local bar = Instance.new("Frame")
			bar.BorderSizePixel = 0
			bar.BackgroundColor3 = mark[6]
			bar.Position = UDim2.fromScale(left, top)
			bar.Size = UDim2.fromScale(width, height)
			bar.Parent = gui
			continue
		end
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(left + width / 2, top + height / 2)
		label.Size = UDim2.fromScale(width, height)
		if mark[8] then
			--[[ Turned on end: laid out as long as the face is tall, and only then
			     turned, because Rotation turns the box without measuring it again. ]]
			local tall = part.Size.Y / part.Size.X
			label.Size = UDim2.fromScale(height * tall, width / tall)
			label.Rotation = mark[8]
		end
		label.Font = mark[7]
		label.TextScaled = true
		label.TextColor3 = mark[6]
		label.Text = words
		label.Parent = gui
	end
	gui.Parent = part
end

--[[
	Fills `model` with one part per row, and answers the ones a ray should go
	through: every part not marked "ray".

	That is for the prompt. Its arm's-reach sweep (UI/PromptController) looks at
	the first ninety-six parts it is given, in no order, so two of these side by
	side with every bolt answering would use up the whole of it and leave out the
	item, or the body, next to them. A crosshair on a button goes through to the
	case behind it and finds the same item.
]]
local function assemble(model: Model, rows: { Row }): { BasePart }
	local details: { BasePart } = {}
	model:SetAttribute(Attributes.Pickup.BuiltIn, true)
	for _, row in rows do
		local flags = " " .. ((row[6] or "") :: string) .. " "
		local function has(flag: string): boolean
			return string.find(flags, " " .. flag .. " ", 1, true) ~= nil
		end
		local part: any = Instance.new(if has("wedge") then "WedgePart" else "Part")
		part.Name = row[1] :: string
		if has("cyl") then
			part.Shape = Enum.PartType.Cylinder
		elseif has("ball") then
			part.Shape = Enum.PartType.Ball
		end
		part.Size = row[2] :: Vector3
		part.CFrame = row[3] :: CFrame
		part.Color = row[4] :: Color3
		part.Material = row[5] :: Enum.Material
		part.Transparency = if has("glaze") then 0.45 elseif has("tint") then 0.25 else 0
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CastShadow = false
		part.Locked = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if has("round") then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		if has("grip") then
			--[[ Upright whichever way the part itself lies, and a little ahead of it:
			     CarryVisualService holds a grip a quarter of a stud in front of the
			     hand, which suits a gun and would leave a handle outside the fist. ]]
			local grip = Instance.new("Attachment")
			grip.Name = "Grip"
			grip.CFrame = part.CFrame.Rotation:Inverse() * CFrame.new(0, 0, -0.2)
			grip.Parent = part
		end
		if row[7] then
			letter(part, row[7], has("lit"))
		end
		part.Parent = model
		if not has("ray") then
			table.insert(details, part)
		end
	end
	return details
end

function PickupModels.defibrillator(model: Model): { BasePart }
	return assemble(model, DEFIBRILLATOR)
end

function PickupModels.painPills(model: Model): { BasePart }
	return assemble(model, PAIN_PILLS)
end

function PickupModels.adrenaline(model: Model): { BasePart }
	return assemble(model, ADRENALINE)
end

function PickupModels.pipeBomb(model: Model): { BasePart }
	return assemble(model, PIPE_BOMB)
end

function PickupModels.molotov(model: Model): { BasePart }
	return assemble(model, MOLOTOV)
end

function PickupModels.hazardousWaste(model: Model): { BasePart }
	return assemble(model, HAZARDOUS_WASTE)
end

function PickupModels.wally(model: Model): { BasePart }
	return assemble(model, WALLY)
end

function PickupModels.crate(model: Model): { BasePart }
	return assemble(model, CRATE)
end

return PickupModels
