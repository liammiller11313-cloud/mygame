--[[
	avatar — a character as Roblox makes one: an R15 body of the usual size, its joints, attachments and hat.
]]

return function(core: any)
	local T, I = core.T, core.I
	local create = vector.create
	local CF = T.CFrame

	-- name, size, the part it hangs on, the joint's name, where the joint is on that part and on this one
	local BODY = {
		{ "LowerTorso", create(2, 0.4, 1), "HumanoidRootPart", "Root", create(0, -1, 0), create(0, -0.2, 0) },
		{ "UpperTorso", create(2, 1.6, 1), "LowerTorso", "Waist", create(0, 0.2, 0), create(0, -0.8, 0) },
		{ "Head", create(1.2, 1.2, 1.2), "UpperTorso", "Neck", create(0, 0.8, 0), create(0, -0.5, 0) },
		{
			"LeftUpperArm",
			create(1, 1.17, 1),
			"UpperTorso",
			"LeftShoulder",
			create(-1, 0.56, 0),
			create(0.5, 0.39, 0),
		},
		{
			"LeftLowerArm",
			create(1, 1.05, 1),
			"LeftUpperArm",
			"LeftElbow",
			create(0, -0.33, 0),
			create(0, 0.26, 0),
		},
		{
			"LeftHand",
			create(1, 0.3, 1),
			"LeftLowerArm",
			"LeftWrist",
			create(0, -0.5, 0),
			create(0, 0.13, 0),
		},
		{
			"RightUpperArm",
			create(1, 1.17, 1),
			"UpperTorso",
			"RightShoulder",
			create(1, 0.56, 0),
			create(-0.5, 0.39, 0),
		},
		{
			"RightLowerArm",
			create(1, 1.05, 1),
			"RightUpperArm",
			"RightElbow",
			create(0, -0.33, 0),
			create(0, 0.26, 0),
		},
		{
			"RightHand",
			create(1, 0.3, 1),
			"RightLowerArm",
			"RightWrist",
			create(0, -0.5, 0),
			create(0, 0.13, 0),
		},
		{
			"LeftUpperLeg",
			create(1, 1.22, 1),
			"LowerTorso",
			"LeftHip",
			create(-0.5, -0.2, 0),
			create(0, 0.42, 0),
		},
		{
			"LeftLowerLeg",
			create(1, 1.19, 1),
			"LeftUpperLeg",
			"LeftKnee",
			create(0, -0.4, 0),
			create(0, 0.38, 0),
		},
		{
			"LeftFoot",
			create(1, 0.3, 1),
			"LeftLowerLeg",
			"LeftAnkle",
			create(0, -0.55, 0),
			create(0, 0.1, 0),
		},
		{
			"RightUpperLeg",
			create(1, 1.22, 1),
			"LowerTorso",
			"RightHip",
			create(0.5, -0.2, 0),
			create(0, 0.42, 0),
		},
		{
			"RightLowerLeg",
			create(1, 1.19, 1),
			"RightUpperLeg",
			"RightKnee",
			create(0, -0.4, 0),
			create(0, 0.38, 0),
		},
		{
			"RightFoot",
			create(1, 0.3, 1),
			"RightLowerLeg",
			"RightAnkle",
			create(0, -0.55, 0),
			create(0, 0.1, 0),
		},
	}
	local EXTRA = {
		Head = {
			HatAttachment = create(0, 0.6, 0),
			HairAttachment = create(0, 0.6, 0),
			FaceFrontAttachment = create(0, 0, -0.6),
			FaceCenterAttachment = create(0, 0, 0),
		},
		UpperTorso = {
			NeckAttachment = create(0, 0.8, 0),
			BodyFrontAttachment = create(0, -0.2, -0.5),
			BodyBackAttachment = create(0, -0.2, 0.5),
			LeftCollarAttachment = create(-1, 0.8, 0),
			RightCollarAttachment = create(1, 0.8, 0),
		},
		LowerTorso = {
			WaistFrontAttachment = create(0, -0.2, -0.5),
			WaistBackAttachment = create(0, -0.2, 0.5),
			WaistCenterAttachment = create(0, -0.2, 0),
		},
		LeftHand = { LeftGripAttachment = create(0, -0.15, 0) },
		RightHand = { RightGripAttachment = create(0, -0.15, 0) },
		LeftUpperArm = { LeftShoulderAttachment = create(0, 0.58, 0) },
		RightUpperArm = { RightShoulderAttachment = create(0, 0.58, 0) },
		LeftFoot = { LeftFootAttachment = create(0, -0.15, 0) },
		RightFoot = { RightFootAttachment = create(0, -0.15, 0) },
		HumanoidRootPart = {},
	}

	local function attach(part: any, name: string, at: vector)
		local a = I.make("Attachment", nil, name)
		a.CFrame = CF.new(at)
		I.setParent(a, part)
	end

	--[[ A body named `name` with its root at `at`; not parented to anything. ]]
	return function(name: string, at: any, description: any?): any
		local model = I.make("Model", nil, name)
		local root = I.make("Part", nil, "HumanoidRootPart")
		root.Size = create(2, 2, 1)
		root.Transparency = 1
		root.CanCollide = false
		root.CFrame = at
		I.setParent(root, model)
		attach(root, "RootRigAttachment", create(0, -1, 0))
		local parts = { HumanoidRootPart = root }
		for _, row in BODY do
			local part = I.make("MeshPart", nil, row[1])
			part.Size = row[2]
			part.CanCollide = row[1] == "UpperTorso" or row[1] == "LowerTorso" or row[1] == "Head"
			part.Massless = false
			local on = parts[row[3]]
			part.CFrame = on.CFrame * CF.new(row[5]) * CF.new(-row[6])
			part.Color = T.Color3.fromRGB(234, 184, 146)
			parts[row[1]] = part
			I.setParent(part, model)
			local rig = row[4] .. "RigAttachment"
			attach(part, rig, row[6])
			if row[3] ~= "HumanoidRootPart" then
				attach(on, rig, row[5])
			end
			local joint = I.make("Motor6D", nil, row[4])
			joint.C0, joint.C1 = CF.new(row[5]), CF.new(row[6])
			joint.Part0, joint.Part1 = on, part
			I.setParent(joint, part)
		end
		for partName, list in EXTRA do
			for attachment, place in list do
				attach(parts[partName], attachment, place)
			end
		end
		root.CanCollide = true

		local humanoid = I.make("Humanoid", nil, "Humanoid")
		humanoid.RigType = "R15"
		humanoid.HipHeight = 2
		I.setParent(humanoid, model)
		I.make("Animator", humanoid, "Animator")
		local worn = if description then description:Clone() else I.make("HumanoidDescription")
		worn.Name = "HumanoidDescription"
		I.setParent(worn, humanoid)

		local colors = I.make("BodyColors", nil, "Body Colors")
		I.setParent(colors, model)
		local face = I.make("Decal", nil, "face")
		face.Texture = "rbxasset://textures/face.png"
		I.setParent(face, parts.Head)
		local shirt = I.make("Shirt", nil, "Shirt")
		I.setParent(shirt, model)
		local pants = I.make("Pants", nil, "Pants")
		I.setParent(pants, model)

		local hat = I.make("Accessory", nil, "Cap")
		local handle = I.make("Part", nil, "Handle")
		handle.Size = create(1.3, 0.6, 1.3)
		handle.CanCollide = false
		handle.Massless = true
		handle.CFrame = parts.Head.CFrame * CF.new(0, 0.7, 0)
		I.setParent(handle, hat)
		attach(handle, "HatAttachment", create(0, -0.1, 0))
		local weld = I.make("Weld", nil, "AccessoryWeld")
		weld.C0, weld.C1 = CF.new(0, -0.1, 0), CF.new(0, 0.6, 0)
		weld.Part0, weld.Part1 = handle, parts.Head
		I.setParent(weld, handle)
		I.setParent(hat, model)

		model.PrimaryPart = parts.Head
		return model
	end
end
