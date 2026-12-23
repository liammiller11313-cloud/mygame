--!nonstrict
--[[
	EnchantBookModel — the book a boss drops, as built when nobody has supplied one.

	An old spell book in tooled leather: a raised border round a dark sunken panel
	on both covers, a round back with raised bands and a title plate, a stained
	line round the page edges, a ribbon hanging out of the tail, a strap and brass
	clasp across the fore-edge, and a studded brass cap on each corner. A sigil
	glows through both covers, a different one for each enchantment, and each book
	has been marked by what is inside it: EMBER is burnt at one corner, ice hangs
	off FROSTBITE, something is feeding on LEECH, and SAVAGE has been clawed.

	The book turns and bobs over the floor (EnchantService.stepBooks), so every side
	of it faces the team for part of each turn. Its light on the floor and its Neon
	are what find it from the far end of a dark arena; the leather is for the walk
	up to it.

	── THE NAMES AND NUMBERS OTHER CODE RELIES ON ─────────────────────────────
	  Handle   the PrimaryPart, the only anchored part, the only one a ray can
	           find, and the point the book turns about. See its own comment.
	Nothing else is named for code.

	At most 40 parts, all inside a box 1.66 x 2.17 x 0.54. Nothing runs at require
	time. build() returns a fresh, unparented Model.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnchantConfig = require(Shared.Config.EnchantConfig)
local Enums = require(Shared.Enums)

local EnchantBookModel = {}

local M = Enum.Material

local BRASS = Color3.fromRGB(186, 146, 70)
local PAPER = Color3.fromRGB(226, 214, 184)
local INK_BLACK = Color3.fromRGB(20, 17, 16)

--[[
	The book's own space is the Handle's: X across, with the spine down the -X edge
	and the fore-edge at +X; Y up; Z through the book from one cover to the other.

	The covers stop a little short of the Handle at the tail, so the ribbon can hang
	below them and the whole thing is still the size of the box a player aims at.
]]
local TOP, TAIL = 1.05, -0.9
local FORE = 0.8
local SPINE = -0.575 -- the axis of the round back
local BACK_RADIUS = 0.19
local SQUARE = 0.05 -- how far the covers stand past the pages, as a hardback's do

--[[ How far each layer stands either side of the middle. Most pieces run straight
     through the book, so one part is the same detail on both covers. Each layer is
     STEP or more above the one below it, and what wraps an edge stands STEP out from
     it: any closer and the two would flicker. ]]
local STEP = 0.016
local BOARD = 0.205 -- the covers' own faces, which are the floor of the sunken panel
local BORDER = BOARD + STEP * 2
local TRIM = BORDER + STEP -- the sigil, the strap, the corner caps
local STUD = TRIM + STEP

--[[ The inside edges of the raised border: the panel the sigil sits in. ]]
local PANEL_LEFT, PANEL_RIGHT = -0.3, 0.63
local PANEL_LOW, PANEL_HIGH = -0.73, 0.88
local BORDER_WIDE = 0.1

local CENTRE = Vector3.new((PANEL_LEFT + PANEL_RIGHT) / 2, (PANEL_LOW + PANEL_HIGH) / 2, 0)

-- A cylinder's axis is its own X. This stands it on Y, and this lays it along Z.
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local THROUGH = CFrame.Angles(0, math.rad(90), 0)

function EnchantBookModel.build(enchant: EnchantConfig.Enchant, brightness: number): Model
	local glow: Color3 = enchant.color

	local model = Instance.new("Model")
	model.Name = "FL_EnchantBook"

	--[[
		The Handle: the box the old glowing slab filled, kept to the stud (the
		same 1.6 x 2.1 x 0.45, the same centre) and now invisible. It is the one
		piece the TAKE prompt can find, so it is as big as the whole book: aim at
		a cover, the spine or a brass corner and the ray lands on it. It is also
		the only anchored part, the PrimaryPart, and the middle of the book, which
		is the point stepBooks spins it about.
	]]
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.6, 2.1, 0.45)
	handle.Transparency = 1
	handle.Anchored = true
	handle.CanCollide = false
	--[[
		QUERYABLE, and on the Debris group. Both halves matter and they pull in
		opposite directions.

		It has to answer a raycast and the arm's-reach sweep, because those are
		how PromptController finds anything — CanQuery off is the setting a gib
		and a corpse use precisely so they are invisible to queries, and a book
		nobody can look at is a book with no prompt and no way to take it.

		But a queryable part in the open is a part that can stop a bullet meant for
		the next zombie, which would make the reward cost a kill. The Debris group
		is the existing answer: BallisticsService's isPierceable returns true for
		it unconditionally, the same way it does for a severed limb, so a round
		passes straight through and still hits what is behind.
	]]
	handle.CanQuery = true
	handle.CollisionGroup = "Debris"
	handle.CanTouch = false
	handle.CastShadow = false
	handle.Parent = model
	model.PrimaryPart = handle

	--[[
		Every other piece is welded to the Handle and left unanchored.

		stepBooks turns and bobs the book twenty times a second with
		Model:PivotTo. An anchored part replicates its own CFrame, so a book of
		forty anchored pieces would send forty positions to every player on every
		tick. Welded, unanchored pieces follow their anchored root instead: only
		the Handle's movement goes over the network, and the rest of the book
		comes along with it on each client.

		Massless, walked through and untouchable, and NOT queryable: the Handle
		already answers for the whole book, and classifyInstance walks up to the
		model whichever part it is handed, so a second queryable piece could only
		ever be a second thing in a bullet's way. No shadows: a prop this small
		casts one nobody sees, at a price a phone pays every frame.
	]]
	local function piece(
		part: BasePart,
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material
	): BasePart
		part.Name = name
		part.Size = size
		part.CFrame = handle.CFrame * frame
		part.Color = color
		part.Material = material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CollisionGroup = "Debris"
		part.Parent = model
		-- After the CFrame: a WeldConstraint keeps the offset the parts had when it was joined.
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
		return part
	end

	-- A slab run through the book, by its edges and how far it stands either side of the middle.
	local function slab(
		name: string,
		left: number,
		right: number,
		low: number,
		high: number,
		depth: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		return piece(
			Instance.new("Part"),
			name,
			Vector3.new(right - left, high - low, depth * 2),
			CFrame.new((left + right) / 2, (low + high) / 2, 0),
			color,
			material
		)
	end

	-- A cylinder: `frame` stands it on Y (UPRIGHT) or lays it along Z (THROUGH).
	local function round(
		name: string,
		long: number,
		radius: number,
		frame: CFrame,
		color: Color3,
		material: Enum.Material
	): BasePart
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		return piece(part, name, Vector3.new(long, radius * 2, radius * 2), frame, color, material)
	end

	--[[ A WedgePart laid flat across the book and run through it along Z. A
	     wedge's solid half is a right triangle whose square corner is at the
	     bottom of its back face; `corner` is where that corner goes, and `rise`
	     and `run` are its two legs, at right angles to each other, pointing any
	     way across the covers. ]]
	local function triangle(
		name: string,
		corner: Vector3,
		rise: Vector3,
		run: Vector3,
		thick: number,
		color: Color3,
		material: Enum.Material
	): BasePart
		local up = rise.Unit
		return piece(
			Instance.new("WedgePart"),
			name,
			Vector3.new(thick, rise.Magnitude, run.Magnitude),
			CFrame.fromMatrix(corner + (rise + run) / 2, up:Cross(-run.Unit), up),
			color,
			material
		)
	end

	--[[ Dark leather leaning toward the enchantment's own colour: EMBER's comes out
	     tan, FROSTBITE's slate, LEECH's olive and SAVAGE's oxblood, all dark enough
	     that the sigil is the brightest thing on them. The raised border is that
	     leather, the panel sunk inside it the same in shadow, and so is the back. ]]
	local leather = Color3.fromRGB(50, 34, 26):Lerp(glow, 0.3)
	local shadow = leather:Lerp(Color3.new(0, 0, 0), 0.36)

	-- ── the back ────────────────────────────────────────────────────────────

	--[[ A little shorter than the covers, so its ends never flicker against
	     theirs. ]]
	round(
		"Spine",
		TOP - TAIL - 0.03,
		BACK_RADIUS,
		CFrame.new(SPINE, (TOP + TAIL) / 2, 0) * UPRIGHT,
		shadow,
		M.Leather
	)
	--[[ The raised bands, where the cords the book is sewn on run under the
	     leather, and a line of the enchantment's own light round each. The lines
	     matter: for a quarter of every turn the spine is the side the team is
	     looking at, and without them that quarter would be dark leather and
	     nothing else. ]]
	for index, height in { 0.6, 0.06, -0.48 } do
		local frame = CFrame.new(SPINE, height, 0) * UPRIGHT
		round("Band" .. index, 0.12, BACK_RADIUS + 0.022, frame, leather, M.Leather)
		round("BandLine" .. index, 0.04, 0.225, frame, glow, M.Neon)
	end
	-- Its title, on a plate let into the back between the top two bands, reading down.
	local plate = piece(
		Instance.new("Part"),
		"Title",
		Vector3.new(0.05, 0.38, 0.2),
		CFrame.new(SPINE - BACK_RADIUS + 0.003, 0.33, 0),
		INK_BLACK,
		M.SmoothPlastic
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Left
	gui.LightInfluence = 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(100, 190)
	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Size = UDim2.fromOffset(170, 64)
	title.Rotation = 90
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Garamond
	title.Text = enchant.displayName
	title.TextColor3 = BRASS
	title.TextScaled = true
	title.Parent = gui
	gui.Parent = plate

	-- ── the covers ──────────────────────────────────────────────────────────

	--[[ Named for the Handle's faces (Front is its -Z face). Their inner ends run
	     under the round back. The panel is tooled: a gilt line round it, pressed
	     into the leather rather than standing on it, so it is print. ]]
	for _, side in { -1, 1 } do
		local cover = piece(
			Instance.new("Part"),
			if side < 0 then "FrontCover" else "BackCover",
			Vector3.new(FORE - SPINE, TOP - TAIL, 0.055),
			CFrame.new((FORE + SPINE) / 2, (TOP + TAIL) / 2, side * (BOARD - 0.0275)),
			shadow,
			M.Leather
		)
		local face = Instance.new("SurfaceGui")
		face.Name = "Tooling"
		face.Face = if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back
		face.LightInfluence = 1
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = 150
		for _, line in { { inset = 0.045, wide = 3 }, { inset = 0.085, wide = 1 } } do
			local wide = PANEL_RIGHT - PANEL_LEFT - line.inset * 2
			local high = PANEL_HIGH - PANEL_LOW - line.inset * 2
			local rule = Instance.new("Frame")
			rule.AnchorPoint = Vector2.new(0.5, 0.5)
			-- The front is read from the far side, so its left is the book's +X.
			rule.Position = UDim2.fromScale(
				0.5 + side * (CENTRE.X - (FORE + SPINE) / 2) / (FORE - SPINE),
				0.5 - (CENTRE.Y - (TOP + TAIL) / 2) / (TOP - TAIL)
			)
			rule.Size = UDim2.fromScale(wide / (FORE - SPINE), high / (TOP - TAIL))
			rule.BackgroundTransparency = 1
			local stroke = Instance.new("UIStroke")
			stroke.Color = BRASS
			stroke.Thickness = line.wide
			stroke.Parent = rule
			rule.Parent = face
		end
		face.Parent = cover
	end
	--[[ The raised border: four strips through the book, and what they leave between
	     them is the sunken panel. They start inside the pages, so from the edges the
	     book is still two boards with paper between. ]]
	local left, right = PANEL_LEFT - BORDER_WIDE, PANEL_RIGHT + BORDER_WIDE
	slab("BorderHead", left, right, PANEL_HIGH, PANEL_HIGH + BORDER_WIDE, BORDER, leather, M.Leather)
	slab("BorderTail", left, right, PANEL_LOW - BORDER_WIDE, PANEL_LOW, BORDER, leather, M.Leather)
	slab("BorderSpine", left, PANEL_LEFT, PANEL_LOW, PANEL_HIGH, BORDER, leather, M.Leather)
	slab("BorderFore", PANEL_RIGHT, right, PANEL_LOW, PANEL_HIGH, BORDER, leather, M.Leather)

	-- ── the pages ───────────────────────────────────────────────────────────

	--[[ Set back from the covers' edges, and run into the spine at the back so the
	     round back hides that end of the block. The stain is a thin slab through
	     the middle of them that comes out on all three edges. ]]
	slab(
		"Pages",
		SPINE - SQUARE,
		FORE - SQUARE,
		TAIL + SQUARE,
		TOP - SQUARE,
		BOARD - 0.055,
		PAPER,
		M.SmoothPlastic
	)
	slab(
		"Stain",
		SPINE,
		FORE - SQUARE + 0.016,
		TAIL + SQUARE - 0.016,
		TOP - SQUARE + 0.016,
		0.02,
		glow:Lerp(INK_BLACK, 0.3),
		M.SmoothPlastic
	)
	-- The marker: down out of the pages and cut on a slant at the end.
	local cloth = glow:Lerp(INK_BLACK, 0.2)
	piece(
		Instance.new("Part"),
		"Ribbon",
		Vector3.new(0.13, 0.16, 0.03),
		CFrame.new(-0.16, TAIL - 0.02, -0.07),
		cloth,
		M.Fabric
	)
	triangle(
		"RibbonEnd",
		Vector3.new(-0.225, TAIL - 0.1, -0.07),
		Vector3.new(0, -0.09, 0),
		Vector3.new(0.13, 0, 0),
		0.03,
		cloth,
		M.Fabric
	)

	-- ── brass ───────────────────────────────────────────────────────────────

	--[[ A cap on each corner of each cover, folded over the board's edge with the
	     pages showing between the two of them, and a stud through it. ]]
	for index, side in { 1, -1 } do
		local edge = if side > 0 then TOP else TAIL
		for _, face in { -1, 1 } do
			triangle(
				(if face < 0 then "FrontCap" else "BackCap") .. index,
				Vector3.new(FORE + STEP, edge + side * STEP, face * (TRIM - 0.06)),
				Vector3.new(0, -side * 0.32, 0),
				Vector3.new(-0.32, 0, 0),
				0.12,
				BRASS,
				M.Metal
			)
		end
		round(
			"Stud" .. index,
			STUD * 2,
			0.05,
			CFrame.new(FORE - 0.1, edge - side * 0.1, 0) * THROUGH,
			BRASS:Lerp(INK_BLACK, 0.35),
			M.Metal
		)
	end
	-- The clasp: a strap round the fore-edge, a plate on it, and the pin it turns on.
	slab("Strap", 0.55, FORE + 0.02, CENTRE.Y - 0.09, CENTRE.Y + 0.09, TRIM, shadow, M.Leather)
	slab("Clasp", 0.575, 0.715, CENTRE.Y - 0.13, CENTRE.Y + 0.13, STUD, BRASS, M.Metal)
	round("Pin", 0.24, 0.03, CFrame.new(FORE + 0.02, CENTRE.Y, 0) * UPRIGHT, BRASS, M.Metal)

	-- ── the sigil ───────────────────────────────────────────────────────────

	--[[
		In Neon and the enchantment's own colour: the colour the prompt names it in
		and the HUD tile it will light, so all three read as one thing.

		Every piece runs straight through the book, so one set of parts draws it on
		each side: the book spins, and each cover faces the team half the time.
		Pieces of one sigil overlap where they meet, which leaves no seam because
		they are the same Neon.

		In the middle of the panel, and a different shape for each enchantment,
		keyed by its id, so the book says which one it is before the prompt does.
	]]
	local pieces = 0
	local function sigilName(): string
		pieces += 1
		return "Sigil" .. pieces
	end
	-- A bar across the centre, `angle` radians round from lying along X.
	local function bar(length: number, width: number, angle: number)
		piece(
			Instance.new("Part"),
			sigilName(),
			Vector3.new(length, width, TRIM * 2),
			CFrame.new(CENTRE) * CFrame.Angles(0, 0, angle),
			glow,
			M.Neon
		)
	end
	-- A triangle of the sigil, its square corner given from the centre.
	local function shard(corner: Vector3, rise: Vector3, run: Vector3)
		triangle(sigilName(), CENTRE + corner, rise, run, TRIM * 2, glow, M.Neon)
	end
	--[[ A teardrop, point up: a disc, and above it a triangle (two wedges back
	     to back) whose sides just touch the disc, so the outline runs on from
	     the round to the point without a corner. ]]
	local function teardrop(bulbY: number, radius: number, pointY: number)
		round(
			sigilName(),
			TRIM * 2,
			radius,
			CFrame.new(CENTRE + Vector3.new(0, bulbY, 0)) * THROUGH,
			glow,
			M.Neon
		)
		-- Where the sides touch the disc: the tangents to it from the point.
		local cosine = radius / (pointY - bulbY)
		local touchY = bulbY + radius * cosine
		local halfWidth = radius * math.sqrt(1 - cosine * cosine)
		for _, side in { -1, 1 } do
			shard(
				Vector3.new(0, touchY, 0),
				Vector3.new(0, pointY - touchY, 0),
				Vector3.new(side * halfWidth, 0, 0)
			)
		end
	end

	if enchant.id == Enums.Enchant.Ember then
		--[[ A flame: a teardrop with a lick flaring off each shoulder. Each lick
		     is a wedge with its square corner and short leg buried in the round,
		     so only its tip shows, leaning out past the middle tongue. ]]
		teardrop(-0.28, 0.25, 0.64)
		local lean = math.rad(26)
		for _, side in { -1, 1 } do
			shard(
				Vector3.new(side * 0.08, -0.34, 0),
				Vector3.new(side * math.sin(lean), math.cos(lean), 0) * 0.7,
				Vector3.new(-side * math.cos(lean), math.sin(lean), 0) * 0.3
			)
		end

		--[[ Scorched. The corner by the head of the spine has burned to char, covers and
		     pages alike, in three tongues each shorter than the last, and its ragged
		     edge is still alight. The char is grey enough for its slate to show, and
		     runs a hair past the edge of the cover, so no leather shows along it. The
		     glow is the same tongue behind it, `rim` wider along the slant and on the
		     straight side, but for the first tongue's, which is the joint itself. ]]
		local rim = 0.016
		for index, burn in
			{
				-- its straight side, how deep and how far it runs
				{ -0.55, 0.66, 0.42 },
				{ -0.27, 0.37, 0.34 },
				{ -0.05, 0.21, 0.36 },
			}
		do
			local at, deep, run = burn[1], burn[2], burn[3]
			triangle(
				"Burn" .. index,
				Vector3.new(at, TOP + STEP, 0),
				Vector3.new(0, -(deep + STEP), 0),
				Vector3.new(run, 0, 0),
				STUD * 2,
				Color3.fromRGB(38, 33, 31),
				M.Slate
			)
			local slant = math.sqrt(deep * deep + run * run)
			triangle(
				"Smoulder" .. index,
				Vector3.new(if index == 1 then at + rim else at - rim, TOP - 0.015, 0),
				Vector3.new(0, -(deep + rim * (slant + deep) / run - 0.015), 0),
				Vector3.new(run + rim * (slant / deep + 1), 0, 0),
				TRIM * 2,
				glow,
				M.Neon
			)
		end
	elseif enchant.id == Enums.Enchant.Frostbite then
		--[[ A six-point star of bars, with a small diamond where they cross.
		     0.12 wide: any thinner and from across an arena the bars are a
		     pixel each and the star is gone. The diamond is 0.3 a side (0.42
		     from point to point) to show past bars that wide: its two side points
		     stand about 0.09 out past where the slanted bars' edges cross, and it
		     fills the inner corners between the arms a little. At 0.2 the bars hid
		     all but a sliver of it. ]]
		for _, degrees in { 90, 30, -30 } do
			bar(1.04, 0.12, math.rad(degrees))
		end
		bar(0.3, 0.3, math.rad(45))
		--[[ And a pair of barbs out along each arm, which is what makes the star a
		     snowflake. Printed on the covers, not built: twelve bars more would be a
		     third again of the book. They light themselves, as the Neon does, in the
		     paler colour Neon shows by day. ]]
		for _, side in { -1, 1 } do
			local face = Instance.new("SurfaceGui")
			face.Name = "Barbs"
			face.Face = if side < 0 then Enum.NormalId.Front else Enum.NormalId.Back
			face.LightInfluence = 0
			face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			face.PixelsPerStud = 150
			for arm = 0, 5 do
				for _, turn in { -60, 60 } do
					local along, out = math.rad(arm * 60 + 30), math.rad(arm * 60 + 30 + turn)
					local x = math.cos(along) * 0.3 + math.cos(out) * 0.11
					local y = math.sin(along) * 0.3 + math.sin(out) * 0.11
					local barb = Instance.new("Frame")
					barb.AnchorPoint = Vector2.new(0.5, 0.5)
					barb.Position = UDim2.new(
						0.5 + side * (CENTRE.X - (FORE + SPINE) / 2) / (FORE - SPINE),
						x * 150,
						0.5 - (CENTRE.Y - (TOP + TAIL) / 2) / (TOP - TAIL),
						-y * 150
					)
					barb.Size = UDim2.fromOffset(0.24 * 150, 0.075 * 150)
					barb.Rotation = -math.deg(out)
					barb.BackgroundColor3 = glow:Lerp(Color3.new(1, 1, 1), 0.3)
					barb.BorderSizePixel = 0
					barb.Parent = face
				end
			end
			face.Parent = model:FindFirstChild(if side < 0 then "FrontCover" else "BackCover")
		end

		--[[ Frozen. Rime along the head of the border with icicles hanging off it
		     either side of the star, and two more off the tail of the book. ]]
		local ice = Color3.fromRGB(222, 238, 246)
		slab("Rime", -0.37, 0.52, 0.86, 0.93, TRIM, ice, M.Ice)
		slab("RimeThick", -0.31, 0.12, 0.84, 0.963, STUD, ice, M.Ice)
		for index, row in
			{
				-- the top of its straight side, how long, how wide and which way
				{ -0.27, 0.87, 0.4, 0.11 },
				{ -0.1, 0.87, 0.22, 0.09 },
				{ 0.36, 0.87, 0.24, 0.1 },
				{ 0.49, 0.87, 0.36, -0.1 },
				{ 0.42, TAIL + 0.01, 0.13, 0.08 },
				{ -0.36, TAIL + 0.01, 0.12, 0.08 },
			}
		do
			triangle(
				"Icicle" .. index,
				Vector3.new(row[1], row[2], 0),
				Vector3.new(0, -row[3], 0),
				Vector3.new(row[4], 0, 0),
				(if index <= 4 then TRIM else BOARD - 0.03) * 2,
				ice,
				M.Ice
			)
		end
	elseif enchant.id == Enums.Enchant.Leech then
		-- A drop of blood.
		teardrop(-0.18, 0.28, 0.58)

		--[[ And what drinks it: a leech on each cover with its mouth to the drop, a
		     string of ovals lapped half over one another and half sunk in the
		     leather, and red with what it has drunk, or it would be brown on brown.
		     Each row is one: where it is on the cover, how long, how wide, and which
		     way it lies. ]]
		local skin = Color3.fromRGB(148, 34, 42)
		for face, body in
			{
				[-1] = {
					{ 0.41, -0.24, 0.2, 0.09, 130 },
					{ 0.47, -0.34, 0.26, 0.13, 112 },
					{ 0.49, -0.46, 0.28, 0.16, 84 },
					{ 0.45, -0.57, 0.26, 0.15, 52 },
					{ 0.35, -0.65, 0.22, 0.1, 24 },
				},
				[1] = {
					{ -0.08, -0.24, 0.2, 0.09, 50 },
					{ -0.15, -0.35, 0.28, 0.14, 66 },
					{ -0.18, -0.48, 0.28, 0.16, 92 },
					{ -0.14, -0.6, 0.24, 0.1, 124 },
				},
			}
		do
			for index, row in body do
				local part = Instance.new("Part")
				local mesh = Instance.new("SpecialMesh")
				mesh.MeshType = Enum.MeshType.Sphere
				mesh.Parent = part
				part.Reflectance = 0.14 -- wet
				piece(
					part,
					(if face < 0 then "FrontLeech" else "BackLeech") .. index,
					Vector3.new(row[3], row[4], 0.12),
					CFrame.new(row[1], row[2], face * (STUD - 0.06)) * CFrame.Angles(0, 0, math.rad(row[5])),
					skin,
					M.SmoothPlastic
				)
			end
		end
	elseif enchant.id == Enums.Enchant.Savage then
		--[[ Three claw slashes, the middle one longest: long wedges, blunt where
		     the claw went in and tapering to nothing where it came out. A wedge
		     looks heaviest at its blunt end and along its straight edge, so each
		     is nudged down, and toward its slanted side, from where its middle
		     would put it; without that the three look high and off to one side. ]]
		local lean = math.rad(18)
		local down = Vector3.new(math.sin(lean), -math.cos(lean), 0)
		local across = Vector3.new(math.cos(lean), math.sin(lean), 0)
		for index, length in { 0.9, 1.1, 0.9 } do
			local offset = index - 2
			shard(
				across * (offset * 0.25 - 0.05) + down * (math.abs(offset) * 0.06 - length * 0.44),
				down * length,
				across * 0.16
			)
		end

		--[[ And the claws that missed: three gashes across the panel and over its
		     border at the tail, dragged the same way as the slashes, and three that
		     only scored the head. A gash is a strip of raw pale hide lying flat in the
		     panel, with the cut itself dark down the middle of it and on across the
		     border. ]]
		local turn = math.rad(24)
		local drag = Vector3.new(math.sin(turn), -math.cos(turn), 0)
		local side = Vector3.new(math.cos(turn), math.sin(turn), 0)
		for index, row in
			{
				-- the blunt end, how long, how wide, and whether it went through to the hide
				{ -0.42, -0.4, 0.44, 0.09, true },
				{ -0.29, -0.33, 0.6, 0.11, true },
				{ -0.14, -0.41, 0.47, 0.09, true },
				{ 0.06, 1.02, 0.24, 0.045, false },
				{ 0.18, 1.03, 0.36, 0.055, false },
				{ 0.3, 1.02, 0.26, 0.045, false },
			}
		do
			local from = Vector3.new(row[1], row[2], 0)
			local wide = row[4]
			if row[5] then
				triangle(
					"Hide" .. index,
					from,
					drag * row[3],
					side * wide,
					(BOARD + STEP) * 2,
					Color3.fromRGB(176, 128, 92),
					M.Leather
				)
				from += drag * 0.04 + side * wide * 0.25
				wide *= 0.5
			end
			triangle("Cut" .. index, from, drag * row[3], side * wide, TRIM * 2, INK_BLACK, M.Leather)
		end
	else
		--[[ A plain diamond, for an enchantment added to EnchantConfig without a
		     sigil of its own here, so it still drops a finished book. ]]
		bar(0.52, 0.52, math.rad(45))
	end

	--[[
		A slow glitter in the enchantment's colour, lit by itself (LightEmission
		1, LightInfluence 0) so it twinkles in the dark. About six a second,
		small, and born inside the Handle's box: each is thrown out fast enough
		to clear the covers before drag stops it, then drifts up, so most of its
		two seconds are spent just outside the book where it can be seen. Made
		once and run by each client: after the book appears it costs the network
		nothing.
	]]
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(enchant.color)
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Rate = 6
	sparkle.Lifetime = NumberRange.new(1.4, 2.2)
	sparkle.Speed = NumberRange.new(2.5, 4)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Drag = 5
	sparkle.Acceleration = Vector3.new(0, 1.2, 0)
	sparkle.Rotation = NumberRange.new(0, 360)
	sparkle.RotSpeed = NumberRange.new(-90, 90)
	sparkle.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.22),
		NumberSequenceKeypoint.new(1, 0),
	})
	sparkle.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	sparkle.Parent = handle

	--[[ The book's only light, at its middle and in the enchantment's colour.
	     The pool it lays on the floor is the first thing anybody sees of the
	     book from across a dark arena, and it is brighter than the slab's was
	     (`brightness` is 3, the slab's was 2): the slab was a block of Neon the
	     size of the book, and the real book's glow is a sigil and three thin
	     lines, about a tenth of that. ]]
	local light = Instance.new("PointLight")
	light.Color = enchant.color
	light.Range = 14
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = handle

	return model
end

return EnchantBookModel
