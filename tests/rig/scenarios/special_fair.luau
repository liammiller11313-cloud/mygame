--[[
	special_fair — what every gun does, measured on the server with real shots, beside the LAMPLIGHTER and the FOURTH OF
	JULY: how long somebody needs for a Common, for five that stand together, for each special and for a Tank, and how
	far everything they carry goes against a horde that does not end. docs/WEAPON_BALANCE.md has the table.

	  guns=UMP45,M4A1   only these (all that are sold for Dollars, and the two)
	  part=1/12        every twelfth of them, for as many runs. (The table is from one gun a run: the later ones
	                   of a run do not meet the same dice)
	  check=1          only the two, and it fails when one of them has left the place the table gives it
	  times=6          how often each fight is fought (6)
	  set=Lamplighter.flame.lights:3;FourthOfJuly.blastDamage:130     other numbers, to try them
	  player=good       a good player instead of a usual one; both are scripts/weapon_balance.py's

	The bodies stand still, 14 to 24 studs away, with a wall behind them, so read one gun against another and not for
	what a round will bring. Whoever holds a gun that sets things on fire shoots at what does not burn yet.
]]

local PLAYERS = {
	usual = { hits = 0.45, head = 0.125, clicks = 5.5 },
	good = { hits = 0.65, head = 0.34, clicks = 7 },
}

--[[ Between what the two may stand, with room for other dice: seconds for five Commons and for a Charger, and how many
     fall in the first minute. The best of all the others brings down about 40. ]]
local PLACES = {
	Lamplighter = { five = { 3, 9 }, charger = { 8, 16 }, minute = { 28, 42 } },
	FourthOfJuly = { five = { 0, 5 }, charger = { 7, 34 }, minute = { 5, 18 } },
}

local special, five: any
return {
	seconds = 60000,
	cpu = 3000,
	config = { studio = true, hz = 30 },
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
		local Weapons, Economy = S.lib("Config/WeaponConfig"), S.lib("Config/EconomyConfig")
		local Attributes = S.lib("Net/Attributes")
		local player = PLAYERS[S.opt("player", "usual")]
		local times = S.opt("times", 6)
		local dice = S.G.core.T.Random.new(S.opt("seed", 1))

		local ids = {}
		if S.opt("check") then
			ids = { "Lamplighter", "FourthOfJuly" }
		elseif S.opt("guns") then
			for id in string.gmatch(S.opt("guns"), "%w+") do
				table.insert(ids, id)
			end
		else
			for id, definition in Weapons.Definitions do
				local slot = definition.slot
				if
					(slot == "Primary" or slot == "Secondary")
					and Economy.priceOf(id)
					and Economy.priceOf(id) > 0
				then
					table.insert(ids, id)
				end
			end
			table.insert(ids, "UMP45")
			table.sort(ids)
			table.insert(ids, "Lamplighter")
			table.insert(ids, "FourthOfJuly")
		end
		local part, parts = string.match(S.opt("part", "1/1"), "(%d+)/(%d+)")
		local wanted = {}
		for index, id in ids do
			if index % tonumber(parts) == tonumber(part) % tonumber(parts) then
				table.insert(wanted, id)
			end
		end
		local SPECIALS = { "Hunter", "Jockey", "Tongue", "Boomer", "Spitter", "Charger" }
		print(
			"ROW gun\tone s\tone shots\tfive s\tfive shots\t"
				.. table.concat(SPECIALS, "\t")
				.. "\tTank a second\ta minute\tfor all\tseconds of it"
		)
		do
			local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
			local ana = clients[1]
			S.ready(clients)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 300, "the first wave")
			S.expect(checks.switch("God:on"))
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
			G.stand(ana, V(0, 0, 0))
			G.part("Wall", V(1, 30, 120), V(38.5, 15, 0))
			checks.switch("Calm:off")
			local inventory, infected = S.service("InventoryService"), S.service("InfectedService")
			-- The first wave does not end, or the round would be over in the middle of it.
			S.service("RoundService")._step = function() end
			-- They stand there and take it: nobody bites, jumps, spits or is given up for lost.
			infected._trackMaroon = function()
				return false
			end
			-- And nobody else comes: whoever walks into the way of a shot has taken it.
			local ours, spawn = false, infected.spawn
			infected.spawn = function(self, ...)
				if ours then
					return spawn(self, ...)
				end
				return nil
			end
			local function put(kind: string, at: any): any
				ours = true
				local body = G.body(kind, at)
				ours = false
				local record = body and infected._records[body]
				if record then
					record.special = nil
					record.brain.update = function() end
				end
				return body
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

			--[[ One shot of this player at one of `bodies`, if the gun is ready for it. `sure` is always the chest. ]]
			local clicked = 0
			local function pull(definition: any, bodies: { any }, sure: boolean)
				local target, burning = nil, nil
				for _, body in bodies do
					if not dead(body) then
						if (definition.ignites or definition.flame) and G.burns(body) then
							burning = burning or body
						else
							target = target or body
						end
					end
				end
				target = target or burning
				if
					not target or (definition.fireMode ~= "Auto" and S.now() - clicked < 1 / player.clicks)
				then
					return
				end
				local chest = target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")
				local aim = chest.Position
				if not sure then
					local blast = (definition.pellets or 1) > 1
					if
						dice:NextNumber() < (if blast then math.min(player.hits * 1.6, 1) else player.hits)
					then
						if dice:NextNumber() < player.head and target:FindFirstChild("Head") then
							aim = target.Head.Position
						end
					else
						-- Past it, to one side, a little over or a little under.
						local side = if dice:NextNumber() < 0.5 then -1 else 1
						aim += V(0, dice:NextNumber(-1.5, 1.5), side * dice:NextNumber(2, 4))
					end
				end
				-- A flame falls on its way, and whoever has tossed a few aims over it.
				local flies = definition.projectile
				if flies and flies.gravity and definition.flame then
					local eye = ana.eye()
					-- (It begins two and a half studs in front of the eye: FlameService.)
					local takes = (V(aim.X - eye.X, 0, aim.Z - eye.Z).Magnitude - 2.5) / flies.speed
					aim += V(0, 0.5 * 196.2 * (definition.flame.weight or 1) * takes * takes, 0)
				end
				-- (Whoever has nothing left in the gun does not wait for the next shot's time to load it.)
				if ana.ammo() <= 0 and not ana.get("Loadout", "IsReloading") then
					ana.reload()
				end
				if ana.shoot(aim) then
					clicked = S.now()
					if S.opt("tell") then
						print(
							string.format(
								"SHOT %.1f %s at %s %d left",
								S.now(),
								target.Name,
								tostring(aim - G.base),
								G.health(target)
							)
						)
					end
				end
			end
			local function arm(id: string)
				ana.root().Anchored = false
				G.stand(ana, V(0, 0, 0))
				ana.root().Anchored = true
				inventory:giveWeapon(
					ana.player,
					if Weapons.get(id).slot == "Primary" then "M4A1" else "M1911A1"
				)
				inventory:giveWeapon(ana.player, id)
				ana.switch(Weapons.get(id).slot)
				S.wait(0.2)
				S.till(function()
					return ana.weapon() and ana.weapon().id == id
				end, 5, id .. " is in the hand")
				S.wait(1.2)
				ana.nextShot, ana.nextReload = 0, 0
				-- Aimed, or it is luck who stands in the way of it.
				ana.fire("SetAimState", true)
				S.wait(0.5)
				shots = 0
			end
			-- How long until all of these are dead, and how many shots; seconds nil when it takes longer than `most`.
			local function fell(id: string, bodies: { any }, sure: boolean, most: number): (number?, number)
				arm(id)
				local definition = Weapons.get(id)
				local from = S.now()
				local took
				while S.now() - from < most do
					local left = false
					for _, body in bodies do
						left = left or not dead(body)
					end
					if not left then
						took = S.now() - from
						break
					end
					pull(definition, bodies, sure)
					S.wait(0)
				end
				local used = shots
				if not took then
					local magazine, reserve = ana.ammo()
					print(
						string.format(
							"NOTE %s: not done in %d s, %d shots, %d + %d left, reloading %s, holds %s, at %s, phase %s",
							id,
							most,
							used,
							magazine,
							reserve,
							tostring(ana.get("Loadout", "IsReloading")),
							tostring(ana.weapon() and ana.weapon().id),
							tostring(ana.root().Position - G.base),
							tostring(S.attr("FL_WavePhase"))
						)
					)
				end
				for _, body in bodies do
					if body.Parent then
						body:Destroy()
					end
				end
				G.out()
				G.clear()
				return took, used
			end
			local only = S.opt("only")
			local function show(value: number?): string
				return if value then string.format("%.1f", value) else "-"
			end

			for _, id in wanted do
				local row = { id }
				local one, used = fell(id, { put("Common", V(18, 0, 0)) }, true, 20)
				table.insert(row, show(one))
				table.insert(row, tostring(used))
				-- Five close together, several times over.
				local sum, all = 0, 0
				for _ = 1, times do
					local bodies = {}
					for _, at in { V(18, 0, 0), V(20, 0, 2.5), V(20, 0, -2.5), V(22, 0, 1.2), V(22, 0, -1.2) } do
						table.insert(bodies, put("Common", at))
					end
					local took, shot = fell(id, bodies, false, 60)
					sum += took or 60
					all += shot
				end
				table.insert(row, show(sum / times))
				table.insert(row, show(all / times))
				for _, kind in if only then { only } else SPECIALS do
					local seconds = 0
					for _ = 1, times do
						seconds += fell(id, { put(kind, V(18, 0, 0)) }, false, 60) or 60
					end
					table.insert(row, show(seconds / times))
				end
				-- What a Tank loses in 40 seconds, whose fire keeps burning included.
				do
					arm(id)
					local tank = put("Tank", V(20, 0, 0))
					local health = G.health(tank)
					local from = S.now()
					while S.now() - from < 40 and not dead(tank) do
						pull(Weapons.get(id), { tank }, false)
						S.wait(0)
					end
					table.insert(row, show((health - G.health(tank)) / (S.now() - from)))
					tank:Destroy()
					G.out()
					G.clear()
				end
				-- And the horde, three times: six of them always, a third of them Reinforced or Riot, until nothing is left to
				-- shoot with. The minute is the first one, and is over sooner for whoever carries less than a minute's.
				local minutes, alls, longs, endless = 0, 0, 0, false
				for _ = 1, 3 do
					arm(id)
					local definition = Weapons.get(id)
					local bodies = {}
					local spots = {
						V(14, 0, -3),
						V(16, 0, 4),
						V(18, 0, -8),
						V(20, 0, 0),
						V(22, 0, 8),
						V(24, 0, -4),
					}
					local killed, minute = 0, nil
					local from = S.now()
					endless = definition.reserveMax < 0
					local dry
					while S.now() - from < (if endless then 60 else 600) do
						for place, at in spots do
							local body = bodies[place]
							if not body or dead(body) then
								if body then
									killed += 1
									if body.Parent then
										body:Destroy()
									end
								end
								local roll = dice:NextNumber()
								local fresh = put("Common", at)
								if roll > 0.68 and fresh then
									local humanoid = fresh:FindFirstChildOfClass("Humanoid")
									humanoid.MaxHealth = if roll > 0.89 then 160 else 100
									humanoid.Health = humanoid.MaxHealth
								end
								bodies[place] = fresh
							end
						end
						if not minute and S.now() - from >= 60 then
							minute = killed
						end
						-- (Counted, because the end of a wave fills everybody's pockets.)
						if not endless and shots >= definition.magSize + definition.reserveMax then
							-- What burns still burns down.
							dry = dry or S.now()
							if S.now() - dry > 9 then
								break
							end
						else
							pull(definition, bodies, false)
						end
						S.wait(0)
					end
					local seconds = (dry or S.now()) - from
					minutes += (minute or killed) / 3
					alls += killed / 3
					longs += seconds / 3
					for _, body in bodies do
						if body.Parent then
							body:Destroy()
						end
					end
					G.out()
					G.clear()
				end
				table.insert(row, show(minutes))
				table.insert(row, if endless then "any number" else show(alls))
				table.insert(row, show(longs))
				print("ROW " .. table.concat(row, "\t"))
				local places = S.opt("check") and PLACES[id]
				for name, at in { five = 4, charger = 11, minute = 13 } do
					local value = places and tonumber(row[at])
					S.expect(
						not places or (value and value >= places[name][1] and value <= places[name][2]),
						"%s, %s: %s, and its place is between %s and %s",
						id,
						name,
						tostring(row[at]),
						tostring(places and places[name][1]),
						tostring(places and places[name][2])
					)
				end
			end
		end
	end,
}
