--!strict
--[[
	The Charger — a bull on two legs, with one arm far too big for it.

	Everything follows from that arm. It walks tipped over toward it and unevenly, long on one
	foot and short on the other, with the arm hanging and dragging and the small one tucked up
	out of the way. It charges with that shoulder first and the arm bent before it like a ram.
	It carries with it, and it kills with it.

	Written for a big right arm; see Config/InfectedPoses for what everything means. The times
	are the ones Specials/Charger.lua runs by: the wind-up lets go at 0.85, a blow of the pummel
	lands every 1.1 seconds, and there the body on the floor is thrown up between 0.5 and 0.95
	and comes down with the arm (SurvivorPoseConfig.Charger).
]]

local Charger = {
	big = true,

	stance = {
		hips = { 0.1, -0.22, 0.05 },
		trunk = { -9, 6, -7 },
		waist = { -9, 4, -6 },
		neck = { 13, -8, 9 },
		shoulderR = { 12, 0, 14 },
		elbowR = 14,
		wristR = { 6, 0, 0 },
		shoulderL = { 34, 0, 14 },
		elbowL = 112,
		wristL = { 20, 0, 0 },
		footR = { 0.24, 0, 0.3 },
		turnR = { 0, -14, 0 },
		footL = { -0.22, 0, -0.22 },
		turnL = { 0, 10, 0 },
	},

	layers = {
		{ "waist", 1, 1.8, 0.42 },
		{ "neck", 1, 1.4, 0.42, phase = 0.55 },
		{ "shoulderR", 1, 2.5, 0.42, phase = 0.2 },
		{ "shoulderL", 3, 2, 0.42, phase = 0.1 },
		{ "hips", 2, 0.025, 0.42, phase = 0.4 },
	},

	-- It hardly has a neck: to look at something it turns the whole trunk.
	look = { every = 3.4, turn = 38, nod = 5, trunk = 0.6 },
	turning = { waist = 0.16, neck = 0.05, lean = 0.06, most = 22, steps = 0.4 },
	lag = { trunk = 0.55, most = 11 },

	walk = {
		stride = 8,
		speed = 22,
		least = 0.62,
		feet = {
			-- Down hard on the big side and long on it, and off it again in a hurry.
			R = { down = 0.42, up = 0.8, ahead = -0.18, lift = 0.36, out = 0.3, heel = 34, toe = 6 },
			L = { down = 0.98, up = 0.33, ahead = -0.15, lift = 0.62, out = 0.2, heel = 40, toe = 16 },
		},
		steps = { R = "ChargerStep" },
		keys = {
			{
				at = 0.08,
				pose = {
					hips = { -0.06, -0.3, 0 },
					trunk = { -13, 9, -3 },
					waist = { -12, 8, -4 },
					neck = { 20, -14, 5 },
					shoulderR = { 34, 0, 16 },
					elbowR = 22,
					shoulderL = { 26, 0, 14 },
				},
			},
			{
				at = 0.3,
				pose = {
					hips = { 0.02, -0.12, 0 },
					trunk = { -15, 4, -8 },
					waist = { -13, 0, -8 },
					neck = { 23, -3, 11 },
					shoulderR = { 26, 0, 18 },
					elbowR = 26,
				},
			},
			{
				at = 0.56,
				pose = {
					hips = { 0.2, -0.42, 0 },
					trunk = { -17, -5, -15 },
					waist = { -16, -9, -10 },
					neck = { 26, 12, 20 },
					shoulderR = { -4, 0, 22 },
					elbowR = 12,
					shoulderL = { 48, 0, 16 },
				},
			},
			{
				at = 0.8,
				pose = {
					hips = { 0.12, -0.16, 0 },
					trunk = { -14, 0, -10 },
					waist = { -13, 0, -8 },
					neck = { 22, -2, 14 },
					shoulderR = { 6, 0, 18 },
					elbowR = 10,
					shoulderL = { 38, 0, 14 },
				},
			},
		},
	},

	-- A player's Charger goes at this pace all the time: the walk, with its weight thrown on.
	run = {
		stride = 11.5,
		speed = 40,
		least = 0.6,
		from = 25,
		full = 33,
		feet = {
			R = { down = 0.46, up = 0.74, lift = 0.6, out = 0.24, heel = 45, toe = 8 },
			L = { down = 0.98, up = 0.24, lift = 0.75, out = 0.16, heel = 48, toe = 14 },
		},
		steps = { R = "ChargerStep" },
		keys = {
			{
				at = 0.06,
				pose = {
					hips = { -0.04, -0.4, 0 },
					trunk = { -24, 10, -3 },
					waist = { -14, 10, -3 },
					neck = { 30, -18, 4 },
					shoulderR = { 48, 0, 16 },
					elbowR = 34,
					shoulderL = { 8, 0, 10 },
					elbowL = 96,
				},
			},
			{ at = 0.3, pose = { hips = { 0.04, -0.2, 0 }, trunk = { -25, 2, -7 }, waist = { -14, 0, -6 } } },
			{
				at = 0.55,
				pose = {
					hips = { 0.16, -0.48, 0 },
					trunk = { -27, -7, -12 },
					waist = { -16, -10, -8 },
					neck = { 34, 16, 14 },
					shoulderR = { -14, 0, 20 },
					elbowR = 14,
					shoulderL = { 58, 0, 14 },
					elbowL = 108,
				},
			},
			{ at = 0.8, pose = { hips = { 0.08, -0.22, 0 }, trunk = { -25, 0, -8 }, neck = { 32, 0, 9 } } },
		},
	},

	gaits = {
		-- A bull that takes a run-up: low, the big arm up before it, one heavy step after the other.
		back = {
			back = true,
			stride = 5.6,
			speed = 13,
			least = 0.62,
			feet = {
				R = { down = 0.02, up = 0.56, ahead = 0.05, lift = 0.4, out = 0.42, heel = 14, toe = 16 },
				L = { down = 0.52, up = 0.06, ahead = 0.05, lift = 0.4, out = 0.36, heel = 14, toe = 16 },
			},
			steps = { R = "ChargerStep" },
			keys = {
				{
					at = 0.05,
					pose = {
						hips = { 0.1, -0.5, 0.2 },
						trunk = { -20, 10, -8 },
						waist = { -12, 8, -4 },
						neck = { 28, -16, 8 },
						shoulderR = { 58, 0, 20 },
						elbowR = 62,
						shoulderL = { 20, 0, -18 },
						elbowL = 84,
					},
				},
				{ at = 0.3, pose = { hips = { 0.02, -0.34, 0.2 }, shoulderR = { 50, 0, 22 } } },
				{
					at = 0.55,
					pose = {
						hips = { -0.1, -0.5, 0.2 },
						trunk = { -22, 16, -2 },
						waist = { -12, 12, -2 },
						neck = { 30, -26, 4 },
						shoulderR = { 66, 0, 18 },
						elbowR = 70,
						shoulderL = { 34, 0, -18 },
					},
				},
				{ at = 0.8, pose = { hips = { 0, -0.34, 0.2 } } },
			},
		},

		-- Shoulder first, low, and in strides far too long for it.
		charge = {
			stride = 13.5,
			speed = 38,
			least = 0.55,
			feet = {
				R = { down = 0.5, up = 0.74, ahead = -0.2, lift = 0.7, out = 0.16, heel = 55, toe = 10 },
				L = { down = 0, up = 0.24, ahead = -0.2, lift = 0.7, out = 0.12, heel = 55, toe = 10 },
			},
			steps = { R = "ChargerStep", L = "ChargerStep" },
			keys = {
				{
					at = 0.1,
					pose = {
						hips = { 0, -0.48, -0.1 },
						r6_hips = { 0, 0.2, -0.1 },
						trunk = { -34, 20, -6 },
						waist = { -16, 22, -6 },
						neck = { 36, -34, 6 },
						shoulderR = { 112, 0, 6 },
						elbowR = 62,
						wristR = { 0, 0, 0 },
						shoulderL = { 4, 0, -8 },
						elbowL = 74,
					},
				},
				{
					at = 0.36,
					pose = { hips = { 0, -0.24, -0.1 }, r6_hips = { 0, 0.2, -0.1 }, trunk = { -36, 16, -8 } },
				},
				{
					at = 0.6,
					pose = {
						hips = { 0.06, -0.38, -0.1 },
						r6_hips = { 0.06, 0.2, -0.1 },
						trunk = { -38, 12, -10 },
						waist = { -17, 18, -8 },
						neck = { 40, -26, 10 },
						shoulderR = { 104, 0, 10 },
						elbowR = 70,
						shoulderL = { 84, 0, 6 },
						elbowL = 100,
					},
				},
				{
					at = 0.86,
					pose = {
						hips = { 0.02, -0.26, -0.1 },
						r6_hips = { 0.02, 0.2, -0.1 },
						trunk = { -36, 16, -8 },
					},
				},
			},
		},

		-- With somebody in the arm: as hard, but it has to hold them up.
		carry = {
			stride = 13.5,
			speed = 38,
			least = 0.55,
			feet = {
				R = { down = 0.5, up = 0.75, ahead = -0.2, lift = 0.6, out = 0.16, heel = 50, toe = 10 },
				L = { down = 0, up = 0.25, ahead = -0.2, lift = 0.7, out = 0.12, heel = 55, toe = 10 },
			},
			steps = { R = "ChargerStep", L = "ChargerStep" },
			keys = {
				{
					at = 0.1,
					pose = {
						hips = { 0, -0.5, 0.1 },
						r6_hips = { 0, 0.1, 0.1 },
						trunk = { -20, 10, 4 },
						waist = { -10, 12, 6 },
						neck = { 18, -16, 2 },
						reachR = 1,
						handR = { 0.1, 3.7, -3 },
						poleR = { 1, -0.5, 0.3 },
						shoulderL = { -10, 0, -16 },
						elbowL = 80,
					},
				},
				{
					at = 0.36,
					pose = { hips = { 0, -0.24, 0.1 }, r6_hips = { 0, 0.1, 0.1 }, handR = { 0.1, 4, -3 } },
				},
				{
					at = 0.6,
					pose = {
						hips = { 0.06, -0.42, 0.1 },
						r6_hips = { 0.06, 0.1, 0.1 },
						trunk = { -22, 4, 0 },
						waist = { -11, 8, 4 },
						neck = { 21, -10, 4 },
						handR = { 0.1, 3.6, -3 },
						shoulderL = { 70, 0, -4 },
						elbowL = 100,
					},
				},
				{
					at = 0.86,
					pose = {
						hips = { 0.02, -0.26, 0.1 },
						r6_hips = { 0.02, 0.1, 0.1 },
						handR = { 0.1, 3.95, -3 },
					},
				},
			},
		},
	},

	acts = {
		-- It goes down, draws the shoulder back, scrapes a foot and shakes with it.
		windup = {
			lands = 0.85,
			hold = true,
			into = 0.1,
			layers = {
				{ "waist", 3, 2.4, 11, shakes = true },
				{ "shoulderR", 1, 1.6, 13, shakes = true },
				{ "shoulderL", 1, 2.2, 12, shakes = true },
			},
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, -0.1, 0.1 },
						trunk = { 0, 0, -4 },
						waist = { 2, -6, -4 },
						neck = { 2, 4, 6 },
						footL = { -0.34, 0, -0.75 },
						footR = { 0.34, 0.25, 0.1 },
					},
				},
				{
					at = 0.36,
					ease = "smooth",
					pose = {
						hips = { 0.14, -0.74, 0.42 },
						r6_hips = { 0.14, -0.3, 0 },
						trunk = { -28, -24, -10 },
						r6_trunk = { -28, -8, -14 },
						waist = { -20, -26, -8 },
						r6_waist = { -14, -12, -8 },
						neck = { 14, 42, 8 },
						shoulderR = { -46, 0, 26 },
						elbowR = 52,
						shoulderL = { 52, 0, -10 },
						elbowL = 60,
						footR = { 0.4, 0, 0.2 },
						r6_footR = { 0.4, 0, 0.75 },
						turnR = { -8, -24, 0 },
					},
				},
				-- The foot: back over the ground, and again.
				{
					at = 0.52,
					ease = "into",
					pose = {
						hips = { 0.14, -0.6, 0.15 },
						trunk = { -24, -18, -14 },
						footR = { 0.55, 0, 1.3 },
						r6_footR = { 0.5, 0, 0.9 },
						turnR = { -30, -24, 0 },
					},
				},
				{
					at = 0.62,
					ease = "out",
					pose = {
						hips = { 0.14, -0.8, 0.46 },
						r6_hips = { 0.14, -0.3, 0 },
						neck = { 6, 44, 8 },
						footR = { 0.55, 0.7, 0.1 },
						r6_footR = { 0.5, 0.45, 0.2 },
						turnR = { -14, -24, 0 },
					},
				},
				{
					at = 0.76,
					ease = "into",
					pose = {
						hips = { 0.16, -0.86, 0.52 },
						r6_hips = { 0.16, -0.25, 0.05 },
						trunk = { -31, -30, -11 },
						r6_trunk = { -31, -10, -15 },
						waist = { -22, -30, -8 },
						r6_waist = { -16, -14, -8 },
						shoulderR = { -58, 0, 28 },
						elbowR = 60,
						footR = { 0.55, 0, 1.35 },
						r6_footR = { 0.5, 0, 0.9 },
						turnR = { -30, -24, 0 },
					},
				},
				{
					at = 0.85,
					ease = "into",
					pose = {
						hips = { 0.12, -0.84, 0.2 },
						r6_hips = { 0.12, -0.25, -0.1 },
						trunk = { -34, -14, -10 },
						r6_trunk = { -34, -4, -12 },
					},
				},
			},
		},

		charge = { gait = "charge", into = 0.24, keys = { { at = 0 } }, hold = true, still = true },

		-- The arm goes out, round them, and shuts.
		carry = {
			gait = "carry",
			hold = true,
			still = true,
			into = 0.09,
			keys = {
				{ at = 0, pose = { reachR = 1, handR = { 1.7, 2, -2.6 }, poleR = { 1, 0.2, 0.4 } } },
				{ at = 0.07, ease = "out", pose = { handR = { 1.4, 2.6, -3.6 } } },
				{ at = 0.18, ease = "over", pose = { handR = { 0.1, 3.8, -3 }, poleR = { 1, -0.5, 0.3 } } },
			},
		},

		-- Somebody thrown aside: a jolt of the shoulder.
		knock = {
			adds = true,
			keys = {
				{
					at = 0.09,
					ease = "out",
					pose = {
						hips = { 0.2, 0.08, -0.2 },
						trunk = { 6, 18, 12 },
						waist = { 4, 24, 10 },
						neck = { -4, -28, -8 },
						shoulderR = { 16, 0, 34 },
						shoulderL = { -20, 0, -24 },
					},
				},
				{
					at = 0.18,
					pose = {
						hips = { -0.05, -0.06, 0 },
						trunk = { -6, -6, -4 },
						waist = { -4, -6, -4 },
						neck = { 4, 6, 4 },
						shoulderR = { -8, 0, -4 },
						shoulderL = { 6, 0, 0 },
					},
				},
				{
					at = 0.32,
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderR = { 0, 0, 0 },
						shoulderL = { 0, 0, 0 },
					},
				},
			},
		},

		-- Into a wall. It stops dead, the arm does not, and the wall gives some of it back.
		slam = {
			into = 0.05,
			hold = true,
			keys = {
				{
					at = 0.06,
					ease = "snap",
					pose = {
						hips = { 0, -0.6, -0.75 },
						trunk = { -30, 14, -4 },
						waist = { -30, 18, -2 },
						neck = { 24, -20, 2 },
						reachR = 1,
						handR = { 0.1, 3.6, -4.1 },
						poleR = { 1, 0.6, 0.2 },
						shoulderL = { 60, 0, -30 },
						elbowL = 50,
						footL = { -0.3, 0, -1.05 },
						footR = { 0.4, 0, 0.95 },
						turnR = { -30, -10, 0 },
					},
				},
				{
					at = 0.17,
					ease = "into",
					pose = { hips = { 0, -0.75, -0.6 }, trunk = { -36, 10, -4 }, handR = { 0.2, 1.4, -3.5 } },
				},
				{
					at = 0.3,
					ease = "out",
					pose = {
						hips = { 0.05, -0.4, 0.5 },
						trunk = { -2, 0, -6 },
						waist = { -4, -4, -4 },
						neck = { -8, 4, 4 },
						handR = { 0.7, 2.2, -2.3 },
						shoulderL = { 30, 0, -50 },
						footR = { 0.4, 0, 0.95 },
						turnR = { 0, -10, 0 },
					},
				},
				{
					at = 0.52,
					pose = {
						hips = { 0, -0.55, 0 },
						turnR = { -26, -10, 0 },
						trunk = { -22, 0, -4 },
						waist = { -18, 0, 0 },
						neck = { 10, 0, 0 },
						handR = { 0.5, 1.9, -2.9 },
						reachL = 1,
						handL = { -0.45, 1.3, -2.7 },
						poleL = { -1, 0.4, 0.3 },
					},
				},
				{
					at = 0.92,
					ease = "out",
					pose = {
						hips = { 0.1, -0.4, 0.05 },
						trunk = { -24, -14, -6 },
						waist = { -16, -24, -4 },
						neck = { 20, 30, 6 },
						handR = { 2, 7, 0.4 },
						poleR = { 1, 0, -0.4 },
						handL = { -0.45, 2.3, -2.7 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
				-- The body goes first and the arms come after it, or the head would drop like a stone.
				{
					at = 1,
					ease = "into",
					pose = {
						hips = { 0.06, -0.55, -0.1 },
						trunk = { -30, -6, -4 },
						waist = { -22, -10, -2 },
						neck = { 26, 14, 3 },
						handR = { 1.6, 6.6, -1.6 },
						handL = { -0.45, 1.9, -2.75 },
					},
				},
				{
					at = 1.1,
					ease = "into",
					pose = {
						hips = { 0, -0.85, -0.45 },
						trunk = { -42, 0, 0 },
						waist = { -32, 0, 0 },
						neck = { 34, 0, 0 },
						turnR = { -30, -10, 0 },
						handR = { 0.35, 1.35, -3.6 },
						poleR = { 1, 0.6, 0.4 },
						handL = { -0.45, 1.25, -2.8 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
			},
		},

		-- Nothing to run into: it digs its heels in and throws them down before it.
		putdown = {
			into = 0.09,
			hold = true,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0.05, -0.62, 0.35 },
						trunk = { -10, 10, 0 },
						waist = { -16, 12, 0 },
						neck = { 4, -14, 2 },
						reachR = 1,
						handR = { 0.5, 2.6, -3.2 },
						poleR = { 1, 0.4, 0.2 },
						shoulderL = { 40, 0, -50 },
						elbowL = 40,
						footL = { -0.3, 0, -1.25 },
						turnL = { 18, 6, 0 },
						footR = { 0.4, 0, 0.55 },
					},
				},
				{
					at = 0.26,
					ease = "into",
					pose = {
						hips = { 0.05, -0.62, -0.2 },
						trunk = { -34, 4, 0 },
						waist = { -26, 4, 0 },
						neck = { 24, -4, 0 },
						handR = { 0.2, 1.4, -3.5 },
						turnL = { 0, 8, 0 },
						footR = { 0.4, 0, 0.95 },
						turnR = { -30, -10, 0 },
					},
				},
				{
					at = 0.52,
					pose = {
						hips = { 0, -0.55, 0 },
						turnR = { -26, -10, 0 },
						trunk = { -22, 0, -4 },
						waist = { -18, 0, 0 },
						neck = { 10, 0, 0 },
						handR = { 0.5, 1.9, -2.9 },
						reachL = 1,
						handL = { -0.45, 1.3, -2.7 },
						poleL = { -1, 0.4, 0.3 },
					},
				},
				{
					at = 0.92,
					ease = "out",
					pose = {
						hips = { 0.1, -0.4, 0.05 },
						trunk = { -24, -14, -6 },
						waist = { -16, -24, -4 },
						neck = { 20, 30, 6 },
						handR = { 2, 7, 0.4 },
						poleR = { 1, 0, -0.4 },
						handL = { -0.45, 2.3, -2.7 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
				-- The body goes first and the arms come after it, or the head would drop like a stone.
				{
					at = 1,
					ease = "into",
					pose = {
						hips = { 0.06, -0.55, -0.1 },
						trunk = { -30, -6, -4 },
						waist = { -22, -10, -2 },
						neck = { 26, 14, 3 },
						handR = { 1.6, 6.6, -1.6 },
						handL = { -0.45, 1.9, -2.75 },
					},
				},
				{
					at = 1.1,
					ease = "into",
					pose = {
						hips = { 0, -0.85, -0.45 },
						trunk = { -42, 0, 0 },
						waist = { -32, 0, 0 },
						neck = { 34, 0, 0 },
						turnR = { -30, -10, 0 },
						handR = { 0.35, 1.35, -3.6 },
						poleR = { 1, 0.6, 0.4 },
						handL = { -0.45, 1.25, -2.8 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
			},
		},

		-- Both arms up, and down with everything it weighs. Said again at every blow.
		pummel = {
			loop = 1.1,
			into = 0.06,
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0, -0.85, -0.45 },
						trunk = { -42, 0, 0 },
						waist = { -32, 0, 0 },
						neck = { 34, 0, 0 },
						footL = { -0.3, 0, -1.05 },
						footR = { 0.4, 0, 0.95 },
						turnR = { -30, -10, 0 },
						reachR = 1,
						handR = { 0.35, 1.35, -3.6 },
						poleR = { 1, 0.6, 0.4 },
						reachL = 1,
						handL = { -0.45, 1.25, -2.8 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
				{ at = 0.08, ease = "out", pose = { hips = { 0, -0.98, -0.5 }, neck = { 26, 0, 0 } } },
				{
					at = 0.42,
					pose = { hips = { 0, -0.8, -0.3 }, trunk = { -38, 0, 0 }, neck = { 30, 0, 0 } },
				},
				{
					at = 0.9,
					ease = "out",
					pose = {
						hips = { 0.1, -0.4, 0.05 },
						trunk = { -24, -14, -6 },
						waist = { -16, -24, -4 },
						neck = { 20, 30, 6 },
						turnR = { 0, -10, 0 },
						handR = { 2, 7, 0.4 },
						poleR = { 1, 0, -0.4 },
						handL = { -0.45, 2.3, -2.7 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
				-- The body goes first and the arms come after it, or the head would drop like a stone.
				{
					at = 1,
					ease = "into",
					pose = {
						hips = { 0.06, -0.55, -0.1 },
						trunk = { -30, -6, -4 },
						waist = { -22, -10, -2 },
						neck = { 26, 14, 3 },
						handR = { 1.6, 6.6, -1.6 },
						handL = { -0.45, 1.9, -2.75 },
					},
				},
				{
					at = 1.1,
					ease = "into",
					pose = {
						hips = { 0, -0.85, -0.45 },
						trunk = { -42, 0, 0 },
						waist = { -32, 0, 0 },
						neck = { 34, 0, 0 },
						turnR = { -30, -10, 0 },
						handR = { 0.35, 1.35, -3.6 },
						poleR = { 1, 0.6, 0.4 },
						handL = { -0.45, 1.25, -2.8 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
			},
		},

		-- It missed. It cannot stop, catches itself, stands there and shakes its head.
		recover = {
			into = 0.12,
			out = 0.25,
			fits = true,
			keys = {
				{
					at = 0.14,
					ease = "out",
					pose = {
						hips = { 0.1, -0.5, -0.7 },
						trunk = { -44, 20, -8 },
						waist = { -20, 12, -4 },
						neck = { 20, -10, 0 },
						shoulderR = { 95, 0, 20 },
						elbowR = 20,
						shoulderL = { -30, 0, -60 },
						elbowL = 30,
						footR = { 0.3, 0, -1.1 },
						turnR = { 14, 0, 0 },
						footL = { -0.2, 0, 1.0 },
						turnL = { -40, 0, 0 },
					},
				},
				{
					at = 0.4,
					ease = "smooth",
					pose = {
						hips = { -0.1, -0.7, -0.9 },
						trunk = { -50, -10, -16 },
						waist = { -22, -10, -8 },
						neck = { -6, 10, 0 },
						shoulderR = { 60, 0, 34 },
						elbowR = 30,
						shoulderL = { 60, 0, -50 },
						footL = { -0.5, 0, -1.4 },
						turnL = { 6, 10, 0 },
						turnR = { 0, -10, 0 },
					},
				},
				{
					at = 0.7,
					ease = "over",
					pose = {
						hips = { 0.05, -0.55, -0.55 },
						trunk = { -30, 0, -12 },
						waist = { -24, 0, -10 },
						neck = { -24, 6, -4 },
						shoulderR = { 44, 0, 10 },
						elbowR = 8,
						shoulderL = { 20, 0, -16 },
						elbowL = 24,
						footR = { 0.4, 0, -0.5 },
					},
				},
				{
					at = 1.02,
					pose = { hips = { -0.14, -0.5, -0.5 }, trunk = { -26, 4, -4 }, neck = { -28, -4, 8 } },
				},
				-- One shake, two, three.
				{ at = 1.14, ease = "smooth", pose = { neck = { -14, 34, -6 }, waist = { -22, 6, -8 } } },
				{ at = 1.27, ease = "smooth", pose = { neck = { -12, -34, 8 }, waist = { -20, -6, -6 } } },
				{ at = 1.4, ease = "smooth", pose = { neck = { -8, 26, -4 }, waist = { -18, 4, -6 } } },
				{ at = 1.52, ease = "smooth", pose = { neck = { -2, -10, 4 }, waist = { -16, 0, -6 } } },
				{ at = 2.0, fresh = true },
			},
		},

		-- Off whoever it was on, and it turns from them.
		rise = {
			fits = true,
			into = 0.12,
			out = 0.2,
			keys = {
				{
					at = 0.26,
					ease = "smooth",
					pose = {
						hips = { 0.1, -0.45, 0.15 },
						trunk = { -22, -10, -8 },
						waist = { -14, -14, -6 },
						neck = { 6, -4, 6 },
						shoulderR = { 40, 0, 20 },
						elbowR = 30,
						footL = { -0.3, 0, -0.8 },
						footR = { 0.4, 0, 0.8 },
					},
				},
				{
					at = 0.5,
					pose = {
						hips = { 0.1, -0.2, 0.15 },
						trunk = { -6, -24, -8 },
						waist = { -6, -22, -6 },
						neck = { 10, -14, 9 },
						shoulderR = { 2, 0, 16 },
						elbowR = 16,
						footL = { -0.26, 0, -0.3 },
					},
				},
				{ at = 0.7, fresh = true },
			},
		},

		-- Shoved off its attack: thrown off its feet, down on a knee, and slow to get up.
		topple = {
			thrown = true,
			fits = true,
			into = 0.1,
			out = 0.25,
			-- On its knees it heaves for breath.
			layers = { { "waist", 1, 4, 1.6 } },
			keys = {
				{
					at = 0.17,
					ease = "out",
					pose = {
						hips = { 0, 0.05, 0.75 },
						trunk = { 26, 0, 0 },
						waist = { 18, 0, 0 },
						neck = { 14, 0, 0 },
						shoulderR = { 80, 0, 50 },
						elbowR = 24,
						shoulderL = { 90, 0, -60 },
						elbowL = 20,
						footL = { -0.3, 0.55, -0.4 },
						turnL = { 30, 0, 0 },
						footR = { 0.4, 0.1, 0.9 },
						turnR = { -20, 0, 0 },
					},
				},
				{
					at = 0.36,
					ease = "into",
					pose = {
						hips = { 0.05, -0.9, 0.85 },
						trunk = { 4, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { -12, 0, 0 },
						shoulderR = { 24, 0, 40 },
						elbowR = 14,
						shoulderL = { 50, 0, -40 },
						footL = { -0.35, 0, -0.1 },
						turnL = { 0, 10, 0 },
						footR = { 0.45, 0, 1.6 },
						turnR = { -45, -10, 0 },
					},
				},
				{
					at = 0.5,
					ease = "out",
					pose = { hips = { 0.05, -0.96, 0.75 }, trunk = { -18, 0, 0 }, waist = { -26, 0, 0 } },
				},
				{
					at = 0.85,
					pose = {
						hips = { 0.05, -0.8, 0.5 },
						neck = { -14, 10, 0 },
						trunk = { -34, 6, -8 },
						waist = { -16, 0, -6 },
					},
				},
				{
					at = 1.2,
					pose = {
						hips = { 0.05, -0.45, 0.3 },
						trunk = { -22, 0, 0 },
						waist = { -16, 0, 0 },
						shoulderR = { 14, 0, 20 },
						elbowR = 20,
						shoulderL = { 40, 0, 0 },
						elbowL = 80,
						footR = { 0.35, 0, 0.9 },
						turnR = { -10, -14, 0 },
					},
				},
				{ at = 1.5, fresh = true },
			},
		},

		-- Too near for a charge: the big arm, across.
		claw = {
			lands = 0.3,
			part = "named",
			into = 0.07,
			out = 0.2,
			keys = {
				{
					at = 0.19,
					ease = "out",
					pose = {
						hips = { 0.1, -0.35, 0.1 },
						trunk = { -8, -14, -10 },
						waist = { -4, -34, -8 },
						neck = { 10, 36, 8 },
						shoulderR = { 34, 0, 84 },
						elbowR = 40,
					},
				},
				{
					at = 0.31,
					ease = "slam",
					pose = {
						hips = { -0.05, -0.45, -0.2 },
						trunk = { -20, 14, -4 },
						waist = { -16, 28, 0 },
						neck = { 24, -32, 2 },
						shoulderR = { 72, 0, -8 },
						elbowR = 26,
					},
				},
				{
					at = 0.44,
					ease = "out",
					pose = {
						waist = { -18, 38, 2 },
						neck = { 24, -40, 0 },
						shoulderR = { 46, 0, -34 },
						elbowR = 40,
					},
				},
				{
					at = 0.8,
					pose = {
						hips = { 0.1, -0.22, 0.05 },
						trunk = { -9, 6, -7 },
						waist = { -9, 4, -6 },
						neck = { 13, -8, 9 },
						shoulderR = { 12, 0, 14 },
						elbowR = 14,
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

return Charger
