--!strict
--[[
	The Hunter — something on all fours that is about to jump.

	It never stands up. It goes on its fingers and its toes, hips as high as its shoulders,
	elbows out like a spider's, and only the head is up, on you. It runs like a dog: both
	hands, then both feet. Before a pounce it folds up and is quite still.

	See Config/InfectedPoses for what everything means. The hands stand on the floor by
	`reach`, so their points are studs. The times are Specials/Hunter.lua's: 0.55 of crouch,
	about a second in the air, and on somebody a blow every 0.55. There its root lies over
	their chest pitched 65 degrees down (SurvivorPoseConfig.Hunter), and "pin" is written in
	the axes of that root: what is a bow of 40 degrees to the floor is a trunk of 25 back.
]]

local Hunter = {
	mirror = "seed",

	stance = {
		hips = { 0, -0.4, 0.45 },
		trunk = { -72, 0, 0 },
		waist = { -10, 0, 0 },
		neck = { 70, 0, 0 },
		reachR = 1,
		handR = { 1.05, 0.22, -1.75 },
		poleR = { 1, 0.35, 0.5 },
		reachL = 1,
		handL = { -1, 0.22, -1.35 },
		poleL = { -1, 0.35, 0.5 },
		wristR = { 30, 0, 0 },
		wristL = { 30, 0, 0 },
		footR = { 0.3, 0, 0.75 },
		turnR = { -24, -14, 0 },
		footL = { -0.3, 0, 0.05 },
		turnL = { -14, 14, 0 },
		r6_trunk = { -84, 0, 0 },
		r6_neck = { 80, 0, 0 },
		r6_footR = { 0.3, 0, 1.3 },
		r6_footL = { -0.3, 0, -0.5 },
	},

	layers = {
		{ "waist", 1, 1.6, 0.9 },
		{ "hips", 2, 0.03, 0.9, phase = 0.3 },
		-- Three beats that hardly ever fall together: now and then the head twitches.
		{ "neck", 3, 2.2, 5.1, shakes = true },
		{ "neck", 3, 2.2, 5.7, shakes = true },
		{ "neck", 3, 2.2, 6.5, shakes = true },
	},

	look = { every = 1.7, turn = 26, nod = 5, trunk = 0.15 },
	turning = { waist = 0.1, neck = 0.08, lean = 0.05, most = 20, steps = 0.6 },
	lag = { trunk = 0.3, most = 8 },

	-- Hand and foot crosswise, low.
	walk = {
		stride = 5.2,
		speed = 13,
		least = 0.55,
		feet = {
			R = { down = 0, up = 0.52, ahead = -0.35, lift = 0.4, out = 0.3, heel = 30, toe = -8 },
			L = { down = 0.5, up = 0.02, ahead = -0.35, lift = 0.4, out = 0.3, heel = 30, toe = -8 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0.05, -0.52, 0.35 },
					trunk = { -74, 0, -4 },
					waist = { -8, 10, 0 },
					neck = { 70, -8, 4 },
					handL = { -0.95, 0.2, -2.35 },
					handR = { 1.05, 0.2, -0.35 },
				},
			},
			{
				at = 0.25,
				pose = { hips = { 0.1, -0.44, 0.35 }, handL = { -1, 0.2, -1.3 }, handR = { 1.15, 0.7, -1.4 } },
			},
			{
				at = 0.5,
				pose = {
					hips = { -0.05, -0.52, 0.35 },
					trunk = { -74, 0, 4 },
					waist = { -8, -10, 0 },
					neck = { 70, 8, -4 },
					handL = { -1.05, 0.2, -0.35 },
					handR = { 0.95, 0.2, -2.35 },
				},
			},
			{
				at = 0.75,
				pose = {
					hips = { -0.1, -0.44, 0.35 },
					handL = { -1.15, 0.7, -1.4 },
					handR = { 1, 0.2, -1.3 },
				},
			},
		},
	},

	-- A bound: down on the hands, the feet come through under it, and off them again.
	run = {
		stride = 11,
		speed = 28,
		least = 0.6,
		from = 15,
		full = 21,
		feet = {
			R = { down = 0.44, up = 0.64, ahead = -0.1, lift = 0.75, out = 0.35, heel = 60, toe = -10 },
			L = { down = 0.5, up = 0.7, ahead = -0.1, lift = 0.75, out = 0.35, heel = 60, toe = -10 },
		},
		keys = {
			{
				at = 0,
				pose = {
					hips = { 0, -0.1, 0.2 },
					trunk = { -84, 0, 0 },
					waist = { -2, 0, 0 },
					neck = { 72, 0, 0 },
					handR = { 0.7, 0.2, -2.75 },
					handL = { -0.7, 0.6, -2.9 },
				},
			},
			{
				at = 0.2,
				pose = {
					hips = { 0, -0.15, 0.1 },
					trunk = { -82, 0, 0 },
					waist = { -22, 0, 0 },
					neck = { 84, 0, 0 },
					handR = { 0.8, 0.2, -0.7 },
					handL = { -0.8, 0.2, -1.1 },
				},
			},
			{
				at = 0.44,
				pose = {
					hips = { 0, -0.4, 0.2 },
					trunk = { -58, 0, 0 },
					waist = { -34, 0, 0 },
					neck = { 76, 0, 0 },
					handR = { 0.95, 0.9, -0.5 },
					handL = { -0.95, 0.7, -0.4 },
				},
			},
			{
				at = 0.7,
				pose = {
					hips = { 0, -0.3, 0.05 },
					trunk = { -62, 0, 0 },
					waist = { -4, 0, 0 },
					neck = { 54, 0, 0 },
					handR = { 0.85, 1.7, -2.3 },
					handL = { -0.85, 1.6, -2.1 },
				},
			},
			{
				at = 0.86,
				pose = {
					hips = { 0, -0.02, 0.15 },
					trunk = { -72, 0, 0 },
					neck = { 62, 0, 0 },
					handR = { 0.75, 1.2, -2.9 },
					handL = { -0.75, 1.3, -2.8 },
				},
			},
		},
	},

	gaits = {
		-- A cat that draws away from what it is about to jump at: lower than it walks, and the
		-- hands are the last to leave the ground.
		back = {
			back = true,
			stride = 4.6,
			speed = 14,
			least = 0.6,
			feet = {
				R = { down = 0, up = 0.54, ahead = -0.6, lift = 0.35, out = 0.36, heel = -14, toe = 18 },
				L = { down = 0.5, up = 0.04, ahead = -0.6, lift = 0.35, out = 0.36, heel = -14, toe = 18 },
			},
			keys = {
				{
					at = 0,
					pose = {
						hips = { 0.06, -0.62, 0.55 },
						trunk = { -80, 0, -4 },
						waist = { -6, 8, 0 },
						neck = { 78, -6, 4 },
						handL = { -1.05, 0.2, -0.75 },
						handR = { 1.05, 0.2, -2.6 },
						r6_trunk = { -86, 0, -3 },
						r6_neck = { 82, -6, 4 },
					},
				},
				{
					at = 0.25,
					pose = {
						hips = { 0.1, -0.56, 0.55 },
						handL = { -1, 0.2, -1.7 },
						handR = { 1.2, 0.65, -1.6 },
					},
				},
				{
					at = 0.5,
					pose = {
						hips = { -0.06, -0.62, 0.55 },
						trunk = { -80, 0, 4 },
						waist = { -6, -8, 0 },
						neck = { 78, 6, -4 },
						handL = { -1.05, 0.2, -2.6 },
						handR = { 1.05, 0.2, -0.75 },
						r6_trunk = { -86, 0, 3 },
						r6_neck = { 82, 6, -4 },
					},
				},
				{
					at = 0.75,
					pose = {
						hips = { -0.1, -0.56, 0.55 },
						handL = { -1.2, 0.65, -1.6 },
						handR = { 1, 0.2, -1.7 },
					},
				},
			},
		},
	},

	acts = {
		-- Folds together, wriggles once like a cat, and is still.
		crouch = {
			lands = 0.55,
			hold = true,
			still = true,
			into = 0.12,
			keys = {
				{
					at = 0.2,
					ease = "out",
					pose = {
						hips = { 0.16, -0.72, 0.95 },
						trunk = { -88, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { 80, 0, 0 },
						handR = { 0.95, 0.15, -1.5 },
						handL = { -0.95, 0.15, -1.5 },
						poleR = { 1, 0.7, 0.4 },
						poleL = { -1, 0.7, 0.4 },
						footR = { 0.4, 0, 0.45 },
						footL = { -0.4, 0, 0.3 },
						turnR = { -34, -20, 0 },
						turnL = { -34, 20, 0 },
						r6_footR = { 0.4, 0, 1.6 },
						r6_footL = { -0.4, 0, -0.3 },
					},
				},
				{ at = 0.3, pose = { hips = { -0.16, -0.76, 1.05 }, trunk = { -90, 0, 0 } } },
				{
					at = 0.4,
					ease = "out",
					pose = { hips = { 0, -0.74, 1.1 }, trunk = { -92, 0, 0 }, neck = { 84, 0, 0 } },
				},
			},
		},

		-- Stretched out, claws first; then the legs come up under it.
		leap = {
			fits = true,
			hold = true,
			into = 0.06,
			keys = {
				{
					at = 0.09,
					ease = "out",
					pose = {
						hips = { 0, 0.1, -0.1 },
						trunk = { -74, 0, 0 },
						waist = { 4, 0, 0 },
						neck = { 62, 0, 0 },
						reachR = 0,
						reachL = 0,
						shoulderR = { 160, 0, 13 },
						elbowR = 14,
						wristR = { -28, 0, 0 },
						shoulderL = { 152, 0, -16 },
						elbowL = 22,
						wristL = { -28, 0, 0 },
						loose = 1,
						hipR = { -22, 0, 8 },
						kneeR = 12,
						hipL = { -14, 0, -10 },
						kneeL = 34,
						turnR = { -50, 0, 0 },
						turnL = { -50, 0, 0 },
					},
				},
				{ at = 0.5, pose = { trunk = { -78, 0, 0 }, hipR = { -10, 0, 8 }, kneeR = 30 } },
				{
					at = 0.95,
					pose = {
						hips = { 0, 0.05, 0 },
						trunk = { -46, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 52, 0, 0 },
						shoulderR = { 128, 0, 34 },
						elbowR = 30,
						shoulderL = { 122, 0, -36 },
						elbowL = 36,
						hipR = { 92, 0, 16 },
						kneeR = 112,
						hipL = { 84, 0, -16 },
						kneeL = 104,
						turnR = { -10, 0, 0 },
						turnL = { -10, 0, 0 },
					},
				},
			},
		},

		-- Nobody there: down on all fours, and it slides with one hand dragging.
		miss = {
			part = "named",
			still = true,
			into = 0.07,
			out = 0.22,
			keys = {
				{
					at = 0.1,
					ease = "out",
					pose = {
						hips = { 0.1, -0.9, 0.5 },
						trunk = { -72, -14, 8 },
						waist = { -14, -14, 4 },
						neck = { 74, 24, -8 },
						reachR = 1,
						handR = { 1.35, 0.15, -1.2 },
						poleR = { 1, 0.8, 0.4 },
						reachL = 1,
						handL = { -1.9, 1.5, -0.5 },
						poleL = { -0.4, 1, 0.8 },
						footR = { 0.6, 0, 0.7 },
						turnR = { -26, -40, 0 },
						footL = { -0.55, 0, -0.75 },
						turnL = { 12, 26, 0 },
					},
				},
				{
					at = 0.34,
					pose = {
						hips = { 0.05, -0.85, 0.65 },
						handR = { 1.5, 0.15, -0.7 },
						trunk = { -76, -22, 10 },
					},
				},
			},
		},

		-- Astride, one arm and then the other. Said again at every blow: the right one lands then,
		-- and the left one half way to the next.
		pin = {
			loop = 0.55,
			into = 0.12,
			still = true,
			layers = {
				{ "neck", 3, 6, 1.3 },
				{ "waist", 3, 3, 0.8 },
			},
			keys = {
				{
					at = 0,
					ease = "into",
					pose = {
						loose = 1,
						hipR = { 58, 0, 32 },
						r6_hipR = { 42, 0, 26 },
						kneeR = 106,
						hipL = { 58, 0, -32 },
						r6_hipL = { 42, 0, -26 },
						kneeL = 106,
						turnR = { -35, 0, 0 },
						turnL = { -35, 0, 0 },
						reachR = 1,
						poleR = { 1, 0.3, 0.5 },
						reachL = 1,
						poleL = { -1, 0.3, 0.5 },
						hips = { 0.08, -0.21, -0.45 },
						trunk = { 16, 6, 1.5 },
						waist = { -16, 24, 9 },
						neck = { -4, -22, -10 },
						handR = { 0.25, 4.02, -1.25 },
						handL = { -1.5, 3.35, 0.17 },
					},
				},
				{
					at = 0.08,
					ease = "out",
					pose = { handR = { -0.4, 3.13, -1.03 }, handL = { -1.6, 3.95, 1.21 } },
				},
				{
					at = 0.17,
					ease = "smooth",
					pose = { trunk = { 20, 2, 2 }, handL = { -1.75, 3.64, 1.25 } },
				},
				{
					at = 0.275,
					ease = "into",
					pose = {
						hips = { -0.08, -0.21, -0.45 },
						trunk = { 16, -6, -1.5 },
						waist = { -16, -24, -9 },
						neck = { -4, 22, 10 },
						handL = { -0.25, 3.97, -1.23 },
						handR = { 1.5, 3.35, 0.17 },
					},
				},
				{
					at = 0.355,
					ease = "out",
					pose = { handL = { 0.4, 3.08, -1.01 }, handR = { 1.6, 3.97, 1.26 } },
				},
				{
					at = 0.445,
					ease = "smooth",
					pose = { trunk = { 20, -2, -2 }, handR = { 1.75, 3.7, 1.27 } },
				},
				{
					at = 0.55,
					ease = "into",
					pose = {
						hips = { 0.08, -0.21, -0.45 },
						trunk = { 16, 6, 1.5 },
						waist = { -16, 24, 9 },
						neck = { -4, -22, -10 },
						handR = { 0.25, 4.02, -1.25 },
						handL = { -1.5, 3.35, 0.17 },
					},
				},
			},
		},

		-- Off them backward, and it spits at whoever did that.
		rise = {
			part = "named",
			still = true,
			into = 0.16,
			out = 0.24,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, -0.8, 0.8 },
						trunk = { -66, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 70, 0, 0 },
						reachR = 1,
						handR = { 1.2, 0.2, -1.4 },
						reachL = 1,
						handL = { -1.2, 0.2, -1.4 },
						poleR = { 1, 0.6, 0.4 },
						poleL = { -1, 0.6, 0.4 },
					},
				},
				{
					at = 0.36,
					ease = "out",
					pose = {
						hips = { 0, -0.6, 0.4 },
						trunk = { -44, 0, 0 },
						waist = { -4, 0, 0 },
						neck = { 40, 0, 8 },
						handR = { 2, 2.4, -1.3 },
						handL = { -2, 2.4, -1.3 },
						poleR = { 0.8, -0.6, 0.6 },
						poleL = { -0.8, -0.6, 0.6 },
					},
				},
				{
					at = 0.5,
					pose = {
						r6_trunk = { -74, 0, 0 },
						r6_neck = { 70, 0, -4 },
						neck = { 58, 0, -4 },
						trunk = { -62, 0, 0 },
						hips = { 0, -0.5, 0.45 },
					},
				},
			},
		},

		-- Right, left, and the next one comes before the second is through.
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
						hips = { 0, -0.42, 0.35 },
						trunk = { -64, 0, 0 },
						waist = { -10, -22, 0 },
						neck = { 64, 20, 0 },
						reachR = 1,
						handR = { 1.75, 3.1, -1.1 },
						poleR = { 1, 0.2, 0.5 },
						reachL = 1,
						poleL = { -1, 0.2, 0.5 },
						handL = { -1.1, 0.5, -1.6 },
					},
				},
				{
					at = 0.11,
					ease = "into",
					pose = {
						hips = { 0, -0.4, 0.1 },
						trunk = { -58, 0, 0 },
						waist = { -10, 26, 0 },
						neck = { 60, -24, 0 },
						handR = { 0.1, 2, -3.2 },
						handL = { -1.5, 1.8, -1.3 },
					},
				},
				{
					at = 0.19,
					ease = "out",
					pose = { handR = { -0.5, 0.8, -2.4 }, handL = { -1.75, 3.1, -1.1 } },
				},
				{
					at = 0.33,
					ease = "into",
					pose = {
						waist = { -10, -26, 0 },
						neck = { 60, 24, 0 },
						handL = { -0.1, 2, -3.2 },
						handR = { 1.5, 1.8, -1.3 },
					},
				},
				{ at = 0.42, ease = "out", pose = { handL = { 0.5, 0.8, -2.4 }, handR = { 1.75, 3, -1.1 } } },
				{
					at = 0.56,
					pose = {
						trunk = { -64, 0, 0 },
						waist = { -10, -14, 0 },
						neck = { 64, 14, 0 },
						handL = { -1, 0.6, -1.8 },
						handR = { 1.6, 2.6, -1.2 },
					},
				},
			},
		},

		-- Knocked up off its hands. It ends upright: from there it drops back onto them.
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.08,
			out = 0.26,
			keys = {
				{
					at = 0.15,
					ease = "out",
					pose = {
						hips = { 0, -0.15, 0.55 },
						trunk = { 8, 0, 0 },
						waist = { 12, 0, 0 },
						neck = { 14, 0, 0 },
						reachR = 0,
						reachL = 0,
						shoulderR = { 84, 0, 56 },
						elbowR = 34,
						shoulderL = { 64, 0, -64 },
						elbowL = 48,
					},
				},
				{
					at = 0.38,
					pose = {
						hips = { 0, -0.75, 0.5 },
						trunk = { -14, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { 40, 0, 44 },
						shoulderL = { 48, 0, -40 },
					},
				},
				{ at = 0.55, pose = { hips = { 0, -0.8, 0.3 }, trunk = { -22, 0, 0 }, neck = { 14, 0, 0 } } },
			},
		},

		jump = {
			hold = true,
			into = 0.1,
			keys = {
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { -58, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 50, 0, 0 },
						reachR = 0,
						reachL = 0,
						shoulderR = { 120, 0, 24 },
						elbowR = 30,
						shoulderL = { 104, 0, -28 },
						elbowL = 40,
						loose = 1,
						hipR = { 4, 0, 8 },
						kneeR = 40,
						hipL = { 30, 0, -8 },
						kneeL = 70,
						turnR = { -40, 0, 0 },
						turnL = { -40, 0, 0 },
					},
				},
			},
		},

		-- Like a cat: all four under it, wide.
		fall = {
			hold = true,
			into = 0.2,
			layers = { { "shoulderR", 1, 8, 1.7 }, { "shoulderL", 1, 8, 1.7, phase = 0.4 } },
			keys = {
				{
					at = 0.3,
					pose = {
						hips = { 0, 0, 0 },
						trunk = { -64, 0, 0 },
						waist = { -8, 0, 0 },
						neck = { 56, 0, 0 },
						reachR = 0,
						reachL = 0,
						shoulderR = { 84, 0, 50 },
						elbowR = 30,
						shoulderL = { 84, 0, -50 },
						elbowL = 30,
						loose = 1,
						hipR = { 62, 0, 26 },
						kneeR = 64,
						hipL = { 54, 0, -26 },
						kneeL = 70,
						turnR = { -20, 0, 0 },
						turnL = { -20, 0, 0 },
					},
				},
			},
		},

		land = {
			part = "named",
			into = 0.07,
			out = 0.2,
			keys = {
				{
					at = 0.08,
					ease = "out",
					pose = {
						hips = { 0, -0.95, 0.5 },
						trunk = { -78, 0, 0 },
						waist = { -12, 0, 0 },
						neck = { 76, 0, 0 },
						reachR = 1,
						handR = { 1.25, 0.18, -1.3 },
						poleR = { 1, 0.8, 0.4 },
						reachL = 1,
						handL = { -1.25, 0.18, -1.3 },
						poleL = { -1, 0.8, 0.4 },
					},
				},
				{ at = 0.2, pose = { hips = { 0, -0.7, 0.45 } } },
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

return Hunter
