--!strict
--[[
	The Boomer — a full bucket, carried carefully.

	It is all belly, and the belly is not its own: it goes first, it swings a moment after the
	feet have turned, and everything else leans back to hold it up. The feet stand wide and
	it tips from one to the other. The arms never touch its sides.

	See Config/InfectedPoses for what everything means. The times are those of
	Specials/Boomer.lua: the bile leaves the mouth 0.7 seconds after the heaving begins, so
	that is when the trunk arrives in front, and `spew` begins in that very pose. It is walking
	again by then, so spew names no feet.
]]

local Boomer = {
	mirror = "seed",

	stance = {
		hips = { 0, -0.12, -0.12 },
		trunk = { 10, 0, 0 },
		waist = { 11, 0, 0 },
		neck = { -14, 0, 0 },
		shoulderR = { -6, 0, 36 },
		elbowR = 34,
		wristR = { 0, 0, 14 },
		shoulderL = { -6, 0, -36 },
		elbowL = 34,
		wristL = { 0, 0, -14 },
		footR = { 0.36, 0, 0.04 },
		turnR = { 0, -24, 0 },
		footL = { -0.36, 0, -0.1 },
		turnL = { 0, 24, 0 },
	},

	-- It breathes with the whole belly and never quite stops tipping from foot to foot.
	layers = {
		{ "waist", 1, 2.6, 0.3 },
		{ "neck", 1, 2, 0.3, phase = 0.5 },
		{ "shoulderR", 3, 4, 0.3, phase = 0.1 },
		{ "shoulderL", 3, -4, 0.3, phase = 0.1 },
		{ "hips", 1, 0.09, 0.21 },
		{ "trunk", 3, -1.6, 0.21, phase = 0.04 },
		{ "waist", 3, 2.6, 0.21, phase = -0.12 },
	},

	look = { every = 4.2, turn = 30, nod = 4, trunk = 0.4 },
	turning = { waist = -0.06, neck = 0.14, lean = -0.05, most = 16, steps = 0.6 },
	-- It can hardly stop: the belly goes on without it.
	lag = { trunk = 1.3, most = 15 },

	walk = {
		stride = 5,
		speed = 9,
		least = 0.66,
		feet = {
			R = { down = 0, up = 0.6, lift = 0.32, out = 0.4, ahead = 0.1, heel = 12, toe = 10 },
			L = { down = 0.5, up = 0.1, lift = 0.32, out = 0.4, ahead = 0.1, heel = 12, toe = 10 },
		},
		keys = {
			{
				at = 0.05,
				pose = {
					hips = { 0, -0.24, -0.14 },
					trunk = { 11, 12, 4 },
					waist = { 12, 2, 8 },
					neck = { -15, -12, -12 },
					shoulderR = { -20, 0, 34 },
					elbowR = 34,
					shoulderL = { 8, 0, -44 },
					elbowL = 40,
				},
			},
			{
				at = 0.3,
				pose = {
					hips = { 0.26, -0.05, -0.14 },
					trunk = { 9, 0, -9 },
					waist = { 9, 7, 3 },
					neck = { -11, -5, 5 },
					shoulderR = { -6, 0, 32 },
					shoulderL = { -4, 0, -54 },
				},
			},
			{
				at = 0.55,
				pose = {
					hips = { 0, -0.24, -0.14 },
					trunk = { 11, -12, -4 },
					waist = { 12, -2, -8 },
					neck = { -15, 12, 12 },
					shoulderR = { 8, 0, 44 },
					elbowR = 40,
					shoulderL = { -20, 0, -34 },
					elbowL = 34,
				},
			},
			{
				at = 0.8,
				pose = {
					hips = { -0.26, -0.05, -0.14 },
					trunk = { 9, 0, 9 },
					waist = { 9, -7, -3 },
					neck = { -11, 5, -5 },
					shoulderR = { -4, 0, 54 },
					shoulderL = { -6, 0, -32 },
				},
			},
		},
	},

	-- Now the bucket pulls it along: up on short quick steps under a belly that jumps, the arms
	-- paddling to keep it from going over.
	run = {
		stride = 5.6,
		speed = 13,
		least = 0.7,
		from = 10,
		full = 12.6,
		feet = {
			R = { down = 0, up = 0.46, lift = 0.5, out = 0.36, heel = 30, toe = 8 },
			L = { down = 0.5, up = 0.96, lift = 0.5, out = 0.36, heel = 30, toe = 8 },
		},
		keys = {
			{
				at = 0.05,
				pose = {
					hips = { 0.12, -0.36, -0.06 },
					trunk = { -13, 14, -3 },
					waist = { -7, 4, 10 },
					neck = { 20, -16, -7 },
					shoulderR = { -30, 0, 58 },
					elbowR = 62,
					shoulderL = { 34, 0, -48 },
					elbowL = 70,
				},
			},
			{
				at = 0.27,
				pose = {
					hips = { 0.24, -0.02, -0.06 },
					trunk = { -5, 0, -8 },
					waist = { 11, 6, 3 },
					neck = { -2, -5, 5 },
					shoulderR = { 0, 0, 78 },
					shoulderL = { 10, 0, -84 },
				},
			},
			{
				at = 0.55,
				pose = {
					hips = { -0.12, -0.36, -0.06 },
					trunk = { -13, -14, 3 },
					waist = { -7, -4, -10 },
					neck = { 20, 16, 7 },
					shoulderR = { 34, 0, 48 },
					elbowR = 70,
					shoulderL = { -30, 0, -58 },
					elbowL = 62,
				},
			},
			{
				at = 0.77,
				pose = {
					hips = { -0.24, -0.02, -0.06 },
					trunk = { -5, 0, 8 },
					waist = { 11, -6, -3 },
					neck = { -2, 5, -5 },
					shoulderR = { 10, 0, 84 },
					shoulderL = { 0, 0, -78 },
				},
			},
		},
	},

	acts = {
		-- A hiccup. Then the belly goes in, everything goes back and up and stays there a moment,
		-- and it is thrown out in front.
		vomit = {
			lands = 0.7,
			hold = true,
			into = 0.09,
			layers = {
				{ "waist", 3, 1.6, 9, shakes = true },
				{ "shoulderR", 1, 3, 11, shakes = true },
				{ "shoulderL", 1, 3, 10, shakes = true },
			},
			keys = {
				{
					at = 0.09,
					ease = "snap",
					pose = {
						hips = { 0, 0.08, -0.05 },
						trunk = { 4, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { -4, 0, 0 },
						shoulderR = { 6, 0, 52 },
						elbowR = 54,
						shoulderL = { 6, 0, -52 },
						elbowL = 54,
						footR = { 0.46, 0, 0.1 },
						footL = { -0.46, 0, -0.16 },
					},
				},
				{
					at = 0.19,
					pose = {
						hips = { 0, -0.34, 0.05 },
						trunk = { 2, 0, 0 },
						waist = { -10, 0, 0 },
						neck = { -14, 0, 0 },
						shoulderR = { 2, 0, 34 },
						shoulderL = { 2, 0, -34 },
					},
				},
				{
					at = 0.44,
					ease = "out",
					pose = {
						hips = { 0, -0.16, -0.34 },
						trunk = { 15, 0, 0 },
						waist = { 23, 0, 0 },
						neck = { 30, 0, 0 },
						shoulderR = { -40, 0, 84 },
						elbowR = 96,
						shoulderL = { -40, 0, -84 },
						elbowL = 96,
					},
				},
				{
					at = 0.53,
					pose = { hips = { 0, -0.04, -0.36 }, waist = { 26, 0, 0 }, neck = { 33, 0, 0 } },
				},
				{
					at = 0.7,
					ease = "smooth",
					pose = {
						hips = { 0, -0.36, 0.36 },
						trunk = { -34, 0, 0 },
						waist = { -34, 0, 0 },
						neck = { 34, 0, 0 },
						shoulderR = { 74, 0, 20 },
						elbowR = 26,
						shoulderL = { 74, 0, -20 },
						elbowL = 26,
					},
				},
			},
		},

		-- Three waves, each less than the last. Then it wipes its mouth and does not feel well.
		spew = {
			still = true,
			part = "named",
			into = 0.05,
			out = 0.35,
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, -0.36, 0.34 },
						trunk = { -34, 0, 0 },
						waist = { -34, 0, 0 },
						neck = { 34, 0, 0 },
						shoulderR = { 74, 0, 20 },
						elbowR = 26,
						shoulderL = { 74, 0, -20 },
						elbowL = 26,
					},
				},
				{
					at = 0.12,
					ease = "out",
					pose = { hips = { 0, -0.44, 0.34 }, waist = { -40, 0, 0 }, neck = { 30, 0, 0 } },
				},
				{
					at = 0.27,
					pose = {
						hips = { 0, -0.26, 0.22 },
						trunk = { -28, 0, 0 },
						waist = { -18, 0, 0 },
						neck = { 26, 0, 0 },
					},
				},
				{
					at = 0.4,
					ease = "out",
					pose = {
						hips = { 0, -0.4, 0.3 },
						trunk = { -34, 0, 0 },
						waist = { -38, 0, 0 },
						neck = { 32, 0, 0 },
					},
				},
				{
					at = 0.54,
					pose = {
						hips = { 0, -0.26, 0.16 },
						trunk = { -26, 0, 0 },
						waist = { -20, 0, 0 },
						neck = { 14, 0, 0 },
					},
				},
				{
					at = 0.67,
					ease = "out",
					pose = {
						hips = { 0, -0.36, 0.22 },
						trunk = { -30, 0, 0 },
						waist = { -32, 0, 0 },
						neck = { 18, 0, 0 },
					},
				},
				{
					at = 0.95,
					pose = {
						hips = { 0, -0.24, 0 },
						trunk = { -10, 0, 4 },
						waist = { -8, 0, 5 },
						neck = { -8, 0, 0 },
						shoulderR = { 40, 0, 30 },
						elbowR = 70,
						shoulderL = { 20, 0, -34 },
						elbowL = 30,
					},
				},
				-- The back of a forearm across the mouth.
				{
					at = 1.2,
					pose = {
						trunk = { 4, 0, 5 },
						waist = { 2, 22, 6 },
						neck = { -8, -30, 0 },
						shoulderR = { 50, 70, 0 },
						r6_shoulderR = { 84, 0, -44 },
						r6_elbowR = 0,
						elbowR = 104,
						wristR = { 0, 0, 0 },
					},
				},
				{
					at = 1.42,
					pose = {
						trunk = { 5, 0, -3 },
						waist = { 6, 4, -4 },
						neck = { -6, 10, 0 },
						shoulderR = { 54, 40, 8 },
						r6_shoulderR = { 74, 0, -4 },
						elbowR = 90,
					},
				},
				{
					at = 1.8,
					pose = {
						hips = { 0, -0.16, -0.12 },
						trunk = { 7, 0, -5 },
						waist = { 9, 0, -7 },
						neck = { -10, 0, 6 },
						shoulderR = { -6, 0, 40 },
						elbowR = 34,
						wristR = { 0, 0, 14 },
						shoulderL = { -6, 0, -40 },
						elbowL = 34,
					},
				},
				{ at = 2.1, pose = { trunk = { 7, 0, 3 }, waist = { 9, 0, 5 }, neck = { -10, 0, -4 } } },
			},
		},

		-- No reach and no aim: it swings the belly round and the arm comes along with it.
		claw = {
			still = true,
			lands = 0.25,
			part = "named",
			into = 0.06,
			out = 0.2,
			keys = {
				{
					at = 0.13,
					ease = "out",
					pose = {
						hips = { 0.2, -0.16, 0.05 },
						trunk = { 8, -14, -8 },
						waist = { 12, -24, -6 },
						neck = { -10, 30, 6 },
						shoulderR = { 20, 0, 96 },
						elbowR = 40,
						shoulderL = { 30, 0, -40 },
					},
				},
				{
					at = 0.26,
					ease = "into",
					pose = {
						hips = { -0.16, -0.24, -0.3 },
						trunk = { -4, 16, 6 },
						waist = { -6, 24, 4 },
						neck = { 2, -34, -6 },
						shoulderR = { 76, 0, 8 },
						elbowR = 20,
						shoulderL = { -30, 0, -52 },
					},
				},
				{
					at = 0.4,
					ease = "out",
					pose = {
						waist = { -4, 32, 2 },
						neck = { 2, -42, -4 },
						shoulderR = { 58, 0, -22 },
						elbowR = 34,
					},
				},
				{
					at = 0.85,
					pose = {
						hips = { 0, -0.12, -0.12 },
						trunk = { 10, 0, 0 },
						waist = { 11, 0, 0 },
						neck = { -14, 0, 0 },
						shoulderR = { -6, 0, 36 },
						elbowR = 34,
						shoulderL = { -6, 0, -36 },
						elbowL = 34,
					},
				},
			},
		},

		-- One hand against it is enough: over it goes, arms round and round, and only just not.
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.14,
			out = 0.22,
			keys = {
				{
					at = 0.12,
					ease = "snap",
					pose = {
						hips = { 0, -0.1, 0.5 },
						trunk = { 24, 0, 0 },
						waist = { 16, 0, 0 },
						neck = { 10, 0, 0 },
						shoulderR = { 80, 0, 60 },
						elbowR = 20,
						shoulderL = { 80, 0, -60 },
						elbowL = 20,
					},
				},
				{
					at = 0.36,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0.42 },
						trunk = { 27, 0, 0 },
						waist = { 14, 0, 0 },
						neck = { -14, 0, 0 },
						shoulderR = { 140, 0, 66 },
						shoulderL = { 20, 0, -76 },
					},
				},
				{
					at = 0.6,
					pose = {
						hips = { 0, -0.34, -0.1 },
						trunk = { -10, 0, 0 },
						waist = { -16, 0, 0 },
						neck = { 12, 0, 0 },
						shoulderR = { 20, 0, 62 },
						shoulderL = { 64, 0, -56 },
					},
				},
				{
					at = 0.9,
					pose = {
						hips = { 0, -0.12, -0.12 },
						trunk = { 10, 0, 0 },
						waist = { 11, 0, 0 },
						neck = { -14, 0, 0 },
						shoulderR = { -6, 0, 40 },
						elbowR = 34,
						shoulderL = { -6, 0, -40 },
						elbowL = 34,
					},
				},
			},
		},

		-- It hardly leaves the ground, and the belly leaves it last and comes back first.
		jump = {
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.16,
					ease = "out",
					pose = {
						loose = 1,
						hipR = { 26, 0, 14 },
						kneeR = 46,
						hipL = { 10, 0, -14 },
						kneeL = 40,
						turnR = { -20, 0, 0 },
						turnL = { -26, 0, 0 },
						waist = { -4, 0, 0 },
						shoulderR = { 30, 0, 78 },
						elbowR = 30,
						shoulderL = { 30, 0, -78 },
						elbowL = 30,
					},
				},
			},
		},
		fall = {
			hold = true,
			into = 0.18,
			layers = { { "shoulderR", 1, 20, 2.6 }, { "shoulderL", 1, 20, 2.6, phase = 0.5 } },
			keys = {
				{
					at = 0.25,
					pose = {
						loose = 1,
						hipR = { 22, 0, 16 },
						kneeR = 26,
						hipL = { 12, 0, -16 },
						kneeL = 22,
						turnR = { -14, 0, 0 },
						turnL = { -14, 0, 0 },
						trunk = { 10, 0, 0 },
						waist = { 14, 0, 0 },
						neck = { -18, 0, 0 },
						shoulderR = { 10, 0, 100 },
						elbowR = 20,
						shoulderL = { 10, 0, -100 },
						elbowL = 20,
					},
				},
			},
		},
		land = {
			part = "named",
			into = 0.06,
			out = 0.2,
			keys = {
				{
					at = 0.09,
					ease = "out",
					pose = {
						hips = { 0, -0.78, 0.05 },
						trunk = { -4, 0, 0 },
						waist = { -20, 0, 0 },
						neck = { 14, 0, 0 },
						shoulderR = { 24, 0, 62 },
						elbowR = 20,
						shoulderL = { 24, 0, -62 },
						elbowL = 20,
					},
				},
				{
					at = 0.3,
					pose = { hips = { 0, -0.12, -0.05 }, waist = { 15, 0, 0 }, neck = { -14, 0, 0 } },
				},
				{
					at = 0.45,
					pose = {
						hips = { 0, -0.3, -0.1 },
						waist = { 2, 0, 0 },
						neck = { -6, 0, 0 },
						shoulderR = { 4, 0, 40 },
						shoulderL = { 4, 0, -40 },
					},
				},
				{
					at = 0.62,
					pose = {
						hips = { 0, -0.12, -0.12 },
						trunk = { 10, 0, 0 },
						waist = { 11, 0, 0 },
						neck = { -14, 0, 0 },
						shoulderR = { -6, 0, 36 },
						elbowR = 34,
						shoulderL = { -6, 0, -36 },
						elbowL = 34,
					},
				},
			},
		},
	},
}

return Boomer
