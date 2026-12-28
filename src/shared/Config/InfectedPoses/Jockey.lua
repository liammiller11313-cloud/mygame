--!strict
--[[
	The Jockey — a small mad thing that wants on your back.

	It is bent double and it does not walk, it hops, on both feet at once and never quite
	evenly, with its hands up beside its face and the fingers going. Standing still it shakes
	with laughing. On somebody's back it has its legs round their neck and both hands in their
	hair, and rides them like a bull.

	See Config/InfectedPoses for what everything means. The times are Specials/Jockey.lua's:
	0.4 to gather, 0.8 in the air, and on somebody a blow every 0.7. There its root stands two
	studs over theirs and 0.7 behind (SurvivorPoseConfig.Jockey.RiderOffset); the points of
	"ride" are in studs from the floor under that root, 2.46 below it, which puts their hair
	at about 2.6 and their face at 2.
]]

-- Once over its head and up again, `at` seconds into the act, and a shake of the whole of it.
-- Half way round it is upside down, and there 180 back is 180 forward: from then on the trunk
-- is written as coming up from the other side, so that nothing is left to be unwound.
local function rolls(at: number): { any }
	return {
		{
			at = at,
			ease = "linear",
			pose = {
				trunk = { -118, 0, 0 },
				hips = { 0, 0.75, -0.1 },
				r6_hips = { 0, 0.9, -0.1 },
				waist = { -52, 0, 0 },
				neck = { -44, 0, 0 },
				shoulderR = { 100, 0, 10 },
				elbowR = 60,
				shoulderL = { 92, 0, -10 },
				elbowL = 70,
				loose = 1,
				hipR = { 96, 0, 10 },
				r6_hipR = { 160, 0, 10 },
				kneeR = 110,
				hipL = { 88, 0, -10 },
				r6_hipL = { 152, 0, -10 },
				kneeL = 120,
				turnR = { -20, 0, 0 },
				turnL = { -20, 0, 0 },
			},
		},
		{
			at = at + 0.04,
			ease = "linear",
			pose = { trunk = { -145, 0, 0 }, hips = { 0, 1.2, -0.1 }, r6_hips = { 0, 1.2, -0.1 } },
		},
		{
			at = at + 0.09,
			ease = "linear",
			pose = { trunk = { -178, 0, 0 }, hips = { 0, 0.05, -0.1 }, r6_hips = { 0, 0.1, -0.1 } },
		},
		{ at = at + 0.091, ease = "hold", pose = { trunk = { 182, 0, 0 } } },
		{
			at = at + 0.145,
			ease = "linear",
			pose = { trunk = { 145, 0, 0 }, hips = { 0, -0.9, -0.1 }, r6_hips = { 0, -0.9, -0.1 } },
		},
		{
			at = at + 0.21,
			ease = "linear",
			pose = { trunk = { 92, 0, 0 }, hips = { 0, -1.3, -0.1 }, r6_hips = { 0, -1.2, -0.1 } },
		},
		{
			at = at + 0.27,
			ease = "linear",
			pose = {
				trunk = { 42, 0, 0 },
				hips = { 0, -1.45, -0.1 },
				r6_hips = { 0, -0.1, -0.1 },
				waist = { -40, 0, 0 },
				neck = { 10, 0, 0 },
				hipR = { 110, 0, 16 },
				hipL = { 104, 0, -16 },
			},
		},
		{
			at = at + 0.33,
			ease = "linear",
			pose = { trunk = { -10, 0, 0 }, hips = { 0, -0.8, -0.1 }, r6_hips = { 0, 0.6, -0.1 } },
		},
		{
			at = at + 0.4,
			ease = "out",
			pose = {
				trunk = { -52, 0, 0 },
				hips = { 0, -1, -0.1 },
				r6_hips = { 0, 0.15, -0.1 },
				waist = { -22, 0, 0 },
				neck = { 62, 0, 0 },
				shoulderR = { 84, 0, 60 },
				elbowR = 70,
				shoulderL = { 84, 0, -60 },
				elbowL = 70,
				loose = 0,
			},
		},
		{ at = at + 0.47, pose = { trunk = { -46, 10, 6 }, neck = { 58, -26, -10 } } },
		{
			at = at + 0.56,
			pose = { trunk = { -48, -8, -4 }, neck = { 60, 20, 8 }, hips = { 0, -0.7, 0.25 } },
		},
	}
end

local Jockey = {
	mirror = "seed",

	stance = {
		hips = { 0, -0.75, 0.3 },
		trunk = { -46, 0, 0 },
		waist = { -24, 0, 0 },
		neck = { 62, 0, 0 },
		shoulderR = { 76, 0, 38 },
		elbowR = 126,
		wristR = { 10, 0, 0 },
		shoulderL = { 68, 0, -36 },
		elbowL = 128,
		wristL = { 10, 0, 0 },
		footR = { 0.4, 0, 0.1 },
		turnR = { 0, -26, 0 },
		footL = { -0.4, 0, -0.1 },
		turnL = { 0, 26, 0 },
		r6_footR = { 0.4, 0, 0.8 },
		r6_footL = { -0.4, 0, -0.9 },
	},

	layers = {
		-- Laughing: two quick beats that come and go against each other.
		{ "waist", 1, 1.8, 7.3, shakes = true },
		{ "waist", 1, 1.8, 7.9, shakes = true },
		{ "hips", 2, 0.03, 7.3, shakes = true },
		{ "neck", 3, 5, 0.9 },
		{ "neck", 3, 3, 2.3, shakes = true },
		-- The fingers never stop, whatever it does.
		{ "wristR", 1, 20, 2.9, walks = true },
		{ "wristL", 1, 20, 3.4, walks = true, phase = 0.4 },
		{ "elbowR", 1, 7, 1.9, walks = true },
		{ "elbowL", 1, 7, 2.2, walks = true, phase = 0.3 },
	},

	look = { every = 0.85, turn = 34, nod = 8, trunk = 0.2 },
	turning = { waist = 0.06, neck = 0.08, lean = 0.05, most = 20, steps = 0.8 },
	lag = { trunk = 0.4, most = 10 },

	-- One hop after another, the right foot always a little ahead of the left.
	walk = {
		stride = 6.4,
		speed = 14,
		least = 0.55,
		feet = {
			R = { down = 0, up = 0.36, ahead = 0, lift = 0.75, out = 0.34, heel = 38, toe = -10 },
			L = { down = 0.12, up = 0.48, ahead = 0, lift = 0.75, out = 0.34, heel = 38, toe = -10 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0.05, -0.55, 0.15 },
					r6_hips = { 0.05, -0.35, 0.15 },
					trunk = { -44, 0, -3 },
					waist = { -20, 6, 0 },
					neck = { 58, -10, 8 },
				},
			},
			{
				at = 0.22,
				pose = {
					hips = { 0, -0.85, 0.2 },
					r6_hips = { 0, -0.12, 0.2 },
					trunk = { -48, 0, 0 },
					waist = { -28, 0, 0 },
					neck = { 66, 4, 0 },
					shoulderR = { 60, 0, 40 },
					shoulderL = { 54, 0, -38 },
				},
			},
			{
				at = 0.46,
				pose = {
					hips = { -0.05, -0.36, 0.1 },
					r6_hips = { -0.05, -0.35, 0.1 },
					trunk = { -44, 0, 3 },
					waist = { -16, -6, 0 },
					neck = { 54, 12, -8 },
				},
			},
			{
				at = 0.74,
				pose = {
					hips = { 0, -0.1, 0.1 },
					trunk = { -44, 0, 0 },
					waist = { -16, 0, 0 },
					neck = { 56, 0, 0 },
					shoulderR = { 90, 0, 54 },
					shoulderL = { 82, 0, -52 },
				},
			},
		},
	},

	run = {
		stride = 11.5,
		speed = 26,
		least = 0.6,
		from = 16,
		full = 22,
		feet = {
			R = { down = 0, up = 0.19, ahead = -0.1, lift = 1.05, out = 0.34, heel = 55, toe = 4 },
			L = { down = 0.12, up = 0.31, ahead = -0.1, lift = 1.05, out = 0.34, heel = 55, toe = 4 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0.05, -0.5, 0.1 },
					r6_hips = { 0.05, -0.35, 0.1 },
					trunk = { -48, 6, -4 },
					waist = { -22, 6, 0 },
					neck = { 64, -14, 8 },
					shoulderR = { 60, 0, 42 },
					shoulderL = { 52, 0, -40 },
				},
			},
			{
				at = 0.16,
				pose = {
					hips = { 0, -0.8, 0.15 },
					r6_hips = { 0, -0.1, 0.15 },
					trunk = { -52, 0, 0 },
					waist = { -30, 0, 0 },
					neck = { 72, 0, 0 },
					shoulderR = { 30, 0, 40 },
					elbowR = 110,
					shoulderL = { 24, 0, -40 },
					elbowL = 112,
				},
			},
			{
				at = 0.33,
				pose = {
					hips = { -0.05, -0.35, 0 },
					r6_hips = { -0.05, -0.35, 0 },
					trunk = { -50, -6, 4 },
					waist = { -14, -6, 0 },
					neck = { 56, 14, -8 },
					shoulderR = { 84, 0, 52 },
					shoulderL = { 78, 0, -50 },
				},
			},
			{
				at = 0.64,
				pose = {
					hips = { 0, 0.05, 0.05 },
					trunk = { -46, 0, 0 },
					waist = { -20, 0, 0 },
					neck = { 60, 0, 0 },
					shoulderR = { 112, 0, 62 },
					elbowR = 104,
					shoulderL = { 106, 0, -60 },
					elbowL = 108,
				},
			},
		},
	},

	gaits = {
		-- Hop, hop, away from them, with both hands up and its face in theirs.
		back = {
			back = true,
			stride = 5,
			speed = 15,
			least = 0.6,
			feet = {
				R = { down = 0, up = 0.38, ahead = 0.1, lift = 0.7, out = 0.42, heel = 8, toe = 26 },
				L = { down = 0.1, up = 0.48, ahead = 0.1, lift = 0.7, out = 0.42, heel = 8, toe = 26 },
			},
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0.05, -0.7, 0.3 },
						r6_hips = { 0.05, -0.35, 0.3 },
						trunk = { -36, 0, -3 },
						waist = { -22, 5, 0 },
						neck = { 52, -8, 10 },
						shoulderR = { 92, 0, 40 },
						elbowR = 104,
						shoulderL = { 84, 0, -38 },
						elbowL = 108,
					},
				},
				{
					at = 0.24,
					pose = {
						hips = { 0, -0.95, 0.35 },
						r6_hips = { 0, -0.2, 0.35 },
						trunk = { -42, 0, 0 },
						neck = { 60, 0, -6 },
						shoulderR = { 76, 0, 34 },
						shoulderL = { 70, 0, -32 },
					},
				},
				{
					at = 0.5,
					pose = {
						hips = { -0.05, -0.45, 0.25 },
						r6_hips = { -0.05, -0.35, 0.25 },
						trunk = { -32, 0, 3 },
						waist = { -18, -5, 0 },
						neck = { 46, 8, -10 },
						shoulderR = { 108, 0, 50 },
						shoulderL = { 100, 0, -48 },
					},
				},
				{ at = 0.76, pose = { hips = { 0, -0.2, 0.25 }, trunk = { -32, 0, 0 } } },
			},
		},
	},

	acts = {
		-- Down on its heels, the arms far back.
		gather = {
			lands = 0.4,
			hold = true,
			into = 0.09,
			layers = { { "waist", 1, 2, 8.5, shakes = true } },
			keys = {
				{
					at = 0.2,
					ease = "out",
					pose = {
						hips = { 0, -1.15, 0.45 },
						trunk = { -62, 0, 0 },
						waist = { -24, 0, 0 },
						neck = { 76, 0, 0 },
						shoulderR = { -52, 0, 34 },
						elbowR = 24,
						shoulderL = { -52, 0, -34 },
						elbowL = 24,
						footR = { 0.45, 0, 0.35 },
						turnR = { -20, -30, 0 },
						footL = { -0.45, 0, 0.35 },
						turnL = { -20, 30, 0 },
						r6_footR = { 0.4, 0, 1.2 },
						r6_footL = { -0.4, 0, -0.5 },
					},
				},
				{
					at = 0.34,
					pose = {
						hips = { 0, -1.24, 0.6 },
						shoulderR = { -68, 0, 36 },
						shoulderL = { -68, 0, -36 },
					},
				},
				{ at = 0.4, ease = "into", pose = { hips = { 0, -0.95, 0.3 }, trunk = { -56, 0, 0 } } },
			},
		},

		-- Belly first, everything spread. Then the knees come up and the arms round, to hold on.
		leap = {
			fits = true,
			hold = true,
			into = 0.06,
			layers = {
				{ "shoulderR", 1, 9, 3.4 },
				{ "shoulderL", 1, 9, 3.4, phase = 0.5 },
			},
			keys = {
				{
					at = 0.11,
					ease = "out",
					pose = {
						hips = { 0, 0.2, 0 },
						trunk = { -44, 0, 0 },
						waist = { 16, 0, 0 },
						neck = { 24, 0, 0 },
						shoulderR = { 128, 0, 62 },
						elbowR = 18,
						wristR = { -20, 0, 0 },
						shoulderL = { 122, 0, -62 },
						elbowL = 22,
						wristL = { -20, 0, 0 },
						loose = 1,
						hipR = { -6, 0, 50 },
						kneeR = 34,
						hipL = { 6, 0, -48 },
						kneeL = 48,
						turnR = { -20, 0, 0 },
						turnL = { -20, 0, 0 },
					},
				},
				{ at = 0.45, pose = { hipR = { 14, 0, 52 }, kneeR = 56, trunk = { -40, 0, 0 } } },
				{
					at = 0.78,
					pose = {
						trunk = { -30, 0, 0 },
						waist = { 0, 0, 0 },
						shoulderR = { 98, 0, 40 },
						elbowR = 40,
						shoulderL = { 94, 0, -40 },
						elbowL = 40,
						hipR = { 74, 0, 40 },
						kneeR = 74,
						hipL = { 70, 0, -40 },
						kneeL = 78,
					},
				},
			},
		},

		-- The floor instead of a back.
		miss = {
			part = "named",
			still = true,
			into = 0.05,
			out = 0.18,
			keys = rolls(0.12),
		},

		-- On their shoulders: thighs round the neck, one hand in the hair, the other one claws. Said
		-- again at every blow, which is when it lands.
		ride = {
			loop = 0.7,
			into = 0.12,
			still = true,
			layers = {
				-- Like somebody on a bull, slower than the blows and never in step with them.
				{ "trunk", 3, 4, 0.62 },
				{ "waist", 3, 19, 0.62, phase = 0.04 },
				{ "hips", 1, 0.08, 0.62, phase = 0.5 },
				{ "neck", 3, 13, 0.62, phase = 0.5 },
				{ "trunk", 1, 7, 1.07 },
				{ "handL", 1, 0.16, 0.62, phase = 0.5 },
				{ "waist", 1, 1.6, 8.1, shakes = true },
			},
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, 0.26, -0.4 },
						trunk = { -6, 8, 0 },
						waist = { -16, 14, 0 },
						neck = { 10, -16, 0 },
						loose = 1,
						hipR = { 86, 0, 16 },
						kneeR = 34,
						hipL = { 86, 0, -16 },
						kneeL = 34,
						turnR = { -45, 0, 0 },
						turnL = { -45, 0, 0 },
						reachR = 1,
						handR = { 0.25, 2.15, -1.75 },
						poleR = { 1, 0.3, 0.3 },
						reachL = 1,
						handL = { -0.35, 2.62, -1 },
						poleL = { -1, 0.3, 0.3 },
					},
				},
				{ at = 0.1, ease = "out", pose = { handR = { 0.75, 1.9, -1.35 }, trunk = { -10, 10, 0 } } },
				{
					at = 0.34,
					pose = {
						trunk = { 8, 0, 0 },
						waist = { -8, -6, 0 },
						neck = { 4, 4, 0 },
						handR = { 1.35, 3.5, -0.5 },
						hipR = { 80, 0, 22 },
						hipL = { 80, 0, -22 },
					},
				},
				{ at = 0.54, ease = "out", pose = { waist = { -6, -16, 0 }, handR = { 1.35, 3.95, -0.1 } } },
				{
					at = 0.7,
					ease = "into",
					pose = {
						trunk = { -6, 8, 0 },
						waist = { -16, 14, 0 },
						neck = { 10, -16, 0 },
						handR = { 0.25, 2.15, -1.75 },
						hipR = { 86, 0, 16 },
						hipL = { 86, 0, -16 },
					},
				},
			},
		},

		-- Thrown off, over, and up again.
		rise = {
			part = "named",
			still = true,
			into = 0.1,
			out = 0.18,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, 0.4, 0.1 },
						trunk = { -16, 0, 0 },
						waist = { 8, 0, 0 },
						neck = { 14, 0, 0 },
						shoulderR = { 130, 0, 60 },
						elbowR = 20,
						shoulderL = { 110, 0, -66 },
						elbowL = 30,
						loose = 1,
						hipR = { 50, 0, 40 },
						kneeR = 40,
						hipL = { 20, 0, -44 },
						kneeL = 50,
					},
				},
				table.unpack(rolls(0.3)),
			},
		},

		-- Up on its toes for it, and slaps, one after the other.
		claw = {
			lands = 0.1,
			part = "named",
			into = 0.05,
			out = 0.2,
			keys = {
				{
					at = 0.045,
					ease = "out",
					pose = {
						hips = { 0, -0.5, 0.2 },
						trunk = { -34, -8, 0 },
						waist = { -12, -20, 0 },
						neck = { 40, 26, 0 },
						shoulderR = { 160, 0, 34 },
						elbowR = 60,
						shoulderL = { 60, 0, -40 },
						elbowL = 110,
					},
				},
				{
					at = 0.11,
					ease = "into",
					pose = {
						hips = { 0, -0.3, -0.1 },
						trunk = { -40, 8, 0 },
						waist = { -14, 24, 0 },
						neck = { 46, -30, 0 },
						shoulderR = { 92, 0, -10 },
						elbowR = 14,
					},
				},
				{
					at = 0.2,
					ease = "out",
					pose = {
						shoulderR = { 46, 0, -30 },
						elbowR = 40,
						shoulderL = { 150, 0, -34 },
						elbowL = 64,
					},
				},
				{
					at = 0.36,
					ease = "into",
					pose = {
						trunk = { -40, -8, 0 },
						waist = { -14, -24, 0 },
						neck = { 46, 30, 0 },
						shoulderL = { 92, 0, 10 },
						elbowL = 14,
						shoulderR = { 80, 0, 40 },
						elbowR = 100,
					},
				},
				{ at = 0.46, ease = "out", pose = { shoulderL = { 46, 0, 30 }, elbowL = 40 } },
				{
					at = 0.64,
					pose = {
						hips = { 0, -0.6, 0.2 },
						trunk = { -44, 0, 0 },
						waist = { -20, 0, 0 },
						neck = { 56, 0, 0 },
						shoulderL = { 70, 0, -40 },
						elbowL = 110,
						shoulderR = { 100, 0, 40 },
					},
				},
			},
		},

		-- It weighs nothing: off its feet, arms going round.
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.14,
			out = 0.24,
			keys = {
				{
					at = 0.15,
					ease = "out",
					pose = {
						hips = { 0, 0, 0.7 },
						trunk = { 20, 0, 0 },
						waist = { 16, 0, 0 },
						neck = { 12, 0, 0 },
						shoulderR = { 140, 0, 50 },
						elbowR = 20,
						shoulderL = { 60, 0, -74 },
						elbowL = 24,
					},
				},
				{ at = 0.26, pose = { shoulderR = { 40, 0, 76 }, shoulderL = { 140, 0, -50 } } },
				{
					at = 0.42,
					pose = {
						hips = { 0, -0.7, 0.4 },
						trunk = { -8, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { 120, 0, 56 },
						shoulderL = { 50, 0, -60 },
					},
				},
				{
					at = 0.55,
					pose = { trunk = { -20, 0, 0 }, neck = { 24, 0, 0 }, elbowR = 80, elbowL = 80 },
				},
			},
		},

		jump = {
			hold = true,
			into = 0.09,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, 0.1, 0 },
						trunk = { -34, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 30, 0, 0 },
						shoulderR = { 140, 0, 50 },
						elbowR = 40,
						shoulderL = { 130, 0, -54 },
						elbowL = 50,
						loose = 1,
						hipR = { 70, 0, 34 },
						kneeR = 86,
						hipL = { 60, 0, -34 },
						kneeL = 96,
						turnR = { -25, 0, 0 },
						turnL = { -25, 0, 0 },
					},
				},
			},
		},

		-- All of it going round, as if there were something to hold on to.
		fall = {
			hold = true,
			into = 0.18,
			layers = {
				{ "shoulderR", 1, 34, 2.6 },
				{ "shoulderL", 1, 34, 2.6, phase = 0.5 },
				{ "hipR", 1, 20, 2.1 },
				{ "hipL", 1, 20, 2.1, phase = 0.5 },
			},
			keys = {
				{
					at = 0.25,
					pose = {
						hips = { 0, 0, 0 },
						trunk = { -30, 0, 0 },
						waist = { 4, 0, 0 },
						neck = { 22, 0, 0 },
						shoulderR = { 110, 0, 66 },
						elbowR = 24,
						shoulderL = { 110, 0, -66 },
						elbowL = 24,
						loose = 1,
						hipR = { 36, 0, 34 },
						kneeR = 56,
						hipL = { 36, 0, -34 },
						kneeL = 56,
						turnR = { -20, 0, 0 },
						turnL = { -20, 0, 0 },
					},
				},
			},
		},

		land = {
			part = "named",
			into = 0.07,
			out = 0.14,
			keys = {
				{
					at = 0.08,
					ease = "out",
					pose = {
						hips = { 0, -1.2, 0.25 },
						trunk = { -58, 0, 0 },
						waist = { -28, 0, 0 },
						neck = { 78, 0, 0 },
						shoulderR = { 40, 0, 70 },
						elbowR = 60,
						shoulderL = { 40, 0, -70 },
						elbowL = 60,
					},
				},
				{
					at = 0.22,
					pose = { hips = { 0, -0.7, 0.25 }, trunk = { -46, 0, 0 }, neck = { 62, 0, 0 } },
				},
			},
		},

		-- Too near for what it is about to do: it makes room, and does not take its eyes off them.
		back = {
			gait = "back",
			into = 0.14,
			out = 0.16,
			hold = true,
			still = true,
			keys = { { at = 0 } },
		},
	},
}

return Jockey
