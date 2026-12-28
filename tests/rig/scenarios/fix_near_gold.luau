--[[
	fix_near_gold — the golden gun of a Classic round stays in the round: whoever has it dies, closes the game, leaves
	the match by the menu, or falls into a hole, and it lies there again, in gold, with the rounds that were left in it.
	There is one of it at any time. Where there is no floor under them it is back where it was found. Whoever is still
	there reads that once each time, and who had it does not; when nobody is left up nothing is said.
]]

return {
	seconds = 900,
	config = { studio = true },
	run = function(S)
		local checks = S.use("checks")
		local Attributes = S.lib("Net/Attributes")
		local GA, PICKUP = Attributes.Game, Attributes.Pickup
		local tags = S.G.services.CollectionService
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 4 })
		local ana, ben, eve, dan = clients[1], clients[2], clients[3], clients[4]
		S.ready(clients)
		S.till(function()
			return S.attr(GA.WavePhase) == "Active"
		end, 90, "the first wave")
		S.expect(checks.switch("Calm:on"))
		S.wait(1)

		-- Every line about the gun that somebody reads, and how many of each since it was asked last.
		local heard = {}
		for _, c in clients do
			heard[c] = {}
			c.on("Notice", function(payload)
				if
					string.find(payload.text, "LEFT THE GOLD", 1, true)
					or string.find(payload.text, "IS BACK", 1, true)
				then
					table.insert(heard[c], payload.text)
				end
			end)
		end
		local function told(had, words: string?, how: string)
			for _, c in clients do
				local lines = heard[c]
				heard[c] = {}
				if not c.gone then
					local want = if c == had or not words then "" else words
					S.expect(
						table.concat(lines, " / ") == want,
						"%s: %s reads '%s'",
						how,
						c.name,
						table.concat(lines, " / ")
					)
				end
			end
		end

		local function golden(text: any): boolean
			return typeof(text) == "string" and string.find(text, "Paint=Gold", 1, true) ~= nil
		end
		local function lying()
			local out = {}
			for _, pickup in tags:GetTagged(Attributes.PickupTag) do
				if pickup:IsDescendantOf(S.world()) and golden(pickup:GetAttribute(PICKUP.Build)) then
					table.insert(out, pickup)
				end
			end
			return out
		end
		local function held(): number
			local n = 0
			for _, c in clients do
				if not c.gone and golden(c.get("Loadout", "PrimaryBuild")) then
					n += 1
				end
			end
			return n
		end
		local function take(c, gun)
			c.place(gun:GetPivot().Position + vector.create(2, 1, 0))
			S.wait(0.3)
			c.fire("BeginInteract", gun)
			S.wait(0.5)
			S.expect(golden(c.get("Loadout", "PrimaryBuild")), "%s could not take it", c.name)
			S.expect(#lying() == 0, "it still lies there while %s has it", c.name)
		end
		-- One, on the floor, near `at`, with `ammo` in it, and it can be seen.
		local function there(at: vector, ammo: number?, how: string)
			local all = lying()
			S.expect(#all == 1 and held() == 0, "%s: %d on the floor and %d in hands", how, #all, held())
			local gun = all[1]
			if not gun then
				return nil
			end
			local off = vector.magnitude(gun:GetPivot().Position - at)
			S.log(
				"%s: it lies %.1f studs away with %s in it",
				how,
				off,
				tostring(gun:GetAttribute(PICKUP.Ammo))
			)
			S.expect(off < 7, "%s: it lies %.1f studs away", how, off)
			S.expect(
				ammo == nil or gun:GetAttribute(PICKUP.Ammo) == ammo,
				"%s: the rounds are not the same",
				how
			)
			S.expect(gun:FindFirstChild("Gleam", true) ~= nil, "%s: it does not gleam", how)
			S.expect(gun:GetAttribute(PICKUP.Gold) == true, "%s: it is not called gold", how)
			return gun
		end
		local function dies(c)
			for _ = 1, 3 do
				S.service("SurvivorService"):damage(c.player, 1000, { damageType = "Test" })
				S.wait(0.4)
			end
			if c.state() ~= "Dead" then
				S.service("SurvivorService"):kill(c.player, { damageType = "Environment" })
			end
			S.wait(0.5)
			S.expect(c.state() == "Dead", "%s is %s", c.name, tostring(c.state()))
		end

		local ok, said = checks.switch("Gold:here")
		S.expect(ok, "Gold:here: %s", tostring(said))
		local gun = lying()[1]
		local home = gun:GetPivot().Position
		take(ana, gun)

		-- Some rounds are gone from it, and she dies.
		local entry = S.service("InventoryService"):getLoadout(ana.player).Primary
		if entry then
			entry.ammo = 7
		end
		local at = ana.root().Position
		dies(ana)
		gun = there(at, 7, "dies")
		local kind = gun
			and string.upper(S.lib("Config/WeaponConfig").get(gun:GetAttribute(PICKUP.ItemId)).displayName)
		told(ana, `{ana.player.DisplayName} LEFT THE GOLD {kind} BEHIND`, "dies")

		-- Ben closes the game with it.
		if gun then
			take(ben, gun)
			at = ben.root().Position
			S.leave(ben)
			S.wait(1)
			gun = there(at, 7, "closes the game")
			told(ben, `{ben.player.DisplayName} LEFT THE GOLD {kind} BEHIND`, "closes the game")
		end

		-- Eve goes back to the menu.
		if gun then
			take(eve, gun)
			at = eve.root().Position
			eve.fire("LeaveMatch")
			S.wait(1)
			gun = there(at, 7, "leaves the match")
			told(eve, `{eve.player.DisplayName} LEFT THE GOLD {kind} BEHIND`, "leaves the match")
		end

		-- And Dan is over nothing at all when it ends.
		if gun then
			take(dan, gun)
			dan.place(vector.create(4000, 200, 4000))
			S.wait(0.05)
			S.service("SurvivorService"):kill(dan.player, { damageType = "Environment" })
			S.wait(0.05)
			there(home, 7, "falls into a hole")
			told(dan, nil, "falls into a hole, the last one up")
		end
	end,
}
