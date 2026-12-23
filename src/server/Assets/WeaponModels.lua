--!strict
--[[
	WeaponModels — the Glock 18 and the Sawn-Off, as built when nobody has supplied
	one.

	A weapon without a model is drawn as the plain shape of its class, where its
	class has one (PlaceholderFactory's GUNS). These two are sold in the shop, and
	for that a player should get a gun. PlaceholderFactory.buildGun asks here by
	weapon id before it goes by class, and nothing after it knows the difference:
	the weld, the hands and the pictures are done to this model as to any other, and
	a supplied one wins wherever it won before.

	── WHERE EACH ONE IS SEEN ──────────────────────────────────────────────────
	  your hands   from behind and above its left side, at about half this size:
	               the sights, the slide's grooves, the hammers and the two barrels
	               are what tells it from another gun
	  a friend     from any side, at the size below
	  the hotbar   its right side, 68 pixels wide, muzzle to the right
	  the shop     from behind on its left, turning
	  the floor    lying on its left side

	── THE RULES A ROW KEEPS ───────────────────────────────────────────────────
	  * The barrel is -Z, the top is +Y, and (0, 0, 0) is the middle of the closed
	    hand. The Grip attachment is put there, and everybody who holds the gun
	    goes by it.
	  * The Handle stands square with the gun. It is the PrimaryPart, and one that
	    stands askew gets an invisible part put in its place (PlaceholderFactory's
	    ensureRoot).
	  * Two faces that look the same way never share a plane: 0.015 or more between
	    them, or they flicker. No part is thinner than 0.03.
	  * At most 45 parts a gun: every survivor may be holding one, and have another
	    on the floor beside them.

	Nothing runs at require time but the tables. build() returns a fresh, unparented
	Model.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enums = require(Shared.Enums)

local WeaponModels = {}

--[[ On every part but the few that make the gun's bulk. A gun on the floor answers
     the pick-up ray and sweep with those few: see PlaceholderFactory's
     finishPickup. ]]
WeaponModels.Detail = "FL_Detail"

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

--[[ { name, size, frame, colour, material, flags }. A row is a Block unless its flags
     say `cyl`, `ball` or `wedge`; `big` is a part that is not a detail. ]]
type Row = { any }

--[[ The four below write a row from the points it runs between rather than from a
     centre and three angles, which is how the bars of a trigger guard meet. ]]

-- A round rod from one point to another.
local function rod(
	name: string,
	from: Vector3,
	to: Vector3,
	width: number,
	color: Color3,
	material: Enum.Material,
	flags: string?
): Row
	local along = to - from
	local side = if math.abs(along.Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis
	-- A Cylinder lies along its own X.
	local frame = CFrame.lookAt((from + to) / 2, to, side) * CFrame.Angles(0, math.rad(90), 0)
	return { name, V(along.Magnitude, width, width), frame, color, material, "cyl " .. (flags or "") }
end

-- A flat bar from one point to another: `wide` across the gun, `thick` in its plane.
local function bar(
	name: string,
	from: Vector3,
	to: Vector3,
	wide: number,
	thick: number,
	color: Color3,
	material: Enum.Material,
	flags: string?
): Row
	local size = V(wide, thick, (to - from).Magnitude)
	return { name, size, CFrame.lookAt((from + to) / 2, to), color, material, flags or "" }
end

--[[ A three-cornered plate standing along the gun. `corner` is the {y, z} of its
     square corner; its two sides run from there to the height and to the depth of
     `tip`. A WedgePart's own square corner is at the back and the bottom. ]]
local function plate(
	name: string,
	wide: number,
	corner: { number },
	tip: { number },
	color: Color3,
	material: Enum.Material,
	flags: string?
): Row
	local y, z = corner[1], corner[2]
	local top, front = y > tip[1], z < tip[2]
	local turn = if top and front
		then CFrame.Angles(math.pi, 0, 0)
		elseif top then CFrame.Angles(0, 0, math.pi)
		elseif front then CFrame.Angles(0, math.pi, 0)
		else CFrame.identity
	local frame = CFrame.new(0, (y + tip[1]) / 2, (z + tip[2]) / 2) * turn
	local size = V(wide, math.abs(tip[1] - y), math.abs(tip[2] - z))
	return { name, size, frame, color, material, "wedge " .. (flags or "") }
end

--[[ A three-cornered strip laid along the line from one point to another: `out` to
     the side of it and `up` from it, either one minus for the other way. ]]
local function bevel(
	name: string,
	from: Vector3,
	to: Vector3,
	out: number,
	up: number,
	color: Color3,
	material: Enum.Material,
	flags: string?
): Row
	local rise = Vector3.xAxis:Cross((to - from).Unit)
	if rise.Y < 0 then
		rise = -rise
	end
	local y = rise * math.sign(up)
	local z = -Vector3.xAxis * math.sign(out)
	local middle = (from + to) / 2 + y * math.abs(up) / 2 - z * math.abs(out) / 2
	local size = V((to - from).Magnitude, math.abs(up), math.abs(out))
	return {
		name,
		size,
		CFrame.fromMatrix(middle, y:Cross(z), y, z),
		color,
		material,
		"wedge " .. (flags or ""),
	}
end

-- ── Glock 18 ────────────────────────────────────────────────────────────────
--
--  45 parts, 1.6 studs long (see `size` below). Steel over polymer: the slide is the lighter of the two
--  and blue, the frame flat black, and the edges the holster rubs are bright.
--
--  A groove is a gap. The slide is a dark core with short blocks round it, and the
--  core shows between them.

local SLIDE = rgb(72, 75, 84)
local GROOVE = rgb(22, 23, 26)
local WORN = rgb(136, 139, 147)
local FRAME = rgb(43, 43, 46)
local STIPPLE = rgb(60, 59, 56)
local STEEL = rgb(150, 152, 158)
local HOOD = rgb(118, 121, 128)
local BRASS = rgb(208, 162, 74)
local BORE = rgb(9, 9, 10)
local WHITE = rgb(238, 238, 230)
local RED = rgb(190, 40, 32)

local GLOCK: { Row } = {
	{ "Slide", V(0.29, 0.285, 1.58), at(0, 0.5125, -0.585), GROOVE, M.Metal, "big" },
	{ "SlideMiddle", V(0.345, 0.285, 0.99), at(0, 0.5125, -0.655), SLIDE, M.Metal },
	{ "SlideNose", V(0.345, 0.285, 0.15), at(0, 0.5125, -1.45), SLIDE, M.Metal },
	{ "SlideTail", V(0.345, 0.285, 0.08), at(0, 0.5125, 0.245), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, 0.1428), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, 0.0626), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, -0.0176), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, -0.0978), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, -1.2128), SLIDE, M.Metal },
	{ "Serration", V(0.345, 0.285, 0.04), at(0, 0.5125, -1.2942), SLIDE, M.Metal },
	-- Two tops with the port's opening between them, and an edge along either side.
	{ "SlideTop", V(0.235, 0.055, 0.62), at(0, 0.6825, -0.03), SLIDE, M.Metal },
	{ "SlideTop", V(0.235, 0.055, 0.70), at(0, 0.6825, -1.17), SLIDE, M.Metal },
	bevel("SlideEdge", V(0.1175, 0.655, 0.28), V(0.1175, 0.655, -1.52), 0.055, 0.055, WORN, M.Metal),
	bevel("SlideEdge", V(-0.1175, 0.655, 0.28), V(-0.1175, 0.655, -1.52), -0.055, 0.055, WORN, M.Metal),
	{ "BackPlate", V(0.23, 0.25, 0.05), at(0, 0.51, 0.275), FRAME, M.SmoothPlastic },

	{ "Port", V(0.30, 0.13, 0.48), at(0.0375, 0.615, -0.58), BORE, M.SmoothPlastic },
	-- These two stand a hair over the slide: any lower, and its edge ran across them.
	{ "Hood", V(0.29, 0.125, 0.32), at(0.0575, 0.6555, -0.64), HOOD, M.Metal },
	{ "Round", V(0.24, 0.10, 0.075), at(0.0825, 0.667, -0.42), BRASS, M.Metal },

	{ "RearSight", V(0.085, 0.07, 0.09), at(0.0675, 0.745, 0.205), GROOVE, M.SmoothPlastic },
	{ "RearSight", V(0.085, 0.07, 0.09), at(-0.0675, 0.745, 0.205), GROOVE, M.SmoothPlastic },
	{ "FrontSight", V(0.05, 0.085, 0.08), at(0, 0.7425, -1.43), GROOVE, M.SmoothPlastic },
	rod("SightDot", V(0.0675, 0.745, 0.225), V(0.0675, 0.745, 0.265), 0.042, WHITE, M.SmoothPlastic),
	rod("SightDot", V(-0.0675, 0.745, 0.225), V(-0.0675, 0.745, 0.265), 0.042, WHITE, M.SmoothPlastic),
	rod("SightDot", V(0, 0.755, -1.41), V(0, 0.755, -1.37), 0.042, WHITE, M.SmoothPlastic),

	-- The lever at the back of the slide, on the left: what makes this one an 18.
	rod("Selector", V(-0.16, 0.49, 0.06), V(-0.215, 0.49, 0.06), 0.12, STEEL, M.Metal),
	bar("SelectorLever", V(-0.21, 0.485, 0.08), V(-0.21, 0.425, -0.10), 0.04, 0.05, STEEL, M.Metal),
	rod("SelectorMark", V(-0.155, 0.595, -0.058), V(-0.195, 0.595, -0.058), 0.04, RED, M.SmoothPlastic),

	rod("Barrel", V(0, 0.555, -1.40), V(0, 0.555, -1.60), 0.16, STEEL, M.Metal),
	rod("Bore", V(0, 0.555, -1.575), V(0, 0.555, -1.615), 0.095, BORE, M.SmoothPlastic),
	rod("GuideRod", V(0, 0.425, -1.45), V(0, 0.425, -1.545), 0.08, HOOD, M.Metal),

	{ "Frame", V(0.30, 0.14, 1.58), at(0, 0.30, -0.57), FRAME, M.SmoothPlastic, "big" },
	plate("Tang", 0.26, { 0.355, 0.22 }, { 0.24, 0.335 }, FRAME, M.SmoothPlastic),
	{ "Rail", V(0.27, 0.07, 0.13), at(0, 0.205, -1.26), FRAME, M.SmoothPlastic },
	{ "Rail", V(0.27, 0.07, 0.19), at(0, 0.205, -1.04), FRAME, M.SmoothPlastic },
	bar("TriggerGuard", V(0, 0.24, -0.845), V(0, -0.095, -0.80), 0.15, 0.07, FRAME, M.SmoothPlastic),
	{ "TriggerGuard", V(0.12, 0.06, 0.64), at(0, -0.065, -0.51), FRAME, M.SmoothPlastic },
	bar("Trigger", V(0, 0.24, -0.50), V(0, 0.125, -0.545), 0.07, 0.05, GROOVE, M.SmoothPlastic),
	bar("Trigger", V(0, 0.14, -0.545), V(0, 0.03, -0.515), 0.10, 0.045, GROOVE, M.SmoothPlastic),

	-- The grip leans back seventeen degrees, by a wedge either side of an upright core.
	{ "Handle", V(0.30, 0.83, 0.235), at(0, -0.185, 0.0565), FRAME, M.SmoothPlastic, "big" },
	plate("GripFront", 0.30, { 0.23, -0.061 }, { -0.60, -0.326 }, FRAME, M.SmoothPlastic),
	plate("GripBack", 0.30, { -0.60, 0.174 }, { 0.23, 0.439 }, FRAME, M.SmoothPlastic),
	rod("FingerRidge", V(-0.135, -0.1474, -0.1252), V(0.135, -0.1474, -0.1252), 0.22, FRAME, M.SmoothPlastic),
	rod("FingerRidge", V(-0.135, -0.3574, -0.059), V(0.135, -0.3574, -0.059), 0.22, FRAME, M.SmoothPlastic),
	{ "SidePlate", V(0.335, 0.56, 0.31), at(0, -0.21, 0.068, -17.5), STIPPLE, M.Sand },
	{ "MagazineFoot", V(0.33, 0.08, 0.55), at(0, -0.64, 0.20), FRAME, M.SmoothPlastic },
}

-- ── Sawn-Off ────────────────────────────────────────────────────────────────
--
--  45 parts, 3.4 studs long. A side-by-side with the barrels cut off past the fore-end
--  and the stock cut to a pistol grip. The left barrel came off a little shorter, and
--  neither cut is square: the bright rings at the muzzles are tilted on purpose.

local BLUED = rgb(68, 72, 82)
local ACTION = rgb(112, 110, 105)
local LOCK = rgb(146, 142, 133)
local SCREW = rgb(190, 190, 190)
local HAMMER = rgb(84, 85, 90)
local WALNUT = rgb(108, 62, 33)
local WALNUT_DARK = rgb(72, 41, 22)
local TAPE = rgb(47, 46, 44)
local TAPE_WORN = rgb(68, 66, 61)
local BARE_WOOD = rgb(206, 170, 118)
local SPLINTER = rgb(176, 136, 86)

local BARRELS = 0.41 -- how high they lie

local SAWNOFF: { Row } = {
	rod("Barrel", V(0.127, BARRELS, -1.06), V(0.127, BARRELS, -2.64), 0.25, BLUED, M.Metal, "big"),
	rod("Barrel", V(-0.127, BARRELS, -1.06), V(-0.127, BARRELS, -2.60), 0.25, BLUED, M.Metal, "big"),
	-- Not quite of a length: they run into each other, and their fronts would share a plane.
	rod("Breech", V(0.128, BARRELS, -1.06), V(0.128, BARRELS, -1.36), 0.285, BLUED, M.Metal),
	rod("Breech", V(-0.128, BARRELS, -1.06), V(-0.128, BARRELS, -1.376), 0.285, BLUED, M.Metal),
	{ "Rib", V(0.085, 0.07, 1.50), at(0, 0.53, -1.83), BLUED, M.Metal },
	{ "Bead", V(0.075, 0.075, 0.075), at(0, 0.59, -2.50), BRASS, M.Metal, "ball" },
	{ "SawnRing", V(0.075, 0.264, 0.264), at(0.127, BARRELS, -2.63, 4, 90, 0), STEEL, M.Metal, "cyl" },
	{ "SawnRing", V(0.075, 0.264, 0.264), at(-0.127, BARRELS, -2.59, -5, 90, 0), STEEL, M.Metal, "cyl" },
	{ "Bore", V(0.05, 0.178, 0.178), at(0.127, BARRELS, -2.659, 4, 90, 0), BORE, M.SmoothPlastic, "cyl" },
	{ "Bore", V(0.05, 0.178, 0.178), at(-0.127, BARRELS, -2.619, -5, 90, 0), BORE, M.SmoothPlastic, "cyl" },

	{ "ForeEnd", V(0.46, 0.18, 0.69), at(0, 0.25, -1.455), WALNUT, M.Wood, "big" },
	{ "ForeEndKeel", V(0.30, 0.09, 0.69), at(0, 0.115, -1.455), WALNUT, M.Wood },
	bevel("ForeEndEdge", V(0.15, 0.16, -1.11), V(0.15, 0.16, -1.80), 0.08, -0.09, WALNUT, M.Wood),
	bevel("ForeEndEdge", V(-0.15, 0.16, -1.11), V(-0.15, 0.16, -1.80), -0.08, -0.09, WALNUT, M.Wood),
	plate("ForeEndTip", 0.40, { 0.33, -1.80 }, { 0.09, -1.97 }, WALNUT, M.Wood),
	{ "ForeEndPanel", V(0.49, 0.09, 0.40), at(0, 0.25, -1.45), WALNUT_DARK, M.Wood },

	{ "Action", V(0.44, 0.40, 0.66), at(0, 0.30, -0.77), ACTION, M.Metal, "big" },
	{ "Fence", V(0.29, 0.29, 0.29), at(0.115, 0.42, -1.02), ACTION, M.Metal, "ball" },
	{ "Fence", V(0.29, 0.29, 0.29), at(-0.115, 0.42, -1.02), ACTION, M.Metal, "ball" },
	{ "LockPlate", V(0.48, 0.24, 0.32), at(0, 0.29, -0.82), LOCK, M.Metal },
	plate("LockPlate", 0.48, { 0.41, -0.66 }, { 0.17, -0.46 }, LOCK, M.Metal),
	bar("TangStrap", V(0, 0.53, -0.48), V(0, 0.30, -0.12), 0.11, 0.06, ACTION, M.Metal),
	rod("Screw", V(-0.265, 0.355, -0.66), V(0.265, 0.355, -0.66), 0.075, SCREW, M.Metal),
	rod("Screw", V(-0.265, 0.235, -0.90), V(0.265, 0.235, -0.90), 0.075, SCREW, M.Metal),
	rod("HingePin", V(-0.245, 0.16, -1.06), V(0.245, 0.16, -1.06), 0.13, LOCK, M.Metal),
	rod("TopLever", V(0, 0.48, -0.66), V(0, 0.55, -0.66), 0.11, HAMMER, M.Metal),
	{ "TopLever", V(0.075, 0.045, 0.34), at(0.025, 0.545, -0.51, 0, 9, 0), HAMMER, M.Metal },
	-- One a barrel, and the way in first person you know this gun from any other.
	bar("Hammer", V(0.155, 0.40, -0.60), V(0.155, 0.66, -0.46), 0.08, 0.10, HAMMER, M.Metal),
	bar("Hammer", V(-0.155, 0.40, -0.60), V(-0.155, 0.66, -0.46), 0.08, 0.10, HAMMER, M.Metal),
	bar("HammerSpur", V(0.155, 0.645, -0.50), V(0.155, 0.70, -0.34), 0.11, 0.05, HAMMER, M.Metal),
	bar("HammerSpur", V(-0.155, 0.645, -0.50), V(-0.155, 0.70, -0.34), 0.11, 0.05, HAMMER, M.Metal),

	bar("Trigger", V(0.03, 0.12, -0.72), V(0.03, -0.06, -0.80), 0.05, 0.045, SCREW, M.Metal),
	bar("Trigger", V(-0.03, 0.12, -0.56), V(-0.03, -0.06, -0.64), 0.05, 0.045, SCREW, M.Metal),
	bar("TriggerGuard", V(0, 0.12, -1.01), V(0, -0.13, -0.91), 0.11, 0.045, ACTION, M.Metal),
	bar("TriggerGuard", V(0, -0.12, -0.93), V(0, -0.12, -0.50), 0.08, 0.045, ACTION, M.Metal),
	bar("TriggerGuard", V(0, -0.13, -0.52), V(0, 0.06, -0.33), 0.11, 0.045, ACTION, M.Metal),

	--[[ The Handle is the ball where the wood leaves the action, because the grip itself
	     leans and a Handle may not. The tape stops short of the butt: any further and it
	     came out through the side of the fist in first person. ]]
	{ "Handle", V(0.40, 0.40, 0.40), at(0, 0.25, -0.39), WALNUT, M.Wood, "ball big" },
	rod("Wrist", V(0, 0.24, -0.40), V(0, 0.03, 0.02), 0.33, WALNUT, M.Wood, "big"),
	rod("Butt", V(0, 0.05, -0.02), V(0, -0.40, 0.47), 0.36, WALNUT, M.Wood, "big"),
	rod("Tape", V(0, 0.075, -0.045), V(0, -0.02, 0.055), 0.395, TAPE, M.Fabric),
	{ "Tape", V(0.14, 0.38, 0.38), at(0, -0.06, 0.10, 39, 90, 4), TAPE_WORN, M.Fabric, "cyl" },
	{ "Tape", V(0.14, 0.395, 0.395), at(0, -0.14, 0.185, 45, 90, -4), TAPE, M.Fabric, "cyl" },
	rod("ButtFlare", V(0, -0.29, 0.35), V(0, -0.45, 0.525), 0.41, WALNUT, M.Wood),
	{ "SawnEnd", V(0.05, 0.40, 0.40), at(0, -0.463, 0.54, 47, 90, 0), BARE_WOOD, M.Wood, "cyl" },
	{ "SawStep", V(0.24, 0.07, 0.07), at(0, -0.568, 0.484, 42, 0, 3), SPLINTER, M.Wood },
}

-- ── building ────────────────────────────────────────────────────────────────

--[[ The rows, and the points on a gun that code goes to, each an attachment of that
     name:
       Muzzle   the flash, the smoke and the tracers start here: just out of the bore,
                and on the Sawn-Off between its two
       Sight    what first person puts on the crosshair when the gun is aimed: the
                top of the notch in the Glock's rear sight, and a little over the
                Sawn-Off's bead
       Support  where the left hand holds a gun too short for a stock's two hands:
                under the Sawn-Off's fore-end. See ViewmodelController's buildArms
     The fourth, Grip, is always (0, 0, 0).

     `size` is what every length above it is multiplied by. ]]
type Spec = { rows: { Row }, size: number, muzzle: Vector3, sight: Vector3, support: Vector3? }

local MODELS: { [string]: Spec } = {
	[Enums.Weapon.Glock18] = {
		rows = GLOCK,
		-- As long as the pistols it is carried beside: docs/WEAPON_MODELS.md, "How big it is".
		size = 0.78,
		muzzle = V(0, 0.555, -1.62),
		sight = V(0, 0.78, 0.2),
	},
	[Enums.Weapon.SawnOff] = {
		rows = SAWNOFF,
		size = 1,
		muzzle = V(0, BARRELS, -2.69),
		sight = V(0, 0.72, 0),
		support = V(0, -0.04, -1.47),
	},
}

-- An attachment at a point of the gun, square with it whatever its part's own turn.
local function mark(name: string, host: BasePart, point: Vector3)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = host.CFrame:Inverse() * CFrame.new(point)
	attachment.Parent = host
end

-- One row as a part, with what PlaceholderFactory's own shapes have: seen, and nothing else.
local function partOf(row: Row, size: number): BasePart
	local flags = string.split(row[6] or "", " ")
	local part: BasePart
	if table.find(flags, "wedge") then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		plain.Shape = if table.find(flags, "cyl")
			then Enum.PartType.Cylinder
			elseif table.find(flags, "ball") then Enum.PartType.Ball
			else Enum.PartType.Block
		part = plain
	end
	part.Name = row[1]
	part.Size = row[2] * size
	part.CFrame = CFrame.new(row[3].Position * size) * row[3].Rotation
	part.Color = row[4]
	part.Material = row[5]
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	part.Locked = true
	if not table.find(flags, "big") then
		part:SetAttribute(WeaponModels.Detail, true)
	end
	return part
end

-- Whether this file has a model of its own for the weapon.
function WeaponModels.has(weaponId: string): boolean
	return MODELS[weaponId] ~= nil
end

-- The gun, or nil for a weapon this file has none for.
function WeaponModels.build(weaponId: string): Model?
	local spec = MODELS[weaponId]
	if not spec then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = weaponId
	local parts: { [string]: BasePart } = {}
	for _, row in spec.rows do
		local part = partOf(row, spec.size)
		part.Parent = model
		parts[part.Name] = part
	end

	local handle = parts.Handle
	model.PrimaryPart = handle
	mark("Grip", handle, Vector3.zero)
	mark("Muzzle", parts.Barrel, spec.muzzle * spec.size)
	mark("Sight", handle, spec.sight * spec.size)
	if spec.support then
		mark("Support", handle, spec.support * spec.size)
	end
	return model
end

return WeaponModels
