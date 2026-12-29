--[[
	honest_moves — what moves somebody honest in ways that watch_honest and watch_lines do not have, and nobody noticed
	(Security/MoveWatch). `only=` one of them:

	  belt     a conveyor of a map (a part that stands still and has a speed), along it, against it, and off its end
	  taken    a Tongue, a Tank or a doorway moves them while their line is dead: their own machine has heard nothing of it,
	           walks on from where it was, says so once the line is back, and only then hears where they are
	  phone    the game goes into the background in the middle of a jump, for two minutes
	  cliff    on the edge of the ground itself (Terrain), which no list of parts knows of, shooting down
	  late     the map is not there yet as the server lets go of them: they walk through walls they have not got
	           (by itself only: a round begins with it)
	  long     a line that hangs for six to twelve seconds, on a run, a slide and adrenaline, there at once or gliding
	  crowd    thirty Commons who push somebody about who is on their feet, and somebody who is down
	  sizes    tall and tiny bodies: a run, jumps, an edge

	Each has a round of its own, because all of them together are longer than a round is. Without `only` it is the belt.
]]

-- all also runs it with: only=taken
-- all also runs it with: only=phone
-- all also runs it with: only=cliff
-- all also runs it with: only=late
-- all also runs it with: only=long
-- all also runs it with: only=crowd
-- all also runs it with: only=sizes

return {
	seconds = 60000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local T = S.G.core.T
		local V, CF = T.Vector3, T.CFrame
		local only = S.opt("only", "belt")
		local here = { S.join("Ana"), S.join("Ben") }
		if only == "late" then
			-- Ben's machine never says that it has the map.
			local fire = here[2].fire
			here[2].fire = function(name, ...)
				if name ~= "MapReady" then
					fire(name, ...)
				end
			end
		end
		local clients = S.round({ map = S.opt("map", "Clinton"), clients = here })
		if only ~= "late" then
			S.ready(clients)
		end
		local ana, ben = clients[1], clients[2]
		local world = S.world()
		local survivors, infected = S.service("SurvivorService"), S.service("InfectedService")
		S.expect(checks.switch("Calm:on"))
		if only ~= "late" then
			S.wait(8)
		end
		local open = L.open(ana.root().Position, 60)
		local high = open + V.new(0, 140, 0)
		local x, z = if open.X > 0 then -1 else 1, if open.Z > 0 then -1 else 1
		local made = {}
		local function make(size, at, class, parent)
			local p = S.G.core.I.Instance.new(class or "Part")
			p.Size, p.CFrame, p.Anchored = size, CF.new(at), true
			p.Parent = parent or world
			table.insert(made, p)
			return p
		end
		local function part(what)
			return only == what
		end
		local function fresh(client, at)
			L.say(client, nil)
			if client.state() ~= "Healthy" or not client.root() then
				survivors:clearPinned(client.player)
				survivors:spawnSurvivor(client.player)
				S.wait(1)
			end
			client.root().Anchored = false
			client.body():PivotTo(CF.new(at or open))
			client.stand()
			client.root().AssemblyLinearVelocity = V.new(0, 0, 0)
			L.watch:excuse(client.player, 0.1, "put there by the test")
			S.wait(1.5)
			table.clear(L.notes)
		end
		local function good(what)
			S.wait(1.2)
			L.nobody(what)
			S.log("%s", what)
		end
		-- What the server is told, for so long.
		local function told(client, seconds, where)
			local began = S.now()
			while S.now() - began < seconds do
				L.say(client, where(S.now() - began))
				S.wait(0)
			end
		end

		if part("belt") then
			for _, pace in { 3, 12, 30 } do
				local belt = make(V.new(300, 1, 40), high - V.new(0, 3.5, 0))
				belt.AssemblyLinearVelocity = V.new(pace * x, 0, 0)
				for _, legs in { 26, 0, -26 } do
					fresh(ana, high - V.new(100 * x, 0, 0))
					L.move(ana, math.min(6, 200 / math.abs(pace + legs)), function(t, from)
						return from + V.new((pace + legs) * x * t, 0, 0)
					end)
				end
				-- Off its end at that speed, and down.
				fresh(ana, high + V.new(145 * x, 0, 0))
				L.move(ana, 1.4, function(t, from)
					return from + V.new((pace + 26) * x * t, math.max(-98 * t * t, -130), 0)
				end)
				belt:Destroy()
				good(string.format("a belt of %d studs a second", pace))
			end
		end

		if part("taken") then
			for _, dead in { 1, 3, 4, 5, 8 } do
				for _, far in { 30, 60, 100 } do
					fresh(ana)
					local from = ana.root().Position
					local speed = ana.humanoid().WalkSpeed
					local put = from + V.new(far * x, 0, 0)
					-- The server has them for a second and sets them down.
					ana.root():SetNetworkOwner(nil)
					L.move(ana, 1, function(t)
						return from + (put - from) * t
					end)
					ana.root():SetNetworkOwnershipAuto()
					local there = ana.root().Position
					S.wait(0.1)
					L.say(ana, there)
					S.wait(dead)
					-- Their own machine's idea of it, for a quarter of a second, and then where they are.
					local way = V.new(0, 0, speed * z)
					told(ana, 0.25, function(t)
						return from + way * (dead + 1 + t)
					end)
					told(ana, 2, function(t)
						return there + way * t
					end)
					ana.body():PivotTo(CF.new(there + way * 2))
					L.say(ana, nil)
					good(string.format("moved %d studs, and %d seconds of a dead line after it", far, dead))
				end
			end
		end

		if part("phone") then
			-- (Two minutes of a body that does nothing: in a later wave somebody would come for it, Calm or not.)
			S.expect(checks.switch("God:on"))
			fresh(ana)
			local at = ana.root().Position + V.new(4, 9.5, 0)
			told(ana, 0.4, function(t)
				return open + V.new(10 * t, 50 * t - 98 * t * t + 3, 0)
			end)
			L.say(ana, at)
			S.wait(120)
			told(ana, 0.4, function(t)
				return at - V.new(0, math.min(60 * t * t, 9), 0)
			end)
			L.say(ana, nil)
			good("a phone put away in the middle of a jump")
			S.expect(checks.switch("God:off"))
		end

		if part("cliff") then
			--[[ The ground itself is no part: a ray meets it, a list of the parts in a box may not have it. So the list is
			     made to know nothing of this one, as it would be if Roblox leaves it out. ]]
			local rock = make(V.new(40, 20, 40), high - V.new(0, 13, 0))
			local W = S.G.W
			local real = W.overlapBox
			W.overlapBox = function(...)
				local out = {}
				for _, p in real(...) do
					if p ~= rock then
						table.insert(out, p)
					end
				end
				return out
			end
			fresh(ana, high)
			L.say(ana, high + V.new(20.6, 0, 0))
			for _ = 1, 25 do
				ana.shoot(open)
				S.wait(0.3)
			end
			L.say(ana, nil)
			W.overlapBox = real
			good("on the edge of a cliff")
		end

		if only == "late" then
			local map = S.service("MapService"):getCurrentRoot()
			local dan = ben
			S.till(function()
				return dan.root() ~= nil and not dan.root().Anchored
			end, 60, "the server lets go of them")
			S.wait(0.5)
			dan.root().AssemblyLinearVelocity = V.new(0, 0, 0)
			dan.body():PivotTo(CF.new(open))
			S.wait(4)
			table.clear(L.notes)
			-- A street of walls that the server has and Dan's machine has not.
			local from = dan.root().Position
			for i = 1, 3 do
				make(V.new(1, 30, 50), from + V.new(14 * i * x, 10, 0), nil, map)
			end
			S.wait(2)
			L.move(dan, 6, function(t, at)
				return at + V.new(9 * t * x, 0, math.sin(t * 5) * 0.8)
			end)
			good("walls that are not there yet")
		end

		if part("long") then
			local GameConfig = S.lib("Config/GameConfig")
			make(V.new(1400, 1, 1400), high - V.new(0, 3.5, 0))
			for _, seconds in { 6, 8, 10, 12 } do
				for _, glide in { 0, 0.5, 1.2, 2.5 } do
					for _, way in { "run", "adrenaline", "straight" } do
						fresh(ana, high)
						if way == "adrenaline" then
							survivors:applyPills(ana.player, "Adrenaline")
							S.wait(0.3)
						end
						local speed = ana.humanoid().WalkSpeed
						local function at(t)
							if way == "straight" then
								return high + V.new(0, 0, speed * t * z)
							end
							local angle = speed * t / 60
							return high + V.new(60 * math.sin(angle), 0, 60 - 60 * math.cos(angle))
						end
						told(ana, 2, at)
						S.wait(seconds) -- (nothing is said, and the last place stands)
						if glide > 0 then
							local a = at(2)
							told(ana, glide, function(t)
								return a + (at(2 + seconds + t) - a) * math.min(t / glide, 1)
							end)
						end
						told(ana, 4, function(t)
							return at(2 + seconds + glide + t)
						end)
						local last = at(6 + seconds + glide)
						ana.body():PivotTo(CF.new(last))
						L.say(ana, nil)
						S.wait(0.4)
						ana.place(high)
						L.nobody(string.format("%s, %d seconds dead, %.1f gliding", way, seconds, glide))
					end
				end
				good(string.format("%d seconds of a dead line", seconds))
			end
			S.expect(GameConfig ~= nil)
		end

		if part("crowd") then
			for _, down in { false, true } do
				fresh(ana)
				checks.switch("God:on")
				for i = 1, 30 do
					infected:spawn("Common", open + V.new(math.cos(i) * 14, 0, math.sin(i) * 14))
				end
				if down then
					checks.switch("God:off")
					survivors:incapacitate(ana.player, { kind = "Test" })
				end
				-- They push from all sides: a body that is shoved this way and that, as fast as a Common runs.
				local at, going, random = ana.root().Position, V.new(0, 0, 0), T.Random.new(S.opt("seed", 1))
				local last = 0
				told(ana, 12, function(t)
					local dt = t - last
					last = t
					if random:NextNumber() < 0.3 then
						local angle = random:NextNumber(0, 6.28)
						going = V.new(math.cos(angle), 0, math.sin(angle)) * random:NextNumber(4, 27)
					end
					at += going * dt
					return at
				end)
				L.say(ana, nil)
				ana.body():PivotTo(CF.new(at))
				infected:despawnAll()
				if down then
					S.wait(1)
					survivors:revive(ana.player, ben.player)
				end
				good(if down then "thirty who push somebody who is down" else "thirty who push")
			end
			checks.switch("God:off")
		end

		if part("sizes") then
			make(V.new(60, 1, 60), high - V.new(0, 3.5, 0))
			for _, tall in { -1.7, 1.2, 3.2 } do
				-- (How high the middle of the body is over the floor: 1.3 studs, 4.2, 6.2.)
				local up = V.new(0, tall, 0)
				-- (Roblox makes the legs as long as the avatar's. A body that is up there on short ones is a cheat's: cheater_watch.)
				local function legs(more)
					fresh(ana, more and high)
					ana.humanoid().HipHeight += tall
				end
				legs(false)
				local speed = ana.humanoid().WalkSpeed
				told(ana, 8, function(t)
					local hop = t % 1.1
					local gone = speed * t % 40
					return open
						+ up
						+ V.new(
							(if gone < 20 then gone else 40 - gone) * x,
							math.max(50 * hop - 98 * hop * hop, 0),
							0
						)
				end)
				L.say(ana, nil)
				ana.humanoid().HipHeight -= tall
				legs(true)
				L.say(ana, high + up + V.new(30.8, 0, 0))
				for _ = 1, 20 do
					ana.shoot(open)
					S.wait(0.3)
				end
				L.say(ana, nil)
				ana.humanoid().HipHeight -= tall
				good(string.format("a body %.1f studs off the floor", 3 + tall))
			end
		end
		for _, p in made do
			p:Destroy()
		end
	end,
}
