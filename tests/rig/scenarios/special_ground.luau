--[[
	special_ground — a floor of its own, high above the map, for the scenarios about the LAMPLIGHTER and the FOURTH OF
	JULY: walls that are put up where they are wanted, bodies that stand still, one shot at a time. No scenario itself.

	    local ground = loadchunk(readfile(S.opt("tree") .. "/tests/rig/scenarios/special_ground.luau"), "=special_ground")()(S)
	    local G = ground(ana)          -- with a round on and somebody in it
	    G.part("Wall", size, at)       -- `at` from the middle of the floor
	    G.stand(ana, at, toward)       -- feet there, looking there
	    G.hand(ana, "Lamplighter")     -- given, drawn and ready
	    G.shoot(ana, at)               -- one shot at a place, straight, and whether it came out
	    G.flames("wall")               -- the flames there are, all of them or those on something
	    G.body("Common", at)           -- one that stands where it is put
]]

return function(S)
	return function(c)
		local T, I = S.G.core.T, S.G.core.I
		local Vector3, CFrame = T.Vector3, T.CFrame
		local Weapons, Attributes = S.lib("Config/WeaponConfig"), S.lib("Net/Attributes")
		local Tags = S.G.game:GetService("CollectionService")
		local infected, inventory = S.service("InfectedService"), S.service("InventoryService")
		local FA = Attributes.Flame
		local G = { V = Vector3.new }
		G.base = c.root().Position + Vector3.new(0, 180, 0)
		G.home = I.Instance.new("Folder")
		G.home.Name = "SpecialGround"
		-- In the map, or nothing on it can be broken.
		G.home.Parent = S.service("MapService"):getCurrentRoot() or S.world()

		function G.part(name: string, size: any, at: any, material: any?): any
			local made = I.Instance.new("Part")
			made.Name = name
			made.Size = size
			made.Position = G.base + at
			made.Anchored = true
			if material then
				made.Material = material
			end
			made.Parent = G.home
			return made
		end
		G.floor = G.part("Floor", Vector3.new(400, 1, 240), Vector3.new(0, -0.5, 0))

		function G.stand(who, at: any, toward: any?)
			local spot = G.base + at + Vector3.new(0, 3.2, 0)
			who.body():PivotTo(CFrame.lookAt(spot, spot + (toward or Vector3.new(1, 0, 0))))
			who.root().AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			S.wait(0.3)
		end

		function G.hand(who, id: string, magazine: number?, reserve: number?)
			local slot = Weapons.get(id).slot
			-- Another one first, or it is the same gun with what it has left.
			inventory:giveWeapon(who.player, if slot == "Primary" then "M4A1" else "M1911A1")
			inventory:giveWeapon(who.player, id, magazine, reserve)
			who.switch(slot)
			S.wait(1.2)
			who.nextShot = 0
		end

		local seeds = S.lib("Util/ShotPattern")
		--[[ What a client sends for one shot, with nothing of its own added: `at` from the middle of the floor. ]]
		function G.send(who, id: string, way: any, origin: any?, more: any?)
			who.shots = (who.shots or 0) + 1
			local message = {
				origin = origin or who.eye(),
				direction = way,
				seed = seeds.seedFor(who.get("Player", "ShotSeed") or 0, who.shots),
				clientTime = S.G.core.S.epoch + S.now(),
				weaponId = id,
			}
			for name, value in more or {} do
				message[name] = value
			end
			who.fire("FireWeapon", message)
		end
		function G.shoot(who, at: any): boolean
			local definition = who.weapon()
			local slot = definition.slot
			local before = who.get("Loadout", slot .. "Ammo")
			local way = G.base + at - who.eye()
			G.send(who, definition.id, way / way.Magnitude)
			S.wait(0.1)
			return (who.get("Loadout", slot .. "Ammo") or 0) < before
		end

		function G.flames(on: string?): { any }
			local out = {}
			for _, part in Tags:GetTagged(Attributes.FlameTag) do
				if
					on == nil
					or part:GetAttribute(FA.On) == on
					or (on == "air" and part:GetAttribute(FA.On) == nil)
				then
					table.insert(out, part)
				end
			end
			return out
		end
		function G.out()
			S.service("FlameService"):clearAll()
			S.wait(0.1)
		end

		function G.clear()
			for _, body in S.K.infected() do
				body.model:Destroy()
			end
			S.wait(0.3)
		end

		--[[ One that stands where it is put. `free` true: it does what it does. ]]
		function G.body(kind: string, at: any, free: boolean?): any
			local body = infected:spawn(kind, G.base + at + Vector3.new(0, 3, 0))
			if not body then
				S.fail("no %s", kind)
				return nil
			end
			local root = body:FindFirstChild("HumanoidRootPart")
			if not free then
				root.Anchored = true
			end
			body:PivotTo(CFrame.new(G.base + at + Vector3.new(0, 3.1, 0)))
			return body
		end
		function G.health(body: any): number
			local humanoid = body:FindFirstChildOfClass("Humanoid")
			return if humanoid then humanoid.Health else 0
		end
		function G.burns(body: any): boolean
			return body:GetAttribute(Attributes.Infected.Burning) == true
		end
		return G
	end
end
