--[[
	fix_near_back — how a special goes back (Config/InfectedPoses, `back`): a Charger, a Hunter, a Jockey and a Tongue
	of fifteen parts and one of six walk backwards at the speed they do it with, and to a side, with their faces to whoever they look
	at. A foot that is on the ground has to stay where it is there, or the body slides. lines=1 prints a line for each
	frame, from which a picture can be made.
]]
local InfectedPose = require(moduleAt("shared/Util/InfectedPose"))
local InfectedPoses = require(moduleAt("shared/Config/InfectedPoses"))
local InfectedConfig = require(moduleAt("shared/Config/InfectedConfig"))
local C, V3 = CFrame, Vector3
local R15 = {
	{ "LowerTorso", V3.new(2, 0.4, 1), "HumanoidRootPart", C.new(0, -1, 0), C.new(0, -0.2, 0), "Root" },
	{ "UpperTorso", V3.new(2, 1.6, 1), "LowerTorso", C.new(0, 0.2, 0), C.new(0, -0.8, 0), "Waist" },
	{ "Head", V3.new(1.2, 1.2, 1.2), "UpperTorso", C.new(0, 0.8, 0), C.new(0, -0.5, 0), "Neck" },
}
for _, s in { { "Left", -1 }, { "Right", 1 } } do
	local n, d = s[1], s[2]
	local function add(name, size, to, c0, c1, joint)
		table.insert(R15, { n .. name, size, to, c0, c1, n .. joint })
	end
	add("UpperArm", V3.new(1, 1.17, 1), "UpperTorso", C.new(d, 0.56, 0), C.new(-0.5 * d, 0.39, 0), "Shoulder")
	add("LowerArm", V3.new(1, 1.05, 1), n .. "UpperArm", C.new(0, -0.33, 0), C.new(0, 0.26, 0), "Elbow")
	add("Hand", V3.new(1, 0.3, 1), n .. "LowerArm", C.new(0, -0.5, 0), C.new(0, 0.13, 0), "Wrist")
	add("UpperLeg", V3.new(1, 1.22, 1), "LowerTorso", C.new(0.5 * d, -0.2, 0), C.new(0, 0.42, 0), "Hip")
	add("LowerLeg", V3.new(1, 1.19, 1), n .. "UpperLeg", C.new(0, -0.4, 0), C.new(0, 0.46, 0), "Knee")
	add("Foot", V3.new(1, 0.3, 1), n .. "LowerLeg", C.new(0, -0.55, 0), C.new(0, 0.1, 0), "Ankle")
end

local R6 = {
	{ "Torso", V3.new(2, 2, 1), "HumanoidRootPart", C.new(), C.new(), "RootJoint" },
	{ "Head", V3.new(1.2, 1.2, 1.2), "Torso", C.new(0, 1, 0), C.new(0, -0.5, 0), "Neck" },
}
for _, s in { { "Left", -1 }, { "Right", 1 } } do
	local n, d = s[1], s[2]
	local turn = C.Angles(0, math.rad(90 * d), 0)
	table.insert(R6, {
		n .. " Arm",
		V3.new(1, 2, 1),
		"Torso",
		C.new(d, 0.5, 0) * turn,
		C.new(-0.5 * d, 0.5, 0) * turn,
		n .. " Shoulder",
	})
	table.insert(R6, {
		n .. " Leg",
		V3.new(1, 2, 1),
		"Torso",
		C.new(d, -1, 0) * turn,
		C.new(0.5 * d, 1, 0) * turn,
		n .. " Hip",
	})
end

local function bodyOf(name, rig, r6)
	local model = newInstance("Model")
	model.Name = name
	local parts = {}
	local function part(called, size)
		local p = newInstance("Part")
		p.Name, p.Size, p.Parent = called, size, model
		parts[called] = p
		return p
	end
	part("HumanoidRootPart", V3.new(2, 2, 1))
	model.PrimaryPart = parts.HumanoidRootPart
	for _, e in rig do
		part(e[1], e[2])
	end
	for _, e in rig do
		local m = newInstance("Motor6D")
		m.Name, m.C0, m.C1, m.Part0, m.Part1 = e[6], e[4], e[5], parts[e[3]], parts[e[1]]
		m.Parent = parts[e[1]]
	end
	local humanoid = newInstance("Humanoid")
	humanoid.RigType = if r6 then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15
	humanoid.HipHeight = if r6 then 0 else 2
	humanoid.Parent = model
	model.Parent = workspace
	return model
end

for _, kind in { "Charger", "Hunter", "Jockey", "Tongue" } do
	local file = InfectedPoses.get(kind)
	expect(file ~= nil, "%s has poses", kind)
	local acts = file and (file.R15 or {}).acts
	expect(acts and acts.back ~= nil, "%s knows how to go back", kind)
	local speed = InfectedConfig.Definitions[kind].walkSpeed
	-- 0 is straight back, and 50 degrees round from it is as far as a wall mostly makes it go.
	for _, try in { { 0 }, { 50 }, { 0, true } } do
		local degrees, r6 = try[1], try[2] == true
		local rig = if r6 then R6 else R15
		local body, why = InfectedPose.bind(bodyOf(kind .. degrees .. tostring(r6), rig, r6), file, 2)
		expect(body ~= nil, "%s: %s", kind, tostring(why))
		if not body then
			continue
		end
		local dt = 1 / 60
		local way = C.Angles(0, math.rad(degrees), 0) * V3.zAxis
		local text = InfectedPose.write(if CFG.extra.old then "nothing" else "back", 0, nil)
		local was, slides, counted, worst, low = {}, 0, 0, 0, math.huge
		local at = V3.new(0, 3, 0)
		for f = 0, 150 do
			local t = f * dt
			at += way * speed * dt
			local root = C.new(at) -- it looks along -Z the whole time
			InfectedPose.step(body, t, dt, root, text, nil, false)
			InfectedPose.solve(body)
			local where, line = {}, {}
			for _, e in rig do
				where[e[1]] = root * InfectedPose.partAt(body, e[1])
				local c = where[e[1]]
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
			for _, side in { "Left", "Right" } do
				local sole = if r6
					then where[side .. " Leg"] * C.new(0, -1, 0)
					else where[side .. "Foot"] * C.new(0, -0.15, 0)
				low = math.min(low, sole.Position.Y)
				local before = was[side]
				-- Both times on the ground: how fast it goes over it.
				if f > 40 and before and sole.Position.Y < 0.12 and before.Y < 0.12 then
					local gone = sole.Position - before
					local rate = V3.new(gone.X, 0, gone.Z).Magnitude / dt
					slides += rate
					counted += 1
					worst = math.max(worst, rate)
				end
				was[side] = sole.Position
			end
			if CFG.extra.lines then
				print(
					string.format(
						"LOOK|%s%s|%d|%.3f|%s",
						kind,
						if r6 then " R6" else "",
						degrees,
						t,
						table.concat(line, ";")
					)
				)
			end
		end
		local mean = slides / math.max(counted, 1)
		print(
			string.format(
				"%s%s %d: %d frames on the ground, a foot slides %.1f studs a second of %d (at worst %.1f), lowest %.2f",
				kind,
				if r6 then " of six parts" else "",
				degrees,
				counted,
				mean,
				speed,
				worst,
				low
			)
		)
		expect(counted > 20, "%s: its feet are on the ground (%d)", kind, counted)
		-- (A leg of one part has no knee and slides forward as well; there it is only drawn.)
		expect(
			r6 or mean < speed * 0.3,
			"%s, %d degrees: its feet slide %.1f studs a second",
			kind,
			degrees,
			mean
		)
	end
end
