--[[
	special_walls — what a flame of the LAMPLIGHTER may not reach (Combat/FlameService). One that waits on a wall lights
	nobody on the other side of it, nor behind a shut door, on the floor above or in the cellar, and it is not used up by
	them; round an open corner it lights whoever comes near. In EVERY MAN FOR THEMSELVES the same goes for a rival. And a
	door that opens lets go of what hung on it.
	  only=Classic or EveryMan
]]

local lib: any
return {
	seconds = 1500,
	config = { studio = true },
	before = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		lib = loadchunk(readfile(folder .. "special_lib.luau"), "=special_lib")()(S)
		lib.on = true
	end,
	run = function(S)
		local folder = S.opt("tree") .. "/tests/rig/scenarios/"
		local checks = S.use("checks")
		local ground = loadchunk(readfile(folder .. "special_ground.luau"), "=special_ground")()(S)
		local only = S.opt("only", "")

		if only ~= "EveryMan" then
			local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
			local ana = clients[1]
			S.ready(clients)
			S.till(function()
				return S.attr("FL_WavePhase") == "Active"
			end, 300, "the first wave")
			S.expect(checks.switch("God:on"))
			S.expect(checks.switch("Calm:on"))
			local G = ground(ana)
			local V = G.V
			G.clear()
			G.stand(ana, V(0, 0, 0))

			--[[ One flame at `at`, on `thing`, and one zombie at `there` (or where that says, for a place): whether it burns a second later. (A flame
			     falls three studs on its way there.) ]]
			local function lit(what: string, at: any, there: any, wanted: boolean)
				G.hand(ana, "Lamplighter")
				S.expect(G.shoot(ana, at), "%s: no shot", what)
				S.wait(0.7)
				S.expect(#G.flames("wall") == 1, "%s: %d on the wall", what, #G.flames("wall"))
				checks.switch("Calm:off")
				if typeof(there) == "function" then
					there = there(G.flames("wall")[1].Position - G.base)
				end
				local body = G.body("Common", there)
				S.wait(0.8)
				local flame = G.flames("wall")[1]
				local root = body:FindFirstChild("HumanoidRootPart")
				local far = if flame and root then (flame.Position - root.Position).Magnitude else -1
				S.expect(
					G.burns(body) == wanted,
					"%s: burning %s, %.1f away",
					what,
					tostring(G.burns(body)),
					far
				)
				S.log(
					"%s: %.1f away, the flame at %s",
					what,
					far,
					tostring(flame and flame.Position - G.base)
				)
				S.expect(#G.flames("wall") == 1, "%s: the flame is used up", what)
				body:Destroy()
				checks.switch("Calm:on")
				G.out()
				S.wait(0.2)
			end

			-- A thin wall, and the same wall from the side the flame is on.
			local wall = G.part("Wall", V(0.4, 12, 30), V(30, 6, 0))
			lit("behind a wall", V(30, 6.2, 0), V(31.6, 0, 0), false)
			lit("before the wall", V(30, 6.2, 0), V(28.6, 0, 0), true)
			-- Low on it, where the feet are, and high: the head is as good.
			lit("behind a wall, at the feet", V(30, 3.9, 0), V(31.4, 0, 0), false)
			lit("before the wall, at the feet", V(30, 3.9, 0), V(28.4, 0, 0), true)
			lit("before the wall, at the head", V(30, 9.4, 0), V(28.4, 0, 0), true)
			-- Its end: whoever comes round that is near it.
			wall.Size = V(0.4, 12, 8)
			lit("round the corner of a wall", V(30, 6.2, 3.6), V(30, 0, 5.4), true)
			wall:Destroy()

			-- A door that is shut, in a doorway.
			local left = G.part("Left", V(0.6, 12, 12), V(30, 6, -8))
			local right = G.part("Right", V(0.6, 12, 12), V(30, 6, 8))
			local door = G.part("Door", V(0.3, 8, 4), V(30, 4, 0))
			lit("behind a shut door", V(30, 6.2, 0), V(31.6, 0, 0), false)
			-- It opens as the game's own do: nothing meets it any more, and it is still there.
			G.hand(ana, "Lamplighter")
			G.shoot(ana, V(30, 6.6, 0))
			S.wait(0.6)
			S.expect(#G.flames("wall") == 1, "%d on the door", #G.flames("wall"))
			door.CanCollide, door.CanQuery = false, false
			S.wait(1.2)
			local on = G.flames("wall")
			S.expect(
				#on == 1 and on[1].Position.Y - G.base.Y < 0.4,
				"it hangs in the open doorway, at %.1f",
				if on[1] then on[1].Position.Y - G.base.Y else -1
			)
			G.out()
			door:Destroy()
			left:Destroy()
			right:Destroy()

			-- The floor above, and under a floor.
			local upper = G.part("Upper", V(40, 0.4, 30), V(25, 8, 0))
			lit("on the floor above", V(14, 9, 0), function(at)
				S.expect(math.abs(at.Y - 7.8) < 0.1, "it is not under the ceiling, but at %s", tostring(at))
				return V(at.X, 8.2, at.Z)
			end, false)
			upper:Destroy()
			G.floor.Size = V(20, 1, 240)
			local plate = G.part("Plate", V(60, 0.4, 40), V(40, -0.2, 0))
			local cellar = G.part("Cellar", V(60, 1, 40), V(40, -7, 0))
			lit("in the cellar", V(18, 0, 0), function(at)
				S.expect(
					math.abs(at.Y) < 0.1 and at.X > 11,
					"it is not on the floor, but at %s",
					tostring(at)
				)
				return V(at.X, -6.4, at.Z)
			end, false)
			plate:Destroy()
			cellar:Destroy()
			G.home:Destroy()
			S.expect(checks.switch("EndRound"))
			S.till(function()
				return S.attr("FL_RoundState") == "Lobby"
			end, 120, "the menu again")
			S.wait(2)
		end

		if only ~= "Classic" then
			if only == "" then
				S.restart()
			end
			local clients = S.round({ mode = "EveryMan", map = S.opt("map", "Zombieville"), players = 3 })
			S.ready(clients)
			S.till(function()
				return S.attr("FL_RivalsOpen") == true
			end, 200, "the fight is open")
			checks.switch("Calm:on")
			local ana, ben, cat = clients[1], clients[2], clients[3]
			local G = ground(ana)
			local V = G.V
			G.clear()
			S.till(function()
				return ana.get("Player", "Safe") ~= true and ben.get("Player", "Safe") ~= true
			end, 30, "nobody is safe")
			G.part("Wall", V(0.4, 12, 30), V(30, 6, 0))
			G.stand(ana, V(0, 0, 0))
			G.stand(ben, V(15, 0, 20))
			G.stand(cat, V(0, 0, 90))
			G.hand(ana, "Lamplighter")
			local function loses(at: any): number
				S.service("SurvivorService"):heal(ben.player, 200, false, nil)
				G.shoot(ana, V(30, 6.2, 0))
				S.wait(0.5)
				G.stand(ben, at)
				local before = ben.get("Player", "Health")
				S.wait(1.5)
				local lost = before - ben.get("Player", "Health")
				G.stand(ben, V(15, 0, 20))
				G.out()
				return lost
			end
			local behind, beside = loses(V(31.6, 0, 0)), loses(V(28.4, 0, 0))
			S.log("EVERY MAN: a rival behind the wall loses %.1f, before it %.1f", behind, beside)
			S.expect(behind < 0.5, "a rival burns through a wall: %.1f", behind)
			S.expect(beside > 5, "a rival beside the flame loses %.1f", beside)
			S.expect(checks.switch("EndRound"))
			S.wait(2)
		end
	end,
}
