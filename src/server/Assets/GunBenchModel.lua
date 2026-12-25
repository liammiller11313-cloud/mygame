--!nonstrict
--[[
	GunBenchModel — the gunsmith's workbench as a thing that stands in a map (Round/GunBench).

	`build(frame, free)` puts it together out of the same pieces the bench on the screen is made of
	(Shared/Util/SmithPieces). `frame` is on the floor under the middle of the bench: Y up, -Z toward the wall
	at its back, +Z toward whoever works at it, which is the bench's own frame let down to the floor. `free` is
	for one with no wall behind it: its tool wall then gets two posts to stand on.

	── SMALLER THAN ON THE SCREEN, AND NOT ALL OF IT ───────────────────────────
	The pieces are modeled for a camera that looks at a gun: 14.4 studs of bench, and its top at three and a
	quarter. Beside a survivor of five studs that is a stage and not a table. So the whole comes down to K, and
	the legs are drawn out until the top is at a survivor's hips again (TOP).

	What nobody makes out from two studs away stays at home: the brushes, the jar, the drawer's inside, the
	cans. The block for the cartridges is as small, and here only because its shadow is painted into the top. And
	of a piece that is built out of blocks, whatever is thinner than SPECK is left out: the holes in the pegboard
	are a hundred and twenty parts, and a phone draws every one of them for nothing.

	── WHAT OF IT IS THERE FOR WHOM ────────────────────────────────────────────
	No piece of it collides, answers a ray or a touch. In its place there are two parts nobody sees:

	  the body    the bench up to its top, solid to everything: survivors, the horde, bullets, whatever is
	              thrown. What goes over the top goes on, through the tool wall as well.
	  the screen  only the horde, and only when it asks whether it can walk straight at somebody. It asks from
	              three studs up (InfectedBrain._travelTo), which is over the body for all but the smallest of
	              them, and a body told it can walks into the bench until it is stuck. SCREEN_HIGH is a little
	              over their eyes and no more: somebody who climbs onto the bench must not be safe up there.

	Both are called Wall. That is what every search for floor in this game turns down (MapConfig.NeverStandOn),
	and nothing should be put on top of a workbench by a search.

	Everything anchored, nothing runs at require time, nothing is parented.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = Shared:WaitForChild("Util")
local SmithPieces = require(Shared.Util.SmithPieces)

local GunBenchModel = {}

local K = 0.72
local TOP = 3

-- What is measured from the frame, in studs: half of its width, how far it goes back and out, and up.
GunBenchModel.Half = 16 * K / 2
GunBenchModel.Back = 3.54 * K
GunBenchModel.Front = 2.78 * K
GunBenchModel.High = TOP + 6.9 * K
GunBenchModel.Top = TOP

-- How thick the second longest side of a block has to be, before it is made smaller, to be worth drawing.
local SPECK = 0.1

local SCREEN_HIGH = 3.6
-- The top itself, without the tool wall, which is a little wider: what one can bump into.
local BODY_HALF = 14.4 * K / 2

local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x, y, z)
end

--[[ In the bench's own frame, before it is made smaller. `shade` for what throws a shadow worth having, `speck`
     where SPECK would let through what is not worth drawing: the block's twenty holes. ]]
local PIECES = table.freeze({
	{ name = "GS_Top", shade = true },
	{ name = "GS_Board", shade = true },
	{ name = "GS_BoardTools" },
	{ name = "GS_Shelf" },
	{ name = "GS_Face" },
	{ name = "GS_DrawerFront", frame = at(-0.35, -0.36, 2.44) },
	{ name = "GS_Mat" },
	{ name = "GS_Block", speck = 0.15 },
	{ name = "GS_Lamp" },
	{ name = "GS_Vise" },
	{ name = "GS_ToolRoll" },
	{ name = "GS_Mug" },
	{ name = "GS_Radio" },
	{ name = "GS_Wally" },
} :: { any })

-- From the underside of the top down to the floor, in the legs' own frame.
local LEGS_FROM, LEGS_TO = -0.3, -3.25
-- And in the same frame the board between them, the top of the crate that stands on it, and right behind that.
local SHELF_FROM, SHELF_TO, SHELF_BACK = -2.42, -1.17, 0.15

--[[ Where Wally's head goes when his body does not say (its point Neck), and how he looks at who comes: toward
     the middle, and a little up, or his eyes are under his brow for whoever stands before him. ]]
local NECK = Vector3.new(4.15, 1.17, -2.86)
local HEAD_TURN = CFrame.Angles(0, math.rad(-14), 0) * CFrame.Angles(math.rad(-10), 0, 0)

-- The bulb, and the arm it hangs from where the lamp's piece has none of its own.
local BULB = Vector3.new(-0.4, 5.58, 0.3)
local BULB_WIDE = 0.4
local ARM_HIGH = 6.42
local ARM_BACK = -3.4

local WARM = Color3.fromRGB(255, 226, 172)
local COLD = Color3.fromRGB(70, 66, 58)
local LIGHT = Color3.fromRGB(255, 208, 146)
--[[ A lamp in Roblox shines nearly as bright at the end of its Range as at its start, and then not at all: a
     PointLight here is a hard edged disc on the wall behind the bench and on every wall near it. So it is a
     SpotLight that looks down, as the lamp's shade does: at the edge of its cone it gives out softly, on the
     tool wall and on the floor in front. The Range is longer than the way to the floor at that edge, or its
     end would be seen as a ring there. Brightness 1 is 1.75 times what makes white white: this lights the mat,
     the tools and the floor to something over three quarters of white. ]]
local LIGHT_ANGLE = 120
local LIGHT_RANGE = 16
local LIGHT_BRIGHT = 0.5

local WOOD = Color3.fromRGB(122, 80, 47)
local WOOD_DARK = Color3.fromRGB(88, 57, 34)
local IRON = Color3.fromRGB(52, 54, 58)

local function part(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = frame
	made.Color = color
	made.Material = material
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	return made
end

-- ── one piece ───────────────────────────────────────────────────────────────

--[[ The piece as it lies ready, else out of blocks: the folder is laid out as the server starts, and a round
     in Studio can be there first. ]]
local function take(name: string): PVInstance?
	local piece = SmithPieces.take(name)
	if piece then
		return piece
	end
	local module = Util:FindFirstChild("BenchBlocks")
	if not module then
		return nil
	end
	local ok, built = pcall(function()
		return (require(module) :: any).build(name)
	end)
	return if ok then built else nil
end

local function partsOf(piece: PVInstance): { BasePart }
	local parts = {}
	if piece:IsA("BasePart") then
		table.insert(parts, piece)
	end
	for _, each in piece:GetDescendants() do
		if each:IsA("BasePart") then
			table.insert(parts, each)
		end
	end
	return parts
end

local function middleSide(size: Vector3): number
	return size.X + size.Y + size.Z - math.min(size.X, size.Y, size.Z) - math.max(size.X, size.Y, size.Z)
end

--[[ A copy of it with every length along the bench's own three axes times `by`, standing with its frame at
     `frame`. A mesh can lie in its part turned by quarters, so which of its sides is which is asked and not
     taken for granted. ]]
local function stand(piece: PVInstance, by: Vector3, frame: CFrame)
	local from = piece:GetPivot()
	for _, each in partsOf(piece) do
		local own = from:ToObjectSpace(each.CFrame)
		local turn = own.Rotation
		local function along(way: Vector3): number
			local there = turn:VectorToWorldSpace(way)
			return math.abs(there.X) * by.X + math.abs(there.Y) * by.Y + math.abs(there.Z) * by.Z
		end
		each.Size *= Vector3.new(along(Vector3.xAxis), along(Vector3.yAxis), along(Vector3.zAxis))
		each.CFrame = frame * (CFrame.new(own.Position * by) * turn)
	end
end

--[[ Puts a piece into the model and out of everybody's way. Out of blocks it loses its specks. Answers with
     what was put there, and whether it was one mesh. ]]
local function add(
	model: Model,
	name: string,
	by: Vector3,
	frame: CFrame,
	shade: boolean?,
	speck: number?
): (PVInstance?, boolean)
	local piece = take(name)
	if not piece then
		return nil, false
	end
	local whole = piece:IsA("BasePart")
	for _, each in partsOf(piece) do
		if not whole and middleSide(each.Size) < (speck or SPECK) then
			each:Destroy()
			continue
		end
		each.Anchored = true
		each.CanCollide = false
		each.CanTouch = false
		each.CanQuery = false
		each.CastShadow = shade == true
	end
	stand(piece, by, frame)
	piece.Parent = model
	return piece, whole
end

-- ── the whole ───────────────────────────────────────────────────────────────

local function lamp(model: Model, top: CFrame)
	local even = Vector3.one * K
	local piece, whole = add(model, "GS_Lamp", even, top)
	if piece and not whole then
		-- Out of blocks it hangs from a cord, and here there may be nothing over it to hang from.
		for _, each in partsOf(piece) do
			if each.Material == Enum.Material.Neon then
				each:Destroy()
			end
		end
		local long = BULB.Z - ARM_BACK
		local arm = Vector3.new(0.1, 0.1, long) * K
		local over = Vector3.new(BULB.X, ARM_HIGH, BULB.Z - long / 2) * K
		part("Arm", arm, top * CFrame.new(over), IRON, Enum.Material.Metal).Parent = model
		local drop = Vector3.new(0.08, ARM_HIGH - BULB.Y, 0.08) * K
		local middle = Vector3.new(BULB.X, (ARM_HIGH + BULB.Y) / 2, BULB.Z) * K
		part("Arm", drop, top * CFrame.new(middle), IRON, Enum.Material.Metal).Parent = model
	end
	local wide = BULB_WIDE * K
	local bulb =
		part("Bulb", Vector3.one * wide, top * CFrame.new(BULB * K), COLD, Enum.Material.SmoothPlastic)
	bulb.Shape = Enum.PartType.Ball
	local light = Instance.new("SpotLight")
	light.Name = "Light"
	light.Color = LIGHT
	light.Face = Enum.NormalId.Bottom
	light.Angle = LIGHT_ANGLE
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHT
	light.Shadows = false
	light.Enabled = false
	light.Parent = bulb
	bulb.Parent = model
end

--[[ What the meshes have no faces for, because nobody gets behind the bench on the screen or under it: a mesh
     cannot be seen from its reverse side. Here somebody walks round one that stands free or looks at it
     through a window, and whoever is down lies on the floor and looks up at the top. ]]
local function reverse(model: Model, name: string, top: CFrame)
	if name == "GS_Board" then
		local low, high = -0.06 * K, 6.48 * K
		local size = Vector3.new(15.94 * K, high - low, 0.08)
		local behind = GunBenchModel.Back - 0.05
		part("Back", size, top * at(0, (low + high) / 2, -behind), WOOD_DARK, Enum.Material.WoodPlanks).Parent =
			model
	elseif name == "GS_Top" then
		local size = Vector3.new(14.3 * K, 0.06, 4.9 * K)
		part("Under", size, top * at(0, -0.27 * K, -0.09 * K), WOOD_DARK, Enum.Material.Wood).Parent = model
	elseif name == "GS_Face" then
		local size = Vector3.new(14.3 * K, 0.56 * K, 0.06)
		part("Within", size, top * at(0, -0.6 * K, 2.26 * K), WOOD_DARK, Enum.Material.Wood).Parent = model
	end
end

-- Until the pieces are in the place: a top, what it stands on, and a wall for the tools.
local function plain(model: Model, frame: CFrame)
	local wood = Enum.Material.Wood
	local deep = GunBenchModel.Front + 1.9
	local z = (GunBenchModel.Front - 1.9) / 2
	part("Top", Vector3.new(BODY_HALF * 2, 0.24, deep), frame * at(0, TOP - 0.12, z), WOOD, wood).Parent =
		model
	part(
		"Legs",
		Vector3.new(BODY_HALF * 2 - 1, TOP - 0.24, 2.4),
		frame * at(0, (TOP - 0.24) / 2, z),
		WOOD_DARK,
		wood
	).Parent =
		model
	part(
		"Board",
		Vector3.new(GunBenchModel.Half * 2, 6.5 * K, 0.2),
		frame * at(0, TOP + 3.25 * K, 0.1 - GunBenchModel.Back),
		WOOD,
		Enum.Material.WoodPlanks
	).Parent =
		model
end

function GunBenchModel.build(frame: CFrame, free: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Gunsmith Bench"

	local back, front = GunBenchModel.Back, GunBenchModel.Front
	local middle = (front - back) / 2
	local body = part(
		"Wall",
		Vector3.new(BODY_HALF * 2, TOP, back + front),
		frame * at(0, TOP / 2, middle),
		WOOD,
		Enum.Material.Wood
	)
	body.Transparency = 1
	body.CanCollide = true
	body.CanQuery = true
	body.Parent = model
	model.PrimaryPart = body

	local screen = part(
		"Wall",
		Vector3.new(GunBenchModel.Half * 2, SCREEN_HIGH, back + front),
		frame * at(0, SCREEN_HIGH / 2, middle),
		WOOD,
		Enum.Material.Wood
	)
	screen.Transparency = 1
	screen.CanQuery = true
	--[[ Survivors and the horde ask as their own groups, and only their questions meet this one: a bullet, a
	     prompt's ray and a search for floor go through it (init.server, "Shattered"). Without the group it
	     must not be there at all. ]]
	local grouped = pcall(function()
		screen.CollisionGroup = "Shattered"
	end)
	screen.CanQuery = grouped
	screen.Parent = model

	local top = frame * at(0, TOP, 0)
	local even = Vector3.one * K
	local stands = false
	for _, piece in PIECES do
		if piece.name == "GS_Lamp" then
			lamp(model, top)
			continue
		end
		local own = piece.frame or CFrame.identity
		local there = top * (CFrame.new(own.Position * K) * own.Rotation)
		local put, whole = add(model, piece.name, even, there, piece.shade, piece.speck)
		if whole then
			reverse(model, piece.name, top)
		end
		stands = stands or (put ~= nil and piece.name == "GS_Top")
		if put and piece.name == "GS_Wally" then
			-- His head is a piece of its own: on the screen it turns.
			local neck = SmithPieces.point(put, "Neck")
			local spot = if neck and neck.Parent == SmithPieces.find("GS_Wally")
				then neck.WorldPosition
				else nil
			add(model, "GS_WallyHead", even, top * CFrame.new((spot or NECK) * K) * HEAD_TURN)
		end
	end
	if not stands then
		plain(model, frame)
		return model
	end

	-- The floor is not where it was modeled: the legs, and only they, make up for it.
	local tall = (TOP + LEGS_FROM * K) / (LEGS_FROM - LEGS_TO)
	local _, whole = add(model, "GS_Legs", Vector3.new(K, tall, K), frame * at(0, -LEGS_TO * tall, 0), true)

	if free then
		if whole then
			-- What stands on the board between the legs has no back either.
			local low, high = (SHELF_FROM - LEGS_TO) * tall, (SHELF_TO - LEGS_TO) * tall
			part(
				"Behind",
				Vector3.new(13.2 * K, high - low, 0.06),
				frame * at(0, (low + high) / 2, SHELF_BACK * K),
				WOOD_DARK,
				Enum.Material.Wood
			).Parent =
				model
		end
		local high = TOP + 6.5 * K
		for _, side in { -1, 1 } do
			part(
				"Post",
				Vector3.new(0.34, high, 0.26),
				frame * at(side * (GunBenchModel.Half - 0.5), high / 2, -back - 0.13),
				WOOD_DARK,
				Enum.Material.Wood
			).Parent =
				model
		end
	end
	return model
end

--[[ Its lamp, which says whether it can be used: lit and warm, or out. ]]
function GunBenchModel.light(model: Model, on: boolean)
	local bulb = model:FindFirstChild("Bulb")
	if not bulb or not bulb:IsA("BasePart") then
		return
	end
	bulb.Color = if on then WARM else COLD
	bulb.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local light = bulb:FindFirstChild("Light")
	if light and light:IsA("Light") then
		light.Enabled = on
	end
end

return table.freeze(GunBenchModel)
