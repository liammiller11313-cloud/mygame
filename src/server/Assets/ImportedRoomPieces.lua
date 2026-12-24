--!strict
--[[
	ImportedRoomPieces — the living room modeled in Blender for the Campaign's film, as numbers.

	models/pack_room.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs and in the room's own frame (Shared/Config/IntroConfig, Room), as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`hinge`    a point on the line it turns about, and `axis` which way that line runs
	`origin`   only on what has a frame of its own, because it is held: where that frame's 0, 0, 0 lies in the file
	`rest`     where that frame is, and turned how, when it lies in the room and nobody holds it
	`grip`     in its own frame, the middle of the hand that holds it
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	hinge: Vector3?,
	axis: Vector3?,
	origin: Vector3?,
	rest: CFrame?,
	grip: Vector3?,
}

local PIECES: { [string]: Piece } = {
	LR_Armchair = {
		center = V(-9.3612, 1.8469, 4.9942),
		size = V(4.9544, 3.6937, 4.4044),
	},
	LR_Boots = {
		center = V(12.15, 0.6075, -7.1),
		size = V(1.3, 1.145, 3.6),
	},
	LR_Cabinet = {
		center = V(5.22, 1.2149, -10.0446),
		size = V(2.32, 2.4222, 1.8091),
	},
	LR_Calendar = {
		center = V(5.102, 6.5627, -10.8734),
		size = V(1.17, 1.7535, 0.265),
	},
	LR_Cans = {
		center = V(-0.7046, 1.8411, -1.4136),
		size = V(4.769, 0.6983, 2.2925),
	},
	LR_ChainLink = {
		center = V(6.86, 4.8, -10.92),
		size = V(0.2327, 0.1143, 0.035),
		origin = V(6.86, 4.8, -10.92),
		rest = CFrame.new(6.86, 4.8, -10.92),
	},
	LR_Clock = {
		center = V(-12.884, 7, 5.2),
		size = V(0.232, 1.76, 1.76),
	},
	LR_CoatA = {
		center = V(12.6445, 4.6544, -8.2386),
		size = V(0.6525, 2.6511, 1.3999),
	},
	LR_CoatB = {
		center = V(12.6972, 4.3346, -6.9205),
		size = V(0.5394, 2.9788, 1.482),
	},
	LR_CoatC = {
		center = V(12.6867, 4.7327, -5.6602),
		size = V(0.5626, 2.6822, 1.5198),
	},
	LR_CoatRack = {
		center = V(12.7651, 6.3225, -7),
		size = V(0.4699, 1.145, 3.9),
	},
	LR_CoffeeTable = {
		center = V(0, 0.9829, -1.6),
		size = V(6.2, 1.9423, 2.7),
	},
	LR_Controller = {
		center = V(-2.046, 0.8927, -5.1707),
		size = V(1.8475, 1.7463, 7.0843),
	},
	LR_Couch = {
		center = V(0.0085, 1.6159, 3.8078),
		size = V(11.6293, 3.2318, 3.0116),
	},
	LR_Counter = {
		center = V(19.35, 2.1411, 9.8791),
		size = V(4.5, 4.2822, 2.0818),
	},
	LR_CurtainL = {
		center = V(-12.4055, 4.4614, -2.5),
		size = V(1.1909, 7.4135, 11.25),
		hinge = V(-12.38, 8.02, -2.5),
		axis = V(0, 0, 1),
	},
	LR_CurtainLBlown = {
		center = V(-11.1513, 4.5218, -2.5),
		size = V(3.6992, 7.2927, 11.25),
		hinge = V(-12.38, 8.02, -2.5),
		axis = V(0, 0, 1),
	},
	LR_CurtainR = {
		center = V(-12.2285, 4.4428, -6.6304),
		size = V(0.8324, 7.3797, 2.2846),
		hinge = V(-12.38, 8.02, -2.5),
		axis = V(0, 0, 1),
	},
	LR_CurtainRBlown = {
		center = V(-11.6114, 4.465, -6.4618),
		size = V(1.9072, 7.3353, 2.5287),
		hinge = V(-12.38, 8.02, -2.5),
		axis = V(0, 0, 1),
	},
	LR_DoorCasing = {
		center = V(8.7813, 4.2475, -11.34),
		size = V(5.4025, 8.495, 1.44),
	},
	LR_DoorMat = {
		center = V(8.5, 0.0647, -9.65),
		size = V(3.4555, 0.1277, 2.0011),
	},
	LR_FloorCushionA = {
		center = V(-4.9873, 0.3482, -0.8949),
		size = V(2.9714, 0.5466, 2.988),
	},
	LR_FloorCushionB = {
		center = V(5.0125, 0.3448, -0.9088),
		size = V(3.0451, 0.5398, 2.9341),
	},
	LR_FrameA = {
		center = V(-0.2, 6.5623, 10.9375),
		size = V(3.2869, 2.4236, 0.125),
	},
	LR_FrameB = {
		center = V(-6.4, 6.3663, 10.9375),
		size = V(2.3775, 1.916, 0.125),
	},
	LR_FrameC = {
		center = V(2.85, 6.9134, 10.9375),
		size = V(1.8028, 2.3215, 0.125),
	},
	LR_FrameD = {
		center = V(-3.1, 6.775, 10.9375),
		size = V(1.6473, 1.7972, 0.125),
	},
	LR_FrameE = {
		center = V(5.3, 6.6632, 10.9375),
		size = V(1.7948, 1.9213, 0.125),
	},
	LR_Fridge = {
		center = V(15.75, 3.7, 9.6795),
		size = V(2.7, 7.4, 2.441),
	},
	LR_FrontDoor = {
		center = V(8.497, 3.95, -11.3175),
		size = V(3.674, 7.84, 1.085),
		hinge = V(10.3, 0, -11.32),
		axis = V(0, 1, 0),
	},
	LR_Kernel = {
		center = V(1.9485, 1.5806, -0.7557),
		size = V(0.1459, 0.1483, 0.1572),
		origin = V(1.95, 1.572, -0.75),
		rest = CFrame.new(1.95, 1.572, -0.75),
	},
	LR_KitchenCasing = {
		center = V(13.31, 4.2475, 6.1),
		size = V(1.38, 8.495, 7.44),
	},
	LR_KitchenGlow = {
		center = V(18.75, 5.405, 10.25),
		size = V(2.48, 0.07, 0.31),
	},
	LR_KitchenLamp = {
		center = V(18.75, 5.2875, 10.242),
		size = V(2.59, 0.435, 0.436),
	},
	LR_LampShade = {
		center = V(-11.6, 3.7304, 8.1),
		size = V(1.452, 1.0729, 1.452),
	},
	LR_Magazine = {
		center = V(-2.17, 1.5801, -0.9589),
		size = V(0.9647, 0.1576, 1.1417),
	},
	LR_Pendant = {
		center = V(0, 8.8765, -1),
		size = V(0.87, 2.253, 0.87),
	},
	LR_PillowA = {
		center = V(-4.1032, 1.9558, 3.4452),
		size = V(1.6631, 1.6015, 1.0458),
	},
	LR_PillowB = {
		center = V(4.1322, 1.9522, 3.442),
		size = V(1.7093, 1.6023, 1.0167),
	},
	LR_PizzaBox = {
		center = V(-0.6257, 0.976, -2.5576),
		size = V(2.6691, 1.7829, 4.2324),
	},
	LR_Plant = {
		center = V(-12.8322, 2.9785, -4.9923),
		size = V(1.5826, 1.3569, 1.6021),
	},
	LR_Popcorn = {
		center = V(2.1505, 2.0927, -2.1459),
		size = V(1.0292, 0.3255, 1.0523),
		origin = V(2.15, 1.5, -2.15),
		rest = CFrame.new(2.15, 1.5, -2.15),
	},
	LR_PopcornBowl = {
		center = V(2.15, 1.753, -2.15),
		size = V(1.1298, 0.506, 1.136),
		origin = V(2.15, 1.5, -2.15),
		rest = CFrame.new(2.15, 1.5, -2.15),
		grip = V(0, 0.1, 0),
	},
	LR_Remote = {
		center = V(0.95, 1.572, -0.756),
		size = V(0.34, 0.142, 0.992),
		origin = V(0.95, 1.553, -0.75),
		rest = CFrame.new(0.95, 1.553, -0.75) * CFrame.Angles(0, 0.35, 0),
		grip = V(0, 0, 0.18),
	},
	LR_Rug = {
		center = V(0.0252, 0.1148, -2.2009),
		size = V(16.3775, 0.2297, 9.6876),
	},
	LR_Shelf = {
		center = V(-8.6, 3.402, -10.2775),
		size = V(3.48, 6.804, 1.445),
	},
	LR_TableLamp = {
		center = V(-11.5, 2.2385, 8.2),
		size = V(2.01, 4.433, 2.01),
	},
	LR_Throw = {
		center = V(5.3428, 1.4856, 3.5959),
		size = V(1.4394, 2.1319, 1.7325),
	},
	LR_Torch = {
		center = V(6.6, 0.3, 1.5603),
		size = V(0.504, 0.504, 1.4067),
		origin = V(6.6, 0.3, 1.6),
		rest = CFrame.new(6.6, 0.3, 1.6) * CFrame.Angles(0, 0.9, 0) * CFrame.Angles(-0.083776, 0, 0),
		grip = V(0, 0, 0.1),
	},
	LR_Tv = {
		center = V(0, 4.0475, -10.1375),
		size = V(7.6, 4.7549, 1.135),
	},
	LR_TvBench = {
		center = V(-0.79, 1.1897, -9.8181),
		size = V(9.58, 2.3658, 2.2638),
	},
	LR_UmbrellaStand = {
		center = V(12.1433, 1.8033, -10.1),
		size = V(1.0425, 3.6065, 0.949),
	},
	LR_WallCabinets = {
		center = V(19.35, 5.47, 10.3735),
		size = V(4.6, 4.7, 1.243),
	},
	LR_Wally = {
		center = V(5.166, 2.6262, -10.1665),
		size = V(2.278, 3.0124, 1.8883),
	},
	LR_WallyBelly = {
		center = V(4.9555, 3.0074, -9.6908),
		size = V(0.7881, 0.8033, 0.6265),
	},
	LR_WallyShine = {
		center = V(4.9454, 3.8923, -9.5038),
		size = V(0.4222, 0.0532, 0.0705),
	},
	LR_WindowFrame = {
		center = V(-13.1375, 4.8375, -2.5),
		size = V(1.705, 6.115, 8.24),
	},
	LR_WindowSash = {
		center = V(-13.4762, 4.795, -0.415),
		size = V(0.3175, 4.57, 2.486),
		hinge = V(-13.55, 4.8, 0.8),
		axis = V(0, 1, 0),
	},
}

return table.freeze({ File = "LivingRoom-1.glb", Pieces = PIECES })
