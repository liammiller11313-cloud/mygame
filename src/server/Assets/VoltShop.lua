--!nonstrict
--[[
	VoltShop — what stands in the loot room of Zombieville: the stock room of VOLT, a shop for electrical
	supplies that somebody left in a hurry (Level/LootRoomDressing, PuzzleConfig's `dress`).

	`Catalog` says what there is and how much room each thing takes, `build` makes one of them. Where they go
	is not decided here, because nobody knows beforehand what the room is like.

	── THE FRAME OF A THING ────────────────────────────────────────────────────
	On the floor at the wall it stands against: Y up, +Z out of the wall into the room, X to the right for
	whoever looks at it. What hangs on a wall has its frame on the wall, in its own middle. What hangs from the
	ceiling has it on the ceiling.

	── DETAIL THAT COSTS LITTLE ────────────────────────────────────────────────
	A phone draws all of this at once. So a row of cartons is one block with their fronts drawn on it, the
	tools over the bench are drawn on their board, and every drawing has no more points than it needs at arm's
	length. Round things and whatever one sees from the side are real parts. The words are lit by the room:
	in the dark they are dark.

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

local BLACK = Color3.fromRGB(24, 24, 26)
local INK = Color3.fromRGB(34, 33, 32)
local CREAM = Color3.fromRGB(226, 210, 172)
local YELLOW = Color3.fromRGB(238, 196, 34)
local STEEL = Color3.fromRGB(118, 122, 122)
local IRON = Color3.fromRGB(66, 71, 76)
local SLATE = Color3.fromRGB(52, 70, 84)
local GREEN = Color3.fromRGB(74, 92, 84)
local COPPER = Color3.fromRGB(184, 104, 58)
local WOOD = Color3.fromRGB(150, 108, 66)
local WOOD_DARK = Color3.fromRGB(98, 68, 42)
local RED = Color3.fromRGB(168, 52, 40)
local WHITE = Color3.fromRGB(232, 230, 220)
local RUBBER = Color3.fromRGB(38, 38, 40)
local CARDBOARD =
	{ Color3.fromRGB(176, 134, 86), Color3.fromRGB(160, 120, 78), Color3.fromRGB(190, 150, 104) }
local CABLES = {
	Color3.fromRGB(206, 92, 32),
	Color3.fromRGB(42, 42, 46),
	Color3.fromRGB(44, 92, 142),
	Color3.fromRGB(196, 162, 40),
	Color3.fromRGB(66, 124, 74),
}

local TUBE_ON, TUBE_OFF = Color3.fromRGB(236, 255, 226), Color3.fromRGB(150, 156, 148)
-- Warm white, with a little of the green that old tubes have.
VoltShop.LampColor = Color3.fromRGB(254, 247, 212)
VoltShop.CoilColor = Color3.fromRGB(150, 140, 255)

local MATERIAL = Enum.Material
local FRONT = Enum.NormalId.Back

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

local function part(
	kit: Kit,
	name: string,
	size: Vector3,
	at: CFrame | Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = kit.frame * (if typeof(at) == "CFrame" then at else CFrame.new(at))
	made.Color = color
	made.Material = material or MATERIAL.SmoothPlastic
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

--[[ A cylinder `long` studs along X, turned by `turn`. ]]
local function round(
	kit: Kit,
	name: string,
	long: number,
	wide: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local made = part(kit, name, Vector3.new(long, wide, wide), at, color, material)
	made.Shape = Enum.PartType.Cylinder
	return made
end

-- A pipe or a cable from one point to another.
local function run(kit: Kit, name: string, from: Vector3, to: Vector3, wide: number, color: Color3): Part
	local way = to - from
	local side = if math.abs(way.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local at = CFrame.lookAt((from + to) / 2, to, side) * ALONG_Z
	return round(kit, name, way.Magnitude, wide, at, color)
end

--[[ What one bumps into: from the floor up to `high`, over the whole width and depth of a thing. ]]
local function body(kit: Kit, wide: number, high: number, deep: number)
	local made = part(
		kit,
		"Wall",
		Vector3.new(wide, high, deep),
		Vector3.new(0, high / 2, deep / 2),
		STEEL,
		MATERIAL.Metal
	)
	made.Transparency = 1
	made.CanCollide = true
	made.CanQuery = true
	kit.thing.model.PrimaryPart = made
end

-- ── drawings ────────────────────────────────────────────────────────────────

type Sheet = { gui: any, wide: number, high: number }

--[[ A drawing on one face of a part, `points` to the stud. Everything on it is measured in shares of its
     width and height, so the same drawing fits whatever it is put on. ]]
local function sheet(on: BasePart, face: Enum.NormalId, points: number): Sheet
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = points
	gui.MaxDistance = 90
	gui.Active = false
	gui.ClipsDescendants = true
	local size = on.Size
	local wide = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then size.Z else size.X
	local high = if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then size.Z else size.Y
	gui.Parent = on
	return { gui = gui, wide = wide * points, high = high * points }
end

--[[ A rectangle of a drawing by its middle: `x`, `y`, `w` and `h` in shares, `turn` in degrees. ]]
local function rect(
	on: Sheet,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	turn: number?,
	corner: number?
): Frame
	local made = Instance.new("Frame")
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(math.round(x * on.wide), math.round(y * on.high))
	made.Size = UDim2.fromOffset(math.max(w * on.wide, 1), math.max(h * on.high, 1))
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	made.Rotation = turn or 0
	if corner then
		local bend = Instance.new("UICorner")
		bend.CornerRadius = UDim.new(corner, 0)
		bend.Parent = made
	end
	made.Parent = on.gui
	return made
end

local function words(
	on: Sheet,
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	font: Enum.Font?
): TextLabel
	local made = Instance.new("TextLabel")
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = UDim2.fromOffset(math.round(x * on.wide), math.round(y * on.high))
	made.Size = UDim2.fromOffset(w * on.wide, h * on.high)
	made.BackgroundTransparency = 1
	made.Font = font or Enum.Font.Oswald
	made.Text = text
	made.TextColor3 = color
	made.TextScaled = true
	made.Parent = on.gui
	return made
end

-- The bolt over the shop's door, in a square of one by one.
local BOLT = table.freeze({
	Vector2.new(0.42, 0),
	Vector2.new(0.86, 0),
	Vector2.new(0.62, 0.38),
	Vector2.new(0.9, 0.38),
	Vector2.new(0.26, 1),
	Vector2.new(0.44, 0.55),
	Vector2.new(0.14, 0.55),
})

--[[ The bolt, laid out of thin bars: a drawing has no other way to a shape with corners like these. `rows` are
     as many as its size needs. ]]
local function bolt(on: Sheet, x: number, y: number, w: number, h: number, color: Color3, rows: number)
	for row = 1, rows do
		local level = (row - 0.5) / rows
		local cuts = {}
		for index, a in BOLT do
			local b = BOLT[index % #BOLT + 1]
			if (a.Y > level) ~= (b.Y > level) then
				table.insert(cuts, a.X + (b.X - a.X) * (level - a.Y) / (b.Y - a.Y))
			end
		end
		table.sort(cuts)
		local from, to = cuts[1], cuts[#cuts]
		if from and to > from then
			rect(
				on,
				x + ((from + to) / 2 - 0.5) * w,
				y + (level - 0.5) * h,
				(to - from) * w,
				h / rows + 1.5 / on.high,
				color
			)
		end
	end
end

--[[ VOLT, as it stands over the door: thick black letters, and the bolt between the O and the L. Out of bars and
     a ring, because no font of the game has such letters. `x` is the middle and `w` the width of the word. ]]
local function shopName(on: Sheet, x: number, y: number, w: number, h: number, color: Color3, rows: number)
	local px = on.wide * w / 100 -- one hundredth of the word
	local tall = on.high * h
	local thick = math.max(px * 6.2, 1)
	local function bar(left: number, top: number, wide: number, high: number, turn: number?)
		rect(on, x + (left / 100 - 0.5) * w, y + (top - 0.5) * h, wide / on.wide, high / on.high, color, turn)
	end
	-- V
	local lean = math.deg(math.atan2(px * 7.6, tall))
	local arm = math.sqrt((px * 7.6) ^ 2 + tall ^ 2) * 0.99
	bar(8.4, 0.5, thick, arm, -lean)
	bar(16, 0.5, thick, arm, lean)
	-- O
	local ring = rect(on, x + (0.365 - 0.5) * w, y, 0.215 * w, h * 0.97, color, 0, 0.5)
	ring.Name = "O"
	local hole = rect(
		on,
		x + (0.365 - 0.5) * w,
		y,
		0.215 * w - 2 * thick / on.wide,
		h * 0.97 - 2 * thick / on.high,
		CREAM,
		0,
		0.5
	)
	hole.Name = "Hole"
	-- L, T
	bar(67, 0.5, thick, tall)
	bar(73, 1 - thick / tall / 2, px * 18, thick)
	bar(91, 0.5, thick, tall)
	bar(91, thick / tall / 2, px * 18, thick)
	bolt(on, x + (0.555 - 0.5) * w, y - h * 0.06, 0.15 * w, h * 1.3, YELLOW, rows)
end

-- Yellow and black, slanting, across a drawing's whole length.
local function stripes(on: Sheet, back: Color3?)
	rect(on, 0.5, 0.5, 1, 1, back or YELLOW)
	local step = on.high * 2.1
	for index = 0, math.min(math.ceil(on.wide / step), 24) do
		local bar = rect(on, 0.5, 0.5, step / 2 / on.wide * 0.76, 2.4, BLACK, 40)
		bar.Position = UDim2.fromOffset(index * step, on.high / 2)
	end
end

local function glow(made: BasePart, color: Color3, into: { Lamp })
	local off = color:Lerp(Color3.new(0.12, 0.12, 0.12), 0.72)
	made.Color = off
	table.insert(into, { parts = { made }, light = nil, on = color, off = off })
end

-- ── what lies on the shelves ────────────────────────────────────────────────

--[[ Each is put with its left end at `x`, on `y`, its front at `z`, and answers how wide it was. ]]

local function cartons(
	kit: Kit,
	x: number,
	y: number,
	z: number,
	count: number,
	wide: number,
	high: number,
	deep: number
)
	local long = count * wide
	local tone = CARDBOARD[kit.dice:NextInteger(1, #CARDBOARD)]
	local made = part(
		kit,
		"Cartons",
		Vector3.new(long, high, deep),
		Vector3.new(x + long / 2, y + high / 2, z - deep / 2),
		tone,
		MATERIAL.Cardboard
	)
	local on = sheet(made, FRONT, 24)
	for index = 1, count do
		local left = (index - 1) / count
		local middle = left + 0.5 / count
		-- Its tape, its bolt, and the dark line between it and the next.
		rect(on, middle, 0.09, 0.96 / count, 0.12, tone:Lerp(WHITE, 0.25))
		bolt(on, left + 0.27 / count, 0.55, 0.34 / count, 0.5, INK, 6)
		rect(on, left + 0.7 / count, 0.44, 0.36 / count, 0.08, INK)
		rect(on, left + 0.66 / count, 0.58, 0.28 / count, 0.05, INK)
		if kit.dice:NextNumber() < 0.4 then
			rect(on, left + 0.7 / count, 0.76, 0.32 / count, 0.16, if index % 2 == 0 then RED else WHITE)
		end
		if index > 1 then
			rect(on, left, 0.5, 0.05 / count, 1, tone:Lerp(BLACK, 0.65))
		end
	end
	return long
end

local function bulbs(kit: Kit, x: number, y: number, z: number, long: number, high: number, deep: number)
	local made = part(
		kit,
		"Bulbs",
		Vector3.new(long, high, deep),
		Vector3.new(x + long / 2, y + high / 2, z - deep / 2),
		SLATE,
		MATERIAL.Cardboard
	)
	local on = sheet(made, FRONT, 26)
	rect(on, 0.5, 0.2, 1, 0.3, CREAM)
	words(on, "LIGHT BULBS", 0.5, 0.19, 0.9, 0.27, INK)
	local count = math.max(math.floor(long / 0.42), 2)
	for index = 1, count do
		local middle = (index - 0.5) / count
		-- The one that was sold leaves its hole.
		local gone = index == 2
		rect(on, middle, 0.67, 0.78 / count, 0.56, BLACK)
		if not gone then
			local bulb = 0.27 * 26
			local glass =
				rect(on, middle, 0.62, bulb / on.wide, bulb / on.high, Color3.fromRGB(250, 226, 150), 0, 0.5)
			glass.Name = "Glass"
			rect(on, middle, 0.85, 0.3 / count, 0.16, STEEL)
		end
	end
	return long
end

local function coil(kit: Kit, x: number, y: number, z: number, wide: number, color: Color3)
	local at = CFrame.new(x + wide / 2, y + wide / 2, z - 0.36) * ALONG_Z
	round(kit, "Coil", 0.6, wide, at, color)
	round(kit, "Coil", 0.66, wide * 0.46, at, color:Lerp(BLACK, 0.72))
	return wide
end

local function batteries(kit: Kit, x: number, y: number, z: number, count: number, deep: number)
	local wide, high = 0.95, 0.95
	local long = count * wide
	local made = part(
		kit,
		"Batteries",
		Vector3.new(long, high, deep),
		Vector3.new(x + long / 2, y + high / 2, z - deep / 2),
		RUBBER
	)
	local on = sheet(made, FRONT, 24)
	for index = 1, count do
		local middle = (index - 0.5) / count
		rect(on, middle, 0.62, 0.8 / count, 0.5, if index % 3 == 2 then RED else GREEN)
		bolt(on, middle, 0.62, 0.26 / count, 0.42, YELLOW, 5)
		-- Plus and minus.
		rect(on, middle - 0.27 / count, 0.2, 0.2 / count, 0.05, WHITE)
		rect(on, middle - 0.27 / count, 0.2, 0.05 / count, 0.2, WHITE)
		rect(on, middle + 0.27 / count, 0.2, 0.2 / count, 0.05, WHITE)
		if index > 1 then
			rect(on, (index - 1) / count, 0.5, 0.05 / count, 1, BLACK)
		end
	end
	return long
end

local function toolCase(kit: Kit, x: number, y: number, z: number, color: Color3)
	local made = part(
		kit,
		"Tool Case",
		Vector3.new(1.7, 0.86, 0.9),
		Vector3.new(x + 0.85, y + 0.43, z - 0.5),
		color,
		MATERIAL.Metal
	)
	local on = sheet(made, FRONT, 24)
	rect(on, 0.5, 0.36, 1, 0.05, color:Lerp(BLACK, 0.6))
	for _, side in { 0.2, 0.8 } do
		rect(on, side, 0.4, 0.1, 0.24, STEEL)
	end
	words(on, "TOOLS", 0.5, 0.7, 0.5, 0.32, CREAM)
	part(kit, "Handle", Vector3.new(0.7, 0.14, 0.16), Vector3.new(x + 0.85, y + 0.98, z - 0.5), RUBBER)
	return 1.7
end

local function lantern(kit: Kit, x: number, y: number, z: number)
	local at = CFrame.new(x + 0.45, y, z - 0.6)
	round(kit, "Lantern", 0.4, 0.86, at * CFrame.new(0, 0.2, 0) * ALONG_Y, RED)
	local glass = round(kit, "Lantern", 0.6, 0.6, at * CFrame.new(0, 0.68, 0) * ALONG_Y, WHITE)
	glow(glass, Color3.fromRGB(255, 214, 140), kit.thing.signals)
	round(kit, "Lantern", 0.2, 0.8, at * CFrame.new(0, 1.06, 0) * ALONG_Y, RED)
	return 0.95
end

local function spools(kit: Kit, x: number, y: number, z: number, count: number)
	for index = 1, count do
		local at = CFrame.new(x + (index - 0.5) * 0.62, y + 0.42, z - 0.5)
		round(kit, "Spool", 0.5, 0.84, at, CABLES[(index + kit.dice:NextInteger(0, 1)) % #CABLES + 1])
	end
	return count * 0.62
end

-- ── the big things ──────────────────────────────────────────────────────────

local BOARDS = { 0.42, 2.3, 4.12, 5.86 }

--[[ A rack of steel, on it what the shop sold. `turn` says which of the fillings, so that no two that stand
     side by side are alike. ]]
local function shelf(kit: Kit, size: any, turn: number)
	local wide, deep, high = size.wide, size.deep, size.high
	for _, x in { -1, 1 } do
		part(
			kit,
			"Post",
			Vector3.new(0.2, high, 0.16),
			Vector3.new(x * (wide / 2 - 0.1), high / 2, deep - 0.08),
			SLATE,
			MATERIAL.Metal
		)
	end
	part(
		kit,
		"Back",
		Vector3.new(wide, high - 0.1, 0.06),
		Vector3.new(0, high / 2, 0.03),
		SLATE:Lerp(BLACK, 0.35),
		MATERIAL.CorrodedMetal
	)
	for index, y in BOARDS do
		if y + 1 < high then
			part(
				kit,
				"Board",
				Vector3.new(wide - 0.06, 0.12, deep),
				Vector3.new(0, y, deep / 2),
				STEEL:Lerp(BLACK, if index % 2 == 0 then 0.12 else 0),
				if index == 1 then MATERIAL.CorrodedMetal else MATERIAL.Metal
			)
		end
	end
	local left, front = 0.25 - wide / 2, deep - 0.1
	local things = math.min(deep - 0.25, 1.35)
	local room = wide - 0.5
	local function on(index: number): number
		return BOARDS[index] + 0.06
	end
	local x = left
	if turn % 3 == 1 then
		x += batteries(kit, x, on(1), front, 3, things) + 0.2
		toolCase(kit, x, on(1), front, RED)
		x = left + cartons(kit, left, on(2), front, 3, 1.02, 1.05, things) + 0.12
		cartons(kit, x, on(2), front - 0.12, 1, math.min(room - 3.3, 1.5), 1.42, things - 0.12)
		x = left + coil(kit, left, on(3), front, 1.36, CABLES[1]) + 0.12
		x += coil(kit, x, on(3), front, 1.2, CABLES[2]) + 0.2
		cartons(kit, x, on(3), front - 0.06, 2, (room - (x - left)) / 2 - 0.1, 0.9, things - 0.1)
		if high > 7 then
			x = left + bulbs(kit, left, on(4), front, 2.7, 1.05, things)
			lantern(kit, x + 0.5, on(4), front)
		end
	elseif turn % 3 == 2 then
		x += cartons(kit, x, on(1), front, 2, 1.5, 1.45, things) + 0.2
		spools(kit, x, on(1), front, math.floor((room - 3.2) / 0.62))
		x = left + bulbs(kit, left, on(2), front, 2.5, 1, things) + 0.25
		x += coil(kit, x, on(2), front, 1.4, CABLES[3]) + 0.1
		x = left + 0.3 + batteries(kit, left + 0.3, on(3), front, 2, things)
		cartons(kit, x + 0.3, on(3), front - 0.1, 2, math.min((room - 2.5) / 2, 1.2), 1.2, things - 0.1)
		if high > 7 then
			cartons(kit, left + 0.5, on(4), front, 3, 1.25, 0.95, things)
		end
	else
		x += toolCase(kit, x, on(1), front, SLATE:Lerp(WHITE, 0.1)) + 0.3
		cartons(kit, x, on(1), front, 2, math.min((room - 2) / 2, 1.45), 1.2, things)
		x = left + coil(kit, left, on(2), front, 1.3, CABLES[4]) + 0.15
		x += coil(kit, x, on(2), front, 1.42, CABLES[5]) + 0.2
		cartons(kit, x, on(2), front - 0.1, 1, math.min(room - 3.1, 1.6), 1.3, things - 0.1)
		x = left + bulbs(kit, left, on(3), front, room * 0.62, 1.05, things) + 0.2
		cartons(kit, x, on(3), front, 1, room * 0.62 / 2.4, 0.8, things)
		if high > 7 then
			x = left + 0.2 + cartons(kit, left + 0.2, on(4), front, 2, 1.1, 1.15, things)
			spools(kit, x + 0.4, on(4), front, 3)
		end
	end
	body(kit, wide, size.solid, deep)
end

--[[ The switch cabinet: what the five generators feed. Its three lamps come on first. ]]
local function cabinet(kit: Kit, size: any)
	local wide, deep, high = size.wide - 0.45, size.deep - 0.12, size.high
	-- (The rest of its width is the lever's.)
	kit = { thing = kit.thing, frame = kit.frame * CFrame.new(-0.22, 0, 0), dice = kit.dice }
	part(kit, "Foot", Vector3.new(wide - 0.1, 0.4, deep - 0.1), Vector3.new(0, 0.2, deep / 2 - 0.05), IRON)
	part(
		kit,
		"Cabinet",
		Vector3.new(wide, high - 0.4, deep - 0.12),
		Vector3.new(0, (high + 0.4) / 2, (deep - 0.12) / 2),
		GREEN,
		MATERIAL.Metal
	)
	local door = part(
		kit,
		"Front",
		Vector3.new(wide - 0.24, high - 0.7, 0.12),
		Vector3.new(0, (high + 0.4) / 2, deep - 0.06),
		GREEN:Lerp(WHITE, 0.1),
		MATERIAL.Metal
	)
	local on = sheet(door, FRONT, 28)
	local dark = GREEN:Lerp(BLACK, 0.5)
	rect(on, 0.5, 0.05, 0.62, 0.055, BLACK)
	words(on, "MAIN SUPPLY", 0.5, 0.049, 0.6, 0.055, CREAM)
	for index, x in { 0.27, 0.73 } do
		local across = 0.32 * on.wide
		rect(on, x, 0.21, across * 1.16 / on.wide, across * 1.16 / on.high, BLACK, 0, 0.5)
		rect(on, x, 0.21, across / on.wide, across / on.high, CREAM, 0, 0.5)
		for tick = -2, 2 do
			local angle = math.rad(tick * 28)
			local off = across * 0.38
			rect(
				on,
				x + math.sin(angle) * off / on.wide,
				0.21 - math.cos(angle) * off / on.high,
				1.6 / on.wide,
				across * 0.16 / on.high,
				if tick == 2 then RED else INK,
				tick * 28
			)
		end
		local angle = math.rad(if index == 1 then -34 else 12)
		rect(
			on,
			x + math.sin(angle) * across * 0.14 / on.wide,
			0.21 - math.cos(angle) * across * 0.14 / on.high,
			2 / on.wide,
			across * 0.42 / on.high,
			RED,
			math.deg(angle)
		)
	end
	-- Three rows of breakers, two of them down.
	for row = 0, 2 do
		local y = 0.52 + row * 0.105
		rect(on, 0.5, y, 0.8, 0.082, dark)
		for index = 1, 8 do
			local down = (row == 1 and index == 3) or (row == 2 and index == 6)
			local x = 0.14 + index * 0.08
			rect(on, x, y, 0.06, 0.062, IRON)
			rect(on, x, y + (if down then 0.014 else -0.014), 0.036, 0.03, if down then RED else WHITE)
		end
	end
	stripes({
		gui = (function()
			local base = rect(on, 0.5, 0.965, 1, 0.05, YELLOW)
			base.ClipsDescendants = true
			return base
		end)(),
		wide = on.wide,
		high = on.high * 0.05,
	})
	words(on, "KEEP CLEAR", 0.5, 0.9, 0.7, 0.05, CREAM)
	for index, color in
		{ Color3.fromRGB(96, 255, 120), Color3.fromRGB(255, 184, 60), Color3.fromRGB(96, 255, 120) }
	do
		local x = (index - 2) * wide * 0.22
		local y = 0.4 + (high - 0.4) * (1 - 0.375)
		local made = round(kit, "Signal", 0.16, 0.34, CFrame.new(x, y, deep + 0.04) * ALONG_Z, color)
		glow(made, color, kit.thing.signals)
	end
	-- The lever on its side, thrown.
	part(
		kit,
		"Lever",
		Vector3.new(0.16, 0.9, 0.3),
		Vector3.new(wide / 2 + 0.07, high * 0.6, deep * 0.5),
		IRON
	)
	part(
		kit,
		"Lever",
		Vector3.new(0.13, 1.1, 0.13),
		CFrame.new(wide / 2 + 0.2, high * 0.6 + 0.35, deep * 0.62) * CFrame.Angles(math.rad(24), 0, 0),
		RED
	)
	kit.frame *= CFrame.new(0.22, 0, 0)
	body(kit, size.wide, size.solid, size.deep)
end

--[[ The tools over the bench, drawn on their board, each with the line somebody painted round it. Whoever was
     here last took one along. ]]
local function toolWall(on: Sheet)
	local BOARD = Color3.fromRGB(166, 134, 92)
	rect(on, 0.5, 0.5, 1, 1, WOOD_DARK)
	rect(on, 0.5, 0.5, 0.98, 0.95, BOARD)
	for x = 1, 15 do
		for y = 1, 5 do
			rect(on, x / 16, y / 6, 2 / on.wide, 2 / on.high, WOOD_DARK)
		end
	end
	local px, py = 1 / on.wide, 1 / on.high
	-- In studs times the points of a stud, from the middle of a tool.
	local function piece(
		x: number,
		y: number,
		dx: number,
		dy: number,
		w: number,
		h: number,
		color: Color3,
		turn: number?
	)
		rect(on, x + dx * px, y + dy * py, w * px, h * py, color, turn)
	end
	local s = on.high / 78
	-- Hammer
	piece(0.09, 0.5, 0, 8 * s, 6 * s, 44 * s, WOOD)
	piece(0.09, 0.5, 0, -17 * s, 26 * s, 10 * s, IRON)
	-- Wrench
	piece(0.21, 0.5, 0, 4 * s, 6 * s, 40 * s, STEEL)
	piece(0.21, 0.5, -5 * s, -20 * s, 6 * s, 14 * s, STEEL, -14)
	piece(0.21, 0.5, 5 * s, -20 * s, 6 * s, 14 * s, STEEL, 14)
	-- Three screwdrivers
	for index, color in { RED, YELLOW, SLATE } do
		local x = 0.29 + index * 0.045
		piece(x, 0.5, 0, -14 * s, 8 * s, 20 * s, color)
		piece(x, 0.5, 0, 9 * s, 3 * s, 28 * s, STEEL)
	end
	-- The one that is gone: only its line, and what it was.
	local line = Color3.fromRGB(240, 236, 220)
	piece(0.56, 0.5, 0, 6 * s, 9 * s, 50 * s, line)
	piece(0.56, 0.5, 9 * s, -14 * s, 27 * s, 20 * s, line)
	piece(0.56, 0.5, 0, 6 * s, 6 * s, 47 * s, BOARD)
	piece(0.56, 0.5, 9 * s, -14 * s, 24 * s, 17 * s, BOARD)
	words(on, "AXE", 0.61, 0.76, 0.06, 0.2, line)
	-- Pliers
	piece(0.72, 0.5, -5 * s, 10 * s, 6 * s, 30 * s, RED, 9)
	piece(0.72, 0.5, 5 * s, 10 * s, 6 * s, 30 * s, RED, -9)
	piece(0.72, 0.5, 0, -13 * s, 11 * s, 20 * s, IRON)
	-- Saw
	piece(0.885, 0.5, -8 * s, 0, 56 * s, 12 * s, STEEL, 8)
	piece(0.885, 0.5, 24 * s, 5 * s, 16 * s, 22 * s, WOOD, 8)
end

local BENCH_TOP = 3.05

local function bench(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	part(
		kit,
		"Bench Top",
		Vector3.new(wide, 0.26, deep),
		Vector3.new(0, BENCH_TOP - 0.13, deep / 2),
		WOOD,
		MATERIAL.WoodPlanks
	)
	for _, side in { -1, 1 } do
		part(
			kit,
			"Leg",
			Vector3.new(0.3, BENCH_TOP - 0.26, deep - 0.4),
			Vector3.new(side * (wide / 2 - 0.4), (BENCH_TOP - 0.26) / 2, deep / 2),
			WOOD_DARK,
			MATERIAL.Wood
		)
	end
	part(
		kit,
		"Shelf",
		Vector3.new(wide - 1, 0.16, deep - 0.5),
		Vector3.new(0, 0.7, deep / 2 - 0.1),
		WOOD_DARK,
		MATERIAL.WoodPlanks
	)
	cartons(kit, 0.75 - wide / 2, 0.78, deep - 0.4, 2, 1.3, 1.25, 1.2)
	toolCase(kit, wide / 2 - 2.6, 0.78, deep - 0.35, RED)
	-- Drawers for small things, at the back of the top.
	local bins = part(
		kit,
		"Drawers",
		Vector3.new(2.5, 1.1, 0.6),
		Vector3.new(wide / 2 - 1.5, BENCH_TOP + 0.55, 0.38),
		SLATE,
		MATERIAL.Metal
	)
	local on = sheet(bins, FRONT, 26)
	for row = 0, 2 do
		for column = 0, 4 do
			local x, y = 0.1 + column * 0.2, 0.18 + row * 0.32
			rect(on, x, y, 0.17, 0.26, if (row * 5 + column) % 7 == 3 then BLACK else STEEL)
			rect(on, x, y - 0.03, 0.09, 0.1, CREAM)
		end
	end
	-- A vise, and a lamp somebody was mending.
	part(
		kit,
		"Vise",
		Vector3.new(0.6, 0.5, 0.5),
		Vector3.new(0.7 - wide / 2, BENCH_TOP + 0.25, deep - 0.5),
		IRON,
		MATERIAL.Metal
	)
	round(kit, "Vise", 0.9, 0.14, CFrame.new(0.7 - wide / 2, BENCH_TOP + 0.24, deep - 0.47) * ALONG_Z, STEEL)
	round(kit, "Lamp Shade", 0.42, 0.9, CFrame.new(-0.5, BENCH_TOP + 0.21, deep * 0.58) * ALONG_Y, YELLOW)
	run(
		kit,
		"Cord",
		Vector3.new(-0.1, BENCH_TOP + 0.05, deep * 0.58),
		Vector3.new(0.9, BENCH_TOP + 0.05, deep * 0.32),
		0.1,
		RUBBER
	)
	local meter = part(
		kit,
		"Meter",
		Vector3.new(0.5, 0.2, 0.8),
		CFrame.new(1.05, BENCH_TOP + 0.1, deep * 0.66) * CFrame.Angles(0, 0.3, 0),
		YELLOW
	)
	local face = sheet(meter, Enum.NormalId.Top, 40)
	rect(face, 0.5, 0.24, 0.7, 0.28, Color3.fromRGB(154, 170, 140))
	words(face, "0.00", 0.5, 0.24, 0.66, 0.24, INK)
	rect(face, 0.5, 0.66, 0.46, 0.3, BLACK, 0, 0.5)
	if size.board then
		local board = part(
			kit,
			"Tool Board",
			Vector3.new(wide - 0.3, size.board, 0.14),
			Vector3.new(0, 4.35 + size.board / 2, 0.08),
			WOOD_DARK,
			MATERIAL.Wood
		)
		toolWall(sheet(board, FRONT, 26))
	end
	body(kit, wide, SCREEN, deep)
end

--[[ Car batteries on charge, with their cables. The lamp of the charger says that they are getting something. ]]
local function charger(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	for _, side in { -1, 1 } do
		part(
			kit,
			"Side",
			Vector3.new(0.14, 3, deep - 0.1),
			Vector3.new(side * (wide / 2 - 0.07), 1.5, deep / 2),
			IRON,
			MATERIAL.Metal
		)
	end
	for _, y in { 0.5, 1.85, 3 } do
		part(
			kit,
			"Board",
			Vector3.new(wide - 0.1, 0.12, deep),
			Vector3.new(0, y, deep / 2),
			STEEL,
			if y < 1 then MATERIAL.CorrodedMetal else MATERIAL.Metal
		)
	end
	local left = 0.3 - wide / 2
	local count = math.floor((wide - 0.6) / 0.95)
	batteries(kit, left, 0.56, deep - 0.1, count, deep - 0.4)
	batteries(kit, left + 0.1, 1.91, deep - 0.1, count - 1, deep - 0.4)
	local box = part(
		kit,
		"Charger",
		Vector3.new(1.5, 1, 0.9),
		Vector3.new(0.1 - wide / 4, 3.56, deep / 2),
		YELLOW:Lerp(BLACK, 0.12),
		MATERIAL.Metal
	)
	local on = sheet(box, FRONT, 26)
	rect(on, 0.32, 0.36, 0.5, 0.5, BLACK)
	rect(on, 0.32, 0.36, 0.44, 0.42, CREAM)
	rect(on, 0.36, 0.42, 0.04, 0.34, RED, 28)
	words(on, "CHARGER", 0.5, 0.82, 0.9, 0.24, INK)
	local lamp =
		round(kit, "Signal", 0.12, 0.24, CFrame.new(0.5 - wide / 4, 3.72, deep / 2 + 0.48) * ALONG_Z, WHITE)
	glow(lamp, Color3.fromRGB(255, 120, 60), kit.thing.signals)
	-- One pair of leads down to each of the boards, and one that hangs loose.
	for index, color in { RED, RUBBER, RED } do
		local x = 0.55 - wide / 4 + index * 0.34
		run(
			kit,
			"Lead",
			Vector3.new(0.7 - wide / 4, 3.4, deep / 2),
			Vector3.new(x + 0.2, 3.1, deep + 0.04),
			0.09,
			color
		)
		run(
			kit,
			"Lead",
			Vector3.new(x + 0.2, 3.1, deep + 0.04),
			Vector3.new(x + 0.3, if index == 3 then 1.6 else 2.9 - index * 0.05, deep + 0.05),
			0.09,
			color
		)
	end
	body(kit, wide, size.solid, deep)
end

-- A big wooden drum of cable, on its rim, with a chock under it.
local function drum(kit: Kit, size: any)
	local across, deep = size.wide - 0.1, size.deep
	local middle = CFrame.new(0, across / 2, deep / 2) * ALONG_Z
	for _, z in { 0.16, deep - 0.16 } do
		round(kit, "Drum", 0.24, across, CFrame.new(0, across / 2, z) * ALONG_Z, WOOD, MATERIAL.WoodPlanks)
	end
	round(kit, "Cable", deep - 0.5, across * 0.78, middle, CABLES[2])
	local hub = part(
		kit,
		"Hub",
		Vector3.new(across * 0.68, across * 0.3, 0.1),
		Vector3.new(0, across / 2, deep - 0.02),
		WOOD_DARK,
		MATERIAL.Wood
	)
	local on = sheet(hub, FRONT, 26)
	rect(on, 0.5, 0.5, 1, 1, CREAM)
	words(on, "CABLE  500 FT", 0.5, 0.5, 0.86, 0.7, INK)
	part(
		kit,
		"Chock",
		Vector3.new(0.5, 0.34, deep - 0.3),
		CFrame.new(across * 0.36, 0.26, deep / 2) * CFrame.Angles(0, 0, math.rad(20)),
		WOOD_DARK,
		MATERIAL.Wood
	)
	-- Its end, hanging down to the floor.
	run(
		kit,
		"Cable",
		Vector3.new(-across * 0.3, across * 0.36, deep - 0.02),
		Vector3.new(-across * 0.36, 0.08, deep - 0.02),
		0.16,
		CABLES[2]
	)
	body(kit, size.wide, size.solid, deep)
end

-- Two crates and a carton on a pallet.
local function crates(kit: Kit, size: any)
	local wide, deep = size.wide, size.deep
	part(
		kit,
		"Pallet",
		Vector3.new(wide, 0.14, deep),
		Vector3.new(0, 0.42, deep / 2),
		WOOD,
		MATERIAL.WoodPlanks
	)
	for _, z in { 0.25, deep - 0.25 } do
		part(kit, "Pallet", Vector3.new(wide, 0.35, 0.3), Vector3.new(0, 0.175, z), WOOD_DARK, MATERIAL.Wood)
	end
	local function crate(size_: Vector3, at: CFrame, words_: string)
		local made = part(kit, "Crate", size_, at, WOOD, MATERIAL.WoodPlanks)
		local on = sheet(made, FRONT, 22)
		for _, x in { 0.05, 0.95 } do
			rect(on, x, 0.5, 0.1, 1, WOOD_DARK)
		end
		for _, y in { 0.07, 0.93 } do
			rect(on, 0.5, y, 1, 0.14, WOOD_DARK)
		end
		words(on, words_, 0.62, 0.5, 0.5, 0.4, INK, Enum.Font.SpecialElite)
		bolt(on, 0.24, 0.5, 0.18, 0.5, INK, 7)
	end
	local low = math.min(wide * 0.58, 2.3)
	crate(Vector3.new(low, 1.6, deep - 0.4), CFrame.new(low / 2 + 0.1 - wide / 2, 1.29, deep / 2), "FUSES")
	crate(
		Vector3.new(low - 0.3, 1.3, deep - 0.7),
		CFrame.new(low / 2 + 0.16 - wide / 2, 2.74, deep / 2) * CFrame.Angles(0, -0.12, 0),
		"THIS WAY UP"
	)
	cartons(kit, low + 0.3 - wide / 2, 0.49, deep - 0.4, 1, wide - low - 0.5, 1.2, deep - 0.8)
	body(kit, wide, SCREEN, deep)
end

--[[ The coil: the sign of what lies here. Its spark stands between the ring on top and a rod beside it. ]]
local function teslaCoil(kit: Kit, size: any)
	local wide, high = size.wide, size.high
	local z = wide / 2
	-- Everything on the base goes by how wide that is.
	local by = wide / 2.5
	local x = -0.25 * by
	local base = part(
		kit,
		"Coil Base",
		Vector3.new(wide, 1.3, wide),
		Vector3.new(0, 0.65, z),
		IRON,
		MATERIAL.DiamondPlate
	)
	local on = sheet(base, FRONT, 26)
	rect(on, 0.5, 0.5, 0.86, 0.7, YELLOW)
	bolt(on, 0.2, 0.5, 0.2, 0.56, BLACK, 8)
	words(on, "HIGH VOLTAGE", 0.6, 0.5, 0.52, 0.5, BLACK)
	for index = 0, 2 do
		round(
			kit,
			"Winding",
			0.14,
			(1.9 - index * 0.16) * by,
			CFrame.new(x, 1.45 + index * 0.24, z) * ALONG_Y,
			COPPER,
			MATERIAL.Metal
		)
	end
	local top = high - 0.5
	round(
		kit,
		"Winding",
		top - 1.3,
		0.72,
		CFrame.new(x, (top + 1.3) / 2, z) * ALONG_Y,
		COPPER:Lerp(BLACK, 0.12)
	)
	for _, y in { 1.95, top - 0.25 } do
		round(kit, "Winding", 0.2, 0.86 * by, CFrame.new(x, y, z) * ALONG_Y, RUBBER)
	end
	local ring = part(
		kit,
		"Ring",
		Vector3.new(1.9 * by, 0.62, 1.9 * by),
		Vector3.new(x, top + 0.15, z),
		Color3.fromRGB(196, 200, 206)
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = ring
	local rod = wide / 2 - 0.2
	local tip = top - 0.75
	round(kit, "Rod", tip - 1.3, 0.12, CFrame.new(rod, (tip + 1.3) / 2, z + 0.5 * by) * ALONG_Y, STEEL)
	local ball = part(kit, "Rod", Vector3.one * 0.32, Vector3.new(rod, tip, z + 0.5 * by), STEEL)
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

-- ── on the walls ────────────────────────────────────────────────────────────

local function plate(
	kit: Kit,
	name: string,
	size: any,
	color: Color3,
	points: number,
	material: Enum.Material?
): Sheet
	local made = part(
		kit,
		name,
		Vector3.new(size.wide, size.high, size.deep),
		Vector3.new(0, 0, size.deep / 2),
		color,
		material
	)
	return sheet(made, FRONT, points)
end

local function shopSign(kit: Kit, size: any)
	part(
		kit,
		"Frame",
		Vector3.new(size.wide, size.high, size.deep * 0.6),
		Vector3.new(0, 0, size.deep * 0.3),
		BLACK
	)
	local on = plate(
		kit,
		"Shop Sign",
		{ wide = size.wide - 0.24, high = size.high - 0.24, deep = size.deep },
		CREAM,
		26
	)
	shopName(on, 0.5, 0.45, 0.86, 0.5, BLACK, 26)
	rect(on, 0.5, 0.9, 1, 0.2, BLACK)
	words(on, "ELECTRICAL SUPPLIES", 0.5, 0.895, 0.7, 0.17, YELLOW)
end

local SIGNS: { [string]: (Sheet) -> () } = {
	Danger = function(on)
		rect(on, 0.5, 0.5, 0.94, 0.92, WHITE)
		rect(on, 0.5, 0.19, 0.9, 0.26, RED)
		words(on, "DANGER", 0.5, 0.185, 0.8, 0.24, WHITE)
		bolt(on, 0.2, 0.63, 0.22, 0.48, BLACK, 9)
		words(on, "HIGH\nVOLTAGE", 0.62, 0.63, 0.56, 0.54, BLACK)
	end,
	Staff = function(on)
		rect(on, 0.5, 0.5, 0.94, 0.84, YELLOW)
		words(on, "STAFF ONLY", 0.5, 0.5, 0.84, 0.66, BLACK)
	end,
	Bites = function(on)
		rect(on, 0.5, 0.5, 0.95, 0.94, WHITE)
		rect(on, 0.5, 0.14, 0.95, 0.24, GREEN)
		words(on, "SAFETY FIRST", 0.5, 0.135, 0.84, 0.2, WHITE)
		rect(on, 0.5, 0.5, 0.3, 0.36, BLACK)
		words(on, "0", 0.5, 0.49, 0.26, 0.36, YELLOW)
		words(on, "DAYS WITHOUT A BITE", 0.5, 0.83, 0.88, 0.2, INK)
	end,
	Dark = function(on)
		rect(on, 0.5, 0.5, 0.94, 0.95, Color3.fromRGB(32, 44, 58))
		-- A lamp, what it lights, and who stands just outside of it.
		rect(on, 0.5, 0.08, 0.03, 0.1, STEEL)
		rect(on, 0.5, 0.15, 0.26, 0.06, YELLOW)
		for row = 1, 9 do
			rect(on, 0.5, 0.17 + row * 0.035, 0.2 + row * 0.05, 0.037, Color3.fromRGB(196, 176, 96))
		end
		for _, x in { 0.17, 0.83 } do
			rect(on, x, 0.36, 0.13, 0.1, Color3.fromRGB(96, 122, 88), 0, 0.5)
			rect(on, x, 0.46, 0.2, 0.12, Color3.fromRGB(74, 92, 70))
			for _, eye in { -0.03, 0.03 } do
				rect(on, x + eye, 0.355, 0.024, 0.018, YELLOW, 0, 0.5)
			end
		end
		words(on, "THEY LIKE\nTHE DARK.", 0.5, 0.67, 0.84, 0.26, CREAM)
		words(on, "BUY MORE BULBS.", 0.5, 0.88, 0.82, 0.12, YELLOW)
	end,
	Plan = function(on)
		rect(on, 0.5, 0.5, 0.94, 0.95, CREAM)
		rect(on, 0.5, 0.13, 0.94, 0.2, RED)
		words(on, "IF THE POWER GOES OUT", 0.5, 0.125, 0.84, 0.17, WHITE)
		for index, line in { "1. STAY CALM.", "2. FIND A LAMP.", "3. DO NOT ASK", "    WHO IS THERE." } do
			local made = words(on, line, 0.52, 0.19 + index * 0.155, 0.8, 0.125, INK, Enum.Font.SpecialElite)
			made.TextXAlignment = Enum.TextXAlignment.Left
		end
		rect(on, 0.5, 0.92, 0.7, 0.012, INK)
	end,
}

local function sign(kind: string, color: Color3, points: number): (Kit, any) -> ()
	return function(kit: Kit, size: any)
		SIGNS[kind](plate(kit, "Sign", size, color, points))
	end
end

--[[ One board on two brackets. ]]
local function wallShelf(kit: Kit, size: any, turn: number)
	local wide, deep = size.wide, size.deep
	local low = -size.high / 2
	for _, side in { -1, 1 } do
		part(
			kit,
			"Bracket",
			Vector3.new(0.12, 0.6, deep - 0.15),
			Vector3.new(side * (wide / 2 - 0.5), low + 0.3, (deep - 0.15) / 2),
			IRON
		)
	end
	part(
		kit,
		"Board",
		Vector3.new(wide, 0.12, deep),
		Vector3.new(0, low + 0.66, deep / 2),
		WOOD,
		MATERIAL.WoodPlanks
	)
	local x, y, z = 0.15 - wide / 2, low + 0.72, deep - 0.05
	if turn % 2 == 1 then
		x += cartons(kit, x, y, z, 2, 1.05, 0.95, 0.8) + 0.12
		x += coil(kit, x, y, z, 1.05, CABLES[turn % #CABLES + 1]) + 0.1
		spools(kit, x, y, z + 0.05, 1)
	else
		x += coil(kit, x, y, z, 1.1, CABLES[turn % #CABLES + 1]) + 0.15
		bulbs(kit, x, y, z, 2.3, 0.95, 0.8)
	end
end

-- A board of fuses with its door gone, and the pipe its wires come down in.
local function fuseBoard(kit: Kit, size: any)
	local on = plate(kit, "Fuse Board", size, STEEL, 28, MATERIAL.Metal)
	rect(on, 0.5, 0.52, 0.86, 0.86, BLACK)
	words(on, "LIGHTS", 0.5, 0.045, 0.6, 0.07, INK)
	for row = 0, 3 do
		local y = 0.22 + row * 0.2
		rect(on, 0.5, y, 0.76, 0.03, STEEL)
		for index = 0, 2 do
			local x = 0.26 + index * 0.24
			if row == 2 and index == 1 then
				rect(on, x, y, 0.05, 0.12, COPPER, 30)
				continue
			end
			rect(on, x, y, 0.15, 0.13, WHITE)
			rect(on, x, y, 0.07, 0.05, if (row + index) % 3 == 0 then RED else COPPER)
		end
	end
end

--[[ Painted straight on the wall, and worn. For the long bare stretch of a passage: it is as flat as paint, so it
     may be beside the weapon. ]]
local function stencil(kit: Kit, size: any)
	local made =
		part(kit, "Stencil", Vector3.new(size.wide, size.high, 0.05), Vector3.new(0, 0, -0.045), CREAM)
	made.Transparency = 1
	local on = sheet(made, FRONT, 18)
	bolt(on, 0.07, 0.5, 0.11, 0.9, YELLOW:Lerp(BLACK, 0.18), 16)
	words(on, "STOCK ROOM", 0.56, 0.42, 0.78, 0.8, INK)
	rect(on, 0.56, 0.9, 0.72, 0.05, INK)
	-- Where the paint has come off.
	for index = 1, 9 do
		local flake = rect(
			on,
			0.2 + index * 0.08,
			kit.dice:NextNumber(0.2, 0.75),
			kit.dice:NextNumber(0.008, 0.03),
			kit.dice:NextNumber(0.03, 0.08),
			Color3.fromRGB(196, 168, 122),
			kit.dice:NextNumber(-40, 40)
		)
		flake.BackgroundTransparency = 0.25
	end
end

--[[ It stopped when the power did. ]]
local function clock(kit: Kit, size: any)
	round(kit, "Clock", size.deep, size.wide, CFrame.new(0, 0, size.deep / 2) * ALONG_Z, BLACK)
	local face = part(
		kit,
		"Clock Face",
		Vector3.new(size.wide, size.high, 0.05),
		Vector3.new(0, 0, size.deep + 0.03),
		WHITE
	)
	face.Transparency = 1
	local on = sheet(face, FRONT, 30)
	rect(on, 0.5, 0.5, 0.88, 0.88, WHITE, 0, 0.5)
	for hour = 1, 12 do
		local angle = math.rad(hour * 30)
		rect(
			on,
			0.5 + math.sin(angle) * 0.36,
			0.5 - math.cos(angle) * 0.36,
			if hour % 3 == 0 then 0.05 else 0.025,
			0.09,
			INK,
			hour * 30
		)
	end
	-- Three minutes to midnight.
	rect(on, 0.485, 0.39, 0.055, 0.24, INK, -7)
	rect(on, 0.455, 0.36, 0.035, 0.33, INK, -18)
	rect(on, 0.55, 0.6, 0.015, 0.36, RED, 153)
	rect(on, 0.5, 0.5, 0.08, 0.08, INK, 0, 0.5)
end

-- ── over head ───────────────────────────────────────────────────────────────

--[[ Two tubes in a tray, on two rods from the ceiling. `drop` is how far down the tray hangs. ]]
local function tube(kit: Kit, size: any)
	local long, drop = size.wide, size.drop
	if drop > 0.25 then
		for _, side in { -1, 1 } do
			round(kit, "Rod", drop, 0.07, CFrame.new(side * long * 0.36, -drop / 2, 0) * ALONG_Y, IRON)
		end
	end
	local tray = part(
		kit,
		"Lamp",
		Vector3.new(long, 0.2, 0.86),
		Vector3.new(0, -drop - 0.1, 0),
		WHITE:Lerp(GREEN, 0.25),
		MATERIAL.Metal
	)
	local tubes = {}
	for _, z in { -0.24, 0.24 } do
		table.insert(tubes, round(kit, "Tube", long - 0.3, 0.2, CFrame.new(0, -drop - 0.3, z), TUBE_OFF))
	end
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Color = VoltShop.LampColor
	light.Range = 20
	light.Brightness = 0.5
	light.Shadows = false
	light.Enabled = false
	local under = Instance.new("Attachment")
	under.Name = "Under"
	under.Position = Vector3.new(0, -0.7, 0)
	under.Parent = tray
	light.Parent = under
	table.insert(kit.thing.lamps, { parts = tubes, light = light, on = TUBE_ON, off = TUBE_OFF })
	kit.thing.model.PrimaryPart = tray
end

-- One that has come down at one end. It has had its day.
local function deadTube(kit: Kit, size: any)
	local long, drop = size.wide, size.drop
	local hang = CFrame.new(-long * 0.36, -drop, 0)
	round(kit, "Rod", drop, 0.07, CFrame.new(-long * 0.36, -drop / 2, 0) * ALONG_Y, IRON)
	local lean = hang * CFrame.Angles(0, 0.12, math.rad(-24)) * CFrame.new(long * 0.36, 0, 0)
	part(
		kit,
		"Lamp",
		Vector3.new(long, 0.2, 0.86),
		lean * CFrame.new(0, -0.1, 0),
		WHITE:Lerp(GREEN, 0.4),
		MATERIAL.Metal
	)
	round(kit, "Tube", long - 0.3, 0.2, lean * CFrame.new(0, -0.3, 0.24), TUBE_OFF:Lerp(BLACK, 0.2))
	run(
		kit,
		"Cord",
		Vector3.new(long * 0.3, 0, 0.1),
		Vector3.new(long * 0.36, -drop - 0.7, 0.05),
		0.06,
		RUBBER
	)
end

-- And for a room without a ceiling: one in a cage on the wall.
local function wallLamp(kit: Kit, _size: any)
	part(kit, "Lamp", Vector3.new(0.9, 0.9, 0.3), Vector3.new(0, 0, 0.15), IRON, MATERIAL.Metal)
	local glass = round(kit, "Tube", 0.6, 0.6, CFrame.new(0, 0, 0.6) * ALONG_Z, TUBE_OFF)
	for _, turn in { 0, math.pi / 2 } do
		part(
			kit,
			"Guard",
			Vector3.new(0.78, 0.06, 0.78),
			CFrame.new(0, 0, 0.64) * CFrame.Angles(0, 0, turn),
			IRON
		)
	end
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Color = VoltShop.LampColor
	light.Range = 20
	light.Brightness = 0.5
	light.Shadows = false
	light.Enabled = false
	local under = Instance.new("Attachment")
	under.Name = "Under"
	under.Position = Vector3.new(0, 0, 0.9)
	under.Parent = glass
	light.Parent = under
	table.insert(kit.thing.lamps, { parts = { glass }, light = light, on = TUBE_ON, off = TUBE_OFF })
	kit.thing.model.PrimaryPart = glass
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
			{ wide = 6.4, deep = 2.2, high = 7.2, board = 2.7, solid = SCREEN },
			{ wide = 5.6, deep = 1.7, high = 6.6, board = 2.1, solid = SCREEN },
		},
	},
	Charger = {
		make = charger,
		sizes = {
			{ wide = 4.6, deep = 1.5, high = 4.1, solid = 4.1 },
			{ wide = 3.5, deep = 1.25, high = 4.1, solid = 4.1 },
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
	FuseBoard = {
		make = fuseBoard,
		sizes = { { wide = 1.7, high = 2.5, deep = 0.3 } },
	},
	Danger = {
		make = sign("Danger", WHITE, 26),
		sizes = { { wide = 2.3, high = 1.6, deep = 0.08 } },
	},
	Staff = {
		make = sign("Staff", BLACK, 26),
		sizes = { { wide = 2.5, high = 0.8, deep = 0.08 } },
	},
	Bites = {
		make = sign("Bites", BLACK, 26),
		sizes = { { wide = 2.5, high = 2, deep = 0.08 } },
	},
	Dark = {
		make = sign("Dark", CREAM, 28),
		sizes = { { wide = 2.1, high = 2.9, deep = 0.05 } },
	},
	Plan = {
		make = sign("Plan", CREAM, 28),
		sizes = { { wide = 2.1, high = 2.8, deep = 0.05 } },
	},
	--[[ Over everybody's head, so that it may hang where nothing can stand. `at` is where its middle goes. ]]
	WallShelf = {
		make = wallShelf,
		sizes = { { wide = 4.4, high = 1.9, deep = 0.95, at = 6.85 } },
	},
	Stencil = {
		make = stencil,
		sizes = { { wide = 9.6, high = 2.2, deep = 0.05 }, { wide = 7, high = 1.6, deep = 0.05 } },
	},
	Clock = {
		make = clock,
		sizes = { { wide = 1.5, high = 1.5, deep = 0.22 } },
	},
	Tube = {
		make = tube,
		sizes = { { wide = 4.6, high = 0.6, deep = 0.94 } },
	},
	DeadTube = {
		make = deadTube,
		sizes = { { wide = 4.2, high = 2.4, deep = 1.4 } },
	},
	WallLamp = {
		make = wallLamp,
		sizes = { { wide = 0.9, high = 0.9, deep = 1.05 } },
	},
})

-- What the Output calls them.
VoltShop.Names = table.freeze({
	Shelf = { "shelf", "shelves" },
	Cabinet = { "switch cabinet", "switch cabinets" },
	Bench = { "workbench", "workbenches" },
	Charger = { "battery rack", "battery racks" },
	Drum = { "cable drum", "cable drums" },
	Crates = { "pallet of crates", "pallets of crates" },
	Coil = { "Tesla coil", "Tesla coils" },
	ShopSign = { "shop sign", "shop signs" },
	WallShelf = { "shelf on the wall", "shelves on the walls" },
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

--[[ What has no place of its own: a pipe between two points, a piece of the painted band, a strip of tape. The
     caller owns the model. ]]
function VoltShop.group(name: string): Thing
	local model = Instance.new("Model")
	model.Name = "Volt " .. name
	return { model = model, count = 0, lamps = {}, signals = {}, coil = nil }
end

local function plain(thing: Thing, frame: CFrame): Kit
	return { thing = thing, frame = frame, dice = Random.new(1) }
end

function VoltShop.pipe(thing: Thing, frame: CFrame, from: Vector3, to: Vector3, wide: number, dark: boolean?)
	run(plain(thing, frame), "Pipe", from, to, wide, if dark then RUBBER else STEEL)
end

--[[ The wall's paint: green up to `high`, and a yellow line over it. `frame` as a thing's, `wide` how long. ]]
function VoltShop.paint(thing: Thing, frame: CFrame, wide: number, high: number)
	local kit = plain(thing, frame)
	part(
		kit,
		"Paint",
		Vector3.new(wide, high, 0.05),
		Vector3.new(0, high / 2, 0.025),
		GREEN,
		MATERIAL.Concrete
	)
	part(
		kit,
		"Paint",
		Vector3.new(wide, 0.22, 0.07),
		Vector3.new(0, high + 0.11, 0.035),
		YELLOW:Lerp(BLACK, 0.12)
	)
end

--[[ Yellow and black on the floor. `frame` is on the floor in its middle, X along it. ]]
function VoltShop.tape(thing: Thing, frame: CFrame, long: number)
	local kit = plain(thing, frame)
	local made = part(kit, "Tape", Vector3.new(long, 0.03, 0.34), Vector3.new(0, 0.015, 0), YELLOW)
	stripes(sheet(made, Enum.NormalId.Top, 22))
end

--[[ What fell in the hurry: a paper, a carton on its side, a stool. Flat or small, and nobody trips over it. ]]
function VoltShop.litter(thing: Thing, frame: CFrame, kind: string)
	local kit = plain(thing, frame)
	if kind == "Paper" then
		local made = part(kit, "Paper", Vector3.new(0.75, 0.03, 1), Vector3.new(0, 0.015, 0), WHITE)
		local on = sheet(made, Enum.NormalId.Top, 24)
		words(on, "ORDER", 0.5, 0.14, 0.7, 0.16, INK)
		for index = 1, 5 do
			rect(on, 0.44 + (index % 2) * 0.05, 0.22 + index * 0.12, 0.62, 0.025, IRON)
		end
	elseif kind == "Carton" then
		part(
			kit,
			"Carton",
			Vector3.new(1.3, 0.9, 1),
			CFrame.new(0, 0.45, 0),
			CARDBOARD[2],
			MATERIAL.Cardboard
		)
		part(
			kit,
			"Carton",
			Vector3.new(0.05, 0.9, 0.5),
			CFrame.new(0.72, 0.45, 0.72) * CFrame.Angles(0, 0.5, 0),
			CARDBOARD[3],
			MATERIAL.Cardboard
		)
		for index = 0, 1 do
			local bulb = part(
				kit,
				"Bulb",
				Vector3.one * 0.34,
				Vector3.new(1.05 + index * 0.5, 0.17, -0.25 + index * 0.55),
				Color3.fromRGB(240, 226, 180)
			)
			bulb.Shape = Enum.PartType.Ball
		end
	elseif kind == "Stool" then
		-- On its side.
		round(kit, "Stool", 0.24, 1.3, CFrame.new(0.9, 0.65, 0), RED:Lerp(BLACK, 0.2))
		round(kit, "Stool", 1.7, 0.16, CFrame.new(0, 0.62, 0) * CFrame.Angles(0, 0, 0.06), STEEL)
		round(kit, "Stool", 0.12, 1.1, CFrame.new(-0.86, 0.56, 0), IRON)
	end
end

return table.freeze(VoltShop)
