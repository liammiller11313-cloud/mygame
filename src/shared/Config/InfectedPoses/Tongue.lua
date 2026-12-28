--!strict
--[[
	The Tongue — a tall sick man who has you on a line.

	Tall and thin, one shoulder up under one ear, the arms hanging as if they were not
	his. He takes long slow steps, coughs into the crook of an arm, and is in no hurry: he
	need not come to you.

	See Config/InfectedPoses for what everything means. The times are those of
	Specials/Tongue.lua: he aims for 0.55 seconds and the tongue is out on that very moment,
	he pulls for up to six, and what he holds he squeezes every 0.8, when `hold` is said again.

	── THE HANDS ON THE TONGUE ─────────────────────────────────────────────────
	What is drawn runs dead straight from a point 1.2 over the root and 0.6 before it to the
	other's middle, and stays there whatever the body does. So while he has somebody the mouth
	keeps to that point: he leans back from the feet, with the hips in front, and the
	hands reach for the line itself. The one he holds hangs six studs away, so there is no
	putting an arm round them; he has the line round his fists instead.
]]

local Tongue = {
	mirror = "seed",

	stance = {
		hips = { 0.2, -0.05, 0.02 },
		trunk = { -2, 6, -10 },
		waist = { -14, 6, 23 },
		r6_waist = { -14, 6, 17 },
		neck = { 9, -8, -32 },
		r6_neck = { 9, -8, -27 },
		shoulderR = { 16, 0, 5 },
		elbowR = 12,
		wristR = { 10, 0, 0 },
		shoulderL = { 20, 0, -4 },
		elbowL = 18,
		wristL = { 14, 0, 0 },
		footR = { 0.04, 0, -0.12 },
		turnR = { 0, -12, 0 },
		footL = { -0.08, 0, 0.22 },
		turnL = { 0, 18, 0 },
	},

	layers = {
		{ "waist", 1, 1.8, 0.27 },
		{ "neck", 1, 1.6, 0.27, phase = 0.55 },
		{ "neck", 3, 2.4, 0.13 },
		{ "hips", 1, 0.06, 0.13, phase = 0.2 },
		{ "trunk", 3, -1.2, 0.13, phase = 0.2 },
		{ "shoulderR", 1, 2.4, 0.22 },
		{ "shoulderL", 1, 2.4, 0.22, phase = 0.4 },
	},

	look = { every = 4.6, turn = 40, nod = 5, trunk = 0.25 },
	turning = { waist = 0.08, neck = 0.16, lean = 0.05, most = 24, steps = 0.42 },
	lag = { trunk = 0.6, most = 9 },

	-- One long leg, and then the other; the arms come along when they are ready.
	walk = {
		stride = 6.8,
		speed = 11,
		least = 0.66,
		feet = {
			R = { down = 0, up = 0.43, lift = 0.4, out = 0.04, heel = 30, toe = 16 },
			L = { down = 0.52, up = 0.95, lift = 0.5, out = 0.06, heel = 34, toe = 16 },
		},
		keys = {
			{
				at = 0.04,
				pose = {
					hips = { 0.06, -0.24, -0.02 },
					trunk = { -5, 12, -6 },
					waist = { -19, -6, 18 },
					neck = { 18, -6, -28 },
					shoulderR = { -4, 0, 6 },
					elbowR = 10,
					shoulderL = { 36, 0, -6 },
					elbowL = 24,
				},
			},
			{
				at = 0.28,
				pose = {
					hips = { 0.2, 0.02, 0 },
					trunk = { 0, 2, -14 },
					waist = { -9, 2, 26 },
					neck = { 3, -4, -34 },
					shoulderR = { 6, 0, 8 },
				},
			},
			{
				at = 0.56,
				pose = {
					hips = { 0.02, -0.26, -0.02 },
					trunk = { -6, -12, -3 },
					waist = { -21, 8, 14 },
					neck = { 20, 4, -24 },
					shoulderR = { 38, 0, 4 },
					elbowR = 22,
					shoulderL = { 0, 0, -8 },
					elbowL = 12,
				},
			},
			{
				at = 0.8,
				pose = {
					hips = { -0.06, 0.02, 0 },
					trunk = { -1, -2, 0 },
					waist = { -11, 4, 12 },
					neck = { 5, -4, -24 },
					shoulderL = { 12, 0, -10 },
				},
			},
		},
	},

	-- As near to running as he comes: he falls forward and the legs have to go after him.
	run = {
		stride = 8,
		speed = 15,
		least = 0.7,
		from = 12,
		full = 14.4,
		feet = {
			R = { down = 0, up = 0.37, lift = 0.5, out = 0.04, ahead = -0.1, heel = 40, toe = 14 },
			L = { down = 0.52, up = 0.89, lift = 0.6, out = 0.06, ahead = -0.1, heel = 44, toe = 14 },
		},
		keys = {
			{
				at = 0.04,
				pose = {
					hips = { 0.04, -0.3, 0 },
					trunk = { -14, 14, -5 },
					waist = { -22, -6, 12 },
					neck = { 30, -8, -20 },
					shoulderR = { -30, 0, 12 },
					elbowR = 16,
					shoulderL = { 30, 0, -14 },
					elbowL = 30,
				},
			},
			{
				at = 0.28,
				pose = { hips = { 0.12, -0.02, 0 }, trunk = { -10, 2, -9 }, neck = { 20, -4, -24 } },
			},
			{
				at = 0.56,
				pose = {
					hips = { 0, -0.32, 0 },
					trunk = { -15, -14, -2 },
					waist = { -24, 8, 9 },
					neck = { 32, 6, -16 },
					shoulderR = { 34, 0, 10 },
					elbowR = 34,
					shoulderL = { -32, 0, -14 },
					elbowL = 14,
				},
			},
			{
				at = 0.8,
				pose = { hips = { -0.04, -0.02, 0 }, trunk = { -10, -2, 0 }, neck = { 21, -4, -17 } },
			},
		},
	},

	gaits = {
		-- He gives ground as if he had all night: upright, a hand at his throat already.
		back = {
			back = true,
			stride = 5.4,
			speed = 11,
			least = 0.66,
			feet = {
				R = { down = 0, up = 0.56, ahead = -0.05, lift = 0.34, out = 0.1, heel = 8, toe = 24 },
				L = { down = 0.5, up = 0.06, ahead = -0.05, lift = 0.38, out = 0.12, heel = 8, toe = 24 },
			},
			keys = {
				{
					at = 0.05,
					pose = {
						hips = { 0.1, -0.16, -0.06 },
						trunk = { 6, 8, -8 },
						waist = { -6, 2, 14 },
						neck = { 10, -10, -18 },
						shoulderR = { 34, 50, 6 },
						elbowR = 112,
						wristR = { 0, 0, 0 },
						r6_shoulderR = { 84, 0, -34 },
						r6_elbowR = 0,
						shoulderL = { -14, 0, -20 },
						elbowL = 24,
					},
				},
				{ at = 0.3, pose = { hips = { 0.16, 0, -0.06 }, neck = { 7, -8, -22 } } },
				{
					at = 0.55,
					pose = {
						hips = { -0.02, -0.16, -0.06 },
						trunk = { 6, -8, -2 },
						waist = { -6, 4, 10 },
						neck = { 10, 4, -16 },
						shoulderL = { 16, 0, -22 },
						elbowL = 34,
					},
				},
				{ at = 0.8, pose = { hips = { -0.06, 0, -0.06 }, neck = { 7, 0, -18 } } },
			},
		},
	},

	acts = {
		-- He gathers it: back, chin up, a hand at the throat, and quite still. Then the head goes.
		aim = {
			lands = 0.55,
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.24,
					ease = "out",
					pose = {
						hips = { 0.02, -0.14, 0.16 },
						trunk = { 12, 0, -2 },
						waist = { 14, 0, 4 },
						neck = { 24, 0, -4 },
						shoulderR = { 28, 56, 4 },
						elbowR = 118,
						wristR = { 0, 0, 0 },
						r6_shoulderR = { 90, 0, -38 },
						r6_elbowR = 0,
						shoulderL = { -30, 0, -34 },
						elbowL = 26,
						footR = { 0.1, 0, -0.72 },
						turnR = { 0, -8, 0 },
						footL = { -0.16, 0, 0.62 },
						turnL = { -10, 24, 0 },
					},
				},
				{
					at = 0.43,
					pose = {
						hips = { 0.02, -0.18, 0.2 },
						trunk = { 13, 0, -2 },
						waist = { 16, 0, 4 },
						neck = { 27, 0, -4 },
					},
				},
				{
					at = 0.55,
					ease = "smooth",
					pose = {
						hips = { 0, -0.32, -0.3 },
						trunk = { -10, 0, 0 },
						waist = { -18, 0, 0 },
						neck = { 22, 0, 0 },
						shoulderR = { 40, 20, 24 },
						elbowR = 70,
						shoulderL = { 46, -14, -26 },
						elbowL = 56,
						turnL = { -26, 24, 0 },
					},
				},
			},
		},

		-- Hand over hand, with the feet against it. One pulls while the other goes for more.
		reel = {
			loop = 0.9,
			into = 0.16,
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, 0, -0.74 },
						trunk = { 13, 14, 0 },
						waist = { 4, 22, 0 },
						neck = { -12, -34, 0 },
						reachR = 1,
						handR = { 0.12, 4.2, -2.3 },
						poleR = { 0.5, -1, 0.1 },
						reachL = 1,
						handL = { -0.1, 4.26, -1.1 },
						poleL = { -0.5, -1, 0.1 },
						footR = { 0.16, 0, -1.4 },
						turnR = { 12, -10, 0 },
						footL = { -0.2, 0, -0.3 },
						turnL = { -10, 30, 0 },
					},
				},
				{
					at = 0.3,
					ease = "out",
					pose = {
						hips = { 0, -0.06, -0.8 },
						trunk = { 20, -5, 0 },
						waist = { 9, -10, 0 },
						neck = { -18, 12, 0 },
						handR = { 0.14, 4.26, -1.15 },
						handL = { -0.95, 4.3, -1.7 },
					},
				},
				{
					at = 0.45,
					pose = {
						trunk = { 13, -14, 0 },
						waist = { 4, -22, 0 },
						neck = { -12, 34, 0 },
						hips = { 0, 0, -0.74 },
						handR = { 0.12, 4.26, -1.1 },
						handL = { -0.1, 4.2, -2.3 },
					},
				},
				{
					at = 0.75,
					ease = "out",
					pose = {
						hips = { 0, -0.06, -0.8 },
						trunk = { 20, 5, 0 },
						waist = { 9, 10, 0 },
						neck = { -18, -12, 0 },
						handL = { -0.14, 4.26, -1.15 },
						handR = { 0.95, 4.3, -1.7 },
					},
				},
				{
					at = 0.9,
					pose = {
						trunk = { 13, 14, 0 },
						waist = { 4, 22, 0 },
						neck = { -12, -34, 0 },
						hips = { 0, 0, -0.74 },
						handL = { -0.1, 4.26, -1.1 },
						handR = { 0.12, 4.2, -2.3 },
					},
				},
			},
		},

		-- Has you. The line is round both fists, and on the beat he hauls it in against his chest.
		-- Said again at every squeeze, which is where this begins.
		hold = {
			loop = 0.8,
			into = 0.1,
			layers = { { "waist", 2, 1.8, 7, shakes = true }, { "neck", 3, 1.6, 7.5, shakes = true } },
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, -0.06, -0.64 },
						trunk = { 17, -10, 0 },
						waist = { 2, -16, 4 },
						neck = { -12, 24, -6 },
						reachR = 1,
						handR = { 0.16, 4.24, -0.95 },
						poleR = { 0.8, -1, 0.3 },
						reachL = 1,
						handL = { -0.1, 4.12, -1.4 },
						poleL = { -0.7, -1, 0.1 },
						footR = { 0.2, 0, -1.1 },
						turnR = { 10, -10, 0 },
						footL = { -0.26, 0, 0.05 },
						turnL = { -16, 30, 0 },
					},
				},
				{
					at = 0.12,
					ease = "out",
					pose = { hips = { 0, -0.1, -0.62 }, trunk = { 20, -6, 0 }, neck = { -15, 24, -8 } },
				},
				{
					at = 0.6,
					pose = {
						hips = { 0, -0.04, -0.2 },
						trunk = { -8, 8, 0 },
						waist = { -8, 10, 6 },
						neck = { 14, -14, -14 },
						handR = { 0.14, 3.94, -2.25 },
						handL = { -0.12, 3.83, -2.7 },
					},
				},
				{
					at = 0.8,
					ease = "into",
					pose = {
						hips = { 0, -0.06, -0.64 },
						trunk = { 17, -10, 0 },
						waist = { 2, -16, 4 },
						neck = { -12, 24, -6 },
						handR = { 0.16, 4.24, -0.95 },
						handL = { -0.1, 4.12, -1.4 },
					},
				},
			},
		},

		-- It is gone, or it never got there. He goes down over it, three coughs, and comes up slowly.
		recover = {
			still = true,
			part = "named",
			into = 0.16,
			out = 0.4,
			keys = {
				{
					at = 0.18,
					ease = "out",
					pose = {
						hips = { 0.04, -0.1, 0.1 },
						trunk = { 2, 0, -2 },
						waist = { 6, 0, 4 },
						neck = { 10, 0, -8 },
						shoulderR = { 40, 0, 24 },
						elbowR = 50,
						shoulderL = { 40, 0, -24 },
						elbowL = 50,
					},
				},
				{
					at = 0.5,
					ease = "smooth",
					pose = {
						hips = { 0.04, -0.26, 0.24 },
						trunk = { -22, 0, -3 },
						waist = { -38, 0, 6 },
						neck = { 6, 0, -8 },
						shoulderR = { 72, 48, 0 },
						elbowR = 96,
						r6_shoulderR = { 80, 0, -16 },
						shoulderL = { 70, 0, -8 },
						elbowL = 18,
					},
				},
				{
					at = 0.61,
					ease = "out",
					pose = {
						hips = { 0.04, -0.34, 0.2 },
						trunk = { -26, 0, -3 },
						waist = { -44, 0, 6 },
						neck = { -8, 0, -6 },
					},
				},
				{
					at = 0.8,
					pose = {
						hips = { 0.04, -0.24, 0.22 },
						trunk = { -20, 0, -3 },
						waist = { -34, 0, 8 },
						neck = { 10, 4, -10 },
					},
				},
				{
					at = 0.92,
					ease = "out",
					pose = {
						hips = { 0.04, -0.34, 0.2 },
						trunk = { -25, 0, -3 },
						waist = { -46, 0, 6 },
						neck = { -8, 0, -6 },
					},
				},
				{
					at = 1.12,
					pose = {
						hips = { 0.04, -0.2, 0.18 },
						trunk = { -16, 0, -4 },
						waist = { -28, 0, 9 },
						neck = { 14, 6, -12 },
					},
				},
				{
					at = 1.24,
					ease = "out",
					pose = {
						hips = { 0.04, -0.28, 0.18 },
						trunk = { -20, 0, -4 },
						waist = { -38, 0, 8 },
						neck = { -2, 0, -10 },
					},
				},
				{
					at = 1.75,
					pose = {
						hips = { 0.08, -0.12, 0.08 },
						trunk = { -6, 2, -6 },
						waist = { -18, 2, 13 },
						neck = { 4, -4, -20 },
						shoulderR = { 44, 26, 4 },
						elbowR = 60,
						r6_shoulderR = { 44, 0, 0 },
						shoulderL = { 30, 0, -6 },
					},
				},
				{
					at = 2.2,
					pose = {
						hips = { 0.12, -0.06, 0.02 },
						trunk = { -2, 6, -10 },
						waist = { -14, 6, 23 },
						neck = { 9, -8, -32 },
						shoulderR = { 16, 0, 5 },
						elbowR = 12,
						shoulderL = { 20, 0, -4 },
						elbowL = 18,
					},
				},
			},
		},

		-- Into the crook of the arm, twice. Said with his rasp, on top of whatever he does.
		cough = {
			adds = true,
			keys = {
				{
					at = 0.26,
					pose = {
						waist = { 5, 0, 0 },
						neck = { 4, 16, 10 },
						shoulderL = { 74, -50, 34 },
						r6_shoulderL = { 92, 0, 62 },
						elbowL = 84,
						r6_elbowL = 0,
					},
				},
				{
					at = 0.37,
					ease = "out",
					pose = {
						hips = { 0, -0.1, 0.06 },
						trunk = { -6, 0, 2 },
						waist = { -15, 0, 0 },
						neck = { -12, 20, 10 },
					},
				},
				{
					at = 0.58,
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 2, 0, 0 },
						neck = { 0, 16, 10 },
					},
				},
				{
					at = 0.7,
					ease = "out",
					pose = {
						hips = { 0, -0.12, 0.06 },
						trunk = { -7, 0, 2 },
						waist = { -18, 0, 0 },
						neck = { -13, 20, 10 },
					},
				},
				{
					at = 0.95,
					pose = {
						hips = { 0, -0.02, 0 },
						trunk = { -1, 0, 0 },
						waist = { -3, 0, 0 },
						neck = { -2, 14, 8 },
					},
				},
				{
					at = 1.4,
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
					},
				},
			},
		},

		-- A long arm, from low behind him and up across. It is all he has when somebody is close.
		claw = {
			still = true,
			lands = 0.15,
			part = "named",
			into = 0.05,
			out = 0.24,
			keys = {
				{
					at = 0.075,
					ease = "out",
					pose = {
						hips = { 0.12, -0.12, 0.1 },
						trunk = { -2, -10, -6 },
						waist = { -8, -20, 6 },
						neck = { 8, 24, -14 },
						shoulderR = { -20, 0, 50 },
						elbowR = 20,
					},
				},
				{
					at = 0.165,
					ease = "into",
					pose = {
						hips = { -0.04, -0.2, -0.24 },
						trunk = { -10, 12, 0 },
						waist = { -14, 24, 4 },
						neck = { 18, -30, -10 },
						shoulderR = { 92, 0, 8 },
						elbowR = 10,
						shoulderL = { -16, 0, -20 },
					},
				},
				{
					at = 0.33,
					ease = "out",
					pose = {
						waist = { -12, 34, 4 },
						neck = { 16, -40, -10 },
						shoulderR = { 100, 0, -34 },
						elbowR = 30,
					},
				},
				{
					at = 0.75,
					pose = {
						hips = { 0.2, -0.05, 0.02 },
						trunk = { -2, 6, -10 },
						waist = { -14, 6, 23 },
						neck = { 9, -8, -32 },
						shoulderR = { 16, 0, 5 },
						elbowR = 12,
						shoulderL = { 20, 0, -4 },
						elbowL = 18,
					},
				},
			},
		},

		-- He bends like a reed: the hips first, the head last, and all of him whips back.
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.12,
			out = 0.22,
			keys = {
				{
					at = 0.12,
					ease = "snap",
					pose = {
						hips = { 0, -0.12, 0.6 },
						trunk = { 6, 0, 0 },
						waist = { 22, 0, 0 },
						neck = { -18, 0, 0 },
						shoulderR = { 60, 0, 34 },
						elbowR = 14,
						shoulderL = { 60, 0, -34 },
						elbowL = 14,
					},
				},
				{
					at = 0.32,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0.44 },
						trunk = { 14, 0, 0 },
						waist = { 26, 0, 0 },
						neck = { 26, 0, 0 },
						shoulderR = { 26, 0, 58 },
						shoulderL = { 44, 0, -66 },
					},
				},
				{
					at = 0.58,
					pose = {
						hips = { 0, -0.24, 0.1 },
						trunk = { -14, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { -8, 0, 0 },
						shoulderR = { 54, 0, 14 },
						shoulderL = { 60, 0, -14 },
					},
				},
				{
					at = 0.9,
					pose = {
						hips = { 0, -0.05, 0 },
						trunk = { 0, 0, 0 },
						waist = { -4, 0, 0 },
						neck = { 2, 0, 0 },
						shoulderR = { 16, 0, 5 },
						elbowR = 12,
						shoulderL = { 20, 0, -4 },
						elbowL = 18,
					},
				},
			},
		},

		-- All arms and legs, and none of them of any help.
		jump = {
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.18,
					ease = "out",
					pose = {
						loose = 1,
						hipR = { 44, 0, 4 },
						kneeR = 58,
						hipL = { -8, 0, -4 },
						kneeL = 24,
						turnR = { -26, 0, 0 },
						turnL = { -34, 0, 0 },
						trunk = { -4, 4, -4 },
						waist = { -8, 4, 10 },
						neck = { 14, -4, -18 },
						shoulderR = { -30, 0, 26 },
						elbowR = 16,
						shoulderL = { 54, 0, -26 },
						elbowL = 24,
					},
				},
			},
		},
		fall = {
			hold = true,
			into = 0.2,
			layers = { { "shoulderR", 1, 12, 1.7 }, { "shoulderL", 1, 12, 1.7, phase = 0.4 } },
			keys = {
				{
					at = 0.28,
					pose = {
						loose = 1,
						hipR = { 26, 0, 6 },
						kneeR = 30,
						hipL = { -14, 0, -8 },
						kneeL = 30,
						turnR = { -18, 0, 0 },
						turnL = { -24, 0, 0 },
						trunk = { 4, 4, -4 },
						waist = { 2, 4, 10 },
						neck = { -12, -4, -18 },
						shoulderR = { 40, 0, 96 },
						elbowR = 20,
						shoulderL = { 30, 0, -108 },
						elbowL = 20,
					},
				},
			},
		},
		land = {
			part = "named",
			into = 0.06,
			out = 0.24,
			keys = {
				{
					at = 0.1,
					ease = "out",
					pose = {
						hips = { 0.1, -0.7, 0.1 },
						trunk = { -14, 4, -4 },
						waist = { -34, 4, 12 },
						neck = { 26, -8, -20 },
						shoulderR = { 40, 0, 40 },
						elbowR = 14,
						shoulderL = { 40, 0, -44 },
						elbowL = 14,
					},
				},
				{
					at = 0.3,
					pose = {
						hips = { 0.14, -0.42, 0.06 },
						waist = { -30, 4, 18 },
						neck = { 2, -8, -30 },
						shoulderR = { 30, 0, 8 },
						shoulderL = { 34, 0, -10 },
					},
				},
				{
					at = 0.66,
					pose = {
						hips = { 0.2, -0.05, 0.02 },
						trunk = { -2, 6, -10 },
						waist = { -14, 6, 23 },
						neck = { 9, -8, -32 },
						shoulderR = { 16, 0, 5 },
						elbowR = 12,
						shoulderL = { 20, 0, -4 },
						elbowL = 18,
					},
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

return Tongue
