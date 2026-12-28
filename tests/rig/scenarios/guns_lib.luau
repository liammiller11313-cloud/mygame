--[[
	guns_lib — the import of the five new guns, made up for a test: a box for every mesh, by the name and in the place
	the game's own table (Assets/ImportedGuns) has for it, with a picture on each. For the scenarios and the scenes
	beside it; it is no test itself. A scenario takes it with

	    local lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/guns_lib.luau"), "=guns_lib")()(S)
	    before = function(S) lib.on = true end

	and every server that starts while `lib.on` is true has the file. `lib.only`, `lib.without` and `lib.picture` make
	it a worse one.
]]

-- How large each of them is in models/Guns-6.glb: right, up and along the barrel.
local SIZES = {
	MAC10 = {
		Body = { 0.333, 1.1, 1.415 },
		Barrel = { 0.189, 0.192, 0.891 },
		Bolt = { 0.246, 0.344, 0.735 },
		Mag = { 0.18, 1.38, 0.25 },
		Trigger = { 0.056, 0.198, 0.081 },
		Stock = { 0.266, 0.269, 1.044 },
		Strap = { 0.162, 0.419, 0.174 },
	},
	P90 = {
		Body = { 0.4, 0.996, 2.727 },
		Barrel = { 0.132, 0.132, 0.348 },
		Mag = { 0.291, 0.228, 1.676 },
		Bolt = { 0.456, 0.136, 1.168 },
		Trigger = { 0.092, 0.387, 0.129 },
		Sight = { 0.355, 0.5, 0.614 },
	},
	DesertEagle = {
		Body = { 0.23, 0.471, 1.662 },
		Barrel = { 0.204, 0.329, 0.978 },
		Slide = { 0.251, 0.286, 1.518 },
		SightRear = { 0.141, 0.051, 0.114 },
		Hammer = { 0.072, 0.293, 0.191 },
		Trigger = { 0.057, 0.229, 0.093 },
		Grip = { 0.255, 0.594, 0.489 },
		Mag = { 0.171, 0.877, 0.482 },
	},
	LeverAction = {
		Body = { 0.267, 0.517, 1.57 },
		Barrel = { 0.178, 0.302, 2.95 },
		Tube = { 0.127, 0.128, 2.843 },
		Stock = { 0.29, 0.783, 2.134 },
		Guard = { 0.202, 0.206, 1.532 },
		Lever = { 0.142, 0.727, 1.62 },
		Bolt = { 0.106, 0.104, 0.645 },
		Hammer = { 0.065, 0.351, 0.22 },
		Trigger = { 0.038, 0.24, 0.054 },
		Shell = { 0.082, 0.082, 0.353 },
	},
	Crossbow = {
		Body = { 0.999, 1.573, 5.732 },
		Limbs = { 2.995, 0.236, 0.986 },
		LimbsShot = { 3.555, 0.236, 0.779 },
		String = { 2.971, 0.257, 1.755 },
		StringShot = { 3.539, 0.257, 0.346 },
		Arrow = { 0.193, 0.211, 2.995 },
		Trigger = { 0.054, 0.227, 0.064 },
		Sight = { 0.211, 0.325, 0.21 },
		Quiver = { 2.556, 0.284, 0.655 },
	},
}
local IDS = { "MAC10", "P90", "DesertEagle", "LeverAction", "Crossbow" }

return function(X)
	-- A scenario gives itself, and a scene its own ways to make things.
	local G = X.G
	local V = X.V3 or G.core.T.Vector3.new
	local CF = X.CF or G.core.T.CFrame.new
	local make = X.make or function(class, name)
		return G.core.I.make(class, nil, name)
	end
	local lib = { IDS = IDS, SIZES = SIZES, on = false, only = nil, without = nil, picture = nil }

	-- One gun as the importer leaves it, somewhere in the place and as large as it likes. `without` is a mesh to leave out.
	function lib.gun(id, rows, without, picture)
		local model = make("Model", id)
		for name, at in rows[id].meshes do
			local short = string.sub(name, #id + 2)
			if short ~= without then
				local size = SIZES[id][short] or { 0.2, 0.2, 0.2 }
				local part = make("MeshPart", name)
				part.Size = V(size[1], size[2], size[3])
				part.CFrame = CF(at + V(12, 40, -7))
				part.Anchored = true
				if picture ~= false then
					local look = make("SurfaceAppearance", "SurfaceAppearance")
					look.Parent = part
				end
				part.Parent = model
			end
		end
		return model
	end

	--[[ All of them, or `ids`, in one model with the name of the file, in `folder`. ]]
	function lib.import(folder, rows, ids, without, picture)
		local file = make("Model", "Guns-6")
		for _, id in ids or IDS do
			local gun = lib.gun(id, rows, without, picture)
			for _, part in gun:GetChildren() do
				part.Parent = file
			end
		end
		file.Parent = folder
		return file
	end

	-- The table the game keeps of what is in the file.
	function lib.rows()
		return G.module("Assets/ImportedGuns")
	end

	if G then
		local before = G.beforeBoot
		G.beforeBoot = function(...)
			if before then
				before(...)
			end
			if lib.on then
				local storage = G.services.ServerStorage
				local assets = storage:FindFirstChild("Assets") or G.core.I.make("Folder", storage, "Assets")
				local weapons = assets:FindFirstChild("Weapons") or G.core.I.make("Folder", assets, "Weapons")
				G.core.S.task.spawn(function()
					lib.import(weapons, lib.rows(), lib.only, lib.without, lib.picture)
				end)
			end
		end
	end
	return lib
end
