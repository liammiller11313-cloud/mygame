--[[
	paints_worn — which coat every gun of the bench gets for the six paints of THE LONG NIGHT, and what the Output says:
	with no paint file at all, with the first two only, with Paint-3 beside them, with a Paint-3 that is not whole, and with
	one that came without its pictures. The five guns out of Guns-6.glb have all of theirs in Paint-4. A gun may wear the older pattern a paint is like. It may never be left flat while
	there is a coat for it.
]]

return {
	seconds = 60,
	run = function(S)
		local ServerStorage, ReplicatedStorage = S.G.services.ServerStorage, S.G.services.ReplicatedStorage
		local Instance, Vector3 = S.G.core.I.Instance, S.G.core.T.Vector3
		local Smith = S.lib("Config/GunsmithConfig")
		local GunPaint = S.lib("Util/GunPaint")
		local Imported = S.module("Assets/ImportedSmith")

		local OLD, NEW = { "Solid", "Blotch", "Tiger", "Wally", "Gold" }, {}
		local six = {}
		for _, id in Smith.PaintOrder do
			local paint = Smith.Paints[id]
			if paint.like then
				table.insert(six, paint)
				table.insert(NEW, paint.pattern)
				S.expect(
					table.find(OLD, paint.like) ~= nil,
					"%s is like a pattern that is in the first files",
					id
				)
			end
		end
		S.expect(#six == 6, "six paints have a pattern of their own (%d)", #six)

		-- The guns as they are in the files: a pair is two.
		local guns, count = {}, 0
		for id in Smith.guns() do
			count += 1
			if id == "DualBerettas" then
				table.insert(guns, id .. "L")
				table.insert(guns, id .. "R")
			else
				table.insert(guns, id)
			end
		end
		table.sort(guns)

		-- A file as the importer leaves it: a model with a mesh for each square, and its picture on it.
		local function file(name, patterns, options)
			options = options or {}
			local assets = ServerStorage:FindFirstChild("Assets") or Instance.new("Folder")
			assets.Name = "Assets"
			assets.Parent = ServerStorage
			local model = Instance.new("Model")
			model.Name = name
			for _, gun in options.guns or guns do
				for _, pattern in patterns do
					if not (options.without and options.without[gun]) then
						local part = Instance.new("MeshPart")
						part.Name = `PT_{gun}_{pattern}`
						part.Size = Vector3.new(0.9, 0.9, 0.05)
						if not options.gray then
							local look = Instance.new("SurfaceAppearance")
							look.Name = `{gun}|{pattern}`
							look.Parent = part
						end
						part.Parent = model
					end
				end
			end
			model.Parent = assets
		end

		local function fresh()
			for _, name in { "FL_Coats", "FL_Gunsmith" } do
				local folder = ReplicatedStorage:FindFirstChild(name)
				if folder then
					folder:Destroy()
				end
			end
			local assets = ServerStorage:FindFirstChild("Assets")
			for _, child in if assets then assets:GetChildren() else {} do
				if string.find(child.Name, "^Paint") then
					child:Destroy()
				end
			end
		end

		-- What a gun out of the weapon's meshes has on: the coat of each of its guns, or "flat".
		local function worn(weaponId, paintId)
			local model = Instance.new("Model")
			for _, gun in
				if weaponId == "DualBerettas" then { "DualBerettasL", "DualBerettasR" } else { weaponId }
			do
				for _, piece in { "Barrel", "Trigger" } do
					local part = Instance.new("MeshPart")
					part.Name = `{gun}_{piece}`
					local own = Instance.new("SurfaceAppearance")
					own.Name = "own"
					own.Parent = part
					part.Parent = model
				end
			end
			local said = GunPaint.apply(model, weaponId, paintId)
			local on = {}
			for _, part in model:GetChildren() do
				local look = part:FindFirstChildOfClass("SurfaceAppearance")
				if string.find(part.Name, "_Trigger") then
					S.expect(look and look.Name == "own", "%s keeps its trigger", weaponId)
				else
					local gun = string.match(part.Name, "^(%w+)_")
					local mine, pattern = string.match(if look then look.Name else "", "^(%w+)|(%w+)$")
					S.expect(not mine or mine == gun, "%s has no other gun's coat (%s)", gun, tostring(mine))
					if look then
						S.expect(look.Color == Smith.Paints[paintId].first, "%s: the first color", paintId)
						S.expect(
							part.Color == Smith.Paints[paintId].second,
							"%s: the second under it",
							paintId
						)
					end
					table.insert(on, pattern or "flat")
				end
			end
			S.expect(
				said == not table.find(on, "flat"),
				"%s %s: apply says whether it is whole",
				weaponId,
				paintId
			)
			S.expect(
				said == GunPaint.has(weaponId, paintId),
				"%s %s: and has says the same",
				weaponId,
				paintId
			)
			model:Destroy()
			return on
		end

		-- Every gun in every one of the six. `wants(paint, weaponId)` is the pattern it has to have.
		local function all(what, wants)
			for id in Smith.guns() do
				for _, paint in six do
					local want = wants(paint, id)
					for _, has in worn(id, paint.id) do
						S.expect(has == want, "%s: %s in %s wears %s, not %s", what, id, paint.id, has, want)
					end
				end
			end
		end

		-- The lines the Output gets, and the one among them about the six.
		local function lines()
			local list, ours = Imported.settle(), {}
			for _, line in list do
				S.log("%s", line)
				if string.find(line, "THE LONG NIGHT", 1, true) then
					table.insert(ours, line)
				end
			end
			return ours, table.concat(list, "\n")
		end

		S.log("── no file at all")
		fresh()
		local ours, said = lines()
		S.expect(#ours == 0, "nothing imported: nothing is said of the six")
		S.expect(not string.find(said, "Paint%-3"), "nor of their file")
		all("no file", function()
			return "flat"
		end)

		S.log("── Paint-1 and Paint-2")
		fresh()
		file("Paint-1", OLD)
		ours, said = lines()
		S.expect(#ours == 1, "one line about the six (%d)", #ours)
		S.expect(
			string.find(ours[1] or "", "until Paint-3.glb is imported", 1, true) ~= nil,
			"it names the file"
		)
		S.expect(
			string.find(said, `{#guns * #OLD} coats for {count} guns. `, 1, true) ~= nil,
			"the old line as it was"
		)
		all("Paint-1 and 2", function(paint)
			return paint.like
		end)

		S.log("── the same, and no season")
		local Season = S.lib("Config/SeasonConfig")
		local was = Season.Enabled
		Season.Enabled = false
		fresh()
		file("Paint-1", OLD)
		ours = lines()
		S.expect(#ours == 0, "with the season switched off nobody is asked to import its file")
		all("no season", function(paint)
			return paint.like
		end)
		Season.Enabled = was

		S.log("── all three")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW)
		ours, said = lines()
		S.expect(
			#ours == 1 and string.find(ours[1], `are in, for {count} guns`, 1, true) ~= nil,
			"they are in"
		)
		S.expect(
			string.find(said, `{#guns * #OLD} coats for {count} guns. `, 1, true) ~= nil,
			"the old count is the old files'"
		)
		all("all three", function(paint)
			return paint.pattern
		end)
		for id in Smith.guns() do
			S.expect(
				worn(id, "Tiger")[1] == "Tiger" and worn(id, "Bone")[1] == "Solid",
				"%s: the old paints are as they were",
				id
			)
		end

		S.log("── a Paint-3 that is not whole")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW, { without = { M4A1 = true, DualBerettasR = true } })
		ours = lines()
		S.expect(
			#ours == 1 and string.find(ours[1], "DualBerettas, M4A1", 1, true) ~= nil,
			"it says which guns"
		)
		all("half a Paint-3", function(paint, id)
			-- Both of the pair, though one of them has its own: they have to look alike.
			return if id == "M4A1" or id == "DualBerettas" then paint.like else paint.pattern
		end)

		S.log("── a Paint-3 without its pictures")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW, { gray = true })
		ours = lines()
		S.expect(#ours == 1 and string.find(ours[1], "without their textures", 1, true) ~= nil, "it says so")
		all("a gray Paint-3", function(paint)
			return paint.like
		end)

		S.log("── Paint-3 alone")
		fresh()
		file("Paint-3", NEW)
		ours, said = lines()
		S.expect(#ours == 1 and string.find(ours[1], "are in", 1, true) ~= nil, "the six are in")
		S.expect(
			not string.find(said, "painted plain", 1, true),
			"and nobody is told that every gun has its paint"
		)
		all("Paint-3 alone", function(paint)
			return paint.pattern
		end)
		S.expect(worn("M4A1", "Tiger")[1] == "flat", "an old paint is one plain color, as it was")

		-- ── the five new guns, which have everything in one file ──
		local NewGuns = S.lib("Util/NewGuns")
		-- Those that can be painted: the two out of a game pass cannot.
		local FIVE = {}
		for _, id in NewGuns.Ids do
			if S.lib("Config/GunsmithConfig").Guns[id] then
				table.insert(FIVE, id)
			end
		end
		local EVERY = { "Gilt" }
		for _, list in { OLD, NEW } do
			for _, pattern in list do
				table.insert(EVERY, pattern)
			end
		end
		-- (As the server does it: the old files are looked at before it knows which of the five are in.)
		local function first()
			NewGuns.settle({})
			ours, said = lines()
			NewGuns.settle(table.clone(NewGuns.Ids))
		end
		local function said4()
			local list = Imported.settleNew()
			for _, line in list do
				S.log("%s", line)
			end
			return #list, list[1] or ""
		end

		S.log("── Paint-4, and none of the five is in")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW)
		file("Paint-4", EVERY, { guns = FIVE })
		ours, said = lines()
		S.expect(
			string.find(said, `{#guns * #OLD} coats for {count} guns. `, 1, true) ~= nil,
			"the old files are counted alone"
		)
		S.expect(
			#ours == 1 and string.find(ours[1], `are in, for {count} guns`, 1, true) ~= nil,
			"and the six too"
		)
		S.expect(said4() == 0, "nobody hears of guns that are not in the game")

		S.log("── the five are in")
		NewGuns.settle(table.clone(NewGuns.Ids))
		local number, line = said4()
		S.expect(
			number == 1 and string.find(line, "are in, for 5 of them", 1, true) ~= nil,
			"their paint is in"
		)
		all("Paint-4", function(paint)
			return paint.pattern
		end)
		for _, id in FIVE do
			S.expect(
				worn(id, "Tiger")[1] == "Tiger" and worn(id, "Bone")[1] == "Solid",
				"%s: the old paints too",
				id
			)
			local gun, part = Instance.new("Model"), Instance.new("MeshPart")
			part.Name = `{id}_Barrel`
			part.Parent = gun
			GunPaint.apply(gun, id, "Gold")
			local look = part:FindFirstChildOfClass("SurfaceAppearance")
			S.expect(look and look.Name == `{id}|Gilt`, "%s: the gold is on it", id)
			gun:Destroy()
		end

		S.log("── the five are in, and their paint is not")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW)
		first()
		S.expect(
			string.find(said, `{#guns * #OLD} coats for {count} guns. `, 1, true) ~= nil,
			"nobody is sent for the old files"
		)
		S.expect(#ours == 1 and string.find(ours[1], "are in", 1, true) ~= nil, "nor for the six")
		number, line = said4()
		S.expect(
			number == 1 and string.find(line, "until Paint-4.glb is imported", 1, true) ~= nil,
			"it names the file"
		)
		S.expect(
			string.find(line, "MAC10, P90, DesertEagle, LeverAction, Crossbow", 1, true) ~= nil,
			"and the guns"
		)
		for _, id in FIVE do
			S.expect(worn(id, "Tiger")[1] == "flat", "%s: one plain color", id)
		end

		S.log("── Paint-4 without its pictures")
		fresh()
		file("Paint-1", OLD)
		file("Paint-3", NEW)
		file("Paint-4", EVERY, { guns = FIVE, gray = true })
		first()
		S.expect(
			not string.find(said, "without their textures", 1, true),
			"the old files are not blamed for it"
		)
		number, line = said4()
		S.expect(number == 1 and string.find(line, "Import Paint-4.glb again", 1, true) ~= nil, "it says so")
		NewGuns.settle({})
		fresh()
	end,
}
