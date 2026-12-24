--!strict
--[[
	PuddleModel — what a hazard on the floor looks like: the Spitter's acid, the
	Bacteria Monster's growth and the waste drum that split.

	── THE DISC IS THE TRUTH, AND THIS IS ITS SKIN ─────────────────────────────
	Each of those services lays one round part and keeps it: its size, its
	place, its tag and its life are theirs. That part is handed in here to be
	given a color and to have shapes laid on it. Every shape is its child, so
	destroying the disc takes the lot.

	The disc is never hidden or made smaller, and nothing drawn here changes
	where it is dangerous. Its rim is the rim that is measured: a boot on the
	acid's bright film or on a colony's stain is hurt, a boot off it is not. What
	looks wet may wander past the rim by less than half a stud, so the edge is
	not a compass circle.

	What plainly is not a puddle may go further, and none of it hurts: three
	drops of acid, and a colony's feelers, thin as a finger, which run a stud or
	two ahead of the stain because that is where it is going next. (The drum's
	puddle hurts nobody. It alone sprawls past its disc, and it alone is faded,
	in the two seconds before it dries.)

	── IT HAS TO READ WITHOUT ITS COLOR ───────────────────────────────────────
	One player in twelve does not see red and green apart, and a dark street
	takes the color from everybody. So the acid is a shape before it is a green:
	bright to the rim, deeper in the middle, heaped with bubbles, under fumes
	that keep moving. The growth is the opposite on purpose: a dull, wet heap of
	flesh in a dark stain, with thin lines of light over it and out of it. The
	two are told apart from across a room by somebody who sees both as brown.

	── WHAT GLOWS IS A REAL SHAPE ─────────────────────────────────────────────
	Roblox does not promise that a part's Material is drawn on a SpecialMesh. So
	what has to glow or be seen through is a real Ball or a real Cylinder, and
	what a part cannot be (a soft shade, a thin line) is drawn on the disc or is
	a Beam. The one stretched ball left is the colony's flesh, which is plain
	smooth plastic and needs nothing but its color.

	── WHAT IT COSTS ──────────────────────────────────────────────────────────
	No lights, no loop and no asset of its own, and one emitter each. A pool of
	acid is twenty-two parts and four can lie about at once. A colony is
	twenty-two from the start, and twelve of those is the most a very long finale
	can reach; it is moved by ten writes a sweep, and by none once it is grown. A
	split drum is thirteen and its splashes, under the mist it always had.

	The drawing on a disc is one SurfaceGui of thirty to sixty Frames, laid once
	and never touched, and a colony has at most thirty-four short beams. What is
	seen through is small, the bubbles and the skins of the blisters, but for a
	colony's stain, and the floor has always shown through that.

	Flat round parts that overlap lie a finger's breadth apart in height. At one
	height they would flicker.

	── HOW A ROW IS READ ──────────────────────────────────────────────────────
	    { name, shape, long, wide, high, out, around, turn, look }

	`out` studs from the middle, `around` degrees round it. The shapes:

	    disk    a round plate `long` across, its top `high` over the disc's own.
	            Under it (`high` below 0) it shows only past the rim
	    ball    a ball `long` across, its middle `high` over the wet
	    pool    a low dome: `long` along that spoke until `turn` degrees swing it
	            off, `wide` across, and standing `high` out of the wet. The
	            stretched one, so never for what glows

	── AND A LOOK THAT FAILS IS ONLY A LOOK ───────────────────────────────────
	The callers are half way through laying something that hurts people. Every
	public function here catches its own mistakes and says them once: a pool with
	half a skin still burns, and a pool that was never counted does not.
]]

local PuddleModel = {}

local M = Enum.Material

local random = Random.new()

-- Engine textures: they ship with every client and cannot fail to load.
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

type Look = { color: Color3, material: Enum.Material, shine: number?, clear: number? }
type Looks = { [string]: Look }
type Row = { any }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local warned: { [string]: boolean } = {}
local function guarded(what: string, work: () -> ())
	local ok, problem = pcall(work)
	if not ok and not warned[what] then
		warned[what] = true
		warn(`[PuddleModel] The {what} is missing part of its look: {problem}`)
	end
end

-- ── the acid ────────────────────────────────────────────────────────────────

--[[ All of it glows by itself but the bubbles, and those are skins the glow
     comes through: there is no part of the floor that goes dark with the lamps
     in the street. ]]
local ACID: Looks = {
	film = { color = rgb(138, 166, 46), material = M.Neon },
	goo = { color = rgb(120, 150, 34), material = M.SmoothPlastic, shine = 0.12, clear = 0.35 },
	dome = { color = rgb(196, 220, 96), material = M.SmoothPlastic, shine = 0.15, clear = 0.42 },
	bead = { color = rgb(172, 200, 74), material = M.Neon },
	none = { color = rgb(0, 0, 0), material = M.SmoothPlastic, clear = 1 },
}
-- Drawn on it: the deep of it, and the froth.
local ACID_DEEP = rgb(36, 50, 4)
local ACID_FROTH = rgb(222, 240, 140)

--[[ For a disc of radius 11. Twenty-one rows and the disc make twenty-two
     parts, and four pools may exist, so one more row is four more parts. ]]
local ACID_ROWS: { Row } = {
	-- Not seen: it is where the fumes come from.
	{ "Vent", "disk", 10, 0, 0, 1.1, 236, 0, "none" },
	{ "Lobe", "disk", 7.4, 0, -0.03, 7.6, 12, 0, "film" },
	{ "Lobe", "disk", 3.6, 0, -0.03, 9.6, 58, 0, "film" },
	{ "Lobe", "disk", 5.6, 0, -0.03, 8.6, 118, 0, "film" },
	{ "Lobe", "disk", 6.6, 0, -0.03, 8.1, 205, 0, "film" },
	{ "Lobe", "disk", 4.4, 0, -0.03, 9.2, 282, 0, "film" },
	{ "Goo", "ball", 3, 0, -0.5, 1.2, 214, 0, "goo" },
	{ "Goo", "ball", 2.7, 0, -0.45, 3.2, 268, 0, "goo" },
	{ "Goo", "ball", 2.3, 0, -0.4, 2.7, 160, 0, "goo" },
	{ "Goo", "ball", 2.8, 0, -0.6, 4.1, 226, 0, "goo" },
	{ "Bubble", "ball", 2.2, 0, 0, 1.6, 62, 0, "dome" },
	{ "Bubble", "ball", 1.3, 0, 0, 3.2, 40, 0, "dome" },
	{ "Bubble", "ball", 1.8, 0, 0, 6.6, 282, 0, "dome" },
	{ "Bubble", "ball", 1.5, 0, 0, 6.7, 100, 0, "dome" },
	{ "Bubble", "ball", 1.0, 0, 0, 7.8, 92, 0, "dome" },
	{ "Bubble", "ball", 1.2, 0, 0, 8.4, 14, 0, "dome" },
	{ "Bubble", "ball", 1.6, 0, 0, 7.6, 182, 0, "dome" },
	{ "Bubble", "ball", 0.8, 0, 0, 8.6, 338, 0, "bead" },
	{ "Drop", "ball", 1.0, 0, -0.35, 12.5, 100, 0, "bead" },
	{ "Drop", "ball", 0.6, 0, -0.3, 13.3, 106, 0, "bead" },
	{ "Drop", "ball", 0.8, 0, -0.32, 12.4, 278, 0, "bead" },
}

-- ── the split drum ──────────────────────────────────────────────────────────

--[[ For a disc of radius 9, and in shades of the zone's own color, which the
     service passes in. It was thrown and it burst, so it bulges and has tongues
     where the acid lies still. They run past the disc, and may: this puddle
     calls the dead and hurts nobody, so there is no edge to be honest about. ]]
local WASTE_ROWS: { Row } = {
	{ "Bulge", "disk", 12.8, 0, -0.03, 4.4, 74, 0, "film" },
	{ "Bulge", "disk", 10.4, 0, -0.05, 5.8, 196, 0, "film" },
	{ "Bulge", "disk", 9.0, 0, -0.07, 6.2, 318, 0, "film" },
	{ "Tongue", "disk", 3.6, 0, -0.09, 10.2, 30, 0, "film" },
	{ "Tongue", "disk", 2.0, 0, -0.11, 12.4, 26, 0, "film" },
	{ "Thin", "disk", 10.6, 0, 0.03, 1.6, 62, 0, "thin" },
	{ "Thin", "disk", 7.4, 0, 0.05, 4.0, 218, 0, "thin" },
	{ "Goo", "disk", 6.8, 0, 0.07, 1.2, 300, 0, "goo" },
	{ "Goo", "disk", 4.6, 0, 0.09, 3.0, 74, 0, "goo" },
	{ "Bubble", "ball", 2.6, 0, -0.3, 2.4, 196, 0, "dome" },
	{ "Bubble", "ball", 1.6, 0, 0, 4.6, 80, 0, "dome" },
	{ "Bubble", "ball", 1.8, 0, 0, 6.0, 224, 0, "dome" },
}

-- ── the growth ──────────────────────────────────────────────────────────────

--[[ The Bacteria Monster's own sick, wet flesh, on a stain the floor shows
     through. All that is bright is what is alive in it: the veins, the buds they
     end in, and what is swelling under the skin of the blisters. ]]
local GROWTH: Looks = {
	film = { color = rgb(50, 60, 24), material = M.Neon, clear = 0.74 },
	flesh = { color = rgb(142, 150, 98), material = M.SmoothPlastic, shine = 0.08 },
	under = { color = rgb(116, 126, 76), material = M.SmoothPlastic, shine = 0.08 },
	skin = { color = rgb(190, 206, 116), material = M.SmoothPlastic, shine = 0.12, clear = 0.45 },
	lit = { color = rgb(128, 164, 50), material = M.Neon },
}

-- What is drawn, on the disc and as beams: the veins, the wet they lie in, the stems.
type Lines = { vein: Color3, wet: Color3, stem: Color3 }
local GROWTH_LINES: Lines = { vein = rgb(150, 196, 66), wet = rgb(76, 92, 34), stem = rgb(88, 96, 56) }

--[[ And of the black he is made of, when he is the owner's own model: a body of wire that rots where it
     stands. It is shaped the same and what is alive in it is as bright. ]]
local BLACK: Looks = {
	film = { color = rgb(12, 13, 11), material = M.SmoothPlastic, clear = 0.3 },
	flesh = { color = rgb(34, 33, 35), material = M.SmoothPlastic, shine = 0.14 },
	under = { color = rgb(22, 22, 24), material = M.SmoothPlastic, shine = 0.14 },
	skin = { color = rgb(86, 94, 58), material = M.SmoothPlastic, shine = 0.16, clear = 0.45 },
	lit = { color = rgb(140, 180, 56), material = M.Neon },
}
local BLACK_LINES: Lines = { vein = rgb(150, 196, 66), wet = rgb(30, 36, 16), stem = rgb(30, 30, 32) }

-- The radius the disc ends at, which is the size the rows below are drawn for.
local GROWN = 13

--[[ The heap: lumps of one flesh sunk into each other, no two of a size, and the
     blisters on it, two of them a skin round something bright. The last two
     columns are how much of its size a shape has when the colony takes root and
     the radius at which it has all of it. ]]
local HEAP_ROWS: { Row } = {
	{ "Flesh", "pool", 4.4, 4.2, 1.75, 0.6, 120, 0, "flesh", 1, 0 },
	{ "Flesh", "ball", 3.0, 0, -0.1, 2.9, 238, 0, "under", 0.76, 7 },
	{ "Flesh", "pool", 7.4, 6.2, 2.6, 4.0, 316, 30, "flesh", 0.4, 9 },
	{ "Flesh", "pool", 6.0, 5.0, 2.0, 5.0, 72, 60, "flesh", 0.37, 10 },
	{ "Flesh", "ball", 4.0, 0, -0.3, 5.4, 176, 0, "flesh", 0.4, 10.6 },
	{ "Flesh", "ball", 3.4, 0, -0.2, 7.2, 346, 0, "under", 0.32, 11 },
	{ "Flesh", "ball", 2.4, 0, 0, 7.8, 112, 0, "under", 0.3, 11.6 },
	{ "Flesh", "pool", 7.0, 2.4, 1.1, 7.0, 224, -12, "under", 0.27, 12 },
	{ "Blister", "ball", 1.3, 0, 1.5, 0.8, 160, 0, "lit", 1, 0 },
	{ "Blister", "ball", 2.1, 0, 1.35, 0.9, 160, 0, "skin", 1, 0 },
	{ "Blister", "ball", 2.0, 0, 2.25, 4.1, 312, 0, "lit", 0.4, 9 },
	{ "Blister", "ball", 3.1, 0, 2.1, 4.2, 312, 0, "skin", 0.4, 9 },
	{ "Blister", "ball", 1.2, 0, 2.15, 3.9, 344, 0, "lit", 0.4, 9 },
}

--[[ Which lumps a vein runs over once they are whole, by row, and which way. The
     core is whole from the start and carries two, from under its blister. ]]
local VEINED: { [number]: { number } } = { [1] = { 40, 125 }, [3] = { 80 }, [4] = { 150 } }
-- How wide such a vein is at its foot, and at the end it runs out in.
local VEIN_WIDE, VEIN_THIN = 0.36, 0.14

--[[ The clump of stalks: where one stands, which way it bends, how wide its cap
     is, the two lengths of its stem as { long, thick, lean }, and when it is up,
     as above. ]]
local STALKS: { any } = {
	{
		out = 4.7,
		around = 268,
		turn = 310,
		cap = 0.75,
		low = { 2.5, 0.34, 6 },
		high = { 1.5, 0.24, 58 },
		first = 0.5,
		full = 8.5,
	},
	{
		out = 5.4,
		around = 254,
		turn = 210,
		cap = 0.58,
		low = { 1.7, 0.3, 14 },
		high = { 1.1, 0.2, 66 },
		first = 0.42,
		full = 9.5,
	},
	{
		out = 5.6,
		around = 280,
		turn = 40,
		cap = 0.46,
		low = { 1.2, 0.26, 20 },
		high = { 0.8, 0.18, 70 },
		first = 0.36,
		full = 10.5,
	},
}

--[[ The feelers, as { around, lead }: where round the rim each one crosses it and
     how far past it its bud goes. A big vein of the film ends at each. ]]
local FEELERS: { { number } } = { { 12, 2.3 }, { 84, 1.4 }, { 168, 2.1 }, { 219, 1.2 }, { 302, 2.5 } }

--[[ Nothing is moved for less than a step of its size, and no more on one sweep
     than takes about this many writes: two for a lump, five for a stalk. ]]
local STEP = 0.1
local CREEP = 9

-- ── building ────────────────────────────────────────────────────────────────

-- How thick a flat round part is, most of it out of sight.
local DISK = 0.2

local function wear(part: BasePart, look: Look)
	part.Color = look.color
	part.Material = look.material
	part.Reflectance = look.shine or 0
	part.Transparency = look.clear or 0
end

--[[ Puts one row's part where the row says, at `scale` of its full size. `spin`
     turns the whole arrangement and `side` mirrors it, so two pools in one
     corridor are not the same pool twice. A cylinder lies along its own X,
     which is therefore straight up out of the floor. ]]
local function place(part: BasePart, disc: BasePart, row: Row, spin: number, side: number, scale: number)
	local shape = row[2] :: string
	local long, wide, high = row[3] :: number, row[4] :: number, row[5] :: number
	local out, around, turn = row[6] :: number, row[7] :: number, row[8] :: number

	local up = disc.Size.X * 0.5
	local lift = 0
	local tilt = CFrame.Angles(math.rad(turn * side), 0, 0)
	if shape == "ball" then
		part.Size = Vector3.one * (long * scale)
		up += high * scale
	elseif shape == "disk" then
		-- Its top is what the row says, and it goes down into the disc or the floor.
		part.Size = Vector3.new(DISK, long, long)
		lift = high - DISK * 0.5
	else
		part.Size = Vector3.new(high * 2, long, wide) * scale
	end
	part.CFrame = disc.CFrame
		* CFrame.Angles(math.rad(around * side + spin), 0, 0)
		* CFrame.new(up, out, 0)
		* tilt
		* CFrame.new(lift, 0, 0)
end

local function lay(
	disc: BasePart,
	row: Row,
	looks: Looks,
	spin: number,
	side: number,
	scale: number?
): BasePart
	local shape = row[2] :: string
	local part = Instance.new("Part")
	part.Name = row[1] :: string
	if shape == "ball" then
		part.Shape = Enum.PartType.Ball
	elseif shape == "disk" then
		part.Shape = Enum.PartType.Cylinder
	else
		local dome = Instance.new("SpecialMesh")
		dome.MeshType = Enum.MeshType.Sphere
		dome.Parent = part
	end
	place(part, disc, row, spin, side, scale or 1)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Locked = disc.Locked
	part.CollisionGroup = disc.CollisionGroup
	wear(part, looks[row[9] :: string])
	part.Parent = disc
	return part
end

local function anySpin(): (number, number)
	return random:NextNumber(0, 360), if random:NextInteger(0, 1) == 0 then -1 else 1
end

local function ramp(...: { number }): NumberSequence
	local keys = {}
	for _, key in { ... } do
		table.insert(keys, NumberSequenceKeypoint.new(key[1], key[2]))
	end
	return NumberSequence.new(keys)
end

-- ── drawing on a disc ───────────────────────────────────────────────────────

-- A disc's drawing is this many pixels across, at any size the disc has.
local CANVAS = 640

type Sheet = {
	gui: SurfaceGui,
	-- A point of it, and what is drawn there: a round patch, and a line between two points.
	at: (degrees: number, out: number) -> Vector2,
	dot: (degrees: number, out: number, size: number, color: Color3, clear: number) -> (),
	line: (from: Vector2, to: Vector2, wide: number, color: Color3, clear: number) -> (),
}

--[[ Frames on the disc's own upper face: soft shades and thin lines that a part
     cannot be, for no part at all. They glow, since the sheet takes no light,
     and they widen as the disc does without being told. `out` and `size` are
     shares of the radius, and what is drawn stays inside the rim if the two
     together stay under 1. ]]
local function sheetOn(disc: BasePart, spin: number, side: number): Sheet
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Film"
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(CANVAS, CANVAS)
	gui.LightInfluence = 0
	-- It takes no click and no tap from whoever is shooting across it.
	gui.Active = false

	-- Each over the last, said outright: a client is not promised them in order.
	local layer = 0
	local function frame(where: Vector2, size: UDim2, color: Color3, clear: number): Frame
		layer += 1
		local made = Instance.new("Frame")
		made.ZIndex = layer
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(where.X, where.Y)
		made.Size = size
		made.BackgroundColor3 = color
		made.BackgroundTransparency = clear
		made.BorderSizePixel = 0
		made.Parent = gui
		return made
	end
	-- Seen from above, the disc's Y is up the page and its Z runs to the left.
	local function at(degrees: number, out: number): Vector2
		local spoke = CFrame.Angles(math.rad(degrees * side + spin), 0, 0) * Vector3.new(0, out * 0.5, 0)
		return Vector2.new(0.5 - spoke.Z, 0.5 - spoke.Y)
	end
	return {
		gui = gui,
		at = at,
		dot = function(degrees: number, out: number, size: number, color: Color3, clear: number)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = frame(at(degrees, out), UDim2.fromScale(size, size), color, clear)
		end,
		line = function(from: Vector2, to: Vector2, wide: number, color: Color3, clear: number)
			local along = to - from
			local size = UDim2.fromOffset(along.Magnitude * CANVAS + wide * 0.5, wide)
			frame((from + to) * 0.5, size, color, clear).Rotation = math.deg(math.atan2(along.Y, along.X))
		end,
	}
end

-- ── the three of them ───────────────────────────────────────────────────────

--[[ What is drawn on the acid: it is deepest in the middle and thins out to the
     bright rim in no even way, and it froths where it is eating the floor. ]]
local function drawAcid(disc: BasePart, spin: number, side: number)
	local sheet = sheetOn(disc, spin, side)
	for shade = 1, 12 do
		local size = random:NextNumber(0.24, 0.6)
		sheet.dot(shade * 150, random:NextNumber(0.1, 0.93 - size), size, ACID_DEEP, 0.8)
	end
	for fleck = 1, 18 do
		local size = random:NextNumber(0.02, 0.055)
		sheet.dot(fleck * 137, random:NextNumber(0.5, 0.98 - size), size, ACID_FROTH, 0.25)
	end
	sheet.gui.Parent = disc
end

--[[ The Spitter's acid. Call it before the disc goes into Workspace, so the pool
     arrives on every screen in one piece. ]]
function PuddleModel.acid(disc: BasePart)
	guarded("acid", function()
		wear(disc, ACID.film)
		disc.CastShadow = false
		local spin, side = anySpin()
		drawAcid(disc, spin, side)
		local vent: BasePart = disc
		for _, row in ACID_ROWS do
			local part = lay(disc, row, ACID, spin, side)
			if part.Name == "Vent" then
				vent = part
			end
		end

		--[[ Thin, and off the middle rather than off the whole disc: enough to be
		     seen moving from the far end of a corridor, too little to hide a
		     Common standing on the other side of it. ]]
		local fumes = Instance.new("ParticleEmitter")
		fumes.Name = "Fumes"
		fumes.Texture = SMOKE_TEXTURE
		fumes.Color = ColorSequence.new(rgb(196, 214, 118))
		fumes.Size = ramp({ 0, 1.2 }, { 1, 4.8 })
		fumes.Transparency = ramp({ 0, 1 }, { 0.2, 0.68 }, { 1, 1 })
		fumes.Lifetime = NumberRange.new(1.8, 2.8)
		fumes.Rate = 7
		fumes.Speed = NumberRange.new(1.4, 2.6)
		fumes.SpreadAngle = Vector2.new(22, 22)
		fumes.Rotation = NumberRange.new(0, 360)
		fumes.RotSpeed = NumberRange.new(-20, 20)
		fumes.LightEmission = 0.35
		fumes.LightInfluence = 0.4
		-- The vent's X is up, as the disc's is.
		fumes.EmissionDirection = Enum.NormalId.Right
		fumes.Parent = vent
	end)
end

-- The drum's shades, all of them the zone's own color, lighter and darker.
local function wasteLooks(color: Color3): Looks
	local black, white = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
	return {
		film = { color = color:Lerp(black, 0.22), material = M.Neon },
		thin = { color = color:Lerp(black, 0.56), material = M.Neon },
		goo = { color = color:Lerp(black, 0.74), material = M.Neon },
		dome = { color = color:Lerp(white, 0.25), material = M.SmoothPlastic, shine = 0.15, clear = 0.4 },
	}
end

--[[ The split drum's puddle. The service adds the mist and the leak, and lays the
     splashes round it with `splat`. ]]
function PuddleModel.waste(disc: BasePart, color: Color3)
	guarded("waste", function()
		local looks = wasteLooks(color)
		wear(disc, looks.film)
		local spin, side = anySpin()
		for _, row in WASTE_ROWS do
			lay(disc, row, looks, spin, side)
		end
	end)
end

--[[ One splash of it, on the floor at `at`. It was thrown from the middle, so the
     further it flew the less of it there is. ]]
function PuddleModel.splat(disc: BasePart, at: Vector3, across: number, color: Color3)
	guarded("splat", function()
		local flight = Vector3.new(at.X - disc.Position.X, 0, at.Z - disc.Position.Z)
		local flown = math.clamp((flight.Magnitude - disc.Size.Y * 0.5) / 9, 0, 1)
		local wide = across * (1 - 0.6 * flown) * random:NextNumber(0.55, 0.85)
		local part = lay(disc, { "Splat", "disk", wide, 0, 0, 0, 0, 0, "film" }, wasteLooks(color), 0, 1)
		part.CFrame = CFrame.new(at) * disc.CFrame.Rotation
	end)
end

--[[ The last seconds of one, `left` running from 1 to 0. All of it together: the
     splats used to stay as bright as ever round a puddle that had gone. ]]
function PuddleModel.dry(disc: BasePart, left: number)
	guarded("drying puddle", function()
		disc.Transparency = 1 - left
		for _, child in disc:GetChildren() do
			if child:IsA("BasePart") then
				child.Transparency = 1 - left
			end
		end
	end)
end

export type Growth = {
	disc: BasePart,
	looks: Looks,
	lines: Lines,
	spin: number,
	side: number,
	-- The radius it took root at, and its feelers' buds.
	seed: number,
	buds: { BasePart },
	-- By row, the heap's and then the stalks': how much of its size a thing has, and itself.
	swollen: { [number]: number },
	lumps: { [number]: BasePart },
	stalks: { [number]: { cap: BasePart, elbow: Attachment, foot: Attachment } },
	turn: number,
}

-- The way that many degrees round this colony, as a turn about its middle.
local function turned(growth: Growth, degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees * growth.side + growth.spin), 0, 0)
end

-- A place in some part's own space whose X looks along `way`: what a beam curves by.
local function facing(at: Vector3, way: Vector3): CFrame
	local x = way.Unit
	local aside = if math.abs(x.Z) < 0.9 then Vector3.zAxis else Vector3.xAxis
	return CFrame.fromMatrix(at, x, aside:Cross(x).Unit)
end

local function pin(on: BasePart, at: CFrame): Attachment
	local made = Instance.new("Attachment")
	made.CFrame = at
	made.Parent = on
	return made
end

--[[ One length of vein or stem, `long` studs of it, bending from the way the first
     pin faces to the way the second does. A beam that turns to whoever looks is
     round from everywhere, for no part at all. ]]
local function strand(
	from: Attachment,
	to: Attachment,
	long: number,
	wide: number,
	thin: number,
	color: Color3
)
	local beam = Instance.new("Beam")
	beam.Name = "Strand"
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.CurveSize0 = long / 3
	beam.CurveSize1 = long / 3
	beam.Segments = 3
	beam.Width0 = wide
	beam.Width1 = thin
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(0)
	beam.LightEmission = 0.2
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Parent = from.Parent
end

--[[ A run of them through these points of `on`, bending smoothly at each and
     getting thinner all the way. ]]
local function run(on: BasePart, points: { Vector3 }, wide: number, thin: number, color: Color3)
	local from: Attachment? = nil
	for index, at in points do
		local to = pin(on, facing(at, (points[index + 1] or at) - (points[index - 1] or at)))
		if from then
			local less = (wide - thin) / (#points - 1)
			local here = wide - less * (index - 2)
			strand(from, to, (at - points[index - 1]).Magnitude, here, here - less, color)
		end
		from = to
	end
end

--[[ What is drawn on a colony's disc: patches of wet, and a big vein for each
     feeler that wanders out to the rim with branches leaving it. ]]
local function drawGrowth(growth: Growth)
	local sheet = sheetOn(growth.disc, growth.spin, growth.side)
	-- They reach the rim here and there and stop short of it in between.
	for patch = 0, 8 do
		local size = random:NextNumber(0.3, 0.5)
		sheet.dot(patch * 40 + random:NextNumber(-9, 9), 0.99 - 0.99 - size, size, growth.lines.wet, 0.58)
	end
	for _, feeler in FEELERS do
		local from, drift = sheet.at(feeler[1], 0.2), 0
		for step = 1, 6 do
			local out = 0.2 + 0.76 * step / 6
			drift = if step == 6 then 0 else math.clamp(drift + random:NextNumber(-8, 8), -9, 9)
			local bend = feeler[1] + drift
			local to = sheet.at(bend, out)
			sheet.line(from, to, 10 - step, growth.lines.vein, 0.05)
			if step == 2 or step == 4 then
				local slant = random:NextNumber(11, 17) * (if step == 2 then 1 else -1)
				local fork = sheet.at(bend + slant, out + 0.14)
				sheet.line(to, fork, 4, growth.lines.vein, 0.15)
				sheet.line(fork, sheet.at(bend + slant * 1.2, out + 0.29), 3, growth.lines.vein, 0.25)
			end
			from = to
		end
	end
	sheet.gui.Parent = growth.disc
end

--[[ A vein over a lump that is whole, from its foot across the top and down the
     other side. The joints stand off it by as much as a straight length between
     two of them would cut into it. ]]
local function cross(growth: Growth, lump: BasePart, degrees: number)
	local JOINTS = 4
	local lean = 172 / JOINTS
	local frame = growth.disc.CFrame:ToObjectSpace(lump.CFrame)
	local half = lump.Size * (0.5 / math.cos(math.rad(lean * 0.5))) + Vector3.one * 0.03
	local points = {}
	for joint = 0, JOINTS do
		local way = CFrame.Angles(math.rad(degrees), 0, 0)
			* CFrame.Angles(0, 0, math.rad(joint * lean - 86))
			* CFrame.Angles(0, math.rad(random:NextNumber(-15, 15)), 0)
			* Vector3.xAxis
		table.insert(points, frame * (way * half))
	end
	run(growth.disc, points, VEIN_WIDE, VEIN_THIN, growth.lines.vein)
end

--[[ The Bacteria Monster's growth, at the size its disc has now. `grow` is what
     keeps it in step afterwards. `black` when his own body is. ]]
function PuddleModel.growth(disc: BasePart, black: boolean?): Growth
	local spin, side = anySpin()
	local looks = if black then BLACK else GROWTH
	local lines = if black then BLACK_LINES else GROWTH_LINES
	local growth: Growth = {
		disc = disc,
		looks = looks,
		lines = lines,
		spin = spin,
		side = side,
		seed = disc.Size.Y * 0.5,
		buds = {},
		swollen = {},
		lumps = {},
		stalks = {},
		turn = 0,
	}
	guarded("growth", function()
		wear(disc, looks.film)
		disc.CastShadow = false
		drawGrowth(growth)
		for index, row in FEELERS do
			--[[ A feeler is one stiff thing that rides on its bud, from inside the rim
			     to the bud's own middle: moving the bud out moves all of it. The
			     bud's Y points outward, so back along it is towards the colony. ]]
			local bud = lay(disc, { "Bud", "ball", 0.3, 0, 0, 1, 0, 0, "lit" }, looks, spin, side)
			local lead, sway = row[2], if index % 2 == 0 then 1 else -1
			local root = Vector3.new(0.12, -1.2 * lead, 0)
			local bend = Vector3.new(0.12, -0.5 * lead, 0.42 * sway)
			run(bud, { root, bend, Vector3.new(0.12, 0, 0) }, 0.12 + 0.06 * lead, 0.13, lines.vein)
			if lead > 2.2 then
				run(bud, { root, Vector3.new(0.12, -0.35 * lead, -0.6 * sway) }, 0.2, 0.05, lines.vein)
			end
			growth.buds[index] = bud
		end
	end)
	PuddleModel.grow(growth, growth.seed)

	guarded("growth's spores", function()
		local spores = Instance.new("ParticleEmitter")
		spores.Name = "Spores"
		spores.Texture = SPARK_TEXTURE
		spores.Color = ColorSequence.new(rgb(206, 214, 150))
		spores.Size = ramp({ 0, 0.1 }, { 0.3, 0.26 }, { 1, 0.05 })
		spores.Transparency = ramp({ 0, 1 }, { 0.2, 0.25 }, { 1, 1 })
		spores.Lifetime = NumberRange.new(2.4, 4)
		spores.Rate = 3
		spores.Speed = NumberRange.new(0.5, 1.4)
		spores.SpreadAngle = Vector2.new(35, 35)
		spores.LightEmission = 0.5
		spores.LightInfluence = 0.5
		spores.EmissionDirection = Enum.NormalId.Right
		spores.Parent = disc
	end)
	return growth
end

-- One lump or blister of the heap, at this share of its size.
local function swell(growth: Growth, index: number, share: number)
	local row = table.clone(HEAP_ROWS[index])
	-- Pushed outward by what swells behind it, though not from the very middle.
	row[6] = (row[6] :: number) * (0.4 + 0.6 * share)
	local lump = growth.lumps[index]
	if lump then
		place(lump, growth.disc, row, growth.spin, growth.side, share)
	else
		lump = lay(growth.disc, row, growth.looks, growth.spin, growth.side, share)
		growth.lumps[index] = lump
	end
	for _, degrees in if share == 1 then VEINED[index] or {} else {} do
		cross(growth, lump, degrees)
	end
end

-- One stalk of the clump, at this share of its height.
local function rise(growth: Growth, index: number, share: number)
	local row = STALKS[index]
	local disc = growth.disc
	local bends = turned(growth, row.turn)
	local function along(bone: { number }): Vector3
		return bends * CFrame.Angles(0, 0, math.rad(bone[3])) * Vector3.new(bone[1] * share, 0, 0)
	end
	local low, high = along(row.low), along(row.high)
	local foot = turned(growth, row.around)
		* Vector3.new(disc.Size.X * 0.5 - 0.1, row.out * (0.4 + 0.6 * share), 0)
	local elbow = facing(foot + low, low.Unit + high.Unit)
	local stalk = growth.stalks[index]
	if not stalk then
		stalk = {
			cap = lay(disc, { "Cap", "ball", row.cap, 0, 0, 0, 0, 0, "lit" }, growth.looks, 0, 1),
			elbow = pin(disc, elbow),
			foot = pin(disc, facing(foot, low)),
		}
		growth.stalks[index] = stalk
		strand(stalk.foot, stalk.elbow, low.Magnitude, row.low[2], row.high[2], growth.lines.stem)
		strand(
			stalk.elbow,
			pin(stalk.cap, CFrame.identity),
			high.Magnitude,
			row.high[2],
			row.high[2] * 0.8,
			growth.lines.stem
		)
	end
	stalk.foot.CFrame = facing(foot, low)
	stalk.elbow.CFrame = elbow
	stalk.cap.Size = Vector3.one * (row.cap * share)
	stalk.cap.CFrame = disc.CFrame * facing(foot + low + high, high)
end

--[[ One step of growing, on the service's own sweep and with the radius it has
     just measured by. The feelers keep their lead on the rim, and the next few
     things due to swell do it by a step. Nothing that is whole is touched again,
     so a colony that has stopped spreading costs nothing to keep. ]]
function PuddleModel.grow(growth: Growth, radius: number)
	guarded("growth", function()
		for index, row in FEELERS do
			growth.buds[index].CFrame = growth.disc.CFrame
				* turned(growth, row[1])
				* CFrame.new(
					growth.disc.Size.X * 0.5 - 0.05,
					radius + row[2] * (0.25 + 0.75 * radius / GROWN),
					0
				)
		end

		local things, moved = #HEAP_ROWS + #STALKS, 0
		for _ = 1, things do
			growth.turn = growth.turn % things + 1
			local index = growth.turn
			local stalk = STALKS[index - #HEAP_ROWS]
			local first = if stalk then stalk.first else HEAP_ROWS[index][10] :: number
			local full = if stalk then stalk.full else HEAP_ROWS[index][11] :: number
			local share = if radius >= full
				then 1
				else first + (1 - first) * (radius - growth.seed) / (full - growth.seed)
			local was = growth.swollen[index]
			if was and (share - was < STEP and share < 1 or was == 1) then
				continue
			end
			growth.swollen[index] = share
			if stalk then
				rise(growth, index - #HEAP_ROWS, share)
			else
				swell(growth, index, share)
			end
			-- What comes up as it takes root comes up together.
			moved += if not was then 0 elseif stalk then 5 else 2
			if moved >= CREEP then
				break
			end
		end
	end)
end

return PuddleModel
