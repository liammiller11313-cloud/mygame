--!strict
--[[
	PartBlocks — the parts and charms of the workbench, out of a few blocks each.

	For a place where nobody has imported models/Gunsmith-1.glb yet, or where one piece of it did not come
	in well. Assets/ImportedSmith asks for whatever is missing, once, when the server starts. Every piece
	has the name, the frame, the size and the points of the modeled one (docs/GUNSMITH.md), so a part sits
	on a gun in the same place either way and nobody else has to know which of the two it is.

	A handful of parts each and no more: every survivor may be holding a gun with five of these on it, and
	have another on the floor beside them.

	The two one looks through are open where the eye goes. The far lens of the long scope is not: a gun
	with that one is out of the picture as long as somebody looks through it (UI/ScopeView).
]]

local SmithPieces = require(script.Parent.SmithPieces)

type Look = { color: Color3, material: Enum.Material, clear: number? }

local function look(r: number, g: number, b: number, material: Enum.Material, clear: number?): Look
	return table.freeze({ color = Color3.fromRGB(r, g, b), material = material, clear = clear })
end

local METAL, PLASTIC, SMOOTH, NEON =
	Enum.Material.Metal, Enum.Material.Plastic, Enum.Material.SmoothPlastic, Enum.Material.Neon

local BLACK = look(34, 35, 38, METAL)
local STEEL = look(72, 74, 78, METAL)
local BRIGHT = look(150, 152, 156, METAL)
local POLYMER = look(44, 46, 48, PLASTIC)
local RUBBER = look(28, 28, 30, PLASTIC)
local HOLE = look(8, 8, 9, SMOOTH)
local LENS = look(58, 84, 116, SMOOTH)
local BRASS = look(196, 152, 72, METAL)
local COPPER = look(168, 98, 58, METAL)
local SHELL = look(158, 40, 34, PLASTIC)
local CANVAS = look(104, 96, 70, Enum.Material.Fabric)
local CORD = look(58, 48, 38, Enum.Material.Fabric)
local HIDE = look(128, 86, 58, SMOOTH)
local MUZZLE = look(196, 160, 122, SMOOTH)
local TUSK = look(240, 232, 212, SMOOTH)
local EYE = look(16, 14, 14, SMOOTH)
local GOLD = look(236, 188, 74, METAL)
local WHITE = look(236, 234, 228, SMOOTH)
local YELLOW = look(248, 204, 52, SMOOTH)
local BEAK = look(232, 118, 32, SMOOTH)
local RED = look(182, 44, 36, SMOOTH)
local FLAME = look(255, 156, 44, NEON)
-- And for the eight of THE LONG NIGHT.
local PAPER = look(232, 220, 190, SMOOTH)
local INK = look(40, 30, 26, SMOOTH)
local MATCH = look(206, 172, 118, Enum.Material.Wood)
local WAX = look(238, 226, 196, SMOOTH)
local TIN = look(138, 142, 146, METAL)
local CASE = look(62, 58, 60, PLASTIC)
local ORANGE = look(226, 118, 42, SMOOTH)
local OLD_BRASS = look(150, 112, 56, METAL)
local GRAY = look(134, 138, 142, PLASTIC)
local SCREEN = look(150, 200, 232, NEON)
local IRON = look(58, 70, 72, METAL)
local LAMPLIGHT = look(255, 214, 138, NEON)
local STONE = look(108, 106, 104, Enum.Material.Concrete)
local CAP = look(62, 88, 138, Enum.Material.Fabric)

-- ── the blocks ──────────────────────────────────────────────────────────────

type Pen = {
	box: (Look, number, number, number, number, number, number, CFrame?) -> Part,
	-- A round bar along one axis: its radius, how long it is, and where its middle is.
	rod: (Look, string, number, number, number, number, number) -> Part,
	ball: (Look, number, number, number, number) -> Part,
	point: (string, number, number, number) -> Attachment?,
}

-- A cylinder lies along its own X.
local AXES = table.freeze({
	x = CFrame.identity,
	y = CFrame.Angles(0, 0, math.rad(90)),
	z = CFrame.Angles(0, math.rad(90), 0),
})

-- `turned` is how all of it is turned about its own frame.
local function pen(model: Model, turned: CFrame): Pen
	local first: Part? = nil
	local function put(what: Look, size: Vector3, frame: CFrame, shape: Enum.PartType): Part
		local part = Instance.new("Part")
		part.Shape = shape
		part.Size = size
		part.CFrame = turned * frame
		part.Color = what.color
		part.Material = what.material
		part.Transparency = what.clear or 0
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Locked = true
		part.Name = model.Name
		part.Parent = model
		first = first or part
		return part
	end
	return {
		box = function(what, x, y, z, wide, high, long, turn)
			local frame = CFrame.new(x, y, z) * (turn or CFrame.identity)
			return put(what, Vector3.new(wide, high, long), frame, Enum.PartType.Block)
		end,
		rod = function(what, axis, radius, long, x, y, z)
			local size = Vector3.new(long, radius * 2, radius * 2)
			return put(what, size, CFrame.new(x, y, z) * AXES[axis], Enum.PartType.Cylinder)
		end,
		ball = function(what, radius, x, y, z)
			return put(what, Vector3.one * radius * 2, CFrame.new(x, y, z), Enum.PartType.Ball)
		end,
		point = function(name, x, y, z)
			local on = first
			if on then
				local mark = Instance.new("Attachment")
				mark.Name = name
				mark.CFrame = on.CFrame:ToObjectSpace(turned * CFrame.new(x, y, z))
				mark.Parent = on
				return mark
			end
			return nil
		end,
	}
end

-- A tube one can look through: eight plates round a hole. `radius` is to the outside of them.
local function tube(p: Pen, what: Look, radius: number, thick: number, long: number, y: number, z: number)
	local wide = 2 * radius * math.tan(math.rad(22.5))
	for i = 0, 7 do
		local turn = CFrame.Angles(0, 0, math.rad(45 * i))
		local at = turn * Vector3.new(0, radius - thick / 2, 0)
		p.box(what, at.X, y + at.Y, z, wide, thick, long, turn)
	end
end

-- The foot of a sight, which holds on to a rail.
local function foot(p: Pen, wide: number, long: number)
	p.box(STEEL, 0, 0.035, 0, wide, 0.07, long)
	p.rod(BRIGHT, "x", 0.028, wide + 0.02, 0, 0.035, long * 0.25)
end

-- What is screwed on a muzzle, from its rear face to the front, and the hole in it.
local function device(p: Pen, radius: number, long: number, hole: number)
	p.rod(BLACK, "z", radius, long, 0, 0, -long / 2)
	p.rod(HOLE, "z", hole, 0.01, 0, 0, -long)
end

-- The upper face of what hangs from a rail.
local function jaw(p: Pen, wide: number, long: number)
	p.box(STEEL, 0, -0.03, 0, wide, 0.06, long)
end

-- What a charm hangs from: a cord with a ring at the end of it, `down` studs long.
local function cord(p: Pen, down: number)
	p.rod(CORD, "y", 0.008, down, 0, -down / 2, 0)
	p.rod(BRIGHT, "z", 0.022, 0.012, 0, -down, 0)
end

--[[ What of it glows, on a gun: how wide the shine round it is (none at 0) and in what color. The light bulb
     says neither and has the ones of GunParts. ]]
local function shine(p: Pen, x: number, y: number, z: number, wide: number, color: Color3)
	local mark = p.point(SmithPieces.Glow, x, y, z)
	if mark then
		mark:SetAttribute(SmithPieces.Wide, wide)
		mark:SetAttribute(SmithPieces.Tone, color)
	end
end

--[[ A little walrus whose head is up, seen from -Z. `hide` is what he is made of, and the tusks stay as
     they are. The first part is his body, which is the weight on the cord. One that is asleep has his eyes
     shut and lies on his tail. ]]
local function wally(p: Pen, hide: Look, snout: Look, asleep: boolean?)
	p.ball(hide, 0.095, 0, -0.29, 0)
	p.ball(hide, 0.075, 0, -0.18, -0.02)
	for _, side in { -1, 1 } do
		p.ball(snout, 0.034, side * 0.026, -0.196, -0.085)
		p.box(TUSK, side * 0.028, -0.245, -0.098, 0.017, 0.07, 0.017)
		if asleep then
			p.box(EYE, side * 0.037, -0.161, -0.089, 0.032, 0.009, 0.012, CFrame.Angles(0, 0, side * -0.3))
		else
			p.ball(EYE, 0.012, side * 0.034, -0.155, -0.082)
		end
		p.box(hide, side * 0.1, -0.3, -0.03, 0.07, 0.025, 0.06, CFrame.Angles(0, 0, side * 0.5))
	end
	if not asleep then
		p.box(hide, 0, -0.365, 0.05, 0.12, 0.025, 0.08)
	end
	cord(p, 0.11)
end

local DRAWN: { [string]: (Pen) -> () } = {
	-- ── sights ──
	GP_RedDot = function(p)
		foot(p, 0.18, 0.34)
		p.box(BLACK, 0, 0.12, 0.01, 0.17, 0.1, 0.34)
		for _, side in { -1, 1 } do
			p.box(BLACK, side * 0.09, 0.275, -0.13, 0.02, 0.23, 0.08)
			p.box(BLACK, side * 0.09, 0.2, 0, 0.02, 0.08, 0.2)
		end
		p.box(BLACK, 0, 0.39, -0.13, 0.2, 0.022, 0.08)
		p.point(SmithPieces.Line, 0, 0.28, 0)
	end,
	GP_Holo = function(p)
		foot(p, 0.18, 0.5)
		p.box(BLACK, 0, 0.115, 0, 0.23, 0.09, 0.61)
		p.box(BLACK, 0, 0.17, 0.2, 0.2, 0.04, 0.2)
		for _, side in { -1, 1 } do
			p.box(BLACK, side * 0.111, 0.31, -0.07, 0.022, 0.3, 0.3)
		end
		p.box(BLACK, 0, 0.449, -0.07, 0.244, 0.022, 0.32)
		p.point(SmithPieces.Line, 0, 0.28, 0)
	end,
	GP_Prism = function(p)
		foot(p, 0.17, 0.42)
		p.box(BLACK, 0, 0.115, 0, 0.09, 0.09, 0.34)
		tube(p, BLACK, 0.13, 0.028, 0.98, 0.28, 0)
		p.rod(STEEL, "y", 0.04, 0.05, 0, 0.415, 0.05)
		p.point(SmithPieces.Line, 0, 0.28, 0)
	end,
	GP_Scope = function(p)
		p.rod(BLACK, "z", 0.072, 1.86, 0, 0.3, 0)
		p.rod(BLACK, "z", 0.13, 0.5, 0, 0.3, -0.7)
		p.rod(LENS, "z", 0.108, 0.02, 0, 0.3, -0.945)
		p.rod(BLACK, "z", 0.105, 0.34, 0, 0.3, 0.77)
		p.rod(LENS, "z", 0.085, 0.02, 0, 0.3, 0.935)
		p.rod(STEEL, "y", 0.055, 0.14, 0, 0.42, 0.06)
		p.rod(STEEL, "x", 0.05, 0.12, 0.09, 0.3, 0.06)
		for _, z in { -0.27, 0.36 } do
			p.box(STEEL, 0, 0.12, z, 0.15, 0.24, 0.09)
		end
		p.point(SmithPieces.Line, 0, 0.3, 0)
	end,
	GP_RailBase = function(p)
		p.box(BLACK, 0, 0.022, 0, 0.11, 0.044, 0.8)
		for i = 0, 5 do
			p.box(BLACK, 0, 0.053, -0.35 + i * 0.14, 0.15, 0.034, 0.08)
		end
	end,

	-- ── on the muzzle ──
	GP_FlashHider = function(p)
		device(p, 0.066, 0.34, 0.044)
		p.box(HOLE, 0, 0, -0.21, 0.02, 0.134, 0.17)
		p.box(HOLE, 0, 0, -0.21, 0.134, 0.02, 0.17)
	end,
	GP_Comp = function(p)
		device(p, 0.078, 0.42, 0.045)
		for i = 0, 2 do
			p.box(HOLE, 0, 0.01, -0.15 - i * 0.09, 0.158, 0.05, 0.04)
		end
	end,
	GP_Suppressor = function(p)
		device(p, 0.098, 1.05, 0.036)
		p.rod(STEEL, "z", 0.1, 0.06, 0, 0, -0.03)
		p.rod(STEEL, "z", 0.1, 0.03, 0, 0, -1.02)
	end,
	GP_Choke = function(p)
		device(p, 0.1, 0.3, 0.078)
		p.rod(STEEL, "z", 0.103, 0.07, 0, 0, -0.06)
		p.box(HOLE, 0, 0, -0.2, 0.204, 0.03, 0.1)
		p.box(HOLE, 0, 0, -0.2, 0.03, 0.204, 0.1)
	end,

	-- ── under the barrel ──
	GP_Vertical = function(p)
		jaw(p, 0.17, 0.23)
		p.rod(POLYMER, "y", 0.078, 0.66, 0, -0.38, 0)
		for i = 0, 2 do
			p.rod(POLYMER, "y", 0.085, 0.05, 0, -0.2 - i * 0.16, 0)
		end
		p.rod(BLACK, "y", 0.085, 0.05, 0, -0.715, 0)
	end,
	GP_Angled = function(p)
		jaw(p, 0.17, 0.63)
		p.box(POLYMER, 0, -0.1, 0.05, 0.12, 0.1, 0.5)
		p.box(POLYMER, 0, -0.2, -0.02, 0.13, 0.1, 0.42, CFrame.Angles(math.rad(-34), 0, 0))
		p.box(POLYMER, 0, -0.2, 0.17, 0.12, 0.3, 0.1, CFrame.Angles(math.rad(8), 0, 0))
	end,
	GP_Laser = function(p)
		jaw(p, 0.16, 0.36)
		p.box(BLACK, 0, -0.125, 0, 0.2, 0.15, 0.41)
		p.rod(HOLE, "z", 0.03, 0.02, -0.045, -0.105, -0.203)
		p.rod(RED, "z", 0.016, 0.02, -0.045, -0.105, -0.206)
		p.rod(LENS, "z", 0.036, 0.02, 0.045, -0.105, -0.203)
		p.point(SmithPieces.Lens, -0.045, -0.105, -0.215)
	end,
	GP_Light = function(p)
		jaw(p, 0.13, 0.26)
		p.rod(BLACK, "z", 0.075, 0.5, 0, -0.15, 0.01)
		p.rod(BLACK, "z", 0.108, 0.16, 0, -0.15, -0.175)
		p.rod(WHITE, "z", 0.088, 0.02, 0, -0.15, -0.249)
		p.point(SmithPieces.Lens, 0, -0.15, -0.262)
	end,
	GP_Clamp = function(p)
		tube(p, BLACK, 0.235, 0.026, 0.16, 0, 0)
		p.box(BLACK, 0, -0.245, 0, 0.13, 0.04, 0.16)
		p.point("Foot", 0, -0.265, 0)
	end,

	-- ── what feeds it ──
	GP_LongMag = function(p)
		p.box(POLYMER, 0, -0.45, 0, 0.96, 0.9, 0.96)
		for i = 0, 2 do
			p.box(BLACK, 0, -0.18 - i * 0.24, 0, 1, 0.1, 1)
		end
		p.box(BLACK, 0, -0.95, 0, 1, 0.1, 1)
	end,
	GP_QuickMag = function(p)
		p.box(RUBBER, 0, -0.24, 0, 0.98, 0.48, 0.99)
		for _, side in { -1, 1 } do
			p.box(RUBBER, 0, -0.68, side * 0.34, 0.5, 0.42, 0.14, CFrame.Angles(math.rad(side * 14), 0, 0))
		end
		p.box(RUBBER, 0, -0.93, 0, 0.5, 0.14, 0.6)
	end,
	GP_ShellHolder = function(p)
		p.box(BLACK, -0.02, 0, 0, 0.04, 0.2, 0.74)
		for i = 0, 5 do
			local z = -0.305 + i * 0.122
			p.rod(SHELL, "y", 0.05, 0.36, -0.085, 0.036, z)
			p.rod(BRASS, "y", 0.052, 0.08, -0.085, -0.176, z)
		end
	end,

	-- ── at the shoulder ──
	GP_ButtPad = function(p)
		p.box(BLACK, 0, 0, 0.02, 0.98, 0.98, 0.04)
		p.box(RUBBER, 0, 0, 0.09, 1, 1, 0.08)
		p.box(RUBBER, 0, 0, 0.14, 0.92, 0.94, 0.02)
	end,
	GP_CheekRest = function(p)
		p.box(CANVAS, 0, 0.055, 0, 1, 0.11, 0.7)
		p.box(CANVAS, 0, 0.12, 0, 0.74, 0.08, 0.66)
		for i = 0, 2 do
			p.rod(BRASS, "y", 0.022, 0.13, -0.5, 0.07, -0.12 + i * 0.09)
		end
	end,

	-- ── inside: seen in the drawer ──
	GP_Trigger = function(p)
		p.box(STEEL, 0, 0, 0.02, 0.2, 0.1, 0.34)
		p.box(BRIGHT, -0.13, 0, -0.1, 0.18, 0.05, 0.06, CFrame.Angles(0, math.rad(24), 0))
		p.box(BRIGHT, 0.12, 0, 0.26, 0.08, 0.05, 0.2, CFrame.Angles(0, math.rad(-30), 0))
		p.rod(BRIGHT, "z", 0.03, 0.26, -0.07, 0, -0.24)
	end,
	GP_Spring = function(p)
		p.rod(BRIGHT, "z", 0.026, 0.68, 0.09, 0, 0)
		for i = 0, 6 do
			p.rod(STEEL, "z", 0.055, 0.03, 0.09, 0, -0.27 + i * 0.09)
		end
		p.rod(BRIGHT, "z", 0.055, 0.46, -0.1, 0, 0.05)
	end,
	GP_Bolt = function(p)
		p.rod(BRIGHT, "z", 0.06, 0.52, -0.05, 0, 0.09)
		p.rod(STEEL, "z", 0.042, 0.18, -0.05, 0, -0.26)
		p.rod(STEEL, "z", 0.055, 0.04, -0.05, 0, -0.33)
		p.rod(BRIGHT, "z", 0.018, 0.44, 0.12, 0, 0.04)
	end,

	-- ── charms ──
	GC_Wally = function(p)
		wally(p, HIDE, MUZZLE)
	end,
	GC_GoldWally = function(p)
		wally(p, GOLD, GOLD)
	end,
	GC_RocketWally = function(p)
		wally(p, HIDE, MUZZLE)
		p.rod(RED, "y", 0.045, 0.2, 0, -0.27, 0.115)
		p.ball(WHITE, 0.045, 0, -0.17, 0.115)
		p.ball(FLAME, 0.035, 0, -0.39, 0.115)
	end,
	GC_DogTags = function(p)
		p.box(BRIGHT, 0, -0.27, 0, 0.12, 0.2, 0.012)
		p.box(STEEL, 0.02, -0.28, 0.018, 0.12, 0.2, 0.012, CFrame.Angles(0, 0, math.rad(-9)))
		cord(p, 0.17)
	end,
	GC_LuckyRound = function(p)
		p.rod(BRASS, "y", 0.045, 0.19, 0, -0.3, 0)
		p.rod(BRASS, "y", 0.05, 0.015, 0, -0.392, 0)
		p.rod(COPPER, "y", 0.036, 0.05, 0, -0.18, 0)
		p.ball(COPPER, 0.036, 0, -0.158, 0)
		cord(p, 0.13)
	end,
	GC_Dice = function(p)
		for index, at in { Vector3.new(-0.035, -0.19, 0), Vector3.new(0.035, -0.32, 0.01) } do
			local turn = CFrame.Angles(0.35 * index, 0.5 * index, 0.3)
			p.box(RED, at.X, at.Y, at.Z, 0.12, 0.12, 0.12, turn)
			for _, side in { Vector3.zAxis, -Vector3.zAxis, Vector3.xAxis, -Vector3.xAxis } do
				local dot = at + turn * (side * 0.053)
				p.ball(WHITE, 0.014, dot.X, dot.Y, dot.Z)
			end
		end
		cord(p, 0.13)
	end,
	GC_Duck = function(p)
		p.ball(YELLOW, 0.09, 0, -0.31, 0.01)
		p.ball(YELLOW, 0.06, 0, -0.2, -0.04)
		p.box(BEAK, 0, -0.205, -0.105, 0.06, 0.018, 0.05)
		for _, side in { -1, 1 } do
			p.ball(EYE, 0.011, side * 0.032, -0.18, -0.088)
			p.box(YELLOW, side * 0.085, -0.3, 0.03, 0.02, 0.07, 0.11)
		end
		cord(p, 0.14)
	end,
	GC_Bulb = function(p)
		p.ball(look(255, 226, 164, SMOOTH, 0.35), 0.085, 0, -0.31, 0)
		p.rod(BRASS, "y", 0.045, 0.09, 0, -0.195, 0)
		p.rod(BLACK, "y", 0.025, 0.03, 0, -0.14, 0)
		cord(p, 0.12)
		p.point(SmithPieces.Glow, 0, -0.31, 0)
	end,

	-- ── charms of THE LONG NIGHT ──
	-- They are no wider and hang no lower than the ones above: a gun has that much room beside it and no more.
	GC_Matchbox = function(p)
		-- The sleeve, with a strip to strike on down both its sides, and what it says on the front.
		p.box(RED, 0, -0.29, 0, 0.15, 0.2, 0.07)
		p.box(INK, 0, -0.29, 0, 0.156, 0.186, 0.046)
		p.box(PAPER, 0, -0.29, 0, 0.118, 0.15, 0.076)
		p.rod(ORANGE, "z", 0.036, 0.082, 0, -0.275, 0)
		p.box(RED, 0, -0.337, 0, 0.09, 0.014, 0.082)
		-- The tray a little out of it, and two that are left.
		p.box(PAPER, 0, -0.18, 0, 0.132, 0.05, 0.054)
		for _, side in { -1, 1 } do
			p.box(MATCH, side * 0.036, -0.145, -0.01, 0.013, 0.06, 0.013, CFrame.Angles(0, 0, side * -0.12))
			p.ball(RED, 0.015, side * 0.04, -0.112, -0.01)
		end
		cord(p, 0.13)
	end,
	GC_Candle = function(p)
		p.rod(WAX, "y", 0.054, 0.13, 0, -0.32, 0)
		-- What has run down it, and the tin it stands in.
		p.box(WAX, -0.045, -0.3, -0.03, 0.022, 0.1, 0.022)
		p.box(WAX, 0.02, -0.29, -0.052, 0.02, 0.07, 0.018)
		p.rod(TIN, "y", 0.112, 0.02, 0, -0.395, 0)
		p.rod(TIN, "y", 0.122, 0.01, 0, -0.38, 0)
		p.rod(INK, "y", 0.006, 0.03, 0, -0.245, 0)
		p.ball(LAMPLIGHT, 0.022, 0, -0.22, 0)
		p.box(FLAME, 0, -0.206, 0, 0.028, 0.028, 0.028, CFrame.Angles(0.6, 0, math.rad(45)))
		-- It hangs from two wires, one to either side of the flame.
		for _, side in { -1, 1 } do
			p.box(TIN, side * 0.057, -0.24, 0, 0.009, 0.303, 0.009, CFrame.Angles(0, 0, side * 0.385))
		end
		cord(p, 0.1)
		shine(p, 0, -0.212, 0, 0.085, FLAME.color)
	end,
	GC_Cassette = function(p)
		p.box(CASE, 0, -0.26, 0, 0.25, 0.165, 0.042)
		p.box(PAPER, 0, -0.248, 0, 0.216, 0.112, 0.048)
		p.box(ORANGE, 0, -0.206, 0, 0.217, 0.02, 0.053)
		p.box(INK, 0, -0.256, 0, 0.142, 0.05, 0.054)
		for _, side in { -1, 1 } do
			p.rod(WHITE, "z", 0.021, 0.06, side * 0.046, -0.256, 0)
			p.box(INK, side * 0.046, -0.256, 0, 0.012, 0.012, 0.066, CFrame.Angles(0, 0, side * 0.5))
		end
		p.box(CASE, 0, -0.327, 0, 0.16, 0.03, 0.054)
		cord(p, 0.17)
	end,
	GC_LittleFlashlight = function(p)
		p.rod(YELLOW, "y", 0.045, 0.15, 0, -0.225, 0)
		p.rod(RUBBER, "y", 0.04, 0.03, 0, -0.14, 0)
		p.rod(RUBBER, "y", 0.049, 0.014, 0, -0.18, 0)
		p.rod(RUBBER, "y", 0.049, 0.014, 0, -0.27, 0)
		p.box(RED, 0, -0.222, -0.046, 0.022, 0.034, 0.016)
		-- The head, wider and wider, and what shines out of the end of it.
		p.rod(RUBBER, "y", 0.058, 0.032, 0, -0.312, 0)
		p.rod(RUBBER, "y", 0.076, 0.04, 0, -0.346, 0)
		p.rod(LAMPLIGHT, "y", 0.067, 0.024, 0, -0.374, 0)
		cord(p, 0.12)
		shine(p, 0, -0.388, 0, 0.12, LAMPLIGHT.color)
	end,
	GC_OldKey = function(p)
		-- The bow, and the hole in it.
		p.rod(OLD_BRASS, "z", 0.062, 0.026, 0, -0.165, 0)
		p.rod(HOLE, "z", 0.034, 0.03, 0, -0.165, 0)
		p.rod(OLD_BRASS, "y", 0.014, 0.19, 0, -0.31, 0)
		p.rod(OLD_BRASS, "y", 0.022, 0.018, 0, -0.234, 0)
		p.box(OLD_BRASS, -0.034, -0.392, 0, 0.056, 0.024, 0.018)
		p.box(OLD_BRASS, -0.028, -0.352, 0, 0.044, 0.024, 0.018)
		-- Which lamp of the street it is for: a 3 and a 0, in ink, on the front of a paper tag. (Seen from -Z the
		-- left is at +X.)
		local turn = CFrame.Angles(0, 0, 0.12)
		local tag = CFrame.new(0.07, -0.29, -0.026) * turn
		local function cut(what: Look, x: number, y: number, wide: number, high: number, up: number)
			-- (Its back is inside the tag, so that nothing is written on the other side.)
			local at = tag * Vector3.new(x, y, -0.002 - up / 2)
			p.box(what, at.X, at.Y, at.Z, wide, high, 0.006 + up, turn)
		end
		p.box(PAPER, 0.07, -0.29, -0.026, 0.118, 0.084, 0.01, turn)
		cut(INK, 0.026, 0, 0.038, 0.056, 0.003)
		cut(PAPER, 0.033, 0.0125, 0.026, 0.011, 0.006)
		cut(PAPER, 0.033, -0.0125, 0.026, 0.011, 0.006)
		cut(INK, -0.026, 0, 0.038, 0.056, 0.003)
		cut(PAPER, -0.026, 0, 0.014, 0.034, 0.006)
		cord(p, 0.11)
	end,
	GC_LittleTv = function(p)
		p.box(GRAY, 0, -0.29, 0, 0.23, 0.17, 0.12)
		p.box(GRAY, 0, -0.29, 0.07, 0.16, 0.12, 0.04)
		p.box(INK, -0.026, -0.288, -0.058, 0.156, 0.136, 0.012)
		p.box(SCREEN, -0.026, -0.288, -0.063, 0.134, 0.114, 0.01)
		for index = 0, 1 do
			p.rod(BLACK, "z", 0.014, 0.02, 0.084, -0.236 - index * 0.036, -0.064)
		end
		p.box(INK, 0.084, -0.33, -0.058, 0.032, 0.05, 0.008)
		-- The aerials, one pulled out farther than the other, and what it stands on.
		p.box(BRIGHT, -0.05, -0.155, 0.02, 0.008, 0.12, 0.008, CFrame.Angles(0, 0, 0.62))
		p.box(BRIGHT, 0.042, -0.163, 0.02, 0.008, 0.1, 0.008, CFrame.Angles(0, 0, -0.62))
		p.box(INK, 0, -0.383, 0, 0.17, 0.016, 0.08)
		cord(p, 0.185)
		shine(p, -0.026, -0.288, -0.1, 0, SCREEN.color)
	end,
	GC_StreetLamp = function(p)
		-- A piece of the sidewalk, which is the weight, and the light that falls on it.
		p.box(STONE, 0, -0.4, 0, 0.19, 0.032, 0.12)
		p.rod(LAMPLIGHT, "y", 0.046, 0.006, -0.036, -0.384, 0)
		p.rod(IRON, "y", 0.024, 0.036, 0.062, -0.368, 0)
		p.rod(IRON, "y", 0.012, 0.21, 0.062, -0.27, 0)
		-- The bend, the arm, and the head at the end of it.
		p.box(IRON, 0.048, -0.153, 0, 0.022, 0.048, 0.022, CFrame.Angles(0, 0, 0.785))
		p.box(IRON, 0.006, -0.138, 0, 0.074, 0.02, 0.02)
		p.box(IRON, -0.044, -0.145, 0, 0.096, 0.026, 0.062)
		p.box(LAMPLIGHT, -0.044, -0.163, 0, 0.076, 0.016, 0.048)
		cord(p, 0.125)
		shine(p, -0.044, -0.168, 0, 0.09, LAMPLIGHT.color)
	end,
	GC_SleepyWally = function(p)
		wally(p, HIDE, MUZZLE, true)
		-- The nightcap, which has slid to one side.
		p.rod(WHITE, "y", 0.066, 0.024, 0, -0.134, -0.018)
		p.ball(CAP, 0.058, 0, -0.122, -0.016)
		p.box(CAP, 0.062, -0.104, -0.016, 0.09, 0.05, 0.05, CFrame.Angles(0, 0, -0.45))
		p.ball(WHITE, 0.028, 0.11, -0.145, -0.016)
	end,
}

local PartBlocks = {}

-- Every piece it can build.
PartBlocks.names = {} :: { string }
for name in DRAWN do
	table.insert(PartBlocks.names, name)
end
table.sort(PartBlocks.names)
table.freeze(PartBlocks.names)

--[[ One of them, in no place yet: its pivot is the piece's own frame, at 0, 0, 0. Nil for a name it does not
     know. ]]
function PartBlocks.build(name: string): PVInstance?
	local draw = DRAWN[name]
	if not draw then
		return nil
	end
	local model = SmithPieces.model(name)
	-- The charms are drawn below as they look at one from -Z, and they are to look back along the gun.
	local back = string.sub(name, 1, #SmithPieces.Charm) == SmithPieces.Charm
	draw(pen(model, if back then CFrame.Angles(0, math.pi, 0) else CFrame.identity))
	return model
end

return table.freeze(PartBlocks)
