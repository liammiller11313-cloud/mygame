--[[
	tear_wild — the map's own wood (Level/WildWood), with its switch turned on for this test only: of a door, a house
	wall, a floor, a bed, a crate, the gate of a loot room, a door that is tagged to stay and a door with nothing
	behind it, one door goes, and in the next round every property of every part is what it was. With the switch as
	the game ships it, nothing goes at all.

	BarricadeService:add belongs to the part about boards. Where it is not there yet, a small one stands in for it.
]]

-- A refusal is believed so long (WildWood), and a second more.
local BELIEVED = 9

return {
	seconds = 1500,
	config = { studio = true, maps = "bare" },
	run = function(S)
		local checks = S.use("checks")
		local core = S.G.core
		local T, new = core.T, core.I.Instance.new
		local V3, CF = T.Vector3, T.CFrame
		local Attributes, Classic = S.lib("Net/Attributes"), S.lib("Config/ClassicConfig")
		local tags = S.G.game:GetService("CollectionService")
		local clients = S.round({ map = "Clinton", players = 1, difficulty = "Easy" })
		S.ready(clients)
		local ana = clients[1]
		S.expect(checks.switch("God:on"))
		local infected, barricades = S.service("InfectedService"), S.service("BarricadeService")
		local spawn = infected.spawn
		infected.spawn = function()
			return nil
		end
		infected:despawnAll()
		if not barricades.add then
			S.log("no BarricadeService:add in this tree: a folder of its own stands in for it")
			barricades.add = function(self, part, health)
				part:SetAttribute(Attributes.Barricade.MaxHealth, health)
				part:SetAttribute(Attributes.Barricade.Health, health)
				return true
			end
		end

		local root = S.service("MapService"):getCurrentRoot()
		local Wild = S.module("Level/WildWood")
		local parts, before = {}, {}
		local FIELDS =
			{ "Size", "Transparency", "CanCollide", "CanQuery", "CanTouch", "Anchored", "Material", "Color" }
		local function put(name, size, frame, material, parent)
			local p = new("Part")
			p.Name, p.Size, p.CFrame, p.Anchored = name, size, frame, true
			p.Material = material or "Wood"
			p.Parent = parent or root
			parts[name] = p
			return p
		end
		-- Each stands alone, 20 studs from the next, and a body in front of it looks east.
		local function row(i)
			return CF.new(-60, 0, -150 + i * 20)
		end
		put("Door", V3.new(0.4, 7, 4), row(0) * CF.new(0, 3.5, 0))
		put("HouseWall", V3.new(1, 12, 24), row(1) * CF.new(0, 6, 4) * CF.new(0, 0, -4))
		put("Floor", V3.new(8, 0.5, 5), row(3) * CF.new(0, 2.6, 0))
		put("Bed", V3.new(4, 2, 7), row(4) * CF.new(0, 2, 0))
		local crates = new("Folder")
		crates.Name = "Destructibles"
		crates.Parent = root
		put("Crate", V3.new(1, 4, 4), row(5) * CF.new(0, 2, 0), "Wood", crates)
		put("Room", V3.new(0.5, 7, 5), row(6) * CF.new(0, 3.5, 0))
		tags:AddTag(parts.Room, "FL_VaultDoor")
		put("Kept", V3.new(0.4, 7, 4), row(7) * CF.new(0, 3.5, 0))
		tags:AddTag(parts.Kept, Classic.Wild.KeepTag)
		-- A door on a balcony: the ground behind it is forty studs down.
		put("Balcony", V3.new(10, 1, 8), row(8) * CF.new(-5, 39.5, 0), "Concrete")
		put("DoorToNowhere", V3.new(0.4, 7, 4), row(8) * CF.new(-0.2, 43.5, 0))
		-- A wooden door with a brick wall right behind it is no way either.
		put("Blind", V3.new(0.4, 7, 4), row(9) * CF.new(0, 3.5, 0))
		put("Brick", V3.new(1, 10, 8), row(9) * CF.new(1.2, 5, 0), "Brick")
		for name, p in parts do
			before[name] = {}
			for _, field in FIELDS do
				before[name][field] = p[field]
			end
		end
		S.service("DestructionService"):restoreAll()
		S.wait(0.2)

		local function offerAll()
			local went = {}
			for name, p in parts do
				local high = if name == "DoorToNowhere" then 43 else 3
				local from = V3.new(-63, high, p.Position.Z)
				if name == "Floor" or name == "Bed" then
					from = V3.new(-65.5, 3, p.Position.Z)
				end
				if name ~= "Balcony" and name ~= "Brick" and Wild.offer(from, from + V3.new(20, 0, 0)) then
					table.insert(went, name)
				end
			end
			table.sort(went)
			return table.concat(went, " ")
		end

		S.expect(offerAll() == "", "with the switch off something goes")
		local real = Classic.isOn
		Classic.isOn = function(part)
			return part == "Wild" and Classic.isClassic() or real(part)
		end
		local went = offerAll()
		S.expect(went == "Door", "what goes: %s", went)
		S.expect(parts.Door:GetAttribute(Attributes.Barricade.Health) ~= nil, "the door is not armed")

		-- The switch on, a body that stands before that door, and somebody behind it.
		if barricades.getStandingCount and barricades.remove then
			-- A house with no other way in, and the door as it was before anybody asked.
			barricades:restore()
			S.wait(BELIEVED)
			local house = new("Folder")
			house.Parent = root
			for _, wall in
				{
					{ V3.new(1, 12, 7), CF.new(0, 6, -5.5) },
					{ V3.new(1, 12, 7), CF.new(0, 6, 5.5) },
					{ V3.new(16, 12, 1), CF.new(8, 6, -8.5) },
					{ V3.new(16, 12, 1), CF.new(8, 6, 8.5) },
					{ V3.new(1, 12, 18), CF.new(16, 6, 0) },
				}
			do
				local p = new("Part")
				p.Size, p.CFrame, p.Anchored, p.Material = wall[1], row(0) * wall[2], true, "Concrete"
				p.Parent = house
			end
			S.expect(parts.Door:GetAttribute(Attributes.Barricade.Health) == nil, "the door stays armed")
			ana.place(vector.create(-48, 0.2, -150))
			S.wait(1)
			local body = spawn(infected, "Common", V3.new(-72, 0, -150))
			local brain = infected:getBrain(body)
			brain:setTarget(ana.body())
			S.till(function()
				return not parts.Door.CanCollide
			end, 60, "the door comes down")
			S.till(function()
				return brain.root.Position.X > -58
			end, 12, "and it comes through")
		end
		infected:despawnAll()
		barricades:restore()
		S.wait(0.5)
		for name, p in parts do
			for _, field in FIELDS do
				S.expect(p[field] == before[name][field], "%s: %s is %s now", name, field, tostring(p[field]))
			end
		end
		if barricades.remove then
			S.expect(
				parts.Door:GetAttribute(Attributes.Barricade.Health) == nil,
				"the door is armed in the next round"
			)
			S.expect(not tags:HasTag(parts.Door, "FL_Barricade"), "and still tagged")
		end
		Classic.isOn = real
	end,
}
