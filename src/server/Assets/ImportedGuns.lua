--!strict
--[[
	ImportedGuns — the guns modeled in Blender, as numbers.

	models/pack.py writes this file out of the gun.json beside each gun's source and the .glb it
	packs. Do not write in it by hand. Assets/ImportedModels says what the fields are.
]]

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

local GUNS: { [string]: any } = {
	M1911A1 = {
		file = "Guns-1.glb",
		meshes = {
			M1911A1_Body = V(-0.015, -0.0525, -0.2476),
			M1911A1_Barrel = V(0, 0.385, -0.649),
			M1911A1_Slide = V(0, 0.342, -0.4567),
			M1911A1_Sight = V(0, 0.4234, -0.4221),
			M1911A1_Hammer = V(0, 0.3573, 0.1605),
			M1911A1_Trigger = V(0, 0.171, -0.2645),
			M1911A1_Mag = V(0, -0.0437, -0.0107),
			M1911A1_Grip = V(0, -0.09, 0.0424),
			M1911A1_Charm = V(0, -0.5494, 0.252),
		},
		moves = {
			M1911A1_Slide = { "Slide", V(0, 0.385, 0.142), V(0, 0, 1), 0.31 },
			M1911A1_Hammer = { "Hammer", V(0, 0.311, 0.0907), V(1, 0, 0), 54 },
			M1911A1_Mag = { "Mag", V(0, -0.385, 0.0941), V(0, -0.9483, 0.3173), 0.78 },
			M1911A1_Charm = { "Charm", V(0, -0.4265, 0.252), V(1, 0, 0), -35 },
		},
		rides = {
			M1911A1_Sight = "Slide",
		},
		lights = {
			{ V(-0.1175, 0.348, 0.1745), V(-1, 0, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(0.1175, 0.348, 0.1745), V(1, 0, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(-0.1086, 0.393, 0.1745), V(-0.9239, 0.3827, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(0.1086, 0.393, 0.1745), V(0.9239, 0.3827, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(-0.0831, 0.4311, 0.1745), V(-0.7071, 0.7071, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(0.045, 0.4566, 0.1745), V(0.3827, 0.9239, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(-0.045, 0.4566, 0.1745), V(-0.3827, 0.9239, 0), 0.051, 0.0268, "amber", "Slide" },
			{ V(0.0831, 0.4311, 0.1745), V(0.7071, 0.7071, 0), 0.051, 0.0268, "amber", "Slide" },
		},
		always = {
			{ V(0, 0.5005, -0.9358), V(1, 0, 0), 0.028, 0.028, "amber", "Slide" },
		},
		bulk = {
			M1911A1_Body = true,
			M1911A1_Slide = true,
			M1911A1_Sight = true,
			M1911A1_Mag = true,
			M1911A1_Grip = true,
		},
		handle = { V(0.3, 0.3, 0.3), V(0, -0.0525, -0.2476) },
		muzzle = V(0, 0.385, -1.066),
		sight = V(0, 0.5005, 0.168),
		support = V(0, -0.06, -0.15),
	},
	UMP45 = {
		file = "Guns-1.glb",
		meshes = {
			UMP45_Body = V(0.022, 0.0937, -0.7504),
			UMP45_Barrel = V(0, 0.475, -1.5975),
			UMP45_Stock = V(0.2047, 0.2898, -0.364),
			UMP45_Sight = V(0, 0.7518, -0.7897),
			UMP45_Mag = V(0, -0.3, -0.8067),
			UMP45_Bolt = V(0.001, 0.5215, -0.671),
			UMP45_Charge = V(-0.1724, 0.5365, -1.6133),
			UMP45_Trigger = V(0, 0.1076, -0.3538),
			UMP45_Charm = V(-0.1645, 0.393, 0.205),
		},
		moves = {
			UMP45_Mag = { "Mag", V(0, 0.368, -0.741), V(0, -0.9962, -0.0872), 0.62 },
			UMP45_Bolt = { "Bolt", V(0, 0.475, -0.922), V(0, 0, 1), 0.34 },
			UMP45_Charge = { "Charge", V(-0.138, 0.494, -1.605), V(0, 0, 1), 0.415 },
			UMP45_Trigger = { "Trigger", V(0, 0.196, -0.352), V(1, 0, 0), -13 },
			UMP45_Charm = { "Charm", V(-0.15, 0.525, 0.205), V(1, 0, 0), 24 },
		},
		lights = {
			{ V(0, 0.2806, 0.3941), V(1, 0, 0), 0.042, 0.042, "amber" },
			{ V(0, 0.3503, 0.3941), V(1, 0, 0), 0.042, 0.042, "amber" },
			{ V(0, 0.4203, 0.3941), V(1, 0, 0), 0.042, 0.042, "amber" },
			{ V(0, 0.4912, 0.3941), V(1, 0, 0), 0.042, 0.042, "amber" },
			{ V(0, 0.566, 0.3941), V(1, 0, 0), 0.042, 0.042, "red" },
		},
		bulk = { UMP45_Body = true, UMP45_Stock = true, UMP45_Sight = true, UMP45_Mag = true },
		handle = { V(0.3, 0.3, 0.3), V(0, 0.0937, -0.7504) },
		muzzle = V(0, 0.475, -2.275),
		sight = V(0, 0.792, 0.15),
		support = V(0, 0.14, -1.4),
	},
}

return table.freeze(GUNS)
