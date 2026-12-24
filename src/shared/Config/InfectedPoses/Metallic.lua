--!strict
--[[
	The Metallic — a building machine that has learned to walk.

	Not an animal. Every move of it starts at once, runs even and stops dead, and a small
	shudder goes through it after; nothing swings loosely, and one joint goes after another.
	It walks upright on flat feet with a stop between the steps, the arms bent before it like the
	forks of a loader, and its head turns by itself. Only when it overheats does all of that let
	go at once.

	The stops are written as the same key twice (or three times): between them nothing moves.

	The times are the ones Specials/Metallic.lua runs by: 1.05 of winding up, then a charge at 62
	studs a second for at most 1.9, then 2.5 of standing open (1.5 enraged); 0.7 to the blow of
	a pound and 0.5 after it.
]]

local Metallic = {
	stance = {
		hips = { 0, -0.24, 0.05 },
		trunk = { -4, 0, 0 },
		waist = { -6, 0, 0 },
		neck = { 6, 0, 0 },
		shoulderR = { 8, 0, 12 },
		elbowR = 84,
		wristR = { 6, 0, 0 },
		shoulderL = { 8, 0, -12 },
		elbowL = 84,
		wristL = { 6, 0, 0 },
		footR = { 0.24, 0, 0 },
		turnR = { 0, -6, 0 },
		footL = { -0.24, 0, 0 },
		turnL = { 0, 6, 0 },
	},

	-- An engine that runs. It does not breathe.
	layers = {
		{ "waist", 3, 0.35, 7, shakes = true, walks = true },
		{ "shoulderR", 1, 0.8, 7, phase = 0.3, shakes = true, walks = true },
		{ "shoulderL", 1, 0.8, 7, phase = 0.8, shakes = true, walks = true },
	},

	look = { every = 2.4, turn = 46, nod = 5, trunk = 0 },
	turning = { waist = 0, neck = 0.18, lean = 0, most = 30, steps = 0.55 },
	lag = { trunk = 0.25, most = 6 },

	walk = {
		stride = 5.4,
		speed = 17.5,
		least = 0.5,
		feet = {
			R = { down = 0.5, up = 0.03, ahead = -0.1, lift = 0.95, out = 0.24, heel = 0, toe = 0 },
			L = { down = 0, up = 0.53, ahead = -0.1, lift = 0.95, out = 0.24, heel = 0, toe = 0 },
		},
		keys = {
			-- Down on the left foot, all of it at once...
			{
				at = 0.02,
				pose = {
					hips = { -0.14, -0.4, 0 },
					trunk = { -3, 0, 7 },
					waist = { -7, 12, -7 },
					neck = { 6, -12, -2 },
					shoulderR = { 34, 0, 10 },
					elbowR = 74,
					shoulderL = { -12, 0, -14 },
					elbowL = 92,
				},
			},
			-- ...a stop...
			{ at = 0.1, pose = { hips = { -0.14, -0.3, 0 } } },
			{ at = 0.22, pose = { hips = { -0.14, -0.3, 0 } } },
			-- ...and over to the other one.
			{ at = 0.4, pose = { hips = { -0.06, -0.22, 0 }, trunk = { -3, 0, 5 }, waist = { -6, 10, -6 } } },
			{
				at = 0.52,
				pose = {
					hips = { 0.14, -0.4, 0 },
					trunk = { -3, 0, -7 },
					waist = { -7, -12, 7 },
					neck = { 6, 12, 2 },
					shoulderR = { -12, 0, 14 },
					elbowR = 92,
					shoulderL = { 34, 0, -10 },
					elbowL = 74,
				},
			},
			{ at = 0.6, pose = { hips = { 0.14, -0.3, 0 } } },
			{ at = 0.72, pose = { hips = { 0.14, -0.3, 0 } } },
			{ at = 0.9, pose = { hips = { 0.06, -0.22, 0 }, trunk = { -3, 0, -5 }, waist = { -6, -10, 6 } } },
		},
	},

	gaits = {
		-- Leaned into it, both arms out like drills, the legs short and hard under it.
		charge = {
			stride = 11,
			speed = 62,
			least = 0.6,
			feet = {
				R = { down = 0.5, up = 0.76, ahead = -0.35, lift = 0.6, out = 0.3, heel = 24, toe = 0 },
				L = { down = 0, up = 0.26, ahead = -0.35, lift = 0.6, out = 0.3, heel = 24, toe = 0 },
			},
			steps = { R = "MetallicStep", L = "MetallicStep" },
			keys = {
				{
					at = 0.04,
					pose = {
						hips = { -0.05, -0.44, 0 },
						trunk = { -30, 0, 3 },
						waist = { -12, 6, 0 },
						neck = { 36, -6, -2 },
						shoulderR = { 122, 0, 5 },
						elbowR = 4,
						wristR = { 0, 0, 0 },
						shoulderL = { 116, 0, -5 },
						elbowL = 16,
						wristL = { 0, 0, 0 },
					},
				},
				{ at = 0.28, pose = { hips = { 0, -0.32, 0 }, trunk = { -30, 0, 0 } } },
				{
					at = 0.54,
					pose = {
						hips = { 0.05, -0.44, 0 },
						trunk = { -30, 0, -3 },
						waist = { -12, -6, 0 },
						neck = { 36, 6, 2 },
						shoulderR = { 116, 0, 5 },
						elbowR = 16,
						shoulderL = { 122, 0, -5 },
						elbowL = 4,
					},
				},
				{ at = 0.78, pose = { hips = { 0, -0.32, 0 }, trunk = { -30, 0, 0 } } },
			},
		},
	},

	acts = {
		-- The feet lock, it sinks onto them, one arm goes out, then the other, and it shakes.
		wind = {
			lands = 1.05,
			hold = true,
			into = 0.08,
			layers = {
				{ "waist", 3, 1.2, 12, shakes = true },
				{ "trunk", 1, 0.7, 14, shakes = true },
				{ "shoulderR", 3, 1.6, 13, shakes = true },
				{ "shoulderL", 3, 1.6, 13, phase = 0.5, shakes = true },
			},
			keys = {
				{
					at = 0.1,
					ease = "linear",
					pose = {
						footR = { 0.5, 0, 0.3 },
						r6_footR = { 0.85, 0, 0.7 },
						footL = { -0.5, 0, 0.1 },
						r6_footL = { -0.85, 0, -0.35 },
						turnR = { 0, -10, 0 },
						turnL = { 0, 10, 0 },
						shoulderR = { -26, 0, 12 },
						elbowR = 112,
						shoulderL = { -26, 0, -12 },
						elbowL = 112,
						waist = { 2, 0, 0 },
					},
				},
				{
					at = 0.24,
					ease = "linear",
					pose = {
						hips = { 0, -0.72, 0.4 },
						trunk = { -14, 0, 0 },
						waist = { -4, 0, 0 },
						neck = { 14, 0, 0 },
					},
				},
				{ at = 0.34, pose = {} },
				{
					at = 0.44,
					ease = "over",
					pose = {
						shoulderR = { 100, 0, 6 },
						elbowR = 2,
						wristR = { 0, 0, 0 },
						waist = { -8, 10, 0 },
						neck = { 18, -10, 0 },
					},
				},
				{ at = 0.58, pose = {} },
				{
					at = 0.68,
					ease = "over",
					pose = {
						shoulderL = { 100, 0, -6 },
						elbowL = 2,
						wristL = { 0, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { 18, 0, 0 },
					},
				},
				{ at = 0.8, pose = {} },
				-- It gives a notch, and another.
				{
					at = 0.84,
					ease = "linear",
					pose = { hips = { 0, -0.8, 0.5 }, trunk = { -18, 0, 0 }, neck = { 22, 0, 0 } },
				},
				{ at = 0.92, pose = {} },
				{
					at = 0.96,
					ease = "linear",
					pose = { hips = { 0, -0.88, 0.6 }, trunk = { -22, 0, 0 }, neck = { 26, 0, 0 } },
				},
				{ at = 1.05, pose = {} },
			},
		},

		charge = { gait = "charge", into = 0.1, keys = { { at = 0 } }, hold = true, still = true },

		-- It stops dead, and then everything lets go of everything.
		overheat = {
			fits = true,
			into = 0.07,
			out = 0.12,
			layers = {
				{ "waist", 1, 2, 0.5 },
				{ "shoulderR", 1, 3, 0.62 },
				{ "shoulderL", 1, 3, 0.55, phase = 0.4 },
			},
			keys = {
				{
					at = 0.08,
					ease = "out",
					pose = {
						hips = { 0, -0.5, -0.1 },
						trunk = { -34, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 34, 0, 0 },
						shoulderR = { 118, 0, 8 },
						elbowR = 6,
						shoulderL = { 118, 0, -8 },
						elbowL = 6,
						footR = { 0.45, 0, 0.75 },
						footL = { -0.45, 0, -0.55 },
						turnR = { -10, -8, 0 },
						turnL = { 0, 8, 0 },
					},
				},
				{
					at = 0.16,
					ease = "over",
					pose = { trunk = { -22, 0, 0 }, waist = { -6, 0, 0 }, neck = { 24, 0, 0 } },
				},
				{ at = 0.26, pose = {} },
				{
					at = 0.46,
					ease = "into",
					pose = {
						hips = { 0, -0.86, 0.15 },
						trunk = { -26, 0, -5 },
						waist = { -34, 0, -5 },
						neck = { -4, 0, 9 },
						shoulderR = { 58, 0, 4 },
						elbowR = 6,
						wristR = { -20, 0, 0 },
						shoulderL = { 62, 0, -4 },
						elbowL = 6,
						wristL = { -20, 0, 0 },
						turnR = { -28, -8, 0 },
					},
				},
				{
					at = 0.62,
					ease = "out",
					pose = { hips = { 0, -0.8, 0.15 }, waist = { -30, 0, -5 }, neck = { 0, 0, 10 } },
				},
				{ at = 1, pose = { hips = { 0, -0.83, 0.15 } } },
				-- Something in it still tries.
				{
					at = 1.05,
					ease = "snap",
					pose = {
						shoulderR = { 74, 0, 14 },
						elbowR = 44,
						waist = { -26, 6, -1 },
						neck = { 6, 8, 4 },
					},
				},
				{
					at = 1.2,
					ease = "out",
					pose = {
						shoulderR = { 58, 0, 4 },
						elbowR = 6,
						waist = { -31, 0, -5 },
						neck = { -2, 0, 10 },
					},
				},
				{ at = 1.55, pose = {} },
				{
					at = 1.6,
					ease = "snap",
					pose = {
						trunk = { -21, 0, 2 },
						neck = { 10, -14, -4 },
						shoulderL = { 70, 0, -18 },
						elbowL = 30,
					},
				},
				{
					at = 1.74,
					ease = "out",
					pose = {
						trunk = { -26, 0, -4 },
						neck = { -2, 0, 9 },
						shoulderL = { 62, 0, -4 },
						elbowL = 6,
					},
				},
				{ at = 1.95, pose = {} },
				-- And up again, one thing after the other.
				{
					at = 2.08,
					ease = "linear",
					pose = { hips = { 0, -0.24, 0.05 }, trunk = { -4, 0, 0 }, turnR = { 0, -6, 0 } },
				},
				{ at = 2.2, ease = "linear", pose = { waist = { -6, 0, 0 } } },
				{
					at = 2.32,
					ease = "linear",
					pose = { shoulderR = { 8, 0, 12 }, elbowR = 84, shoulderL = { 8, 0, -12 }, elbowL = 84 },
				},
				{ at = 2.5, ease = "over", fresh = true },
			},
		},

		-- Up in two steps, a stop at the top, and down like a hammer. Then it has to get them out.
		pound = {
			lands = 0.7,
			into = 0.07,
			out = 0.2,
			layers = { { "waist", 3, 0.7, 13, shakes = true } },
			keys = {
				{
					at = 0.13,
					ease = "linear",
					pose = {
						hips = { 0, -0.34, 0.1 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						shoulderR = { 88, 0, 22 },
						elbowR = 62,
						shoulderL = { 88, 0, -22 },
						elbowL = 62,
						footR = { 0.5, 0, 0.15 },
						r6_footR = { 0.85, 0, 0.6 },
						footL = { -0.5, 0, -0.1 },
						r6_footL = { -0.85, 0, -0.3 },
						turnR = { 0, -10, 0 },
						turnL = { 0, 10, 0 },
					},
				},
				{ at = 0.24, pose = {} },
				{
					at = 0.38,
					ease = "over",
					pose = {
						hips = { 0, -0.1, 0.15 },
						trunk = { 6, 0, 0 },
						waist = { 10, 0, 0 },
						neck = { -8, 0, 0 },
						shoulderR = { 176, 0, 20 },
						elbowR = 14,
						shoulderL = { 176, 0, -20 },
						elbowL = 14,
					},
				},
				{ at = 0.46, pose = {} },
				-- The trunk goes first and leaves them up there.
				{
					at = 0.62,
					ease = "smooth",
					pose = {
						hips = { 0, -0.55, 0 },
						trunk = { -26, 0, 0 },
						waist = { -16, 0, 0 },
						neck = { 26, 0, 0 },
						shoulderR = { 186, 0, 16 },
						shoulderL = { 186, 0, -16 },
					},
				},
				{
					at = 0.71,
					ease = "into",
					pose = {
						hips = { 0, -0.8, 0.15 },
						trunk = { -44, 0, 0 },
						waist = { -30, 0, 0 },
						neck = { 48, 0, 0 },
						shoulderR = { 74, 0, 4 },
						elbowR = 0,
						shoulderL = { 74, 0, -4 },
						elbowL = 0,
						footL = { -0.5, 0, -0.35 },
						r6_footL = { -0.85, 0, -0.55 },
					},
				},
				{ at = 0.76, ease = "out", pose = { hips = { 0, -0.76, 0.1 }, waist = { -27, 0, 0 } } },
				{ at = 0.84, pose = {} },
				-- One pull, and they stay in; and then it gets up with them.
				{
					at = 0.9,
					ease = "linear",
					pose = { hips = { 0, -0.6, 0.25 }, shoulderR = { 86, 0, 6 }, shoulderL = { 86, 0, -6 } },
				},
				{
					at = 0.96,
					ease = "linear",
					pose = { hips = { 0, -0.72, 0.15 }, shoulderR = { 76, 0, 4 }, shoulderL = { 76, 0, -4 } },
				},
				{ at = 1, pose = {} },
				{ at = 1.3, ease = "smooth", fresh = true },
			},
		},

		-- One arm in, the other out: a piston.
		claw = {
			lands = 0.3,
			part = "named",
			into = 0.06,
			out = 0.12,
			keys = {
				{
					at = 0.1,
					ease = "linear",
					pose = {
						trunk = { -2, 0, 0 },
						waist = { 0, -30, 0 },
						neck = { 4, 30, 0 },
						shoulderR = { -46, 0, 16 },
						elbowR = 122,
						-- In at its side: held out ahead it was taken for the blow.
						shoulderL = { -8, 0, -14 },
						elbowL = 100,
					},
				},
				{ at = 0.23, pose = {} },
				{
					at = 0.31,
					ease = "into",
					pose = {
						hips = { 0, -0.36, -0.35 },
						trunk = { -16, 0, 0 },
						waist = { -8, 26, 0 },
						neck = { 20, -26, 0 },
						-- At whoever stands there, who reaches to its hips.
						reachR = 1,
						handR = { 0.6, 4.2, -11 },
						shoulderR = { 72, 0, -8 },
						elbowR = 0,
						shoulderL = { -30, 0, -18 },
						elbowL = 104,
					},
				},
				{ at = 0.36, ease = "out", pose = { handR = { 1.2, 4.8, -8.6 } } },
				{ at = 0.5, pose = {} },
				{
					at = 0.64,
					ease = "over",
					pose = {
						hips = { 0, -0.24, 0.05 },
						trunk = { -4, 0, 0 },
						waist = { -6, 0, 0 },
						neck = { 6, 0, 0 },
						reachR = 0,
						shoulderR = { 8, 0, 12 },
						elbowR = 84,
						shoulderL = { 8, 0, -12 },
						elbowL = 84,
					},
				},
			},
		},

		-- A horn: it opens in jerks, stands open, and shuts. On top of whatever goes on.
		roar = {
			adds = true,
			keys = {
				{
					at = 0.07,
					ease = "linear",
					pose = { trunk = { 5, 0, 0 }, shoulderR = { 0, 0, 24 }, shoulderL = { 0, 0, -24 } },
				},
				{ at = 0.16, pose = {} },
				{
					at = 0.34,
					ease = "over",
					pose = {
						trunk = { 7, 0, 0 },
						waist = { 11, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { 6, 0, 58 },
						elbowR = -40,
						shoulderL = { 6, 0, -58 },
						elbowL = -40,
					},
				},
				{ at = 0.9, pose = {} },
				{
					at = 0.98,
					ease = "linear",
					pose = { shoulderR = { 0, 0, 0 }, elbowR = 0, shoulderL = { 0, 0, 0 }, elbowL = 0 },
				},
				{ at = 1.05, pose = {} },
				{
					at = 1.22,
					ease = "over",
					pose = { trunk = { 0, 0, 0 }, waist = { 0, 0, 0 }, neck = { 0, 0, 0 } },
				},
			},
		},

		-- It never jumps. Off a ledge it goes down as it stood.
		fall = {
			hold = true,
			into = 0.2,
			keys = {
				{
					at = 0.25,
					pose = {
						hips = { 0, 0.12, 0.05 },
						loose = 1,
						hipR = { 26, 0, 8 },
						kneeR = 40,
						hipL = { 26, 0, -8 },
						kneeL = 40,
						turnR = { 14, 0, 0 },
						turnL = { 14, 0, 0 },
						shoulderR = { 30, 0, 40 },
						shoulderL = { 30, 0, -40 },
					},
				},
			},
		},
		land = {
			part = "named",
			into = 0.08,
			out = 0.12,
			keys = {
				{
					at = 0.07,
					ease = "out",
					pose = {
						hips = { 0, -0.8, 0.1 },
						trunk = { -10, 0, 0 },
						waist = { -20, 0, 0 },
						neck = { 24, 0, 0 },
					},
				},
				{ at = 0.3, pose = {} },
				{
					at = 0.44,
					ease = "over",
					pose = {
						hips = { 0, -0.24, 0.05 },
						trunk = { -4, 0, 0 },
						waist = { -6, 0, 0 },
						neck = { 6, 0, 0 },
					},
				},
			},
		},
	},
}

return Metallic
