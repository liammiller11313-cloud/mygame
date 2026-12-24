--!strict
--[[
	The Bacteria Monster — too long, too thin, and wrong.

	It finds its way by feeling. The knees come up high and the feet are set down toes first, as
	if the floor were hot; the arms hang far out before it with the hands limp and grope, one and
	then the other; the head lies on its side and goes round slowly, as if it listened, and then
	is suddenly still. Nothing about it is in step with anything else.

	It has one blow, a whip: the shoulder goes, the elbow trails after it, the hand last. Its
	file has nothing else a body does, so what it blooms and roars with lies on top of whatever
	it is doing (Specials/BacteriaMonster.lua says both with Support.also).

	Written with the right hand first; every second one of them is the other way round.
]]

local BacteriaMonster = {
	mirror = "seed",

	stance = {
		hips = { 0.12, -0.3, 0.2 },
		trunk = { -14, 0, -5 },
		waist = { -34, 6, -4 },
		neck = { 26, 0, 26 },
		shoulderR = { 86, 0, 12 },
		elbowR = 34,
		wristR = { -62, 0, 0 },
		shoulderL = { 58, 0, -16 },
		elbowL = 66,
		wristL = { -66, 0, 0 },
		footR = { 0.1, 0, 0.3 },
		turnR = { 0, -16, 0 },
		footL = { -0.16, 0, -0.3 },
		turnL = { 0, 4, 0 },
	},

	layers = {
		{ "shoulderR", 1, 9, 0.23 },
		{ "shoulderR", 2, 10, 0.31, phase = 0.3 },
		{ "wristR", 1, 12, 0.47, phase = 0.6 },
		{ "shoulderL", 1, 8, 0.29, phase = 0.5 },
		{ "wristL", 1, 12, 0.41, phase = 0.2 },
		{ "waist", 1, 2.5, 0.19, phase = 0.4 },
		{ "neck", 3, 5, 0.13 },
	},

	-- Slowly round, and then still for a long time.
	look = { every = 3.8, turn = 58, nod = 12, trunk = 0.15 },
	turning = { waist = 0.1, neck = 0.14, lean = 0.02, most = 26, steps = 0.4 },
	lag = { trunk = 0.5, most = 8 },

	walk = {
		stride = 5.4,
		speed = 10.1,
		least = 0.6,
		feet = {
			R = { down = 0.5, up = 0, ahead = 0, lift = 1.15, out = 0.05, heel = 34, toe = -34 },
			L = { down = 0.04, up = 0.5, ahead = 0, lift = 0.95, out = 0.1, heel = 30, toe = -34 },
		},
		keys = {
			{
				at = 0.04,
				pose = {
					hips = { -0.12, -0.42, 0.1 },
					r6_hips = { -0.12, -0.16, 0.1 },
					trunk = { -16, 4, 4 },
					waist = { -34, -8, -8 },
					neck = { 26, 8, 30 },
					shoulderR = { 104, 14, 10 },
					elbowR = 14,
					wristR = { -50, 0, 0 },
					shoulderL = { 44, 0, -14 },
					elbowL = 78,
					wristL = { -70, 0, 0 },
				},
			},
			-- The hand is there and feels; the foot is still coming.
			{
				at = 0.26,
				pose = {
					hips = { -0.14, -0.2, 0.15 },
					r6_hips = { -0.14, -0.06, 0.15 },
					trunk = { -13, 0, 3 },
					waist = { -36, 4, -2 },
					neck = { 28, -4, 18 },
					shoulderR = { 92, -16, 10 },
					elbowR = 22,
					wristR = { -20, 0, 0 },
					shoulderL = { 72, -10, -14 },
					elbowL = 70,
				},
			},
			{
				at = 0.52,
				pose = {
					hips = { 0.14, -0.46, 0.1 },
					r6_hips = { 0.14, -0.18, 0.1 },
					trunk = { -17, -4, -7 },
					waist = { -33, 12, 0 },
					neck = { 26, -8, 34 },
					shoulderR = { 56, 0, 14 },
					elbowR = 70,
					wristR = { -76, 0, 0 },
					shoulderL = { 100, -12, -10 },
					elbowL = 20,
					wristL = { -52, 0, 0 },
				},
			},
			{
				at = 0.76,
				pose = {
					hips = { 0.12, -0.22, 0.15 },
					r6_hips = { 0.12, -0.06, 0.15 },
					trunk = { -13, 0, -5 },
					waist = { -36, 2, -8 },
					neck = { 28, 0, 22 },
					shoulderR = { 76, 10, 14 },
					elbowR = 62,
					shoulderL = { 90, 18, -10 },
					elbowL = 30,
					wristL = { -16, 0, 0 },
				},
			},
		},
	},

	acts = {
		-- The whip.
		claw = {
			lands = 0.35,
			part = "named",
			into = 0.08,
			out = 0.25,
			keys = {
				{
					at = 0.16,
					ease = "out",
					pose = {
						hips = { 0.2, -0.3, 0.35 },
						trunk = { -4, -10, -10 },
						waist = { -10, -36, -10 },
						neck = { 6, 40, 34 },
						shoulderR = { 10, -48, 78 },
						elbowR = 60,
						wristR = { 40, 0, 0 },
						shoulderL = { 84, 0, -10 },
						elbowL = 20,
						wristL = { -30, 0, 0 },
					},
				},
				-- The shoulder is on its way and the rest of the arm does not know it yet.
				{
					at = 0.27,
					ease = "into",
					pose = {
						hips = { 0.05, -0.36, 0 },
						trunk = { -14, 4, -4 },
						waist = { -24, 8, -4 },
						neck = { 24, -8, 24 },
						shoulderR = { 44, 26, 84 },
						elbowR = 116,
						wristR = { 60, 0, 0 },
						shoulderL = { 40, 0, -40 },
					},
				},
				{
					at = 0.36,
					ease = "into",
					pose = {
						hips = { -0.05, -0.42, -0.2 },
						trunk = { -20, 12, 0 },
						waist = { -30, 26, 0 },
						neck = { 34, -34, 18 },
						shoulderR = { 72, 40, 34 },
						elbowR = 0,
						wristR = { -10, 0, 0 },
						shoulderL = { -10, 0, -44 },
						elbowL = 50,
					},
				},
				{
					at = 0.46,
					ease = "out",
					pose = {
						waist = { -36, 38, 4 },
						neck = { 34, -44, 14 },
						shoulderR = { 60, 70, 10 },
						elbowR = 24,
						wristR = { -80, 0, 0 },
					},
				},
				-- And it hangs there, as if it had forgotten it.
				{ at = 0.62, pose = { waist = { -36, 32, 2 }, wristR = { -60, 0, 0 } } },
				{
					at = 0.95,
					pose = {
						hips = { 0.12, -0.3, 0.2 },
						trunk = { -14, 0, -5 },
						waist = { -34, 6, -4 },
						neck = { 26, 0, 26 },
						shoulderR = { 86, 0, 12 },
						elbowR = 34,
						wristR = { -62, 0, 0 },
						shoulderL = { 58, 0, -16 },
						elbowL = 66,
						wristL = { -66, 0, 0 },
					},
				},
			},
		},

		-- It never jumps. Off a ledge every limb looks for something by itself.
		fall = {
			hold = true,
			into = 0.2,
			keys = {
				{
					at = 0.3,
					pose = {
						hips = { 0, 0.1, 0 },
						trunk = { -8, 0, -8 },
						waist = { -16, 0, -8 },
						neck = { 10, 0, 34 },
						shoulderR = { 60, 0, 96 },
						elbowR = 40,
						wristR = { 40, 0, 0 },
						shoulderL = { 130, 0, -40 },
						elbowL = 20,
						wristL = { -40, 0, 0 },
						loose = 1,
						hipR = { 62, 0, 14 },
						kneeR = 84,
						hipL = { 6, 0, -14 },
						kneeL = 46,
						turnR = { -30, 0, 0 },
						turnL = { -34, 0, 0 },
					},
				},
			},
		},
		-- Down to its hands, and unfolds from there.
		land = {
			part = "named",
			into = 0.1,
			out = 0.2,
			keys = {
				{
					at = 0.1,
					ease = "out",
					pose = {
						hips = { 0, -0.85, 0.2 },
						trunk = { -24, 0, -4 },
						waist = { -46, 0, -4 },
						neck = { 44, 0, 30 },
						shoulderR = { 84, 0, 26 },
						elbowR = 6,
						shoulderL = { 76, 0, -30 },
						elbowL = 10,
					},
				},
				{ at = 0.24, pose = { neck = { 40, 0, 20 } } },
				{
					at = 0.6,
					pose = {
						hips = { 0.12, -0.3, 0.2 },
						trunk = { -14, 0, -5 },
						waist = { -34, 6, -4 },
						neck = { 26, 0, 26 },
						shoulderR = { 86, 0, 12 },
						elbowR = 34,
						shoulderL = { 58, 0, -16 },
						elbowL = 66,
					},
				},
			},
		},

		-- Something under the skin gives way: it doubles over, and is thrown open by it.
		bloom = {
			adds = true,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0.1 },
						trunk = { -10, 0, 0 },
						waist = { -18, 0, 0 },
						neck = { -10, 0, -10 },
						shoulderR = { -50, 0, -6 },
						elbowR = 60,
						shoulderL = { -30, 0, 6 },
						elbowL = 40,
					},
				},
				{
					at = 0.3,
					ease = "smooth",
					pose = {
						hips = { 0, 0.16, -0.1 },
						trunk = { 12, 0, 6 },
						waist = { 26, 0, 6 },
						neck = { 10, 0, -30 },
						shoulderR = { -40, 0, 74 },
						elbowR = -20,
						wristR = { 70, 0, 0 },
						shoulderL = { -14, 0, -70 },
						elbowL = -50,
						wristL = { 74, 0, 0 },
					},
				},
				{
					at = 0.36,
					ease = "linear",
					pose = { waist = { 24, 7, 6 }, shoulderR = { -46, 0, 80 }, shoulderL = { -8, 0, -66 } },
				},
				{
					at = 0.42,
					ease = "linear",
					pose = { waist = { 26, -6, 6 }, shoulderR = { -38, 0, 72 }, shoulderL = { -18, 0, -74 } },
				},
				{
					at = 0.48,
					ease = "linear",
					pose = { waist = { 24, 5, 6 }, shoulderR = { -44, 0, 78 }, shoulderL = { -10, 0, -68 } },
				},
				{
					at = 0.54,
					ease = "linear",
					pose = { waist = { 24, -3, 6 }, shoulderR = { -40, 0, 74 }, shoulderL = { -14, 0, -70 } },
				},
				{
					at = 0.95,
					ease = "smooth",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderR = { 0, 0, 0 },
						elbowR = 0,
						wristR = { 0, 0, 0 },
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
						wristL = { 0, 0, 0 },
					},
				},
			},
		},

		-- It unfolds. Slowly, further than it should be able to, and a shiver goes through all of it.
		roar = {
			adds = true,
			keys = {
				{
					at = 0.22,
					ease = "smooth",
					pose = {
						hips = { 0, -0.14, 0.05 },
						trunk = { -6, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { -12, 0, -20 },
						shoulderR = { -30, 0, 0 },
						elbowR = 40,
						shoulderL = { -10, 0, 0 },
						elbowL = 20,
					},
				},
				{
					at = 0.62,
					ease = "out",
					pose = {
						hips = { 0, 0.24, -0.25 },
						trunk = { 22, 0, 5 },
						waist = { 46, -6, 4 },
						neck = { 4, 0, -26 },
						shoulderR = { -26, 0, 92 },
						elbowR = -24,
						wristR = { 90, 0, 0 },
						shoulderL = { 2, 0, -88 },
						elbowL = -56,
						wristL = { 94, 0, 0 },
					},
				},
				{
					at = 0.7,
					ease = "linear",
					pose = {
						waist = { 45, 1, 4 },
						shoulderR = { -32, 0, 99 },
						shoulderL = { 8, 0, -82 },
						wristR = { 74, 0, 0 },
					},
				},
				{
					at = 0.77,
					ease = "linear",
					pose = {
						waist = { 47, -10, 4 },
						shoulderR = { -22, 0, 90 },
						shoulderL = { -2, 0, -94 },
						wristL = { 78, 0, 0 },
					},
				},
				{
					at = 0.84,
					ease = "linear",
					pose = {
						waist = { 45, 0, 4 },
						shoulderR = { -30, 0, 98 },
						shoulderL = { 6, 0, -84 },
						wristR = { 94, 0, 0 },
					},
				},
				{
					at = 0.91,
					ease = "linear",
					pose = {
						waist = { 47, -10, 4 },
						shoulderR = { -22, 0, 90 },
						shoulderL = { -2, 0, -94 },
						wristL = { 96, 0, 0 },
					},
				},
				{
					at = 0.98,
					ease = "linear",
					pose = {
						waist = { 45, -1, 4 },
						shoulderR = { -29, 0, 96 },
						shoulderL = { 5, 0, -85 },
						wristR = { 76, 0, 0 },
					},
				},
				{
					at = 1.05,
					ease = "linear",
					pose = {
						waist = { 46, -7, 4 },
						shoulderR = { -25, 0, 92 },
						shoulderL = { 1, 0, -90 },
						wristL = { 82, 0, 0 },
					},
				},
				{ at = 1.2, pose = { waist = { 44, -4, 4 } } },
				{
					at = 1.7,
					ease = "smooth",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderR = { 0, 0, 0 },
						elbowR = 0,
						wristR = { 0, 0, 0 },
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
						wristL = { 0, 0, 0 },
					},
				},
			},
		},
	},
}

return BacteriaMonster
