--[[
	pause_things — what somebody who plays alone has when they pause is what they have when they come back, however long it
	was: a turret, a shield and a walrus with the time they had left, the shells of a strike one after another, the health
	of pills. And a pause does not end by a stray press now and then, over any number of minutes; only by somebody who
	goes on and on.

		only=turret      one of them: stray, pills, bomb, turret, shield, strike, cryo, walrus
]]

return {
	seconds = 2400,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local infected, inventory = S.service("InfectedService"), S.service("InventoryService")
		local profiles, survivors = S.service("ProfileService"), S.service("SurvivorService")
		local Ability = S.lib("Config/AbilityConfig")
		local only = S.opt("only")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
		local ana = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		S.expect(checks.switch("Calm:on"))
		local home = ana.root().Position + vector.create(if ana.root().Position.X < 0 then 45 else -45, 0, 0)
		ana.place(home - vector.create(0, 2, 0))
		S.wait(1)
		local function paused(): boolean
			return S.attr("FL_Paused") == true
		end
		local function pause(seconds: number)
			ana.fire("SetPause", true)
			S.till(paused, 3, "alone, the pause is given")
			S.wait(seconds)
			S.expect(paused(), "the pause ended by itself")
			ana.fire("SetPause", false)
			S.till(function()
				return not paused()
			end, 3, "RESUME")
		end
		local events = {}
		ana.on("AbilityEvent", function(payload)
			table.insert(events, { at = S.now(), kind = payload.kind or payload.what, id = payload.id })
		end)
		local function call(id: string)
			profiles:grantAbility(ana.player, id)
			-- A slot of its own for each, or it would wait for the one before it.
			local result
			ana.on("AbilityResult", function(said)
				result = said
			end)
			-- (The cooldown is over as well: it is not what is asked here.)
			S.service("AbilityService"):holdCooldown(ana.player, 1, 0)
			S.wait(0.3)
			profiles:setAbilitySlot(ana.player, 1, id)
			S.wait(0.5)
			for turn = 1, 12 do
				ana.fire("RequestAbility", {
					slot = 1,
					target = home + vector.create(8 * math.cos(turn), -3, 8 * math.sin(turn)),
				})
				S.wait(0.4)
				if result and result.ok then
					break
				end
			end
			S.expect(result and result.ok, "%s: not given (%s)", id, tostring(result and result.reason))
		end
		local function part(name: string, f)
			if only == nil or only == name then
				for _, body in infected:getAlive() do
					infected:despawn(body)
				end
				f()
			end
		end

		part("stray", function()
			ana.switch("Primary")
			S.wait(0.5)
			ana.fire("SetPause", true)
			S.till(paused, 3, "alone, the pause is given")
			local ended = 0
			for _ = 1, 12 do
				ana.nextShot = 0
				ana.shoot(ana.eye() + vector.create(0, 20, 5))
				S.wait(15)
				ended += if paused() then 0 else 1
			end
			S.expect(ended == 0, "a shot every quarter of a minute ends the pause (over for %d of 12)", ended)
			ana.fire("SetPause", true)
			S.wait(0.5)
			local began = S.now()
			while paused() and S.now() < began + 15 do
				ana.nextShot = 0
				ana.shoot(ana.eye() + vector.create(0, 20, 5))
				S.wait(0.2)
			end
			S.log("whoever goes on shooting has it for %.1f s", S.now() - began)
			S.expect(not paused(), "a pause that has stuck does not end")
			S.expect(S.now() - began > 4, "it was over after %.1f s", S.now() - began)
			ana.fire("SetPause", false)
			S.wait(1)
		end)

		part("pills", function()
			survivors:damage(ana.player, 60, { damageType = "Test" })
			S.wait(0.5)
			inventory:giveItem(ana.player, "Pills", "PainPills")
			ana.fire("UseItem", "Pills")
			S.wait(1)
			local before = ana.get("Player", "TempHealth") or 0
			S.expect(
				before > 10,
				"no health from the pills (%s, %s, %s)",
				tostring(before),
				tostring(ana.get("Player", "Health")),
				ana.state()
			)
			pause(120)
			local after = ana.get("Player", "TempHealth") or 0
			S.log("%.0f of the pills before the pause, %.0f after it", before, after)
			S.expect(math.abs(after - before) <= 1.5, "%.0f became %.0f behind the menu", before, after)
			S.wait(20)
			S.expect((ana.get("Player", "TempHealth") or 0) < after, "and does not run out any more")
		end)

		part("bomb", function()
			local thrown = S.service("ProjectileService")
			inventory:giveItem(ana.player, "Throwable", "PipeBomb")
			S.wait(0.5)
			ana.fire("ThrowItem", { origin = ana.eye(), direction = vector.create(0.7, 0.3, 0.7), power = 1 })
			S.wait(1.5)
			S.expect(#thrown._live == 1, "no bomb is out (%d)", #thrown._live)
			pause(40)
			S.wait(0.5)
			S.expect(#thrown._live == 1, "the bomb went off behind the menu")
			S.till(function()
				return #thrown._live == 0
			end, 15, "the bomb goes off")
			inventory:giveItem(ana.player, "Throwable", "Molotov")
			S.wait(1)
			ana.fire("ThrowItem", { origin = ana.eye(), direction = vector.create(0.7, 0.3, 0.7), power = 1 })
			S.till(function()
				return #thrown._fires > 0
			end, 10, "a fire")
			S.wait(1)
			pause(60)
			S.wait(0.5)
			S.expect(#thrown._fires == 1, "the fire burned down behind the menu")
			S.till(function()
				return #thrown._fires == 0
			end, 40, "the fire goes out")
		end)

		part("turret", function()
			local tuning = Ability.get("Turret").tuning
			call("Turret")
			local model = S.G.services.CollectionService:GetTagged(Ability.TurretTag)[1]
			S.expect(model ~= nil, "no turret")
			S.wait(10)
			pause(tuning.Lifetime + 30)
			local began = S.now()
			S.wait(3)
			S.expect(model and model.Parent ~= nil, "the turret ran out behind the menu")
			S.till(function()
				return not model or model.Parent == nil
			end, tuning.Lifetime + 5, "the turret goes")
			S.log("the turret had %.0f s after the pause", S.now() - began)
			S.expect(
				math.abs(S.now() - began - (tuning.Lifetime - 10)) < 4,
				"it had %.0f s after the pause, and %d before it",
				S.now() - began,
				tuning.Lifetime - 10
			)
		end)

		part("shield", function()
			local tuning = Ability.get("Shield").tuning
			call("Shield")
			S.wait(1)
			pause(tuning.Duration + 20)
			S.wait(1)
			S.expect(ana.body():FindFirstChild("FL_Shield") ~= nil, "the shield ran out behind the menu")
			S.till(function()
				return ana.body():FindFirstChild("FL_Shield") == nil
			end, tuning.Duration + 2, "the shield goes")
		end)

		part("strike", function()
			local tuning = Ability.get("Airstrike").tuning
			table.clear(events)
			call("Airstrike")
			table.clear(events)
			pause(20)
			S.wait(tuning.WarningTime + tuning.SpreadTime + 2)
			local first, last, count = nil, nil, 0
			for _, each in events do
				if each.id == "Airstrike" then
					first, last, count = first or each.at, each.at, count + 1
				end
			end
			S.log("%d shells in %.2f s", count, (last or 0) - (first or 0))
			S.expect(count == tuning.NumberOfExplosions, "%d shells", count)
			S.expect(
				(last or 0) - (first or 0) > tuning.SpreadTime * 0.7,
				"they all came down in %.2f s",
				(last or 0) - (first or 0)
			)
		end)

		part("cryo", function()
			local at = home + vector.create(12, 0, 0)
			checks.switch("Calm:off")
			checks.switch("God:on")
			for i = 1, 4 do
				infected:spawn("Common", at + vector.create(0, 0, i * 3 - 6))
			end
			local function cold(): number
				local count = 0
				for _, body in infected:getAlive() do
					count += if infected:getBrain(body).chillScale < 1 then 1 else 0
				end
				return count
			end
			call("CryoBlast")
			-- (The call says where; the field is laid again where they are now.)
			for _, body in infected:getAlive() do
				infected:getBrain(body):chill(0.2, 6)
			end
			S.expect(cold() >= 3, "nobody is cold (%d)", cold())
			pause(30)
			S.wait(1)
			S.expect(cold() >= 3, "they got warm behind the menu (%d are cold)", cold())
			S.till(function()
				return cold() == 0
			end, 20, "they get warm")
			checks.switch("God:off")
			checks.switch("Calm:on")
		end)

		part("walrus", function()
			local tuning = Ability.get("BecomeWalrus").tuning
			call("BecomeWalrus")
			S.wait(5)
			pause(tuning.Duration + 20)
			S.wait(1)
			S.expect(ana.get("Player", "IsWalrus") == true, "the walrus was gone after the pause")
			local left = (ana.get("Player", "WalrusUntil") or 0) - S.world():GetServerTimeNow()
			S.expect(
				math.abs(left - (tuning.Duration - 6)) < 4,
				"the screen says %.0f s, and it was %d",
				left,
				tuning.Duration - 6
			)
			S.till(function()
				return ana.get("Player", "IsWalrus") ~= true
			end, tuning.Duration + 5, "the walrus is over")
		end)
	end,
}
