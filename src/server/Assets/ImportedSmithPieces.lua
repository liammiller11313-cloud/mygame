--!strict
--[[
	ImportedSmithPieces — the workbench modeled in Blender, as numbers.

	models/pack_smith.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file, and the file has the bench's frame: its top at 0, x to the
	right, z toward whoever sits at it.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   only on what has a frame of its own: where that frame's 0, 0, 0 lies in the file
	and the points in it, in its own frame, by the names the game has for them (Shared/Util/SmithPieces)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	origin: Vector3?,
	Line: Vector3?,
	Lens: Vector3?,
	Glow: Vector3?,
	Hold: Vector3?,
	Foot: Vector3?,
	Neck: Vector3?,
}

local PIECES: { [string]: Piece } = {
	GC_Bulb = {
		center = V(-6.9089, -2.7966, 5.092),
		size = V(0.1821, 0.4068, 0.184),
		origin = V(-6.9089, -2.592, 5.092),
		Glow = V(0, -0.33, 0),
	},
	GC_Dice = {
		center = V(-6.357, -2.8029, 5.0737),
		size = V(0.2217, 0.3942, 0.1474),
		origin = V(-6.3562, -2.6047, 5.0745),
	},
	GC_DogTags = {
		center = V(-5.7624, -2.8135, 5.0193),
		size = V(0.2676, 0.3729, 0.0386),
		origin = V(-5.7711, -2.6259, 5.0188),
	},
	GC_Duck = {
		center = V(-5.1835, -2.7999, 5.1496),
		size = V(0.19, 0.4002, 0.2992),
		origin = V(-5.1835, -2.5986, 5.16),
	},
	GC_GoldWally = {
		center = V(-4.6199, -2.798, 5.1263),
		size = V(0.2373, 0.404, 0.2526),
		origin = V(-4.6199, -2.5949, 5.1349),
	},
	GC_LuckyRound = {
		center = V(-4.0997, -2.7981, 5.052),
		size = V(0.1029, 0.4038, 0.104),
		origin = V(-4.0997, -2.595, 5.052),
	},
	GC_RocketWally = {
		center = V(-3.5651, -2.7867, 5.0906),
		size = V(0.2662, 0.4267, 0.1811),
		origin = V(-3.5795, -2.5721, 5.0906),
	},
	GC_Wally = {
		center = V(-2.9633, -2.798, 5.1263),
		size = V(0.2373, 0.404, 0.2526),
		origin = V(-2.9633, -2.5949, 5.1349),
	},
	GP_Angled = {
		center = V(-2.4067, -2.8219, 5.3166),
		size = V(0.176, 0.3563, 0.6333),
		origin = V(-2.4067, -2.6437, 5.3173),
	},
	GP_Bolt = {
		center = V(-1.8025, -2.9393, 5.35),
		size = V(0.3324, 0.1215, 0.7),
		origin = V(-1.8243, -2.9385, 5.35),
	},
	GP_ButtPad = { center = V(-0.7863, -2.5, 5.075), size = V(1, 1, 0.15), origin = V(-0.7863, -2.5, 5) },
	GP_CheekRest = {
		center = V(0.5812, -2.9204, 5.3492),
		size = V(1.035, 0.1593, 0.6984),
		origin = V(0.5787, -3, 5.3492),
	},
	GP_Choke = { center = V(1.5487, -2.9, 5.15), size = V(0.2, 0.2, 0.3), origin = V(1.5487, -2.9, 5.3) },
	GP_Clamp = {
		center = V(2.2607, -2.7515, 5.08),
		size = V(0.524, 0.497, 0.16),
		origin = V(2.2607, -2.735, 5.08),
		Foot = V(0, -0.265, 0),
	},
	GP_Comp = {
		center = V(2.9507, -2.922, 5.21),
		size = V(0.156, 0.156, 0.42),
		origin = V(2.9507, -2.922, 5.42),
	},
	GP_FlashHider = {
		center = V(3.4441, -2.934, 5.17),
		size = V(0.1307, 0.132, 0.34),
		origin = V(3.4441, -2.934, 5.34),
	},
	GP_Holo = {
		center = V(3.9829, -2.77, 5.3053),
		size = V(0.247, 0.46, 0.6105),
		origin = V(3.9829, -3, 5.306),
		Line = V(0, 0.28, 0),
	},
	GP_Laser = {
		center = V(4.5563, -2.9, 5.21),
		size = V(0.1999, 0.2, 0.42),
		origin = V(4.5563, -2.8, 5.21),
		Lens = V(-0.043, -0.108, -0.205),
	},
	GP_Light = {
		center = V(5.1152, -2.87, 5.26),
		size = V(0.2178, 0.26, 0.52),
		origin = V(5.1152, -2.74, 5.26),
		Lens = V(0, -0.15, -0.25),
	},
	GP_LongMag = { center = V(6.074, -2.5, 5.5), size = V(1, 1, 1), origin = V(6.074, -2, 5.5) },
	GP_Prism = {
		center = V(-6.87, -2.78, 6.89),
		size = V(0.26, 0.44, 0.98),
		origin = V(-6.87, -3, 6.89),
		Line = V(0, 0.28, 0),
	},
	GP_QuickMag = {
		center = V(-5.9, -2.5001, 6.896),
		size = V(0.98, 0.9999, 0.992),
		origin = V(-5.9, -2.0001, 6.896),
	},
	GP_RailBase = { center = V(-4.985, -2.965, 6.8), size = V(0.15, 0.07, 0.8), origin = V(-4.985, -3, 6.8) },
	GP_RedDot = {
		center = V(-4.4603, -2.7993, 6.578),
		size = V(0.1995, 0.4015, 0.356),
		origin = V(-4.46, -3, 6.576),
		Line = V(0, 0.28, 0),
	},
	GP_Scope = {
		center = V(-3.8613, -2.75, 7.35),
		size = V(0.2985, 0.5, 1.9),
		origin = V(-3.862, -3, 7.35),
		Line = V(0, 0.3, 0),
	},
	GP_ShellHolder = {
		center = V(-3.2946, -2.784, 6.768),
		size = V(0.135, 0.432, 0.736),
		origin = V(-3.2271, -2.788, 6.768),
	},
	GP_Spring = {
		center = V(-2.7006, -2.94, 6.75),
		size = V(0.3529, 0.12, 0.7),
		origin = V(-2.7142, -2.94, 6.75),
	},
	GP_Suppressor = {
		center = V(-2.0762, -2.902, 6.925),
		size = V(0.196, 0.196, 1.05),
		origin = V(-2.0762, -2.902, 7.45),
	},
	GP_Trigger = {
		center = V(-1.3937, -2.9405, 6.7471),
		size = V(0.469, 0.119, 0.6943),
		origin = V(-1.3932, -2.9405, 6.7422),
	},
	GP_Vertical = {
		center = V(-0.7242, -2.63, 6.518),
		size = V(0.17, 0.74, 0.236),
		origin = V(-0.7242, -2.26, 6.518),
	},
	GS_Block = { center = V(-2.2, 0.11, 1.87), size = V(3.1, 0.22, 0.5) },
	GS_Board = { center = V(0, 3.2159, -3), size = V(16, 6.5682, 0.8) },
	GS_BoardTools = { center = V(-0.6562, 3.8095, -3.303), size = V(13.0175, 3.9907, 0.24) },
	GS_Brushes = { center = V(5.8904, 0.5224, 1.3154), size = V(0.5692, 1.0448, 0.4389) },
	GS_Can = {
		center = V(-0.0797, -2.531, 6.6095),
		size = V(0.419, 0.938, 0.419),
		origin = V(-0.0797, -3, 6.6095),
	},
	GS_CanBand = {
		center = V(0.6873, -2.7175, 6.6075),
		size = V(0.415, 0.565, 0.415),
		origin = V(0.6873, -3.42, 6.6075),
	},
	GS_Card_Amber = {
		center = V(1.5748, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(1.5748, -2.988, 6.62),
	},
	GS_Card_Bone = {
		center = V(2.5848, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(2.5848, -2.988, 6.62),
	},
	GS_Card_Brick = {
		center = V(3.5948, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(3.5948, -2.988, 6.62),
	},
	GS_Card_Desert = {
		center = V(4.6048, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(4.6048, -2.988, 6.62),
	},
	GS_Card_Ghost = {
		center = V(5.6148, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(5.6148, -2.988, 6.62),
	},
	GS_Card_Gold = {
		center = V(6.6248, -2.988, 6.62),
		size = V(0.66, 0.024, 0.44),
		origin = V(6.6248, -2.988, 6.62),
	},
	GS_Card_Ice = {
		center = V(-6.67, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-6.67, -2.988, 8.92),
	},
	GS_Card_Moss = {
		center = V(-5.66, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-5.66, -2.988, 8.92),
	},
	GS_Card_Night = {
		center = V(-4.65, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-4.65, -2.988, 8.92),
	},
	GS_Card_NightShift = {
		center = V(-3.64, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-3.64, -2.988, 8.92),
	},
	GS_Card_Rust = {
		center = V(-2.63, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-2.63, -2.988, 8.92),
	},
	GS_Card_Sand = {
		center = V(-1.62, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-1.62, -2.988, 8.92),
	},
	GS_Card_Snowfall = {
		center = V(-0.61, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(-0.61, -2.988, 8.92),
	},
	GS_Card_Tiger = {
		center = V(0.4, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(0.4, -2.988, 8.92),
	},
	GS_Card_Toxic = {
		center = V(1.41, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(1.41, -2.988, 8.92),
	},
	GS_Card_WallyNight = {
		center = V(2.42, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(2.42, -2.988, 8.92),
	},
	GS_Card_WallyPrint = {
		center = V(3.43, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(3.43, -2.988, 8.92),
	},
	GS_Card_Woodland = {
		center = V(4.44, -2.988, 8.92),
		size = V(0.66, 0.024, 0.44),
		origin = V(4.44, -2.988, 8.92),
	},
	GS_Divider = {
		center = V(5.155, -2.7918, 9.63),
		size = V(0.07, 0.4165, 1.86),
		origin = V(5.155, -3.0035, 9.63),
	},
	GS_DrawerBox = { center = V(-3, -2.759, 11.96), size = V(8, 0.4821, 2), origin = V(-3, -2.7129, 12.96) },
	GS_DrawerFront = {
		center = V(-3, -2.7023, 13.5222),
		size = V(8, 0.5953, 0.3243),
		origin = V(-3, -2.7047, 13.3553),
	},
	GS_Face = { center = V(0, -0.6018, 2.3629), size = V(14.4, 0.5965, 0.1187) },
	GS_HexKey = {
		center = V(1.8247, -2.8353, 13.394),
		size = V(0.9494, 0.3294, 0.068),
		origin = V(1.3794, -3, 13.394),
	},
	GS_Jar = { center = V(4.4853, 0.2825, 1.738), size = V(1.0906, 0.5713, 0.6939) },
	GS_LabelMaker = { center = V(2.8563, 0.6987, -2.5341), size = V(1.2179, 0.6887, 0.909) },
	GS_LabelStrip = {
		center = V(3.1494, -2.9907, 13.46),
		size = V(1, 0.0185, 0.2),
		origin = V(3.1494, -3.0015, 13.46),
	},
	GS_Lamp = { center = V(-0.4, 5.7955, -1.1943), size = V(1.408, 2.187, 4.3965) },
	GS_Legs = { center = V(0, -1.785, -0.145), size = V(13.94, 2.9095, 4.91) },
	GS_Mat = { center = V(-0.35, 0.0658, 0), size = V(7.4, 0.1715, 2.76) },
	GS_Mug = { center = V(-5.269, 0.342, -0.8982), size = V(0.6858, 0.684, 0.8404) },
	GS_Oil = { center = V(-5.5288, 0.5354, 0.4666), size = V(0.721, 1.0708, 1.0052) },
	GS_Radio = { center = V(5.3, 1.5491, -2.7011), size = V(1.2389, 1.8412, 0.5696) },
	GS_Rag = { center = V(-4.9113, 0.138, 1.4887), size = V(1.3188, 0.266, 1.305) },
	GS_Round = {
		center = V(4.0555, -2.83, 13.4175),
		size = V(0.1121, 0.34, 0.115),
		origin = V(4.0555, -3, 13.4175),
	},
	GS_Shelf = { center = V(0, 0.337, -2.7386), size = V(14.4, 0.6735, 1.2058) },
	GS_ToolRoll = { center = V(4.9736, 0.2193, 0.065), size = V(1.8572, 0.4426, 1.5858) },
	GS_Top = { center = V(0, -0.15, -0.09), size = V(14.404, 0.3, 5.02) },
	GS_Vise = { center = V(5.7094, 0.4572, -1.4142), size = V(0.9315, 0.9145, 1.4945) },
	GS_Wally = {
		center = V(4.1537, 0.9319, -2.6443),
		size = V(0.7958, 0.5978, 0.8729),
		Neck = V(4.15, 1.1705, -2.863),
	},
	GS_WallyHead = {
		center = V(4.8038, -2.7023, 13.666),
		size = V(0.6844, 0.5955, 0.6119),
		origin = V(4.8038, -2.8307, 13.59),
	},
}

return table.freeze({ File = "Gunsmith-1.glb", Pieces = PIECES })
