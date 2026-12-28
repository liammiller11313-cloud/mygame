--[[
	tear_motion — the haul at the boards (Effects/InfectedMotion.tear) on a body of six parts and on one of fifteen:
	the hands reach the wood, the body hangs back from it, the head stays inside its hit volume, and afterwards every
	joint is what it was. With lines=1 it prints a line for each frame, from which a picture can be made.
]]
local IM = require(moduleAt("client/Effects/InfectedMotion"))
local C, V3 = CFrame, Vector3
local rad = math.rad
local R6 = {
	{ "Torso", V3.new(2, 2, 1), "Root", C.new(), C.new() },
	{ "Head", V3.new(1.2, 1.2, 1.2), "Torso", C.new(0, 1, 0), C.new(0, -0.5, 0) },
	{
		"Right Arm",
		V3.new(1, 2, 1),
		"Torso",
		C.new(1, 0.5, 0) * C.Angles(0, rad(90), 0),
		C.new(-0.5, 0.5, 0) * C.Angles(0, rad(90), 0),
	},
	{
		"Left Arm",
		V3.new(1, 2, 1),
		"Torso",
		C.new(-1, 0.5, 0) * C.Angles(0, rad(-90), 0),
		C.new(0.5, 0.5, 0) * C.Angles(0, rad(-90), 0),
	},
	{
		"Right Leg",
		V3.new(1, 2, 1),
		"Torso",
		C.new(1, -1, 0) * C.Angles(0, rad(90), 0),
		C.new(0.5, 1, 0) * C.Angles(0, rad(90), 0),
	},
	{
		"Left Leg",
		V3.new(1, 2, 1),
		"Torso",
		C.new(-1, -1, 0) * C.Angles(0, rad(-90), 0),
		C.new(-0.5, 1, 0) * C.Angles(0, rad(-90), 0),
	},
}
local R15 = {
	{ "LowerTorso", V3.new(2, 0.4, 1), "Root", C.new(0, -1, 0), C.new(0, -0.2, 0) },
	{ "UpperTorso", V3.new(2, 1.6, 1), "LowerTorso", C.new(0, 0.2, 0), C.new(0, -0.8, 0) },
	{ "Head", V3.new(1.2, 1.2, 1.2), "UpperTorso", C.new(0, 0.8, 0), C.new(0, -0.5, 0) },
}
for _, s in { { "Left", -1 }, { "Right", 1 } } do
	local n, d = s[1], s[2]
	table.insert(
		R15,
		{ n .. "UpperArm", V3.new(1, 1.17, 1), "UpperTorso", C.new(d, 0.56, 0), C.new(-0.5 * d, 0.39, 0) }
	)
	table.insert(
		R15,
		{ n .. "LowerArm", V3.new(1, 1.05, 1), n .. "UpperArm", C.new(0, -0.33, 0), C.new(0, 0.26, 0) }
	)
	table.insert(
		R15,
		{ n .. "Hand", V3.new(1, 0.3, 1), n .. "LowerArm", C.new(0, -0.5, 0), C.new(0, 0.13, 0) }
	)
	table.insert(
		R15,
		{ n .. "UpperLeg", V3.new(1, 1.22, 1), "LowerTorso", C.new(0.5 * d, -0.2, 0), C.new(0, 0.42, 0) }
	)
	table.insert(
		R15,
		{ n .. "LowerLeg", V3.new(1, 1.19, 1), n .. "UpperLeg", C.new(0, -0.4, 0), C.new(0, 0.46, 0) }
	)
	table.insert(
		R15,
		{ n .. "Foot", V3.new(1, 0.3, 1), n .. "LowerLeg", C.new(0, -0.55, 0), C.new(0, 0.1, 0) }
	)
end
for name, rig in { R6 = R6, R15 = R15 } do
	local motors, order = {}, {}
	for _, e in rig do
		local m = newInstance("Motor6D")
		m.C0, m.C1 = e[4], e[5]
		m.Parent = workspace
		motors[e[1]] = m
	end
	local motion = IM.attach(motors, 3, 1, false)
	local root = C.new(0, 3, 0)
	local dt = 1 / 60
	local next_, count, t = 0, 0, 0
	local headMost, reach, back, high = 0, 0, 0, -10
	for f = 0, 270 do
		if t >= next_ - 1e-6 and count < 3 then
			count += 1
			next_ += 1.12
			IM.tear(motion, count)
		end
		IM.step(motion, dt, root, V3.zero, V3.zero, true, false)
		t += dt
		local at = { Root = root }
		local line = {}
		for _, e in rig do
			local m = motors[e[1]]
			at[e[1]] = at[e[3]] * m.C0 * m.C1:Inverse()
			local c = at[e[1]]
			table.insert(
				line,
				string.format(
					"%s:%s:%s",
					e[1],
					table.concat({ c:GetComponents() }, ","),
					table.concat({ e[2].X, e[2].Y, e[2].Z }, ",")
				)
			)
		end
		local head = at.Head.Position - V3.new(0, 4.5, 0)
		headMost = math.max(headMost, head.Magnitude)
		local hand = (at.RightHand or at["Right Arm"] * C.new(0, -1, 0)).Position
		reach = math.max(reach, -hand.Z)
		back = math.max(back, at[if at.UpperTorso then "UpperTorso" else "Torso"].LookVector.Y)
		high = math.max(high, hand.Y)
		if CFG.extra.lines then
			print(string.format("LOOK|%s|%.3f|%s", name, t, table.concat(line, ";")))
		end
	end
	local left = 0
	for _, e in rig do
		if not motors[e[1]].C0:FuzzyEq(e[4], 1e-3) then
			left += 1
		end
	end
	expect(headMost < 0.6, "%s: the head leaves its place by %.2f", name, headMost)
	expect(reach > 1.4, "%s: the hands reach %.2f studs ahead", name, reach)
	expect(back > 0.15, "%s: it leans back by %.2f", name, back)
	expect(high > 4, "%s: the hands fly up to %.2f", name, high)
	expect(left == 0 and not IM.isBusy(motion), "%s: %d joints are not what they were", name, left)
	-- One that is let go in the middle of it (a shove, a stagger) is quiet again as well.
	IM.tear(motion, 1)
	for _ = 1, 15 do
		IM.step(motion, dt, root, V3.zero, V3.zero, true, false)
	end
	expect(IM.isBusy(motion), "%s: it does not haul", name)
end
