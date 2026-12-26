--!strict
--[[
	ImportedCutscenePieces — the house, the street and the helicopter modeled in Blender for the Campaign's two
	films, as numbers.

	models/pack_film.py writes this file out of the .glb files it packs into one. Do not write in it by hand.
	Everything is in studs, as it lies in the file.

	`center`   the middle of the piece's box
	`size`     how big that is
	`origin`   where the 0, 0, 0 of the piece's own frame lies in the file. Without it that is the file's own, which
	           is the living room's (Shared/Config/IntroConfig, Room)
	`rest`     only on what has a frame of its own (a car, a street lamp, a rotor): where that frame belongs, and
	           turned how, in the room's frame or the helicopter's (Shared/Models/HelicopterModel)
	`called`   only on what had another picture in an earlier file: what its mesh is called in this one, by which
	           the two are told apart (Assets/ImportedSet)
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

export type Piece = {
	center: Vector3,
	size: Vector3,
	origin: Vector3?,
	rest: CFrame?,
	called: string?,
}

local STREET: { [string]: Piece } = {
	ST_BarBlue = {
		center = V(-42.65, 4.0025, 20.9),
		size = V(1.54, 0.405, 0.65),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_BarRed = {
		center = V(-44.55, 4.0025, 20.9),
		size = V(1.54, 0.405, 0.65),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_Bench = {
		center = V(-10.6384, 1.4324, -13.2864),
		size = V(3.4771, 2.9532, 1.3942),
	},
	ST_Bicycle = {
		center = V(-14.6151, 0.8125, 8.6264),
		size = V(1.2206, 2.614, 4.2022),
	},
	ST_Bin = {
		center = V(-16.6847, 0.7766, 13.1672),
		size = V(4.3333, 2.5947, 3.9588),
	},
	ST_Bushes = {
		center = V(-19.0223, 0.9292, 3.5676),
		size = V(9.7638, 3.0422, 26.8828),
	},
	ST_CarGlass = {
		center = V(-43.6, 2.7592, 20.8127),
		size = V(4.9009, 1.1382, 8.0664),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_HeadLamps = {
		center = V(-43.6, 1.3712, 13.1729),
		size = V(4.5063, 0.4238, 0.491),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_HomeA = {
		center = V(-70.5132, 8.575, -36),
		size = V(15.5265, 18.25, 20.7133),
		origin = V(-66, -0.5, -36),
		rest = CFrame.new(-66, -0.5, -36),
	},
	ST_HomeB = {
		center = V(-70.5132, 10.175, -12),
		size = V(15.5265, 21.45, 19.7133),
		origin = V(-66, -0.5, -12),
		rest = CFrame.new(-66, -0.5, -12),
	},
	ST_House = {
		center = V(-0.3575, 9.275, 2.375),
		size = V(28.515, 19.65, 29.85),
	},
	ST_Hydrant = {
		center = V(-50.2202, 0.59, -1.6),
		size = V(1.0605, 2.22, 1.18),
		origin = V(-50.3, -0.47, -1.6),
		rest = CFrame.new(-50.3, -0.47, -1.6),
	},
	ST_Lamp = {
		center = V(-35.2237, 6.68, -0.721),
		size = V(3.7474, 14.36, 5.4883),
		origin = V(-33.9, -0.5, 1.5),
		rest = CFrame.new(-33.9, -0.5, 1.5),
	},
	ST_Mailbox = {
		center = V(-29.0514, 1.6022, -12.6114),
		size = V(1.7605, 4.2524, 0.8415),
	},
	ST_Path = {
		center = V(-22.9088, -0.4087, -15.0913),
		size = V(14.2667, 0.298, 3.0149),
	},
	ST_Patrol = {
		center = V(-43.6, 1.8037, 19.7525),
		size = V(6.3656, 4.8475, 15.095),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_PatrolWreck = {
		center = V(-48.7, 1.9329, -11.6845),
		size = V(6.3656, 5.0673, 14.209),
		origin = V(-48.7, -0.545, -11.88),
		rest = CFrame.new(-48.7, -0.545, -11.88)
			* CFrame.Angles(0, 0.44995, 0)
			* CFrame.Angles(0, 0, -0.034034),
	},
	ST_Pole = {
		center = V(-51.6, 9.04, -16.38),
		size = V(4.4, 19.08, 1.3696),
		origin = V(-51.6, -0.5, -16.5),
		rest = CFrame.new(-51.6, -0.5, -16.5),
	},
	ST_Porch = {
		center = V(-0.905, 4.672, -15.3887),
		size = V(29.01, 10.4839, 7.1778),
	},
	ST_PorchLantern = {
		center = V(-8.6, 7.5616, -12.8189),
		size = V(0.58, 1.5431, 0.9422),
	},
	ST_Roof = {
		center = V(-8.1621, 10.7655, 2.5),
		size = V(15.3242, 22.3689, 31.7371),
	},
	ST_Sedan = {
		center = V(-37.6, 1.6946, 17),
		size = V(6.3656, 4.6292, 14.6),
		origin = V(-37.6, -0.62, 17),
		rest = CFrame.new(-37.6, -0.62, 17) * CFrame.Angles(0, 0.020071, 0),
	},
	ST_TailLamps = {
		center = V(-43.6, 1.5205, 26.7256),
		size = V(5.0634, 0.5207, 0.7738),
		origin = V(-43.6, -0.62, 20),
		rest = CFrame.new(-43.6, -0.62, 20),
	},
	ST_Tree = {
		center = V(-24.0252, 7.7525, 9.0387),
		size = V(11.3797, 17.4051, 11.402),
		origin = V(-24.5, -0.5, 9.5),
		rest = CFrame.new(-24.5, -0.5, 9.5),
	},
	ST_WreckGlass = {
		center = V(-48.7, 2.8991, -9.012),
		size = V(4.9009, 1.0083, 3.9558),
		origin = V(-48.7, -0.545, -11.88),
		rest = CFrame.new(-48.7, -0.545, -11.88)
			* CFrame.Angles(0, 0.44995, 0)
			* CFrame.Angles(0, 0, -0.034034),
	},
}

local HELICOPTER: { [string]: Piece } = {
	HC_Boom = {
		center = V(48, 8.2371, 15.5212),
		size = V(7.3234, 11.0058, 20.4424),
		origin = V(48, 0, 0),
	},
	HC_Cabin = {
		center = V(48, 6.315, 0.5665),
		size = V(6.8, 6.03, 8.373),
		origin = V(48, 0, 0),
	},
	HC_Cockpit = {
		center = V(48, 6.0964, -6.96),
		size = V(6.76, 6.3873, 6.68),
		origin = V(48, 0, 0),
	},
	HC_Cowling = {
		center = V(48, 11.4072, 3.695),
		size = V(5.46, 3.9855, 17.45),
		origin = V(48, 0, 0),
	},
	HC_DoorSlid = {
		center = V(44.2788, 5.99, 3.4),
		size = V(0.2325, 5.24, 3.2),
		origin = V(48, 0, 0),
		called = "HC_DoorSlidRing",
	},
	HC_Glass = {
		center = V(47.9376, 6.8399, -3.7413),
		size = V(7.1851, 4.7686, 16.3526),
		origin = V(48, 0, 0),
	},
	HC_Hull = {
		center = V(48, 6.0576, -3.8655),
		size = V(7.5, 8.7248, 18.4909),
		origin = V(48, 0, 0),
		called = "HC_HullRing",
	},
	HC_Kit = {
		center = V(47.998, 6.0675, 0.5412),
		size = V(6.2581, 5.125, 8.1501),
		origin = V(48, 0, 0),
		called = "HC_KitGreen",
	},
	HC_MainBlades = {
		center = V(48, 13.355, 0.4),
		size = V(28.7898, 0.808, 28.7898),
		origin = V(48, 13.6, 0.4),
		rest = CFrame.new(0, 13.6, 0.4),
	},
	HC_MainRotor = {
		center = V(48, 13.475, 0.4),
		size = V(2.8567, 1.93, 2.8567),
		origin = V(48, 13.6, 0.4),
		rest = CFrame.new(0, 13.6, 0.4),
	},
	HC_Panel = {
		center = V(48, 6.8911, -7.204),
		size = V(4.86, 4.2038, 3.328),
		origin = V(48, 0, 0),
	},
	HC_Searchlight = {
		center = V(48, 2.4597, -9.9462),
		size = V(1.19, 1.0894, 1.2976),
		origin = V(48, 2.45, -9.95),
		rest = CFrame.new(0, 2.45, -9.95) * CFrame.Angles(-0.43633, 0, 0),
	},
	HC_Seats = {
		center = V(48.1335, 6.3632, 0.6487),
		size = V(6.3829, 5.7263, 8.0534),
		origin = V(48, 0, 0),
	},
	HC_Skids = {
		center = V(48, 1.285, -1.6281),
		size = V(7.44, 2.57, 16.0427),
		origin = V(48, 0, 0),
	},
	HC_TailBlades = {
		center = V(47.38, 12.3765, 24),
		size = V(4.8, 0.116, 4.8),
		origin = V(47.38, 12.2, 24),
		rest = CFrame.new(-0.62, 12.2, 24) * CFrame.Angles(0, 0, 1.5708),
	},
	HC_TailRotor = {
		center = V(47.38, 12.41, 24),
		size = V(1.12, 0.92, 1.12),
		origin = V(47.38, 12.2, 24),
		rest = CFrame.new(-0.62, 12.2, 24) * CFrame.Angles(0, 0, 1.5708),
	},
}

return table.freeze({ File = "Cutscenes-2.glb", Street = STREET, Helicopter = HELICOPTER })
