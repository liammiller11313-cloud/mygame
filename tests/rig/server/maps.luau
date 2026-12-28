--[[
	maps — stand-ins for the owner's four maps, which exist only in the owner's place.

	None of them looks like the real one. Each has what the game asks a map for, under the names it asks by: a
	ground, houses with doorways, a street, the FL_ nodes that studio-scripts/TagMap.lua leaves, folders of items and
	crates, and its own objective with its loot room. Zombieville and Clinton have a radio mast, Crossroads has none
	(the game's own way then), the Backrooms is a maze under one ceiling.

	`bare` maps have a ground and nothing else: every fallback of the game at once.
]]

return function(core: any)
	local T, I = core.T, core.I
	local M = {}
	local V3, CF = vector.create, T.CFrame
	local RGB = T.Color3.fromRGB

	local function part(parent: any, name: string, size: vector, at: any, looks: any?): any
		local p = I.make(if looks and looks.class then looks.class else "Part", nil, name)
		p.Size = size
		p.CFrame = if type(at) == "vector" then CF.new(at) else at
		p.Anchored = true
		p.TopSurface, p.BottomSurface = "Smooth", "Smooth"
		for key, value in looks or {} do
			if key ~= "class" then
				p[key] = value
			end
		end
		I.setParent(p, parent)
		return p
	end
	M.part = part
	local function group(parent: any, name: string, class: string?): any
		return I.make(class or "Model", parent, name)
	end

	--[[ A wall along x or z with doorways cut out of it: `doors` are { middle, width, height } along its length. ]]
	local function wall(
		parent: any,
		name: string,
		middle: vector,
		length: number,
		along: string,
		height: number,
		doors: { any }?,
		looks: any
	)
		local thick = 1
		local cuts = doors or {}
		table.sort(cuts, function(a, b)
			return a[1] < b[1]
		end)
		local function piece(from: number, to: number, low: number, high: number)
			if to - from < 0.05 or high - low < 0.05 then
				return
			end
			local centre = (from + to) / 2
			local size = if along == "x"
				then V3(to - from, high - low, thick)
				else V3(thick, high - low, to - from)
			local at = middle
				+ (if along == "x" then V3(centre, 0, 0) else V3(0, 0, centre))
				+ V3(0, (low + high) / 2, 0)
			part(parent, name, size, at, looks)
		end
		local from = -length / 2
		for _, door in cuts do
			local a, b = door[1] - door[2] / 2, door[1] + door[2] / 2
			piece(from, a, 0, height)
			piece(a, b, door[3], height)
			if door[4] then
				piece(a, b, 0, door[4]) -- a window has a sill
			end
			from = b
		end
		piece(from, length / 2, 0, height)
	end

	--[[ A house: four walls, a doorway to the street and one behind, two windows, a floor, a roof, some furniture. ]]
	local function house(parent: any, name: string, at: vector, size: vector, toStreet: number)
		local h = group(parent, name)
		local w, height, d = size.X, size.Y, size.Z
		local looks = { Material = "Brick", Color = RGB(120, 80, 60) }
		part(h, "Floor", V3(w, 0.4, d), at + V3(0, 0.2, 0), { Material = "WoodPlanks" })
		local front, back = at + V3(0, 0, toStreet * d / 2), at - V3(0, 0, toStreet * d / 2)
		wall(h, "House Wall", front, w, "x", height, { { 0, 6, 9 }, { -w * 0.32, 4, 8, 3 } }, looks)
		wall(h, "House Wall", back, w, "x", height, { { w * 0.25, 5, 9 } }, looks)
		wall(h, "House Wall", at - V3(w / 2, 0, 0), d, "z", height, { { 0, 4, 8, 3 } }, looks)
		wall(h, "House Wall", at + V3(w / 2, 0, 0), d, "z", height, nil, looks)
		part(h, "Roof", V3(w + 2, 1, d + 2), at + V3(0, height + 0.5, 0), { Material = "Slate" })
		part(h, "Window", V3(4, 5, 0.2), front + V3(-w * 0.32, 5.5, 0), {
			Material = "Glass",
			Transparency = 0.5,
			Color = RGB(180, 210, 230),
		})
		local table_ = group(h, "Table")
		part(table_, "Top", V3(5, 0.4, 3), at + V3(-w * 0.25, 3, -toStreet * d * 0.2), { Material = "Wood" })
		part(
			table_,
			"Leg",
			V3(0.5, 2.8, 0.5),
			at + V3(-w * 0.25, 1.6, -toStreet * d * 0.2),
			{ Material = "Wood" }
		)
		part(h, "Shelf", V3(1.5, 6, 5), at + V3(w / 2 - 1.6, 3.4, 0), { Material = "Wood" })
		return h
	end

	local function lamp(parent: any, at: vector)
		local post = group(parent, "Street Lamp")
		part(post, "Pole", V3(0.6, 14, 0.6), at + V3(0, 7, 0), { Material = "Metal" })
		local head = part(
			post,
			"Lamp",
			V3(2, 0.6, 2),
			at + V3(0, 14, 0),
			{ Material = "Neon", Color = RGB(255, 220, 160) }
		)
		local light = I.make("PointLight", head, "PointLight")
		light.Range = 30
	end
	local function car(parent: any, at: vector, turn: number)
		local c = group(parent, "Car")
		local cf = CF.new(at) * CF.Angles(0, turn, 0)
		part(c, "Body", V3(6, 3, 14), cf * CF.new(0, 2, 0), { Material = "Metal", Color = RGB(90, 20, 20) })
		part(c, "Cabin", V3(5.4, 2.4, 7), cf * CF.new(0, 4.6, 0.6), { Material = "Glass" })
	end

	local function tagged(
		parent: any,
		name: string,
		size: vector,
		at: vector,
		tag: string,
		order: number?
	): any
		local p = part(parent, name, size, at, { Transparency = 1, CanCollide = false, CanQuery = false })
		p:AddTag(tag)
		if order then
			p:SetAttribute("FL_Order", order)
		end
		return p
	end

	--[[ What TagMap.lua leaves: the route, where the team starts, where the horde comes from, where items lie. ]]
	local function nodes(map: any, route: { vector }, side: { vector }, pads: { vector })
		local folder = group(map, "FL_Nodes", "Folder")
		local flow = group(folder, "Flow", "Folder")
		for i, at in route do
			tagged(flow, "Flow " .. i, V3(2, 1, 2), at + V3(0, 0.5, 0), "FL_FlowNode", i)
		end
		local starts = group(folder, "Starts", "Folder")
		for i, off in { V3(-4, 0, -4), V3(4, 0, -4), V3(-4, 0, 4), V3(4, 0, 4) } do
			tagged(starts, "Start " .. i, V3(4, 1, 4), route[1] + off + V3(0, 0.5, 0), "FL_SurvivorSpawn", i)
		end
		local spawns = group(folder, "Spawns", "Folder")
		for i, at in side do
			tagged(spawns, "Spawn " .. i, V3(4, 1, 4), at + V3(0, 0.5, 0), "FL_SpawnNode", i)
		end
		local items = group(folder, "Items", "Folder")
		for i, at in pads do
			tagged(items, "Item " .. i, V3(3, 0.4, 3), at + V3(0, -0.2, 0), "FL_ItemSpawn", i)
		end
	end

	local ITEMS = {
		{ "Medkits", "Medkit", V3(1.6, 0.8, 1.2), RGB(220, 220, 220) },
		{ "Pain Pills", "Pain Pills", V3(0.6, 1, 0.6), RGB(230, 140, 40) },
		{ "Adrenaline Shots", "Adrenaline Shot", V3(0.4, 0.4, 1.4), RGB(60, 200, 90) },
		{ "Molotovs", "Molotov", V3(0.6, 1.4, 0.6), RGB(90, 120, 60) },
		{ "Pipe Bombs", "Pipe Bomb", V3(0.5, 0.5, 1.6), RGB(90, 90, 90) },
		{ "Hazardous Wastes", "Hazardous Waste", V3(1.4, 1.6, 1.4), RGB(200, 200, 40) },
	}
	local function items(map: any, places: { vector })
		local n = 0
		for _, row in ITEMS do
			local folder = group(map, row[1], "Folder")
			for i = 1, 4 do
				n += 1
				local at = places[(n - 1) % #places + 1] + V3((n * 7 % 5) - 2, 0, (n * 3 % 5) - 2)
				local model = group(folder, row[2] .. " " .. i)
				part(model, "Body", row[3], at + V3(0, row[3].Y / 2, 0), { Color = row[4] })
				part(model, "Label", row[3] * 0.5, at + V3(0, row[3].Y * 0.75, 0), { CanCollide = false })
			end
		end
	end
	local function crates(map: any, places: { vector })
		local folder = group(map, "Ammo Crate", "Folder")
		for i = 1, 6 do
			local at = places[(i - 1) % #places + 1]
			local model = group(folder, "Ammo Crate " .. i)
			part(
				model,
				"Box",
				V3(4, 2.4, 2.4),
				at + V3(0, 1.2, 0),
				{ Material = "Wood", Color = RGB(80, 90, 50) }
			)
			part(
				model,
				"Lid",
				V3(4.1, 0.3, 2.5),
				at + V3(0, 2.55, 0),
				{ Material = "Wood", Color = RGB(70, 80, 45) }
			)
		end
	end

	local function prop(parent: any, name: string, size: vector, at: any, looks: any?): any
		local model = group(parent, name)
		local body = part(model, "Body", size, at, looks)
		model.PrimaryPart = body
		return model
	end
	local function gun(parent: any, name: string, at: vector): any
		local model = group(parent, name)
		part(model, "Handle", V3(0.6, 1.2, 0.6), at + V3(0, 0.6, 0.8), { Material = "Metal" })
		part(model, "Barrel", V3(0.5, 0.5, 4), at + V3(0, 1, -0.6), { Material = "Metal" })
		return model
	end
	--[[ A loot room: three walls and a gate, a gun and a pile of money in it. Its gate looks along `out`. ]]
	local function lootRoom(
		parent: any,
		name: string,
		gate: string,
		weapon: string,
		money: string,
		at: vector,
		out: number
	): any
		local room = group(parent, name)
		local looks = { Material = "Concrete", Color = RGB(90, 90, 95) }
		part(room, "Floor", V3(24, 0.4, 24), at + V3(0, 0.2, 0), looks)
		wall(room, "Side", at - V3(12, 0, 0), 24, "z", 12, nil, looks)
		wall(room, "Side", at + V3(12, 0, 0), 24, "z", 12, nil, looks)
		wall(room, "Side", at - V3(0, 0, out * 12), 24, "x", 12, nil, looks)
		wall(room, "Side", at + V3(0, 0, out * 12), 24, "x", 12, { { 0, 8, 10 } }, looks)
		part(room, "Roof", V3(26, 1, 26), at + V3(0, 12.5, 0), looks)
		local g = group(room, gate)
		part(g, "Panel", V3(8, 10, 0.6), at + V3(0, 5, out * 12), { Material = "Metal" })
		gun(room, weapon, at + V3(-4, 0.4, -out * 6))
		prop(room, money, V3(3, 1.6, 2), at + V3(5, 1.2, -out * 7), { Color = RGB(80, 140, 70) })
		return room
	end

	local function mast(map: any, at: vector)
		local beacon = group(map, "Finale Beacon")
		for i = 0, 5 do
			part(
				beacon,
				"Mast " .. i,
				V3(2.4 - i * 0.3, 16, 2.4 - i * 0.3),
				at + V3(0, 8 + i * 16, 0),
				{ Material = "Metal" }
			)
			if i % 2 == 1 then
				local light = group(beacon, if i == 1 then "Red Beacon Light" else "Red Beacon Light " .. i)
				part(
					light,
					"Lens",
					V3(1.4, 1.4, 1.4),
					at + V3(0, 16.7 + i * 16, 0),
					{ Material = "Neon", Color = RGB(255, 40, 40) }
				)
				part(light, "Bracket", V3(0.4, 0.4, 2), at + V3(0, 16 + i * 16, 1.6), { Material = "Metal" })
			end
		end
		local hut = group(beacon, "Hut")
		wall(hut, "Hut Wall", at + V3(10, 0, -4), 8, "x", 8, nil, { Material = "Concrete" })
		wall(hut, "Hut Wall", at + V3(14, 0, 0), 8, "z", 8, nil, { Material = "Concrete" })
		wall(hut, "Hut Wall", at + V3(10, 0, 4), 8, "x", 8, { { 0, 4, 7 } }, { Material = "Concrete" })
		part(hut, "Hut Top", V3(10, 0.6, 10), at + V3(10, 8.3, 0), { Material = "Concrete" })
		local switch = group(beacon, "Power Switch")
		part(switch, "Box", V3(1.6, 2.4, 0.6), at + V3(14.8, 4, 4.8), { Material = "Metal" })
		part(
			switch,
			"Lever",
			V3(0.3, 1, 0.3),
			at + V3(14.8, 4.4, 5.3),
			{ Material = "Metal", Color = RGB(200, 40, 40) }
		)
	end

	-- ── the towns ───────────────────────────────────────────────────────────

	--[[ A street along x with houses on both sides and a yard behind them. Returns what the maps have in common. ]]
	local function town(id: string, houses: number, options: any): any
		local map = I.make("Model", nil, id)
		local half = 260
		part(
			map,
			"Baseplate",
			V3(half * 2, 4, half * 2),
			V3(0, -2, 0),
			{ Material = "Grass", Color = RGB(70, 90, 50) }
		)
		part(
			map,
			"Street",
			V3(half * 2 - 20, 0.2, 30),
			V3(0, 0.1, 0),
			{ Material = "Asphalt", Color = RGB(60, 60, 62) }
		)
		part(map, "Cross Street", V3(24, 0.2, half * 2 - 20), V3(20, 0.12, 0), { Material = "Asphalt" })
		for _, edge in
			{
				{ V3(half * 2, 30, 2), V3(0, 15, -half) },
				{ V3(half * 2, 30, 2), V3(0, 15, half) },
				{ V3(2, 30, half * 2), V3(-half, 15, 0) },
				{ V3(2, 30, half * 2), V3(half, 15, 0) },
			}
		do
			part(map, "Wall", edge[1], edge[2], { Material = "Concrete" })
		end
		local buildings = group(map, "Buildings")
		local doors = {}
		for i = 1, houses do
			local row = (i - 1) // 2
			local side = if i % 2 == 1 then 1 else -1
			local x = -190 + row * 68
			if math.abs(x - 20) < 34 then
				x += 40
			end
			local at = V3(x, 0, -side * 40)
			house(buildings, "House " .. i, at, V3(32, 13, 26), side)
			table.insert(doors, at)
		end
		for i = -4, 4 do
			lamp(map, V3(i * 52, 0, 19))
		end
		car(map, V3(-60, 0, 7), 0.4)
		car(map, V3(70, 0, -7), 1.9)
		car(map, V3(150, 0, 5), 0.1)

		local route = {}
		for i = 0, 10 do
			table.insert(route, V3(-210 + i * 42, 0.2, 0))
		end
		local side, pads = {}, {}
		for i = 0, 11 do
			local z = if i % 2 == 0 then 78 else -78
			table.insert(side, V3(-200 + i * 36, 0, z))
		end
		for i = 0, 3 do
			local a = i * math.pi / 2 + 0.6
			table.insert(pads, route[1] + V3(math.cos(a) * 22 + 12, 0, math.sin(a) * 12))
		end
		for i = 1, 14 do
			table.insert(pads, V3(-190 + i * 27, 0.2, if i % 2 == 0 then 13 else -13))
		end
		nodes(map, route, side, pads)
		local inside = {}
		for i, at in doors do
			inside[i] = at + V3(4, 0.4, 0)
		end
		items(map, inside)
		crates(map, {
			V3(-150, 0, 22),
			V3(-80, 0, -22),
			V3(-20, 0, 22),
			V3(60, 0, -22),
			V3(120, 0, 22),
			V3(190, 0, -22),
		})
		local spawn =
			part(map, "SpawnLocation", V3(8, 0.4, 8), route[1] + V3(0, 0, 0), { class = "SpawnLocation" })
		spawn.Enabled = true
		if options.loose then
			local d = group(map, "Destructibles", "Folder")
			for i = 1, 4 do
				part(
					d,
					"Crate " .. i,
					V3(3, 3, 3),
					V3(-120 + i * 30, 1.5, 24),
					{ Material = "Wood", Anchored = false }
				)
			end
			local b = group(map, "Barricades", "Folder")
			part(b, "Planks", V3(6, 7, 0.6), V3(-190, 4, -27 + 0.0), { Material = "WoodPlanks" })
		end
		return map, doors
	end

	function M.Zombieville(): any
		local map = town("Zombieville", 12, { loose = true })
		local puzzle = group(map, "Puzzle", "Folder")
		for i, at in { V3(-150, 0, 88), V3(-70, 0, -90), V3(10, 0, 90), V3(90, 0, -92), V3(180, 0, 86) } do
			local g = group(puzzle, "Generator " .. i)
			part(g, "Body", V3(5, 4, 3), at + V3(0, 2, 0), { Material = "Metal", Color = RGB(180, 150, 40) })
			part(g, "Panel", V3(2, 1.4, 0.3), at + V3(0, 3, -1.6), { Material = "SmoothPlastic" })
		end
		lootRoom(map, "Lootroom", "Lootroom Gate", "Tesla Rifle", "Dollar Stackpile", V3(150, 0, 120), -1)
		mast(map, V3(-60, 0, 150))
		return map
	end

	function M.Clinton(): any
		local map = town("Clinton", 14, {})
		local puzzle = group(map, "Puzzle", "Folder")
		local shop = V3(-120, 0, 130)
		local room = group(map, "Fried Chicken")
		local looks = { Material = "Brick", Color = RGB(160, 30, 30) }
		part(room, "Floor", V3(60, 0.4, 40), shop + V3(0, 0.2, 0), { Material = "Marble" })
		wall(room, "Shop Wall", shop - V3(0, 0, 20), 60, "x", 13, { { 0, 8, 9 } }, looks)
		wall(room, "Shop Wall", shop + V3(0, 0, 20), 60, "x", 13, nil, looks)
		wall(room, "Shop Wall", shop - V3(30, 0, 0), 40, "z", 13, nil, looks)
		wall(room, "Shop Wall", shop + V3(30, 0, 0), 40, "z", 13, nil, looks)
		wall(room, "Shop Wall", shop + V3(10, 0, 0), 40, "z", 13, { { 0, 6, 9 } }, looks)
		part(room, "Roof", V3(62, 1, 42), shop + V3(0, 13.5, 0), looks)
		local code = group(puzzle, "KFC Code Door")
		part(code, "Door", V3(1, 9, 6), shop + V3(10, 4.9, 0), { Material = "Metal" })
		part(code, "Keypad", V3(0.4, 1.4, 1), shop + V3(9.2, 5, 5), { Material = "SmoothPlastic" })
		prop(puzzle, "Clipboard", V3(1.2, 0.2, 1.6), V3(-190, 3.4, -45))
		prop(puzzle, "House Number", V3(2.4, 1.4, 0.2), CF.new(-88, 6, -26.2))
		prop(puzzle, "ID Card", V3(0.9, 0.1, 0.6), V3(30, 0.3, 100))
		prop(puzzle, "Note", V3(1, 1, 0.1), CF.new(120, 5, 26.2))
		gun(room, "Flamethrower", shop + V3(20, 0.4, 6))
		prop(room, "Dollar Stockpile", V3(3, 1.6, 2), shop + V3(22, 1.2, -8), { Color = RGB(80, 140, 70) })
		mast(map, V3(60, 0, -160))
		part(map, "Helicopter Pad", V3(40, 0.4, 40), V3(130, 0.2, -180), { Material = "Concrete" })
		part(map, "Gunsmith Bench", V3(6, 3, 2.5), CF.new(-196, 1.5, 24) * CF.Angles(0, math.pi, 0))
		for i, at in { V3(-60, 0, 80), V3(60, 0, 90), V3(150, 0, 80) } do
			part(map, "Light Tower Spot " .. i, V3(2, 1, 2), at + V3(0, 0.5, 0), { CanCollide = false })
		end
		return map
	end

	function M.Crossroads(): any
		local map = town("Crossroads", 8, { loose = true })
		for i, at in { V3(-150, 0, 90), V3(-40, 0, -100), V3(110, 0, 100), V3(190, 0, -90) } do
			local b = group(map, "Beacon " .. i)
			part(b, "Bowl", V3(4, 3, 4), at + V3(0, 1.5, 0), { Material = "Rock" })
			local light = part(b, "Light", V3(2, 2, 2), at + V3(0, 4, 0), { Material = "Neon" })
			I.make("PointLight", light, "PointLight")
		end
		local temple = group(map, "LostTemple")
		part(temple, "Pillar", V3(4, 20, 4), V3(-30, 10, 160), { Material = "Rock" })
		lootRoom(
			temple,
			"Crossroads Lootroom",
			"Gate",
			"NostalgicPump",
			"Dollar Stackpile",
			V3(20, 0, 180),
			-1
		)
		local music = I.make("Sound", map, "Music")
		music.SoundId = "rbxassetid://1"
		music.Looped = true
		-- Parts that stand on their own, not anchored, as that map has them.
		local tower = group(map, "Tower")
		for i = 0, 2 do
			part(tower, "Block", V3(6, 6, 6), V3(-100, 3 + i * 6, 130), { Anchored = false })
		end
		return map
	end

	function M.Backrooms(): any
		local map = I.make("Model", nil, "Backrooms")
		local cells, size, height = 11, 30, 14
		local half = cells * size / 2
		part(
			map,
			"Floor",
			V3(half * 2, 4, half * 2),
			V3(0, -2, 0),
			{ Material = "Fabric", Color = RGB(170, 150, 80) }
		)
		part(map, "Ceiling", V3(half * 2, 1, half * 2), V3(0, height + 0.5, 0), { Material = "Plaster" })
		local walls = group(map, "Walls")
		local looks = { Material = "Wood", Color = RGB(200, 185, 110) }
		for _, edge in
			{
				{ V3(0, 0, -half), "x" },
				{ V3(0, 0, half), "x" },
				{ V3(-half, 0, 0), "z" },
				{ V3(half, 0, 0), "z" },
			}
		do
			wall(walls, "section", edge[1], half * 2, edge[2], height, nil, looks)
		end
		-- The same maze every time: a passage in most walls, and none where it would shut a room.
		local random = T.Random.new(41)
		for i = 0, cells - 1 do
			for j = 0, cells - 1 do
				local x, z = -half + (i + 0.5) * size, -half + (j + 0.5) * size
				if i < cells - 1 then
					local kind = random:NextNumber()
					local doors = if kind < 0.35
						then { { 0, 22, 14 } }
						elseif kind < 0.8 then { { random:NextNumber(-7, 7), 7, 10 } }
						else nil
					if doors or j % 3 ~= 0 then
						wall(
							walls,
							"section",
							V3(x + size / 2, 0, z),
							size,
							"z",
							height,
							doors or { { 0, 7, 10 } },
							looks
						)
					end
				end
				if j < cells - 1 then
					local kind = random:NextNumber()
					local doors = if kind < 0.35
						then { { 0, 22, 14 } }
						elseif kind < 0.8 then { { random:NextNumber(-7, 7), 7, 10 } }
						else nil
					if doors or i % 3 ~= 0 then
						wall(
							walls,
							"section",
							V3(x, 0, z + size / 2),
							size,
							"x",
							height,
							doors or { { 0, 7, 10 } },
							looks
						)
					end
				end
				if (i + j) % 2 == 0 then
					local tube =
						part(map, "Light Panel", V3(6, 0.3, 3), V3(x, height - 0.2, z), { Material = "Neon" })
					I.make("SurfaceLight", tube, "SurfaceLight")
				end
			end
		end
		local function cell(i: number, j: number): vector
			return V3(-half + (i + 0.5) * size, 0, -half + (j + 0.5) * size)
		end
		local puzzle = group(map, "Puzzle", "Folder")
		for i, at in { cell(2, 7), cell(5, 2), cell(8, 8), cell(9, 3) } do
			local box = group(puzzle, "Fuse Box " .. i)
			part(box, "Fuse Box 2", V3(1, 4, 3), at + V3(-9, 5, 0), { Material = "Metal" })
			part(
				box,
				"Light",
				V3(0.4, 0.6, 0.6),
				at + V3(-8.4, 7.5, 0),
				{ Material = "Neon", Color = RGB(255, 60, 60) }
			)
		end
		for i, at in { cell(1, 3), cell(4, 8), cell(7, 1), cell(9, 9) } do
			local clue = group(puzzle, "Clue " .. i)
			part(clue, "Paper", V3(2, 1.6, 0.2), CF.new(at + V3(0, 5, -9)))
		end
		-- The loot room is a place of its own that a door takes one to.
		local room = group(map, "Backrooms Lootroom")
		local off = V3(half + 60, 0, 0)
		part(room, "Room Floor", V3(30, 4, 30), off - V3(0, 2, 0), looks)
		part(room, "Ceiling", V3(30, 1, 30), off + V3(0, 14.5, 0), looks)
		for _, edge in
			{ { V3(0, 0, -15), "x" }, { V3(0, 0, 15), "x" }, { V3(-15, 0, 0), "z" }, { V3(15, 0, 0), "z" } }
		do
			wall(room, "Side", off + edge[1], 30, edge[2], 14, nil, looks)
		end
		local door = cell(10, 5) + V3(13.6, 0, 0)
		local exit = group(room, "Exit Door 1")
		part(exit, "Leaf", V3(0.6, 9, 5), door + V3(0, 4.5, 0), { Material = "Metal" })
		local boards = group(room, "Wooden Boards")
		for i = 1, 3 do
			part(boards, "Board", V3(0.4, 1, 7), door + V3(-0.8, i * 2.4, 0), { Material = "WoodPlanks" })
		end
		part(
			room,
			"Lootroom Teleport",
			V3(4, 1, 4),
			off + V3(0, 0.5, 8),
			{ CanCollide = false, Transparency = 1 }
		)
		local back = group(room, "Exit Door 2")
		part(back, "Leaf", V3(5, 9, 0.6), off + V3(0, 4.5, 14), { Material = "Metal" })
		part(
			room,
			"Lootroom Exit",
			V3(4, 1, 4),
			cell(10, 5) + V3(0, 0.5, 0),
			{ CanCollide = false, Transparency = 1 }
		)
		gun(room, "FlintLock", off + V3(-6, 0, -6))
		prop(room, "Dollar Stackpile", V3(3, 1.6, 2), off + V3(6, 0.8, -7), { Color = RGB(80, 140, 70) })
		-- What the game made of a map with walls between everything: a route that turns.
		local route = {}
		for i = 0, 10 do
			table.insert(route, cell(i, 5))
		end
		local side, pads, inside = {}, {}, {}
		for i = 0, 10 do
			table.insert(side, cell(i, if i % 2 == 0 then 8 else 2))
			table.insert(pads, cell(i, if i % 2 == 0 then 4 else 6) + V3(4, 0, 3))
			table.insert(inside, cell(i, if i % 2 == 0 then 1 else 9))
		end
		nodes(map, route, side, pads)
		items(map, inside)
		crates(map, { cell(0, 8), cell(2, 2), cell(4, 6), cell(6, 9), cell(8, 1), cell(10, 8) })
		local spawn =
			part(map, "SpawnLocation", V3(8, 0.4, 8), route[1] + V3(0, 0.2, 0), { class = "SpawnLocation" })
		spawn.Enabled = true
		local hum = I.make("Sound", map, "Hum")
		hum.SoundId = "rbxassetid://2"
		hum.Looped = true
		return map
	end

	--[[ A ground and nothing else. ]]
	function M.bare(id: string): any
		local map = I.make("Model", nil, id)
		part(map, "Ground", V3(400, 4, 400), V3(0, -2, 0), { Material = "Concrete" })
		part(map, "Block", V3(20, 10, 20), V3(60, 5, 40), { Material = "Concrete" })
		return map
	end

	M.IDS = { "Zombieville", "Clinton", "Crossroads", "Backrooms" }

	-- ── the owner's models, when assets=true ────────────────────────────────

	--[[ A model of the right name for every weapon and every infected: no shapes worth looking at, but the way
	     the game goes when the folders are filled is another one than with its own grey boxes. ]]
	function M.assets(G: any, newBody: any)
		local services = G.services
		local storage = services.ServerStorage
		local assets = group(storage, "Assets", "Folder")
		local weapons = group(assets, "Weapons", "Folder")
		for id, definition in G.lib("Config/WeaponConfig").all() do
			local tool = definition.nativeTool == true
			local model = I.make(if tool then "Tool" else "Model", nil, definition.modelName or id)
			local grip = part(model, "Handle", V3(0.4, 1.2, 0.5), V3(0, 0, 0), { Anchored = false })
			local body = part(model, "Barrel", V3(0.3, 0.5, 3.4), V3(0, 0.7, -1), { Anchored = false })
			local magazine = part(model, "Magazine", V3(0.3, 1, 0.5), V3(0, 0, -0.8), { Anchored = false })
			for _, other in { body, magazine } do
				local weld = I.make("WeldConstraint", nil, "Weld")
				weld.Part0, weld.Part1 = grip, other
				I.setParent(weld, grip)
			end
			I.setParent(model, weapons)
		end
		local infected = group(assets, "Infected", "Folder")
		for kind, definition in G.lib("Config/InfectedConfig").all() do
			local folder = group(infected, definition.modelFolder or kind, "Folder")
			for i = 1, 2 do
				local body = newBody(kind .. " " .. i, CF.new(0, 3, 0))
				local script = I.make("Script", body, "Animate")
				I.rare(script).source = 'error("a script of a free model ran")'
				I.setParent(body, folder)
			end
		end
		return assets
	end

	return M
end
