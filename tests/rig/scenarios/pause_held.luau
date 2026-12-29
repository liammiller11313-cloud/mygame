--[[
	pause_held — somebody alone pauses while a special has them or is on its way: a Hunter, a Jockey, a Charger, a Tongue,
	and a Tank in front of them. Behind the menu nothing hurts, moves or lets go of them, for minutes; RESUME goes on
	where it was; and with the special dead they are free and shoot. `at=0.5` pauses that long after it came.
]]

return {
	seconds = 2400,
	config = { studio = true },
	run = function(S)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		local clients = S.round({ map = S.opt("map", "Zombieville"), players = 1 })
		local ana = clients[1]
		S.ready(clients)
		S.till(function()
			return S.attr("FL_WavePhase") == "Active"
		end, 120, "the first wave")
		-- (Nobody else comes. The Director stands still by its own hand, and again after every RESUME.)
		local director = S.service("DirectorService")
		director:setPaused(true)
		local home = ana.root().Position + vector.create(if ana.root().Position.X < 0 then 45 else -45, 0, 0)
		local function paused(): boolean
			return S.attr("FL_Paused") == true
		end
		local held = 0
		for _, kind in { "Hunter", "Jockey", "Charger", "Tongue", "Tank" } do
			for _, late in { false, true } do
				director:setPaused(true)
				infected:despawnAll()
				ana.stand()
				ana.place(home - vector.create(0, 2, 0))
				survivors:heal(ana.player, 200)
				S.wait(1)
				local beast =
					infected:spawn(kind, home + vector.create(if kind == "Charger" then 30 else 14, 0, 6))
				if not S.expect(beast ~= nil, "no %s", kind) then
					continue
				end
				local ends = S.now() + (if late then 25 else S.opt("at", 0.8))
				while S.now() < ends and ana.state() ~= "Pinned" do
					S.wait(0.1)
				end
				if late then
					S.wait(0.4)
				end
				ana.fire("SetPause", true)
				S.till(paused, 3, "the pause")
				S.wait(1.5) -- (whatever was in the air is down)
				local was, health, at = ana.state(), ana.get("Player", "Health"), ana.root().Position
				local where = beast:GetPivot().Position
				held += if was == "Pinned" then 1 else 0
				S.wait(10)
				local early = vector.magnitude(ana.root().Position - at)
				S.wait(90)
				local away = vector.magnitude(ana.root().Position - at)
				S.expect(paused(), "%s: the pause ended", kind)
				S.expect(ana.state() == was, "%s: %s became %s behind the menu", kind, was, ana.state())
				S.expect(ana.get("Player", "Health") == health, "%s: hurt behind the menu", kind)
				-- (Whoever is being thrown as the menu comes up still lands.)
				S.expect(early < 6 and away - early < 0.5, "%s: moved %.1f studs behind the menu", kind, away)
				S.expect(
					vector.magnitude(beast:GetPivot().Position - where) < 1.5,
					"%s: it moved behind the menu",
					kind
				)
				ana.fire("SetPause", false)
				S.till(function()
					return not paused()
				end, 3, "RESUME")
				local began = S.now()
				S.wait(0.5)
				S.expect(
					health - ana.get("Player", "Health") <= 45,
					"%s: %d health in the first half second",
					kind,
					health - ana.get("Player", "Health")
				)
				S.log("%s: %s in the pause, %s after it", kind, was, ana.state())
				S.wait(1)
				infected:despawnAll()
				director:setPaused(true)
				S.till(function()
					return ana.state() ~= "Pinned"
				end, 5, kind .. ": free once it is gone")
				S.till(function()
					return ana.state() == "Healthy" or ana.state() == "Hurt"
				end, 20, kind .. ": on their feet")
				ana.switch("Secondary")
				S.wait(0.6)
				local ammo = ana.ammo()
				if ammo == 0 then
					ana.reload()
					S.wait(4)
					ammo = ana.ammo()
				end
				ana.nextShot = 0
				ana.shoot(ana.eye() + vector.create(0, 20, 5))
				S.wait(0.4)
				S.expect(ana.ammo() == ammo - 1, "%s: the gun does not fire after it", kind)
				S.expect(S.now() - began < 60, "%s: it took %.0f s", kind, S.now() - began)
			end
		end
		S.expect(held >= 3, "only %d of them had her", held)
	end,
}
