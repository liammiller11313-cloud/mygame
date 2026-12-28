--[[
	special_horde — the second measuring, beside special_fair: a horde that walks. Those there stand still and apart; here
	they run at whoever shoots, close together, as they do in a round, which is where a blast and a flame on the floor are
	worth the most. Eighteen of them at any time for a minute, a third of them Reinforced or Riot, against one player who
	stands there, misses as the usual one does, shoves what is close and does not fire a rocket at their own feet if there
	is another choice. It counts who fell in the minute, how many until nothing was left to shoot with, and what the
	player lost. docs/WEAPON_BALANCE.md says what came of it.

	  guns=UMP45,M4A1    these
	  way=door           through a doorway eight studs wide, or `open` (they come from everywhere in front), or `both`
	  alive=18           how many of them there are at any time
	  set=...            other numbers, as special_fair takes them
	  check=1            only the two, and it fails when one of them does more than its place allows
]]

local USUAL = { hits = 0.45, head = 0.125, clicks = 5.5 }
local GOOD = { hits = 0.65, head = 0.34, clicks = 7 }
-- The most of them that may fall in the minute, for `check`: see the table in the document.
local MOST = { Lamplighter = { open = 68, door = 68 }, FourthOfJuly = { open = 62, door = 62 } }

local special, five: any
return {
	seconds = 60000,
	cpu = 3000,
	config = { studio = true, hz = 20 },
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		special = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		special.on = true
		five = loadchunk(readfile(folder .. "guns_lib.luau"), "=guns_lib")()(S)
		five.on = true
	end,
	run = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		local checks = S.use("checks")
		local Weapons, Attributes = S.lib("Config/WeaponConfig"), S.lib("Net/Attributes")
		local player = if S.opt("player", "usual") == "good" then GOOD else USUAL
		local dice = S.G.core.T.Random.new(S.opt("seed", 1))
		local ids = {}
		for id in string.gmatch(S.opt("guns", "Lamplighter,FourthOfJuly"), "%w+") do
			table.insert(ids, id)
		end
		local ways = if S.opt("way", "both") == "both" then { "open", "door" } else { S.opt("way") }

		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
		local ana = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 300, "the first wave")
		S.expect(checks.switch("Calm:on"))
		for path, value in string.gmatch(S.opt("set", ""), "([%w%.]+):([%d%.]+)") do
			local place, last = Weapons.Definitions, nil
			for name in string.gmatch(path, "%w+") do
				place, last = if last then place[last] else place, name
			end
			place[last] = tonumber(value)
		end
		local G = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)(ana)
		local V = G.V
		G.clear()
		checks.switch("Calm:off")
		local inventory, infected = S.service("InventoryService"), S.service("InfectedService")
		local survivors = S.service("SurvivorService")
		S.service("RoundService")._step = function() end
		infected._trackMaroon = function()
			return false
		end
		local ours, spawn = false, infected.spawn
		infected.spawn = function(self, ...)
			return if ours then spawn(self, ...) else nil
		end
		local function dead(body: any): boolean
			return not body.Parent or body:GetAttribute(Attributes.Infected.IsDead) == true
		end
		local shots = 0
		S.service("BallisticsService").fired:connect(function(who)
			if who == ana.player then
				shots += 1
			end
		end)

		local function one(id: string, way: string): (number, number, number, number)
			G.out()
			G.clear()
			local walls = {}
			if way == "door" then
				table.insert(walls, G.part("Left", V(1, 14, 60), V(26, 7, -34)))
				table.insert(walls, G.part("Right", V(1, 14, 60), V(26, 7, 34)))
			end
			G.stand(ana, V(0, 0, 0))
			local definition = Weapons.get(id)
			inventory:giveWeapon(ana.player, if definition.slot == "Primary" then "M4A1" else "M1911A1")
			inventory:giveWeapon(ana.player, id)
			ana.switch(definition.slot)
			S.till(function()
				return ana.weapon() and ana.weapon().id == id
			end, 5, id .. " is in the hand")
			S.wait(1.2)
			ana.nextShot, ana.nextReload = 0, 0
			ana.fire("SetAimState", true)
			S.wait(0.4)
			shots = 0
			local bodies: { any } = {}
			local killed, minute, lost, clicked, shoved = 0, nil, 0, 0, 0
			local from, dry = S.now(), nil
			local blast = (definition.blastRadius or 0) > 0
			local endless = definition.reserveMax < 0
			-- A beat between one target and the next, as people have it.
			local target: any = nil
			local since = 0
			while S.now() - from < 150 do
				for index = #bodies, 1, -1 do
					if dead(bodies[index]) then
						table.remove(bodies, index)
						killed += 1
					end
				end
				if S.now() - from >= 60 then
					minute = minute or killed
					if endless then
						break
					end
				end
				while #bodies < S.opt("alive", 18) do
					local at = V(dice:NextNumber(58, 74), 0, dice:NextNumber(-22, 22))
					ours = true
					local body = G.body("Common", at, true)
					ours = false
					if not body then
						break
					end
					local roll = dice:NextNumber()
					if roll > 0.68 then
						local humanoid = body:FindFirstChildOfClass("Humanoid")
						humanoid.MaxHealth = if roll > 0.89 then 160 else 100
						humanoid.Health = humanoid.MaxHealth
					end
					table.insert(bodies, body)
				end
				-- What it cost, and she is whole again.
				local health = ana.get("Player", "Health") or 100
				if health < 100 then
					lost += 100 - health
					survivors:heal(ana.player, 200, false, nil)
				end
				if not endless and shots >= definition.magSize + definition.reserveMax then
					dry = dry or S.now()
					if S.now() - dry > 9 and minute then
						break
					end
				else
					local eye = ana.eye()
					local close, best, worth = 0, nil, -math.huge
					for _, body in bodies do
						local root = body:FindFirstChild("HumanoidRootPart")
						if not root or dead(body) then
							continue
						end
						local far = (root.Position - eye).Magnitude
						if far < 6 then
							close += 1
						end
						if far > 60 or not S.K.sees(ana, root.Position) then
							continue
						end
						local value = -far
						if blast then
							-- Where most of them are, and not in front of one's own feet.
							for _, other in bodies do
								local spot = other:FindFirstChild("HumanoidRootPart")
								if spot and (spot.Position - root.Position).Magnitude < 9 then
									value += 12
								end
							end
							if far < 13 then
								value -= 200
							end
						elseif definition.flame and G.burns(body) then
							value -= 100
						end
						if value > worth then
							best, worth = body, value
						end
					end
					if close >= 2 and S.now() - shoved > 1.2 then
						shoved = S.now()
						ana.shove()
					end
					if best ~= target then
						if target == nil or dead(target) or not definition.flame then
							since = S.now()
						end
						target = best
					end
					if
						best
						and S.now() - since > 0.18
						and (definition.fireMode == "Auto" or S.now() - clicked >= 1 / player.clicks)
					then
						local chest = best:FindFirstChild("UpperTorso")
							or best:FindFirstChild("HumanoidRootPart")
						local aim = chest.Position
						local spread = (definition.pellets or 1) > 1
						if
							dice:NextNumber()
							< (if spread then math.min(player.hits * 1.6, 1) else player.hits)
						then
							if dice:NextNumber() < player.head and best:FindFirstChild("Head") then
								aim = best.Head.Position
							end
						else
							local side = if dice:NextNumber() < 0.5 then -1 else 1
							aim += V(0, dice:NextNumber(-1.5, 1.5), side * dice:NextNumber(2, 4))
						end
						local flies = definition.projectile
						if flies and flies.gravity and definition.flame then
							local takes = (V(aim.X - eye.X, 0, aim.Z - eye.Z).Magnitude - 2.5) / flies.speed
							aim += V(0, 0.5 * 196.2 * (definition.flame.weight or 1) * takes * takes, 0)
						end
						if ana.ammo() <= 0 and not ana.get("Loadout", "IsReloading") then
							ana.reload()
						end
						if ana.shoot(aim) then
							clicked = S.now()
						end
					end
				end
				S.wait(0)
			end
			local seconds = (dry or S.now()) - from
			for _, wall in walls do
				wall:Destroy()
			end
			return minute or killed, killed, lost, seconds
		end

		for _, id in ids do
			for _, way in ways do
				local minute, all, lost, seconds = one(id, way)
				print(string.format("ROW %s\t%s\t%d\t%d\t%.0f\t%.0f", id, way, minute, all, lost, seconds))
				if S.opt("check") then
					S.expect(minute <= MOST[id][way], "%s, %s: %d fell in the first minute", id, way, minute)
					S.expect(minute >= 12, "%s, %s: only %d fell in the first minute", id, way, minute)
				end
			end
		end
	end,
}
