--!strict
--[[
	The Bacteria Monster in its owner's own shape: black wire that was twisted into a person by
	something that had never seen one from close by.

	No two of its limbs are alike, so nothing here is mirrored and each side is written for what
	is really there. The RIGHT arm is an arm, and it is what he feels with and strikes with. The
	LEFT one is two short bones and one very long one: he leans on it like a crutch. The RIGHT leg
	is short and lame. The LEFT hangs from a knee beside his hip and is lifted and set down like a
	spider's.

	A hand that is on the floor goes by `reach`: the claw stays where it is while he breathes and
	sways above it. The points are for the middle of his hands, in studs, and the
	claws end 1.5 (right) and 2.7 (left) further on. The shoulders and elbows of the stance are what
	an arm hangs by when an act lets go of the floor, and what the roar and the bloom are added to.

	BacteriaMonster.lua beside this one is for the green box figure of a place without the model.
]]

local BacteriaMonsterWire = {
	stance = {
		hips = { -0.06, -0.24, 0.22 },
		trunk = { -14, 4, 3 },
		waist = { -40, 6, 5 },
		neck = { 30, 0, 12 },
		reachR = 0.5,
		handR = { 2.1, 1.95, -4.33 },
		poleR = { 0.7, 0.2, 1 },
		wristR = { -24, 0, 0 },
		shoulderR = { 84, 0, 12 },
		elbowR = 52,
		reachL = 1,
		handL = { -3.15, 2.7, -2.33 },
		poleL = { -0.6, 0.3, 1 },
		wristL = { 0, 0, 0 },
		shoulderL = { 40, 0, -14 },
		elbowL = 26,
		footR = { 0.08, 0, 0.3 },
		turnR = { 0, -10, 0 },
		footL = { -0.14, 0, -0.3 },
		turnL = { 0, 6, 0 },
	},

	layers = {
		-- The weight goes from one leg to the other, slowly, and the claws on the floor stay behind.
		{ "hips", 1, 0.24, 0.11 },
		{ "hips", 2, 0.05, 0.23, phase = 0.3 },
		{ "trunk", 3, 5, 0.11, phase = 0.08 },
		{ "waist", 1, 3, 0.23, phase = 0.36 },
		{ "waist", 2, 4, 0.07, phase = 0.5 },
		--[[ The right hand feels for seven seconds over the floor, and for seven at a wall that is not
		     there: by `reach` it is on the one, by its shoulder at the other. A wave and its odd fellows
		     together have corners, so it stays, and then it is somewhere else at once. (An act that needs
		     the hand asks for more than 1 or less than 0, and this cannot move it.) ]]
		{ "reachR", 1, 0.64, 0.07 },
		{ "reachR", 1, 0.21, 0.21 },
		{ "reachR", 1, 0.13, 0.35 },
		-- It never lies still there: it pats, and slides on. On the floor the claws stop at the floor.
		{ "handR", 2, 0.35, 0.67 },
		{ "handR", 1, 0.5, 0.17, phase = 0.2 },
		{ "shoulderR", 1, 4, 0.83, phase = 0.3 },
		{ "shoulderR", 2, 12, 0.19 },
		{ "wristR", 1, 10, 0.53, phase = 0.4 },
		-- The crutch is only lifted when both of these are up: now and then, and it is put down again.
		{ "handL", 2, 0.45, 0.17, phase = 0.55 },
		{ "handL", 2, 0.45, 0.37, phase = 0.1 },
		--[[ The head lies on one side to listen, for some four seconds, and then is on the other at
		     once. A turn and its odd fellows make that together: they are a wave with corners. ]]
		{ "neck", 3, 26, 0.13, walks = true },
		{ "neck", 3, 8.7, 0.39, walks = true },
		{ "neck", 3, 5.2, 0.65, walks = true },
		{ "neck", 3, 3.7, 0.91, walks = true },
		{ "neck", 3, 2.9, 1.17, walks = true },
		{ "neck", 1, 4, 0.31, phase = 0.2, walks = true },
	},

	look = { every = 3.1, turn = 52, nod = 10, trunk = 0.12 },
	turning = { waist = 0.1, neck = 0.2, lean = 0.03, most = 26, steps = 0.7, hands = true },
	lag = { trunk = 0.6, most = 10 },

	--[[ Foot, claw, claw, foot, and never two alike. He rises high over the long left leg, falls
	     onto the lame right one, and it is the left arm that catches him: that claw is on the floor
	     from before the good leg leaves it until the good leg is back. The right hand goes ahead,
	     touches the floor once to see whether it is there, and is drawn back.
	     A claw on the floor goes back as fast as the feet do: 10.1 studs in a stride, whatever the
	     speed (that is why `least` is 1). ]]
	walk = {
		stride = 4.55,
		speed = 10,
		least = 1,
		feet = {
			R = { down = 0.55, up = 0.92, ahead = 0.05, lift = 0.42, out = 0.12, heel = 8, toe = -6 },
			L = { down = 0, up = 0.5, ahead = 0, lift = 0.8, out = 0.34, heel = 8, toe = -6 },
		},
		keys = {
			-- The left foot comes down out of the air; the crutch lets go.
			{
				at = 0,
				pose = {
					hips = { 0, -0.24, 0.1 },
					trunk = { -16, 6, 0 },
					waist = { -40, 10, 2 },
					neck = { 26, -10, 6 },
					reachR = 1,
					handR = { 3.17, 4.62, -4.97 },
					wristR = { 6, 0, 0 },
					handL = { -2.85, 3.16, -0.59 },
				},
			},
			{
				at = 0.14,
				pose = {
					hips = { -0.14, -0.06, 0.1 },
					trunk = { -13, 6, 4 },
					waist = { -36, 10, 4 },
					neck = { 30, -8, 8 },
					handR = { 3.18, 3.37, -5.83 },
					wristR = { 0, 0, 0 },
					handL = { -3.36, 4.52, -0.92 },
				},
			},
			-- As high as he gets. The right claws find the floor.
			{
				at = 0.28,
				pose = {
					hips = { -0.18, 0.06, 0.1 },
					trunk = { -12, 2, 6 },
					waist = { -38, 2, 5 },
					neck = { 34, -2, 6 },
					handR = { 2.32, 1.71, -5.13 },
					wristR = { -6, 0, 0 },
					handL = { -3.46, 4.51, -2.91 },
				},
			},
			-- The crutch is thrown out ahead, further than its place, and comes down on it from above.
			{
				at = 0.36,
				pose = {
					hips = { -0.14, 0, 0.08 },
					trunk = { -13.5, -1, 4.5 },
					waist = { -40, -3, 3 },
					neck = { 35, 2, 2 },
					handR = { 2.16, 1.71, -4.65 },
					wristR = { -16, 0, 0 },
					handL = { -3.33, 3.47, -4.5 },
				},
			},
			{
				at = 0.42,
				pose = {
					hips = { -0.08, -0.08, 0.05 },
					trunk = { -16, -4, 2 },
					waist = { -42, -8, 0 },
					neck = { 34, 6, -2 },
					handR = { 2.06, 1.82, -4.35 },
					wristR = { -26, 0, 0 },
					handL = { -2.83, 2.53, -4.8 },
				},
			},
			{
				at = 0.5,
				pose = {
					hips = { 0.04, -0.26, 0.08 },
					trunk = { -18.5, -6.5, -2 },
					waist = { -42.5, -11, -3.5 },
					neck = { 30, 10, -5 },
					handR = { 2.12, 2.67, -4.14 },
					wristR = { -36, 0, 0 },
					handL = { -2.54, 2.62, -4.2 },
				},
			},
			-- He falls onto the lame leg and hangs on the crutch.
			{
				at = 0.57,
				pose = {
					hips = { 0.14, -0.4, 0.1 },
					trunk = { -20, -8, -5 },
					waist = { -42, -12, -6 },
					neck = { 26, 12, -6 },
					handR = { 2.17, 3.44, -4.08 },
					wristR = { -44, 0, 0 },
					handL = { -2.28, 2.66, -3.7 },
				},
			},
			{
				at = 0.72,
				pose = {
					hips = { 0.2, -0.24, 0.12 },
					trunk = { -18, -4, -5 },
					waist = { -38, -4, -6 },
					neck = { 34, 6, 0 },
					handR = { 2.49, 4.51, -3.71 },
					wristR = { -40, 0, 0 },
					handL = { -2.28, 2.78, -2.61 },
				},
			},
			{
				at = 0.87,
				pose = {
					hips = { 0.12, -0.2, 0.1 },
					trunk = { -17, 2, -3 },
					waist = { -38, 6, -2 },
					neck = { 30, -4, 6 },
					handR = { 2.84, 5.1, -3.75 },
					wristR = { -16, 0, 0 },
					handL = { -2.49, 2.9, -1.5 },
				},
			},
		},
	},

	acts = {
		--[[ The whip. The arm is flung out to the side, as wide as a corridor, and everything in him leans
		     away from you; then the body comes down FIRST, the elbow after it, and the claws last. They
		     end at the chest of somebody who stands six studs before him, whatever the rest of him was
		     doing: the arm goes by points here and not by angles. That also keeps the claws under a
		     ceiling of twelve studs, which is all a Backrooms room has. The left arm is not in it: he
		     leans on it, and its point only moves so that the claw stays where it stands.
		     When it is over he does not straighten up at once: his head comes down to have a look at
		     what he hit.
		     He does this often, so what is under `layers` goes by a time of its own, and no two are
		     quite the same. ]]
		claw = {
			lands = 0.35,
			part = "named",
			into = 0.09,
			out = 0.3,
			keys = {
				-- Out and up, the claws spread at the height of his head.
				{
					at = 0.12,
					ease = "out",
					pose = {
						hips = { 0, -0.34, 0.26 },
						trunk = { -8, -8, -3 },
						waist = { -22, -22, -5 },
						neck = { 12, 24, 22 },
						reachR = 2,
						handR = { 6.3, 9.4, -2 },
						poleR = { 0.2, -0.5, 1 },
						handL = { -2.75, 2.68, -2.49 },
						wristR = { -34, 0, 0 },
					},
				},
				-- The body is on its way already, and the claws are still going back and up.
				{
					at = 0.21,
					ease = "smooth",
					pose = {
						hips = { 0, -0.34, 0.16 },
						trunk = { -9, -2, -4 },
						waist = { -26, -20, -6 },
						neck = { 24, 18, 6 },
						handR = { 6.2, 10.2, -1 },
						poleR = { 0.5, -0.1, 0.9 },
						handL = { -2.76, 2.71, -2.54 },
						wristR = { -46, 0, 0 },
					},
				},
				{
					at = 0.29,
					ease = "through",
					pose = {
						hips = { -0.04, -0.4, -0.1 },
						trunk = { -15, 8, 1 },
						waist = { -36, 2, 0 },
						neck = { 36, -6, 0 },
						handR = { 4.2, 8.6, -4.6 },
						poleR = { 1, 0.5, 0.2 },
						handL = { -3.09, 2.78, -2.61 },
						wristR = { -30, 0, 0 },
					},
				},
				{
					at = 0.35,
					ease = "linear",
					pose = {
						hips = { -0.06, -0.5, -0.12 },
						trunk = { -19, 14, 4 },
						waist = { -42, 16, 5 },
						neck = { 42, -24, -4 },
						handR = { 0.71, 3.92, -5.62 },
						poleR = { 1, 0.1, 0.4 },
						handL = { -3.25, 2.75, -2.54 },
						wristR = { 10, 0, 0 },
					},
				},
				-- Down through it and across, the claws flick over last.
				{
					at = 0.45,
					ease = "out",
					pose = {
						hips = { -0.12, -0.6, -0.24 },
						trunk = { -23, 20, 6 },
						waist = { -46, 26, 8 },
						neck = { 44, -38, -14 },
						handR = { -1.73, 1.68, -5.25 },
						poleR = { 1, 0, 0.6 },
						handL = { -3.35, 2.76, -2.57 },
						wristR = { 16, 0, 0 },
					},
				},
				-- And then he has a look: the head comes down over it and turns on its side.
				{
					at = 0.8,
					ease = "smooth",
					pose = {
						hips = { -0.08, -0.56, -0.34 },
						trunk = { -23, 12, 4 },
						waist = { -48, 14, 4 },
						neck = { 32, -20, 34 },
						handR = { -1.35, 2.45, -5.13 },
						handL = { -3.15, 2.89, -2.94 },
						wristR = { -20, 0, 0 },
					},
				},
				-- The claw is carried home, not dragged.
				{
					at = 0.95,
					ease = "smooth",
					pose = {
						hips = { -0.06, -0.38, -0.04 },
						trunk = { -18, 8, 3 },
						waist = { -44, 10, 5 },
						neck = { 32, -8, 24 },
						handR = { 0.34, 3.39, -4.73 },
						poleR = { 0.8, 0.1, 0.8 },
						handL = { -3.21, 2.77, -2.59 },
						wristR = { -28, 0, 0 },
					},
				},
				{
					at = 1.1,
					ease = "smooth",
					pose = {
						hips = { -0.06, -0.24, 0.22 },
						trunk = { -14, 4, 3 },
						waist = { -40, 6, 5 },
						neck = { 30, 0, 12 },
						reachR = 0.5,
						handR = { 2.1, 1.95, -4.33 },
						poleR = { 0.7, 0.2, 1 },
						handL = { -3.22, 2.69, -2.4 },
						wristR = { -24, 0, 0 },
					},
				},
			},
			layers = {
				{ "trunk", 3, 4, 0.37 },
				{ "waist", 2, 5, 0.29, phase = 0.4 },
				{ "handR", 1, 0.35, 0.47, phase = 0.3 },
				{ "handR", 2, 0.3, 0.31, phase = 0.7 },
				{ "neck", 3, 9, 0.23, phase = 0.1 },
			},
		},

		-- He never jumps. Off a ledge he comes apart like a dropped bundle of wire: every limb by itself.
		fall = {
			hold = true,
			into = 0.14,
			keys = {
				-- The heavy end first. What hangs on him is left behind in the air.
				{
					at = 0.16,
					ease = "out",
					pose = {
						hips = { 0, 0.1, 0 },
						trunk = { -4, 10, -14 },
						waist = { -26, 6, -16 },
						neck = { 34, 0, 34 },
						reachR = -1,
						reachL = 0,
						shoulderR = { 128, 0, 62 },
						elbowR = 44,
						wristR = { 50, 0, 0 },
						shoulderL = { 168, 0, -26 },
						elbowL = 30,
						wristL = { 34, 0, 0 },
						loose = 1,
						hipR = { 64, 0, 10 },
						kneeR = 96,
						hipL = { 26, 0, -24 },
						kneeL = 34,
					},
				},
				-- And then all of it looks for the floor.
				{
					at = 0.55,
					ease = "smooth",
					pose = {
						trunk = { -22, 0, -4 },
						waist = { -34, 0, -4 },
						neck = { 48, 0, 12 },
						shoulderR = { 92, 0, 30 },
						elbowR = 10,
						wristR = { 10, 0, 0 },
						shoulderL = { 84, 0, -26 },
						elbowL = 8,
						wristL = { 0, 0, 0 },
						hipR = { 44, 0, 6 },
						kneeR = 50,
						hipL = { 40, 0, -8 },
						kneeL = 40,
					},
				},
			},
			layers = {
				{ "shoulderR", 1, 12, 1.3 },
				{ "shoulderL", 1, 14, 1.7, phase = 0.4 },
				{ "wristR", 1, 16, 2.3 },
				{ "neck", 3, 10, 1.1, phase = 0.2 },
				{ "hipL", 1, 10, 1.9, phase = 0.6 },
			},
		},
		-- Caught on his claws, his hips down between them, and then he sorts himself out.
		land = {
			part = "named",
			into = 0.07,
			out = 0.25,
			keys = {
				{
					at = 0.07,
					ease = "out",
					pose = {
						hips = { 0, -0.7, 0.3 },
						trunk = { -34, 0, -6 },
						waist = { -34, 0, -6 },
						neck = { 20, 0, 6 },
						reachR = 2,
						handR = { 3.19, 1.65, -4.92 },
						poleR = { 1, 0.9, 0.6 },
						wristR = { -20, 0, 0 },
						reachL = 1,
						handL = { -3.49, 2.74, -4.25 },
						poleL = { -1, 1.1, 0.6 },
						-- (Not stood on yet: legs that are still in the air when the hips are down here.)
						hipR = { 76, 0, 14 },
						kneeR = 118,
						hipL = { 66, 0, -20 },
						kneeL = 112,
					},
				},
				-- The head gets there last.
				{
					at = 0.17,
					ease = "out",
					pose = {
						hips = { 0.05, -1.05, 0.3 },
						waist = { -42, 0, -8 },
						neck = { -4, 0, 24 },
						handR = { 3.09, 1.81, -4.76 },
						handL = { -3.09, 2.61, -4.23 },
					},
				},
				{
					at = 0.34,
					ease = "smooth",
					pose = {
						hips = { 0.05, -0.8, 0.3 },
						neck = { 46, 0, 20 },
						handR = { 3.18, 1.8, -4.83 },
						handL = { -3.28, 2.67, -4.26 },
					},
				},
				-- One claw is lifted home and set down, and then the other. He would drag them otherwise.
				{
					at = 0.46,
					ease = "smooth",
					pose = {
						hips = { 0.16, -0.62, 0.3 },
						trunk = { -26, 2, -5 },
						waist = { -40, 2, -6 },
						handR = { 3.24, 1.85, -4.88 },
						handL = { -2.83, 3.87, -3.54 },
					},
				},
				{
					at = 0.58,
					ease = "smooth",
					pose = {
						hips = { 0.04, -0.44, 0.26 },
						trunk = { -20, 4, 1 },
						waist = { -40, 6, 2 },
						neck = { 36, 0, 0 },
						handR = { 2.65, 3.02, -4.4 },
						handL = { -3.29, 2.86, -2.87 },
					},
				},
				{
					at = 0.75,
					ease = "smooth",
					pose = {
						hips = { -0.06, -0.24, 0.22 },
						trunk = { -14, 4, 3 },
						waist = { -40, 6, 5 },
						neck = { 30, 0, 12 },
						handR = { 2.1, 1.95, -4.33 },
						poleR = { 0.7, 0.2, 1 },
						wristR = { -24, 0, 0 },
						handL = { -3.22, 2.69, -2.4 },
						poleL = { -0.6, 0.3, 1 },
					},
				},
			},
		},

		--[[ The trunk is hit and folds round it. The claws are still where they were; then they are
		     torn off the floor after him, and come down again last. ]]
		shove = {
			fits = true,
			thrown = true,
			part = "named",
			into = 0.1,
			out = 0.25,
			keys = {
				{
					at = 0.1,
					ease = "out",
					pose = {
						hips = { 0, -0.2, 0.4 },
						trunk = { 12, 0, 0 },
						waist = { 6, 0, 0 },
						neck = { -30, 0, 0 },
						reachR = 1.6,
						reachL = 1,
						elbowR = 10,
						elbowL = 10,
					},
				},
				{
					at = 0.21,
					ease = "out",
					pose = {
						hips = { 0, -0.34, 0.55 },
						trunk = { 4, 0, 0 },
						waist = { -22, 0, 0 },
						neck = { 40, 0, 0 },
						reachR = -0.7,
						reachL = 0.2,
						shoulderR = { 90, 0, 40 },
						elbowR = 14,
						wristR = { 40, 0, 0 },
						shoulderL = { 72, 0, -34 },
						elbowL = 10,
						wristL = { 24, 0, 0 },
					},
				},
				{
					at = 0.36,
					ease = "smooth",
					pose = {
						trunk = { -20, 0, 0 },
						waist = { -46, 0, 0 },
						neck = { 14, 0, 0 },
						reachR = 0.4,
						reachL = 1,
						shoulderR = { 70, 0, 40 },
						elbowR = 40,
						wristR = { -50, 0, 0 },
						wristL = { 0, 0, 0 },
					},
				},
				{
					at = 0.62,
					ease = "smooth",
					pose = {
						hips = { -0.06, -0.24, 0.22 },
						trunk = { -14, 4, 3 },
						waist = { -40, 6, 5 },
						neck = { 30, 0, 12 },
						reachR = 0.5,
						shoulderR = { 84, 0, 12 },
						elbowR = 52,
						wristR = { -24, 0, 0 },
					},
				},
			},
		},

		--[[ Something under the wire gives way. It begins in his hips and goes up through him and out
		     along the arms, each joint after the one it hangs from; the claws open last, when his hips
		     have long forgotten it. ]]
		bloom = {
			adds = true,
			keys = {
				{
					at = 0.09,
					ease = "out",
					pose = { hips = { 0.16, -0.22, -0.16 }, trunk = { 10, 0, -10 }, waist = { -8, 0, 4 } },
				},
				{
					at = 0.19,
					ease = "smooth",
					pose = {
						hips = { -0.1, -0.04, 0.1 },
						trunk = { -6, 0, 8 },
						waist = { 30, 10, -14 },
						neck = { -26, 0, 10 },
						shoulderR = { -58, 0, 12 },
						elbowR = 20,
						reachR = -0.8,
						shoulderL = { -10, 0, -10 },
						elbowL = 40,
						reachL = -0.4,
					},
				},
				{
					at = 0.3,
					ease = "smooth",
					pose = {
						hips = { 0.03, 0.02, 0 },
						trunk = { 4, 0, -4 },
						waist = { 14, -8, 12 },
						neck = { 34, 0, -34 },
						reachR = -2,
						shoulderR = { -48, 0, 66 },
						elbowR = 54,
						wristR = { -40, 0, 0 },
						reachL = -1,
						shoulderL = { 6, 0, -58 },
						elbowL = 70,
						wristL = { -30, 0, 0 },
					},
				},
				{
					at = 0.42,
					ease = "smooth",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 18, 4, -4 },
						neck = { 4, 0, 16 },
						shoulderR = { -42, 0, 80 },
						elbowR = -46,
						wristR = { 40, 0, 0 },
						shoulderL = { 14, 0, -66 },
						elbowL = -20,
						wristL = { 30, 0, 0 },
					},
				},
				{
					at = 0.52,
					ease = "out",
					pose = {
						waist = { 12, 0, 2 },
						neck = { 10, 0, -6 },
						shoulderR = { -46, 0, 68 },
						elbowR = -38,
						wristR = { 74, 0, 0 },
						shoulderL = { 6, 0, -62 },
						elbowL = -10,
						wristL = { 60, 0, 0 },
					},
				},
				{
					at = 0.72,
					ease = "smooth",
					pose = {
						waist = { 4, 0, 0 },
						neck = { 2, 0, 0 },
						shoulderR = { -38, 0, 26 },
						elbowR = -20,
						wristR = { 10, 0, 0 },
						reachR = -0.8,
						shoulderL = { 0, 0, -20 },
						elbowL = 6,
						wristL = { 10, 0, 0 },
						reachL = -0.5,
					},
				},
				{
					at = 1.05,
					ease = "smooth",
					pose = {
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderR = { 0, 0, 0 },
						elbowR = 0,
						wristR = { 0, 0, 0 },
						reachR = 0,
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
						wristL = { 0, 0, 0 },
						reachL = 0,
					},
				},
			},
		},

		--[[ He unfolds. First smaller than he was, then all of him, one joint after the other: hips,
		     back, elbows, head. A person would throw his arms out like a cross. He lifts his elbows
		     over his head and lets the claws hang down round you from there, like a spider that rears,
		     and a ceiling of twelve studs is room enough for that. It shakes him while the voice
		     lasts, he leans further and further out, and then he drops onto his claws. ]]
		roar = {
			adds = true,
			keys = {
				-- Smaller first, and lower.
				{
					at = 0.2,
					ease = "smooth",
					pose = {
						hips = { 0, -0.3, 0.1 },
						trunk = { -8, 0, 0 },
						waist = { -14, 0, 0 },
						neck = { -30, 0, -8 },
						handL = { 0.19, 0.06, -0.15 },
						handR = { -0.06, 0.3, 0.17 },
					},
				},
				-- Hips, then back; the elbows come up and the claws still hang from them.
				{
					at = 0.4,
					ease = "smooth",
					pose = {
						hips = { 0.02, 0.1, -0.16 },
						trunk = { 14, 0, -3 },
						waist = { 24, 0, -4 },
						neck = { -26, 0, -16 },
						reachR = -2,
						shoulderR = { -64, 0, 72 },
						elbowR = 50,
						wristR = { -20, 0, 0 },
						reachL = -1,
						shoulderL = { -20, 0, -56 },
						elbowL = 50,
						wristL = { -20, 0, 0 },
					},
				},
				-- All of him, the head last and furthest.
				{
					at = 0.58,
					ease = "out",
					pose = {
						hips = { 0.02, 0.2, -0.3 },
						trunk = { 22, 0, -3 },
						waist = { 46, -4, -5 },
						neck = { 16, 0, -20 },
						shoulderR = { -136, 0, 120 },
						elbowR = 6,
						wristR = { 30, 0, 0 },
						shoulderL = { -92, 0, -106 },
						elbowL = 24,
						wristL = { 6, 0, 0 },
					},
				},
				-- And while the voice lasts it shakes him, and what was thrown back leans out over you.
				{
					at = 0.649,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.19, -0.32 },
						trunk = { 21.11, 0, -3 },
						waist = { 46.85, -8, -5 },
						neck = { 18.87, 5, -10.62 },
						shoulderR = { -139.49, 0, 124.36 },
						elbowR = 18.1667,
						wristR = { 40.78, 0, 0 },
						shoulderL = { -85.84, 0, -102.08 },
						elbowL = 15.95,
						wristL = { -3.11, 0, 0 },
					},
				},
				{
					at = 0.718,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.18, -0.34 },
						trunk = { 20.22, 0, -3 },
						waist = { 41.1, 0, -5 },
						neck = { 10.89, -5, -25.38 },
						shoulderR = { -129.18, 0, 116.3 },
						elbowR = -4.16667,
						wristR = { 12.56, 0, 0 },
						shoulderL = { -93.49, 0, -110.58 },
						elbowL = 32.05,
						wristL = { 17.78, 0, 0 },
					},
				},
				{
					at = 0.787,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.17, -0.37 },
						trunk = { 19.33, 0, -3 },
						waist = { 41.62, -8, -5 },
						neck = { 16, 5, -7.95 },
						shoulderR = { -137.27, 0, 124.81 },
						elbowR = 19.5,
						wristR = { 36.33, 0, 0 },
						shoulderL = { -82.73, 0, -102.53 },
						elbowL = 15.95,
						wristL = { -1.33, 0, 0 },
					},
				},
				{
					at = 0.856,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.16, -0.39 },
						trunk = { 18.44, 0, -3 },
						waist = { 34.12, 0, -5 },
						neck = { 7.06, -5, -20.62 },
						shoulderR = { -128.16, 0, 117.83 },
						elbowR = 0.166667,
						wristR = { 8.11, 0, 0 },
						shoulderL = { -89.18, 0, -109.95 },
						elbowL = 29.95,
						wristL = { 19.56, 0, 0 },
					},
				},
				{
					at = 0.924,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.14, -0.41 },
						trunk = { 17.56, 0, -3 },
						waist = { 33.07, -8, -5 },
						neck = { 11.3, 5, -7.38 },
						shoulderR = { -133.84, 0, 124.17 },
						elbowR = 17.8333,
						wristR = { 31.89, 0, 0 },
						shoulderL = { -80.82, 0, -104.05 },
						elbowL = 18.05,
						wristL = { 0.44, 0, 0 },
					},
				},
				{
					at = 0.993,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.13, -0.43 },
						trunk = { 16.67, 0, -3 },
						waist = { 24.12, 0, -5 },
						neck = { 1.56, -5, -17.95 },
						shoulderR = { -125.93, 0, 118.27 },
						elbowR = 1.5,
						wristR = { 3.67, 0, 0 },
						shoulderL = { -86.07, 0, -110.39 },
						elbowL = 29.95,
						wristL = { 21.33, 0, 0 },
					},
				},
				{
					at = 1.062,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.12, -0.46 },
						trunk = { 15.78, 0, -3 },
						waist = { 21.71, -8, -5 },
						neck = { 5.05, 5, -4.72 },
						shoulderR = { -131.62, 0, 124.62 },
						elbowR = 19.1667,
						wristR = { 27.44, 0, 0 },
						shoulderL = { -77.71, 0, -104.5 },
						elbowL = 18.05,
						wristL = { 2.22, 0, 0 },
					},
				},
				{
					at = 1.131,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.11, -0.48 },
						trunk = { 14.89, 0, -3 },
						waist = { 11.46, 0, -5 },
						neck = { -5.41, -5, -15.28 },
						shoulderR = { -123.71, 0, 118.72 },
						elbowR = 2.83333,
						wristR = { -0.78, 0, 0 },
						shoulderL = { -82.96, 0, -110.84 },
						elbowL = 29.95,
						wristL = { 23.11, 0, 0 },
					},
				},
				{
					at = 1.2,
					ease = "linear",
					pose = {
						hips = { 0.02, 0.1, -0.5 },
						trunk = { 14, 0, -3 },
						waist = { 7.8, -8, -5 },
						neck = { -2.6, 5, -2.05 },
						shoulderR = { -129.4, 0, 125.06 },
						elbowR = 20.5,
						wristR = { 23, 0, 0 },
						shoulderL = { -74.6, 0, -104.94 },
						elbowL = 18.05,
						wristL = { 4, 0, 0 },
					},
				},
				-- Then nothing holds him up any more: he comes down on his claws and they hit the floor.
				{
					at = 1.3,
					ease = "smooth",
					pose = {
						hips = { 0.02, 0, -0.36 },
						trunk = { 8, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 4, 0, 0 },
						shoulderR = { -40, 0, 72 },
						elbowR = -6,
						wristR = { -10, 0, 0 },
						reachR = -1.2,
						shoulderL = { 18, 0, -52 },
						elbowL = 20,
						wristL = { 20, 0, 0 },
						reachL = -0.8,
					},
				},
				{
					at = 1.42,
					ease = "into",
					pose = {
						hips = { 0, -0.34, 0 },
						trunk = { -6, 0, 0 },
						waist = { -12, 0, 0 },
						handL = { 0.17, 0.07, -0.17 },
						handR = { -0.05, 0.31, 0.13 },
						neck = { 6, 0, 14 },
						shoulderR = { 0, 0, 12 },
						elbowR = -20,
						wristR = { 0, 0, 0 },
						reachR = 0.8,
						shoulderL = { 20, 0, -10 },
						elbowL = 6,
						wristL = { 0, 0, 0 },
						reachL = 0,
					},
				},
				{
					at = 1.52,
					ease = "out",
					pose = {
						hips = { 0, -0.4, 0.04 },
						trunk = { -7, 0, 0 },
						waist = { -14, 0, 0 },
						handL = { 0.24, 0.08, -0.21 },
						handR = { -0.08, 0.29, 0.16 },
						neck = { -18, 0, 20 },
					},
				},
				{
					at = 1.85,
					ease = "smooth",
					pose = {
						hips = { 0, 0, 0 },
						trunk = { 0, 0, 0 },
						waist = { 0, 0, 0 },
						neck = { 0, 0, 0 },
						shoulderR = { 0, 0, 0 },
						elbowR = 0,
						reachR = 0,
						handR = { 0, 0, 0 },
						shoulderL = { 0, 0, 0 },
						elbowL = 0,
						handL = { 0, 0, 0 },
					},
				},
			},
		},
	},
}

return BacteriaMonsterWire
