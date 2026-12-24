--!nonstrict
--[[
	RoomFurniture — what the living room of THE LAST QUIET NIGHT is lived in with: the couch
	and the armchair, the rug and its cushions, the coffee table and what was for dinner, the
	TV on its bench, and Wally on the low cabinet.

	── WHERE EVERYBODY SITS ────────────────────────────────────────────────────
	    1, 2, 3   the couch: the middle, its left and its right as one sits on it
	    4         the armchair, left of the couch, turned to the TV
	    5, 6      floor cushions at the two ends of the table: in front of the couch, but beside
	              the line from anybody's eyes to the TV
	    7, 8      standing behind the couch, between the heads, near enough to lean on it
	Couch seats are 3.2 apart: an R6 body is 4 across with its arms at its sides, and Cast folds
	them in. A seat is as high as a leg is from the knee down, its front edge 0.65 before the hips,
	because an avatar's knees are not much further out than that, and its back 1.1 behind them.

	── WHAT IS NOT HERE ────────────────────────────────────────────────────────
	The remote and the torch: CastProps has them, and lays them on room.marks.Remote and .Torch.
]]

local C, A, V = CFrame.new, CFrame.Angles, Vector3.new
local M = Enum.Material
local rgb = Color3.fromRGB

local SEAT_STEP = 3.2
local EDGE, REACH = 0.65, 1.1 -- a seat's front edge before the hips, and its back behind them

local COUCH = rgb(62, 88, 92)
local COUCH_LIGHT = rgb(74, 102, 105)
local COUCH_DARK = rgb(46, 66, 70)
local WOOD = rgb(112, 70, 40)
local WOOD_DARK = rgb(78, 47, 28)
local WOOD_PALE = rgb(156, 108, 66)
local BLACK = rgb(20, 20, 22)
local INK = rgb(30, 30, 34)
local BRASS = rgb(190, 146, 62)
local MUSTARD = rgb(206, 150, 54)
local MUSTARD_DARK = rgb(176, 122, 40)
local CREAM = rgb(230, 216, 186)
local RED = rgb(150, 44, 36)
local NAVY = rgb(40, 46, 66)
local METAL = rgb(170, 172, 176)

local SMALL = { shadow = false }

local RoomFurniture = {}

-- ── soft things ─────────────────────────────────────────────────────────────

--[[ A cushion that has been sat on for years: flat, with a roll along its front edge and a crown. `size` is its whole
     size, and its middle is at `at`. ]]
local function cushion(
	kit,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	crown: Color3,
	plump: number
)
	local own = kit:within(at)
	local roll = size.Y * 0.98
	own:box(name, V(size.X - 0.06, size.Y * 0.94, size.Z - roll / 2), C(0, 0, roll / 4), color, M.Fabric)
	own:rod(name, size.X - 0.06, roll, C(0, 0, -size.Z / 2 + roll / 2), color, M.Fabric)
	own:egg(
		name,
		V(size.X * 0.98, plump, size.Z * 0.98),
		C(0, size.Y * 0.47 - plump * 0.1, 0),
		crown,
		M.Fabric,
		SMALL
	)
end

local function pillow(own, phone: boolean, color: Color3, stripe: Color3?)
	own:egg("Pillow", V(1.5, 1.5, 0.66), C(), color, M.Fabric)
	-- Four corners, so it is a pillow and not a pebble.
	for _, x in { -1, 1 } do
		for _, y in if phone then {} else { -1, 1 } do
			own:egg("Pillow", V(0.64, 0.64, 0.24), C(x * 0.46, y * 0.46, 0), color, M.Fabric, SMALL)
		end
	end
	if stripe then
		own:egg("Pillow", V(0.5, 1.52, 0.68), C(), stripe, M.Fabric, SMALL)
	end
end

-- ── the couch ───────────────────────────────────────────────────────────────

local function couch(kit, where: Vector3, phone: boolean, seats)
	-- Its own frame: on the floor under the middle seat, front to -Z.
	local at = C(where.X, 0, where.Z)
	local top = where.Y
	local inner = SEAT_STEP * 3 + 0.1
	local BACK = 3.2
	kit:thing("Couch", at, function(own)
		own:box("Couch Base", V(inner + 1.4, 0.5, 2.6), C(0, 0.5, 0.82), COUCH_DARK, M.Fabric)
		own:box(
			"Couch Back",
			V(inner + 0.5, BACK - 0.9, 0.56),
			C(0, 1.78, 1.86) * A(0.08, 0, 0),
			COUCH_DARK,
			M.Fabric
		)
		own:rod("Couch Back", inner + 0.5, 0.64, C(0, BACK - 0.32, 1.95), COUCH, M.Fabric)
		for _, x in { -1, 1 } do
			for _, z in { -0.3, 1.9 } do
				own:post(
					"Couch Foot",
					0.28,
					0.26,
					C(x * (inner / 2 + 0.3), 0.14, z),
					WOOD_DARK,
					M.Wood,
					SMALL
				)
			end
			-- An arm: a box, a roll on it, and the round front of the roll.
			local side = own:within(C(x * (inner / 2 + 0.42), 0, 0.78))
			side:box("Couch Arm", V(0.8, 1.55, 2.7), C(0, 1.05, 0), COUCH, M.Fabric)
			side:rod("Couch Arm", 2.76, 0.96, C(0, 1.92, 0) * A(0, math.pi / 2, 0), COUCH_LIGHT, M.Fabric)
			side:rod(
				"Couch Arm",
				0.08,
				0.64,
				C(0, 1.92, -1.38) * A(0, math.pi / 2, 0),
				COUCH_DARK,
				M.Fabric,
				SMALL
			)
		end
		for index = -1, 1 do
			local x = index * SEAT_STEP
			-- Each has been sat in differently.
			local tilt = index * 0.012
			cushion(
				own,
				"Couch Seat",
				V(SEAT_STEP - 0.04, 0.54, REACH + EDGE + 0.35),
				C(x, top - 0.27, (REACH - EDGE + 0.35) / 2) * A(0, tilt, 0),
				COUCH,
				COUCH_LIGHT,
				0.16
			)
			local back = C(x, top + 0.93, REACH + 0.32) * A(0.12, 0, tilt * 2) * A(-math.pi / 2, 0, 0)
			cushion(own, "Couch Pillow", V(SEAT_STEP - 0.1, 0.6, 1.8), back, COUCH, COUCH_LIGHT, 0.26)
		end
	end)

	-- A knitted throw over the arm by the kitchen, slipping off to the front.
	kit:thing("Throw", at * C(inner / 2 + 0.42, 0, 0.6), function(own)
		own:rod("Throw", 1.6, 1.06, C(0, 1.92, 0) * A(0, math.pi / 2, 0), MUSTARD, M.Fabric)
		own:box("Throw", V(0.1, 1.2, 1.6), C(0.5, 1.34, 0.02) * A(0, 0, 0.05), MUSTARD, M.Fabric)
		own:box("Throw", V(0.09, 0.5, 1.5), C(-0.49, 1.7, 0) * A(0, 0, -0.03), MUSTARD, M.Fabric, SMALL)
		for index, z in if phone then { 0 } else { -0.5, 0, 0.5 } do
			local color = if phone or index == 2 then CREAM else MUSTARD_DARK
			own:rod("Throw Stripe", 0.16, 1.08, C(0, 1.92, z) * A(0, math.pi / 2, 0), color, M.Fabric, SMALL)
			own:box(
				"Throw Stripe",
				V(0.11, 1.2, 0.16),
				C(0.505, 1.34, z) * A(0, 0, 0.05),
				color,
				M.Fabric,
				SMALL
			)
		end
	end)
	kit:thing("PillowA", at * C(-inner / 2 + 0.56, top + 0.66, 0.86) * A(0.32, 0.62, 0.12), function(own)
		pillow(own, phone, MUSTARD)
	end)
	kit:thing("PillowB", at * C(inner / 2 - 0.5, top + 0.66, 0.92) * A(0.34, -0.55, -0.16), function(own)
		pillow(own, phone, RED, CREAM)
	end)

	for index, x in { 0, -SEAT_STEP, SEAT_STEP } do
		seats[index] = { cframe = kit.at * C(where.X + x, top, where.Z), kind = "Couch" }
	end
	-- Its back ends 2.25 behind the hips, and whoever stands there leans on it.
	for index, side in { -1, 1 } do
		seats[6 + index] = {
			cframe = kit.at * C(where.X + side * SEAT_STEP * 0.95, 0, where.Z + 3.85) * A(0, side * 0.1, 0),
			kind = "Stand",
		}
	end
end

local function armchair(kit, at: CFrame, top: number, phone: boolean, seats)
	local body, light, dark = rgb(128, 70, 40), rgb(146, 84, 50), rgb(98, 52, 30)
	kit:thing("Armchair", at, function(own)
		own:box("Armchair", V(3.7, 0.5, 2.6), C(0, 0.5, 0.8), dark, M.Leather)
		own:box("Armchair Back", V(3, 2.7, 0.56), C(0, 1.95, 1.8) * A(0.12, 0, 0), dark, M.Leather)
		own:rod("Armchair Back", 3, 0.7, C(0, 3.35, 1.98), light, M.Leather)
		for _, x in { -1, 1 } do
			own:box("Armchair Arm", V(0.66, 1.4, 2.6), C(x * 1.68, 1.1, 0.74), body, M.Leather)
			own:rod(
				"Armchair Arm",
				2.66,
				0.84,
				C(x * 1.68, 1.86, 0.74) * A(0, math.pi / 2, 0),
				light,
				M.Leather
			)
			own:rod(
				"Armchair Arm",
				0.06,
				0.56,
				C(x * 1.68, 1.86, -0.6) * A(0, math.pi / 2, 0),
				dark,
				M.Leather,
				SMALL
			)
			for _, z in if phone then { -0.3 } else { -0.3, 1.8 } do
				own:post("Armchair Foot", 0.28, 0.26, C(x * 1.5, 0.14, z), WOOD_DARK, M.Wood, SMALL)
			end
		end
		cushion(
			own,
			"Armchair Seat",
			V(2.66, 0.54, REACH + EDGE + 0.3),
			C(0, top - 0.27, (REACH - EDGE + 0.3) / 2),
			body,
			light,
			0.16
		)
		cushion(
			own,
			"Armchair Pillow",
			V(2.6, 0.6, 1.9),
			C(0, top + 1, REACH + 0.3) * A(0.14, 0, 0) * A(-math.pi / 2, 0, 0),
			body,
			light,
			0.24
		)
		-- A tear in the leather, taped over.
		if not phone then
			own:box(
				"Tape",
				V(0.7, 0.03, 0.22),
				C(1.68, 2.29, 0.05) * A(0, 0.5, 0),
				rgb(150, 150, 152),
				M.Fabric,
				SMALL
			)
			own:box(
				"Tape",
				V(0.66, 0.03, 0.2),
				C(1.68, 2.295, 0.1) * A(0, -0.6, 0),
				rgb(160, 160, 162),
				M.Fabric,
				SMALL
			)
		end
	end)
	seats[4] = { cframe = kit.at * at * C(0, top, 0), kind = "Chair" }
end

-- ── the floor ───────────────────────────────────────────────────────────────

local function rug(kit, phone: boolean, seats)
	kit:thing("Rug", C(0, 0, -2.2), function(own)
		local function layer(x: number, z: number, y: number, color: Color3)
			own:box("Rug", V(x, 0.03, z), C(0, y, 0), color, M.Fabric, SMALL)
		end
		layer(16.2, 9.3, 0.015, CREAM) -- the fringe at the two ends
		layer(15.6, 9.6, 0.03, NAVY)
		layer(14.8, 8.8, 0.045, CREAM)
		layer(14.4, 8.4, 0.06, rgb(122, 40, 34))
		layer(12.6, 6.6, 0.075, NAVY)
		layer(12.2, 6.2, 0.09, rgb(140, 52, 42))
		if phone then
			return
		end
		-- Diamonds down the middle, and small ones in the border.
		for _, x in { -4.1, 0, 4.1 } do
			own:box("Rug", V(2.7, 0.03, 2.7), C(x, 0.105, 0) * A(0, math.pi / 4, 0), CREAM, M.Fabric, SMALL)
			own:box("Rug", V(2.3, 0.03, 2.3), C(x, 0.12, 0) * A(0, math.pi / 4, 0), NAVY, M.Fabric, SMALL)
			own:box(
				"Rug",
				V(0.7, 0.03, 0.7),
				C(x, 0.075, 3.75) * A(0, math.pi / 4, 0),
				MUSTARD,
				M.Fabric,
				SMALL
			)
			own:box(
				"Rug",
				V(0.7, 0.03, 0.7),
				C(x, 0.075, -3.75) * A(0, math.pi / 4, 0),
				MUSTARD,
				M.Fabric,
				SMALL
			)
		end
	end)
	for index, x in { -5, 5 } do
		local color = if index == 1 then rgb(74, 92, 124) else rgb(150, 92, 52)
		local at = C(x, 0, -0.9) * A(0, -x * 0.03, 0)
		kit:thing(if index == 1 then "FloorCushionA" else "FloorCushionB", at, function(own)
			own:egg("Floor Cushion", V(3, 0.6, 2.9), C(0, 0.36, 0), color, M.Fabric)
			own:post(
				"Floor Cushion",
				0.3,
				2.66,
				C(0, 0.25, 0),
				color:Lerp(Color3.new(), 0.2),
				M.Fabric,
				SMALL
			)
		end)
		seats[4 + index] = { cframe = kit.at * at * C(0, 0.56, 0.1), kind = "Rug" }
	end
end

-- ── the coffee table ────────────────────────────────────────────────────────

local function pizza(own, phone: boolean)
	local CARD, CARD_IN = rgb(196, 162, 116), rgb(176, 138, 92)
	own:box("Pizza Box", V(2.2, 0.05, 2.2), C(0, 0.03, 0), CARD_IN, M.Cardboard)
	own:box("Pizza Box", V(0.05, 0.22, 2.2), C(1.09, 0.12, 0), CARD, M.Cardboard, SMALL)
	own:box("Pizza Box", V(0.05, 0.22, 2.2), C(-1.09, 0.12, 0), CARD, M.Cardboard, SMALL)
	own:box("Pizza Box", V(2.2, 0.22, 0.05), C(0, 0.12, 1.09), CARD, M.Cardboard, SMALL)
	-- The lid has been thrown wide open, and leans out over the end of the table.
	local lid = own:within(C(0, 0.2, -1.1) * A(-0.95, 0, 0))
	local top = lid:box("Pizza Lid", V(2.2, 2.16, 0.05), C(0, 1.08, 0), CARD, M.Cardboard)
	if not phone then
		own:drawing(top, Enum.NormalId.Front, 60, function(gui, brush)
			brush(22, 14, 56, 56, RED, 0, 0.5)
			brush(29, 21, 42, 42, rgb(236, 190, 92), 0, 0.5)
			own.words(gui, "HOT PIZZA", 10, 76, 80, 16, RED)
		end)
	end
	own:post("Pizza", 0.1, 1.98, C(0, 0.1, 0), rgb(186, 122, 60), M.Fabric)
	own:post("Pizza", 0.05, 1.74, C(0, 0.14, 0), rgb(232, 178, 74), M.SmoothPlastic, SMALL)
	-- What is eaten: the bottom of the box shows, greasy. Half a slice is a thin wedge lying down.
	local gap = own:within(C(0, 0.1, 0) * A(0, 2.75, 0))
	for _, side in { -1, 1 } do
		gap:wedge(
			"Eaten Slice",
			V(0.13, 0.46, 1.06),
			C(side * 0.23, 0, -0.53) * A(0, 0, side * math.pi / 2),
			rgb(158, 116, 70),
			M.Cardboard,
			SMALL
		)
	end
	for index = 1, if phone then 4 else 7 do
		local turn = 2.75 - math.pi / 2 + 0.8 + index * (math.pi * 2 - 1.4) / (if phone then 5 else 8)
		local far = if index % 2 == 0 then 0.36 else 0.64
		own:post(
			"Pepperoni",
			0.03,
			0.26,
			C(math.cos(turn) * far, 0.17, -math.sin(turn) * far),
			rgb(168, 52, 34),
			M.SmoothPlastic,
			SMALL
		)
	end
end

local function can(kit, at: CFrame, color: Color3, band: Color3)
	local own = kit:within(at)
	own:post("Soda Can", 0.62, 0.36, C(0, 0.33, 0), color, M.Metal)
	own:post("Soda Can", 0.1, 0.365, C(0, 0.38, 0), band, M.Metal, SMALL)
	own:post("Soda Can", 0.7, 0.3, C(0, 0.35, 0), METAL, M.Metal, SMALL)
end

local function coffee(kit, where: Vector3, phone: boolean, out)
	-- The frame of everything on it: the middle of the top.
	local at = C(where)
	kit:thing("CoffeeTable", at, function(own)
		own:box("Coffee Table", V(6.2, 0.16, 2.7), C(0, -0.08, 0), WOOD, M.Wood)
		own:box("Coffee Table", V(5.9, 0.2, 2.4), C(0, -0.24, 0), WOOD_DARK, M.Wood)
		own:box("Coffee Table", V(5.4, 0.1, 2), C(0, -1.08, 0), WOOD, M.Wood)
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				own:box("Table Leg", V(0.24, 1.2, 0.24), C(x * 2.75, -0.9, z * 1.05), WOOD_DARK, M.Wood)
			end
		end
		if not phone then
			-- A ring somebody's glass has left, and board games and old magazines on the shelf below.
			own:post("Ring", 0.012, 0.42, C(1.9, 0.004, 0.1), rgb(92, 56, 32), M.Wood, SMALL)
			own:post("Ring", 0.012, 0.34, C(1.9, 0.007, 0.1), WOOD, M.Wood, SMALL)
			own:box(
				"Board Game",
				V(1.7, 0.24, 1.2),
				C(-1.3, -0.91, 0) * A(0, 0.08, 0),
				rgb(48, 84, 122),
				M.Cardboard,
				SMALL
			)
			own:box(
				"Board Game",
				V(1.5, 0.2, 1.1),
				C(-1.25, -0.69, 0.02) * A(0, -0.1, 0),
				rgb(170, 60, 44),
				M.Cardboard,
				SMALL
			)
			own:box(
				"Magazines",
				V(0.9, 0.18, 1.2),
				C(1.2, -0.94, 0.05) * A(0, 0.2, 0),
				CREAM,
				M.SmoothPlastic,
				SMALL
			)
		end
	end)

	-- At the left end, and its lid open that way: anywhere else it stands between somebody and the TV.
	kit:thing("PizzaBox", at * C(-1.78, 0, -0.08) * A(0, math.pi / 2 + 0.08, 0), function(own)
		pizza(own, phone)
	end)
	kit:thing("Cans", at, function(own)
		can(own, C(1.02, 0, -0.86), rgb(176, 40, 36), CREAM)
		can(own, C(-0.2, 0, -0.78), rgb(38, 92, 140), rgb(214, 220, 226))
		-- One lies empty.
		can(
			own,
			C(0.28, 0.18, 0.98) * A(0, 0.35, 0) * A(0, 0, math.pi / 2) * C(0, -0.34, 0),
			rgb(60, 120, 66),
			CREAM
		)
	end)

	-- The big bowl, with more on the table than anybody would admit. As a mesh what is in it is a piece by itself.
	if kit:has("PopcornBowl") then
		kit:stand("Popcorn")
	end
	kit:thing("PopcornBowl", at * C(2.1, 0, -0.62), function(own)
		local PAINT = rgb(202, 62, 48)
		own:post("Bowl", 0.32, 0.84, C(0, 0.16, 0), PAINT, M.SmoothPlastic)
		own:post("Bowl", 0.2, 1.1, C(0, 0.4, 0), PAINT, M.SmoothPlastic)
		own:post("Bowl", 0.05, 1.16, C(0, 0.5, 0), rgb(232, 224, 208), M.SmoothPlastic, SMALL)
		own:egg("Popcorn", V(1.05, 0.5, 1.05), C(0, 0.52, 0), rgb(240, 218, 158), M.Fabric, SMALL)
		local many = if phone then 4 else 10
		for index = 1, many do
			local turn, far = index * 2.4, math.sqrt(index / many) * 0.44
			own:ball(
				"Popcorn",
				0.17 + (index % 3) * 0.035,
				C(math.cos(turn) * far, 0.76 - far * 0.32, math.sin(turn) * far),
				if index % 3 == 0 then rgb(246, 204, 110) else rgb(250, 238, 206),
				M.Fabric,
				SMALL
			)
		end
		if not phone then
			own:ball("Popcorn", 0.17, C(0.74, 0.07, 0.35), rgb(250, 238, 206), M.Fabric, SMALL)
			own:ball("Popcorn", 0.15, C(-0.8, 0.07, 0.5), rgb(250, 238, 206), M.Fabric, SMALL)
		end
	end)

	kit:thing("Controller", at * C(0.42, 0.1, 0.1) * A(0, 0.5, 0), function(own)
		local BODY = rgb(52, 54, 62)
		own:box("Controller", V(0.74, 0.17, 0.42), C(), BODY, M.SmoothPlastic)
		for _, side in { -1, 1 } do
			own:egg(
				"Controller",
				V(0.32, 0.22, 0.64),
				C(side * 0.34, -0.01, 0.12) * A(0, side * 0.3, 0),
				BODY,
				M.SmoothPlastic,
				SMALL
			)
			own:post(
				"Controller",
				0.1,
				0.15,
				C(side * 0.16, 0.12, 0.1),
				rgb(24, 24, 28),
				M.SmoothPlastic,
				SMALL
			)
		end
		for index, color in if phone then {} else { rgb(204, 70, 60), rgb(70, 130, 200) } do
			own:post(
				"Controller",
				0.04,
				0.1,
				C(0.16 + index * 0.07, 0.1, -0.16 + (index % 2) * 0.12),
				color,
				M.SmoothPlastic,
				SMALL
			)
		end
	end)

	kit:thing("Magazine", at * C(1.95, 0.03, 0.74) * A(0, -0.3, 0), function(own)
		local paper = own:box("Magazine", V(0.86, 0.05, 1.1), C(), rgb(196, 90, 60), M.SmoothPlastic, SMALL)
		if not phone then
			own:drawing(paper, Enum.NormalId.Top, 90, function(gui, brush)
				brush(0, 0, 100, 100, rgb(204, 96, 58))
				brush(14, 34, 72, 46, rgb(62, 92, 96))
				brush(30, 44, 40, 40, rgb(236, 196, 120), 0, 0.5)
				own.words(gui, "WEEKEND", 6, 5, 88, 22, CREAM)
				own.words(gui, "20 COZY MEALS", 8, 84, 84, 10, CREAM)
			end)
		end
	end)
	-- (The mesh of the table has one on it.)
	if not phone and not kit:has("CoffeeTable") then
		kit:thing("Mug", at * C(2.86, 0, 0.98), function(own)
			own:post("Mug", 0.42, 0.36, C(0, 0.21, 0), rgb(226, 222, 210), M.SmoothPlastic)
			own:post("Mug", 0.02, 0.29, C(0, 0.425, 0), rgb(62, 36, 22), M.SmoothPlastic, SMALL)
			own:rod(
				"Mug",
				0.07,
				0.3,
				C(-0.2, 0.22, 0) * A(0, math.pi / 2, 0),
				rgb(226, 222, 210),
				M.SmoothPlastic,
				SMALL
			)
		end)
	end
	-- Where the remote lies until somebody wants it (CastProps): on the table's near edge, within your reach.
	out.remoteAt = kit.at * at * C(1.02, 0.08, 0.72) * A(0, 0.3, 0)
end

-- ── the TV ──────────────────────────────────────────────────────────────────

local function television(kit, where, phone: boolean, out)
	local size = where.TvSize
	local w, h = size.X, size.Y
	-- Its own frame: the middle of the glass, front to the room.
	local at = C(where.Tv) * A(0, math.pi, 0)
	out.glass = kit:box("Glass", V(w, h, 0.1), at, rgb(12, 13, 16), M.SmoothPlastic, { shadow = false })
	kit:thing("Tv", at, function(own)
		own:box("TV Back", V(w + 0.3, h + 0.3, 0.3), C(0, 0, 0.21), BLACK, M.SmoothPlastic)
		for _, side in { -1, 1 } do
			own:box(
				"TV Bezel",
				V(w + 0.44, 0.2, 0.24),
				C(0, side * (h / 2 + 0.1) - (if side < 0 then 0.04 else 0), 0),
				INK,
				M.SmoothPlastic
			)
			own:box("TV Bezel", V(0.2, h + 0.2, 0.24), C(side * (w / 2 + 0.1), 0, 0), INK, M.SmoothPlastic)
			own:box("TV Foot", V(0.3, 0.34, 0.34), C(side * 2.3, -h / 2 - 0.3, 0.12), INK, M.Metal, SMALL)
			own:box("TV Foot", V(0.5, 0.07, 1.1), C(side * 2.3, -h / 2 - 0.44, 0.05), INK, M.Metal, SMALL)
		end
	end)
	out.standby = kit:box(
		"Standby",
		V(0.1, 0.05, 0.03),
		at * C(-w / 2 + 0.3, -h / 2 - 0.14, -0.13),
		rgb(214, 40, 32),
		M.Neon,
		SMALL
	)

	local bench = C(where.Tv.X, 0, -11)
	local top = where.Tv.Y - h / 2 - 0.47
	kit:thing("TvBench", bench, function(floor)
		-- A top, two ends, a shelf, and doors at the sides.
		floor:box("TV Bench", V(8, 0.16, 2), C(0, top - 0.08, 1.05), WOOD_PALE, M.Wood)
		floor:box("TV Bench", V(7.8, 0.14, 1.9), C(0, 0.3, 1.02), WOOD_PALE, M.Wood)
		floor:box("TV Bench", V(7.8, top - 0.3, 0.1), C(0, top / 2 + 0.1, 0.12), WOOD_DARK, M.Wood, SMALL)
		for _, x in { -3.86, -1.75, 1.75, 3.86 } do
			floor:box("TV Bench", V(0.14, top - 0.3, 1.9), C(x, top / 2 + 0.08, 1.02), WOOD_PALE, M.Wood)
		end
		for _, side in { -1, 1 } do
			floor:box(
				"Bench Door",
				V(1.96, top - 0.5, 0.08),
				C(side * 2.8, top / 2 + 0.09, 1.96),
				WOOD,
				M.Wood
			)
			floor:ball("Bench Knob", 0.14, C(side * 2.02, top / 2 + 0.12, 2.04), BRASS, M.Metal, SMALL)
			floor:box("Bench Foot", V(0.3, 0.24, 1.6), C(side * 3.4, 0.12, 1), WOOD_DARK, M.Wood, SMALL)
		end
		-- Between the doors: the console, and cases, one pulled half out.
		floor:box("Console", V(1.5, 0.3, 1.1), C(-0.75, 0.54, 1.1), rgb(34, 34, 40), M.SmoothPlastic, SMALL)
		floor:box("Console", V(1.5, 0.05, 1.12), C(-0.75, 0.6, 1.11), rgb(64, 66, 74), M.SmoothPlastic, SMALL)
		local colors =
			{ rgb(36, 98, 60), rgb(150, 44, 36), rgb(38, 62, 110), rgb(206, 150, 54), rgb(116, 60, 110) }
		for index = 1, if phone then 3 else 5 do
			floor:box(
				"Game Case",
				V(0.16, 0.76, 0.56),
				C(0.2 + index * 0.19, 0.76, 1.35 + (if index == 4 then 0.16 else 0))
					* A(0, 0, if index == 5 then 0.14 else 0),
				colors[index],
				M.SmoothPlastic,
				SMALL
			)
		end
		-- The router on the end of it, and the cords nobody has tidied.
		floor:box(
			"Router",
			V(0.8, 0.14, 0.6),
			C(-3.4, top + 0.07, 1.4),
			rgb(214, 212, 204),
			M.SmoothPlastic,
			SMALL
		)
		floor:post(
			"Router",
			0.62,
			0.06,
			C(-3.72, top + 0.42, 1.2) * A(0.1, 0, 0),
			rgb(214, 212, 204),
			M.SmoothPlastic,
			SMALL
		)
		if not phone then
			floor:post(
				"Router",
				0.62,
				0.06,
				C(-3.08, top + 0.42, 1.2) * A(0.1, 0, 0),
				rgb(214, 212, 204),
				M.SmoothPlastic,
				SMALL
			)
			floor:run("Cord", V(-4.02, 1.4, 0.5), V(-4.35, 0.3, 0.34), 0.07, BLACK, M.SmoothPlastic, SMALL)
			floor:run("Cord", V(-4.35, 0.3, 0.34), V(-5.1, 0.08, 0.6), 0.07, BLACK, M.SmoothPlastic, SMALL)
			floor:run("Cord", V(-5.1, 0.08, 0.6), V(-5.4, 1.05, 0.16), 0.07, BLACK, M.SmoothPlastic, SMALL)
			floor:box(
				"Outlet",
				V(0.34, 0.5, 0.06),
				C(-5.4, 1.15, 0.1),
				rgb(232, 226, 210),
				M.SmoothPlastic,
				SMALL
			)
			-- A photograph of the three of them, on the end by Wally.
			local photo = floor:within(C(3.35, top, 1.5) * A(0, -0.3, 0) * A(-0.16, 0, 0))
			photo:box("Photo", V(0.66, 0.84, 0.05), C(0, 0.43, 0), BRASS, M.Metal, SMALL)
			photo:drawing(
				photo:box(
					"Photo",
					V(0.54, 0.72, 0.03),
					C(0, 0.43, 0.025) * A(0, math.pi, 0),
					CREAM,
					M.SmoothPlastic,
					SMALL
				),
				Enum.NormalId.Front,
				90,
				function(_, brush)
					brush(0, 0, 100, 100, rgb(128, 164, 178))
					brush(0, 62, 100, 40, rgb(104, 128, 76))
					for index, tone in { rgb(196, 150, 118), rgb(150, 104, 74), rgb(226, 184, 150) } do
						brush(index * 26 - 15, 40, 20, 20, tone, 0, 0.5)
						brush(index * 26 - 19, 58, 28, 44, if index == 2 then MUSTARD else RED, 0, 0.25)
					end
				end
			)
		end
	end)
	-- Small lights, seen best once the big ones are gone.
	out.console = kit:box(
		"Console Light",
		V(0.2, 0.05, 0.03),
		bench * C(-1.25, 0.49, 1.665),
		rgb(70, 170, 255),
		M.Neon,
		SMALL
	)
	out.router = kit:box(
		"Router Light",
		V(0.07, 0.05, 0.03),
		bench * C(-3.3, top + 0.08, 1.71),
		rgb(96, 240, 120),
		M.Neon,
		SMALL
	)
end

-- ── Wally ───────────────────────────────────────────────────────────────────

local HIDE, HIDE_DARK, HIDE_PALE = rgb(132, 98, 78), rgb(104, 76, 60), rgb(176, 140, 114)
local IVORY, EYE = rgb(242, 236, 220), rgb(22, 20, 20)

--[[ Wally the Night-Light, the same one the round hides on its map (PickupModels, which is the server's): a walrus
     sitting up with his belly lit. `at` is what he sits on, and he looks along -Z of it. ]]
local function wally(kit, at: CFrame, phone: boolean, out)
	kit:thing("Wally", at, function(own)
		own:egg("Wally", V(1.3, 1.02, 1.5), C(0, 0.56, 0.18), HIDE)
		own:egg("Wally", V(1, 0.74, 0.9), C(0, 0.93, -0.02), HIDE)
		own:egg("Wally", V(0.86, 0.76, 0.8), C(0, 1.16, -0.18), HIDE)
		own:egg("Wally Nose", V(0.17, 0.12, 0.12), C(0, 1.17, -0.65), EYE, nil, SMALL)
		for _, side in { 1, -1 } do
			own:egg("Wally Muzzle", V(0.36, 0.3, 0.32), C(side * 0.15, 1.04, -0.54), HIDE_PALE)
			own:egg(
				"Wally Tusk",
				V(0.12, 0.46, 0.12),
				C(side * 0.14, 0.83, -0.62) * A(-0.1, 0, side * 0.07),
				IVORY
			)
			own:ball("Wally Eye", 0.13, C(side * 0.22, 1.3, -0.48), EYE, nil, SMALL)
			own:egg(
				"Wally Flipper",
				V(0.62, 0.16, 0.36),
				C(side * 0.66, 0.16, -0.2) * A(0, side * 0.42, side * -0.24),
				HIDE_DARK
			)
			own:egg(
				"Wally Tail",
				V(0.34, 0.12, 0.5),
				C(side * 0.21, 0.12, 0.78) * A(0, side * 0.45, 0),
				HIDE_DARK,
				nil,
				SMALL
			)
			for _, y in if phone then { 1.04 } else { 1.08, 1 } do
				own:rod(
					"Wally Whisker",
					0.3,
					0.03,
					C(side * 0.38, y, -0.6) * A(0, side * 0.35, side * (y - 1.04) * 3.5),
					IVORY,
					nil,
					SMALL
				)
			end
		end
	end)
	if not (kit:has("Wally") and kit:glow("WallyBelly", rgb(255, 214, 140))) then
		kit:ball("WallyBelly", 0.72, at * C(0, 0.38, -0.32), rgb(255, 214, 140), M.Neon, SMALL)
	end
	if kit:has("Wally") then
		-- What his eyes have of a light, on in the dark as well.
		kit:stand("WallyShine")
	end
	-- His light stands a little before him, so that it falls on his own face as well.
	out.wallyAt = kit:box(
		"Wally Light",
		V(0.1, 0.1, 0.1),
		at * C(0, 0.55, -1.5),
		IVORY,
		nil,
		{ clear = 1, shadow = false }
	)
end

local function cabinet(kit, where: Vector3, phone: boolean, out)
	local top = where.Y
	kit:thing("Cabinet", C(where.X + 0.02, 0, -11), function(own)
		own:box("Cabinet", V(1.92, 0.14, 1.8), C(0, top - 0.07, 0.96), WOOD, M.Wood)
		own:box("Cabinet", V(1.76, top - 0.34, 1.6), C(0, top / 2 + 0.03, 0.9), WOOD_DARK, M.Wood)
		for index = 0, 1 do
			local y = 0.72 + index * 0.92
			own:box("Drawer", V(1.54, 0.78, 0.06), C(0, y, 1.72), WOOD, M.Wood, SMALL)
			own:rod("Drawer Pull", 0.44, 0.08, C(0, y + 0.06, 1.8), BRASS, M.Metal, SMALL)
		end
		for _, side in { -1, 1 } do
			own:box("Cabinet Foot", V(0.16, 0.22, 1.4), C(side * 0.76, 0.11, 0.9), WOOD_DARK, M.Wood, SMALL)
		end
		-- A crocheted mat for him.
		own:post("Doily", 0.03, 1.5, C(0, top + 0.015, 0.95), CREAM, M.Fabric, SMALL)
	end)
	wally(kit, C(where.X, top + 0.03, where.Z + 0.06) * A(0, math.pi, 0), phone, out)
	-- His plug in the wall, and his cord to it.
	if kit:has("Wally") and kit:has("Cabinet") then
		return -- they have them
	end
	kit:box(
		"Outlet",
		V(0.34, 0.5, 0.06),
		C(where.X + 1.16, 1.15, -10.9),
		rgb(232, 226, 210),
		M.SmoothPlastic,
		SMALL
	)
	kit:box("Plug", V(0.2, 0.22, 0.24), C(where.X + 1.16, 1.24, -10.78), IVORY, M.SmoothPlastic, SMALL)
	kit:run(
		"Wally's Cord",
		V(where.X + 0.5, top + 0.05, -10.82),
		V(where.X + 1.06, top - 0.06, -10.82),
		0.05,
		IVORY,
		M.SmoothPlastic,
		SMALL
	)
	kit:run(
		"Wally's Cord",
		V(where.X + 1.06, top - 0.06, -10.82),
		V(where.X + 1.16, 1.3, -10.72),
		0.05,
		IVORY,
		M.SmoothPlastic,
		SMALL
	)
end

-- ── all of it ───────────────────────────────────────────────────────────────

function RoomFurniture.build(kit, options, where, out)
	local phone = options.phone
	local seats = {}
	couch(kit, where.Couch, phone, seats)
	armchair(kit, C(-9, 0, 4.4) * A(0, -0.55, 0), where.Couch.Y, phone, seats)
	rug(kit, phone, seats)
	coffee(kit, where.Table, phone, out)
	television(kit, where, phone, out)
	cabinet(kit, where.Wally, phone, out)
	-- The torch that is always there for a power cut lies on the floor by the end of the couch (CastProps).
	out.torchAt = kit.at * C(6.7, 0.16, 2) * A(0, 0.9, 0)
	out.seats = seats
end

return RoomFurniture
