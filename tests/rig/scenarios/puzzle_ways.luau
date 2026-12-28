--[[
	puzzle_ways — every way models/Puzzle-1.glb can come into a place, and what the game makes of each: which things are
	meshes, which are laid out of parts, and that nothing of the import is left lying about.

	    python3 -I tests/rig/server.py <tree> puzzle_ways [way=assets | twice | both | workspace | beside | half | few | gray | huge]

	assets     in Assets, once                       workspace  never moved out of the Workspace
	twice      in Assets, imported two times         beside     in ReplicatedStorage, beside Assets
	both       in Assets, and one in the Workspace   half       the can, the fuse and the box's cabinet only
	few        two pieces of it                      gray       without its pictures
	huge       in Assets, nine times as large, lying on its side
]]

local PATTERN =
	"\n\t(PZ_%w+) = {%s*center = V%(([%d%.%-]+), ([%d%.%-]+), ([%d%.%-]+)%),%s*size = V%(([%d%.%-]+), ([%d%.%-]+), ([%d%.%-]+)%)"
local HALF = {
	PZ_Can = true,
	PZ_CanCap = true,
	PZ_CanBand = true,
	PZ_Fuse = true,
	PZ_FuseGlass = true,
	PZ_FuseWire = true,
	PZ_Box = true,
}
local FEW = { PZ_Can = true, PZ_Key = true }

local function import(S, G, where, only, gray: boolean, small: number, frame)
	local I, V3, CF = G.core.I, G.core.T.Vector3, G.core.T.CFrame
	local whole = I.make("Model", nil, "Puzzle-1")
	local root = I.make("Model", whole, "Puzzle")
	local source = readfile(S.config.tree .. "/src/server/Assets/ImportedPuzzlePieces.lua") :: string
	for name, cx, cy, cz, sx, sy, sz in string.gmatch(source, PATTERN) do
		if not only or only[name] then
			local mesh = I.make("MeshPart", nil, name)
			mesh.Size = V3.new(tonumber(sx), tonumber(sy), tonumber(sz)) * small
			mesh.CFrame = frame * CF.new(V3.new(tonumber(cx), tonumber(cy), tonumber(cz)) * small)
			mesh.Anchored = true
			if not gray then
				I.make("SurfaceAppearance", mesh, "SurfaceAppearance")
			end
			I.setParent(mesh, root)
		end
	end
	I.setParent(whole, where)
end

return {
	seconds = 60,
	config = { maps = "bare" },
	before = function(S)
		local way = S.opt("way", "assets")
		S.G.beforeBoot = function(G)
			local I, CF = G.core.I, G.core.T.CFrame
			local store, space = G.services.ReplicatedStorage, G.services.Workspace
			local assets = store:FindFirstChild("Assets") or I.make("Folder", store, "Assets")
			local a, b = CF.new(30, 7, -12) * CF.Angles(0, math.rad(90), 0), CF.new(-80, 3, 40)
			local only = if way == "half" then HALF elseif way == "few" then FEW else nil
			if way == "workspace" then
				import(S, G, space, nil, false, 1, a)
			elseif way == "beside" then
				import(S, G, store, nil, false, 1, a)
			elseif way == "huge" then
				import(S, G, assets, nil, false, 9, a * CF.Angles(math.rad(90), 0, 0))
			else
				import(S, G, assets, only, way == "gray", 1, a)
			end
			if way == "twice" then
				import(S, G, assets, nil, false, 1, b)
			elseif way == "both" then
				import(S, G, space, nil, false, 0.5, b)
			end
		end
	end,
	run = function(S)
		local way = S.opt("way", "assets")
		S.wait(3)
		local store, space = S.G.services.ReplicatedStorage, S.G.services.Workspace
		local folder = store:FindFirstChild("FL_TowerPuzzles")
		local count = if folder then #folder:GetChildren() else 0
		local wanted = if way == "half" then 7 elseif way == "few" or way == "gray" then 0 else 21
		S.log(
			"%s: %d pieces ready; %s",
			way,
			count,
			tostring(S.printed("light towers' puzzles") or "nothing said")
		)
		S.expect(count == wanted, "%s: %d pieces, %d were wanted", way, count, wanted)
		if way ~= "few" then
			for _, place in { store, S.G.services.ServerStorage, space } do
				for _, part in place:GetDescendants() do
					if
						part:IsA("MeshPart")
						and string.sub(part.Name, 1, 3) == "PZ_"
						and part.Parent ~= folder
					then
						S.expect(false, "%s: %s is still in %s", way, part.Name, part.Parent:GetFullName())
					end
				end
				S.expect(
					not place:FindFirstChild("Puzzle-1", true),
					"%s: the model is still in %s",
					way,
					place.Name
				)
			end
		end
		local CF = S.G.core.T.CFrame
		local Things, Models =
			S.module("Round/Campaign/TowerPuzzleThings"), S.module("Round/Campaign/TowerPuzzleModels")
		local all = wanted == 21
		for name, draw in
			{
				Can = function(model)
					Things.can(model, CF.new(0, 9, 0))
					return all or way == "half"
				end,
				Key = function(model)
					Things.key(model, CF.new(0, 9, 0))
					return all
				end,
				Fuse = function(model)
					Models.fuse(model, CF.new(0, 9, 0))
					return all or way == "half"
				end,
				Case = function(model)
					Models.case(model, CF.new(0, 9, 0))
					return all
				end,
				Box = function(model)
					Models.cabinet(model, CF.new(0, 9, 0), "Fuel", "Face", 3, 2.35, false)
					return all
				end,
			}
		do
			local model = S.G.core.I.make("Model", nil, name)
			local want = draw(model)
			local meshes, parts, wide = 0, 0, 0
			for _, part in model:GetDescendants() do
				if part:IsA("MeshPart") then
					meshes += 1
					wide = math.max(wide, part.Size.Magnitude)
				elseif part:IsA("BasePart") then
					parts += 1
				end
			end
			S.log("%s: %d meshes, %d parts, the largest %.2f", name, meshes, parts, wide)
			S.expect((meshes > 0) == want, "%s: %s has %d meshes", way, name, meshes)
			S.expect(wide < 6, "%s: %s is %.1f studs", way, name, wide)
			model:Destroy()
		end
	end,
}
