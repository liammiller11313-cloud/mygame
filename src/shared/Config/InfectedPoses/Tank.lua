--!strict
--[[
	The Tank — a gorilla that has never been stopped.

	It goes on its fists. The trunk lies forward over them, the arms are its front legs, the
	shoulders roll and the head hangs low between them, looking up at whoever it wants. Walking,
	every fist is put down by itself; running it gallops, both feet and then both fists, and the
	back heaves with it. It stands up for three things only: to swing, to throw and to roar.

	The hands are in studs (handR), for a body of this size: 13.6 of them tall. They are where a
	planted fist is under a Tank at the speed that walk is written for, so they go back over the
	ground just as fast as the feet do. An arm too short to reach there hangs over the spot.

	The times are the ones Specials/Tank.lua runs by: 0.4 to the blow of a swing and 0.35 after,
	1.1 for the tear, 1.5 (0.9 enraged) open after a swing at nobody. The rock hangs 12 studs over
	the floor and 2 ahead, 5.5 across, and leaves from there.
]]

local Tank = {
	stance = {
		hips = { 0, -0.52, 0.4 },
		trunk = { -39, 0, 0 },
		waist = { -28, 0, 0 },
		neck = { 56, 0, 0 },
		reachR = 1,
		handR = { 2.9, 0.4, -4 },
		poleR = { 0.7, 0.1, 0.9 },
		shoulderR = { 30, 0, 14 },
		elbowR = 20,
		reachL = 1,
		handL = { -2.9, 0.4, -4 },
		poleL = { -0.7, 0.1, 0.9 },
		shoulderL = { 30, 0, -14 },
		elbowL = 20,
		footR = { 0.2, 0, 0.35 },
		turnR = { 0, -12, 0 },
		footL = { -0.2, 0, 0 },
		turnL = { 0, 12, 0 },
		r6_hips = { 0, -0.5, 0.45 },
		r6_waist = { -34, 0, 0 },
		r6_neck = { 60, 0, 0 },
		r6_footR = { 0.15, 0, 0.9 },
		r6_footL = { -0.15, 0, 0.5 },
	},

	layers = {
		{ "waist", 1, 3, 0.36 },
		{ "hips", 2, 0.05, 0.36, phase = 0.3 },
		{ "neck", 1, 2.4, 0.36, phase = 0.55 },
		{ "waist", 3, 1.6, 0.17 },
	},

	look = { every = 3.6, turn = 40, nod = 6, trunk = 0.25 },
	turning = { waist = 0.12, neck = 0.08, lean = 0.05, most = 20, steps = 0.4 },
	lag = { trunk = 0.4, most = 9 },

	-- What it stalks at: right fist with the left foot, and the weight rolls onto each.
	walk = {
		stride = 5.6,
		speed = 13.7,
		least = 0.6,
		feet = {
			R = { down = 0.52, up = 0.02, ahead = -0.1, lift = 0.45, out = 0.2, heel = 30, toe = 8 },
			L = { down = 0.02, up = 0.52, ahead = -0.1, lift = 0.45, out = 0.2, heel = 30, toe = 8 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0.06, -0.50, 0.35 },
					trunk = { -39, -7, 3 },
					waist = { -28, 14, 6 },
					neck = { 56, -8, -8 },
					handR = { 2.7, 0.4, -7.2 },
					handL = { -2.9, 0.5, -0.9 },
				},
			},
			{
				at = 0.12,
				pose = {
					hips = { 0.02, -0.60, 0.35 },
					trunk = { -41, -5, 1 },
					waist = { -30, 9, -6 },
					neck = { 59, -5, 5 },
					handR = { 2.8, 0.4, -5.6 },
					handL = { -3.3, 1.5, -1.2 },
				},
			},
			{
				at = 0.25,
				pose = { hips = { -0.1, -0.48, 0.35 }, handR = { 2.9, 0.4, -4 }, handL = { -3.5, 2, -3.6 } },
			},
			{
				at = 0.4,
				pose = {
					hips = { -0.1, -0.44, 0.35 },
					trunk = { -38, 4, -2 },
					waist = { -27, -8, -5 },
					neck = { 55, 4, 6 },
					handR = { 2.9, 0.4, -2.2 },
					handL = { -3, 1.5, -6.6 },
				},
			},
			{
				at = 0.5,
				pose = {
					hips = { -0.06, -0.50, 0.35 },
					trunk = { -39, 7, -3 },
					waist = { -28, -14, -6 },
					neck = { 56, 8, 8 },
					handR = { 2.9, 0.5, -0.9 },
					handL = { -2.7, 0.4, -7.2 },
				},
			},
			{
				at = 0.62,
				pose = {
					hips = { -0.02, -0.60, 0.35 },
					trunk = { -41, 5, -1 },
					waist = { -30, -9, 6 },
					neck = { 59, 5, -5 },
					handR = { 3.3, 1.5, -1.2 },
					handL = { -2.8, 0.4, -5.6 },
				},
			},
			{
				at = 0.75,
				pose = { hips = { 0.1, -0.48, 0.35 }, handR = { 3.5, 2, -3.6 }, handL = { -2.9, 0.4, -4 } },
			},
			{
				at = 0.9,
				pose = {
					hips = { 0.1, -0.44, 0.35 },
					trunk = { -38, -4, 2 },
					waist = { -27, 8, 5 },
					neck = { 55, -4, -6 },
					handR = { 3, 1.5, -6.6 },
					handL = { -2.9, 0.4, -2.2 },
				},
			},
		},
	},

	-- The gallop. Feet at 0 and gone by 0.3, fists at 0.5 and gone by 0.8, and nothing between.
	run = {
		stride = 9,
		speed = 22,
		least = 0.6,
		from = 14.5,
		full = 19,
		feet = {
			R = { down = 0, up = 0.28, ahead = 0, lift = 0.75, out = 0.35, heel = 48, toe = 10 },
			L = { down = 0.07, up = 0.34, ahead = 0, lift = 0.75, out = 0.35, heel = 48, toe = 10 },
		},
		keys = {
			-- The feet come down under it, the back is round, the fists are already off.
			{
				at = 0.02,
				pose = {
					hips = { 0, -0.64, 0 },
					trunk = { -31, 0, 0 },
					waist = { -46, 4, 3 },
					neck = { 66, -4, -3 },
					handR = { 3.2, 1.8, -1.6 },
					handL = { -3.2, 1.2, -0.6 },
				},
			},
			-- It pushes, and opens.
			{
				at = 0.2,
				pose = {
					hips = { 0, -0.48, -0.1 },
					trunk = { -29, 0, 0 },
					waist = { -28, 0, 0 },
					neck = { 46, 0, 0 },
					handR = { 3.5, 3.4, -5.4 },
					handL = { -3.6, 3, -4 },
				},
			},
			-- Off the ground, long, the fists far ahead.
			{
				at = 0.38,
				pose = {
					hips = { 0, -0.28, 0 },
					trunk = { -39, 0, 0 },
					waist = { -16, -4, -3 },
					neck = { 46, 4, 3 },
					handR = { 3, 2.4, -8.2 },
					handL = { -3.2, 2.9, -7.4 },
				},
			},
			-- Down on them.
			{
				at = 0.52,
				pose = {
					hips = { 0, -0.22, 0.1 },
					trunk = { -51, 0, 0 },
					waist = { -24, -5, -4 },
					neck = { 64, 5, 4 },
					handR = { 2.7, 0.4, -7 },
					handL = { -2.8, 0.7, -7.8 },
				},
			},
			{
				at = 0.66,
				pose = {
					hips = { 0, -0.20, 0.1 },
					trunk = { -55, 0, 0 },
					waist = { -32, 0, 0 },
					neck = { 74, 0, 0 },
					handR = { 2.8, 0.4, -4 },
					handL = { -2.7, 0.4, -5.4 },
				},
			},
			{
				at = 0.82,
				pose = {
					hips = { 0, -0.36, 0.05 },
					trunk = { -45, 0, 0 },
					waist = { -44, 5, 4 },
					neck = { 74, -5, -4 },
					handR = { 2.9, 0.5, -0.9 },
					handL = { -2.8, 0.4, -2.2 },
				},
			},
		},
	},

	acts = {
		-- One arm from far behind and low, and everything it weighs goes round after it.
		swing = {
			lands = 0.4,
			into = 0.09,
			out = 0.22,
			keys = {
				{
					at = 0.19,
					ease = "out",
					pose = {
						hips = { 0.25, -0.6, 0.5 },
						r6_hips = { 0.2, -0.1, 0.45 },
						trunk = { -26, -30, -10 },
						waist = { -10, -38, -12 },
						neck = { 24, 60, 12 },
						handR = { 5.2, 2.6, 4.6 },
						poleR = { 0.6, 1, 0.4 },
						handL = { -2.6, 0.6, -5.4 },
						footR = { 0.6, 0, 0.8 },
						turnR = { 0, -34, 0 },
						footL = { -0.35, 0, -0.4 },
						turnL = { 0, 4, 0 },
					},
				},
				{
					at = 0.29,
					ease = "smooth",
					pose = {
						hips = { 0.28, -0.6, 0.45 },
						r6_hips = { 0.2, 0, 0.35 },
						trunk = { -28, -34, -12 },
						waist = { -12, -42, -14 },
						neck = { 26, 68, 14 },
						handR = { 4.8, 3.2, 5.2 },
						footL = { -0.45, 0.3, -0.9 },
						r6_footL = { -0.4, 0.3, -0.7 },
					},
				},
				{
					at = 0.36,
					ease = "into",
					pose = {
						hips = { 0.05, -0.6, -0.25 },
						r6_hips = { 0.05, -0.2, -0.25 },
						trunk = { -32, -2, -4 },
						waist = { -14, -6, -4 },
						neck = { 34, 10, 6 },
						handR = { 7.4, 2.4, -2.6 },
						poleR = { 0.8, 0.6, 0.6 },
						-- The other arm stays low behind it: up beside the head, it was a second blow coming.
						reachL = 0.3,
						shoulderL = { 40, 0, -20 },
						elbowL = 30,
						footL = { -0.5, 0, -1.5 },
						turnR = { -14, -20, 0 },
					},
				},
				{
					at = 0.41,
					ease = "linear",
					pose = {
						hips = { -0.08, -0.66, -0.75 },
						r6_hips = { -0.08, -0.4, -0.75 },
						trunk = { -36, 20, 0 },
						waist = { -16, 24, 2 },
						neck = { 42, -40, 0 },
						handR = { 1.2, 3, -9.2 },
						reachL = 0,
						shoulderL = { 20, 0, -22 },
						elbowL = 40,
						turnR = { -28, -20, 0 },
					},
				},
				{
					at = 0.55,
					ease = "out",
					pose = {
						hips = { -0.3, -0.7, -0.9 },
						r6_hips = { -0.3, -0.45, -0.9 },
						trunk = { -40, 44, 8 },
						waist = { -20, 44, 8 },
						neck = { 44, -76, -6 },
						handR = { -5.6, 4.4, -5.6 },
						poleR = { 0.4, 0.2, -1 },
						shoulderL = { 10, 0, -10 },
						turnR = { -42, -6, 0 },
					},
				},
				{
					at = 0.78,
					pose = {
						hips = { -0.1, -0.6, -0.3 },
						r6_hips = { -0.1, -0.4, -0.3 },
						trunk = { -40, 18, 2 },
						waist = { -24, 12, 2 },
						neck = { 56, -24, 0 },
						handR = { 0.4, 1.4, -6 },
						poleR = { 0.7, 0.1, 0.9 },
						reachL = 1,
						handL = { -3.4, 0.4, -2.6 },
						footR = { 0.35, 0, 0.6 },
						turnR = { -30, -12, 0 },
						footL = { -0.35, 0, -0.9 },
					},
				},
			},
		},

		-- Spent. Down on one knee and one fist, the head hangs, and all of it goes up and down.
		exposed = {
			fits = true,
			into = 0.2,
			out = 0.25,
			layers = {
				-- Seen from thirty studs: this is what says that it is spent and not on guard.
				{ "waist", 1, 10, 1.1 },
				{ "hips", 2, 0.1, 1.1, phase = 0.2 },
				{ "shoulderL", 1, 7, 1.1, phase = 0.35 },
			},
			keys = {
				{
					at = 0.24,
					ease = "out",
					pose = {
						hips = { 0.1, -0.92, 0.3 },
						r6_hips = { 0.1, -0.5, 0.35 },
						trunk = { -18, -10, -8 },
						r6_trunk = { -36, -10, -8 },
						waist = { -34, -8, -8 },
						neck = { 0, 10, 8 },
						handR = { 3.2, 0.4, -3.6 },
						reachL = 0,
						shoulderL = { 34, 0, -16 },
						elbowL = 14,
						footR = { 0.35, 0, 1.55 },
						turnR = { -52, -8, 0 },
						r6_footR = { 0.35, 0, 1.7 },
						footL = { -0.35, 0, -0.7 },
						r6_footL = { -0.35, 0, -1 },
						turnL = { 0, 14, 0 },
					},
				},
				{ at = 0.7, pose = { hips = { 0.14, -0.96, 0.35 }, neck = { -8, 2, 12 } } },
				{ at = 1.15, pose = { hips = { 0.1, -0.9, 0.3 }, neck = { 6, 12, 4 } } },
				{ at = 1.5, fresh = true },
			},
		},

		-- Another quarter of it gone (HitFeelConfig.Stumble): knocked up off its fists and back onto
		-- one leg, the arms flying, and down on all four again, harder than it stood.
		shove = {
			fits = true,
			into = 0.05,
			out = 0.16,
			keys = {
				{
					at = 0.1,
					ease = "snap",
					pose = {
						hips = { 0.3, -0.5, 1 },
						r6_hips = { 0.3, -0.25, 0.9 },
						trunk = { -4, 14, 9 },
						waist = { 6, 12, 6 },
						neck = { 24, -6, 14 },
						reachR = 1,
						handR = { 6.2, 8.4, 1.4 },
						poleR = { 1, -0.4, 0.4 },
						reachL = 1,
						handL = { -5.4, 6.2, -4.4 },
						poleL = { -1, -0.4, 0.4 },
						footR = { 0.5, 0, 1.7 },
						turnR = { -20, -24, 0 },
						footL = { -0.35, 0.35, -0.9 },
						turnL = { 16, 10, 0 },
					},
				},
				{
					at = 0.26,
					ease = "smooth",
					pose = {
						hips = { 0.2, -0.5, 0.95 },
						trunk = { -14, 8, 5 },
						waist = { -6, 6, 3 },
						neck = { 10, -4, -14 },
						handR = { 5, 7, -4 },
						handL = { -4.4, 5.4, -6 },
						footL = { -0.35, 0, -0.5 },
						turnL = { 0, 12, 0 },
					},
				},
				{
					at = 0.42,
					ease = "into",
					pose = {
						hips = { 0, -0.86, 0.5 },
						r6_hips = { 0, -0.55, 0.5 },
						trunk = { -44, 0, 0 },
						waist = { -36, 0, 0 },
						neck = { 44, 0, 0 },
						handR = { 3.3, 0.4, -4.4 },
						poleR = { 0.7, 0.1, 0.9 },
						handL = { -3.3, 0.4, -4.8 },
						poleL = { -0.7, 0.1, 0.9 },
						footR = { 0.3, 0, 0.9 },
						turnR = { -10, -14, 0 },
					},
				},
				{ at = 0.6, fresh = true },
			},
		},

		-- A gate or a boarded window in its way: both fists from over its head.
		claw = {
			lands = 0.4,
			part = "named",
			into = 0.08,
			out = 0.22,
			keys = {
				{
					at = 0.24,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0.25 },
						trunk = { -2, 0, 0 },
						waist = { 6, 0, 0 },
						neck = { 4, 0, 0 },
						reachR = 1,
						handR = { 3.6, 13, 0.6 },
						poleR = { 1, 0.2, -0.3 },
						reachL = 1,
						handL = { -3.6, 13, 0.6 },
						poleL = { -1, 0.2, -0.3 },
					},
				},
				{
					at = 0.32,
					ease = "smooth",
					pose = {
						hips = { 0, -0.3, 0.1 },
						trunk = { -14, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 14, 0, 0 },
					},
				},
				{
					at = 0.41,
					ease = "into",
					pose = {
						hips = { 0, -0.4, 0.1 },
						trunk = { -28, 0, 0 },
						waist = { -16, 0, 0 },
						neck = { 40, 0, 0 },
						handR = { 1.8, 3.2, -8 },
						poleR = { 1, 0.4, 0.3 },
						handL = { -1.8, 3.2, -8 },
						poleL = { -1, 0.4, 0.3 },
					},
				},
				{
					at = 0.52,
					ease = "out",
					pose = {
						hips = { 0, -0.5, 0.15 },
						trunk = { -36, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { 54, 0, 0 },
					},
				},
				{
					at = 0.75,
					pose = {
						hips = { 0, -0.52, 0.3 },
						trunk = { -39, 0, 0 },
						waist = { -28, 0, 0 },
						handR = { 2.9, 0.6, -4 },
						handL = { -2.9, 0.6, -4 },
					},
				},
			},
		},

		-- Both hands into the road, a pull it does not give to, and up with it.
		throw = {
			lands = 1.1,
			hold = true,
			into = 0.1,
			layers = {
				{ "waist", 3, 0.7, 9, shakes = true },
				{ "trunk", 1, 0.6, 11, shakes = true },
			},
			keys = {
				{
					at = 0.2,
					ease = "out",
					pose = {
						hips = { 0, -0.85, 0.1 },
						trunk = { -54, 0, 0 },
						waist = { -38, 0, 0 },
						neck = { 56, 0, 0 },
						handR = { 2.6, 0.3, -4.6 },
						handL = { -2.6, 0.3, -4.6 },
						footR = { 0.5, 0, -0.35 },
						r6_footR = { 0.95, 0, -0.1 },
						footL = { -0.5, 0, -0.65 },
						r6_footL = { -0.95, 0, -0.5 },
						turnR = { 0, -22, 0 },
						turnL = { 0, 22, 0 },
					},
				},
				-- It gives nothing: the back comes up and the hands stay where they are.
				{
					at = 0.32,
					ease = "smooth",
					pose = { hips = { 0, -0.55, 0.3 }, trunk = { -52, 0, 0 }, waist = { -44, 0, 0 } },
				},
				{
					at = 0.42,
					ease = "smooth",
					pose = { hips = { 0, -0.78, 0.25 }, trunk = { -50, 0, 0 }, waist = { -36, 0, 0 } },
				},
				{
					at = 0.72,
					ease = "smooth",
					pose = {
						hips = { 0, -0.62, -0.25 },
						trunk = { 16, 0, 0 },
						waist = { 14, 0, 0 },
						neck = { -24, 0, 0 },
						handR = { 3.2, 11.6, -1.6 },
						handL = { -3.2, 11.6, -1.6 },
						poleR = { 1, -0.6, 0 },
						poleL = { -1, -0.6, 0 },
					},
				},
				{
					at = 0.86,
					ease = "smooth",
					pose = { hips = { 0, -0.8, -0.3 }, trunk = { 20, 0, 0 }, waist = { 18, 0, 0 } },
				},
				-- It comes over with its arms already going: they send the rock and do not follow it.
				{
					at = 1.1,
					ease = "into",
					pose = {
						hips = { 0, -0.55, -0.6 },
						trunk = { -8, 0, 0 },
						waist = { -6, 0, 0 },
						neck = { 4, 0, 0 },
						handR = { 3.2, 11.2, -3.4 },
						handL = { -3.2, 11.2, -3.4 },
					},
				},
			},
		},

		-- It is walking again by now: only what is above the legs goes after the rock.
		threw = {
			part = "named",
			into = 0.05,
			out = 0.3,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, -0.4, -0.35 },
						trunk = { -36, 0, 0 },
						waist = { -28, 0, 0 },
						neck = { 46, 0, 0 },
						reachR = 1,
						handR = { 2.2, 5.6, -8.6 },
						poleR = { 1, 0.2, 0.3 },
						reachL = 1,
						handL = { -2.2, 5.6, -8.6 },
						poleL = { -1, 0.2, 0.3 },
					},
				},
				{
					at = 0.28,
					ease = "out",
					pose = {
						hips = { 0, -0.46, 0 },
						trunk = { -56, 0, 0 },
						waist = { -40, 0, 0 },
						neck = { 66, 0, 0 },
						handR = { 2.4, 1.2, -4 },
						handL = { -2.4, 1.2, -4 },
					},
				},
				{
					at = 0.45,
					pose = { hips = { 0, -0.52, 0.1 }, trunk = { -50, 0, 0 }, waist = { -34, 0, 0 } },
				},
			},
		},

		-- A roar at a run: with its fists for front legs it cannot stand up, so only the head goes.
		bellow = {
			adds = true,
			keys = {
				{
					at = 0.2,
					ease = "out",
					pose = { trunk = { 5, 0, 0 }, waist = { 14, 0, 0 }, neck = { 4, 0, 0 } },
				},
				{ at = 0.38, pose = { neck = { 8, 20, 8 } } },
				{ at = 0.58, pose = { neck = { 8, -20, -8 } } },
				{ at = 0.78, pose = { neck = { 8, 16, 6 } } },
				{
					at = 1.15,
					pose = { trunk = { 0, 0, 0 }, waist = { 0, 0, 0 }, neck = { 0, 0, 0 } },
				},
			},
		},

		-- Up off its fists and both of them on its chest. Standing, or arriving.
		roar = {
			adds = true,
			keys = {
				{
					at = 0.24,
					ease = "out",
					pose = {
						hips = { 0, 0.3, 0 },
						trunk = { 28, 0, 0 },
						waist = { 20, 0, 0 },
						neck = { -32, 0, 0 },
						reachR = -1,
						shoulderR = { -22, 10, 52 },
						elbowR = 78,
						reachL = -1,
						shoulderL = { -22, -10, -52 },
						elbowL = 78,
					},
				},
				-- Right, left, right, left.
				{
					at = 0.34,
					ease = "into",
					pose = { shoulderR = { -24, 62, 24 }, elbowR = 92, waist = { 20, 7, 0 } },
				},
				{
					at = 0.46,
					ease = "into",
					pose = {
						shoulderR = { -22, 10, 50 },
						elbowR = 74,
						shoulderL = { -24, -62, -24 },
						elbowL = 92,
						waist = { 20, -7, 0 },
						neck = { -35, 0, 0 },
					},
				},
				{
					at = 0.58,
					ease = "into",
					pose = {
						shoulderR = { -24, 62, 24 },
						elbowR = 92,
						shoulderL = { -22, -10, -50 },
						elbowL = 74,
						waist = { 20, 7, 0 },
					},
				},
				{
					at = 0.7,
					ease = "into",
					pose = {
						shoulderR = { -22, 10, 50 },
						elbowR = 74,
						shoulderL = { -24, -62, -24 },
						elbowL = 92,
						waist = { 20, -7, 0 },
					},
				},
				-- And wide open, with all the breath there is.
				{
					at = 0.86,
					ease = "out",
					pose = {
						waist = { 27, 0, 0 },
						neck = { -30, 0, 0 },
						shoulderR = { -34, 0, 70 },
						elbowR = 20,
						shoulderL = { -34, 0, -70 },
						elbowL = 20,
					},
				},
				{ at = 1.05, pose = { trunk = { 26, 0, 0 }, neck = { -34, 0, 0 } } },
				{
					at = 1.4,
					ease = "smooth",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						reachR = 0,
						shoulderR = { 0, 0, 0 },
						elbowR = 0,
						reachL = 0,
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
					},
				},
			},
		},

		-- Over a crate: the fists go first.
		jump = {
			hold = true,
			into = 0.12,
			keys = {
				{
					at = 0.16,
					ease = "out",
					pose = {
						hips = { 0, 0.05, 0 },
						trunk = { -26, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 34, 0, 0 },
						handR = { 3.8, 8.6, -6 },
						handL = { -3.8, 8, -6.4 },
						loose = 1,
						hipR = { 20, 0, 8 },
						kneeR = 46,
						hipL = { 6, 0, -8 },
						kneeL = 50,
						turnR = { -25, 0, 0 },
						turnL = { -30, 0, 0 },
					},
				},
			},
		},
		fall = {
			hold = true,
			into = 0.22,
			keys = {
				{
					at = 0.3,
					pose = {
						hips = { 0, 0.05, 0 },
						trunk = { -34, 0, 0 },
						waist = { -20, 0, 0 },
						neck = { 40, 0, 0 },
						handR = { 5.4, 6.4, -5 },
						handL = { -5.4, 6.4, -5 },
						loose = 1,
						hipR = { 44, 0, 10 },
						kneeR = 76,
						hipL = { 36, 0, -10 },
						kneeL = 70,
						turnR = { 0, 0, 0 },
						turnL = { 0, 0, 0 },
					},
				},
			},
		},
		-- It comes down on all four, and the ground gives before it does.
		land = {
			part = "named",
			into = 0.06,
			out = 0.16,
			keys = {
				{
					at = 0.08,
					ease = "out",
					pose = {
						hips = { 0, -0.8, 0.4 },
						trunk = { -44, 0, 0 },
						waist = { -38, 0, 0 },
						neck = { 60, 0, 0 },
						reachR = 1,
						handR = { 3.4, 0.4, -4.6 },
						reachL = 1,
						handL = { -3.4, 0.4, -4.6 },
					},
				},
				{ at = 0.2, pose = { hips = { 0, -0.78, 0.4 }, neck = { 54, 0, 0 } } },
				{
					at = 0.42,
					pose = {
						hips = { 0, -0.52, 0.4 },
						trunk = { -39, 0, 0 },
						waist = { -28, 0, 0 },
						neck = { 56, 0, 0 },
					},
				},
			},
		},
	},
}

-- The other arm's swing is this one in a mirror.
local OTHER = { R = "L", L = "R" }
local POINTS = { hips = true, hand = true, pole = true, foot = true }
local function mirrored(act: any): any
	local out = table.clone(act)
	out.keys = {}
	for _, key in act.keys do
		local pose: { [string]: any } = {}
		for field, value in key.pose do
			local base, side = string.match(field, "^(.-)([RL])$")
			local name = if base and side then base .. OTHER[side] else field
			pose[name] = if type(value) == "number"
				then value
				elseif POINTS[base or field] then { -value[1], value[2], value[3] }
				else { value[1], -value[2], -value[3] }
		end
		table.insert(out.keys, { at = key.at, ease = key.ease, pose = pose })
	end
	return out
end
local acts: { [string]: any } = Tank.acts
acts.swingLeft = mirrored(acts.swing)

return Tank
