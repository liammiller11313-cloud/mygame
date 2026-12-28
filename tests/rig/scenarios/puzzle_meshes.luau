--[[
	puzzle_meshes — the can, the key, the fuse, its case and the junction box of the light towers: out of models/Puzzle-1.glb where the place has it, out of
	parts where it has not.

	    python3 -I tests/rig/server.py <tree> puzzle_meshes [import=none | good | short]

	`good` (as is) lays the import into Assets the way Studio leaves it: small, turned and somewhere else. `short` leaves
	one piece of the key, of the case and of the box out: then those are laid out of parts and the others are not.
]]

local function lay(S, G, what: string)
	local I = G.core.I
	local source = readfile(S.config.tree .. "/src/server/Assets/ImportedPuzzlePieces.lua") :: string
	local storage = G.services.ServerStorage
	local assets = storage:FindFirstChild("Assets") or I.make("Folder", storage, "Assets")
	local whole = I.make("Model", nil, "Puzzle-1")
	local CF, V3 = G.core.T.CFrame, G.core.T.Vector3
	local turned, small = CF.new(30, 7, -12) * CF.Angles(0, math.rad(90), 0), 0.28
	local count = 0
	for name, cx, cy, cz, sx, sy, sz in
		string.gmatch(
			source,
			"\n\t(PZ_%w+) = {%s*center = V%(([%d%.%-]+), ([%d%.%-]+), ([%d%.%-]+)%),%s*size = V%(([%d%.%-]+), ([%d%.%-]+), ([%d%.%-]+)%)"
		)
	do
		count += 1
		if
			what == "short"
			and (
				name == "PZ_KeyRing"
				or name == "PZ_CaseLid"
				or name == "PZ_BoxPapersL"
				or name == "PZ_BoxPapersR"
			)
		then
			continue
		end
		local mesh = I.make("MeshPart", nil, name)
		mesh.Size = V3.new(tonumber(sx), tonumber(sy), tonumber(sz)) * small
		mesh.CFrame = turned * CF.new(V3.new(tonumber(cx), tonumber(cy), tonumber(cz)) * small)
		mesh.Anchored = true
		I.make("SurfaceAppearance", mesh, "SurfaceAppearance")
		I.setParent(mesh, whole)
	end
	S.expect(count >= 21, "only %d pieces in ImportedPuzzlePieces", count)
	I.setParent(whole, assets)
end

return {
	seconds = 120,
	config = { maps = "bare" },
	before = function(S)
		local what = S.opt("import", "good")
		if what ~= "none" then
			S.G.beforeBoot = function(G)
				lay(S, G, what)
			end
		end
	end,
	run = function(S)
		local what = S.opt("import", "good")
		S.wait(3)
		local CF, V3 = S.G.core.T.CFrame, S.G.core.T.Vector3
		local Things = S.module("Round/Campaign/TowerPuzzleThings")
		local Props = S.module("Round/Campaign/TowerPuzzleProps")
		local Trove = S.lib("Util/Trove")
		local pieces = S.G.services.ReplicatedStorage:FindFirstChild("FL_TowerPuzzles")
		S.expect((pieces ~= nil) == (what ~= "none"), "the folder with the pieces: %s", tostring(pieces))
		S.log("%s", tostring(S.printed("light towers' puzzles") or "nothing said of an import"))

		local function meshes(model): (number, number)
			local all, of = 0, 0
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					all += 1
					of += if part:IsA("MeshPart") then 1 else 0
				end
			end
			return all, of
		end
		local function check(
			name: string,
			draw,
			glow: string,
			wanted: Vector3,
			spot: Vector3,
			near: number,
			built: boolean,
			k: number
		)
			local model = S.G.core.I.make("Model", nil, name)
			local frame = CF.new(5, 9, 4) * CF.Angles(0, 1, 0)
			local part = draw(model, frame, k)
			local all, of = meshes(model)
			S.log(
				"%s at %.2f: %d parts, %d of them meshes; %s is %s, %s",
				name,
				k,
				all,
				of,
				part.Name,
				tostring(part.Size),
				tostring(part.Material)
			)
			S.expect(
				(of > 0) == built and (not built or of == all),
				"%s: %d of %d parts are meshes",
				name,
				of,
				all
			)
			S.expect(part.Name == glow, "%s answers %s", name, part.Name)
			S.expect(tostring(part.Material):find("Neon") ~= nil, "%s is %s", glow, tostring(part.Material))
			S.expect(#part:GetChildren() == 0, "%s has pictures, and Neon does not shine through them", glow)
			S.expect((part.Size - wanted * k).Magnitude < near, "%s is %s", glow, tostring(part.Size))
			S.expect(
				(frame:PointToObjectSpace(part.Position) - spot * k).Magnitude < near,
				"%s lies at %s",
				glow,
				tostring(frame:PointToObjectSpace(part.Position))
			)
			for _, other in model:GetDescendants() do
				if other:IsA("BasePart") then
					S.expect(
						other.Anchored
							and not other.CanCollide
							and not other.CanQuery
							and not other.CanTouch
							and not other.CastShadow,
						"%s of %s can be touched",
						other.Name,
						name
					)
				end
			end
			model:Destroy()
		end
		local can, key = what ~= "none", what == "good"
		check("Can", Things.can, "Can Band", V3.new(1.15, 0.1, 0.53), V3.new(0, 0.36, 0), 0.03, can, 1)
		check("Can", Things.can, "Can Band", V3.new(1.15, 0.1, 0.53), V3.new(0, 0.36, 0), 0.03, can, 0.72)
		-- (The tag of the parts is a turned block and the mesh's box is round the turned plate.)
		check(
			"Key",
			Things.key,
			"Key Tag",
			if key then V3.new(0.52, 0.1, 0.48) else V3.new(0.44, 0.06, 0.28),
			V3.new(-0.78, 0, 0.12),
			0.2,
			key,
			1
		)

		-- On the ground, and in somebody's hands: what the round itself builds of them.
		local trove = Trove.new()
		for _, name in { "Can", "Key" } do
			local model = Props.load(name, V3.new(0, 0, 0), 1, trove)
			local all, of = meshes(model)
			local lamp = model:FindFirstChildWhichIsA("PointLight", true)
			S.log(
				"%s on the ground: %d parts, %d meshes, its light in %s",
				name,
				all,
				of,
				tostring(lamp and lamp.Parent)
			)
			S.expect(
				(of > 0) == (if name == "Can" then can else key),
				"%s on the ground has %d meshes",
				name,
				of
			)
			S.expect(
				lamp and lamp.Parent.Name == name .. (if name == "Can" then " Band" else " Tag"),
				"%s: its light is in %s",
				name,
				tostring(lamp and lamp.Parent)
			)
			local low = math.huge
			for _, part in model:GetDescendants() do
				if part:IsA("MeshPart") then
					low = math.min(low, part.Position.Y - part.Size.Y / 2)
				end
			end
			S.expect(
				low == math.huge or (low > -0.02 and low < 0.03),
				"%s stands %.3f over the ground",
				name,
				low
			)
		end
		local body = S.G.core.I.make("Model", S.world(), "Ana")
		local torso = S.G.core.I.make("Part", body, "UpperTorso")
		torso.Size, torso.CFrame = V3.new(2, 1.6, 1), CF.new(0, 4, 0)
		for _, name in { "Can", "Key" } do
			local model = Props.carried(body, trove, name)
			S.expect(model, "%s is not carried", name)
			if model then
				local all, of = meshes(model)
				local loose = 0
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") and part.Anchored then
						loose += 1
					end
				end
				S.log("%s carried: %d parts, %d meshes, %d still anchored", name, all, of, loose)
				S.expect(
					(of > 0) == (if name == "Can" then can else key),
					"%s carried has %d meshes",
					name,
					of
				)
				S.expect(loose == 0, "%s: %d parts are anchored to the air", name, loose)
			end
		end

		-- The fuse: alone, in its case, at a hip, and in the box, its element cold and then lit.
		local Models = S.module("Round/Campaign/TowerPuzzleModels")
		local fuse, whole = what ~= "none", what == "good"
		do
			local model = S.G.core.I.make("Model", nil, "Fuse")
			local frame = CF.new(5, 9, 4) * CF.Angles(0, 1, 0)
			local part = Models.fuse(model, frame)
			local all, of = meshes(model)
			S.log(
				"Fuse: %d parts, %d meshes; %s %s %s",
				all,
				of,
				part.Name,
				tostring(part.Size),
				tostring(part.Material)
			)
			S.expect((of > 0) == fuse and (not fuse or of == all), "the fuse: %d of %d are meshes", of, all)
			S.expect(
				part.Name == "Window" and tostring(part.Material):find("Neon") ~= nil,
				"the fuse answers %s",
				part.Name
			)
			S.expect(#part:GetChildren() == 0, "the element has pictures")
			S.expect(
				frame:PointToObjectSpace(part.Position).Magnitude < 0.03,
				"the element lies at %s",
				tostring(frame:PointToObjectSpace(part.Position))
			)
			local glass = model:FindFirstChild("Cartridge")
			S.expect(
				glass
					and glass.Transparency == 0.5
					and tostring(glass.Material):find("Glass") ~= nil
					and #glass:GetChildren() == 0,
				"the tube is no glass"
			)
			model:Destroy()
		end
		local spot = V3.new(40, 0, 10)
		local case = Props.case(CF.new(spot) * CF.Angles(0, 0.7, 0), 1, trove)
		do
			local all, of = meshes(case)
			S.log("Case: %d parts, %d meshes, its base %s", all, of, tostring(case.PrimaryPart))
			S.expect(
				(of > 0) == whole and (not whole or (of == 2 and all == 3)),
				"the case: %d of %d are meshes",
				of,
				all
			)
			local base = case.PrimaryPart
			S.expect(base and base.Name == "Base", "the case's base is %s", tostring(base))
			local slot, foot = Models.slotIn(base)
			S.expect((foot - spot).Magnitude < 0.01, "the case stands at %s", tostring(foot))
			S.expect(
				(slot.Position - spot - V3.new(0, 0.713, 0)).Magnitude < 0.01,
				"the slot is at %s",
				tostring(slot.Position)
			)
			local laid = Props.fuse(spot, 1, trove)
			local window = laid:FindFirstChild("Window")
			S.expect(
				window and (window.Position - slot.Position).Magnitude < 0.03,
				"the fuse lies beside its slot"
			)
			S.expect(
				laid.PrimaryPart and laid.PrimaryPart.CanQuery == true,
				"nothing of the fuse can be aimed at"
			)
		end
		local worn = Props.carried(body, trove, "Fuse")
		S.expect(worn and (select(2, meshes(worn)) > 0) == fuse, "the fuse at the hip")

		-- The junction box, of every kind, on every mount, on either side.
		local boxes = 0
		for _, kind in { "Fuse", "Code", "Switches", "Fuel", "Key", "Panel" } do
			for _, mount in { "Face", "Ground", "Plate" } do
				for _, side in { 1, -1 } do
					local at = CF.new(0, 3.55, -60) * CF.Angles(0, 0.4, 0)
					local panel = S.G.core.I.make("Part", nil, "Panel")
					panel.CFrame = at * CF.new(3 * -side, 0, 0)
					local own = Trove.new()
					local box = Props.junction(
						{ index = 2, panel = panel },
						{ kind = kind, junction = at, mount = mount },
						own,
						nil
					)
					boxes += 1
					local model = box.model
					local _, of = meshes(model)
					local names = {}
					for _, part in model:GetDescendants() do
						if part:IsA("BasePart") then
							if part:IsA("MeshPart") then
								names[part.Name] = part
							end
							S.expect(
								part.Anchored
									and not part.CanCollide
									and not part.CastShadow
									and (part.CanQuery == false or part == box.plate),
								"%s of the box can be touched",
								part.Name
							)
						end
					end
					S.expect((of > 0) == whole, "%s %s: %d meshes", kind, mount, of)
					S.expect(
						model.PrimaryPart and model.PrimaryPart.Name == "Body",
						"the box is held by %s",
						tostring(model.PrimaryPart)
					)
					S.expect(
						(model.PrimaryPart.Position - at.Position).Magnitude < 0.01,
						"the body is off its place"
					)
					S.expect(box.plate.CanQuery and box.plate.Name == "Plate", "the plate cannot be aimed at")
					S.expect(box.screen and box.lamp and box.lamp.Name == "Lamp", "no screen or no lamp")
					if whole then
						S.expect(names.Cabinet and names.Door, "%s %s: no cabinet or no door", kind, mount)
						S.expect((names.Signs ~= nil) == (kind ~= "Panel"), "%s: its two plates", kind)
						S.expect((names.Conduit ~= nil) == (mount == "Face"), "%s: its conduit", mount)
						S.expect((names.Stand ~= nil) == (mount == "Ground"), "%s: its stand", mount)
						local door = at:PointToObjectSpace(names.Door.Position).X
						S.expect(door * side > 1, "the door folds over the panel: %.2f", door)
						S.expect(
							(at:PointToObjectSpace(names["Door Papers"].Position).X - door) * side < 0.2,
							"the papers are not on the door"
						)
						if names.Conduit then
							S.expect(
								at:PointToObjectSpace(names.Conduit.Position).X * side < -1,
								"the conduit is on the door's side"
							)
						end
						local plate = model:FindFirstChild("Box Plate")
						S.expect((plate ~= nil) == (kind ~= "Panel"), "%s: the number plate", kind)
						if plate then
							local said = plate:FindFirstChildWhichIsA("TextLabel", true)
							S.expect(
								plate.Transparency == 1 and said and said.Text == "JB-2",
								"the number is %s",
								tostring(said and said.Text)
							)
						end
					end
					if kind == "Fuse" then
						Props.fitFuse(box)
						local window = box.fitted
						S.expect(
							window and window.Name == "Window" and not tostring(window.Material):find("Neon"),
							"the fuse in the box is not cold"
						)
						Props.setBox(box, "Ready")
						S.expect(
							tostring(window.Material):find("Neon") ~= nil,
							"the fuse in the box is not lit"
						)
					elseif kind == "Key" then
						local before = select(2, meshes(model))
						Props.turnKey(box)
						local after = select(2, meshes(model))
						S.expect(
							(after > before) == key,
							"the key in the lock: %d meshes more",
							after - before
						)
					end
					own:Destroy()
					panel:Destroy()
				end
			end
		end
		S.log("%d boxes put up and taken down", boxes)
		trove:Destroy()
	end,
}
