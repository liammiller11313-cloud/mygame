--[[
	watch_cheats — a changed client in a round (Security/MoveWatch): twice and three times the speed, straight on and round
	in circles, flying, hovering, standing in the air over a crowd and shooting, jumping across the map from a walk and
	from standing still, through the wall of a house and into the loot room. Each is noticed within seconds (out of a run
	in two or three; after standing still without a word for a while it takes up to eight, because that could have been a
	line that hung), by its own name, and with WatchRules.Act = false nobody is moved. And between them honest steps, which
	are not.
	`map=` for another one (Clinton). In the Backrooms, where there is no open ground, only the walls.
]]

return {
	seconds = 1500,
	config = { studio = true },
	run = function(S)
		local L = S.use("watch_lib")
		local checks = S.use("checks")
		local T = S.G.core.T
		local V = T.Vector3
		local clients = S.round({ map = S.opt("map", "Clinton"), players = 2 })
		local ana = clients[1]
		S.ready(clients)
		S.expect(checks.switch("Calm:on"))
		S.expect(checks.switch("God:on"))
		S.wait(8)
		S.expect(L.Rules.Enabled and not L.Rules.Act, "it goes out counting and not acting")
		local open = L.open(ana.root().Position, 60)
		local indoors = open == nil
		S.expect(open ~= nil or S.opt("map", "Clinton") == "Backrooms", "no open ground on this map")
		open = open or ana.root().Position
		local speed = ana.humanoid().WalkSpeed

		-- Somebody honest again: standing where they are put, long enough for everything before to be forgotten.
		local function rest(at)
			L.say(ana, nil)
			ana.body():PivotTo(T.CFrame.new(at or open))
			ana.root().AssemblyLinearVelocity = V.new(0, 0, 0)
			ana.stand()
			S.service("MoveWatch"):excuse(ana.player, 0.5, "a test")
			S.wait(3)
			table.clear(L.notes)
		end
		--[[ `kind` is noticed so many seconds after it began at the latest, and nothing else is. ]]
		local function noticed(what, kind, began, within, only)
			local first = nil
			for _, note in L.notes do
				if note.kind == kind and note.who == "Ana" then
					first = first or note
				end
			end
			S.expect(first ~= nil, "%s was not noticed", what)
			if first then
				S.log(
					"%s: %s after %.1f s, %d times, worst %.1f",
					what,
					kind,
					first.at - began,
					L.count(kind),
					first.how
				)
				S.expect(first.at - began <= within, "%s took %.1f s", what, first.at - began)
			end
			if only ~= false then
				S.expect(#L.notes == L.count(kind), "%s was called something else as well", what)
			end
			S.expect(L.count(nil, clients[2]) == 0, "somebody else was accused")
		end

		local began
		if not indoors then
			-- ── the speed ───────────────────────────────────────────────────────
			local function circle(times, radius)
				return function(t, from)
					local angle = speed * times * t / radius
					return V.new(open.X + math.cos(angle) * radius, from.Y, open.Z + math.sin(angle) * radius)
				end
			end
			rest(open + V.new(18, 0, 0))
			L.move(ana, 9, circle(1, 18))
			L.nobody("running in circles as fast as one may")
			for _, times in { 2, 3 } do
				for _, radius in { 18, 8 } do
					rest(open + V.new(radius, 0, 0))
					began = L.move(ana, 9, circle(times, radius))
					noticed(
						string.format("%d times the speed, a circle of %d", times, radius),
						"Fast",
						began,
						8
					)
				end
			end
			rest(open - V.new(28, 0, 0))
			began = L.move(ana, 9, function(t, from)
				-- To and fro, 56 studs each way.
				local gone = speed * 2 * t % 112
				return from + V.new(if gone < 56 then gone else 112 - gone, 0, 0)
			end)
			noticed("twice the speed to and fro", "Fast", began, 8)

			-- Out of an honest run, as somebody does who turns it on in the middle of the fight.
			for _, times in { 2, 3 } do
				rest(open + V.new(18, 0, 0))
				local way = 0
				local last = 0
				local on = 5
				began = S.now() + on
				L.move(ana, on + 6, function(t, from)
					way += speed * (if t < on then 1 else times) * (t - last)
					last = t
					local angle = way / 18
					return V.new(open.X + math.cos(angle) * 18, from.Y, open.Z + math.sin(angle) * 18)
				end)
				noticed(string.format("%d times the speed out of a run", times), "Fast", began, 4)
			end

			-- ── the air ─────────────────────────────────────────────────────────
			rest()
			began = L.move(ana, 6, function(t, from)
				local angle = t * 1.5
				return from + V.new(math.cos(angle) * 12 - 12, math.min(t * 15, 25), math.sin(angle) * 12)
			end)
			noticed("flying about", "Air", began, 4)
			rest()
			began = L.move(ana, 6, function(t, from)
				-- Hovering is never quite still: it goes up and down by a hand.
				return from + V.new(0, 25 + math.sin(t * 9) * 0.3, 0)
			end)
			noticed("hovering", "Air", began, 4)
			rest()
			-- Gliding down slowly from a roof's height.
			began = L.move(ana, 5, function(t, from)
				return from + V.new(math.sin(t * 2) * 9, 45 - t * 6, t * 4)
			end)
			noticed("gliding down", "Air", began, 4)

			-- Straight on through the air at one speed, which a dead line looks like as well: but this one shoots.
			rest()
			S.G.core.S.task.spawn(function()
				for _ = 1, 20 do
					ana.shoot(open + V.new(6, -3, 0))
					S.wait(0.3)
				end
			end)
			began = L.move(ana, 6, function(t, from)
				return from + V.new(t * 9, 30, 0)
			end)
			noticed("straight through the air, shooting", "Air", began, 5)

			-- Nailed to a place over the horde, and shooting down.
			rest()
			checks.switch("Calm:off")
			S.wait(6)
			checks.switch("Calm:on")
			table.clear(L.notes)
			local over = open + V.new(0, 22, 0)
			L.say(ana, open + V.new(0, 14, 0))
			S.wait(0.4)
			L.say(ana, over)
			began = S.now()
			for _ = 1, 24 do
				ana.shoot(open + V.new(6, -3, 0))
				S.wait(0.25)
			end
			noticed("standing still in the air and shooting", "Air", began, 5)

			-- ── the jumps ───────────────────────────────────────────────────────
			rest()
			local far = open + V.new(150, 0, 60)
			ana.walkTo(open + V.new(20, -3, 0), 5)
			began = S.now()
			ana.body():PivotTo(T.CFrame.new(far))
			S.wait(1)
			noticed("150 studs from a walk", "Far", began, 1, false)
			rest()
			-- Standing still for five seconds, with a line that is alive: shots, and the sights up and down.
			for turn = 1, 25 do
				ana.shoot(open + V.new(6, -3, 0))
				ana.fire("SetAimState", turn % 2 == 0)
				S.wait(0.2)
			end
			table.clear(L.notes)
			began = S.now()
			ana.body():PivotTo(T.CFrame.new(open + V.new(110, 0, 40)))
			S.wait(1)
			noticed("117 studs after standing and shooting for five seconds", "Far", began, 1, false)
			rest()
			S.wait(6)
			began = S.now()
			ana.body():PivotTo(T.CFrame.new(open + V.new(0, 0, 330)))
			S.wait(1)
			noticed("330 studs after standing still for nine seconds without a word", "Far", began, 1, false)
		end

		-- ── the walls ───────────────────────────────────────────────────────
		if indoors then
			-- Straight across the maze and back, both ways, whatever stands there. (Its walls are short and most of these
			-- go through near an end, which a runner could have gone round: the first one well in the middle tells.)
			rest(open)
			local since = S.now()
			for _, way in { V.new(0, 0, 1), V.new(1, 0, 0), V.new(0, 0, -1) } do
				rest(open)
				local across = way:Cross(V.new(0, 1, 0))
				L.move(ana, 9, function(t)
					local gone = 18 * t
					return open
						+ way * (if gone < 80 then gone else 160 - gone)
						+ across * math.sin(t * 3) * 1.5
				end)
				if L.count("Wall") > 0 then
					break
				end
			end
			noticed("through the walls of the maze", "Wall", since, 45)
			return
		end
		local map = S.service("MapService"):getCurrentRoot()
		local tried, loot = 0, 0
		-- The loot room's first.
		local walls = {}
		for _, part in map:GetDescendants() do
			local ofLoot = string.find(part:GetFullName(), "Lootroom", 1, true) ~= nil
			table.insert(walls, if ofLoot then 1 else #walls + 1, part)
		end
		for _, wall in walls do
			if
				not wall:IsA("BasePart")
				or not wall.CanCollide
				or not wall.Anchored
				or wall.Size.Y < 8
				or math.max(wall.Size.X, wall.Size.Z) < 14
				or math.min(wall.Size.X, wall.Size.Z) > 2
				or tried >= 4
			then
				continue
			end
			local thin = if wall.Size.X < wall.Size.Z then V.new(1, 0, 0) else V.new(0, 0, 1)
			local foot = wall.Position - V.new(0, wall.Size.Y / 2, 0)
			local world = S.world()
			local good = true
			local floors = {}
			for _, side in { 1, -1 } do
				local at = foot + thin * side * 6 + V.new(0, 3, 0)
				local floor = world:Raycast(at + V.new(0, 1, 0), V.new(0, -8, 0))
				floors[side] = floor and floor.Position + V.new(0, 3, 0)
				good = good
					and floor ~= nil
					and #world:GetPartBoundsInBox(T.CFrame.new(at), V.new(3, 4, 3)) == 0
			end
			if not good or world:Raycast(floors[1], floors[-1] - floors[1]) == nil then
				continue
			end
			-- From outside in.
			local middle = wall.Parent:GetPivot().Position
			if (floors[1] - middle).Magnitude < (floors[-1] - middle).Magnitude then
				floors[1], floors[-1] = floors[-1], floors[1]
			end
			tried += 1
			if string.find(wall:GetFullName(), "Lootroom", 1, true) then
				loot += 1
			end
			rest(floors[1])
			local aside = thin:Cross(V.new(0, 1, 0))
			L.move(ana, 2, function(t)
				-- Up and down in front of it,
				return floors[1] + aside * math.sin(t * math.pi) * 3
			end)
			local began_ = L.move(ana, 1.5, function(t)
				-- and at a walk straight through it, and on to the side behind it.
				-- (Nobody's thumb goes quite straight.)
				local at = floors[1]:Lerp(floors[-1], math.min(t * 18 / 12, 1))
				return at + aside * (math.sin(t * 5) * 0.8 + math.max(t - 0.8, 0) * 5)
			end)
			S.wait(0.7)
			noticed("through " .. wall:GetFullName(), "Wall", began_, 2)
		end
		S.expect(tried >= 2, "only %d walls to go through", tried)
		S.log("%d of them the loot room's", loot)

		-- Nobody was moved for any of it, and what the owner reads agrees.
		local page = L.Watchbook.of(ana.player)
		S.expect(page and page.Fast and page.Air and page.Far and page.Wall, "all four are in the book")
		S.expect(
			page.Fast.worst >= 2 and page.Fast.worst < 4,
			"three times too fast, and it says %.1f",
			page.Fast.worst
		)
		local day = L.Watchbook.takeDay()
		S.expect(day.Fast == 1 and day.Air == 1 and day.Far == 1 and day.Wall == 1, "one person each")
		S.expect(L.Watchbook.takePlayed() == 2, "out of two")
		local before = ana.root().Position
		S.wait(1)
		S.expect((ana.root().Position - before).Magnitude < 1, "nobody is put back while it only counts")
		S.log("%s", S.service("MoveWatch"):test("watch") and select(2, S.service("MoveWatch"):test("watch")))
	end,
}
