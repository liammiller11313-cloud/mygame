--!nonstrict
--[[
	VoltShop — what stands in the loot room of Zombieville: the stock room of VOLT, a shop for electrical
	supplies (Level/LootRoomDressing, PuzzleConfig's `dress`), and the shutters before its other doors
	(Level/ShutRoom).

	`Catalog` says what there is and how much room each thing takes, `build` makes one of them. Where they go
	is not decided here, because nobody knows beforehand what the room is like.

	── AS PLAIN AS THE MAP ─────────────────────────────────────────────────────
	Zombieville is built like a place of 2012: smooth blocks, each in one flat color, and hardly a word. So is
	all of this. A crate is a brown block, a shelf is boards with colored boxes on them. No grain, no rust, no
	small print, and the author's walls keep their own color. The only words are VOLT on its board, with the bolt
	in it, and CLOSED, NO POWER on the shutters.

	── THE FRAME OF A THING ────────────────────────────────────────────────────
	On the floor at the wall it stands against: Y up, +Z out of the wall into the room, X to the right for
	whoever looks at it. What hangs on a wall has its frame on the wall, in its own middle. What hangs from the
	ceiling has it on the ceiling.

	── WHAT OF IT ONE CAN BUMP INTO ────────────────────────────────────────────
	Only the big things, each with one plain box called Wall that nobody sees. That name is what every search
	for floor in this game turns down (MapConfig.NeverStandOn). The box of a high thing goes up to the ceiling,
	so nobody stands on top of it out of the horde's reach, and that of a low one is SCREEN high at least: the
	horde asks from three studs up whether it can walk straight at somebody (InfectedBrain._travelTo).
	Everything else cannot be touched, stood on or hit.

	── WHAT GLOWS ──────────────────────────────────────────────────────────────
	Everything comes dead. `lamps`, `signals` and `coil` of what `build` answers are what the current reaches
	when it is back.

	Everything anchored, nothing runs at require time, nothing is parented.
]]

local VoltShop = {}

-- What a low solid thing is at least high, in studs (Assets/GunBenchModel has the same for its bench).
local SCREEN = 3.7

-- The colors everybody built with then.
local BLACK = Color3.fromRGB(27, 42, 53)
local WHITE = Color3.fromRGB(242, 243, 243)
local GREY, DARK = Color3.fromRGB(163, 162, 165), Color3.fromRGB(99, 95, 98)
local YELLOW = Color3.fromRGB(245, 205, 48)
local RED = Color3.fromRGB(196, 40, 28)
local BLUE = Color3.fromRGB(13, 105, 172)
local GREEN = Color3.fromRGB(40, 127, 71)
local ORANGE = Color3.fromRGB(218, 133, 65)
local BROWN, WOOD = Color3.fromRGB(105, 64, 40), Color3.fromRGB(160, 95, 53)
local CARDBOARD = Color3.fromRGB(215, 197, 154)

local TUBE_ON, TUBE_OFF = Color3.fromRGB(255, 252, 232), Color3.fromRGB(150, 152, 152)
VoltShop.LampColor = Color3.fromRGB(254, 247, 212)
VoltShop.CoilColor = Color3.fromRGB(150, 140, 255)

local FRONT = Enum.NormalId.Back
local BOLD = Enum.Font.ArialBold

export type Lamp = { parts: { BasePart }, light: Light?, on: Color3, off: Color3 }
export type Coil = { light: Light, host: BasePart, points: { Attachment }, beams: { Beam }, reach: Vector3 }
export type Thing = {
	model: Model,
	count: number,
	lamps: { Lamp },
	signals: { Lamp },
	coil: Coil?,
}

-- ── parts ───────────────────────────────────────────────────────────────────

type Kit = {
	thing: Thing,
	frame: CFrame,
	dice: Random,
}

local function part(kit: Kit, name: string, size: Vector3, at: CFrame | Vector3, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = kit.frame * (if typeof(at) == "CFrame" then at else CFrame.new(at))
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	made.Parent = kit.thing.model
	kit.thing.count += 1
	return made
end

local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0)
local ALONG_Y = CFrame.Angles(0, 0, math.pi / 2)

--[[ A cylinder `long` studs along X, turned by `at`. ]]
local function round(kit: Kit, name: string, long: number, wide: number, at: CFrame, color: Color3): Part
	local made = part(kit, name, Vector3.new(long, wide, wide), at, color)
	made.Shape = Enum.PartType.Cylinder
	return made
end

--[[ What one bumps into: from the floor up to `high`, over the whole width and depth of a thing. ]]
local function body(kit: Kit, wide: number, high: number, deep: number)
	local made = part(kit, "Wall", Vector3.new(wide, high, deep), Vector3.new(0, high / 2, deep / 2), GREY)
	made.Transparency = 1
	made.CanCollide = true
	made.CanQuery = true
	kit.thing.model.PrimaryPart = made
end

-- A lamp that is out until the current comes.
local function glow(made: BasePart, color: Color3, into: { Lamp })
	local off = color:Lerp(Color3.new(0.12, 0.12, 0.12), 0.72)
	made.Color = off
	table.insert(into, { parts = { made }, light = nil, on = color, off = off })
end

-- ── words ───────────────────────────────────────────────────────────────────

local function sheet(on: BasePart, face: Enum.NormalId, points: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = points
	gui.MaxDistance = 90
	gui.Active = false
	gui.ClipsDescendants = true
	gui.Parent = on
	return gui
end

--[[ Both by their middle, in shares of the face. ]]
local function rect(on: SurfaceGui, x: number, y: number, w: number, h: number, color: Color3)
	local made = Instance.new("Frame")
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromScale(x, y)
	made.Size = UDim2.fromScale(w, h)
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	made.Parent = on
end

local function words(on: SurfaceGui, text: string, x: number, y: number, w: number, h: number, color: Color3)
	local made = Instance.new("TextLabel")
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromScale(x, y)
	made.Size = UDim2.fromScale(w, h)
	made.BackgroundTransparency = 1
	made.Font = BOLD
	made.Text = text
	made.TextColor3 = color
	made.TextScaled = true
	made.Parent = on
end

-- The bolt in the shop's name, corner by corner, in a square of one by one.
local BOLT = table.freeze({
	Vector2.new(0.42, 0),
	Vector2.new(0.86, 0),
	Vector2.new(0.62, 0.38),
	Vector2.new(0.9, 0.38),
	Vector2.new(0.26, 1),
	Vector2.new(0.44, 0.55),
	Vector2.new(0.14, 0.55),
})

--[[ Laid out of thin bars, because a drawing has no other way to a shape with corners like these. ]]
local function bolt(on: SurfaceGui, x: number, y: number, w: number, h: number, color: Color3, bars: number)
	for bar = 1, bars do
		local level = (bar - 0.5) / bars
		local from, to = math.huge, -math.huge
		for index, a in BOLT do
			local b = BOLT[index % #BOLT + 1]
			if (a.Y > level) ~= (b.Y > level) then
				local cut = a.X + (b.X - a.X) * (level - a.Y) / (b.Y - a.Y)
				from, to = math.min(from, cut), math.max(to, cut)
			end
		end
		rect(
			on,
			x + ((from + to) / 2 - 0.5) * w,
			y + (level - 0.5) * h,
			(to - from) * w,
			1.5 * h / bars,
			color
		)
	end
end

-- ── the big things ──────────────────────────────────────────────────────────

local BOARDS = { 0.4, 2.3, 4.1, 5.85 }
-- What the boxes on them are painted. Most of them are cardboard.
local BOXES = { CARDBOARD, BLUE, CARDBOARD, RED, CARDBOARD, GREEN, YELLOW, CARDBOARD, GREY }

--[[ Boards between two sides, and on them boxes. `turn` begins the row of colors elsewhere, so that no two that
     stand side by side are alike. ]]
local function shelf(kit: Kit, size: any, turn: number)
	local wide, deep, high = size.wide, size.deep, size.high
	for _, side in { -1, 1 } do
		part(
			kit,
			"Side",
			Vector3.new(0.2, high, deep),
			Vector3.new(side * (wide / 2 - 0.1), high / 2, deep / 2),
			DARK
		)
	end
	local inside = wide - 0.4
	local color = turn * 4
	for _, y in BOARDS do
		if y + 1 >= high then
			break
		end
		part(kit, "Board", Vector3.new(inside, 0.2, deep), Vector3.new(0, y, deep / 2), DARK)
		local x = 0.2 - inside / 2
		for _ = 1, 3 do
			local long = 0.9 + 0.3 * kit.dice:NextInteger(0, 3)
			if x + long > inside / 2 - 0.1 then
				break
			end
			local tall = math.min(0.7 + 0.2 * kit.dice:NextInteger(0, 3), high - y - 0.3)
			color += 1
			part(
				kit,
				"Box",
				Vector3.new(long, tall, deep - 0.4),
				Vector3.new(x + long / 2, y + 0.1 + tall / 2, deep / 2),
				BOXES[color % #BOXES + 1]
			)
			x += long + 0.2
		end
	end
	body(kit, wide, size.solid, deep)
end

--[[ The switch cabinet: what the five generators feed. Its three lamps come on first. ]]
local function cabinet(kit: Kit, size: any)
	local wide, deep, high = size.wide, size.deep, size.high
	part(
		kit,
		"Cabinet",
		Vector3.new(wide, high, deep - 0.15),
		Vector3.new(0, high / 2, (deep - 0.15) / 2),
		GREY
	)
	part(kit, "Door", Vector3.new(wide - 0.6, high - 0.8, 0.15), Vector3.new(0, high / 2, deep - 0.075), DARK)
	for index, color in
		{ Color3.fromRGB(96, 255, 120), Color3.fromRGB(255, 184, 60), Color3.fromRGB(96, 255, 120) }
	do
		local at = CFrame.new((index - 2) * wide * 0.24, high * 0.74, deep + 0.03) * ALONG_Z
		glow(round(kit, "Signal", 0.12, 0.44, at, color), color, kit.thing.signals)
	end
	part(kit, "Lever", Vector3.new(0.3, 1.3, 0.2), Vector3.new(wide * 0.22, high * 0.48, deep + 0.03), RED)
	body(kit, wide, size.solid, deep)
end

local function bench(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	part(kit, "Bench Top", Vector3.new(wide, 0.3, deep), Vector3.new(0, 2.9, deep / 2), WOOD)
	for _, side in { -1, 1 } do
		part(
			kit,
			"Leg",
			Vector3.new(0.3, 2.75, deep - 0.3),
			Vector3.new(side * (wide / 2 - 0.4), 1.375, deep / 2),
			BROWN
		)
	end
	part(kit, "Board", Vector3.new(wide - 1.1, 0.2, deep - 0.4), Vector3.new(0, 0.7, deep / 2), BROWN)
	-- A toolbox and two boxes on it, and one under it.
	part(kit, "Toolbox", Vector3.new(1.6, 0.8, 0.9), Vector3.new(wide * 0.26, 3.45, deep / 2), RED)
	part(kit, "Handle", Vector3.new(0.8, 0.2, 0.2), Vector3.new(wide * 0.26, 3.95, deep / 2), BLACK)
	part(kit, "Box", Vector3.new(1.2, 0.9, 1), Vector3.new(-wide * 0.3, 3.5, deep / 2), CARDBOARD)
	part(kit, "Box", Vector3.new(1.7, 1.2, deep - 0.8), Vector3.new(-wide * 0.16, 1.4, deep / 2), BLUE)
	body(kit, wide, SCREEN, deep)
end

-- A big wooden drum of cable, on its rim.
local function drum(kit: Kit, size: any)
	local across, deep = size.wide - 0.1, size.deep
	for _, z in { 0.15, deep - 0.15 } do
		round(kit, "Drum", 0.3, across, CFrame.new(0, across / 2, z) * ALONG_Z, WOOD)
	end
	round(kit, "Cable", deep - 0.6, across * 0.72, CFrame.new(0, across / 2, deep / 2) * ALONG_Z, BLACK)
	round(kit, "Hub", 0.1, across * 0.26, CFrame.new(0, across / 2, deep + 0.03) * ALONG_Z, BROWN)
	body(kit, size.wide, size.solid, deep)
end

-- Two crates one on the other, and a box beside them.
local function crates(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	local big = math.min(wide * 0.58, 2.3)
	local x = big / 2 - wide / 2
	part(kit, "Crate", Vector3.new(big, 2, deep - 0.1), Vector3.new(x, 1, deep / 2), WOOD)
	part(kit, "Crate", Vector3.new(big - 0.4, 1.6, deep - 0.5), Vector3.new(x, 2.8, deep / 2), BROWN)
	part(
		kit,
		"Box",
		Vector3.new(wide - big - 0.2, 1.3, deep - 0.5),
		Vector3.new(big / 2 + 0.1, 0.65, deep / 2),
		CARDBOARD
	)
	body(kit, wide, SCREEN, deep)
end

--[[ Where one paid: black with a yellow stripe, and a till on it. ]]
local function counter(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	part(kit, "Counter", Vector3.new(wide - 0.4, 2.8, deep - 0.4), Vector3.new(0, 1.4, deep / 2), BLACK)
	part(kit, "Stripe", Vector3.new(wide - 0.4, 0.5, 0.1), Vector3.new(0, 1.7, deep - 0.16), YELLOW)
	part(kit, "Counter Top", Vector3.new(wide, 0.3, deep), Vector3.new(0, 2.95, deep / 2), WOOD)
	local x = wide * 0.24
	part(kit, "Till", Vector3.new(1.5, 0.6, 1.1), Vector3.new(x, 3.4, deep / 2), DARK)
	part(kit, "Till", Vector3.new(1.3, 0.7, 0.3), Vector3.new(x, 4.05, deep / 2 - 0.3), GREY)
	body(kit, wide, SCREEN, deep)
end

--[[ The coil: the sign of what lies here. Its spark stands between the ring on top and a rod beside it. ]]
local function teslaCoil(kit: Kit, size: any)
	local wide, high = size.wide, size.high
	local z = wide / 2
	-- Everything on the base goes by how wide that is.
	local by = wide / 2.5
	local x = -0.25 * by
	part(kit, "Coil Base", Vector3.new(wide, 1.3, wide), Vector3.new(0, 0.65, z), DARK)
	part(kit, "Stripe", Vector3.new(wide + 0.06, 0.4, wide + 0.06), Vector3.new(0, 0.65, z), YELLOW)
	local top = high - 0.5
	round(kit, "Winding", 0.6, 1.8 * by, CFrame.new(x, 1.6, z) * ALONG_Y, ORANGE)
	round(kit, "Winding", top - 1.3, 0.72, CFrame.new(x, (top + 1.3) / 2, z) * ALONG_Y, ORANGE)
	local ring = part(kit, "Ring", Vector3.new(1.9 * by, 0.62, 1.9 * by), Vector3.new(x, top + 0.15, z), GREY)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = ring
	local rod = wide / 2 - 0.2
	local tip = top - 0.75
	round(kit, "Rod", tip - 1.3, 0.16, CFrame.new(rod, (tip + 1.3) / 2, z + 0.5 * by) * ALONG_Y, GREY)
	local ball = part(kit, "Rod", Vector3.one * 0.36, Vector3.new(rod, tip, z + 0.5 * by), GREY)
	ball.Shape = Enum.PartType.Ball

	-- Two sparks of three straight pieces: one to the rod, one that ends in the air.
	local points: { Attachment } = {}
	local beams: { Beam } = {}
	local from = Vector3.new(0.75 * by, -0.05, 0.4 * by)
	local to = Vector3.new(rod - x, tip - top - 0.15, 0.5 * by)
	local function point(at: Vector3): Attachment
		local made = Instance.new("Attachment")
		made.Name = "Spark"
		made.Position = at
		made.Parent = ring
		return made
	end
	for index = 1, 2 do
		local ends = if index == 1 then to else Vector3.new(-1.5, 0.75, 0.7) * by
		local start = if index == 1 then from else Vector3.new(-0.7, 0.1, 0.4) * by
		local last = point(start)
		for step = 1, 3 do
			local next_ = point(start:Lerp(ends, step / 3))
			if step < 3 or index == 2 then
				table.insert(points, next_)
			end
			local beam = Instance.new("Beam")
			beam.Name = "Spark"
			beam.Attachment0, beam.Attachment1 = last, next_
			beam.Width0 = 0.13 - step * 0.02
			beam.Width1 = 0.11 - step * 0.02
			beam.Segments = 1
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Color = ColorSequence.new(Color3.fromRGB(206, 200, 255))
			beam.Transparency = NumberSequence.new(0.1)
			beam.Enabled = false
			beam.Parent = ring
			table.insert(beams, beam)
			last = next_
		end
	end
	--[[ Down, and not round it: a lamp in Roblox ends at its Range as if it were cut off, and on the ceiling and
	     the wall one would see where. A cone gives out softly before that (Assets/GunBenchModel). ]]
	local light = Instance.new("SpotLight")
	light.Name = "Light"
	light.Color = VoltShop.CoilColor
	light.Face = Enum.NormalId.Bottom
	light.Angle = 116
	light.Range = 17
	light.Brightness = 0.9
	light.Shadows = false
	light.Enabled = false
	light.Parent = ring
	kit.thing.coil =
		{ light = light, host = ring, points = points, beams = beams, reach = Vector3.one * 0.22 }
	body(kit, wide, size.solid, wide)
end

-- ── on the walls and over head ──────────────────────────────────────────────

-- VOLT as it stands over the street door: black letters, and the yellow bolt between the O and the L.
local function shopSign(kit: Kit, size: any)
	local wide, high, deep = size.wide, size.high, size.deep
	part(kit, "Frame", Vector3.new(wide, high, deep * 0.6), Vector3.new(0, 0, deep * 0.3), BLACK)
	local board =
		part(kit, "Shop Sign", Vector3.new(wide - 0.4, high - 0.4, deep), Vector3.new(0, 0, deep / 2), WHITE)
	local on = sheet(board, FRONT, 26)
	words(on, "VO", 0.235, 0.5, 0.42, 0.94, BLACK)
	words(on, "LT", 0.785, 0.5, 0.42, 0.94, BLACK)
	bolt(on, 0.525, 0.5, 0.21, 0.94, BLACK, 24)
	bolt(on, 0.525, 0.5, 0.165, 0.8, YELLOW, 24)
end

local function lit(kit: Kit, holder: BasePart, glass: BasePart, under: Vector3)
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Color = VoltShop.LampColor
	light.Range = 20
	light.Brightness = 0.5
	light.Shadows = false
	light.Enabled = false
	local at = Instance.new("Attachment")
	at.Name = "Under"
	at.Position = under
	at.Parent = holder
	light.Parent = at
	table.insert(kit.thing.lamps, { parts = { glass }, light = light, on = TUBE_ON, off = TUBE_OFF })
	kit.thing.model.PrimaryPart = holder
end

--[[ One long lamp in a tray, on two rods where the ceiling is high. `drop` is how far down the tray hangs. ]]
local function tube(kit: Kit, size: any)
	local long, drop = size.wide, size.drop
	if drop > 0.25 then
		for _, side in { -1, 1 } do
			part(
				kit,
				"Rod",
				Vector3.new(0.12, drop, 0.12),
				Vector3.new(side * long * 0.36, -drop / 2, 0),
				DARK
			)
		end
	end
	local tray = part(kit, "Lamp", Vector3.new(long, 0.2, 0.86), Vector3.new(0, -drop - 0.1, 0), GREY)
	local glass =
		part(kit, "Tube", Vector3.new(long - 0.4, 0.2, 0.5), Vector3.new(0, -drop - 0.3, 0), TUBE_OFF)
	lit(kit, tray, glass, Vector3.new(0, -0.7, 0))
end

-- And for a room without a ceiling: one on the wall.
local function wallLamp(kit: Kit, _size: any)
	local holder = part(kit, "Lamp", Vector3.new(0.9, 0.9, 0.3), Vector3.new(0, 0, 0.15), DARK)
	local glass = part(kit, "Tube", Vector3.new(0.6, 0.6, 0.5), Vector3.new(0, 0, 0.55), TUBE_OFF)
	lit(kit, holder, glass, Vector3.new(0, 0, 1.35))
end

-- ── the list ────────────────────────────────────────────────────────────────

--[[ What there is, how wide, how deep and how high, biggest first. `solid` is how high the box is one bumps
     into: "ceiling" for all the way up. ]]
VoltShop.Catalog = table.freeze({
	Shelf = {
		make = shelf,
		sizes = {
			{ wide = 5.6, deep = 1.65, high = 7.4, solid = "ceiling" },
			{ wide = 5.2, deep = 1.2, high = 7.4, solid = "ceiling" },
			{ wide = 5.2, deep = 1.2, high = 6.4, solid = "ceiling" },
		},
	},
	Cabinet = {
		make = cabinet,
		sizes = {
			{ wide = 3.1, deep = 1.3, high = 7, solid = "ceiling" },
			{ wide = 2.8, deep = 1.1, high = 6.2, solid = "ceiling" },
		},
	},
	Bench = {
		make = bench,
		sizes = {
			{ wide = 6.4, deep = 2.2, high = 4.1, solid = SCREEN },
			{ wide = 5.6, deep = 1.7, high = 4.1, solid = SCREEN },
		},
	},
	Drum = {
		make = drum,
		sizes = {
			{ wide = 3.9, deep = 2.1, high = 3.9, solid = 3.9 },
			{ wide = 3.8, deep = 1.4, high = 3.8, solid = 3.8 },
		},
	},
	Crates = {
		make = crates,
		sizes = {
			{ wide = 4.2, deep = 2.4, high = 3.6, solid = SCREEN },
			{ wide = 3.6, deep = 1.5, high = 3.6, solid = SCREEN },
		},
	},
	Counter = {
		make = counter,
		sizes = {
			{ wide = 7.4, deep = 2, high = 4.4, solid = SCREEN },
			{ wide = 5.6, deep = 1.8, high = 4.4, solid = SCREEN },
		},
	},
	Coil = {
		make = teslaCoil,
		sizes = {
			{ wide = 2.5, deep = 2.5, high = 7, solid = "ceiling" },
			{ wide = 2.1, deep = 2.1, high = 6.2, solid = "ceiling" },
			{ wide = 1.5, deep = 1.5, high = 6.2, solid = "ceiling" },
		},
	},
	ShopSign = {
		make = shopSign,
		sizes = {
			{ wide = 9, high = 3, deep = 0.3 },
			{ wide = 6.6, high = 2.2, deep = 0.26 },
			{ wide = 4.8, high = 1.6, deep = 0.22 },
		},
	},
	Tube = {
		make = tube,
		sizes = { { wide = 4.6, high = 0.6, deep = 0.94 } },
	},
	WallLamp = {
		make = wallLamp,
		sizes = { { wide = 0.9, high = 0.9, deep = 0.9 } },
	},
})

-- What the Output calls them.
VoltShop.Names = table.freeze({
	Shelf = { "shelf", "shelves" },
	Cabinet = { "switch cabinet", "switch cabinets" },
	Bench = { "workbench", "workbenches" },
	Drum = { "cable drum", "cable drums" },
	Crates = { "stack of crates", "stacks of crates" },
	Counter = { "counter", "counters" },
	Coil = { "Tesla coil", "Tesla coils" },
	ShopSign = { "shop sign", "shop signs" },
})

--[[ One thing of the catalog, `size` being one of its sizes with what the caller knows better, at `frame`. ]]
function VoltShop.build(kind: string, size: any, frame: CFrame, dice: Random, turn: number?): Thing
	local model = Instance.new("Model")
	model.Name = "Volt " .. kind
	local thing: Thing = { model = model, count = 0, lamps = {}, signals = {}, coil = nil }
	local kit: Kit = { thing = thing, frame = frame, dice = dice }
	VoltShop.Catalog[kind].make(kit, size, turn or 1)
	return thing
end

--[[ A roll-down shutter in a doorway, shut. `frame` is on its floor in the middle: X along it, Z out of the house.
     `slab` is what one bumps into, `bar` the edge under it: both go up when it opens. The box it rolls into hangs
     over the doorway on the street's side, and stays with its two rails. ]]
function VoltShop.shutter(frame: CFrame, wide: number, high: number, thick: number): any
	local thing: Thing = { model = Instance.new("Model"), count = 0, lamps = {}, signals = {}, coil = nil }
	thing.model.Name = "Volt Shutter"
	local kit: Kit = { thing = thing, frame = frame, dice = Random.new(1) }
	local slab = part(kit, "Wall", Vector3.new(wide, high, 0.3), Vector3.new(0, high / 2, 0), GREY)
	slab.CanCollide = true
	slab.CanQuery = true
	-- It keeps the day out, or the shop would not be dark behind it.
	slab.CastShadow = true
	thing.model.PrimaryPart = slab
	for _, face in { FRONT, Enum.NormalId.Front } do
		local on = sheet(slab, face, 16)
		-- A line between two slats, one to a stud.
		local slats = math.max(math.floor(high), 2)
		for line = 1, slats - 1 do
			rect(on, 0.5, line / slats, 1, 0.1 / high, DARK)
		end
		if face == FRONT then
			local much = math.min(1, 7 / wide)
			rect(on, 0.5, 0.42, 0.8 * much, 0.3, BLACK)
			words(on, "CLOSED", 0.5, 0.36, 0.72 * much, 0.15, YELLOW)
			words(on, "NO POWER", 0.5, 0.5, 0.72 * much, 0.1, WHITE)
		end
	end
	local bar = part(kit, "Bar", Vector3.new(wide, 0.4, 0.46), Vector3.new(0, 0.2, 0), YELLOW)
	for _, side in { -1, 1 } do
		part(
			kit,
			"Rail",
			Vector3.new(0.16, high, 0.5),
			Vector3.new(side * (wide / 2 - 0.08), high / 2, 0),
			DARK
		)
	end
	local box = part(
		kit,
		"Shutter Box",
		Vector3.new(wide + 0.5, 0.95, 0.7),
		Vector3.new(0, high + 0.42, thick / 2 + 0.35),
		DARK
	)
	return { model = thing.model, slab = slab, bar = bar, box = box, count = thing.count }
end

return table.freeze(VoltShop)
