--[[
	special_lib — the file of the two weapons out of a game pass, made up for a test as guns_lib makes up that of the
	five new guns: a box for every mesh, by the name and in the place the game's own table (Assets/ImportedGuns) has for
	it. For the scenarios and the scenes beside it; it is no test itself.

	    local lib = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/special_lib.luau"), "=special_lib")()(S)
	    before = function(S) lib.on = true end

	Once models/Guns-7.glb is in the place, a mesh the table has and SIZES has not is a box of 0.2.
]]

-- How large each of them is in models/Guns-7.glb: right, up and along the barrel.
local SIZES = {
	Lamplighter = {
		Body = { 0.303, 0.897, 2.575 },
		Barrel = { 0.16, 1.055, 2.027 },
		Lantern = { 0.676, 1.184, 0.676 },
		Glass = { 0.54, 0.618, 0.54 },
		Flame = { 0.191, 0.4, 0.192 },
		Mag = { 0.312, 0.64, 0.359 },
		Valve = { 0.183, 0.09, 0.174 },
		Trigger = { 0.038, 0.227, 0.082 },
	},
	FourthOfJuly = {
		Body = { 0.973, 1.537, 2.927 },
		Mag = { 0.496, 0.502, 2.342 },
		Crackers = { 0.188, 0.854, 0.322 },
		Spare1 = { 0.125, 0.132, 1.041 },
		Spare2 = { 0.127, 0.66, 0.125 },
		Spare3 = { 0.157, 0.617, 0.116 },
		Trigger = { 0.052, 0.212, 0.043 },
	},
}
local IDS = { "Lamplighter", "FourthOfJuly" }

return function(X)
	-- A scenario gives itself, and a scene its own ways to make things.
	local G = X.G
	local V = X.V3 or G.core.T.Vector3.new
	local CF = X.CF or G.core.T.CFrame.new
	local make = X.make or function(class, name)
		return G.core.I.make(class, nil, name)
	end
	local lib = { IDS = IDS, SIZES = SIZES, on = false, only = nil, without = nil, picture = nil }

	-- The table the game keeps of what is in the file.
	function lib.rows()
		return G.module("Assets/ImportedGuns")
	end

	-- One gun as the importer leaves it, somewhere in the place. `without` is a mesh to leave out.
	function lib.gun(id, rows, without, picture)
		local model = make("Model", id)
		for name, at in rows[id].meshes do
			local short = string.sub(name, #id + 2)
			if short ~= without then
				local size = SIZES[id][short] or { 0.2, 0.2, 0.2 }
				local part = make("MeshPart", name)
				part.Size = V(size[1], size[2], size[3])
				part.CFrame = CF(at + V(-22, 40, 9))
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

	-- Both of them, or `ids`, in one model with the name of the file, in `folder`.
	function lib.import(folder, rows, ids, without, picture)
		local file = make("Model", "Guns-7")
		for _, id in ids or IDS do
			local gun = lib.gun(id, rows, without, picture)
			for _, part in gun:GetChildren() do
				part.Parent = file
			end
		end
		file.Parent = folder
		return file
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
