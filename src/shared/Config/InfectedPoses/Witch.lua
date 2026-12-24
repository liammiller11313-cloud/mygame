--!strict
--[[
	The Witch — somebody who sits and cries, and must be left alone.

	She sits on the floor with her knees drawn up and her face in her hands, and rocks. That is
	real: her hips are down there, on the server as well, and her head is where one sees it.
	Woken, the hands come down first, the head comes up slowly, and then she is on her feet at
	once. She hunts with both arms straight out before her and her body quite still over long
	steps; everything else in the game sways when it runs, and she does not.

	See Config/InfectedPoses for what everything means. The times are Specials/Witch.lua's:
	0.9 to wake, a blow at 0.25 and the next after 1.4, which she fills with three more.
]]

local Witch = {
	mirror = "seed",

	stance = {
		hips = { 0, -0.14, 0.05 },
		trunk = { -12, 0, 0 },
		waist = { -14, 0, 0 },
		neck = { 22, 0, 0 },
		shoulderR = { 46, 0, 14 },
		elbowR = 34,
		wristR = { -12, 0, 0 },
		shoulderL = { 40, 0, -14 },
		elbowL = 40,
		wristL = { -12, 0, 0 },
		footR = { 0.05, 0, 0.3 },
		turnR = { 0, -8, 0 },
		footL = { -0.05, 0, -0.2 },
		turnL = { 0, 8, 0 },
	},

	layers = {
		{ "waist", 1, 1.6, 0.6 },
		{ "shoulderR", 1, 3, 0.6, phase = 0.2 },
		{ "shoulderL", 1, 3, 0.6, phase = 0.3 },
		{ "wristR", 1, 8, 1.7, walks = true },
		{ "wristL", 1, 8, 1.5, walks = true, phase = 0.4 },
	},

	look = { every = 2.6, turn = 24, nod = 4, trunk = 0.1 },
	turning = { waist = 0.03, neck = 0.06, lean = 0, most = 12, steps = 0.5 },
	lag = { trunk = 0.12, most = 4 },

	-- Going somewhere to cry: bent, small steps, the hands before her face.
	walk = {
		stride = 3.4,
		speed = 6,
		least = 0.7,
		feet = {
			R = { down = 0, up = 0.6, lift = 0.16, out = -0.12, heel = 18, toe = 4 },
			L = { down = 0.5, up = 0.1, lift = 0.16, out = -0.12, heel = 18, toe = 4 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0.04, -0.2, 0.1 },
					trunk = { -22, 3, -2 },
					waist = { -26, 3, 0 },
					neck = { -16, 0, 3 },
					shoulderR = { 90, 46, 0 },
					elbowR = 116,
					shoulderL = { 90, -46, 0 },
					elbowL = 116,
				},
			},
			{ at = 0.25, pose = { hips = { 0.08, -0.14, 0.1 }, waist = { -23, 0, 0 } } },
			{
				at = 0.5,
				pose = {
					hips = { -0.04, -0.2, 0.1 },
					trunk = { -22, -3, 2 },
					waist = { -26, -3, 0 },
					neck = { -16, 0, -3 },
				},
			},
			{ at = 0.75, pose = { hips = { -0.08, -0.14, 0.1 }, waist = { -23, 0, 0 } } },
		},
	},

	-- Only the legs run.
	run = {
		stride = 12.5,
		speed = 28,
		least = 0.6,
		from = 0,
		full = 0.1,
		feet = {
			R = { down = 0, up = 0.22, ahead = -0.12, lift = 0.7, heel = 62, toe = 14 },
			L = { down = 0.5, up = 0.72, ahead = -0.12, lift = 0.7, heel = 62, toe = 14 },
		},
		keys = {
			{
				at = 0.05,
				pose = {
					hips = { 0, -0.34, 0 },
					trunk = { -20, 5, 0 },
					waist = { -6, -5, 0 },
					neck = { 20, 0, 0 },
					shoulderR = { 112, 0, 5 },
					elbowR = 4,
					wristR = { -26, 0, 0 },
					shoulderL = { 108, 0, -5 },
					elbowL = 6,
					wristL = { -26, 0, 0 },
				},
			},
			{ at = 0.3, pose = { hips = { 0, -0.2, 0 }, trunk = { -20, 0, 0 }, waist = { -6, 0, 0 } } },
			{ at = 0.55, pose = { hips = { 0, -0.34, 0 }, trunk = { -20, -5, 0 }, waist = { -6, 5, 0 } } },
			{ at = 0.8, pose = { hips = { 0, -0.2, 0 }, trunk = { -20, 0, 0 }, waist = { -6, 0, 0 } } },
		},
	},

	acts = {
		mourn = {
			hold = true,
			still = true,
			into = 0.2,
			out = 0.3,
			layers = {
				-- Rocking, by two slow beats that never meet twice in the same way.
				{ "waist", 1, 4.8, 0.29 },
				{ "waist", 1, 3.2, 0.187, phase = 0.3 },
				{ "waist", 3, 2, 0.121 },
				{ "neck", 2, 5, 0.083 },
				{ "neck", 3, 4, 0.147, phase = 0.6 },
				-- And the sobs: three quick ones that add up now and then, and then are gone.
				{ "waist", 1, 1.5, 2.31, shakes = true },
				{ "waist", 1, 1.5, 2.72, shakes = true },
				{ "waist", 1, 1.3, 3.05, shakes = true },
				{ "neck", 1, 2, 2.31, phase = 0.45, shakes = true },
				{ "neck", 1, 2, 2.72, phase = 0.45, shakes = true },
			},
			keys = {
				-- Down onto her heels first, and then she lets herself go.
				{
					at = 0.32,
					pose = {
						-- How the legs will lie. They stand until she sits, and must know it by then.
						hipR = { 141, 0, 4 },
						kneeR = 96,
						hipL = { 143, 0, -4 },
						kneeL = 96,
						r6_hipR = { 129, 0, 5 },
						r6_kneeR = 0,
						r6_hipL = { 129, 0, -5 },
						r6_kneeL = 0,
						hips = { 0, -1.15, 0.45 },
						trunk = { -28, 0, 0 },
						waist = { -26, 0, 0 },
						neck = { -6, 0, 0 },
						reachR = 0.5,
						handR = { 0.8, 1.6, -1.3 },
						poleR = { 0.5, -1, -0.1 },
						reachL = 0.5,
						handL = { -0.8, 1.6, -1.3 },
						poleL = { -0.5, -1, -0.1 },
						footR = { 0.05, 0, -0.1 },
						turnR = { 0, 0, 0 },
						footL = { -0.05, 0, -0.2 },
						turnL = { 0, 0, 0 },
						r6_hips = { 0, -0.5, 0.6 },
						r6_footR = { 0, 0, -1 },
						r6_footL = { 0, 0, -1.1 },
					},
				},
				{
					at = 0.52,
					pose = {
						hips = { 0, -1.58, 0.68 },
						trunk = { -12, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { -26, 0, 0 },
						reachR = 1,
						handR = { 0.5, 1.7, -1.1 },
						reachL = 1,
						handL = { -0.5, 1.7, -1.1 },
						footR = { 0.05, 0, -0.5 },
						footL = { -0.05, 0, -0.5 },
						r6_hips = { 0, -1.25, 0.65 },
						r6_footR = { 0, 0, -1.2 },
						r6_footL = { 0, 0, -1.2 },
					},
				},
				{
					at = 0.76,
					pose = {
						hips = { 0, -1.64, 0.7 },
						trunk = { -6, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { -34, 0, 0 },
						reachR = 1,
						handR = { 0.42, 1.75, -0.95 },
						poleR = { 0.5, -1, -0.1 },
						reachL = 1,
						handL = { -0.42, 1.75, -0.95 },
						poleL = { -0.5, -1, -0.1 },
						wristR = { 0, 0, 0 },
						wristL = { 0, 0, 0 },
						loose = 1,
						hipR = { 141, 0, 4 },
						kneeR = 96,
						turnR = { -39, 0, 0 },
						hipL = { 143, 0, -4 },
						kneeL = 96,
						turnL = { -41, 0, 0 },
						r6_hips = { 0, -1.48, 0.7 },
						r6_hipR = { 129, 0, 5 },
						r6_kneeR = 0,
						r6_hipL = { 129, 0, -5 },
						r6_kneeL = 0,
					},
				},
			},
		},

		-- The hands down. The head up, slowly. And then all at once.
		wake = {
			lands = 0.9,
			hold = true,
			into = 0.14,
			-- Long, so that setting off does not show the first step of her other walk.
			out = 0.42,
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, -1.64, 0.7 },
						trunk = { -6, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { -34, 0, 0 },
						reachR = 1,
						handR = { 0.42, 1.75, -0.95 },
						poleR = { 0.5, -1, -0.1 },
						reachL = 1,
						handL = { -0.42, 1.75, -0.95 },
						poleL = { -0.5, -1, -0.1 },
						wristR = { 0, 0, 0 },
						wristL = { 0, 0, 0 },
						loose = 1,
						hipR = { 141, 0, 4 },
						kneeR = 96,
						turnR = { -39, 0, 0 },
						hipL = { 143, 0, -4 },
						kneeL = 96,
						turnL = { -41, 0, 0 },
						r6_hips = { 0, -1.48, 0.7 },
						r6_hipR = { 129, 0, 5 },
						r6_kneeR = 0,
						r6_hipL = { 129, 0, -5 },
						r6_kneeL = 0,
					},
				},
				{
					at = 0.28,
					pose = {
						neck = { -28, 0, 0 },
						handR = { 1.15, 0.8, -1.1 },
						poleR = { 1, -0.2, 0.6 },
						handL = { -1.15, 0.8, -1 },
						poleL = { -1, -0.2, 0.6 },
					},
				},
				{
					at = 0.62,
					ease = "smooth",
					pose = {
						waist = { -26, 0, 0 },
						neck = { 34, 0, 8 },
						handR = { 1.4, 0.7, -0.6 },
						handL = { -1.4, 0.7, -0.5 },
					},
				},
				{
					at = 0.8,
					ease = "out",
					pose = {
						hips = { 0, 0.02, -0.05 },
						trunk = { 4, 0, 0 },
						waist = { 8, 0, 0 },
						neck = { 4, 0, 0 },
						reachR = 0,
						reachL = 0,
						loose = 0,
						shoulderR = { 84, 0, 72 },
						elbowR = 40,
						wristR = { -30, 0, 0 },
						shoulderL = { 84, 0, -72 },
						elbowL = 40,
						wristL = { -30, 0, 0 },
						footR = { 0.2, 0, 0.6 },
						turnR = { -20, -10, 0 },
						footL = { -0.2, 0, -0.5 },
						turnL = { 0, 10, 0 },
						r6_hips = { 0, 0.02, -0.05 },
					},
				},
				{
					at = 0.9,
					ease = "smooth",
					pose = {
						hips = { 0, -0.3, -0.2 },
						trunk = { -14, 0, 0 },
						waist = { -4, 0, 0 },
						neck = { 16, 0, 0 },
						shoulderR = { 100, 0, 34 },
						elbowR = 16,
						shoulderL = { 98, 0, -34 },
						elbowL = 18,
					},
				},
			},
		},

		-- She stops for nothing: this lies over whatever she is doing.
		call = {
			adds = true,
			keys = {
				{
					at = 0.2,
					ease = "out",
					pose = {
						hips = { 0, 0.08, -0.15 },
						trunk = { 16, 0, 0 },
						waist = { 22, 0, 0 },
						neck = { 24, 0, 0 },
						shoulderR = { -86, 0, 52 },
						elbowR = 2,
						wristR = { -20, 0, 0 },
						shoulderL = { -86, 0, -52 },
						elbowL = 2,
						wristL = { -20, 0, 0 },
					},
				},
				{
					at = 0.95,
					pose = {
						trunk = { 19, 0, 0 },
						waist = { 25, 0, 0 },
						neck = { 28, 0, 0 },
						shoulderR = { -94, 0, 58 },
						shoulderL = { -94, 0, -58 },
					},
				},
				{
					at = 1.3,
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

		-- From over her head, one and the other and again, until the next one is due.
		claw = {
			lands = 0.25,
			part = "named",
			into = 0.07,
			out = 0.32,
			keys = {
				{
					at = 0.15,
					ease = "out",
					pose = {
						hips = { 0, -0.05, 0.1 },
						trunk = { 2, 0, 0 },
						waist = { 8, -8, 0 },
						neck = { 2, 8, 0 },
						shoulderR = { 172, 0, 22 },
						elbowR = 40,
						shoulderL = { 164, 0, -24 },
						elbowL = 46,
					},
				},
				{
					at = 0.26,
					ease = "into",
					pose = {
						hips = { 0, -0.42, -0.25 },
						trunk = { -24, 6, 0 },
						waist = { -16, 22, 0 },
						neck = { 34, -24, 0 },
						shoulderR = { 62, 0, -12 },
						elbowR = 8,
						shoulderL = { 128, 0, -30 },
						elbowL = 52,
					},
				},
				{
					at = 0.39,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0 },
						trunk = { -8, 0, 0 },
						waist = { 0, -8, 0 },
						neck = { 10, 8, 0 },
						shoulderR = { 34, 0, -18 },
						elbowR = 20,
						shoulderL = { 172, 0, -22 },
						elbowL = 40,
					},
				},
				{
					at = 0.53,
					ease = "into",
					pose = {
						hips = { 0, -0.42, -0.25 },
						trunk = { -24, -6, 0 },
						waist = { -16, -22, 0 },
						neck = { 34, 24, 0 },
						shoulderL = { 62, 0, 12 },
						elbowL = 8,
						shoulderR = { 128, 0, 30 },
						elbowR = 52,
					},
				},
				{
					at = 0.66,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0 },
						trunk = { -8, 0, 0 },
						waist = { 0, 8, 0 },
						neck = { 10, -8, 0 },
						shoulderL = { 34, 0, 18 },
						elbowL = 20,
						shoulderR = { 172, 0, 22 },
						elbowR = 40,
					},
				},
				{
					at = 0.8,
					ease = "into",
					pose = {
						hips = { 0, -0.42, -0.25 },
						trunk = { -24, 6, 0 },
						waist = { -16, 22, 0 },
						neck = { 34, -24, 0 },
						shoulderR = { 62, 0, -12 },
						elbowR = 8,
						shoulderL = { 128, 0, -30 },
						elbowL = 52,
					},
				},
				{
					at = 0.93,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0 },
						trunk = { -8, 0, 0 },
						waist = { 0, -8, 0 },
						neck = { 10, 8, 0 },
						shoulderR = { 34, 0, -18 },
						elbowR = 20,
						shoulderL = { 172, 0, -22 },
						elbowL = 40,
					},
				},
				{
					at = 1.07,
					ease = "into",
					pose = {
						hips = { 0, -0.42, -0.25 },
						trunk = { -24, -6, 0 },
						waist = { -16, -22, 0 },
						neck = { 34, 24, 0 },
						shoulderL = { 62, 0, 12 },
						elbowL = 8,
						shoulderR = { 128, 0, 30 },
						elbowR = 52,
					},
				},
				{
					at = 1.3,
					pose = {
						hips = { 0, -0.2, 0 },
						trunk = { -14, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { 20, 0, 0 },
						shoulderL = { 90, 0, -12 },
						elbowL = 20,
						shoulderR = { 100, 0, 14 },
						elbowR = 24,
					},
				},
			},
		},

		jump = {
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.15,
					ease = "out",
					pose = {
						trunk = { -22, 0, 0 },
						waist = { -4, 0, 0 },
						neck = { 22, 0, 0 },
						shoulderR = { 110, 0, 10 },
						elbowR = 6,
						shoulderL = { 104, 0, -10 },
						elbowL = 8,
						loose = 1,
						hipR = { 46, 0, 4 },
						kneeR = 54,
						hipL = { -8, 0, -4 },
						kneeL = 34,
						turnR = { -30, 0, 0 },
						turnL = { -36, 0, 0 },
					},
				},
			},
		},

		fall = {
			hold = true,
			into = 0.2,
			keys = {
				{
					at = 0.3,
					pose = {
						trunk = { -12, 0, 0 },
						waist = { 2, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { 130, 0, 38 },
						elbowR = 18,
						shoulderL = { 126, 0, -40 },
						elbowL = 22,
						loose = 1,
						hipR = { 22, 0, 6 },
						kneeR = 26,
						hipL = { 2, 0, -6 },
						kneeL = 30,
						turnR = { -30, 0, 0 },
						turnL = { -30, 0, 0 },
					},
				},
			},
		},
	},
}

return Witch
