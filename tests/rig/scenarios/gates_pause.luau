--[[
	gates_pause — somebody who plays alone pauses the round, and a changed client goes on playing: the horde stands still, so
	every kill, every tower and the room with the money would be had for nothing. In a pause nothing that is asked for in
	the round is done (GateRules.Paused): no shot, no blade, no bottle, no ability, no USE, no puzzle, and a turret that
	was put up before holds its fire. The moment it is over all of it works again, with whatever was sent right behind the
	word that ends it.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local V = vector.create
		local infected, inventory = S.service("InfectedService"), S.service("InventoryService")
		local profiles = S.service("ProfileService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
		local eve = clients[1]
		profiles:grantAbility(eve.player, "Turret")
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		S.expect(checks.switch("God:on"))
		-- (A few steps in: the start of a round can be at the edge of the map.)
		local home = eve.root().Position + V(if eve.root().Position.X < 0 then 45 else -45, 0, 0)
		local function commons(count: number): { any }
			local out = {}
			for i = 1, count do
				table.insert(out, infected:spawn("Common", home + V(10, 0, i * 3 - 6)) or nil)
			end
			S.wait(0.3)
			return out
		end
		local function alive(): number
			return #infected:getAlive()
		end
		local function kills(): number
			return eve.get("Player", "RoundKills") or 0
		end
		commons(5)
		eve.fire("SetPause", true)
		S.till(function()
			return S.attr("FL_Paused") == true
		end, 3, "alone, the pause is given")
		S.wait(0.5)
		local before, had, dollars = alive(), kills(), profiles:getDollars(eve.player)
		S.expect(before >= 3, "only %d of them are there", before)
		inventory:giveItem(eve.player, "Throwable", "PipeBomb")
		inventory:giveItem(eve.player, "Health", "Medkit")
		--[[ Shooting them where they stand, for as long as it is given (whoever goes on and on ends their pause by it). ]]
		local function paused(): boolean
			return S.attr("FL_Paused") == true
		end
		local function again()
			eve.fire("SetPause", true)
			S.till(paused, 3, "the pause is given again")
			S.wait(0.3)
		end
		local began = S.now()
		local ends = S.now() + 40
		while S.now() < ends and alive() > 0 and paused() do
			local target = S.K.infected()[1]
			if target then
				eve.place(target.root.Position + V(0, -3, 6))
				eve.shoot(target.model)
				eve.shove(target.model)
			end
			S.wait(0.05)
		end
		S.log(
			"shot for %.0f s: %d kills, %d of %d are left, the pause %s",
			S.now() - began,
			kills() - had,
			alive(),
			before,
			if paused() then "goes on" else "is over"
		)
		S.expect(kills() == had, "%d kills with a gun in a pause", kills() - had)
		if not paused() then
			for _, body in infected:getAlive() do
				infected:despawn(body)
			end
			again()
			had, dollars = kills(), profiles:getDollars(eve.player)
			commons(5)
			before = alive()
		end
		eve.switch("Melee")
		ends = S.now() + 4
		while S.now() < ends and alive() > 0 do
			local target = S.K.infected()[1]
			if target then
				eve.place(target.root.Position + V(0, -3, 3))
				eve.shoot(target.model)
			end
			S.wait(0.05)
		end
		eve.fire("ThrowItem", { origin = eve.eye(), direction = V(1, 0, 0), power = 1 })
		S.wait(1)
		S.log(
			"in the pause: %d kills, %d of %d are left, $%d",
			kills() - had,
			alive(),
			before,
			profiles:getDollars(eve.player) - dollars
		)
		S.expect(kills() == had, "%d kills in a pause", kills() - had)
		S.expect(
			profiles:getDollars(eve.player) == dollars,
			"$%d in a pause",
			profiles:getDollars(eve.player) - dollars
		)
		S.expect(eve.get("Loadout", "ThrowableId") == "PipeBomb", "a bomb was thrown in the pause")
		eve.fire("SetPause", false)
		S.wait(0.3)
		again()
		-- The first machine of the loot room.
		local P = S.lib("Config/PuzzleConfig")
		eve.count.GeneratorPanel = 0
		for _, machine in table.clone(S.G.core.I.tagEntry(P.GeneratorTag).order) do
			eve.place(machine:GetPivot().Position)
			S.wait(0.3)
			eve.press(machine)
			S.wait(0.5)
		end
		S.expect((eve.count.GeneratorPanel or 0) == 0, "machines are worked at in a pause")
		eve.fire("SetPause", false)
		S.wait(0.3)
		again()
		-- Something from the floor. (Somebody in their first rounds has pills already.)
		inventory:removeItem(eve.player, "Pills", "PainPills")
		local spare = S.G.core.I.Instance.new("Part")
		spare.Anchored = true
		spare.CanCollide = false
		spare.Position = S.G.core.T.Vector3.new(home.X + 2, home.Y - 2, home.Z)
		spare:SetAttribute("FL_Slot", "Pills")
		spare:SetAttribute("FL_ItemId", "PainPills")
		spare.Parent = S.world()
		eve.place(home - V(0, 2, 0))
		S.wait(0.3)
		eve.fire("BeginInteract", spare)
		S.wait(0.3)
		S.expect((eve.get("Loadout", "PillItemId") or "") == "", "things are taken in a pause")

		-- Over, and the first shot is right behind the word for it.
		eve.switch("Primary")
		S.wait(1)
		local ammo = eve.ammo()
		eve.nextShot = 0
		eve.fire("SetPause", false)
		eve.shoot(eve.eye() + V(0, 20, 5))
		eve.fire("BeginInteract", spare)
		S.wait(0.5)
		S.expect(S.attr("FL_Paused") ~= true, "the pause does not end")
		S.expect(eve.ammo() == ammo - 1, "the first shot after the pause is lost")
		S.expect(
			eve.get("Loadout", "PillItemId") == "PainPills",
			"the first press after the pause is lost (%s, %.1f studs off, %s)",
			tostring(eve.last.Notice and eve.last.Notice[1].text),
			vector.magnitude(eve.root().Position - spare.Position),
			eve.state()
		)

		-- A turret that was there before.
		if S.lib("Config/AbilityConfig").get("Turret") then
			for _, body in infected:getAlive() do
				infected:despawn(body)
			end
			eve.fire("SetPause", false)
			profiles:setAbilitySlot(eve.player, 1, "Turret")
			eve.place(home - V(0, 2, 0))
			S.wait(0.5)
			local result
			eve.on("AbilityResult", function(said)
				result = said
			end)
			for turn = 1, 12 do
				eve.fire(
					"RequestAbility",
					{ slot = 1, target = home + V(8 * math.cos(turn), -3, 8 * math.sin(turn)) }
				)
				S.wait(0.5)
				if result and result.ok then
					break
				end
			end
			S.expect(result and result.ok, "no turret: %s", tostring(result and result.reason))
			S.wait(2)
			commons(5)
			eve.fire("SetPause", true)
			S.wait(0.3)
			had, before = kills(), alive()
			S.wait(20)
			S.log("a turret in a pause: %d kills, %d of %d are left", kills() - had, alive(), before)
			S.expect(
				kills() == had and alive() == before,
				"a turret shoots in a pause: %d of %d are left",
				alive(),
				before
			)
			eve.fire("SetPause", false)
			S.till(function()
				return kills() > had
			end, 30, "it shoots again after the pause")
		end
	end,
}
