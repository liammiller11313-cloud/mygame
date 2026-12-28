--[[
	fix_near_room — a special that starts nearer to somebody than it leaps from (InfectedConfig.Near, Support.makeRoom):
	a Charger, a Hunter, a Jockey and a Tongue at 3, 6 and 9 studs from somebody who stands still, for half a minute
	each. How often it leaps, claws and holds is counted; it has to leap at the first of them within six seconds, each
	leap with its whole wind-up before it, never back off for longer than the config says, look at them while it does,
	never go into a wall, and never leave. Then the same with less room: a passage as wide as one of the Backrooms',
	a wall at its back, a ledge at its back, somebody who walks after it, two people.

	Whoever it holds is shoved free after three seconds, as a friend would do it.

	only=<case> kind=<kind> for one of them. players=, difficulty=: who plays (1, Easy).
]]

local KINDS = {
	Charger = { tell = "windup", least = 10, takes = 0.7, first = 6 },
	Hunter = { tell = "crouch", least = 16, takes = 0.55, first = 6 },
	Jockey = { tell = "gather", least = 8, takes = 0.4, first = 6 },
	Tongue = { tell = "aim", least = 22, takes = 0.55, first = 10 }, -- its first one is 4.4 s after it has come
}
local ORDER = { "Charger", "Hunter", "Jockey", "Tongue" }

return {
	seconds = 9000,
	config = { studio = true, maps = "bare" },
	run = function(S)
		local checks = S.use("checks")
		local core = S.G.core
		local T, new = core.T, core.I.Instance.new
		local V3, CF, at = T.Vector3, T.CFrame, vector.create
		local players = tonumber(S.opt("players", 1))
		local clients =
			S.round({ map = "Clinton", players = players, difficulty = S.opt("difficulty", "Easy") })
		S.ready(clients)
		local infected, survivors = S.service("InfectedService"), S.service("SurvivorService")
		local most = (S.lib("Config/InfectedConfig").Near or { Most = 2 }).Most
		S.expect(checks.switch("God:on"))
		local spawn = infected.spawn
		infected.spawn = function()
			return nil
		end
		infected:despawnAll()

		local root = S.service("MapService"):getCurrentRoot()
		local built = {}
		local function box(size, position)
			local p = new("Part")
			p.Name, p.Size, p.Position, p.Anchored, p.Material = "TestWall", size, position, true, "Concrete"
			p.Parent = root
			table.insert(built, p)
		end
		local X, Z = -90, -90

		-- How it hits people, whoever they are: with God on nobody loses anything.
		local damage = S.service("DamageService")
		local apply, hits, harm = damage.applyDamage, 0, 0
		damage.applyDamage = function(self, target, amount, ctx, ...)
			if ctx and ctx.attackerModel then
				hits += 1
				harm += amount
			end
			return apply(self, target, amount, ctx, ...)
		end

		local function try(kind, distance, case)
			local want = KINDS[kind]
			for _, p in built do
				p:Destroy()
			end
			table.clear(built)
			infected:despawnAll()
			for _, c in clients do
				survivors:clearPinned(c.player)
				survivors:spawnSurvivor(c.player)
			end
			S.wait(0.5)
			local ground = 0
			box(V3.new(1600, 2, 1600), V3.new(X, -0.99, Z)) -- a charge and a ride go far
			if case == "passage" then
				box(V3.new(1, 12, 120), V3.new(X - 5.5, 6, Z))
				box(V3.new(1, 12, 120), V3.new(X + 5.5, 6, Z))
				box(V3.new(12, 1, 120), V3.new(X, 14.5, Z))
			elseif case == "wall" then
				box(V3.new(60, 12, 1), V3.new(X, 6, Z + distance + 3))
			elseif case == "corner" then
				box(V3.new(12, 12, 1), V3.new(X, 6, Z + distance + 2.5))
				box(V3.new(1, 12, 14), V3.new(X - 3, 6, Z + distance - 3))
				box(V3.new(1, 12, 14), V3.new(X + 3, 6, Z + distance - 3))
			elseif case == "ledge" then
				ground = 30
				box(V3.new(40, 1, 40 + distance), V3.new(X, 29.5, Z - 20 + distance / 2 + 1))
			end
			local victim = clients[1]
			for i, c in clients do
				-- (The others behind them: a friend who stands in the line breaks a tongue, as they should.)
				c.place(
					at(X + (if i == 1 then 0 else i * 2 - 6), ground + 0.2, Z - (if i == 1 then 0 else 8))
				)
			end
			if case == "two" and clients[2] then
				clients[2].place(at(X, ground + 0.2, Z + distance * 2)) -- one before it and one behind
			end
			S.wait(0.4)
			local from = V3.new(X, ground + 3, Z + distance)
			local body = spawn(infected, kind, from, CF.lookAt(from, V3.new(X, ground + 3, Z)))
			S.expect(body ~= nil, "no %s was put down", kind)
			if not body then
				return
			end
			local brain, trunk = infected:getBrain(body), body:FindFirstChild("HumanoidRootPart")
			hits, harm = 0, 0
			local out = {
				leaps = 0,
				claws = 0,
				holds = 0,
				near = math.huge,
				far = 0,
				back = 0,
				longest = 0,
				first = nil,
			}
			local began, act, said, swinging, held, heldBy = S.now(), nil, 0, false, 0, nil
			local backFor, faced, tells, last, seen, fell, high = 0, 0, {}, nil, nil, false, nil
			while S.now() < began + 30 do
				S.wait(0.05)
				local now = S.now()
				local dt = 1 / 20
				local character = victim.player.Character
				local word = brain.acting
				local mine = character and character:FindFirstChild("HumanoidRootPart")
				if not mine then
					S.expect(false, "%s is gone (%s, %s)", victim.name, kind, case)
					break
				end
				if not body.Parent and case == "walks" and out.first then
					break -- (The two of them walk into each other, and it has been taken off the map; on the base as well.)
				end
				if not body.Parent then
					S.expect(
						false,
						"the %s is gone (%s, %d studs), last at %s",
						kind,
						case,
						distance,
						tostring(seen)
					)
					break
				end
				if case == "walks" then
					local there = trunk.Position
					victim.walkTo(at(there.X, 0, there.Z), 0.05, 3.5)
				end
				local me = mine.Position
				local delta = trunk.Position - me
				seen = trunk.Position
				if word == "back" then
					high = high or trunk.Position.Y
					fell = fell or trunk.Position.Y < high - 2
				else
					high = nil
				end
				local apart = math.sqrt(delta.X ^ 2 + delta.Z ^ 2)
				out.near, out.far = math.min(out.near, apart), math.max(out.far, apart)
				if word ~= act then
					if word == want.tell then
						out.leaps += 1
						out.first = out.first or now - began
						said = now
					elseif act == want.tell and not (word == "shove" or word == "topple") then
						table.insert(tells, now - said)
					end
					act = word
				end
				if word == "back" then
					backFor += dt
					out.back += dt
					out.longest = math.max(out.longest, backFor)
					local look = trunk.CFrame.LookVector
					if
						backFor > 0.4
						and look.X * -delta.X + look.Z * -delta.Z < apart * 0.85
						and case ~= "two"
						and players == 1
					then
						faced += 1
					end
				else
					backFor = 0
				end
				if brain.swinging and not swinging then
					out.claws += 1
				end
				swinging = brain.swinging
				if S.opt("trace", nil) and (word ~= last) then
					S.log("%5.2f  %-9s %5.1f studs", now - began, tostring(word), apart)
				end
				last = word
				for _, c in clients do
					if c.state() == "Pinned" then
						if held == 0 then
							held, heldBy = now, c
							out.holds += 1
						end
					end
				end
				if held > 0 and now - held > 3 then
					held = 0
					survivors:clearPinned(heldBy.player)
					infected:stagger(body, T.Vector3.new(0, 0, 1), 1.5)
				end
			end
			S.log(
				"%-8s %-7s %d studs: first after %s s, %2d leaps, %2d holds, %2d claws, %3d hits of %3.0f in all, backs off %4.1f s in all, %.1f at the longest; %.1f to %.1f studs away",
				kind,
				case,
				distance,
				if out.first then string.format("%4.1f", out.first) else "never",
				out.leaps,
				out.holds,
				out.claws,
				hits,
				harm,
				out.back,
				out.longest,
				out.near,
				out.far
			)
			S.expect(
				out.first ~= nil and out.first <= want.first + (if case == "walks" then 2 else 0),
				"a %s %d studs away (%s) goes for them within %d s (%s)",
				kind,
				distance,
				case,
				want.first,
				tostring(out.first)
			)
			S.expect(out.longest <= most + 0.35, "a %s backs off for %.1f s (%s)", kind, out.longest, case)
			S.expect(faced <= 2, "a %s backs off without looking at them (%s, %d)", kind, case, faced)
			for _, long in tells do
				S.expect(
					long >= want.takes - 0.12, -- (seen from outside, twenty times a second)
					"a %s leaps after a wind-up of %.2f s (%s)",
					kind,
					long,
					case
				)
			end
			if case == "passage" then
				S.expect(
					math.abs(trunk.Position.X - X) < 5.2,
					"a %s is in the wall (%.1f)",
					kind,
					trunk.Position.X - X
				)
			elseif case == "ledge" then
				S.expect(not fell, "a %s backed off the ledge", kind)
			end
			return out
		end

		local cases = { "still", "passage", "wall", "corner", "ledge", "walks" }
		if players > 1 then
			table.insert(cases, "two")
		end
		for _, case in cases do
			if S.opt("only", case) ~= case then
				continue
			end
			for _, kind in ORDER do
				if S.opt("kind", kind) == kind then
					for _, distance in if case == "still" then { 3, 6, 9 } else { 5 } do
						try(kind, distance, case)
					end
				end
			end
		end
		infected.spawn = spawn
		infected:despawnAll()
		checks.switch("God:off")
		checks.switch("EndRound:wipe")
		checks.menu(clients)
	end,
}
