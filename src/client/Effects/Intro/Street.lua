--!nonstrict
--[[
	Street — what is outside in THE LAST QUIET NIGHT: the house's own front, and the street it
	looks at. A wet December night, a little before ten, and four families across the road still up.

	── WHAT IS WHERE ───────────────────────────────────────────────────────────
	The living room's window is in the wall at x = -13, and that wall is the front of the house.
	From it, out along -X: a flower bed and the lawn, the sidewalk (-30 to -34.6), the road
	(-35 to -49) and four houses. The front door is round the corner, on a porch that runs along
	the TV's wall, and its steps come down to the path.
	Outside is half a stud lower than the floor inside.

	── WHAT IT IS SEEN FROM ────────────────────────────────────────────────────
	Two places: across the road, looking at the house (the first shot), and the living room's
	window, looking at the road. What neither can see is not here.

	── WHAT IT IS MADE OF ──────────────────────────────────────────────────────
	Each thing out here (House, Porch, Tree, PatrolWreck) is a mesh where one came with that
	name (RoomImported, RoomKit), and is built out of parts where none did, each by itself. A mesh
	is one part, so a phone gets it too, also where it does without the parts. What stands at the same
	place for both is said once. What shines or is looked through is the game's own in either
	case: the lamps, the number, the panes of the houses across, whose windows are holes in the
	meshes.
	A car is its body and what belongs to that. Without the body none of the rest is there.

	── THE CAR ─────────────────────────────────────────────────────────────────
	One patrol car, plain and with no department's name. It comes down the road with its lights
	going, pulls out to the left and does not get back: at Crash it is against the pole, and it
	burns. Before SirenNear it waits far down the road, where nothing looks.
	As meshes it is two cars, the whole one and the wreck, and the one that is not to be seen
	stands down there, further off (AWAY). What both have (the light bar, the fire) is there once.
	Where the pole stands and the car comes to rest is chosen for one picture, the one out of the
	window (Shot "Window"): between the street lamp and the plant on the sill.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SoftShaft = require(ReplicatedStorage:WaitForChild("Shared").Util.SoftShaft)

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local M = Enum.Material
local rgb = Color3.fromRGB

local GROUND = -0.5
local FRONT = -14 -- the outside of the living room's window wall
local ROAD = -42 -- its middle
local FAR = -66 -- the fronts of the houses across
local POLE_NEAR = V(-51.6, GROUND, -16.5) -- the near one, which the car meets
local POLE_FAR = 27 -- the other, along Z
-- The car's place in the end. The pole stands in its nose, two wheels are on the curb.
local REST = V(-48.7, -0.545, -11.88)
local REST_TURN, REST_LEAN = math.rad(25.78), math.rad(-1.95)
-- Where a car waits that nothing may see: down the road, past where any light and any shot reaches.
local AWAY = C(-44, GROUND - 0.12, 340)

local SIDING = rgb(168, 174, 166)
local SIDING_DARK = rgb(132, 138, 132)
local TRIM = rgb(226, 220, 204)
local ROOF = rgb(58, 54, 58)
local STONE = rgb(120, 116, 110)
local WOOD = rgb(98, 72, 50)
local INK = rgb(26, 26, 30)
local GLASS = rgb(40, 50, 62)
local SMALL = { shadow = false }
-- The trees that stand black behind the yards: where along the house, how high, how wide.
local LEAVES = rgb(14, 18, 16)
local CROWNS = {
	{ -50, 17, 22 },
	{ -36, 12, 15 },
	{ -24, 20, 19 },
	{ -8, 14, 20 },
	{ 34, 19, 24 },
	{ 50, 13, 18 },
	{ 64, 21, 22 },
	{ 80, 15, 22 },
	{ 95, 18, 18 },
}

local Street = {}

-- ── the ground ──────────────────────────────────────────────────────────────

local function ground(kit, phone: boolean)
	kit:box("Lawn", V(17, 1, 130), C(-22, GROUND - 0.5, 0), rgb(58, 74, 48), M.Grass)
	kit:box("Yard", V(60, 1, 40), C(16, GROUND - 0.52, -31.8), rgb(50, 64, 42), M.Grass)
	kit:box("Yard", V(60, 1, 90), C(16, GROUND - 0.52, 56.8), rgb(50, 64, 42), M.Grass)
	kit:box("Sidewalk", V(4.6, 1.06, 190), C(-32.3, GROUND - 0.5, 0), rgb(118, 118, 116), M.Concrete)
	kit:box("Curb", V(0.5, 1.1, 190), C(-34.8, GROUND - 0.5, 0), rgb(138, 136, 130), M.Concrete)
	kit:box("Road", V(14, 1, 260), C(ROAD, GROUND - 0.62, 0), rgb(44, 46, 50), M.Asphalt, { shine = 0.05 })
	kit:box("Curb", V(0.5, 1.1, 190), C(-49.2, GROUND - 0.5, 0), rgb(138, 136, 130), M.Concrete)
	kit:box("Sidewalk", V(4.6, 1.06, 190), C(-51.7, GROUND - 0.5, 0), rgb(118, 118, 116), M.Concrete)
	kit:box("Lawn", V(34, 1, 190), C(-71, GROUND - 0.5, 0), rgb(50, 64, 42), M.Grass)
	for index = -3, 2 do
		if not phone then
			kit:box(
				"Joint",
				V(4.6, 0.02, 0.08),
				C(-32.3, GROUND + 0.035, index * 4.6 - 2),
				rgb(84, 84, 82),
				M.Concrete,
				SMALL
			)
		end
	end
	for index = -3, if phone then 0 else 2 do
		kit:box(
			"Road Line",
			V(0.32, 0.02, 3.4),
			C(ROAD, GROUND - 0.11, index * 8 + 1),
			rgb(186, 158, 74),
			M.Asphalt,
			SMALL
		)
	end
	-- What ends the yards behind the house: past it one would see where the sky stops.
	kit:box("Hedge", V(3, 10, 170), C(45, GROUND + 4.6, 17), LEAVES, M.Grass, SMALL)
	kit:box("Hedge", V(60, 10, 3), C(16, GROUND + 4.6, -53), LEAVES, M.Grass, SMALL)
	for index, row in CROWNS do
		if not phone or index % 2 == 1 then
			local z, high, wide = row[1], row[2], row[3]
			kit:egg("Crown", V(12, high, wide), C(51, GROUND + 5 + high * 0.3, z), LEAVES, M.Grass, SMALL)
		end
	end
	-- Water that has not run off: dark, flat and shining.
	for _, row in
		{
			{ -37.2, -4.5, 3.4, 6 },
			{ -39.8, 5, 4.2, 5 },
			{ -44.5, -13, 5, 7 },
			{ -36.6, -17, 2.6, 7 },
			{ -31.6, 1.2, 1.6, 2.6 },
		}
	do
		local high = if row[1] > -34 then 0.04 else -0.11
		kit:egg(
			"Puddle",
			V(row[3], 0.03, row[4]),
			C(row[1], GROUND + high, row[2]) * A(0, row[2] * 0.3, 0),
			rgb(30, 36, 46),
			M.SmoothPlastic,
			{ shine = 0.22, shadow = false }
		)
	end
end

-- ── the house's own front ───────────────────────────────────────────────────

local EAVE = 10.9
local LEFT, RIGHT = -12, 17 -- along Z
local RISE = 8.2 -- from there to the ridge

-- The wall with everything that is on it, up into the gable.
local function wall(kit, window: Vector3, size: Vector2, phone: boolean)
	local low, high = window.Y - size.Y / 2, window.Y + size.Y / 2
	local near, far = window.Z + size.X / 2, window.Z - size.X / 2
	local wide = RIGHT - LEFT
	-- Stone at the foot, and boards over it, each a hair in front of the shadow under the one above.
	local function clad(from: number, to: number, bottom: number, top: number)
		local length, middle = to - from, (from + to) / 2
		kit:box(
			"Siding",
			V(0.12, top - bottom, length),
			C(FRONT - 0.02, (bottom + top) / 2, middle),
			SIDING_DARK,
			M.Wood
		)
		local step = if phone then 2.6 else 1.15
		local y = bottom
		while y < top - 0.05 do
			local tall = math.min(step, top - y)
			kit:box(
				"Siding",
				V(0.1, tall - 0.07, length),
				C(FRONT - 0.12, y + tall / 2, middle) * A(0, 0, 0.05),
				SIDING,
				M.Wood,
				SMALL
			)
			y += tall
		end
	end
	kit:box(
		"Foundation",
		V(0.4, 0.9, wide),
		C(FRONT - 0.1, GROUND + 0.45, (LEFT + RIGHT) / 2),
		STONE,
		M.Slate
	)
	clad(LEFT, RIGHT, 0.4, low - 0.3)
	clad(LEFT, far - 0.35, low - 0.3, high + 0.35)
	clad(near + 0.35, RIGHT, low - 0.3, high + 0.35)
	clad(LEFT, RIGHT, high + 0.35, EAVE)
	kit:box(
		"House Side",
		V(1, EAVE, RIGHT - 11),
		C(FRONT + 0.6, EAVE / 2, (RIGHT + 11) / 2),
		SIDING_DARK,
		M.Wood
	)
	for _, z in { LEFT, RIGHT } do
		kit:box("Corner Board", V(0.34, EAVE, 0.5), C(FRONT - 0.12, EAVE / 2, z), TRIM, M.Wood)
	end
	-- Round the window, outside: a casing, a sill, shutters.
	for _, side in { { near + 0.18, 1 }, { far - 0.18, -1 } } do
		kit:box("Outer Casing", V(0.22, size.Y + 0.4, 0.36), C(FRONT - 0.2, window.Y, side[1]), TRIM, M.Wood)
		kit:box(
			"Shutter",
			V(0.14, size.Y + 0.3, 1.3),
			C(FRONT - 0.26, window.Y, side[1] + side[2] * 0.86),
			rgb(52, 74, 76),
			M.WoodPlanks
		)
	end
	kit:box("Outer Casing", V(0.24, 0.4, size.X + 0.8), C(FRONT - 0.2, high + 0.2, window.Z), TRIM, M.Wood)
	kit:box("Outer Sill", V(0.6, 0.18, size.X + 1), C(FRONT - 0.3, low - 0.09, window.Z), TRIM, M.Wood)
	-- A second window, of a room where nobody is.
	kit:box(
		"Dark Window",
		V(0.1, 3.6, 3),
		C(FRONT - 0.2, 5.4, 10.5),
		rgb(18, 22, 30),
		M.Glass,
		{ shine = 0.1 }
	)
	kit:box("Outer Casing", V(0.24, 0.3, 3.7), C(FRONT - 0.24, 7.35, 10.5), TRIM, M.Wood, SMALL)
	kit:box("Outer Casing", V(0.34, 0.2, 3.8), C(FRONT - 0.26, 3.5, 10.5), TRIM, M.Wood, SMALL)
	for _, z in if phone then { 0 } else { -1.68, 0, 1.68 } do
		kit:box(
			"Outer Casing",
			V(0.22, 3.7, if z == 0 then 0.14 else 0.3),
			C(FRONT - 0.24, 5.4, 10.5 + z),
			TRIM,
			M.Wood,
			SMALL
		)
	end

	-- The gable: a wall that narrows to the ridge.
	local half = wide / 2
	local middle = (LEFT + RIGHT) / 2
	kit:wedge(
		"Gable",
		V(1, RISE, half),
		C(FRONT + 0.4, EAVE + RISE / 2, middle - half / 2),
		SIDING,
		M.WoodPlanks
	)
	kit:wedge(
		"Gable",
		V(1, RISE, half),
		C(FRONT + 0.4, EAVE + RISE / 2, middle + half / 2) * A(0, math.pi, 0),
		SIDING,
		M.WoodPlanks
	)
	kit:post(
		"Attic Window",
		0.14,
		2,
		C(FRONT - 0.1, EAVE + 3.6, middle) * A(0, 0, math.pi / 2),
		TRIM,
		M.Wood,
		SMALL
	)
	kit:post(
		"Attic Window",
		0.18,
		1.6,
		C(FRONT - 0.12, EAVE + 3.6, middle) * A(0, 0, math.pi / 2),
		rgb(18, 22, 30),
		M.Glass,
		{ shine = 0.1, shadow = false }
	)
end

-- What hangs over it.
local function roof(kit)
	local wide = RIGHT - LEFT
	local half, middle = wide / 2, (LEFT + RIGHT) / 2
	local slope = math.atan2(RISE, half)
	local long = math.sqrt(RISE * RISE + half * half) + 1.6
	for _, side in { -1, 1 } do
		local at = C(FRONT + 6, EAVE + RISE / 2 + 0.1, middle + side * (half / 2 + 0.5))
			* A(side * slope, 0, 0)
		kit:box("Roof", V(15, 0.4, long), at, ROOF, M.Slate)
		kit:box("Barge Board", V(0.22, 0.7, long), at * C(-7.55, -0.1, 0), TRIM, M.Wood)
	end
	kit:rod(
		"Gutter",
		wide + 0.8,
		0.36,
		C(FRONT - 0.5, EAVE - 0.05, middle) * A(0, math.pi / 2, 0),
		TRIM,
		M.Metal
	)
	kit:post("Downpipe", EAVE + 0.2, 0.26, C(FRONT - 0.4, EAVE / 2 - 0.2, RIGHT - 0.5), TRIM, M.Metal)
	kit:box("Chimney", V(2.2, 6.5, 2), C(FRONT + 7, EAVE + 7, middle + 7), rgb(120, 66, 50), M.Brick)
end

--[[ The bed under the window, and what grows in it. Where the bicycle or the cans by the wall are meshes the bushes
     stand where the meshes' own do, clear of them. ]]
local function bushes(kit, phone: boolean)
	local ends = if kit:has("Bicycle") then 7 else 10
	kit:box(
		"Flower Bed",
		V(2.6, 0.5, ends + 8),
		C(FRONT - 1.5, GROUND + 0.2, ends / 2 - 4),
		rgb(56, 42, 32),
		M.Ground
	)
	for index, row in
		{
			{ -8.4, 2.6 },
			{ -6.9, 1.9 },
			{ 2.6, 2.1 },
			{ 4.7, 2.9 },
			if kit:has("Bicycle") then { 6.05, 1.7 } else { 7.6, 2.4 },
			if kit:has("Bin") then { 16.3, 2.2 } else { 13.6, 3 },
		}
	do
		if not phone or index % 2 == 0 then
			local green = if index % 2 == 0 then rgb(52, 74, 46) else rgb(62, 84, 50)
			kit:egg(
				"Bush",
				V(row[2], row[2] * 0.95, row[2] * 1.15),
				C(FRONT - 1.6, GROUND + row[2] * 0.42, row[1]),
				green,
				M.LeafyGrass
			)
		end
	end
end

local function porch(kit, door: Vector3, phone: boolean, out)
	-- Along the TV's wall, from the corner of the house to past the door.
	local own, model = kit:group("Porch")
	out.porch = model
	-- The wall behind it, round the door. (The mesh of the house has it.)
	if not kit:has("House") then
		local left, right, over = door.X - 1.9, door.X + 1.9, 8.1
		own:box("House Side", V(left + 14, 10.9, 0.3), C((left - 14) / 2, 5.45, -12.2), SIDING, M.WoodPlanks)
		own:box(
			"House Side",
			V(13.6 - right, 10.9, 0.3),
			C((right + 13.6) / 2, 5.45, -12.2),
			SIDING,
			M.WoodPlanks
		)
		own:box(
			"House Side",
			V(3.8, 10.9 - over, 0.3),
			C(door.X, (10.9 + over) / 2, -12.2),
			SIDING,
			M.WoodPlanks
		)
	end
	own:thing("Porch", CFrame.identity, function(set)
		set:box("Porch Floor", V(27, 0.44, 6), C(-0.6, GROUND + 0.24, -15.1), WOOD, M.WoodPlanks)
		set:box("Porch Roof", V(28.4, 0.36, 7), C(-0.6, 9.1, -15.3) * A(-0.14, 0, 0), ROOF, M.Slate)
		set:box("Porch Beam", V(27.6, 0.6, 0.4), C(-0.6, 8.3, -17.8), TRIM, M.Wood)
		set:box("Porch Beam", V(0.4, 0.6, 5.6), C(-14.2, 8.3, -15.1), TRIM, M.Wood)
		for _, x in if phone then { -14, -0.8, 12.4 } else { -14, -7.4, -0.8, 5.6, 12.4 } do
			set:box("Porch Post", V(0.5, 8.2, 0.5), C(x, 4, -17.8), TRIM, M.Wood)
		end
		set:box("Porch Rail", V(26, 0.2, 0.3), C(-0.8, 2.7, -17.8), TRIM, M.Wood)
		set:box("Porch Rail", V(26, 0.16, 0.2), C(-0.8, 0.6, -17.8), TRIM, M.Wood, SMALL)
		for index = 0, if phone then 5 else 9 do
			set:box(
				"Baluster",
				V(0.14, 2, 0.14),
				C(-13.2 + index * (if phone then 1.2 else 1.05), 1.65, -17.8),
				TRIM,
				M.Wood,
				SMALL
			)
		end
		-- The steps come down at the street's end of it, with the path from the sidewalk.
		set:box("Porch Step", V(1.4, 0.3, 4.4), C(-14.7, GROUND + 0.1, -15.1), WOOD, M.WoodPlanks)
	end)
	-- (The mesh has a board for the number: then only the number is there, a little before it, or the two would flicker.)
	local plate = own:box(
		"House Number",
		V(1.1, 0.7, 0.08),
		C(if kit:has("Porch") then -14.36 else -14.34, 5.7, -12.9) * A(0, math.pi / 2, 0),
		INK,
		M.Wood,
		{ clear = if kit:has("Porch") then 1 else 0, shadow = false }
	)
	kit:drawing(plate, Enum.NormalId.Front, 70, function(gui)
		if kit:has("Porch") then
			gui.LightInfluence = 0.5 -- (that board faces no lamp)
		end
		kit.words(gui, "42", 10, 4, 80, 92, rgb(236, 206, 140))
	end)
	-- The light over the door: a lantern.
	out.porchLight =
		own:box("Porch Lamp", V(0.36, 0.6, 0.36), C(-8.6, 7.35, -13), rgb(255, 206, 130), M.Neon, SMALL)
	own:thing("PorchLantern", CFrame.identity, function(set)
		set:box("Porch Lantern", V(0.5, 0.1, 0.5), C(-8.6, 7.7, -13), INK, M.Metal, SMALL)
		set:box("Porch Lantern", V(0.46, 0.08, 0.46), C(-8.6, 7, -13), INK, M.Metal, SMALL)
	end)
	if kit:has("Bench") or not phone then
		own:thing("Bench", CFrame.identity, function(set)
			set:box("Bench", V(3.4, 0.16, 1.2), C(-10.6, 1.5, -13.4), WOOD, M.Wood)
			set:box("Bench", V(3.4, 1.3, 0.14), C(-10.6, 2.2, -12.8), WOOD, M.Wood)
			set:box(
				"Bench",
				V(3, 1.4, 0.9),
				C(-10.6, 0.7, -13.4),
				WOOD:Lerp(Color3.new(), 0.4),
				M.Wood,
				SMALL
			)
		end)
	end
end

local function bicycle(own)
	local PAINT = rgb(176, 60, 46)
	for _, x in { -1.25, 1.25 } do
		for index = 0, 6 do
			local turn = index / 7 * math.pi * 2
			own:box(
				"Tire",
				V(0.78, 0.1, 0.1),
				C(x, 0.85, 0) * A(0, 0, turn) * C(0, 0.8, 0),
				INK,
				M.Rubber,
				SMALL
			)
		end
	end
	for _, row in
		{
			{ V(-1.25, 0.85, 0), V(-0.15, 0.85, 0) },
			{ V(-1.25, 0.85, 0), V(-0.55, 1.9, 0) },
			{ V(-0.55, 2.05, 0), V(-0.15, 0.85, 0) },
			{ V(-0.52, 1.85, 0), V(0.85, 1.95, 0) },
			{ V(-0.15, 0.85, 0), V(0.88, 1.75, 0) },
			{ V(1.25, 0.85, 0), V(0.8, 2.4, 0) },
		}
	do
		own:run("Bicycle", row[1], row[2], 0.1, PAINT, M.Metal, SMALL)
	end
	own:egg("Saddle", V(0.62, 0.16, 0.3), C(-0.6, 2.12, 0), INK, M.Leather, SMALL)
	own:rod("Handlebar", 1.1, 0.08, C(0.8, 2.42, 0) * A(0, math.pi / 2, 0), INK, M.Metal, SMALL)
end

local function yard(kit, phone: boolean)
	kit:thing("Path", CFrame.identity, function(own)
		for index = 0, if phone then 4 else 7 do
			local step = if phone then 2.7 else 1.75
			own:box(
				"Path",
				V(step - 0.24, 0.1, 2.5 - (index % 2) * 0.24),
				C(-16.6 - index * step, GROUND + 0.04, -15.1 + (index % 3 - 1) * 0.12),
				STONE,
				M.Slate,
				SMALL
			)
		end
	end)
	-- By the path.
	kit:thing("Mailbox", C(-29, GROUND, -12.6), function(own)
		own:box("Mailbox Post", V(0.26, 3.1, 0.26), C(0, 1.55, 0), WOOD, M.Wood)
		own:box("Mailbox", V(1.5, 0.5, 0.7), C(0, 3.35, 0), rgb(56, 78, 96), M.Metal)
		own:rod("Mailbox", 1.5, 0.7, C(0, 3.6, 0), rgb(56, 78, 96), M.Metal)
		own:box("Mailbox Flag", V(0.08, 0.6, 0.06), C(0.3, 3.9, -0.4), rgb(190, 50, 40), M.Metal, SMALL)
		own:box("Mailbox Flag", V(0.34, 0.22, 0.06), C(0.44, 4.1, -0.4), rgb(190, 50, 40), M.Metal, SMALL)
	end)
end

--[[ The front with what stands against it. Only the first shot sees it, and Room takes it out after that one. What stays
     is the house itself where it is a mesh: that one is also the wall the front door is in (`out.house`). ]]
local function front(kit, where, phone: boolean, out)
	local own, model = kit:group("House Front")
	out.houseFront = model
	if kit:has("House") then
		out.house = kit:thing("House", CFrame.identity, function() end)
	else
		own:thing("House", CFrame.identity, function(set)
			wall(set, where.Window, where.WindowSize, phone)
		end)
	end
	own:thing("Roof", CFrame.identity, roof)
	own:thing("Bushes", CFrame.identity, function(set)
		bushes(set, phone)
	end)
	if kit:has("Bicycle") or not phone then
		own:thing("Bicycle", C(-15.4, GROUND + 0.02, 8.6) * A(0, math.pi / 2, 0) * A(-0.16, 0, 0), bicycle)
	end
	if kit:has("Bin") then
		own:stand("Bin")
	end
end

-- ── trees, poles, the lamp ──────────────────────────────────────────────────

--[[ A tree in December: a trunk, and branches that fork once. ]]
local function tree(own, tall: number, seed: number, branches: number)
	local bark = rgb(58, 48, 42)
	local random = Random.new(seed)
	own:run("Trunk", V(0, -0.4, 0), V(0.25, tall * 0.5, 0.1), tall * 0.062, bark, M.Wood)
	own:run("Trunk", V(0.25, tall * 0.49, 0.1), V(-0.1, tall * 0.8, 0), tall * 0.042, bark, M.Wood)
	for index = 1, branches do
		local turn = index * 2.4 + random:NextNumber(-0.3, 0.3)
		local from = V(0.15, tall * (0.36 + 0.42 * index / branches), 0.05)
		local reach = tall * random:NextNumber(0.2, 0.32)
		local mid = from + V(math.cos(turn) * reach, reach * 0.62, math.sin(turn) * reach)
		own:run("Branch", from, mid, tall * 0.02, bark, M.Wood)
		own:run(
			"Twig",
			mid,
			mid + V(math.cos(turn + 0.5) * reach * 0.7, reach * 0.62, math.sin(turn + 0.5) * reach * 0.7),
			tall * 0.011,
			bark,
			M.Wood,
			SMALL
		)
	end
end

local function pole(kit, at: Vector3)
	if kit:put("Pole", C(at)) then
		return
	end
	kit:post("Pole", 19, 0.62, C(at + V(0, 9.5, 0)), rgb(70, 56, 46), M.Wood)
	kit:box("Pole Arm", V(4.4, 0.3, 0.3), C(at + V(0, 17.6, 0)), rgb(70, 56, 46), M.Wood)
end

-- From one pole to the other, each wire sagging in the middle.
local function wires(kit)
	-- Where they are tied: to the mesh's insulators, or along the top of the arm.
	local tie = if kit:has("Pole") then V(0, 18.2, 0.33) else V(0, 17.8, 0)
	local from = POLE_NEAR + tie
	local to = V(from.X, from.Y, POLE_FAR + tie.Z)
	local low = from:Lerp(to, 0.5) - V(0, 1.5, 0)
	for _, x in { -1.9, 1.9 } do
		local aside = V(x, 0, 0)
		kit:run("Power Line", from + aside, low + aside, 0.07, INK, M.SmoothPlastic, SMALL)
		kit:run("Power Line", low + aside, to + aside, 0.07, INK, M.SmoothPlastic, SMALL)
	end
end

local function lamp(kit, spot: Vector3, out)
	-- The post stands at the curb and its arm reaches over him. On this side of him it is out of the first shot's way.
	local STEEL = rgb(64, 70, 70)
	local foot = V(-33.9, GROUND, spot.Z + 4)
	local head = V(spot.X - 0.2, 13.4, spot.Z)
	kit:thing("Lamp", CFrame.identity, function(own)
		own:post("Lamp Post", 0.9, 0.86, C(foot + V(0, 0.45, 0)), STEEL, M.Metal)
		own:post("Lamp Post", 13, 0.42, C(foot + V(0, 6.5, 0)), STEEL, M.Metal)
		own:run("Lamp Arm", foot + V(0, 12.8, 0), foot:Lerp(head, 0.45) + V(0, 7.6, 0), 0.26, STEEL, M.Metal)
		own:run(
			"Lamp Arm",
			foot:Lerp(head, 0.45) + V(0, 7.6, 0),
			head + V(0.4, 0.3, 0.6),
			0.24,
			STEEL,
			M.Metal
		)
		own:box("Lamp Head", V(1.1, 0.36, 1.7), C(head) * A(0, 0.6, 0), STEEL, M.Metal)
	end)
	out.lampGlass = kit:box(
		"Lamp Glass",
		V(0.8, 0.12, 1.3),
		C(head - V(0, 0.22, 0)) * A(0, 0.6, 0),
		rgb(255, 214, 150),
		M.Neon,
		SMALL
	)
	-- What it lights of the rain: a cone, brighter toward the top.
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, bottom.Name = "Lamp Top", "Lamp Bottom"
	top.Position = V(0, -0.1, 0)
	bottom.Position = V(0, -(head.Y - GROUND) + 0.6, 0)
	top.Parent, bottom.Parent = out.lampGlass, out.lampGlass
	local cone = Instance.new("Beam")
	cone.Name = "Lamp Cone"
	cone.Attachment0, cone.Attachment1 = top, bottom
	cone.Width0, cone.Width1 = 1.4, 13
	cone.FaceCamera = true
	cone.Segments = 1
	cone.Color = ColorSequence.new(rgb(255, 206, 140))
	cone.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(0.4, 0.76),
		NumberSequenceKeypoint.new(1, 0.94),
	})
	cone.LightEmission = 1
	cone.LightInfluence = 0
	cone.Parent = out.lampGlass
	out.cones = SoftShaft.fill(cone, 10)
	table.insert(out.cones, cone)
	-- Its light on the wet road: a long pale smear toward whoever looks.
	out.smear = kit:egg(
		"Lamp On The Road",
		V(10, 0.02, 4.4),
		C(spot.X - 4.4, GROUND - 0.09, spot.Z),
		rgb(255, 196, 120),
		M.Neon,
		{ clear = 0.88, shadow = false }
	)
end

-- ── the houses across ───────────────────────────────────────────────────────

local PANE_DARK = rgb(16, 20, 28)

--[[ The two there are as meshes, each good for two houses. Their windows are holes: `y`, `z`, how wide and how high.
     The game's panes stand in them, behind the bars and the curtains. ]]
local HOLES = {
	HomeA = { { 4.8, -5.4, 4.2, 3.2 }, { 4.8, 6.2, 3, 3.2 } },
	HomeB = { { 4.6, -5.2, 3.4, 3.2 }, { 4.6, 5.3, 3.4, 3.2 }, { 10, -4.6, 2.6, 2.6 }, { 10, 4.6, 2.6, 2.6 } },
}
local PANE_BACK = -0.22

-- What the light of one window does on the wet road.
local function shimmer(own, z: number, wide: number, color: Color3)
	return own:egg(
		"House Light",
		V(13, 0.02, wide * 0.13),
		C(24, 0.41 - 0.5 + 0.0, z),
		color,
		M.Neon,
		{ clear = 0.94, shadow = false }
	)
end

--[[ The same house as a mesh, in its own paint (`tint` over the pictures), or nil where there is none. In each hole is
     the pane of the window that `windows` has there, and a dark one where it has none. ]]
local function home(own, name: string, tint: Color3, wide: number, windows)
	local parts = own:put(name, CFrame.identity)
	if not parts then
		return nil
	end
	for _, each in parts do
		local look = each.part:FindFirstChildOfClass("SurfaceAppearance")
		if look then
			look.Color = tint
		end
	end
	local lit = {}
	local first = nil
	for _, hole in HOLES[name] do
		local y, z, w, h = hole[1], hole[2], hole[3], hole[4]
		local row: any = nil
		for _, window in windows do
			if math.abs(window.y - y) < 1 and window.z * z > 0 then
				row = window
			end
		end
		local color = row and row.color
		local pane = own:box(
			"House Window",
			V(0.06, h, w),
			C(PANE_BACK, y, z),
			color or PANE_DARK,
			if color then M.Neon else M.Glass,
			SMALL
		)
		if color then
			table.insert(lit, { pane = pane, color = color, tv = row.tv == true })
		end
		if row == windows[1] then
			first = z
		end
	end
	return { lit = lit, glow = shimmer(own, first or windows[1].z, wide, windows[1].color or PANE_DARK) }
end

--[[ One house, its front to +X. Its lit windows are handed back, with the color each has while somebody is up.
     `as` is the mesh that can stand there, and its paint. ]]
local function house(
	kit,
	as: { any },
	z: number,
	wide: number,
	high: number,
	paint: Color3,
	windows,
	phone: boolean
)
	local own = kit:within(C(FAR, GROUND, z))
	local whole = home(own, as[1], as[2], wide, windows)
	if whole then
		return whole
	end
	own:box("House", V(12, high, wide), C(-6, high / 2, 0), paint, M.WoodPlanks)
	local rise = wide * 0.3
	for _, side in { -1, 1 } do
		own:wedge(
			"House Roof",
			V(12.6, rise, wide / 2 + 0.7),
			C(-6, high + rise / 2, side * (wide / 4 + 0.35)) * A(0, if side < 0 then 0 else math.pi, 0),
			ROOF,
			M.Slate
		)
	end
	own:box("House Eave", V(0.4, 0.4, wide + 1.2), C(0.2, high, 0), TRIM, M.Wood, SMALL)
	local door = wide * 0.06
	own:box("House Door", V(0.16, 5.4, 2.6), C(0.06, 3.1, door), rgb(70, 46, 40), M.Wood, SMALL)
	if not phone then
		own:box("House Awning", V(1.8, 0.24, 4.4), C(0.8, 6.3, door) * A(0, 0, -0.2), ROOF, M.Slate, SMALL)
		own:box(
			"House Chimney",
			V(1.6, 4, 1.6),
			C(-6, high + rise + 0.2, wide * 0.24),
			rgb(100, 58, 46),
			M.Brick
		)
	end
	local lit = {}
	for index, row in windows do
		local at = C(0.05, row.y, row.z)
		local w, h = row.w or 3, row.h or 3.2
		if not phone then
			own:box("House Casing", V(0.16, h + 0.5, w + 0.5), at, TRIM, M.Wood, SMALL)
		end
		local pane = own:box(
			"House Window",
			V(0.2, h, w),
			at * C(0.02, 0, 0),
			row.color or PANE_DARK,
			if row.color then M.Neon else M.Glass,
			SMALL
		)
		if not phone then
			own:box("House Bar", V(0.26, h, 0.12), at * C(0.02, 0, 0), TRIM, M.Wood, SMALL)
			if row.color and index % 2 == 1 then
				own:box(
					"House Curtain",
					V(0.24, h, w * 0.26),
					at * C(0.03, 0, -w * 0.37),
					row.color:Lerp(rgb(80, 40, 30), 0.6),
					M.Fabric,
					SMALL
				)
			end
		end
		if row.color then
			table.insert(lit, { pane = pane, color = row.color, tv = row.tv == true })
		end
	end
	return { lit = lit, glow = shimmer(own, windows[1].z, wide, windows[1].color or PANE_DARK) }
end

local WARM, HONEY, PALE, BLUE = rgb(255, 190, 104), rgb(255, 172, 84), rgb(255, 222, 168), rgb(120, 156, 224)

local function across(kit, phone: boolean, out)
	out.houses = {
		house(kit, { "HomeA", Color3.new(0.909, 0.881, 0.958) }, -36, 19, 9.6, rgb(120, 104, 92), {
			{ y = 4.8, z = -5.4, w = 4, color = WARM },
			{ y = 4.8, z = 6.2, color = HONEY },
		}, phone),
		house(kit, { "HomeB", Color3.new(0.926, 1, 1) }, -12, 17, 13.4, rgb(100, 112, 122), {
			{ y = 4.6, z = 5.4, w = 3.8, color = BLUE, tv = true },
			{ y = 4.6, z = -5, color = WARM },
			{ y = 10, z = -4.6, w = 2.6, h = 2.6, color = PALE },
			{ y = 10, z = 4.6, w = 2.6, h = 2.6 },
		}, phone),
		house(kit, { "HomeA", Color3.new(1, 1, 1) }, 13, 18, 9.8, rgb(132, 118, 96), {
			{ y = 4.8, z = -5.4, w = 4.4, color = HONEY },
			{ y = 4.8, z = 6.2, color = BLUE, tv = true },
		}, phone),
		house(kit, { "HomeB", Color3.new(1, 0.821, 0.738) }, 38, 18, 13, rgb(108, 92, 90), {
			{ y = 4.6, z = -5, w = 3.8, color = WARM },
			{ y = 10, z = 4, w = 2.6, h = 2.6, color = HONEY },
			{ y = 4.6, z = 5.6 },
		}, phone),
	}
end

-- ── cars ────────────────────────────────────────────────────────────────────

--[[ A plain sedan, its nose to -Z, its wheels on the ground at 0. ]]
local function car(kit, paint: Color3, second: Color3)
	kit:box("Car", V(5.6, 1.5, 13.4), C(0, 1.7, 0), paint, M.SmoothPlastic, { shine = 0.06 })
	kit:rod("Car", 5.5, 1.3, C(0, 1.75, -6.6), paint, M.SmoothPlastic, SMALL)
	kit:rod("Car", 5.5, 1.3, C(0, 1.75, 6.6), paint, M.SmoothPlastic, SMALL)
	kit:box("Car Side", V(5.68, 0.9, 5.4), C(0, 1.95, 0.4), second, M.SmoothPlastic, SMALL)
	kit:box("Car Roof", V(4.7, 0.24, 4.4), C(0, 4.1, 0.9), paint, M.SmoothPlastic)
	kit:box("Car Windows", V(4.8, 1.6, 4.2), C(0, 3.2, 0.9), GLASS, M.Glass, { shine = 0.1 })
	kit:wedge("Car Window", V(4.7, 1.6, 2), C(0, 3.2, -2.1), GLASS, M.Glass, { shine = 0.1 })
	kit:wedge(
		"Car Window",
		V(4.7, 1.6, 1.8),
		C(0, 3.2, 3.8) * A(0, math.pi, 0),
		GLASS,
		M.Glass,
		{ shine = 0.1 }
	)
	for _, x in { -1, 1 } do
		for _, z in { -4.2, 4.2 } do
			kit:rod("Wheel", 0.7, 2.1, C(x * 2.5, 1.05, z), INK, M.Rubber)
		end
	end
	kit:box("Bumper", V(5.7, 0.4, 0.4), C(0, 1.1, -7.1), INK, M.SmoothPlastic, SMALL)
	kit:box("Bumper", V(5.7, 0.4, 0.4), C(0, 1.1, 7.1), INK, M.SmoothPlastic, SMALL)
end

local TAIL_LIT, TAIL_OUT = rgb(214, 30, 22), rgb(96, 24, 20)
local HEAD_LIT, HEAD_OUT = rgb(255, 240, 210), rgb(196, 200, 196)

--[[ What belongs to a car's body as a mesh: its glass, dark but not so dark that the seats behind it are gone, and its
     lamps. Any of it that did not come is there as a plain block in the same place. ]]
local function glaze(own, name: string)
	local sheet = own:put(name, CFrame.identity, M.SmoothPlastic, GLASS)
	if not sheet then
		sheet = {
			{ part = own:box("Car Windows", V(4.5, 1, 4.6), C(0, 3.36, 0.9), GLASS, M.SmoothPlastic, SMALL) },
		}
	end
	for _, each in sheet do
		each.part.Transparency = 0.35
		each.part.Reflectance = 0.1
	end
end

local function pair(own, name: string, size: Vector3, at: Vector3, color: Color3, lit: boolean): { BasePart }
	local parts = {}
	-- (What is off keeps its pictures: ribs and a frame.)
	for _, each in own:put(name, CFrame.identity, if lit then M.Neon else nil, color) or {} do
		table.insert(parts, each.part)
	end
	if #parts == 0 then
		for _, side in { -1, 1 } do
			local spot = C(at.X * side, at.Y, at.Z)
			local material = if lit then M.Neon else M.SmoothPlastic
			table.insert(parts, own:box("Car Lamp", size, spot, color, material, SMALL))
		end
	end
	return parts
end

local function lamps(own, lit: boolean): { BasePart }
	pair(own, "TailLamps", V(1.1, 0.44, 0.14), V(1.76, 2.14, 6.95), if lit then TAIL_LIT else TAIL_OUT, lit)
	return pair(own, "HeadLamps", V(1, 0.4, 0.14), V(1.7, 1.99, -7), if lit then HEAD_LIT else HEAD_OUT, lit)
end

local function parked(kit, phone: boolean)
	local own = kit:within(C(-37.6, GROUND - 0.12, 17) * A(0, 0.02, 0))
	if own:put("Sedan", CFrame.identity) then
		glaze(own, "CarGlass")
		lamps(own, false)
		return
	elseif phone then
		return
	end
	car(own, rgb(74, 92, 88), rgb(66, 82, 78))
	for _, x in { -2, 2 } do
		own:box("Tail Light", V(0.9, 0.36, 0.1), C(x, 1.95, 7.24), TAIL_OUT, M.SmoothPlastic, SMALL)
		own:box("Head Light", V(0.9, 0.4, 0.1), C(x, 1.95, -7.24), HEAD_OUT, M.Glass, SMALL)
	end
end

local function patrol(kit, phone: boolean, out)
	-- The car that comes, and stays if there is no wreck.
	local whole, wholeModel = kit:group("Patrol Car")
	out.patrol = { model = wholeModel, at = kit.at }
	if whole:put("Patrol", CFrame.identity) then
		glaze(whole, "CarGlass")
		out.beams = lamps(whole, true)
	else
		car(whole, rgb(30, 32, 38), rgb(206, 206, 200))
		whole:box("Light Bar", V(3.6, 0.2, 0.7), C(0, 4.32, 0.9), INK, M.SmoothPlastic, SMALL)
		out.beams = {}
		for _, x in { -2, 2 } do
			table.insert(
				out.beams,
				whole:box("Head Light", V(0.9, 0.42, 0.12), C(x, 1.95, -7.24), HEAD_LIT, M.Neon, SMALL)
			)
		end
	end
	-- What is left of it.
	if kit:has("PatrolWreck") then
		local wreck, wreckModel = kit:group("Patrol Wreck")
		out.wreck = { model = wreckModel, at = kit.at }
		wreck:put("PatrolWreck", CFrame.identity)
		glaze(wreck, "WreckGlass")
		pair(wreck, "TailLamps", V(1.1, 0.44, 0.14), V(1.76, 2.14, 6.95), TAIL_LIT, true)
	end
	-- And what is on it before and after.
	local own, model = kit:group("Patrol Lights")
	out.patrolLights = { model = model, at = kit.at }
	local function lens(name: string, x: number, color: Color3): BasePart
		local meshed = kit:has("Patrol") or kit:has("PatrolWreck")
		local made = if meshed then own:put(name, CFrame.identity, M.Neon, color) else nil
		return if made
			then made[1].part
			else own:box("Light Bar", V(1.5, 0.42, 0.66), C(x, 4.6, 0.9), color, M.Neon, SMALL)
	end
	out.bar = {
		red = lens("BarRed", -0.95, rgb(255, 40, 30)),
		blue = lens("BarBlue", 0.95, rgb(40, 90, 255)),
	}
	-- What burns, once it does. The emitters hang on a plate over the hood.
	local plate = own:box(
		"Fire",
		V(4.2, 0.4, 3.4),
		C(0, 2.8, -4.4),
		INK,
		M.SmoothPlastic,
		{ clear = 1, shadow = false }
	)
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Flames"
	fire.Texture = "rbxasset://textures/particles/fire_main.dds"
	-- (That picture is a thin, torn flame: it takes many of them, one over the other, to be a fire from across the road.)
	fire.Rate = if phone then 24 else 56
	fire.Lifetime = NumberRange.new(0.7, 1.3)
	fire.Speed = NumberRange.new(4, 7.5)
	fire.SpreadAngle = Vector2.new(12, 12)
	fire.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.4, 4),
		NumberSequenceKeypoint.new(1, 0.6),
	})
	fire.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.3, 0.05),
		NumberSequenceKeypoint.new(1, 1),
	})
	fire.Color = ColorSequence.new(rgb(255, 196, 96), rgb(226, 70, 20))
	fire.Brightness = 2.5
	fire.LightEmission = 1
	fire.LightInfluence = 0
	fire.Enabled = false
	fire.Parent = plate
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Rate = if phone then 6 else 12
	smoke.Lifetime = NumberRange.new(2.4, 4)
	smoke.Speed = NumberRange.new(5, 7)
	smoke.SpreadAngle = Vector2.new(12, 12)
	smoke.Acceleration = V(1.6, 0, 0.8)
	smoke.Size = NumberSequence.new(2.5, 8)
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Color = ColorSequence.new(rgb(70, 52, 44), rgb(26, 26, 30))
	smoke.LightInfluence = 0.4
	smoke.Enabled = false
	smoke.Parent = plate
	out.fire = { fire, smoke }
	-- And what the flames come out of. It is there whatever a small screen leaves out of the rest.
	out.embers = own:egg(
		"Embers",
		V(2.6, 1.7, 2.2),
		C(0, 2.5, -4.6),
		rgb(255, 122, 34),
		M.Neon,
		{ clear = 1, shadow = false }
	)
end

-- ── the rain ────────────────────────────────────────────────────────────────

local function rain(kit, phone: boolean)
	local cloud =
		kit:box("Rain", V(40, 1, 56), C(-35, 21, -3), INK, M.SmoothPlastic, { clear = 1, shadow = false })
	local fall = Instance.new("ParticleEmitter")
	fall.Name = "Rain"
	fall.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fall.Rate = if phone then 260 else 700
	fall.Lifetime = NumberRange.new(0.42, 0.48)
	fall.Speed = NumberRange.new(46, 52)
	fall.EmissionDirection = Enum.NormalId.Bottom
	fall.SpreadAngle = Vector2.new(2, 2)
	fall.Acceleration = V(5, 0, 2)
	-- (Negative: this orientation lays the picture's WIDTH along the fall. Pulled the other way, it rains dashes.)
	fall.Orientation = Enum.ParticleOrientation.VelocityParallel
	fall.Size = NumberSequence.new(0.34)
	fall.Squash = NumberSequence.new(-3)
	fall.Transparency = NumberSequence.new(0.62)
	fall.Color = ColorSequence.new(rgb(170, 190, 214))
	fall.LightEmission = 0.25
	fall.LightInfluence = 0.55
	fall.Parent = cloud
	-- And where it lands on the road.
	local wet = kit:box(
		"Splash",
		V(17, 0.1, 40),
		C(-39, GROUND + 0.1, -3),
		INK,
		M.SmoothPlastic,
		{ clear = 1, shadow = false }
	)
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "Splash"
	splash.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splash.Rate = if phone then 30 else 90
	splash.Lifetime = NumberRange.new(0.14, 0.22)
	splash.Speed = NumberRange.new(2, 4)
	splash.SpreadAngle = Vector2.new(50, 50)
	splash.Size = NumberSequence.new(0.1, 0.22)
	splash.Transparency = NumberSequence.new(0.5, 1)
	splash.Color = ColorSequence.new(rgb(190, 206, 224))
	splash.LightInfluence = 0.6
	splash.Parent = wet
end

-- ── all of it ───────────────────────────────────────────────────────────────

--[[ `out` is given what moves or lights: porch, houseFront, house, porchLight, lampGlass, cones, smear, houses, patrol,
     wreck, patrolLights, bar, beams, fire, embers. ]]
function Street.build(kit, options, where, out)
	local phone = options.phone
	ground(kit, phone)
	front(kit, where, phone, out)
	porch(kit, where.Door, phone, out)
	yard(kit, phone)
	lamp(kit, where.Street, out)
	across(kit, phone, out)
	kit:thing("Tree", C(-24.5, GROUND, 9.5), function(own)
		tree(own, 17, 5, if phone then 4 else 7)
	end)
	pole(kit, POLE_NEAR)
	pole(kit, V(POLE_NEAR.X, POLE_NEAR.Y, POLE_FAR))
	wires(kit)
	if kit:has("Hydrant") then
		kit:stand("Hydrant")
	end
	parked(kit, phone)
	patrol(kit, phone, out)
	rain(kit, phone)
end

-- ── the way of the car ──────────────────────────────────────────────────────

local LANE = -44.4 -- it passes the parked one on this line
local SPEED = 46
-- From here on it is on its way out of the lane: a bend that ends turned as it comes to rest.
local BEND = 2 * (LANE - REST.X) / math.tan(REST_TURN)

--[[ Where the patrol car is at `t`, in the room's frame: far off, coming, and then where it stopped. ]]
function Street.patrolAt(t: number, near: number, crash: number): CFrame
	local left = (crash - math.clamp(t, near, crash)) * SPEED
	local bent = math.clamp(1 - left / BEND, 0, 1)
	local at = C(
		LANE + (REST.X - LANE) * bent * bent,
		GROUND - 0.12 + (REST.Y - GROUND + 0.12) * bent * bent,
		REST.Z + left
	) * A(0, math.atan(math.tan(REST_TURN) * bent), 0) * A(0, 0, REST_LEAN * bent * bent)
	-- Into the pole: its tail comes up, over the front wheels, and drops.
	local since = math.clamp((t - crash) / 0.35, 0, 1)
	return at * C(0, 0, -4.2) * A(-0.12 * math.sin(since * math.pi), 0, 0) * C(0, 0, 4.2)
end

--[[ The same, and which of two cars is there, if there is a wreck besides the one that comes: where that is which is on
     both, where the first is and where the second is. ]]
function Street.carsAt(t: number, near: number, crash: number, wreck: boolean): (CFrame, CFrame, CFrame)
	local where = Street.patrolAt(t, near, crash)
	local gone = wreck and t >= crash
	return where, if gone then AWAY else where, if gone then where else AWAY
end

-- In the car's own frame: over what burns, and beside that, on the side that is seen from the window.
Street.HOOD = V(0, 5, -4.4)
Street.BESIDE = V(3, 4.8, -4.4)

return Street
