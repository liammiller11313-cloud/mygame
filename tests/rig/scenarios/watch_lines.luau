--[[
	watch_lines — bad connections and a server that is late, and nobody accused (Security/MoveWatch): on foot across the
	map and through its houses while the line hangs for one to five seconds, over and over, and the body is then at once
	where its walk is, or glides there, or was thought on straight ahead by the server meanwhile; a body that arrives four
	times a second, or once; a line that dies in the middle of a jump, and on a trigger held down; frames of the server
	that take half a second to four; a server that manages five frames a second. Then a whole round by bots of whom
	everybody has another bad line. `mode=`, `map=`, `seed=`; `only=round`, `only=walks`, or
	`only=fuzz` for `sets=` lines the dice make up.
]]

return {
	seconds = 4000,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local bots = S.use("bots")
		local T = S.G.core.T
		local V = T.Vector3
		local clock = S.G.core.S
		local only = S.opt("only", "both")
		local random = T.Random.new(5 + S.opt("seed", 1))

		local LINES = {
			{ name = "hangs and is there at once", hang = { 1, 5 }, after = { 1, 6 } },
			{ name = "hangs and glides", hang = { 1, 5 }, after = { 1, 6 }, glide = 0.4 },
			{ name = "hangs and is thought on", hang = { 0.5, 3 }, after = { 2, 6 }, on = true },
			{ name = "four places a second", every = 0.25 },
			{ name = "a place a second", every = 1 },
			{ name = "four a second and hangs", every = 0.25, hang = { 1, 5 }, after = { 1, 5 } },
			{ name = "short hangs, one after the other", hang = { 0.3, 1.2 }, after = { 0.2, 1 } },
			{ name = "glides for a second", hang = { 2, 5 }, after = { 1, 4 }, glide = 1 },
		}

		if only == "fuzz" then
			-- Lines of every kind, as the dice will have them.
			table.clear(LINES)
			for index = 1, S.opt("sets", 10) do
				local least, soon = random:NextNumber(0.2, 3), random:NextNumber(0.2, 4)
				LINES[index] = {
					name = "of the dice " .. index,
					every = ({ 0, 0, 0.1, 0.25, 0.5, 1, 1.5 })[random:NextInteger(1, 7)],
					hang = { least, least + random:NextNumber(0, 3) },
					after = { soon, soon + random:NextNumber(0, 5) },
					glide = ({ 0, 0, 0.3, 0.8, 1.2 })[random:NextInteger(1, 5)],
					on = random:NextNumber() < 0.4,
				}
			end
		end

		local clients =
			S.round({ map = S.opt("map", "Clinton"), mode = S.opt("mode", "Classic"), players = 4 })
		S.ready(clients)

		if only ~= "round" then
			S.expect(checks.switch("Calm:on"))
			S.expect(checks.switch("God:on"))
			S.wait(6)
			table.clear(L.notes)
			local map = S.service("MapService"):getCurrentRoot()
			local home = clients[1].root().Position
			-- Everywhere one can go: the houses' floors, the items, the street.
			local places = {}
			for _, part in map:GetDescendants() do
				if
					part:IsA("BasePart")
					and part.CanCollide
					and part.Size.X * part.Size.Z > 60
					and part.Size.Y < 2
				then
					local at = part.Position + V.new(0, part.Size.Y / 2, 0)
					if math.abs(at.Y - home.Y) < 8 and (at - home).Magnitude < 260 then
						table.insert(places, at)
					end
				end
			end
			-- And where all of it is one floor, anywhere on that.
			for _ = 1, 200 do
				if #places < 30 then
					local at = home + V.new(random:NextNumber(-120, 120), 0, random:NextNumber(-120, 120))
					local floor = S.world():Raycast(at, V.new(0, -8, 0))
					if floor and #S.world():GetPartBoundsInBox(T.CFrame.new(at), V.new(4, 4, 4)) == 0 then
						table.insert(places, floor.Position)
					end
				end
			end
			S.expect(#places >= 6, "only %d places to walk to", #places)
			for index, line in LINES do
				local walkers = {}
				for i, client in clients do
					L.line(client, line)
					walkers[i] = false
					S.G.core.S.task.spawn(function()
						local ends = clock.now + 60
						while clock.now < ends do
							client.walkTo(places[random:NextInteger(1, #places)], 14, 4)
							if i == 2 then
								for _ = 1, 8 do
									client.shoot(client.root().Position + V.new(9, 0, 0))
									S.wait(0.2)
								end
							elseif i == 3 then
								client.humanoid().Jump = true
							end
							S.wait(random:NextNumber(0, 2))
						end
						walkers[i] = true
					end)
				end
				S.till(function()
					return walkers[1] and walkers[2] and walkers[3] and walkers[4]
				end, 90, "a walk")
				for _, client in clients do
					L.goodLine(client)
				end
				S.wait(3)
				L.nobody("the line " .. line.name)
				S.log("%d of %d: %s, a minute of walking by four", index, #LINES, line.name)
			end

			if only == "fuzz" then
				return
			end

			-- Exactly so long, on the open ground, running straight on.
			local ana = clients[1]
			local open = L.open(home, 60) or home + V.new(0, 200, 0)
			for _, seconds in { 1, 2, 3, 4, 5, 9 } do
				for _, glide in { 0, 0.5 } do
					L.goodLine(ana)
					ana.body():PivotTo(T.CFrame.new(open + V.new(0, 0, 25)))
					ana.stand()
					L.watch:excuse(ana.player, 0.1, "a test")
					S.wait(2)
					L.line(ana, { glide = glide })
					local speed = ana.humanoid().WalkSpeed
					local hung = false
					L.move(ana, 2 + seconds, function(t, from)
						if t > 0.6 and not hung then
							hung = true
							L.hang(ana, seconds)
						end
						local angle = speed * t / 25
						return V.new(open.X + math.sin(angle) * 25, from.Y, open.Z + math.cos(angle) * 25)
					end)
					S.wait(1)
					L.nobody(string.format("a line that hung for %d seconds of running", seconds))
				end
			end
			-- And away in a straight line from where one has stood for a while, with the trigger down until it died.
			for _, seconds in { 2, 5 } do
				L.goodLine(ana)
				ana.body():PivotTo(T.CFrame.new(open))
				ana.stand()
				L.watch:excuse(ana.player, 0.1, "a test")
				S.wait(1)
				L.line(ana, {})
				for _ = 1, 15 do
					ana.shoot(open + V.new(9, 0, 0))
					S.wait(0.2)
				end
				L.hang(ana, seconds)
				local speed = ana.humanoid().WalkSpeed
				L.move(ana, seconds + 0.5, function(t, from)
					return from + V.new(0, 0, -speed * t)
				end)
				S.wait(1)
				L.nobody("shooting, then a line that hung")
			end
			-- In the middle of a jump.
			for _, seconds in { 2, 5 } do
				L.goodLine(ana)
				ana.body():PivotTo(T.CFrame.new(open))
				ana.stand()
				S.wait(2)
				L.line(ana, {})
				local hung = false
				L.move(ana, seconds + 1.5, function(t, from)
					if t > 0.25 and not hung then
						hung = true
						L.hang(ana, seconds)
					end
					local up = math.max(50 * t - 98 * t * t, 0)
					return from + V.new(18 * t, up, 0)
				end)
				S.wait(1)
				L.nobody("a line that hung in the middle of a jump")
			end
			L.goodLine(ana)

			-- A server that is late itself: half a second to four in one frame, while everybody runs.
			for _, seconds in { 0.5, 1, 2, 4 } do
				for _ = 1, 4 do
					for _, client in clients do
						client.head(places[random:NextInteger(1, #places)], 4)
					end
					S.wait(random:NextNumber(0.5, 2.5))
					L.stutter(seconds)
				end
				S.wait(2)
				L.nobody(string.format("frames of %.1f s", seconds))
			end
			-- And five frames a second for half a minute.
			local hz = clock.hz
			clock.hz = 5
			for _ = 1, 10 do
				for _, client in clients do
					client.head(places[random:NextInteger(1, #places)], 4)
				end
				S.wait(3)
			end
			clock.hz = hz
			S.wait(3)
			L.nobody("five frames a second")
			S.expect(checks.switch("Calm:off"))
			S.expect(checks.switch("God:off"))
		end

		if only ~= "walks" then
			for i, client in clients do
				L.line(client, LINES[(i - 1 + S.opt("seed", 1)) % #LINES + 1])
			end
			local over = false
			clients[1].on("RoundEnded", function()
				over = true
			end)
			local team = bots.team(clients, { skill = 0.5 })
			local ends = S.now() + S.opt("for", 600)
			while not over and S.now() < ends do
				S.wait(1)
				checks.help(clients)
				if random:NextNumber() < 0.03 then
					L.stutter(random:NextNumber(0.3, 2.5))
				end
			end
			bots.stop(team)
			S.log("the round: %s after %.0f s", if over then "over" else "still on", S.now())
			L.nobody("a round of bad lines")
		end
	end,
}
