--!strict
--[[
	The Spitter — a crooked old woman with the neck of a snake.

	The body is bent over and off to one side and drags a foot. One hand is held up before the
	chest and picks at the air, the other hangs. The neck does not belong to any of that: it is
	stretched out in front, always moving, and does all the work.

	See Config/InfectedPoses for what everything means. The times are those of
	Specials/Spitter.lua: a spit takes 0.6 seconds, but the acid is on its way for the last 0.33
	of them. So the neck is thrown as the acid LEAVES the mouth, at 0.27, and hangs there until
	it lands; `spat` begins in that pose, and the body may be walking by then. While it has no acid
	it backs off, and then it stands and stares.
]]

local Spitter = {
	mirror = "seed",

	stance = {
		hips = { -0.1, -0.1, 0.12 },
		trunk = { -10, 6, 8 },
		waist = { -36, 8, 14 },
		neck = { 26, -12, -17 },
		shoulderR = { 44, 32, 6 },
		elbowR = 92,
		wristR = { -46, 0, 0 },
		shoulderL = { 34, 0, -8 },
		elbowL = 22,
		wristL = { -20, 0, 0 },
		footR = { 0.02, 0, 0.3 },
		turnR = { 0, -26, 0 },
		footL = { -0.04, 0, -0.22 },
		turnL = { 0, 6, 0 },
	},

	-- The neck is never still, not even as it walks.
	layers = {
		{ "neck", 2, 7, 0.37, walks = true },
		{ "neck", 1, 5, 0.53, phase = 0.3, walks = true },
		{ "neck", 3, 6, 0.31, phase = 0.6, walks = true },
		{ "waist", 2, 2.4, 0.37, phase = -0.2 },
		{ "waist", 1, 1.6, 0.42 },
		{ "wristR", 1, 14, 0.9, walks = true },
		{ "elbowR", 1, 5, 0.7, phase = 0.3 },
		{ "hips", 1, 0.05, 0.19 },
	},

	look = { every = 2.6, turn = 42, nod = 8, trunk = 0.12 },
	turning = { waist = 0.04, neck = 0.26, lean = 0.05, most = 26, steps = 0.6 },
	lag = { trunk = 0.4, most = 7 },

	-- Short on the good foot, and the other one is pulled up after it and never leaves the floor.
	walk = {
		stride = 5.4,
		speed = 14,
		least = 0.6,
		feet = {
			L = { down = 0, up = 0.52, lift = 0.36, out = 0.02, ahead = 0.1, heel = 24, toe = 12 },
			R = { down = 0.44, up = 0.0, lift = 0.07, out = 0.06, ahead = -0.2, heel = 34, toe = -4 },
		},
		keys = {
			{
				at = 0.05,
				pose = {
					hips = { -0.14, -0.2, 0.06 },
					trunk = { -14, -6, 13 },
					waist = { -40, 0, 16 },
					neck = { 38, 6, -22 },
					shoulderL = { 26, 0, -10 },
					elbowL = 18,
					turnR = { 0, -30, 0 },
				},
			},
			{
				at = 0.3,
				pose = {
					hips = { -0.26, -0.03, 0.08 },
					trunk = { -9, 2, 13 },
					waist = { -34, 6, 16 },
					neck = { 24, -8, -20 },
					shoulderL = { 34, 0, -12 },
				},
			},
			{
				at = 0.55,
				pose = {
					hips = { -0.02, -0.14, 0.1 },
					trunk = { -9, 12, 3 },
					waist = { -35, 12, 9 },
					neck = { 34, -22, -10 },
					shoulderL = { 46, 0, -8 },
					elbowL = 30,
				},
			},
			{
				at = 0.8,
				pose = {
					hips = { 0.06, -0.18, 0.08 },
					trunk = { -13, 4, 1 },
					waist = { -40, 6, 8 },
					neck = { 26, -10, -8 },
					shoulderL = { 34, 0, -8 },
					turnR = { 0, -30, 0 },
				},
			},
		},
	},

	-- It scuttles: low, quick, the neck reaching for them.
	run = {
		stride = 7.6,
		speed = 26,
		least = 0.6,
		from = 16,
		full = 21,
		feet = {
			L = { down = 0, up = 0.34, lift = 0.62, out = 0.02, ahead = -0.1, heel = 40, toe = 10 },
			R = { down = 0.46, up = 0.78, lift = 0.4, out = 0.08, ahead = -0.2, heel = 46, toe = 2 },
		},
		keys = {
			{
				at = 0.05,
				pose = {
					hips = { -0.1, -0.36, 0.16 },
					trunk = { -27, -10, 9 },
					waist = { -36, -4, 13 },
					neck = { 46, 12, -15 },
					shoulderR = { 60, 34, 4 },
					elbowR = 100,
					shoulderL = { 14, 0, -26 },
					elbowL = 30,
				},
			},
			{
				at = 0.28,
				pose = { hips = { -0.1, -0.12, 0.14 }, trunk = { -23, 2, 9 }, neck = { 38, -4, -15 } },
			},
			{
				at = 0.53,
				pose = {
					hips = { 0, -0.38, 0.16 },
					trunk = { -27, 14, 4 },
					waist = { -36, 10, 9 },
					neck = { 48, -24, -8 },
					shoulderR = { 46, 30, 8 },
					elbowR = 88,
					shoulderL = { 78, 0, -14 },
					elbowL = 46,
				},
			},
			{
				at = 0.78,
				pose = { hips = { 0, -0.14, 0.14 }, trunk = { -23, 4, 5 }, neck = { 38, -8, -10 } },
			},
		},
	},

	gaits = {
		-- Away from them, but never with its back to them: the hips go sideways, and the face is
		-- over the shoulder all the way.
		retreat = {
			stride = 7.6,
			speed = 26,
			least = 0.6,
			feet = {
				L = { down = 0, up = 0.34, lift = 0.6, out = 0.04, ahead = 0.34, heel = 34, toe = 8 },
				R = { down = 0.48, up = 0.82, lift = 0.42, out = 0.1, ahead = -0.34, heel = 36, toe = 4 },
			},
			keys = {
				{
					at = 0.05,
					pose = {
						hips = { -0.05, -0.34, 0.05 },
						trunk = { -8, -52, -8 },
						r6_trunk = { -14, -18, -6 },
						waist = { -26, -42, 6 },
						r6_waist = { -16, -8, 4 },
						neck = { 12, -66, -8 },
						r6_neck = { 8, -86, -8 },
						shoulderR = { 34, 30, 10 },
						elbowR = 84,
						shoulderL = { 40, 0, -40 },
						elbowL = 60,
						turnR = { 0, -58, 0 },
						turnL = { 0, -40, 0 },
					},
				},
				{
					at = 0.28,
					pose = {
						hips = { 0, -0.12, 0.05 },
						trunk = { -5, -48, -5 },
						r6_trunk = { -10, -17, -5 },
						shoulderL = { 30, 0, -56 },
					},
				},
				{
					at = 0.53,
					pose = {
						hips = { 0.05, -0.36, 0.05 },
						trunk = { -9, -40, -2 },
						r6_trunk = { -14, -13, -2 },
						waist = { -28, -40, 9 },
						r6_waist = { -18, -8, 6 },
						neck = { 16, -68, -12 },
						r6_neck = { 12, -88, -10 },
						shoulderR = { 24, 26, 16 },
						shoulderL = { 24, 0, -34 },
						elbowL = 48,
					},
				},
				{
					at = 0.78,
					pose = {
						hips = { 0, -0.14, 0.05 },
						trunk = { -5, -46, -5 },
						r6_trunk = { -10, -16, -5 },
						shoulderL = { 34, 0, -48 },
					},
				},
			},
		},
	},

	acts = {
		-- Back, and back, and the cheeks are full. Then the whole neck is thrown, and stays out there.
		spit = {
			lands = 0.6,
			hold = true,
			into = 0.07,
			keys = {
				{
					at = 0.165,
					ease = "out",
					pose = {
						hips = { -0.1, -0.18, 0.42 },
						trunk = { 6, 4, 8 },
						waist = { 15, 6, 10 },
						neck = { 22, -8, -14 },
						shoulderR = { 40, 10, 34 },
						elbowR = 126,
						wristR = { -30, 0, 0 },
						shoulderL = { -24, 0, -46 },
						elbowL = 60,
						footL = { -0.12, 0, -0.62 },
						footR = { 0.2, 0, 0.62 },
						turnR = { -16, -30, 0 },
					},
				},
				{
					at = 0.3,
					ease = "smooth",
					pose = {
						hips = { -0.1, -0.22, -0.34 },
						trunk = { -26, 6, 6 },
						waist = { -40, 6, 6 },
						neck = { 54, -10, -8 },
						shoulderR = { -20, 0, 40 },
						elbowR = 50,
						wristR = { -10, 0, 0 },
						shoulderL = { -50, 0, -40 },
						elbowL = 26,
						turnR = { -38, -20, 0 },
					},
				},
				{
					at = 0.4,
					ease = "out",
					pose = { hips = { -0.1, -0.28, -0.5 }, trunk = { -30, 6, 6 }, neck = { 44, -10, -8 } },
				},
				{
					at = 0.6,
					pose = { hips = { -0.1, -0.22, -0.34 }, trunk = { -26, 6, 7 }, neck = { 36, -10, -10 } },
				},
			},
		},

		-- It hangs there and drips, chokes on the rest of it twice, and pulls its neck back in.
		spat = {
			still = true,
			part = "named",
			into = 0.05,
			out = 0.3,
			keys = {
				{
					at = 0,
					pose = {
						hips = { -0.1, -0.32, -0.28 },
						trunk = { -26, 6, 7 },
						waist = { -40, 6, 6 },
						neck = { 36, -10, -10 },
						shoulderR = { -20, 0, 40 },
						elbowR = 50,
						wristR = { -10, 0, 0 },
						shoulderL = { -50, 0, -40 },
						elbowL = 26,
					},
				},
				{
					at = 0.35,
					pose = {
						hips = { -0.1, -0.24, -0.1 },
						trunk = { -20, 6, 9 },
						waist = { -46, 6, 9 },
						neck = { 12, -8, -14 },
						shoulderR = { 30, 0, 14 },
						elbowR = 40,
						shoulderL = { 30, 0, -14 },
						elbowL = 20,
					},
				},
				{ at = 0.45, ease = "snap", pose = { waist = { -40, 6, 9 }, neck = { 30, -8, -12 } } },
				{ at = 0.62, pose = { waist = { -46, 6, 9 }, neck = { 10, -4, -16 } } },
				{ at = 0.71, ease = "snap", pose = { waist = { -40, 6, 11 }, neck = { 26, -12, -12 } } },
				{
					at = 1.2,
					pose = {
						hips = { -0.1, -0.1, 0.12 },
						trunk = { -10, 6, 8 },
						waist = { -36, 8, 14 },
						neck = { 26, -12, -17 },
						shoulderR = { 44, 32, 6 },
						elbowR = 92,
						wristR = { -46, 0, 0 },
						shoulderL = { 34, 0, -8 },
						elbowL = 22,
					},
				},
			},
		},

		retreat = {
			gait = "retreat",
			into = 0.2,
			out = 0.25,
			hold = true,
			still = true,
			keys = { { at = 0 } },
		},

		-- Far enough. It stands and sways, and the head goes slowly round while the throat fills.
		stare = {
			part = "named",
			loop = 5.2,
			still = true,
			into = 0.3,
			out = 0.25,
			keys = {
				{
					at = 0,
					pose = {
						hips = { -0.2, -0.08, 0.12 },
						trunk = { -7, 4, 12 },
						waist = { -28, 6, 15 },
						neck = { 22, -10, -28 },
						shoulderR = { 46, 34, 6 },
						elbowR = 98,
						shoulderL = { 24, 0, -10 },
						elbowL = 20,
					},
				},
				{
					at = 1.3,
					ease = "through",
					pose = {
						hips = { -0.02, -0.14, 0.16 },
						trunk = { -10, 2, 6 },
						waist = { -36, 0, 9 },
						neck = { 40, 16, -6 },
						elbowR = 84,
					},
				},
				{
					at = 2.6,
					ease = "through",
					pose = {
						hips = { 0.12, -0.08, 0.12 },
						trunk = { -7, 0, -2 },
						waist = { -28, 0, 0 },
						neck = { 20, 10, 26 },
						elbowR = 100,
					},
				},
				-- And a swallow.
				{ at = 3.5, pose = { neck = { 34, -6, 12 }, waist = { -20, 2, 4 }, trunk = { -4, 2, 2 } } },
				{
					at = 3.8,
					pose = {
						hips = { 0.04, -0.18, 0.16 },
						neck = { 12, -8, 4 },
						waist = { -40, 4, 6 },
						trunk = { -9, 2, 4 },
					},
				},
				{
					at = 5.2,
					ease = "smooth",
					pose = {
						hips = { -0.2, -0.08, 0.12 },
						trunk = { -7, 4, 12 },
						waist = { -28, 6, 15 },
						neck = { 22, -10, -28 },
						elbowR = 98,
					},
				},
			},
		},

		-- The hand that was held up all the time: out it comes, down across, and back where it was.
		claw = {
			still = true,
			lands = 0.2,
			part = "named",
			into = 0.05,
			out = 0.2,
			keys = {
				{
					at = 0.1,
					ease = "out",
					pose = {
						hips = { -0.06, -0.08, 0.26 },
						trunk = { -4, -14, 4 },
						waist = { -16, -24, 6 },
						neck = { 14, 32, -8 },
						shoulderR = { 136, 0, 34 },
						elbowR = 64,
						wristR = { 20, 0, 0 },
						shoulderL = { 50, 0, -20 },
					},
				},
				{
					at = 0.21,
					ease = "into",
					pose = {
						hips = { -0.1, -0.2, -0.24 },
						trunk = { -20, 14, 6 },
						waist = { -36, 22, 6 },
						neck = { 40, -34, -6 },
						shoulderR = { 118, 0, 2 },
						elbowR = 16,
						wristR = { -20, 0, 0 },
						shoulderL = { -30, 0, -24 },
					},
				},
				{
					at = 0.34,
					ease = "out",
					pose = {
						waist = { -38, 30, 4 },
						neck = { 38, -40, -4 },
						shoulderR = { 66, 0, -26 },
						elbowR = 30,
					},
				},
				{
					at = 0.72,
					pose = {
						hips = { -0.1, -0.1, 0.12 },
						trunk = { -10, 6, 8 },
						waist = { -36, 8, 14 },
						neck = { 26, -12, -17 },
						shoulderR = { 44, 32, 6 },
						elbowR = 92,
						wristR = { -46, 0, 0 },
						shoulderL = { 34, 0, -8 },
						elbowL = 22,
					},
				},
			},
		},

		-- There is nothing to it: it folds up like a chair, and the neck comes last.
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.18,
			out = 0.3,
			keys = {
				{
					at = 0.1,
					ease = "snap",
					pose = {
						hips = { 0, -0.2, 0.44 },
						trunk = { 9, 0, 0 },
						waist = { 20, 0, 0 },
						neck = { -26, 0, 0 },
						shoulderR = { 70, 0, 40 },
						elbowR = 30,
						wristR = { 0, 0, 0 },
						shoulderL = { 70, 0, -44 },
						elbowL = 30,
					},
				},
				{
					at = 0.28,
					ease = "out",
					pose = {
						hips = { 0, -0.4, 0.5 },
						trunk = { 6, 0, 0 },
						waist = { 14, 0, 0 },
						neck = { 36, 0, 0 },
						shoulderR = { 30, 0, 50 },
						shoulderL = { 40, 0, -60 },
					},
				},
				{
					at = 0.55,
					pose = {
						hips = { 0, -0.56, 0.24 },
						trunk = { -14, 0, 0 },
						waist = { -16, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { 56, 0, 10 },
						elbowR = 40,
						shoulderL = { 50, 0, -10 },
					},
				},
				{
					at = 0.9,
					pose = {
						hips = { 0, -0.1, 0.05 },
						trunk = { -6, 0, 0 },
						waist = { -12, 0, 0 },
						neck = { 6, 0, 0 },
						shoulderR = { 44, 32, 6 },
						elbowR = 92,
						wristR = { -46, 0, 0 },
						shoulderL = { 34, 0, -8 },
						elbowL = 22,
					},
				},
			},
		},

		-- Off the ground it is an old cat: folded up, the neck stretched for where it will land.
		jump = {
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.16,
					ease = "out",
					pose = {
						loose = 1,
						hipR = { 54, 0, 6 },
						kneeR = 84,
						hipL = { 18, 0, -4 },
						kneeL = 56,
						turnR = { -24, 0, 0 },
						turnL = { -34, 0, 0 },
						trunk = { -16, 6, 6 },
						waist = { -34, 6, 10 },
						neck = { 44, -8, -10 },
						shoulderL = { 70, 0, -20 },
						elbowL = 40,
					},
				},
			},
		},
		fall = {
			hold = true,
			into = 0.18,
			keys = {
				{
					at = 0.25,
					pose = {
						loose = 1,
						hipR = { 40, 0, 8 },
						kneeR = 44,
						hipL = { 8, 0, -8 },
						kneeL = 30,
						turnR = { -16, 0, 0 },
						turnL = { -20, 0, 0 },
						trunk = { -8, 6, 6 },
						waist = { -26, 6, 10 },
						neck = { 16, -8, -10 },
						shoulderR = { 70, 10, 50 },
						elbowR = 60,
						wristR = { 0, 0, 0 },
						shoulderL = { 60, 0, -64 },
						elbowL = 30,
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
					at = 0.08,
					ease = "out",
					pose = {
						hips = { -0.1, -0.62, 0.1 },
						trunk = { -18, 6, 8 },
						waist = { -44, 8, 10 },
						neck = { 40, -12, -10 },
						shoulderR = { 60, 10, 20 },
						elbowR = 50,
						wristR = { 0, 0, 0 },
						shoulderL = { 70, 0, -20 },
						elbowL = 20,
					},
				},
				{
					at = 0.24,
					pose = { hips = { -0.1, -0.4, 0.1 }, waist = { -42, 8, 14 }, neck = { 8, -12, -17 } },
				},
				{
					at = 0.5,
					pose = {
						hips = { -0.1, -0.1, 0.12 },
						trunk = { -10, 6, 8 },
						waist = { -36, 8, 14 },
						neck = { 26, -12, -17 },
						shoulderR = { 44, 32, 6 },
						elbowR = 92,
						wristR = { -46, 0, 0 },
						shoulderL = { 34, 0, -8 },
						elbowL = 22,
					},
				},
			},
		},
	},
}

return Spitter
